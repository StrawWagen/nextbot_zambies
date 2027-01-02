
AddCSLuaFile()

ENT.Base = "terminator_nextbot_zambietank"
DEFINE_BASECLASS( ENT.Base )

ENT.PrintName   = "Zombie Reanimator"
ENT.Spawnable   = false
ENT.Author      = "Bluekrakan"

list.Set( "NPC", "terminator_nextbot_zambiereanimator", {
    Name = "Zombie Reanimator",
    Class = "terminator_nextbot_zambiereanimator",
    Category = "Nextbot Zambies"
} )

ENT.MySpecialActions = {
    ["call"] = {
        inBind = IN_RELOAD,
        drawHint = true,
        name = "Call upon the fallen.",
        desc = "Revive zambies that have died near you within your lifetime.",
        ratelimit = 6,
        svAction = function( _drive, _driver, bot )
            bot:REANIM_TrySpawnPuppets( true )

        end,
    }
}

ENT.JumpHeight = 500
ENT.SpawnHealth = 1250
ENT.Term_Leaps = true
ENT.ExtraSpawnHealthPerPlayer = 75
ENT.HealthRegen = 3
ENT.HealthRegenInterval = 1
ENT.AimSpeed = 500
ENT.WalkSpeed = 150
ENT.MoveSpeed = 500
ENT.RunSpeed = 700
ENT.LooksForwardWhenRunning = true -- mdl only runs forward
ENT.AccelerationSpeed = 600

ENT.FistAttackSpeedMul = 1

ENT.FistDamageMul = 1.5
ENT.FistForceMul = 1
ENT.FistRangeMul = 1.35
ENT.PrefersVehicleEnemies = false

local REANIM_ZAMBIE_MODEL = "models/Zombie/Fast.mdl"
ENT.ARNOLD_MODEL = REANIM_ZAMBIE_MODEL
ENT.TERM_MODELSCALE = 1.5
ENT.CollisionBounds = { Vector( -12, -12, 0 ), Vector( 12, 12, 40 ) }
ENT.MyPhysicsMass = 500

ENT.IdleActivityTranslations = {
    [ACT_MP_STAND_IDLE]                 = ACT_IDLE_ANGRY,
    [ACT_MP_WALK]                       = ACT_WALK,
    [ACT_MP_RUN]                        = ACT_RUN,
    [ACT_MP_CROUCH_IDLE]                = ACT_RUN,
    [ACT_MP_CROUCHWALK]                 = ACT_RUN,
    [ACT_MP_ATTACK_STAND_PRIMARYFIRE]   = ACT_MELEE_ATTACK1,
    [ACT_MP_ATTACK_CROUCH_PRIMARYFIRE]  = ACT_MELEE_ATTACK1,
    [ACT_MP_RELOAD_STAND]               = ACT_INVALID,
    [ACT_MP_RELOAD_CROUCH]              = ACT_INVALID,
    [ACT_MP_JUMP]                       = ACT_JUMP,
    [ACT_MP_SWIM]                       = ACT_RUN,
    [ACT_LAND]                          = ACT_LAND,
}

ENT.zamb_CallAnim = ACT_IDLE_ANGRY
ENT.FistAttackAnim = ACT_MELEE_ATTACK1

ENT.Term_BaseMsBetweenSteps = 300
ENT.Term_FootstepMsReductionPerUnitSpeed = 0.5

local REANIM_VECTOR_ONE = Vector( 1, 1, 1 )

if SERVER then
    util.AddNetworkString( "REANIM_SpawnPulseOnClients" )

elseif CLIENT then
    language.Add( "terminator_nextbot_zambiereanimator", ENT.PrintName )
    --[[--------------------------------------------------------------
    Plays effect using networking to bypass effect limit.
    It also makes it plays even outside the PVS of the reanimator
    so it's easier to locate.
    --------------------------------------------------------------]]--
    net.Receive( "REANIM_SpawnPulseOnClients", function()
        local position = net.ReadVector()
        local magnitude = net.ReadFloat()
        local scale = net.ReadFloat()
        local color = net.ReadUInt( 8 )

        local effectData = EffectData()

        effectData:SetOrigin( position )
        effectData:SetMagnitude( magnitude )
        effectData:SetScale( scale )
        effectData:SetColor( color )

        util.Effect( "terminator_reanimatorpulse", effectData )

    end )

    local vulnerableHintMat = Material( "effects/redflare" )

    function ENT:Draw()
        self:DrawModel()

        if not self:Getreanim_IsVulnerable() then return end

        local backBone = self:LookupBone( "ValveBiped.Bip01_Spine2" )
        local backBonePos, backBoneAng = self:GetBonePosition( backBone )
        local boneFacingDir = backBoneAng:Forward()

        local entityFlatForward = Angle( 0, self:GetAngles()["y"], 0 ):Forward()
        local backBoneOffset = boneFacingDir - entityFlatForward * 6
        local offsettedSpritePos = backBonePos + backBoneOffset

        if not self.reanim_LastLOSData then
            self.reanim_LastLOSData = {
                visible = false,
                checkTime = 0,
            }
        end

        local LOS_CheckData = self.reanim_LastLOSData

        if LOS_CheckData.checkTime < CurTime() then
            local LOS_check = util.TraceLine( {
                start = LocalPlayer():EyePos(),
                endpos = offsettedSpritePos,
                filter = LocalPlayer(),
                mask = MASK_VISIBLE_AND_NPCS,
            } )

            LOS_CheckData.visible = not LOS_check.Hit or LOS_check.HitPos:Distance( offsettedSpritePos ) < 16
            LOS_CheckData.checkTime = CurTime() + 0.1

        end

        if not LOS_CheckData.visible then return end

        render.SetMaterial( vulnerableHintMat )
        render.DrawSprite( offsettedSpritePos, 256, 256 )

    end
end

function ENT:SetupDataTables()
    --[[-----------------------------------------------------------------
    The advanced nextbots base has their own network var function set up.
    The crouching var already takes slot 0 so we can't use that.
    -----------------------------------------------------------------]]--
    self:NetworkVar( "Bool", 1, "reanim_IsVulnerable" )
    self:Setreanim_IsVulnerable( false )

end

function ENT:canDoRun()
    if self:Health() < self:GetMaxHealth() * ( self.zamb_LoseCoolRatio / 2 ) then
        return BaseClass.canDoRun( self )

    else
        return false

    end
end

function ENT:AdditionalInitialize()
    self:SetModel( REANIM_ZAMBIE_MODEL )

    self.reanim_IsReanimator = true

    self.reanim_TryReviveInterval = 8

    self.reanim_PulseRadius = 2000 -- How far it can revive things
    self.reanim_PulseSpeed = 30 -- How fast the pulse grows
    self.reanim_PulseColor = 196 -- The red toning of the pulse

    self.reanim_ReviveDebuff = -25 -- This is how much percent less should revived zambies have their stats decrease by.
    self.reanim_ReviveThruWalls = false

    self.reanim_PuppetFormationSounds = { -- The sounds that puppets will make when they are forming
        "npc/barnacle/barnacle_die1.wav",
        "npc/barnacle/barnacle_die2.wav"
    }
    self.reanim_PuppetFormationTimer = { -- Some timer info for puppets having their bones configured over time
        duration = 2, -- How long it takes for puppets to be fully formed
        cycles = 10, -- You can think of this as the "resolution" of the forming
    }


    self.HasBrains = true

    self.nextInterceptTry = 0
    self.term_NextIdleTaunt = math.huge

    self.term_SoundPitchShift = -30
    self.term_SoundLevelShift = 15

    self.term_CallingSound = "npc/stalker/stalker_scream4.wav"
    self.term_CallingSmallSound = "npc/stalker/stalker_scream1.wav"
    self.term_FindEnemySound = { "npc/headcrab_poison/ph_scream1.wav", "npc/headcrab_poison/ph_scream2.wav", "npc/headcrab_poison/ph_scream3.wav" }
    self.term_AttackSound = {
        "npc/headcrab_poison/ph_rattle1.wav",
        "npc/headcrab_poison/ph_rattle2.wav",
        "npc/headcrab_poison/ph_rattle3.wav",
    }
    self.term_AngerSound = "NPC_BlackHeadcrab.Threat"
    self.term_DamagedSound = { "npc/headcrab_poison/ph_pain1.wav", "npc/headcrab_poison/ph_pain2.wav", "npc/headcrab_poison/ph_pain3.wav" }
    self.term_DieSound = "npc/zombie_poison/pz_die1.wav"
    self.term_JumpSound = "npc/zombie_poison/pz_left_foot1.wav"
    self.IdleLoopingSounds = {
        "npc/headcrab_poison/ph_talk1.wav",
        "npc/headcrab_poison/ph_talk2.wav",
        "npc/headcrab_poison/ph_talk3.wav"
    }
    self.AngryLoopingSounds = {
        "npc/headcrab_poison/ph_warning1.wav",
        "npc/headcrab_poison/ph_warning2.wav",
        "npc/headcrab_poison/ph_warning3.wav"
    }

    self.AlwaysPlayLooping = true

    self.HeightToStartTakingDamage = 600
    self.FallDamagePerHeight = 0.05
    self.DeathDropHeight = 2000
    self.CanUseLadders = false

    self.zamb_NextPuppetCheck = CurTime() + self.reanim_TryReviveInterval

    self:SetBodygroup( 1, 1 )
    self:SetSubMaterial( 0, "models/charple/charple3_sheet" )
    self.zamb_LoseCoolRatio = 2 / 3 -- behavior changes at 2/3 health, loses cool and can run at 1/3 health

end

function ENT:REANIM_SpawnPuppetedZamb( class, pos, key )
    local newZamb = ents.Create( class )

    if not IsValid( newZamb ) then
        return

    end

    local reviveDebuff = self.reanim_ReviveDebuff
    local calculatedDebuff = ( 100 + reviveDebuff ) / 100

    local statsToChange = {
        { key = "SpawnHealth" },
        { key = "ExtraSpawnHealthPerPlayer", fallback = 0 },
        { key = "WalkSpeed" },
        { key = "MoveSpeed" },
        { key = "RunSpeed" },
    }

    for _, statData in ipairs( statsToChange ) do
        local currKey = statData.key
        local fallback = statData.fallback or nil

        local currentValue = newZamb[currKey] or fallback
        newZamb[currKey] = currentValue * calculatedDebuff

    end

    newZamb.zamb_NecroMaster = self
    newZamb:SetOwner( self )
    newZamb:SetNWBool( "IsZambReanim_Puppet", true )
    newZamb.ReferenceKey = key

    newZamb:SetPos( pos )
    newZamb:Spawn()
    newZamb:Activate()

    -- if playermodel zombie, play slumprise
    newZamb:DoGesture( "ACT_HL2MP_ZOMBIE_SLUMP_RISE", math.Rand( 1.5, 2.5 ), true )
    newZamb.zambGrunt_HasArmor = false -- disable grunt armor, it's all flesh!
    newZamb.isTerminatorHunterChummy = self.isTerminatorHunterChummy

    local soundPath = self.reanim_PuppetFormationSounds[math.random( 1, 2 )]

    newZamb:EmitSound( soundPath, 125, math.Rand( 75, 150 ), 1, CHAN_AUTO, 2 )

    if math.random( 3 ) == 1 then
        timer.Simple( math.Rand( 0, 2 ), function()
            if not IsValid( newZamb ) then return end
            newZamb:ZAMB_AngeringCall()

        end )
    end

    local timerData = self.reanim_PuppetFormationTimer

    local boneCount = newZamb:GetBoneCount()
    local originalBoneScales = {}

    local timerName = "boneManipTimer_" .. key

    timer.Simple( 0, function()
        newZamb:SetMaterial( "models/flesh" )

        if newZamb:HasBoneManipulations() then
            for index = 0, boneCount - 1 do
                local originalScale = newZamb:GetManipulateBoneScale( index )
                originalBoneScales[index] = originalScale

            end
        end

        timer.Create( timerName, timerData.duration / timerData.cycles, timerData.cycles, function()
            if not IsValid( newZamb ) then
                timer.Pause( timerName )
                timer.Remove( timerName )

                return

            end

            local cycle = timerData.cycles - timer.RepsLeft( timerName )
            for index = 0, boneCount - 1 do
                local originalScale = originalBoneScales[index] or REANIM_VECTOR_ONE
                local scale_vector = originalScale / timerData.cycles * cycle

                newZamb:ManipulateBoneScale( index, scale_vector )

            end
        end )
    end )

    return newZamb

end

function ENT:REANIM_GetSpawnedZambies()
    local currentPuppets = {}

    for _, info in pairs( terminator_Extras.reanim_SpawnTable ) do
        local puppet = info.currentRevivedZamb

        if not IsValid( puppet ) then continue end
        if puppet:GetOwner() ~= self then continue end

        table.insert( currentPuppets, puppet )

    end

    return currentPuppets

end

function ENT:REANIM_GiveAneurysm()
    local headBone = self:LookupBone( "ValveBiped.Bip01_Spine4" ) -- It don't actually have a head
    local headBonePos, headBoneAng = self:GetBonePosition( headBone )

    if headBonePos == self:GetPos() then
        headBonePos = self:GetBoneMatrix( headBone ):GetTranslation()

    end

    local effectData = EffectData()

    effectData:SetScale( 1 )
    effectData:SetOrigin( headBonePos )
    effectData:SetNormal( headBoneAng:Forward() )

    util.Effect( "StriderBlood", effectData )

    local damageInfo = DamageInfo()

    damageInfo:SetDamage( math.huge )
    damageInfo:SetDamageForce( vector_origin )

    self:SetHealth( 0 )
    self:TakeDamageInfo( damageInfo )

end

function ENT:REANIM_KillAllPuppets()
    local ourPuppets = self:REANIM_GetSpawnedZambies()

    for index, puppet in ipairs( ourPuppets ) do
        local delay = ( index - 1 ) * math.Rand( 0.5, 0.8 )
        if math.random( 1, 3 ) == 1 then
            timer.Simple( delay * 0.5, function()
                if not IsValid( puppet ) then return end
                puppet:Term_ClearStuffToSay()
                puppet:ZAMB_AngeringCall()

            end )
        end

        timer.Simple( delay, function()
            if not IsValid( puppet ) then return end

            local damageInfo = DamageInfo()

            damageInfo:SetDamage( math.huge )
            damageInfo:SetDamageForce( vector_origin )
            damageInfo:SetAttacker( puppet )

            puppet:SetHealth( 1 )
            puppet:TakeDamageInfo( damageInfo )
            SafeRemoveEntityDelayed( puppet, 1 )

        end )
    end
end

function ENT:REANIM_TrySpawnPuppets()
    local modelCenter = self:WorldSpaceCenter()
    local hasEldritch = false

    local ourPuppets = self:REANIM_GetSpawnedZambies()
    local validRevives = {}
    local deletionOffset = terminator_Extras.reanim_SpawnEntryDeletionOffset
    local offsetCreationTime = self:GetCreationTime() + deletionOffset -- More optimized to do a math operation once than multiple times

    for key, value in SortedPairsByMemberValue( terminator_Extras.reanim_SpawnTable, "deletion", true ) do
        if offsetCreationTime > value.deletion or #ourPuppets + table.Count( validRevives ) >= 20 then break end
        if value.currentRevivedZamb then continue end

        local isPending = value.pending
        if isPending then continue end

        local position = value.diedPos
        local distance = position:Distance( modelCenter )
        local closeEnough = distance < self.reanim_PulseRadius

        local withinView

        if self.reanim_ReviveThruWalls then
            withinView = true

        else
            withinView = self:VisibleVec( position )

        end

        if not closeEnough or not withinView then continue end

        validRevives[key] = value
        validRevives[key].distance = distance

        if not hasEldritch and value.isEldritch then
            hasEldritch = true

        end
    end

    if table.IsEmpty( validRevives ) then return end

    self:Term_ClearStuffToSay()
    self:ZAMB_AngeringCall()

    self:Setreanim_IsVulnerable( true )

    timer.Simple( 2.5, function()
        if not IsValid( self ) then return end
        self:Setreanim_IsVulnerable( false )

    end )

    if hasEldritch then
        timer.Simple( 2, function()
            if not IsValid( self ) then return end
            self:REANIM_GiveAneurysm()

        end )
    else
        net.Start( "REANIM_SpawnPulseOnClients" )
            net.WriteVector( modelCenter )
            net.WriteFloat( self.reanim_PulseSpeed )
            net.WriteFloat( self.reanim_PulseRadius )
            net.WriteUInt( self.reanim_PulseColor, 8 )
        net.Send( terminator_Extras.recipFilterAllTargetablePlayers() )

        for key, stuff in pairs( validRevives ) do
            stuff.pending = true

            local time = stuff.distance / ( self.reanim_PulseSpeed * 100 )

            timer.Simple( time, function()
                if not IsValid( self ) then return end

                local newPos = stuff.diedPos
                local puppet = self:REANIM_SpawnPuppetedZamb( stuff.class, newPos, key )

                local effectData = EffectData()

                effectData:SetOrigin( newPos )
                effectData:SetNormal( vector_up )
                effectData:SetFlags( 7 )
                effectData:SetScale( 10 )
                effectData:SetColor( 0 )

                util.Effect( "bloodspray", effectData )

                terminator_Extras.reanim_SpawnTable[key].currentRevivedZamb = puppet
                terminator_Extras.reanim_SpawnTable[key].deletion = math.huge

            end )
        end
    end
end

ENT.MyClassTask = {
    OnDamaged = function( self, _, damage )
        if not self:Getreanim_IsVulnerable() then return end

        local position = damage:GetDamagePosition()
        local weapon = damage:GetWeapon()

        local isCrowbar = false

        if IsValid( weapon ) then
            isCrowbar = weapon:GetClass() == "weapon_crowbar" or weapon:GetClass() == "weapon_stunstick"

        end

        local coneDir = self:EyeAngles():Forward() * -1 -- Obtains the direction that the cone volume will be pointing in, it can only yaw
        local coneOrigin = self:WorldSpaceCenter() + vector_up * 18 + coneDir * ( self.TERM_MODELSCALE / 1.5 ) -- The actual offset origin of the cone
        local coneAngle = math.sin( math.rad( 135 ) ) -- The FOV of the cone
        local coneLength = 1024 * 2

        local isBehind = util.IsPointInCone( position, coneOrigin, coneDir, coneAngle, coneLength )

        if not isBehind then
            local damageScale

            if self:Health() < self.zamb_LoseCoolRatio / 2 * self:GetMaxHealth() then
                damageScale = 1 / 2

            else
                damageScale = 1 / 4

            end

            damage:ScaleDamage( damageScale )
            self:EmitSound( "physics/surfaces/tile_impact_bullet1.wav", 125 )

            local backBone = self:LookupBone( "ValveBiped.Bip01_Spine2" )
            local backBonePos, backBoneAng = self:GetBonePosition( backBone )
            local backBoneDir = backBoneAng:Forward()

            local effectData = EffectData()

            effectData:SetOrigin( backBonePos )
            effectData:SetNormal( backBoneDir )
            effectData:SetMagnitude( 1.5 )
            effectData:SetRadius( 1 )
            effectData:SetScale( 1 )

            util.Effect( "Sparks", effectData, true, true )

        else
            local damageScale
            
            if self:Health() < self.zamb_LoseCoolRatio / 2 * self:GetMaxHealth() then
                damageScale = 1.5

            elseif isCrowbar then
                damageScale = 20 -- Risky to go in with a crowbar/stunstick but does a TON of damage as a reward (hopefully less pointless -w-)

            else
                damageScale = 2

            end

            damage:ScaleDamage( damageScale )
            self:EmitSound( "npc/antlion_grub/squashed.wav", 125 )

            local backBone = self:LookupBone( "ValveBiped.Bip01_Spine2" )
            local backBonePos, backBoneAng = self:GetBonePosition( backBone )
            local backBoneDir = backBoneAng:Forward() * -1

            local effectData = EffectData()

            effectData:SetOrigin( backBonePos )
            effectData:SetNormal( backBoneDir )
            effectData:SetScale( 1 )

            util.Effect( "StriderBlood", effectData, true, true )

        end
    end,

    OnRemoved = function( self )
        if SERVER then
            self:REANIM_KillAllPuppets()
            hook.Run( "reanim_AliveCountUpdated", false )

        end
    end,

    OnPostCreated = function( self )
        if SERVER then
            hook.Run( "reanim_AliveCountUpdated", true )

        end
    end,

    Think = function( self )
        if self.zamb_NextPuppetCheck > CurTime() then return end

        if IsValid( self.zamb_NecroMaster ) then return end
        if self:IsControlledByPlayer() then return end

        -- try and wait until we see an enemy before we revive
        if not self.IsSeeEnemy and math.random( 0, 100 ) < 99 then return end

        local nextResurrectDelay

        if self:Health() < self.zamb_LoseCoolRatio / 2 * self:GetMaxHealth() then
            nextResurrectDelay = self.reanim_TryReviveInterval * 0.75

        else
            nextResurrectDelay = self.reanim_TryReviveInterval

        end

        self.zamb_NextPuppetCheck = CurTime() + nextResurrectDelay

        self:REANIM_TrySpawnPuppets()

    end
}

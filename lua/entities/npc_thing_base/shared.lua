AddCSLuaFile()

ENT.Base = "base_nextbot"
ENT.Spawnable = false
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"

ENT.ThingVariant = "assimilator"
ENT.CanSplitSpiderHead = true
ENT.CanReviveCorpse = true
ENT.CanEvolveToBlair = false
ENT.CanRedisguise = true
ENT.StartsDocile = false

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "ThingVariant")
	self:NetworkVar("Bool", 0, "IsTransformed")
	self:NetworkVar("Int", 0, "Biomass")
	self:NetworkVar("Int", 1, "VisualVariant")
	self:NetworkVar("Int", 2, "SeveredLimbMask")
	self:NetworkVar("Int", 3, "AnimState")
	self:NetworkVar("Float", 0, "TransformStart")
	self:NetworkVar("Float", 1, "TransformEnd")
	self:NetworkVar("Float", 3, "MergeSplitEnd")
	self:NetworkVar("Float", 4, "SpecialAnimEnd")
	self:NetworkVar("Entity", 1, "MergePartner")
end

-- Strip HL2 zombie headcrab bodygroups (1..5) and antlion wings (1) so alternate Thing models look pure Thing!
function ENT:StripHeadcrabBodygroups()
	if not IsValid(self) then return end
	local mdl = string.lower(self:GetModel() or "")
	if string.find(mdl, "zombie/", 1, true) then
		for i = 1, math.min(5, (self:GetNumBodyGroups() or 1) - 1) do
			self:SetBodygroup(i, 0)
		end
	elseif string.find(mdl, "antlion.mdl", 1, true) then
		if (self:GetNumBodyGroups() or 0) > 1 then
			self:SetBodygroup(1, 0)
		end
	end
end

function ENT:StartTransformation(duration)
	if not SERVER then return end
	duration = duration or 2.0
	local now = CurTime()
	self:SetTransformStart(now)
	self:SetTransformEnd(now + duration)
	self.NextTransformBurst = now + 0.35

	local snd1 = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
	local snd2 = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if snd1 then self:EmitSound(snd1, 95, math.random(80, 105), 1.0) end
	if snd2 then self:EmitSound(snd2, 86, math.random(74, 98), 0.95) end
	THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 8, 1.2)

	if THE_THING.AlertWitnessesToThing then
		THE_THING.AlertWitnessesToThing(self, 950)
	end
end

function ENT:IsTransforming()
	return self:GetTransformEnd() > CurTime()
end

function ENT:Initialize()
	self:SetCustomCollisionCheck(true)
	self:CollisionRulesChanged()

	if SERVER then
		self:SetThingVariant(self.ThingVariant or "assimilator")
		self:SetIsTransformed(not self.StartsDocile)
		self:SetBiomass(self.InitialBiomass or 0)
		self:SetVisualVariant(self.ForcedVisualVariant or 0)
		self:SetSeveredLimbMask(0)
		self:SetupThingStats()
		self:StripHeadcrabBodygroups()
		self:SetCollisionGroup(COLLISION_GROUP_NPC)
		self:SetBloodColor(BLOOD_COLOR_RED)
		-- Ensure clean compact doorway-friendly collision hull so Things glide smoothly through 48u HL2 doorways!
		local v = self.ThingVariant
		if v == "assimilator" or v == "palmer" or v == "splitface" or v == "norris" or v == "spitter" then
			self:SetCollisionBounds(Vector(-13, -13, 0), Vector(13, 13, 70))
		elseif v == "blair" then
			self:SetCollisionBounds(Vector(-15, -15, 0), Vector(15, 15, 72))
		elseif v == "amalgam" then
			self:SetCollisionBounds(Vector(-16, -16, 0), Vector(16, 16, 74))
		elseif v == "severed_limb" then
			self:SetCollisionBounds(Vector(-10, -10, 0), Vector(10, 10, 18))
		elseif v == "dog" then
			self:SetCollisionBounds(Vector(-14, -14, 0), Vector(14, 14, 42))
		end
		self.Enemy = IsValid(self.InitialEnemy) and self.InitialEnemy or nil
		self.NextMeleeTime = 0
		self.NextSpitTime = CurTime() + 3
		self.NextIdleSound = CurTime() + math.Rand(3, 7)
		self.LastPreySeenTime = CurTime()
		self.LastPosCheck = self:GetPos()
		self.StuckCounter = 0
		self.IsEvolving = false
		self.HasMutatedVisuals = false

		if self.ReviveHealthFrac then
			self:SetHealth(math.max(25, math.floor(self:GetMaxHealth() * self.ReviveHealthFrac)))
		end

		if self:GetIsTransformed() then
			self:ApplyServerMutationVisuals()
			if self.StartTransforming then
				self:StartTransformation(self.TransformDuration or 2.0)
			end
		end

		-- Create an invisible C++ npc_bullseye target synced just above our collision hull so Valve HL2 NPCs' WeaponLOSCondition() (MASK_SHOT) NEVER gets blocked by our own hull!
		self:CreateNPCTargetBullseye()

		-- Immediately alert nearby armed/unarmed witnesses when a revealed Thing spawns directly from the Spawnmenu
		if self:GetIsTransformed() then
			timer.Simple(0.08, function()
				if IsValid(self) and self:Health() > 0 and self:GetIsTransformed() and THE_THING.AlertWitnessesToThing then
					THE_THING.AlertWitnessesToThing(self, 1100)
				end
			end)
		end
	end
end

function ENT:GetBullseyeAnchorPos()
	local _, maxs = self:GetCollisionBounds()
	local topZ = math.Clamp((maxs and maxs.z or 72) + 4, 24, 96)
	return self:GetPos() + Vector(0, 0, topZ)
end

function ENT:CreateNPCTargetBullseye()
	if not SERVER then return end
	if IsValid(self.NPCTargetBullseye) then return end
	if self.StartsDocile and self.GetIsTransformed and not self:GetIsTransformed() then return end

	-- Unparented & Think-synced npc_bullseye placed right above our collision hull (with COLLISION_GROUP_DEBRIS):
	-- zero physical collision with NPCs/players, 100% unobstructed MASK_SHOT line-of-fire for ALL HL2 weapons, and bullets forward full damage to ThingParent!
	local be = ents.Create("npc_bullseye")
	if not IsValid(be) then return end
	be:SetPos(self:GetBullseyeAnchorPos())
	be:SetKeyValue("health", "999999")
	be:SetKeyValue("minangle", "360")
	be:SetKeyValue("mindist", "0")
	be:SetKeyValue("spawnflags", "0")
	be:Spawn()
	be:Activate()
	be:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
	be:SetNoDraw(true)
	be.ThingParent = self
	self.NPCTargetBullseye = be
end

function ENT:SyncNPCTargetBullseye()
	if not SERVER then return end
	if self:Health() <= 0 then
		if not self.HasDied then
			self:OnKilled(DamageInfo())
		end
		return
	end
	if IsValid(self.NPCTargetBullseye) then
		self.NPCTargetBullseye:SetPos(self:GetBullseyeAnchorPos())
	elseif not self.StartsDocile or (self.GetIsTransformed and self:GetIsTransformed()) then
		self:CreateNPCTargetBullseye()
	end
end

function ENT:Think()
	if SERVER then
		self:SyncNPCTargetBullseye()
		if not self.ThingVentCrawling and not self.HasDied and self:Health() > 0 then
			local now = CurTime()
			if now >= (self._NextSolidWallCheck or 0) then
				self._NextSolidWallCheck = now + 1.0
				self:CheckSolidWallTrap()
			end
		end
	end
end

-- Auto-eject if ever trapped StartSolid inside a brush wall/floor/lintel (e.g. post-pounce or prop push)
function ENT:CheckSolidWallTrap()
	if not SERVER or self.ThingVentCrawling or self.HasDied or self:Health() <= 0 then return false end
	if self.ThingVariant == "immobile" or self.ThingVariant == "trueform" then return false end
	local myPos = self:GetPos()
	local mins, maxs = self:GetCollisionBounds()
	local tr = util.TraceHull({
		start = myPos + Vector(0, 0, 2),
		endpos = myPos + Vector(0, 0, 2),
		mins = mins or Vector(-13, -13, 0),
		maxs = maxs or Vector(13, 13, 68),
		filter = { self, self.NPCTargetBullseye },
		mask = MASK_NPCSOLID_BRUSHONLY,
	})
	if tr.StartSolid then
		return self:UnstickFromAir()
	end
	return false
end

function ENT:RemoveNPCTargetBullseye()
	if IsValid(self.NPCTargetBullseye) then
		self.NPCTargetBullseye:Remove()
		self.NPCTargetBullseye = nil
	end
end

function ENT:OnRemove()
	if SERVER then
		self:RemoveNPCTargetBullseye()
		local partner = self.ActiveMergePartner
		self.ActiveMergePartner = nil
		if IsValid(partner) then
			partner.IsMergingOrSplitting = false
			partner.ActiveMergePartner = nil
			if partner.SetAnimState then partner:SetAnimState(0) end
			partner:SetNWInt("TheThing_AnimState", 0)
			if partner.SetMergeSplitEnd then partner:SetMergeSplitEnd(0) end
		end
	end
end

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.Assimilator
	self:SetModel(THE_THING.RandomFrom(THE_THING.Config.Models.AssimilatorFallback))
	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.SpitCooldown = stats.SpitCooldown
	self.loco:SetStepHeight(24)
	self.loco:SetJumpHeight(58)
	self.loco:SetDeathDropHeight(500)
	self.loco:SetAcceleration(650)
	self.loco:SetDeceleration(800)
end

-- Server-side grotesque bone stretching & fleshy submaterial patches (humanoid Assimilators only)
function ENT:ApplyServerMutationVisuals()
	if not SERVER or self.HasMutatedVisuals then return end
	self.HasMutatedVisuals = true

	-- Custom compiled non-humanoid models (Dog-Thing, Spider-Head, Severed Limb) carry their own bespoke textures & anatomy!
	local v = self.ThingVariant
	if v == "dog" or v == "spiderhead" or v == "severed_limb" or v == "bloodcrawler" or v == "immobile" then
		return
	end
	self:StripHeadcrabBodygroups()

	-- Apply fleshy patches to 1-2 submaterials while preserving recognizable victim clothing
	local mats = self:GetMaterials()
	if mats and #mats > 0 then
		self:SetSubMaterial(0, THE_THING.Config.Models.FleshMaterial)
		if #mats >= 3 then
			self:SetSubMaterial(math.random(1, #mats - 1), THE_THING.Config.Models.FleshMaterial)
		end
	end

	local boneTweaks = {
		["ValveBiped.Bip01_Head1"] = { scale = Vector(1.18, 1.32, 1.15), ang = Angle(14, -10, 16) },
		["ValveBiped.Bip01_Neck1"] = { scale = Vector(1.28, 0.88, 0.88), ang = Angle(12, 0, -10) },
		["ValveBiped.Bip01_Spine2"] = { scale = Vector(1.10, 1.18, 1.14), ang = Angle(10, 4, -6) },
		["ValveBiped.Bip01_L_UpperArm"] = { scale = Vector(1.16, 0.90, 0.90) },
		["ValveBiped.Bip01_R_UpperArm"] = { scale = Vector(1.18, 0.90, 0.90) },
		["ValveBiped.Bip01_L_Forearm"] = { scale = Vector(1.22, 0.86, 0.86) },
		["ValveBiped.Bip01_R_Forearm"] = { scale = Vector(1.24, 0.86, 0.86) },
		["ValveBiped.Bip01_L_Hand"] = { scale = Vector(1.32, 1.24, 1.24) },
		["ValveBiped.Bip01_R_Hand"] = { scale = Vector(1.35, 1.24, 1.24) },
	}

	for bName, data in pairs(boneTweaks) do
		local b = self:LookupBone(bName)
		if b and b >= 0 then
			self:ManipulateBoneScale(b, data.scale)
			if data.ang then self:ManipulateBoneAngles(b, data.ang) end
		end
	end
end

local ACTIVITY_FALLBACKS = {
	[ACT_WALK]        = { ACT_WALK, ACT_WALK_RIFLE, ACT_WALK_AIM_RIFLE, ACT_HL2MP_WALK },
	[ACT_RUN]         = { ACT_RUN, ACT_RUN_RIFLE, ACT_RUN_AIM_RIFLE, ACT_HL2MP_RUN, ACT_HL2MP_RUN_ZOMBIE },
	[ACT_WALK_CROUCH] = { ACT_WALK_CROUCH, ACT_WALK_CROUCH_RIFLE, ACT_RUN_CROUCH_RIFLE, ACT_HL2MP_WALK_CROUCH },
}

local MODEL_UNARMED_ACTS = {}
local function ResolveUnarmedActivity(ent, seqName)
	local mdl = string.lower(ent:GetModel() or "")
	local cache = MODEL_UNARMED_ACTS[mdl]
	if not cache then
		cache = {}
		MODEL_UNARMED_ACTS[mdl] = cache
	end
	local cached = cache[seqName]
	if cached ~= nil then
		return cached or nil
	end
	local seq = ent:LookupSequence(seqName)
	local actId = (seq and seq >= 0) and ent:GetSequenceActivity(seq) or -1
	if isnumber(actId) and actId > 0 then
		cache[seqName] = actId
		return actId
	end
	cache[seqName] = false
	return nil
end

local function TryStartAct(ent, cand)
	if not isnumber(cand) then return false end
	local seq = ent:SelectWeightedSequence(cand)
	if seq and seq >= 0 then
		if ent:GetActivity() ~= cand then
			ent:StartActivity(cand)
		end
		return true
	end
	return false
end

function ENT:PlaySafeActivity(preferredList)
	for _, act in ipairs(preferredList) do
		if act == ACT_IDLE then
			local idleUnarmed = ResolveUnarmedActivity(self, "Idle_Unarmed")
			if idleUnarmed and TryStartAct(self, idleUnarmed) then return true end
			if TryStartAct(self, ACT_IDLE) then return true end
		elseif act == ACT_WALK then
			if TryStartAct(self, ACT_WALK) then return true end
			local walkUnarmed = ResolveUnarmedActivity(self, "WalkUnarmed_all")
			if walkUnarmed and TryStartAct(self, walkUnarmed) then return true end
			for _, cand in ipairs({ ACT_WALK_RIFLE, ACT_WALK_AIM_RIFLE, ACT_HL2MP_WALK }) do
				if TryStartAct(self, cand) then return true end
			end
		else
			local candidates = ACTIVITY_FALLBACKS[act] or { act }
			for _, cand in ipairs(candidates) do
				if TryStartAct(self, cand) then return true end
			end
		end
	end
	if TryStartAct(self, ACT_WALK) then return true end
	local walkUnarmed = ResolveUnarmedActivity(self, "WalkUnarmed_all")
	if walkUnarmed and TryStartAct(self, walkUnarmed) then return true end
	for _, fb in ipairs({ ACT_WALK_RIFLE, ACT_RUN, ACT_RUN_RIFLE }) do
		if TryStartAct(self, fb) then return true end
	end
	local idleUnarmed = ResolveUnarmedActivity(self, "Idle_Unarmed")
	if idleUnarmed and TryStartAct(self, idleUnarmed) then return true end
	return TryStartAct(self, ACT_IDLE)
end

function ENT:IsValidPrey(ent)
	if not IsValid(ent) then return false end
	if ent == self then return false end
	if THE_THING.IsInfected(ent) then return false end
	if THE_THING.IsThingMonster(ent) then return false end

	if ent:IsPlayer() then
		local ignore = GetConVar("ai_ignoreplayers")
		if ignore and ignore:GetBool() then return false end
		if ent:IsFlagSet(FL_NOTARGET) then return false end
		if not ent:Alive() or ent:HasGodMode() then return false end
		return true
	end

	if ent:IsNPC() or ent:GetClass() == "npc_thing_husky" then
		if ent:Health() <= 0 then return false end
		if THE_THING.Config.NonInfectableClasses[ent:GetClass()] then return false end
		return true
	end

	return false
end

function ENT:BodyUpdate()
	local vel = self.loco and self.loco:GetVelocity() or vector_origin
	local spd = Vector(vel.x, vel.y, 0):Length()
	if self.SetPoseParameter then
		local maxS = math.max(1, self.RunSpeed or 280)
		self:SetPoseParameter("move_x", math.Clamp(spd / maxS, 0, 1))
	end
	if self.IsSneaking then
		self:SetPlaybackRate(math.Clamp(spd / math.max(1, self.WalkSpeed or 110), 0.55, 1.05))
	elseif spd > 15 then
		local ref = (spd > (self.WalkSpeed or 120) * 1.25) and (self.RunSpeed or 280) or (self.WalkSpeed or 120)
		self:SetPlaybackRate(math.Clamp(spd / math.max(1, ref), 0.65, 1.38))
	else
		self:SetPlaybackRate(1.0)
	end
	self:BodyMoveXY()
end

-- Record exact last-seen position & horizontal movement direction for non-cheating pursuit memory
function ENT:RememberPreySight(prey)
	if not IsValid(prey) then return end
	local now = CurTime()
	self.LastKnownPrey = prey
	self.LastKnownPreyPos = prey:GetPos()
	self.LastKnownPreyTime = now
	self.LastKnownPreyUntil = now + 18.0
	self.LastPreySeenTime = now
	local vel = prey.GetVelocity and prey:GetVelocity() or Vector(0, 0, 0)
	vel.z = 0
	if vel:LengthSqr() > (40 * 40) then
		self.LastKnownPreyDir = vel:GetNormalized()
	end
end

function ENT:BeginLastSeenPursuit()
	if self.LastKnownPreyPos and CurTime() < (self.LastKnownPreyUntil or 0) then
		self.InvestigatePos = self.LastKnownPreyPos
		self.InvestigateUntil = self.LastKnownPreyUntil
		self.InvestigateType = "last_seen"
		self.InvestigatePeeked = false
		return true
	end
	return false
end

function ENT:FindNearestPrey(maxRange)
	maxRange = maxRange or 1800
	local myPos = self:GetPos()
	local myEye = myPos + Vector(0, 0, 52)
	local bestSeen, bestSeenDistSq = nil, maxRange * maxRange
	local bestClose, bestCloseDistSq = nil, 105 * 105

	local function consider(cand)
		if not self:IsValidPrey(cand) then return end
		local dSqr = myPos:DistToSqr(cand:GetPos())
		if dSqr >= bestSeenDistSq and dSqr >= bestCloseDistSq then return end

		local targetEye = cand.EyePos and cand:EyePos() or cand:WorldSpaceCenter()
		local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(myEye, targetEye, { self, cand, self.NPCTargetBullseye }) or false
		if canSee and dSqr < bestSeenDistSq then
			bestSeenDistSq = dSqr
			bestSeen = cand
		elseif dSqr < bestCloseDistSq and (not cand:IsPlayer() or not cand:Crouching()) then
			-- Only ultra-close bump/footstep awareness if moving on the other side of a corner (never through closed doors!)
			local trDoor = util.TraceLine({
				start = myEye,
				endpos = targetEye,
				filter = { self, cand, self.NPCTargetBullseye },
				mask = MASK_SOLID,
			})
			local blockedByDoor = trDoor.Hit and IsValid(trDoor.Entity) and (
				trDoor.Entity:GetClass() == "prop_door_rotating"
				or trDoor.Entity:GetClass() == "func_door"
				or trDoor.Entity:GetClass() == "func_door_rotating"
			)
			if not blockedByDoor and not trDoor.HitWorld then
				bestCloseDistSq = dSqr
				bestClose = cand
			end
		end
	end

	for _, ply in ipairs(player.GetAll()) do
		consider(ply)
	end

	for _, ent in ipairs(ents.FindInSphere(myPos, maxRange)) do
		if (ent:IsNPC() or ent:GetClass() == "npc_thing_husky") then
			consider(ent)
		end
	end

	-- STRICT line-of-sight: Things NEVER see prey through walls or closed doors!
	if IsValid(bestSeen) then
		self:RememberPreySight(bestSeen)
		return bestSeen
	end
	return bestClose
end

-- Dynamically re-evaluate self.Enemy so Things switch to closer visible prey and drop targets lost behind closed doors after brief memory!
function ENT:RefreshPreyTarget(maxRange)
	maxRange = maxRange or 1800
	local myPos = self:GetPos()
	local myEye = myPos + Vector(0, 0, 52)
	local best = self:FindNearestPrey(maxRange)

	if IsValid(best) then
		if not IsValid(self.Enemy) or not self:IsValidPrey(self.Enemy) then
			self.Enemy = best
			return self.Enemy
		end
		if best == self.Enemy then return self.Enemy end

		local curDistSq = myPos:DistToSqr(self.Enemy:GetPos())
		local bestDistSq = myPos:DistToSqr(best:GetPos())
		local curEye = self.Enemy.EyePos and self.Enemy:EyePos() or self.Enemy:WorldSpaceCenter()
		local canSeeCur = THE_THING.HasClearSight and THE_THING.HasClearSight(myEye, curEye, { self, self.Enemy, self.NPCTargetBullseye }) or false

		if (not canSeeCur) or (bestDistSq < curDistSq * 0.55) or (bestDistSq < (260 * 260) and curDistSq > (320 * 320)) then
			self.Enemy = best
		end
		return self.Enemy
	end

	-- Lost sight of current enemy: rush to exact last-seen position (never leak live hidden position behind walls!)
	if IsValid(self.Enemy) then
		self:BeginLastSeenPursuit()
		self.Enemy = nil
		self.IsSneaking = false
		self:SetNWBool("TheThing_Sneaking", false)
	end
	return nil
end

-- Find nearest unburned dead corpse to devour for Biomass/HP or reanimate into a new Thing
function ENT:FindNearestEdibleCorpse(maxRange)
	if not THE_THING.CVars.CorpseFeeding:GetBool() then return nil end
	if not THE_THING.EdibleCorpses then return nil end
	maxRange = maxRange or 650
	local myPos = self:GetPos()
	local best, bestDistSqr = nil, maxRange * maxRange
	for rag, rec in pairs(THE_THING.EdibleCorpses) do
		if not IsValid(rag) or rec.burned or rag:IsOnFire() then
			THE_THING.EdibleCorpses[rag] = nil
		else
			local dSqr = myPos:DistToSqr(rag:WorldSpaceCenter())
			if dSqr < bestDistSqr then
				bestDistSqr = dSqr
				best = rag
			end
		end
	end
	return best
end

-- Walk to an unburned corpse and channel a gruesome 5.0s assimilation / revival sequence (matching silent assimilation speed)
function ENT:FeedOnCorpse(rag)
	if not IsValid(rag) then return end
	self:PlaySafeActivity({ ACT_WALK, ACT_RUN })
	self.loco:SetDesiredSpeed(self.WalkSpeed or 130)

	local useNav = navmesh and navmesh.IsLoaded and navmesh.IsLoaded()
	local path = useNav and Path("Follow") or nil
	local nextRecompute = 0
	local deadline = CurTime() + 7.5

	while IsValid(self) and IsValid(rag) and CurTime() < deadline do
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			return
		end
		if rag:IsOnFire() or not THE_THING.EdibleCorpses[rag] then return end
		-- Abort feeding if active prey gets close!
		local closePrey = self:FindNearestPrey(340)
		if IsValid(closePrey) then
			self.Enemy = closePrey
			return
		end

		local goal = rag:WorldSpaceCenter()
		if self:GetPos():DistToSqr(goal) <= (78 * 78) then
			-- Channel 5.0s movie-like tendril wrap / assimilation (revives non-Thing corpse or consumes for +1 Biomass!)
			self.loco:SetDesiredSpeed(0)
			self.loco:FaceTowards(goal)
			self:PlaySafeActivity({ ACT_MELEE_ATTACK1, ACT_IDLE })
			net.Start("TheThing_SilentAssimilateFX")
				net.WriteEntity(self)
				net.WriteEntity(rag)
				net.WriteUInt(1, 2)
				net.WriteFloat(5.0)
			net.Broadcast()
			local feedEnd = CurTime() + 5.0
			local nextBurst = 0
			while IsValid(self) and IsValid(rag) and CurTime() < feedEnd do
				if rag:IsOnFire() or not THE_THING.EdibleCorpses[rag] then return end
				local closeP = self:FindNearestPrey(260)
				if IsValid(closeP) then
					self.Enemy = closeP
					return
				end
				if CurTime() >= nextBurst then
					nextBurst = CurTime() + 0.9
					THE_THING.SpawnBloodBurst(rag:WorldSpaceCenter(), 3, 0.85)
					local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
					if snd then self:EmitSound(snd, 76, math.random(76, 102), 0.8) end
				end
				coroutine.yield()
			end
			if IsValid(self) and IsValid(rag) then
				THE_THING.ProcessCorpseFeed(self, rag)
			end
			return
		end

		if useNav and path then
			if CurTime() >= nextRecompute then
				path:SetMinLookAheadDistance(36)
				path:SetGoalTolerance(52)
				path:Compute(self, goal)
				nextRecompute = CurTime() + 0.6
			end
			if path:IsValid() then
				path:Update(self)
			else
				local steer = self:ComputeSteerPoint(goal)
				self.loco:Approach(steer, 1)
				self.loco:FaceTowards(steer)
			end
		else
			local steer = self:ComputeSteerPoint(goal)
			self.loco:Approach(steer, 1)
			self.loco:FaceTowards(steer)
		end

		if self:CheckMidAirFreeze() or self.loco:IsStuck() then
			self:RecoverFromStuck()
			return
		end
		coroutine.yield()
	end
end

-- Shove/punt lightweight physics props (chairs, crates, barrels) blocking our path so furniture never traps a Thing!
function ENT:PuntBlockingProps(forwardDir)
	local myPos = self:GetPos()
	local punted = false
	for _, prop in ipairs(ents.FindInSphere(myPos + (forwardDir or self:GetForward()) * 34, 52)) do
		if IsValid(prop) and prop:GetClass() == "prop_physics" then
			local phys = prop:GetPhysicsObject()
			if IsValid(phys) and phys:IsMotionEnabled() then
				local away = (prop:WorldSpaceCenter() - myPos)
				away.z = 0
				if away:LengthSqr() < 1 then away = forwardDir or self:GetForward() else away:Normalize() end
				phys:Wake()
				phys:ApplyForceCenter((away * 360 + Vector(0, 0, 140)) * math.Clamp(phys:GetMass(), 15, 120))
				punted = true
			end
		end
	end
	return punted
end

-- Fast displacement-based stuck detector (catches doorway jamb / corner micro-wedging in 0.65s instead of waiting 4s for loco:IsStuck!)
function ENT:CheckProgressStuck(goalPos)
	local now = CurTime()
	local myPos = self:GetPos()
	if not self._progCheckTime then
		self._progCheckTime = now + 0.65
		self._progCheckPos = myPos
		self._consecStucks = 0
		return false
	end
	if now < self._progCheckTime then return false end

	local movedSq = Vector(myPos.x - self._progCheckPos.x, myPos.y - self._progCheckPos.y, 0):LengthSqr()
	self._progCheckTime = now + 0.65
	self._progCheckPos = myPos

	if movedSq < (18 * 18) then
		self._consecStucks = (self._consecStucks or 0) + 1
		return true
	end
	self._consecStucks = 0
	return false
end

-- Compute obstacle-avoiding waypoint using a 5-ray TraceHull doorway/corridor fan + prop shoving!
function ENT:ComputeSteerPoint(goalPos)
	local myPos = self:GetPos()
	local flatDir = goalPos - myPos
	flatDir.z = 0
	local dist = flatDir:Length()
	if dist < 1 then return goalPos end
	flatDir = flatDir / dist

	local start = myPos + Vector(0, 0, 26)
	local probeDist = math.min(dist, 96)
	local hullMins, hullMaxs = Vector(-13, -13, 0), Vector(13, 13, 38)

	local trMid = util.TraceHull({
		start = start,
		endpos = start + flatDir * probeDist,
		mins = hullMins,
		maxs = hullMaxs,
		filter = { self, self.NPCTargetBullseye },
		mask = MASK_NPCSOLID,
	})

	if not trMid.Hit then
		return goalPos
	end

	-- Shove aside blocking chairs/crates/barrels immediately!
	if IsValid(trMid.Entity) and trMid.Entity:GetClass() == "prop_physics" then
		self:PuntBlockingProps(flatDir)
		return goalPos
	end

	-- 5-angle fan TraceHull to locate the clearest open doorway or corridor slot
	local bestDir = nil
	local bestFrac = trMid.Fraction
	local baseAng = flatDir:Angle()
	for _, yawOff in ipairs({ 26, -26, 54, -54, 84, -84 }) do
		local tryDir = Angle(0, baseAng.y + yawOff, 0):Forward()
		local tr = util.TraceHull({
			start = start,
			endpos = start + tryDir * 128,
			mins = hullMins,
			maxs = hullMaxs,
			filter = { self, self.NPCTargetBullseye },
			mask = MASK_NPCSOLID,
		})
		if tr.Fraction > bestFrac + 0.08 then
			bestFrac = tr.Fraction
			bestDir = tryDir
			if tr.Fraction >= 0.98 then break end
		end
	end

	if bestDir then
		return myPos + bestDir * 145
	end

	-- Fallback: navigate cleanly toward nearest unobstructed NavMesh area center
	if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
		local area = navmesh.GetNearestNavArea(myPos, false, 220, false, true)
		if IsValid(area) then
			return area:GetCenter()
		end
	end

	local leftDir = Vector(-flatDir.y, flatDir.x, 0)
	return myPos + leftDir * 120
end

-- Find a clear floor spot and drop back down if wedged mid-air in a doorway lintel or corner
function ENT:UnstickFromAir()
	local myPos = self:GetPos()
	local mins, maxs = Vector(-16, -16, 2), Vector(16, 16, 72)

	-- 1. Prefer the nearest valid NavMesh area center if available
	if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
		local area = navmesh.GetNearestNavArea(myPos, false, 260, false, true)
		if IsValid(area) then
			local cand = area:GetClosestPointOnArea(myPos)
			local trCheck = util.TraceHull({
				start = cand + Vector(0, 0, 8),
				endpos = cand + Vector(0, 0, 8),
				mins = mins,
				maxs = maxs,
				filter = self,
				mask = MASK_NPCSOLID_BRUSHONLY,
			})
			if not trCheck.StartSolid then
				self:SetPos(cand + Vector(0, 0, 2))
				self.loco:SetVelocity(Vector(0, 0, 0))
				self.loco:ClearStuck()
				return true
			end
		end
	end

	-- 2. Radial floor-trace fallback (tries straight down first, then nudged away from walls)
	local offsets = {
		Vector(0, 0, 0),
		Vector(36, 0, 0), Vector(-36, 0, 0),
		Vector(0, 36, 0), Vector(0, -36, 0),
		Vector(36, 36, 0), Vector(-36, -36, 0),
		Vector(36, -36, 0), Vector(-36, 36, 0),
	}
	for _, off in ipairs(offsets) do
		local probe = myPos + off
		local trDown = util.TraceHull({
			start = Vector(probe.x, probe.y, myPos.z),
			endpos = Vector(probe.x, probe.y, myPos.z - 160),
			mins = Vector(-15, -15, 0),
			maxs = Vector(15, 15, 16),
			filter = self,
			mask = MASK_NPCSOLID_BRUSHONLY,
		})
		if trDown.Hit and not trDown.StartSolid then
			local cand = trDown.HitPos + Vector(0, 0, 2)
			local trFit = util.TraceHull({
				start = cand,
				endpos = cand,
				mins = mins,
				maxs = maxs,
				filter = self,
				mask = MASK_NPCSOLID_BRUSHONLY,
			})
			if not trFit.StartSolid then
				self:SetPos(cand)
				self.loco:SetVelocity(Vector(0, 0, 0))
				self.loco:ClearStuck()
				return true
			end
		end
	end

	return false
end

-- Check whether NextBot is frozen mid-air (e.g. wedged in a doorway corner) and immediately recover
function ENT:CheckMidAirFreeze()
	if not self.loco:IsOnGround() and self.loco:GetVelocity():LengthSqr() < 25 then
		self._airFreezeStart = self._airFreezeStart or CurTime()
		if CurTime() - self._airFreezeStart > 0.45 then
			self._airFreezeStart = nil
			self:UnstickFromAir()
			return true
		end
	else
		self._airFreezeStart = nil
	end
	return false
end

-- Smart Doorway / Prop / Corner Unstick Recovery (never wedges permanently in 48u doorways or room corners!)
function ENT:RecoverFromStuck(goalPos)
	local myPos = self:GetPos()
	self.loco:ClearStuck()

	-- 1. If wedged off the ground, drop cleanly onto a clear floor spot first
	if not self.loco:IsOnGround() then
		if self:UnstickFromAir() then
			return
		end
	end

	-- 2. If a barricade or closed/wedging door is right next to us, breach or smash it immediately!
	local bar = self:FindBlockingBarricade(96)
	if IsValid(bar) then
		self:BreachBarricade(bar)
		return
	end
	local door = self:FindBlockingDoor(96, goalPos)
	if IsValid(door) then
		self:SmashDoor(door)
		return
	end
	-- Also smash any open swinging prop_door_rotating leaf wedging us in a doorway!
	for _, d in ipairs(ents.FindInSphere(myPos + Vector(0, 0, 36), 64)) do
		if IsValid(d) and d:GetClass() == "prop_door_rotating" and THE_THING.IsBreakableDoor and THE_THING.IsBreakableDoor(d) then
			if self.ThingVariant ~= "spiderhead" and self.ThingVariant ~= "bloodcrawler" then
				THE_THING.DamageAndBreakDoor(d, self, 120, (d:WorldSpaceCenter() - myPos):GetNormalized())
				return
			end
		end
	end

	-- 3. Punt blocking chairs/crates/barrels out of the way!
	if self:PuntBlockingProps(goalPos and (goalPos - myPos):GetNormalized() or self:GetForward()) then
		return
	end

	-- 4. Center cleanly onto the nearest unobstructed NavMesh area centerline (fixes doorway jamb catches!)
	if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
		local area = navmesh.GetNearestNavArea(myPos, false, 240, false, true)
		if IsValid(area) then
			local center = area:GetCenter()
			local toCenter = center - myPos
			toCenter.z = 0
			if toCenter:LengthSqr() > 64 then
				local stepDist = ((self._consecStucks or 0) >= 2) and math.min(toCenter:Length(), 36) or math.min(toCenter:Length(), 18)
				local stepPos = myPos + toCenter:GetNormalized() * stepDist
				local trFit = util.TraceHull({
					start = stepPos + Vector(0, 0, 4),
					endpos = stepPos + Vector(0, 0, 4),
					mins = Vector(-13, -13, 0),
					maxs = Vector(13, 13, 68),
					filter = { self, self.NPCTargetBullseye },
					mask = MASK_NPCSOLID_BRUSHONLY,
				})
				if not trFit.StartSolid and not trFit.Hit then
					self:SetPos(stepPos)
					self.loco:Approach(center, 1)
					self.loco:FaceTowards(center)
					return
				end
			end
		end
	end

	-- 5. Fallback lateral slide away from overlapping NPCs/walls
	local escapeDir = Vector(math.Rand(-1, 1), math.Rand(-1, 1), 0)
	if escapeDir:LengthSqr() < 0.01 then escapeDir = Vector(1, 0, 0) end
	escapeDir:Normalize()
	for _, other in ipairs(ents.FindInSphere(myPos, 56)) do
		if other ~= self and IsValid(other) and (other:IsNPC() or other:IsNextBot()) then
			local away = myPos - other:GetPos()
			away.z = 0
			if away:LengthSqr() > 1 then
				escapeDir = away:GetNormalized()
				break
			end
		end
	end
	self.loco:Approach(myPos + escapeDir * 140, 1)
	self.loco:FaceTowards(myPos + escapeDir * 140)
end

-- Find any barricaded door/window directly blocking the Thing's path
function ENT:FindBlockingBarricade(maxDist)
	maxDist = maxDist or 96
	local myPos = self:GetPos()
	local nearest, bestDistSq = nil, maxDist * maxDist
	for _, bar in ipairs(ents.FindByClass("ent_thing_barricade")) do
		if IsValid(bar) and not bar.IsBroken then
			local dSq = myPos:DistToSqr(bar:GetPos())
			if dSq < bestDistSq then
				bestDistSq = dSq
				nearest = bar
			end
		end
	end
	return nearest
end

-- Timed Barricade Breaching Animation (20s for Door Barricades, 8s for Window Barricades; easily canceled on threat/damage!)
function ENT:BreachBarricade(bar)
	if not IsValid(self) or not IsValid(bar) or bar.IsBroken then return false end
	self.loco:SetDesiredSpeed(0)
	local startHP = self:Health()
	local nextAnim = 0

	while IsValid(self) and IsValid(bar) and not bar.IsBroken do
		-- Easily cancel breach if burned, damaged heavily, or an open closer prey appears on our side!
		if self:IsOnFire() or (startHP - self:Health()) >= 18 then
			bar:ClearBreacher(self)
			return false
		end
		if IsValid(self.Enemy) and self:IsValidPrey(self.Enemy) and self:GetPos():Distance(self.Enemy:GetPos()) < (self.MeleeRange or 82) then
			local trOpen = util.TraceLine({
				start = self:WorldSpaceCenter(),
				endpos = self.Enemy:WorldSpaceCenter(),
				filter = { self, self.Enemy },
				mask = MASK_SOLID,
			})
			if not trOpen.Hit or trOpen.Entity ~= bar then
				bar:ClearBreacher(self)
				return false
			end
		end

		self.loco:FaceTowards(bar:GetPos())
		if CurTime() >= nextAnim then
			nextAnim = CurTime() + 0.95
			if self:SelectWeightedSequence(ACT_MELEE_ATTACK1) >= 0 then
				self:RestartGesture(ACT_MELEE_ATTACK1)
			else
				self:PlaySafeActivity({ ACT_MELEE_ATTACK1, ACT_IDLE_ANGRY, ACT_IDLE })
			end
		end

		if bar:AddBreachWork(self, 0.12) then
			return true
		end
		coroutine.wait(0.12)
	end

	if IsValid(bar) then bar:ClearBreacher(self) end
	return false
end

-- Find a closed unbarricaded door directly blocking our path (larger humanoid/apex Things smash doors off their hinges!)
function ENT:FindBlockingDoor(maxDist, targetPos)
	if self.ThingVariant == "spiderhead" or self.ThingVariant == "bloodcrawler" then return nil end
	maxDist = maxDist or 86
	local myPos = self:GetPos()
	local flatDir = targetPos and (Vector(targetPos.x - myPos.x, targetPos.y - myPos.y, 0)) or self:GetForward()
	flatDir.z = 0
	if flatDir:LengthSqr() < 1 then flatDir = self:GetForward(); flatDir.z = 0 end
	flatDir:Normalize()

	-- 1. Direct forward trace at chest height (+42)
	local tr = util.TraceLine({
		start = myPos + Vector(0, 0, 42),
		endpos = myPos + Vector(0, 0, 42) + flatDir * maxDist,
		filter = { self, self.NPCTargetBullseye },
		mask = MASK_SOLID,
	})
	if tr.Hit and IsValid(tr.Entity) and THE_THING.IsBreakableDoor and THE_THING.IsBreakableDoor(tr.Entity) then
		if THE_THING.IsDoorClosed(tr.Entity) and not (IsValid(tr.Entity.ThingBarricade) and not tr.Entity.ThingBarricade.IsBroken) then
			return tr.Entity
		end
	end

	-- 2. Close proximity check in front hemisphere (catches doorway jamb angles)
	for _, ent in ipairs(ents.FindInSphere(myPos + flatDir * 36, 56)) do
		if IsValid(ent) and THE_THING.IsBreakableDoor and THE_THING.IsBreakableDoor(ent) then
			if THE_THING.IsDoorClosed(ent) and not (IsValid(ent.ThingBarricade) and not ent.ThingBarricade.IsBroken) then
				return ent
			end
		end
	end
	return nil
end

-- Violently slam and smash a closed door off its hinges!
function ENT:SmashDoor(door)
	if not IsValid(self) or not IsValid(door) or not THE_THING.IsBreakableDoor(door) then return false end
	if IsValid(door.ThingBarricade) and not door.ThingBarricade.IsBroken then
		return self:BreachBarricade(door.ThingBarricade)
	end

	self.loco:SetDesiredSpeed(0)
	local smashDamage = math.max(32, math.Round((self.MeleeDamage or 28) * 1.25))
	local startHP = self:Health()

	while IsValid(self) and self:Health() > 0 and IsValid(door) and THE_THING.IsBreakableDoor(door) and THE_THING.IsDoorClosed(door) do
		if self:IsOnFire() or (startHP - self:Health()) >= 30 then
			return false
		end
		if IsValid(door.ThingBarricade) and not door.ThingBarricade.IsBroken then
			return self:BreachBarricade(door.ThingBarricade)
		end

		local dPos = door:WorldSpaceCenter()
		if self:GetPos():DistToSqr(Vector(dPos.x, dPos.y, self:GetPos().z)) > (110 * 110) then
			return false
		end

		self.loco:FaceTowards(dPos)
		if self:SelectWeightedSequence(ACT_MELEE_ATTACK1) >= 0 then
			self:RestartGesture(ACT_MELEE_ATTACK1)
		else
			self:PlaySafeActivity({ ACT_MELEE_ATTACK1, ACT_IDLE_ANGRY, ACT_IDLE })
		end

		local dir = (dPos - self:GetPos())
		dir.z = 0
		if dir:LengthSqr() > 1 then dir:Normalize() else dir = self:GetForward() end

		local broke = THE_THING.DamageAndBreakDoor(door, self, smashDamage, dir)
		if broke then
			local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
			if roar then self:EmitSound(roar, 95, math.random(86, 108), 0.95) end
			return true
		end
		coroutine.wait(0.68)
	end
	return false
end

-- Compute a lateral steering vector pushing the Thing away from nearby ground fire patches (ent_thing_fire_patch / env_fire)
function ENT:GetFireAvoidanceOffset(goalPos)
	local myPos = self:GetPos()
	local repel = Vector(0, 0, 0)
	local danger = false

	for _, cls in ipairs({ "ent_thing_fire_patch", "env_fire" }) do
		for _, fire in ipairs(ents.FindByClass(cls)) do
			if IsValid(fire) then
				local fPos = fire:GetPos()
				local d = myPos:Distance(fPos)
				if d < 145 then
					danger = true
					local away = myPos - fPos
					away.z = 0
					if away:LengthSqr() < 1 then away = VectorRand(); away.z = 0 end
					away:Normalize()
					-- Add tangential sidestep so Thing curves smoothly around fire rather than stalling
					local side = Vector(-away.y, away.x, 0)
					if goalPos then
						local toGoal = (goalPos - myPos)
						toGoal.z = 0
						if side:Dot(toGoal) < 0 then side = -side end
					end
					local weight = math.Clamp((145 - d) / 145, 0.25, 1.0)
					repel = repel + (away * 110 + side * 125) * weight
				end
			end
		end
	end

	return danger, repel
end

-- Fire Panic: when set on fire, active Things shriek, flail, and briefly break off pursuit to flee the flames!
-- Apex Bosses (Blair & Amalgam) shrug off fire panic much faster so flamethrowers can't permanently stun-lock them.
function ENT:RunFirePanicIfBurning()
	if not self:IsOnFire() then return false end
	if CurTime() < (self.NextFirePanicTime or 0) then return false end

	local isApex = (self.ThingVariant == "blair" or self.ThingVariant == "amalgam")
	self.NextFirePanicTime = CurTime() + (isApex and 9.0 or 5.2)
	local panicEnd = CurTime() + (isApex and math.Rand(0.65, 0.95) or math.Rand(1.6, 2.3))

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.PainFire)
	if snd then self:EmitSound(snd, 96, math.random(102, 128), 1.0) end
	self:PlaySafeActivity({ ACT_FLINCH_PHYSICS, ACT_RUN, ACT_WALK })

	local fleeDir = VectorRand()
	fleeDir.z = 0
	if IsValid(self.Enemy) then
		fleeDir = self:GetPos() - self.Enemy:GetPos()
		fleeDir.z = 0
	end
	if fleeDir:LengthSqr() < 1 then fleeDir = Vector(1, 0, 0) end
	fleeDir:Normalize()

	self.loco:SetDesiredSpeed((self.RunSpeed or 280) * 1.12)
	while IsValid(self) and self:Health() > 0 and self:IsOnFire() and CurTime() < panicEnd do
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			return false
		end
		-- Zigzag wildly away from flames/attacker while screaming
		local jitter = Vector(math.sin(CurTime() * 11) * 0.45, math.cos(CurTime() * 9) * 0.45, 0)
		local goal = self:GetPos() + (fleeDir + jitter):GetNormalized() * 180
		local steer = self:ComputeSteerPoint(goal)
		self.loco:Approach(steer, 1)
		self.loco:FaceTowards(steer)
		if self.loco:IsStuck() then
			fleeDir = Vector(-fleeDir.y, fleeDir.x, 0)
			self:RecoverFromStuck()
		end
		coroutine.yield()
	end
	return true
end

-- Detect and smash/leap through breakable windows between Thing and its target!
function ENT:TryBreakAndLeapWindow(target, knownWin)
	if not IsValid(target) or self.WalkSpeed == 0 then return false end
	if CurTime() < (self.NextWindowCheck or 0) then return false end
	self.NextWindowCheck = CurTime() + 0.25

	local myPos = self:GetPos()
	local targetPos = target:GetPos()
	local flatDir = Vector(targetPos.x - myPos.x, targetPos.y - myPos.y, 0)
	if flatDir:LengthSqr() < 16 then return false end
	flatDir:Normalize()

	local win = nil
	if IsValid(knownWin) and myPos:Distance(knownWin:WorldSpaceCenter()) < 135 then
		win = knownWin
	else
		-- Trace at BOTH window-center height (+76) AND chest height (+54) so we never miss above-sill glass panes!
		for _, zOff in ipairs({ 76, 54 }) do
			local tr = util.TraceLine({
				start = myPos + Vector(0, 0, zOff),
				endpos = myPos + Vector(0, 0, zOff) + flatDir * 125,
				filter = { self, target },
				mask = MASK_SOLID,
			})
			if tr.Hit and IsValid(tr.Entity) then
				local cls = tr.Entity:GetClass()
				if cls == "func_breakable" or cls == "func_breakable_surf" then
					win = tr.Entity
					break
				end
			end
		end
	end

	if not IsValid(win) then
		-- Also vault cleanly through ALREADY-BROKEN / EMPTY window sills (low waist wall at z+24, clear opening above at z+56..118)!
		local trLow = util.TraceLine({
			start = myPos + Vector(0, 0, 24),
			endpos = myPos + Vector(0, 0, 24) + flatDir * 68,
			filter = { self, target },
			mask = MASK_SOLID_BRUSHONLY,
		})
		if trLow.Hit then
			-- Check if an empty window opening is nailed shut by a Window Barricade
			local trBar = util.TraceLine({
				start = myPos + Vector(0, 0, 76),
				endpos = myPos + Vector(0, 0, 76) + flatDir * 85,
				filter = { self, target },
				mask = MASK_SOLID,
			})
			if trBar.Hit and IsValid(trBar.Entity) and trBar.Entity:GetClass() == "ent_thing_barricade" and not trBar.Entity.IsBroken then
				self:BreachBarricade(trBar.Entity)
				return true
			end

			-- Verify the upper window frame (crouched vault clearance: 50 units tall at z+50..104) is genuinely open all the way across the wall!
			local sillStart = Vector(trLow.HitPos.x, trLow.HitPos.y, myPos.z + 50) - flatDir * 12
			local sillEnd = Vector(trLow.HitPos.x, trLow.HitPos.y, myPos.z + 50) + flatDir * 56
			local trClear = util.TraceHull({
				start = sillStart,
				endpos = sillEnd,
				mins = Vector(-13, -13, 0),
				maxs = Vector(13, 13, 50),
				filter = { self, target },
				mask = MASK_NPCSOLID_BRUSHONLY,
			})
			if not trClear.Hit and not trClear.StartSolid then
				-- Confirm there is floor on the far side (not a void cliff)
				local trFarFloor = util.TraceLine({
					start = sillEnd,
					endpos = sillEnd - Vector(0, 0, 140),
					filter = self,
					mask = MASK_SOLID_BRUSHONLY,
				})
				if trFarFloor.Hit then
					self.loco:FaceTowards(targetPos)
					self:SetPos(sillEnd)
					if self.loco:IsOnGround() then self.loco:Jump() end
					self.loco:SetVelocity(flatDir * 350 + Vector(0, 0, 200))
					local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
					if snd then self:EmitSound(snd, 84, math.random(95, 118), 0.85) end
					self.NextWindowCheck = CurTime() + 1.2
					return true
				end
			end
		end
		return false
	end

	-- If window is barricaded, perform the timed 8-second Window Barricade breach animation first!
	if IsValid(win.ThingBarricade) and not win.ThingBarricade.IsBroken then
		self:BreachBarricade(win.ThingBarricade)
		return true
	end

	-- Unbarricaded glass window -> SHATTER this pane (and adjacent mullion pane if double-wide) & VAULT straight through!
	local winCenter = win:WorldSpaceCenter()
	local wMins, wMaxs = win:WorldSpaceAABB()
	local sillZ = wMins.z or (myPos.z + 46)

	for _, other in ipairs(ents.FindInSphere(winCenter, 96)) do
		if IsValid(other) then
			local ocls = other:GetClass()
			if ocls == "func_breakable" or ocls == "func_breakable_surf" then
				if not (IsValid(other.ThingBarricade) and not other.ThingBarricade.IsBroken) then
					other:Fire("Break", "", 0)
				end
			end
		end
	end

	self:EmitSound("physics/glass/glass_sheet_break" .. math.random(1, 3) .. ".wav", 98, math.random(90, 108), 1.0)
	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
	if roar then self:EmitSound(roar, 95, math.random(94, 114), 0.95) end
	THE_THING.SpawnBloodBurst(winCenter, 5, 1.0)

	-- Vault smoothly over the window sill straight into the room on the far side!
	local vaultDir = Vector(winCenter.x - myPos.x, winCenter.y - myPos.y, 0)
	if vaultDir:LengthSqr() < 4 then vaultDir = flatDir else vaultDir:Normalize() end

	self.loco:FaceTowards(targetPos)
	local liftZ = math.max(myPos.z + 12, sillZ + 4)
	-- Check clearance through window frame and vault across the sill!
	local farPos = Vector(winCenter.x, winCenter.y, liftZ) + vaultDir * 44
	local trFar = util.TraceHull({
		start = Vector(winCenter.x, winCenter.y, liftZ),
		endpos = farPos,
		mins = Vector(-15, -15, 0),
		maxs = Vector(15, 15, 68),
		filter = { self, win },
		mask = MASK_NPCSOLID_BRUSHONLY,
	})
	if not trFar.StartSolid then
		self:SetPos(trFar.Hit and (trFar.HitPos - vaultDir * 10) or farPos)
	end
	if self.loco:IsOnGround() then
		self.loco:Jump()
	end
	self.loco:SetVelocity(vaultDir * 360 + Vector(0, 0, 220))
	self.NextWindowCheck = CurTime() + 1.4
	return true
end

-- Hybrid pursuit step with Sneak-Stalk & Ambush Leap + full NavMesh Path("Follow")!
function ENT:ChaseStep(target, runSpeed, stopDist)
	if not IsValid(self) or not IsValid(target) then return "lost" end

	-- Decide whether to stalk/sneak up on an unaware prey facing away (180..520u)!
	local initDist = self:GetPos():Distance(target:GetPos())
	local toMe = (self:GetPos() - target:GetPos()); toMe.z = 0
	if toMe:LengthSqr() > 1 then toMe:Normalize() end
	local tFwd = target.GetForward and target:GetForward() or Vector(1, 0, 0); tFwd.z = 0
	if tFwd:LengthSqr() > 1 then tFwd:Normalize() end
	local preyUnaware = (tFwd:Dot(toMe) < -0.15) and (not self.LastDamagedTime or (CurTime() - self.LastDamagedTime) > 5.0)
	if not self.IsSneaking and self.ThingVariant ~= "blair" and initDist > 195 and initDist < 540 and preyUnaware and math.Rand(0, 1) < 0.45 then
		self.IsSneaking = true
		self:SetNWBool("TheThing_Sneaking", true)
	elseif not preyUnaware and self.IsSneaking then
		self.IsSneaking = false
		self:SetNWBool("TheThing_Sneaking", false)
	end

	self.loco:SetDesiredSpeed(self.IsSneaking and math.max(70, (self.WalkSpeed or 115) * 0.90) or runSpeed)

	local useNav = navmesh and navmesh.IsLoaded and navmesh.IsLoaded()
	local path = useNav and Path("Follow") or nil
	local nextRecompute = 0
	local nextTargetRefresh = CurTime() + 1.0
	local nextSightCheck = 0
	local startTime = CurTime()

	while IsValid(self) and IsValid(target) and self:IsValidPrey(target) do
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			return "ai_disabled"
		end
		if self.IsEvolving then return "evolving" end
		if self:RunFirePanicIfBurning() then return "recheck" end

		local myPos = self:GetPos()
		local targetPos = target:GetPos()
		local dist = myPos:Distance(targetPos)

		-- Continuous 0.15s line-of-sight memory check: record exact last-seen pos & stop wall-tracking when broken!
		if CurTime() >= nextSightCheck then
			nextSightCheck = CurTime() + 0.15
			local myEye = myPos + Vector(0, 0, 52)
			local targetEye = target.EyePos and target:EyePos() or target:WorldSpaceCenter()
			local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(myEye, targetEye, { self, target, self.NPCTargetBullseye }) or false
			if canSee then
				self:RememberPreySight(target)
			elseif dist > stopDist then
				self:BeginLastSeenPursuit()
				self.Enemy = nil
				self.IsSneaking = false
				self:SetNWBool("TheThing_Sneaking", false)
				return "lost_sight"
			end
		end

		if CurTime() >= nextTargetRefresh then
			nextTargetRefresh = CurTime() + 1.0
			local prev = self.Enemy
			self:RefreshPreyTarget(1800)
			if not IsValid(self.Enemy) or self.Enemy ~= prev then
				return "recheck"
			end
		end

		if dist <= stopDist then
			self.IsSneaking = false
			self:SetNWBool("TheThing_Sneaking", false)
			return "reached"
		end

		-- Break sneak into a sudden screeching Ambush Leap when closing within 215u!
		if self.IsSneaking then
			self:PlaySafeActivity({ ACT_WALK_CROUCH, ACT_WALK })
			self.loco:SetDesiredSpeed(math.max(70, (self.WalkSpeed or 115) * 0.90))
			local curToMe = (myPos - targetPos); curToMe.z = 0
			if curToMe:LengthSqr() > 1 then curToMe:Normalize() end
			local curTFwd = target.GetForward and target:GetForward() or Vector(1, 0, 0); curTFwd.z = 0
			if dist <= 215 or curTFwd:Dot(curToMe) > 0.2 then
				self.IsSneaking = false
				self:SetNWBool("TheThing_Sneaking", false)
				self:PlaySafeActivity({ ACT_RUN, ACT_WALK })
				self.loco:SetDesiredSpeed(runSpeed)
				if self.loco:IsOnGround() and self.ThingVariant ~= "blair" and dist <= 265 and dist >= 95 and CurTime() >= (self.NextAmbushLeap or 0) then
					self.NextAmbushLeap = CurTime() + 6.5
					local lDir = (targetPos - myPos); lDir.z = 0
					if lDir:LengthSqr() > 1 then
						lDir:Normalize()
						self.loco:Jump()
						self.loco:SetVelocity(lDir * 490 + Vector(0, 0, 215))
						local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek or THE_THING.Config.Sounds.Erupt)
						if roar then self:EmitSound(roar, 92, math.random(95, 118), 0.95) end
					end
				end
			end
		elseif self.loco:IsOnGround() and self.ThingVariant ~= "blair" and dist > 130 and dist < 290 and CurTime() >= (self.NextAmbushLeap or 0) and math.Rand(0, 1) < 0.015 then
			-- Occasional mid-chase pounce leap!
			self.NextAmbushLeap = CurTime() + 7.5
			local lDir = (targetPos - myPos); lDir.z = 0
			if lDir:LengthSqr() > 1 then
				lDir:Normalize()
				self.loco:Jump()
				self.loco:SetVelocity(lDir * 465 + Vector(0, 0, 200))
				local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
				if roar then self:EmitSound(roar, 88, math.random(92, 115), 0.9) end
			end
		end

		-- If a Door (20s) or Window (8s) Barricade blocks our way to prey, spend the timed breach animation to smash it!
		local bar = self:FindBlockingBarricade(92)
		if IsValid(bar) then
			local trBar = util.TraceLine({
				start = myPos + Vector(0, 0, 36),
				endpos = targetPos + Vector(0, 0, 36),
				filter = { self, target },
				mask = MASK_SOLID,
			})
			if trBar.Entity == bar or myPos:Distance(bar:GetPos()) < 74 then
				self:BreachBarricade(bar)
				return "recheck"
			end
		end

		-- If a closed unbarricaded door blocks our path to prey, violently smash it right off its hinges!
		local door = self:FindBlockingDoor(86, targetPos)
		if IsValid(door) then
			self:SmashDoor(door)
			return "recheck"
		end

		-- If we directly spot our prey THROUGH a glass window OR an empty open window sill within 560u, charge straight through!
		local canSeeThroughWin, seenWin = THE_THING.HasClearSight(myPos + Vector(0, 0, 74), target:WorldSpaceCenter() + Vector(0, 0, 18), { self, target })
		if self:TryBreakAndLeapWindow(target, seenWin) then
			return "recheck"
		end
		local hasLowWallBetween = false
		if canSeeThroughWin and not IsValid(seenWin) and dist < 480 then
			local trKnee = util.TraceLine({
				start = myPos + Vector(0, 0, 24),
				endpos = targetPos + Vector(0, 0, 24),
				filter = { self, target },
				mask = MASK_SOLID_BRUSHONLY,
			})
			hasLowWallBetween = trKnee.Hit
		end
		local chargeWindow = canSeeThroughWin and (IsValid(seenWin) or hasLowWallBetween) and dist < 560

		-- Actively steer around ground fire patches instead of walking straight into napalm!
		local nearFire, fireRepel = self:GetFireAvoidanceOffset(targetPos)
		if nearFire and dist > stopDist * 1.4 then
			local safeSteer = self:ComputeSteerPoint(myPos + fireRepel)
			self.loco:Approach(safeSteer, 1)
			self.loco:FaceTowards(safeSteer)
			coroutine.yield()
		elseif chargeWindow then
			local aimPt = IsValid(seenWin) and Vector(seenWin:WorldSpaceCenter().x, seenWin:WorldSpaceCenter().y, myPos.z) or targetPos
			self.loco:Approach(aimPt, 1)
			self.loco:FaceTowards(aimPt)
			coroutine.yield()
		else
			-- Mid-range ranged attack hook
			if self.TrySpecialAttack and CurTime() >= (self.NextSpitTime or 0) and dist > stopDist * 1.8 and dist < 680 then
				self:TrySpecialAttack(target)
			end

			if useNav and path then
				if CurTime() >= nextRecompute then
					-- Tight 36u lookahead prevents corner-cutting into 48u Outpost 31 doorway jambs!
					path:SetMinLookAheadDistance(36)
					path:SetGoalTolerance(math.min(stopDist * 0.75, 32))
					path:Compute(self, targetPos)
					nextRecompute = CurTime() + 0.35
				end

				if path:IsValid() then
					path:Update(self)
					-- Shove aside any physics prop right on our path!
					self:PuntBlockingProps(self:GetForward())
				else
					-- Navmesh exists but target is off-navmesh -> multi-ray corridor steer
					local steer = self:ComputeSteerPoint(targetPos)
					self.loco:Approach(steer, 1)
					self.loco:FaceTowards(steer)
				end
			else
				local steer = self:ComputeSteerPoint(targetPos)
				self.loco:Approach(steer, 1)
				self.loco:FaceTowards(steer)
			end
		end

		-- Fast doorway/corner/mid-air unstuck recovery
		if self:CheckMidAirFreeze() or self.loco:IsStuck() or self:CheckProgressStuck(targetPos) then
			self:RecoverFromStuck(targetPos)
			if path then nextRecompute = 0 end
		end

		if CurTime() - startTime > 3.5 then
			return "recheck"
		end

		coroutine.yield()
	end

	return "lost"
end

function ENT:PerformMeleeAttack(target)
	if not IsValid(self) or not IsValid(target) then return end
	if CurTime() < (self.NextMeleeTime or 0) then return end

	self.NextMeleeTime = CurTime() + (self.MeleeCooldown or 0.95)
	self.loco:FaceTowards(target:GetPos())
	self:SetNWFloat("TheThing_LastAttackTime", CurTime())

	-- Layered melee swipe gestures for crisp visceral attacks across all variants
	if self:SelectWeightedSequence(ACT_MELEE_ATTACK1) >= 0 then
		self:RestartGesture(ACT_MELEE_ATTACK1)
	elseif self:SelectWeightedSequence(ACT_GESTURE_MELEE_ATTACK1) >= 0 then
		self:RestartGesture(ACT_GESTURE_MELEE_ATTACK1)
	elseif self:SelectWeightedSequence(ACT_GMOD_GESTURE_RANGE_ZOMBIE) >= 0 then
		self:RestartGesture(ACT_GMOD_GESTURE_RANGE_ZOMBIE)
	end

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if snd then
		self:EmitSound(snd, 84, math.random(82, 112), 0.95)
	end

	local dmg = DamageInfo()
	dmg:SetDamage(self.MeleeDamage or 25)
	dmg:SetAttacker(self)
	dmg:SetInflictor(self)
	dmg:SetDamageType(DMG_SLASH)
	dmg:SetDamagePosition(target:WorldSpaceCenter())
	dmg:SetDamageForce((target:GetPos() - self:GetPos()):GetNormalized() * 18000 + Vector(0, 0, 4500))

	local wasNPC = target:IsNPC()
	local wasPlayer = target:IsPlayer()
	local preHP = target:Health()
	local targetModel = target:GetModel()
	local targetPos = target:GetPos()
	local targetAng = target:GetAngles()

	if wasNPC and IsValid(target) then
		target.KilledByThing = self
		target.KilledByThingTime = CurTime()
	end

	target:TakeDamageInfo(dmg)
	THE_THING.SpawnBloodBurst(target:WorldSpaceCenter(), 4, 0.9)

	-- Chance to secretly infect a struck player (blocked by Spider-Head/Blood Crawler immunity & intact HL2 Hazmat Bio-Seal!)
	if wasPlayer and IsValid(target) and target:Alive() and THE_THING.CVars.PlayerInfection:GetBool() then
		if self.ThingVariant == "spiderhead" and THE_THING.CanSpiderHeadInfect and not THE_THING.CanSpiderHeadInfect(target) then
			target:EmitSound("physics/rubber/rubber_tire_impact_soft2.wav", 76, 118, 0.85)
		else
			local rollHit = THE_THING.RollInfectionWithHazmat and THE_THING.RollInfectionWithHazmat(target, 0.35, 25) or (math.Rand(0, 1) < 0.35)
			if rollHit then
				-- Claw attacks frequently cause undetectable Delayed Infections (read CLEAN on blood tests until incubation finishes!)
				if THE_THING.ApplyDelayedInfection and math.Rand(0, 1) < 0.65 then
					THE_THING.ApplyDelayedInfection(target, self, "claw")
				else
					THE_THING.InfectPlayer(target, self, false)
				end
			end
		end
	end

	-- Tag clearing if the NPC survived the hit so later non-Thing kills aren't misattributed
	if wasNPC and IsValid(target) and target:Health() > 0 then
		target.KilledByThing = nil
		target.KilledByThingTime = nil
	end
end

-- Biomass may ONLY be awarded via the 50% Thing-kill consume roll or corpse feeding (sv_combat_hooks.lua).
function ENT:GrantConsumedBiomass(amount)
	if not SERVER then return end
	amount = math.max(1, amount or 1)
	local newBio = self:GetBiomass() + amount
	self:SetBiomass(newBio)
	self:SetHealth(math.min(self:GetMaxHealth(), self:Health() + 55))

	if self.CanEvolveToBlair and not self.IsEvolving and newBio >= THE_THING.CVars.BlairThreshold:GetInt() then
		self:EvolveIntoBlair()
	end
end

function ENT:OnAssimilateKill(pos, ang, victimModel)
	-- Kept as a no-op hook for backwards compatibility; 50/50 kill outcome handles Biomass & corpse revival strictly.
end

function ENT:EvolveIntoBlair()
	if not SERVER or self.IsEvolving then return end
	self.IsEvolving = true

	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 100, 78, 1.0) end
	THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 14, 1.6)
	util.ScreenShake(self:GetPos(), 7, 6, 1.4, 650)

	local pos = self:GetPos()
	local ang = self:GetAngles()
	local enemy = self.Enemy

	timer.Simple(1.2, function()
		if not IsValid(self) then return end

		local bossClass = (math.random(1, 2) == 1) and "npc_thing_blair" or "npc_thing_amalgam"
		local boss = ents.Create(bossClass)
		if IsValid(boss) then
			boss:SetPos(pos + Vector(0, 0, 8))
			boss:SetAngles(Angle(0, ang.y, 0))
			boss.InitialEnemy = IsValid(enemy) and enemy or nil
			boss:Spawn()
			boss:Activate()
			if THE_THING.TransferUndoOwnership then
				THE_THING.TransferUndoOwnership(self, boss)
			end
		end
		self:Remove()
	end)
end

function ENT:FireAcidSpit(target, spreadAngle)
	if not SERVER or not IsValid(target) then return end
	spreadAngle = spreadAngle or 0

	local spit = ents.Create("ent_thing_acid_spit")
	if not IsValid(spit) then return end

	local startPos = self:WorldSpaceCenter() + Vector(0, 0, 16) + self:GetForward() * 20
	local aimDir = (target:WorldSpaceCenter() - startPos):GetNormalized()
	local ang = aimDir:Angle()
	ang.y = ang.y + spreadAngle
	ang.p = ang.p - 7 -- slight arc

	spit:SetPos(startPos)
	spit:SetAngles(ang)
	spit:SetOwner(self)
	spit.SpitOwner = self
	spit:Spawn()
	spit:Activate()

	local phys = spit:GetPhysicsObject()
	if IsValid(phys) then
		phys:SetVelocity(ang:Forward() * 820)
	end

	local snd = file.Exists("sound/" .. THE_THING.Config.Sounds.AcidSpit, "GAME") and THE_THING.Config.Sounds.AcidSpit or THE_THING.Config.Sounds.AcidSpitFallback
	self:EmitSound(snd, 82, math.random(85, 110), 0.9)
	return spit
end

-- Shared strict 5x clearance check for The True Form (~500u tall, ~220u wide)
function THE_THING.HasTrueFormSpace(pos, ignoreEnt)
	if not pos then return false end
	local filter = IsValid(ignoreEnt) and { ignoreEnt } or {}
	local trHull = util.TraceHull({
		start = pos + Vector(0, 0, 18),
		endpos = pos + Vector(0, 0, 480),
		mins = Vector(-108, -108, 0),
		maxs = Vector(108, 108, 24),
		filter = filter,
		mask = MASK_SOLID_BRUSHONLY,
	})
	if trHull.StartSolid or trHull.Hit then return false end

	-- Verify 4 outer corners also have open sky or >= 470u clearance (zero roof clipping!)
	for _, off in ipairs({ Vector(96, 96, 0), Vector(-96, 96, 0), Vector(96, -96, 0), Vector(-96, -96, 0) }) do
		local trC = util.TraceLine({
			start = pos + off + Vector(0, 0, 16),
			endpos = pos + off + Vector(0, 0, 485),
			filter = filter,
			mask = MASK_SOLID_BRUSHONLY,
		})
		if trC.StartSolid or (trC.Hit and not trC.HitSky and trC.HitPos.z < (pos.z + 470)) then
			return false
		end
	end
	return true
end

-- Find the nearest open 5x space for a 10-biomass Boss to evolve into The True Form
function THE_THING.FindOpenTrueFormSpot(origin, ignoreEnt)
	if THE_THING.HasTrueFormSpace(origin, ignoreEnt) then
		return origin
	end

	-- 1. Search loaded NavMesh areas, strongly preferring open-sky outdoor spots!
	if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
		local areas = navmesh.Find(origin, 4200, 1600, 1600)
		local bestPos, bestScore = nil, math.huge
		if areas then
			for _, a in ipairs(areas) do
				if IsValid(a) then
					local sz = math.min(a:GetSizeX(), a:GetSizeY())
					if sz >= 160 then
						local c = a:GetCenter()
						local d = origin:Distance(c)
						if d < bestScore and THE_THING.HasTrueFormSpace(c, ignoreEnt) then
							bestScore = d
							bestPos = c
						end
					end
				end
			end
		end
		if bestPos then return bestPos end
	end

	-- 2. Radial outdoor ray fallback
	for _, rad in ipairs({ 260, 480, 760, 1100, 1500, 2000 }) do
		for deg = 0, 315, 45 do
			local a = math.rad(deg)
			local cand = origin + Vector(math.cos(a) * rad, math.sin(a) * rad, 120)
			local trDown = util.TraceLine({
				start = cand,
				endpos = cand - Vector(0, 0, 480),
				filter = ignoreEnt,
				mask = MASK_SOLID_BRUSHONLY,
			})
			if trDown.Hit and not trDown.StartSolid and THE_THING.HasTrueFormSpace(trDown.HitPos, ignoreEnt) then
				return trDown.HitPos
			end
		end
	end
	return nil
end

local MERGEABLE_NORMAL_VARIANTS = {
	assimilator = true,
	palmer = true,
	splitface = true,
	norris = true,
	spitter = true,
	dog = true,
}

-- Check if a Thing can merge with a nearby Thing (Normal merges when injured/grouping; Bosses absorb Normal Things toward True Form!)
function ENT:FindMergePartner()
	if not SERVER or not THE_THING.CVars.MergeSplitEnable or not THE_THING.CVars.MergeSplitEnable:GetBool() then return nil end
	if self.IsMergingOrSplitting or self.IsEvolving or self:IsOnFire() or self:IsTransforming() then return nil end
	local now = CurTime()
	if now < (self.NextMergeTime or 0) then return nil end

	local v = self.ThingVariant
	local isBoss = (v == "blair" or v == "amalgam")
	if not isBoss and not MERGEABLE_NORMAL_VARIANTS[v] then return nil end

	local needMerge = false
	if isBoss then
		local tfReq = THE_THING.CVars.TrueFormBiomass and THE_THING.CVars.TrueFormBiomass:GetInt() or 10
		needMerge = (self:GetBiomass() < tfReq) or (self:Health() < self:GetMaxHealth() * 0.80)
	else
		needMerge = (self:Health() < self:GetMaxHealth() * 0.65) or (self:GetBiomass() < (THE_THING.CVars.BlairThreshold and THE_THING.CVars.BlairThreshold:GetInt() or 3))
	end
	if not needMerge then return nil end

	local myPos = self:GetPos()
	local maxR = isBoss and 240 or 260
	for _, ent in ipairs(ents.FindInSphere(myPos, maxR)) do
		if IsValid(ent) and ent ~= self and THE_THING.IsThingMonster(ent) and ent:Health() > 0 and not ent.HasDied then
			local pv = ent.ThingVariant
			if MERGEABLE_NORMAL_VARIANTS[pv] and not ent.IsMergingOrSplitting and not ent.IsEvolving and not ent:IsOnFire() and not ent:IsTransforming() then
				if (not ent.GetIsTransformed or ent:GetIsTransformed()) then
					if isBoss or (ent:Health() <= ent:GetMaxHealth() * 0.72 or self:Health() <= self:GetMaxHealth() * 0.65) then
						local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(myPos + Vector(0, 0, 44), ent:WorldSpaceCenter(), { self, ent })
						if canSee then
							return ent
						end
					end
				end
			end
		end
	end
	return nil
end

-- Custom 2.2s Merge Animation: tendrils pull partner into host, increasing Biomass by +1 (interruptible by fire!)
function ENT:PerformMergeWith(partner)
	if not SERVER or not IsValid(partner) or partner == self then return false end
	if self.IsMergingOrSplitting or partner.IsMergingOrSplitting then return false end

	local dur = 2.2
	local endT = CurTime() + dur
	self.IsMergingOrSplitting = true
	partner.IsMergingOrSplitting = true
	self.ActiveMergePartner = partner
	partner.ActiveMergePartner = self
	self.NextMergeTime = endT + 16.0
	partner.NextMergeTime = endT + 16.0
	self:SetAnimState(THE_THING.ANIM_MERGING or 3)
	partner:SetAnimState(THE_THING.ANIM_MERGING or 3)
	self:SetNWInt("TheThing_AnimState", THE_THING.ANIM_MERGING or 3)
	partner:SetNWInt("TheThing_AnimState", THE_THING.ANIM_MERGING or 3)
	self:SetMergeSplitEnd(endT)
	partner:SetMergeSplitEnd(endT)
	self:SetMergePartner(partner)

	net.Start("TheThing_MergeSplitFX")
		net.WriteUInt(0, 2) -- 0 = Merge
		net.WriteEntity(self)
		net.WriteEntity(partner)
		net.WriteFloat(dur)
	net.Broadcast()

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if snd then self:EmitSound(snd, 94, math.random(74, 92), 1.0) end
	THE_THING.SpawnBloodBurst((self:WorldSpaceCenter() + partner:WorldSpaceCenter()) * 0.5, 8, 1.2)

	self.loco:SetDesiredSpeed(0)
	partner.loco:SetDesiredSpeed(0)

	local aborted = false
	local startPartnerPos = partner:GetPos()
	local t0 = CurTime()
	while IsValid(self) and IsValid(partner) and self:Health() > 0 and partner:Health() > 0 and CurTime() < endT do
		if self:IsOnFire() or partner:IsOnFire() or self.HasDied or partner.HasDied then
			aborted = true
			break
		end
		local frac = math.Clamp((CurTime() - t0) / dur, 0, 1)
		self.loco:SetDesiredSpeed(0)
		self.loco:FaceTowards(partner:GetPos())
		partner.loco:SetDesiredSpeed(0)
		partner.loco:FaceTowards(self:GetPos())
		-- Smoothly pull absorbed partner into host torso
		local pullPos = LerpVector(frac * 0.65, startPartnerPos, self:GetPos() + self:GetForward() * 20)
		partner:SetPos(Vector(pullPos.x, pullPos.y, startPartnerPos.z))
		if math.random() < 0.14 then
			THE_THING.SpawnBloodBurst(partner:WorldSpaceCenter(), 2, 0.85)
		end
		coroutine.wait(0.08)
	end

	if IsValid(self) then
		self.IsMergingOrSplitting = false
		self.ActiveMergePartner = nil
		self:SetAnimState(0)
		self:SetNWInt("TheThing_AnimState", 0)
		self:SetMergeSplitEnd(0)
		self:SetMergePartner(NULL)
	end
	if IsValid(partner) then
		partner.IsMergingOrSplitting = false
		partner.ActiveMergePartner = nil
		partner:SetAnimState(0)
		partner:SetNWInt("TheThing_AnimState", 0)
		partner:SetMergeSplitEnd(0)
	end

	if aborted or not IsValid(self) or not IsValid(partner) or self:Health() <= 0 then
		return false
	end

	-- Merge completed: absorb partner, +1 Biomass, heal host!
	local isBoss = (self.ThingVariant == "blair" or self.ThingVariant == "amalgam")
	local heal = isBoss and 260 or 120
	self:SetHealth(math.min(self:GetMaxHealth(), self:Health() + heal))
	THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 14, 1.45)
	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
	if roar then self:EmitSound(roar, 98, math.random(78, 96), 1.0) end
	if THE_THING.TransferUndoOwnership then
		THE_THING.TransferUndoOwnership(partner, self)
	end
	partner:RemoveNPCTargetBullseye()
	partner:Remove()

	self:GrantConsumedBiomass(1)
	return true
end

-- Custom 2.0s Split Animation: spends -1 Biomass to tear off a brand-new active Thing!
function ENT:PerformSplitThing()
	if not SERVER or not THE_THING.CVars.MergeSplitEnable or not THE_THING.CVars.MergeSplitEnable:GetBool() then return false end
	if self.IsMergingOrSplitting or self.IsEvolving or self:IsOnFire() or self:IsTransforming() then return false end
	if not MERGEABLE_NORMAL_VARIANTS[self.ThingVariant] then return false end
	if self:GetBiomass() < 1 then return false end
	if self:Health() < (self:GetMaxHealth() * 0.55) then return false end
	if THE_THING.CountActiveThings() >= THE_THING.CVars.MaxThings:GetInt() then return false end
	if CurTime() < (self.NextSplitTime or 0) then return false end

	-- Find a verified clear side spot to birth the split clone
	local myPos = self:GetPos()
	local right = self:GetRight()
	local spawnPos = nil
	for _, dir in ipairs({ right, -right, -self:GetForward(), self:GetForward() }) do
		local cand = myPos + dir * 68 + Vector(0, 0, 12)
		local tr = util.TraceHull({
			start = myPos + Vector(0, 0, 24),
			endpos = cand,
			mins = Vector(-14, -14, 0),
			maxs = Vector(14, 14, 68),
			filter = self,
			mask = MASK_NPCSOLID_BRUSHONLY,
		})
		if not tr.Hit and not tr.StartSolid then
			spawnPos = Vector(cand.x, cand.y, myPos.z + 4)
			break
		end
	end
	if not spawnPos then return false end

	local dur = 2.0
	local endT = CurTime() + dur
	self.IsMergingOrSplitting = true
	self.NextSplitTime = endT + 22.0
	self:SetAnimState(THE_THING.ANIM_SPLITTING or 4)
	self:SetNWInt("TheThing_AnimState", THE_THING.ANIM_SPLITTING or 4)
	self:SetMergeSplitEnd(endT)
	self.loco:SetDesiredSpeed(0)

	net.Start("TheThing_MergeSplitFX")
		net.WriteUInt(1, 2) -- 1 = Split
		net.WriteEntity(self)
		net.WriteEntity(NULL)
		net.WriteFloat(dur)
	net.Broadcast()

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
	if snd then self:EmitSound(snd, 94, math.random(84, 108), 1.0) end

	local aborted = false
	while IsValid(self) and self:Health() > 0 and CurTime() < endT do
		if self:IsOnFire() or self.HasDied then
			aborted = true
			break
		end
		self.loco:SetDesiredSpeed(0)
		if math.random() < 0.16 then
			THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 3, 0.95)
		end
		coroutine.wait(0.08)
	end

	if not IsValid(self) or self:Health() <= 0 then return false end
	self.IsMergingOrSplitting = false
	self:SetAnimState(0)
	self:SetNWInt("TheThing_AnimState", 0)
	self:SetMergeSplitEnd(0)
	if aborted then return false end

	-- Spend 1 Biomass and birth the split Thing!
	self:SetBiomass(math.max(0, self:GetBiomass() - 1))
	local childCls = THE_THING.RandomFrom({ "npc_thing_assimilator", "npc_thing_palmer", "npc_thing_splitface", "npc_thing_norris", "npc_thing_spitter" })
	local child = ents.Create(childCls)
	if IsValid(child) then
		child:SetPos(spawnPos)
		child:SetAngles(Angle(0, self:GetAngles().y, 0))
		child.InitialVictimModel = self.InitialVictimModel or self:GetModel()
		child.InitialVictimSkin = self.InitialVictimSkin or self:GetSkin() or 0
		child.InitialBodygroups = self.InitialBodygroups or (THE_THING.CaptureBodygroups and THE_THING.CaptureBodygroups(self) or nil)
		child.InitialEnemy = IsValid(self.Enemy) and self.Enemy or nil
		child.StartTransforming = true
		child.TransformDuration = 1.0
		child:Spawn()
		child:Activate()
		THE_THING.SpawnBloodBurst(spawnPos + Vector(0, 0, 28), 10, 1.25)
		THE_THING.BroadcastRadio("[OUTPOST 31] A Thing just split apart into two organisms!", Color(255, 110, 75))
		return true
	end
	return false
end

-- Boss Open-Space Seeking & True Form Evolution (triggered when Blair/Amalgam reaches thing_trueform_biomass = 10)
function ENT:EvolveIntoTrueForm()
	if not SERVER or self.IsEvolving or self.HasDied then return false end
	if not THE_THING.HasTrueFormSpace(self:GetPos(), self) then
		return false
	end
	self.IsEvolving = true
	self.SeekingTrueFormSpace = false
	local pos = self:GetPos()
	local ang = self:GetAngles()
	local sourceMaxHP = self:GetMaxHealth() or 1650
	local curBio = self:GetBiomass()

	THE_THING.BroadcastRadio("[CRITICAL WARNING] APEX BOSS HAS 10 BIOMASS — EVOLVING INTO THE TRUE FORM!", Color(255, 40, 40))
	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 110, 52, 1.0) end
	util.ScreenShake(pos, 14, 8, 3.5, 1800)
	THE_THING.SpawnBloodBurst(pos + Vector(0, 0, 40), 20, 2.2)

	timer.Simple(3.2, function()
		if not IsValid(self) or self.HasDied then return end
		if not THE_THING.HasTrueFormSpace(self:GetPos(), self) then
			self.IsEvolving = false
			self.SeekingTrueFormSpace = true
			return
		end
		local tf = ents.Create("npc_thing_trueform")
		if IsValid(tf) then
			tf:SetPos(self:GetPos())
			tf:SetAngles(Angle(0, ang.y, 0))
			tf.SourceBossMaxHP = sourceMaxHP
			tf.InitialBiomass = curBio
			tf:Spawn()
			tf:Activate()
			if THE_THING.TransferUndoOwnership then
				THE_THING.TransferUndoOwnership(self, tf)
			end
		end
		self:RemoveNPCTargetBullseye()
		self:Remove()
	end)
	return true
end

function ENT:StepSeekTrueFormSpace()
	if not SERVER or not self.SeekingTrueFormSpace then return false end
	local myPos = self:GetPos()
	if THE_THING.HasTrueFormSpace(myPos, self) then
		self:EvolveIntoTrueForm()
		return true
	end

	if not self.TrueFormGoalPos or CurTime() >= (self.NextTrueFormScan or 0) then
		self.NextTrueFormScan = CurTime() + 4.0
		self.TrueFormGoalPos = THE_THING.FindOpenTrueFormSpot(myPos, self)
	end

	if not self.TrueFormGoalPos then
		return false -- Cramped map: remain active Boss and keep scanning
	end

	local goal = self.TrueFormGoalPos
	self:PlaySafeActivity({ ACT_RUN, ACT_WALK })
	self.loco:SetDesiredSpeed((self.RunSpeed or 270) * 1.12)

	local door = self:FindBlockingDoor(96, goal)
	if IsValid(door) then
		self:SmashDoor(door)
		return true
	end
	local bar = self:FindBlockingBarricade(96)
	if IsValid(bar) then
		self:BreachBarricade(bar)
		return true
	end

	local useNav = navmesh and navmesh.IsLoaded and navmesh.IsLoaded()
	if useNav then
		if not self._tfPath or CurTime() >= (self._tfPathNext or 0) then
			self._tfPath = Path("Follow")
			self._tfPath:SetMinLookAheadDistance(36)
			self._tfPath:SetGoalTolerance(64)
			self._tfPath:Compute(self, goal)
			self._tfPathNext = CurTime() + 0.6
		end
		if self._tfPath and self._tfPath:IsValid() then
			self._tfPath:Update(self)
		else
			local steer = self:ComputeSteerPoint(goal)
			self.loco:Approach(steer, 1)
			self.loco:FaceTowards(steer)
		end
	else
		local steer = self:ComputeSteerPoint(goal)
		self.loco:Approach(steer, 1)
		self.loco:FaceTowards(steer)
	end

	if self:CheckMidAirFreeze() or self.loco:IsStuck() or self:CheckProgressStuck(goal) then
		self:RecoverFromStuck(goal)
		self._tfPathNext = 0
	end
	return true
end

function ENT:OnInjured(dmginfo)
	if not SERVER then return end
	self.LastDamagedTime = CurTime()

	-- Catch GMod NextBot engine quirk where scaled DMG_BURN / entityflame drops HP <= 0 without firing OnKilled!
	if self:Health() <= 0 and not self.HasDied then
		self:OnKilled(dmginfo)
		return
	end

	local attacker = dmginfo:GetAttacker()
	if IsValid(attacker) and self:IsValidPrey(attacker) then
		local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(self:GetPos() + Vector(0, 0, 52), attacker.EyePos and attacker:EyePos() or attacker:WorldSpaceCenter(), { self, attacker, self.NPCTargetBullseye }) or false
		if canSee then
			self.Enemy = attacker
			self:RememberPreySight(attacker)
		else
			self.LastPreySeenTime = CurTime()
			self.InvestigatePos = attacker:GetPos()
			self.InvestigateUntil = CurTime() + 12.0
			self.InvestigateType = "gunfire"
			self.InvestigatePeeked = false
		end
	end
end

-- Strict safety gate: never re-disguise while injured, burning, recently hurt, or in sight of ANY player!
function ENT:CanSafelyRedisguise()
	if not THE_THING.CVars.AllowRedisguise:GetBool() then return false end
	if THE_THING.CVars.AggressiveMode:GetBool() then return false end
	if self:Health() < (self:GetMaxHealth() * 0.65) then return false end
	if self:IsOnFire() then return false end
	local now = CurTime()
	if self.LastDamagedTime and (now - self.LastDamagedTime) < 14 then return false end
	if self.LastBurnTime and (now - self.LastBurnTime) < 14 then return false end
	if (now - (self.LastPreySeenTime or now)) < 16 then return false end
	if IsValid(self:FindNearestPrey(900)) then return false end

	-- Never transform back into a human while any player (even watching through a glass window!) can see us!
	local myCenter = self:WorldSpaceCenter()
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and ply:GetPos():DistToSqr(self:GetPos()) < (950 * 950) then
			local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(ply:EyePos(), myCenter, { ply, self })
			if canSee then
				return false
			end
		end
	end
	return true
end

-- Safely collapse into EXACTLY ONE dead corpse (real HL2 prop_ragdoll OR tumbled prop_physics for single-mesh custom .mdls).
-- Never leaves a second T-posed ghost ragdoll or upright frozen NextBot!
function ENT:CollapseToDeadBody(dmginfo, isCharred, wasBlastKill)
	local mdl = string.lower(self:GetModel() or "")
	local isCustomSingleMesh = string.StartWith(mdl, "models/the_thing/")

	if not isCustomSingleMesh and self:GetBoneCount() > 1 then
		local rag = ents.Create("prop_ragdoll")
		if IsValid(rag) then
			rag:SetModel(self:GetModel())
			rag:SetPos(self:GetPos())
			rag:SetAngles(self:GetAngles())
			rag:SetSkin(self:GetSkin() or 0)
			if isCharred then
				rag:SetMaterial(THE_THING.Config.Models.CharMaterial)
				rag:SetColor(Color(34, 26, 24))
			else
				rag:SetColor(self:GetColor())
				if self:GetMaterial() ~= "" then rag:SetMaterial(self:GetMaterial()) end
			end
			rag:Spawn()
			rag:Activate()
			rag:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
			rag.IsThingDeadCorpse = true
			if isCharred then rag:Ignite(4) end

			local force = (dmginfo and dmginfo:GetDamageForce()) or vector_origin
			local push = (force:LengthSqr() > 1) and (force:GetNormalized() * (wasBlastKill and 280 or 90)) or Vector(0, 0, -40)
			local basePos = self:GetPos()
			local matchedAny = false
			for i = 0, rag:GetPhysicsObjectCount() - 1 do
				local phys = rag:GetPhysicsObjectNum(i)
				if IsValid(phys) then
					local bone = rag:TranslatePhysBoneToBone(i)
					if bone and bone >= 0 then
						local bpos, bang = self:GetBonePosition(bone)
						if bpos and bpos:DistToSqr(basePos) > 1 then
							phys:SetPos(bpos)
							if bang then phys:SetAngles(bang) end
							matchedAny = true
						end
					end
					phys:Wake()
					phys:EnableMotion(true)
					phys:SetVelocity(push + Vector(math.Rand(-25, 25), math.Rand(-25, 25), wasBlastKill and 140 or -35))
				end
			end
			if not matchedAny then
				local rp = rag:GetPhysicsObject()
				if IsValid(rp) then
					rp:Wake()
					rp:SetVelocity(Vector(math.Rand(-45, 45), math.Rand(-45, 45), -60))
				end
			end
			SafeRemoveEntityDelayed(rag, 30)
			self:Remove()
			return rag
		end
	end

	-- Custom single-mesh Thing model (no multi-bone $collisionjoints): spawn ONE tumbled dead physics corpse and remove the NextBot cleanly!
	local corpse = ents.Create("prop_physics")
	if IsValid(corpse) then
		corpse:SetModel(self:GetModel())
		corpse:SetPos(self:GetPos() + Vector(0, 0, 8))
		corpse:SetAngles(self:GetAngles() + Angle(165, math.random(-25, 25), math.random(-20, 20)))
		corpse:SetSkin(self:GetSkin() or 0)
		if isCharred then
			corpse:SetMaterial(THE_THING.Config.Models.CharMaterial)
			corpse:SetColor(Color(34, 26, 24))
		else
			corpse:SetColor(self:GetColor())
		end
		corpse:Spawn()
		corpse:Activate()
		corpse:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
		corpse.IsThingDeadCorpse = true
		if isCharred then
			corpse:Ignite(4)
		end

		local phys = corpse:GetPhysicsObject()
		if IsValid(phys) then
			phys:Wake()
			local force = (dmginfo and dmginfo:GetDamageForce()) or vector_origin
			local push = force:LengthSqr() > 1 and (force:GetNormalized() * (wasBlastKill and 360 or 160)) or VectorRand() * 90
			phys:SetVelocity(push + Vector(0, 0, wasBlastKill and 220 or 110))
			phys:AddAngleVelocity(Vector(math.Rand(-220, 220), math.Rand(-220, 220), math.Rand(-160, 160)))
		end
		SafeRemoveEntityDelayed(corpse, 24)
		self:Remove()
		return corpse
	end

	self:Remove()
	return nil
end

function ENT:OnKilled(dmginfo)
	if not SERVER then return end
	if self.HasDied then return end
	self.HasDied = true
	self:RemoveNPCTargetBullseye()

	local wasBlastKill = dmginfo:IsDamageType(DMG_BLAST)
		or dmginfo:IsDamageType(DMG_BLAST_SURFACE)
		or (self.LastBlastTime and (CurTime() - self.LastBlastTime) < 1.6)

	local wasFireKill = wasBlastKill
		or dmginfo:IsDamageType(DMG_BURN)
		or dmginfo:IsDamageType(DMG_SLOWBURN)
		or self:IsOnFire()
		or (self.LastBurnTime and (CurTime() - self.LastBurnTime) < 1.6)

	if wasFireKill then
		self:SetMaterial(THE_THING.Config.Models.CharMaterial)
		self:SetColor(Color(38, 30, 28))
		if wasBlastKill then
			THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 14, 1.5)
			local crunch = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
			if crunch then self:EmitSound(crunch, 98, 72, 1.0) end
		else
			local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.PainFire)
			if snd then self:EmitSound(snd, 95, 78, 1.0) end
		end
		hook.Run("OnNPCKilled", self, dmginfo:GetAttacker(), dmginfo:GetInflictor())
		self:CollapseToDeadBody(dmginfo, true, wasBlastKill)
		return
	end

	-- Non-fire death: blood burst, optional Spider-Head split, and dormant revivable corpse!
	THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 10, 1.25)
	if self.CanSplitSpiderHead then
		THE_THING.TrySpawnSpiderHead(self:GetPos(), self:GetAngles(), dmginfo:GetAttacker(), false)
	end

	hook.Run("OnNPCKilled", self, dmginfo:GetAttacker(), dmginfo:GetInflictor())

	if self.CanReviveCorpse and THE_THING.CreateRevivableCorpse and THE_THING.CVars.CorpseReviveEnable:GetBool() then
		local rag = THE_THING.CreateRevivableCorpse(self, dmginfo)
		if IsValid(rag) then
			self:Remove()
			return
		end
	end

	self:CollapseToDeadBody(dmginfo, false, false)
end

-- Unattended Camera Sabotage AI: active Things occasionally smash nearby operational CCTV cameras
function ENT:TrySabotageCamera()
	if self.ThingVariant == "spiderhead" or self.ThingVariant == "bloodcrawler" then return false end
	if not THE_THING.FindTargetableCamera then return false end
	local now = CurTime()
	if now < (self.NextCamSabotageCheck or 0) then return false end
	self.NextCamSabotageCheck = now + math.Rand(14, 22)
	if math.Rand(0, 1) >= 0.30 then return false end

	local cam = THE_THING.FindTargetableCamera(self:GetPos(), 900)
	if not IsValid(cam) then return false end

	local camPos = cam:GetPos()
	local useNav = navmesh and navmesh.IsLoaded and navmesh.IsLoaded()
	local path = useNav and Path("Follow") or nil
	local nextRecompute = 0
	local nextHit = 0
	local deadline = now + 16.0

	self:PlaySafeActivity({ ACT_RUN, ACT_WALK, ACT_HL2MP_RUN_ZOMBIE })
	self.loco:SetDesiredSpeed((self.RunSpeed or 260) * 0.9)

	while IsValid(self) and self:Health() > 0 and IsValid(cam) and cam:IsOperational() and CurTime() < deadline do
		if self:IsOnFire() then return false end
		local prey = self:FindNearestPrey(380)
		if IsValid(prey) then
			self.Enemy = prey
			return false
		end

		local myPos = self:GetPos()
		local dx, dy = camPos.x - myPos.x, camPos.y - myPos.y
		local dist2D = math.sqrt(dx * dx + dy * dy)
		if dist2D <= 105 then
			self.loco:SetDesiredSpeed(0)
			self.loco:FaceTowards(camPos)
			if CurTime() >= nextHit then
				nextHit = CurTime() + 0.85
				self:SetNWFloat("TheThing_LastAttackTime", CurTime())
				if self:SelectWeightedSequence(ACT_MELEE_ATTACK1) >= 0 then
					self:RestartGesture(ACT_MELEE_ATTACK1)
				else
					self:PlaySafeActivity({ ACT_MELEE_ATTACK1, ACT_IDLE_ANGRY, ACT_IDLE })
				end
				local dmg = DamageInfo()
				dmg:SetDamage(55)
				dmg:SetDamageType(DMG_SLASH)
				dmg:SetAttacker(self)
				dmg:SetInflictor(self)
				dmg:SetDamagePosition(cam:WorldSpaceCenter())
				cam:TakeDamageInfo(dmg)
			end
			if cam:GetIsDestroyed() then return true end
			coroutine.yield()
		else
			if useNav and path then
				if CurTime() >= nextRecompute then
					path:SetMinLookAheadDistance(36)
					path:SetGoalTolerance(64)
					path:Compute(self, Vector(camPos.x, camPos.y, myPos.z))
					nextRecompute = CurTime() + 0.5
				end
				if path:IsValid() then
					path:Update(self)
				else
					self.loco:Approach(Vector(camPos.x, camPos.y, myPos.z), 1)
					self.loco:FaceTowards(camPos)
				end
			else
				self.loco:Approach(Vector(camPos.x, camPos.y, myPos.z), 1)
				self.loco:FaceTowards(camPos)
			end
			coroutine.yield()
		end
	end
	return false
end

-- Unattended Generator Sabotage AI: active humanoid Things sometimes sneak off to destroy an unguarded generator!
function ENT:TrySabotageGenerator()
	if self.ThingVariant == "spiderhead" or self.ThingVariant == "bloodcrawler" then return false end
	if not THE_THING.FindUnattendedGenerator then return false end
	local now = CurTime()
	if now < (self.NextGenSabotageCheck or 0) then return false end
	self.NextGenSabotageCheck = now + math.Rand(16, 26)
	if math.Rand(0, 1) >= 0.34 then return false end

	local gen = THE_THING.FindUnattendedGenerator(self:GetPos(), 2600)
	if not IsValid(gen) then return false end

	local genPos = gen:GetPos()
	local useNav = navmesh and navmesh.IsLoaded and navmesh.IsLoaded()
	local path = useNav and Path("Follow") or nil
	local nextRecompute = 0
	local nextHit = 0
	local deadline = now + 24.0

	self:PlaySafeActivity({ ACT_RUN, ACT_WALK, ACT_HL2MP_RUN_ZOMBIE })
	self.loco:SetDesiredSpeed((self.RunSpeed or 260) * 0.85)

	while IsValid(self) and self:Health() > 0 and IsValid(gen) and not gen:GetIsDestroyed() and CurTime() < deadline do
		if self:IsOnFire() then return false end
		local prey = self:FindNearestPrey(900)
		if IsValid(prey) then
			self.Enemy = prey
			return false
		end
		if THE_THING.IsAnyoneNearGenerator and THE_THING.IsAnyoneNearGenerator(gen, 480) then
			return false
		end

		local dist = self:GetPos():Distance(genPos)
		if dist <= 135 then
			self.loco:SetDesiredSpeed(0)
			self.loco:FaceTowards(genPos)
			if CurTime() >= nextHit then
				nextHit = CurTime() + 0.95
				self:SetNWFloat("TheThing_LastAttackTime", CurTime())
				if self:SelectWeightedSequence(ACT_MELEE_ATTACK1) >= 0 then
					self:RestartGesture(ACT_MELEE_ATTACK1)
				else
					self:PlaySafeActivity({ ACT_MELEE_ATTACK1, ACT_IDLE_ANGRY, ACT_IDLE })
				end
				local dmg = DamageInfo()
				dmg:SetDamage(math.max(32, math.Round((self.MeleeDamage or 28) * 1.45)))
				dmg:SetDamageType(DMG_SLASH)
				dmg:SetAttacker(self)
				dmg:SetInflictor(self)
				dmg:SetDamagePosition(gen:WorldSpaceCenter())
				gen:TakeDamageInfo(dmg)
			end
			if gen:GetIsDestroyed() then
				local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
				if roar then self:EmitSound(roar, 96, math.random(84, 102), 1.0) end
				local nextGen = THE_THING.FindUnattendedGenerator(self:GetPos(), 650)
				if IsValid(nextGen) and not (THE_THING.IsAnyoneNearGenerator and THE_THING.IsAnyoneNearGenerator(nextGen, 480)) then
					gen = nextGen
					genPos = gen:GetPos()
					deadline = CurTime() + 18.0
					nextRecompute = 0
					self:PlaySafeActivity({ ACT_RUN, ACT_WALK, ACT_HL2MP_RUN_ZOMBIE })
					self.loco:SetDesiredSpeed((self.RunSpeed or 260) * 0.85)
				else
					return true
				end
			end
			coroutine.yield()
		else
			local door = self:FindBlockingDoor(78, genPos)
			if IsValid(door) then
				if not (door:GetInternalVariable("m_bLocked") == true) and not IsValid(door.ThingBarricade) then
					door:Fire("Open", "", 0)
					coroutine.wait(0.45)
				else
					self:SmashDoor(door)
					path = useNav and Path("Follow") or nil
					nextRecompute = 0
				end
			end
			if useNav and path then
				if CurTime() >= nextRecompute then
					path:SetMinLookAheadDistance(36)
					path:SetGoalTolerance(64)
					path:Compute(self, genPos)
					nextRecompute = CurTime() + 0.5
				end
				if path:IsValid() then
					path:Update(self)
				else
					local steer = self:ComputeSteerPoint(genPos)
					self.loco:Approach(steer, 1)
					self.loco:FaceTowards(steer)
				end
			else
				local steer = self:ComputeSteerPoint(genPos)
				self.loco:Approach(steer, 1)
				self.loco:FaceTowards(steer)
			end
			if self:CheckMidAirFreeze() or self.loco:IsStuck() or self:CheckProgressStuck(genPos) then
				self:RecoverFromStuck(genPos)
				if path then nextRecompute = 0 end
			end
			coroutine.yield()
		end
	end
	return false
end

-- Rush to last-seen prey position (or noise source), breach obstacles when hunting, peek along travel direction, then give up cleanly
function ENT:InvestigateLastKnownSpot(maxDuration)
	if not self.InvestigatePos or CurTime() >= (self.InvestigateUntil or 0) then
		self.InvestigatePos = nil
		self.InvestigateType = nil
		self.InvestigatePeeked = false
		return false
	end

	local isLastSeen = (self.InvestigateType == "last_seen")
	local isLoud = (self.InvestigateType == "gunfire" or self.InvestigateType == "explosion")
	local invGoal = self.InvestigatePos

	if isLastSeen then
		self:PlaySafeActivity({ ACT_RUN, ACT_WALK })
		self.loco:SetDesiredSpeed((self.RunSpeed or 260) * 0.90)
	elseif isLoud then
		self:PlaySafeActivity({ ACT_RUN, ACT_WALK })
		self.loco:SetDesiredSpeed((self.RunSpeed or 260) * 0.80)
	else
		self:PlaySafeActivity({ ACT_WALK, ACT_RUN })
		self.loco:SetDesiredSpeed((self.WalkSpeed or 125) * 1.15)
	end

	local useNav = navmesh and navmesh.IsLoaded and navmesh.IsLoaded()
	local invPath = useNav and Path("Follow") or nil
	local nextRecompute = 0
	local nextSight = 0
	local invEnd = math.min(self.InvestigateUntil, CurTime() + (maxDuration or 5.0))

	while IsValid(self) and CurTime() < invEnd and self.InvestigatePos do
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			return false
		end
		if self.ShouldHideFromThreats and self:ShouldHideFromThreats() then return false end
		if self:RunFirePanicIfBurning() then return false end

		if CurTime() >= nextSight then
			nextSight = CurTime() + 0.15
			local prey = self:FindNearestPrey(1600)
			if IsValid(prey) then
				self.Enemy = prey
				self.InvestigatePos = nil
				self.InvestigateType = nil
				self.InvestigatePeeked = false
				return true
			end
		end

		invGoal = self.InvestigatePos
		local myPos = self:GetPos()

		-- Breach barricades directly when rushing to last-seen prey position
		if isLastSeen then
			local bar = self:FindBlockingBarricade(92)
			if IsValid(bar) and myPos:Distance(bar:GetPos()) < 84 then
				self:BreachBarricade(bar)
				nextRecompute = 0
				continue
			end
		end

		local door = self:FindBlockingDoor(82, invGoal)
		if IsValid(door) then
			if isLastSeen or (door:GetInternalVariable("m_bLocked") == true) or IsValid(door.ThingBarricade) then
				self:SmashDoor(door)
				nextRecompute = 0
				continue
			else
				door:Fire("Open", "", 0)
				coroutine.wait(0.45)
			end
		end

		if myPos:DistToSqr(invGoal) <= (68 * 68) then
			-- Corner-peek briefly forward along prey's last known travel direction!
			if isLastSeen and not self.InvestigatePeeked and self.LastKnownPreyDir then
				local trPeek = util.TraceLine({
					start = myPos + Vector(0, 0, 36),
					endpos = myPos + Vector(0, 0, 36) + self.LastKnownPreyDir * 135,
					filter = { self, self.NPCTargetBullseye },
					mask = MASK_SOLID_BRUSHONLY,
				})
				local endPt = trPeek.Hit and (trPeek.HitPos - self.LastKnownPreyDir * 24) or trPeek.HitPos
				local peekPos = Vector(endPt.x, endPt.y, myPos.z)
				if peekPos:DistToSqr(invGoal) > (48 * 48) then
					self.InvestigatePeeked = true
					self.InvestigatePos = peekPos
					self.InvestigateUntil = math.min(self.InvestigateUntil, CurTime() + 4.5)
					invEnd = math.min(self.InvestigateUntil, CurTime() + 4.5)
					invGoal = peekPos
					nextRecompute = 0
					coroutine.yield()
					continue
				end
			end
			-- Reached last-seen spot & found nobody: give a low frustrated growl and clear memory!
			if isLastSeen and CurTime() >= (self.NextGiveUpSnd or 0) then
				self.NextGiveUpSnd = CurTime() + 4.0
				local gSnd = THE_THING.RandomFrom(THE_THING.Config.Sounds.DogGrowl or THE_THING.Config.Sounds.FleshTear)
				if gSnd then self:EmitSound(gSnd, 72, math.random(72, 92), 0.7) end
			end
			self.InvestigatePos = nil
			self.InvestigateType = nil
			self.InvestigatePeeked = false
			return false
		end

		local nearFire, fireRepel = self:GetFireAvoidanceOffset(invGoal)
		if nearFire then
			local safeSteer = self:ComputeSteerPoint(myPos + fireRepel)
			self.loco:Approach(safeSteer, 1)
			self.loco:FaceTowards(safeSteer)
		elseif useNav and invPath then
			if CurTime() >= nextRecompute then
				invPath:SetMinLookAheadDistance(36)
				invPath:SetGoalTolerance(32)
				invPath:Compute(self, invGoal)
				nextRecompute = CurTime() + 0.45
			end
			if invPath:IsValid() then
				invPath:Update(self)
				self:PuntBlockingProps(self:GetForward())
			else
				local steer = self:ComputeSteerPoint(invGoal)
				self.loco:Approach(steer, 1)
				self.loco:FaceTowards(steer)
			end
		else
			local steer = self:ComputeSteerPoint(invGoal)
			self.loco:Approach(steer, 1)
			self.loco:FaceTowards(steer)
		end

		if self:CheckMidAirFreeze() or self.loco:IsStuck() or self:CheckProgressStuck(invGoal) then
			self:RecoverFromStuck(invGoal)
			nextRecompute = 0
		end
		coroutine.yield()
	end

	-- Clear expired memory cleanly
	if CurTime() >= (self.InvestigateUntil or 0) then
		self.InvestigatePos = nil
		self.InvestigateType = nil
		self.InvestigatePeeked = false
	end
	return false
end

function ENT:RunBehaviour()
	while IsValid(self) do
		-- Self-healing guard so a killed/removed merge partner can never leave this Thing locked
		if self.IsMergingOrSplitting and CurTime() > ((self.GetMergeSplitEnd and self:GetMergeSplitEnd() or 0) + 1.0) then
			self.IsMergingOrSplitting = false
			self.ActiveMergePartner = nil
			if self.SetAnimState then self:SetAnimState(0) end
			self:SetNWInt("TheThing_AnimState", 0)
			if self.SetMergeSplitEnd then self:SetMergeSplitEnd(0) end
		end
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			self:PlaySafeActivity({ ACT_IDLE })
			coroutine.wait(0.2)
		elseif self.ThingVentCrawling then
			self.loco:SetDesiredSpeed(0)
			self:PlaySafeActivity({ ACT_WALK_CROUCH, ACT_WALK, ACT_IDLE })
			coroutine.yield()
		elseif self:IsTransforming() then
			-- Dramatic 2-second convulsing transformation sequence before attacking
			self.loco:SetDesiredSpeed(0)
			self:PlaySafeActivity({ ACT_FLINCH_PHYSICS, ACT_IDLE_ANGRY, ACT_IDLE })
			if CurTime() >= (self.NextTransformBurst or 0) then
				self.NextTransformBurst = CurTime() + 0.42
				THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 4, 0.95)
				local crunch = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
				if crunch then self:EmitSound(crunch, 86, math.random(76, 108), 0.9) end
			end
			coroutine.yield()
		elseif self.IsEvolving then
			self.loco:SetDesiredSpeed(0)
			self:PlaySafeActivity({ ACT_IDLE })
			coroutine.wait(0.4)
		elseif self.SeekingTrueFormSpace then
			if not self:StepSeekTrueFormSpace() then
				self:RefreshPreyTarget(1800)
				if IsValid(self.Enemy) then
					self:PlaySafeActivity({ ACT_RUN, ACT_WALK })
					local status = self:ChaseStep(self.Enemy, self.RunSpeed or 280, self.MeleeRange or 76)
					if status == "reached" and IsValid(self.Enemy) then
						self:PerformMeleeAttack(self.Enemy)
					end
				end
			end
			coroutine.yield()
		elseif self:RunFirePanicIfBurning() then
			coroutine.yield()
		else
			-- Tactical Merge Check (normal Things & Bosses absorbing normal Things toward 10 biomass!)
			local mergePartner = self:FindMergePartner()
			if IsValid(mergePartner) then
				self:PerformMergeWith(mergePartner)
				coroutine.yield()
			end

			self:RefreshPreyTarget(1800)

			if IsValid(self.Enemy) then
				-- Tactical Split Check when healthy, >= 1 Biomass, and facing multiple threats!
				if self:GetBiomass() >= 1 and self:Health() >= self:GetMaxHealth() * 0.55 and CurTime() >= (self.NextSplitTime or 0) then
					local threats = 0
					for _, e in ipairs(ents.FindInSphere(self:GetPos(), 600)) do
						if self:IsValidPrey(e) then threats = threats + 1 end
						if threats >= 2 then break end
					end
					if threats >= 2 and self:PerformSplitThing() then
						coroutine.yield()
					end
				end
				self.LastPreySeenTime = CurTime()
				self:PlaySafeActivity({ ACT_RUN, ACT_WALK, ACT_HL2MP_RUN_ZOMBIE })
				local status = self:ChaseStep(self.Enemy, self.RunSpeed or 280, self.MeleeRange or 76)
				if status == "reached" and IsValid(self.Enemy) then
					self:PerformMeleeAttack(self.Enemy)
				end
			-- Priority 0.5: Immediately rush to exact last-seen position BEFORE corpses, redisguising, or sabotage!
			elseif self.InvestigatePos and self.InvestigateType == "last_seen" and CurTime() < (self.InvestigateUntil or 0) then
				self:InvestigateLastKnownSpot(6.0)
			else
				-- Priority 1 when no prey is attacking: seek nearby unburned dead corpses to devour or reanimate!
				local corpse = self:FindNearestEdibleCorpse(650)
				if IsValid(corpse) then
					self:FeedOnCorpse(corpse)
					coroutine.yield()
				-- Priority 2 when truly isolated, healthy, and unseen: coalesce back into a disguised human stealth infected!
				elseif self.CanRedisguise and self:CanSafelyRedisguise() then
					THE_THING.RedisguiseMonster(self)
					return
				-- Priority 2.5: Occasionally sabotage an unattended Outpost 31 Main Generator or Security Camera!
				elseif self:TrySabotageGenerator() then
					coroutine.yield()
				elseif self:TrySabotageCamera() then
					coroutine.yield()
				else
					-- Priority 1.5: Investigate recent noise (gunfire, explosion, door opening, barricade sounds!)
					if self.InvestigatePos and CurTime() < (self.InvestigateUntil or 0) then
						self:InvestigateLastKnownSpot(4.5)
					else
					-- Eerie patrol / wandering when no prey is nearby (uses NavMesh Path("Follow") when available!)
					self:PlaySafeActivity({ ACT_WALK, ACT_IDLE })
					self.loco:SetDesiredSpeed(self.WalkSpeed or 115)

					local useNav = navmesh and navmesh.IsLoaded and navmesh.IsLoaded()
					local wanderGoal = self:GetPos() + Vector(math.Rand(-320, 320), math.Rand(-320, 320), 0)
					local wanderPath = nil

					if useNav then
						local areas = navmesh.Find(self:GetPos(), 640, 128, 128)
						if areas and #areas > 0 then
							local picked = areas[math.random(#areas)]
							if IsValid(picked) then
								wanderGoal = picked:GetRandomPoint()
							end
						end
						wanderPath = Path("Follow")
						wanderPath:SetMinLookAheadDistance(36)
						wanderPath:SetGoalTolerance(28)
						wanderPath:Compute(self, wanderGoal)
					end

					if CurTime() >= (self.NextIdleSound or 0) then
						self.NextIdleSound = CurTime() + math.Rand(5, 11)
						local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
						if snd then self:EmitSound(snd, 68, math.random(70, 95), 0.65) end
					end

					local wanderEnd = CurTime() + math.Rand(2.0, 4.0)
					while IsValid(self) and CurTime() < wanderEnd do
						if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
							self.loco:SetDesiredSpeed(0)
							self.loco:SetVelocity(vector_origin)
							break
						end
						local prey = self:FindNearestPrey(1100)
						if IsValid(prey) then
							self.Enemy = prey
							break
						end
						local door = self:FindBlockingDoor(78, wanderGoal)
						if IsValid(door) then
							if not (door:GetInternalVariable("m_bLocked") == true) and not IsValid(door.ThingBarricade) then
								-- Out-of-combat Things open unlocked doors normally instead of smashing!
								door:Fire("Open", "", 0)
								coroutine.wait(0.45)
							else
								self:SmashDoor(door)
								break
							end
						end
						if self:CheckMidAirFreeze() or self.loco:IsStuck() or self:CheckProgressStuck(wanderGoal) then
							self:RecoverFromStuck(wanderGoal)
							break
						end
						local nearFire, fireRepel = self:GetFireAvoidanceOffset(wanderGoal)
						if nearFire then
							local safe = self:ComputeSteerPoint(self:GetPos() + fireRepel)
							self.loco:Approach(safe, 1)
							self.loco:FaceTowards(safe)
						elseif useNav and wanderPath and wanderPath:IsValid() then
							wanderPath:Update(self)
						else
							local steer = self:ComputeSteerPoint(wanderGoal)
							self.loco:Approach(steer, 1)
							self.loco:FaceTowards(steer)
						end
						if self:GetPos():DistToSqr(wanderGoal) < 2500 then break end
						coroutine.yield()
					end
					end
				end
			end
		end

		coroutine.yield()
	end
end

AddCSLuaFile()

ENT.Base = "base_nextbot"
ENT.PrintName = "Siberian Husky"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false -- Registered via list.Set("NPC", "npc_thing_husky", ...)

function ENT:Initialize()
	if SERVER then
		local mdl = THE_THING and THE_THING.Config and THE_THING.Config.Models.Husky or "models/the_thing/husky.mdl"
		if util.IsValidModel(mdl) then
			self:SetModel(mdl)
		else
			self:SetModel("models/antlion.mdl")
		end

		self:SetHealth(80)
		self:SetMaxHealth(80)
		self:SetBloodColor(BLOOD_COLOR_RED)
		self:SetCollisionGroup(COLLISION_GROUP_NPC)

		self.loco:SetStepHeight(22)
		self.loco:SetJumpHeight(56)
		self.loco:SetDeathDropHeight(400)
		self.loco:SetAcceleration(500)
		self.loco:SetDeceleration(650)
		self.NextBarkTime = CurTime() + math.Rand(6, 14)
		self:StartActivity(ACT_IDLE)
	end
end

function ENT:PlayHuskyAct(act)
	local seq = self:SelectWeightedSequence(act)
	if seq and seq >= 0 and self:GetActivity() ~= act then
		self:StartActivity(act)
	end
end

function ENT:OnKilled(dmginfo)
	if SERVER then
		hook.Run("OnNPCKilled", self, dmginfo:GetAttacker(), dmginfo:GetInflictor())
		self:BecomeRagdoll(dmginfo)
	end
end

function ENT:MoveSimple(goalPos, speed, maxDur)
	self.loco:SetDesiredSpeed(speed)
	local endTime = CurTime() + (maxDur or 3.0)
	local useNav = navmesh and navmesh.IsLoaded and navmesh.IsLoaded()
	local path = useNav and Path("Follow") or nil
	if path then
		path:SetMinLookAheadDistance(180)
		path:SetGoalTolerance(32)
		path:Compute(self, goalPos)
	end

	while IsValid(self) and CurTime() < endTime do
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			return false
		end
		if self:GetPos():DistToSqr(goalPos) < (42 * 42) then
			return true
		end
		if path and path:IsValid() then
			path:Update(self)
			local vel = self.loco:GetVelocity()
			vel.z = 0
			if vel:LengthSqr() > 25 then
				self.loco:FaceTowards(self:GetPos() + vel)
			else
				self.loco:FaceTowards(goalPos)
			end
		else
			self.loco:Approach(goalPos, 1)
			self.loco:FaceTowards(goalPos)
		end
		if self.loco:IsStuck() then
			self.loco:ClearStuck()
			return false
		end
		coroutine.yield()
	end
	return false
end

function ENT:PerformHuskyBite(target)
	if not SERVER or not IsValid(target) then return end
	if CurTime() < (self.NextBiteTime or 0) then return end
	self.NextBiteTime = CurTime() + 0.95
	self.loco:FaceTowards(target:GetPos())
	self:PlayHuskyAct(ACT_MELEE_ATTACK1)

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.DogGrowl)
	if snd then self:EmitSound(snd, 84, math.random(108, 128), 0.9) end

	local dmg = DamageInfo()
	dmg:SetDamage(16)
	dmg:SetAttacker(self)
	dmg:SetInflictor(self)
	dmg:SetDamageType(DMG_SLASH)
	dmg:SetDamagePosition(target:WorldSpaceCenter())
	dmg:SetDamageForce((target:GetPos() - self:GetPos()):GetNormalized() * 14000 + Vector(0, 0, 3500))
	target:TakeDamageInfo(dmg)
	THE_THING.SpawnBloodBurst(target:WorldSpaceCenter(), 3, 0.65)
end

function ENT:ShouldFightThreat(threat)
	if not IsValid(threat) then return false end
	local cls = threat:GetClass()
	-- Brave sled dogs actively fight small/crawling Things (Spider-Heads, Blood Crawlers) or weakened Things!
	if cls == "npc_thing_spiderhead" or cls == "npc_thing_bloodcrawler" then
		return true
	end
	if cls == "npc_thing_blair" then
		return false -- Always flee the giant Apex Boss!
	end
	if threat:Health() <= 130 then
		return true
	end
	-- Fight to defend nearby humans/other huskies if threat gets close (< 180u)!
	if self:GetPos():DistToSqr(threat:GetPos()) < (180 * 180) then
		for _, ally in ipairs(ents.FindInSphere(self:GetPos(), 320)) do
			if ally ~= self and IsValid(ally) and (ally:IsPlayer() or ally:GetClass() == "npc_thing_husky" or (ally:IsNPC() and not THE_THING.IsThingMonster(ally))) then
				return true
			end
		end
	end
	return false
end

function ENT:RunBehaviour()
	while IsValid(self) do
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			self:PlayHuskyAct(ACT_IDLE)
			coroutine.wait(0.2)
			continue
		end
		local myPos = self:GetPos()

		-- Uninfected Huskies react to revealed Things: fight small/weak Things or defend allies, flee apex Things!
		local nearestThreat = nil
		if not THE_THING.IsInfected(self) then
			local bestD = 580 * 580
			for _, ent in ipairs(ents.FindInSphere(myPos, 580)) do
				if IsValid(ent) and THE_THING.IsThingMonster(ent) and ent:Health() > 0 and (not ent.GetIsTransformed or ent:GetIsTransformed()) then
					local d = myPos:DistToSqr(ent:GetPos())
					if d < bestD then
						bestD = d
						nearestThreat = ent
					end
				end
			end
		end

		if IsValid(nearestThreat) then
			if self:ShouldFightThreat(nearestThreat) then
				local dist = myPos:Distance(nearestThreat:GetPos())
				if dist <= 68 then
					self.loco:SetDesiredSpeed(0)
					self:PerformHuskyBite(nearestThreat)
					coroutine.wait(0.35)
				else
					self:PlayHuskyAct(ACT_RUN)
					self:MoveSimple(nearestThreat:GetPos(), 280, 0.85)
				end
			else
				local fleeDir = (myPos - nearestThreat:GetPos())
				fleeDir.z = 0
				if fleeDir:LengthSqr() < 1 then fleeDir = Vector(1, 0, 0) end
				fleeDir:Normalize()
				if CurTime() >= (self.NextBarkTime or 0) then
					self.NextBarkTime = CurTime() + 2.5
					local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.DogGrowl)
					if snd then self:EmitSound(snd, 82, math.random(125, 145), 0.85) end
				end
				self:PlayHuskyAct(ACT_RUN)
				self:MoveSimple(myPos + fleeDir * 420, 285, 1.6)
			end
		else
			-- Alert sled-dog behavior: mostly standing idle on all 4 paws & trotting around, occasional sit
			local roll = math.random(1, 10)
			if roll == 1 then
				-- Occasional grounded sit
				self.loco:SetDesiredSpeed(0)
				self:PlayHuskyAct(ACT_BUSY_SIT_GROUND)
				coroutine.wait(math.Rand(2.2, 4.0))
			elseif roll <= 6 then
				-- Alert 4-legs-planted standing idle (breathing + glancing + tail wag)
				self.loco:SetDesiredSpeed(0)
				self:PlayHuskyAct(ACT_IDLE)
				coroutine.wait(math.Rand(2.2, 4.2))
			else
				-- Trot to a nearby spot (or toward a nearby human/husky)
				local goal = myPos + Vector(math.Rand(-260, 260), math.Rand(-260, 260), 0)
				for _, ent in ipairs(ents.FindInSphere(myPos, 420)) do
					if ent ~= self and IsValid(ent) and (ent:IsPlayer() or ent:GetClass() == "npc_citizen" or ent:GetClass() == "npc_thing_husky") then
						if math.random(1, 3) == 1 then
							goal = ent:GetPos() + Vector(math.Rand(-55, 55), math.Rand(-55, 55), 0)
							break
						end
					end
				end
				self:PlayHuskyAct(ACT_WALK)
				self:MoveSimple(goal, 130, math.Rand(2.0, 3.8))
			end
		end

		coroutine.yield()
	end
end

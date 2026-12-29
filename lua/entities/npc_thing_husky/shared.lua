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

		self:SetHealth(85)
		self:SetMaxHealth(85)
		self:SetBloodColor(BLOOD_COLOR_RED)
		self:SetCollisionGroup(COLLISION_GROUP_NPC)

		self.loco:SetStepHeight(22)
		self.loco:SetJumpHeight(56)
		self.loco:SetDeathDropHeight(400)
		self.loco:SetAcceleration(520)
		self.loco:SetDeceleration(680)
		self.NextBarkTime = CurTime() + math.Rand(4, 9)
		self.NextImitationGrowl = CurTime() + 2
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
	local endTime = CurTime() + (maxDur or 2.8)
	local useNav = navmesh and navmesh.IsLoaded and navmesh.IsLoaded()
	local path = useNav and Path("Follow") or nil
	if path then
		path:SetMinLookAheadDistance(36)
		path:SetGoalTolerance(32)
		path:Compute(self, goalPos)
	end

	while IsValid(self) and CurTime() < endTime do
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			return false
		end
		if self:GetPos():DistToSqr(goalPos) < (44 * 44) then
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
	self.NextBiteTime = CurTime() + 0.90
	self.loco:FaceTowards(target:GetPos())
	self:PlayHuskyAct(ACT_MELEE_ATTACK1)

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.DogGrowl)
	if snd then self:EmitSound(snd, 84, math.random(108, 128), 0.9) end

	local dmg = DamageInfo()
	dmg:SetDamage(18)
	dmg:SetAttacker(self)
	dmg:SetInflictor(self)
	dmg:SetDamageType(DMG_SLASH)
	dmg:SetDamagePosition(target:WorldSpaceCenter())
	dmg:SetDamageForce((target:GetPos() - self:GetPos()):GetNormalized() * 14000 + Vector(0, 0, 3500))
	target:TakeDamageInfo(dmg)
	THE_THING.SpawnBloodBurst(target:WorldSpaceCenter(), 3, 0.65)
end

function ENT:CountNearbyPackAndThreats()
	local myPos = self:GetPos()
	local packCount = 0
	local threatCount = 0
	local nearestThreat, bestD = nil, 680 * 680
	for _, ent in ipairs(ents.FindInSphere(myPos, 680)) do
		if IsValid(ent) and ent ~= self then
			if ent:GetClass() == "npc_thing_husky" and ent:Health() > 0 then
				packCount = packCount + 1
			elseif THE_THING.IsThingMonster(ent) and ent:Health() > 0 and (not ent.GetIsTransformed or ent:GetIsTransformed()) then
				local cls = ent:GetClass()
				if cls ~= "npc_thing_spiderhead" and cls ~= "npc_thing_bloodcrawler" and cls ~= "npc_thing_severed_limb" then
					threatCount = threatCount + 1
				end
				local d = myPos:DistToSqr(ent:GetPos())
				if d < bestD then
					bestD = d
					nearestThreat = ent
				end
			end
		end
	end
	return packCount, threatCount, nearestThreat
end

function ENT:ShouldFightThreat(threat, packCount, threatCount)
	if not IsValid(threat) then return false end
	packCount = packCount or 0
	threatCount = threatCount or 0
	-- Low HP retreat (< 35% HP)
	if self:Health() < (self:GetMaxHealth() * 0.35) then return false end

	local cls = threat:GetClass()
	-- ALWAYS flee Apex & Mega Bosses!
	if cls == "npc_thing_blair" or cls == "npc_thing_amalgam" or cls == "npc_thing_trueform" then
		return false
	end
	-- Outnumbered by medium/large Things with no pack backing us up -> flee!
	if threatCount >= 2 and packCount < 2 then
		return false
	end
	-- Actively fight small/crawling Things!
	if cls == "npc_thing_spiderhead" or cls == "npc_thing_bloodcrawler" or cls == "npc_thing_severed_limb" then
		return true
	end
	-- Fight weakened Things or when backed by a husky pack!
	if threat:Health() <= 140 or (packCount >= 2 and threat:Health() <= 280) then
		return true
	end
	-- Defend nearby humans/huskies if a Thing gets close (< 200u)
	if self:GetPos():DistToSqr(threat:GetPos()) < (200 * 200) then
		for _, ally in ipairs(ents.FindInSphere(self:GetPos(), 320)) do
			if ally ~= self and IsValid(ally) and (ally:IsPlayer() or (ally:IsNPC() and not THE_THING.IsThingMonster(ally))) then
				return true
			end
		end
	end
	return false
end

-- NavMesh-aware escape destination: maximizes distance from threat AND prefers shelter near armed humans!
function ENT:FindSmartFleeSpot(threat)
	local myPos = self:GetPos()
	local tPos = IsValid(threat) and threat:GetPos() or myPos
	local away = myPos - tPos; away.z = 0
	if away:LengthSqr() < 1 then away = Vector(1, 0, 0) else away:Normalize() end

	local shelterPos = nil
	local bestShelterD = 1200
	for _, ent in ipairs(ents.FindInSphere(myPos, 1200)) do
		if IsValid(ent) and ((ent:IsPlayer() and ent:Alive()) or (ent:IsNPC() and ent:Health() > 0 and not THE_THING.IsThingMonster(ent) and THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(ent))) then
			local d = ent:GetPos():Distance(tPos)
			if d > 320 and d < bestShelterD then
				bestShelterD = d
				shelterPos = ent:GetPos()
			end
		end
	end

	if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
		local areas = navmesh.Find(myPos, 900, 240, 240)
		local bestPt, bestScore = nil, -1e9
		if areas then
			for _, a in ipairs(areas) do
				if IsValid(a) then
					local c = a:GetCenter()
					local dThreat = c:Distance(tPos)
					local dMe = c:Distance(myPos)
					local score = dThreat - dMe * 0.35
					if shelterPos then
						score = score - c:Distance(shelterPos) * 0.45
					end
					if dMe > 120 and score > bestScore then
						bestScore = score
						bestPt = c
					end
				end
			end
		end
		if bestPt then return bestPt end
	end

	return shelterPos or (myPos + away * 460)
end

-- Movie-accurate uneasy sensing of nearby disguised Imitations (growls & backs away without breaking stealth!)
function ENT:FindNearbyDisguisedImitation()
	local myPos = self:GetPos()
	for ent, rec in pairs(THE_THING.InfectedNPCs or {}) do
		if IsValid(ent) and not rec.erupting and myPos:DistToSqr(ent:GetPos()) <= (240 * 240) then
			if THE_THING.HasClearSight and THE_THING.HasClearSight(myPos + Vector(0, 0, 26), ent:WorldSpaceCenter(), { self, ent }) then
				return ent
			end
		end
	end
	for ply, _ in pairs(THE_THING.InfectedPlayers or {}) do
		if IsValid(ply) and ply:Alive() and myPos:DistToSqr(ply:GetPos()) <= (220 * 220) then
			if THE_THING.HasClearSight and THE_THING.HasClearSight(myPos + Vector(0, 0, 26), ply:WorldSpaceCenter(), { self, ply }) then
				return ply
			end
		end
	end
	return nil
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

		if not THE_THING.IsInfected(self) then
			local packCount, threatCount, nearestThreat = self:CountNearbyPackAndThreats()

			if IsValid(nearestThreat) then
				if self:ShouldFightThreat(nearestThreat, packCount, threatCount) then
					local dist = myPos:Distance(nearestThreat:GetPos())
					if dist <= 72 then
						self.loco:SetDesiredSpeed(0)
						self:PerformHuskyBite(nearestThreat)
						-- Hit-and-run sidestep so Huskies dodge clumsy swipes!
						local right = self:GetRight() * ((math.random(1, 2) == 1) and 95 or -95)
						self:PlayHuskyAct(ACT_RUN)
						self:MoveSimple(myPos + right, 295, 0.42)
					else
						self:PlayHuskyAct(ACT_RUN)
						self:MoveSimple(nearestThreat:GetPos(), 300, 0.75)
					end
				else
					if CurTime() >= (self.NextBarkTime or 0) then
						self.NextBarkTime = CurTime() + 2.2
						local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.DogGrowl)
						if snd then self:EmitSound(snd, 84, math.random(126, 148), 0.9) end
					end
					local fleeGoal = self:FindSmartFleeSpot(nearestThreat)
					self:PlayHuskyAct(ACT_RUN)
					self:MoveSimple(fleeGoal, 305, 1.5)
				end
				coroutine.yield()
				continue
			end

			-- Sense disguised Imitations nearby (1982 kennel clue!)
			local imit = self:FindNearbyDisguisedImitation()
			if IsValid(imit) then
				self.loco:FaceTowards(imit:GetPos())
				if CurTime() >= (self.NextImitationGrowl or 0) then
					self.NextImitationGrowl = CurTime() + math.Rand(2.4, 3.8)
					local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.DogGrowl)
					if snd then self:EmitSound(snd, 80, math.random(76, 94), 0.85) end
				end
				local back = (myPos - imit:GetPos()); back.z = 0
				if back:LengthSqr() > 1 and myPos:Distance(imit:GetPos()) < 150 then
					self:PlayHuskyAct(ACT_WALK)
					self:MoveSimple(myPos + back:GetNormalized() * 140, 125, 0.9)
				else
					self.loco:SetDesiredSpeed(0)
					self:PlayHuskyAct(ACT_IDLE)
					coroutine.wait(0.8)
				end
				coroutine.yield()
				continue
			end
		end

		-- Calm alert sled-dog behavior
		local roll = math.random(1, 10)
		if roll == 1 then
			self.loco:SetDesiredSpeed(0)
			self:PlayHuskyAct(ACT_BUSY_SIT_GROUND)
			coroutine.wait(math.Rand(2.2, 4.0))
		elseif roll <= 6 then
			self.loco:SetDesiredSpeed(0)
			self:PlayHuskyAct(ACT_IDLE)
			coroutine.wait(math.Rand(2.2, 4.2))
		else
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

		coroutine.yield()
	end
end

AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Blood Crawler"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false -- Spawns ONLY from positive infected blood tests!

ENT.ThingVariant = "bloodcrawler"
ENT.CanSplitSpiderHead = false
ENT.CanReviveCorpse = true
ENT.CanEvolveToBlair = false
ENT.CanRedisguise = false
ENT.StartsDocile = false

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.BloodCrawler
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)
	local mdl = THE_THING.Config.Models.BloodCrawler
	if vis == 2 and mdl and util.IsValidModel(mdl) then
		self:SetModel(mdl)
		self:SetModelScale(1.18, 0)
		self:SetMaterial("")
		self:SetColor(Color(210, 88, 92))
	elseif vis == 3 and mdl and util.IsValidModel(mdl) then
		self:SetModel(mdl)
		self:SetModelScale(0.90, 0)
		self:SetMaterial("")
		self:SetColor(Color(160, 56, 60))
	elseif mdl and util.IsValidModel(mdl) then
		self:SetModel(mdl)
		self:SetModelScale(1.0, 0)
		self:SetMaterial("")
		self:SetColor(Color(255, 255, 255))
	else
		self:SetModel("models/headcrabclassic.mdl")
		self:SetModelScale(0.55, 0)
		self:SetMaterial(THE_THING.Config.Models.FleshMaterial)
		self:SetColor(Color(150, 14, 18))
	end

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 1.2
	self.IsHiding = false
	self.IsRevealed = false
	self.HideSpot = nil
	self.HideProp = nil
	self.NextAmbushTime = CurTime() + 1.5

	self.loco:SetStepHeight(18)
	self.loco:SetJumpHeight(72)
	self.loco:SetDeathDropHeight(700)
	self.loco:SetAcceleration(950)
	self.loco:SetDeceleration(950)
end

function ENT:ApplyServerMutationVisuals()
	self.HasMutatedVisuals = true
end

function ENT:IsValidCrawlerVictim(ent)
	if not IsValid(ent) then return false end
	if not self:IsValidPrey(ent) then return false end
	-- Blood Crawler CANNOT attack Hazmat-suited players or NPCs!
	if THE_THING.CanBloodCrawlerAttack and not THE_THING.CanBloodCrawlerAttack(ent) then
		return false
	end
	return true
end

-- Search for a nearby prop (desk, crate, table, cabinet) or dark corner away from threats to hide under/behind!
function ENT:FindHideSpot()
	local myPos = self:GetPos()
	local nearestThreat = self:FindNearestPrey(900)
	local awayDir = IsValid(nearestThreat) and (myPos - nearestThreat:GetPos()) or VectorRand()
	awayDir.z = 0
	if awayDir:LengthSqr() < 1 then awayDir = Vector(1, 0, 0) end
	awayDir:Normalize()

	local bestProp, bestPos, bestScore = nil, nil, -1e9
	for _, prop in ipairs(ents.FindInSphere(myPos, 680)) do
		if IsValid(prop) and (prop:GetClass() == "prop_physics" or prop:GetClass() == "prop_dynamic") then
			local pPos = prop:GetPos()
			local d = myPos:Distance(pPos)
			if d > 48 and d < 660 then
				local score = 400 - d * 0.4
				if IsValid(nearestThreat) then
					score = score + pPos:Distance(nearestThreat:GetPos()) * 0.65
				end
				if score > bestScore then
					bestScore = score
					bestProp = prop
					bestPos = pPos + awayDir * 18
				end
			end
		end
	end

	if bestPos then
		return bestPos, bestProp
	end

	-- Fallback: flee into a corner away from threats
	local tr = util.TraceLine({
		start = myPos + Vector(0, 0, 14),
		endpos = myPos + awayDir * 360 + Vector(0, 0, 14),
		filter = self,
		mask = MASK_NPCSOLID_BRUSHONLY,
	})
	return tr.HitPos - awayDir * 24, nil
end

function ENT:OnInjured(dmginfo)
	self.IsRevealed = true
	self.IsHiding = false
	if self.BaseClass and self.BaseClass.OnInjured then
		self.BaseClass.OnInjured(self, dmginfo)
	end
end

-- Leap onto an un-suited victim and deliver a Delayed Infection!
function ENT:PerformCrawlerLeap(target)
	if not SERVER or not IsValid(target) then return false end
	if not self:IsValidCrawlerVictim(target) then return false end
	self.NextAmbushTime = CurTime() + 4.0

	local dir = (target:WorldSpaceCenter() - self:GetPos()):GetNormalized()
	self.loco:FaceTowards(target:GetPos())
	self:PlaySafeActivity({ ACT_MELEE_ATTACK1 })
	self.loco:Jump()
	self.loco:SetVelocity(dir * 460 + Vector(0, 0, 210))

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
	if snd then self:EmitSound(snd, 82, math.random(140, 165), 0.9) end

	-- Wait briefly for airborne lunge contact
	for i = 1, 7 do
		if not IsValid(self) or not IsValid(target) or self:Health() <= 0 then return false end
		if self:GetPos():Distance(target:GetPos()) <= 78 then
			local dmg = DamageInfo()
			dmg:SetDamage(self.MeleeDamage or 8)
			dmg:SetDamageType(DMG_SLASH)
			dmg:SetAttacker(self)
			dmg:SetInflictor(self)
			dmg:SetDamagePosition(target:WorldSpaceCenter())
			target:TakeDamageInfo(dmg)
			THE_THING.SpawnBloodBurst(target:WorldSpaceCenter(), 4, 0.8)

			if target:IsPlayer() then
				target:ViewPunch(Angle(4, math.Rand(-6, 6), 0))
			end

			local infected = THE_THING.ApplyDelayedInfection and THE_THING.ApplyDelayedInfection(target, self, "bloodcrawler") or false
			if infected then
				-- Blood Crawler burrows into / is absorbed by its new host and dies on infection!
				local absorb = THE_THING.RandomFrom(THE_THING.Config.Sounds.AssimilateQuiet)
				if absorb then target:EmitSound(absorb, 78, math.random(95, 118), 0.9) end
				THE_THING.SpawnBloodBurst(target:WorldSpaceCenter(), 6, 1.0)
				self.HasDied = true
				self:RemoveNPCTargetBullseye()
				self:Remove()
				return true
			end

			-- If target was already infected/incubating, slither away to hide again
			self.IsHiding = false
			self.IsRevealed = false
			self.HideSpot = nil
			return true
		end
		coroutine.wait(0.06)
	end
	return false
end

-- Signature Special: Silent Under-Door Slip (squeezes underneath closed unbarricaded doors in 1.2s!)
function ENT:TrySlipUnderDoor()
	if not SERVER or CurTime() < (self.NextDoorSlip or 0) then return false end
	local myPos = self:GetPos()
	local fwd = self:GetForward(); fwd.z = 0
	if fwd:LengthSqr() < 0.01 then return false end
	fwd:Normalize()

	local tr = util.TraceLine({
		start = myPos + Vector(0, 0, 12),
		endpos = myPos + Vector(0, 0, 12) + fwd * 48,
		filter = self,
		mask = MASK_SOLID,
	})
	if tr.Hit and IsValid(tr.Entity) then
		local cls = tr.Entity:GetClass()
		if (cls == "prop_door_rotating" or cls == "func_door" or cls == "func_door_rotating")
			and not (IsValid(tr.Entity.ThingBarricade) and not tr.Entity.ThingBarricade.IsBroken) then
			self.NextDoorSlip = CurTime() + 4.0
			self.loco:SetDesiredSpeed(0)
			local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.AssimilateQuiet)
			if snd then self:EmitSound(snd, 68, math.random(120, 145), 0.78) end
			coroutine.wait(1.2)
			if not IsValid(self) or self:Health() <= 0 then return false end
			local farPos = tr.HitPos + fwd * 42
			local trFit = util.TraceHull({
				start = farPos + Vector(0, 0, 6),
				endpos = farPos + Vector(0, 0, 6),
				mins = Vector(-8, -8, 0),
				maxs = Vector(8, 8, 16),
				filter = { self, tr.Entity },
				mask = MASK_NPCSOLID_BRUSHONLY,
			})
			if not trFit.StartSolid then
				self:SetPos(Vector(farPos.x, farPos.y, myPos.z + 2))
				return true
			end
		end
	end
	return false
end

function ENT:RunBehaviour()
	-- Brief frantic escape burst right after leaping out of the sizzling Petri Dish
	if self.SpawnedFromDish then
		self.SpawnedFromDish = false
		coroutine.wait(0.35)
	end

	while IsValid(self) do
		if self:Health() <= 0 then return end
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			self:PlaySafeActivity({ ACT_IDLE })
			coroutine.wait(0.2)
			continue
		end

		-- Check for immediate un-suited ambush opportunity!
		local opportunity = nil
		local bestDist = 170
		for _, ent in ipairs(ents.FindInSphere(self:GetPos(), self.IsRevealed and 320 or 165)) do
			if self:IsValidCrawlerVictim(ent) then
				local d = self:GetPos():Distance(ent:GetPos())
				if d < bestDist or (self.IsRevealed and d < 320) then
					bestDist = d
					opportunity = ent
				end
			end
		end

		-- Check if someone walked right up and spotted us while hiding (reveals us!)
		if self.IsHiding and not self.IsRevealed then
			local spotter = self:FindNearestPrey(145)
			if IsValid(spotter) then
				local tr = util.TraceLine({
					start = spotter:EyePos(),
					endpos = self:WorldSpaceCenter(),
					filter = { spotter, self },
					mask = MASK_SOLID_BRUSHONLY,
				})
				if not tr.Hit then
					self.IsRevealed = true
					self.IsHiding = false
				end
			end
		end

		if IsValid(opportunity) and CurTime() >= (self.NextAmbushTime or 0) then
			if self:GetPos():Distance(opportunity:GetPos()) < 160 then
				self:PerformCrawlerLeap(opportunity)
			else
				self:PlaySafeActivity({ ACT_RUN, ACT_WALK })
				self.loco:SetDesiredSpeed(self.RunSpeed or 310)
				local steer = self:ComputeSteerPoint(opportunity:GetPos())
				self.loco:Approach(steer, 1)
				self.loco:FaceTowards(steer)
			end
		elseif not self.IsHiding then
			-- Flee & slither under/behind a nearby prop or dark corner!
			if not self.HideSpot then
				self.HideSpot, self.HideProp = self:FindHideSpot()
			end
			if self.HideSpot then
				if self:GetPos():DistToSqr(self.HideSpot) < (46 * 46) then
					self.IsHiding = true
					self.loco:SetDesiredSpeed(0)
					self:PlaySafeActivity({ ACT_IDLE })
				else
					self:PlaySafeActivity({ ACT_RUN, ACT_WALK })
					self.loco:SetDesiredSpeed(self.RunSpeed or 310)
					local steer = self:ComputeSteerPoint(self.HideSpot)
					self.loco:Approach(steer, 1)
					self.loco:FaceTowards(steer)
					if self.loco:IsStuck() then
						if not self:TrySlipUnderDoor() then
							self.HideSpot = nil
							self:RecoverFromStuck()
						end
					end
				end
			end
		else
			-- Hiding quietly beneath/behind prop waiting for an un-suited victim to walk by
			self.loco:SetDesiredSpeed(0)
			self:PlaySafeActivity({ ACT_IDLE })
			if IsValid(self.HideProp) and self.HideProp:GetPos():DistToSqr(self:GetPos()) > (95 * 95) then
				-- Someone moved our hiding prop!
				self.IsHiding = false
				self.IsRevealed = true
				self.HideProp = nil
				self.HideSpot = nil
			end
			coroutine.wait(0.2)
		end

		coroutine.yield()
	end
end

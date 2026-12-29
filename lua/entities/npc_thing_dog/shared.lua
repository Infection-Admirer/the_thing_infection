AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Kennel / Dog-Thing"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "dog"
ENT.CanSplitSpiderHead = true
ENT.CanEvolveToBlair = false
ENT.StartsDocile = true

function ENT:ApplyEruptedDogVisual()
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)
	if vis == 2 then
		self:SetModel(THE_THING.Config.Models.DogThing)
		self:SetModelScale(1.10, 0.35)
		self:SetMaterial("")
		self:SetColor(Color(205, 96, 96))
	elseif vis == 3 then
		self:SetModel(THE_THING.Config.Models.DogThing)
		self:SetModelScale(1.05, 0.35)
		self:SetMaterial("")
		self:SetColor(Color(175, 145, 138))
	else
		self:SetModel(THE_THING.Config.Models.DogThing)
		self:SetModelScale(1.0, 0.35)
		self:SetMaterial("")
		self:SetColor(Color(255, 255, 255))
	end
end

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.DogThing
	local huskyMdl = THE_THING.Config.Models.Husky
	if not self.StartErupted and huskyMdl and util.IsValidModel(huskyMdl) then
		self:SetModel(huskyMdl)
		self:SetModelScale(1.0, 0)
		self:SetColor(Color(255, 255, 255))
	else
		self:ApplyEruptedDogVisual()
	end

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 0.8
	self.SpitCooldown = stats.SpitCooldown

	self.loco:SetStepHeight(24)
	self.loco:SetJumpHeight(74)
	self.loco:SetDeathDropHeight(550)
	self.loco:SetAcceleration(820)
	self.loco:SetDeceleration(880)

	if self.StartErupted then
		self:TriggerEruption(self.InitialEnemy)
	end
end

function ENT:MorphIntoImmobileThing(threat)
	if not SERVER or self.IsMorphingImmobile or self.HasDied then return nil end
	self.IsMorphingImmobile = true

	local pos = self:GetPos()
	local ang = self:GetAngles()
	local bio = self.GetBiomass and self:GetBiomass() or 0
	local wasOnFire = self:IsOnFire()
	local enemy = IsValid(threat) and threat or (IsValid(self.Enemy) and self.Enemy or nil)

	THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 14, 1.45)
	local snd1 = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
	local snd2 = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
	if snd1 then self:EmitSound(snd1, 98, math.random(84, 108), 1.0) end
	if snd2 then self:EmitSound(snd2, 95, math.random(76, 94), 0.95) end
	util.ScreenShake(pos, 5.5, 6, 0.85, 460)

	local imm = ents.Create("npc_thing_immobile")
	if not IsValid(imm) then
		self.IsMorphingImmobile = false
		return nil
	end

	imm:SetPos(pos + Vector(0, 0, 6))
	imm:SetAngles(Angle(0, ang.y, 0))
	imm.InitialBiomass = bio
	imm.InitialEnemy = IsValid(enemy) and enemy or nil
	imm.StartTransforming = true
	imm.TransformDuration = 1.4
	imm:Spawn()
	imm:Activate()

	if wasOnFire then
		imm:Ignite(4)
	end
	if THE_THING.TransferUndoOwnership then
		THE_THING.TransferUndoOwnership(self, imm)
	end
	if THE_THING.TriggerPackChainReveal then
		THE_THING.TriggerPackChainReveal(pos, enemy, imm)
	end

	self:RemoveNPCTargetBullseye()
	self:Remove()
	return imm
end

function ENT:TriggerEruption(threat)
	if not SERVER or self:GetIsTransformed() or self.IsMorphingImmobile then return end

	-- Configurable chance on Kennel eruption to split straight into the movie-accurate Immobile Grapple-Thing!
	local immChance = THE_THING.CVars.DogImmobileChance and THE_THING.CVars.DogImmobileChance:GetFloat() or 0.35
	if not self.StartErupted and immChance > 0 and math.Rand(0, 1) < immChance then
		self:MorphIntoImmobileThing(threat)
		return
	end

	self:SetIsTransformed(true)
	self:ApplyEruptedDogVisual()
	if self.CreateNPCTargetBullseye then self:CreateNPCTargetBullseye() end
	self:StartTransformation(1.8)
	if THE_THING.TriggerPackChainReveal then
		THE_THING.TriggerPackChainReveal(self:GetPos(), threat, self)
	end
	self.LastPreySeenTime = CurTime()

	if IsValid(threat) and self:IsValidPrey(threat) then
		self.Enemy = threat
	end

	THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 10, 1.3)
	local snd1 = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
	local snd2 = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
	if snd1 then self:EmitSound(snd1, 95, math.random(92, 112), 1.0) end
	if snd2 then self:EmitSound(snd2, 90, math.random(78, 96), 0.9) end
	util.ScreenShake(self:GetPos(), 4, 5, 0.7, 380)
end

function ENT:OnInjured(dmginfo)
	if SERVER and not self:GetIsTransformed() then
		self:TriggerEruption(dmginfo:GetAttacker())
	elseif SERVER and self:GetIsTransformed() and not self.HasRolledImmobileMorph and not self.IsMorphingImmobile and not self:IsOnFire() then
		-- When a transformed Dog-Thing takes heavy damage (< 50% HP), configurable one-time chance to mutate mid-fight into an Immobile Grapple-Thing!
		if self:Health() > 0 and self:Health() <= (self:GetMaxHealth() * 0.5) then
			self.HasRolledImmobileMorph = true
			local immChance = THE_THING.CVars.DogImmobileChance and THE_THING.CVars.DogImmobileChance:GetFloat() or 0.35
			if immChance > 0 and math.Rand(0, 1) < (immChance * 0.85) then
				self:MorphIntoImmobileThing(dmginfo:GetAttacker())
				return
			end
		end
	end
	if self.BaseClass and self.BaseClass.OnInjured then
		self.BaseClass.OnInjured(self, dmginfo)
	end
end

function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) or not self:GetIsTransformed() then return end
	self.NextSpitTime = CurTime() + (self.SpitCooldown or 5.2)

	-- Signature Special: Kennel Pack-Howl Rush (buffs nearby Things +20% speed for 5s) + Barbed Flesh Spine Cone!
	local myPos = self:GetPos()
	local howl = THE_THING.RandomFrom(THE_THING.Config.Sounds.DogGrowl)
	if howl then self:EmitSound(howl, 96, math.random(76, 94), 1.0) end
	if CurTime() >= (self.NextPackHowl or 0) then
		self.NextPackHowl = CurTime() + 10.0
		for _, ent in ipairs(ents.FindInSphere(myPos, 620)) do
			if IsValid(ent) and THE_THING.IsThingMonster(ent) and ent.RunSpeed and ent.RunSpeed > 0 then
				if not ent._PackBuffed then
					ent._PackBuffed = true
					local origRun = ent.RunSpeed
					ent.RunSpeed = origRun * 1.20
					timer.Simple(5.0, function()
						if IsValid(ent) then
							ent.RunSpeed = origRun
							ent._PackBuffed = nil
						end
					end)
				end
			end
		end
	end

	-- Spray a tight 3-spine barbed cone
	for _, yawOff in ipairs({ -10, 0, 10 }) do
		self:FireAcidSpit(target, yawOff)
	end
end

function ENT:RunBehaviour()
	while IsValid(self) do
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			self:PlaySafeActivity({ ACT_IDLE })
			coroutine.wait(0.2)
		elseif not self:GetIsTransformed() then
			-- Docile kennel stalking phase: erupts when aggressive mode is on, burning, or isolated with prey
			if self:IsOnFire() or THE_THING.CVars.AggressiveMode:GetBool() then
				self:TriggerEruption(self:FindNearestPrey(900))
			else
				local prey = self:FindNearestPrey(520)
				if IsValid(prey) then
					local dist = self:GetPos():Distance(prey:GetPos())
					local witnesses = THE_THING.CountWitnesses(self, prey, THE_THING.CVars.WitnessRadius:GetFloat())
					if dist < 135 and witnesses == 0 then
						self:TriggerEruption(prey)
					else
						self:PlaySafeActivity({ ACT_WALK, ACT_IDLE })
						self.loco:SetDesiredSpeed(self.WalkSpeed or 105)
						local steer = self:ComputeSteerPoint(prey:GetPos())
						self.loco:Approach(steer, 1)
						self.loco:FaceTowards(steer)
					end
				else
					self:PlaySafeActivity({ ACT_IDLE })
					if CurTime() >= (self.NextIdleSound or 0) then
						self.NextIdleSound = CurTime() + math.Rand(6, 12)
						local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.DogGrowl)
						if snd then self:EmitSound(snd, 65, math.random(85, 105), 0.6) end
					end
					coroutine.wait(0.35)
				end
			end
		else
			if self:IsTransforming() then
				self.loco:SetDesiredSpeed(0)
				self:PlaySafeActivity({ ACT_IDLE })
				coroutine.yield()
			else
				-- Transformed Kennel-Thing hunter loop
				self:RefreshPreyTarget(1800)

				if IsValid(self.Enemy) then
					self.LastPreySeenTime = CurTime()
					self:PlaySafeActivity({ ACT_RUN, ACT_WALK })
					local status = self:ChaseStep(self.Enemy, self.RunSpeed or 335, self.MeleeRange or 76)
					if status == "reached" and IsValid(self.Enemy) then
						self:PerformMeleeAttack(self.Enemy)
					end
				elseif self.InvestigatePos and CurTime() < (self.InvestigateUntil or 0) and self.InvestigateLastKnownSpot then
					self:InvestigateLastKnownSpot(6.0)
				else
					-- Isolated, healthy & unseen out of combat: can coalesce back into docile Husky disguise!
					if self:CanSafelyRedisguise() then
						local huskyMdl = THE_THING.Config.Models.Husky
						if huskyMdl and util.IsValidModel(huskyMdl) then
							self:SetIsTransformed(false)
							self:SetModel(huskyMdl)
							self:SetMaterial("")
							self:SetColor(Color(255, 255, 255))
							THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 4, 0.7)
							local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.AssimilateQuiet)
							if snd then self:EmitSound(snd, 70, 95, 0.75) end
						end
					else
						self:PlaySafeActivity({ ACT_WALK, ACT_IDLE })
						coroutine.wait(0.4)
					end
				end
			end
		end

		coroutine.yield()
	end
end

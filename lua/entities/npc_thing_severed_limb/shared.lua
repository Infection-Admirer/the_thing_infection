AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Severed Thing Limb"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "severed_limb"
ENT.CanSplitSpiderHead = false
ENT.CanReviveCorpse = false
ENT.CanEvolveToBlair = false
ENT.CanRedisguise = false
ENT.StartsDocile = false

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.SeveredLimb
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)

	local armMdl = THE_THING.Config.Models.SeveredLimbArm
	local legMdl = THE_THING.Config.Models.SeveredLimbLeg

	if vis == 2 and legMdl and util.IsValidModel(legMdl) then
		self:SetModel(legMdl)
		self:SetModelScale(1.0, 0)
		self:SetMaterial("")
		self:SetColor(Color(255, 255, 255))
	elseif vis == 3 and armMdl and util.IsValidModel(armMdl) then
		self:SetModel(armMdl)
		self:SetModelScale(1.08, 0)
		self:SetMaterial("")
		self:SetColor(Color(175, 68, 70))
	elseif armMdl and util.IsValidModel(armMdl) then
		self:SetModel(armMdl)
		self:SetModelScale(1.0, 0)
		self:SetMaterial("")
		self:SetColor(Color(255, 255, 255))
	else
		self:SetModel("models/headcrab.mdl")
		self:SetModelScale(0.65, 0)
		self:SetMaterial(THE_THING.Config.Models.FleshMaterial)
		self:SetColor(Color(165, 42, 46))
	end

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 0.72
	self.SpitCooldown = stats.LeapCooldown

	self.loco:SetStepHeight(18)
	self.loco:SetJumpHeight(74)
	self.loco:SetDeathDropHeight(650)
	self.loco:SetAcceleration(980)
	self.loco:SetDeceleration(920)
end

function ENT:ApplyServerMutationVisuals()
	self.HasMutatedVisuals = true
end

-- Signature 2011 Thing ability: Ankle-Snap Leap (deals 12 slash, slows prey, small delayed-infection roll)
function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) then return end
	if not self.loco or not self.loco:IsOnGround() then return end

	local myPos = self:GetPos()
	local targetPos = target:GetPos()
	local dist = myPos:Distance(targetPos)
	if dist < 90 or dist > 245 then return end

	local tr = util.TraceLine({
		start = myPos + Vector(0, 0, 14),
		endpos = target:WorldSpaceCenter(),
		filter = { self, target, self.NPCTargetBullseye },
		mask = MASK_SOLID_BRUSHONLY,
	})
	if tr.Hit then return end

	self.NextSpitTime = CurTime() + (self.SpitCooldown or 3.6)
	self.loco:FaceTowards(targetPos)
	self:PlaySafeActivity({ ACT_MELEE_ATTACK1 })

	local dir = targetPos - myPos
	dir.z = 0
	if dir:LengthSqr() < 1 then dir = self:GetForward() else dir:Normalize() end
	self.loco:Jump()
	self.loco:SetVelocity(dir * 465 + Vector(0, 0, 185))

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.SpiderSkitter)
	if snd then self:EmitSound(snd, 84, math.random(128, 152), 0.92) end

	local tName = "TheThing_LimbLeap_" .. self:EntIndex()
	timer.Create(tName, 0.06, 7, function()
		if not IsValid(self) or self.HasDied or self:Health() <= 0 or not IsValid(target) then
			timer.Remove(tName)
			return
		end
		if (target:IsPlayer() and not target:Alive()) or (not target:IsPlayer() and target:Health() <= 0) then
			timer.Remove(tName)
			return
		end
		if self:GetPos():Distance(target:GetPos()) <= 68 then
			timer.Remove(tName)
			local hitPos = target:WorldSpaceCenter()
			local dmg = DamageInfo()
			dmg:SetDamage(self.MeleeDamage or 12)
			dmg:SetDamageType(DMG_SLASH)
			dmg:SetAttacker(self)
			dmg:SetInflictor(self)
			dmg:SetDamagePosition(hitPos)
			target:TakeDamageInfo(dmg)
			THE_THING.SpawnBloodBurst(hitPos, 3, 0.7)
			if THE_THING.ApplyInfectionFluidSlow then
				THE_THING.ApplyInfectionFluidSlow(target, 2.5)
			end
			-- Signature Special: Ankle-Cripple Cling (clings to victim's shin for 2.5s slowing -45% and biting!)
			if not self.IsClinging and not (target:IsPlayer() and not target:Alive()) then
				self.IsClinging = true
				local origWalk = target:IsPlayer() and target:GetWalkSpeed() or nil
				local origRun = target:IsPlayer() and target:GetRunSpeed() or nil
				if target:IsPlayer() then
					target:SetWalkSpeed(math.max(55, math.Round(origWalk * 0.55)))
					target:SetRunSpeed(math.max(85, math.Round(origRun * 0.55)))
				end
				local cName = "TheThing_LimbCling_" .. self:EntIndex()
				local ticks = 0
				timer.Create(cName, 0.5, 5, function()
					ticks = ticks + 1
					if not IsValid(self) or self.HasDied or self:Health() <= 0 or not IsValid(target)
						or (target:IsPlayer() and not target:Alive()) or (not target:IsPlayer() and target:Health() <= 0) then
						timer.Remove(cName)
						if IsValid(target) and target:IsPlayer() and origWalk then
							target:SetWalkSpeed(origWalk)
							target:SetRunSpeed(origRun)
						end
						if IsValid(self) then self.IsClinging = false end
						return
					end
					self:SetPos(target:GetPos() + target:GetRight() * 12 + Vector(0, 0, 8))
					local bd = DamageInfo()
					bd:SetDamage(4)
					bd:SetDamageType(DMG_SLASH)
					bd:SetAttacker(self)
					bd:SetInflictor(self)
					bd:SetDamagePosition(target:GetPos() + Vector(0, 0, 14))
					target:TakeDamageInfo(bd)
					if ticks >= 5 then
						if target:IsPlayer() and origWalk then
							target:SetWalkSpeed(origWalk)
							target:SetRunSpeed(origRun)
						end
						self.IsClinging = false
					end
				end)
			end
			if target:IsPlayer() then
				target:ViewPunch(Angle(math.Rand(-4, 4), math.Rand(-6, 6), 0))
			end
			if (not target:IsPlayer() or THE_THING.CVars.PlayerInfection:GetBool()) and THE_THING.ApplyDelayedInfection then
				local rollOk = THE_THING.RollInfectionWithHazmat and THE_THING.RollInfectionWithHazmat(target, 0.22, 14) or (math.Rand(0, 1) < 0.22)
				if rollOk then
					THE_THING.ApplyDelayedInfection(target, self, "severed_limb")
				end
			end
		end
	end)
end

function ENT:OnRemove()
	if SERVER then
		timer.Remove("TheThing_LimbLeap_" .. self:EntIndex())
		timer.Remove("TheThing_LimbCling_" .. self:EntIndex())
	end
	if self.BaseClass and self.BaseClass.OnRemove then
		self.BaseClass.OnRemove(self)
	end
end

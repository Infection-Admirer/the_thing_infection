AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Assimilator Thing"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false -- Spawned via Spawnmenu NPCs list

ENT.ThingVariant = "assimilator"
ENT.CanSplitSpiderHead = true
ENT.CanEvolveToBlair = true
ENT.StartsDocile = false

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.Assimilator
	local hasVictim = isstring(self.InitialVictimModel) and self.InitialVictimModel ~= ""
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 4)
	self:SetVisualVariant(vis)

	if hasVictim then
		local mdl = THE_THING.ResolveNPCModel and THE_THING.ResolveNPCModel(self.InitialVictimModel) or self.InitialVictimModel
		if not mdl or not util.IsValidModel(mdl) then
			mdl = THE_THING.RandomFrom(THE_THING.Config.Models.AssimilatorFallback)
		end
		self:SetModel(mdl)
		self:SetSkin(self.InitialVictimSkin or 0)
		if istable(self.InitialBodygroups) then
			for idx, val in pairs(self.InitialBodygroups) do
				self:SetBodygroup(idx, val)
			end
		end
		if vis == 2 then
			self:SetModelScale(1.0, 0)
			self:SetColor(Color(215, 165, 162))
		elseif vis == 3 then
			self:SetModelScale(1.02, 0)
			self:SetColor(Color(208, 162, 162))
		elseif vis == 4 then
			self:SetModelScale(1.04, 0)
			self:SetColor(Color(198, 142, 140))
		end
	elseif vis == 2 then
		local medPool = { "models/Humans/Group03m/male_05.mdl", "models/Humans/Group03m/female_02.mdl" }
		local chosen = THE_THING.RandomFrom(medPool)
		self:SetModel(util.IsValidModel(chosen) and chosen or "models/Humans/Group03/male_04.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.0, 0)
		self:SetColor(Color(215, 165, 162))
	elseif vis == 3 then
		local altPool = { "models/Combine_Soldier.mdl", "models/Police.mdl" }
		local chosen = THE_THING.RandomFrom(altPool)
		self:SetModel(util.IsValidModel(chosen) and chosen or "models/Humans/Group03/male_04.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.02, 0)
		self:SetColor(Color(208, 162, 162))
	elseif vis == 4 then
		local civPool = { "models/Humans/Group01/male_02.mdl", "models/Humans/Group02/male_04.mdl" }
		local chosen = THE_THING.RandomFrom(civPool)
		self:SetModel(util.IsValidModel(chosen) and chosen or "models/Humans/Group03/male_04.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.04, 0)
		self:SetColor(Color(198, 142, 140))
	else
		local mdl = THE_THING.RandomFrom(THE_THING.Config.Models.AssimilatorFallback)
		self:SetModel(mdl)
	end
	self:StripHeadcrabBodygroups()

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 0.85
	self.SpitCooldown = stats.SpitCooldown

	self.loco:SetStepHeight(24)
	self.loco:SetJumpHeight(68)
	self.loco:SetDeathDropHeight(550)
	self.loco:SetAcceleration(700)
	self.loco:SetDeceleration(850)
end

function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) then return end
	self.NextSpitTime = CurTime() + (self.SpitCooldown or 6.5)

	local myPos = self:GetPos()
	local targetPos = target:GetPos()
	local dist = myPos:Distance(targetPos)
	self:SetNWFloat("TheThing_LastAttackTime", CurTime())

	-- Signature Special: Tendril Snare Dash (bursts forward leaving blood-spoor + whips slowing/aim-jolting tendril wrap)
	if dist <= 340 and dist >= 95 and self.loco:IsOnGround() and math.Rand(0, 1) < 0.65 then
		local dir = targetPos - myPos
		dir.z = 0
		if dir:LengthSqr() > 1 then dir:Normalize() else dir = self:GetForward() end
		self.loco:FaceTowards(targetPos)
		self.loco:Jump()
		self.loco:SetVelocity(dir * 520 + Vector(0, 0, 175))
		THE_THING.SpawnBloodBurst(myPos + Vector(0, 0, 16), 5, 1.0)
		local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
		if snd then self:EmitSound(snd, 90, math.random(95, 118), 0.92) end

		local tr = util.TraceLine({
			start = myPos + Vector(0, 0, 46),
			endpos = target:WorldSpaceCenter(),
			filter = { self, target, self.NPCTargetBullseye },
			mask = MASK_SOLID_BRUSHONLY,
		})
		if not tr.Hit then
			net.Start("TheThing_TendrilBeam")
				net.WriteEntity(self)
				net.WriteEntity(target)
				net.WriteVector(myPos + Vector(0, 0, 46))
				net.WriteVector(target:WorldSpaceCenter())
				net.WriteFloat(0.50)
			net.Broadcast()

			local dmg = DamageInfo()
			dmg:SetDamage(10)
			dmg:SetDamageType(DMG_SLASH)
			dmg:SetAttacker(self)
			dmg:SetInflictor(self)
			dmg:SetDamagePosition(target:WorldSpaceCenter())
			target:TakeDamageInfo(dmg)

			if THE_THING.ApplyInfectionFluidSlow then
				THE_THING.ApplyInfectionFluidSlow(target, 2.8)
			end
			if target:IsPlayer() then
				target:ViewPunch(Angle(math.Rand(-7, 7), math.Rand(-10, 10), math.Rand(-5, 5)))
				target:SetVelocity(-dir * 120 + Vector(0, 0, 80))
			end
		end
	else
		self:FireAcidSpit(target, 0)
	end
end

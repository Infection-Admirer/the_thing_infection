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
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or nil
	if not vis then
		if hasVictim and math.Rand(0, 1) < 0.5 then
			vis = 1
		else
			vis = math.random(1, 4)
		end
	end
	self:SetVisualVariant(vis)

	if vis == 2 then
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
		local mdl = self.InitialVictimModel
		if mdl and THE_THING.ResolveNPCModel then
			mdl = THE_THING.ResolveNPCModel(mdl)
		end
		if not mdl or not util.IsValidModel(mdl) then
			mdl = THE_THING.RandomFrom(THE_THING.Config.Models.AssimilatorFallback)
		end
		self:SetModel(mdl)
		if self.InitialVictimSkin then
			self:SetSkin(self.InitialVictimSkin)
		end
		if istable(self.InitialBodygroups) then
			for idx, val in pairs(self.InitialBodygroups) do
				self:SetBodygroup(idx, val)
			end
		end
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
	self.NextSpitTime = CurTime() + (self.SpitCooldown or 7)

	local dist = self:GetPos():Distance(target:GetPos())
	-- Mid-range pounce lunge or corrosive biomass spit
	if dist < 290 and self.loco:IsOnGround() and math.Rand(0, 1) < 0.5 then
		local lungeDir = (target:GetPos() - self:GetPos()):GetNormalized()
		self.loco:Jump()
		self.loco:SetVelocity(lungeDir * 440 + Vector(0, 0, 210))
		local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
		if snd then self:EmitSound(snd, 88, math.random(95, 118), 0.9) end
	else
		self:FireAcidSpit(target, 0)
	end
end

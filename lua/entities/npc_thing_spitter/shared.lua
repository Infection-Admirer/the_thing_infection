AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Bile-Spitter Thing"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "spitter"
ENT.CanSplitSpiderHead = false -- Balanced against non-fire Death Bile Rupture
ENT.CanReviveCorpse = true
ENT.CanEvolveToBlair = true
ENT.CanRedisguise = true
ENT.StartsDocile = false

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.SpitterThing
	local hasVictim = isstring(self.InitialVictimModel) and self.InitialVictimModel ~= ""
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)

	if hasVictim then
		local mdl = THE_THING.ResolveNPCModel(self.InitialVictimModel)
		if not mdl or not util.IsValidModel(mdl) then
			mdl = "models/Humans/Group03/male_06.mdl"
		end
		self:SetModel(mdl)
		self:SetSkin(self.InitialVictimSkin or 0)
		if istable(self.InitialBodygroups) then
			for idx, val in pairs(self.InitialBodygroups) do
				self:SetBodygroup(idx, val)
			end
		end
		self:SetModelScale(vis == 2 and 1.10 or (vis == 3 and 1.12 or 1.08), 0)
		self:SetColor(vis == 2 and Color(186, 208, 142) or (vis == 3 and Color(182, 204, 134) or Color(198, 212, 160)))
	elseif vis == 2 then
		local mdl = "models/Humans/Group03m/male_05.mdl"
		self:SetModel(util.IsValidModel(mdl) and mdl or "models/Humans/Group03/male_06.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.10, 0)
		self:SetColor(Color(186, 208, 142))
	elseif vis == 3 then
		local mdl = THE_THING.RandomFrom({ "models/Combine_Soldier.mdl", "models/Humans/Group02/male_04.mdl" })
		self:SetModel(util.IsValidModel(mdl) and mdl or "models/Humans/Group03/male_06.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.12, 0)
		self:SetColor(Color(182, 204, 134))
	else
		self:SetModel("models/Humans/Group03/male_06.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.08, 0)
		self:SetColor(Color(198, 212, 160))
	end
	self:StripHeadcrabBodygroups()

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 1.15
	self.SpitCooldown = stats.SpitCooldown

	self.loco:SetStepHeight(24)
	self.loco:SetJumpHeight(60)
	self.loco:SetDeathDropHeight(550)
	self.loco:SetAcceleration(620)
	self.loco:SetDeceleration(760)
end

-- Bile-Spitter mutation: bloated hunched ribcage, swollen gullet & engorged asymmetric bile-laden head!
function ENT:ApplyServerMutationVisuals()
	if not SERVER or self.HasMutatedVisuals then return end
	self.HasMutatedVisuals = true

	local boneTweaks = {
		["ValveBiped.Bip01_Head1"] = { scale = Vector(1.22, 1.28, 1.22), ang = Angle(-18, 8, -10) },
		["ValveBiped.Bip01_Neck1"] = { scale = Vector(1.42, 1.48, 1.48), ang = Angle(-10, 0, 0) },
		["ValveBiped.Bip01_Spine1"] = { scale = Vector(1.24, 1.32, 1.28), ang = Angle(16, 0, 0) },
		["ValveBiped.Bip01_Spine2"] = { scale = Vector(1.28, 1.38, 1.32), ang = Angle(18, 0, 0) },
		["ValveBiped.Bip01_L_UpperArm"] = { scale = Vector(1.05, 1.16, 1.16) },
		["ValveBiped.Bip01_R_UpperArm"] = { scale = Vector(1.05, 1.16, 1.16) },
	}
	for bName, cfg in pairs(boneTweaks) do
		local b = self:LookupBone(bName)
		if b and b >= 0 then
			self:ManipulateBoneScale(b, cfg.scale)
			if cfg.ang then self:ManipulateBoneAngles(b, cfg.ang) end
		end
	end
end

-- Signature Special: Triple Bile Barrage (-9°, 0°, +9° spread Infection Fluid volley)
function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) then return end
	local myPos = self:GetPos()
	local dist = myPos:Distance(target:GetPos())
	if dist < 140 or dist > 640 then return end

	local tr = util.TraceLine({
		start = myPos + Vector(0, 0, 50),
		endpos = target:WorldSpaceCenter(),
		filter = { self, target, self.NPCTargetBullseye },
		mask = MASK_SOLID_BRUSHONLY,
	})
	if tr.Hit then return end

	self.NextSpitTime = CurTime() + (self.SpitCooldown or 4.6)
	self.loco:FaceTowards(target:GetPos())
	if self:SelectWeightedSequence(ACT_MELEE_ATTACK1) >= 0 then
		self:RestartGesture(ACT_MELEE_ATTACK1)
	end
	self:SetNWFloat("TheThing_LastAttackTime", CurTime())

	self:EmitSound("npc/barnacle/barnacle_gulp2.wav", 88, math.random(74, 88), 0.96)
	self:SetNWInt("TheThing_AnimState", THE_THING.ANIM_SPECIAL or 2)
	timer.Simple(0.85, function()
		if IsValid(self) and self:GetNWInt("TheThing_AnimState", 0) == (THE_THING.ANIM_SPECIAL or 2) then
			self:SetNWInt("TheThing_AnimState", 0)
		end
	end)
	for _, yawOff in ipairs({ -9, 0, 9 }) do
		local spit = self:FireAcidSpit(target, yawOff)
		if IsValid(spit) then
			spit.LeaveAcidPool = true
		end
	end
end

-- Non-fire Death Bile Rupture: boils away harmlessly if killed with fire/explosives!
function ENT:OnKilled(dmginfo)
	if not SERVER or self.HasDied then return end

	local wasBlastKill = dmginfo and (dmginfo:IsDamageType(DMG_BLAST) or dmginfo:IsDamageType(DMG_BLAST_SURFACE))
		or (self.LastBlastTime and (CurTime() - self.LastBlastTime) < 1.6)
	local wasFireKill = wasBlastKill
		or (dmginfo and (dmginfo:IsDamageType(DMG_BURN) or dmginfo:IsDamageType(DMG_SLOWBURN) or dmginfo:IsDamageType(DMG_PLASMA)))
		or self:IsOnFire()
		or (self.LastBurnTime and (CurTime() - self.LastBurnTime) < 1.6)

	if not wasFireKill then
		local center = self:WorldSpaceCenter()
		self:EmitSound("physics/flesh/flesh_squishy_impact_hard2.wav", 90, math.random(78, 94), 0.95)
		THE_THING.SpawnBloodBurst(center, 9, 1.2)
		util.Decal("Blood", center + Vector(0, 0, 10), center - Vector(0, 0, 64))

		for _, ent in ipairs(ents.FindInSphere(center, 110)) do
			if IsValid(ent) and ent ~= self and self:IsValidPrey(ent) then
				local dmg = DamageInfo()
				dmg:SetDamage(10)
				dmg:SetDamageType(DMG_ACID)
				dmg:SetAttacker(self)
				dmg:SetInflictor(self)
				dmg:SetDamagePosition(ent:WorldSpaceCenter())
				ent:TakeDamageInfo(dmg)
				if THE_THING.ApplyInfectionFluidSlow then
					THE_THING.ApplyInfectionFluidSlow(ent, 3.0)
				end
			end
		end
	end

	if self.BaseClass and self.BaseClass.OnKilled then
		self.BaseClass.OnKilled(self, dmginfo)
	end
end

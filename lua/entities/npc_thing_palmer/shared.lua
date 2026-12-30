AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Palmer-Thing (Chest-Maw)"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "palmer"
ENT.CanSplitSpiderHead = true
ENT.CanEvolveToBlair = true
ENT.CanRedisguise = true
ENT.StartsDocile = false

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.PalmerThing
	local hasVictim = isstring(self.InitialVictimModel) and self.InitialVictimModel ~= ""
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)

	if hasVictim then
		local mdl = THE_THING.ResolveNPCModel(self.InitialVictimModel)
		if not mdl or not util.IsValidModel(mdl) then
			mdl = "models/Humans/Group03/male_07.mdl"
		end
		self:SetModel(mdl)
		self:SetSkin(self.InitialVictimSkin or 0)
		if istable(self.InitialBodygroups) then
			for idx, val in pairs(self.InitialBodygroups) do
				self:SetBodygroup(idx, val)
			end
		end
		self:SetModelScale(vis == 2 and 1.08 or 1.06, 0)
		self:SetColor(vis == 2 and Color(218, 168, 165) or (vis == 3 and Color(210, 162, 160) or Color(228, 198, 195)))
	elseif vis == 2 then
		local mdl = "models/Humans/Group03m/male_05.mdl"
		self:SetModel(util.IsValidModel(mdl) and mdl or "models/Humans/Group03/male_07.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.08, 0)
		self:SetColor(Color(218, 168, 165))
	elseif vis == 3 then
		local mdl = "models/Combine_Soldier.mdl"
		self:SetModel(util.IsValidModel(mdl) and mdl or "models/Humans/Group03/male_07.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.06, 0)
		self:SetColor(Color(210, 162, 160))
	else
		self:SetModel("models/Humans/Group03/male_07.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.06, 0)
		self:SetColor(Color(228, 198, 195))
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

	self.loco:SetStepHeight(26)
	self.loco:SetJumpHeight(72)
	self.loco:SetDeathDropHeight(600)
	self.loco:SetAcceleration(760)
	self.loco:SetDeceleration(820)
end

-- Palmer-Thing server mutation: snaps head violently backward & stretches forearms around split HL2 Chest-Maw!
function ENT:ApplyServerMutationVisuals()
	if not SERVER or self.HasMutatedVisuals then return end
	self.HasMutatedVisuals = true

	local boneTweaks = {
		["ValveBiped.Bip01_Head1"] = { scale = Vector(1.12, 1.18, 1.12), ang = Angle(-48, 14, 24) },
		["ValveBiped.Bip01_Neck1"] = { scale = Vector(1.45, 0.85, 0.85), ang = Angle(-24, 0, 12) },
		["ValveBiped.Bip01_Spine2"] = { scale = Vector(1.14, 1.24, 1.18), ang = Angle(14, 0, 0) },
		["ValveBiped.Bip01_L_Forearm"] = { scale = Vector(1.18, 0.90, 0.90) },
		["ValveBiped.Bip01_R_Forearm"] = { scale = Vector(1.18, 0.90, 0.90) },
	}
	for bName, cfg in pairs(boneTweaks) do
		local b = self:LookupBone(bName)
		if b and b >= 0 then
			self:ManipulateBoneScale(b, cfg.scale)
			if cfg.ang then self:ManipulateBoneAngles(b, cfg.ang) end
		end
	end
end

-- Custom Palmer-Thing Chest-Maw Tongue Lash: whips out a fleshy tongue beam to damage & yank prey inward!
function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) then return end
	local dist = self:GetPos():Distance(target:GetPos())
	if dist < 130 or dist > 480 then return end

	local startPos = self:GetPos() + Vector(0, 0, 50) + self:GetForward() * 14
	local endPos = target:WorldSpaceCenter()
	local tr = util.TraceLine({
		start = startPos,
		endpos = endPos,
		filter = { self, target },
		mask = MASK_SOLID_BRUSHONLY,
	})
	if tr.Hit then return end

	self.NextSpitTime = CurTime() + (self.SpitCooldown or 5.0)
	self.loco:FaceTowards(target:GetPos())
	if self:SelectWeightedSequence(ACT_MELEE_ATTACK1) >= 0 then
		self:RestartGesture(ACT_MELEE_ATTACK1)
	end

	net.Start("TheThing_TendrilBeam")
		net.WriteEntity(self)
		net.WriteEntity(target)
		net.WriteVector(startPos)
		net.WriteVector(endPos)
		net.WriteFloat(0.55)
	net.Broadcast()

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if snd then self:EmitSound(snd, 88, math.random(95, 118), 0.95) end

	local dmg = DamageInfo()
	dmg:SetDamage(16)
	dmg:SetAttacker(self)
	dmg:SetInflictor(self)
	dmg:SetDamageType(DMG_SLASH)
	dmg:SetDamagePosition(endPos)
	target:TakeDamageInfo(dmg)
	THE_THING.SpawnBloodBurst(endPos, 4, 0.9)

	-- Yank fleeing prey toward Palmer's snapping Chest-Maw!
	local pullDir = (self:GetPos() - target:GetPos())
	pullDir.z = 0
	if pullDir:LengthSqr() > 1 then
		pullDir:Normalize()
		if target:IsPlayer() then
			target:SetVelocity(pullDir * 390 + Vector(0, 0, 145))
		elseif target.loco then
			target.loco:SetVelocity(pullDir * 340 + Vector(0, 0, 125))
		else
			target:SetVelocity(pullDir * 300 + Vector(0, 0, 125))
		end
	end

	-- Signature upgrade: Chest-Maw Clamp — if prey is yanked within 95u, clamp down immediately for a heavy bite!
	timer.Simple(0.32, function()
		if not IsValid(self) or self.HasDied or self:Health() <= 0 or not IsValid(target) then return end
		if (target:IsPlayer() and not target:Alive()) or (not target:IsPlayer() and target:Health() <= 0) then return end
		if self:GetPos():Distance(target:GetPos()) <= 98 then
			local bitePos = target:WorldSpaceCenter()
			local biteDmg = DamageInfo()
			biteDmg:SetDamage(45)
			biteDmg:SetDamageType(DMG_SLASH)
			biteDmg:SetAttacker(self)
			biteDmg:SetInflictor(self)
			biteDmg:SetDamagePosition(bitePos)
			target:TakeDamageInfo(biteDmg)
			THE_THING.SpawnBloodBurst(bitePos, 8, 1.25)
			local crunch = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
			if crunch then self:EmitSound(crunch, 94, math.random(74, 92), 1.0) end
			self:SetNWFloat("TheThing_LastAttackTime", CurTime())
			if target:IsPlayer() then
				target:ViewPunch(Angle(14, math.Rand(-10, 10), math.Rand(-8, 8)))
			end
		end
	end)
end

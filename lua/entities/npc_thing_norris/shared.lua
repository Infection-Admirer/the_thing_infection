AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Norris-Thing (Stalker)"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "norris"
ENT.CanSplitSpiderHead = true
ENT.CanReviveCorpse = true
ENT.CanEvolveToBlair = true
ENT.CanRedisguise = true
ENT.StartsDocile = false

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.NorrisThing
	local hasVictim = isstring(self.InitialVictimModel) and self.InitialVictimModel ~= ""
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)

	if hasVictim then
		local mdl = THE_THING.ResolveNPCModel(self.InitialVictimModel)
		if not mdl or not util.IsValidModel(mdl) then
			mdl = "models/Humans/Group03/male_04.mdl"
		end
		self:SetModel(mdl)
		self:SetSkin(self.InitialVictimSkin or 0)
		if istable(self.InitialBodygroups) then
			for idx, val in pairs(self.InitialBodygroups) do
				self:SetBodygroup(idx, val)
			end
		end
		self:SetModelScale(vis == 2 and 0.98 or 0.96, 0)
		self:SetColor(vis == 2 and Color(208, 154, 158) or (vis == 3 and Color(212, 150, 150) or Color(218, 178, 180)))
	elseif vis == 2 then
		local mdl = "models/Humans/Group03m/male_05.mdl"
		self:SetModel(util.IsValidModel(mdl) and mdl or "models/Humans/Group03/male_04.mdl")
		self:SetSkin(0)
		self:SetModelScale(0.98, 0)
		self:SetColor(Color(208, 154, 158))
	elseif vis == 3 then
		local mdl = "models/Humans/Group01/male_04.mdl"
		self:SetModel(util.IsValidModel(mdl) and mdl or "models/Humans/Group03/male_04.mdl")
		self:SetSkin(0)
		self:SetModelScale(0.96, 0)
		self:SetColor(Color(212, 150, 150))
	else
		self:SetModel("models/Humans/Group03/male_04.mdl")
		self:SetSkin(0)
		self:SetModelScale(0.96, 0)
		self:SetColor(Color(218, 178, 180))
	end
	self:StripHeadcrabBodygroups()

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 0.68
	self.SpitCooldown = stats.SpitCooldown

	self.loco:SetStepHeight(26)
	self.loco:SetJumpHeight(82)
	self.loco:SetDeathDropHeight(650)
	self.loco:SetAcceleration(920)
	self.loco:SetDeceleration(880)
end

-- Norris-Thing (Stalker) mutation: gaunt stretched hunched frame, twisted cocked head & elongated slashing forearms!
function ENT:ApplyServerMutationVisuals()
	if not SERVER or self.HasMutatedVisuals then return end
	self.HasMutatedVisuals = true

	local boneTweaks = {
		["ValveBiped.Bip01_Head1"] = { scale = Vector(0.96, 1.06, 0.96), ang = Angle(14, -14, 16) },
		["ValveBiped.Bip01_Neck1"] = { scale = Vector(1.24, 0.84, 0.84), ang = Angle(10, -4, 6) },
		["ValveBiped.Bip01_Spine2"] = { scale = Vector(1.04, 0.90, 0.94), ang = Angle(14, 0, -4) },
		["ValveBiped.Bip01_L_UpperArm"] = { scale = Vector(1.12, 0.86, 0.86) },
		["ValveBiped.Bip01_R_UpperArm"] = { scale = Vector(1.12, 0.86, 0.86) },
		["ValveBiped.Bip01_L_Forearm"] = { scale = Vector(1.22, 0.84, 0.84) },
		["ValveBiped.Bip01_R_Forearm"] = { scale = Vector(1.22, 0.84, 0.84) },
		["ValveBiped.Bip01_L_Hand"] = { scale = Vector(1.20, 1.06, 1.06) },
		["ValveBiped.Bip01_R_Hand"] = { scale = Vector(1.20, 1.06, 1.06) },
	}
	for bName, cfg in pairs(boneTweaks) do
		local b = self:LookupBone(bName)
		if b and b >= 0 then
			self:ManipulateBoneScale(b, cfg.scale)
			if cfg.ang then self:ManipulateBoneAngles(b, cfg.ang) end
		end
	end
end

-- Signature Special: Predatory Pounce Lunge (high-speed leap that deals a single 18 DMG_SLASH hit on contact)
function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) then return end
	if not self.loco or not self.loco:IsOnGround() then return end

	local myPos = self:GetPos()
	local targetPos = target:GetPos()
	local dist = myPos:Distance(targetPos)
	if dist < 145 or dist > 385 then return end

	local tr = util.TraceLine({
		start = myPos + Vector(0, 0, 44),
		endpos = target:WorldSpaceCenter(),
		filter = { self, target, self.NPCTargetBullseye },
		mask = MASK_SOLID_BRUSHONLY,
	})
	if tr.Hit then return end

	local dir = targetPos - myPos
	dir.z = 0
	if dir:LengthSqr() < 1 then dir = self:GetForward() else dir:Normalize() end

	-- Indoor clearance guard: abort leap if a wall/jamb is right ahead, and lower arc under low ceilings
	local trWall = util.TraceHull({
		start = myPos + Vector(0, 0, 10),
		endpos = myPos + Vector(0, 0, 10) + dir * 48,
		mins = Vector(-13, -13, 0),
		maxs = Vector(13, 13, 58),
		filter = { self, target, self.NPCTargetBullseye },
		mask = MASK_NPCSOLID_BRUSHONLY,
	})
	if trWall.Hit or trWall.StartSolid then return end

	local trCeil = util.TraceLine({
		start = myPos + Vector(0, 0, 44),
		endpos = myPos + Vector(0, 0, 130),
		filter = { self, self.NPCTargetBullseye },
		mask = MASK_SOLID_BRUSHONLY,
	})
	local jumpZ = trCeil.Hit and 115 or 205

	self.NextSpitTime = CurTime() + (self.SpitCooldown or 5.2)
	self.loco:FaceTowards(targetPos)
	if self:SelectWeightedSequence(ACT_MELEE_ATTACK1) >= 0 then
		self:RestartGesture(ACT_MELEE_ATTACK1)
	end
	self:SetNWFloat("TheThing_LastAttackTime", CurTime())

	self.loco:Jump()
	self.loco:SetVelocity(dir * 520 + Vector(0, 0, jumpZ))

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
	if snd then self:EmitSound(snd, 90, math.random(112, 132), 0.95) end

	local tName = "TheThing_NorrisPounce_" .. self:EntIndex()
	local checksLeft = 7
	timer.Create(tName, 0.06, checksLeft, function()
		if not IsValid(self) or self.HasDied or self:Health() <= 0 or not IsValid(target) then
			timer.Remove(tName)
			return
		end
		if (target:IsPlayer() and not target:Alive()) or (not target:IsPlayer() and target:Health() <= 0) then
			timer.Remove(tName)
			return
		end
		if self:GetPos():Distance(target:GetPos()) <= 78 then
			timer.Remove(tName)
			local hitPos = target:WorldSpaceCenter()
			local dmg = DamageInfo()
			dmg:SetDamage(18)
			dmg:SetDamageType(DMG_SLASH)
			dmg:SetAttacker(self)
			dmg:SetInflictor(self)
			dmg:SetDamagePosition(hitPos)
			target:TakeDamageInfo(dmg)
			THE_THING.SpawnBloodBurst(hitPos, 5, 1.0)
			local tear = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
			if tear then self:EmitSound(tear, 86, math.random(105, 128), 0.92) end
			if target:IsPlayer() then
				target:ViewPunch(Angle(math.Rand(-6, 6), math.Rand(-10, 10), math.Rand(-4, 4)))
			end

			-- Signature upgrade: Shadow Stalk Bleed-Pounce applies a 4s Bleed DoT (5 dmg/sec)!
			if not (THE_THING.HasHazmat and THE_THING.HasHazmat(target)) then
				local bName = "TheThing_NorrisBleed_" .. target:EntIndex()
				local atk = self
				timer.Create(bName, 1.0, 4, function()
					if not IsValid(target) or (target:IsPlayer() and not target:Alive()) or (not target:IsPlayer() and target:Health() <= 0) then
						timer.Remove(bName)
						return
					end
					local bd = DamageInfo()
					bd:SetDamage(5)
					bd:SetDamageType(DMG_SLASH)
					bd:SetAttacker(IsValid(atk) and atk or game.GetWorld())
					bd:SetInflictor(IsValid(atk) and atk or game.GetWorld())
					bd:SetDamagePosition(target:WorldSpaceCenter())
					target:TakeDamageInfo(bd)
					THE_THING.SpawnBloodBurst(target:WorldSpaceCenter(), 2, 0.55)
				end)
			end
		end
	end)
end

function ENT:OnRemove()
	if SERVER then
		timer.Remove("TheThing_NorrisPounce_" .. self:EntIndex())
	end
	if self.BaseClass and self.BaseClass.OnRemove then
		self.BaseClass.OnRemove(self)
	end
end

AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Split-Face / Bennings-Thing"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "splitface"
ENT.CanSplitSpiderHead = true
ENT.CanEvolveToBlair = true
ENT.CanRedisguise = true
ENT.StartsDocile = false

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.SplitFaceThing
	local hasVictim = isstring(self.InitialVictimModel) and self.InitialVictimModel ~= ""
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)

	if hasVictim then
		local mdl = THE_THING.ResolveNPCModel(self.InitialVictimModel)
		if not mdl or not util.IsValidModel(mdl) then
			mdl = "models/Humans/Group03/male_09.mdl"
		end
		self:SetModel(mdl)
		self:SetSkin(self.InitialVictimSkin or 0)
		if istable(self.InitialBodygroups) then
			for idx, val in pairs(self.InitialBodygroups) do
				self:SetBodygroup(idx, val)
			end
		end
		self:SetModelScale(vis == 2 and 1.12 or (vis == 3 and 1.08 or 1.10), 0)
		self:SetColor(vis == 2 and Color(210, 158, 155) or (vis == 3 and Color(208, 174, 172) or Color(220, 185, 182)))
	elseif vis == 2 then
		local mdl = "models/Humans/Group01/male_07.mdl"
		self:SetModel(util.IsValidModel(mdl) and mdl or "models/Humans/Group03/male_09.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.12, 0)
		self:SetColor(Color(210, 158, 155))
	elseif vis == 3 then
		local mdl = THE_THING.RandomFrom({ "models/Humans/Group02/male_04.mdl", "models/Combine_Soldier.mdl" })
		self:SetModel(util.IsValidModel(mdl) and mdl or "models/Humans/Group03/male_09.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.08, 0)
		self:SetColor(Color(208, 174, 172))
	else
		self:SetModel("models/Humans/Group03/male_09.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.10, 0)
		self:SetColor(Color(220, 185, 182))
	end
	self:StripHeadcrabBodygroups()

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 1.0
	self.SpitCooldown = stats.SpitCooldown

	self.loco:SetStepHeight(26)
	self.loco:SetJumpHeight(66)
	self.loco:SetDeathDropHeight(600)
	self.loco:SetAcceleration(680)
	self.loco:SetDeceleration(760)
end

-- Split-Face / Bennings mutation: asymmetric hunched right shoulder + massively swollen Bennings right arm!
function ENT:ApplyServerMutationVisuals()
	if not SERVER or self.HasMutatedVisuals then return end
	self.HasMutatedVisuals = true

	local boneTweaks = {
		["ValveBiped.Bip01_Head1"] = { scale = Vector(1.15, 1.28, 1.12), ang = Angle(14, -22, 16) },
		["ValveBiped.Bip01_R_Clavicle"] = { scale = Vector(1.22, 1.22, 1.22) },
		["ValveBiped.Bip01_R_UpperArm"] = { scale = Vector(1.22, 1.18, 1.18) },
		["ValveBiped.Bip01_R_Forearm"] = { scale = Vector(1.24, 1.20, 1.20) },
		["ValveBiped.Bip01_R_Hand"] = { scale = Vector(1.32, 1.26, 1.26) },
	}
	for bName, cfg in pairs(boneTweaks) do
		local b = self:LookupBone(bName)
		if b and b >= 0 then
			self:ManipulateBoneScale(b, cfg.scale)
			if cfg.ang then self:ManipulateBoneAngles(b, cfg.ang) end
		end
	end
end

-- Iconic Bennings-Thing Crushing Cleave + Panic Shriek!
function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) then return end
	local myPos = self:GetPos()
	local dist = myPos:Distance(target:GetPos())
	if dist > 540 then return end

	self.NextSpitTime = CurTime() + (self.SpitCooldown or 6.0)
	self.loco:FaceTowards(target:GetPos())
	self:SetNWFloat("TheThing_LastAttackTime", CurTime())

	-- Close-range: Bennings Crushing Cleave (heavy right-arm arc, 2x door/barricade dmg, flings props & prey!)
	if dist <= 165 then
		local fwd = (target:GetPos() - myPos); fwd.z = 0
		if fwd:LengthSqr() < 1 then fwd = self:GetForward() else fwd:Normalize() end
		local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
		if roar then self:EmitSound(roar, 96, math.random(70, 86), 1.0) end
		self:EmitSound("physics/concrete/concrete_break2.wav", 92, 86, 0.9)
		util.ScreenShake(myPos, 7.5, 6, 0.7, 480)
		THE_THING.SpawnBloodBurst(myPos + fwd * 42 + Vector(0, 0, 38), 7, 1.15)

		for _, ent in ipairs(ents.FindInSphere(myPos + fwd * 56, 130)) do
			if IsValid(ent) and ent ~= self then
				if ent:GetClass() == "ent_thing_barricade" and not ent.IsBroken then
					ent:AddBreachWork(self, 3.0)
				elseif THE_THING.IsBreakableDoor and THE_THING.IsBreakableDoor(ent) then
					THE_THING.DamageAndBreakDoor(ent, self, 120, fwd)
				elseif ent:GetClass() == "prop_physics" then
					local phys = ent:GetPhysicsObject()
					if IsValid(phys) then
						phys:Wake()
						phys:ApplyForceCenter((fwd * 620 + Vector(0, 0, 220)) * math.min(phys:GetMass(), 140))
					end
				elseif self:IsValidPrey(ent) then
					local away = (ent:GetPos() - myPos); away.z = 0
					if away:LengthSqr() < 1 then away = fwd else away:Normalize() end
					local dmg = DamageInfo()
					dmg:SetDamage(44)
					dmg:SetDamageType(DMG_CLUB)
					dmg:SetAttacker(self)
					dmg:SetInflictor(self)
					dmg:SetDamagePosition(ent:WorldSpaceCenter())
					dmg:SetDamageForce(away * 34000 + Vector(0, 0, 11000))
					ent:TakeDamageInfo(dmg)
					if ent:IsPlayer() then
						ent:SetVelocity(away * 380 + Vector(0, 0, 185))
						ent:ViewPunch(Angle(10, math.Rand(-10, 10), math.Rand(-6, 6)))
					elseif ent.loco then
						ent.loco:SetVelocity(away * 320 + Vector(0, 0, 150))
					end
				end
			end
		end
		return
	end

	-- Mid-range: Panic Shriek that disorients & panics nearby uninfected human NPCs
	local snd1 = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
	local snd2 = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
	if snd1 then self:EmitSound(snd1, 98, math.random(74, 90), 1.0) end
	if snd2 then self:EmitSound(snd2, 95, math.random(86, 102), 0.9) end
	util.ScreenShake(myPos, 5.5, 6, 1.1, 560)

	for _, ent in ipairs(ents.FindInSphere(myPos, 420)) do
		if IsValid(ent) and ent ~= self and self:IsValidPrey(ent) then
			if ent:IsNPC() and ent.AddEntityRelationship then
				local targetBe = IsValid(self.NPCTargetBullseye) and self.NPCTargetBullseye or self
				ent:AddEntityRelationship(targetBe, D_FR, 95)
				if ent.SetSchedule then
					ent:SetSchedule(SCHED_TAKE_COVER_FROM_ENEMY)
				end
				timer.Simple(2.8, function()
					if IsValid(ent) and IsValid(self) and ent.AddEntityRelationship then
						local beNow = IsValid(self.NPCTargetBullseye) and self.NPCTargetBullseye or self
						ent:AddEntityRelationship(beNow, D_HT, 99)
					end
				end)
			elseif ent:IsPlayer() and ent:GetPos():Distance(myPos) < 260 then
				ent:ViewPunch(Angle(math.Rand(-6, 6), math.Rand(-9, 9), math.Rand(-4, 4)))
			end
		end
	end
end

-- Split-Face / Bennings follows the strict Biomass economy (biomass only from 50% kill-consume or corpse feeding).

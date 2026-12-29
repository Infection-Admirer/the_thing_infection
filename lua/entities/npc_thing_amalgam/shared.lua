AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Edvard-Adam Amalgam (Apex Boss)"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "amalgam"
ENT.CanSplitSpiderHead = true
ENT.CanReviveCorpse = true
ENT.CanEvolveToBlair = false
ENT.CanRedisguise = false
ENT.StartsDocile = false

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.AmalgamThing
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)

	local customMdl = THE_THING.Config.Models.AmalgamThing
	if vis == 2 and customMdl and util.IsValidModel(customMdl) then
		self:SetModel(customMdl)
		self:SetModelScale(1.08, 0)
		self:SetMaterial("")
		self:SetColor(Color(215, 128, 128))
	elseif vis == 3 and customMdl and util.IsValidModel(customMdl) then
		self:SetModel(customMdl)
		self:SetModelScale(1.04, 0)
		self:SetMaterial("")
		self:SetColor(Color(218, 185, 175))
	elseif customMdl and util.IsValidModel(customMdl) then
		self:SetModel(customMdl)
		self:SetModelScale(1.0, 0)
		self:SetMaterial("")
		self:SetColor(Color(255, 255, 255))
	else
		self:SetModel("models/Zombie/Fast.mdl")
		self:SetModelScale(1.38, 0)
		self:SetColor(Color(208, 132, 128))
	end
	self:StripHeadcrabBodygroups()

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.BaseRunSpeed = stats.RunSpeed
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 1.0
	self.SpitCooldown = stats.SpitCooldown
	self.NextTerrorRoar = CurTime() + 5.5
	self.NextScytheCleave = CurTime() + 4.0
	self.NextFission = CurTime() + 9.0
	self.FrenzyUntil = 0

	self.loco:SetStepHeight(32)
	self.loco:SetJumpHeight(78)
	self.loco:SetDeathDropHeight(750)
	self.loco:SetAcceleration(640)
	self.loco:SetDeceleration(760)

	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 104, 66, 1.0) end
end

function ENT:ApplyServerMutationVisuals()
	if not SERVER or self.HasMutatedVisuals then return end
	self.HasMutatedVisuals = true
	self:StripHeadcrabBodygroups()

	-- Preserve crisp sculpted proportions on the custom HL2 Amalgam model
	if string.lower(self:GetModel() or "") == "models/the_thing/amalgam_thing_v3.mdl" then
		return
	end

	local boneTweaks = {
		["ValveBiped.Bip01_Spine2"] = { scale = Vector(1.30, 1.44, 1.34), ang = Angle(16, -4, 6) },
		["ValveBiped.Bip01_L_UpperArm"] = { scale = Vector(1.42, 1.28, 1.28), ang = Angle(-16, 20, 14) },
		["ValveBiped.Bip01_R_UpperArm"] = { scale = Vector(1.48, 1.32, 1.32), ang = Angle(18, -22, -16) },
		["ValveBiped.Bip01_L_Forearm"] = { scale = Vector(1.45, 1.20, 1.20), ang = Angle(0, 12, 0) },
		["ValveBiped.Bip01_R_Forearm"] = { scale = Vector(1.48, 1.22, 1.22), ang = Angle(0, -14, 0) },
	}
	for bName, cfg in pairs(boneTweaks) do
		local b = self:LookupBone(bName)
		if b and b >= 0 then
			self:ManipulateBoneScale(b, cfg.scale)
			self:ManipulateBoneAngles(b, cfg.ang)
		end
	end
end

function ENT:Think()
	if self.BaseClass and self.BaseClass.Think then
		self.BaseClass.Think(self)
	end
	if SERVER and self.BaseRunSpeed then
		local desired = (CurTime() < (self.FrenzyUntil or 0)) and (self.BaseRunSpeed * 1.25) or self.BaseRunSpeed
		if self.RunSpeed ~= desired then
			self.RunSpeed = desired
		end
	end
end

function ENT:GrantConsumedBiomass(amount)
	if not SERVER then return end
	amount = math.max(1, amount or 1)
	local newBio = self:GetBiomass() + amount
	self:SetBiomass(newBio)
	self:SetHealth(math.min(self:GetMaxHealth(), self:Health() + 160))
	self.FrenzyUntil = CurTime() + 4.0
	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 100, 82, 0.95) end
	THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 8, 1.2)
	local req = THE_THING.CVars.TrueFormBiomass and THE_THING.CVars.TrueFormBiomass:GetInt() or 10
	if newBio >= req and not self.IsEvolving and not self.SeekingTrueFormSpace then
		self.SeekingTrueFormSpace = true
		THE_THING.BroadcastRadio(string.format("[WARNING] Edvard-Adam Amalgam reached %d Biomass — seeking open space for TRUE FORM!", newBio), Color(255, 65, 50))
		if THE_THING.HasTrueFormSpace(self:GetPos(), self) then
			self:EvolveIntoTrueForm()
		end
	end
end

function ENT:FindClearBudPos()
	local myPos = self:GetPos()
	local fwd = self:GetForward()
	fwd.z = 0
	if fwd:LengthSqr() < 0.01 then fwd = Vector(1, 0, 0) end
	fwd:Normalize()

	for _, deg in ipairs({ 25, -25, 70, -70, 115, -115, 165, -165 }) do
		local rad = math.rad(deg)
		local tryDir = Vector(fwd.x * math.cos(rad) - fwd.y * math.sin(rad), fwd.x * math.sin(rad) + fwd.y * math.cos(rad), 0)
		local cand = myPos + tryDir * 84 + Vector(0, 0, 18)
		local trWall = util.TraceHull({
			start = myPos + Vector(0, 0, 28),
			endpos = cand,
			mins = Vector(-12, -12, 0),
			maxs = Vector(12, 12, 20),
			filter = self,
			mask = MASK_NPCSOLID_BRUSHONLY,
		})
		if not trWall.Hit and not trWall.StartSolid then
			local trFloor = util.TraceHull({
				start = cand,
				endpos = cand - Vector(0, 0, 96),
				mins = Vector(-12, -12, 0),
				maxs = Vector(12, 12, 20),
				filter = self,
				mask = MASK_NPCSOLID_BRUSHONLY,
			})
			if trFloor.Hit and not trFloor.StartSolid then
				return trFloor.HitPos + Vector(0, 0, 4), tryDir
			end
		end
	end
	return nil, fwd
end

-- BOSS ABILITY 1: Sonic Terror Roar (layered twin-mouth shriek, shatters glass, panics NPCs, hurts close prey)
function ENT:PerformSonicTerrorRoar()
	if not SERVER then return false end
	self.NextTerrorRoar = CurTime() + (THE_THING.Config.Stats.AmalgamThing.ShriekCooldown or 11.0)
	self.NextSpitTime = CurTime() + 2.2

	local pos = self:GetPos()
	local snd1 = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	local snd2 = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
	if snd1 then self:EmitSound(snd1, 105, 64, 1.0) end
	if snd2 then self:EmitSound(snd2, 102, 88, 1.0) end
	util.ScreenShake(pos, 12, 8, 1.25, 760)

	-- Shatter all unbarricaded glass windows within 420u!
	for _, ent in ipairs(ents.FindInSphere(pos, 420)) do
		if IsValid(ent) then
			local cls = ent:GetClass()
			if (cls == "func_breakable" or cls == "func_breakable_surf") and not (IsValid(ent.ThingBarricade) and not ent.ThingBarricade.IsBroken) then
				ent:Fire("Break", "", 0)
			end
		end
	end

	-- Panic nearby uninfected NPCs and blast close prey with sonic shockwave
	for _, ent in ipairs(ents.FindInSphere(pos, 520)) do
		if IsValid(ent) and ent ~= self and self:IsValidPrey(ent) then
			local d = pos:Distance(ent:GetPos())
			if d < 260 then
				local dmg = DamageInfo()
				dmg:SetDamage(14)
				dmg:SetDamageType(DMG_SONIC)
				dmg:SetAttacker(self)
				dmg:SetInflictor(self)
				dmg:SetDamagePosition(ent:WorldSpaceCenter())
				ent:TakeDamageInfo(dmg)
				if ent:IsPlayer() then
					ent:ViewPunch(Angle(math.Rand(-9, 9), math.Rand(-12, 12), math.Rand(-6, 6)))
				end
			end
			if ent:IsNPC() and ent.AddEntityRelationship then
				local targetBe = IsValid(self.NPCTargetBullseye) and self.NPCTargetBullseye or self
				ent:AddEntityRelationship(targetBe, D_FR, 95)
				if ent.SetSchedule then ent:SetSchedule(SCHED_TAKE_COVER_FROM_ENEMY) end
				timer.Simple(2.6, function()
					if IsValid(ent) and IsValid(self) and ent.AddEntityRelationship then
						local beNow = IsValid(self.NPCTargetBullseye) and self.NPCTargetBullseye or self
						ent:AddEntityRelationship(beNow, D_HT, 99)
					end
				end)
			end
		end
	end
	return true
end

-- BOSS ABILITY 2: Scythe Cleave Leap (leaping arc slash hitting ALL prey in 135u landing radius!)
function ENT:PerformScytheCleave(target)
	if not SERVER or not IsValid(target) or not self.loco or not self.loco:IsOnGround() then return false end
	local myPos = self:GetPos()
	local targetPos = target:GetPos()
	local dist = myPos:Distance(targetPos)
	if dist < 140 or dist > 420 then return false end

	local tr = util.TraceLine({
		start = myPos + Vector(0, 0, 50),
		endpos = target:WorldSpaceCenter(),
		filter = { self, target, self.NPCTargetBullseye },
		mask = MASK_SOLID_BRUSHONLY,
	})
	if tr.Hit then return false end

	self.NextScytheCleave = CurTime() + (THE_THING.Config.Stats.AmalgamThing.CleaveCooldown or 7.0)
	self.NextSpitTime = CurTime() + 2.0
	self.loco:FaceTowards(targetPos)

	local dir = targetPos - myPos
	dir.z = 0
	if dir:LengthSqr() < 1 then dir = self:GetForward() else dir:Normalize() end
	self.loco:Jump()
	self.loco:SetVelocity(dir * 520 + Vector(0, 0, 235))

	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
	if roar then self:EmitSound(roar, 98, 76, 1.0) end

	local tName = "TheThing_AmalgamCleave_" .. self:EntIndex()
	local checksLeft = 10
	timer.Create(tName, 0.08, checksLeft, function()
		if not IsValid(self) or self.HasDied or self:Health() <= 0 then
			timer.Remove(tName)
			return
		end
		checksLeft = checksLeft - 1
		if checksLeft <= 6 and self.loco and self.loco:IsOnGround() then
			timer.Remove(tName)
			local landPos = self:GetPos()
			util.ScreenShake(landPos, 9, 7, 0.85, 560)
			self:EmitSound("physics/concrete/concrete_break2.wav", 96, 82, 0.95)
			THE_THING.SpawnBloodBurst(landPos + Vector(0, 0, 24), 10, 1.35)
			for _, ent in ipairs(ents.FindInSphere(landPos, 135)) do
				if IsValid(ent) and ent ~= self and self:IsValidPrey(ent) then
					local away = (ent:GetPos() - landPos)
					away.z = 0
					if away:LengthSqr() < 1 then away = dir else away:Normalize() end
					local dmg = DamageInfo()
					dmg:SetDamage(48)
					dmg:SetDamageType(DMG_SLASH)
					dmg:SetAttacker(self)
					dmg:SetInflictor(self)
					dmg:SetDamagePosition(ent:WorldSpaceCenter())
					dmg:SetDamageForce(away * 34000 + Vector(0, 0, 12000))
					ent:TakeDamageInfo(dmg)
					if ent:IsPlayer() then
						ent:SetVelocity(away * 390 + Vector(0, 0, 210))
						ent:ViewPunch(Angle(10, math.Rand(-9, 9), 0))
					elseif ent.loco then
						ent.loco:SetVelocity(away * 340 + Vector(0, 0, 180))
					end
					if (not ent:IsPlayer() or THE_THING.CVars.PlayerInfection:GetBool()) and THE_THING.ApplyDelayedInfection then
						local ok = THE_THING.RollInfectionWithHazmat and THE_THING.RollInfectionWithHazmat(ent, 0.35, 18) or (math.Rand(0, 1) < 0.35)
						if ok then
							THE_THING.ApplyDelayedInfection(ent, self, "amalgam_cleave")
						end
					end
				end
			end
		end
	end)
	return true
end

-- BOSS ABILITY 3: 5-Projectile Corrosive Bile Fan
function ENT:PerformBileFan(target)
	if not SERVER or not IsValid(target) then return false end
	self.NextSpitTime = CurTime() + (self.SpitCooldown or 5.5)
	self.loco:FaceTowards(target:GetPos())
	self:EmitSound("npc/barnacle/barnacle_gulp2.wav", 94, 70, 1.0)
	for _, yawOff in ipairs({ -18, -9, 0, 9, 18 }) do
		self:FireAcidSpit(target, yawOff)
	end
	return true
end

-- BOSS ABILITY 4: Biomass Fission (ejects 2 live Severed Thing Limbs or 1 Limb + 1 Blood Crawler!)
function ENT:PerformBiomassFission(target)
	if not SERVER then return false end
	local spawned = 0
	for i = 1, 2 do
		local budPos, budDir = self:FindClearBudPos()
		if budPos then
			local cls = (i == 2 and math.random(1, 2) == 1) and "npc_thing_bloodcrawler" or "npc_thing_severed_limb"
			local child = ents.Create(cls)
			if IsValid(child) then
				child:SetPos(budPos)
				child:SetAngles(budDir:Angle())
				child.InitialEnemy = IsValid(target) and target or nil
				child:Spawn()
				child:Activate()
				spawned = spawned + 1
			end
		end
	end
	if spawned > 0 then
		self.NextFission = CurTime() + (THE_THING.Config.Stats.AmalgamThing.FissionCooldown or 13.0)
		local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
		if snd then self:EmitSound(snd, 98, 76, 1.0) end
		THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 10, 1.3)
		return true
	end
	return false
end

function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) then return end
	local now = CurTime()
	local dist = self:GetPos():Distance(target:GetPos())

	if self:Health() < (self:GetMaxHealth() * 0.75) and now >= (self.NextFission or 0) then
		if self:PerformBiomassFission(target) then return end
	end

	if dist <= 500 and now >= (self.NextTerrorRoar or 0) then
		if self:PerformSonicTerrorRoar() then return end
	end

	if dist >= 140 and dist <= 420 and now >= (self.NextScytheCleave or 0) then
		if self:PerformScytheCleave(target) then return end
	end

	self:PerformBileFan(target)
end

function ENT:PerformMeleeAttack(target)
	if self.BaseClass and self.BaseClass.PerformMeleeAttack then
		self.BaseClass.PerformMeleeAttack(self, target)
	end
	if SERVER then
		util.ScreenShake(self:GetPos(), 6.5, 5.5, 0.55, 540)
	end
end

function ENT:OnRemove()
	if SERVER then
		timer.Remove("TheThing_AmalgamCleave_" .. self:EntIndex())
	end
	if self.BaseClass and self.BaseClass.OnRemove then
		self.BaseClass.OnRemove(self)
	end
end

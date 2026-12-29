AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Blair-Thing (Apex Boss)"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "blair"
ENT.CanSplitSpiderHead = true
ENT.CanEvolveToBlair = false
ENT.CanRedisguise = false
ENT.StartsDocile = false

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.BlairThing
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)

	if vis == 2 then
		self:SetModel("models/Zombie/Fast.mdl")
		self:SetModelScale(1.46, 0)
		self:SetColor(Color(185, 92, 92))
	elseif vis == 3 then
		self:SetModel("models/Zombie/Fast.mdl")
		self:SetModelScale(1.42, 0)
		self:SetColor(Color(215, 148, 142))
	else
		self:SetModel("models/Zombie/Fast.mdl")
		self:SetModelScale(1.40, 0)
		self:SetColor(Color(205, 125, 120))
	end
	self:StripHeadcrabBodygroups()

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 1.05
	self.SpitCooldown = stats.SpitCooldown
	self.NextSpiderSummon = CurTime() + 6
	self.NextGroundSlam = CurTime() + 4
	self.NextGrapple = CurTime() + 5
	self.NextTendrilStorm = CurTime() + 8
	self.NextBullRush = CurTime() + 7
	self.NextBiomassRegen = CurTime() + 12
	self.RegenUsesLeft = 2

	self.loco:SetStepHeight(32)
	self.loco:SetJumpHeight(68)
	self.loco:SetDeathDropHeight(700)
	self.loco:SetAcceleration(560)
	self.loco:SetDeceleration(720)

	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 102, 72, 1.0) end
end

function ENT:ApplyServerMutationVisuals()
	if not SERVER or self.HasMutatedVisuals then return end
	self.HasMutatedVisuals = true

	self:SetBodygroup(1, 0) -- Ensure headcrab stays stripped
	local boneTweaks = {
		["ValveBiped.Bip01_Spine2"] = { scale = Vector(1.24, 1.38, 1.28), ang = Angle(14, 6, -6) },
		["ValveBiped.Bip01_L_UpperArm"] = { scale = Vector(1.38, 1.24, 1.24), ang = Angle(-14, 18, 12) },
		["ValveBiped.Bip01_R_UpperArm"] = { scale = Vector(1.44, 1.28, 1.28), ang = Angle(16, -20, -14) },
		["ValveBiped.Bip01_L_Forearm"] = { scale = Vector(1.35, 1.15, 1.15), ang = Angle(0, 10, 0) },
		["ValveBiped.Bip01_R_Forearm"] = { scale = Vector(1.42, 1.20, 1.20), ang = Angle(0, -12, 0) },
	}
	for bName, cfg in pairs(boneTweaks) do
		local b = self:LookupBone(bName)
		if b and b >= 0 then
			self:ManipulateBoneScale(b, cfg.scale)
			self:ManipulateBoneAngles(b, cfg.ang)
		end
	end
end

-- Find a guaranteed clear spot OUTSIDE Blair-Thing's 1.48x bounding box so Spider-Heads NEVER spawn stuck inside Blair!
function ENT:FindClearBudPos()
	local myPos = self:GetPos()
	local fwd = self:GetForward()
	fwd.z = 0
	if fwd:LengthSqr() < 0.01 then fwd = Vector(1, 0, 0) end
	fwd:Normalize()

	local angles = { 0, 45, -45, 90, -90, 135, -135, 180 }
	for _, deg in ipairs(angles) do
		local dir = Angle(0, deg, 0):Forward()
		local rad = math.rad(deg)
		local tryDir = Vector(fwd.x * math.cos(rad) - fwd.y * math.sin(rad), fwd.x * math.sin(rad) + fwd.y * math.cos(rad), 0)
		local cand = myPos + tryDir * 82 + Vector(0, 0, 20)
		local trWall = util.TraceHull({
			start = myPos + Vector(0, 0, 32),
			endpos = cand,
			mins = Vector(-16, -16, 0),
			maxs = Vector(16, 16, 28),
			filter = self,
			mask = MASK_NPCSOLID_BRUSHONLY,
		})
		if not trWall.Hit and not trWall.StartSolid then
			local trFloor = util.TraceHull({
				start = cand,
				endpos = cand - Vector(0, 0, 96),
				mins = Vector(-16, -16, 0),
				maxs = Vector(16, 16, 28),
				filter = self,
				mask = MASK_NPCSOLID_BRUSHONLY,
			})
			if trFloor.Hit and not trFloor.StartSolid then
				return trFloor.HitPos + Vector(0, 0, 6), tryDir
			end
		end
	end
	return nil, fwd
end

-- BOSS ABILITY 1: Seismic Ground-Slam Shockwave (radial knockback, screen-shake & flying prop blast!)
function ENT:PerformGroundSlam()
	if not SERVER then return end
	self.NextGroundSlam = CurTime() + (THE_THING.Config.Stats.BlairThing.GroundSlamCooldown or 9.0)
	self.NextSpitTime = CurTime() + 2.2

	local pos = self:GetPos()
	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 102, 68, 1.0) end
	self:EmitSound("physics/concrete/concrete_break2.wav", 98, 72, 1.0)
	util.ScreenShake(pos, 11, 7, 1.1, 780)
	THE_THING.SpawnBloodBurst(pos + Vector(0, 0, 18), 10, 1.4)

	local ed = EffectData()
	ed:SetOrigin(pos + Vector(0, 0, 6))
	ed:SetScale(180)
	util.Effect("ThumperDust", ed, true, true)

	for _, ent in ipairs(ents.FindInSphere(pos, 275)) do
		if IsValid(ent) and ent ~= self then
			if self:IsValidPrey(ent) then
				local away = (ent:GetPos() - pos)
				local dist = away:Length()
				away.z = 0
				if away:LengthSqr() < 1 then away = Vector(1, 0, 0) end
				away:Normalize()
				local scale = math.Clamp(1 - (dist / 285), 0.35, 1.0)

				local dmg = DamageInfo()
				dmg:SetDamage(math.Round(34 * scale))
				dmg:SetAttacker(self)
				dmg:SetInflictor(self)
				dmg:SetDamageType(DMG_CLUB)
				dmg:SetDamagePosition(ent:WorldSpaceCenter())
				dmg:SetDamageForce(away * 32000 + Vector(0, 0, 14000))
				ent:TakeDamageInfo(dmg)

				if ent:IsPlayer() then
					ent:SetVelocity(away * (430 * scale) + Vector(0, 0, 240))
					ent:ViewPunch(Angle(10 * scale, math.Rand(-6, 6), 0))
				elseif ent.loco then
					ent.loco:SetVelocity(away * (380 * scale) + Vector(0, 0, 210))
				else
					ent:SetVelocity(away * (340 * scale) + Vector(0, 0, 180))
				end
			elseif ent:GetClass() == "prop_physics" then
				local phys = ent:GetPhysicsObject()
				if IsValid(phys) then
					local away = (ent:GetPos() - pos):GetNormalized()
					phys:ApplyForceCenter((away * 550 + Vector(0, 0, 280)) * math.min(phys:GetMass(), 140))
				end
			end
		end
	end
end

-- BOSS ABILITY 2: Tendril Grapple Lash (fires a dark-crimson whip beam that reels fleeing prey straight to Blair!)
function ENT:PerformTendrilGrapple(target)
	if not SERVER or not IsValid(target) then return false end
	local startPos = self:GetPos() + Vector(0, 0, 58) + self:GetForward() * 20
	local endPos = target:WorldSpaceCenter()
	local tr = util.TraceLine({
		start = startPos,
		endpos = endPos,
		filter = { self, target },
		mask = MASK_SOLID_BRUSHONLY,
	})
	if tr.Hit then return false end

	self.NextGrapple = CurTime() + (THE_THING.Config.Stats.BlairThing.GrappleCooldown or 7.5)
	self.NextSpitTime = CurTime() + 2.0
	self.loco:FaceTowards(target:GetPos())

	net.Start("TheThing_TendrilBeam")
		net.WriteEntity(self)
		net.WriteEntity(target)
		net.WriteVector(startPos)
		net.WriteVector(endPos)
		net.WriteFloat(0.68)
	net.Broadcast()

	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 96, 86, 0.95) end
	local tear = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if tear then target:EmitSound(tear, 88, 92, 0.95) end

	local dmg = DamageInfo()
	dmg:SetDamage(16)
	dmg:SetAttacker(self)
	dmg:SetInflictor(self)
	dmg:SetDamageType(DMG_SLASH)
	dmg:SetDamagePosition(endPos)
	target:TakeDamageInfo(dmg)
	THE_THING.SpawnBloodBurst(endPos, 5, 1.0)

	local pullDir = (self:GetPos() - target:GetPos())
	pullDir.z = 0
	if pullDir:LengthSqr() > 1 then
		pullDir:Normalize()
		if target:IsPlayer() then
			target:SetVelocity(pullDir * 490 + Vector(0, 0, 190))
			target:ViewPunch(Angle(-6, math.Rand(-5, 5), 0))
		elseif target.loco then
			target.loco:SetVelocity(pullDir * 430 + Vector(0, 0, 160))
		else
			target:SetVelocity(pullDir * 390 + Vector(0, 0, 160))
		end
	end
	return true
end

-- BOSS ABILITY 3: Tendril Storm (lashes up to 4 visible prey simultaneously & reels the farthest inward!)
function ENT:PerformTendrilStorm()
	if not SERVER then return false end
	local myPos = self:GetPos()
	local startPos = myPos + Vector(0, 0, 62)
	local candidates = {}
	for _, ent in ipairs(ents.FindInSphere(myPos, 440)) do
		if IsValid(ent) and ent ~= self and self:IsValidPrey(ent) then
			local tr = util.TraceLine({
				start = startPos,
				endpos = ent:WorldSpaceCenter(),
				filter = { self, ent, self.NPCTargetBullseye },
				mask = MASK_SOLID_BRUSHONLY,
			})
			if not tr.Hit then
				table.insert(candidates, { ent = ent, dist = myPos:Distance(ent:GetPos()) })
			end
		end
	end
	if #candidates == 0 then return false end
	table.sort(candidates, function(a, b) return a.dist > b.dist end)

	self.NextTendrilStorm = CurTime() + (THE_THING.Config.Stats.BlairThing.TendrilStormCooldown or 11.5)
	self.NextSpitTime = CurTime() + 2.4

	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 102, 78, 1.0) end
	util.ScreenShake(myPos, 8, 6, 0.8, 600)

	local count = math.min(4, #candidates)
	for i = 1, count do
		local tgt = candidates[i].ent
		local endPos = tgt:WorldSpaceCenter()
		net.Start("TheThing_TendrilBeam")
			net.WriteEntity(self)
			net.WriteEntity(tgt)
			net.WriteVector(startPos)
			net.WriteVector(endPos)
			net.WriteFloat(0.72)
		net.Broadcast()

		local dmg = DamageInfo()
		dmg:SetDamage(20)
		dmg:SetAttacker(self)
		dmg:SetInflictor(self)
		dmg:SetDamageType(DMG_SLASH)
		dmg:SetDamagePosition(endPos)
		tgt:TakeDamageInfo(dmg)
		THE_THING.SpawnBloodBurst(endPos, 4, 0.9)
		if tgt:IsPlayer() then
			tgt:ViewPunch(Angle(math.Rand(-8, 8), math.Rand(-9, 9), math.Rand(-5, 5)))
		end

		if i == 1 then
			local pullDir = (myPos - tgt:GetPos())
			pullDir.z = 0
			if pullDir:LengthSqr() > 1 then
				pullDir:Normalize()
				if tgt:IsPlayer() then
					tgt:SetVelocity(pullDir * 510 + Vector(0, 0, 200))
				elseif tgt.loco then
					tgt.loco:SetVelocity(pullDir * 440 + Vector(0, 0, 175))
				else
					tgt:SetVelocity(pullDir * 400 + Vector(0, 0, 175))
				end
			end
		end
	end
	return true
end

-- BOSS ABILITY 4: Bull-Rush Charge (high-speed smash through doors, barricades & props!)
function ENT:PerformBullRushCharge(target)
	if not SERVER or not IsValid(target) then return false end
	local myPos = self:GetPos()
	local targetPos = target:GetPos()
	local dist = myPos:Distance(targetPos)
	if dist < 260 or dist > 680 then return false end

	local tr = util.TraceLine({
		start = myPos + Vector(0, 0, 48),
		endpos = target:WorldSpaceCenter(),
		filter = { self, target, self.NPCTargetBullseye },
		mask = MASK_SOLID_BRUSHONLY,
	})
	if tr.Hit then return false end

	self.NextBullRush = CurTime() + (THE_THING.Config.Stats.BlairThing.ChargeCooldown or 10.5)
	self.NextSpitTime = CurTime() + 2.2

	local dir = targetPos - myPos
	dir.z = 0
	if dir:LengthSqr() < 1 then dir = self:GetForward() else dir:Normalize() end
	self.loco:FaceTowards(targetPos)

	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 105, 62, 1.0) end
	util.ScreenShake(myPos, 7, 5, 0.7, 650)

	local hitAlready = {}
	local tName = "TheThing_BlairCharge_" .. self:EntIndex()
	timer.Create(tName, 0.08, 11, function()
		if not IsValid(self) or self.HasDied or self:Health() <= 0 or self:IsOnFire() then
			timer.Remove(tName)
			return
		end
		local pos = self:GetPos()
		if self.loco then
			self.loco:SetVelocity(dir * 540 + Vector(0, 0, 20))
		end
		-- Smash blocking doors, barricades & props along charge path
		for _, ent in ipairs(ents.FindInSphere(pos + dir * 48, 86)) do
			if IsValid(ent) and ent ~= self then
				if ent:GetClass() == "ent_thing_barricade" and not ent.IsBroken then
					ent:ShatterBarricade(self)
				elseif THE_THING.IsBreakableDoor and THE_THING.IsBreakableDoor(ent) then
					THE_THING.DamageAndBreakDoor(ent, self, 160, dir)
				elseif ent:GetClass() == "prop_physics" then
					local phys = ent:GetPhysicsObject()
					if IsValid(phys) then
						phys:Wake()
						phys:ApplyForceCenter((dir * 680 + Vector(0, 0, 260)) * math.min(phys:GetMass(), 140))
					end
				elseif not hitAlready[ent] and self:IsValidPrey(ent) then
					hitAlready[ent] = true
					local dmg = DamageInfo()
					dmg:SetDamage(42)
					dmg:SetDamageType(DMG_CLUB)
					dmg:SetAttacker(self)
					dmg:SetInflictor(self)
					dmg:SetDamagePosition(ent:WorldSpaceCenter())
					dmg:SetDamageForce(dir * 38000 + Vector(0, 0, 14000))
					ent:TakeDamageInfo(dmg)
					THE_THING.SpawnBloodBurst(ent:WorldSpaceCenter(), 6, 1.1)
					if ent:IsPlayer() then
						ent:SetVelocity(dir * 480 + Vector(0, 0, 240))
						ent:ViewPunch(Angle(12, math.Rand(-8, 8), 0))
					elseif ent.loco then
						ent.loco:SetVelocity(dir * 420 + Vector(0, 0, 210))
					end
				end
			end
		end
	end)
	return true
end

-- BOSS ABILITY 5: Biomass Regeneration (heals +220 HP & ejects a Blood Crawler or Severed Limb unless interrupted by fire!)
function ENT:PerformBiomassRegen()
	if not SERVER or self:IsOnFire() or (self.RegenUsesLeft or 0) <= 0 then return false end
	self.RegenUsesLeft = self.RegenUsesLeft - 1
	self.NextBiomassRegen = CurTime() + (THE_THING.Config.Stats.BlairThing.RegenCooldown or 18.0)
	self.NextSpitTime = CurTime() + 2.6

	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 100, 64, 1.0) end
	THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 10, 1.3)

	local tName = "TheThing_BlairRegen_" .. self:EntIndex()
	local ticks = 0
	timer.Create(tName, 0.4, 5, function()
		if not IsValid(self) or self.HasDied or self:Health() <= 0 or self:IsOnFire() then
			timer.Remove(tName)
			return
		end
		ticks = ticks + 1
		self:SetHealth(math.min(self:GetMaxHealth(), self:Health() + 44))
		THE_THING.SpawnBloodBurst(self:WorldSpaceCenter(), 4, 0.9)
		if ticks == 5 then
			local budPos, budDir = self:FindClearBudPos()
			if budPos then
				local spawnCls = (math.random(1, 2) == 1) and "npc_thing_severed_limb" or "npc_thing_bloodcrawler"
				local child = ents.Create(spawnCls)
				if IsValid(child) then
					child:SetPos(budPos)
					child:SetAngles(budDir:Angle())
					child.InitialEnemy = IsValid(self.Enemy) and self.Enemy or nil
					child:Spawn()
					child:Activate()
				end
			end
		end
	end)
	return true
end

function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) then return end
	local now = CurTime()
	local dist = self:GetPos():Distance(target:GetPos())

	-- Priority 0: Emergency Biomass Regeneration below 55% HP when not burning
	if self:Health() < (self:GetMaxHealth() * 0.55) and (self.RegenUsesLeft or 0) > 0 and not self:IsOnFire() and now >= (self.NextBiomassRegen or 0) then
		if self:PerformBiomassRegen() then return end
	end

	-- Priority 1: Multi-target Tendril Storm
	if dist <= 430 and now >= (self.NextTendrilStorm or 0) then
		if self:PerformTendrilStorm() then return end
	end

	-- Priority 2: Close-mid range Seismic Ground-Slam Shockwave!
	if dist <= 260 and now >= (self.NextGroundSlam or 0) then
		self:PerformGroundSlam()
		return
	end

	-- Priority 3: Bull-Rush Charge through doors/barricades at mid-long distance
	if dist >= 270 and dist <= 660 and now >= (self.NextBullRush or 0) then
		if self:PerformBullRushCharge(target) then return end
	end

	-- Priority 4: Mid-long range Tendril Grapple Lash to reel fleeing prey back in!
	if dist >= 240 and dist <= 680 and now >= (self.NextGrapple or 0) then
		if self:PerformTendrilGrapple(target) then
			return
		end
	end

	-- Priority 5: 3-way corrosive biomass barrage + clear-space Spider-Head or Severed Limb bud-off
	self.NextSpitTime = now + (self.SpitCooldown or 4.2)
	self:FireAcidSpit(target, -10)
	self:FireAcidSpit(target, 0)
	self:FireAcidSpit(target, 10)

	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 95, math.random(70, 88), 0.9) end

	-- Periodically bud off a live Norris Spider-Head or Severed Thing Limb OUTSIDE Blair's hull!
	if self:Health() < (self:GetMaxHealth() * 0.78) and now >= (self.NextSpiderSummon or 0) then
		local budPos, budDir = self:FindClearBudPos()
		if budPos then
			self.NextSpiderSummon = now + THE_THING.Config.Stats.BlairThing.SpawnSpiderCooldown
			if math.random(1, 3) == 1 then
				local limb = ents.Create("npc_thing_severed_limb")
				if IsValid(limb) then
					limb:SetPos(budPos)
					limb:SetAngles(budDir:Angle())
					limb.InitialEnemy = IsValid(target) and target or nil
					limb:Spawn()
					limb:Activate()
				end
			else
				THE_THING.TrySpawnSpiderHead(budPos, budDir:Angle(), target, false, true, budDir)
			end
		end
	end
end

function ENT:OnRemove()
	if SERVER then
		timer.Remove("TheThing_BlairCharge_" .. self:EntIndex())
		timer.Remove("TheThing_BlairRegen_" .. self:EntIndex())
	end
	if self.BaseClass and self.BaseClass.OnRemove then
		self.BaseClass.OnRemove(self)
	end
end

function ENT:GrantConsumedBiomass(amount)
	if not SERVER then return end
	amount = math.max(1, amount or 1)
	local newBio = self:GetBiomass() + amount
	self:SetBiomass(newBio)
	self:SetHealth(math.min(self:GetMaxHealth(), self:Health() + 180))
	local req = THE_THING.CVars.TrueFormBiomass and THE_THING.CVars.TrueFormBiomass:GetInt() or 10
	if newBio >= req and not self.IsEvolving and not self.SeekingTrueFormSpace then
		self.SeekingTrueFormSpace = true
		THE_THING.BroadcastRadio(string.format("[WARNING] Blair-Thing reached %d Biomass — seeking open space for TRUE FORM!", newBio), Color(255, 65, 50))
		if THE_THING.HasTrueFormSpace(self:GetPos(), self) then
			self:EvolveIntoTrueForm()
		end
	end
end

function ENT:PerformMeleeAttack(target)
	if self.BaseClass and self.BaseClass.PerformMeleeAttack then
		self.BaseClass.PerformMeleeAttack(self, target)
	end
	if SERVER then
		util.ScreenShake(self:GetPos(), 6, 5, 0.55, 520)
	end
end

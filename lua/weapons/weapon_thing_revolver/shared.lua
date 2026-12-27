AddCSLuaFile()

SWEP.PrintName = "Outpost .357 Revolver"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Fire | RMB: ADS | B / E+R: Ammo (.357 Magnum / Hollow Point / Incendiary / Armor-Piercing / Ratshot) | R: Reload"
SWEP.Category = "The Thing"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 1
SWEP.SlotPos = 2
SWEP.Weight = 5
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = 6
SWEP.Primary.DefaultClip = 18
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "357"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.ViewModel = Model("models/weapons/c_357.mdl")
SWEP.WorldModel = Model("models/weapons/w_357.mdl")
SWEP.UseHands = true

-- Iron-sight offset calibrated for Valve c_357.mdl
SWEP.IronSightsPos = Vector(-4.68, -2.5, 0.72)
SWEP.IronSightsAng = Vector(0.1, -0.1, 0)

SWEP.IsThingRevolver = true
SWEP.AmmoSwitchTime = 1.65

SWEP.AmmoModes = {
	{
		id = 1,
		name = ".357 Magnum",
		color = Color(235, 195, 95),
		pellets = 1,
		dmg = 44,
		force = 14,
		clipCap = 6,
		reserveCost = 1,
		fireDelay = 0.48,
		recoilMult = 1.0,
		reloadDelayMult = 1.0,
		switchTimeMult = 0.90,
		adsSpeedMult = 1.05,
		spreadHip = 0.022,
		spreadADS = 0.004,
		maxRange = 4096,
		tracer = nil,
		hudNote = "BALANCED",
	},
	{
		id = 2,
		name = "Hollow Point",
		color = Color(240, 110, 95),
		pellets = 1,
		dmg = 58,
		force = 20,
		clipCap = 6,
		reserveCost = 1,
		fireDelay = 0.54,
		recoilMult = 1.22,
		reloadDelayMult = 1.05,
		switchTimeMult = 1.0,
		adsSpeedMult = 1.0,
		spreadHip = 0.028,
		spreadADS = 0.006,
		maxRange = 1400,
		tracer = nil,
		hudNote = "HIGH FLESH / SHORT",
	},
	{
		id = 3,
		name = "Incendiary",
		color = Color(255, 148, 42),
		pellets = 1,
		dmg = 36,
		force = 12,
		clipCap = 4,
		reserveCost = 2,
		fireDelay = 0.62,
		recoilMult = 1.28,
		reloadDelayMult = 1.25,
		switchTimeMult = 1.20,
		adsSpeedMult = 0.90,
		spreadHip = 0.032,
		spreadADS = 0.010,
		maxRange = 1200,
		tracer = "AirboatGunTracer",
		hudNote = "FIRE KILL / HOT",
	},
	{
		id = 4,
		name = "Armor-Piercing",
		color = Color(125, 215, 255),
		pellets = 1,
		dmg = 48,
		force = 22,
		clipCap = 5,
		reserveCost = 2,
		fireDelay = 0.58,
		recoilMult = 1.38,
		reloadDelayMult = 1.20,
		switchTimeMult = 1.15,
		adsSpeedMult = 0.92,
		spreadHip = 0.030,
		spreadADS = 0.002,
		maxRange = 4096,
		tracer = "Tracer",
		hudNote = "PIERCES RESIST / ADS",
	},
	{
		id = 5,
		name = "Ratshot",
		color = Color(175, 235, 130),
		pellets = 6,
		dmg = 9,
		force = 5,
		clipCap = 6,
		reserveCost = 1,
		fireDelay = 0.38,
		recoilMult = 0.78,
		reloadDelayMult = 0.92,
		switchTimeMult = 0.90,
		adsSpeedMult = 1.12,
		spreadHip = 0.082,
		spreadADS = 0.052,
		maxRange = 380,
		tracer = nil,
		hudNote = "CQC SWARM / 380u",
	},
}

function SWEP:CanBePickedUpByNPCs()
	return true
end

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "IronSights")
	self:NetworkVar("Bool", 1, "Reloading")
	self:NetworkVar("Float", 0, "ReloadEnd")
	self:NetworkVar("Float", 1, "SwitchStart")
	self:NetworkVar("Float", 2, "SwitchEnd")
	self:NetworkVar("Int", 0, "AmmoMode")
	self:NetworkVar("Int", 1, "PendingAmmoMode")
end

function SWEP:GetAmmoSpecById(idx)
	local modes = self.AmmoModes or {}
	local c = math.Clamp(idx or 1, 1, #modes)
	return modes[c] or modes[1]
end

function SWEP:GetActiveAmmoSpec()
	return self:GetAmmoSpecById(self:GetAmmoMode())
end

function SWEP:IsSwitchingAmmo()
	return self:GetSwitchEnd() > CurTime() and self:GetPendingAmmoMode() > 0
end

function SWEP:GetMaxClipForMode(modeId)
	local spec = modeId and self:GetAmmoSpecById(modeId) or self:GetActiveAmmoSpec()
	return spec.clipCap or self.Primary.ClipSize
end

function SWEP:GetReserveCostForMode(modeId)
	local spec = modeId and self:GetAmmoSpecById(modeId) or self:GetActiveAmmoSpec()
	return math.max(1, spec.reserveCost or 1)
end

function SWEP:Initialize()
	-- "pistol" holdtype maps directly to Valve HL2 npc_citizen's native smooth pistol walk/run/aim/shoot animations!
	self:SetHoldType("pistol")
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetReloadEnd(0)
	self:SetSwitchStart(0)
	self:SetSwitchEnd(0)
	self:SetAmmoMode(1)
	self:SetPendingAmmoMode(0)
	self.ADSBlend = 0
	self.NextAmmoSwitch = 0
	self.NextSwitchFoley = 0
end

function SWEP:Equip(newOwner)
	self:SetHoldType("pistol")
	if SERVER and IsValid(newOwner) and newOwner:IsNPC() and newOwner.CapabilitiesAdd then
		newOwner:CapabilitiesAdd(CAP_WEAPON_RANGE_ATTACK1)
	end
end

function SWEP:Deploy()
	self:SetHoldType("pistol")
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetReloadEnd(0)
	self:SetSwitchStart(0)
	self:SetSwitchEnd(0)
	self:SetPendingAmmoMode(0)
	self:SendWeaponAnim(ACT_VM_DRAW)
	self:SetNextPrimaryFire(CurTime() + 0.55)
	self:SetNextSecondaryFire(CurTime() + 0.55)
	return true
end

function SWEP:Holster()
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetReloadEnd(0)
	self:SetSwitchStart(0)
	self:SetSwitchEnd(0)
	self:SetPendingAmmoMode(0)
	self.ADSBlend = 0
	return true
end

function SWEP:IsInfiniteAmmo()
	return THE_THING and THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
end

function SWEP:CycleAmmoMode(owner)
	if not IsValid(owner) or not owner:IsPlayer() then return end
	local now = CurTime()
	if now < (self.NextAmmoSwitch or 0) then return end
	self.NextAmmoSwitch = now + 0.25

	local modes = self.AmmoModes
	local current = self:GetAmmoMode()
	local baseIdx = self:IsSwitchingAmmo() and self:GetPendingAmmoMode() or current
	local nextIdx = (baseIdx % #modes) + 1
	if nextIdx == current then
		nextIdx = (nextIdx % #modes) + 1
	end

	local nextSpec = self:GetAmmoSpecById(nextIdx)
	local switchDur = (self.AmmoSwitchTime or 1.65) * (nextSpec.switchTimeMult or 1.0)
	self:SetPendingAmmoMode(nextIdx)
	self:SetSwitchStart(now)
	self:SetSwitchEnd(now + switchDur)
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetReloadEnd(0)
	self:SetNextPrimaryFire(now + switchDur + 0.10)
	self:SetNextSecondaryFire(now + switchDur + 0.10)
	self:SendWeaponAnim(ACT_VM_RELOAD)
	self.NextSwitchFoley = now + 0.42

	if SERVER then
		self:EmitSound("weapons/357/357_reload1.wav", 70, math.random(96, 106), 0.85)
	end
end

function SWEP:CanPrimaryAttack()
	if self:IsSwitchingAmmo() or self:GetReloading() then return false end
	local owner = self:GetOwner()
	local maxClip = self:GetMaxClipForMode()
	if self:Clip1() <= 0 then
		if IsValid(owner) and owner:IsNPC() then
			self:SetClip1(maxClip)
			return true
		end
		if self:IsInfiniteAmmo() then
			self:SetClip1(maxClip)
			return true
		end
		self:EmitSound("weapons/clipempty_pistol.wav", 68, 100)
		self:SetNextPrimaryFire(CurTime() + 0.35)
		return false
	end
	return true
end

function SWEP:IsTrapperOwner()
	local owner = self:GetOwner()
	return IsValid(owner) and (owner.ThingSpecialistRole == "trapper" or owner.ThingSpecialistRole == "combine_trapper")
end

function SWEP:IsSecurityOwner()
	local owner = self:GetOwner()
	return IsValid(owner) and owner.ThingSpecialistRole == "security"
end

function SWEP:GetNPCBurstSettings()
	if self:IsTrapperOwner() then
		return 1, 1, 1.45
	elseif self:IsSecurityOwner() then
		return 1, 2, 0.55
	end
	return 1, 1, 0.85
end

function SWEP:GetNPCRestTimes()
	if self:IsTrapperOwner() then
		return 1.35, 2.05
	elseif self:IsSecurityOwner() then
		return 0.45, 0.80
	end
	return 0.75, 1.25
end

function SWEP:GetNPCBulletSpread(proficiency)
	if self:IsSecurityOwner() then
		return 0.9
	end
	return 2.5
end

function SWEP:FireMagnumShot(owner, src, dir)
	if not IsValid(owner) then return end
	local isNPC = owner:IsNPC()
	local spec = isNPC and self:GetAmmoSpecById(1) or self:GetActiveAmmoSpec()
	local modeId = spec.id or 1

	self:SetNextPrimaryFire(CurTime() + (spec.fireDelay or 0.48))
	if not isNPC and not self:IsInfiniteAmmo() then
		self:TakePrimaryAmmo(1)
	elseif isNPC and self:Clip1() <= 0 then
		self:SetClip1(self:GetMaxClipForMode(1))
	end

	local ads = (not isNPC) and self:GetIronSights()
	local spread = ads and (spec.spreadADS or 0.004) or ((isNPC and self:IsSecurityOwner()) and 0.008 or (spec.spreadHip or 0.022))
	local isIncendiary = (owner.ThingIncendiaryRounds == true) or (modeId == 3)
	local dmg = isNPC and 44 or (spec.dmg or 44)
	local force = spec.force or 14
	local wep = self

	local bullet = {
		Num = spec.pellets or 1,
		Src = src,
		Dir = dir,
		Spread = Vector(spread, spread, 0),
		Distance = spec.maxRange or 4096,
		Tracer = 1,
		TracerName = isIncendiary and "AirboatGunTracer" or spec.tracer,
		Force = force,
		Damage = dmg,
		Attacker = owner,
		Inflictor = self,
	}

	if modeId == 2 then
		-- HOLLOW POINT: high flesh impact + subtle micro-flinch on unarmored Things; reduced vs armored Combine/Hazmat
		bullet.Callback = function(atk, tr, dmginfo)
			if not SERVER or not tr.Hit or not IsValid(tr.Entity) then return end
			local ent = tr.Entity
			local cls = ent:GetClass()
			local armored = (cls == "npc_combine_s" or cls == "npc_metropolice")
				or (THE_THING and THE_THING.HasHazmat and THE_THING.HasHazmat(ent))
			if armored then
				dmginfo:ScaleDamage(0.72)
				return
			end
			if THE_THING and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent) then
				if THE_THING.SpawnBloodBurst then
					THE_THING.SpawnBloodBurst(tr.HitPos, 4, 0.95)
				end
				if ent.loco and ent.loco.SetVelocity then
					local push = tr.Normal
					if push and push:LengthSqr() > 0.01 then
						ent.loco:SetVelocity(push:GetNormalized() * 160 + Vector(0, 0, 55))
					end
				end
				if ent.NextAttackTime then
					ent.NextAttackTime = math.max(ent.NextAttackTime, CurTime() + 0.16)
				end
				if ent.NextMeleeTime then
					ent.NextMeleeTime = math.max(ent.NextMeleeTime, CurTime() + 0.16)
				end
			end
		end
	elseif modeId == 3 then
		-- INCENDIARY: phosphorus DMG_BURN round that ignites targets/corpses/fuelcans & triggers dynamite
		bullet.Callback = function(atk, tr, dmginfo)
			if not SERVER or not tr.Hit then return end
			dmginfo:SetDamageType(bit.bor(DMG_BURN, DMG_BULLET))
			local ent = tr.Entity
			if IsValid(ent) then
				if ent:GetClass() == "ent_thing_dynamite_stick" and ent.Detonate and not ent.HasExploded then
					ent:Detonate(atk)
				elseif ent:IsNPC() or ent:IsPlayer()
					or (THE_THING and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent))
					or ent:GetClass() == "prop_ragdoll" or ent:GetClass() == "ent_thing_fuelcan" then
					if ent.Ignite then ent:Ignite(5) end
				end
			end
			local ed = EffectData()
			ed:SetOrigin(tr.HitPos)
			ed:SetNormal(tr.HitNormal or Vector(0, 0, 1))
			ed:SetMagnitude(2)
			ed:SetScale(1.1)
			util.Effect("Sparks", ed, true, true)
			if tr.HitPos then
				sound.Play("ambient/fire/gascan_ignite1.wav", tr.HitPos, 70, math.random(112, 138), 0.5)
			end
		end
	elseif isIncendiary then
		-- NPC Security Officer ThingIncendiaryRounds compatibility
		bullet.Callback = function(atk, tr)
			if not SERVER or not tr.Hit then return end
			local ed = EffectData()
			ed:SetOrigin(tr.HitPos)
			ed:SetNormal(tr.HitNormal or Vector(0, 0, 1))
			ed:SetMagnitude(2)
			ed:SetScale(1.1)
			util.Effect("Sparks", ed, true, true)
			if tr.HitPos then
				sound.Play("ambient/fire/gascan_ignite1.wav", tr.HitPos, 66, math.random(120, 145), 0.35)
			end
		end
	elseif modeId == 4 then
		-- ARMOR-PIERCING: 1.8x structural damage + punches through 1 NPC/Thing/door/prop at 0.70x follow-through
		local function makeAPCallback(isPen)
			return function(atk, tr, dmginfo)
				if not SERVER or not tr.Hit then return end
				local ed = EffectData()
				ed:SetOrigin(tr.HitPos)
				ed:SetNormal(tr.HitNormal or Vector(0, 0, 1))
				ed:SetMagnitude(1)
				ed:SetScale(0.85)
				util.Effect("Sparks", ed, true, true)

				if not IsValid(tr.Entity) then return end
				local ent = tr.Entity
				local cls = ent:GetClass()
				if cls == "func_breakable" or cls == "func_breakable_surf" or cls == "ent_thing_barricade"
					or cls == "prop_door_rotating" or cls == "func_door_rotating" then
					dmginfo:ScaleDamage(1.8)
				end

				if isPen or not IsValid(atk) then return end
				local canPen = ent:IsNPC() or ent:IsPlayer()
					or (THE_THING and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent))
					or cls == "prop_physics" or cls == "prop_door_rotating" or cls == "ent_thing_barricade"
				if not canPen then return end

				local penDir = tr.Normal
				if not penDir or penDir:LengthSqr() < 0.01 then return end
				atk:FireBullets({
					Num = 1,
					Src = tr.HitPos + penDir * 14,
					Dir = penDir,
					Spread = Vector(0.004, 0.004, 0),
					Distance = 1600,
					Tracer = 1,
					TracerName = "Tracer",
					Force = force * 0.70,
					Damage = dmg * 0.70,
					Attacker = atk,
					Inflictor = IsValid(wep) and wep or atk,
					IgnoreEntity = ent,
					Callback = makeAPCallback(true),
				})
			end
		end
		bullet.Callback = makeAPCallback(false)
	end

	owner:FireBullets(bullet)

	-- Distinct firing audio per ammo mode (Incendiary uses normal .357 sound)
	if modeId == 4 then
		self:EmitSound("weapons/357/357_fire2.wav", 94, math.random(106, 114), 1.0)
	elseif modeId == 5 then
		self:EmitSound("weapons/357/357_fire2.wav", 88, math.random(116, 126), 0.85)
	else
		self:EmitSound("weapons/357/357_fire2.wav", 92, math.random(96, 106), 0.95)
	end

	if owner:IsPlayer() then
		local recoilMult = spec.recoilMult or 1.0
		self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
		owner:SetAnimation(PLAYER_ATTACK1)
		local pKick = (ads and -2.2 or -3.8) * recoilMult
		local yKick = math.Rand(-0.6, 0.6) * (ads and 0.65 or 1.0) * recoilMult
		owner:ViewPunch(Angle(pKick, yKick, 0))
	end
end

function SWEP:NPCShoot_Primary(shootPos, shootDir)
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	if CurTime() < (self.NextNPCShot or 0) then return end
	self.NPCMagShots = (self.NPCMagShots or 0) + 1
	self:FireMagnumShot(owner, shootPos, shootDir)
	if self:IsTrapperOwner() then
		if self.NPCMagShots >= 6 then
			self.NPCMagShots = 0
			self:EmitSound("weapons/357/357_reload1.wav", 74, 100, 0.85)
			self.NextNPCShot = CurTime() + 2.4
		else
			self.NextNPCShot = CurTime() + math.Rand(1.35, 1.85)
		end
	elseif self:IsSecurityOwner() then
		if self.NPCMagShots >= 6 then
			self.NPCMagShots = 0
			self:EmitSound("weapons/357/357_reload1.wav", 74, 104, 0.85)
			self.NextNPCShot = CurTime() + 1.6
		else
			self.NextNPCShot = CurTime() + 0.52
		end
	else
		self.NextNPCShot = CurTime() + 0.72
	end
end

function SWEP:PrimaryAttack()
	if not self:CanPrimaryAttack() then return end
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	self:FireMagnumShot(owner, owner:GetShootPos(), owner:GetAimVector())
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	if self:GetReloading() or self:IsSwitchingAmmo() then return end
	self:SetNextSecondaryFire(CurTime() + 0.18)
	if SERVER then
		self:SetIronSights(not self:GetIronSights())
	end
end

function SWEP:Reload()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end

	if owner:KeyDown(IN_USE) then
		self:CycleAmmoMode(owner)
		return
	end

	if self:GetReloading() or self:IsSwitchingAmmo() then return end
	local maxClip = self:GetMaxClipForMode()
	if self:Clip1() >= maxClip then return end
	local cost = self:GetReserveCostForMode()
	if not self:IsInfiniteAmmo() and owner:GetAmmoCount(self.Primary.Ammo) < cost then
		if CurTime() >= (self.NextDryReloadSnd or 0) then
			self.NextDryReloadSnd = CurTime() + 0.4
			self:EmitSound("weapons/clipempty_pistol.wav", 68, 100)
		end
		return
	end

	if SERVER then
		self:SetIronSights(false)
	end

	local spec = self:GetActiveAmmoSpec()
	local reloadMult = spec.reloadDelayMult or 1.0
	self:SendWeaponAnim(ACT_VM_RELOAD)
	owner:SetAnimation(PLAYER_RELOAD)
	local baseDur = self:SequenceDuration()
	if not baseDur or baseDur < 0.5 or baseDur > 5.0 then
		baseDur = 2.0
	end
	local reloadDur = math.max(0.85, baseDur * reloadMult)
	self:SetReloading(true)
	self:SetReloadEnd(CurTime() + reloadDur)
	self:SetNextPrimaryFire(CurTime() + reloadDur + 0.05)
	self:SetNextSecondaryFire(CurTime() + reloadDur + 0.05)
	if SERVER then
		self:EmitSound("weapons/357/357_reload1.wav", 70, math.random(96, 104), 0.85)
	end
end

function SWEP:Think()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end

	local now = CurTime()

	-- Timed ammo-type cylinder swap sequence
	local switchEnd = self:GetSwitchEnd()
	if switchEnd > 0 and self:GetPendingAmmoMode() > 0 then
		if now >= switchEnd then
			local oldMode = self:GetAmmoMode()
			local targetMode = self:GetPendingAmmoMode()
			self:SetAmmoMode(targetMode)
			self:SetPendingAmmoMode(0)
			self:SetSwitchStart(0)
			self:SetSwitchEnd(0)
			if SERVER then
				local newMaxClip = self:GetMaxClipForMode(targetMode)
				if self:IsInfiniteAmmo() then
					self:SetClip1(newMaxClip)
				else
					local oldClip = math.max(0, self:Clip1())
					local oldCost = self:GetReserveCostForMode(oldMode)
					local newCost = self:GetReserveCostForMode(targetMode)
					local reserve = math.max(0, owner:GetAmmoCount(self.Primary.Ammo))
					local unloadedVal = oldClip * oldCost
					local totalAvail = reserve + unloadedVal
					local newClip = 0
					if oldClip > 0 then
						if unloadedVal >= newCost then
							newClip = math.min(newMaxClip, math.floor(unloadedVal / newCost))
						elseif totalAvail >= newCost then
							newClip = 1
						end
					end
					local newReserve = math.max(0, totalAvail - (newClip * newCost))
					self:SetClip1(newClip)
					owner:SetAmmo(newReserve, self.Primary.Ammo)
				end
				self:EmitSound("weapons/357/357_spin1.wav", 72, math.random(96, 104), 0.88)
			end
			self:SendWeaponAnim(ACT_VM_IDLE)
			self:SetNextPrimaryFire(now + 0.16)
			self:SetNextSecondaryFire(now + 0.16)
		elseif now >= (self.NextSwitchFoley or 0) then
			self.NextSwitchFoley = now + 0.52
			if SERVER then
				self:EmitSound("weapons/357/357_reload" .. math.random(3, 4) .. ".wav", 68, math.random(96, 108), 0.78)
			end
		end
		return
	end

	-- Timed cylinder reload completion respecting per-mode cap & reserve cost
	if self:GetReloading() and now >= self:GetReloadEnd() then
		self:SetReloading(false)
		self:SetReloadEnd(0)
		local clip = math.max(0, self:Clip1())
		local maxClip = self:GetMaxClipForMode()
		local cost = self:GetReserveCostForMode()
		local need = math.max(0, maxClip - clip)
		if self:IsInfiniteAmmo() then
			self:SetClip1(maxClip)
		elseif SERVER and need > 0 then
			local reserve = math.max(0, owner:GetAmmoCount(self.Primary.Ammo))
			local loadCount = math.min(need, math.floor(reserve / cost))
			if loadCount > 0 then
				self:SetClip1(clip + loadCount)
				owner:RemoveAmmo(loadCount * cost, self.Primary.Ammo)
			end
		end
		if SERVER then
			self:EmitSound("weapons/357/357_reload4.wav", 70, math.random(98, 106), 0.82)
		end
		self:SendWeaponAnim(ACT_VM_IDLE)
	end
end

if SERVER then
	hook.Add("PlayerButtonDown", "TheThing_RevolverAmmoKey", function(ply, btn)
		if not IsValid(ply) or not ply:Alive() then return end
		local wep = ply:GetActiveWeapon()
		if IsValid(wep) and wep.IsThingRevolver and btn == KEY_B then
			if wep.CycleAmmoMode then wep:CycleAmmoMode(ply) end
		end
	end)
end

if CLIENT then
	function SWEP:GetViewModelPosition(pos, ang)
		local target = self:GetIronSights() and 1 or 0
		local spec = self:GetActiveAmmoSpec()
		local adsRate = 11 * (spec.adsSpeedMult or 1.0)
		self.ADSBlend = Lerp(math.Clamp(FrameTime() * adsRate, 0, 1), self.ADSBlend or 0, target)
		if self.ADSBlend > 0.005 then
			local off = self.IronSightsPos
			local rAng = self.IronSightsAng
			ang:RotateAroundAxis(ang:Right(), rAng.x * self.ADSBlend)
			ang:RotateAroundAxis(ang:Up(), rAng.y * self.ADSBlend)
			ang:RotateAroundAxis(ang:Forward(), rAng.z * self.ADSBlend)
			pos = pos + off.x * ang:Right() * self.ADSBlend
			pos = pos + off.y * ang:Forward() * self.ADSBlend
			pos = pos + off.z * ang:Up() * self.ADSBlend
		end
		return pos, ang
	end

	function SWEP:TranslateFOV(fov)
		return Lerp(self.ADSBlend or 0, fov, 66)
	end

	function SWEP:DoDrawCrosshair(x, y)
		if (self.ADSBlend or 0) > 0.55 then return true end
		return false
	end

	function SWEP:DrawHUD()
		if THE_THING and THE_THING.CVars and THE_THING.CVars.HideOverlays and THE_THING.CVars.HideOverlays:GetBool() then
			return
		end
		local w, h = ScrW(), ScrH()
		local spec = self:GetActiveAmmoSpec()
		local switching = self:IsSwitchingAmmo()
		local targetSpec = switching and self:GetAmmoSpecById(self:GetPendingAmmoMode()) or spec
		local accent = targetSpec.color

		local line1
		if switching then
			local rem = math.max(0, self:GetSwitchEnd() - CurTime())
			line1 = string.format("OUTPOST .357  •  LOADING %s... %.1fs", string.upper(targetSpec.name), rem)
		else
			line1 = string.format("OUTPOST .357  •  AMMO: %s", string.upper(spec.name))
		end

		local targetModeId = targetSpec.id or spec.id or 1
		local targetMaxClip = self:GetMaxClipForMode(targetModeId)
		local targetCost = self:GetReserveCostForMode(targetModeId)
		local note = targetSpec.hudNote or ""
		local lowReserve = false
		if not switching and not self:IsInfiniteAmmo() then
			local lp = LocalPlayer()
			if IsValid(lp) and self:Clip1() < targetMaxClip and lp:GetAmmoCount(self.Primary.Ammo) < targetCost then
				lowReserve = true
			end
		end
		local specLine = string.format("CYLINDER %d  •  %dx AMMO  •  %s%s", targetMaxClip, targetCost, note, lowReserve and "  [LOW RESERVE]" or "")
		local specColor = lowReserve and Color(255, 195, 85) or Color(180, 190, 200)
		local line2 = "[B / E+R] Ammo  |  [RMB] ADS  |  [R] Reload"

		surface.SetFont("DermaDefaultBold")
		local tw1, th1 = surface.GetTextSize(line1)
		local tws, ths = surface.GetTextSize(specLine)
		local tw2, th2 = surface.GetTextSize(line2)
		local bw = math.max(tw1, tws, tw2) + 18
		local barH = switching and 6 or 0
		local bh = th1 + ths + th2 + 18 + (switching and (barH + 4) or 0)
		local bx = w - bw - 28
		local by = h - 168 - (switching and (barH + 4) or 0)

		draw.RoundedBox(5, bx, by, bw, bh, Color(12, 16, 20, 200))
		surface.SetDrawColor(accent.r, accent.g, accent.b, 210)
		surface.DrawRect(bx, by, 4, bh)
		draw.SimpleText(line1, "DermaDefaultBold", bx + 11, by + 5, accent)
		local ySpec = by + 7 + th1
		draw.SimpleText(specLine, "DermaDefaultBold", bx + 11, ySpec, specColor)
		local yLine2 = ySpec + ths + 3
		if switching then
			local sStart = self:GetSwitchStart()
			local sDur = math.max(0.1, self:GetSwitchEnd() - sStart)
			local prog = math.Clamp((CurTime() - sStart) / sDur, 0, 1)
			surface.SetDrawColor(35, 40, 48, 220)
			surface.DrawRect(bx + 11, yLine2, bw - 20, barH)
			surface.SetDrawColor(accent.r, accent.g, accent.b, 235)
			surface.DrawRect(bx + 11, yLine2, (bw - 20) * prog, barH)
			yLine2 = yLine2 + barH + 4
		end
		draw.SimpleText(line2, "DermaDefaultBold", bx + 11, yLine2, Color(210, 215, 220))
	end
end

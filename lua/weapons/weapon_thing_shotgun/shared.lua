AddCSLuaFile()

SWEP.PrintName = "Outpost 12G Pump Shotgun"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Fire | RMB: ADS | B / E+R: Ammo (Buckshot / Slugs / Dragon's Breath / Flechette / Frag-13) | V / MMB / E+LMB: Bash | R: Reload"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 3
SWEP.SlotPos = 1
SWEP.Weight = 6
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = 6
SWEP.Primary.DefaultClip = 18
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "thing_12g_buck"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.ViewModel = Model("models/weapons/c_shotgun.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_shotgun.mdl")
SWEP.ViewModelFOV = 54
SWEP.UseHands = true

SWEP.BodyModelPath = "models/the_thing/w_thing_shotgun_body.mdl"
SWEP.PumpModelPath = "models/the_thing/w_thing_shotgun_pump.mdl"

-- Iron-sight offset mathematically zero-centered from live PostDrawViewModel sight measurement (Y_0=-9.064, Z_0=-4.465)
SWEP.IronSightsPos = Vector(-9.06, -2.2, 4.47)
SWEP.IronSightsAng = Vector(0.0, 0.0, 0.0)

-- Shared shotgun stats (overridden by weapon_thing_heavy_shotgun)
SWEP.IsThingShotgun = true
SWEP.ShotgunLabel = "12G PUMP"
SWEP.WorldModelScale = 0.68
SWEP.WorldPosOffset = Vector(10.6, 0.0, 1.6)
SWEP.DamageScale = 1.0
SWEP.PelletBonus = 0
SWEP.RecoilScale = 1.0
SWEP.FireDelay = 0.86
SWEP.PumpDelay = 0.30
SWEP.FireSoundPitch = 99
SWEP.HeavyBoom = false
SWEP.BashDamage = 44
SWEP.BashKnockback = 360
SWEP.MoveSpeedMult = 1.0
SWEP.AmmoSwitchTime = 1.85

-- Selectable ammo modes (cycle with B or E+R)
SWEP.AmmoModes = {
	{
		id = 1,
		name = "Buckshot",
		ammoType12G = "thing_12g_buck",
		ammoType4G  = "thing_4g_buck",
		color = Color(235, 95, 80),
		pellets = 8,
		pelletBonusMult = 1,
		dmg = 14,
		npcDmg = 11,
		spreadHip = 0.072,
		spreadADS = 0.038,
		force = 12,
		recoilMult = 0.94,
		clipCap12G = 6,
		clipCap4G = 4,
		reserveCost = 1,
		fireDelayMult = 0.92,
		pumpDelayMult = 0.94,
		reloadDelayMult = 0.90,
		switchTimeMult = 0.85,
		adsSpeedMult = 1.15,
		maxRange = 1000,
		hudNote = "FAST CQC",
		tracer = nil,
	},
	{
		id = 2,
		name = "Slugs",
		ammoType12G = "thing_12g_slug",
		ammoType4G  = "thing_4g_slug",
		color = Color(125, 205, 255),
		pellets = 1,
		pelletBonusMult = 0,
		dmg = 112,
		npcDmg = 80,
		spreadHip = 0.044,
		spreadADS = 0.003,
		force = 34,
		recoilMult = 1.52,
		clipCap12G = 4,
		clipCap4G = 3,
		reserveCost = 1,
		fireDelayMult = 1.18,
		pumpDelayMult = 1.16,
		reloadDelayMult = 1.18,
		switchTimeMult = 1.08,
		adsSpeedMult = 0.92,
		maxRange = 3800,
		hudNote = "ADS PRECISION / KICK",
		tracer = "Tracer",
	},
	{
		id = 3,
		name = "Dragon's Breath",
		ammoType12G = "thing_12g_db",
		ammoType4G  = "thing_4g_db",
		color = Color(255, 148, 42),
		pellets = 8,
		pelletBonusMult = 1,
		dmg = 8,
		npcDmg = 6,
		spreadHip = 0.118,
		spreadADS = 0.082,
		force = 7,
		recoilMult = 1.38,
		clipCap12G = 3,
		clipCap4G = 2,
		reserveCost = 1,
		fireDelayMult = 1.34,
		pumpDelayMult = 1.30,
		reloadDelayMult = 1.36,
		switchTimeMult = 1.28,
		adsSpeedMult = 0.84,
		maxRange = 360,
		hudNote = "SHORT / IGNITION ONLY",
		tracer = "AirboatGunTracer",
	},
	{
		id = 4,
		name = "Flechette",
		ammoType12G = "thing_12g_flechette",
		ammoType4G  = "thing_4g_flechette",
		color = Color(135, 240, 220),
		pellets = 9,
		pelletBonusMult = 1,
		dmg = 10,
		npcDmg = 8,
		spreadHip = 0.062,
		spreadADS = 0.026,
		force = 9,
		recoilMult = 1.26,
		clipCap12G = 4,
		clipCap4G = 3,
		reserveCost = 1,
		fireDelayMult = 1.22,
		pumpDelayMult = 1.20,
		reloadDelayMult = 1.28,
		switchTimeMult = 1.22,
		adsSpeedMult = 0.88,
		maxRange = 2000,
		hudNote = "PIERCES RESIST / SLOW",
		tracer = "Tracer",
	},
	{
		id = 5,
		name = "Frag-13",
		heavyName = "Frag-4",
		ammoType12G = "thing_12g_frag13",
		ammoType4G  = "thing_4g_frag4",
		color = Color(255, 92, 58),
		pellets = 1,
		pelletBonusMult = 0,
		dmg = 42,
		npcDmg = 32,
		spreadHip = 0.048,
		spreadADS = 0.010,
		force = 24,
		recoilMult = 1.88,
		clipCap12G = 2,
		clipCap4G = 2,
		reserveCost = 1,
		fireDelayMult = 1.62,
		pumpDelayMult = 1.50,
		reloadDelayMult = 1.58,
		switchTimeMult = 1.48,
		adsSpeedMult = 0.74,
		maxRange = 2400,
		hudNote = "SCARCE ORDNANCE",
		tracer = "AirboatGunTracer",
	},
}

function SWEP:CanBePickedUpByNPCs()
	return true
end

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "IronSights")
	self:NetworkVar("Bool", 1, "Reloading")
	self:NetworkVar("Float", 0, "ReloadTimer")
	self:NetworkVar("Float", 1, "PumpTimer")
	self:NetworkVar("Float", 2, "BashStart")
	self:NetworkVar("Float", 3, "NextBash")
	self:NetworkVar("Float", 4, "PumpAnimStart")
	self:NetworkVar("Float", 5, "SwitchStart")
	self:NetworkVar("Float", 6, "SwitchEnd")
	self:NetworkVar("Int", 0, "AmmoMode")
	self:NetworkVar("Int", 1, "PendingAmmoMode")
	self:NetworkVar("String", 0, "ActiveAmmoName")
end

function SWEP:GetAmmoTypeForMode(modeId)
	local spec = modeId and self:GetAmmoSpecById(modeId) or self:GetActiveAmmoSpec()
	return self.HeavyBoom and (spec.ammoType4G or "thing_4g_buck") or (spec.ammoType12G or "thing_12g_buck")
end

function SWEP:GetAmmoSpecById(idx)
	local modes = self.AmmoModes or {}
	local c = math.Clamp(idx or 1, 1, #modes)
	return modes[c] or modes[1]
end

function SWEP:GetAmmoDisplayName(spec)
	if not spec then return "Buckshot" end
	return (self.HeavyBoom and spec.heavyName) or spec.name
end

function SWEP:GetActiveAmmoSpec()
	return self:GetAmmoSpecById(self:GetAmmoMode())
end

function SWEP:IsSwitchingAmmo()
	return self:GetSwitchEnd() > CurTime() and self:GetPendingAmmoMode() > 0
end

function SWEP:GetMaxClipForMode(modeId)
	local spec = modeId and self:GetAmmoSpecById(modeId) or self:GetActiveAmmoSpec()
	if self.HeavyBoom then
		return spec.clipCap4G or self.Primary.ClipSize
	end
	return spec.clipCap12G or self.Primary.ClipSize
end

function SWEP:GetReserveCostForMode(modeId)
	local spec = modeId and self:GetAmmoSpecById(modeId) or self:GetActiveAmmoSpec()
	return math.max(1, spec.reserveCost or 1)
end

local function UpdateHoldTypeForOwner(wep, owner)
	if IsValid(owner) and owner:IsNPC() then
		local cls = owner:GetClass()
		if cls == "npc_combine_s" or cls == "npc_metropolice" then
			-- Combine soldiers animate cleanly with "ar2" rather than "shotgun"
			wep:SetHoldType("ar2")
			return
		end
	end
	wep:SetHoldType("shotgun")
end

function SWEP:Initialize()
	UpdateHoldTypeForOwner(self, self:GetOwner())
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetReloadTimer(0)
	self:SetPumpTimer(0)
	self:SetBashStart(0)
	self:SetNextBash(0)
	self:SetPumpAnimStart(0)
	self:SetSwitchStart(0)
	self:SetSwitchEnd(0)
	self:SetAmmoMode(1)
	self:SetPendingAmmoMode(0)
	local baseAmmo = self.HeavyBoom and "thing_4g_buck" or "thing_12g_buck"
	self.Primary.Ammo = baseAmmo
	self:SetActiveAmmoName(baseAmmo)
	self.ADSBlend = 0
	self.ReloadWasEmpty = false
	self.NextAmmoSwitch = 0
	self.NextSwitchFoley = 0
end

function SWEP:Equip(newOwner)
	UpdateHoldTypeForOwner(self, newOwner)
	if SERVER and IsValid(newOwner) and newOwner:IsNPC() and newOwner.CapabilitiesAdd then
		newOwner:CapabilitiesAdd(CAP_WEAPON_RANGE_ATTACK1)
	end
end

function SWEP:Deploy()
	UpdateHoldTypeForOwner(self, self:GetOwner())
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetReloadTimer(0)
	self:SetPumpTimer(0)
	self:SetSwitchStart(0)
	self:SetSwitchEnd(0)
	self:SetPendingAmmoMode(0)
	self:SendWeaponAnim(ACT_VM_DRAW)
	local drawDelay = self.HeavyBoom and 0.78 or 0.65
	self:SetNextPrimaryFire(CurTime() + drawDelay)
	self:SetNextSecondaryFire(CurTime() + drawDelay)
	self.IdleAt = CurTime() + drawDelay + 0.08
	return true
end

function SWEP:Holster()
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetReloadTimer(0)
	self:SetPumpTimer(0)
	self:SetSwitchStart(0)
	self:SetSwitchEnd(0)
	self:SetPendingAmmoMode(0)
	self.ADSBlend = 0
	if CLIENT then
		render.SetBlend(1)
	end
	return true
end

function SWEP:IsInfiniteAmmo()
	return THE_THING and THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
end

function SWEP:GetNPCBurstSettings()
	return 1, 1, self.HeavyBoom and 1.25 or 0.95
end

function SWEP:GetNPCRestTimes()
	return self.HeavyBoom and 0.95 or 0.78, self.HeavyBoom and 1.55 or 1.30
end

function SWEP:GetNPCBulletSpread(proficiency)
	return self.HeavyBoom and 2.5 or 2.2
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
	local switchDur = (self.AmmoSwitchTime or 1.85) * (nextSpec.switchTimeMult or 1.0)
	self:SetPendingAmmoMode(nextIdx)
	self:SetSwitchStart(now)
	self:SetSwitchEnd(now + switchDur)
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetReloadTimer(0)
	self:SetPumpTimer(0)
	self:SetNextPrimaryFire(now + switchDur + 0.12)
	self:SetNextSecondaryFire(now + switchDur + 0.12)
	self:SendWeaponAnim(ACT_SHOTGUN_RELOAD_START)
	self.NextSwitchFoley = now + 0.36
	self.IdleAt = nil

	if SERVER then
		self:EmitSound("weapons/shotgun/shotgun_reload1.wav", 70, self.HeavyBoom and 88 or 102, 0.80)
	end
end

function SWEP:EjectShotgunShell(owner)
	if not IsValid(owner) then return end
	if not IsFirstTimePredicted() and CLIENT then return end

	local pos, ang
	if owner:IsPlayer() and owner == LocalPlayer() and CLIENT and not owner:ShouldDrawLocalPlayer() then
		local vm = owner:GetViewModel()
		if IsValid(vm) then
			local att = vm:GetAttachment(2)
			if att then
				pos = att.Pos
				ang = att.Ang
			else
				pos = owner:EyePos() + owner:GetAimVector() * 18 + owner:GetRight() * 8 - owner:GetUp() * 5
				ang = owner:EyeAngles() + Angle(0, -90, 0)
			end
		end
	else
		local att = self:GetAttachment(2)
		if att then
			pos = att.Pos
			ang = att.Ang
		else
			pos = owner:GetShootPos() + owner:GetRight() * 8 - owner:GetUp() * 4
			ang = owner:GetAimVector():Angle() + Angle(0, -90, 0)
		end
	end

	if pos and ang then
		local ed = EffectData()
		ed:SetOrigin(pos)
		ed:SetAngles(ang)
		util.Effect("ShotgunShellEject", ed, true, true)
	end
end

function SWEP:FireShotgunRound(owner, src, dir, isNPC)
	if not IsValid(owner) then return end

	local spec = self:GetActiveAmmoSpec()
	local modeId = spec.id or 1
	local ads = (not isNPC) and self:GetIronSights()
	local dmgScale = self.DamageScale or 1.0
	local recoilScale = (self.RecoilScale or 1.0) * (spec.recoilMult or 1.0)
	local spread = ads and spec.spreadADS or (isNPC and (spec.spreadHip * 0.9) or spec.spreadHip)
	local pelletDmg = (isNPC and spec.npcDmg or spec.dmg) * dmgScale
	local numPellets = spec.pellets + ((spec.pelletBonusMult or 0) * (self.PelletBonus or 0))
	local force = (spec.force or 12) * dmgScale
	local isHeavy = self.HeavyBoom == true

	local shotPatchSpawned = false
	local wep = self

	local bullet = {
		Num = numPellets,
		Src = src,
		Dir = dir,
		Spread = Vector(spread, spread, 0),
		Distance = spec.maxRange or 4096,
		Tracer = 1,
		TracerName = spec.tracer,
		Force = force,
		Damage = pelletDmg,
		Attacker = owner,
		Inflictor = self,
	}

	if modeId == 2 then
		-- SLUGS: double structural damage to doors, barricades, and breakables!
		bullet.Callback = function(atk, tr, dmginfo)
			if not SERVER or not tr.Hit or not IsValid(tr.Entity) then return end
			local ent = tr.Entity
			local cls = ent:GetClass()
			if cls == "func_breakable" or cls == "func_breakable_surf" or cls == "ent_thing_barricade"
				or cls == "prop_door_rotating" or cls == "func_door_rotating" then
				dmginfo:ScaleDamage(isHeavy and 2.5 or 2.0)
			end
		end
	elseif modeId == 3 then
		-- DRAGON'S BREATH: true DMG_BURN fire damage, ignition, dynamite trigger & lingering fire patch!
		bullet.Callback = function(atk, tr, dmginfo)
			if not SERVER or not tr.Hit then return end
			dmginfo:SetDamageType(bit.bor(DMG_BURN, DMG_BUCKSHOT))
			local ent = tr.Entity
			if IsValid(ent) then
				if ent:GetClass() == "ent_thing_dynamite_stick" and ent.Detonate and not ent.HasExploded then
					ent:Detonate(atk)
				elseif THE_THING and THE_THING.IsThingCorpseEntity and THE_THING.IsThingCorpseEntity(ent) then
					THE_THING.BurnCorpseEntity(ent, isHeavy and 7 or 6)
				elseif ent:IsNPC() or ent:IsPlayer() or (THE_THING and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent))
					or ent:GetClass() == "ent_thing_fuelcan" then
					if ent.Ignite then ent:Ignite(isHeavy and 7 or 6) end
				end
			end

			local ed = EffectData()
			ed:SetOrigin(tr.HitPos)
			ed:SetNormal(tr.HitNormal or Vector(0, 0, 1))
			ed:SetMagnitude(isHeavy and 3 or 2)
			ed:SetScale(isHeavy and 1.3 or 1.0)
			util.Effect("Sparks", ed, true, true)

			if not shotPatchSpawned and tr.HitPos:Distance(src) <= 420 then
				if isHeavy or math.random() < 0.72 then
					shotPatchSpawned = true
					local patch = ents.Create("ent_thing_fire_patch")
					if IsValid(patch) then
						patch:SetPos(tr.HitPos + (tr.HitNormal or Vector(0, 0, 1)) * 3)
						patch:SetOwner(atk)
						patch.FireOwner = atk
						patch:Spawn()
						patch:Activate()
					end
				end
			end
		end
	elseif modeId == 4 then
		-- FLECHETTE: metallic sparks + armor/prop penetration follow-through darts!
		local maxPen = isHeavy and 2 or 1
		local function makePenCallback(depth, isPenetration)
			return function(atk, tr, dmginfo)
				if not SERVER or not tr.Hit then return end
				local ed = EffectData()
				ed:SetOrigin(tr.HitPos)
				ed:SetNormal(tr.HitNormal or Vector(0, 0, 1))
				ed:SetMagnitude(1)
				ed:SetScale(0.75)
				util.Effect("Sparks", ed, true, true)

				if isPenetration or depth <= 0 or not IsValid(tr.Entity) or not IsValid(atk) then return end
				local ent = tr.Entity
				local cls = ent:GetClass()
				local canPen = ent:IsNPC() or ent:IsPlayer()
					or (THE_THING and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent))
					or cls == "prop_physics" or cls == "prop_door_rotating" or cls == "ent_thing_barricade"
				if not canPen then return end

				local penDir = tr.Normal
				if not penDir or penDir:LengthSqr() < 0.01 then return end
				local penBullet = {
					Num = 1,
					Src = tr.HitPos + penDir * 14,
					Dir = penDir,
					Spread = Vector(0.015, 0.015, 0),
					Tracer = 1,
					TracerName = "Tracer",
					Force = force * 0.65,
					Damage = pelletDmg * 0.65,
					Attacker = atk,
					Inflictor = IsValid(wep) and wep or atk,
					IgnoreEntity = ent,
					Callback = makePenCallback(depth - 1, true),
				}
				atk:FireBullets(penBullet)
			end
		end
		bullet.Callback = makePenCallback(maxPen, false)
	elseif modeId == 5 then
		-- FRAG-13 (12G) / FRAG-4 (4G Heavy): high-explosive anti-Thing round!
		bullet.Callback = function(atk, tr, dmginfo)
			if not SERVER or not tr.Hit then return end
			local blastPos = tr.HitPos + (tr.HitNormal or Vector(0, 0, 1)) * 6
			sound.Play("weapons/explode" .. math.random(3, 5) .. ".wav", blastPos, isHeavy and 104 or 96, isHeavy and math.random(86, 98) or math.random(112, 124), 1.0)
			if THE_THING and THE_THING.CreateThingExplosion then
				THE_THING.CreateThingExplosion(blastPos, isHeavy and 230 or 145, isHeavy and 235 or 135, atk, IsValid(wep) and wep or atk, isHeavy and 1 or 0)
			end
		end
	end

	owner:FireBullets(bullet)
	owner:MuzzleFlash()

	-- Distinct firing audio per ammo mode & shotgun weight
	local basePitch = self.FireSoundPitch or 99
	if modeId == 2 then
		self:EmitSound("weapons/shotgun/shotgun_fire6.wav", isHeavy and 100 or 96, math.random(basePitch - 8, basePitch - 2), 1.0)
	elseif modeId == 3 then
		self:EmitSound("weapons/shotgun/shotgun_fire7.wav", isHeavy and 100 or 95, math.random(basePitch - 4, basePitch + 3), 0.96)
		if SERVER then
			self:EmitSound("ambient/fire/mtov_flame2.wav", 86, math.random(isHeavy and 86 or 98, isHeavy and 98 or 114), 0.9)
		end
	elseif modeId == 5 then
		self:EmitSound("weapons/shotgun/shotgun_fire6.wav", isHeavy and 100 or 96, math.random(basePitch - 10, basePitch - 4), 1.0)
		self:EmitSound("weapons/grenade_launcher1.wav", isHeavy and 90 or 82, isHeavy and math.random(82, 92) or math.random(106, 118), 0.72)
	else
		self:EmitSound("weapons/shotgun/shotgun_fire7.wav", isHeavy and 100 or 94, math.random(basePitch - 4, basePitch + 4), 0.98)
	end

	if isHeavy and SERVER then
		self:EmitSound("weapons/explode3.wav", 80, math.random(130, 145), 0.28)
		util.ScreenShake(owner:GetPos(), 3.8, 12, 0.22, 160)
	end

	if owner:IsPlayer() then
		self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
		owner:SetAnimation(PLAYER_ATTACK1)
		local pitchKick = (ads and -3.4 or -5.2) * recoilScale
		local yawKick = math.Rand(-1.3, 1.3) * (ads and 0.6 or 1.0) * recoilScale
		owner:ViewPunch(Angle(pitchKick, yawKick, math.Rand(-0.6, 0.6) * recoilScale))
		local delay = (self.FireDelay or 0.86) * (spec.fireDelayMult or 1.0)
		local pumpDelay = (self.PumpDelay or 0.30) * (spec.pumpDelayMult or 1.0)
		self:SetPumpTimer(CurTime() + pumpDelay)
		self:SetNextPrimaryFire(CurTime() + delay)
		self.IdleAt = CurTime() + delay
	end
end

function SWEP:PerformGunBash(owner)
	if not IsValid(owner) then return end
	if CurTime() < self:GetNextBash() then return end

	self:SetNextBash(CurTime() + 0.82)
	self:SetNextPrimaryFire(CurTime() + 0.62)
	self:SetNextSecondaryFire(CurTime() + 0.62)
	self:SetReloading(false)
	self:SetReloadTimer(0)
	self:SetPumpTimer(0)
	self:SetSwitchStart(0)
	self:SetSwitchEnd(0)
	self:SetPendingAmmoMode(0)
	self:SetIronSights(false)
	self:SetBashStart(CurTime())
	self.IdleAt = CurTime() + 0.58

	local isPlayer = owner:IsPlayer()
	local shootPos = owner:GetShootPos()
	local aim = owner:GetAimVector()

	if isPlayer then
		owner:SetAnimation(PLAYER_ATTACK1)
		owner:ViewPunch(Angle(2.4, -4.8, 3.2))
		owner:LagCompensation(true)
	elseif owner.RestartGesture then
		owner:RestartGesture(ACT_MELEE_ATTACK1)
	end

	local tr = util.TraceHull({
		start = shootPos,
		endpos = shootPos + aim * 78,
		mins = Vector(-11, -11, -11),
		maxs = Vector(11, 11, 11),
		filter = owner,
		mask = MASK_SHOT_HULL,
	})

	if isPlayer then
		owner:LagCompensation(false)
	end

	if not tr.Hit then
		if SERVER then
			owner:EmitSound("weapons/iceaxe/iceaxe_swing1.wav", 74, math.random(78, 86), 0.85)
		end
		return
	end

	if SERVER then
		local ent = tr.Entity
		if IsValid(ent) and ent:GetClass() == "npc_bullseye" and IsValid(ent.ThingParent) then
			ent = ent.ThingParent
		end
		local isBreakable = IsValid(ent) and (
			ent:GetClass() == "func_breakable" or
			ent:GetClass() == "func_breakable_surf" or
			ent:GetClass() == "ent_thing_barricade" or
			string.find(ent:GetClass(), "prop_physics", 1, true) ~= nil
		)
		local bashDmg = self.BashDamage or 44
		local bashKB = self.BashKnockback or 360
		local dmgAmt = isBreakable and math.max(95, bashDmg * 2) or bashDmg

		local dmg = DamageInfo()
		dmg:SetDamage(dmgAmt)
		dmg:SetDamageType(DMG_CLUB)
		dmg:SetAttacker(owner)
		dmg:SetInflictor(self)
		dmg:SetDamagePosition(tr.HitPos)
		dmg:SetDamageForce(aim * (bashKB * 50))

		if IsValid(ent) then
			ent:TakeDamageInfo(dmg)

			local isThing = THE_THING and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent)
			if isThing then
				if ent.loco and ent.loco.SetVelocity then
					ent.loco:SetVelocity(aim * bashKB + Vector(0, 0, 125))
				end
				ent.NextAttackTime = math.max(ent.NextAttackTime or 0, CurTime() + 0.65)
				if THE_THING.SpawnBloodBurst then
					THE_THING.SpawnBloodBurst(tr.HitPos, 3, 0.85)
				end
				owner:EmitSound("physics/body/body_medium_impact_hard" .. math.random(1, 6) .. ".wav", 82, math.random(86, 98), 0.95)
			elseif ent:IsPlayer() then
				ent:SetVelocity(aim * (bashKB * 0.78) + Vector(0, 0, 110))
				owner:EmitSound("physics/body/body_medium_impact_hard" .. math.random(1, 6) .. ".wav", 82, math.random(88, 100), 0.92)
			elseif ent:IsNPC() then
				ent:SetVelocity(aim * (bashKB * 0.62) + Vector(0, 0, 90))
				owner:EmitSound("physics/body/body_medium_impact_hard" .. math.random(1, 6) .. ".wav", 82, math.random(88, 100), 0.92)
			else
				local phys = ent:GetPhysicsObject()
				if IsValid(phys) then
					phys:ApplyForceOffset(aim * (bashKB * 50), tr.HitPos)
				end
				if tr.MatType == MAT_WOOD then
					owner:EmitSound("physics/wood/wood_crate_impact_hard2.wav", 80, math.random(92, 104), 0.9)
				else
					owner:EmitSound("physics/metal/metal_solid_impact_hard1.wav", 78, math.random(92, 104), 0.85)
				end
			end
		else
			owner:EmitSound("physics/metal/metal_solid_impact_hard1.wav", 76, math.random(90, 102), 0.78)
		end
	end
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	if owner:IsPlayer() and owner:KeyDown(IN_USE) then
		self:PerformGunBash(owner)
		return
	end

	if self:IsSwitchingAmmo() then return end

	-- Allow interrupting shell-by-shell reload to fire immediately if a shell is loaded
	if self:GetReloading() then
		if self:Clip1() > 0 then
			self:SetReloading(false)
			self:SetReloadTimer(0)
			self:SetPumpTimer(0)
		else
			return
		end
	end

	if self:Clip1() <= 0 then
		if self:IsInfiniteAmmo() then
			self:SetClip1(self:GetMaxClipForMode())
		else
			self:EmitSound("weapons/shotgun/shotgun_empty.wav", 70, 100)
			self:SetNextPrimaryFire(CurTime() + 0.35)
			return
		end
	end

	if not self:IsInfiniteAmmo() then
		self:TakePrimaryAmmo(1)
	end

	self:FireShotgunRound(owner, owner:GetShootPos(), owner:GetAimVector(), false)
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	if self:GetReloading() or self:IsSwitchingAmmo() then return end
	if CurTime() - self:GetBashStart() < 0.45 then return end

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
			self:EmitSound("weapons/shotgun/shotgun_empty.wav", 68, 100)
		end
		return
	end

	self.ReloadWasEmpty = (self:Clip1() == 0)
	if SERVER then
		self:SetIronSights(false)
	end
	local spec = self:GetActiveAmmoSpec()
	local reloadMult = spec.reloadDelayMult or 1.0
	local startDur = 0.44 * math.Clamp(reloadMult, 0.85, 1.30)
	self:SetPumpTimer(0)
	self:SetReloading(true)
	self:SetReloadTimer(CurTime() + startDur)
	self:SetNextPrimaryFire(CurTime() + startDur + 0.02)
	self:SendWeaponAnim(ACT_SHOTGUN_RELOAD_START)
	self.IdleAt = nil
end

function SWEP:Think()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end

	local now = CurTime()

	-- Timed ammo-type tube swap sequence (shells unload/reload -> final pump rack)
	local switchEnd = self:GetSwitchEnd()
	if switchEnd > 0 and self:GetPendingAmmoMode() > 0 then
		if now >= switchEnd then
			local oldMode = self:GetAmmoMode()
			local targetMode = self:GetPendingAmmoMode()
			local oldAmmo = self:GetAmmoTypeForMode(oldMode)
			local newAmmo = self:GetAmmoTypeForMode(targetMode)
			self:SetAmmoMode(targetMode)
			self:SetPendingAmmoMode(0)
			self:SetSwitchStart(0)
			self:SetSwitchEnd(0)
			if SERVER then
				local newMaxClip = self:GetMaxClipForMode(targetMode)
				THE_THING.SwapWeaponAmmoPool(self, owner, oldAmmo, newAmmo, newMaxClip, self:IsInfiniteAmmo())
			else
				self.Primary.Ammo = newAmmo
			end
			self:SetPumpAnimStart(now)
			self:SendWeaponAnim(ACT_SHOTGUN_PUMP)
			self:SetNextPrimaryFire(now + 0.40)
			self:SetNextSecondaryFire(now + 0.40)
			self.IdleAt = now + 0.52
			if SERVER then
				self:EmitSound("weapons/shotgun/shotgun_cock.wav", 76, self.HeavyBoom and math.random(84, 92) or math.random(96, 104), 0.90)
			end
		elseif now >= (self.NextSwitchFoley or 0) then
			self.NextSwitchFoley = now + (self.HeavyBoom and 0.52 or 0.44)
			self:SendWeaponAnim(ACT_VM_RELOAD)
			if SERVER then
				self:EmitSound("weapons/shotgun/shotgun_reload" .. math.random(1, 3) .. ".wav", 70, self.HeavyBoom and math.random(86, 94) or math.random(98, 108), 0.80)
			end
		end
		return
	end

	-- Delayed pump rack cycle after firing
	local pumpAt = self:GetPumpTimer()
	if pumpAt > 0 and now >= pumpAt then
		self:SetPumpTimer(0)
		self:SetPumpAnimStart(now)
		self:SendWeaponAnim(ACT_SHOTGUN_PUMP)
		if SERVER then
			self:EmitSound("weapons/shotgun/shotgun_cock.wav", 74, self.HeavyBoom and math.random(84, 92) or math.random(96, 104), 0.85)
		end
		if CLIENT and owner == LocalPlayer() then
			self:EjectShotgunShell(owner)
		end
		self.IdleAt = now + 0.55
	end

	-- Shell-by-shell interruptible reload loop
	if self:GetReloading() and now >= self:GetReloadTimer() then
		local clip = self:Clip1()
		local reserve = owner:GetAmmoCount(self.Primary.Ammo)
		local inf = self:IsInfiniteAmmo()
		local spec = self:GetActiveAmmoSpec()
		local maxClip = self:GetMaxClipForMode()
		local cost = self:GetReserveCostForMode()
		local reloadMult = spec.reloadDelayMult or 1.0

		if clip >= maxClip or (not inf and reserve < cost) then
			self:SetReloading(false)
			self:SetReloadTimer(0)
			self:SendWeaponAnim(ACT_SHOTGUN_RELOAD_FINISH)
			if self.ReloadWasEmpty then
				self.ReloadWasEmpty = false
				if SERVER then
					self:EmitSound("weapons/shotgun/shotgun_cock.wav", 74, self.HeavyBoom and math.random(84, 92) or math.random(96, 104), 0.85)
				end
			end
			self:SetNextPrimaryFire(now + 0.38)
			self.IdleAt = now + 0.48
		else
			self:SetClip1(clip + 1)
			if not inf then
				owner:RemoveAmmo(cost, self.Primary.Ammo)
			end
			self:SendWeaponAnim(ACT_VM_RELOAD)
			if SERVER then
				self:EmitSound("weapons/shotgun/shotgun_reload" .. math.random(1, 3) .. ".wav", 72, self.HeavyBoom and math.random(88, 96) or math.random(96, 104), 0.82)
			end
			local stepDur = (self.HeavyBoom and 0.50 or 0.42) * reloadMult
			self:SetReloadTimer(now + stepDur)
		end
	end

	if self.IdleAt and now >= self.IdleAt and not self:GetReloading() then
		self.IdleAt = nil
		if owner:GetActiveWeapon() == self then
			self:SendWeaponAnim(ACT_VM_IDLE)
		end
	end
end

function SWEP:NPCShoot_Primary(shootPos, shootDir)
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	if CurTime() < (self.NextNPCShot or 0) then return end

	-- Close-range NPC Gun Bash to shove lunging Things back!
	local enemy = owner:GetEnemy()
	if not IsValid(enemy) and THE_THING and THE_THING.GetAllActiveThings then
		local bestD = 70
		for _, t in ipairs(THE_THING.GetAllActiveThings()) do
			if IsValid(t) then
				local d = owner:GetPos():Distance(t:GetPos())
				if d < bestD then
					bestD = d
					enemy = t
				end
			end
		end
	end
	if IsValid(enemy) and owner:GetPos():Distance(enemy:GetPos()) <= 68 and CurTime() >= (self.NextNPCBash or 0) and math.random() < 0.45 then
		self.NextNPCBash = CurTime() + 2.4
		self.NextNPCShot = CurTime() + 0.65
		self:PerformGunBash(owner)
		return
	end

	self.NPCMagShots = (self.NPCMagShots or 0) + 1
	self:FireShotgunRound(owner, shootPos, shootDir, true)

	local wep = self
	timer.Simple(0.32, function()
		if IsValid(wep) and IsValid(owner) then
			wep:EmitSound("weapons/shotgun/shotgun_cock.wav", 76, wep.HeavyBoom and math.random(84, 92) or math.random(95, 105), 0.85)
		end
	end)

	local spec = self:GetActiveAmmoSpec()
	local fireMult = spec.fireDelayMult or 1.0
	if self.NPCMagShots >= self:GetMaxClipForMode() then
		self.NPCMagShots = 0
		timer.Simple(0.55, function()
			if IsValid(wep) and IsValid(owner) then
				wep:EmitSound("weapons/shotgun/shotgun_reload1.wav", 74, 100, 0.82)
			end
		end)
		timer.Simple(1.35, function()
			if IsValid(wep) and IsValid(owner) then
				wep:EmitSound("weapons/shotgun/shotgun_cock.wav", 76, wep.HeavyBoom and 86 or 100, 0.85)
			end
		end)
		self.NextNPCShot = CurTime() + (self.HeavyBoom and 2.15 or 1.85) * fireMult
	else
		self.NextNPCShot = CurTime() + (self.HeavyBoom and 1.32 or 1.05) * fireMult
	end
end

-- Movement speed penalty hook for heavier shotguns (shared for smooth client prediction!)
hook.Add("SetupMove", "TheThing_ShotgunSpeedPenalty", function(ply, mv, cmd)
	if not IsValid(ply) or not ply:Alive() then return end
	local wep = ply:GetActiveWeapon()
	if IsValid(wep) and wep.IsThingShotgun and wep.MoveSpeedMult and wep.MoveSpeedMult < 1.0 then
		local mult = wep.MoveSpeedMult
		mv:SetMaxSpeed(mv:GetMaxSpeed() * mult)
		mv:SetMaxClientSpeed(mv:GetMaxClientSpeed() * mult)
	end
end)

if SERVER then
	hook.Add("PlayerButtonDown", "TheThing_ShotgunBashKey", function(ply, btn)
		if not IsValid(ply) or not ply:Alive() then return end
		local wep = ply:GetActiveWeapon()
		if not IsValid(wep) or not wep.IsThingShotgun then return end
		if btn == KEY_V or btn == MOUSE_MIDDLE then
			if wep.PerformGunBash then wep:PerformGunBash(ply) end
		elseif btn == KEY_B then
			if wep.CycleAmmoMode then wep:CycleAmmoMode(ply) end
		end
	end)
end

function SWEP:OnRemove()
	if CLIENT then
		render.SetBlend(1)
		if IsValid(self.VMBodyEnt) then self.VMBodyEnt:Remove(); self.VMBodyEnt = nil end
		if IsValid(self.VMPumpEnt) then self.VMPumpEnt:Remove(); self.VMPumpEnt = nil end
		if IsValid(self.WMEnt) then self.WMEnt:Remove(); self.WMEnt = nil end
	end
end

if CLIENT then
	local function GetBoneTransform(ent, boneName)
		local bone = ent:LookupBone(boneName)
		if not bone then return nil, nil end
		local m = ent:GetBoneMatrix(bone)
		if m then
			return m:GetTranslation(), m:GetAngles()
		end
		return ent:GetBonePosition(bone)
	end

	local function ComputeWorldShotgunTransform(wep, owner)
		local rPos, rAng = GetBoneTransform(owner, "ValveBiped.Bip01_R_Hand")
		if not rPos or not rAng then return nil, nil end

		local lPos = GetBoneTransform(owner, "ValveBiped.Bip01_L_Hand")
		local scale = wep.WorldModelScale or 0.68
		local ang

		if lPos and lPos:DistToSqr(rPos) > 16 then
			-- Two-handed R_Hand -> L_Hand solver: aligns pistol grip in right hand & barrel/pump straight through left hand on ALL Players, Citizens & Combine!
			local gunFwd = (lPos - rPos):GetNormalized()
			local upHint = Vector(0, 0, 1)
			if math.abs(gunFwd.z) > 0.92 then
				upHint = owner:GetForward()
			end
			local rightVec = gunFwd:Cross(upHint)
			if rightVec:LengthSqr() < 0.001 then
				rightVec = owner:GetRight()
			else
				rightVec:Normalize()
			end
			local upVec = rightVec:Cross(gunFwd):GetNormalized()
			ang = gunFwd:AngleEx(upVec)
		else
			-- Single-hand fallback (uses Valve w_shotgun R_Hand alignment basis)
			ang = Angle(rAng.p, rAng.y, rAng.r)
			ang:RotateAroundAxis(ang:Forward(), 178)
			ang:RotateAroundAxis(ang:Up(), 180)
		end

		local off = wep.WorldPosOffset or Vector(10.6, 0.0, 1.6)
		local pos = rPos
			+ ang:Forward() * off.x
			+ ang:Right() * off.y
			+ ang:Up() * off.z

		-- Tiny subtle cant outward on NPCs so the receiver/stock never clips into the chest
		if owner:IsNPC() then
			pos = pos + ang:Right() * (1.2 * scale)
		end

		return pos, ang
	end

	function SWEP:CalcViewModelView(vm, oldPos, oldAng, pos, ang)
		local p = Vector(pos.x, pos.y, pos.z)
		local a = Angle(ang.p, ang.y, ang.r)

		local target = self:GetIronSights() and 1 or 0
		local spec = self:GetActiveAmmoSpec()
		local adsRate = 11 * (spec.adsSpeedMult or 1.0)
		self.ADSBlend = Lerp(math.Clamp(FrameTime() * adsRate, 0, 1), self.ADSBlend or 0, target)
		self.BobScale = Lerp(self.ADSBlend, 1.0, 0.10)
		self.SwayScale = Lerp(self.ADSBlend, 1.0, 0.14)
		if self.ADSBlend > 0.004 then
			local b = self.ADSBlend
			local off = self.IronSightsPos
			local rAng = self.IronSightsAng
			a:RotateAroundAxis(a:Right(), rAng.x * b)
			a:RotateAroundAxis(a:Up(), rAng.y * b)
			a:RotateAroundAxis(a:Forward(), rAng.z * b)
			p = p + a:Right() * (off.x * b)
			p = p + a:Forward() * (off.y * b)
			p = p + a:Up() * (off.z * b)
		end

		-- Procedural 3-phase Gun Bash swing animation
		local bashStart = self:GetBashStart()
		local dt = CurTime() - bashStart
		if bashStart > 0 and dt >= 0 and dt < 0.56 then
			if dt < 0.11 then
				local t = dt / 0.11
				t = t * t * (3 - 2 * t)
				p = p + a:Right() * (4.5 * t) + a:Forward() * (-3.2 * t) + a:Up() * (-1.2 * t)
				a:RotateAroundAxis(a:Up(), -26 * t)
				a:RotateAroundAxis(a:Forward(), 18 * t)
			elseif dt < 0.24 then
				local t = (dt - 0.11) / 0.13
				t = t * t * (3 - 2 * t)
				p = p + a:Right() * (4.5 - 12.8 * t) + a:Forward() * (-3.2 + 10.6 * t) + a:Up() * (-1.2 + 2.4 * t)
				a:RotateAroundAxis(a:Up(), -26 + 68 * t)
				a:RotateAroundAxis(a:Forward(), 18 - 52 * t)
				a:RotateAroundAxis(a:Right(), -10 * t)
			else
				local t = (dt - 0.24) / 0.32
				t = t * t * (3 - 2 * t)
				local inv = 1 - t
				p = p + a:Right() * (-8.3 * inv) + a:Forward() * (7.4 * inv) + a:Up() * (1.2 * inv)
				a:RotateAroundAxis(a:Up(), 42 * inv)
				a:RotateAroundAxis(a:Forward(), -34 * inv)
				a:RotateAroundAxis(a:Right(), -10 * inv)
			end
		end

		return p, a
	end

	function SWEP:TranslateFOV(fov)
		return Lerp(self.ADSBlend or 0, fov, 60)
	end

	function SWEP:DoDrawCrosshair(x, y)
		if (self.ADSBlend or 0) > 0.55 then return true end
		return false
	end

	function SWEP:PreDrawViewModel(vm, wep, ply)
		-- Hide HL2 c_shotgun.mdl SPAS-12 mesh while preserving bone updates & real c_arms hands
		render.SetBlend(0)
	end

	function SWEP:ViewModelDrawn(vm)
		-- Restore blend IMMEDIATELY so custom shotgun & playermodel c_arms render opaque
		render.SetBlend(1)
		if not IsValid(vm) then return end

		if (not IsValid(self.VMBodyEnt) or self.VMBodyEnt:GetModel() ~= self.BodyModelPath) and file.Exists(self.BodyModelPath, "GAME") then
			if IsValid(self.VMBodyEnt) then self.VMBodyEnt:Remove() end
			self.VMBodyEnt = ClientsideModel(self.BodyModelPath, RENDERGROUP_OPAQUE)
			if IsValid(self.VMBodyEnt) then self.VMBodyEnt:SetNoDraw(true) end
		end
		if (not IsValid(self.VMPumpEnt) or self.VMPumpEnt:GetModel() ~= self.PumpModelPath) and file.Exists(self.PumpModelPath, "GAME") then
			if IsValid(self.VMPumpEnt) then self.VMPumpEnt:Remove() end
			self.VMPumpEnt = ClientsideModel(self.PumpModelPath, RENDERGROUP_OPAQUE)
			if IsValid(self.VMPumpEnt) then self.VMPumpEnt:SetNoDraw(true) end
		end

		if IsValid(self.VMBodyEnt) then
			local bpos, bang = GetBoneTransform(vm, "ValveBiped.Gun")
			if bpos and bang then
				local gunAng = bang:Up():AngleEx(-bang:Right())
				self.VMBodyEnt:SetRenderOrigin(bpos)
				self.VMBodyEnt:SetRenderAngles(gunAng)
				self.VMBodyEnt:SetupBones()
				self.VMBodyEnt:DrawModel()
			end
		end

		if IsValid(self.VMPumpEnt) then
			local ppos, pbang = GetBoneTransform(vm, "ValveBiped.Pump")
			if ppos and pbang then
				local pumpAng = pbang:Up():AngleEx(-pbang:Right())
				-- Procedural pump forend rack slide (since ValveBiped.Pump bone is static on c_shotgun.mdl)
				local pStart = self:GetPumpAnimStart()
				local pdt = CurTime() - pStart
				if pStart > 0 and pdt >= 0 and pdt < 0.44 then
					local slide = -3.8 * math.sin((pdt / 0.44) * math.pi)
					ppos = ppos + pumpAng:Forward() * slide
				end
				self.VMPumpEnt:SetRenderOrigin(ppos)
				self.VMPumpEnt:SetRenderAngles(pumpAng)
				self.VMPumpEnt:SetupBones()
				self.VMPumpEnt:DrawModel()
			end
		end
	end

	function SWEP:DrawWorldModel()
		local owner = self:GetOwner()
		if not IsValid(owner) then
			self:DrawModel()
			return
		end

		if (not IsValid(self.WMEnt) or self.WMEnt:GetModel() ~= self.WorldModel) and file.Exists(self.WorldModel, "GAME") then
			if IsValid(self.WMEnt) then self.WMEnt:Remove() end
			self.WMEnt = ClientsideModel(self.WorldModel, RENDERGROUP_OPAQUE)
			if IsValid(self.WMEnt) then
				self.WMEnt:SetNoDraw(true)
				self.WMEnt:SetModelScale(self.WorldModelScale or 0.68, 0)
			end
		end
		if not IsValid(self.WMEnt) then
			self:DrawModel()
			return
		end

		local pos, ang = ComputeWorldShotgunTransform(self, owner)
		if not pos or not ang then return end

		self.WMEnt:SetRenderOrigin(pos)
		self.WMEnt:SetRenderAngles(ang)
		self.WMEnt:SetupBones()
		self.WMEnt:DrawModel()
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

		local label = self.ShotgunLabel or "12G PUMP"
		local spdTag = ""
		if self.MoveSpeedMult and self.MoveSpeedMult < 1.0 then
			spdTag = string.format("  (-%d%% SPEED)", math.Round((1 - self.MoveSpeedMult) * 100))
		end

		local line1
		if switching then
			local rem = math.max(0, self:GetSwitchEnd() - CurTime())
			line1 = string.format("%s  •  LOADING %s... %.1fs", label, string.upper(self:GetAmmoDisplayName(targetSpec)), rem)
		else
			line1 = string.format("%s  •  AMMO: %s%s", label, string.upper(self:GetAmmoDisplayName(spec)), spdTag)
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
		local specLine = string.format("TUBE %d  •  %dx AMMO  •  %s%s", targetMaxClip, targetCost, note, lowReserve and "  [LOW RESERVE]" or "")
		local specColor = lowReserve and Color(255, 195, 85) or Color(180, 190, 200)
		local line2 = "[B / E+R] Ammo  |  [RMB] ADS  |  [V / MMB / E+LMB] Bash"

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

list.Add("NPCUsableWeapons", { class = "weapon_thing_shotgun", title = "Outpost 12G Pump Shotgun" })

-- The Thing: Outpost 31 Infection
-- Dedicated Custom Ammo Registry (38 distinct pools, safely under Source's 128-slot cap)
-- + Harder ammo balance metadata used by weapons, Universal Ammo Crate, and per-caliber Ammo Boxes.

THE_THING = THE_THING or {}
THE_THING.AmmoTypes = THE_THING.AmmoTypes or {}

local AMMO_DEFS = {
	-- 9mm Semi-Auto Pistol & Dual Pistols (4)
	{ name = "thing_9mm_fmj",       label = "9mm FMJ",                  maxcarry = 120, crateGive = 30, dmgtype = DMG_BULLET },
	{ name = "thing_9mm_hp",        label = "9mm Hollow Point",         maxcarry = 75,  crateGive = 18, dmgtype = DMG_BULLET },
	{ name = "thing_9mm_ap",        label = "9mm Armor-Piercing",       maxcarry = 60,  crateGive = 15, dmgtype = DMG_BULLET },
	{ name = "thing_9mm_inc",       label = "9mm Incendiary",           maxcarry = 32,  crateGive = 8,  dmgtype = bit.bor(DMG_BULLET, DMG_BURN) },

	-- .357 Revolver & Dual Revolvers (5)
	{ name = "thing_357_magnum",    label = ".357 Magnum",              maxcarry = 48,  crateGive = 12, dmgtype = DMG_BULLET },
	{ name = "thing_357_hp",        label = ".357 Hollow Point",        maxcarry = 30,  crateGive = 8,  dmgtype = DMG_BULLET },
	{ name = "thing_357_inc",       label = ".357 Incendiary",          maxcarry = 16,  crateGive = 4,  dmgtype = bit.bor(DMG_BULLET, DMG_BURN) },
	{ name = "thing_357_ap",        label = ".357 Armor-Piercing",      maxcarry = 24,  crateGive = 6,  dmgtype = DMG_BULLET },
	{ name = "thing_357_ratshot",   label = ".357 Ratshot",             maxcarry = 36,  crateGive = 10, dmgtype = DMG_BUCKSHOT },

	-- 12G Pump Shotgun (5)
	{ name = "thing_12g_buck",      label = "12G Buckshot",             maxcarry = 42,  crateGive = 12, dmgtype = DMG_BUCKSHOT },
	{ name = "thing_12g_slug",      label = "12G Slugs",                maxcarry = 24,  crateGive = 6,  dmgtype = DMG_BULLET },
	{ name = "thing_12g_db",        label = "12G Dragon's Breath",      maxcarry = 16,  crateGive = 4,  dmgtype = bit.bor(DMG_BUCKSHOT, DMG_BURN) },
	{ name = "thing_12g_flechette", label = "12G Flechette",            maxcarry = 20,  crateGive = 6,  dmgtype = DMG_BUCKSHOT },
	{ name = "thing_12g_frag13",    label = "12G Frag-13 Explosive",    maxcarry = 8,   crateGive = 2,  dmgtype = DMG_BLAST },

	-- 4G Heavy Shotgun (5)
	{ name = "thing_4g_buck",       label = "4G Heavy Buckshot",        maxcarry = 24,  crateGive = 6,  dmgtype = DMG_BUCKSHOT },
	{ name = "thing_4g_slug",       label = "4G Heavy Slugs",           maxcarry = 14,  crateGive = 4,  dmgtype = DMG_BULLET },
	{ name = "thing_4g_db",         label = "4G Dragon's Breath",       maxcarry = 10,  crateGive = 3,  dmgtype = bit.bor(DMG_BUCKSHOT, DMG_BURN) },
	{ name = "thing_4g_flechette",  label = "4G Heavy Flechette",       maxcarry = 12,  crateGive = 3,  dmgtype = DMG_BUCKSHOT },
	{ name = "thing_4g_frag4",      label = "4G Frag-4 Explosive",      maxcarry = 6,   crateGive = 2,  dmgtype = DMG_BLAST },

	-- 5.56mm Assault Rifle (4)
	{ name = "thing_556_fmj",       label = "5.56mm FMJ",               maxcarry = 180, crateGive = 45, dmgtype = DMG_BULLET },
	{ name = "thing_556_hp",        label = "5.56mm Hollow Point",      maxcarry = 100, crateGive = 25, dmgtype = DMG_BULLET },
	{ name = "thing_556_ap",        label = "5.56mm Armor-Piercing",    maxcarry = 90,  crateGive = 24, dmgtype = DMG_BULLET },
	{ name = "thing_556_inc",       label = "5.56mm Incendiary",        maxcarry = 45,  crateGive = 12, dmgtype = bit.bor(DMG_BULLET, DMG_BURN) },

	-- 7.62 NATO Light Machine Gun (4)
	{ name = "thing_762_ball",      label = "7.62mm NATO Ball",         maxcarry = 225, crateGive = 75, dmgtype = DMG_BULLET },
	{ name = "thing_762_ap",        label = "7.62mm Armor-Piercing",    maxcarry = 150, crateGive = 50, dmgtype = DMG_BULLET },
	{ name = "thing_762_inc",       label = "7.62mm Incendiary",        maxcarry = 70,  crateGive = 20, dmgtype = bit.bor(DMG_BULLET, DMG_BURN) },
	{ name = "thing_762_heavy",     label = "7.62mm Heavy Slammer",     maxcarry = 100, crateGive = 30, dmgtype = DMG_BULLET },

	-- .308 Bolt-Action Sniper Rifle (4)
	{ name = "thing_sniper_match",  label = ".308 Match Grade",         maxcarry = 30,  crateGive = 8,  dmgtype = DMG_BULLET },
	{ name = "thing_sniper_hp",     label = ".308 Hollow Point",        maxcarry = 20,  crateGive = 6,  dmgtype = DMG_BULLET },
	{ name = "thing_sniper_ap",     label = ".308 Armor-Piercing",      maxcarry = 16,  crateGive = 5,  dmgtype = DMG_BULLET },
	{ name = "thing_sniper_hei",    label = ".308 HEI Explosive",       maxcarry = 6,   crateGive = 2,  dmgtype = bit.bor(DMG_BLAST, DMG_BURN) },

	-- Flamethrowers, Explosives & Traps (7)
	{ name = "thing_napalm",        label = "M2 Napalm Fuel",           maxcarry = 300, crateGive = 100, dmgtype = DMG_BURN },
	{ name = "thing_plasma_fuel",   label = "Combine Plasma Fuel",      maxcarry = 280, crateGive = 90,  dmgtype = bit.bor(DMG_BURN, DMG_PLASMA) },
	{ name = "thing_molotov",       label = "Molotov Cocktails",        maxcarry = 6,   crateGive = 2,   dmgtype = DMG_BURN },
	{ name = "thing_dynamite",      label = "Dynamite Sticks",          maxcarry = 8,   crateGive = 2,   dmgtype = DMG_BLAST },
	{ name = "thing_c4",            label = "Remote Dynamite Charges",  maxcarry = 8,   crateGive = 2,   dmgtype = DMG_BLAST },
	{ name = "thing_lasermine",     label = "Laser Landmines",          maxcarry = 6,   crateGive = 2,   dmgtype = DMG_BLAST },
	{ name = "thing_flametrap",     label = "Tripwire Flame Traps",     maxcarry = 5,   crateGive = 1,   dmgtype = DMG_BURN },
}

for _, def in ipairs(AMMO_DEFS) do
	game.AddAmmoType({
		name = def.name,
		dmgtype = def.dmgtype or DMG_BULLET,
		tracer = TRACER_LINE,
		plydmg = 0,
		npcdmg = 0,
		force = 2000,
		minsplash = 10,
		maxsplash = 5,
		maxcarry = def.maxcarry or 60,
	})
	THE_THING.AmmoTypes[def.name] = def
	if CLIENT then
		language.Add(def.name .. "_ammo", def.label)
	end
end

-- Helper: give ammo clamped strictly to the custom pool's maxcarry limit
function THE_THING.GiveCustomAmmo(ply, ammoName, amount)
	if not SERVER or not IsValid(ply) or not ply:IsPlayer() then return 0 end
	local def = THE_THING.AmmoTypes[ammoName]
	local cap = def and def.maxcarry or 100
	local cur = ply:GetAmmoCount(ammoName)
	local space = math.max(0, cap - cur)
	local give = math.min(space, math.max(0, amount or (def and def.crateGive or 10)))
	if give > 0 then
		ply:GiveAmmo(give, ammoName, false)
	end
	return give
end

-- Helper: swap a multi-ammo SWEP's reserve pool cleanly (returns old clip back to old pool, loads from new pool)
function THE_THING.SwapWeaponAmmoPool(wep, owner, oldAmmo, newAmmo, newMaxClip, isInf)
	if not IsValid(wep) or not IsValid(owner) then return end
	local oldClip = math.max(0, wep:Clip1())
	if oldAmmo and oldAmmo ~= "" and oldAmmo ~= "none" and not isInf and oldClip > 0 then
		local def = THE_THING.AmmoTypes[oldAmmo]
		local cap = def and def.maxcarry or 999
		owner:SetAmmo(math.min(cap, owner:GetAmmoCount(oldAmmo) + oldClip), oldAmmo)
	end
	wep.Primary.Ammo = newAmmo
	if wep.SetActiveAmmoName then
		wep:SetActiveAmmoName(newAmmo)
	end
	if isInf then
		wep:SetClip1(newMaxClip)
		return
	end
	local avail = owner:GetAmmoCount(newAmmo)
	local load = math.min(newMaxClip, avail)
	wep:SetClip1(load)
	if load > 0 then
		owner:RemoveAmmo(load, newAmmo)
	end
end

-- Helper: refill whatever active ammo type the player's current weapon is using
function THE_THING.RefillActiveWeaponAmmo(ply)
	if not SERVER or not IsValid(ply) or not ply:IsPlayer() then return 0, "" end
	local wep = ply:GetActiveWeapon()
	if not IsValid(wep) then return 0, "" end
	local ammoName = wep.GetActiveAmmoName and wep:GetActiveAmmoName() or nil
	if not ammoName or ammoName == "" then
		ammoName = wep.Primary and wep.Primary.Ammo or ""
	end
	local def = THE_THING.AmmoTypes[ammoName]
	if not def then return 0, "" end
	local given = THE_THING.GiveCustomAmmo(ply, ammoName, def.crateGive)
	return given, def.label
end

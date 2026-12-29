AddCSLuaFile()

SWEP.Base = "weapon_thing_dual_pistols"
SWEP.PrintName = "Dual .357 Revolvers"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Fire LEFT Revolver | RMB: Fire RIGHT Revolver | MMB: Dual ADS | B / E+R: Ammo | R: Reload"
SWEP.Category = "The Thing"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 1
SWEP.SlotPos = 4
SWEP.Weight = 7
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = 6
SWEP.Primary.DefaultClip = 24
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "thing_357_magnum"

SWEP.Secondary.ClipSize = 6
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.ViewModel = Model("models/weapons/v_357.mdl")
SWEP.WorldModel = Model("models/weapons/w_357.mdl")
SWEP.UseHands = false

SWEP.IsThingMultiAmmo = true
SWEP.IsThingDualWield = true
SWEP.IsRevolverDual = true
SWEP.DualViewModel = "models/weapons/v_357.mdl"
SWEP.FlipWorldModel180 = false
SWEP.DualSideOffset = 1.6
SWEP.DualFwdOffset = -1.5
SWEP.DualUpOffset = -0.6
SWEP.DualADSSideOffset = -2.95
SWEP.DualADSFwdOffset = -2.0
SWEP.DualADSUpOffset = 2.15
SWEP.DualADSYawInward = 2.0
SWEP.DualADSRollInward = 4.5
SWEP.DualADSFOV = 58
SWEP.WeaponLabel = "DUAL .357"
SWEP.SingleClipCap = 6
SWEP.FireSound = "weapons/357/357_fire2.wav"
SWEP.ReloadSound = "weapons/357/357_reload1.wav"
SWEP.FirePitch = 98
SWEP.SpreadBase = 0.068
SWEP.DualRecoil = 4.2
SWEP.ReloadDuration = 2.65
SWEP.AmmoSwitchTime = 2.2

SWEP.AmmoModes = {
	{ id = 1, name = ".357 Magnum",    ammoType = "thing_357_magnum",  color = Color(235, 195, 95),  dmg = 42, clipCap = 6, fireDelay = 0.50, recoil = 1.0,  maxRange = 3000 },
	{ id = 2, name = "Hollow Point",   ammoType = "thing_357_hp",      color = Color(240, 110, 95),  dmg = 54, clipCap = 6, fireDelay = 0.58, recoil = 1.28, maxRange = 950  },
	{ id = 3, name = "Incendiary",     ammoType = "thing_357_inc",     color = Color(255, 148, 42),  dmg = 26, clipCap = 4, fireDelay = 0.70, recoil = 1.45, maxRange = 850  },
	{ id = 4, name = "Armor-Piercing", ammoType = "thing_357_ap",      color = Color(125, 215, 255), dmg = 40, clipCap = 5, fireDelay = 0.64, recoil = 1.50, maxRange = 3200 },
	{ id = 5, name = "Ratshot",        ammoType = "thing_357_ratshot", color = Color(175, 235, 130), dmg = 8,  clipCap = 6, fireDelay = 0.42, recoil = 0.85, maxRange = 320  },
}

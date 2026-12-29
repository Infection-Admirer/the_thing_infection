AddCSLuaFile()

SWEP.Base = "weapon_thing_shotgun"
SWEP.PrintName = "Outpost 4G Heavy Shotgun"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "Heavy 4-Gauge Trench Cannon (-24% Move Speed, Massive Damage & Recoil)\nLMB: Fire | RMB: ADS | B / E+R: Ammo (Buckshot / Slugs / Dragon's Breath / Flechette / Frag-4) | V / MMB / E+LMB: Bash | R: Reload"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 3
SWEP.SlotPos = 2
SWEP.Weight = 9
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = 4
SWEP.Primary.DefaultClip = 12
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "thing_4g_buck"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.ViewModel = Model("models/weapons/c_shotgun.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_heavy_shotgun_v2.mdl")
SWEP.ViewModelFOV = 54
SWEP.UseHands = true

SWEP.BodyModelPath = "models/the_thing/w_thing_heavy_shotgun_body_v2.mdl"
SWEP.PumpModelPath = "models/the_thing/w_thing_heavy_shotgun_pump_v2.mdl"

-- Iron-sight offset matching 12G ADS geometry exactly (Z=+2.10 is +0.32 higher than 12G's 1.78 -> subtract 0.32: 4.47 - 0.32 = 4.15)
SWEP.IronSightsPos = Vector(-9.06, -2.2, 4.15)
SWEP.IronSightsAng = Vector(0.0, 0.0, 0.0)

-- Heavy 4-Gauge Cannon parameters
SWEP.IsThingShotgun = true
SWEP.ShotgunLabel = "4G HEAVY"
SWEP.WorldModelScale = 0.84
SWEP.WorldPosOffset = Vector(13.0, 0.0, 2.0)
SWEP.DamageScale = 1.65
SWEP.PelletBonus = 4
SWEP.RecoilScale = 1.75
SWEP.FireDelay = 1.12
SWEP.PumpDelay = 0.36
SWEP.FireSoundPitch = 76
SWEP.HeavyBoom = true
SWEP.BashDamage = 58
SWEP.BashKnockback = 440
SWEP.MoveSpeedMult = 0.76
SWEP.AmmoSwitchTime = 2.45

list.Add("NPCUsableWeapons", { class = "weapon_thing_heavy_shotgun", title = "Outpost 4G Heavy Shotgun" })

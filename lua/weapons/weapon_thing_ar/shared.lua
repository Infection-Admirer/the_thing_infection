AddCSLuaFile()

SWEP.Base = "weapon_thing_pistol"
SWEP.PrintName = "Outpost 5.56mm Assault Rifle"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Fire (Auto) | RMB: ADS | B / E+R: Ammo (FMJ / Hollow Point / AP / Incendiary) | R: Reload"
SWEP.Category = "The Thing"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 2
SWEP.SlotPos = 1
SWEP.Weight = 6
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = 30
SWEP.Primary.DefaultClip = 90
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "thing_556_fmj"

SWEP.ViewModel = Model("models/weapons/c_irifle.mdl")
SWEP.WorldModel = Model("models/weapons/w_irifle.mdl")
SWEP.UseHands = true

SWEP.IronSightsPos = Vector(-6.12, -2.2, 2.35)
SWEP.IronSightsAng = Vector(0.0, 0.0, 0.0)

SWEP.IsThingMultiAmmo = true
SWEP.WeaponLabel = "5.56MM RIFLE"
SWEP.AmmoSwitchTime = 1.85

SWEP.AmmoModes = {
	{ id = 1, name = "FMJ",          ammoType = "thing_556_fmj", color = Color(235, 195, 95),  dmg = 24, clipCap = 30, fireDelay = 0.095, recoil = 1.0,  spreadHip = 0.032, spreadADS = 0.006, maxRange = 4096, hudNote = "BALANCED AUTO" },
	{ id = 2, name = "Hollow Point", ammoType = "thing_556_hp",  color = Color(240, 110, 95),  dmg = 33, clipCap = 25, fireDelay = 0.11,  recoil = 1.28, spreadHip = 0.038, spreadADS = 0.009, maxRange = 1200, hudNote = "FLESH / WEAK VS ARMOR" },
	{ id = 3, name = "Armor-Pierce", ammoType = "thing_556_ap",  color = Color(125, 215, 255), dmg = 21, clipCap = 24, fireDelay = 0.105, recoil = 1.38, spreadHip = 0.036, spreadADS = 0.004, maxRange = 4096, hudNote = "PIERCES RESIST" },
	{ id = 4, name = "Incendiary",   ammoType = "thing_556_inc", color = Color(255, 148, 42),  dmg = 16, clipCap = 15, fireDelay = 0.145, recoil = 1.52, spreadHip = 0.044, spreadADS = 0.015, maxRange = 1000, hudNote = "IGNITES / SCARCE" },
}

function SWEP:Initialize()
	self:SetHoldType("ar2")
	self:SetAmmoMode(1)
	self:SetPendingAmmoMode(0)
	self:SetActiveAmmoName(self.AmmoModes[1].ammoType)
	self.Primary.Ammo = self.AmmoModes[1].ammoType
	self.ADSBlend = 0
end

function SWEP:Deploy()
	self:SetHoldType("ar2")
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetSwitchEnd(0)
	self:SetPendingAmmoMode(0)
	self:SendWeaponAnim(ACT_VM_DRAW)
	self:SetNextPrimaryFire(CurTime() + 0.5)
	return true
end

function SWEP:FireModeBullet(owner, src, dir, isNPC)
	local spec = isNPC and self.AmmoModes[1] or self:GetActiveAmmoSpec()
	local ads = (not isNPC) and self:GetIronSights()
	local spread = ads and spec.spreadADS or spec.spreadHip
	local modeId = spec.id
	owner:FireBullets({
		Num = 1,
		Src = src,
		Dir = dir,
		Spread = Vector(spread, spread, 0),
		Distance = spec.maxRange,
		Tracer = 1,
		TracerName = (modeId == 4) and "AirboatGunTracer" or ((modeId == 3) and "Tracer" or nil),
		Force = 10,
		Damage = spec.dmg,
		Attacker = owner,
		Inflictor = self,
		Callback = function(atk, tr, dmginfo)
			if not SERVER or not tr.Hit or not IsValid(tr.Entity) then return end
			local ent = tr.Entity
			if modeId == 2 and (ent:GetClass() == "npc_combine_s" or (THE_THING.HasHazmat and THE_THING.HasHazmat(ent))) then
				dmginfo:ScaleDamage(0.55)
			elseif modeId == 3 and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent) then
				dmginfo:ScaleDamage(1.22)
			elseif modeId == 4 then
				dmginfo:SetDamageType(bit.bor(DMG_BULLET, DMG_BURN))
				if ent.Ignite then ent:Ignite(4.5) end
			end
		end,
	})
	self:EmitSound("weapons/ar2/fire1.wav", 90, math.random(106, 118), 0.92)
	if owner:IsPlayer() then
		self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
		owner:SetAnimation(PLAYER_ATTACK1)
		owner:ViewPunch(Angle((ads and -1.0 or -1.65) * spec.recoil, math.Rand(-0.6, 0.6) * spec.recoil, 0))
	end
end

function SWEP:NPCShoot_Primary(shootPos, shootDir)
	local owner = self:GetOwner()
	if not IsValid(owner) or CurTime() < (self.NextNPCShot or 0) then return end
	self.NextNPCShot = CurTime() + 0.14
	self:FireModeBullet(owner, shootPos, shootDir, true)
end

list.Add("NPCUsableWeapons", { class = "weapon_thing_ar", title = "Outpost 5.56mm Assault Rifle" })

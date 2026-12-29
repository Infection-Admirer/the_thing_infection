AddCSLuaFile()

SWEP.Base = "weapon_thing_pistol"
SWEP.PrintName = "Outpost 7.62mm LMG"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "Heavy Belt-Fed LMG (-18% Speed)\nLMB: Suppressing Fire | RMB: ADS | B / E+R: Ammo (Ball / AP / Incendiary / Heavy) | R: Reload"
SWEP.Category = "The Thing"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 2
SWEP.SlotPos = 2
SWEP.Weight = 9
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = 75
SWEP.Primary.DefaultClip = 150
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "thing_762_ball"

SWEP.ViewModel = Model("models/the_thing/v_thing_lmg_v3.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_lmg_v3.mdl")
SWEP.UseHands = false
SWEP.MoveSpeedMult = 0.82
SWEP.IsThingHeavyWeapon = true

SWEP.IronSightsPos = Vector(-5.60, 2.2, 2.48)
SWEP.IronSightsAng = Vector(0.0, 0.0, 0.0)

SWEP.IsThingMultiAmmo = true
SWEP.WeaponLabel = "7.62MM LMG"
SWEP.AmmoSwitchTime = 2.65

SWEP.AmmoModes = {
	{ id = 1, name = "NATO Ball",    ammoType = "thing_762_ball",  color = Color(235, 195, 95),  dmg = 22, clipCap = 75, fireDelay = 0.088, recoil = 1.15, spreadHip = 0.046, spreadADS = 0.014, maxRange = 4096, hudNote = "SUPPRESSION" },
	{ id = 2, name = "Armor-Pierce", ammoType = "thing_762_ap",    color = Color(125, 215, 255), dmg = 20, clipCap = 60, fireDelay = 0.095, recoil = 1.45, spreadHip = 0.052, spreadADS = 0.012, maxRange = 4096, hudNote = "PIERCES RESIST" },
	{ id = 3, name = "Incendiary",   ammoType = "thing_762_inc",   color = Color(255, 148, 42),  dmg = 15, clipCap = 35, fireDelay = 0.118, recoil = 1.58, spreadHip = 0.058, spreadADS = 0.022, maxRange = 1400, hudNote = "IGNITES / SCARCE" },
	{ id = 4, name = "Heavy Slam",   ammoType = "thing_762_heavy", color = Color(240, 120, 120), dmg = 30, clipCap = 50, fireDelay = 0.125, recoil = 1.82, spreadHip = 0.060, spreadADS = 0.020, maxRange = 2800, hudNote = "STAGGERS BOSSES" },
}

function SWEP:Initialize()
	self:SetHoldType("ar2")
	self:SetAmmoMode(1)
	self:SetPendingAmmoMode(0)
	self:SetActiveAmmoName(self.AmmoModes[1].ammoType)
	self.Primary.Ammo = self.AmmoModes[1].ammoType
	self.ADSBlend = 0
	if not util.IsValidModel(self.WorldModel) then
		self.WorldModel = Model("models/weapons/w_irifle.mdl")
	end
end

function SWEP:Deploy()
	self:SetHoldType("ar2")
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetSwitchEnd(0)
	self:SetPendingAmmoMode(0)
	self:SendWeaponAnim(ACT_VM_DRAW)
	self:SetNextPrimaryFire(CurTime() + 0.72)
	return true
end

function SWEP:Reload()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	if owner:KeyDown(IN_USE) then self:CycleAmmoMode(owner) return end
	if self:GetReloading() or self:IsSwitchingAmmo() then return end
	local spec = self:GetActiveAmmoSpec()
	if self:Clip1() >= spec.clipCap then return end
	if not self:IsInfiniteAmmo() and owner:GetAmmoCount(self.Primary.Ammo) <= 0 then return end
	if SERVER then self:SetIronSights(false) end
	self:SetReloading(true)
	self:SetReloadEnd(CurTime() + 2.85)
	self:SetNextPrimaryFire(CurTime() + 2.90)
	self:SendWeaponAnim(ACT_VM_RELOAD)
	if SERVER then self:EmitSound("weapons/smg1/smg1_reload.wav", 74, 82, 0.9) end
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
		TracerName = (modeId == 3) and "AirboatGunTracer" or ((modeId == 2) and "Tracer" or nil),
		Force = (modeId == 4) and 28 or 14,
		Damage = spec.dmg,
		Attacker = owner,
		Inflictor = self,
		Callback = function(atk, tr, dmginfo)
			if not SERVER or not tr.Hit or not IsValid(tr.Entity) then return end
			local ent = tr.Entity
			if modeId == 2 and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent) then
				dmginfo:ScaleDamage(1.22)
			elseif modeId == 3 then
				dmginfo:SetDamageType(bit.bor(DMG_BULLET, DMG_BURN))
				if ent.Ignite then ent:Ignite(4) end
			elseif modeId == 4 and ent.loco and ent.loco.SetVelocity then
				ent.loco:SetVelocity(tr.Normal * 130 + Vector(0, 0, 40))
			end
		end,
	})
	self:EmitSound("weapons/ar2/fire1.wav", 94, math.random(76, 86), 0.96)
	self:SetLastShotTime(CurTime())
	if owner:IsPlayer() then
		if not ads then self:SendWeaponAnim(ACT_VM_PRIMARYATTACK) end
		owner:SetAnimation(PLAYER_ATTACK1)
		owner:ViewPunch(Angle((ads and -0.75 or -1.65) * spec.recoil, math.Rand(-0.55, 0.55) * spec.recoil, 0))
	end
end

hook.Add("SetupMove", "TheThing_LMGSpeedPenalty", function(ply, mv, cmd)
	if not IsValid(ply) or not ply:Alive() then return end
	local wep = ply:GetActiveWeapon()
	if IsValid(wep) and wep.IsThingHeavyWeapon and wep.MoveSpeedMult then
		mv:SetMaxSpeed(mv:GetMaxSpeed() * wep.MoveSpeedMult)
		mv:SetMaxClientSpeed(mv:GetMaxClientSpeed() * wep.MoveSpeedMult)
	end
end)

if CLIENT then
	function SWEP:DoDrawCrosshair(x, y)
		return (self.ADSBlend or 0) > 0.55
	end
	function SWEP:DrawWorldModel()
		local owner = self:GetOwner()
		if not IsValid(owner) then self:DrawModel() return end
		local b = owner:LookupBone("ValveBiped.Bip01_R_Hand")
		if not b then self:DrawModel() return end
		local pos, ang = owner:GetBonePosition(b)
		if not pos or not ang then self:DrawModel() return end
		if not IsValid(self.WMEnt) and file.Exists(self.WorldModel, "GAME") then
			self.WMEnt = ClientsideModel(self.WorldModel, RENDERGROUP_OPAQUE)
			if IsValid(self.WMEnt) then self.WMEnt:SetNoDraw(true) end
		end
		if IsValid(self.WMEnt) then
			local wAng = Angle(ang.p, ang.y, ang.r)
			wAng:RotateAroundAxis(wAng:Right(), -10)
			self.WMEnt:SetRenderOrigin(pos + wAng:Forward() * 6.5 + wAng:Right() * 1.2 - wAng:Up() * 1.6)
			self.WMEnt:SetRenderAngles(wAng)
			self.WMEnt:SetupBones()
			self.WMEnt:DrawModel()
		end
	end
	function SWEP:OnRemove()
		if IsValid(self.WMEnt) then self.WMEnt:Remove() end
	end
end

list.Add("NPCUsableWeapons", { class = "weapon_thing_lmg", title = "Outpost 7.62mm LMG" })

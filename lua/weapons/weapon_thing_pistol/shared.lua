AddCSLuaFile()

SWEP.PrintName = "Outpost 9mm Semi-Auto Pistol"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Fire | RMB: ADS | B / E+R: Ammo (FMJ / Hollow Point / AP / Incendiary) | R: Reload"
SWEP.Category = "The Thing"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 1
SWEP.SlotPos = 1
SWEP.Weight = 4
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = 15
SWEP.Primary.DefaultClip = 45
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "thing_9mm_fmj"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.ViewModel = Model("models/weapons/c_pistol.mdl")
SWEP.WorldModel = Model("models/weapons/w_pistol.mdl")
SWEP.UseHands = true

SWEP.IronSightsPos = Vector(-5.30, -2.0, 3.53)
SWEP.IronSightsAng = Vector(0.0, 0.0, 0.0)

SWEP.IsThingMultiAmmo = true
SWEP.WeaponLabel = "9MM PISTOL"
SWEP.AmmoSwitchTime = 1.35

SWEP.AmmoModes = {
	{ id = 1, name = "FMJ",          ammoType = "thing_9mm_fmj", color = Color(235, 195, 95),  dmg = 19, clipCap = 15, fireDelay = 0.14, recoil = 1.0,  spreadHip = 0.024, spreadADS = 0.005, maxRange = 3600, hudNote = "BALANCED" },
	{ id = 2, name = "Hollow Point", ammoType = "thing_9mm_hp",  color = Color(240, 110, 95),  dmg = 26, clipCap = 15, fireDelay = 0.17, recoil = 1.25, spreadHip = 0.030, spreadADS = 0.008, maxRange = 850,  hudNote = "FLESH / WEAK VS ARMOR" },
	{ id = 3, name = "Armor-Pierce", ammoType = "thing_9mm_ap",  color = Color(125, 215, 255), dmg = 16, clipCap = 13, fireDelay = 0.16, recoil = 1.32, spreadHip = 0.028, spreadADS = 0.004, maxRange = 3800, hudNote = "PIERCES RESIST" },
	{ id = 4, name = "Incendiary",   ammoType = "thing_9mm_inc", color = Color(255, 148, 42),  dmg = 14, clipCap = 8,  fireDelay = 0.22, recoil = 1.38, spreadHip = 0.034, spreadADS = 0.012, maxRange = 780,  hudNote = "IGNITES / SCARCE" },
}

function SWEP:CanBePickedUpByNPCs() return true end

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "IronSights")
	self:NetworkVar("Bool", 1, "Reloading")
	self:NetworkVar("Float", 0, "ReloadEnd")
	self:NetworkVar("Float", 1, "SwitchStart")
	self:NetworkVar("Float", 2, "SwitchEnd")
	self:NetworkVar("Float", 3, "LastShotTime")
	self:NetworkVar("Int", 0, "AmmoMode")
	self:NetworkVar("Int", 1, "PendingAmmoMode")
	self:NetworkVar("String", 0, "ActiveAmmoName")
end

function SWEP:GetAmmoSpec(idx) return self.AmmoModes[math.Clamp(idx or 1, 1, #self.AmmoModes)] or self.AmmoModes[1] end
function SWEP:GetActiveAmmoSpec() return self:GetAmmoSpec(self:GetAmmoMode()) end
function SWEP:IsSwitchingAmmo() return self:GetSwitchEnd() > CurTime() and self:GetPendingAmmoMode() > 0 end
function SWEP:IsInfiniteAmmo() return THE_THING and THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool() end

function SWEP:Initialize()
	self:SetHoldType("pistol")
	self:SetAmmoMode(1)
	self:SetPendingAmmoMode(0)
	self:SetActiveAmmoName(self.AmmoModes[1].ammoType)
	self.Primary.Ammo = self.AmmoModes[1].ammoType
	self.ADSBlend = 0
end

function SWEP:Deploy()
	self:SetHoldType("pistol")
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetSwitchEnd(0)
	self:SetPendingAmmoMode(0)
	self:SendWeaponAnim(ACT_VM_DRAW)
	self:SetNextPrimaryFire(CurTime() + 0.4)
	return true
end

function SWEP:Holster()
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetSwitchEnd(0)
	self.ADSBlend = 0
	return true
end

function SWEP:CycleAmmoMode(owner)
	if not IsValid(owner) or not owner:IsPlayer() or CurTime() < (self.NextAmmoSwitch or 0) then return end
	self.NextAmmoSwitch = CurTime() + 0.25
	local nextIdx = ((self:IsSwitchingAmmo() and self:GetPendingAmmoMode() or self:GetAmmoMode()) % #self.AmmoModes) + 1
	local dur = self.AmmoSwitchTime or 1.35
	self:SetPendingAmmoMode(nextIdx)
	self:SetSwitchStart(CurTime())
	self:SetSwitchEnd(CurTime() + dur)
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetNextPrimaryFire(CurTime() + dur + 0.08)
	self:SendWeaponAnim(ACT_VM_RELOAD)
	if SERVER then self:EmitSound("weapons/pistol/pistol_reload1.wav", 68, 102, 0.85) end
end

function SWEP:FireModeBullet(owner, src, dir, isNPC)
	local spec = isNPC and self.AmmoModes[1] or self:GetActiveAmmoSpec()
	local ads = (not isNPC) and self:GetIronSights()
	local spread = ads and spec.spreadADS or spec.spreadHip
	local modeId = spec.id
	local bullet = {
		Num = 1,
		Src = src,
		Dir = dir,
		Spread = Vector(spread, spread, 0),
		Distance = spec.maxRange,
		Tracer = 1,
		TracerName = (modeId == 4) and "AirboatGunTracer" or ((modeId == 3) and "Tracer" or nil),
		Force = 8,
		Damage = spec.dmg,
		Attacker = owner,
		Inflictor = self,
		Callback = function(atk, tr, dmginfo)
			if not SERVER or not tr.Hit or not IsValid(tr.Entity) then return end
			local ent = tr.Entity
			if modeId == 2 and (ent:GetClass() == "npc_combine_s" or (THE_THING.HasHazmat and THE_THING.HasHazmat(ent))) then
				dmginfo:ScaleDamage(0.55)
			elseif modeId == 3 and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent) then
				dmginfo:ScaleDamage(1.18)
			elseif modeId == 4 then
				dmginfo:SetDamageType(bit.bor(DMG_BULLET, DMG_BURN))
				if ent.Ignite then ent:Ignite(4) end
			end
		end,
	}
	owner:FireBullets(bullet)
	self:EmitSound("weapons/pistol/pistol_fire2.wav", 86, math.random(96, 106), 0.92)
	self:SetLastShotTime(CurTime())
	if owner:IsPlayer() then
		if not ads then self:SendWeaponAnim(ACT_VM_PRIMARYATTACK) end
		owner:SetAnimation(PLAYER_ATTACK1)
		owner:ViewPunch(Angle((ads and -0.65 or -1.45) * spec.recoil, math.Rand(-0.35, 0.35) * spec.recoil, 0))
	end
end

function SWEP:PrimaryAttack()
	if self:IsSwitchingAmmo() or self:GetReloading() then return end
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	local spec = self:GetActiveAmmoSpec()
	if self:Clip1() <= 0 then
		if self:IsInfiniteAmmo() or owner:IsNPC() then
			self:SetClip1(spec.clipCap)
		else
			self:EmitSound("weapons/clipempty_pistol.wav", 68, 100)
			self:SetNextPrimaryFire(CurTime() + 0.3)
			return
		end
	end
	if not self:IsInfiniteAmmo() and not owner:IsNPC() then self:TakePrimaryAmmo(1) end
	self:SetNextPrimaryFire(CurTime() + spec.fireDelay)
	self:FireModeBullet(owner, owner:GetShootPos(), owner:GetAimVector(), owner:IsNPC())
end

function SWEP:NPCShoot_Primary(shootPos, shootDir)
	local owner = self:GetOwner()
	if not IsValid(owner) or CurTime() < (self.NextNPCShot or 0) then return end
	self.NextNPCShot = CurTime() + 0.34
	self:FireModeBullet(owner, shootPos, shootDir, true)
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() or self:GetReloading() or self:IsSwitchingAmmo() then return end
	self:SetNextSecondaryFire(CurTime() + 0.16)
	if SERVER then self:SetIronSights(not self:GetIronSights()) end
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
	self:SetReloadEnd(CurTime() + 1.35)
	self:SetNextPrimaryFire(CurTime() + 1.40)
	self:SendWeaponAnim(ACT_VM_RELOAD)
	if SERVER then self:EmitSound("weapons/pistol/pistol_reload1.wav", 68, 100, 0.85) end
end

function SWEP:Think()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	local now = CurTime()
	if self:GetSwitchEnd() > 0 and self:GetPendingAmmoMode() > 0 and now >= self:GetSwitchEnd() then
		local oldSpec = self:GetActiveAmmoSpec()
		local newMode = self:GetPendingAmmoMode()
		local newSpec = self:GetAmmoSpec(newMode)
		self:SetAmmoMode(newMode)
		self:SetPendingAmmoMode(0)
		self:SetSwitchEnd(0)
		if SERVER then
			THE_THING.SwapWeaponAmmoPool(self, owner, oldSpec.ammoType, newSpec.ammoType, newSpec.clipCap, self:IsInfiniteAmmo())
		else
			self.Primary.Ammo = newSpec.ammoType
		end
		return
	end
	if self:GetReloading() and now >= self:GetReloadEnd() then
		self:SetReloading(false)
		local spec = self:GetActiveAmmoSpec()
		if self:IsInfiniteAmmo() then
			self:SetClip1(spec.clipCap)
		elseif SERVER then
			local need = spec.clipCap - self:Clip1()
			local load = math.min(need, owner:GetAmmoCount(self.Primary.Ammo))
			self:SetClip1(self:Clip1() + load)
			owner:RemoveAmmo(load, self.Primary.Ammo)
		end
	end
end

if SERVER then
	hook.Add("PlayerButtonDown", "TheThing_MultiAmmoSwitchKey", function(ply, btn)
		if btn ~= KEY_B or not IsValid(ply) or not ply:Alive() then return end
		local wep = ply:GetActiveWeapon()
		if IsValid(wep) and wep.IsThingMultiAmmo and wep.CycleAmmoMode then
			wep:CycleAmmoMode(ply)
		end
	end)
end

if CLIENT then
	function SWEP:CalcViewModelView(vm, oldPos, oldAng, pos, ang)
		local p = Vector(pos.x, pos.y, pos.z)
		local a = Angle(ang.p, ang.y, ang.r)
		self.ADSBlend = Lerp(math.Clamp(FrameTime() * 12, 0, 1), self.ADSBlend or 0, self:GetIronSights() and 1 or 0)
		local b = self.ADSBlend
		self.BobScale = Lerp(b, 1.0, 0.06)
		self.SwayScale = Lerp(b, 1.0, 0.08)
		if b > 0.004 then
			local off = self.IronSightsPos
			local rAng = self.IronSightsAng or Angle(0, 0, 0)
			a:RotateAroundAxis(a:Right(), rAng.x * b)
			a:RotateAroundAxis(a:Up(), rAng.y * b)
			a:RotateAroundAxis(a:Forward(), rAng.z * b)
			p = p + a:Right() * (off.x * b) + a:Forward() * (off.y * b) + a:Up() * (off.z * b)
		end
		-- Smooth damped-spring recoil (zero snap, tight in ADS!)
		local age = CurTime() - self:GetLastShotTime()
		if age >= 0 and age < 0.28 then
			local rise = math.min(age / 0.028, 1)
			local damp = rise * math.exp(-age * 15)
			local scale = Lerp(b, 1.0, 0.45)
			p = p + a:Forward() * (-1.45 * damp * scale) + a:Up() * (0.28 * damp * scale)
			a:RotateAroundAxis(a:Right(), 2.2 * damp * scale)
		end
		return p, a
	end
	function SWEP:TranslateFOV(fov) return Lerp(self.ADSBlend or 0, fov, 68) end
	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local spec = self:IsSwitchingAmmo() and self:GetAmmoSpec(self:GetPendingAmmoMode()) or self:GetActiveAmmoSpec()
		local line1 = self:IsSwitchingAmmo() and string.format("%s • LOADING %s...", self.WeaponLabel, string.upper(spec.name)) or string.format("%s • %s (%s)", self.WeaponLabel, string.upper(spec.name), spec.hudNote)
		local line2 = "[B / E+R] Ammo  |  [RMB] ADS  |  [R] Reload"
		surface.SetFont("DermaDefaultBold")
		local tw = math.max(surface.GetTextSize(line1), surface.GetTextSize(line2)) + 24
		local bx, by = ScrW() - tw - 28, ScrH() - 168
		draw.RoundedBox(5, bx, by, tw, 40, Color(12, 16, 20, 200))
		surface.SetDrawColor(spec.color.r, spec.color.g, spec.color.b, 220)
		surface.DrawRect(bx, by, 4, 40)
		draw.SimpleText(line1, "DermaDefaultBold", bx + 11, by + 6, spec.color)
		draw.SimpleText(line2, "DermaDefaultBold", bx + 11, by + 22, Color(205, 210, 218))
	end
end

list.Add("NPCUsableWeapons", { class = "weapon_thing_pistol", title = "Outpost 9mm Semi-Auto Pistol" })

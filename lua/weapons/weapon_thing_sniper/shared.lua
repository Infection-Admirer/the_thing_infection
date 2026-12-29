AddCSLuaFile()

SWEP.Base = "weapon_thing_pistol"
SWEP.PrintName = "Outpost .308 Sniper Rifle"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Bolt-Action Shot | RMB: Toggle 4x / 8x Scope | B / E+R: Ammo (Match / HP / AP / HEI) | R: Reload"
SWEP.Category = "The Thing"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 3
SWEP.SlotPos = 3
SWEP.Weight = 8
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = 5
SWEP.Primary.DefaultClip = 20
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "thing_sniper_match"

SWEP.ViewModel = Model("models/the_thing/v_thing_sniper_v3.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_sniper_v3.mdl")
SWEP.UseHands = false

SWEP.IsThingMultiAmmo = true
SWEP.WeaponLabel = ".308 SNIPER"
SWEP.AmmoSwitchTime = 2.15

SWEP.AmmoModes = {
	{ id = 1, name = "Match Grade",  ammoType = "thing_sniper_match", color = Color(235, 195, 95),  dmg = 115, clipCap = 5, fireDelay = 1.25, recoil = 1.0,  spreadHip = 0.045, spreadADS = 0.0005, maxRange = 8192, hudNote = "2.2x CRIT" },
	{ id = 2, name = "Hollow Point", ammoType = "thing_sniper_hp",    color = Color(240, 110, 95),  dmg = 155, clipCap = 5, fireDelay = 1.35, recoil = 1.25, spreadHip = 0.052, spreadADS = 0.001,  maxRange = 2800, hudNote = "FLESH / WEAK VS ARMOR" },
	{ id = 3, name = "Armor-Pierce", ammoType = "thing_sniper_ap",    color = Color(125, 215, 255), dmg = 108, clipCap = 4, fireDelay = 1.40, recoil = 1.42, spreadHip = 0.052, spreadADS = 0.0005, maxRange = 8192, hudNote = "PENETRATES 2 TARGETS" },
	{ id = 4, name = "HEI Explosive",ammoType = "thing_sniper_hei",   color = Color(255, 92, 58),   dmg = 82,  clipCap = 2, fireDelay = 1.75, recoil = 1.78, spreadHip = 0.060, spreadADS = 0.002,  maxRange = 6000, hudNote = "FIRE BLAST / ULTRA SCARCE" },
}

function SWEP:SetupDataTables()
	if self.BaseClass and self.BaseClass.SetupDataTables then
		self.BaseClass.SetupDataTables(self)
	end
	self:NetworkVar("Int", 2, "ScopeLevel") -- 0 = off, 1 = 4x, 2 = 8x
end

function SWEP:Initialize()
	self:SetHoldType("ar2")
	self:SetAmmoMode(1)
	self:SetPendingAmmoMode(0)
	self:SetScopeLevel(0)
	self:SetActiveAmmoName(self.AmmoModes[1].ammoType)
	self.Primary.Ammo = self.AmmoModes[1].ammoType
	if not util.IsValidModel(self.WorldModel) then
		self.WorldModel = Model("models/weapons/w_crossbow.mdl")
	end
end

function SWEP:Deploy()
	self:SetHoldType("ar2")
	self:SetScopeLevel(0)
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetSwitchEnd(0)
	self:SetPendingAmmoMode(0)
	self:SendWeaponAnim(ACT_VM_DRAW)
	self:SetNextPrimaryFire(CurTime() + 0.62)
	return true
end

function SWEP:Holster()
	self:SetScopeLevel(0)
	self:SetIronSights(false)
	self:SetReloading(false)
	self:SetSwitchEnd(0)
	return true
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() or self:GetReloading() or self:IsSwitchingAmmo() then return end
	self:SetNextSecondaryFire(CurTime() + 0.22)
	local nxt = (self:GetScopeLevel() + 1) % 3
	self:SetScopeLevel(nxt)
	self:SetIronSights(nxt > 0)
	if SERVER then self:EmitSound("weapons/zoom.wav", 65, 100 + nxt * 8, 0.7) end
end

function SWEP:FireModeBullet(owner, src, dir, isNPC)
	local spec = isNPC and self.AmmoModes[1] or self:GetActiveAmmoSpec()
	local scoped = (not isNPC) and self:GetScopeLevel() > 0
	local spread = scoped and spec.spreadADS or spec.spreadHip
	local modeId = spec.id
	local wep = self

	owner:FireBullets({
		Num = 1,
		Src = src,
		Dir = dir,
		Spread = Vector(spread, spread, 0),
		Distance = spec.maxRange,
		Tracer = 1,
		TracerName = (modeId == 4) and "AirboatGunTracer" or "Tracer",
		Force = 30,
		Damage = spec.dmg,
		Attacker = owner,
		Inflictor = self,
		Callback = function(atk, tr, dmginfo)
			if not SERVER or not tr.Hit then return end
			local ent = tr.Entity
			if modeId == 4 then
				local blastPos = tr.HitPos + (tr.HitNormal or Vector(0, 0, 1)) * 6
				if THE_THING.CreateThingExplosion then
					THE_THING.CreateThingExplosion(blastPos, 130, 110, atk, IsValid(wep) and wep or atk, 1)
				end
				return
			end
			if not IsValid(ent) then return end
			if tr.HitGroup == HITGROUP_HEAD then
				dmginfo:ScaleDamage(2.2)
			end
			if modeId == 2 and (ent:GetClass() == "npc_combine_s" or (THE_THING.HasHazmat and THE_THING.HasHazmat(ent))) then
				dmginfo:ScaleDamage(0.50)
			elseif modeId == 3 then
				if THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent) then dmginfo:ScaleDamage(1.28) end
				local pDir = tr.Normal
				if pDir and pDir:LengthSqr() > 0.01 then
					atk:FireBullets({
						Num = 1, Src = tr.HitPos + pDir * 14, Dir = pDir, Spread = Vector(0.002, 0.002, 0),
						Distance = 2400, Tracer = 1, TracerName = "Tracer", Force = 22, Damage = spec.dmg * 0.75,
						Attacker = atk, Inflictor = IsValid(wep) and wep or atk, IgnoreEntity = ent,
					})
				end
			end
		end,
	})
	self:EmitSound("weapons/357/357_fire2.wav", 98, math.random(68, 76), 1.0)
	self:SetLastShotTime(CurTime())
	if owner:IsPlayer() then
		if not scoped then self:SendWeaponAnim(ACT_VM_PRIMARYATTACK) end
		owner:SetAnimation(PLAYER_ATTACK1)
		owner:ViewPunch(Angle((scoped and -2.2 or -3.8) * spec.recoil, math.Rand(-0.45, 0.45) * spec.recoil, 0))
	end
end

if CLIENT then
	function SWEP:PreDrawViewModel()
		if self:GetScopeLevel() > 0 then return true end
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
			wAng:RotateAroundAxis(wAng:Right(), -8)
			self.WMEnt:SetRenderOrigin(pos + wAng:Forward() * 6.0 + wAng:Right() * 0.8 - wAng:Up() * 1.4)
			self.WMEnt:SetRenderAngles(wAng)
			self.WMEnt:SetupBones()
			self.WMEnt:DrawModel()
		end
	end
	function SWEP:OnRemove()
		if IsValid(self.WMEnt) then self.WMEnt:Remove() end
	end
	function SWEP:TranslateFOV(fov)
		local sl = self:GetScopeLevel()
		if sl == 1 then return 28 end
		if sl == 2 then return 14 end
		return fov
	end
	function SWEP:DoDrawCrosshair(x, y)
		return self:GetScopeLevel() > 0
	end
	function SWEP:AdjustMouseSensitivity()
		local sl = self:GetScopeLevel()
		if sl == 1 then return 0.35 end
		if sl == 2 then return 0.18 end
		return 1
	end
	function SWEP:DrawHUD()
		local sl = self:GetScopeLevel()
		if sl > 0 then
			local w, h = ScrW(), ScrH()
			local rad = math.min(w, h) * 0.44
			surface.SetDrawColor(0, 0, 0, 255)
			surface.DrawRect(0, 0, w * 0.5 - rad, h)
			surface.DrawRect(w * 0.5 + rad, 0, w * 0.5 - rad, h)
			surface.DrawRect(0, 0, w, h * 0.5 - rad)
			surface.DrawRect(0, h * 0.5 + rad, w, h * 0.5 - rad)
			surface.SetDrawColor(12, 16, 18, 220)
			surface.DrawLine(w * 0.5 - rad, h * 0.5, w * 0.5 + rad, h * 0.5)
			surface.DrawLine(w * 0.5, h * 0.5 - rad, w * 0.5, h * 0.5 + rad)
			draw.SimpleText(sl == 1 and "4x OPTIC" or "8x OPTIC", "DermaDefaultBold", w * 0.5, h * 0.5 + rad - 28, Color(235, 195, 95), TEXT_ALIGN_CENTER)
		end
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local spec = self:IsSwitchingAmmo() and self:GetAmmoSpec(self:GetPendingAmmoMode()) or self:GetActiveAmmoSpec()
		local line1 = self:IsSwitchingAmmo() and string.format("%s • LOADING %s...", self.WeaponLabel, string.upper(spec.name)) or string.format("%s • %s (%s)", self.WeaponLabel, string.upper(spec.name), spec.hudNote)
		local line2 = "[B / E+R] Ammo  |  [RMB] 4x/8x Scope  |  [R] Reload"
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

list.Add("NPCUsableWeapons", { class = "weapon_thing_sniper", title = "Outpost .308 Sniper Rifle" })

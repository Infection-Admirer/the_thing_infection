AddCSLuaFile()

SWEP.PrintName = "Dual 9mm Semi-Auto Pistols"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Fire LEFT Pistol | RMB: Fire RIGHT Pistol | MMB: Dual ADS | B / E+R: Ammo | R: Reload"
SWEP.Category = "The Thing"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 1
SWEP.SlotPos = 3
SWEP.Weight = 6
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = 15   -- Left gun
SWEP.Primary.DefaultClip = 60
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "thing_9mm_fmj"

SWEP.Secondary.ClipSize = 15 -- Right gun
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.ViewModel = Model("models/weapons/v_pistol.mdl")
SWEP.WorldModel = Model("models/weapons/w_pistol.mdl")
SWEP.UseHands = false

SWEP.IsThingMultiAmmo = true
SWEP.IsThingDualWield = true
SWEP.DualViewModel = "models/weapons/v_pistol.mdl"
SWEP.FlipWorldModel180 = true
SWEP.DualSideOffset = 1.4
SWEP.DualFwdOffset = -1.5
SWEP.DualUpOffset = -0.5
-- Dual ADS sight-picture targets (pulls both guns right up to eye-level twin sights flanking the center aiming dot!)
SWEP.DualADSSideOffset = -3.55
SWEP.DualADSFwdOffset = -2.2
SWEP.DualADSUpOffset = 3.85
SWEP.DualADSYawInward = 2.2
SWEP.DualADSRollInward = 4.5
SWEP.DualADSFOV = 60
SWEP.WeaponLabel = "DUAL 9MM"
SWEP.SingleClipCap = 15
SWEP.FireSound = "weapons/pistol/pistol_fire2.wav"
SWEP.ReloadSound = "weapons/pistol/pistol_reload1.wav"
SWEP.FirePitch = 100
SWEP.SpreadBase = 0.064 -- Noticeably wider hipfire accuracy than single pistol!
SWEP.DualRecoil = 2.4
SWEP.ReloadDuration = 2.15
SWEP.AmmoSwitchTime = 2.0

SWEP.AmmoModes = {
	{ id = 1, name = "FMJ",          ammoType = "thing_9mm_fmj", color = Color(235, 195, 95),  dmg = 18, clipCap = 15, fireDelay = 0.16, recoil = 1.0,  maxRange = 2800 },
	{ id = 2, name = "Hollow Point", ammoType = "thing_9mm_hp",  color = Color(240, 110, 95),  dmg = 24, clipCap = 15, fireDelay = 0.19, recoil = 1.25, maxRange = 760  },
	{ id = 3, name = "Armor-Pierce", ammoType = "thing_9mm_ap",  color = Color(125, 215, 255), dmg = 16, clipCap = 13, fireDelay = 0.18, recoil = 1.35, maxRange = 3000 },
	{ id = 4, name = "Incendiary",   ammoType = "thing_9mm_inc", color = Color(255, 148, 42),  dmg = 13, clipCap = 8,  fireDelay = 0.24, recoil = 1.45, maxRange = 720  },
}

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "Reloading")
	self:NetworkVar("Bool", 1, "DualADS")
	self:NetworkVar("Float", 0, "ReloadEnd")
	self:NetworkVar("Float", 1, "SwitchStart")
	self:NetworkVar("Float", 2, "SwitchEnd")
	self:NetworkVar("Float", 3, "LeftKickTime")
	self:NetworkVar("Float", 4, "RightKickTime")
	self:NetworkVar("Float", 5, "ReloadStart")
	self:NetworkVar("Int", 0, "AmmoMode")
	self:NetworkVar("Int", 1, "PendingAmmoMode")
	self:NetworkVar("String", 0, "ActiveAmmoName")
end

function SWEP:GetAmmoSpec(idx) return self.AmmoModes[math.Clamp(idx or 1, 1, #self.AmmoModes)] or self.AmmoModes[1] end
function SWEP:GetActiveAmmoSpec() return self:GetAmmoSpec(self:GetAmmoMode()) end
function SWEP:IsSwitchingAmmo() return self:GetSwitchEnd() > CurTime() and self:GetPendingAmmoMode() > 0 end
function SWEP:IsInfiniteAmmo() return THE_THING and THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool() end

function SWEP:Initialize()
	self:SetHoldType("duel")
	self:SetAmmoMode(1)
	self:SetPendingAmmoMode(0)
	self:SetActiveAmmoName(self.AmmoModes[1].ammoType)
	self.Primary.Ammo = self.AmmoModes[1].ammoType
	self:SetClip1(self.AmmoModes[1].clipCap)
	self:SetClip2(self.AmmoModes[1].clipCap)
end

function SWEP:Deploy()
	self:SetHoldType("duel")
	self:SetReloading(false)
	self:SetDualADS(false)
	self:SetSwitchEnd(0)
	self:SetPendingAmmoMode(0)
	self:SetNextPrimaryFire(CurTime() + 0.45)
	self:SetNextSecondaryFire(CurTime() + 0.45)
	return true
end

function SWEP:Holster()
	self:SetReloading(false)
	self:SetDualADS(false)
	self:SetSwitchEnd(0)
	self.DualADSBlend = 0
	return true
end

function SWEP:CycleAmmoMode(owner)
	if not IsValid(owner) or not owner:IsPlayer() or CurTime() < (self.NextAmmoSwitch or 0) then return end
	self.NextAmmoSwitch = CurTime() + 0.25
	local nextIdx = ((self:IsSwitchingAmmo() and self:GetPendingAmmoMode() or self:GetAmmoMode()) % #self.AmmoModes) + 1
	local dur = self.AmmoSwitchTime or 2.0
	self:SetPendingAmmoMode(nextIdx)
	self:SetSwitchStart(CurTime())
	self:SetSwitchEnd(CurTime() + dur)
	self:SetReloading(false)
	self:SetDualADS(false)
	self:SetNextPrimaryFire(CurTime() + dur + 0.08)
	self:SetNextSecondaryFire(CurTime() + dur + 0.08)
	owner:SetAnimation(PLAYER_RELOAD)
	if SERVER then self:EmitSound(self.ReloadSound, 70, 96, 0.85) end
end

function SWEP:FireDualGun(side) -- side: "left" or "right"
	if self:IsSwitchingAmmo() or self:GetReloading() then return end
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	local spec = self:GetActiveAmmoSpec()
	local isLeft = (side == "left")
	local clip = isLeft and self:Clip1() or self:Clip2()

	if clip <= 0 then
		if self:IsInfiniteAmmo() then
			if isLeft then self:SetClip1(spec.clipCap) else self:SetClip2(spec.clipCap) end
		else
			self:EmitSound("weapons/clipempty_pistol.wav", 68, 100)
			if isLeft then self:SetNextPrimaryFire(CurTime() + 0.3) else self:SetNextSecondaryFire(CurTime() + 0.3) end
			return
		end
	end

	if not self:IsInfiniteAmmo() then
		if isLeft then self:SetClip1(math.max(0, self:Clip1() - 1)) else self:SetClip2(math.max(0, self:Clip2() - 1)) end
	end

	if isLeft then
		self:SetNextPrimaryFire(CurTime() + spec.fireDelay)
		self:SetLeftKickTime(CurTime())
	else
		self:SetNextSecondaryFire(CurTime() + spec.fireDelay)
		self:SetRightKickTime(CurTime())
	end

	local modeId = spec.id
	local inDualADS = self:GetDualADS()
	local sideDist = inDualADS and 2.1 or 5.2
	local src = owner:GetShootPos() + owner:GetRight() * (isLeft and -sideDist or sideDist) - owner:GetUp() * (inDualADS and 0.45 or 2.4)
	local eyeTr = owner:GetEyeTrace()
	local aimDir = (eyeTr.HitPos - src)
	if aimDir:LengthSqr() > 4 then aimDir:Normalize() else aimDir = owner:GetAimVector() end
	local spread = self.SpreadBase * (inDualADS and 0.42 or 1.0) * (spec.recoil or 1.0)
	local isInc = (self.IsRevolverDual and modeId == 3) or (not self.IsRevolverDual and modeId == 4)
	local isAP  = (self.IsRevolverDual and modeId == 4) or (not self.IsRevolverDual and modeId == 3)
	local pellets = (self.IsRevolverDual and modeId == 5) and 6 or 1

	owner:FireBullets({
		Num = pellets,
		Src = src,
		Dir = aimDir,
		Spread = Vector(spread, spread, 0),
		Distance = spec.maxRange,
		Tracer = 0, -- Draw custom tracer from exact left/right barrel pos below!
		Force = self.IsRevolverDual and 13 or 8,
		Damage = spec.dmg,
		Attacker = owner,
		Inflictor = self,
		Callback = function(atk, tr, dmginfo)
			if tr.HitPos then
				local ed = EffectData()
				ed:SetStart(src + aimDir * 14)
				ed:SetOrigin(tr.HitPos)
				ed:SetScale(5000)
				util.Effect(isInc and "AirboatGunTracer" or "Tracer", ed)
			end
			if not SERVER or not tr.Hit or not IsValid(tr.Entity) then return end
			local ent = tr.Entity
			if modeId == 2 and (ent:GetClass() == "npc_combine_s" or (THE_THING.HasHazmat and THE_THING.HasHazmat(ent))) then
				dmginfo:ScaleDamage(0.55)
			elseif isAP and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent) then
				dmginfo:ScaleDamage(1.18)
			elseif isInc then
				dmginfo:SetDamageType(bit.bor(DMG_BULLET, DMG_BURN))
				if ent.Ignite then ent:Ignite(4.5) end
			end
		end,
	})
	self:EmitSound(self.FireSound, 88, math.random(self.FirePitch - 5, self.FirePitch + 5), 0.94)
	owner:SetAnimation(PLAYER_ATTACK1)
	local vpScale = inDualADS and 0.42 or 1.0
	owner:ViewPunch(Angle(-self.DualRecoil * 0.68 * vpScale * spec.recoil, (isLeft and -1 or 1) * math.Rand(0.35, 0.85) * vpScale * spec.recoil, 0))
end

if SERVER then
	hook.Add("PlayerButtonDown", "TheThing_DualWieldADSKey", function(ply, btn)
		if btn ~= MOUSE_MIDDLE or not IsValid(ply) or not ply:Alive() then return end
		local wep = ply:GetActiveWeapon()
		if IsValid(wep) and wep.IsThingDualWield and wep.GetDualADS and wep.SetDualADS then
			if not wep:GetReloading() and not wep:IsSwitchingAmmo() then
				wep:SetDualADS(not wep:GetDualADS())
			end
		end
	end)
end

function SWEP:PrimaryAttack()   self:FireDualGun("left")  end
function SWEP:SecondaryAttack() self:FireDualGun("right") end

function SWEP:Reload()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	if owner:KeyDown(IN_USE) then self:CycleAmmoMode(owner) return end
	if self:GetReloading() or self:IsSwitchingAmmo() then return end
	local spec = self:GetActiveAmmoSpec()
	if self:Clip1() >= spec.clipCap and self:Clip2() >= spec.clipCap then return end
	if not self:IsInfiniteAmmo() and owner:GetAmmoCount(self.Primary.Ammo) <= 0 then return end
	local dur = self.ReloadDuration or 2.15
	self:SetDualADS(false)
	self:SetReloading(true)
	if self.SetReloadStart then self:SetReloadStart(CurTime()) end
	self:SetReloadEnd(CurTime() + dur)
	self:SetNextPrimaryFire(CurTime() + dur + 0.05)
	self:SetNextSecondaryFire(CurTime() + dur + 0.05)
	owner:SetAnimation(PLAYER_RELOAD)
	if SERVER then
		self:EmitSound(self.ReloadSound, 72, 98, 0.85)
		local wep = self
		timer.Simple(dur * 0.50, function()
			if IsValid(wep) and wep:GetReloading() then
				wep:EmitSound(wep.IsRevolverDual and "weapons/357/357_spin1.wav" or "weapons/pistol/pistol_reload1.wav", 68, 108, 0.72)
			end
		end)
		timer.Simple(dur * 0.80, function()
			if IsValid(wep) and wep:GetReloading() then
				wep:EmitSound(wep.IsRevolverDual and "weapons/357/357_reload4.wav" or "weapons/smg1/switch_single.wav", 70, 104, 0.78)
			end
		end)
	end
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
			local oldTotal = math.max(0, self:Clip1()) + math.max(0, self:Clip2())
			if not self:IsInfiniteAmmo() and oldTotal > 0 then
				local def = THE_THING.AmmoTypes[oldSpec.ammoType]
				owner:SetAmmo(math.min(def and def.maxcarry or 999, owner:GetAmmoCount(oldSpec.ammoType) + oldTotal), oldSpec.ammoType)
			end
			self.Primary.Ammo = newSpec.ammoType
			self:SetActiveAmmoName(newSpec.ammoType)
			if self:IsInfiniteAmmo() then
				self:SetClip1(newSpec.clipCap)
				self:SetClip2(newSpec.clipCap)
			else
				local avail = owner:GetAmmoCount(newSpec.ammoType)
				local loadL = math.min(newSpec.clipCap, avail)
				local loadR = math.min(newSpec.clipCap, math.max(0, avail - loadL))
				self:SetClip1(loadL)
				self:SetClip2(loadR)
				owner:RemoveAmmo(loadL + loadR, newSpec.ammoType)
			end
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
			self:SetClip2(spec.clipCap)
		elseif SERVER then
			local needL = math.max(0, spec.clipCap - self:Clip1())
			local loadL = math.min(needL, owner:GetAmmoCount(self.Primary.Ammo))
			self:SetClip1(self:Clip1() + loadL)
			owner:RemoveAmmo(loadL, self.Primary.Ammo)
			local needR = math.max(0, spec.clipCap - self:Clip2())
			local loadR = math.min(needR, owner:GetAmmoCount(self.Primary.Ammo))
			self:SetClip2(self:Clip2() + loadR)
			owner:RemoveAmmo(loadR, self.Primary.Ammo)
		end
	end
end

if CLIENT then
	local MIRROR_MAT = Matrix()
	MIRROR_MAT:Scale(Vector(1, -1, 1))

	function SWEP:PreDrawViewModel() render.SetBlend(0) end
	function SWEP:ViewModelDrawn()
		render.SetBlend(1)
		local ply = LocalPlayer()
		if not IsValid(ply) then return end
		local vmMdl = self.DualViewModel or self.ViewModel
		if not IsValid(self.DualR) or self.DualR:GetModel() ~= vmMdl then
			if IsValid(self.DualR) then self.DualR:Remove() end
			self.DualR = ClientsideModel(vmMdl, RENDERGROUP_OPAQUE)
			if IsValid(self.DualR) then
				self.DualR:SetNoDraw(true)
				local idleSeq = self.DualR:LookupSequence("idle") or self.DualR:LookupSequence("idle01") or 0
				self.DualR:ResetSequence(idleSeq)
			end
		end
		if not IsValid(self.DualL) or self.DualL:GetModel() ~= vmMdl then
			if IsValid(self.DualL) then self.DualL:Remove() end
			self.DualL = ClientsideModel(vmMdl, RENDERGROUP_OPAQUE)
			if IsValid(self.DualL) then
				self.DualL:SetNoDraw(true)
				local idleSeq = self.DualL:LookupSequence("idle") or self.DualL:LookupSequence("idle01") or 0
				self.DualL:ResetSequence(idleSeq)
			end
		end

		local eyePos, eyeAng = ply:EyePos(), ply:EyeAngles()
		self.DualADSBlend = Lerp(math.Clamp(FrameTime() * 12, 0, 1), self.DualADSBlend or 0, self:GetDualADS() and 1 or 0)
		local ab = self.DualADSBlend
		self.BobScale = Lerp(ab, 1.0, 0.06)
		self.SwayScale = Lerp(ab, 1.0, 0.08)

		-- Smooth damped-spring recoil curves (0 on frame 0 -> fast smooth peak -> graceful settle, ZERO snap!)
		local function kickCurve(t)
			if t < 0 or t >= 0.30 then return 0 end
			return math.min(t / 0.032, 1) * math.exp(-t * 12.5)
		end
		local lKick = kickCurve(CurTime() - self:GetLeftKickTime())
		local rKick = kickCurve(CurTime() - self:GetRightKickTime())
		local kScale = Lerp(ab, 1.0, 0.45)

		local sideOff = Lerp(ab, self.DualSideOffset or 1.4, self.DualADSSideOffset or -3.55)
		local fwdOff  = Lerp(ab, self.DualFwdOffset  or -1.5, self.DualADSFwdOffset  or -2.2)
		local upOff   = Lerp(ab, self.DualUpOffset   or -0.5, self.DualADSUpOffset   or 3.85)
		local yawIn   = (self.DualADSYawInward  or 2.2)  * ab
		local rollIn  = (self.DualADSRollInward or 4.5) * ab

		-- Smooth procedural reload & ammo-switch animation for both pistols and revolvers!
		local function smoothstep(a, b, x)
			if x <= a then return 0 end
			if x >= b then return 1 end
			local u = (x - a) / (b - a)
			return u * u * (3 - 2 * u)
		end
		local function bell(x, a, peak, b)
			if x <= a or x >= b then return 0 end
			if x < peak then return smoothstep(a, peak, x) end
			return 1 - smoothstep(peak, b, x)
		end

		local now = CurTime()
		local relFrac = -1
		if self:GetReloading() and self:GetReloadEnd() > now then
			local rEnd = self:GetReloadEnd()
			local rStart = (self.GetReloadStart and self:GetReloadStart()) or 0
			if rStart <= 0 or rStart >= rEnd then
				rStart = rEnd - (self.ReloadDuration or 2.15)
			end
			local rDur = math.max(0.15, rEnd - rStart)
			relFrac = math.Clamp((now - rStart) / rDur, 0, 1)
		elseif self:IsSwitchingAmmo() then
			local sStart = self:GetSwitchStart()
			local sDur = math.max(0.15, self:GetSwitchEnd() - sStart)
			relFrac = math.Clamp((now - sStart) / sDur, 0, 1)
		end

		local function getReloadPose(side) -- side: "left" or "right"
			if relFrac < 0 then return 0, 0, 0, 0, 0, 0 end
			local isL = (side == "left")
			local s = isL and 1 or -1 -- +1 = left hand, -1 = right hand
			local f = relFrac
			local dipStart = isL and 0.20 or 0.34
			local dipPeak  = isL and 0.43 or 0.56
			local dipEnd   = isL and 0.68 or 0.80
			local dip = bell(f, dipStart, dipPeak, dipEnd)
			local seatBump = bell(f, dipPeak + 0.04, dipPeak + 0.10, dipPeak + 0.18)

			if self.IsRevolverDual then
				-- Revolvers: swing-out & tip up to dump brass -> staggered speedloader dip -> crisp wrist-flick cylinder snap!
				local dump = bell(f, 0.0, 0.15, 0.30)
				local shake = math.sin(f * 34 * math.pi) * dump * 5.0
				local flick = bell(f, 0.76, 0.85, 0.98)
				local dFwd   = -1.8 * dip - 1.2 * flick + 0.8 * dump
				local dSide  = 1.2 * dip + 1.4 * dump - 1.6 * flick
				local dUp    = 1.2 * dump - 10.2 * dip + 1.4 * seatBump + 0.8 * flick
				local dPitch = 38.0 * dump - 44.0 * dip + 14.0 * seatBump + 14.0 * flick + shake
				local dYaw   = -18.0 * s * dump - 12.0 * s * dip + 20.0 * s * flick
				local dRoll  = 48.0 * s * dump + 22.0 * s * dip - 42.0 * s * flick
				return dFwd, dSide, dUp, dPitch, dYaw, dRoll
			else
				-- Semi-auto pistols: tilt inward & eject spent mags -> staggered mag-swap dip -> twin slide-release snap!
				local eject = bell(f, 0.0, 0.14, 0.28)
				local ejectJolt = bell(f, 0.10, 0.16, 0.22)
				local rack = bell(f, 0.74, 0.84, 0.98)
				local dFwd   = -2.2 * dip - 1.7 * rack + 0.7 * eject
				local dSide  = 1.0 * dip - 1.2 * eject - 0.8 * rack
				local dUp    = 0.8 * eject - 11.2 * dip + 1.8 * seatBump + 0.9 * rack
				local dPitch = 24.0 * eject + 8.0 * ejectJolt - 30.0 * dip + 15.0 * seatBump + 14.0 * rack
				local dYaw   = -16.0 * s * eject - 10.0 * s * dip - 8.0 * s * rack
				local dRoll  = 34.0 * s * eject + 18.0 * s * dip + 18.0 * s * rack
				return dFwd, dSide, dUp, dPitch, dYaw, dRoll
			end
		end

		local rFwd, rSide, rUp, rPitch, rYaw, rRoll = getReloadPose("right")
		local lFwd, lSide, lUp, lPitch, lYaw, lRoll = getReloadPose("left")

		-- Right held weapon model (facing straight FORWARD +X; converges & tilts subtly inward in Dual ADS)
		if IsValid(self.DualR) then
			local rPos = eyePos + eyeAng:Forward() * (fwdOff + rFwd - rKick * 2.1 * kScale) + eyeAng:Right() * (sideOff + rSide) + eyeAng:Up() * (upOff + rUp + rKick * 0.38 * kScale)
			local rAng = Angle(eyeAng.p, eyeAng.y, eyeAng.r)
			rAng:RotateAroundAxis(rAng:Up(), yawIn + rYaw)
			rAng:RotateAroundAxis(rAng:Forward(), -rollIn + rRoll + rKick * 2.2 * kScale)
			rAng:RotateAroundAxis(rAng:Right(), rPitch + rKick * 8.2 * kScale)
			self.DualR:SetRenderOrigin(rPos)
			self.DualR:SetRenderAngles(rAng)
			self.DualR:SetupBones()
			self.DualR:DrawModel()
		end

		-- Left held weapon model (horizontally mirrored across player's vertical plane so BOTH hands grip & face straight FORWARD +X!)
		if IsValid(self.DualL) then
			local lPos = eyePos + eyeAng:Forward() * (fwdOff + lFwd - lKick * 2.1 * kScale) - eyeAng:Right() * (sideOff + lSide) + eyeAng:Up() * (upOff + lUp + lKick * 0.38 * kScale)
			local lAng = Angle(eyeAng.p, eyeAng.y, eyeAng.r)
			lAng:RotateAroundAxis(lAng:Up(), -yawIn + lYaw)
			lAng:RotateAroundAxis(lAng:Forward(), rollIn + lRoll - lKick * 2.2 * kScale)
			lAng:RotateAroundAxis(lAng:Right(), lPitch + lKick * 8.2 * kScale)
			self.DualL:SetRenderOrigin(lPos)
			self.DualL:SetRenderAngles(lAng)
			self.DualL:EnableMatrix("RenderMultiply", MIRROR_MAT)
			self.DualL:SetupBones()
			render.CullMode(MATERIAL_CULLMODE_CW)
			self.DualL:DrawModel()
			render.CullMode(MATERIAL_CULLMODE_CCW)
			self.DualL:DisableMatrix("RenderMultiply")
		end
	end

	function SWEP:TranslateFOV(fov)
		return Lerp(self.DualADSBlend or 0, fov, self.DualADSFOV or 62)
	end

	function SWEP:AdjustMouseSensitivity()
		return Lerp(self.DualADSBlend or 0, 1.0, 0.65)
	end

	function SWEP:DoDrawCrosshair(x, y)
		return (self.DualADSBlend or 0) > 0.55
	end

	function SWEP:DrawWorldModel()
		local owner = self:GetOwner()
		if not IsValid(owner) then
			self:DrawModel()
			return
		end
		local flipWorld = self.FlipWorldModel180 == true
		local function drawInHand(slotEntKey, boneName)
			local b = owner:LookupBone(boneName)
			if not b then return end
			local pos, ang = owner:GetBonePosition(b)
			if not pos or not ang then return end
			if not IsValid(self[slotEntKey]) then
				self[slotEntKey] = ClientsideModel(self.WorldModel, RENDERGROUP_OPAQUE)
				if IsValid(self[slotEntKey]) then self[slotEntKey]:SetNoDraw(true) end
			end
			if IsValid(self[slotEntKey]) then
				local wAng = Angle(ang.p, ang.y, ang.r)
				if flipWorld then
					-- w_pistol.mdl muzzle points along -X: rotate 180 deg around Up so third-person dual pistols face FORWARDS!
					wAng:RotateAroundAxis(wAng:Up(), 180)
				end
				self[slotEntKey]:SetRenderOrigin(pos + wAng:Forward() * (flipWorld and -3.0 or 4.0) - wAng:Up() * 1.2)
				self[slotEntKey]:SetRenderAngles(wAng)
				self[slotEntKey]:SetupBones()
				self[slotEntKey]:DrawModel()
			end
		end
		drawInHand("DualWorldR", "ValveBiped.Bip01_R_Hand")
		drawInHand("DualWorldL", "ValveBiped.Bip01_L_Hand")
	end

	function SWEP:OnRemove()
		render.SetBlend(1)
		if IsValid(self.DualL) then self.DualL:Remove() end
		if IsValid(self.DualR) then self.DualR:Remove() end
		if IsValid(self.DualWorldL) then self.DualWorldL:Remove() end
		if IsValid(self.DualWorldR) then self.DualWorldR:Remove() end
	end
	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local spec = self:IsSwitchingAmmo() and self:GetAmmoSpec(self:GetPendingAmmoMode()) or self:GetActiveAmmoSpec()
		local txt = string.format("%s • %s  |  L: %d  •  R: %d", self.WeaponLabel, string.upper(spec.name), self:Clip1(), self:Clip2())
		local txt2 = "[LMB] Left  |  [RMB] Right  |  [MMB] Dual ADS  |  [B / E+R] Ammo"
		surface.SetFont("DermaDefaultBold")
		local tw = math.max(surface.GetTextSize(txt), surface.GetTextSize(txt2)) + 24
		local bx, by = ScrW() - tw - 28, ScrH() - 168
		draw.RoundedBox(5, bx, by, tw, 40, Color(12, 16, 20, 200))
		surface.SetDrawColor(spec.color.r, spec.color.g, spec.color.b, 220)
		surface.DrawRect(bx, by, 4, 40)
		draw.SimpleText(txt, "DermaDefaultBold", bx + 11, by + 6, spec.color)
		draw.SimpleText(txt2, "DermaDefaultBold", bx + 11, by + 22, Color(205, 210, 218))

		-- Clean minimal sight-dot + twin-barrel brackets when zoomed into Dual ADS!
		local ab = self.DualADSBlend or 0
		if ab > 0.55 then
			local alpha = math.Clamp((ab - 0.55) / 0.45, 0, 1) * 195
			local cx, cy = ScrW() * 0.5, ScrH() * 0.5
			surface.SetDrawColor(235, 245, 235, alpha)
			surface.DrawRect(cx - 1, cy - 1, 2, 2)
			surface.SetDrawColor(spec.color.r, spec.color.g, spec.color.b, alpha * 0.65)
			surface.DrawRect(cx - 12, cy - 1, 5, 2)
			surface.DrawRect(cx + 7, cy - 1, 5, 2)
		end
	end
end

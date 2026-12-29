AddCSLuaFile()

SWEP.PrintName = "Outpost 31 Binoculars"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Zoom In (2x / 4x / 8x) | RMB: Lower / Toggle Optics"
SWEP.Category = "The Thing"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 0
SWEP.SlotPos = 4
SWEP.Weight = 2
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = false

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.ViewModel = Model("models/the_thing/v_thing_binoculars_v2.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_binoculars.mdl")
SWEP.UseHands = false

function SWEP:SetupDataTables()
	self:NetworkVar("Int", 0, "ZoomStep") -- 0 = lowered, 1 = 2x, 2 = 4x, 3 = 8x
end

function SWEP:Initialize()
	self:SetHoldType("camera")
	self:SetZoomStep(0)
end

function SWEP:Deploy()
	self:SetHoldType("camera")
	self:SetZoomStep(0)
	return true
end

function SWEP:Holster()
	self:SetZoomStep(0)
	return true
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	self:SetNextPrimaryFire(CurTime() + 0.18)
	local nxt = (self:GetZoomStep() >= 3) and 1 or (self:GetZoomStep() + 1)
	self:SetZoomStep(nxt)
	if SERVER then self:EmitSound("weapons/zoom.wav", 62, 92 + nxt * 10, 0.75) end
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	self:SetNextSecondaryFire(CurTime() + 0.18)
	local nxt = (self:GetZoomStep() > 0) and 0 or 1
	self:SetZoomStep(nxt)
	if SERVER then self:EmitSound("weapons/zoom.wav", 62, 90, 0.75) end
end

if CLIENT then
	local ZOOM_FOV = { [0] = 90, [1] = 45, [2] = 24, [3] = 12 }
	local ZOOM_LABEL = { [1] = "2x", [2] = "4x", [3] = "8x" }
	local COMPASS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

	function SWEP:PreDrawViewModel()
		if self:GetZoomStep() > 0 then return true end
	end

	function SWEP:TranslateFOV(fov)
		local z = self:GetZoomStep()
		if z > 0 then return ZOOM_FOV[z] or fov end
		return fov
	end

	function SWEP:AdjustMouseSensitivity()
		local z = self:GetZoomStep()
		if z == 1 then return 0.55 end
		if z == 2 then return 0.30 end
		if z == 3 then return 0.15 end
		return 1
	end

	function SWEP:DrawHUD()
		local z = self:GetZoomStep()
		if z <= 0 then
			draw.SimpleText("[LMB / RMB] Raise Outpost 31 Binoculars (2x / 4x / 8x)", "DermaDefaultBold", ScrW() * 0.5, ScrH() - 62, Color(220, 225, 232), TEXT_ALIGN_CENTER)
			return
		end

		local ply = LocalPlayer()
		if not IsValid(ply) then return end
		local w, h = ScrW(), ScrH()
		local r = math.min(w, h) * 0.36
		local cxL, cxR, cy = w * 0.5 - r * 0.62, w * 0.5 + r * 0.62, h * 0.5

		-- Darkened outer frame + dual binocular optical matte rings
		surface.SetDrawColor(4, 6, 9, 255)
		surface.DrawRect(0, 0, w, cy - r)
		surface.DrawRect(0, cy + r, w, h - (cy + r))
		surface.DrawRect(0, 0, cxL - r, h)
		surface.DrawRect(cxR + r, 0, w - (cxR + r), h)

		surface.SetDrawColor(10, 14, 18, 210)
		surface.DrawLine(w * 0.5 - 40, cy, w * 0.5 + 40, cy)
		surface.DrawLine(w * 0.5, cy - 28, w * 0.5, cy + 28)

		-- Optical rangefinder readout & compass bearing
		local tr = ply:GetEyeTrace()
		local distUnits = math.Round(ply:EyePos():Distance(tr.HitPos))
		local distMeters = math.Round(distUnits * 0.01905, 1)
		local yaw = (math.Round(ply:EyeAngles().y) % 360 + 360) % 360
		local dirIdx = (math.floor(((360 - yaw) + 22.5) / 45) % 8) + 1
		local readout = string.format("ZOOM %s   |   RANGE: %.1fm (%du)   |   BEARING: %03d° %s", ZOOM_LABEL[z], distMeters, distUnits, math.Round(360 - yaw) % 360, COMPASS[dirIdx])
		draw.RoundedBox(4, w * 0.5 - 210, cy + r - 48, 420, 26, Color(8, 12, 16, 210))
		draw.SimpleText(readout, "DermaDefaultBold", w * 0.5, cy + r - 35, Color(235, 195, 95), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

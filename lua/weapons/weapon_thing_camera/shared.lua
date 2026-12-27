AddCSLuaFile()

SWEP.PrintName = "Security Camera Kit"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Mount Camera on Wall | RMB: View Live CCTV Feeds | R: Reclaim Camera"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = 4
SWEP.Primary.DefaultClip = 4
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 4
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 5
SWEP.SlotPos = 3
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/weapons/c_slam.mdl")
SWEP.WorldModel = Model("models/the_thing/security_camera.mdl")
SWEP.ViewModelFOV = 54
SWEP.UseHands = true

function SWEP:Initialize()
	self:SetHoldType("slam")
	self.NextReclaim = 0
end

function SWEP:CanMountAt(tr)
	return tr.Hit and not tr.HitSky and IsValid(tr.Entity) == false or (tr.Hit and not tr.HitSky and tr.Entity:IsWorld())
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	self:SetNextPrimaryFire(CurTime() + 0.55)
	if not SERVER then return end

	local infAmmo = THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
	if not infAmmo and self:Clip1() <= 0 then
		owner:EmitSound("buttons/button10.wav", 68, 90, 0.7)
		if THE_THING.NotifyPlayer then
			THE_THING.NotifyPlayer(owner, "[CAMERA KIT] No cameras left! Press [R] on a mounted camera to reclaim it.", Color(255, 165, 75))
		end
		return
	end

	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 150,
		filter = owner,
		mask = MASK_SOLID_BRUSHONLY,
	})
	if not tr.Hit or tr.HitSky then
		owner:EmitSound("buttons/button10.wav", 66, 95, 0.6)
		if THE_THING.NotifyPlayer then
			THE_THING.NotifyPlayer(owner, "[CAMERA KIT] Aim at a solid wall or ceiling within 150 units.", Color(255, 195, 95))
		end
		return
	end

	local cam = ents.Create("ent_thing_camera")
	if not IsValid(cam) then return end

	local ang = tr.HitNormal:Angle()
	if math.abs(tr.HitNormal.z) > 0.7 then
		ang = Angle(tr.HitNormal.z < 0 and 38 or -18, owner:EyeAngles().y, 0)
	else
		ang.p = math.Clamp(ang.p + 14, -65, 65)
		ang.r = 0
	end

	cam:SetPos(tr.HitPos + tr.HitNormal * 4.5)
	cam:SetAngles(ang)
	local room = THE_THING.GetOutpostRoomName and THE_THING.GetOutpostRoomName(tr.HitPos) or "SECTOR"
	cam:Spawn()
	cam:Activate()
	cam:SetBaseOrientation(ang)
	cam:SetCamLabel(string.upper(room) .. " CAM")

	undo.Create("Security Camera")
		undo.AddEntity(cam)
		undo.SetPlayer(owner)
	undo.Finish()

	if not infAmmo then
		self:SetClip1(math.max(0, self:Clip1() - 1))
	end

	self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
	owner:SetAnimation(PLAYER_ATTACK1)
	cam:EmitSound("physics/metal/metal_box_impact_soft2.wav", 74, 118, 0.85)
	if THE_THING.SyncMonitorCounts then THE_THING.SyncMonitorCounts() end
	if THE_THING.NotifyPlayer then
		THE_THING.NotifyPlayer(owner, "[CAMERA KIT] Mounted " .. cam:GetCamLabel() .. " (" .. self:Clip1() .. " left).", Color(120, 235, 165))
	end
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	self:SetNextSecondaryFire(CurTime() + 0.5)
	if not SERVER then return end

	if IsValid(owner.ThingViewingCamera) then
		if THE_THING.StopViewingCameras then
			THE_THING.StopViewingCameras(owner)
		end
	else
		if THE_THING.StartViewingCameras then
			THE_THING.StartViewingCameras(owner, self)
		end
	end
end

function SWEP:Reload()
	if not SERVER then return end
	if CurTime() < (self.NextReclaim or 0) then return end
	self.NextReclaim = CurTime() + 0.5

	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 150,
		filter = owner,
	})
	local cam = tr.Entity
	if IsValid(cam) and cam:GetClass() == "ent_thing_camera" then
		local lbl = cam:GetCamLabel()
		cam:Remove()
		self:SetClip1(math.min(self:GetMaxClip1(), self:Clip1() + 1))
		owner:EmitSound("items/ammo_pickup.wav", 70, 108, 0.8)
		if THE_THING.SyncMonitorCounts then THE_THING.SyncMonitorCounts() end
		if THE_THING.NotifyPlayer then
			THE_THING.NotifyPlayer(owner, "[CAMERA KIT] Reclaimed " .. lbl .. " (" .. self:Clip1() .. "/" .. self:GetMaxClip1() .. ").", Color(145, 225, 255))
		end
	end
end

if CLIENT then
	local GhostEnt = nil

	function SWEP:OnRemove()
		if IsValid(GhostEnt) then
			GhostEnt:Remove()
			GhostEnt = nil
		end
	end

	hook.Add("PostDrawTranslucentRenderables", "TheThing_CameraKitPreview", function()
		local ply = LocalPlayer()
		if not IsValid(ply) or not ply:Alive() then return end
		if IsValid(ply:GetNWEntity("TheThing_ViewingCam")) then return end
		local wep = ply:GetActiveWeapon()
		if not IsValid(wep) or wep:GetClass() ~= "weapon_thing_camera" then
			if IsValid(GhostEnt) then GhostEnt:SetNoDraw(true) end
			return
		end

		local tr = util.TraceLine({
			start = ply:GetShootPos(),
			endpos = ply:GetShootPos() + ply:GetAimVector() * 150,
			filter = ply,
			mask = MASK_SOLID_BRUSHONLY,
		})
		if not tr.Hit or tr.HitSky then
			if IsValid(GhostEnt) then GhostEnt:SetNoDraw(true) end
			return
		end

		if not IsValid(GhostEnt) then
			local mdl = file.Exists("models/the_thing/security_camera.mdl", "GAME") and "models/the_thing/security_camera.mdl" or "models/maxofs2d/camera.mdl"
			GhostEnt = ClientsideModel(mdl, RENDERGROUP_TRANSLUCENT)
			if IsValid(GhostEnt) then
				GhostEnt:SetModelScale(mdl == "models/the_thing/security_camera.mdl" and 1.0 or 1.25, 0)
				GhostEnt:SetRenderMode(RENDERMODE_TRANSALPHA)
				GhostEnt:SetNoDraw(true)
			end
		end
		if not IsValid(GhostEnt) then return end

		local ang = tr.HitNormal:Angle()
		if math.abs(tr.HitNormal.z) > 0.7 then
			ang = Angle(tr.HitNormal.z < 0 and 38 or -18, ply:EyeAngles().y, 0)
		else
			ang.p = math.Clamp(ang.p + 14, -65, 65)
			ang.r = 0
		end
		local infAmmo = THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
		local canPlace = infAmmo or wep:Clip1() > 0

		GhostEnt:SetRenderOrigin(tr.HitPos + tr.HitNormal * 4.5)
		GhostEnt:SetRenderAngles(ang)
		GhostEnt:SetupBones()
		render.SetColorModulation(canPlace and 0.35 or 1.0, canPlace and 1.0 or 0.25, canPlace and 0.55 or 0.25)
		render.SetBlend(0.55)
		GhostEnt:DrawModel()
		render.SetBlend(1)
		render.SetColorModulation(1, 1, 1)
	end)

	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		if IsValid(LocalPlayer():GetNWEntity("TheThing_ViewingCam")) then return end
		local cx, cy = ScrW() * 0.5, ScrH() - 92
		local infAmmo = THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
		local cnt = infAmmo and "INF" or (self:Clip1() .. "/" .. self:GetMaxClip1())
		draw.SimpleTextOutlined(
			string.format("CAMERA KIT [%s]  |  LMB: Mount Camera  |  RMB: Live CCTV  |  R: Reclaim", cnt),
			"DermaDefaultBold", cx, cy, Color(145, 232, 250), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 225)
		)
	end
end

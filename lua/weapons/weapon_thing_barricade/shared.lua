AddCSLuaFile()

SWEP.PrintName = "Barricade Hammer"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Barricade Door (14s), Window (8s), Vent (6s), or Repair Generator/Camera\nRMB: Place Window/Vent Planks on Surface | R: Dismantle Barricade"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 5
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 5
SWEP.SlotPos = 1
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/the_thing/v_thing_barricade.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_barricade.mdl")
SWEP.ViewModelFOV = 62
SWEP.UseHands = false

local DOOR_CLASSES = {
	["func_door"] = true,
	["func_door_rotating"] = true,
	["prop_door_rotating"] = true,
}

local WINDOW_CLASSES = {
	["func_breakable"] = true,
	["func_breakable_surf"] = true,
}

function SWEP:Initialize()
	self:SetHoldType("melee")
	self.NextDismantle = 0
end

function SWEP:BuildBarricade(forceWindow)
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	self:SetNextPrimaryFire(CurTime() + 0.8)
	self:SetNextSecondaryFire(CurTime() + 0.8)
	self:SendWeaponAnim(ACT_VM_HITCENTER)
	owner:SetAnimation(PLAYER_ATTACK1)

	if not SERVER then return end

	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 135,
		filter = owner,
	})
	if not tr.Hit or tr.HitSky then
		owner:ChatPrint("[BARRICADE] Aim directly at a door or window frame.")
		return
	end

	local ent = tr.Entity
	if IsValid(ent) and ent:GetClass() == "ent_thing_barricade" then
		-- Repair existing barricade!
		ent:SetBreachProgress(0)
		ent.BarricadeHP = ent.MaxBarricadeHP or 240
		ent:EmitSound("physics/wood/wood_crate_impact_hard2.wav", 82, 108, 0.9)
		owner:ChatPrint("[BARRICADE] Repaired barricade back to 100%.")
		return
	end

	-- Repair Outpost 31 Generator
	if IsValid(ent) and ent:GetClass() == "ent_thing_generator" and ent.RepairWithHammer then
		ent:RepairWithHammer(owner, 45)
		return
	end

	-- Repair Security Camera
	if IsValid(ent) and ent:GetClass() == "ent_thing_camera" and ent.RepairWithHammer then
		ent:RepairWithHammer(owner, 40)
		return
	end

	local kind = nil
	local targetPortal = NULL
	local ventKey = nil
	local ventPosOverride = nil

	-- Check if aiming directly at an Outpost 31 vent grate OR an already-broken open vent duct mouth!
	local isAimedVentGrate = IsValid(ent) and WINDOW_CLASSES[ent:GetClass()] and string.StartWith(string.lower(ent:GetName() or ""), "outpost_vent_grate_")
	if isAimedVentGrate then
		if IsValid(ent.ThingBarricade) then
			owner:ChatPrint("[BARRICADE] This vent is already barricaded!")
			return
		end
		kind = "vent"
		targetPortal = ent
		ventKey = THE_THING.FindVentPortalKeyByPos and THE_THING.FindVentPortalKeyByPos(ent:WorldSpaceCenter(), 76) or nil
	elseif not forceWindow and IsValid(ent) and DOOR_CLASSES[ent:GetClass()] then
		if IsValid(ent.ThingBarricade) then
			owner:ChatPrint("[BARRICADE] This door is already barricaded!")
			return
		end
		kind = "door"
		targetPortal = ent
	elseif IsValid(ent) and WINDOW_CLASSES[ent:GetClass()] then
		if IsValid(ent.ThingBarricade) then
			owner:ChatPrint("[BARRICADE] This window is already barricaded!")
			return
		end
		kind = "window"
		targetPortal = ent
	else
		-- Check nearby Outpost 31 vent portal (works even when the metal grate has ALREADY been smashed!)
		if THE_THING.FindVentPortalKeyByPos then
			local vk, vPortal = THE_THING.FindVentPortalKeyByPos(tr.HitPos, 68)
			if vk and vPortal then
				if THE_THING.GetVentPortalBarricade and IsValid(THE_THING.GetVentPortalBarricade(vk)) then
					owner:ChatPrint("[BARRICADE] This vent is already barricaded!")
					return
				end
				kind = "vent"
				ventKey = vk
				ventPosOverride = (vPortal.roomPos + vPortal.ductPos) * 0.5 + Vector(0, 0, 22)
				-- Link unbroken grate if still present
				if vPortal.grate then
					local g = ents.FindByName(vPortal.grate)[1]
					if IsValid(g) then targetPortal = g end
				end
			end
		end

		if not kind and forceWindow then
			kind = "window"
			targetPortal = NULL
		elseif not kind then
			-- Check if a door or breakable window is within 64 units of aim point
			for _, near in ipairs(ents.FindInSphere(tr.HitPos, 64)) do
				if IsValid(near) and not IsValid(near.ThingBarricade) then
					if DOOR_CLASSES[near:GetClass()] then
						kind = "door"
						targetPortal = near
						break
					elseif WINDOW_CLASSES[near:GetClass()] then
						kind = string.StartWith(string.lower(near:GetName() or ""), "outpost_vent_grate_") and "vent" or "window"
						targetPortal = near
						if kind == "vent" and THE_THING.FindVentPortalKeyByPos then
							ventKey = THE_THING.FindVentPortalKeyByPos(near:WorldSpaceCenter(), 76)
						end
						break
					end
				end
			end
		end
	end

	if not kind and not forceWindow then
		for _, near in ipairs(ents.FindInSphere(tr.HitPos, 68)) do
			if IsValid(near) and near:GetClass() == "ent_thing_generator" and near.RepairWithHammer then
				near:RepairWithHammer(owner, 45)
				return
			elseif IsValid(near) and near:GetClass() == "ent_thing_camera" and near.RepairWithHammer then
				near:RepairWithHammer(owner, 40)
				return
			end
		end
	end

	if not kind then
		owner:ChatPrint("[BARRICADE] Aim at a Door, Window, Vent, or Generator (LMB), or use RMB to board up any opening.")
		return
	end

	local bar = ents.Create("ent_thing_barricade")
	if not IsValid(bar) then return end

	local ang = tr.HitNormal:Angle()
	ang:RotateAroundAxis(tr.HitNormal, 90)

	local pos = tr.HitPos + tr.HitNormal * 3.0
	if IsValid(targetPortal) and kind == "door" then
		local center = targetPortal:WorldSpaceCenter()
		pos = Vector(center.x, center.y, math.Clamp(tr.HitPos.z, center.z - 12, center.z + 12)) + tr.HitNormal * 4.5
	elseif kind == "vent" then
		if IsValid(targetPortal) then
			pos = targetPortal:WorldSpaceCenter() + tr.HitNormal * 3.5
		elseif ventPosOverride then
			pos = ventPosOverride
		end
	end

	bar:SetPos(pos)
	bar:SetAngles(ang)
	bar:Spawn()
	bar:Activate()
	bar:AttachToPortal(targetPortal, kind, ventKey)
	if THE_THING.AlertThingsToNoise then
		THE_THING.AlertThingsToNoise(pos, 680, owner, "barricade")
	end

	local secs = (kind == "door" and 14) or (kind == "vent" and 6) or 8
	owner:ChatPrint(string.format("[BARRICADE] Built %s barricade (%ds Thing breach time).", string.upper(kind), secs))
end

function SWEP:PrimaryAttack()
	self:BuildBarricade(false)
end

function SWEP:SecondaryAttack()
	self:BuildBarricade(true)
end

function SWEP:Reload()
	if not SERVER then return end
	if CurTime() < (self.NextDismantle or 0) then return end
	self.NextDismantle = CurTime() + 0.6

	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 135,
		filter = owner,
	})
	if IsValid(tr.Entity) and tr.Entity:GetClass() == "ent_thing_barricade" then
		tr.Entity:EmitSound("physics/wood/wood_plank_break2.wav", 80, 105, 0.85)
		tr.Entity:Remove()
		owner:ChatPrint("[BARRICADE] Dismantled barricade.")
	end
end

if CLIENT then
	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local cx, cy = ScrW() * 0.5, ScrH() - 92
		draw.SimpleTextOutlined("BARRICADE HAMMER  |  LMB: Door (14s) / Window (8s) / Vent (6s) / Repair Gen & Cam  |  RMB: Surface Planks  |  R: Dismantle", "DermaDefaultBold", cx, cy, Color(235, 205, 145), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220))
	end
end

-- The Thing: Outpost 31 Infection
-- Client-side CCTV Camera Viewer, Night-Vision & Alert HUD

THE_THING = THE_THING or {}

local NightVision = false
local NextCmdTime = 0
local LastAlertBanner = nil
local LastAlertUntil = 0

net.Receive("TheThing_CameraAlert", function()
	local label = net.ReadString()
	local kind = net.ReadString()
	LastAlertBanner = string.format("[CCTV ALERT] %s detected on %s!", kind, label)
	LastAlertUntil = CurTime() + 5.5
	surface.PlaySound("buttons/blip2.wav")
end)

local function SendCamCmd(cmd)
	if CurTime() < NextCmdTime then return end
	NextCmdTime = CurTime() + 0.18
	net.Start("TheThing_CameraCmd")
		net.WriteString(cmd)
	net.SendToServer()
end

hook.Add("CalcView", "TheThing_CameraCalcView", function(ply, pos, angles, fov)
	local cam = ply:GetNWEntity("TheThing_ViewingCam")
	if not IsValid(cam) or not cam.GetLensPos then return end
	return {
		origin = cam:GetLensPos(),
		angles = cam:GetLensAngles(),
		fov = 78,
		drawviewer = true,
	}
end)

hook.Add("RenderScreenspaceEffects", "TheThing_CameraFX", function()
	local ply = LocalPlayer()
	local cam = IsValid(ply) and ply:GetNWEntity("TheThing_ViewingCam") or NULL
	if not IsValid(cam) then return end

	local destroyed = cam.GetIsDestroyed and cam:GetIsDestroyed()
	local powered = cam.GetIsPowered and cam:GetIsPowered()
	if destroyed or not powered then return end

	if NightVision then
		DrawColorModify({
			["$pp_colour_addr"] = 0.0,
			["$pp_colour_addg"] = 0.14,
			["$pp_colour_addb"] = 0.02,
			["$pp_colour_brightness"] = 0.12,
			["$pp_colour_contrast"] = 1.45,
			["$pp_colour_colour"] = 0.25,
			["$pp_colour_mulr"] = 0.0,
			["$pp_colour_mulg"] = 0.45,
			["$pp_colour_mulb"] = 0.0,
		})
	else
		DrawColorModify({
			["$pp_colour_addr"] = 0.0,
			["$pp_colour_addg"] = 0.03,
			["$pp_colour_addb"] = 0.03,
			["$pp_colour_brightness"] = 0.02,
			["$pp_colour_contrast"] = 1.18,
			["$pp_colour_colour"] = 0.22,
			["$pp_colour_mulr"] = 0.0,
			["$pp_colour_mulg"] = 0.0,
			["$pp_colour_mulb"] = 0.0,
		})
	end
end)

hook.Add("PlayerBindPress", "TheThing_CameraControls", function(ply, bind, pressed)
	if not pressed then return end
	local cam = ply:GetNWEntity("TheThing_ViewingCam")
	if not IsValid(cam) then return end

	if bind == "+attack" or bind == "+moveright" then
		SendCamCmd("next")
		return true
	elseif bind == "+attack2" or bind == "+moveleft" then
		SendCamCmd("prev")
		return true
	elseif bind == "+reload" then
		NightVision = not NightVision
		surface.PlaySound("items/nvg_on.wav")
		return true
	elseif bind == "+use" or bind == "+jump" or bind == "cancelselect" then
		SendCamCmd("exit")
		return true
	end
end)

hook.Add("HUDPaint", "TheThing_CameraHUD", function()
	local ply = LocalPlayer()
	if not IsValid(ply) then return end
	local cam = ply:GetNWEntity("TheThing_ViewingCam")

	if not IsValid(cam) then
		if LastAlertBanner and CurTime() < LastAlertUntil then
			local hide = THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool()
			if not hide then
				draw.SimpleTextOutlined(LastAlertBanner, "DermaDefaultBold", ScrW() * 0.5, 92, math.sin(CurTime() * 14) > 0 and Color(255, 70, 62) or Color(255, 185, 85), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
			end
		end
		return
	end

	local w, h = ScrW(), ScrH()
	local t = CurTime()

	local destroyed = cam.GetIsDestroyed and cam:GetIsDestroyed()
	local powered = cam.GetIsPowered and cam:GetIsPowered()
	local label = (cam.GetCamLabel and cam:GetCamLabel() ~= "") and cam:GetCamLabel() or "CAMERA"
	local idx = ply:GetNWInt("TheThing_ViewingCamIdx", 1)
	local total = ply:GetNWInt("TheThing_ViewingCamTotal", 1)
	local hp = cam.GetCamHealth and cam:GetCamHealth() or 0
	local maxHP = math.max(1, cam.GetCamMaxHealth and cam:GetCamMaxHealth() or 100)
	local isAlert = (cam.GetAlertUntil and t < cam:GetAlertUntil())

	if destroyed or not powered then
		-- 100% opaque pitch-black screen when destroyed or unpowered (zero 3D bleed-through!)
		surface.SetDrawColor(0, 0, 0, 255)
		surface.DrawRect(0, 0, w, h)
		local msg = destroyed and "NO SIGNAL — CAMERA DESTROYED" or "NO SIGNAL — MAIN POWER OFFLINE"
		local sub = destroyed and "REPAIR CAMERA WITH BARRICADE HAMMER OR SWITCH FEED" or "RESTORE MAIN GENERATOR POWER"
		draw.SimpleTextOutlined(msg, "DermaLarge", w * 0.5, h * 0.5 - 12, Color(255, 70, 62), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, Color(0, 0, 0, 255))
		draw.SimpleTextOutlined(sub, "DermaDefaultBold", w * 0.5, h * 0.5 + 24, Color(150, 155, 162), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 255))
	else
		-- Scanlines (only while camera feed is live!)
		surface.SetDrawColor(0, 0, 0, 32)
		for y = 0, h, 4 do
			surface.DrawRect(0, y, w, 1)
		end

		-- Motion anomaly tracking brackets on visible active Things
		for cls, _ in pairs(THE_THING.Config.ThingClasses or {}) do
			for _, ent in ipairs(ents.FindByClass(cls)) do
				if IsValid(ent) and ent:Health() > 0 then
					local scr = ent:WorldSpaceCenter():ToScreen()
					if scr.visible and scr.x > 0 and scr.x < w and scr.y > 0 and scr.y < h then
						surface.SetDrawColor(255, 65, 55, 210)
						surface.DrawOutlinedRect(scr.x - 28, scr.y - 42, 56, 84, 2)
						draw.SimpleTextOutlined("[! MOTION ANOMALY !]", "DermaDefaultBold", scr.x, scr.y - 52, Color(255, 75, 65), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220))
					end
				end
			end
		end
	end

	-- Outer CCTV frame brackets
	surface.SetDrawColor((not destroyed and powered and NightVision) and 90 or 180, (destroyed or not powered) and 85 or 240, (not destroyed and powered and NightVision) and 120 or ((destroyed or not powered) and 85 or 230), 175)
	surface.DrawRect(24, 24, 48, 3); surface.DrawRect(24, 24, 3, 48)
	surface.DrawRect(w - 72, 24, 48, 3); surface.DrawRect(w - 27, 24, 3, 48)
	surface.DrawRect(24, h - 27, 48, 3); surface.DrawRect(24, h - 72, 3, 48)
	surface.DrawRect(w - 72, h - 27, 48, 3); surface.DrawRect(w - 27, h - 72, 3, 48)

	-- Top-left REC/OFF + camera title
	if destroyed or not powered then
		draw.RoundedBox(8, 42, 42, 16, 16, Color(70, 74, 78))
		draw.SimpleTextOutlined(string.format("OFF  |  [%d/%d] %s", idx, total, label), "Trebuchet24", 68, 50, Color(195, 200, 205), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 245))
	else
		if math.sin(t * 5) > -0.2 then
			draw.RoundedBox(8, 42, 42, 16, 16, Color(255, 50, 45))
		end
		draw.SimpleTextOutlined(string.format("REC  |  [%d/%d] %s", idx, total, label), "Trebuchet24", 68, 50, Color(235, 248, 245), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 235))
	end

	local statusStr = destroyed and "OFFLINE (DESTROYED)" or (not powered and "NO POWER" or (isAlert and ("ALERT: " .. (cam:GetLastAlertText() or "MOTION")) or "ONLINE"))
	local statusCol = (destroyed or not powered or isAlert) and Color(255, 75, 65) or Color(105, 255, 145)
	draw.SimpleTextOutlined(string.format("STATUS: %s   |   HP: %d%%   |   NV: %s", statusStr, math.floor((hp / maxHP) * 100), NightVision and "ON" or "OFF"), "DermaDefaultBold", 68, 76, statusCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230))

	draw.SimpleTextOutlined(os.date("%Y-%m-%d  %H:%M:%S"), "DermaDefaultBold", w - 42, 50, Color(210, 235, 230), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230))

	-- Bottom control bar
	draw.RoundedBox(4, w * 0.5 - 320, h - 58, 640, 32, Color(10, 14, 18, 200))
	draw.SimpleTextOutlined("[LMB / D] Next   |   [RMB / A] Prev   |   [R] Night Vision   |   [E / SPACE] Exit", "DermaDefaultBold", w * 0.5, h - 42, Color(165, 235, 245), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220))
end)

-- The Thing: Outpost 31 Infection
-- Server-side Security Camera (CCTV) Manager:
--   - Room naming, power sync, live feed viewing & PVS streaming
--   - Silent assimilation & active Thing detection
--   - Security Officer NPC dispatch & destroyed camera alerts

THE_THING = THE_THING or {}
THE_THING.ConsoleAlerts = THE_THING.ConsoleAlerts or {}
THE_THING._NextConsoleAlertID = THE_THING._NextConsoleAlertID or 1

local ALERT_PRIORITY = {
	["SIGNAL LOST"] = 1,
	["HOSTILE THING"] = 2,
	["ASSIMILATION"] = 3,
}

local function IsStationPowerAvailable()
	if string.lower(game.GetMap() or "") ~= "gm_outpost31" then
		return true
	end
	if THE_THING.CVars and THE_THING.CVars.OutpostSpecialFeatures and not THE_THING.CVars.OutpostSpecialFeatures:GetBool() then
		return true
	end
	return THE_THING.OutpostPowerOn ~= false
end

local function IsOutpost31()
	return string.lower(game.GetMap() or "") == "gm_outpost31"
end

function THE_THING.GetOutpostRoomName(pos)
	if not IsOutpost31() then return "Sector" end
	local x, y, z = pos.x, pos.y, pos.z
	if z < -60 then
		if y > 2400 then return "Ice Cavern" end
		return "Basement"
	end
	if y >= 1650 and x >= -920 and x <= -240 then return "Generator Shed" end
	if x >= -128 and x <= 128 and y >= -960 and y <= 1088 then return "Main Hallway" end
	if x >= -1216 and x <= -192 and y >= -960 and y <= -192 then return "Rec Room" end
	if x >= -1216 and x <= -192 and y >= -128 and y <= 384 then return "Mess Hall" end
	if x >= -704 and x <= -192 and y >= 448 and y <= 1088 then return "Radio Room" end
	if x >= -1216 and x <= -704 and y >= 448 and y <= 1088 then return "Crew Quarters" end
	if x >= 192 and x <= 1216 and y >= -960 and y <= -128 then return "Infirmary" end
	if x >= 192 and x <= 704 and y >= -64 and y <= 384 then return "Armory" end
	if x >= 704 and x <= 1216 and y >= -64 and y <= 384 then return "Mudroom" end
	if x >= 192 and x <= 704 and y >= 448 and y <= 896 then return "Dog Kennel" end
	if x >= 192 and x <= 704 and y >= 904 and y <= 1088 then return "Security Room" end
	if x >= 704 and x <= 1216 and y >= 448 and y <= 1088 then return "Snow-Cat Bay" end
	return "Exterior"
end

function THE_THING.GetAllCameras()
	local cams = {}
	for _, c in ipairs(ents.FindByClass("ent_thing_camera")) do
		if IsValid(c) then
			table.insert(cams, c)
		end
	end
	table.SortByMember(cams, "EntIndex", true)
	return cams
end

function THE_THING.SyncMonitorCounts()
	local cams = THE_THING.GetAllCameras()
	local online = 0
	for _, c in ipairs(cams) do
		if c:IsOperational() then
			online = online + 1
		end
	end
	for _, mon in ipairs(ents.FindByClass("ent_thing_camera_monitor")) do
		if IsValid(mon) then
			mon:SetOnlineCams(online)
			mon:SetTotalCams(#cams)
		end
	end
end

local function SetMonitorAlert(text)
	for _, mon in ipairs(ents.FindByClass("ent_thing_camera_monitor")) do
		if IsValid(mon) then
			mon:SetLastAlert(text)
			mon:SetAlertUntil(CurTime() + 10.0)
		end
	end
end

function THE_THING.StopViewingCameras(ply)
	if not IsValid(ply) then return end
	ply.ThingViewingCamera = nil
	ply:SetNWEntity("TheThing_ViewingCam", NULL)
	ply:SetNWInt("TheThing_ViewingCamIdx", 0)
	ply:SetNWInt("TheThing_ViewingCamTotal", 0)
end

function THE_THING.StartViewingCameras(ply, sourceEnt)
	if not IsValid(ply) or not ply:IsPlayer() or not ply:Alive() then return false end
	if IsOutpost31() and (not THE_THING.CVars.OutpostSpecialFeatures or THE_THING.CVars.OutpostSpecialFeatures:GetBool()) and THE_THING.OutpostPowerOn == false then
		ply:EmitSound("buttons/button10.wav", 70, 82, 0.75)
		if THE_THING.NotifyPlayer then
			THE_THING.NotifyPlayer(ply, "[CCTV] Cannot view cameras — Main Generator power is OFFLINE!", Color(255, 85, 70))
		end
		return false
	end
	local cams = THE_THING.GetAllCameras()
	if #cams == 0 then
		if THE_THING.NotifyPlayer then
			THE_THING.NotifyPlayer(ply, "[CCTV] No security cameras are deployed.", Color(255, 195, 95))
		end
		return false
	end

	local startIdx = 1
	if IsValid(sourceEnt) and sourceEnt:GetClass() == "ent_thing_camera" then
		for i, c in ipairs(cams) do
			if c == sourceEnt then startIdx = i break end
		end
	end

	local cam = cams[startIdx]
	ply.ThingViewingCamera = cam
	ply:SetNWEntity("TheThing_ViewingCam", cam)
	ply:SetNWInt("TheThing_ViewingCamIdx", startIdx)
	ply:SetNWInt("TheThing_ViewingCamTotal", #cams)
	ply:EmitSound("buttons/blip1.wav", 65, 112, 0.65)
	return true
end

function THE_THING.CycleViewingCamera(ply, dir)
	if not IsValid(ply) or not IsValid(ply.ThingViewingCamera) then return end
	local cams = THE_THING.GetAllCameras()
	if #cams == 0 then
		THE_THING.StopViewingCameras(ply)
		return
	end
	local curIdx = 1
	for i, c in ipairs(cams) do
		if c == ply.ThingViewingCamera then curIdx = i break end
	end
	local nextIdx = ((curIdx - 1 + (dir or 1)) % #cams) + 1
	local cam = cams[nextIdx]
	ply.ThingViewingCamera = cam
	ply:SetNWEntity("TheThing_ViewingCam", cam)
	ply:SetNWInt("TheThing_ViewingCamIdx", nextIdx)
	ply:SetNWInt("TheThing_ViewingCamTotal", #cams)
	ply:EmitSound("buttons/lightswitch2.wav", 62, 108, 0.5)
end

function THE_THING.SyncAllCameraPower(powerOn)
	powerOn = powerOn == true
	for _, cam in ipairs(ents.FindByClass("ent_thing_camera")) do
		if IsValid(cam) and cam.SetPowerOnline then
			cam:SetPowerOnline(powerOn)
		end
	end
	for _, mon in ipairs(ents.FindByClass("ent_thing_camera_monitor")) do
		if IsValid(mon) and mon.SetPowerOnline then
			mon:SetPowerOnline(powerOn)
		end
	end
	if not powerOn then
		THE_THING.ConsoleAlerts = {}
		for _, ply in ipairs(player.GetAll()) do
			if IsValid(ply) and IsValid(ply.ThingViewingCamera) then
				THE_THING.StopViewingCameras(ply)
				if THE_THING.NotifyPlayer then
					THE_THING.NotifyPlayer(ply, "[CCTV] SIGNAL LOST — Main power went offline!", Color(255, 75, 65))
				end
			end
		end
	end
	THE_THING.SyncMonitorCounts()
end

net.Receive("TheThing_CameraCmd", function(_, ply)
	if not IsValid(ply) then return end
	local cmd = net.ReadString()
	if cmd == "next" then
		THE_THING.CycleViewingCamera(ply, 1)
	elseif cmd == "prev" then
		THE_THING.CycleViewingCamera(ply, -1)
	elseif cmd == "exit" then
		THE_THING.StopViewingCameras(ply)
	elseif cmd == "open_handheld" then
		THE_THING.StartViewingCameras(ply, nil)
	end
end)

hook.Add("SetupPlayerVisibility", "TheThing_CameraPVS", function(ply)
	local cam = ply.ThingViewingCamera
	if IsValid(cam) and cam:IsOperational() then
		AddOriginToPVS(cam:GetLensPos())
	end
end)

hook.Add("PlayerDeath", "TheThing_CameraExitOnDeath", function(ply)
	if IsValid(ply.ThingViewingCamera) then
		THE_THING.StopViewingCameras(ply)
	end
end)

hook.Add("PlayerDisconnected", "TheThing_CameraExitOnLeave", function(ply)
	ply.ThingViewingCamera = nil
end)

hook.Add("EntityTakeDamage", "TheThing_CameraExitOnDamage", function(ent)
	if IsValid(ent) and ent:IsPlayer() and IsValid(ent.ThingViewingCamera) then
		THE_THING.StopViewingCameras(ent)
	end
end)

local function CameraCanSeeEntity(cam, target)
	if not IsValid(cam) or not cam:IsOperational() or not IsValid(target) then return false end
	local lensPos = cam:GetLensPos()
	local tgtPos = target:WorldSpaceCenter()
	if lensPos:DistToSqr(tgtPos) > (760 * 760) then return false end
	local dir = (tgtPos - lensPos):GetNormalized()
	local fwd = cam:GetLensAngles():Forward()
	if fwd:Dot(dir) < 0.35 then return false end
	if THE_THING.HasClearSight then
		return THE_THING.HasClearSight(lensPos, tgtPos, { cam, target })
	end
	local tr = util.TraceLine({ start = lensPos, endpos = tgtPos, filter = { cam, target }, mask = MASK_SOLID_BRUSHONLY })
	return not tr.Hit
end

function THE_THING.IsOfficerAtCameraConsole(npc)
	if not IsValid(npc) or npc:Health() <= 0 or (THE_THING.IsInfected and THE_THING.IsInfected(npc)) then
		return false, nil
	end
	if not IsStationPowerAvailable() then
		return false, nil
	end
	local nPos = npc:GetPos()
	local bestMon, bestDistSq = nil, 145 * 145
	for _, mon in ipairs(ents.FindByClass("ent_thing_camera_monitor")) do
		if IsValid(mon) and mon:GetIsPowered() then
			local dSq = nPos:DistToSqr(mon:GetPos())
			if dSq <= bestDistSq then
				local clear = true
				local lookPos = mon:WorldSpaceCenter() + Vector(0, 0, 18)
				if THE_THING.HasClearSight then
					clear = THE_THING.HasClearSight(npc:EyePos(), lookPos, { npc, mon })
				else
					local tr = util.TraceLine({ start = npc:EyePos(), endpos = lookPos, filter = { npc, mon }, mask = MASK_SOLID_BRUSHONLY })
					clear = not tr.Hit
				end
				if clear then
					bestDistSq = dSq
					bestMon = mon
				end
			end
		end
	end
	return IsValid(bestMon), bestMon
end

function THE_THING.RecordConsoleAlert(cam, alertType, suspect, alertPos)
	if not IsStationPowerAvailable() then return nil end
	local hasPoweredMon = false
	for _, mon in ipairs(ents.FindByClass("ent_thing_camera_monitor")) do
		if IsValid(mon) and mon:GetIsPowered() then
			hasPoweredMon = true
			break
		end
	end
	if not hasPoweredMon then return nil end

	local now = CurTime()
	THE_THING.ConsoleAlerts = THE_THING.ConsoleAlerts or {}
	for i = #THE_THING.ConsoleAlerts, 1, -1 do
		local a = THE_THING.ConsoleAlerts[i]
		if not a or now > (a.expiresAt or 0) then
			table.remove(THE_THING.ConsoleAlerts, i)
		end
	end

	local camLabel = (IsValid(cam) and cam.GetCamLabel and cam:GetCamLabel() ~= "") and cam:GetCamLabel() or "CCTV"
	local resolvedPos = alertPos or (IsValid(suspect) and suspect:GetPos()) or (IsValid(cam) and cam:GetPos())
	for _, a in ipairs(THE_THING.ConsoleAlerts) do
		local sameSuspect = IsValid(suspect) and a.suspect == suspect
		local sameCam = (not IsValid(suspect)) and IsValid(cam) and a.cam == cam
		if a.alertType == alertType and (sameSuspect or sameCam) then
			a.alertPos = resolvedPos or a.alertPos
			a.cam = cam or a.cam
			a.camLabel = camLabel
			a.time = now
			a.expiresAt = now + 24.0
			SetMonitorAlert(alertType .. " — " .. camLabel)
			return a
		end
	end

	local id = THE_THING._NextConsoleAlertID or 1
	THE_THING._NextConsoleAlertID = id + 1
	local alert = {
		id = id,
		alertType = alertType,
		cam = cam,
		camLabel = camLabel,
		suspect = IsValid(suspect) and suspect or nil,
		alertPos = resolvedPos,
		time = now,
		expiresAt = now + 24.0,
		acknowledgedBy = {},
		radioSent = false,
	}
	table.insert(THE_THING.ConsoleAlerts, alert)
	SetMonitorAlert(alertType .. " — " .. camLabel)
	return alert
end

function THE_THING.DispatchSecurityOfficerToAlert(npc, rec, alert)
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return false end
	if not IsValid(npc) or npc:Health() <= 0 or not rec or not (THE_THING.IsSecurityRole and THE_THING.IsSecurityRole(rec.role) or rec.role == "security") or not alert then return false end
	if THE_THING.IsInfected and THE_THING.IsInfected(npc) then return false end

	alert.acknowledgedBy[npc] = true
	local suspect = alert.suspect
	local camLabel = alert.camLabel or "CCTV"
	local alertPos = alert.alertPos or (IsValid(suspect) and suspect:GetPos()) or (IsValid(alert.cam) and alert.cam:GetPos())
	local officerName = THE_THING.GetSubjectName and THE_THING.GetSubjectName(npc) or "Security Officer"

	local function hasClearSight(target, maxDist)
		if not IsValid(target) then return false end
		if npc:GetPos():DistToSqr(target:GetPos()) > (maxDist * maxDist) then return false end
		if THE_THING.HasClearSight then
			return THE_THING.HasClearSight(npc:EyePos(), target:WorldSpaceCenter(), { npc, target })
		end
		local tr = util.TraceLine({ start = npc:EyePos(), endpos = target:WorldSpaceCenter(), filter = { npc, target }, mask = MASK_SOLID_BRUSHONLY })
		return not tr.Hit
	end

	local function resetNavState()
		rec.navPath = nil
		rec.navPathGoal = nil
		rec.navWpIdx = 1
		rec._activeMoveTarget = nil
		rec._lastMovePos = nil
		rec._lastMoveTime = CurTime()
		rec._reissueAt = 0
		rec.nextMove = 0
	end

	if alert.alertType == "ASSIMILATION" and IsValid(suspect) then
		rec.state = "intercepting"
		rec.interceptType = "ASSIMILATION"
		rec.interceptTarget = suspect
		rec.interceptPos = alertPos
		rec.interceptUntil = CurTime() + 45.0
		rec.interceptCamLabel = camLabel
		resetNavState()

		if suspect:IsPlayer() then
			if THE_THING.RememberExposedPlayer then
				THE_THING.RememberExposedPlayer(npc, suspect, "Caught assimilating on CCTV (" .. camLabel .. ")!")
			end
			if THE_THING.BlowPlayerCover then
				THE_THING.BlowPlayerCover(suspect, "Caught on " .. camLabel .. " performing a silent assimilation!")
			end
			if not hasClearSight(suspect, 1100) and npc.GetEnemy and npc:GetEnemy() == suspect and npc.SetEnemy then
				npc:SetEnemy(NULL)
			end
		else
			suspect.CaughtOnCCTV = true
			if THE_THING.EnsureTrustRecord then
				local tr = THE_THING.EnsureTrustRecord(npc, suspect)
				if tr then
					tr.score = 0
					tr.confirmedHostile = true
					tr.lastReason = "Caught assimilating on " .. camLabel
				end
			end
			if npc.AddEntityRelationship then npc:AddEntityRelationship(suspect, D_HT, 99) end
			if hasClearSight(suspect, 1100) then
				if npc.SetNPCState then npc:SetNPCState(NPC_STATE_COMBAT) end
				if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(suspect, suspect:GetPos()) end
				if npc.SetEnemy then npc:SetEnemy(suspect) end
			elseif npc.SetEnemy then
				npc:SetEnemy(NULL)
			end
			for _, ally in ipairs(ents.FindInSphere(npc:GetPos(), 520)) do
				if IsValid(ally) and ally ~= npc and ally ~= suspect and ally:IsNPC() and ally:Health() > 0
					and not THE_THING.IsInfected(ally) and THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(ally) then
					if ally.AddEntityRelationship then ally:AddEntityRelationship(suspect, D_HT, 99) end
					if ally.UpdateEnemyMemory then ally:UpdateEnemyMemory(suspect, suspect:GetPos()) end
				end
			end
		end

		if not alert.radioSent then
			alert.radioSent = true
			local suspectName = THE_THING.GetSubjectName and THE_THING.GetSubjectName(suspect) or "a suspect"
			THE_THING.BroadcastRadio(
				string.format("[SECURITY] %s caught %s assimilating on %s! Rushing to intercept!", officerName, suspectName, camLabel),
				Color(255, 85, 65)
			)
		end
		return true
	elseif alert.alertType == "HOSTILE THING" and IsValid(suspect) then
		rec.state = "intercepting"
		rec.interceptType = "HOSTILE THING"
		rec.interceptTarget = suspect
		rec.interceptPos = alertPos
		rec.interceptUntil = CurTime() + 45.0
		rec.interceptCamLabel = camLabel
		resetNavState()

		local sight = hasClearSight(suspect, 1450)
		if THE_THING.IsThingMonster and THE_THING.IsThingMonster(suspect) then
			if npc.AddEntityRelationship then npc:AddEntityRelationship(suspect, D_NU, 99) end
			local bullseye = suspect.NPCTargetBullseye
			if IsValid(bullseye) then
				if npc.AddEntityRelationship then npc:AddEntityRelationship(bullseye, D_HT, 99) end
				if sight then
					if npc.SetNPCState then npc:SetNPCState(NPC_STATE_COMBAT) end
					if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(bullseye, bullseye:GetPos()) end
					if npc.SetEnemy then npc:SetEnemy(bullseye) end
				elseif npc.SetEnemy then
					-- Do NOT lock m_hEnemy onto an occluded distant target (breaks C++ SCHED_FORCED_GO_RUN!)
					npc:SetEnemy(NULL)
				end
				for _, ally in ipairs(ents.FindInSphere(npc:GetPos(), 520)) do
					if IsValid(ally) and ally ~= npc and ally ~= suspect and ally:IsNPC() and ally:Health() > 0
						and not THE_THING.IsInfected(ally) and THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(ally) then
						if ally.AddEntityRelationship then
							ally:AddEntityRelationship(suspect, D_NU, 99)
							ally:AddEntityRelationship(bullseye, D_HT, 99)
						end
						if ally.UpdateEnemyMemory then ally:UpdateEnemyMemory(bullseye, bullseye:GetPos()) end
					end
				end
			end
		elseif suspect:IsPlayer() then
			if npc.AddEntityRelationship then npc:AddEntityRelationship(suspect, D_HT, 99) end
			if sight then
				if npc.SetNPCState then npc:SetNPCState(NPC_STATE_COMBAT) end
				if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(suspect, suspect:GetPos()) end
				if npc.SetEnemy then npc:SetEnemy(suspect) end
			elseif npc.SetEnemy then
				npc:SetEnemy(NULL)
			end
		end

		if not alert.radioSent then
			alert.radioSent = true
			THE_THING.BroadcastRadio(
				string.format("[SECURITY] %s spotted a Thing on %s! Rushing to engage!", officerName, camLabel),
				Color(255, 75, 55)
			)
		end
		return true
	elseif alert.alertType == "SIGNAL LOST" then
		rec.state = "intercepting"
		rec.interceptType = "SIGNAL LOST"
		rec.interceptTarget = nil
		rec.interceptPos = alertPos
		rec.interceptUntil = CurTime() + 30.0
		rec.interceptCamLabel = camLabel
		resetNavState()
		if npc.SetEnemy then npc:SetEnemy(NULL) end

		if not alert.radioSent then
			alert.radioSent = true
			THE_THING.BroadcastRadio(
				string.format("[SECURITY] %s lost signal on %s — moving to investigate!", officerName, camLabel),
				Color(255, 145, 70)
			)
		end
		return true
	end
	return false
end

function THE_THING.CheckConsoleAlertsForOfficer(npc, rec)
	local atCon = THE_THING.IsOfficerAtCameraConsole(npc)
	if not atCon then return false end

	local now = CurTime()
	local best, bestPrio, bestTime = nil, -1, -1
	THE_THING.ConsoleAlerts = THE_THING.ConsoleAlerts or {}
	for i = #THE_THING.ConsoleAlerts, 1, -1 do
		local a = THE_THING.ConsoleAlerts[i]
		local deadTarget = (a.alertType == "HOSTILE THING" or a.alertType == "ASSIMILATION") and (not IsValid(a.suspect) or (a.suspect:IsPlayer() and not a.suspect:Alive()) or (not a.suspect:IsPlayer() and a.suspect:Health() <= 0))
		if not a or now > (a.expiresAt or 0) or deadTarget then
			table.remove(THE_THING.ConsoleAlerts, i)
		elseif not a.acknowledgedBy[npc] then
			local prio = ALERT_PRIORITY[a.alertType] or 0
			if prio > bestPrio or (prio == bestPrio and (a.time or 0) > bestTime) then
				best = a
				bestPrio = prio
				bestTime = a.time or 0
			end
		end
	end

	if best then
		return THE_THING.DispatchSecurityOfficerToAlert(npc, rec, best)
	end
	return false
end

local function DispatchSecurityOfficers(cam, alertType, suspect, alertPos)
	local alert = THE_THING.RecordConsoleAlert(cam, alertType, suspect, alertPos)
	if not alert then return end

	local newPrio = ALERT_PRIORITY[alertType] or 0
	for npc, rec in pairs(THE_THING.Specialists or {}) do
		if IsValid(npc) and npc:Health() > 0 and (THE_THING.IsSecurityRole and THE_THING.IsSecurityRole(rec.role) or rec.role == "security") and not THE_THING.IsInfected(npc) then
			if THE_THING.IsOfficerAtCameraConsole(npc) then
				local curPrio = (rec.state == "intercepting" and (ALERT_PRIORITY[rec.interceptType] or 0)) or -1
				if rec.state ~= "intercepting" or newPrio > curPrio then
					THE_THING.DispatchSecurityOfficerToAlert(npc, rec, alert)
				end
			end
		end
	end
end

function THE_THING.CheckCamerasForIncident(attacker, victim, incidentType)
	if not SERVER or not IsValid(attacker) then return false end
	local caught = false
	for _, cam in ipairs(ents.FindByClass("ent_thing_camera")) do
		if IsValid(cam) and cam:IsOperational() and CameraCanSeeEntity(cam, attacker) then
			caught = true
			local lbl = cam:GetCamLabel()
			cam:TriggerAlert(incidentType or "ASSIMILATION", attacker)
			SetMonitorAlert((incidentType or "ASSIMILATION") .. " — " .. lbl)
			net.Start("TheThing_CameraAlert")
				net.WriteString(lbl)
				net.WriteString(incidentType or "ASSIMILATION")
			net.Broadcast()
			DispatchSecurityOfficers(cam, incidentType or "ASSIMILATION", attacker, attacker:GetPos())
		end
	end
	return caught
end

function THE_THING.OnCameraDestroyed(cam, attacker)
	THE_THING.SyncMonitorCounts()
	local lbl = (IsValid(cam) and cam.GetCamLabel and cam:GetCamLabel() ~= "") and cam:GetCamLabel() or "CCTV"
	SetMonitorAlert("SIGNAL LOST — " .. lbl)
	DispatchSecurityOfficers(cam, "SIGNAL LOST", nil, IsValid(cam) and cam:GetPos() or nil)
end

function THE_THING.FindTargetableCamera(fromPos, maxDist)
	maxDist = maxDist or 900
	local maxSq = maxDist * maxDist
	local best, bestSq = nil, maxSq
	for _, cam in ipairs(ents.FindByClass("ent_thing_camera")) do
		if IsValid(cam) and cam:IsOperational() then
			local dSq = fromPos:DistToSqr(cam:GetPos())
			if dSq < bestSq then
				bestSq = dSq
				best = cam
			end
		end
	end
	return best
end

-- Periodic CCTV scanning loop (every 0.45s)
timer.Create("TheThing_CameraScanLoop", 0.45, 0, function()
	local now = CurTime()
	THE_THING.SyncMonitorCounts()

	local cams = {}
	for _, c in ipairs(ents.FindByClass("ent_thing_camera")) do
		if IsValid(c) and c:IsOperational() then table.insert(cams, c) end
	end
	if #cams == 0 then return end

	-- 1. Check disguised Imitation NPCs & infected Players currently assimilating (or < 2.2s post-assimilation)
	for ent, rec in pairs(THE_THING.InfectedNPCs or {}) do
		if IsValid(ent) and ent:Health() > 0 and (ent.IsSilentAssimilating or (ent.LastSilentAssimilateEnd and (now - ent.LastSilentAssimilateEnd) < 2.2)) then
			if now >= (ent.NextCamAlertAt or 0) then
				if THE_THING.CheckCamerasForIncident(ent, nil, "ASSIMILATION") then
					ent.NextCamAlertAt = now + 4.0
				end
			end
		end
	end
	for ply, _ in pairs(THE_THING.InfectedPlayers or {}) do
		if IsValid(ply) and ply:Alive() and (ply.IsSilentAssimilating or (ply.LastSilentAssimilateEnd and (now - ply.LastSilentAssimilateEnd) < 2.2)) then
			if now >= (ply.NextCamAlertAt or 0) then
				if THE_THING.CheckCamerasForIncident(ply, nil, "ASSIMILATION") then
					ply.NextCamAlertAt = now + 4.0
				end
			end
		end
	end

	-- 2. Check active Thing monsters & transformed players visible to cameras
	for cls, _ in pairs(THE_THING.Config.ThingClasses or {}) do
		for _, t in ipairs(ents.FindByClass(cls)) do
			if IsValid(t) and t:Health() > 0 and (not t.GetIsTransformed or t:GetIsTransformed()) and now >= (t.NextCamSpotAt or 0) then
				if THE_THING.CheckCamerasForIncident(t, nil, "HOSTILE THING") then
					t.NextCamSpotAt = now + 6.5
				end
			end
		end
	end
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and ply:GetNWBool("TheThing_PlayerTransformed", false) and now >= (ply.NextCamSpotAt or 0) then
			if THE_THING.CheckCamerasForIncident(ply, nil, "HOSTILE THING") then
				ply.NextCamSpotAt = now + 6.5
			end
		end
	end
end)

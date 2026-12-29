-- The Thing: Outpost 31 Infection
-- Specialist Human & Combine NPCs:
--   - Scientist (HL2 Labcoat) & Combine Hazmat Scientist
--   - Doomsday Prepper (Hazmat + Flamethrower + Molotovs + Barricades) & Combine Hazmat Prepper
--   - Trapper (.357 Revolver + Laser Mines + Tripwire Flame Traps + Infected Exit-Trapping)
--   - Combine Flameteam (Flamethrower + Molotovs + Incendiary Weaponry + 55% Fire Resistance)

THE_THING = THE_THING or {}
THE_THING.Specialists = THE_THING.Specialists or {} -- [npc] = { role, isCombine, ... }
THE_THING.ClearedSubjects = THE_THING.ClearedSubjects or {} -- [npc] = true

local DOOR_CLASSES = {
	["func_door"] = true,
	["func_door_rotating"] = true,
	["prop_door_rotating"] = true,
}

local WINDOW_CLASSES = {
	["func_breakable"] = true,
	["func_breakable_surf"] = true,
}

-- Helper: have a Prepper barricade an unbarricaded door, window, or Outpost 31 vent near a position
function THE_THING.NPCBuildBarricadeNear(npc, centerPos, radius)
	if not SERVER or not IsValid(npc) then return nil end
	radius = radius or 380
	for _, ent in ipairs(ents.FindInSphere(centerPos, radius)) do
		if IsValid(ent) and not IsValid(ent.ThingBarricade) then
			local cls = ent:GetClass()
			local isVentGrate = WINDOW_CLASSES[cls] and string.StartWith(string.lower(ent:GetName() or ""), "outpost_vent_grate_")
			local isNonPassage = THE_THING.IsNonPassageDoor and THE_THING.IsNonPassageDoor(ent)
			local kind = (DOOR_CLASSES[cls] and not isNonPassage) and "door" or (isVentGrate and "vent" or (WINDOW_CLASSES[cls] and "window" or nil))
			if kind then
				local bar = ents.Create("ent_thing_barricade")
				if IsValid(bar) then
					local pos = ent:WorldSpaceCenter()
					local ang = ent:GetAngles()
					ang:RotateAroundAxis(ang:Forward(), 90)
					bar:SetPos(pos + ent:GetForward() * 4)
					bar:SetAngles(ang)
					bar:Spawn()
					bar:Activate()
					local ventKey = (kind == "vent" and THE_THING.FindVentPortalKeyByPos) and THE_THING.FindVentPortalKeyByPos(pos, 72) or nil
					bar:AttachToPortal(ent, kind, ventKey)
					npc:EmitSound("physics/wood/wood_crate_impact_hard2.wav", 82, 100, 0.9)
					return bar
				end
			end
		end
	end
	return nil
end

-- Helper: have a Trapper deploy a Laser Landmine or Tripwire Flamethrower Trap near a doorway/exit!
function THE_THING.NPCPlaceTrap(npc, preferExit)
	if not SERVER or not IsValid(npc) then return nil end
	npc.DeployedTraps = npc.DeployedTraps or {}
	-- Prune expired/detonated traps
	for i = #npc.DeployedTraps, 1, -1 do
		if not IsValid(npc.DeployedTraps[i]) then
			table.remove(npc.DeployedTraps, i)
		end
	end
	if #npc.DeployedTraps >= 4 then return nil end

	-- Look for a wall or doorframe surface to mount the trap
	local origin = npc:EyePos() - Vector(0, 0, 14)
	local searchDirs = {
		npc:GetRight(),
		-npc:GetRight(),
		npc:GetForward(),
		-npc:GetForward(),
	}
	local bestTr = nil
	for _, dir in ipairs(searchDirs) do
		local tr = util.TraceLine({
			start = origin,
			endpos = origin + dir * 115,
			filter = npc,
			mask = MASK_SOLID_BRUSHONLY,
		})
		if tr.Hit and not tr.HitSky and math.abs(tr.HitNormal.z) < 0.35 then
			bestTr = tr
			break
		end
	end
	if not bestTr then return nil end

	local trapCls = (math.random(1, 2) == 1) and "ent_thing_lasermine" or "ent_thing_flametrap"
	local trap = ents.Create(trapCls)
	if not IsValid(trap) then return nil end

	local ang = bestTr.HitNormal:Angle()
	ang:RotateAroundAxis(ang:Right(), -90)
	trap:SetPos(bestTr.HitPos + bestTr.HitNormal * (trapCls == "ent_thing_flametrap" and 8 or 2.5))
	trap:SetAngles(ang)
	trap.TrapOwner = npc
	trap:Spawn()
	trap:Activate()
	table.insert(npc.DeployedTraps, trap)
	return trap
end

function THE_THING.IsSecurityRole(role)
	return role == "security" or role == "combine_security"
end

-- Spawn any of the 8 specialist NPC archetypes on a native HL2 npc_citizen / npc_combine_s rig!
function THE_THING.SpawnSpecialistNPC(role, pos, ang)
	if not SERVER then return nil end
	local isCombine = (role == "combine_scientist" or role == "combine_prepper" or role == "combine_flameteam" or role == "combine_trapper" or role == "combine_security" or role == "combine_doctor")
	local baseClass = isCombine and "npc_combine_s" or "npc_citizen"

	local npc = ents.Create(baseClass)
	if not IsValid(npc) then return nil end

	npc:SetPos(pos + Vector(0, 0, 6))
	npc:SetAngles(Angle(0, (ang and ang.y or 0), 0))

	if role == "scientist" then
		npc:SetKeyValue("citizentype", "4")
		npc:SetModel("models/Kleiner.mdl")
		THE_THING.SubjectNames[npc] = string.format("Scientist #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	elseif role == "combine_scientist" then
		npc:SetKeyValue("additionalequipment", "weapon_smg1")
		npc:SetModel("models/Combine_Soldier.mdl")
		THE_THING.SubjectNames[npc] = string.format("Combine Scientist #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	elseif role == "prepper" then
		npc:SetKeyValue("citizentype", "3")
		npc:SetKeyValue("additionalequipment", "weapon_thing_flamethrower")
		THE_THING.SubjectNames[npc] = string.format("Doomsday Prepper #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	elseif role == "combine_prepper" then
		npc:SetKeyValue("additionalequipment", "weapon_thing_flamethrower")
		npc:SetModel("models/Combine_Soldier.mdl")
		THE_THING.SubjectNames[npc] = string.format("Combine Prepper #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	elseif role == "trapper" then
		npc:SetKeyValue("citizentype", "3")
		npc:SetKeyValue("additionalequipment", "weapon_thing_revolver")
		THE_THING.SubjectNames[npc] = string.format("Trapper #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	elseif role == "combine_trapper" then
		npc:SetKeyValue("additionalequipment", "weapon_smg1")
		npc:SetModel("models/Combine_Soldier.mdl")
		THE_THING.SubjectNames[npc] = string.format("Combine Trapper #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	elseif role == "combine_flameteam" then
		npc:SetKeyValue("additionalequipment", "weapon_thing_combine_flamer")
		npc:SetModel("models/Combine_Soldier.mdl")
		THE_THING.SubjectNames[npc] = string.format("Combine Flameteam #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	elseif role == "security" then
		npc:SetKeyValue("citizentype", "4")
		npc:SetKeyValue("additionalequipment", "weapon_thing_revolver")
		npc:SetModel("models/Barney.mdl")
		THE_THING.SubjectNames[npc] = string.format("Security Officer #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	elseif role == "combine_security" then
		local secMdl = util.IsValidModel("models/Combine_Soldier_PrisonGuard.mdl") and "models/Combine_Soldier_PrisonGuard.mdl" or "models/Combine_Soldier.mdl"
		npc:SetKeyValue("additionalequipment", "weapon_ar2")
		npc:SetModel(secMdl)
		THE_THING.SubjectNames[npc] = string.format("Combine Security #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	elseif role == "doctor" then
		npc:SetKeyValue("citizentype", "3")
		npc:SetKeyValue("additionalequipment", "weapon_thing_pistol")
		npc:SetModel("models/Humans/Group03m/male_07.mdl")
		THE_THING.SubjectNames[npc] = string.format("Doctor #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	elseif role == "combine_doctor" then
		npc:SetKeyValue("additionalequipment", "weapon_smg1")
		npc:SetModel("models/Combine_Soldier.mdl")
		THE_THING.SubjectNames[npc] = string.format("Combine Medic #%02d", THE_THING.NextSubjectNum)
		THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	end

	npc:Spawn()
	npc:Activate()

	-- Apply role-specific visuals, Hazmat suits, health, flamethrower & fire resistance!
	npc.ThingSpecialistRole = role
	if role == "scientist" then
		npc:SetModel("models/Kleiner.mdl")
		npc:SetHealth(100)
		npc:SetMaxHealth(100)
		npc:SetColor(Color(245, 248, 255))
	elseif role == "combine_scientist" then
		npc:SetHealth(135)
		npc:SetMaxHealth(135)
		THE_THING.EquipHazmat(npc, true)
	elseif role == "prepper" then
		npc:SetHealth(160)
		npc:SetMaxHealth(160)
		npc.ThingHasFlamethrower = true
		npc.ThingHasMolotovs = true
		THE_THING.EquipHazmat(npc, false)
	elseif role == "combine_prepper" then
		npc:SetHealth(180)
		npc:SetMaxHealth(180)
		npc.ThingHasFlamethrower = true
		npc.ThingHasMolotovs = true
		THE_THING.EquipHazmat(npc, true)
	elseif role == "trapper" then
		npc:SetModel("models/Humans/Group03/male_07.mdl")
		npc:SetColor(Color(195, 205, 175))
		npc:SetHealth(135)
		npc:SetMaxHealth(135)
	elseif role == "combine_trapper" then
		npc:SetModel("models/Combine_Soldier.mdl")
		npc:SetColor(Color(150, 175, 145))
		npc:SetHealth(155)
		npc:SetMaxHealth(155)
	elseif role == "combine_flameteam" then
		npc:SetModel("models/Combine_Soldier.mdl")
		npc:SetSkin(1) -- Shotgunner/heavy tactical crimson-charcoal Overwatch pattern
		npc:SetColor(Color(115, 96, 90)) -- Soot-blackened heavy heat-shield armor (twin napalm tanks & amber thermal respirator rendered on client!)
		npc:SetHealth(185)
		npc:SetMaxHealth(185)
		npc.ThingHasFlamethrower = true
		npc.ThingHasMolotovs = true
		npc.ThingIncendiaryRounds = true
		npc.ThingFireResistance = 0.55 -- 55% fire/burn damage resistance!
		npc:SetNWBool("TheThing_CombineFlameteam", true)
	elseif role == "security" then
		npc:SetModel("models/Barney.mdl")
		npc:SetHealth(145)
		npc:SetMaxHealth(145)
		npc.ThingIncendiaryRounds = true
		npc.ThingHasMolotovs = true
		if npc.SetCurrentWeaponProficiency then
			npc:SetCurrentWeaponProficiency(WEAPON_PROFICIENCY_VERY_GOOD)
		end
		if npc.CapabilitiesAdd then
			npc:CapabilitiesAdd(bit.bor(CAP_OPEN_DOORS or 0, CAP_AUTO_DOORS or 0))
		end
	elseif role == "combine_security" then
		local secMdl = util.IsValidModel("models/Combine_Soldier_PrisonGuard.mdl") and "models/Combine_Soldier_PrisonGuard.mdl" or "models/Combine_Soldier.mdl"
		npc:SetModel(secMdl)
		npc:SetHealth(165)
		npc:SetMaxHealth(165)
		npc.ThingIncendiaryRounds = true
		npc.ThingHasMolotovs = true
		if npc.SetCurrentWeaponProficiency then
			npc:SetCurrentWeaponProficiency(WEAPON_PROFICIENCY_VERY_GOOD)
		end
		if npc.CapabilitiesAdd then
			npc:CapabilitiesAdd(bit.bor(CAP_OPEN_DOORS or 0, CAP_AUTO_DOORS or 0))
		end
	elseif role == "doctor" then
		npc:SetModel("models/Humans/Group03m/male_07.mdl")
		npc:SetHealth(120)
		npc:SetMaxHealth(120)
		if npc.CapabilitiesAdd then
			npc:CapabilitiesAdd(bit.bor(CAP_OPEN_DOORS or 0, CAP_AUTO_DOORS or 0))
		end
	elseif role == "combine_doctor" then
		npc:SetModel("models/Combine_Soldier.mdl")
		npc:SetColor(Color(235, 195, 195))
		npc:SetHealth(145)
		npc:SetMaxHealth(145)
		if npc.CapabilitiesAdd then
			npc:CapabilitiesAdd(bit.bor(CAP_OPEN_DOORS or 0, CAP_AUTO_DOORS or 0))
		end
	end

	THE_THING.Specialists[npc] = {
		role = role,
		isCombine = isCombine,
		state = "idle",
		nextAction = CurTime() + math.Rand(2.0, 4.5),
		sampleSubject = nil,
		sampleInfected = false,
		testSpot = nil,
		guardTarget = nil,
		escortGuards = {},
		guests = {},
		holdoutOrigin = nil,
		barricadesBuilt = 0,
	}

	return npc
end

local MONITOR_STAND_OFFSETS = {
	Vector(56, 0, 0),
	Vector(58, -32, 0),
	Vector(58, 32, 0),
	Vector(68, -36, 0),
	Vector(68, 36, 0),
	Vector(76, -24, 0),
	Vector(76, 24, 0),
}

local function FindNearestCameraMonitor(pos)
	local bestPowered, bestPoweredSq = nil, math.huge
	local bestAny, bestAnySq = nil, math.huge
	for _, mon in ipairs(ents.FindByClass("ent_thing_camera_monitor")) do
		if IsValid(mon) then
			local dSq = pos:DistToSqr(mon:GetPos())
			if dSq < bestAnySq then
				bestAnySq = dSq
				bestAny = mon
			end
			if mon:GetIsPowered() and dSq < bestPoweredSq then
				bestPoweredSq = dSq
				bestPowered = mon
			end
		end
	end
	return bestPowered or bestAny
end

local function FindMonitorStandPos(mon, npc)
	local mins, maxs = Vector(-15, -15, 0), Vector(15, 15, 72)
	for _, off in ipairs(MONITOR_STAND_OFFSETS) do
		local cand = mon:LocalToWorld(off)
		local tr = util.TraceHull({
			start = cand + Vector(0, 0, 10),
			endpos = cand + Vector(0, 0, 10),
			mins = mins,
			maxs = maxs,
			filter = { mon, npc },
		})
		if not tr.Hit then
			return cand
		end
	end
	return mon:LocalToWorld(Vector(58, -32, 0))
end

-- Fast bounded A* over Source CNavAreas so Security Officers can sprint cleanly across multiple rooms & doorways
function THE_THING.ComputeNavWaypoints(startPos, goalPos)
	if not navmesh or not navmesh.IsLoaded or not navmesh.IsLoaded() then
		return { goalPos }
	end
	local startA = navmesh.GetNearestNavArea(startPos)
	local goalA = navmesh.GetNearestNavArea(goalPos)
	if not IsValid(startA) or not IsValid(goalA) then
		return { goalPos }
	end
	if startA:GetID() == goalA:GetID() then
		return { goalPos }
	end

	local startID, goalID = startA:GetID(), goalA:GetID()
	local openSet = { { area = startA, id = startID, f = startA:GetCenter():Distance(goalPos) } }
	local inOpen = { [startID] = true }
	local closed = {}
	local gScore = { [startID] = 0 }
	local cameFrom = {}
	local expansions = 0

	while #openSet > 0 and expansions < 450 do
		expansions = expansions + 1
		local bestIdx = 1
		local bestF = openSet[1].f
		for i = 2, #openSet do
			if openSet[i].f < bestF then
				bestF = openSet[i].f
				bestIdx = i
			end
		end
		local cur = table.remove(openSet, bestIdx)
		local cid = cur.id
		inOpen[cid] = nil
		if cid == goalID then
			local areas = {}
			local walk = cur.area
			while IsValid(walk) do
				table.insert(areas, 1, walk)
				walk = cameFrom[walk:GetID()]
			end

			local chain = {}
			local function pushPt(pt)
				if not pt then return end
				if #chain > 0 and chain[#chain]:DistToSqr(pt) < (28 * 28) then return end
				table.insert(chain, pt)
			end

			for i = 1, #areas - 1 do
				local a = areas[i]
				local nxt = areas[i + 1]
				local aMin = math.min(a:GetSizeX(), a:GetSizeY())
				local nMin = math.min(nxt:GetSizeX(), nxt:GetSizeY())
				local aCenter = a:GetCenter()
				local nCenter = nxt:GetCenter()

				-- Entering a narrower area / doorway: align dead-center in front of the doorway first
				if nMin < aMin then
					pushPt(a:GetClosestPointOnArea(nCenter))
				end
				-- Exiting a narrower area / doorway: push 32u straight out into the room before turning
				if aMin <= 80 and nMin > aMin then
					local exitPt = nxt:GetClosestPointOnArea(aCenter)
					local outDir = exitPt - aCenter
					outDir.z = 0
					if outDir:LengthSqr() > 1 then
						outDir:Normalize()
						pushPt(nxt:GetClosestPointOnArea(exitPt + outDir * 32))
					else
						pushPt(exitPt)
					end
				end
				if i + 1 < #areas then
					pushPt(nCenter)
				end
			end
			pushPt(goalPos)
			return (#chain > 0) and chain or { goalPos }
		end
		closed[cid] = true
		local cCenter = cur.area:GetCenter()
		local cG = gScore[cid] or math.huge
		for _, adj in ipairs(cur.area:GetAdjacentAreas() or {}) do
			if IsValid(adj) then
				local aid = adj:GetID()
				if not closed[aid] then
					local aCenter = adj:GetCenter()
					local step = cCenter:Distance(aCenter)
					if math.abs(aCenter.z - cCenter.z) < 120 then
						local tentG = cG + step
						if tentG < (gScore[aid] or math.huge) then
							cameFrom[aid] = cur.area
							gScore[aid] = tentG
							local f = tentG + aCenter:Distance(goalPos)
							if not inOpen[aid] then
								inOpen[aid] = true
								table.insert(openSet, { area = adj, id = aid, f = f })
							else
								for _, node in ipairs(openSet) do
									if node.id == aid then node.f = f break end
								end
							end
						end
					end
				end
			end
		end
	end
	return { goalPos }
end

local function OpenWalkableDoorsNearSecurity(npc, nPos, targetDir, now)
	local opened = false
	for _, probe in ipairs({ nPos, nPos + targetDir * 65 }) do
		local radius = (probe == nPos) and 115 or 95
		for _, door in ipairs(ents.FindInSphere(probe, radius)) do
			if THE_THING.IsNPCWalkableDoor and THE_THING.IsNPCWalkableDoor(door, false, nPos) and now >= (door.NextSecDoorOpen or 0) then
				door.NextSecDoorOpen = now + 2.2
				if door:GetClass() == "prop_door_rotating" then
					door:SetCollisionGroup(COLLISION_GROUP_PASSABLE_DOOR)
				end
				door:Fire("Open", "", 0)
				opened = true
				break
			end
		end
		if opened then break end
	end
end

local function AdvanceSecurityAlongPath(npc, rec, goalPos, shouldRun, now)
	if not IsValid(npc) or not goalPos or not npc.SetLastPosition or not npc.SetSchedule then return end
	local nPos = npc:GetPos()

	-- Recompute path if missing or goal shifted significantly
	if not rec.navPath or #rec.navPath == 0 or not rec.navPathGoal or rec.navPathGoal:DistToSqr(goalPos) > (120 * 120) then
		rec.navPath = THE_THING.ComputeNavWaypoints(nPos, goalPos)
		rec.navPathGoal = goalPos
		rec.navWpIdx = 1
		rec._activeMoveTarget = nil
		rec._reissueAt = 0
	end

	-- Advance waypoint ONLY when actually reached (<= 38u) OR when the next waypoint is directly hull-clear
	-- so doorway waypoints are never skipped early into a doorframe/wall!
	rec.navWpIdx = rec.navWpIdx or 1
	local hMins, hMaxs = Vector(-16, -16, 0), Vector(16, 16, 72)
	while rec.navWpIdx < #rec.navPath do
		local wp = rec.navPath[rec.navWpIdx]
		local dx, dy = nPos.x - wp.x, nPos.y - wp.y
		local reached = math.abs(nPos.z - wp.z) < 48 and (dx * dx + dy * dy) <= (38 * 38)
		if reached then
			rec.navWpIdx = rec.navWpIdx + 1
		else
			local nextWp = rec.navPath[rec.navWpIdx + 1]
			if nextWp and nPos:DistToSqr(nextWp) <= (340 * 340) and math.abs(nextWp.z - nPos.z) < 42 then
				local trLook = util.TraceHull({
					start = nPos + Vector(0, 0, 12),
					endpos = nextWp + Vector(0, 0, 12),
					mins = hMins,
					maxs = hMaxs,
					mask = MASK_NPCSOLID,
					filter = npc,
				})
				if not trLook.Hit then
					rec.navWpIdx = rec.navWpIdx + 1
				else
					break
				end
			else
				break
			end
		end
	end

	local wp = rec.navPath[rec.navWpIdx] or goalPos
	local toWp = wp - nPos
	local wpDist = toWp:Length()
	local dirToWp = (wpDist > 1) and (toWp / wpDist) or npc:GetForward()

	-- Proactively open closed doors BEFORE Barney arrives at the frame
	OpenWalkableDoorsNearSecurity(npc, nPos, dirToWp, now)

	-- Keep immediate segment short (<= 300u) so Valve C++ BuildRoute() always succeeds cleanly
	local moveTarget = wp
	if wpDist > 340 then
		moveTarget = nPos + dirToWp * 300
	end

	-- Progress / stall tracker
	if not rec._lastMovePos or nPos:DistToSqr(rec._lastMovePos) > (20 * 20) then
		rec._lastMovePos = nPos
		rec._lastMoveTime = now
	elseif (now - (rec._lastMoveTime or now)) > 2.5 then
		rec._lastMoveTime = now
		rec.navPath = THE_THING.ComputeNavWaypoints(nPos, goalPos)
		rec.navPathGoal = goalPos
		rec.navWpIdx = 1
		wp = rec.navPath[1] or goalPos
		toWp = wp - nPos
		wpDist = toWp:Length()
		dirToWp = (wpDist > 1) and (toWp / wpDist) or npc:GetForward()
		moveTarget = (wpDist > 340) and (nPos + dirToWp * 300) or wp
		rec._activeMoveTarget = nil
		rec._reissueAt = 0
	end

	-- Clear occluded distant m_hEnemy so C++ combat AI cannot hijack our sprint into SCHED_ALERT_STAND
	if npc.GetEnemy and npc.SetEnemy then
		local curE = npc:GetEnemy()
		if IsValid(curE) then
			local clearE = THE_THING.HasClearSight and THE_THING.HasClearSight(npc:EyePos(), curE:WorldSpaceCenter(), { npc, curE }) or false
			if not clearE or nPos:DistToSqr(curE:GetPos()) > (1450 * 1450) then
				npc:SetEnemy(NULL)
			end
		end
	end

	local wantSched = shouldRun and SCHED_FORCED_GO_RUN or SCHED_FORCED_GO
	local curSched = npc.GetCurrentSchedule and npc:GetCurrentSchedule() or -1
	local needIssue = (not rec._activeMoveTarget)
		or (rec._activeMoveTarget:DistToSqr(moveTarget) > (28 * 28))
		or (curSched ~= wantSched)
		or (now >= (rec._reissueAt or 0))

	if needIssue then
		rec._activeMoveTarget = moveTarget
		rec._reissueAt = now + 2.2
		npc:SetLastPosition(moveTarget)
		npc:SetSchedule(wantSched)
	end
end

-- Long-range assisted Security .357 incendiary fire & Molotov throws (overcomes Valve C++ pistol m_flDistTooFar!)
local function SecurityLongRangeEngage(npc, rec, tgt, dist, now)
	if not IsValid(npc) or not IsValid(tgt) then return end
	if THE_THING.IsThingMonster and THE_THING.IsThingMonster(tgt) then
		if dist >= 290 and dist <= 900 and now >= (rec.nextMolotov or 0) and THE_THING.NPCThrowMolotov then
			if THE_THING.NPCThrowMolotov(npc, tgt:GetPos()) then
				rec.nextMolotov = now + 7.5
			end
		end
	end
	if dist > 420 and dist <= 1450 then
		local dir = tgt:GetPos() - npc:GetPos()
		dir.z = 0
		if dir:LengthSqr() > 1 and npc.SetIdealYawAndUpdate then
			npc:SetIdealYawAndUpdate(dir:Angle().y)
		end
		local wep = npc.GetActiveWeapon and npc:GetActiveWeapon()
		if IsValid(wep) and wep:GetClass() == "weapon_thing_revolver" and wep.NPCShoot_Primary and now >= (wep.NextNPCShot or 0) then
			local shootPos = npc.GetShootPos and npc:GetShootPos() or npc:EyePos()
			local aimPos = tgt:WorldSpaceCenter()
			local aimDir = (aimPos - shootPos):GetNormalized()
			wep:NPCShoot_Primary(shootPos, aimDir)
			if npc.RestartGesture and ACT_GESTURE_RANGE_ATTACK_PISTOL then
				npc:RestartGesture(ACT_GESTURE_RANGE_ATTACK_PISTOL)
			end
		end
	end
end

local function FindVisibleThingForSecurity(npc, maxDist)
	local nPos = npc:GetPos()
	local maxSq = maxDist * maxDist
	local best, bestSq = nil, maxSq
	for cls, _ in pairs(THE_THING.Config.ThingClasses or {}) do
		for _, t in ipairs(ents.FindByClass(cls)) do
			if IsValid(t) and t:Health() > 0 and (not t.GetIsTransformed or t:GetIsTransformed()) and (not t.GetIsFrozen or not t:GetIsFrozen()) then
				local dSq = nPos:DistToSqr(t:GetPos())
				if dSq < bestSq and (THE_THING.HasClearSight and THE_THING.HasClearSight(npc:EyePos(), t:WorldSpaceCenter(), { npc, t })) then
					bestSq = dSq
					best = t
				end
			end
		end
	end
	return best
end

-- Dedicated fast 0.35s movement & door-opening loop for Security Officers rushing or returning to the console
timer.Create("TheThing_SecurityMovementLoop", 0.35, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local now = CurTime()
	for npc, rec in pairs(THE_THING.Specialists or {}) do
		if IsValid(npc) and npc:Health() > 0 and THE_THING.IsSecurityRole(rec.role) and not (THE_THING.IsInfected and THE_THING.IsInfected(npc)) then
			local nPos = npc:GetPos()
			if rec.state == "intercepting" then
				npc.ThingSpecialistBusy = true
				local tgt = rec.interceptTarget
				local hasSight = IsValid(tgt) and nPos:DistToSqr(tgt:GetPos()) <= (1450 * 1450)
					and (THE_THING.HasClearSight and THE_THING.HasClearSight(npc:EyePos(), tgt:WorldSpaceCenter(), { npc, tgt }))
				if hasSight then
					rec.interceptPos = tgt:GetPos()
				end
				local goal = rec.interceptPos
				local dist = goal and nPos:Distance(goal) or 9999

				if hasSight then
					if THE_THING.IsThingMonster and THE_THING.IsThingMonster(tgt) then
						if npc.AddEntityRelationship then npc:AddEntityRelationship(tgt, D_NU, 99) end
						local bullseye = tgt.NPCTargetBullseye
						if IsValid(bullseye) then
							if npc.AddEntityRelationship then npc:AddEntityRelationship(bullseye, D_HT, 99) end
							if npc.SetNPCState then npc:SetNPCState(NPC_STATE_COMBAT) end
							if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(bullseye, bullseye:GetPos()) end
							if npc.SetEnemy then npc:SetEnemy(bullseye) end
						end
						SecurityLongRangeEngage(npc, rec, tgt, dist, now)
						if dist > 720 then
							AdvanceSecurityAlongPath(npc, rec, tgt:GetPos(), true, now)
						end
					elseif tgt:IsPlayer() then
						if npc.AddEntityRelationship then npc:AddEntityRelationship(tgt, D_HT, 99) end
						if npc.SetNPCState then npc:SetNPCState(NPC_STATE_COMBAT) end
						if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(tgt, tgt:GetPos()) end
						if npc.SetEnemy then npc:SetEnemy(tgt) end
						SecurityLongRangeEngage(npc, rec, tgt, dist, now)
						if dist > 720 then
							AdvanceSecurityAlongPath(npc, rec, tgt:GetPos(), true, now)
						end
					else
						SecurityLongRangeEngage(npc, rec, tgt, dist, now)
						if dist > 720 then
							AdvanceSecurityAlongPath(npc, rec, tgt:GetPos(), true, now)
						end
					end
				elseif goal and dist > 95 then
					AdvanceSecurityAlongPath(npc, rec, goal, true, now)
				end
			else
				-- Direct self-defense sight check: engage any visible Thing within 1450u at long range!
				local visThing = FindVisibleThingForSecurity(npc, 1450)
				if IsValid(visThing) then
					npc.ThingSpecialistBusy = true
					if npc.AddEntityRelationship then npc:AddEntityRelationship(visThing, D_NU, 99) end
					local bullseye = visThing.NPCTargetBullseye
					if IsValid(bullseye) then
						if npc.AddEntityRelationship then npc:AddEntityRelationship(bullseye, D_HT, 99) end
						if npc.SetNPCState then npc:SetNPCState(NPC_STATE_COMBAT) end
						if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(bullseye, bullseye:GetPos()) end
						if npc.SetEnemy then npc:SetEnemy(bullseye) end
					end
					SecurityLongRangeEngage(npc, rec, visThing, nPos:Distance(visThing:GetPos()), now)
				elseif rec.state == "returning" then
					local curEnemy = npc.GetEnemy and npc:GetEnemy()
					local fightingNear = IsValid(curEnemy) and nPos:DistToSqr(curEnemy:GetPos()) < (1450 * 1450)
						and (THE_THING.HasClearSight and THE_THING.HasClearSight(npc:EyePos(), curEnemy:WorldSpaceCenter(), { npc, curEnemy }))
					if not fightingNear then
						npc.ThingSpecialistBusy = true
						local mon = FindNearestCameraMonitor(nPos)
						if IsValid(mon) then
							local standPos = FindMonitorStandPos(mon, npc)
							local dMon = nPos:Distance(standPos)
							if dMon > 76 then
								AdvanceSecurityAlongPath(npc, rec, standPos, dMon > 220, now)
							else
								rec.state = "monitoring"
								rec.navPath = nil
								rec.navPathGoal = nil
								rec.navWpIdx = 1
								rec._activeMoveTarget = nil
							end
						elseif rec.holdoutOrigin and nPos:Distance(rec.holdoutOrigin) > 140 then
							AdvanceSecurityAlongPath(npc, rec, rec.holdoutOrigin, false, now)
						end
					end
				end
			end
		end
	end
end)

-- Specialist AI Master Loop (runs every 1.2s for all spawned Scientists, Preppers, Trappers & Flameteams!)
timer.Create("TheThing_SpecialistAILoop", 1.2, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local now = CurTime()

	-- Find active Things once
	local activeThings = {}
	for cls, _ in pairs(THE_THING.Config.ThingClasses) do
		for _, t in ipairs(ents.FindByClass(cls)) do
			if IsValid(t) and t:Health() > 0 and (not t.GetIsTransformed or t:GetIsTransformed()) then
				table.insert(activeThings, t)
			end
		end
	end

	-- Collect live Scientists so Doomsday Preppers can team up with them!
	local liveScientists = {}
	for npc, rec in pairs(THE_THING.Specialists) do
		if IsValid(npc) and npc:Health() > 0 and (rec.role == "scientist" or rec.role == "combine_scientist") then
			table.insert(liveScientists, npc)
		end
	end

	for npc, rec in pairs(THE_THING.Specialists) do
		if not IsValid(npc) or npc:Health() <= 0 then
			THE_THING.Specialists[npc] = nil
		else
			local isInfected = THE_THING.IsInfected(npc)
			local nPos = npc:GetPos()
			local role = rec.role

			-- ================================================================
			-- 1. SCIENTIST & COMBINE HAZMAT SCIENTIST AI
			-- ================================================================
			if role == "scientist" or role == "combine_scientist" then
				-- Maintain configured number of nearby armed guards actively escorting & protecting this Scientist!
				local maxGuards = THE_THING.CVars.ScientistGuards and THE_THING.CVars.ScientistGuards:GetInt() or 2
				rec.escortGuards = rec.escortGuards or {}
				for i = #rec.escortGuards, 1, -1 do
					local g = rec.escortGuards[i]
					if i > maxGuards or not IsValid(g) or g:Health() <= 0 or THE_THING.IsInfected(g) or not THE_THING.IsEntityArmed(g) then
						if IsValid(g) and g.ThingEscortingScientist == npc then
							g.ThingEscortingScientist = nil
						end
						table.remove(rec.escortGuards, i)
					end
				end

				-- Recruit up to maxGuards closest nearby armed guards (preferring cleared guards, then any compatible armed NPC!)
				if #rec.escortGuards < maxGuards then
					local candidates = {}
					for _, other in ipairs(ents.FindInSphere(nPos, 1150)) do
						if IsValid(other) and other ~= npc and other:IsNPC() and other:Health() > 0
							and other:GetClass() ~= "npc_bullseye"
							and not THE_THING.IsInfected(other)
							and not THE_THING.IsThingMonster(other)
							and not (THE_THING.PanickedNPCs and THE_THING.PanickedNPCs[other])
							and THE_THING.IsEntityArmed(other)
							and other.ThingSpecialistRole ~= "scientist"
							and other.ThingSpecialistRole ~= "combine_scientist"
							and (not IsValid(other.ThingEscortingScientist) or other.ThingEscortingScientist == npc) then
							local otherIsCombine = (other:GetClass() == "npc_combine_s" or other:GetClass() == "npc_metropolice")
							local compatible = (otherIsCombine == rec.isCombine) or THE_THING.TruceActive
							if compatible and not table.HasValue(rec.escortGuards, other) then
								local d = nPos:Distance(other:GetPos())
								local priority = (THE_THING.ClearedSubjects[other] and -400 or 0) + d
								table.insert(candidates, { ent = other, score = priority })
							end
						end
					end
					table.sort(candidates, function(a, b) return a.score < b.score end)
					for _, c in ipairs(candidates) do
						if #rec.escortGuards >= maxGuards then break end
						c.ent.ThingEscortingScientist = npc
						table.insert(rec.escortGuards, c.ent)
					end
				end

				-- Keep all assigned escort guards (+ any additional cleared guards) moving in tight formation with the Scientist!
				local escortPool = {}
				for idx, g in ipairs(rec.escortGuards) do
					escortPool[g] = idx
				end
				for guard, cleared in pairs(THE_THING.ClearedSubjects) do
					if cleared and IsValid(guard) and guard:Health() > 0 and guard ~= npc and not THE_THING.IsInfected(guard) and THE_THING.IsEntityArmed(guard) and not escortPool[guard] then
						escortPool[guard] = 3
					end
				end

				local fwd = npc:GetForward()
				local right = npc:GetRight()
				for guard, slot in pairs(escortPool) do
					if IsValid(guard) and guard:Health() > 0 and not (THE_THING.PanickedNPCs and THE_THING.PanickedNPCs[guard]) then
						local d = guard:GetPos():Distance(nPos)
						local inActiveFight = IsValid(guard.GetEnemy and guard:GetEnemy()) and guard:GetPos():DistToSqr(guard:GetEnemy():GetPos()) < (520 * 520)
						if not inActiveFight and d > 130 and d < 1600 and now >= (guard.NextEscortStep or 0) then
							guard.NextEscortStep = now + 1.4
							local sideOff = (slot == 1) and (right * 68 - fwd * 45) or ((slot == 2) and (-right * 68 - fwd * 45) or Vector(math.Rand(-80, 80), math.Rand(-80, 80), 0))
							local goal = nPos + sideOff
							if guard.SetLastPosition and guard.SetSchedule then
								guard:SetLastPosition(goal)
								guard:SetSchedule(d > 260 and SCHED_FORCED_GO_RUN or SCHED_FORCED_GO)
							end
						end
					end
				end

				-- 1A. SCIENTIST EMERGENCY RESPONSE: scavenge ground revolver/flamethrower OR flee active Things!
				local nearThreat, bestTD = nil, 580
				for _, t in ipairs(activeThings) do
					local d = nPos:Distance(t:GetPos())
					if d < bestTD and THE_THING.HasClearSight(npc:EyePos(), t:WorldSpaceCenter(), { npc, t }) then
						bestTD = d
						nearThreat = t
					end
				end

				local sciArmed = THE_THING.IsEntityArmed(npc) or THE_THING.NPCHasFlamethrower(npc)
				if not isInfected and (IsValid(nearThreat) or #rec.escortGuards == 0) and not sciArmed then
					-- Check for ground revolvers or flamethrowers within 520u!
					local scavWep, bestWD = nil, 520
					local scavList = { "weapon_thing_flamethrower", "weapon_thing_combine_flamer", "weapon_thing_heavy_shotgun", "weapon_thing_shotgun", "weapon_thing_revolver", "weapon_357" }
					for _, wCls in ipairs(scavList) do
						for _, w in ipairs(ents.FindByClass(wCls)) do
							if IsValid(w) and not IsValid(w:GetOwner()) then
								local wd = nPos:Distance(w:GetPos())
								if wd < bestWD then
									bestWD = wd
									scavWep = w
								end
							end
						end
					end

					if IsValid(scavWep) then
						if bestWD <= 78 then
							-- Play ground pickup animation & equip scavenged weapon!
							if npc.SelectWeightedSequence and npc:SelectWeightedSequence(ACT_PICKUP_GROUND) >= 0 then
								npc:SetActivity(ACT_PICKUP_GROUND)
							elseif npc.RestartGesture then
								npc:RestartGesture(ACT_GMOD_GESTURE_ITEM_DROP)
							end
							local wCls = scavWep:GetClass()
							npc:EmitSound("items/ammo_pickup.wav", 78, 105, 0.9)
							if wCls == "weapon_thing_flamethrower" or wCls == "weapon_thing_combine_flamer" then
								npc:Give(wCls)
								npc.ThingHasFlamethrower = true
							elseif wCls == "weapon_thing_shotgun" or wCls == "weapon_thing_heavy_shotgun" then
								npc:Give(wCls)
							else
								npc:Give("weapon_thing_revolver")
							end
							scavWep:Remove()
							THE_THING.BroadcastRadio(string.format("[%s] Armed themselves with an emergency %s!", string.upper(THE_THING.GetSubjectName(npc)), string.gsub(wCls, "weapon_thing_", "")), Color(245, 205, 95))
						elseif npc.SetLastPosition and npc.SetSchedule then
							npc:SetLastPosition(scavWep:GetPos())
							npc:SetSchedule(SCHED_FORCED_GO_RUN)
							if npc.SetMovementActivity then npc:SetMovementActivity(ACT_RUN) end
						end
					elseif IsValid(nearThreat) then
						-- Unarmed Scientist flees from active Thing and opens unlocked doors!
						if npc.SetActivity and npc.SelectWeightedSequence and npc:SelectWeightedSequence(ACT_SIGNAL_HALT) >= 0 and now >= (rec.nextAlertAnim or 0) then
							rec.nextAlertAnim = now + 5.0
							npc:RestartGesture(ACT_SIGNAL_HALT)
							npc:EmitSound("vo/npc/male01/help01.wav", 86, math.random(96, 110), 0.95)
						end
						local away = (nPos - nearThreat:GetPos()); away.z = 0
						if away:LengthSqr() < 1 then away = Vector(1, 0, 0) else away:Normalize() end
						for _, d in ipairs(ents.FindInSphere(nPos + npc:GetForward() * 44, 84)) do
							if THE_THING.IsNPCWalkableDoor and THE_THING.IsNPCWalkableDoor(d, false, nPos) then
								d:Fire("Open", "", 0)
							end
						end
						if npc.SetLastPosition and npc.SetSchedule then
							npc:SetLastPosition(nPos + away * 440)
							npc:SetSchedule(SCHED_FORCED_GO_RUN)
						end
					end
				end

				if rec.state == "idle" and now >= rec.nextAction and not IsValid(nearThreat) then
					-- Prioritize drawing blood from the MOST DISTRUSTED untested NPC (or Player when player infection is on) within 560u!
					local cand, bestScore = nil, 999
					for _, other in ipairs(ents.FindInSphere(nPos, 560)) do
						if IsValid(other) and other ~= npc and other:IsNPC() and other:Health() > 0 and THE_THING.CanInfectNPC(other) and not THE_THING.ClearedSubjects[other] then
							local trust = THE_THING.GetTrust and THE_THING.GetTrust(npc, other) or 55
							local score = trust + (nPos:Distance(other:GetPos()) * 0.08)
							if score < bestScore then
								bestScore = score
								cand = other
							end
						end
					end

					local playerInfOn = (not THE_THING.CVars or not THE_THING.CVars.PlayerInfection) or THE_THING.CVars.PlayerInfection:GetBool()
					local ignorePlayers = THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers() or false
					if playerInfOn and not ignorePlayers then
						for _, ply in ipairs(player.GetAll()) do
							if IsValid(ply) and ply:Alive() and not ply:IsFlagSet(FL_NOTARGET) and not THE_THING.ClearedSubjects[ply] then
								local d = nPos:Distance(ply:GetPos())
								if d <= 560 then
									local trust = THE_THING.GetTrust and THE_THING.GetTrust(npc, ply) or 55
									local score = trust + (d * 0.08)
									if score < bestScore then
										bestScore = score
										cand = ply
									end
								end
							end
						end
					end

					if IsValid(cand) then
						rec.sampleSubject = cand
						rec.state = "drawing"
						rec.nextAction = now + 11.0
						if npc.SetLastPosition and npc.SetSchedule then
							npc:SetLastPosition(cand:GetPos())
							npc:SetSchedule(SCHED_FORCED_GO)
						end
						if npc.SetMovementActivity then npc:SetMovementActivity(ACT_WALK) end
					elseif THE_THING.TruceActive and not THE_THING.ClearedSubjects[npc] then
						-- Solo Scientist self-test during truce so survivors can reach 100% clearance naturally!
						rec.sampleSubject = npc
						rec.sampleInfected = isInfected
						rec.sampleOriginPos = nPos
						rec.testSpot = nPos
						rec.state = "testing"
						rec.nextAction = now + 2.6
						if npc.SetSchedule then npc:SetSchedule(SCHED_IDLE_STAND) end
						npc:EmitSound(THE_THING.Config.Sounds.WireHeat, 74, 112, 0.85)
					else
						rec.nextAction = now + 4.5
					end

				elseif rec.state == "drawing" then
					local subj = rec.sampleSubject
					if not IsValid(subj) or subj:Health() <= 0 or now >= rec.nextAction then
						rec.state = "idle"
						rec.sampleSubject = nil
						rec.nextAction = now + 4.0
					elseif nPos:DistToSqr(subj:GetPos()) <= (110 * 110) then
						-- Draw blood sample with reach gesture + syringe sound!
						rec.sampleInfected = THE_THING.IsInfected(subj)
						rec.sampleOriginPos = subj:GetPos()
						if npc.RestartGesture and npc.SelectWeightedSequence then
							if npc:SelectWeightedSequence(ACT_GMOD_GESTURE_ITEM_GIVE) >= 0 then
								npc:RestartGesture(ACT_GMOD_GESTURE_ITEM_GIVE)
							elseif npc:SelectWeightedSequence(ACT_MELEE_ATTACK1) >= 0 then
								npc:RestartGesture(ACT_MELEE_ATTACK1)
							end
						end
						npc:EmitSound("physics/flesh/flesh_impact_bullet1.wav", 72, 118, 0.78)

						-- Pick a testSpot in a GENUINELY DIFFERENT ROOM (solid wall/doorway blocking sightline to subject, 260..760u away!)
						local chosenPos = nil
						if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
							local areas = navmesh.Find(nPos, 780, 96, 96)
							if areas and #areas > 0 then
								local bestDiffDist = 0
								for _, a in ipairs(areas) do
									if IsValid(a) then
										local pt = a:GetCenter()
										local d = pt:Distance(rec.sampleOriginPos)
										if d >= 260 and d <= 760 then
											local blocked = not THE_THING.HasClearSight(pt + Vector(0, 0, 48), rec.sampleOriginPos + Vector(0, 0, 48), { npc, subj })
											if blocked and d > bestDiffDist then
												bestDiffDist = d
												chosenPos = pt
											end
										end
									end
								end
							end
						end
						if not chosenPos then
							-- Fallback: pick behind the nearest unlocked doorway away from subject
							for _, d in ipairs(ents.FindInSphere(nPos, 640)) do
								if THE_THING.IsNPCWalkableDoor and THE_THING.IsNPCWalkableDoor(d, false, nPos) then
									local dir = (d:WorldSpaceCenter() - rec.sampleOriginPos); dir.z = 0
									if dir:LengthSqr() > 4 then
										chosenPos = d:WorldSpaceCenter() + dir:GetNormalized() * 140
										break
									end
								end
							end
						end
						if not chosenPos then
							local farDir = VectorRand(); farDir.z = 0; farDir:Normalize()
							chosenPos = nPos + farDir * 420
						end
						rec.testSpot = chosenPos
						rec.state = "moving_to_test"
						rec.nextAction = now + 18.0
						if npc.SetLastPosition and npc.SetSchedule then
							npc:SetLastPosition(chosenPos)
							npc:SetSchedule(SCHED_FORCED_GO)
						end
						if npc.SetMovementActivity then npc:SetMovementActivity(ACT_WALK) end
					else
						-- Open unlocked doors along the way to draw blood!
						for _, d in ipairs(ents.FindInSphere(nPos + npc:GetForward() * 44, 78)) do
							if THE_THING.IsNPCWalkableDoor and THE_THING.IsNPCWalkableDoor(d, false, nPos) then
								d:Fire("Open", "", 0)
							end
						end
						if npc.SetLastPosition and npc.SetSchedule then
							npc:SetLastPosition(subj:GetPos())
							npc:SetSchedule(SCHED_FORCED_GO)
						end
					end

				elseif rec.state == "moving_to_test" then
					-- Open unlocked doors along path to the separate testing room!
					for _, d in ipairs(ents.FindInSphere(nPos + npc:GetForward() * 44, 84)) do
						if THE_THING.IsNPCWalkableDoor and THE_THING.IsNPCWalkableDoor(d, false, nPos) then
							d:Fire("Open", "", 0)
						end
					end
					local distToSpot = rec.testSpot and nPos:Distance(rec.testSpot) or 0
					if distToSpot > 105 and now < rec.nextAction then
						if npc.SetLastPosition and npc.SetSchedule and now >= (rec.nextTestStep or 0) then
							rec.nextTestStep = now + 1.4
							npc:SetLastPosition(rec.testSpot)
							npc:SetSchedule(SCHED_FORCED_GO)
						end
					else
						-- Play crouch/inspect wire-heating blood test animation + spawn temp spark effect!
						rec.state = "testing"
						rec.nextAction = now + 2.6
						if npc.SetSchedule then
							npc:SetSchedule(SCHED_IDLE_STAND)
						end
						if npc.SelectWeightedSequence and npc:SelectWeightedSequence(ACT_CROUCHIDLE) >= 0 then
							npc:SetActivity(ACT_CROUCHIDLE)
						end
						npc:EmitSound(THE_THING.Config.Sounds.WireHeat, 74, 112, 0.85)
						local ed = EffectData()
						ed:SetOrigin(nPos + npc:GetForward() * 22 + Vector(0, 0, 26))
						ed:SetScale(0.6)
						util.Effect("Sparks", ed, true, true)
					end

				elseif rec.state == "testing" and now >= rec.nextAction then
					local subj = rec.sampleSubject
					rec.state = "idle"
					rec.sampleSubject = nil
					rec.testSpot = nil
					rec.nextAction = now + 9.0

					if IsValid(subj) and subj:Health() > 0 then
						-- INFECTED SCIENTIST SABOTAGE: false positive frame-up or cover for fellow Things!
						local reportInfected = rec.sampleInfected
						if isInfected then
							if not reportInfected and math.Rand(0, 1) < 0.38 then
								reportInfected = true
							elseif reportInfected then
								reportInfected = false
							end
						end

						npc:EmitSound(THE_THING.Config.Sounds.WireSizzle, 80, 115, 0.85)
						local subjName = THE_THING.GetSubjectName(subj)
						local sciName = THE_THING.GetSubjectName(npc)

						if reportInfected then
							if npc.RestartGesture and npc.SelectWeightedSequence and npc:SelectWeightedSequence(ACT_SIGNAL_FORWARD) >= 0 then
								npc:RestartGesture(ACT_SIGNAL_FORWARD)
							end
							THE_THING.BroadcastRadio(string.format("[%s] BLOOD TEST POSITIVE! %s IS INFECTED — TERMINATE THEM!", string.upper(sciName), string.upper(subjName)), Color(255, 85, 70))
							for _, guard in ipairs(ents.FindInSphere(nPos, 1100)) do
								if IsValid(guard) and guard ~= subj and guard:IsNPC() and guard:Health() > 0 and THE_THING.IsEntityArmed(guard) and not THE_THING.IsInfected(guard) then
									if THE_THING.ModifyTrust then THE_THING.ModifyTrust(guard, subj, -85, "Failed Scientist Blood Test!") end
									if guard.AddEntityRelationship then
										guard:AddEntityRelationship(subj, D_HT, 99)
										if guard.UpdateEnemyMemory then guard:UpdateEnemyMemory(subj, subj:GetPos()) end
										if guard.SetEnemy then guard:SetEnemy(subj) end
									end
								end
							end
							if THE_THING.InfectedNPCs[subj] then
								timer.Simple(0.5, function()
									if IsValid(subj) and THE_THING.InfectedNPCs[subj] then
										THE_THING.EruptEntity(subj, npc)
									end
								end)
							end
						else
							THE_THING.ClearedSubjects[subj] = true
							if THE_THING.BroadcastWitnessedTrust then
								THE_THING.BroadcastWitnessedTrust(subj, nPos, 950, 35, "Passed Scientist Blood Test", false)
							end
							THE_THING.BroadcastRadio(string.format("[%s] Blood test CLEAN for %s. Armed cleared guards will escort the lab.", sciName, subjName), Color(110, 235, 145))
						end
					end
				end

				-- INFECTED SCIENTIST LURE: if an isolated cleared guard or un-hazmatted player is nearby with 0 witnesses, silently assimilate them!
				if isInfected and now >= (rec.nextLure or 0) then
					local playerInfOn = THE_THING.CVars.PlayerInfection and THE_THING.CVars.PlayerInfection:GetBool()
					local ignorePlayers = THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers() or false
					for _, g in ipairs(ents.FindInSphere(nPos, 110)) do
						if IsValid(g) and g ~= npc and not THE_THING.IsInfected(g) and not (THE_THING.HasHazmat and THE_THING.HasHazmat(g)) then
							local isNPCVictim = g:IsNPC() and g:Health() > 0 and THE_THING.CanInfectNPC(g)
							local isPlyVictim = g:IsPlayer() and playerInfOn and not ignorePlayers and g:Alive() and not g:HasGodMode()
							if (isNPCVictim or isPlyVictim) and THE_THING.CountWitnesses(npc, g, 450) == 0 then
								rec.nextLure = now + 18.0
								THE_THING.PlaySilentAssimilateSequence(npc, g, function()
									if not IsValid(g) or (THE_THING.HasHazmat and THE_THING.HasHazmat(g)) then return end
									if g:IsPlayer() then
										if g:Alive() and not g:HasGodMode() and THE_THING.CVars.PlayerInfection:GetBool() then
											THE_THING.InfectPlayer(g, npc, false)
										end
									else
										THE_THING.InfectNPC(g, npc, false)
									end
								end)
								break
							end
						end
					end
				end

			-- ================================================================
			-- 2. DOOMSDAY PREPPER & COMBINE HAZMAT PREPPER AI
			-- ================================================================
			elseif role == "prepper" or role == "combine_prepper" then
				-- Throw Molotovs at Things at mid-range!
				if not isInfected and now >= (rec.nextMolotov or 0) then
					for _, t in ipairs(activeThings) do
						local d = nPos:Distance(t:GetPos())
						if d > 220 and d < 620 and THE_THING.HasClearSight(npc:EyePos(), t:WorldSpaceCenter(), { npc, t }) then
							rec.nextMolotov = now + 7.5
							THE_THING.NPCThrowMolotov(npc, t:GetPos())
							break
						end
					end
				end

				if isInfected then
					-- INFECTED PREPPER BETRAYAL: barricade nearby NPCs inside a building, then ERUPT and attack!
					local built = THE_THING.NPCBuildBarricadeNear(npc, nPos, 320)
					if built then rec.barricadesBuilt = (rec.barricadesBuilt or 0) + 1 end
					local trappedVictim = nil
					local ignorePlayers = THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers() or false
					for _, vic in ipairs(ents.FindInSphere(nPos, 340)) do
						if IsValid(vic) and vic ~= npc and (vic:IsNPC() or (vic:IsPlayer() and not ignorePlayers and not vic:IsFlagSet(FL_NOTARGET))) and not THE_THING.IsInfected(vic) then
							trappedVictim = vic
							break
						end
					end
					if IsValid(trappedVictim) and (rec.barricadesBuilt >= 1 or now >= rec.nextAction) then
						THE_THING.EruptEntity(npc, trappedVictim)
					end
				else
					-- Team up with a Scientist if one exists -> guard them & fortify their workspace with barricades!
					local mySci = nil
					for _, sci in ipairs(liveScientists) do
						if IsValid(sci) and sci:GetPos():DistToSqr(nPos) < (1600 * 1600) then
							mySci = sci
							break
						end
					end

					if IsValid(mySci) then
						local dSci = nPos:Distance(mySci:GetPos())
						if dSci > 175 and npc.SetLastPosition and npc.SetSchedule then
							npc:SetLastPosition(mySci:GetPos() + Vector(math.Rand(-65, 65), math.Rand(-65, 65), 0))
							npc:SetSchedule(SCHED_FORCED_GO)
						elseif now >= rec.nextAction and (rec.barricadesBuilt or 0) < 4 then
							rec.nextAction = now + 9.0
							if THE_THING.NPCBuildBarricadeNear(npc, mySci:GetPos(), 420) then
								rec.barricadesBuilt = (rec.barricadesBuilt or 0) + 1
							end
						end
					else
						-- SOLO HOLDOUT MODE: fortify own room, bring 1-2 nearby NPCs inside, and shoot uninvited outsiders!
						if not rec.holdoutOrigin then
							rec.holdoutOrigin = nPos
							for _, ally in ipairs(ents.FindInSphere(nPos, 320)) do
								if IsValid(ally) and ally ~= npc and ally:IsNPC() and ally:Health() > 0 and table.Count(rec.guests) < 2 then
									rec.guests[ally] = true
								end
							end
						end
						if now >= rec.nextAction and (rec.barricadesBuilt or 0) < 3 then
							rec.nextAction = now + 8.5
							if THE_THING.NPCBuildBarricadeNear(npc, rec.holdoutOrigin, 360) then
								rec.barricadesBuilt = (rec.barricadesBuilt or 0) + 1
							end
						end
						-- Guard holdout calmly: ONLY engage confirmed Things or actors whose Trust has actually dropped to HOSTILE (< 15)!
						-- (No longer flames random innocent NPCs!)
						for _, outsider in ipairs(ents.FindInSphere(rec.holdoutOrigin, 280)) do
							if IsValid(outsider) and outsider ~= npc and (outsider:IsNPC() or outsider:IsPlayer()) and outsider:Health() > 0 then
								local isConfirmedThing = THE_THING.IsThingMonster(outsider)
								local trustScore = (THE_THING.GetTrust and not isConfirmedThing) and THE_THING.GetTrust(npc, outsider) or 50
								if isConfirmedThing or trustScore < 15 then
									if npc.AddEntityRelationship then
										local tgt = (isConfirmedThing and IsValid(outsider.NPCTargetBullseye)) and outsider.NPCTargetBullseye or outsider
										npc:AddEntityRelationship(tgt, D_HT, 95)
										THE_THING.FireNPCFlamethrowerBurst(npc, outsider:WorldSpaceCenter())
									end
									break
								end
							end
						end
					end
				end

			-- ================================================================
			-- 3. SMART TRAPPER AI (Outpost & Combine Trappers: ONLY place traps when a Thing is known nearby OR highly distrusting someone!)
			-- ================================================================
			elseif role == "trapper" or role == "combine_trapper" then
				-- Track whether a Thing is currently known/detected nearby!
				for _, t in ipairs(activeThings) do
					if nPos:DistToSqr(t:GetPos()) < (1100 * 1100) then
						rec.lastKnownThingAt = now
						break
					end
				end
				local thingKnown = (rec.lastKnownThingAt and (now - rec.lastKnownThingAt) < 45.0) or false
				local distrustedEnt, lowestTrust = nil, 100
				if THE_THING.FindMostDistrustedNear then
					distrustedEnt, lowestTrust = THE_THING.FindMostDistrustedNear(npc, 750)
				end
				local hasHighDistrust = IsValid(distrustedEnt) and lowestTrust < 35

				-- Actively patrol between doorways, hallways, and chokepoints!
				if now >= (rec.nextPatrol or 0) and npc.SetLastPosition and npc.SetSchedule and not IsValid(npc.GetEnemy and npc:GetEnemy()) then
					rec.nextPatrol = now + math.Rand(4.5, 8.0)
					local goal = nil
					if isInfected then
						local doors = {}
						for _, d in ipairs(ents.FindInSphere(nPos, 1100)) do
							if IsValid(d) and DOOR_CLASSES[d:GetClass()] and not (THE_THING.IsNonPassageDoor and THE_THING.IsNonPassageDoor(d)) and d:GetPos():DistToSqr(nPos) > (130 * 130) then
								table.insert(doors, d)
							end
						end
						if #doors > 0 then goal = doors[math.random(#doors)]:GetPos() end
					elseif hasHighDistrust then
						-- Move toward a chokepoint near the distrusted suspect!
						goal = (nPos + distrustedEnt:GetPos()) * 0.5
					elseif navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
						local areas = navmesh.Find(nPos, 720, 96, 96)
						if areas and #areas > 0 then
							local a = areas[math.random(#areas)]
							if IsValid(a) then goal = a:GetRandomPoint() end
						end
					end
					if not goal then
						goal = nPos + Vector(math.Rand(-420, 420), math.Rand(-420, 420), 0)
					end
					npc:SetLastPosition(goal)
					npc:SetSchedule(SCHED_FORCED_GO)
				end

				-- SMART TRAP GATE: uninfected Trappers ONLY place traps when a Thing is known nearby OR high distrust (< 35)!
				if now >= rec.nextAction and (isInfected or thingKnown or hasHighDistrust) then
					rec.nextAction = now + 9.5
					if isInfected then
						local exitDoor, bestD = nil, 900
						for _, d in ipairs(ents.FindInSphere(nPos, 900)) do
							if IsValid(d) and DOOR_CLASSES[d:GetClass()] and not (THE_THING.IsNonPassageDoor and THE_THING.IsNonPassageDoor(d)) then
								local dist = nPos:Distance(d:GetPos())
								if dist < bestD then bestD = dist; exitDoor = d end
							end
						end
						if IsValid(exitDoor) then
							if bestD > 125 and npc.SetLastPosition and npc.SetSchedule then
								npc:SetLastPosition(exitDoor:GetPos())
								npc:SetSchedule(SCHED_FORCED_GO)
								rec.nextAction = now + 3.0
							else
								THE_THING.NPCPlaceTrap(npc, true)
							end
						else
							THE_THING.NPCPlaceTrap(npc, true)
						end
					else
						THE_THING.NPCPlaceTrap(npc, false)
					end
				end

			-- ================================================================
			-- 4. COMBINE FLAMETEAM AI (Flamethrower + Molotovs + Incendiary AR2 + 55% Fire Res + Active Hunt & Patrol!)
			-- ================================================================
			elseif role == "combine_flameteam" then
				if not isInfected then
					local nearestT, bestTD = nil, 1600
					for _, t in ipairs(activeThings) do
						local d = nPos:Distance(t:GetPos())
						if d < bestTD then
							bestTD = d
							nearestT = t
						end
					end

					if IsValid(nearestT) then
						-- Throw Molotovs at medium range when corridor is clear
						if bestTD >= 290 and bestTD < 650 and now >= (rec.nextMolotov or 0) and THE_THING.HasClearSight(npc:EyePos(), nearestT:WorldSpaceCenter(), { npc, nearestT }) then
							rec.nextMolotov = now + 6.5
							THE_THING.NPCThrowMolotov(npc, nearestT:GetPos())
						end
						-- Actively advance to flamethrower engagement range (~260u)!
						if bestTD > 260 and now >= (rec.nextMove or 0) and npc.SetLastPosition and npc.SetSchedule then
							rec.nextMove = now + 1.8
							npc:SetLastPosition(nearestT:GetPos())
							npc:SetSchedule(SCHED_FORCED_GO_RUN)
						end
					elseif now >= (rec.nextPatrol or 0) and npc.SetLastPosition and npc.SetSchedule then
						-- Patrol Outpost 31 actively when no active Things are spotted!
						rec.nextPatrol = now + math.Rand(5.0, 9.0)
						local goal = nPos + Vector(math.Rand(-420, 420), math.Rand(-420, 420), 0)
						if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
							local areas = navmesh.Find(nPos, 680, 96, 96)
							if areas and #areas > 0 then
								local a = areas[math.random(#areas)]
								if IsValid(a) then goal = a:GetRandomPoint() end
							end
						end
						npc:SetLastPosition(goal)
						npc:SetSchedule(SCHED_FORCED_GO)
					end
				end

			-- ================================================================
			-- 5. OUTPOST & COMBINE SECURITY OFFICER AI (Revolver/AR2 + Console-Gated CCTV Monitoring & Thing Rush!)
			-- ================================================================
			elseif THE_THING.IsSecurityRole(role) then
				if not isInfected then
					rec.holdoutOrigin = rec.holdoutOrigin or nPos

					if rec.state == "intercepting" then
						npc.ThingSpecialistBusy = true
						local tgt = rec.interceptTarget
						local isTargetAlert = (rec.interceptType == "HOSTILE THING" or rec.interceptType == "ASSIMILATION")
						local tgtDead = isTargetAlert and (not IsValid(tgt) or (tgt:IsPlayer() and not tgt:Alive()) or (not tgt:IsPlayer() and tgt:Health() <= 0))

						if now >= (rec.interceptUntil or 0) or tgtDead then
							rec.state = "returning"
							rec.interceptTarget = nil
							rec.interceptPos = nil
							rec.interceptType = nil
							rec.navPath = nil
							rec.navPathGoal = nil
							rec.navWpIdx = 1
							rec._activeMoveTarget = nil
							rec.nextMove = 0
						else
							local hasSight = IsValid(tgt) and nPos:DistToSqr(tgt:GetPos()) <= (1450 * 1450)
								and (THE_THING.HasClearSight and THE_THING.HasClearSight(npc:EyePos(), tgt:WorldSpaceCenter(), { npc, tgt }))
							-- No wallhacks: only update last-known target position while actually having line of sight
							if hasSight then
								rec.interceptPos = tgt:GetPos()
							end
							local goal = rec.interceptPos
							local dist = goal and nPos:Distance(goal) or 9999

							if hasSight then
								if THE_THING.IsThingMonster and THE_THING.IsThingMonster(tgt) then
									if npc.AddEntityRelationship then npc:AddEntityRelationship(tgt, D_NU, 99) end
									local bullseye = tgt.NPCTargetBullseye
									if IsValid(bullseye) then
										if npc.AddEntityRelationship then npc:AddEntityRelationship(bullseye, D_HT, 99) end
										if npc.SetNPCState then npc:SetNPCState(NPC_STATE_COMBAT) end
										if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(bullseye, bullseye:GetPos()) end
										if npc.SetEnemy then npc:SetEnemy(bullseye) end
									end
									rec.interceptUntil = math.max(rec.interceptUntil or 0, now + 12.0)
									if now >= (rec.nextWitnessAlert or 0) and THE_THING.AlertWitnessesToThing then
										rec.nextWitnessAlert = now + 4.0
										THE_THING.AlertWitnessesToThing(tgt, 650)
									end
								elseif tgt:IsPlayer() then
									if npc.AddEntityRelationship then npc:AddEntityRelationship(tgt, D_HT, 99) end
									if npc.SetNPCState then npc:SetNPCState(NPC_STATE_COMBAT) end
									if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(tgt, tgt:GetPos()) end
									if npc.SetEnemy then npc:SetEnemy(tgt) end
									rec.interceptUntil = math.max(rec.interceptUntil or 0, now + 12.0)
								elseif tgt:IsNPC() and tgt.CaughtOnCCTV and dist <= 580 then
									if THE_THING.InfectedNPCs and THE_THING.InfectedNPCs[tgt] and not THE_THING.InfectedNPCs[tgt].erupting then
										if npc.AddEntityRelationship then npc:AddEntityRelationship(tgt, D_HT, 99) end
										if npc.SetNPCState then npc:SetNPCState(NPC_STATE_COMBAT) end
										if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(tgt, tgt:GetPos()) end
										if npc.SetEnemy then npc:SetEnemy(tgt) end
										local thing = THE_THING.EruptEntity and THE_THING.EruptEntity(tgt, npc) or nil
										if IsValid(thing) then
											rec.interceptTarget = thing
											rec.interceptType = "HOSTILE THING"
											rec.interceptPos = thing:GetPos()
											rec.interceptUntil = now + 35.0
											rec.navPath = nil
											rec.navPathGoal = nil
											rec.navWpIdx = 1
											rec._activeMoveTarget = nil
											if THE_THING.AlertWitnessesToThing then
												THE_THING.AlertWitnessesToThing(thing, 850)
											end
											if IsValid(thing.NPCTargetBullseye) and npc.AddEntityRelationship then
												npc:AddEntityRelationship(thing, D_NU, 99)
												npc:AddEntityRelationship(thing.NPCTargetBullseye, D_HT, 99)
												if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(thing.NPCTargetBullseye, thing.NPCTargetBullseye:GetPos()) end
												if npc.SetEnemy then npc:SetEnemy(thing.NPCTargetBullseye) end
											end
										end
									end
								end
							elseif dist <= 95 then
								rec.state = "returning"
								rec.interceptTarget = nil
								rec.interceptPos = nil
								rec.interceptType = nil
								rec.navPath = nil
								rec.navPathGoal = nil
								rec.navWpIdx = 1
								rec._activeMoveTarget = nil
								rec.nextMove = 0
							end
						end
					else
						local curEnemy = npc.GetEnemy and npc:GetEnemy()
						if IsValid(curEnemy) and nPos:DistToSqr(curEnemy:GetPos()) < (1450 * 1450)
							and (THE_THING.HasClearSight and THE_THING.HasClearSight(npc:EyePos(), curEnemy:WorldSpaceCenter(), { npc, curEnemy })) then
							npc.ThingSpecialistBusy = true
						else
							local mon = FindNearestCameraMonitor(nPos)
							if IsValid(mon) then
								local standPos = FindMonitorStandPos(mon, npc)
								local dMon = nPos:Distance(standPos)
								if dMon > 78 then
									rec.state = "returning"
									npc.ThingSpecialistBusy = true
								else
									rec.state = "monitoring"
									npc.ThingSpecialistBusy = true
									local dir = mon:GetPos() - nPos
									dir.z = 0
									if dir:LengthSqr() > 1 and npc.SetIdealYawAndUpdate then
										npc:SetIdealYawAndUpdate(dir:Angle().y)
									end

									local powered = mon:GetIsPowered()
									if now >= (rec.nextConsoleUse or 0) then
										rec.nextConsoleUse = now + math.Rand(2.6, 4.4)
										if npc.AddGestureSequence and npc.LookupSequence then
											local seqName = (math.random(1, 2) == 1) and "GestureButton" or "p_ConsoleType_Rifle"
											local seq = npc:LookupSequence(seqName)
											if seq and seq >= 0 then
												npc:AddGestureSequence(seq)
											end
										end
										if powered then
											npc:EmitSound(math.random(1, 2) == 1 and "buttons/lightswitch2.wav" or "buttons/blip1.wav", 58, math.random(102, 114), 0.36)
											if THE_THING.CheckConsoleAlertsForOfficer then
												THE_THING.CheckConsoleAlertsForOfficer(npc, rec)
											end
										else
											npc:EmitSound("buttons/button10.wav", 58, 84, 0.28)
										end
									elseif powered and THE_THING.CheckConsoleAlertsForOfficer then
										THE_THING.CheckConsoleAlertsForOfficer(npc, rec)
									end
								end
							else
								-- No camera console on map: hold initial post instead of wandering
								rec.state = "monitoring"
								npc.ThingSpecialistBusy = true
								if nPos:Distance(rec.holdoutOrigin) > 160 then
									AdvanceSecurityAlongPath(npc, rec, rec.holdoutOrigin, false, now)
								end
							end
						end
					end
				end

			-- ================================================================
			-- 6. OUTPOST DOCTOR & COMBINE MEDIC AI (20s Defibrillation + Allied Healing!)
			-- ================================================================
			elseif role == "doctor" or role == "combine_doctor" then
				if THE_THING.HandsSeveredActors and THE_THING.HandsSeveredActors[npc] then
					-- Bleeding out after infected-corpse defib trap!
				elseif isInfected then
					-- Infected Doctor secretly avoids genuine revivals & can assimilate isolated wounded patients!
					if now >= (rec.nextLure or 0) then
						for _, vic in ipairs(ents.FindInSphere(nPos, 110)) do
							if IsValid(vic) and vic ~= npc and not THE_THING.IsInfected(vic) and vic:Health() > 0 then
								if (vic:IsNPC() and THE_THING.CanInfectNPC(vic)) and THE_THING.CountWitnesses(npc, vic, 420) == 0 then
									rec.nextLure = now + 18.0
									THE_THING.PlaySilentAssimilateSequence(npc, vic, function()
										if IsValid(vic) and not (THE_THING.HasHazmat and THE_THING.HasHazmat(vic)) then
											THE_THING.InfectNPC(vic, npc, false)
										end
									end)
									break
								end
							end
						end
					end
				else
					-- Priority 1: Defibrillate any unburned dead Player or NPC corpse within 1250u (strongly prioritizing fallen players!)
					local bestRag, bestRec, bestScore, bestRD = nil, nil, math.huge, math.huge
					for rag, rRec in pairs(THE_THING.RevivableCorpses or {}) do
						local canTouch = (rRec.isPlayer and not rRec.wasInfected and not rRec.isThingCorpse) or (not rRec.burned and not rag:IsOnFire())
						if IsValid(rag) and canTouch then
							if rRec.isPlayer and (not IsValid(rRec.ply) or rRec.ply:Alive()) then
								THE_THING.RevivableCorpses[rag] = nil
							else
								local validTime = (rRec.isThingCorpse) or (now <= (rRec.expiresAt or 0))
								if validTime then
									local ragPos = rag:GetPos()
									local dSq = nPos:DistToSqr(ragPos)
									if dSq <= (1250 * 1250) then
										-- Dead players get strong priority over dead NPCs so Medics rush to save players first!
										local score = rRec.isPlayer and (dSq * 0.25) or dSq
										if score < bestScore then
											bestScore = score
											bestRD = dSq
											bestRag = rag
											bestRec = rRec
										end
									end
								end
							end
						end
					end

					if IsValid(bestRag) then
						local ragPos = bestRag:GetPos()
						-- Only abort if an active Thing is literally standing right on top of the corpse (< 120u)
						local tooHot = false
						for _, t in ipairs(activeThings) do
							if IsValid(t) and t:Health() > 0 and t:GetPos():DistToSqr(ragPos) < (120 * 120) then
								tooHot = true
								break
							end
						end
						if not tooHot then
							npc.ThingSpecialistBusy = true
							-- Notify fallen player once that this Medic is rushing to revive them!
							if bestRec and bestRec.isPlayer and IsValid(bestRec.ply) and not bestRec.medicAnnounced then
								bestRec.medicAnnounced = true
								local mName = THE_THING.GetSubjectName and THE_THING.GetSubjectName(npc) or "A Medic"
								bestRec.ply:ChatPrint("[MEDIC] " .. mName .. " is rushing to defibrillate you — hold on!")
							end

							if bestRD <= (140 * 140) then
								if now >= (rec.nextDefib or 0) then
									rec.nextDefib = now + 2.6
									-- Face the corpse & stop walking while charging the paddles!
									local faceAng = (ragPos - nPos):Angle()
									npc:SetAngles(Angle(0, faceAng.y, 0))
									if npc.StopMoving then npc:StopMoving() end
									npc:EmitSound("ambient/energy/weld2.wav", 82, 128, 0.90)

									-- Extend death prompt window slightly while Medic is actively mid-charge so it never expires 0.2s early!
									if bestRec then
										bestRec.expiresAt = math.max(bestRec.expiresAt or 0, now + 2.0)
										if bestRec.isPlayer and IsValid(bestRec.ply) then
											local st = THE_THING.PlayerDeathStates and THE_THING.PlayerDeathStates[bestRec.ply]
											if st and st.mode == "revivable" then
												st.endTime = math.max(st.endTime or 0, now + 2.0)
											end
											bestRec.ply:ChatPrint("[MEDIC] Charging defibrillator — CLEAR!")
										end
									end

									timer.Simple(1.15, function()
										if IsValid(npc) and npc:Health() > 0 and IsValid(bestRag) and THE_THING.AttemptDefibCorpse then
											THE_THING.AttemptDefibCorpse(npc, bestRag)
											npc.ThingSpecialistBusy = false
										end
									end)
								end
							else
								-- Use full NavMesh A* + door-opening sprint pathing so Medics cross rooms & doorways reliably!
								if npc.SetEnemy then npc:SetEnemy(NULL) end
								AdvanceSecurityAlongPath(npc, rec, ragPos, true, now)
							end
						else
							npc.ThingSpecialistBusy = false
						end
					elseif now >= (rec.nextHeal or 0) then
						npc.ThingSpecialistBusy = false
						-- Priority 2: Heal wounded living allies/players (< 75% HP) within 550u!
						local patient, bestPD = nil, 550 * 550
						for _, ent in ipairs(ents.FindInSphere(nPos, 550)) do
							if IsValid(ent) and ent ~= npc and not THE_THING.IsThingMonster(ent) then
								if (ent:IsPlayer() and ent:Alive()) or (ent:IsNPC() and ent:Health() > 0) then
									if ent:Health() < (ent:GetMaxHealth() * 0.75) then
										local dSq = nPos:DistToSqr(ent:GetPos())
										if dSq < bestPD then bestPD = dSq; patient = ent end
									end
								end
							end
						end
						if IsValid(patient) then
							if bestPD <= (105 * 105) then
								rec.nextHeal = now + 7.5
								patient:SetHealth(math.min(patient:GetMaxHealth(), patient:Health() + 30))
								patient:EmitSound("items/medshot4.wav", 74, 102, 0.85)
								if THE_THING.BroadcastWitnessedTrust then
									THE_THING.BroadcastWitnessedTrust(npc, patient:GetPos(), 600, 10, "Healed a wounded ally", true)
								end
							elseif npc.SetLastPosition and npc.SetSchedule then
								npc:SetLastPosition(patient:GetPos())
								npc:SetSchedule(SCHED_FORCED_GO)
							end
						end
					end
				end
			end
		end
	end
end)

hook.Add("OnNPCKilled", "TheThing_DropFlameteamWeapon", function(victim, attacker, inflictor)
	if not IsValid(victim) or victim.ThingSpecialistRole ~= "combine_flameteam" then return end
	local drop = ents.Create("weapon_thing_combine_flamer")
	if IsValid(drop) then
		drop:SetPos(victim:WorldSpaceCenter() + Vector(0, 0, 12))
		drop:SetAngles(Angle(0, math.random(0, 359), 0))
		drop:Spawn()
		drop:Activate()
	end
end)

hook.Add("EntityRemoved", "TheThing_CleanupSpecialists", function(ent)
	THE_THING.Specialists[ent] = nil
	THE_THING.ClearedSubjects[ent] = nil
end)

-- The Thing: Outpost 31 Infection
-- NPC & Thing Interconnected Wall-Chase Ventilation Network (gm_outpost31 v6)
-- 29 crawlable steel vent portals (25 main-floor single connected component via hollow 64u wall chases
-- & sub-floor crossover bridge + 4 basement connected web) with BFS graph pathfinding!

THE_THING = THE_THING or {}
THE_THING.ActiveVentCrawlers = THE_THING.ActiveVentCrawlers or {}
THE_THING.VentBarricades = THE_THING.VentBarricades or {}

local function IsOutpost31()
	return string.lower(game.GetMap() or "") == "gm_outpost31"
end

-- Exact duct centerline nodes matching build_outpost31_v6.py (all z=10 main floor, z=-54 sub-floor, z=-214 basement)
local NODES = {
	-- West-South Chase (y=-160, z=10) & West Spine South (x=-160, z=10)
	rec_n        = Vector(-488, -160, 10),
	mess_s       = Vector(-288, -160, 10),
	ws_jct       = Vector(-160, -160, 10),
	hall_sw      = Vector(-160, -260, 10),
	rec_e        = Vector(-160, -340, 10),
	ws_ramp_top  = Vector(-160, -64, 10),
	ws_ramp_bot  = Vector(-160, 64, -54),

	-- East-South Chase (y=-96, z=10) & East Spine South (x=160, z=10)
	armory_s     = Vector(280, -96, 10),
	lab_n        = Vector(584, -96, 10),
	mud_s        = Vector(784, -96, 10),
	es_jct       = Vector(160, -96, 10),
	es_ramp_top  = Vector(160, -64, 10),
	hall_se      = Vector(160, -260, 10),
	es_ramp_bot  = Vector(160, 64, -54),

	-- Sub-Floor Central Hallway Crossover Bridge & Spine Trunks (z=-54)
	w_xover      = Vector(-160, 88, -54),
	e_xover      = Vector(160, 88, -54),
	w_sub_n      = Vector(-160, 192, -54),
	e_sub_n      = Vector(160, 192, -54),

	-- West Spine North (x=-160, z=10) & West-North Chase (y=416, z=10)
	wn_ramp_top  = Vector(-160, 320, 10),
	wn_jct       = Vector(-160, 416, 10),
	radio_s      = Vector(-384, 416, 10),
	mess_n       = Vector(-480, 416, 10),
	bunk_hall    = Vector(-760, 416, 10),
	hall_nw      = Vector(-160, 540, 10),
	w_rad_top_s  = Vector(-160, 616, 10),
	w_rad_bot_s  = Vector(-160, 744, -54),
	w_rad_bot_n  = Vector(-160, 800, -54),
	w_rad_top_n  = Vector(-160, 928, 10),
	w_north_exit = Vector(-160, 1120, 10),

	-- West + North Exterior Heated Duct Ring (z=10)
	radio_n      = Vector(-320, 1120, 10),
	bunk_b_n     = Vector(-832, 1120, 10),
	nw_corner    = Vector(-1248, 1120, 10),
	bunk_b_w     = Vector(-1248, 900, 10),
	bunk_a_w     = Vector(-1248, 600, 10),
	mess_w       = Vector(-1248, 296, 10),

	-- East Spine North (x=160, z=10) & East-North Chase (y=416, z=10)
	en_ramp_top  = Vector(160, 320, 10),
	hall_ne      = Vector(160, 416, 10),
	kennel_s     = Vector(296, 416, 10),
	armory_n     = Vector(544, 416, 10),
	mud_n        = Vector(832, 416, 10),
	en_dip_top_w = Vector(860, 416, 10),
	en_dip_bot_w = Vector(984, 416, -54),
	en_dip_bot_e = Vector(1040, 416, -54),
	en_dip_top_e = Vector(1168, 416, 10),
	e_ext_jct    = Vector(1248, 416, 10),

	-- East Exterior Heated Duct Wing (x=1248, z=10)
	bay_e        = Vector(1248, 560, 10),
	mud_e        = Vector(1248, 200, 10),
	lab_e        = Vector(1248, -360, 10),

	-- Basement Connected Vent Web (z=-214)
	bsmt_boiler     = Vector(-640, -808, -214),
	bsmt_vault      = Vector(32, -808, -214),
	bsmt_jct        = Vector(512, -808, -214),
	bsmt_south_loop = Vector(512, -916, -214),
	bsmt_pump_bend  = Vector(512, -392, -214),
}

local EDGE_LIST = {
	-- West-South & West Spine South
	{ "rec_n", "mess_s" },
	{ "mess_s", "ws_jct" },
	{ "ws_jct", "hall_sw" },
	{ "hall_sw", "rec_e" },
	{ "ws_jct", "ws_ramp_top" },
	{ "ws_ramp_top", "ws_ramp_bot" },

	-- East-South & East Spine South
	{ "mud_s", "lab_n" },
	{ "lab_n", "armory_s" },
	{ "armory_s", "es_jct" },
	{ "es_jct", "es_ramp_top" },
	{ "es_jct", "hall_se" },
	{ "es_ramp_top", "es_ramp_bot" },

	-- Sub-Floor Crossover Bridge & Under-Door Trunks
	{ "ws_ramp_bot", "w_xover" },
	{ "es_ramp_bot", "e_xover" },
	{ "w_xover", "e_xover" },
	{ "w_xover", "w_sub_n" },
	{ "e_xover", "e_sub_n" },
	{ "w_sub_n", "wn_ramp_top" },
	{ "e_sub_n", "en_ramp_top" },

	-- West Spine North & West-North Chase
	{ "wn_ramp_top", "wn_jct" },
	{ "wn_jct", "radio_s" },
	{ "radio_s", "mess_n" },
	{ "mess_n", "bunk_hall" },
	{ "wn_jct", "hall_nw" },
	{ "hall_nw", "w_rad_top_s" },
	{ "w_rad_top_s", "w_rad_bot_s" },
	{ "w_rad_bot_s", "w_rad_bot_n" },
	{ "w_rad_bot_n", "w_rad_top_n" },
	{ "w_rad_top_n", "w_north_exit" },

	-- West + North Exterior Ring
	{ "w_north_exit", "radio_n" },
	{ "radio_n", "bunk_b_n" },
	{ "bunk_b_n", "nw_corner" },
	{ "nw_corner", "bunk_b_w" },
	{ "bunk_b_w", "bunk_a_w" },
	{ "bunk_a_w", "mess_w" },

	-- East Spine North & East-North Chase
	{ "en_ramp_top", "hall_ne" },
	{ "hall_ne", "kennel_s" },
	{ "kennel_s", "armory_n" },
	{ "armory_n", "mud_n" },
	{ "mud_n", "en_dip_top_w" },
	{ "en_dip_top_w", "en_dip_bot_w" },
	{ "en_dip_bot_w", "en_dip_bot_e" },
	{ "en_dip_bot_e", "en_dip_top_e" },
	{ "en_dip_top_e", "e_ext_jct" },

	-- East Exterior Wing
	{ "e_ext_jct", "bay_e" },
	{ "e_ext_jct", "mud_e" },
	{ "mud_e", "lab_e" },

	-- Basement Connected Vent Web
	{ "bsmt_boiler", "bsmt_vault" },
	{ "bsmt_vault", "bsmt_jct" },
	{ "bsmt_jct", "bsmt_south_loop" },
	{ "bsmt_jct", "bsmt_pump_bend" },
}

local ADJ = {}
for k, _ in pairs(NODES) do ADJ[k] = {} end
for _, e in ipairs(EDGE_LIST) do
	local a, b = e[1], e[2]
	if ADJ[a] and ADJ[b] then
		table.insert(ADJ[a], b)
		table.insert(ADJ[b], a)
	end
end

-- All 29 Room Portals (flush wall grates, ZERO room space lost!)
local PORTALS = {
	-- Rec Room
	{ id = "rec_n",           node = "rec_n",          roomPos = Vector(-488, -220, 8),   ductPos = Vector(-488, -160, 10),  grate = "outpost_vent_grate_rec_n" },
	{ id = "rec_e",           node = "rec_e",          roomPos = Vector(-220, -340, 8),   ductPos = Vector(-160, -340, 10),  grate = "outpost_vent_grate_rec_e" },
	-- Mess Hall
	{ id = "mess_s",          node = "mess_s",         roomPos = Vector(-288, -100, 8),   ductPos = Vector(-288, -160, 10),  grate = "outpost_vent_grate_mess_s" },
	{ id = "mess_n",          node = "mess_n",         roomPos = Vector(-480, 356, 8),    ductPos = Vector(-480, 416, 10),   grate = "outpost_vent_grate_mess_n" },
	{ id = "mess_w",          node = "mess_w",         roomPos = Vector(-1188, 296, 8),   ductPos = Vector(-1248, 296, 10),  grate = "outpost_vent_grate_mess_w" },
	-- Crew Bunk Hall & Cabins
	{ id = "bunk_hall",       node = "bunk_hall",      roomPos = Vector(-760, 476, 8),    ductPos = Vector(-760, 416, 10),   grate = "outpost_vent_grate_bunk_hall" },
	{ id = "bunk_a_w",        node = "bunk_a_w",       roomPos = Vector(-1188, 600, 8),   ductPos = Vector(-1248, 600, 10),  grate = "outpost_vent_grate_bunk_a_w" },
	{ id = "bunk_b_w",        node = "bunk_b_w",       roomPos = Vector(-1188, 900, 8),   ductPos = Vector(-1248, 900, 10),  grate = "outpost_vent_grate_bunk_b_w" },
	{ id = "bunk_b_n",        node = "bunk_b_n",       roomPos = Vector(-832, 1060, 8),   ductPos = Vector(-832, 1120, 10),  grate = "outpost_vent_grate_bunk_b_n" },
	-- Radio Room
	{ id = "radio_s",         node = "radio_s",        roomPos = Vector(-384, 476, 8),    ductPos = Vector(-384, 416, 10),   grate = "outpost_vent_grate_radio_s" },
	{ id = "radio_n",         node = "radio_n",        roomPos = Vector(-320, 1060, 8),   ductPos = Vector(-320, 1120, 10),  grate = "outpost_vent_grate_radio_n" },
	-- Central Hallway
	{ id = "hall_sw",         node = "hall_sw",        roomPos = Vector(-100, -260, 8),   ductPos = Vector(-160, -260, 10),  grate = "outpost_vent_grate_hall_sw" },
	{ id = "hall_se",         node = "hall_se",        roomPos = Vector(100, -260, 8),    ductPos = Vector(160, -260, 10),   grate = "outpost_vent_grate_hall_se" },
	{ id = "hall_nw",         node = "hall_nw",        roomPos = Vector(-100, 540, 8),    ductPos = Vector(-160, 540, 10),   grate = "outpost_vent_grate_hall_nw" },
	{ id = "hall_ne",         node = "hall_ne",        roomPos = Vector(100, 416, 8),     ductPos = Vector(160, 416, 10),    grate = "outpost_vent_grate_hall_ne" },
	-- Infirmary / Blood Lab (UNCOVERED by blast doors!)
	{ id = "lab_n",           node = "lab_n",          roomPos = Vector(584, -156, 8),    ductPos = Vector(584, -96, 10),    grate = "outpost_vent_grate_lab_n" },
	{ id = "lab_e",           node = "lab_e",          roomPos = Vector(1188, -360, 8),   ductPos = Vector(1248, -360, 10),  grate = "outpost_vent_grate_lab_e" },
	-- Armory
	{ id = "armory_s",        node = "armory_s",       roomPos = Vector(280, -36, 8),     ductPos = Vector(280, -96, 10),    grate = "outpost_vent_grate_armory_s" },
	{ id = "armory_n",        node = "armory_n",       roomPos = Vector(544, 356, 8),     ductPos = Vector(544, 416, 10),    grate = "outpost_vent_grate_armory_n" },
	-- Mudroom
	{ id = "mud_s",           node = "mud_s",          roomPos = Vector(784, -36, 8),     ductPos = Vector(784, -96, 10),    grate = "outpost_vent_grate_mud_s" },
	{ id = "mud_n",           node = "mud_n",          roomPos = Vector(832, 356, 8),     ductPos = Vector(832, 416, 10),    grate = "outpost_vent_grate_mud_n" },
	{ id = "mud_e",           node = "mud_e",          roomPos = Vector(1188, 200, 8),    ductPos = Vector(1248, 200, 10),   grate = "outpost_vent_grate_mud_e" },
	-- Dog Kennel & Snow-Cat Bay
	{ id = "kennel_s",        node = "kennel_s",       roomPos = Vector(296, 476, 8),     ductPos = Vector(296, 416, 10),    grate = "outpost_vent_grate_kennel_s" },
	{ id = "bay_s",           node = "mud_n",          roomPos = Vector(832, 476, 8),     ductPos = Vector(832, 416, 10),    grate = "outpost_vent_grate_bay_s" },
	{ id = "bay_e",           node = "bay_e",          roomPos = Vector(1188, 560, 8),    ductPos = Vector(1248, 560, 10),   grate = "outpost_vent_grate_bay_e" },
	-- Basement Connected Web
	{ id = "bsmt_boiler",     node = "bsmt_boiler",    roomPos = Vector(-640, -740, -216), ductPos = Vector(-640, -808, -214), grate = "outpost_vent_grate_bsmt_boiler" },
	{ id = "bsmt_vault",      node = "bsmt_vault",     roomPos = Vector(32, -740, -216),   ductPos = Vector(32, -808, -214),   grate = "outpost_vent_grate_bsmt_vault" },
	{ id = "bsmt_south_loop", node = "bsmt_south_loop",roomPos = Vector(512, -988, -216),  ductPos = Vector(512, -916, -214),  grate = "outpost_vent_grate_bsmt_south_loop" },
	{ id = "bsmt_pump",       node = "bsmt_pump_bend", roomPos = Vector(604, -392, -216),  ductPos = Vector(512, -392, -214),  grate = "outpost_vent_grate_bsmt_pump" },
}

THE_THING.OutpostVentGraph = {
	nodes = NODES,
	edges = EDGE_LIST,
	adj = ADJ,
	portals = PORTALS,
}

-- Keep legacy alias table pointing cleanly at portals for any external inspection
THE_THING.OutpostVentLines = {
	{ id = "MAIN_WEB", portals = PORTALS },
}

-- BFS shortest path through the interconnected vent graph (returns ordered Vector waypoints + hop count + total distance)
function THE_THING.FindVentPath(startNode, endNode, maxHops, maxDist)
	if not startNode or not endNode or not ADJ[startNode] or not ADJ[endNode] then return nil end
	maxHops = maxHops or 24
	maxDist = maxDist or 4500

	if startNode == endNode then
		return { NODES[startNode] }, 0, 0
	end

	local queue = { { node = startNode, path = { startNode }, hops = 0, dist = 0 } }
	local visited = { [startNode] = true }
	local qHead = 1

	while qHead <= #queue do
		local cur = queue[qHead]
		qHead = qHead + 1

		if cur.hops < maxHops then
			for _, nxt in ipairs(ADJ[cur.node]) do
				if not visited[nxt] then
					local segDist = NODES[cur.node]:Distance(NODES[nxt])
					local newDist = cur.dist + segDist
					if newDist <= maxDist then
						local newPath = {}
						for i = 1, #cur.path do newPath[i] = cur.path[i] end
						newPath[#newPath + 1] = nxt
						if nxt == endNode then
							local vecs = {}
							for i = 1, #newPath do vecs[i] = NODES[newPath[i]] end
							return vecs, cur.hops + 1, newDist
						end
						visited[nxt] = true
						queue[#queue + 1] = { node = nxt, path = newPath, hops = cur.hops + 1, dist = newDist }
					end
				end
			end
		end
	end
	return nil
end

function THE_THING.GetReachableVentPortals(entryPortal, maxHops, maxDist)
	local out = {}
	if not entryPortal then return out end
	for _, p in ipairs(PORTALS) do
		if p ~= entryPortal then
			local wps, hops, dist = THE_THING.FindVentPath(entryPortal.node, p.node, maxHops or 10, maxDist or 2400)
			if wps then
				out[#out + 1] = { portal = p, waypoints = wps, hops = hops, dist = dist }
			end
		end
	end
	return out
end

-- Lookup helpers for Vent Barricades (works whether the vent grate is intact OR already broken!)
function THE_THING.FindVentPortalKeyByPos(pos, maxDist)
	if not pos then return nil, nil end
	maxDist = maxDist or 72
	local bestKey, bestPortal, bestDSq = nil, nil, maxDist * maxDist
	for _, p in ipairs(PORTALS) do
		local mouthPos = (p.roomPos + p.ductPos) * 0.5 + Vector(0, 0, 22)
		local dSq = pos:DistToSqr(mouthPos)
		if dSq < bestDSq then
			bestDSq = dSq
			bestKey = "V6:" .. p.id
			bestPortal = p
		end
	end
	return bestKey, bestPortal
end

function THE_THING.GetVentPortalBarricade(ventKey, portal)
	if ventKey and THE_THING.VentBarricades and IsValid(THE_THING.VentBarricades[ventKey]) and not THE_THING.VentBarricades[ventKey].IsBroken then
		return THE_THING.VentBarricades[ventKey]
	end
	if portal then
		if portal.grate then
			local g = ents.FindByName(portal.grate)[1]
			if IsValid(g) and IsValid(g.ThingBarricade) and not g.ThingBarricade.IsBroken then
				return g.ThingBarricade
			end
		end
		local mouthPos = (portal.roomPos + portal.ductPos) * 0.5 + Vector(0, 0, 22)
		for _, bar in ipairs(ents.FindByClass("ent_thing_barricade")) do
			if IsValid(bar) and not bar.IsBroken and bar:GetPos():DistToSqr(mouthPos) < (64 * 64) then
				return bar
			end
		end
	end
	return nil
end

local function BreakVentGrate(grateName, actor)
	if not grateName or grateName == "" then return end
	for _, ent in ipairs(ents.FindByName(grateName)) do
		if IsValid(ent) then
			ent:EmitSound("physics/metal/metal_box_break1.wav", 86, math.random(92, 108), 0.9)
			ent:Fire("Break", "", 0)
		end
	end
end

function THE_THING.IsEntityVentCrawling(ent)
	return IsValid(ent) and THE_THING.ActiveVentCrawlers[ent] ~= nil
end

function THE_THING.FinishVentCrawl(ent, aborted)
	local rec = THE_THING.ActiveVentCrawlers[ent]
	if not rec then return end
	THE_THING.ActiveVentCrawlers[ent] = nil

	if IsValid(ent) then
		ent.ThingVentCrawling = false
		ent:SetNWBool("TheThing_VentCrawling", false)
		ent.ThingVentCooldown = CurTime() + (aborted and 5.0 or 12.0)

		-- Guarantee aborted or mid-duct crawlers are ejected cleanly out of hollow wall chases/sub-floor ducts!
		local curPos = ent:GetPos()
		local trSolid = util.TraceHull({
			start = curPos,
			endpos = curPos,
			mins = Vector(-14, -14, 0),
			maxs = Vector(14, 14, 68),
			filter = { ent, ent.NPCTargetBullseye },
			mask = MASK_NPCSOLID_BRUSHONLY,
		})
		local inSubFloorDuct = (curPos.z < -10 and curPos.z > -180)
		if aborted or trSolid.StartSolid or inSubFloorDuct then
			local candidates = {}
			if rec.entryPortal then candidates[#candidates + 1] = rec.entryPortal end
			if rec.exitPortal and rec.exitPortal ~= rec.entryPortal then candidates[#candidates + 1] = rec.exitPortal end
			local sorted = {}
			for _, p in ipairs(PORTALS) do
				sorted[#sorted + 1] = { portal = p, dSq = curPos:DistToSqr(p.roomPos) }
			end
			table.sort(sorted, function(a, b) return a.dSq < b.dSq end)
			for _, item in ipairs(sorted) do
				candidates[#candidates + 1] = item.portal
			end
			for _, p in ipairs(candidates) do
				local rp = p.roomPos
				local trClear = util.TraceHull({
					start = rp + Vector(0, 0, 2),
					endpos = rp + Vector(0, 0, 2),
					mins = Vector(-14, -14, 0),
					maxs = Vector(14, 14, 68),
					filter = { ent, ent.NPCTargetBullseye },
					mask = MASK_NPCSOLID_BRUSHONLY,
				})
				if not trClear.StartSolid then
					ent:SetPos(rp + Vector(0, 0, 2))
					break
				end
			end
		end

		local sb = ent:LookupBone("ValveBiped.Bip01_Spine2")
		if sb and sb >= 0 and not THE_THING.IsThingMonster(ent) then
			ent:ManipulateBoneAngles(sb, Angle(0, 0, 0))
		end
		if rec.origColGroup ~= nil then
			ent:SetCollisionGroup(rec.origColGroup)
		end
		if ent.loco and ent.loco.SetGravity then
			ent.loco:SetGravity(rec.origGravity or 1000)
			ent.loco:SetVelocity(Vector(0, 0, 0))
			if ent.loco.ClearStuck then ent.loco:ClearStuck() end
		end
		if not aborted and ent:IsNPC() and ent.SetMovementActivity then
			ent:SetMovementActivity(ACT_WALK)
		end
	end
end

function THE_THING.StartVentCrawl(ent, entryPortal, exitPortal, customWaypoints)
	if not SERVER or not IsValid(ent) or not entryPortal or not exitPortal then return false end
	if THE_THING.ActiveVentCrawlers[ent] then return false end
	if ent:Health() <= 0 then return false end

	local entryKey = "V6:" .. entryPortal.id
	local exitKey = "V6:" .. exitPortal.id

	local entryBar = THE_THING.GetVentPortalBarricade(entryKey, entryPortal)
	if IsValid(entryBar) then return false end
	if not THE_THING.IsThingMonster(ent) and IsValid(THE_THING.GetVentPortalBarricade(exitKey, exitPortal)) then
		return false
	end

	local waypoints = {}
	if customWaypoints and #customWaypoints > 0 then
		for i = 1, #customWaypoints do waypoints[#waypoints + 1] = customWaypoints[i] end
	else
		local pathWps = THE_THING.FindVentPath(entryPortal.node, exitPortal.node, 24, 4500)
		if not pathWps then return false end
		for i = 1, #pathWps do waypoints[#waypoints + 1] = pathWps[i] end
	end
	waypoints[#waypoints + 1] = exitPortal.roomPos

	BreakVentGrate(entryPortal.grate, ent)

	local isSmallThing = (ent.ThingVariant == "spiderhead" or ent.ThingVariant == "bloodcrawler")
	local isThing = THE_THING.IsThingMonster(ent)
	local speed = isSmallThing and 128 or (isThing and 96 or 80)

	local origGravity = (ent.loco and ent.loco.GetGravity and ent.loco:GetGravity()) or 1000
	if ent.loco and ent.loco.SetGravity then
		ent.loco:SetGravity(0)
	end

	local origCol = ent:GetCollisionGroup()
	ent:SetCollisionGroup(COLLISION_GROUP_PASSABLE_DOOR)
	ent.ThingVentCrawling = true
	ent:SetNWBool("TheThing_VentCrawling", true)

	THE_THING.ActiveVentCrawlers[ent] = {
		waypoints = waypoints,
		wpIdx = 1,
		speed = speed,
		entryPortal = entryPortal,
		exitGrate = exitPortal.grate,
		exitKey = exitKey,
		exitPortal = exitPortal,
		brokeExit = false,
		nextSound = CurTime() + 0.15,
		origColGroup = origCol,
		origGravity = origGravity,
		startedAt = CurTime(),
		isThing = isThing,
	}

	ent:EmitSound("physics/metal/metal_sheet_impact_soft2.wav", 84, math.random(88, 108), 0.9)
	ent:EmitSound("physics/metal/metal_box_strain" .. math.random(1, 4) .. ".wav", 78, math.random(92, 114), 0.72)
	return true
end

hook.Add("Think", "TheThing_VentCrawlerThink", function()
	local dt = FrameTime()
	if dt <= 0 or dt > 0.15 then dt = 0.015 end
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
		for ent, rec in pairs(THE_THING.ActiveVentCrawlers) do
			if IsValid(ent) then
				rec.startedAt = (rec.startedAt or CurTime()) + dt
				if ent.loco then ent.loco:SetVelocity(vector_origin) end
			end
		end
		return
	end
	local now = CurTime()

	for ent, rec in pairs(THE_THING.ActiveVentCrawlers) do
		if not IsValid(ent) or ent:Health() <= 0 or (now - rec.startedAt) > 40.0 then
			THE_THING.FinishVentCrawl(ent, true)
		else
			local target = rec.waypoints[rec.wpIdx]
			local curPos = ent:GetPos()
			local diff = target - curPos
			local dist = diff:Length()

			if rec.wpIdx == #rec.waypoints and dist < 82 then
				local exitBar = THE_THING.GetVentPortalBarricade(rec.exitKey, rec.exitPortal)
				if IsValid(exitBar) then
					if rec.isThing then
						exitBar:AddBreachWork(ent, dt)
						if ent.loco then ent.loco:SetVelocity(Vector(0, 0, 0)) end
						continue
					else
						THE_THING.FinishVentCrawl(ent, true)
						continue
					end
				elseif not rec.brokeExit then
					rec.brokeExit = true
					BreakVentGrate(rec.exitGrate, ent)
				end
			end

			if dist <= (rec.speed * dt + 6) then
				ent:SetPos(target)
				rec.wpIdx = rec.wpIdx + 1
				if rec.wpIdx > #rec.waypoints then
					ent:EmitSound("physics/metal/metal_box_impact_soft2.wav", 82, math.random(90, 108), 0.85)
					THE_THING.FinishVentCrawl(ent, false)
				end
			else
				local dir = diff / dist
				ent:SetPos(curPos + dir * (rec.speed * dt))
				local ang = dir:Angle()
				ang.p = 0
				ang.r = 0
				ent:SetAngles(ang)

				if ent.loco then
					ent.loco:SetVelocity(Vector(0, 0, 0))
				end
				if ent:IsNPC() and ent.SelectWeightedSequence and ent:SelectWeightedSequence(ACT_WALK_CROUCH) >= 0 then
					if ent:GetActivity() ~= ACT_WALK_CROUCH then
						ent:SetActivity(ACT_WALK_CROUCH)
					end
				end

				if now >= rec.nextSound then
					rec.nextSound = now + (rec.isThing and 0.62 or 0.78)
					ent:EmitSound("physics/metal/metal_sheet_impact_soft" .. math.random(1, 2) .. ".wav", 78, math.random(78, 108), 0.78)
					if math.Rand(0, 1) < 0.55 then
						ent:EmitSound("physics/metal/metal_box_strain" .. math.random(1, 4) .. ".wav", 74, math.random(84, 114), 0.65)
					end
					if rec.isThing and math.Rand(0, 1) < 0.35 then
						ent:EmitSound("ambient/materials/metal_rattle" .. math.random(1, 4) .. ".wav", 76, math.random(88, 112), 0.62)
					end
				end
			end
		end
	end
end)

timer.Create("TheThing_VentDecisionLoop", 0.9, 0, function()
	if not IsOutpost31() then return end
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local now = CurTime()

	local activeThings = {}
	for cls, _ in pairs(THE_THING.Config.ThingClasses) do
		for _, t in ipairs(ents.FindByClass(cls)) do
			if IsValid(t) and t:Health() > 0 and (not t.GetIsTransformed or t:GetIsTransformed()) and (not t.GetIsFrozen or not t:GetIsFrozen()) then
				table.insert(activeThings, t)
			end
		end
	end

	local function isPortalInPublic(portalPos, actor)
		local ignorePlayers = THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers() or false
		for _, ply in ipairs(player.GetAll()) do
			if IsValid(ply) and not ignorePlayers and ply:Alive() and ply:GetPos():DistToSqr(portalPos) < (680 * 680) then
				if THE_THING.HasClearSight and THE_THING.HasClearSight(ply:EyePos(), portalPos + Vector(0, 0, 22), { ply, actor }) then
					return true
				end
			end
		end
		for _, o in ipairs(ents.FindInSphere(portalPos, 560)) do
			if IsValid(o) and o ~= actor and o:IsNPC() and o:Health() > 0 and o:GetClass() ~= "npc_bullseye"
				and not THE_THING.IsInfected(o) and not THE_THING.IsThingMonster(o) then
				if THE_THING.HasClearSight and THE_THING.HasClearSight(o:EyePos(), portalPos + Vector(0, 0, 22), { o, actor }) then
					return true
				end
			end
		end
		return false
	end

	local function findNearEntry(pos, maxDist)
		local dSqMax = maxDist * maxDist
		for _, p in ipairs(PORTALS) do
			if pos:DistToSqr(p.roomPos) < dSqMax and math.abs(pos.z - p.roomPos.z) < 64 then
				return p
			end
		end
		return nil
	end

	-- 1. Active Things crawling through the interconnected vent web (ONLY when NOT in public!)
	for _, thing in ipairs(activeThings) do
		if not thing.ThingVentCrawling and now >= (thing.ThingVentCooldown or 0) and thing.ThingVariant ~= "blair" and thing.ThingVariant ~= "amalgam" and not thing:IsOnFire() then
			local tPos = thing:GetPos()
			local entry = findNearEntry(tPos, 155)
			if entry and not isPortalInPublic(entry.roomPos, thing) then
				local reachable = THE_THING.GetReachableVentPortals(entry, 10, 2400)
				local enemy = IsValid(thing.Enemy) and thing.Enemy or nil
				local enemyPos = IsValid(enemy) and enemy:GetPos() or nil
				local chosen = nil

				if enemyPos then
					local bestDist = tPos:Distance(enemyPos) - 95
					for _, opt in ipairs(reachable) do
						local d = opt.portal.roomPos:Distance(enemyPos)
						if d < bestDist then
							bestDist = d
							chosen = opt
						end
					end
				elseif #reachable > 0 and math.Rand(0, 1) < 0.24 then
					-- Prefer close/mid-range flanking hops (1..5 hops) while patrolling
					local nearOpts = {}
					for _, opt in ipairs(reachable) do
						if opt.hops <= 5 then nearOpts[#nearOpts + 1] = opt end
					end
					if #nearOpts > 0 then chosen = nearOpts[math.random(#nearOpts)] else chosen = reachable[math.random(#reachable)] end
				end

				if chosen then
					THE_THING.StartVentCrawl(thing, entry, chosen.portal, chosen.waypoints)
				end
			end
		end
	end

	-- 2. Disguised stealth Things (out of public view at BOTH entry & exit!) AND Human NPCs escaping active Things!
	for _, npc in ipairs(ents.GetAll()) do
		if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye"
			and not npc.ThingVentCrawling and now >= (npc.ThingVentCooldown or 0)
			and not npc:IsOnFire() and not npc.IsSilentAssimilating then
			local nPos = npc:GetPos()
			local entry = findNearEntry(nPos, 145)
			if entry then
				local isDisguisedThing = THE_THING.IsInfected(npc)
				local reachable = THE_THING.GetReachableVentPortals(entry, 10, 2200)
				local chosen = nil

				if isDisguisedThing then
					if not isPortalInPublic(entry.roomPos, npc) and math.Rand(0, 1) < 0.28 then
						local cands = {}
						for _, opt in ipairs(reachable) do
							if opt.hops <= 6 and not isPortalInPublic(opt.portal.roomPos, npc) then
								cands[#cands + 1] = opt
							end
						end
						if #cands > 0 then chosen = cands[math.random(#cands)] end
					end
				else
					local threatNear = false
					for _, t in ipairs(activeThings) do
						if nPos:DistToSqr(t:GetPos()) < (420 * 420) then threatNear = true; break end
					end
					if threatNear or (THE_THING.PanickedNPCs and THE_THING.PanickedNPCs[npc]) then
						local bestScore = -1
						for _, opt in ipairs(reachable) do
							local minThingDist = 9999
							for _, t in ipairs(activeThings) do
								minThingDist = math.min(minThingDist, opt.portal.roomPos:Distance(t:GetPos()))
							end
							if minThingDist > bestScore then
								bestScore = minThingDist
								chosen = opt
							end
						end
					end
				end

				if chosen then
					THE_THING.StartVentCrawl(npc, entry, chosen.portal, chosen.waypoints)
				end
			end
		end
	end
end)

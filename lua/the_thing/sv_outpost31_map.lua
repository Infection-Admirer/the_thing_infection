-- The Thing: Outpost 31 Infection
-- Interactive map controller (active only when running gm_outpost31 v5)
-- Supports:
--   - Main Power Breaker (cutting power retracts Infirmary blast doors & strobes red emergency lights!)
--   - Infirmary Blast Seal (closes steel blast shutters over doors & windows, leaving vents open!)
--   - Boltable Dog Kennel Gate & Radio Alarm
--   - thing_outpost_room_labels toggle (hides/shows all room signs!)
--   - thing_outpost_special_features toggle (disables/hides interactive buttons, gates & optional Frozen Thing!)
--   - Pre-placed Thing-Counter Computer (Radio Room) & optional Frozen Thing (Cold Storage)

THE_THING = THE_THING or {}

local function IsOutpost31()
	return string.lower(game.GetMap() or "") == "gm_outpost31"
end

THE_THING.OutpostPowerOn = true
THE_THING.OutpostLabLocked = false
THE_THING.OutpostKennelBolted = false
THE_THING.OutpostAlarmUntil = 0
THE_THING.OutpostSpawnedSupplies = THE_THING.OutpostSpawnedSupplies or {}
THE_THING.OutpostMapComputer = nil
THE_THING.OutpostMapMonitor = nil
THE_THING.OutpostMapCameras = THE_THING.OutpostMapCameras or {}
THE_THING.OutpostMapFrozen = nil
THE_THING.OutpostGenerators = THE_THING.OutpostGenerators or {}
THE_THING.OutpostGenerator = nil
THE_THING.OutpostGeneratorDestroyed = false
THE_THING.OutpostPowerLostToBlackout = false
THE_THING.OutpostEmergStrobeOn = false

function THE_THING.GetOutpostGeneratorCounts()
	local online, total = 0, 0
	for _, g in ipairs(THE_THING.OutpostGenerators) do
		if IsValid(g) and g:GetClass() == "ent_thing_generator" then
			total = total + 1
			if not g:GetIsDestroyed() and g:GetGenHealth() > 0 then
				online = online + 1
			end
		end
	end
	return online, total
end

function THE_THING.IsGeneratorDestroyed()
	local online, total = THE_THING.GetOutpostGeneratorCounts()
	if total > 0 then
		return online <= 0
	end
	return THE_THING.OutpostGeneratorDestroyed == true
end

function THE_THING.IsAnyoneNearGenerator(gen, radius)
	if not IsValid(gen) then return false end
	radius = radius or 520
	local gPos = gen:GetPos()
	local rSq = radius * radius
	local ignorePlayers = THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers() or false

	local function inGenShed(p)
		return p.x >= -910 and p.x <= -240 and p.y >= 1648 and p.y <= 2192 and p.z >= -20 and p.z <= 180
	end

	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and not ignorePlayers and ply:Alive() then
			local pp = ply:GetPos()
			if pp:DistToSqr(gPos) <= rSq or inGenShed(pp) then
				return true
			end
		end
	end
	for _, npc in ipairs(ents.GetAll()) do
		if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye"
			and not THE_THING.IsInfected(npc) and not THE_THING.IsThingMonster(npc) then
			local np = npc:GetPos()
			if np:DistToSqr(gPos) <= rSq or inGenShed(np) then
				return true
			end
		end
	end
	return false
end

function THE_THING.FindUnattendedGenerator(fromPos, maxDist)
	if IsOutpost31() and ((THE_THING.CVars.OutpostSpecialFeatures and not THE_THING.CVars.OutpostSpecialFeatures:GetBool())) then
		return nil
	end
	maxDist = maxDist or 2600
	local maxSq = maxDist * maxDist
	local best, bestSq = nil, maxSq
	for _, g in ipairs(ents.FindByClass("ent_thing_generator")) do
		if IsValid(g) and not g:GetIsDestroyed() and g:GetGenHealth() > 0 then
			local dSq = fromPos:DistToSqr(g:GetPos())
			if dSq < bestSq and not THE_THING.IsAnyoneNearGenerator(g, 520) then
				bestSq = dSq
				best = g
			end
		end
	end
	return best
end

local function SpawnOrLinkOutpostGenerator()
	if not IsOutpost31() then return end

	local validCount = 0
	for _, g in ipairs(THE_THING.OutpostGenerators) do
		if IsValid(g) and g:GetClass() == "ent_thing_generator" then
			validCount = validCount + 1
		end
	end
	if validCount >= 2 then return end

	local westProp, eastProp = nil, nil
	for _, ent in ipairs(ents.FindByClass("prop_dynamic")) do
		if IsValid(ent) and string.lower(ent:GetModel() or "") == "models/props_vehicles/generatortrailer01.mdl" and ent:GetPos().y > 1600 then
			if ent:GetPos().x < -550 then
				westProp = ent
			else
				eastProp = ent
			end
		end
	end

	for _, oldGen in ipairs(THE_THING.OutpostGenerators) do
		if IsValid(oldGen) then
			oldGen:Remove()
		end
	end

	local gen1Pos = IsValid(westProp) and westProp:GetPos() or Vector(-780, 1940, 4)
	local gen1Ang = IsValid(westProp) and westProp:GetAngles() or Angle(0, 90, 0)
	local gen2Pos = IsValid(eastProp) and eastProp:GetPos() or Vector(-372, 1940, 4)
	local gen2Ang = IsValid(eastProp) and eastProp:GetAngles() or Angle(0, 90, 0)

	if IsValid(westProp) then westProp:Remove() end
	if IsValid(eastProp) then eastProp:Remove() end

	local function createMapGen(pos, ang, label)
		local gen = ents.Create("ent_thing_generator")
		if not IsValid(gen) then return nil end
		gen.IsOutpostMapGen = true
		gen:SetPos(pos)
		gen:SetAngles(ang)
		gen:Spawn()
		gen:Activate()
		gen:SetGenLabel(label)
		local phys = gen:GetPhysicsObject()
		if IsValid(phys) then phys:EnableMotion(false) end
		return gen
	end

	local gen1 = createMapGen(gen1Pos, gen1Ang, "GENERATOR #1")
	local gen2 = createMapGen(gen2Pos, gen2Ang, "GENERATOR #2")

	THE_THING.OutpostGenerators = {}
	if IsValid(gen1) then table.insert(THE_THING.OutpostGenerators, gen1) end
	if IsValid(gen2) then table.insert(THE_THING.OutpostGenerators, gen2) end
	THE_THING.OutpostGenerator = gen1
	THE_THING.OutpostGeneratorDestroyed = false
	THE_THING.OutpostPowerLostToBlackout = false
end

function THE_THING.OnOutpostGeneratorDestroyed(gen, attacker)
	local online, total = THE_THING.GetOutpostGeneratorCounts()
	local label = (IsValid(gen) and gen.GetGenLabel and gen:GetGenLabel() ~= "") and gen:GetGenLabel() or "GENERATOR"
	if online <= 0 then
		THE_THING.OutpostGeneratorDestroyed = true
		THE_THING.OutpostPowerLostToBlackout = true
		THE_THING.SetOutpostPower(false, true)
	else
		THE_THING.OutpostGeneratorDestroyed = false
		THE_THING.BroadcastRadio(
			string.format("[OUTPOST 31] %s DESTROYED! Backup generator holding station power (%d/%d online) — repair with a Barricade Hammer!", label, online, total),
			Color(255, 165, 65)
		)
	end
end

function THE_THING.OnOutpostGeneratorRepaired(gen, ply, wasDestroyed)
	local online, total = THE_THING.GetOutpostGeneratorCounts()
	THE_THING.OutpostGeneratorDestroyed = (online <= 0)
	local restoredPower = false
	if online > 0 and (THE_THING.OutpostPowerLostToBlackout or (wasDestroyed and not THE_THING.OutpostPowerOn)) then
		THE_THING.OutpostPowerLostToBlackout = false
		THE_THING.SetOutpostPower(true)
		restoredPower = true
	end
	return online, total, restoredPower
end

local function SpecialFeaturesEnabled()
	return (not THE_THING.CVars.OutpostSpecialFeatures) or THE_THING.CVars.OutpostSpecialFeatures:GetBool()
end

local function FrozenThingAutoSpawnEnabled()
	return (not THE_THING.CVars.OutpostSpawnFrozenThing) or THE_THING.CVars.OutpostSpawnFrozenThing:GetBool()
end

function THE_THING.ApplyOutpostFrozenThing(enabled)
	if not IsOutpost31() then return end
	if enabled and SpecialFeaturesEnabled() then
		if not IsValid(THE_THING.OutpostMapFrozen) then
			local fz = ents.Create("npc_thing_frozen")
			if IsValid(fz) then
				fz:SetPos(Vector(32, -560, -214))
				fz:SetAngles(Angle(0, 90, 0))
				fz:Spawn()
				fz:Activate()
				THE_THING.OutpostMapFrozen = fz
			end
		end
	else
		if IsValid(THE_THING.OutpostMapFrozen) then
			THE_THING.OutpostMapFrozen:Remove()
			THE_THING.OutpostMapFrozen = nil
		end
	end
end

local OUTPOST_CAMERA_SPOTS = {
	{ pos = Vector(0, -880, 152), ang = Angle(14, 90, 0), label = "MAIN HALLWAY CAM" },
	{ pos = Vector(-1190, -930, 152), ang = Angle(14, 42, 0), label = "REC ROOM CAM" },
	{ pos = Vector(-1190, 354, 152), ang = Angle(14, -42, 0), label = "MESS HALL CAM" },
	{ pos = Vector(-682, 1062, 152), ang = Angle(14, -42, 0), label = "RADIO ROOM CAM" },
	{ pos = Vector(218, -930, 152), ang = Angle(14, 42, 0), label = "INFIRMARY CAM" },
	{ pos = Vector(218, 354, 152), ang = Angle(14, -42, 0), label = "ARMORY CAM" },
	{ pos = Vector(680, 474, 152), ang = Angle(14, 138, 0), label = "DOG KENNEL CAM" },
	{ pos = Vector(1190, 1062, 152), ang = Angle(14, -135, 0), label = "SNOW-CAT BAY CAM" },
	{ pos = Vector(-280, 2144, 152), ang = Angle(14, -135, 0), label = "GENERATOR SHED CAM" },
	{ pos = Vector(-456, -740, -86), ang = Angle(14, 135, 0), label = "BASEMENT BOILERS CAM" },
}

local function SpawnCamerasEnabled()
	return (not THE_THING.CVars.OutpostSpawnCameras) or THE_THING.CVars.OutpostSpawnCameras:GetBool()
end

function THE_THING.ApplyOutpostMapCameras(enabled)
	if not IsOutpost31() then return end
	if enabled then
		for i, spot in ipairs(OUTPOST_CAMERA_SPOTS) do
			if not IsValid(THE_THING.OutpostMapCameras[i]) then
				local cam = ents.Create("ent_thing_camera")
				if IsValid(cam) then
					cam.IsOutpostMapCam = true
					cam:SetPos(spot.pos)
					cam:SetAngles(spot.ang)
					cam:Spawn()
					cam:Activate()
					cam:SetBaseOrientation(spot.ang)
					cam:SetCamLabel(spot.label)
					THE_THING.OutpostMapCameras[i] = cam
				end
			end
		end
	else
		for i, cam in pairs(THE_THING.OutpostMapCameras) do
			if IsValid(cam) and cam.IsOutpostMapCam then
				cam:Remove()
			end
			THE_THING.OutpostMapCameras[i] = nil
		end
	end
	if THE_THING.SyncMonitorCounts then
		THE_THING.SyncMonitorCounts()
	end
end

local function SyncOutpostComputers(powerOn)
	for _, comp in ipairs(ents.FindByClass("ent_thing_computer")) do
		if IsValid(comp) and comp.SetPowerOnline then
			comp:SetPowerOnline(powerOn)
		end
	end
	if THE_THING.SyncAllCameraPower then
		THE_THING.SyncAllCameraPower(powerOn)
	end
end

function THE_THING.ApplyOutpostRoomLabels(show)
	if not IsOutpost31() then return end
	for _, sign in ipairs(ents.FindByName("outpost_room_label")) do
		if IsValid(sign) then
			sign:Fire(show and "Enable" or "Disable")
		end
	end
end

local KENNEL_BOLT_BTN_POS = Vector(386, 676, 54)
local KENNEL_BOLT_STAND_POS = Vector(386, 644, 8)

function THE_THING.IsInsideKennelCage(pos)
	if not pos then return false end
	return pos.x >= 192 and pos.x <= 704 and pos.y >= 694 and pos.y <= 896 and pos.z >= 0 and pos.z <= 176
end

function THE_THING.IsThingInKennelCage()
	if not IsOutpost31() then return nil end

	for cls, _ in pairs(THE_THING.Config.ThingClasses or {}) do
		for _, t in ipairs(ents.FindByClass(cls)) do
			if IsValid(t) and t:Health() > 0
				and (not t.GetIsTransformed or t:GetIsTransformed())
				and (not t.GetIsFrozen or not t:GetIsFrozen())
				and THE_THING.IsInsideKennelCage(t:WorldSpaceCenter()) then
				return t
			end
		end
	end

	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive()
			and (ply:GetNWBool("TheThing_PlayerTransformed", false) or (THE_THING.ExposedPlayers and THE_THING.ExposedPlayers[ply]))
			and THE_THING.IsInsideKennelCage(ply:WorldSpaceCenter()) then
			return ply
		end
	end

	for ent, rec in pairs(THE_THING.InfectedNPCs or {}) do
		if IsValid(ent) and ent:Health() > 0 and rec and rec.erupting and THE_THING.IsInsideKennelCage(ent:WorldSpaceCenter()) then
			return ent
		end
	end

	return nil
end

local function MoveKennelBoltBar(bolted)
	for _, boltBar in ipairs(ents.FindByName("outpost_kennel_bolt_bar")) do
		if IsValid(boltBar) then
			boltBar.ThingAllowBoltMoveUntil = CurTime() + 0.25
			boltBar:Fire("Unlock")
			timer.Simple(0.02, function()
				if IsValid(boltBar) then
					boltBar:Fire(bolted and "Close" or "Open")
				end
			end)
			timer.Simple(0.28, function()
				if IsValid(boltBar) and CurTime() >= (boltBar.ThingAllowBoltMoveUntil or 0) then
					boltBar:Fire("Lock")
				end
			end)
		end
	end
end

function THE_THING.ApplyOutpostSpecialFeatures(enabled)
	if not IsOutpost31() then return end
	for _, btnName in ipairs({ "outpost_btn_power", "outpost_btn_lab_lock", "outpost_btn_kennel_bolt", "outpost_btn_radio_alarm" }) do
		for _, b in ipairs(ents.FindByName(btnName)) do
			if IsValid(b) then
				b:Fire(enabled and "Unlock" or "Lock")
			end
		end
		for _, p in ipairs(ents.FindByName(btnName .. "_prop")) do
			if IsValid(p) then
				p:SetNoDraw(not enabled)
			end
		end
	end

	if not enabled then
		timer.Remove("TheThing_EmergLightStrobe")
		THE_THING.OutpostPowerOn = true
		THE_THING.OutpostLabLocked = false
		THE_THING.OutpostKennelBolted = false
		for _, l in ipairs(ents.FindByName("outpost_main_lights")) do if IsValid(l) then l:Fire("TurnOn") end end
		for _, l in ipairs(ents.FindByName("outpost_emerg_lights")) do if IsValid(l) then l:Fire("TurnOff") end end
		for _, sh in ipairs(ents.FindByName("outpost_lab_blast_door")) do if IsValid(sh) then sh:Fire("Open") end end
		for _, door in ipairs(ents.FindByClass("prop_door_rotating")) do
			if IsValid(door) and string.StartWith(door:GetName() or "", "outpost_door_lab_") then
				door:Fire("Unlock")
			end
		end
		for _, gate in ipairs(ents.FindByName("outpost_kennel_gate")) do if IsValid(gate) then gate:Fire("Unlock") end end
		MoveKennelBoltBar(false)
		THE_THING.OutpostGeneratorDestroyed = false
		THE_THING.OutpostPowerLostToBlackout = false
		for _, g in ipairs(THE_THING.OutpostGenerators) do
			if IsValid(g) and g.ResetToIntact then
				g:ResetToIntact()
			end
		end
		SyncOutpostComputers(true)
	end
	THE_THING.ApplyOutpostFrozenThing(enabled and FrozenThingAutoSpawnEnabled())
end

function THE_THING.ApplyOutpostDaylight(isDay)
	if not IsOutpost31() then return end

	engine.LightStyle(0, isDay and "p" or "l")

	local tonemaps = ents.FindByName("outpost_tonemap")
	if #tonemaps == 0 then
		tonemaps = ents.FindByClass("env_tonemap_controller")
	end
	for _, tm in ipairs(tonemaps) do
		if IsValid(tm) then
			tm:Fire("SetAutoExposureMin", isDay and "0.52" or "0.48")
			tm:Fire("SetAutoExposureMax", isDay and "0.94" or "0.86")
			tm:Fire("SetBloomScale", isDay and "0.18" or "0.15")
			tm:Fire("SetTonemapRate", "0.5")
		end
	end

	for _, fog in ipairs(ents.FindByName("outpost_fog")) do
		if IsValid(fog) then
			if isDay then
				fog:Fire("SetColor", "185 202 220")
				fog:Fire("SetColorSecondary", "175 192 212")
				fog:Fire("SetStartDist", "900")
				fog:Fire("SetEndDist", "3200")
				fog:Fire("SetMaxDensity", "0.45")
			else
				fog:Fire("SetColor", "48 68 96")
				fog:Fire("SetColorSecondary", "34 50 74")
				fog:Fire("SetStartDist", "520")
				fog:Fire("SetEndDist", "2400")
				fog:Fire("SetMaxDensity", "0.68")
			end
		end
	end

	net.Start("TheThing_OutpostLighting")
		net.WriteBool(isDay)
	net.Broadcast()
end

local function SetLabBlastShutters(closed)
	for _, sh in ipairs(ents.FindByName("outpost_lab_blast_door")) do
		if IsValid(sh) then
			sh:Fire(closed and "Close" or "Open")
		end
	end
	for _, cls in ipairs({ "prop_door_rotating", "func_door" }) do
		for _, door in ipairs(ents.FindByClass(cls)) do
			if IsValid(door) and string.StartWith(door:GetName() or "", "outpost_door_lab_") then
				if closed then
					door:Fire("Close")
					door:Fire("Lock")
				else
					door:Fire("Unlock")
				end
			end
		end
	end
end

function THE_THING.SetOutpostPower(powerOn, wasDestroyed)
	if not IsOutpost31() or not SpecialFeaturesEnabled() then return end
	if powerOn and THE_THING.IsGeneratorDestroyed() then
		THE_THING.BroadcastRadio("[OUTPOST 31] Cannot restore power — ALL generators are DESTROYED! Repair at least one with a Barricade Hammer!", Color(255, 85, 70))
		for _, ply in ipairs(player.GetAll()) do
			if IsValid(ply) then ply:EmitSound("buttons/button10.wav", 70, 88, 0.8) end
		end
		return
	end
	THE_THING.OutpostPowerOn = powerOn
	if powerOn then
		THE_THING.OutpostPowerLostToBlackout = false
	end

	for _, l in ipairs(ents.FindByName("outpost_main_lights")) do
		if IsValid(l) then l:Fire(powerOn and "TurnOn" or "TurnOff") end
	end
	for _, snd in ipairs(ents.FindByName("outpost_gen_sound")) do
		if IsValid(snd) then snd:Fire(powerOn and "PlaySound" or "StopSound") end
	end
	SyncOutpostComputers(powerOn)

	if powerOn then
		timer.Remove("TheThing_EmergLightStrobe")
		THE_THING.OutpostEmergStrobeOn = false
		for _, l in ipairs(ents.FindByName("outpost_emerg_lights")) do
			if IsValid(l) then l:Fire("TurnOff") end
		end
	else
		-- Turning power OFF automatically DEACTIVATES/RETRACTS Infirmary blast doors & strobes red emergency lights!
		if THE_THING.OutpostLabLocked then
			THE_THING.OutpostLabLocked = false
			SetLabBlastShutters(false)
		end
		THE_THING.OutpostEmergStrobeOn = true
		for _, l in ipairs(ents.FindByName("outpost_emerg_lights")) do
			if IsValid(l) then l:Fire("TurnOn") end
		end
		timer.Create("TheThing_EmergLightStrobe", 0.58, 0, function()
			if not IsOutpost31() or THE_THING.OutpostPowerOn then
				timer.Remove("TheThing_EmergLightStrobe")
				return
			end
			THE_THING.OutpostEmergStrobeOn = not THE_THING.OutpostEmergStrobeOn
			for _, l in ipairs(ents.FindByName("outpost_emerg_lights")) do
				if IsValid(l) then
					l:Fire(THE_THING.OutpostEmergStrobeOn and "TurnOn" or "TurnOff")
				end
			end
		end)
	end

	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) then
			ply:EmitSound("buttons/lever7.wav", 72, powerOn and 105 or 72, 0.85)
		end
	end

	if powerOn then
		THE_THING.BroadcastRadio("[OUTPOST 31] Main generator power restored. Station & basement lighting online.", Color(120, 235, 145))
	elseif wasDestroyed then
		THE_THING.BroadcastRadio("[OUTPOST 31] ALL GENERATORS DESTROYED! Station blackout — repair a generator with a Barricade Hammer to restore power!", Color(255, 65, 55))
	else
		THE_THING.BroadcastRadio("[OUTPOST 31] MAIN GENERATOR OFFLINE! Infirmary blast doors deactivated — red emergency lights strobing!", Color(255, 75, 65))
	end
end

function THE_THING.ToggleOutpostLabLock()
	if not IsOutpost31() or not SpecialFeaturesEnabled() then return end
	if not THE_THING.OutpostPowerOn then
		THE_THING.BroadcastRadio("[OUTPOST 31] Cannot seal Infirmary — main generator power is OFFLINE!", Color(255, 95, 75))
		for _, ply in ipairs(player.GetAll()) do
			if IsValid(ply) then ply:EmitSound("buttons/button10.wav", 70, 90, 0.8) end
		end
		return
	end
	THE_THING.OutpostLabLocked = not THE_THING.OutpostLabLocked
	SetLabBlastShutters(THE_THING.OutpostLabLocked)

	if THE_THING.OutpostLabLocked then
		THE_THING.BroadcastRadio("[OUTPOST 31] Infirmary BLAST DOORS sealed (doors & windows locked; vents remain open).", Color(245, 185, 75))
	else
		THE_THING.BroadcastRadio("[OUTPOST 31] Infirmary BLAST DOORS retracted and unlocked.", Color(135, 225, 165))
	end
end

function THE_THING.ToggleOutpostKennelBolt(forceState)
	if not IsOutpost31() or not SpecialFeaturesEnabled() then return false end

	local gates = ents.FindByName("outpost_kennel_gate")
	for _, gate in ipairs(gates) do
		if IsValid(gate) and gate.ThingSmashedOpen then
			THE_THING.OutpostKennelBolted = false
			THE_THING.BroadcastRadio("[OUTPOST 31] Dog Kennel steel gate has been torn off its track — bolt mechanism destroyed!", Color(255, 85, 70))
			return false
		end
	end

	local targetState = (forceState ~= nil) and (forceState == true) or (not THE_THING.OutpostKennelBolted)
	if forceState ~= nil and THE_THING.OutpostKennelBolted == targetState then
		return true
	end

	THE_THING.OutpostKennelBolted = targetState
	local bolted = targetState

	for _, gate in ipairs(gates) do
		if IsValid(gate) then
			if bolted then
				gate:Fire("Close"); gate:Fire("Lock")
				gate:EmitSound("doors/door_metal_thin_close2.wav", 86, 82, 0.95)
			else
				gate:Fire("Unlock")
				gate:EmitSound("doors/door_latch1.wav", 84, 108, 0.95)
			end
		end
	end
	MoveKennelBoltBar(bolted)

	if bolted then
		THE_THING.BroadcastRadio("[OUTPOST 31] Dog Kennel steel cage gate BOLTED SHUT.", Color(245, 185, 75))
	else
		THE_THING.BroadcastRadio("[OUTPOST 31] Dog Kennel steel cage gate UNBOLTED.", Color(135, 225, 165))
	end
	return true
end

function THE_THING.TriggerOutpostRadioAlarm()
	if not IsOutpost31() or not SpecialFeaturesEnabled() then return end
	if CurTime() < THE_THING.OutpostAlarmUntil then return end
	THE_THING.OutpostAlarmUntil = CurTime() + 6.5

	THE_THING.BroadcastRadio("[OUTPOST 31 RADIO] MAYDAY! Biological containment breach at U.S. Outpost 31 Antarctica!", Color(255, 85, 70))
	for i = 0, 3 do
		timer.Simple(i * 1.35, function()
			if not IsOutpost31() then return end
			for _, ply in ipairs(player.GetAll()) do
				if IsValid(ply) then ply:EmitSound("ambient/alarms/klaxon1.wav", 78, 95, 0.72) end
			end
		end)
	end
end

function THE_THING.ClearOutpostSupplies()
	for i = #THE_THING.OutpostSpawnedSupplies, 1, -1 do
		local ent = THE_THING.OutpostSpawnedSupplies[i]
		if IsValid(ent) and not IsValid(ent:GetOwner()) then
			ent:Remove()
		end
		table.remove(THE_THING.OutpostSpawnedSupplies, i)
	end
end

function THE_THING.SpawnOutpostSupplies()
	if not IsOutpost31() then return end
	THE_THING.ClearOutpostSupplies()

	-- Always place the interactive Outpost 31 Bio-Scanner Computer in the Radio Room!
	if not IsValid(THE_THING.OutpostMapComputer) then
		local comp = ents.Create("ent_thing_computer")
		if IsValid(comp) then
			comp:SetPos(Vector(-488, 784, 42))
			comp:SetAngles(Angle(0, 0, 0))
			comp:Spawn()
			comp:Activate()
			THE_THING.OutpostMapComputer = comp
		end
	end

	-- Always place the CCTV Security Monitor Console in the Security / Camera Room!
	if not IsValid(THE_THING.OutpostMapMonitor) then
		local mon = ents.Create("ent_thing_camera_monitor")
		if IsValid(mon) then
			mon.IsOutpostMapMonitor = true
			mon:SetPos(Vector(448, 1060, 4))
			mon:SetAngles(Angle(0, -90, 0))
			mon:Spawn()
			mon:Activate()
			THE_THING.OutpostMapMonitor = mon
		end
	end

	if THE_THING.CVars.OutpostSpawnWeapons and not THE_THING.CVars.OutpostSpawnWeapons:GetBool() then
		return
	end

	local function spawnItem(cls, pos, ang)
		local e = ents.Create(cls)
		if not IsValid(e) then return nil end
		e:SetPos(pos); e:SetAngles(ang or Angle(0, 0, 0)); e:Spawn(); e:Activate()
		table.insert(THE_THING.OutpostSpawnedSupplies, e)
		return e
	end

	-- Infirmary / Blood-Test Lab (shifted DX=+64, DY=-64; NO Cure SWEP on map!)
	spawnItem("weapon_thing_bloodtest", Vector(544, -546, 44), Angle(0, 90, 0))
	local d1 = spawnItem("ent_thing_petridish", Vector(544, -516, 42), Angle(0, 0, 0))
	if IsValid(d1) and d1.AssignSubject then d1:AssignSubject(nil, "Infirmary Control #1", false) end
	local d2 = spawnItem("ent_thing_petridish", Vector(544, -488, 42), Angle(0, 0, 0))
	if IsValid(d2) and d2.AssignSubject then d2:AssignSubject(nil, "Infirmary Sample #2", true) end
	spawnItem("ent_thing_hazmat", Vector(384, -744, 12), Angle(0, 45, 0))
	spawnItem("weapon_thing_hazmatpatch", Vector(548, -584, 44), Angle(0, 20, 0))
	spawnItem("weapon_thing_defib", Vector(548, -622, 44), Angle(0, 90, 0))

	-- Rec Room central supply table (shifted DX=-64, DY=-64)
	spawnItem("weapon_thing_flamethrower", Vector(-704, -576, 48), Angle(0, 0, 0))
	spawnItem("weapon_thing_shotgun", Vector(-704, -632, 48), Angle(0, 20, 0))
	spawnItem("weapon_thing_revolver", Vector(-696, -668, 48), Angle(0, -35, 0))
	spawnItem("weapon_thing_molotov", Vector(-712, -548, 48), Angle(0, 0, 0))

	-- Mess Hall Kitchen Counter (shifted DX=-64, DY=0)
	spawnItem("weapon_thing_knife", Vector(-1142, 120, 48), Angle(0, 45, 0))
	spawnItem("weapon_thing_extinguisher", Vector(-1112, 120, 48), Angle(0, 0, 0))

	-- Armory Glass Display Cage (shifted DX=+64, DY=0)
	spawnItem("weapon_thing_flamethrower", Vector(504, 148, 48), Angle(0, 90, 0))
	spawnItem("weapon_thing_heavy_shotgun", Vector(504, 184, 48), Angle(0, 60, 0))
	spawnItem("weapon_thing_revolver", Vector(488, 132, 48), Angle(0, 45, 0))
	spawnItem("weapon_thing_dynamite", Vector(504, 118, 48), Angle(0, 0, 0))
	spawnItem("weapon_thing_detonator", Vector(488, 166, 48), Angle(0, 30, 0))
	spawnItem("ent_thing_fuelcan", Vector(384, 48, 16), Angle(0, 15, 0))
	spawnItem("ent_thing_fuelcan", Vector(424, 48, 16), Angle(0, -25, 0))
	spawnItem("weapon_thing_pistol", Vector(504, 212, 48), Angle(0, 15, 0))
	spawnItem("weapon_thing_ar", Vector(504, 240, 48), Angle(0, 80, 0))
	spawnItem("weapon_thing_lmg", Vector(476, 224, 48), Angle(0, 75, 0))
	spawnItem("weapon_thing_dual_pistols", Vector(468, 168, 48), Angle(0, 40, 0))
	spawnItem("weapon_thing_dual_revolvers", Vector(468, 134, 48), Angle(0, 20, 0))
	spawnItem("ent_thing_ammo_crate", Vector(356, 124, 12), Angle(0, 0, 0))
	spawnItem("ent_thing_ammo_9mm", Vector(392, 124, 16), Angle(0, 10, 0))
	spawnItem("ent_thing_ammo_357", Vector(412, 124, 16), Angle(0, -10, 0))
	spawnItem("ent_thing_ammo_12g", Vector(392, 148, 16), Angle(0, 5, 0))
	spawnItem("ent_thing_ammo_4g", Vector(412, 148, 16), Angle(0, -5, 0))
	spawnItem("ent_thing_ammo_556", Vector(392, 172, 16), Angle(0, 0, 0))
	spawnItem("ent_thing_ammo_762", Vector(412, 172, 16), Angle(0, 0, 0))
	spawnItem("ent_thing_ammo_sniper", Vector(392, 196, 16), Angle(0, 12, 0))

	-- Courtyard Watchtower Lookout Deck!
	spawnItem("weapon_thing_revolver", Vector(-556, -1416, 260), Angle(0, 35, 0))
	spawnItem("weapon_thing_sniper", Vector(-532, -1416, 260), Angle(0, 15, 0))
	spawnItem("weapon_thing_binoculars", Vector(-544, -1392, 260), Angle(0, 0, 0))

	-- Snow-Cat Maintenance Bay (shifted DX=+64, DY=+64)
	spawnItem("weapon_thing_barricade", Vector(1124, 544, 48), Angle(0, 15, 0))
	spawnItem("weapon_thing_flametrap", Vector(1124, 584, 48), Angle(0, -20, 0))
	spawnItem("weapon_thing_lasermine", Vector(1112, 564, 48), Angle(0, 0, 0))
	spawnItem("weapon_thing_extinguisher", Vector(1096, 520, 48), Angle(0, 90, 0))

	-- Basement Boiler Hall & Cold Storage Vault
	spawnItem("weapon_thing_dynamite", Vector(-580, -104, -180), Angle(0, 0, 0))
	spawnItem("weapon_thing_molotov", Vector(-556, -104, -180), Angle(0, 30, 0))
	spawnItem("ent_thing_fuelcan", Vector(-840, -616, -210), Angle(0, 15, 0))
	spawnItem("ent_thing_hazmat", Vector(140, -620, -212), Angle(0, 135, 0))

	-- Generator Shed
	spawnItem("ent_thing_fuelcan", Vector(-520, 1740, 16), Angle(0, 15, 0))
	spawnItem("ent_thing_fuelcan", Vector(-480, 1760, 16), Angle(0, -20, 0))
	spawnItem("ent_thing_fuelcan", Vector(-576, 2080, 16), Angle(0, 90, 0))

	-- MacReady's Shack
	spawnItem("weapon_thing_flamethrower", Vector(-2060, -412, 36), Angle(0, 45, 0))
	spawnItem("weapon_thing_molotov", Vector(-2040, -424, 36), Angle(0, 0, 0))
	spawnItem("ent_thing_fuelcan", Vector(-1960, -400, 16), Angle(0, 0, 0))

	-- Security / Camera Room desk
	spawnItem("weapon_thing_camera", Vector(280, 1028, 42), Angle(0, 20, 0))
end

hook.Add("AcceptInput", "TheThing_OutpostButtons", function(ent, inputName, activator, caller, value)
	if not IsOutpost31() or not IsValid(ent) then return end

	local name = ent:GetName()
	if name == "outpost_kennel_bolt_bar" then
		if (inputName == "Open" or inputName == "Close" or inputName == "Toggle" or inputName == "Use") and CurTime() > (ent.ThingAllowBoltMoveUntil or 0) then
			return true
		end
		return
	end

	if inputName ~= "Use" and inputName ~= "Press" then return end
	if not SpecialFeaturesEnabled() then return end

	local isNPC = IsValid(activator) and activator:IsNPC()
	if name == "outpost_btn_power" then
		if isNPC then return true end
		if CurTime() < (ent.NextPressTime or 0) then return end
		ent.NextPressTime = CurTime() + 1.2
		THE_THING.SetOutpostPower(not THE_THING.OutpostPowerOn)
	elseif name == "outpost_btn_lab_lock" then
		if isNPC then return true end
		if CurTime() < (ent.NextPressTime or 0) then return end
		ent.NextPressTime = CurTime() + 1.0
		THE_THING.ToggleOutpostLabLock()
	elseif name == "outpost_btn_kennel_bolt" then
		if isNPC then
			if THE_THING.OutpostKennelBolted or (THE_THING.IsInfected and THE_THING.IsInfected(activator)) or not THE_THING.IsThingInKennelCage() then
				return true
			end
			if CurTime() < (ent.NextPressTime or 0) then return true end
			ent.NextPressTime = CurTime() + 0.9
			THE_THING.ToggleOutpostKennelBolt(true)
			return
		end
		if CurTime() < (ent.NextPressTime or 0) then return end
		ent.NextPressTime = CurTime() + 0.9
		THE_THING.ToggleOutpostKennelBolt()
	elseif name == "outpost_btn_radio_alarm" then
		if isNPC then return true end
		if CurTime() < (ent.NextPressTime or 0) then return end
		ent.NextPressTime = CurTime() + 2.0
		THE_THING.TriggerOutpostRadioAlarm()
	end
end)

local function CanNPCSeeThroughKennelBars(npc, target)
	if not IsValid(npc) or not IsValid(target) or not THE_THING.HasClearSight then return false end
	local eyePos = npc:EyePos()
	local targetCenter = target:WorldSpaceCenter()
	local filter = { npc, target }
	for _, xOff in ipairs({ 0, -7, 7 }) do
		if THE_THING.HasClearSight(eyePos, targetCenter + Vector(xOff, 0, 0), filter) then
			return true
		end
	end
	return false
end

timer.Create("TheThing_NPCKennelBoltLoop", 0.65, 0, function()
	if not IsOutpost31() or not SpecialFeaturesEnabled() or THE_THING.OutpostKennelBolted then return end
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end

	local gateExists, gateSmashed = false, false
	for _, gate in ipairs(ents.FindByName("outpost_kennel_gate")) do
		if IsValid(gate) then
			gateExists = true
			if gate.ThingSmashedOpen then
				gateSmashed = true
				break
			end
		end
	end
	if not gateExists or gateSmashed then return end

	local cageThing = THE_THING.IsThingInKennelCage()
	if not IsValid(cageThing) then return end

	local bestNPC, bestDist = nil, 380
	for _, ent in ipairs(ents.FindInSphere(KENNEL_BOLT_BTN_POS, 380)) do
		if IsValid(ent) and ent:IsNPC() and ent:Health() > 0
			and ent:GetClass() ~= "npc_bullseye"
			and not (THE_THING.IsInfected and THE_THING.IsInfected(ent))
			and not (THE_THING.PanickedNPCs and THE_THING.PanickedNPCs[ent]) then
			local pos = ent:GetPos()
			if not THE_THING.IsInsideKennelCage(pos) and pos.z >= -8 and pos.z <= 160 then
				local inKennelFront = (pos.x >= 184 and pos.x <= 712 and pos.y >= 440 and pos.y < 688)
				if inKennelFront or CanNPCSeeThroughKennelBars(ent, cageThing) then
					local d = pos:Distance(KENNEL_BOLT_BTN_POS)
					if d < bestDist then
						bestDist = d
						bestNPC = ent
					end
				end
			end
		end
	end

	if not IsValid(bestNPC) then return end

	local pos = bestNPC:GetPos()
	local flatDist = math.sqrt((pos.x - KENNEL_BOLT_BTN_POS.x) ^ 2 + (pos.y - KENNEL_BOLT_BTN_POS.y) ^ 2)
	if flatDist <= 96 then
		local lookDir = KENNEL_BOLT_BTN_POS - pos
		lookDir.z = 0
		if lookDir:LengthSqr() > 1 then
			local yaw = lookDir:Angle().y
			bestNPC:SetAngles(Angle(0, yaw, 0))
			if bestNPC.SetIdealYawAndUpdate then bestNPC:SetIdealYawAndUpdate(yaw) end
		end
		local cls = string.lower(bestNPC:GetClass() or "")
		local isCombine = (cls == "npc_combine_s" or cls == "npc_metropolice" or string.find(cls, "combine", 1, true) ~= nil)
		bestNPC:EmitSound(isCombine and "npc/combine_soldier/vo/contained.wav" or "vo/npc/male01/gotone01.wav", 84, math.random(95, 106), 0.92)
		THE_THING.ToggleOutpostKennelBolt(true)
	elseif CurTime() >= (bestNPC.NextKennelBoltMove or 0) and bestNPC.SetLastPosition and bestNPC.SetSchedule then
		bestNPC.NextKennelBoltMove = CurTime() + 1.2
		bestNPC:SetLastPosition(KENNEL_BOLT_STAND_POS)
		bestNPC:SetSchedule(SCHED_FORCED_GO_RUN)
	end
end)

cvars.AddChangeCallback("thing_outpost_daylight", function(_, _, newVal)
	THE_THING.ApplyOutpostDaylight(tonumber(newVal) == 1)
end, "TheThing_OutpostDaylightSync")

cvars.AddChangeCallback("thing_outpost_spawn_weapons", function(_, _, newVal)
	if tonumber(newVal) == 1 then THE_THING.SpawnOutpostSupplies() else THE_THING.ClearOutpostSupplies() end
end, "TheThing_OutpostSpawnWeaponsSync")

cvars.AddChangeCallback("thing_outpost_room_labels", function(_, _, newVal)
	THE_THING.ApplyOutpostRoomLabels(tonumber(newVal) == 1)
end, "TheThing_OutpostRoomLabelsSync")

cvars.AddChangeCallback("thing_outpost_special_features", function(_, _, newVal)
	THE_THING.ApplyOutpostSpecialFeatures(tonumber(newVal) == 1)
end, "TheThing_OutpostSpecialFeaturesSync")

cvars.AddChangeCallback("thing_outpost_spawn_frozen", function(_, _, newVal)
	THE_THING.ApplyOutpostFrozenThing(tonumber(newVal) == 1)
end, "TheThing_OutpostSpawnFrozenSync")

cvars.AddChangeCallback("thing_outpost_spawn_cameras", function(_, _, newVal)
	THE_THING.ApplyOutpostMapCameras(tonumber(newVal) == 1)
end, "TheThing_OutpostSpawnCamerasSync")

local function InitOutpost31State()
	if not IsOutpost31() then return end
	timer.Remove("TheThing_EmergLightStrobe")
	THE_THING.OutpostPowerOn = true
	THE_THING.OutpostLabLocked = false
	THE_THING.OutpostKennelBolted = false
	-- Start Kennel bolt retracted & Infirmary blast shutters OPEN!
	MoveKennelBoltBar(false)
	-- Keep one native HL2 hardware=2 leaf and suppress the bodygroup handle on the 5 mirrored-hardware leaves
	local flippedDoorLeaves = {
		outpost_door_main_a = true,
		outpost_door_rear_b = true,
		outpost_door_bay_ext_a = true,
		outpost_door_lab_main_b = true,
		outpost_door_gen_a = true,
	}
	local nativeDoorLeaves = {
		outpost_door_main_b = true,
		outpost_door_rear_a = true,
		outpost_door_bay_ext_b = true,
		outpost_door_lab_main_a = true,
		outpost_door_gen_b = true,
	}
	for _, door in ipairs(ents.FindByClass("prop_door_rotating")) do
		if IsValid(door) then
			local nm = door:GetName() or ""
			if flippedDoorLeaves[nm] then
				door:SetBodygroup(1, 0)
			elseif nativeDoorLeaves[nm] then
				door:SetBodygroup(1, 2)
			end
		end
	end
	SetLabBlastShutters(false)
	SpawnOrLinkOutpostGenerator()
	-- Ensure every map-placed prop_physics has gravity and motion enabled
	for _, prop in ipairs(ents.FindByClass("prop_physics")) do
		if IsValid(prop) and prop:CreatedByMap() then
			local phys = prop:GetPhysicsObject()
			if IsValid(phys) then
				phys:EnableGravity(true)
				phys:EnableMotion(true)
			end
		end
	end
	THE_THING.SpawnOutpostSupplies()
	THE_THING.ApplyOutpostMapCameras(SpawnCamerasEnabled())
	SyncOutpostComputers(THE_THING.OutpostPowerOn ~= false)
	THE_THING.ApplyOutpostDaylight(THE_THING.CVars.OutpostDaylight:GetBool())
	THE_THING.ApplyOutpostRoomLabels((not THE_THING.CVars.OutpostRoomLabels) or THE_THING.CVars.OutpostRoomLabels:GetBool())
	THE_THING.ApplyOutpostSpecialFeatures(SpecialFeaturesEnabled())
end

hook.Add("PhysgunPickup", "TheThing_ProtectOutpostMapFixtures", function(ply, ent)
	if IsOutpost31() and IsValid(ent) and ent:GetClass() == "prop_dynamic" and ent:CreatedByMap() then
		return false
	end
end)

hook.Add("InitPostEntity", "TheThing_InitOutpost31", function()
	if not IsOutpost31() then return end
	timer.Simple(0.4, InitOutpost31State)
end)

hook.Add("PostCleanupMap", "TheThing_CleanupOutpost31", function()
	if not IsOutpost31() then return end
	THE_THING.OutpostMapComputer = nil
	THE_THING.OutpostMapMonitor = nil
	THE_THING.OutpostMapCameras = {}
	THE_THING.OutpostMapFrozen = nil
	THE_THING.OutpostGenerators = {}
	THE_THING.OutpostGenerator = nil
	THE_THING.OutpostGeneratorDestroyed = false
	THE_THING.OutpostPowerLostToBlackout = false
	timer.Simple(0.25, InitOutpost31State)
end)

-- The Thing: Outpost 31 Infection
-- Server-authoritative NPC & Player Infection Manager

THE_THING = THE_THING or {}

THE_THING.InfectedNPCs = THE_THING.InfectedNPCs or {}
THE_THING.InfectedPlayers = THE_THING.InfectedPlayers or {}
THE_THING.DelayedInfections = THE_THING.DelayedInfections or {}
THE_THING.FluidSlowed = THE_THING.FluidSlowed or {}
THE_THING.PlayDeadThings = THE_THING.PlayDeadThings or {}
THE_THING.PlayerDisguiseFaction = THE_THING.PlayerDisguiseFaction or {}
THE_THING.PlayerFactions = THE_THING.PlayerFactions or {} -- [ply] = "rebel" | "combine" | "neutral"
THE_THING.SubjectNames = THE_THING.SubjectNames or {}
THE_THING.NextSubjectNum = THE_THING.NextSubjectNum or 1

local REBEL_NPC_CLASSES = {
	["npc_citizen"] = true,
	["npc_alyx"] = true,
	["npc_barney"] = true,
	["npc_kleiner"] = true,
	["npc_eli"] = true,
	["npc_monk"] = true,
	["npc_mossman"] = true,
	["npc_odessa"] = true,
	["npc_vortigaunt"] = true,
}

function THE_THING.GetPlayerFaction(ply)
	if not IsValid(ply) or not ply:IsPlayer() then return "rebel" end
	return THE_THING.PlayerFactions[ply] or "rebel"
end

function THE_THING.SetPlayerFaction(ply, faction)
	if not IsValid(ply) or not ply:IsPlayer() then return end
	faction = string.lower(tostring(faction or "rebel"))
	if faction ~= "combine" and faction ~= "neutral" then faction = "rebel" end
	THE_THING.PlayerFactions[ply] = faction
	THE_THING.ApplyPlayerFactionRelationships(ply)
	local label = (faction == "combine" and "COMBINE") or (faction == "neutral" and "NEUTRAL") or "RESISTANCE (REBELS)"
	if THE_THING.NotifyPlayer then
		THE_THING.NotifyPlayer(ply, "[FACTION] Switched faction allegiance to " .. label .. ".")
	else
		ply:ChatPrint("[FACTION] Switched faction allegiance to " .. label .. ".")
	end
end

concommand.Add("thing_set_faction", function(ply, cmd, args)
	if not IsValid(ply) then return end
	THE_THING.SetPlayerFaction(ply, args[1] or "rebel")
end)

-- Preserve Garry's Mod Sandbox Undo (Z) & Cleanup ownership whenever a proxy NPC spawns its real NPC
-- OR when an infected NPC erupts, re-disguises, plays dead, or evolves into another entity!
function THE_THING.TransferUndoOwnership(oldEnt, newEnt)
	if not SERVER or not IsValid(oldEnt) or not IsValid(newEnt) then return end
	if undo and undo.ReplaceEntity then
		undo.ReplaceEntity(oldEnt, newEnt)
	end
	if cleanup and cleanup.ReplaceEntity then
		cleanup.ReplaceEntity(oldEnt, newEnt)
	end
	if oldEnt.GetCreator and newEnt.SetCreator and IsValid(oldEnt:GetCreator()) then
		newEnt:SetCreator(oldEnt:GetCreator())
	end
end

local COMBINE_NPC_CLASSES = {
	["npc_combine_s"] = true,
	["npc_metropolice"] = true,
	["npc_hunter"] = true,
	["npc_stalker"] = true,
	["npc_turret_floor"] = true,
	["npc_manhack"] = true,
}

-- Detect faction from a copied model path so Combine don't shoot a Combine-disguised Thing player
function THE_THING.DetectModelFaction(mdl)
	if not isstring(mdl) or mdl == "" then return nil end
	local low = string.lower(string.gsub(mdl, "\\", "/"))
	if string.find(low, "combine", 1, true) or string.find(low, "police", 1, true) or string.find(low, "metrocop", 1, true) or string.find(low, "breen", 1, true) or string.find(low, "prison", 1, true) then
		return "combine"
	end
	if string.find(low, "humans/group", 1, true) or string.find(low, "player/group", 1, true) or string.find(low, "alyx", 1, true) or string.find(low, "barney", 1, true) then
		return "rebel"
	end
	return nil
end

function THE_THING.ApplyPlayerFactionRelationships(ply)
	if not IsValid(ply) or not ply:IsPlayer() then return end
	local baseFaction = THE_THING.GetPlayerFaction(ply)
	local disguiseFaction = THE_THING.PlayerDisguiseFaction[ply]
	local isTransformed = ply:GetNWBool("TheThing_PlayerTransformed", false)
	local effectiveFaction = (disguiseFaction and not isTransformed) and disguiseFaction or baseFaction

	local friendlyCombine = (not isTransformed) and (effectiveFaction == "combine" or effectiveFaction == "neutral" or THE_THING.TruceActive)
	local friendlyRebel = (not isTransformed) and (effectiveFaction == "rebel" or effectiveFaction == "neutral" or THE_THING.TruceActive)

	for _, npc in ipairs(ents.GetAll()) do
		if IsValid(npc) and npc:IsNPC() and npc.AddEntityRelationship and npc:GetClass() ~= "npc_bullseye" then
			-- CRITICAL: Any NPC who witnessed this player shift disguise or confirmed them hostile NEVER forgets!
			if THE_THING.IsPlayerExposedToNPC and THE_THING.IsPlayerExposedToNPC(npc, ply) then
				npc:AddEntityRelationship(ply, D_HT, 99)
				continue
			end
			local tRec = THE_THING.Trust and THE_THING.Trust[npc] and THE_THING.Trust[npc][ply]
			if tRec and (tRec.confirmedHostile or (tRec.score or 50) < 15) then
				npc:AddEntityRelationship(ply, D_HT, 99)
				continue
			end

			local cls = npc:GetClass()
			if COMBINE_NPC_CLASSES[cls] then
				if friendlyCombine then
					npc:AddEntityRelationship(ply, D_LI, 99)
					if npc.ClearEnemyMemory then
						npc:ClearEnemyMemory(ply)
					end
					if npc.GetEnemy and npc:GetEnemy() == ply then
						if npc.SetEnemy then npc:SetEnemy(NULL) end
						if npc.SetNPCState and npc:GetNPCState() == NPC_STATE_COMBAT then
							npc:SetNPCState(NPC_STATE_ALERT)
						end
						if npc.SetSchedule then npc:SetSchedule(SCHED_IDLE_STAND) end
					end
				else
					npc:AddEntityRelationship(ply, D_HT, 99)
				end
			elseif REBEL_NPC_CLASSES[cls] then
				if friendlyRebel then
					npc:AddEntityRelationship(ply, D_LI, 99)
					if npc.ClearEnemyMemory then
						npc:ClearEnemyMemory(ply)
					end
					if npc.GetEnemy and npc:GetEnemy() == ply then
						if npc.SetEnemy then npc:SetEnemy(NULL) end
						if npc.SetNPCState and npc:GetNPCState() == NPC_STATE_COMBAT then
							npc:SetNPCState(NPC_STATE_ALERT)
						end
						if npc.SetSchedule then npc:SetSchedule(SCHED_IDLE_STAND) end
					end
				else
					npc:AddEntityRelationship(ply, D_HT, 99)
				end
			end
		end
	end
end

function THE_THING.SetPlayerDisguiseFaction(ply, faction)
	if not IsValid(ply) or not ply:IsPlayer() then return end
	THE_THING.PlayerDisguiseFaction[ply] = faction
	THE_THING.ApplyPlayerFactionRelationships(ply)
end

function THE_THING.BlowPlayerCover(ply, reason)
	if not IsValid(ply) or not ply:IsPlayer() then return end
	if THE_THING.PlayerDisguiseFaction[ply] ~= nil then
		THE_THING.PlayerDisguiseFaction[ply] = nil
		THE_THING.ApplyPlayerFactionRelationships(ply)
		if reason and reason ~= "" then
			ply:ChatPrint("[THE THING] " .. reason)
		end
	end
end

-- Make uninfected NPCs who witness a transformation or active Thing retaliate (armed) or panic & alert allies (unarmed)
function THE_THING.AlertWitnessesToThing(threatEnt, radius)
	if not IsValid(threatEnt) then return 0 end
	if threatEnt.GetIsFrozen and threatEnt:GetIsFrozen() then return 0 end
	radius = radius or 1100
	local threatPos = threatEnt:WorldSpaceCenter()
	local targetForNPC = (IsValid(threatEnt.NPCTargetBullseye) and threatEnt.NPCTargetBullseye) or threatEnt
	local alerted = 0
	local panickedPositions = {}

	local function engageNPC(npc, hasDirectSight)
		if not IsValid(npc) or not npc.AddEntityRelationship then return end
		if targetForNPC ~= threatEnt then
			-- CRITICAL: Keep threatEnt (Lua NextBot) D_NU so Valve C++ BestEnemy() NEVER steals m_hEnemy
			-- away from npc_bullseye (which would lock npc_citizen in SCHED_COMBAT_FACE / SCHED_WAKE_ANGRY forever)!
			npc:AddEntityRelationship(threatEnt, D_NU, 99)
			npc:AddEntityRelationship(targetForNPC, D_HT, 99)
			if targetForNPC.AddEntityRelationship then
				targetForNPC:AddEntityRelationship(npc, D_HT, 99)
			end
		else
			npc:AddEntityRelationship(threatEnt, D_HT, 99)
		end

		local curEnemy = npc.GetEnemy and npc:GetEnemy() or nil
		local alreadyTargetingBullseye = (curEnemy == targetForNPC)

		if npc.SetNPCState and npc:GetNPCState() ~= NPC_STATE_COMBAT then
			npc:SetNPCState(NPC_STATE_COMBAT)
		end
		if npc.UpdateEnemyMemory then
			npc:UpdateEnemyMemory(targetForNPC, targetForNPC:GetPos())
		end
		if (not IsValid(curEnemy) or curEnemy == threatEnt) and npc.SetEnemy then
			npc:SetEnemy(targetForNPC)
		end

		-- Only break out of idle/wander/forced-go/wake-angry schedules (never interrupt active SCHED_RANGE_ATTACK1!)
		if npc.GetCurrentSchedule and npc.SetSchedule then
			local sched = npc:GetCurrentSchedule()
			if sched == SCHED_IDLE_STAND or sched == SCHED_IDLE_WANDER or sched == SCHED_ALERT_STAND
				or sched == SCHED_FORCED_GO or sched == SCHED_FORCED_GO_RUN or sched == SCHED_WAKE_ANGRY then
				if hasDirectSight then
					npc:SetSchedule(SCHED_RANGE_ATTACK1)
				else
					npc:SetSchedule(SCHED_ESTABLISH_LINE_OF_FIRE)
				end
			elseif not alreadyTargetingBullseye and sched == SCHED_COMBAT_FACE and hasDirectSight then
				npc:SetSchedule(SCHED_RANGE_ATTACK1)
			end
		end
	end

	for _, npc in ipairs(ents.FindInSphere(threatPos, radius)) do
		if IsValid(npc) and npc ~= threatEnt and npc ~= targetForNPC and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye" then
			if THE_THING.IsInfected(npc) then
				-- Hidden disguised Things stay friendly to their own kind's bullseye
				if npc.AddEntityRelationship and targetForNPC ~= threatEnt then
					npc:AddEntityRelationship(targetForNPC, D_LI, 99)
				end
			elseif not THE_THING.IsThingMonster(npc) and npc.AddEntityRelationship then
				local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(npc:EyePos(), targetForNPC:GetPos(), { npc, threatEnt, targetForNPC })
				if not canSee then
					-- Fallback opaque check so one citizen standing in front doesn't blind teammates behind them
					local trOp = util.TraceLine({
						start = npc:EyePos(),
						endpos = targetForNPC:GetPos(),
						filter = { npc, threatEnt, targetForNPC },
						mask = MASK_OPAQUE,
					})
					canSee = not trOp.Hit
				end
				if canSee then
					local hasWeapon = IsValid(npc:GetActiveWeapon()) or (THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(npc)) or COMBINE_NPC_CLASSES[npc:GetClass()]
					if hasWeapon then
						engageNPC(npc, true)
						alerted = alerted + 1
					else
						-- Unarmed citizens panic-flee and call nearby armed guards!
						if targetForNPC ~= threatEnt then
							npc:AddEntityRelationship(threatEnt, D_NU, 99)
							npc:AddEntityRelationship(targetForNPC, D_FR, 99)
						else
							npc:AddEntityRelationship(threatEnt, D_FR, 99)
						end
						if npc.UpdateEnemyMemory then
							npc:UpdateEnemyMemory(targetForNPC, targetForNPC:GetPos())
						end
						table.insert(panickedPositions, npc:GetPos())
					end
				end
			end
		end
	end

	-- Panicked unarmed witnesses alert nearby armed NPCs within 560 units
	for _, pPos in ipairs(panickedPositions) do
		for _, ally in ipairs(ents.FindInSphere(pPos, 560)) do
			if IsValid(ally) and ally:IsNPC() and ally:Health() > 0 and ally:GetClass() ~= "npc_bullseye" and not THE_THING.IsInfected(ally) and not THE_THING.IsThingMonster(ally) then
				if (IsValid(ally:GetActiveWeapon()) or COMBINE_NPC_CLASSES[ally:GetClass()]) and ally.AddEntityRelationship then
					engageNPC(ally, false)
					alerted = alerted + 1
				end
			end
		end
	end

	return alerted
end

-- Clean display name for Blood Test Petri Dishes & Admin ESP
function THE_THING.GetSubjectName(ent)
	if not IsValid(ent) then return "Unknown" end
	if ent:IsPlayer() then
		return ent:Nick()
	end

	if THE_THING.SubjectNames[ent] then
		return THE_THING.SubjectNames[ent]
	end

	local cls = ent:GetClass()
	local label = "Subject"
	if cls == "npc_citizen" then label = "Citizen"
	elseif cls == "npc_combine_s" then label = "Combine"
	elseif cls == "npc_metropolice" then label = "Metrocop"
	elseif cls == "npc_alyx" then label = "Alyx"
	elseif cls == "npc_barney" then label = "Barney"
	elseif cls == "npc_kleiner" then label = "Kleiner"
	elseif cls == "npc_eli" then label = "Eli"
	elseif cls == "npc_monk" then label = "Grigori"
	elseif cls == "npc_breen" then label = "Breen"
	elseif cls == "npc_mossman" then label = "Mossman"
	elseif cls == "npc_gman" then label = "G-Man"
	elseif cls == "npc_vortigaunt" then label = "Vortigaunt"
	elseif cls == "npc_thing_husky" then label = "Husky"
	elseif THE_THING.IsThingMonster(ent) then label = "Specimen"
	else
		label = string.gsub(cls, "^npc_", "")
		label = string.upper(string.sub(label, 1, 1)) .. string.sub(label, 2)
	end

	local name = string.format("%s #%02d", label, THE_THING.NextSubjectNum)
	THE_THING.NextSubjectNum = THE_THING.NextSubjectNum + 1
	THE_THING.SubjectNames[ent] = name
	return name
end

function THE_THING.CountActiveThings()
	local count = 0
	for cls, _ in pairs(THE_THING.Config.ThingClasses) do
		count = count + #ents.FindByClass(cls)
	end
	return count
end

function THE_THING.IsInfected(ent)
	if not IsValid(ent) then return false end
	if THE_THING.IsThingMonster(ent) then return true end
	if ent:IsPlayer() then
		if THE_THING.InfectedPlayers[ent] ~= nil then return true end
		if ent:GetNWBool("TheThing_PlayerTransformed", false) then return true end
		local wep = ent:GetActiveWeapon()
		if IsValid(wep) and wep:GetClass() == "weapon_thing_player" then return true end
		return false
	end
	return THE_THING.InfectedNPCs[ent] ~= nil
end

-- Convert GMod playermodels (models/player/...) into NPC-rigged counterparts (models/humans/...)
-- so native npc_citizen clones never T-pose in sequence 0 ("ragdoll").
local SPECIAL_PLAYER_TO_NPC = {
	["alyx.mdl"] = "models/alyx.mdl",
	["barney.mdl"] = "models/barney.mdl",
	["kleiner.mdl"] = "models/kleiner.mdl",
	["eli.mdl"] = "models/eli.mdl",
	["monk.mdl"] = "models/monk.mdl",
	["breen.mdl"] = "models/breen.mdl",
	["mossman.mdl"] = "models/mossman.mdl",
	["gman_high.mdl"] = "models/gman_high.mdl",
	["odessa.mdl"] = "models/odessa.mdl",
	["police.mdl"] = "models/police.mdl",
	["combine_soldier.mdl"] = "models/combine_soldier.mdl",
	["combine_super_soldier.mdl"] = "models/combine_super_soldier.mdl",
}

function THE_THING.CaptureBodygroups(ent)
	local bgs = {}
	if not IsValid(ent) or not ent.GetNumBodyGroups then return bgs end
	local count = ent:GetNumBodyGroups() or 0
	for i = 0, count - 1 do
		bgs[i] = ent:GetBodygroup(i) or 0
	end
	return bgs
end

function THE_THING.ApplyBodygroups(ent, bgs)
	if not IsValid(ent) or not istable(bgs) or not ent.SetBodygroup then return end
	for idx, val in pairs(bgs) do
		ent:SetBodygroup(idx, val)
	end
end

function THE_THING.ResolveNPCModel(mdl)
	if not isstring(mdl) or mdl == "" then
		return THE_THING.RandomFrom(THE_THING.Config.Models.ImitationPresets)
	end

	local lower = string.lower(string.gsub(mdl, "\\", "/"))

	-- Never allow a disguised human npc_citizen Imitation to wear a Thing monster, Husky, or non-human model!
	if string.StartWith(lower, "models/the_thing/")
		or string.StartWith(lower, "models/zombie/")
		or string.StartWith(lower, "models/headcrab")
		or string.StartWith(lower, "models/antlion")
		or string.StartWith(lower, "models/gibs/") then
		return THE_THING.RandomFrom(THE_THING.Config.Models.ImitationPresets)
	end

	if string.StartWith(lower, "models/player/") then
		local mapped = string.gsub(lower, "^models/player/", "models/humans/")
		if util.IsValidModel(mapped) then
			return mapped
		end

		local base = string.GetFileFromFilename(lower)
		if SPECIAL_PLAYER_TO_NPC[base] and util.IsValidModel(SPECIAL_PLAYER_TO_NPC[base]) then
			return SPECIAL_PLAYER_TO_NPC[base]
		end

		return THE_THING.RandomFrom(THE_THING.Config.Models.ImitationPresets)
	end

	if util.IsValidModel(mdl) then
		return mdl
	end

	return THE_THING.RandomFrom(THE_THING.Config.Models.ImitationPresets)
end

function THE_THING.GetInfectionData(ent)
	if not IsValid(ent) then return nil end
	if ent:IsPlayer() then
		return THE_THING.InfectedPlayers[ent]
	end
	return THE_THING.InfectedNPCs[ent]
end

function THE_THING.NotifyPlayer(ply, text)
	if not IsValid(ply) or not ply:IsPlayer() then return end
	if THE_THING.CVars and THE_THING.CVars.HideChatEvents and THE_THING.CVars.HideChatEvents:GetBool() then return end
	ply:ChatPrint(text)
end

function THE_THING.BroadcastRadio(text, color)
	if THE_THING.CVars and THE_THING.CVars.HideChatEvents and THE_THING.CVars.HideChatEvents:GetBool() then return end
	net.Start("TheThing_RadioNotice")
		net.WriteString(text)
		net.WriteColor(color or Color(235, 185, 90))
	net.Broadcast()
end

function THE_THING.ShouldIgnorePlayers()
	local cv = GetConVar("ai_ignoreplayers")
	return cv and cv:GetBool() or false
end

-- Check how many third-party uninfected NPCs/players have clear sightline to an assimilation
function THE_THING.CountWitnesses(actor, victim, radius)
	radius = radius or THE_THING.CVars.WitnessRadius:GetFloat()
	local checkPos = IsValid(actor) and actor:WorldSpaceCenter() or vector_origin
	if IsValid(victim) then
		checkPos = (checkPos + victim:WorldSpaceCenter()) * 0.5
	end

	local ignorePlayers = THE_THING.ShouldIgnorePlayers()
	local witnesses = 0
	local nearby = ents.FindInSphere(checkPos, radius)
	for _, ent in ipairs(nearby) do
		if ent ~= actor and ent ~= victim and IsValid(ent) then
			local isPotentialWitness = false
			if ent:IsPlayer() and not ignorePlayers and ent:Alive() and not THE_THING.IsInfected(ent) then
				isPotentialWitness = true
			elseif ent:IsNPC() and ent:Health() > 0 and THE_THING.CanInfectNPC(ent) and not THE_THING.IsInfected(ent) then
				isPotentialWitness = true
			end

			if isPotentialWitness then
				local eyePos = ent:EyePos()
				local toSpot = (checkPos - eyePos):GetNormalized()
				local aimDot = ent:GetAimVector():Dot(toSpot)

				-- Players always spot nearby action in a wide FOV; NPCs within their forward cone or very close
				local closeEnough = eyePos:DistToSqr(checkPos) < (140 * 140)
				if aimDot > 0.1 or closeEnough then
					local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(eyePos, checkPos, { ent, actor, victim })
					if canSee then
						witnesses = witnesses + 1
					end
				end
			end
		end
	end

	return witnesses
end

-- Helper to spawn dramatic fleshy gore burst
function THE_THING.SpawnBloodBurst(pos, count, scale)
	count = count or 6
	scale = scale or 1
	for i = 1, count do
		local ed = EffectData()
		ed:SetOrigin(pos + VectorRand() * (14 * scale))
		ed:SetScale(scale)
		util.Effect("BloodImpact", ed, true, true)
	end
	util.Decal("Blood", pos + Vector(0, 0, 12), pos - Vector(0, 0, 64))
end

-- Secretly infect an existing native NPC in-place (preserving AI, animations, weapons)
function THE_THING.InfectNPC(ent, infector, silent, customName, bypassHazmat)
	if not IsValid(ent) or not THE_THING.CanInfectNPC(ent) then return false end
	if THE_THING.InfectedNPCs[ent] then return false end

	-- Authoritative HL2 Hazmat Suit protection gate (cannot be bypassed by any Thing or stealth Imitation!)
	if not bypassHazmat and IsValid(infector) and infector ~= ent and THE_THING.HasHazmat and THE_THING.HasHazmat(ent) then
		if infector.ThingVariant == "spiderhead" or infector.ThingVariant == "bloodcrawler" then
			return false
		end
		if THE_THING.GetHazmatSeal and THE_THING.GetHazmatSeal(ent) > 40 then
			return false
		end
	end

	if customName and customName ~= "" then
		THE_THING.SubjectNames[ent] = customName
	end

	local bodygroups = {}
	for i = 0, (ent:GetNumBodyGroups() or 0) - 1 do
		bodygroups[i] = ent:GetBodygroup(i)
	end

	local cooldown = THE_THING.CVars.InfectionCooldown:GetFloat()
	if THE_THING.ClearedSubjects then
		THE_THING.ClearedSubjects[ent] = nil
	end
	THE_THING.InfectedNPCs[ent] = {
		subjectName = THE_THING.GetSubjectName(ent),
		model = ent:GetModel(),
		skin = ent:GetSkin() or 0,
		bodygroups = bodygroups,
		color = ent:GetColor(),
		biomass = 0,
		infectedAt = CurTime(),
		nextAssimilate = CurTime() + math.Rand(cooldown * 0.5, cooldown),
		erupting = false,
	}

	if not silent then
		THE_THING.SpawnBloodBurst(ent:WorldSpaceCenter(), 3, 0.8)
		local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.AssimilateQuiet)
		if snd then
			ent:EmitSound(snd, 62, math.random(85, 105), 0.75)
		end
	end

	-- Aggressive Outbreak mode skips stealth disguise after a brief convulsion
	if THE_THING.CVars.AggressiveMode:GetBool() then
		timer.Simple(math.Rand(0.8, 1.8), function()
			if IsValid(ent) and THE_THING.InfectedNPCs[ent] then
				THE_THING.EruptEntity(ent, infector)
			end
		end)
	end

	return true
end

-- Secretly infect a player (unlocks Playable Thing SWEP & makes them fail Blood Tests)
function THE_THING.InfectPlayer(ply, infector, silent, bypassHazmat)
	if not IsValid(ply) or not ply:IsPlayer() or not ply:Alive() then return false end
	if THE_THING.InfectedPlayers[ply] then return false end

	-- Authoritative HL2 Hazmat Suit protection gate (100% blocks Spider-Head, Blood Crawler, and ANY infection while Bio-Seal > 40%!)
	if not bypassHazmat and infector ~= ply and THE_THING.HasHazmat and THE_THING.HasHazmat(ply) then
		if IsValid(infector) and (infector.ThingVariant == "spiderhead" or infector.ThingVariant == "bloodcrawler") then
			return false
		end
		if THE_THING.GetHazmatSeal and THE_THING.GetHazmatSeal(ply) > 40 then
			return false
		end
	end

	if THE_THING.ClearedSubjects then
		THE_THING.ClearedSubjects[ply] = nil
	end
	THE_THING.InfectedPlayers[ply] = {
		biomass = 0,
		infectedAt = CurTime(),
		transformed = false,
		origModel = ply:GetModel(),
		origColor = ply:GetPlayerColor(),
	}

	if not ply:HasWeapon("weapon_thing_player") then
		ply:Give("weapon_thing_player")
	end

	net.Start("TheThing_PlayerStatus")
		net.WriteBool(true)
		net.WriteBool(false) -- not transformed yet
		net.WriteUInt(0, 8)
		net.WriteString(silent and "" or "ASSIMILATED — You are now The Thing. Stay hidden or transform with the Thing SWEP.")
	net.Send(ply)

	if not silent then
		local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.AssimilateQuiet)
		if snd then
			ply:EmitSound(snd, 55, 85, 0.7)
		end
	end

	return true
end

-- Undetectable Delayed Infection: incubates silently for 20-45s and reads CLEAN on Blood Tests until the timer expires!
function THE_THING.IsIncubating(ent)
	if not IsValid(ent) then return false end
	return THE_THING.DelayedInfections[ent] ~= nil
end

function THE_THING.ApplyDelayedInfection(target, infector, source)
	if not SERVER or not IsValid(target) then return false end
	if THE_THING.IsInfected(target) or THE_THING.DelayedInfections[target] then return false end
	if target:IsPlayer() and (not target:Alive() or not THE_THING.CVars.PlayerInfection:GetBool()) then return false end
	if not target:IsPlayer() and not THE_THING.CanInfectNPC(target) then return false end

	-- Respect HL2 Hazmat Suit immunity & Bio-Seal
	if THE_THING.HasHazmat and THE_THING.HasHazmat(target) then
		if source == "bloodcrawler" or source == "spiderhead" then return false end
		if THE_THING.GetHazmatSeal and THE_THING.GetHazmatSeal(target) > 40 then return false end
	end

	local minD = THE_THING.CVars.DelayedInfectionMin and THE_THING.CVars.DelayedInfectionMin:GetFloat() or 20
	local maxD = THE_THING.CVars.DelayedInfectionMax and THE_THING.CVars.DelayedInfectionMax:GetFloat() or 45
	if maxD < minD then maxD = minD end

	THE_THING.DelayedInfections[target] = {
		infectAt = CurTime() + math.Rand(minD, maxD),
		infector = IsValid(infector) and infector or nil,
		source = source or "claw",
	}
	return true
end

-- Apply Infection Fluid -15% movement speed slow cleanly to Players & NPCs
function THE_THING.ApplyInfectionFluidSlow(ent, duration)
	if not SERVER or not IsValid(ent) then return end
	duration = duration or 4.5
	local endTime = CurTime() + duration

	local rec = THE_THING.FluidSlowed[ent]
	if ent:IsPlayer() and ent:Alive() then
		if not rec then
			rec = {
				origWalk = ent:GetWalkSpeed(),
				origRun = ent:GetRunSpeed(),
				endTime = endTime,
			}
			THE_THING.FluidSlowed[ent] = rec
			ent:SetWalkSpeed(math.max(60, math.Round(rec.origWalk * 0.85)))
			ent:SetRunSpeed(math.max(100, math.Round(rec.origRun * 0.85)))
		else
			rec.endTime = math.max(rec.endTime, endTime)
		end
		ent:SetNWFloat("TheThing_FluidSlowEnd", rec.endTime)
	elseif ent:IsNPC() and ent:Health() > 0 then
		if not rec then
			rec = { isNPC = true, endTime = endTime }
			THE_THING.FluidSlowed[ent] = rec
			if ent.SetPlaybackRate then ent:SetPlaybackRate(0.85) end
		else
			rec.endTime = math.max(rec.endTime, endTime)
		end
	end
end

timer.Create("TheThing_DelayedAndSlowLoop", 0.4, 0, function()
	local now = CurTime()

	-- Process delayed infection incubations (flip silently to active infected when timer expires!)
	for ent, rec in pairs(THE_THING.DelayedInfections) do
		if not IsValid(ent) or (ent:IsPlayer() and not ent:Alive()) or (not ent:IsPlayer() and ent:Health() <= 0) then
			THE_THING.DelayedInfections[ent] = nil
		elseif now >= rec.infectAt then
			THE_THING.DelayedInfections[ent] = nil
			if ent:IsPlayer() then
				THE_THING.InfectPlayer(ent, rec.infector, false, true)
			else
				THE_THING.InfectNPC(ent, rec.infector, false, nil, true)
			end
		end
	end

	-- Restore -15% Infection Fluid slows when expired
	for ent, rec in pairs(THE_THING.FluidSlowed) do
		if not IsValid(ent) then
			THE_THING.FluidSlowed[ent] = nil
		elseif now >= rec.endTime then
			THE_THING.FluidSlowed[ent] = nil
			if ent:IsPlayer() then
				if ent:Alive() and not ent:GetNWBool("TheThing_PlayerTransformed", false) then
					ent:SetWalkSpeed(rec.origWalk or 200)
					ent:SetRunSpeed(rec.origRun or 400)
				end
				ent:SetNWFloat("TheThing_FluidSlowEnd", 0)
			elseif ent:IsNPC() and ent.SetPlaybackRate then
				ent:SetPlaybackRate(1.0)
			end
		end
	end
end)

-- Cure an NPC or player
function THE_THING.CureEntity(ent)
	if not IsValid(ent) then return false end
	THE_THING.DelayedInfections[ent] = nil
	THE_THING.ClearedSubjects = THE_THING.ClearedSubjects or {}
	THE_THING.ClearedSubjects[ent] = true

	if ent:IsPlayer() then
		local rec = THE_THING.InfectedPlayers[ent]
		THE_THING.InfectedPlayers[ent] = nil
		THE_THING.SetPlayerDisguiseFaction(ent, nil)
		if rec and rec.transformed then
			THE_THING.ResetPlayerMutation(ent)
		end
		if ent:HasWeapon("weapon_thing_player") then
			ent:StripWeapon("weapon_thing_player")
		end
		net.Start("TheThing_PlayerStatus")
			net.WriteBool(false)
			net.WriteBool(false)
			net.WriteUInt(0, 8)
			net.WriteString("Cellular sample purged. You are human again.")
		net.Send(ent)
		return true
	end

	if THE_THING.InfectedNPCs[ent] then
		THE_THING.InfectedNPCs[ent] = nil
		return true
	end
	return false
end

-- Reset bone/model manipulations on a player
function THE_THING.ResetPlayerMutation(ply)
	if not IsValid(ply) then return end
	ply:SetNWBool("TheThing_PlayerTransformed", false)
	for i = 0, ply:GetBoneCount() - 1 do
		ply:ManipulateBoneScale(i, Vector(1, 1, 1))
		ply:ManipulateBoneAngles(i, Angle(0, 0, 0))
	end
	ply:SetSubMaterial()
	ply:SetWalkSpeed(200)
	ply:SetRunSpeed(400)
	ply:SetMaxHealth(100)
	if ply:Health() > 100 then
		ply:SetHealth(100)
	end
end

-- Helper: returns true if a weapon counts as an armed combat weapon (excludes non-combat Sandbox tools / blood test kit)
local NON_COMBAT_WEAPONS = {
	["weapon_physgun"] = true,
	["weapon_physcannon"] = true,
	["gmod_tool"] = true,
	["gmod_camera"] = true,
	["weapon_thing_bloodtest"] = true,
	["weapon_thing_hazmatpatch"] = true,
	["weapon_thing_barricade"] = true,
}

function THE_THING.IsEntityArmed(ent)
	if not IsValid(ent) then return false end
	if ent:IsNPC() then
		if IsValid(ent:GetActiveWeapon()) then return true end
		if ent.GetWeapons then
			for _, w in ipairs(ent:GetWeapons()) do
				if IsValid(w) and not NON_COMBAT_WEAPONS[w:GetClass()] then return true end
			end
		end
		return false
	elseif ent:IsPlayer() then
		local wep = ent:GetActiveWeapon()
		if not IsValid(wep) then return false end
		return not NON_COMBAT_WEAPONS[wep:GetClass()]
	end
	return false
end

-- 50% Pack Chain-Reveal: when any Thing reveals itself, each nearby hidden Thing has a 50% chance to reveal and help!
function THE_THING.TriggerPackChainReveal(originPos, threat, excludeEnt)
	if not SERVER or not originPos then return 0 end
	local triggered = 0
	for ent, rec in pairs(THE_THING.InfectedNPCs) do
		if IsValid(ent) and ent ~= excludeEnt and not rec.erupting and ent:GetPos():DistToSqr(originPos) <= (650 * 650) then
			if math.Rand(0, 1) < 0.50 then
				triggered = triggered + 1
				timer.Simple(math.Rand(0.35, 0.90), function()
					if IsValid(ent) and THE_THING.InfectedNPCs[ent] and not THE_THING.InfectedNPCs[ent].erupting then
						THE_THING.EruptEntity(ent, threat, nil, true)
					end
				end)
			end
		end
	end
	for _, dog in ipairs(ents.FindByClass("npc_thing_dog")) do
		if IsValid(dog) and dog ~= excludeEnt and dog.GetIsTransformed and not dog:GetIsTransformed() and dog:GetPos():DistToSqr(originPos) <= (650 * 650) then
			if math.Rand(0, 1) < 0.50 then
				triggered = triggered + 1
				timer.Simple(math.Rand(0.35, 0.85), function()
					if IsValid(dog) and not dog:GetIsTransformed() and dog.TriggerEruption then
						dog:TriggerEruption(threat)
					end
				end)
			end
		end
	end
	return triggered
end

THE_THING.InvestigatingNPCs = THE_THING.InvestigatingNPCs or {}

local HEAR_DOOR_CLASSES = {
	["prop_door_rotating"] = true,
	["func_door_rotating"] = true,
	["func_door"] = true,
}

local function ExposeCaughtAssimilator(npc, attacker, soundPos)
	if not IsValid(npc) or not IsValid(attacker) then return end
	local isCombine = COMBINE_NPC_CLASSES[npc:GetClass()]
	local isArmed = THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(npc)

	npc:EmitSound(isCombine and "npc/combine_soldier/vo/contact.wav" or (isArmed and "vo/npc/male01/watchout.wav" or "vo/npc/male01/help01.wav"), 88, math.random(95, 108), 0.95)

	if attacker:IsPlayer() then
		THE_THING.BlowPlayerCover(attacker, "A nearby NPC heard and caught your silent assimilation!")
		if isArmed then
			if npc.AddEntityRelationship then npc:AddEntityRelationship(attacker, D_HT, 99) end
			if npc.SetNPCState then npc:SetNPCState(NPC_STATE_COMBAT) end
			if npc.UpdateEnemyMemory then npc:UpdateEnemyMemory(attacker, attacker:GetPos()) end
			if npc.SetEnemy then npc:SetEnemy(attacker) end
			if npc.ClearSchedule then npc:ClearSchedule() end
			if npc.SetSchedule then npc:SetSchedule(SCHED_ESTABLISH_LINE_OF_FIRE) end
		else
			if npc.AddEntityRelationship then npc:AddEntityRelationship(attacker, D_FR, 99) end
			if THE_THING.TriggerNPCPanic then THE_THING.TriggerNPCPanic(npc, attacker:GetPos()) end
			-- Unarmed witness alerts armed allies nearby!
			for _, ally in ipairs(ents.FindInSphere(npc:GetPos(), 520)) do
				if IsValid(ally) and ally ~= npc and ally:IsNPC() and ally:Health() > 0 and not THE_THING.IsInfected(ally) and THE_THING.IsEntityArmed(ally) then
					if ally.AddEntityRelationship then ally:AddEntityRelationship(attacker, D_HT, 99) end
					if ally.SetNPCState then ally:SetNPCState(NPC_STATE_COMBAT) end
					if ally.UpdateEnemyMemory then ally:UpdateEnemyMemory(attacker, attacker:GetPos()) end
					if ally.SetEnemy then ally:SetEnemy(attacker) end
				end
			end
		end
	elseif THE_THING.InfectedNPCs[attacker] and not THE_THING.InfectedNPCs[attacker].erupting then
		THE_THING.BroadcastRadio("[OUTPOST 31] An NPC heard a struggle and caught an Imitation mid-assimilation!", Color(255, 135, 75))
		local thing = THE_THING.EruptEntity(attacker, npc)
		if IsValid(thing) and THE_THING.AlertWitnessesToThing then
			THE_THING.AlertWitnessesToThing(thing, 950)
		end
	end
end

-- Close-range NPC Hearing for Silent Assimilations (configurable radius, default 340u):
-- Uninfected NPCs nearby hear the wet choking/gurgling sound, break out of idle/wander schedules,
-- open closed doors to investigate around corners, and immediately expose the Thing if caught in sight!
function THE_THING.AlertNearbySilentAssimilateListeners(attacker, victim, hearRadius)
	if not SERVER or not IsValid(attacker) or not IsValid(victim) then return 0 end
	if THE_THING.CVars.SilentHearEnable and not THE_THING.CVars.SilentHearEnable:GetBool() then return 0 end
	local cfgRadius = THE_THING.CVars.SilentHearRadius and THE_THING.CVars.SilentHearRadius:GetFloat() or 340
	hearRadius = hearRadius or cfgRadius
	local soundPos = (attacker:WorldSpaceCenter() + victim:WorldSpaceCenter()) * 0.5
	local alerted = 0

	for _, npc in ipairs(ents.FindInSphere(soundPos, hearRadius)) do
		if IsValid(npc) and npc ~= attacker and npc ~= victim and npc:IsNPC() and npc:Health() > 0
			and npc:GetClass() ~= "npc_bullseye"
			and not THE_THING.IsInfected(npc)
			and not THE_THING.IsThingMonster(npc)
			and not (THE_THING.PanickedNPCs and THE_THING.PanickedNPCs[npc]) then
			alerted = alerted + 1
			local isCombine = COMBINE_NPC_CLASSES[npc:GetClass()]
			local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(npc:EyePos(), soundPos, { npc, attacker, victim })

			-- Turn toward the wet gurgling sound & enter Alert state
			local lookDir = (soundPos - npc:GetPos())
			lookDir.z = 0
			if lookDir:LengthSqr() > 1 then
				local yaw = lookDir:Angle().y
				npc:SetAngles(Angle(0, yaw, 0))
				if npc.SetIdealYawAndUpdate then npc:SetIdealYawAndUpdate(yaw) end
			end
			if npc.SetNPCState and npc:GetNPCState() < NPC_STATE_ALERT then
				npc:SetNPCState(NPC_STATE_ALERT)
			end

			if canSee then
				-- Heard it AND has line-of-sight -> caught the Thing red-handed!
				THE_THING.InvestigatingNPCs[npc] = nil
				ExposeCaughtAssimilator(npc, attacker, soundPos)
			else
				-- Heard something suspicious around a corner or behind a closed door -> rush over & check!
				if CurTime() >= (npc.NextHearReactSound or 0) then
					npc.NextHearReactSound = CurTime() + 4.0
					npc:EmitSound(isCombine and "npc/combine_soldier/vo/alert1.wav" or "vo/npc/male01/uhoh.wav", 80, math.random(94, 108), 0.88)
				end
				THE_THING.InvestigatingNPCs[npc] = {
					soundPos = soundPos,
					attacker = attacker,
					victim = victim,
					endTime = CurTime() + 6.5,
					nextMove = 0,
				}
				-- Urgent sprint boost so investigating guards actually reach the sound in time!
				if npc.SetPlaybackRate and not THE_THING.FluidSlowed[npc] then
					npc:SetPlaybackRate(1.38)
				end
				if npc.ClearSchedule then npc:ClearSchedule() end
				if npc.SetLastPosition and npc.SetSchedule then
					npc:SetLastPosition(soundPos)
					npc:SetSchedule(SCHED_FORCED_GO_RUN)
				end
			end
		end
	end

	return alerted
end

local function ClearInvestigatingNPC(npc)
	THE_THING.InvestigatingNPCs[npc] = nil
	if IsValid(npc) and npc.SetPlaybackRate and not THE_THING.FluidSlowed[npc] then
		npc:SetPlaybackRate(1.0)
	end
end

-- Fast 0.15s investigation tracker: NPCs sprint rapidly to the sound, open closed doors ahead of arrival (96u),
-- and immediately catch & expose the Thing if they burst in during the assimilation or right over the fresh blood (< 2.2s)!
timer.Create("TheThing_SilentHearInvestigateLoop", 0.15, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local now = CurTime()
	for npc, rec in pairs(THE_THING.InvestigatingNPCs) do
		if not IsValid(npc) or npc:Health() <= 0 or now >= rec.endTime or THE_THING.IsInfected(npc) then
			ClearInvestigatingNPC(npc)
		else
			local nPos = npc:GetPos()
			-- Open unlocked closed doors early (96u ahead) so sprinting guards burst straight through without pausing!
			for _, door in ipairs(ents.FindInSphere(nPos + npc:GetForward() * 44, 96)) do
				if THE_THING.IsNPCWalkableDoor and THE_THING.IsNPCWalkableDoor(door, false, nPos) and now >= (door.NextHearDoorOpen or 0) then
					door.NextHearDoorOpen = now + 3.0
					door:Fire("Open", "", 0)
					break
				end
			end

			-- Catch the attacker if we burst in while still assimilating OR right over the choking/bloodied victim (< 2.2s)!
			local atk = rec.attacker
			if IsValid(atk) and (atk.IsSilentAssimilating or (atk.LastSilentAssimilateEnd and (now - atk.LastSilentAssimilateEnd) < 2.2)) then
				local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(npc:EyePos(), atk:WorldSpaceCenter(), { npc, atk, rec.victim })
				if canSee then
					ClearInvestigatingNPC(npc)
					ExposeCaughtAssimilator(npc, atk, rec.soundPos)
					continue
				end
			end

			-- Keep sprinting toward the sound origin until arrived
			if nPos:DistToSqr(rec.soundPos) < (78 * 78) then
				ClearInvestigatingNPC(npc)
			elseif now >= (rec.nextMove or 0) and not IsValid(npc.GetEnemy and npc:GetEnemy()) then
				rec.nextMove = now + 0.65
				if npc.SetLastPosition and npc.SetSchedule then
					npc:SetLastPosition(rec.soundPos)
					npc:SetSchedule(SCHED_FORCED_GO_RUN)
				end
			end
		end
	end
end)

-- Abort an in-progress silent assimilation cleanly (cancels FX, clears player grip, and optionally erupts attacker)
function THE_THING.AbortSilentAssimilate(attacker, interrupter, shouldErupt)
	if not SERVER or not IsValid(attacker) then return end
	local vic = attacker.SilentAssimilateVictim
	attacker.IsSilentAssimilating = false
	attacker.LastSilentAssimilateEnd = CurTime()
	attacker.SilentAssimilateDmgTaken = 0
	attacker.SilentAssimilateVictim = nil
	timer.Remove("TheThing_SilentAssimilateWatch_" .. attacker:EntIndex())

	if IsValid(vic) then
		if vic.ThingSilentAssimilator == attacker then
			vic.ThingSilentAssimilator = nil
		end
		if vic:IsPlayer() then
			if vic:GetNWEntity("TheThing_SilentAssimilator") == attacker then
				vic:SetNWEntity("TheThing_SilentAssimilator", NULL)
				vic:SetNWFloat("TheThing_SilentAssimilateEnd", 0)
			end
		elseif vic:IsNPC() and vic:Health() > 0 and vic.SetSchedule then
			vic:SetSchedule(SCHED_IDLE_STAND)
		end

		net.Start("TheThing_SilentAssimilateFX")
			net.WriteEntity(attacker)
			net.WriteEntity(vic)
			net.WriteUInt(1, 2)
			net.WriteFloat(0.0)
		net.Broadcast()
	end

	if shouldErupt and attacker:Health() > 0 and THE_THING.InfectedNPCs[attacker] and not THE_THING.InfectedNPCs[attacker].erupting then
		THE_THING.EruptEntity(attacker, IsValid(interrupter) and interrupter or vic)
	end
end

-- Silent Infection Animation: 5.0s multi-stage movie-like sequence (Throat-Pierce Tendril Impale OR Forceful Infectious Vomit!)
function THE_THING.PlaySilentAssimilateSequence(attacker, victim, onComplete)
	if not SERVER or not IsValid(attacker) or not IsValid(victim) then return false end
	if attacker.IsSilentAssimilating then return false end

	attacker.IsSilentAssimilating = true
	attacker.SilentAssimilateVictim = victim
	attacker.SilentAssimilateDmgTaken = 0
	victim.ThingSilentAssimilator = attacker

	local duration = 5.0
	local style = math.random(1, 2) -- 1 = Throat-Pierce Tendril Impale, 2 = Forceful Infectious Vomit
	local watchName = "TheThing_SilentAssimilateWatch_" .. attacker:EntIndex()

	-- Face victim & hold posture
	local dir = victim:GetPos() - attacker:GetPos()
	dir.z = 0
	if dir:LengthSqr() > 1 and attacker:IsNPC() then
		attacker:SetAngles(dir:Angle())
		if attacker.StopMoving then attacker:StopMoving() end
	end
	if victim:IsPlayer() then
		victim:SetNWEntity("TheThing_SilentAssimilator", attacker)
		victim:SetNWFloat("TheThing_SilentAssimilateEnd", CurTime() + duration)
		victim:ViewPunch(Angle(math.Rand(-5, 5), math.Rand(-9, 9), math.Rand(-4, 4)))
		victim:ScreenFade(SCREENFADE.IN, Color(125, 10, 12, 110), 0.75, 0.15)
	elseif victim:IsNPC() then
		if victim.StopMoving then victim:StopMoving() end
		if victim.SetSchedule then victim:SetSchedule(SCHED_COWER) end
	end

	-- Stage 1 (0s): wet flesh split & latch sound
	if style == 1 then
		attacker:EmitSound("physics/flesh/flesh_squishy_impact_soft" .. math.random(1, 3) .. ".wav", 60, math.random(86, 108), 0.72)
		victim:EmitSound("npc/barnacle/barnacle_gulp1.wav", 58, math.random(105, 125), 0.65)
	else
		attacker:EmitSound("npc/barnacle/barnacle_gulp2.wav", 60, math.random(76, 94), 0.75)
		victim:EmitSound("physics/flesh/flesh_bloody_break.wav", 58, math.random(92, 112), 0.65)
	end

	net.Start("TheThing_SilentAssimilateFX")
		net.WriteEntity(attacker)
		net.WriteEntity(victim)
		net.WriteUInt(style, 2)
		net.WriteFloat(duration)
	net.Broadcast()

	-- Continuous watchdog: abort cleanly on death, fire, eruption, Hazmat equip, or pull-away
	timer.Create(watchName, 0.2, 0, function()
		if not IsValid(attacker) or not attacker.IsSilentAssimilating then
			timer.Remove(watchName)
			return
		end
		if not IsValid(victim)
			or (attacker:IsPlayer() and not attacker:Alive())
			or (not attacker:IsPlayer() and attacker:Health() <= 0)
			or (victim:IsPlayer() and not victim:Alive())
			or (not victim:IsPlayer() and victim:Health() <= 0)
			or attacker:IsOnFire()
			or (THE_THING.InfectedNPCs[attacker] and THE_THING.InfectedNPCs[attacker].erupting) then
			THE_THING.AbortSilentAssimilate(attacker, nil, attacker:IsOnFire())
			return
		end
		if victim:IsPlayer() then
			if THE_THING.HasHazmat and THE_THING.HasHazmat(victim) then
				THE_THING.AbortSilentAssimilate(attacker, victim, true)
				return
			end
			if attacker:GetPos():DistToSqr(victim:GetPos()) > (160 * 160) then
				THE_THING.AbortSilentAssimilate(attacker, nil, false)
				return
			end
			local faceDir = victim:GetPos() - attacker:GetPos()
			faceDir.z = 0
			if faceDir:LengthSqr() > 1 and attacker:IsNPC() then
				attacker:SetAngles(faceDir:Angle())
			end
		end
	end)

	-- Stage 2 (1.6s & 3.2s): wet cellular takeover audio cues & player horror jolts
	for _, tMid in ipairs({ 1.6, 3.2 }) do
		timer.Simple(tMid, function()
			if IsValid(attacker) and attacker.IsSilentAssimilating and attacker.SilentAssimilateVictim == victim and IsValid(victim) then
				victim:EmitSound("physics/flesh/flesh_squishy_impact_hard" .. math.random(1, 3) .. ".wav", 58, math.random(78, 104), 0.65)
				THE_THING.SpawnBloodBurst(victim:WorldSpaceCenter() + Vector(0, 0, 10), 2, 0.6)
				if victim:IsPlayer() and victim:Alive() then
					victim:ViewPunch(Angle(math.Rand(-4, 4), math.Rand(-7, 7), math.Rand(-3, 3)))
					victim:ScreenFade(SCREENFADE.IN, Color(115, 8, 10, 95), 0.65, 0.1)
				elseif victim:IsNPC() and victim.SetSchedule then
					victim:SetSchedule(SCHED_FLINCH_PHYSICS)
				end
			end
		end)
	end

	-- Nearby uninfected NPCs (configurable radius) can hear the wet choking/gurgling sound, sprint over, and catch it!
	local cfgHear = THE_THING.CVars.SilentHearRadius and THE_THING.CVars.SilentHearRadius:GetFloat() or 340
	THE_THING.AlertNearbySilentAssimilateListeners(attacker, victim, cfgHear)
	if THE_THING.CheckCamerasForIncident then
		THE_THING.CheckCamerasForIncident(attacker, victim, "ASSIMILATION")
	end
	for _, tOff in ipairs({ 0.8, 1.8, 2.8, 3.8, 4.5 }) do
		timer.Simple(tOff, function()
			if IsValid(attacker) and attacker.IsSilentAssimilating and attacker.SilentAssimilateVictim == victim and IsValid(victim) then
				THE_THING.AlertNearbySilentAssimilateListeners(attacker, victim, cfgHear)
				if tOff == 1.8 and THE_THING.CheckCamerasForIncident then
					THE_THING.CheckCamerasForIncident(attacker, victim, "ASSIMILATION")
				end
			end
		end)
	end

	timer.Simple(duration - 0.05, function()
		if not IsValid(attacker) or not attacker.IsSilentAssimilating or attacker.SilentAssimilateVictim ~= victim then
			return
		end
		timer.Remove(watchName)
		attacker.IsSilentAssimilating = false
		attacker.LastSilentAssimilateEnd = CurTime()
		attacker.SilentAssimilateDmgTaken = 0
		attacker.SilentAssimilateVictim = nil

		if IsValid(victim) then
			if victim.ThingSilentAssimilator == attacker then
				victim.ThingSilentAssimilator = nil
			end
			if victim:IsPlayer() and victim:GetNWEntity("TheThing_SilentAssimilator") == attacker then
				victim:SetNWEntity("TheThing_SilentAssimilator", NULL)
				victim:SetNWFloat("TheThing_SilentAssimilateEnd", 0)
			end
		end

		if not IsValid(victim) then return end
		if (attacker:IsPlayer() and not attacker:Alive()) or (not attacker:IsPlayer() and attacker:Health() <= 0) then return end
		if (victim:IsPlayer() and not victim:Alive()) or (not victim:IsPlayer() and victim:Health() <= 0) then return end
		if victim:IsPlayer() and attacker:GetPos():DistToSqr(victim:GetPos()) > (165 * 165) then return end
		if victim:IsNPC() and victim.SetSchedule then
			victim:SetSchedule(SCHED_IDLE_STAND)
		end
		if onComplete then onComplete() end
	end)
	return true
end

-- Fight-back interruption: dealing >= 18 cumulative damage, burning, blasting, or killing an assimilating NPC aborts & erupts it!
hook.Add("EntityTakeDamage", "TheThing_InterruptSilentAssimilation", function(target, dmginfo)
	if not IsValid(target) or not target.IsSilentAssimilating then return end
	local dmg = dmginfo and dmginfo:GetDamage() or 0
	target.SilentAssimilateDmgTaken = (target.SilentAssimilateDmgTaken or 0) + dmg
	local lethal = (target:IsPlayer() and (target:Health() - dmg) <= 0) or (not target:IsPlayer() and (target:Health() - dmg) <= 0)
	local fiery = target:IsOnFire() or (dmginfo and (dmginfo:IsDamageType(DMG_BURN) or dmginfo:IsDamageType(DMG_BLAST) or dmginfo:IsDamageType(DMG_BLAST_SURFACE)))
	if target.SilentAssimilateDmgTaken >= 18 or fiery or lethal then
		THE_THING.AbortSilentAssimilate(target, dmginfo and dmginfo:GetAttacker(), true)
	end
end)

local function ClearPlayerSilentGrip(ply)
	if not IsValid(ply) then return end
	local atk = ply.ThingSilentAssimilator
	ply.ThingSilentAssimilator = nil
	ply:SetNWEntity("TheThing_SilentAssimilator", NULL)
	ply:SetNWFloat("TheThing_SilentAssimilateEnd", 0)
	if IsValid(atk) and atk.IsSilentAssimilating and atk.SilentAssimilateVictim == ply then
		THE_THING.AbortSilentAssimilate(atk, nil, false)
	end
end
hook.Add("PlayerDeath", "TheThing_ClearSilentAssimilationGrip", ClearPlayerSilentGrip)
hook.Add("PlayerSpawn", "TheThing_ClearSilentAssimilationGrip", ClearPlayerSilentGrip)

local PLAY_DEAD_ACTIVE_CLASSES = {
	npc_thing_assimilator = true,
	npc_thing_palmer = true,
	npc_thing_splitface = true,
	npc_thing_norris = true,
	npc_thing_spitter = true,
}

-- Disguised Imitations & Active Things Play Dead: collapse into a convincing fake ragdoll & spring up to ambush or escape later!
function THE_THING.TriggerPlayDead(ent, threat)
	if not SERVER or not IsValid(ent) then return nil end
	local rec = THE_THING.InfectedNPCs[ent]
	local isActiveThing = (not rec) and THE_THING.IsThingMonster(ent) and PLAY_DEAD_ACTIVE_CLASSES[ent:GetClass()]
	if not rec and not isActiveThing then return nil end
	if rec and rec.erupting then return nil end

	local rag = ents.Create("prop_ragdoll")
	if not IsValid(rag) then return nil end

	local pos = ent:GetPos()
	local ang = ent:GetAngles()
	local rawModel = isActiveThing and (ent.InitialVictimModel or ent:GetModel()) or (rec.model or ent:GetModel())
	local ragModel = THE_THING.ResolveNPCModel(rawModel)
	if not ragModel or not util.IsValidModel(ragModel) then
		ragModel = "models/humans/group03/male_07.mdl"
	end
	local skin = isActiveThing and (ent.InitialVictimSkin or ent:GetSkin() or 0) or (rec.skin or ent:GetSkin() or 0)
	local bodygroups = isActiveThing and (ent.InitialBodygroups or THE_THING.CaptureBodygroups(ent)) or (rec.bodygroups or THE_THING.CaptureBodygroups(ent))

	rag:SetModel(ragModel)
	rag:SetPos(pos)
	rag:SetAngles(ang)
	rag:SetSkin(skin)
	THE_THING.ApplyBodygroups(rag, bodygroups)
	rag:SetColor(isActiveThing and Color(215, 200, 195) or ent:GetColor())
	rag:Spawn()
	rag:Activate()
	rag:SetCollisionGroup(COLLISION_GROUP_DEBRIS_TRIGGER)

	for i = 0, rag:GetPhysicsObjectCount() - 1 do
		local phys = rag:GetPhysicsObjectNum(i)
		if IsValid(phys) then
			if ent:GetModel() == ragModel then
				local bone = rag:TranslatePhysBoneToBone(i)
				if bone and bone >= 0 then
					local bpos, bang = ent:GetBonePosition(bone)
					if bpos then phys:SetPos(bpos) end
					if bang then phys:SetAngles(bang) end
				end
			end
			phys:Wake()
		end
	end

	-- Convincing fake death blood burst & groan
	if THE_THING.SpawnBloodBurst then
		THE_THING.SpawnBloodBurst(pos + Vector(0, 0, 28), 3, 0.75)
	end
	if isActiveThing then
		local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.PainFire)
		if snd then rag:EmitSound(snd, 74, math.random(84, 98), 0.75) end
	else
		local groan = (math.random(1, 2) == 1) and "vo/npc/male01/pain07.wav" or "vo/npc/male01/pain09.wav"
		rag:EmitSound(groan, 72, math.random(92, 108), 0.85)
	end

	local now = CurTime()
	if isActiveThing then
		local maxHP = math.max(100, ent:GetMaxHealth())
		THE_THING.PlayDeadThings[rag] = {
			model = ragModel,
			skin = skin,
			bodygroups = bodygroups,
			biomass = ent.GetBiomass and ent:GetBiomass() or (ent.Biomass or 0),
			wasActiveThing = true,
			thingClass = ent:GetClass(),
			savedHP = math.max(ent:Health(), math.floor(maxHP * 0.42)),
			startedAt = now,
			wakeAt = now + math.Rand(8.0, 14.5),
			threat = IsValid(threat) and threat or nil,
		}
		THE_THING.TransferUndoOwnership(ent, rag)
		ent:Remove()
		return rag
	end

	THE_THING.PlayDeadThings[rag] = {
		model = ragModel,
		skin = skin,
		bodygroups = bodygroups,
		biomass = rec.biomass or 0,
		subjectName = rec.subjectName,
		startedAt = now,
		wakeAt = now + math.Rand(8.0, 15.0),
		threat = IsValid(threat) and threat or nil,
	}

	THE_THING.TransferUndoOwnership(ent, rag)
	THE_THING.InfectedNPCs[ent] = nil
	THE_THING.SubjectNames[ent] = nil
	ent:Remove()
	return rag
end

function THE_THING.WakePlayDeadThing(rag, forceErupt, threat)
	if not SERVER or not IsValid(rag) then return nil end
	local rec = THE_THING.PlayDeadThings[rag]
	if not rec then return nil end
	THE_THING.PlayDeadThings[rag] = nil

	local pos = rag:WorldSpaceCenter()
	local tr = util.TraceHull({
		start = pos + Vector(0, 0, 24),
		endpos = pos - Vector(0, 0, 180),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, 72),
		filter = rag,
		mask = MASK_NPCSOLID_BRUSHONLY,
	})
	local spawnPos = tr.Hit and tr.HitPos or (pos + Vector(0, 0, 4))
	local wasBurning = rag:IsOnFire()

	local shouldErupt = forceErupt or wasBurning
	local shouldRedisguise = (not shouldErupt) and ((not rec.wasActiveThing) or (THE_THING.CVars.AllowRedisguise:GetBool() and math.random() < 0.55))

	-- Disable ragdoll collision before spawning so the waking entity is never physics-launched
	rag:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)

	if not shouldRedisguise then
		local cls = (rec.wasActiveThing and rec.thingClass)
			or THE_THING.RandomFrom({ "npc_thing_assimilator", "npc_thing_palmer", "npc_thing_splitface", "npc_thing_norris", "npc_thing_spitter" })
		local thing = ents.Create(cls)
		if IsValid(thing) then
			thing:SetPos(spawnPos + Vector(0, 0, 2))
			thing:SetAngles(Angle(0, math.random(0, 359), 0))
			thing.InitialVictimModel = rec.model
			thing.InitialVictimSkin = rec.skin
			thing.InitialBodygroups = rec.bodygroups
			thing.InitialBiomass = rec.biomass
			thing.InitialEnemy = IsValid(threat) and threat or nil
			thing.StartTransforming = true
			thing:Spawn()
			thing:Activate()
			if thing.loco then thing.loco:SetVelocity(vector_origin) end
			if rec.savedHP then
				thing:SetHealth(math.Clamp(rec.savedHP, 80, thing:GetMaxHealth()))
			end
			thing.NextPlayDeadTime = CurTime() + 26
			if wasBurning then thing:Ignite(4) end
			THE_THING.TransferUndoOwnership(rag, thing)
			rag:Remove()
			THE_THING.BroadcastRadio("[OUTPOST 31] That corpse was PLAYING DEAD — it just erupted!", Color(255, 80, 70))
			THE_THING.TriggerPackChainReveal(spawnPos, threat, thing)
			return thing
		end
	else
		-- Quietly stand back up as a disguised human when nobody is watching!
		local npc = ents.Create("npc_citizen")
		if IsValid(npc) then
			npc:SetPos(spawnPos)
			npc:SetAngles(Angle(0, math.random(0, 359), 0))
			npc:SetModel(THE_THING.ResolveNPCModel(rec.model))
			npc:SetSkin(rec.skin or 0)
			THE_THING.ApplyBodygroups(npc, rec.bodygroups)
			npc:Spawn()
			npc:Activate()
			THE_THING.TransferUndoOwnership(rag, npc)
			rag:Remove()
			THE_THING.InfectNPC(npc, nil, true, rec.subjectName, true)
			if THE_THING.InfectedNPCs[npc] then
				THE_THING.InfectedNPCs[npc].biomass = rec.biomass or 0
				THE_THING.InfectedNPCs[npc].model = rec.model
				THE_THING.InfectedNPCs[npc].skin = rec.skin or 0
				THE_THING.InfectedNPCs[npc].bodygroups = rec.bodygroups
				THE_THING.InfectedNPCs[npc].nextProactivePlayDead = CurTime() + 24
			end
			return npc
		end
	end
	if IsValid(rag) then rag:Remove() end
	return nil
end

-- Unarmed-Room Ambush check: only erupt automatically when trapped in a LARGE unarmed group (>= 3 humans, ZERO armed)
-- so 1-on-1 / small encounters stay disguised and perform creepy Silent Assimilations!
function THE_THING.CheckUnarmedRoomAmbush(ent)
	if not IsValid(ent) then return false, nil end
	local myPos = ent:EyePos()
	local humansSeen = 0
	local armedSeen = 0
	local nearestHuman = nil
	local bestDistSq = 430 * 430

	local ignorePlayers = THE_THING.ShouldIgnorePlayers()
	for _, cand in ipairs(ents.FindInSphere(ent:GetPos(), 420)) do
		if IsValid(cand) and cand ~= ent and not THE_THING.IsInfected(cand) and not THE_THING.IsThingMonster(cand) then
			local isHuman = (cand:IsPlayer() and not ignorePlayers and cand:Alive() and not cand:HasGodMode())
				or (cand:IsNPC() and cand:Health() > 0 and THE_THING.CanInfectNPC(cand) and cand:GetClass() ~= "npc_thing_husky")
			if isHuman then
				local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(myPos, cand:WorldSpaceCenter(), { ent, cand })
				if canSee then
					humansSeen = humansSeen + 1
					if THE_THING.IsEntityArmed(cand) then
						armedSeen = armedSeen + 1
					end
					local dSq = ent:GetPos():DistToSqr(cand:GetPos())
					if dSq < bestDistSq then
						bestDistSq = dSq
						nearestHuman = cand
					end
				end
			end
		end
	end

	return (humansSeen >= 3 and armedSeen == 0), nearestHuman
end

-- Violently erupt a disguised Imitation NPC into an active Thing monster
function THE_THING.EruptEntity(ent, threat, forceClass, isChainReveal)
	if not IsValid(ent) then return nil end

	-- If it's a docile Dog-Thing, erupt it directly
	if ent:GetClass() == "npc_thing_dog" and ent.TriggerEruption then
		ent:TriggerEruption(threat)
		return ent
	end

	local rec = THE_THING.InfectedNPCs[ent]
	if not rec then return nil end
	if rec.erupting then return nil end
	rec.erupting = true

	-- Respect active Thing cap by trimming an excess distant Spider-Head if needed
	local maxThings = THE_THING.CVars.MaxThings:GetInt()
	if THE_THING.CountActiveThings() >= maxThings then
		local spiders = ents.FindByClass("npc_thing_spiderhead")
		if #spiders > 0 and IsValid(spiders[1]) then
			spiders[1]:Remove()
		end
	end

	local pos = ent:GetPos()
	local ang = ent:GetAngles()
	local center = ent:WorldSpaceCenter()
	local wasOnFire = ent:IsOnFire()
	local biomass = rec.biomass or 0

	local wasHusky = (ent:GetClass() == "npc_thing_husky")
	THE_THING.InfectedNPCs[ent] = nil
	THE_THING.SubjectNames[ent] = nil
	THE_THING.ClearedSubjects = {}

	local spawnClass = forceClass
	if not spawnClass then
		if wasHusky then
			local immChance = THE_THING.CVars.DogImmobileChance and THE_THING.CVars.DogImmobileChance:GetFloat() or 0.35
			spawnClass = (immChance > 0 and math.Rand(0, 1) < immChance) and "npc_thing_immobile" or "npc_thing_dog"
		elseif biomass >= THE_THING.CVars.BlairThreshold:GetInt() then
			spawnClass = "npc_thing_blair"
		else
			local roll = math.random(1, 20)
			if roll <= 5 then
				spawnClass = "npc_thing_assimilator"
			elseif roll <= 9 then
				spawnClass = "npc_thing_palmer"
			elseif roll <= 13 then
				spawnClass = "npc_thing_splitface"
			elseif roll <= 17 then
				spawnClass = "npc_thing_norris"
			else
				spawnClass = "npc_thing_spitter"
			end
		end
	end

	local thing = ents.Create(spawnClass)
	if not IsValid(thing) then
		if IsValid(ent) then ent:Remove() end
		return nil
	end

	thing:SetPos(pos + Vector(0, 0, 4))
	thing:SetAngles(Angle(0, ang.y, 0))
	thing.InitialVictimModel = rec.model
	thing.InitialVictimSkin = rec.skin
	thing.InitialBodygroups = rec.bodygroups
	thing.InitialBiomass = biomass
	thing.InitialEnemy = IsValid(threat) and threat or nil
	thing.StartTransforming = true
	thing.StartErupted = wasHusky
	thing.TransformDuration = 2.0
	thing:Spawn()
	thing:Activate()

	if IsValid(ent) then
		THE_THING.TransferUndoOwnership(ent, thing)
		ent:Remove()
	end

	if wasOnFire then
		thing:Ignite(4)
	end

	util.ScreenShake(pos, 5, 5, 0.8, 420)
	if not isChainReveal then
		THE_THING.TriggerPackChainReveal(pos, threat, thing)
	end
	return thing
end

-- Spawn a disguised Imitation NPC wearing a slain player's NPC-rigged model
function THE_THING.SpawnPlayerClone(ply)
	if not IsValid(ply) or not THE_THING.CVars.PlayerClones:GetBool() then return nil end

	local npc = ents.Create("npc_citizen")
	if not IsValid(npc) then return nil end

	local tr = util.TraceHull({
		start = ply:GetPos() + Vector(0, 0, 24),
		endpos = ply:GetPos() - Vector(0, 0, 512),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, 72),
		filter = ply,
		mask = MASK_NPCSOLID_BRUSHONLY,
	})
	local spawnPos = tr.Hit and tr.HitPos or ply:GetPos()

	local resolvedModel = THE_THING.ResolveNPCModel(ply:GetModel())
	npc:SetPos(spawnPos)
	npc:SetAngles(Angle(0, ply:EyeAngles().y, 0))
	npc:SetKeyValue("citizentype", "4") -- Unique: honors custom model cleanly
	npc:SetKeyValue("spawnflags", "4") -- SF_NPC_FALL_TO_GROUND
	if resolvedModel and util.IsValidModel(resolvedModel) then
		npc:SetKeyValue("model", resolvedModel)
	end
	npc:Spawn()
	npc:Activate()
	npc:SetSkin(ply:GetSkin() or 0)
	npc:SetHealth(100)
	npc:SetMaxHealth(100)
	npc:DropToFloor()
	if npc.SetSchedule then
		npc:SetSchedule(SCHED_IDLE_WANDER)
	end

	-- Register as a hidden Imitation carrying the dead player's name
	THE_THING.InfectNPC(npc, nil, true, ply:Nick())
	return npc
end

-- Transform an isolated active Thing back into a disguised human stealth Imitation!
function THE_THING.RedisguiseMonster(thing)
	if not IsValid(thing) or not THE_THING.CVars.AllowRedisguise:GetBool() then return nil end
	if thing:IsOnFire() or THE_THING.CVars.AggressiveMode:GetBool() then return nil end

	local pos = thing:GetPos()
	local ang = thing:GetAngles()
	local bio = thing.GetBiomass and thing:GetBiomass() or 0
	local rawVictimMdl = (isstring(thing.InitialVictimModel) and thing.InitialVictimModel ~= "") and thing.InitialVictimModel or thing:GetModel()
	local victimModel = THE_THING.ResolveNPCModel(rawVictimMdl)
	local victimSkin = thing.InitialVictimSkin or thing:GetSkin() or 0
	local victimBGs = thing.InitialBodygroups or THE_THING.CaptureBodygroups(thing)

	local npc = ents.Create("npc_citizen")
	if not IsValid(npc) then return nil end

	local tr = util.TraceHull({
		start = pos + Vector(0, 0, 24),
		endpos = pos - Vector(0, 0, 256),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, 72),
		filter = thing,
		mask = MASK_NPCSOLID_BRUSHONLY,
	})
	local spawnPos = tr.Hit and tr.HitPos or pos

	npc:SetPos(spawnPos)
	npc:SetAngles(Angle(0, ang.y, 0))
	npc:SetKeyValue("citizentype", "4")
	npc:SetKeyValue("spawnflags", "4")
	if victimModel and util.IsValidModel(victimModel) then
		npc:SetKeyValue("model", victimModel)
	end
	npc:Spawn()
	npc:Activate()
	npc:SetSkin(victimSkin)
	THE_THING.ApplyBodygroups(npc, victimBGs)
	npc:SetHealth(100)
	npc:SetMaxHealth(100)
	npc:DropToFloor()
	if npc.SetSchedule then
		npc:SetSchedule(SCHED_IDLE_WANDER)
	end

	THE_THING.SpawnBloodBurst(pos + Vector(0, 0, 32), 4, 0.7)
	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.AssimilateQuiet)
	if snd then npc:EmitSound(snd, 70, 95, 0.75) end

	THE_THING.TransferUndoOwnership(thing, npc)
	thing:Remove()

	THE_THING.InfectNPC(npc, nil, true)
	local rec = THE_THING.InfectedNPCs[npc]
	if istable(rec) then
		rec.biomass = bio
		rec.model = victimModel
		rec.skin = victimSkin
		rec.bodygroups = victimBGs
		rec.nextAssimilate = CurTime() + math.max(5, THE_THING.CVars.InfectionCooldown:GetFloat() * 0.6)
	end
	return npc
end

-- Core Stealth Infiltration AI loop for Disguised Imitation NPCs
timer.Create("TheThing_StealthInfiltrationLoop", 0.65, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local now = CurTime()
	local aggressive = THE_THING.CVars.AggressiveMode:GetBool()
	local witnessRadius = THE_THING.CVars.WitnessRadius:GetFloat()
	local cooldown = THE_THING.CVars.InfectionCooldown:GetFloat()
	local ignorePlayers = THE_THING.ShouldIgnorePlayers()
	local canInfectPlayers = THE_THING.CVars.PlayerInfection:GetBool() and not ignorePlayers

	for ent, rec in pairs(THE_THING.InfectedNPCs) do
		if not IsValid(ent) or ent:Health() <= 0 then
			THE_THING.InfectedNPCs[ent] = nil
			THE_THING.SubjectNames[ent] = nil
		elseif not rec.erupting and not ent.IsSilentAssimilating then
			if ent:IsOnFire() or (aggressive and now - rec.infectedAt > 1.5) then
				THE_THING.EruptEntity(ent)
			else
				-- Proactive Ambush Bait: disguised Imitations rarely (9%) drop and play dead when an armed human approaches!
				local didProactive = false
				if now >= (rec.nextProactivePlayDead or 0) and table.Count(THE_THING.PlayDeadThings) < 2 then
					local myPos = ent:GetPos()
					local approver = nil
					for _, cand in ipairs(ents.FindInSphere(myPos, 430)) do
						if cand ~= ent and IsValid(cand) and not THE_THING.IsInfected(cand) and not THE_THING.IsThingMonster(cand) then
							local d = myPos:Distance(cand:GetPos())
							if d >= 160 then
								local isArmedHuman = (cand:IsPlayer() and not ignorePlayers and cand:Alive() and not cand:HasGodMode())
									or (cand:IsNPC() and cand:Health() > 0 and THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(cand))
								if isArmedHuman and THE_THING.HasClearSight and THE_THING.HasClearSight(ent:EyePos(), cand:WorldSpaceCenter(), { ent, cand }) then
									approver = cand
									break
								end
							end
						end
					end
					if IsValid(approver) then
						rec.nextProactivePlayDead = now + 42
						if math.Rand(0, 1) < 0.09 and THE_THING.TriggerPlayDead then
							THE_THING.TriggerPlayDead(ent, approver)
							didProactive = true
						end
					end
				end

				-- Unarmed-Room Ambush: if everyone visible in this room is unarmed, drop disguise and attack!
				if not didProactive then
				local unarmedRoom, roomVictim = THE_THING.CheckUnarmedRoomAmbush(ent)
				if unarmedRoom and IsValid(roomVictim) then
					THE_THING.EruptEntity(ent, roomVictim)
				elseif now >= rec.nextAssimilate then
					-- Search for an isolated nearby victim to silently assimilate
					local pos = ent:GetPos()
					local bestTarget = nil
					local bestDistSqr = 480 * 480

					for _, cand in ipairs(ents.FindInSphere(pos, 480)) do
						if cand ~= ent and IsValid(cand) and not THE_THING.IsInfected(cand) then
							local validVictim = false
							if (cand:IsNPC() or cand:GetClass() == "npc_thing_husky") and THE_THING.CanInfectNPC(cand) then
								validVictim = true
							elseif canInfectPlayers and cand:IsPlayer() and cand:Alive() and not cand:HasGodMode() then
								validVictim = true
							end

							if validVictim then
								local dSqr = pos:DistToSqr(cand:GetPos())
								if dSqr < bestDistSqr then
									bestDistSqr = dSqr
									bestTarget = cand
								end
							end
						end
					end

					if IsValid(bestTarget) then
						local witnesses = THE_THING.CountWitnesses(ent, bestTarget, witnessRadius)
						if witnesses == 0 then
							-- Stealth Things erupt & ATTACK instead of trying to silently assimilate:
							--   1) Anyone wearing a Hazmat suit
							--   2) Any armed NPC looking toward them
							local targetHasHazmat = THE_THING.HasHazmat and THE_THING.HasHazmat(bestTarget)
							local targetIsPlayer = bestTarget:IsPlayer()
							local targetAlertArmed = false
							if not targetIsPlayer and bestTarget:IsNPC() and THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(bestTarget) then
								local toAtk = (ent:WorldSpaceCenter() - bestTarget:EyePos()):GetNormalized()
								if bestTarget:GetAimVector():Dot(toAtk) > 0.35 then
									targetAlertArmed = true
								end
							end

							if targetHasHazmat or targetAlertArmed then
								if bestDistSqr <= (190 * 190) then
									THE_THING.EruptEntity(ent, bestTarget)
								elseif ent.SetLastPosition and ent.SetSchedule then
									ent:SetLastPosition(bestTarget:GetPos())
									ent:SetSchedule(SCHED_FORCED_GO)
								end
							elseif bestDistSqr <= (96 * 96) then
								-- Isolated, unsuited victim (Player or NPC) -> 5.0s movie-like silent assimilation!
								rec.nextAssimilate = now + cooldown
								THE_THING.PlaySilentAssimilateSequence(ent, bestTarget, function()
									if not IsValid(bestTarget) then return end
									if bestTarget:IsPlayer() then
										if bestTarget:Alive() and not bestTarget:HasGodMode()
											and THE_THING.CVars.PlayerInfection:GetBool()
											and not (THE_THING.HasHazmat and THE_THING.HasHazmat(bestTarget)) then
											THE_THING.InfectPlayer(bestTarget, ent, false)
											ent:SetHealth(math.min(ent:GetMaxHealth(), ent:Health() + 25))
										end
									elseif not (THE_THING.HasHazmat and THE_THING.HasHazmat(bestTarget)) then
										THE_THING.InfectNPC(bestTarget, ent, false)
										ent:SetHealth(math.min(ent:GetMaxHealth(), ent:Health() + 25))
									end
								end)
							else
								-- Calmly walk toward isolated victim without alerting them
								if ent.SetLastPosition and ent.SetSchedule then
									ent:SetLastPosition(bestTarget:GetPos())
									ent:SetSchedule(SCHED_FORCED_GO)
								end
							end
						end
					elseif now >= rec.nextAssimilate and THE_THING.EdibleCorpses and THE_THING.CVars.CorpseFeeding:GetBool() then
						-- No live victim -> isolated disguised Thing can silently revive a nearby unburned non-Thing corpse in 5.0s!
						local myPos = ent:GetPos()
						for rag, cRec in pairs(THE_THING.EdibleCorpses) do
							if IsValid(rag) and not cRec.burned and not rag:IsOnFire() and myPos:DistToSqr(rag:WorldSpaceCenter()) < (380 * 380) then
								if THE_THING.CountWitnesses(ent, rag, witnessRadius) == 0 then
									if myPos:DistToSqr(rag:WorldSpaceCenter()) <= (92 * 92) then
										rec.nextAssimilate = now + cooldown
										THE_THING.PlaySilentAssimilateSequence(ent, rag, function()
											if IsValid(rag) and THE_THING.EdibleCorpses[rag] and not rag:IsOnFire() then
												THE_THING.ProcessCorpseFeed(ent, rag)
											end
										end)
									elseif ent.SetLastPosition and ent.SetSchedule then
										ent:SetLastPosition(rag:WorldSpaceCenter())
										ent:SetSchedule(SCHED_FORCED_GO)
									end
									break
								end
							end
						end
					end
				end
				end
			end
		end
	end

	-- Monitor disguised & active Things currently playing dead!
	for rag, pRec in pairs(THE_THING.PlayDeadThings) do
		if not IsValid(rag) then
			THE_THING.PlayDeadThings[rag] = nil
		elseif rag:IsOnFire() then
			THE_THING.WakePlayDeadThing(rag, true, pRec.threat)
		else
			-- Ambush any unsuspecting human who walks close to inspect the fake corpse (after a tense 2.2s beat), or wake when timer expires
			local ambushVictim = nil
			for _, ent in ipairs(ents.FindInSphere(rag:GetPos(), 105)) do
				if IsValid(ent) and ((ent:IsPlayer() and not ignorePlayers and ent:Alive() and not ent:HasGodMode()) or (ent:IsNPC() and ent:Health() > 0 and THE_THING.CanInfectNPC(ent))) and not THE_THING.IsInfected(ent) then
					ambushVictim = ent
					break
				end
			end
			if IsValid(ambushVictim) and (now - (pRec.startedAt or 0)) >= 2.2 then
				THE_THING.WakePlayDeadThing(rag, true, ambushVictim)
			elseif now >= pRec.wakeAt then
				THE_THING.WakePlayDeadThing(rag, false, nil)
			end
		end
	end
end)

-- Active Ground-Fire Avoidance for all Human & Combine NPCs (steer cleanly away from ent_thing_fire_patch / env_fire!)
timer.Create("TheThing_NPCFireAvoidLoop", 0.45, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local fires = {}
	for _, cls in ipairs({ "ent_thing_fire_patch", "env_fire" }) do
		for _, f in ipairs(ents.FindByClass(cls)) do
			if IsValid(f) then table.insert(fires, f:GetPos()) end
		end
	end
	if #fires == 0 then return end

	for _, npc in ipairs(ents.GetAll()) do
		if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye" and npc.SetLastPosition and npc.SetSchedule then
			local nPos = npc:GetPos()
			local repel = Vector(0, 0, 0)
			local nearFire = false
			for _, fPos in ipairs(fires) do
				local dSq = nPos:DistToSqr(fPos)
				if dSq < (120 * 120) then
					nearFire = true
					local away = nPos - fPos
					away.z = 0
					if away:LengthSqr() < 1 then away = VectorRand(); away.z = 0 end
					repel = repel + away:GetNormalized()
				end
			end
			if nearFire and repel:LengthSqr() > 0.01 then
				repel:Normalize()
				local safePos = nPos + repel * 175
				local tr = util.TraceHull({
					start = nPos + Vector(0, 0, 18),
					endpos = safePos + Vector(0, 0, 18),
					mins = Vector(-16, -16, 0),
					maxs = Vector(16, 16, 68),
					filter = npc,
					mask = MASK_NPCSOLID_BRUSHONLY,
				})
				npc:SetLastPosition(tr.Hit and (tr.HitPos - repel * 20) or safePos)
				npc:SetSchedule(SCHED_FORCED_GO_RUN)
			end
		end
	end
end)

-- Periodic Admin ESP sync + Tension Heartbeat state broadcast
timer.Create("TheThing_ClientSyncLoop", 0.9, 0, function()
	local players = player.GetAll()
	if #players == 0 then return end

	-- Collect active Things once
	local activeThings = {}
	for cls, _ in pairs(THE_THING.Config.ThingClasses) do
		for _, t in ipairs(ents.FindByClass(cls)) do
			if IsValid(t) then
				table.insert(activeThings, t)
			end
		end
	end

	-- Collect hidden Imitations & incubating Delayed Infections once
	local now = CurTime()
	local hiddenList = {}
	for ent, rec in pairs(THE_THING.InfectedNPCs) do
		if IsValid(ent) then
			table.insert(hiddenList, {
				ent = ent,
				name = rec.subjectName or "Unknown",
				biomass = rec.biomass or 0,
				isPlayer = false,
				isDelayed = false,
				delaySecs = 0,
			})
		end
	end
	for ply, rec in pairs(THE_THING.InfectedPlayers) do
		if IsValid(ply) and ply:Alive() then
			table.insert(hiddenList, {
				ent = ply,
				name = ply:Nick(),
				biomass = rec.biomass or 0,
				isPlayer = true,
				isDelayed = false,
				delaySecs = 0,
			})
		end
	end
	for ent, rec in pairs(THE_THING.DelayedInfections) do
		if IsValid(ent) and ((ent:IsPlayer() and ent:Alive()) or (not ent:IsPlayer() and ent:Health() > 0)) then
			table.insert(hiddenList, {
				ent = ent,
				name = ent:IsPlayer() and ent:Nick() or THE_THING.GetSubjectName(ent),
				biomass = 0,
				isPlayer = ent:IsPlayer(),
				isDelayed = true,
				delaySecs = math.max(0, math.ceil((rec.infectAt or now) - now)),
			})
		end
	end

	for _, ply in ipairs(players) do
		if IsValid(ply) then
			-- 1. Send Admin ESP only to admins/singleplayer who enabled it
			local canUseESP = game.SinglePlayer() or ply:IsAdmin() or ply:IsSuperAdmin()
			if canUseESP and ply:GetInfoNum("thing_cl_admin_esp", 0) >= 1 then
				net.Start("TheThing_SyncAdminESP")
					net.WriteUInt(math.min(#hiddenList, 63), 6)
					for i = 1, math.min(#hiddenList, 63) do
						local item = hiddenList[i]
						net.WriteEntity(item.ent)
						net.WriteString(item.name)
						net.WriteUInt(math.Clamp(item.biomass, 0, 255), 8)
						net.WriteBool(item.isPlayer)
						net.WriteBool(item.isDelayed == true)
						net.WriteUInt(math.Clamp(item.delaySecs or 0, 0, 255), 8)
					end
				net.Send(ply)

				-- Also sync per-NPC Trust scores toward this admin player so Trust is easy to inspect live!
				if THE_THING.GetTrust then
					local trustEntries = {}
					for _, npc in ipairs(ents.FindInSphere(ply:GetPos(), 1200)) do
						if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye"
							and not THE_THING.IsThingMonster(npc) and not THE_THING.IsInfected(npc) then
							local sc = THE_THING.GetTrust(npc, ply)
							local exposed = THE_THING.IsPlayerExposedToNPC and THE_THING.IsPlayerExposedToNPC(npc, ply) or false
							table.insert(trustEntries, { npc = npc, score = sc, exposed = exposed })
							if #trustEntries >= 40 then break end
						end
					end
					net.Start("TheThing_SyncTrustESP")
						net.WriteUInt(#trustEntries, 6)
						for _, te in ipairs(trustEntries) do
							net.WriteEntity(te.npc)
							net.WriteUInt(math.Clamp(math.Round(te.score), 0, 100), 7)
							net.WriteBool(te.exposed)
						end
					net.Send(ply)
				end
			end

			-- 2. Send tension heartbeat intensity (0..1)
			local intensity = 0
			if ply:Alive() then
				local pPos = ply:GetPos()
				for _, t in ipairs(activeThings) do
					local d = pPos:Distance(t:GetPos())
					if d < 900 then
						intensity = math.max(intensity, math.Clamp(1 - (d / 900), 0.15, 1.0))
					end
				end

				-- Subtle unease when standing very close to a hidden Imitation
				if intensity < 0.45 then
					for _, item in ipairs(hiddenList) do
						if item.ent ~= ply and IsValid(item.ent) then
							local d = pPos:Distance(item.ent:GetPos())
							if d < 320 then
								intensity = math.max(intensity, math.Clamp((1 - d / 320) * 0.42, 0.1, 0.42))
							end
						end
					end
				end

				-- Extra suspense when holding the heated Blood Test Kit near an untested dish
				local wep = ply:GetActiveWeapon()
				if IsValid(wep) and wep:GetClass() == "weapon_thing_bloodtest" and wep:GetNWFloat("WireHeatEnd", 0) > CurTime() then
					intensity = math.max(intensity, 0.55)
				end
			end

			net.Start("TheThing_HeartbeatState")
				net.WriteFloat(intensity)
			net.Send(ply)
		end
	end
end)

-- Cleanup & Player Death Clone Hook
hook.Add("PlayerDeath", "TheThing_OnPlayerDeath", function(victim, inflictor, attacker)
	if not IsValid(victim) then return end
	THE_THING.DelayedInfections[victim] = nil
	THE_THING.FluidSlowed[victim] = nil
	victim:SetNWFloat("TheThing_FluidSlowEnd", 0)
	if THE_THING.ResetTrustForPlayer then
		THE_THING.ResetTrustForPlayer(victim)
	elseif THE_THING.ClearExposedPlayer then
		THE_THING.ClearExposedPlayer(victim)
	end
	if THE_THING.PlayerDisguiseFaction then
		THE_THING.PlayerDisguiseFaction[victim] = nil
	end

	local wasInfected = THE_THING.InfectedPlayers[victim] ~= nil
	if wasInfected then
		THE_THING.ResetPlayerMutation(victim)
		THE_THING.InfectedPlayers[victim] = nil
		net.Start("TheThing_PlayerStatus")
			net.WriteBool(false)
			net.WriteBool(false)
			net.WriteUInt(0, 8)
			net.WriteString("")
		net.Send(victim)
	end

	local killedByThing = false
	if IsValid(attacker) then
		if THE_THING.IsThingMonster(attacker) then
			killedByThing = true
		elseif attacker:IsPlayer() and attacker ~= victim and attacker:GetNWBool("TheThing_PlayerTransformed", false) then
			killedByThing = true
		end
	end

	if killedByThing and THE_THING.CVars.PlayerClones:GetBool() then
		timer.Simple(0.35, function()
			if IsValid(victim) then
				THE_THING.SpawnPlayerClone(victim)
			end
		end)
	end
end)

hook.Add("PlayerDisconnected", "TheThing_OnPlayerDisconnect", function(ply)
	THE_THING.InfectedPlayers[ply] = nil
	THE_THING.PlayerDisguiseFaction[ply] = nil
	THE_THING.PlayerFactions[ply] = nil
	THE_THING.SubjectNames[ply] = nil
end)

-- Automatically sync newly spawned Combine & Rebel NPCs with player faction & disguise-shift exposure memory!
hook.Add("OnEntityCreated", "TheThing_SyncNewCombineRelationships", function(ent)
	timer.Simple(0.15, function()
		if not IsValid(ent) or not ent:IsNPC() or ent:GetClass() == "npc_bullseye" then return end
		local cls = ent:GetClass()
		if not COMBINE_NPC_CLASSES[cls] and not REBEL_NPC_CLASSES[cls] then return end
		for _, ply in ipairs(player.GetAll()) do
			if IsValid(ply) then
				THE_THING.ApplyPlayerFactionRelationships(ply)
			end
		end
	end)
end)

-- Periodic awareness pulse so armed uninfected NPCs react quickly to active Things & transformed players they spot
timer.Create("TheThing_WitnessAwarenessLoop", 0.5, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	for cls, _ in pairs(THE_THING.Config.ThingClasses) do
		for _, thing in ipairs(ents.FindByClass(cls)) do
			if IsValid(thing) and thing:Health() > 0 then
				if (not thing.GetIsTransformed or thing:GetIsTransformed()) and (not thing.GetIsFrozen or not thing:GetIsFrozen()) then
					THE_THING.AlertWitnessesToThing(thing, 850)
				end
			end
		end
	end

	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and ply:GetNWBool("TheThing_PlayerTransformed", false) then
			THE_THING.AlertWitnessesToThing(ply, 850)
		end
	end
end)

-- Blow Combine cover if a Combine-disguised Thing player attacks a Combine NPC
hook.Add("EntityTakeDamage", "TheThing_CombineDisguiseCoverCheck", function(target, dmginfo)
	if not IsValid(target) or not target:IsNPC() or not COMBINE_NPC_CLASSES[target:GetClass()] then return end
	local attacker = dmginfo:GetAttacker()
	if IsValid(attacker) and attacker:IsPlayer() and THE_THING.PlayerDisguiseFaction[attacker] == "combine" then
		THE_THING.BlowPlayerCover(attacker, "Your Combine disguise was blown when you attacked a Combine unit!")
	end
end)

hook.Add("EntityRemoved", "TheThing_OnEntityRemoved", function(ent)
	THE_THING.InfectedNPCs[ent] = nil
	THE_THING.DelayedInfections[ent] = nil
	THE_THING.FluidSlowed[ent] = nil
	THE_THING.SubjectNames[ent] = nil
end)

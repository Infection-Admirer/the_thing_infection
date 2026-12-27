-- The Thing: Outpost 31 Infection
-- Admin / Sandbox Outbreak Director commands & Spawnmenu Utilities handlers

THE_THING = THE_THING or {}

local function CanRunDirector(ply)
	if not IsValid(ply) then return true end -- dedicated server console
	if game.SinglePlayer() then return true end
	return ply:IsAdmin() or ply:IsSuperAdmin()
end

function THE_THING.StartSecretOutbreak(count, caller)
	count = math.Clamp(tonumber(count) or 1, 1, 12)

	local candidates = {}
	for _, ent in ipairs(ents.GetAll()) do
		if IsValid(ent) and (ent:IsNPC() or ent:GetClass() == "npc_thing_husky") and THE_THING.CanInfectNPC(ent) and not THE_THING.IsInfected(ent) then
			table.insert(candidates, ent)
		end
	end

	if #candidates == 0 then
		THE_THING.BroadcastRadio("[OUTPOST 31] No uninfected humanoid NPCs found on the map. Spawn some Citizens or Combine first!", Color(255, 120, 90))
		return 0
	end

	-- Shuffle candidates
	for i = #candidates, 2, -1 do
		local j = math.random(1, i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end

	local infectedCount = 0
	for i = 1, math.min(count, #candidates) do
		if THE_THING.InfectNPC(candidates[i], nil, true) then
			infectedCount = infectedCount + 1
		end
	end

	if infectedCount > 0 then
		THE_THING.BroadcastRadio(
			string.format("[OUTPOST 31] Biological anomaly detected. %d personnel may no longer be human...", infectedCount),
			Color(245, 185, 85)
		)
	end

	return infectedCount
end

function THE_THING.RevealAllHidden()
	local toErupt = {}
	for ent, _ in pairs(THE_THING.InfectedNPCs) do
		if IsValid(ent) then
			table.insert(toErupt, ent)
		end
	end

	local count = 0
	for _, ent in ipairs(toErupt) do
		if THE_THING.EruptEntity(ent) then
			count = count + 1
		end
	end

	for _, dog in ipairs(ents.FindByClass("npc_thing_dog")) do
		if IsValid(dog) and dog.TriggerEruption then
			dog:TriggerEruption()
			count = count + 1
		end
	end

	THE_THING.BroadcastRadio(
		string.format("[OUTPOST 31] CONTAINMENT BREACH! %d concealed Thing organism(s) revealed!", count),
		Color(255, 85, 75)
	)
	return count
end

function THE_THING.CureAll()
	local count = 0
	for ent, _ in pairs(table.Copy(THE_THING.InfectedNPCs)) do
		if THE_THING.CureEntity(ent) then
			count = count + 1
		end
	end
	for ply, _ in pairs(table.Copy(THE_THING.InfectedPlayers)) do
		if THE_THING.CureEntity(ply) then
			count = count + 1
		end
	end

	THE_THING.BroadcastRadio(
		string.format("[OUTPOST 31] Bio-purge complete. %d disguised subject(s) cleared.", count),
		Color(110, 235, 145)
	)
	return count
end

function THE_THING.KillAllThings()
	local count = 0
	for cls, _ in pairs(THE_THING.Config.ThingClasses) do
		for _, ent in ipairs(ents.FindByClass(cls)) do
			if IsValid(ent) then
				ent:Ignite(2)
				ent:Remove()
				count = count + 1
			end
		end
	end
	for _, dish in ipairs(ents.FindByClass("ent_thing_petridish")) do
		if IsValid(dish) then dish:Remove() end
	end
	for _, spawner in ipairs(ents.FindByClass("ent_thing_outbreak")) do
		if IsValid(spawner) then spawner:Remove() end
	end
	if istable(THE_THING.DormantCorpses) then
		for rag, _ in pairs(THE_THING.DormantCorpses) do
			if IsValid(rag) then rag:Remove() end
		end
		THE_THING.DormantCorpses = {}
	end
	if istable(THE_THING.PendingSeveredLimbs) then
		for prop, _ in pairs(THE_THING.PendingSeveredLimbs) do
			if IsValid(prop) then prop:Remove() end
		end
		THE_THING.PendingSeveredLimbs = {}
	end
	if istable(THE_THING.PlayDeadThings) then
		for rag, _ in pairs(THE_THING.PlayDeadThings) do
			if IsValid(rag) then rag:Remove() end
		end
		THE_THING.PlayDeadThings = {}
	end

	THE_THING.BroadcastRadio(
		string.format("[OUTPOST 31] Incinerated %d active Thing specimen(s) and cleaned lab samples.", count),
		Color(255, 155, 80)
	)
	return count
end

-- Console commands
concommand.Add("thing_start_outbreak", function(ply, cmd, args)
	if not CanRunDirector(ply) then return end
	THE_THING.StartSecretOutbreak(tonumber(args[1]) or 1, ply)
end)

concommand.Add("thing_reveal_all", function(ply)
	if not CanRunDirector(ply) then return end
	THE_THING.RevealAllHidden()
end)

concommand.Add("thing_cure_all", function(ply)
	if not CanRunDirector(ply) then return end
	THE_THING.CureAll()
end)

concommand.Add("thing_kill_all", function(ply)
	if not CanRunDirector(ply) then return end
	THE_THING.KillAllThings()
end)

-- Spawnmenu Utilities Panel net receiver
net.Receive("TheThing_DirectorAction", function(len, ply)
	if not CanRunDirector(ply) then return end
	local action = net.ReadString()
	local arg = net.ReadUInt(8)

	if action == "outbreak" then
		THE_THING.StartSecretOutbreak(math.max(1, arg), ply)
	elseif action == "reveal_all" then
		THE_THING.RevealAllHidden()
	elseif action == "cure_all" then
		THE_THING.CureAll()
	elseif action == "kill_all" then
		THE_THING.KillAllThings()
	end
end)

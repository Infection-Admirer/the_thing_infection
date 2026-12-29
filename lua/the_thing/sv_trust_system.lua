-- The Thing: Outpost 31 Infection
-- Deep Per-NPC Directional Trust System (Players & NPCs) + Disguise-Shift Memory
--
-- Tiers:
--   75..100  TRUSTED    - Follow/cooperate, trust warnings, guard allies
--   40..74   NEUTRAL    - Normal cautious behavior
--   15..39   DISTRUSTED - Glance/back away, refuse isolation, Scientist prioritizes blood test, Trapper plants traps nearby
--   0..14    HOSTILE    - Armed NPCs warn then open fire (D_HT, 99); unarmed NPCs flee and alert guards

THE_THING = THE_THING or {}
THE_THING.Trust = THE_THING.Trust or {} -- [observerNPC][subjectEnt] = record
THE_THING.ExposedToNPC = THE_THING.ExposedToNPC or {} -- [npc][ply] = true (NEVER forgotten even after Combine disguise shift!)
THE_THING.AlonePairs = THE_THING.AlonePairs or {} -- track pairs left alone together so deaths/disappearances drop trust in survivor
THE_THING.TrustSyncData = THE_THING.TrustSyncData or {}

local COMBINE_CLASSES = {
	["npc_combine_s"] = true,
	["npc_metropolice"] = true,
	["npc_hunter"] = true,
	["npc_stalker"] = true,
	["npc_turret_floor"] = true,
	["npc_manhack"] = true,
}

local function IsSameFaction(a, b)
	if not IsValid(a) or not IsValid(b) then return false end
	local function effFaction(ent)
		if ent:IsNPC() then
			return COMBINE_CLASSES[ent:GetClass()] and "combine" or "rebel"
		elseif ent:IsPlayer() then
			if not ent:GetNWBool("TheThing_PlayerTransformed", false) and THE_THING.PlayerDisguiseFaction and THE_THING.PlayerDisguiseFaction[ent] then
				return THE_THING.PlayerDisguiseFaction[ent]
			end
			return THE_THING.GetPlayerFaction and THE_THING.GetPlayerFaction(ent) or "rebel"
		end
		return "neutral"
	end
	local fa, fb = effFaction(a), effFaction(b)
	if fa == "neutral" or fb == "neutral" or THE_THING.TruceActive then return true end
	return fa == fb
end

local function IsEligibleObserver(npc)
	if not IsValid(npc) or not npc:IsNPC() or npc:Health() <= 0 then return false end
	local cls = npc:GetClass()
	if cls == "npc_bullseye" or THE_THING.IsThingMonster(npc) then return false end
	if THE_THING.Config.NonInfectableClasses[cls] then return false end
	if THE_THING.IsInfected(npc) then return false end
	return true
end

function THE_THING.EnsureTrustRecord(observer, subject)
	if not IsValid(observer) or not IsValid(subject) then return nil end
	THE_THING.Trust[observer] = THE_THING.Trust[observer] or {}
	local rec = THE_THING.Trust[observer][subject]
	if not rec then
		local isPrepper = (observer.ThingSpecialistRole == "prepper" or observer.ThingSpecialistRole == "combine_prepper")
		local baseScore = IsSameFaction(observer, subject) and (isPrepper and 45 or 60) or (isPrepper and 28 or 38)
		rec = {
			score = baseScore,
			lastUpdate = CurTime(),
			seenDisguiseShift = false,
			confirmedHostile = false,
			warnedAt = 0,
			lastReason = "",
		}
		THE_THING.Trust[observer][subject] = rec
	end
	return rec
end

function THE_THING.GetTrust(observer, subject)
	if not IsValid(observer) or not IsValid(subject) then return 50 end
	local rec = THE_THING.Trust[observer] and THE_THING.Trust[observer][subject]
	if not rec then
		local isPrepper = (observer.ThingSpecialistRole == "prepper" or observer.ThingSpecialistRole == "combine_prepper")
		return IsSameFaction(observer, subject) and (isPrepper and 45 or 60) or (isPrepper and 28 or 38)
	end
	return rec.score
end

function THE_THING.GetTrustTier(score)
	if score >= 75 then return "TRUSTED" end
	if score >= 40 then return "NEUTRAL" end
	if score >= 15 then return "DISTRUSTED" end
	return "HOSTILE"
end

-- Mark a player as permanently remembered as a Thing by this specific NPC witness (Combine disguises will NEVER fool them!)
function THE_THING.RememberExposedPlayer(observer, ply, reason)
	if not IsValid(observer) or not IsValid(ply) or not ply:IsPlayer() then return end
	if not IsEligibleObserver(observer) then return end

	THE_THING.ExposedToNPC[observer] = THE_THING.ExposedToNPC[observer] or {}
	THE_THING.ExposedToNPC[observer][ply] = true

	local rec = THE_THING.EnsureTrustRecord(observer, ply)
	if rec then
		rec.score = 0
		rec.seenDisguiseShift = true
		rec.confirmedHostile = true
		rec.lastReason = reason or "Saw Thing disguise shift!"
		rec.lastUpdate = CurTime()
	end

	if observer.AddEntityRelationship then
		observer:AddEntityRelationship(ply, D_HT, 99)
	end
	if observer.SetNPCState then
		observer:SetNPCState(NPC_STATE_COMBAT)
	end
	if observer.UpdateEnemyMemory then
		observer:UpdateEnemyMemory(ply, ply:GetPos())
	end
	if observer.SetEnemy then
		observer:SetEnemy(ply)
	end
end

function THE_THING.IsPlayerExposedToNPC(observer, ply)
	if not IsValid(observer) or not IsValid(ply) then return false end
	return THE_THING.ExposedToNPC[observer] and THE_THING.ExposedToNPC[observer][ply] == true or false
end

function THE_THING.ClearExposedPlayer(ply)
	if not IsValid(ply) then return end
	for obs, map in pairs(THE_THING.ExposedToNPC) do
		if IsValid(obs) and map then
			map[ply] = nil
		end
	end
end

-- Full trust & hostility reset when a player dies or respawns so NPCs never hold grudges across lives!
function THE_THING.ResetTrustForPlayer(ply)
	if not SERVER or not IsValid(ply) or not ply:IsPlayer() then return end

	for obs, map in pairs(THE_THING.Trust) do
		if map then
			map[ply] = nil
		end
	end

	THE_THING.ClearExposedPlayer(ply)

	THE_THING.AlonePairs[ply] = nil
	for ent, pair in pairs(THE_THING.AlonePairs) do
		if pair and pair.partner == ply then
			THE_THING.AlonePairs[ent] = nil
		end
	end

	ply._NextAimTrustDrop = nil
	ply._NextCorpseTrustDrop = nil
	ply._NextFFTrustPenalty = nil

	if THE_THING.PlayerDisguiseFaction then
		THE_THING.PlayerDisguiseFaction[ply] = nil
	end

	if THE_THING.ConsoleAlerts then
		for i = #THE_THING.ConsoleAlerts, 1, -1 do
			local a = THE_THING.ConsoleAlerts[i]
			if a and a.suspect == ply then
				table.remove(THE_THING.ConsoleAlerts, i)
			end
		end
	end

	if THE_THING.Specialists then
		for _, rec in pairs(THE_THING.Specialists) do
			if rec and (THE_THING.IsSecurityRole and THE_THING.IsSecurityRole(rec.role) or rec.role == "security") and rec.interceptTarget == ply then
				rec.state = "returning"
				rec.interceptTarget = nil
				rec.interceptPos = nil
				rec.interceptType = nil
				rec.nextMove = 0
			end
		end
	end

	for _, npc in ipairs(ents.GetAll()) do
		if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye"
			and not (THE_THING.IsThingMonster and THE_THING.IsThingMonster(npc)) then
			if npc.ClearEnemyMemory then npc:ClearEnemyMemory(ply) end
			if npc.GetEnemy and npc:GetEnemy() == ply then
				if npc.SetEnemy then npc:SetEnemy(NULL) end
				if npc.SetNPCState and npc:GetNPCState() == NPC_STATE_COMBAT then
					npc:SetNPCState(NPC_STATE_ALERT)
				end
				if npc.SetSchedule then npc:SetSchedule(SCHED_IDLE_STAND) end
			end
		end
	end

	if THE_THING.ApplyPlayerFactionRelationships then
		THE_THING.ApplyPlayerFactionRelationships(ply)
	end
end

hook.Add("PlayerDeath", "TheThing_ResetTrustOnPlayerDeath", function(victim)
	THE_THING.ResetTrustForPlayer(victim)
end)

hook.Add("PlayerSpawn", "TheThing_ResetTrustOnPlayerSpawn", function(ply)
	THE_THING.ResetTrustForPlayer(ply)
	timer.Simple(0.15, function()
		if IsValid(ply) and ply:Alive() then
			THE_THING.ResetTrustForPlayer(ply)
		end
	end)
end)

hook.Add("PlayerDisconnected", "TheThing_ResetTrustOnDisconnect", function(ply)
	for obs, map in pairs(THE_THING.Trust) do
		if map then map[ply] = nil end
	end
	for obs, map in pairs(THE_THING.ExposedToNPC) do
		if map then map[ply] = nil end
	end
	THE_THING.AlonePairs[ply] = nil
end)

function THE_THING.ModifyTrust(observer, subject, delta, reason)
	if not SERVER or not IsEligibleObserver(observer) or not IsValid(subject) then return 50 end
	if observer == subject then return 100 end
	if THE_THING.IsThingMonster(subject) then return 0 end

	local rec = THE_THING.EnsureTrustRecord(observer, subject)
	if not rec then return 50 end

	-- Permanent disguise-shift memory cannot be rehabilitated back to positive trust by minor gains!
	if rec.seenDisguiseShift and delta > 0 then
		return 0
	end

	local prev = rec.score
	-- Doomsday Preppers gain positive trust much more slowly (0.35x) while keeping full suspicion penalties!
	if delta > 0 and (observer.ThingSpecialistRole == "prepper" or observer.ThingSpecialistRole == "combine_prepper") then
		delta = math.max(1, math.Round(delta * 0.35))
	end
	rec.score = math.Clamp(rec.score + delta, 0, 100)
	rec.lastUpdate = CurTime()
	if reason and reason ~= "" then
		rec.lastReason = reason
	end

	if rec.score <= 0 and not rec.confirmedHostile and delta < 0 then
		rec.confirmedHostile = true
		if subject:IsPlayer() then
			THE_THING.ExposedToNPC[observer] = THE_THING.ExposedToNPC[observer] or {}
			THE_THING.ExposedToNPC[observer][subject] = true
		end
	end

	-- React immediately when crossing down into HOSTILE!
	if rec.score < 15 and prev >= 15 then
		local isArmed = THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(observer) or COMBINE_CLASSES[observer:GetClass()]
		local isCombine = COMBINE_CLASSES[observer:GetClass()]
		observer:EmitSound(isCombine and "npc/combine_soldier/vo/contact.wav" or "vo/npc/male01/watchout.wav", 86, math.random(95, 108), 0.92)
		if subject:IsPlayer() and reason and reason ~= "" then
			if THE_THING.NotifyPlayer then
				THE_THING.NotifyPlayer(subject, string.format("[TRUST] %s no longer trusts you (%d/100 — %s)!", THE_THING.GetSubjectName(observer), rec.score, reason))
			else
				subject:ChatPrint(string.format("[TRUST] %s no longer trusts you (%d/100 — %s)!", THE_THING.GetSubjectName(observer), rec.score, reason))
			end
		end
		if isArmed and observer.AddEntityRelationship then
			observer:AddEntityRelationship(subject, D_HT, 99)
			if observer.UpdateEnemyMemory then observer:UpdateEnemyMemory(subject, subject:GetPos()) end
			if observer.SetEnemy then observer:SetEnemy(subject) end
			if observer.SetNPCState then observer:SetNPCState(NPC_STATE_COMBAT) end
		end
	elseif rec.score >= 75 and prev < 75 and observer.AddEntityRelationship and not rec.confirmedHostile then
		-- Restored trust clears accidental suspicion!
		if IsSameFaction(observer, subject) or THE_THING.TruceActive then
			observer:AddEntityRelationship(subject, D_LI, 99)
			if observer.GetEnemy and observer:GetEnemy() == subject and observer.ClearEnemyMemory then
				observer:ClearEnemyMemory(subject)
			end
		end
	end

	return rec.score
end

-- Broadcast a trust change to all eligible uninfected NPCs with clear line-of-sight (or close proximity) to pos
function THE_THING.BroadcastWitnessedTrust(subject, pos, radius, delta, reason, requireSight)
	if not SERVER or not IsValid(subject) then return 0 end
	pos = pos or subject:WorldSpaceCenter()
	radius = radius or 680
	requireSight = (requireSight ~= false)
	local affected = 0

	for _, npc in ipairs(ents.FindInSphere(pos, radius)) do
		if IsEligibleObserver(npc) and npc ~= subject then
			local ok = true
			if requireSight and THE_THING.HasClearSight then
				ok = THE_THING.HasClearSight(npc:EyePos(), pos, { npc, subject })
			end
			if ok then
				THE_THING.ModifyTrust(npc, subject, delta, reason)
				affected = affected + 1
			end
		end
	end
	return affected
end

-- Check the lowest trust score ANY live eligible NPC holds toward a subject (used by Trappers & Scientists!)
function THE_THING.GetLowestTrustToward(subject, maxRadius, fromPos)
	if not IsValid(subject) then return 50, nil end
	local pos = fromPos or subject:GetPos()
	local lowest = 100
	local worstObs = nil
	local found = false

	for obs, map in pairs(THE_THING.Trust) do
		if IsEligibleObserver(obs) and (not maxRadius or obs:GetPos():DistToSqr(pos) <= maxRadius * maxRadius) then
			local rec = map and map[subject]
			if rec then
				found = true
				if rec.score < lowest then
					lowest = rec.score
					worstObs = obs
				end
			end
		end
	end
	if not found then return 55, nil end
	return lowest, worstObs
end

-- Find the most distrusted living NPC or Player within radius of observer (for Scientist blood-test priority & Trapper defense!)
function THE_THING.FindMostDistrustedNear(observer, radius, filterFunc)
	if not IsValid(observer) then return nil, 100 end
	local oPos = observer:GetPos()
	local bestEnt, bestScore = nil, 100

	local function consider(cand)
		if not IsValid(cand) or cand == observer then return end
		if cand:IsPlayer() and (not cand:Alive() or (THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers())) then return end
		if cand:IsNPC() and (cand:Health() <= 0 or not THE_THING.CanInfectNPC(cand)) then return end
		if filterFunc and not filterFunc(cand) then return end
		local score = THE_THING.GetTrust(observer, cand)
		if score < bestScore then
			bestScore = score
			bestEnt = cand
		end
	end

	for _, ply in ipairs(player.GetAll()) do
		if ply:GetPos():DistToSqr(oPos) <= radius * radius then consider(ply) end
	end
	for _, ent in ipairs(ents.FindInSphere(oPos, radius)) do
		if ent:IsNPC() then consider(ent) end
	end

	return bestEnt, bestScore
end

-- Hook: Hurting an uninfected ally drops Trust sharply (-60 -> immediate Hostile!)
hook.Add("EntityTakeDamage", "TheThing_TrustFriendlyFire", function(target, dmginfo)
	if not IsValid(target) or (not target:IsNPC() and not target:IsPlayer()) then return end
	if THE_THING.IsThingMonster(target) or THE_THING.IsInfected(target) then return end
	local atk = dmginfo:GetAttacker()
	if not IsValid(atk) or atk == target or (not atk:IsPlayer() and not atk:IsNPC()) then return end
	if THE_THING.IsThingMonster(atk) then return end
	if dmginfo:GetDamage() < 4 then return end

	-- Friendly fire on same-faction / truce ally!
	if target:IsNPC() and IsSameFaction(target, atk) then
		local now = CurTime()
		if now >= (atk._NextFFTrustPenalty or 0) then
			atk._NextFFTrustPenalty = now + 1.0
			THE_THING.BroadcastWitnessedTrust(atk, target:WorldSpaceCenter(), 680, -60, "Attacked an ally", true)
			if IsEligibleObserver(target) then
				THE_THING.ModifyTrust(target, atk, -65, "Shot me!")
			end
		end
	end
end)

-- Hook: Killing an active Thing raises Trust (+25) among witnesses!
hook.Add("OnNPCKilled", "TheThing_TrustThingKill", function(victim, attacker, inflictor)
	if not IsValid(victim) then return end
	if THE_THING.IsThingMonster(victim) and IsValid(attacker) and (attacker:IsPlayer() or attacker:IsNPC()) then
		THE_THING.BroadcastWitnessedTrust(attacker, victim:WorldSpaceCenter(), 820, 25, "Killed a Thing", true)
	end
	-- Track disappearance/death of someone who was recently alone with another actor (only if NOT openly killed by a revealed Thing!)
	local pairKey = THE_THING.AlonePairs[victim]
	if pairKey and IsValid(pairKey.partner) and (CurTime() - (pairKey.lastSeen or 0)) < 18.0 then
		local suspect = pairKey.partner
		local openlyKilledByThing = IsValid(attacker) and THE_THING.IsThingMonster(attacker)
		if suspect ~= victim and not openlyKilledByThing and not THE_THING.IsThingMonster(suspect) then
			THE_THING.BroadcastWitnessedTrust(suspect, victim:WorldSpaceCenter(), 1400, -30, "Alone with a missing/dead ally", false)
		end
	end
	THE_THING.AlonePairs[victim] = nil
end)

hook.Add("EntityRemoved", "TheThing_TrustCleanup", function(ent)
	THE_THING.Trust[ent] = nil
	THE_THING.ExposedToNPC[ent] = nil
	THE_THING.AlonePairs[ent] = nil
	for obs, map in pairs(THE_THING.Trust) do
		if map then map[ent] = nil end
	end
	for obs, map in pairs(THE_THING.ExposedToNPC) do
		if map then map[ent] = nil end
	end
end)

-- Main Trust Behavior Loop (1.0s):
--   - Distrusted NPCs back away, watch closely, refuse isolation
--   - Hostile NPCs warn & open fire (armed) or flee (unarmed)
--   - Aiming weapons closely at allies lowers trust
--   - Lingering beside unburned Thing corpses lowers trust
--   - Track alone-pairs for disappearance suspicion
--   - Trusted allies share warnings (NPC-to-NPC gossip!)
timer.Create("TheThing_TrustBehaviorLoop", 1.0, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local now = CurTime()
	local ignorePlayers = THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers() or false

	local observers = {}
	for _, ent in ipairs(ents.GetAll()) do
		if IsEligibleObserver(ent) then
			table.insert(observers, ent)
		end
	end

	-- 1. Check aiming weapons at allies & lingering near unburned Thing corpses
	local activeDormant = {}
	if THE_THING.DormantCorpses then
		for rag, rec in pairs(THE_THING.DormantCorpses) do
			if IsValid(rag) and not rec.burned and not rag:IsOnFire() then
				table.insert(activeDormant, rag)
			end
		end
	end

	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and not ignorePlayers then
			-- Aiming a combat weapon directly at a friendly NPC at close range
			if THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(ply) then
				local tr = util.TraceLine({
					start = ply:GetShootPos(),
					endpos = ply:GetShootPos() + ply:GetAimVector() * 290,
					filter = ply,
				})
				if IsValid(tr.Entity) and IsEligibleObserver(tr.Entity) and IsSameFaction(tr.Entity, ply) then
					if now >= (ply._NextAimTrustDrop or 0) then
						ply._NextAimTrustDrop = now + 2.4
						local sc = THE_THING.ModifyTrust(tr.Entity, ply, -10, "Aiming weapon at ally")
						if sc < 40 and sc >= 15 then
							tr.Entity:EmitSound("vo/npc/male01/waitingsomebody.wav", 76, math.random(95, 108), 0.85)
						end
					end
				end
			end

			-- Lingering beside an unburned Thing corpse without burning it!
			if #activeDormant > 0 and now >= (ply._NextCorpseTrustDrop or 0) then
				for _, rag in ipairs(activeDormant) do
					if ply:GetPos():DistToSqr(rag:WorldSpaceCenter()) < (125 * 125) then
						ply._NextCorpseTrustDrop = now + 4.5
						THE_THING.BroadcastWitnessedTrust(ply, ply:WorldSpaceCenter(), 640, -12, "Lingering near unburned Thing corpse", true)
						break
					end
				end
			end
		end
	end

	-- 2. Track isolated pairs (2 people alone within 340u with 0 other witnesses)
	local living = {}
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and not ignorePlayers then table.insert(living, ply) end
	end
	for _, npc in ipairs(ents.GetAll()) do
		if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye" and not THE_THING.IsThingMonster(npc) then
			table.insert(living, npc)
		end
	end

	for _, a in ipairs(living) do
		local near = {}
		local aPos = a:GetPos()
		for _, b in ipairs(living) do
			if b ~= a and aPos:DistToSqr(b:GetPos()) < (340 * 340) then
				table.insert(near, b)
				if #near > 1 then break end
			end
		end
		if #near == 1 then
			THE_THING.AlonePairs[a] = { partner = near[1], lastSeen = now }
		end
	end

	-- 3. Apply per-NPC behavioral reactions based on Trust scores!
	for _, obs in ipairs(observers) do
		local oPos = obs:GetPos()
		local map = THE_THING.Trust[obs]
		if map then
			local isArmed = THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(obs) or COMBINE_CLASSES[obs:GetClass()]
			local isCombine = COMBINE_CLASSES[obs:GetClass()]

			for subj, rec in pairs(map) do
				if not IsValid(subj) or (subj:IsPlayer() and (not subj:Alive() or ignorePlayers)) or (subj:IsNPC() and subj:Health() <= 0) then
					map[subj] = nil
				else
					local dSq = oPos:DistToSqr(subj:GetPos())
					if dSq < (580 * 580) and THE_THING.HasClearSight and THE_THING.HasClearSight(obs:EyePos(), subj:WorldSpaceCenter(), { obs, subj }) then
						if rec.score < 15 or rec.confirmedHostile then
							-- HOSTILE: Armed NPC warns once then fires; Unarmed flees!
							if isArmed and obs.AddEntityRelationship then
								obs:AddEntityRelationship(subj, D_HT, 99)
								if obs.UpdateEnemyMemory then obs:UpdateEnemyMemory(subj, subj:GetPos()) end
								if obs.SetEnemy then obs:SetEnemy(subj) end
								if obs.SetNPCState then obs:SetNPCState(NPC_STATE_COMBAT) end
							elseif obs.SetLastPosition and obs.SetSchedule then
								local away = (oPos - subj:GetPos()); away.z = 0
								if away:LengthSqr() < 1 then away = Vector(1, 0, 0) else away:Normalize() end
								obs:SetLastPosition(oPos + away * 320)
								obs:SetSchedule(SCHED_FORCED_GO_RUN)
							end

							-- NPC-to-NPC Gossip: warn nearby allies within 480u about this confirmed suspect!
							if now >= (rec.nextGossip or 0) then
								rec.nextGossip = now + 8.0
								for _, ally in ipairs(observers) do
									if ally ~= obs and ally ~= subj and ally:GetPos():DistToSqr(oPos) < (480 * 480) then
										if THE_THING.GetTrust(ally, obs) >= 45 then
											THE_THING.ModifyTrust(ally, subj, -25, "Warned by " .. THE_THING.GetSubjectName(obs))
											if rec.seenDisguiseShift and subj:IsPlayer() then
												THE_THING.RememberExposedPlayer(ally, subj, "Allied witness reported disguise shift!")
											end
										end
									end
								end
							end

						elseif rec.score < 40 then
							-- DISTRUSTED: Watch closely & back away if suspect approaches within 135u!
							if not IsValid(obs.GetEnemy and obs:GetEnemy()) then
								local look = subj:GetPos() - oPos; look.z = 0
								if look:LengthSqr() > 4 then
									obs:SetAngles(Angle(0, look:Angle().y, 0))
								end
								if dSq < (135 * 135) and obs.SetLastPosition and obs.SetSchedule and now >= (obs.NextDistrustBack or 0) then
									obs.NextDistrustBack = now + 1.5
									local away = (oPos - subj:GetPos()); away.z = 0
									if away:LengthSqr() < 1 then away = -obs:GetForward(); away.z = 0 end
									away:Normalize()
									obs:SetLastPosition(oPos + away * 155)
									obs:SetSchedule(SCHED_FORCED_GO)
									if now >= (rec.warnedAt or 0) then
										rec.warnedAt = now + 6.5
										obs:EmitSound(isCombine and "npc/combine_soldier/vo/alert1.wav" or "vo/npc/male01/waitingsomebody.wav", 76, math.random(94, 108), 0.85)
									end
								end
							end
						end
					end
				end
			end
		end
	end
end)

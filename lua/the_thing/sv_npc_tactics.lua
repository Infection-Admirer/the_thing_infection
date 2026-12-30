-- The Thing: Outpost 31 Infection
-- Global NPC Squad Tactics:
--   1. NPC Flamethrower Wielding & Pressurized Flame Firing
--   2. Out-of-CQC Corpse Burning by Flamethrower-Equipped NPCs
--   3. Shooting Explosives Near Active Things in Combat
--   4. Combine & Resistance Temporary Truce while ANY Active Thing exists
--   5. NPC Panic, Hide in Another Room & Ally Comforting (or 60s timeout)
--   6. Autonomous NPC Roaming & Door Opening/Closing (thing_npc_autoroam_doors)

THE_THING = THE_THING or {}

THE_THING.PanickedNPCs = THE_THING.PanickedNPCs or {} -- [npc] = { endTime, hidePos, hideArrived }
THE_THING.TruceActive = THE_THING.TruceActive or false
THE_THING.TruceClearSince = THE_THING.TruceClearSince or 0
THE_THING.TruceSawQuiet = THE_THING.TruceSawQuiet or false

function THE_THING.HasUnburnedThingCorpses()
	if not THE_THING.DormantCorpses then return false end
	for rag, rec in pairs(THE_THING.DormantCorpses) do
		if IsValid(rag) and (not rec or not rec.burned) and not rag:IsOnFire() then
			return true
		end
	end
	return false
end

function THE_THING.IsEveryoneClearedForTruceEnd(combineNPCs, rebelNPCs)
	if THE_THING.HasUnburnedThingCorpses() then
		return false, "unburned_corpses"
	end

	local survivors = {}
	local observers = {}
	local seen = {}

	local function addNPCList(list)
		for _, npc in ipairs(list or {}) do
			if IsValid(npc) and npc:Health() > 0 and not seen[npc] then
				seen[npc] = true
				if THE_THING.CanInfectNPC and THE_THING.CanInfectNPC(npc) then
					table.insert(survivors, npc)
				end
				if not (THE_THING.IsInfected and THE_THING.IsInfected(npc)) then
					table.insert(observers, npc)
				end
			end
		end
	end
	addNPCList(combineNPCs)
	addNPCList(rebelNPCs)

	local playerInfOn = (not THE_THING.CVars or not THE_THING.CVars.PlayerInfection) or THE_THING.CVars.PlayerInfection:GetBool()
	local ignorePlayers = THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers() or false
	if playerInfOn and not ignorePlayers then
		for _, ply in ipairs(player.GetAll()) do
			if IsValid(ply) and ply:Alive() and not ply:IsFlagSet(FL_NOTARGET) then
				table.insert(survivors, ply)
			end
		end
	end

	for _, ent in ipairs(survivors) do
		local isCleared = THE_THING.ClearedSubjects and THE_THING.ClearedSubjects[ent] == true
		local hasTrustedObs = false

		for _, obs in ipairs(observers) do
			if obs ~= ent then
				if ent:IsPlayer() and THE_THING.IsPlayerExposedToNPC and THE_THING.IsPlayerExposedToNPC(obs, ent) then
					return false, "exposed_player"
				end
				local tRec = THE_THING.Trust and THE_THING.Trust[obs] and THE_THING.Trust[obs][ent]
				if tRec then
					if tRec.confirmedHostile or tRec.seenDisguiseShift or (tRec.score or 0) < 40 then
						return false, "distrusted_survivor"
					end
					if ent:IsPlayer() and (tRec.score or 0) >= 75 then
						hasTrustedObs = true
					end
				end
			end
		end

		if not isCleared and not (ent:IsPlayer() and hasTrustedObs) then
			return false, "uncleared_survivor"
		end
	end

	return true, "all_clear"
end

local COMBINE_CLASSES = {
	["npc_combine_s"] = true,
	["npc_metropolice"] = true,
	["npc_turret_floor"] = true,
	["npc_hunter"] = true,
}

local REBEL_CLASSES = {
	["npc_citizen"] = true,
	["npc_alyx"] = true,
	["npc_barney"] = true,
	["npc_monk"] = true,
	["npc_kleiner"] = true,
	["npc_eli"] = true,
	["npc_mossman"] = true,
	["npc_odessa"] = true,
	["npc_vortigaunt"] = true,
}

local DOOR_CLASSES = {
	["func_door"] = true,
	["func_door_rotating"] = true,
	["prop_door_rotating"] = true,
}

-- Register weapon_thing_flamethrower, combine flamer & NPC-animated .357 Revolver in GMod's NPC Weapons Spawnmenu override list!
list.Add("NPCUsableWeapons", { class = "weapon_thing_flamethrower", title = "Outpost 31 M2 Flamethrower" })
list.Add("NPCUsableWeapons", { class = "weapon_thing_combine_flamer", title = "Combine Pulse-Flamer" })
list.Add("NPCUsableWeapons", { class = "weapon_thing_revolver", title = "Outpost .357 Revolver (Animated)" })

-- Automatically replace broken HL2 player-only weapon_357 on npc_citizen with our smooth pistol-animated weapon_thing_revolver!
hook.Add("OnEntityCreated", "TheThing_FixNPCRevolverAnims", function(ent)
	timer.Simple(0.05, function()
		if not IsValid(ent) or not ent:IsNPC() then return end
		local wep = ent:GetActiveWeapon()
		if IsValid(wep) and wep:GetClass() == "weapon_357" then
			ent:Give("weapon_thing_revolver")
		end
	end)
end)

function THE_THING.NPCHasFlamethrower(npc)
	if not IsValid(npc) or not npc:IsNPC() then return false end
	if npc.ThingHasFlamethrower then return true end
	local wep = npc:GetActiveWeapon()
	return IsValid(wep) and (wep:GetClass() == "weapon_thing_flamethrower" or wep:GetClass() == "weapon_thing_combine_flamer")
end

-- Fire a real pressurized flame stream from an NPC carrying a flamethrower!
function THE_THING.FireNPCFlamethrowerBurst(npc, targetPos)
	if not SERVER or not IsValid(npc) or not targetPos then return end
	if THE_THING.CVars and THE_THING.CVars.FlamethrowerMisfire and THE_THING.CVars.FlamethrowerMisfire:GetBool() then
		if CurTime() < (npc.ThingFlameMisfireUntil or 0) then return end
		if CurTime() >= (npc.NextNPCMisfireRoll or 0) then
			npc.NextNPCMisfireRoll = CurTime() + 1.4
			local chance = THE_THING.CVars.FlamethrowerMisfireChance and THE_THING.CVars.FlamethrowerMisfireChance:GetFloat() or 0.12
			if math.Rand(0, 1) < chance then
				npc.ThingFlameMisfireUntil = CurTime() + 1.5
				npc:EmitSound("weapons/clipempty_rifle.wav", 78, math.random(76, 92), 0.9)
				return
			end
		end
	end
	local origin = npc:EyePos() - Vector(0, 0, 8) + npc:GetForward() * 20
	local dir = (targetPos - origin)
	local dist = dir:Length()
	if dist < 4 then return end
	dir = dir / dist

	-- Face target smoothly
	local yaw = dir:Angle().y
	npc:SetAngles(Angle(0, yaw, 0))

	if not npc.NextNPCFlameSound or CurTime() > npc.NextNPCFlameSound then
		npc.NextNPCFlameSound = CurTime() + 0.55
		npc:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 84, math.random(92, 108), 0.8)
	end

	local wep = npc:GetActiveWeapon()
	local isCombineFlamer = IsValid(wep) and wep:GetClass() == "weapon_thing_combine_flamer"

	net.Start("TheThing_NPCFlameFX")
		net.WriteVector(origin)
		net.WriteVector(dir)
		net.WriteBool(isCombineFlamer)
	net.Broadcast()

	-- Apply burn damage & ignition along the tighter pressurized liquid-napalm arc
	local maxRange = math.min(340, dist + 35)
	local arc = THE_THING.TraceLiquidFlameArc(origin, dir, maxRange, isCombineFlamer and 24 or 34, npc)
	for _, ent in ipairs(ents.FindInSphere(origin + dir * (maxRange * 0.52), maxRange * 0.6)) do
		if IsValid(ent) and ent ~= npc then
			local cls = ent:GetClass()
			local isCorpse = THE_THING.IsThingCorpseEntity and THE_THING.IsThingCorpseEntity(ent)
			if THE_THING.IsThingMonster(ent) or isCorpse or cls == "ent_thing_dynamite_stick" then
				local center = ent:WorldSpaceCenter()
				local arcDist, frac = THE_THING.DistToArcSegments(center, arc.points)
				if arcDist <= Lerp(frac, 18, 28) then
					local visTr = util.TraceLine({
						start = origin,
						endpos = center,
						filter = { npc, ent },
						mask = MASK_SOLID_BRUSHONLY,
					})
					if not visTr.Hit then
						if isCorpse then
							THE_THING.BurnCorpseEntity(ent, 5)
						else
							local dmg = DamageInfo()
							dmg:SetDamage(10)
							dmg:SetDamageType(isCombineFlamer and bit.bor(DMG_BURN, DMG_PLASMA) or DMG_BURN)
							dmg:SetAttacker(npc)
							dmg:SetInflictor(IsValid(wep) and wep or npc)
							dmg:SetDamagePosition(center)
							ent:TakeDamageInfo(dmg)
							if ent.Ignite and not ent:IsOnFire() then
								ent:Ignite(5)
							end
						end
					end
				end
			end
		end
	end

	-- Only drop a burning napalm patch when target is safely away (>= 165u) so NPCs don't light their own boots!
	if dist >= 165 and math.Rand(0, 1) < 0.22 then
		local tr = util.TraceLine({
			start = targetPos + Vector(0, 0, 18),
			endpos = targetPos - Vector(0, 0, 96),
			filter = npc,
			mask = MASK_SOLID_BRUSHONLY,
		})
		if tr.Hit then
			local patch = ents.Create("ent_thing_fire_patch")
			if IsValid(patch) then
				patch:SetPos(tr.HitPos + Vector(0, 0, 2))
				patch.FireOwner = npc
				patch:Spawn()
			end
		end
	end
end

-- Throw a Molotov Cocktail from a specialist NPC (with safe distance & clear throw-arc hull check so they never blow it up in their own face!)
function THE_THING.NPCThrowMolotov(npc, targetPos)
	if not SERVER or not IsValid(npc) or not targetPos then return false end
	local startPos = npc:EyePos() + npc:GetForward() * 24
	local diff = targetPos - startPos
	local dist = diff:Length()
	if dist < 290 or dist > 920 then return false end

	local dir = diff / dist
	-- Verify clear throwing corridor in front & slightly above so Molotov never hits a nearby doorframe or low ceiling!
	local trArc = util.TraceHull({
		start = startPos,
		endpos = startPos + dir * 185 + Vector(0, 0, 26),
		mins = Vector(-8, -8, -8),
		maxs = Vector(8, 8, 8),
		filter = npc,
		mask = MASK_SOLID,
	})
	if trArc.Hit then return false end

	local proj = ents.Create("ent_thing_molotov_proj")
	if not IsValid(proj) then return false end
	proj:SetPos(startPos)
	proj:SetAngles(diff:Angle())
	proj:SetOwner(npc)
	proj.ThrowOwner = npc
	proj:Spawn()
	proj:Activate()

	local phys = proj:GetPhysicsObject()
	if IsValid(phys) then
		local speed = math.Clamp(dist * 1.38, 440, 1060)
		local lift = math.Clamp(165 + (dist - 400) * 0.14, 165, 245)
		phys:SetVelocity(dir * speed + Vector(0, 0, lift))
		phys:AddAngleVelocity(Vector(180, 260, 90))
	end
	npc:EmitSound("weapons/slam/throw.wav", 80, math.random(95, 110), 0.9)
	return true
end

-- Check if a prop/entity is an explosive hazard NPCs should shoot near Things
local function IsShootableExplosive(ent)
	if not IsValid(ent) then return false end
	local cls = ent:GetClass()
	if cls == "ent_thing_fuelcan" or cls == "ent_thing_dynamite_stick" then
		return not ent.HasExploded
	end
	if cls == "prop_physics" then
		local mdl = string.lower(ent:GetModel() or "")
		if string.find(mdl, "oildrum001_explosive", 1, true)
			or string.find(mdl, "gascan", 1, true)
			or string.find(mdl, "propane", 1, true) then
			return true
		end
	end
	return false
end

-- Trigger NPC Panic (run into another room/corner & cower until comforted by another NPC or 60s passes!)
function THE_THING.TriggerNPCPanic(npc, threatPos)
	if not SERVER or not IsValid(npc) or not npc:IsNPC() or npc:Health() <= 0 then return false end
	if THE_THING.IsInfected(npc) or THE_THING.PanickedNPCs[npc] then return false end
	if npc.ThingSpecialistRole then return false end -- hardened specialists hold the line!
	if CurTime() < (npc.NextPanicAllowed or 0) then return false end

	npc.NextPanicAllowed = CurTime() + 90
	local nPos = npc:GetPos()
	local away = threatPos and (nPos - threatPos) or VectorRand()
	away.z = 0
	if away:LengthSqr() < 1 then away = Vector(1, 0, 0) end
	away:Normalize()

	-- Pick a hiding spot in another room/corner (~380-520u away)
	local hidePos = nPos + away * 420
	if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
		local areas = navmesh.Find(nPos + away * 380, 320, 64, 64)
		if areas and #areas > 0 then
			local picked = areas[math.random(#areas)]
			if IsValid(picked) then hidePos = picked:GetRandomPoint() end
		end
	else
		local tr = util.TraceLine({
			start = nPos + Vector(0, 0, 32),
			endpos = nPos + away * 460 + Vector(0, 0, 32),
			filter = npc,
			mask = MASK_NPCSOLID_BRUSHONLY,
		})
		hidePos = tr.HitPos - away * 32
	end

	THE_THING.PanickedNPCs[npc] = {
		endTime = CurTime() + 60.0,
		hidePos = hidePos,
		arrived = false,
	}

	npc:EmitSound("vo/npc/male01/ohno.wav", 80, math.random(95, 108), 0.9)
	if npc.SetLastPosition and npc.SetSchedule then
		npc:SetLastPosition(hidePos)
		npc:SetSchedule(SCHED_FORCED_GO_RUN)
	end
	return true
end

function THE_THING.ComfortPanickedNPC(panicked, comforter)
	if not IsValid(panicked) or not THE_THING.PanickedNPCs[panicked] then return false end
	THE_THING.PanickedNPCs[panicked] = nil
	if IsValid(comforter) then
		comforter:EmitSound("vo/npc/male01/ok01.wav", 78, math.random(96, 106), 0.85)
		if THE_THING.ModifyTrust then
			THE_THING.ModifyTrust(panicked, comforter, 18, "Comforted while panicked")
		end
	end
	panicked:EmitSound("vo/npc/male01/answer02.wav", 76, math.random(96, 108), 0.8)
	if panicked.SetSchedule then
		panicked:SetSchedule(SCHED_IDLE_STAND)
	end
	return true
end

-- 1. FAST LOOP (0.22s): NPC Flamethrower firing at Things & out-of-CQC corpse burning!
timer.Create("TheThing_NPCFlamethrowerLoop", 0.22, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local activeThings = {}
	for cls, _ in pairs(THE_THING.Config.ThingClasses) do
		for _, t in ipairs(ents.FindByClass(cls)) do
			if IsValid(t) and t:Health() > 0 and (not t.GetIsTransformed or t:GetIsTransformed()) and (not t.GetIsFrozen or not t:GetIsFrozen()) then
				table.insert(activeThings, t)
			end
		end
	end

	for _, npc in ipairs(ents.GetAll()) do
		if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and THE_THING.NPCHasFlamethrower(npc) and not THE_THING.IsInfected(npc) then
			local nPos = npc:GetPos()
			-- Find nearest visible Thing
			local nearThing, nearDist = nil, 460
			for _, t in ipairs(activeThings) do
				local d = nPos:Distance(t:GetPos())
				if d < nearDist and THE_THING.HasClearSight(npc:EyePos(), t:WorldSpaceCenter(), { npc, t }) then
					nearDist = d
					nearThing = t
				end
			end

			if IsValid(nearThing) then
				if nearDist <= 320 then
					THE_THING.FireNPCFlamethrowerBurst(npc, nearThing:WorldSpaceCenter())
				elseif npc.SetLastPosition and npc.SetSchedule and CurTime() >= (npc.NextFlameStep or 0) then
					npc.NextFlameStep = CurTime() + 0.9
					npc:SetLastPosition(nearThing:GetPos())
					npc:SetSchedule(SCHED_FORCED_GO_RUN)
				end
			else
				-- OUT OF CQC (no Thing within 240u) -> find & burn unburned Thing corpses FIRST, then human corpses!
				local thingInCQC = false
				for _, t in ipairs(activeThings) do
					if nPos:DistToSqr(t:GetPos()) < (240 * 240) then
						thingInCQC = true
						break
					end
				end

				if not thingInCQC then
					local targetCorpse, bestDist = nil, 560
					local function scanTable(tbl)
						for rag, rec in pairs(tbl or {}) do
							if IsValid(rag) and not rec.burned and not rag:IsOnFire() then
								local d = nPos:Distance(rag:GetPos())
								if d < bestDist and THE_THING.HasClearSight(npc:EyePos(), rag:WorldSpaceCenter(), { npc, rag }) then
									bestDist = d
									targetCorpse = rag
								end
							end
						end
					end
					scanTable(THE_THING.DormantCorpses)
					if not IsValid(targetCorpse) and THE_THING.PendingSeveredLimbs then scanTable(THE_THING.PendingSeveredLimbs) end
					if not IsValid(targetCorpse) then scanTable(THE_THING.EdibleCorpses) end

					if IsValid(targetCorpse) then
						if bestDist <= 300 and bestDist >= 110 then
							THE_THING.FireNPCFlamethrowerBurst(npc, targetCorpse:WorldSpaceCenter())
						elseif bestDist < 110 and npc.SetLastPosition and npc.SetSchedule then
							-- Back away to safe distance before burning unburned Thing corpse!
							local away = (nPos - targetCorpse:GetPos()); away.z = 0
							if away:LengthSqr() < 1 then away = Vector(1, 0, 0) else away:Normalize() end
							npc:SetLastPosition(nPos + away * 150)
							npc:SetSchedule(SCHED_FORCED_GO_RUN)
						elseif npc.SetLastPosition and npc.SetSchedule and CurTime() >= (npc.NextCorpseWalk or 0) then
							npc.NextCorpseWalk = CurTime() + 1.2
							npc:SetLastPosition(targetCorpse:GetPos())
							npc:SetSchedule(SCHED_FORCED_GO)
						end
					end
				end
			end
		end
	end
end)

-- 2. TACTICAL LOOP (0.85s): Combine-Resistance Truce, Shoot Explosives Near Things, Panic/Comfort, and Auto-Roam Doors!
timer.Create("TheThing_NPCTacticsLoop", 0.85, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local now = CurTime()

	-- Gather active revealed Things
	local activeThings = {}
	for cls, _ in pairs(THE_THING.Config.ThingClasses) do
		for _, t in ipairs(ents.FindByClass(cls)) do
			if IsValid(t) and t:Health() > 0 and (not t.GetIsTransformed or t:GetIsTransformed()) and (not t.GetIsFrozen or not t:GetIsFrozen()) then
				table.insert(activeThings, t)
			end
		end
	end
	local hasActiveThings = (#activeThings > 0)

	-- Gather live Combine & Rebel NPCs once
	local combineNPCs, rebelNPCs, allNPCs = {}, {}, {}
	for _, ent in ipairs(ents.GetAll()) do
		if IsValid(ent) and ent:IsNPC() and ent:Health() > 0 and ent:GetClass() ~= "npc_bullseye" then
			table.insert(allNPCs, ent)
			local cls = ent:GetClass()
			if COMBINE_CLASSES[cls] then
				table.insert(combineNPCs, ent)
			elseif REBEL_CLASSES[cls] then
				table.insert(rebelNPCs, ent)
			end
		end
	end

	-- Check both NPCs and alive non-transformed players so Rebel/Combine players also trigger & participate in the truce!
	local ignorePlayers = THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers() or false
	local hasCombineSide = (#combineNPCs > 0)
	local hasRebelSide = (#rebelNPCs > 0)
	local activePlayers = {}
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and not ignorePlayers and not ply:IsFlagSet(FL_NOTARGET) then
			table.insert(activePlayers, ply)
			if not ply:GetNWBool("TheThing_PlayerTransformed", false) then
				local pFac = (THE_THING.PlayerDisguiseFaction and THE_THING.PlayerDisguiseFaction[ply])
					or (THE_THING.GetPlayerFaction and THE_THING.GetPlayerFaction(ply))
					or "rebel"
				if pFac == "combine" then
					hasCombineSide = true
				elseif pFac == "rebel" then
					hasRebelSide = true
				end
			end
		end
	end

	-- A. COMBINE & RESISTANCE TRUCE (includes players!): starts on active Thing and holds until everyone is verified clean & trusted!
	if hasActiveThings then
		THE_THING.TruceClearSince = 0
		if not THE_THING.TruceActive and (#combineNPCs + #rebelNPCs > 0) and hasCombineSide and hasRebelSide then
			THE_THING.TruceActive = true
			THE_THING.ClearedSubjects = {}
			-- Normalize untouched cross-faction baseline scores (< 40 with no real suspicion reason) to neutral 50
			if THE_THING.Trust then
				for _, map in pairs(THE_THING.Trust) do
					if map then
						for _, tRec in pairs(map) do
							if tRec and not tRec.confirmedHostile and not tRec.seenDisguiseShift
								and (tRec.lastReason == nil or tRec.lastReason == "") and (tRec.score or 0) < 40 then
								tRec.score = 50
							end
						end
					end
				end
			end
			if THE_THING.ApplyPlayerFactionRelationships then
				for _, ply in ipairs(activePlayers) do
					THE_THING.ApplyPlayerFactionRelationships(ply)
				end
			end
			THE_THING.BroadcastRadio("[OUTPOST 31] EMERGENCY TRUCE: Combine and Resistance forces (including players) have joined forces until everyone is verified clean!", Color(125, 225, 255))
		elseif THE_THING.TruceActive and THE_THING.TruceSawQuiet then
			-- A new Thing appeared after a quiet period: invalidate prior clearances so everyone must be re-verified
			THE_THING.ClearedSubjects = {}
		end
		THE_THING.TruceSawQuiet = false
	elseif THE_THING.TruceActive then
		THE_THING.TruceSawQuiet = true
		local allClear = THE_THING.IsEveryoneClearedForTruceEnd(combineNPCs, rebelNPCs)
		if not allClear then
			THE_THING.TruceClearSince = 0
		else
			if THE_THING.TruceClearSince == 0 then
				THE_THING.TruceClearSince = now
			elseif (now - THE_THING.TruceClearSince) >= 6.0 then
				THE_THING.TruceActive = false
				THE_THING.TruceClearSince = 0
				THE_THING.TruceSawQuiet = false
				THE_THING.BroadcastRadio("[OUTPOST 31] All survivors verified clean and no Thing threats remain — Combine and Resistance truce has ended.", Color(235, 195, 110))
				for _, c in ipairs(combineNPCs) do
					for _, r in ipairs(rebelNPCs) do
						if c.AddEntityRelationship then c:AddEntityRelationship(r, D_HT, 50) end
						if r.AddEntityRelationship then r:AddEntityRelationship(c, D_HT, 50) end
					end
				end
				if THE_THING.ApplyPlayerFactionRelationships then
					for _, ply in ipairs(activePlayers) do
						THE_THING.ApplyPlayerFactionRelationships(ply)
					end
				end
			end
		end
	end

	-- Keep truce allies (NPCs & players) friendly for the entire duration of the truce (unless traitor/exposed/hostile)
	if THE_THING.TruceActive then
		if #combineNPCs > 0 and #rebelNPCs > 0 then
			for _, c in ipairs(combineNPCs) do
				for _, r in ipairs(rebelNPCs) do
					local cTrustR = (not THE_THING.GetTrust) or (THE_THING.GetTrust(c, r) >= 15)
					local rTrustC = (not THE_THING.GetTrust) or (THE_THING.GetTrust(r, c) >= 15)
					if cTrustR and rTrustC then
						if c.AddEntityRelationship then c:AddEntityRelationship(r, D_LI, 99) end
						if r.AddEntityRelationship then r:AddEntityRelationship(c, D_LI, 99) end
						if c.GetEnemy and c:GetEnemy() == r and c.ClearEnemyMemory then c:ClearEnemyMemory(r) end
						if r.GetEnemy and r:GetEnemy() == c and r.ClearEnemyMemory then r:ClearEnemyMemory(c) end
					end
				end
			end
		end
		if THE_THING.ApplyPlayerFactionRelationships then
			for _, ply in ipairs(activePlayers) do
				THE_THING.ApplyPlayerFactionRelationships(ply)
			end
		end
	end

	-- B. SHOOT EXPLOSIVES NEAR THINGS IN COMBAT!
	if hasActiveThings then
		local hazards = {}
		for _, cls in ipairs({ "ent_thing_fuelcan", "ent_thing_dynamite_stick", "prop_physics" }) do
			for _, h in ipairs(ents.FindByClass(cls)) do
				if IsShootableExplosive(h) then
					for _, t in ipairs(activeThings) do
						if h:GetPos():DistToSqr(t:GetPos()) < (220 * 220) then
							table.insert(hazards, h)
							break
						end
					end
				end
			end
		end

		if #hazards > 0 then
			for _, npc in ipairs(allNPCs) do
				if not THE_THING.IsInfected(npc) and not THE_THING.PanickedNPCs[npc] and not THE_THING.NPCHasFlamethrower(npc) and THE_THING.IsEntityArmed(npc) and now >= (npc.NextExplosiveShot or 0) then
					for _, h in ipairs(hazards) do
						if IsValid(h) and not h.HasExploded then
							local d = npc:GetPos():Distance(h:GetPos())
							if d > 190 and d < 760 and THE_THING.HasClearSight(npc:EyePos(), h:WorldSpaceCenter(), { npc, h }) then
								npc.NextExplosiveShot = now + 4.0
								npc:SetAngles((h:WorldSpaceCenter() - npc:EyePos()):Angle())
								npc:EmitSound("weapons/smg1/smg1_fire1.wav", 86, math.random(94, 108), 0.9)
								local dmg = DamageInfo()
								dmg:SetDamage(65)
								dmg:SetDamageType(DMG_BULLET)
								dmg:SetAttacker(npc)
								dmg:SetInflictor(IsValid(npc:GetActiveWeapon()) and npc:GetActiveWeapon() or npc)
								dmg:SetDamagePosition(h:WorldSpaceCenter())
								h:TakeDamageInfo(dmg)
								break
							end
						end
					end
				end
			end
		end
	end

	-- C0. ALL UNINFECTED NPCs AVOID UNBURNED THING CORPSES (maintain >= 180u safe standoff distance!)
	if THE_THING.DormantCorpses then
		local dormantList = {}
		for rag, rec in pairs(THE_THING.DormantCorpses) do
			if IsValid(rag) and not rec.burned and not rag:IsOnFire() then
				table.insert(dormantList, rag)
			end
		end
		if #dormantList > 0 then
			for _, npc in ipairs(allNPCs) do
				if not THE_THING.IsInfected(npc) and not THE_THING.PanickedNPCs[npc] and npc.SetLastPosition and npc.SetSchedule and now >= (npc.NextCorpseAvoid or 0) then
					local nPos = npc:GetPos()
					local hasFlame = THE_THING.NPCHasFlamethrower(npc)
					local avoidRadius = hasFlame and 115 or 210
					for _, rag in ipairs(dormantList) do
						local rPos = rag:WorldSpaceCenter()
						if nPos:DistToSqr(rPos) < (avoidRadius * avoidRadius) and THE_THING.HasClearSight(npc:EyePos(), rPos, { npc, rag }) then
							npc.NextCorpseAvoid = now + 1.1
							local away = nPos - rPos; away.z = 0
							if away:LengthSqr() < 1 then away = -npc:GetForward(); away.z = 0 end
							away:Normalize()
							local safePos = nPos + away * 195
							local tr = util.TraceHull({
								start = nPos + Vector(0, 0, 18),
								endpos = safePos + Vector(0, 0, 18),
								mins = Vector(-15, -15, 0),
								maxs = Vector(15, 15, 68),
								filter = npc,
								mask = MASK_NPCSOLID_BRUSHONLY,
							})
							npc:SetLastPosition(tr.Hit and (tr.HitPos - away * 18) or safePos)
							npc:SetSchedule(SCHED_FORCED_GO_RUN)
							break
						end
					end
				end
			end
		end
	end

	-- C. NPC PANIC, HIDE IN ANOTHER ROOM & ALLY COMFORTING (OR 60s TIMEOUT)!
	if hasActiveThings then
		for _, npc in ipairs(rebelNPCs) do
			if not THE_THING.IsInfected(npc) and not THE_THING.PanickedNPCs[npc] and not npc.ThingSpecialistRole and now >= (npc.NextPanicRoll or 0) then
				npc.NextPanicRoll = now + 4.5
				for _, t in ipairs(activeThings) do
					if npc:GetPos():DistToSqr(t:GetPos()) < (580 * 580) and THE_THING.HasClearSight(npc:EyePos(), t:WorldSpaceCenter(), { npc, t }) then
						local chance = THE_THING.IsEntityArmed(npc) and 0.14 or 0.36
						if math.Rand(0, 1) < chance then
							THE_THING.TriggerNPCPanic(npc, t:GetPos())
						end
						break
					end
				end
			end
		end
	end

	for pNPC, pRec in pairs(THE_THING.PanickedNPCs) do
		if not IsValid(pNPC) or pNPC:Health() <= 0 then
			THE_THING.PanickedNPCs[pNPC] = nil
		elseif now >= pRec.endTime then
			THE_THING.ComfortPanickedNPC(pNPC, nil)
		else
			-- Check if an uninfected ally walked up to comfort them, or guide an idle ally over to comfort them!
			local comforted = false
			for _, ally in ipairs(allNPCs) do
				if ally ~= pNPC and not THE_THING.IsInfected(ally) and not THE_THING.PanickedNPCs[ally] then
					local dSq = ally:GetPos():DistToSqr(pNPC:GetPos())
					if dSq < (95 * 95) then
						THE_THING.ComfortPanickedNPC(pNPC, ally)
						comforted = true
						break
					elseif dSq < (520 * 520) and not hasActiveThings and ally.SetLastPosition and ally.SetSchedule and now >= (ally.NextComfortWalk or 0) then
						ally.NextComfortWalk = now + 3.0
						ally:SetLastPosition(pNPC:GetPos())
						ally:SetSchedule(SCHED_FORCED_GO)
					end
				end
			end

			if not comforted and IsValid(pNPC) then
				if pNPC:GetPos():DistToSqr(pRec.hidePos) < (78 * 78) then
					pRec.arrived = true
					if pNPC.SetSchedule then pNPC:SetSchedule(SCHED_COWER) end
				elseif not pRec.arrived and pNPC.SetLastPosition and pNPC.SetSchedule then
					pNPC:SetLastPosition(pRec.hidePos)
					pNPC:SetSchedule(SCHED_FORCED_GO_RUN)
				end
			end
		end
	end

	-- C1. UNARMED NPCs RUN AWAY FROM THINGS & ACTIVELY SEEK/ALERT NEARBY ARMED GUARDS!
	if hasActiveThings then
		for _, npc in ipairs(allNPCs) do
			if not THE_THING.IsInfected(npc) and not THE_THING.IsEntityArmed(npc) and not THE_THING.NPCHasFlamethrower(npc)
				and npc.SetLastPosition and npc.SetSchedule and now >= (npc.NextUnarmedFlee or 0) then
				local nPos = npc:GetPos()
				local nearestThreat, bestThreatDist = nil, 680
				for _, t in ipairs(activeThings) do
					local d = nPos:Distance(t:GetPos())
					if d < bestThreatDist and THE_THING.HasClearSight(npc:EyePos(), t:WorldSpaceCenter(), { npc, t }) then
						bestThreatDist = d
						nearestThreat = t
					end
				end
				if IsValid(nearestThreat) then
					npc.NextUnarmedFlee = now + 0.9
					-- Find nearest armed guard to sprint to and warn!
					local bestGuard, bestGuardDist = nil, 980
					for _, g in ipairs(allNPCs) do
						if g ~= npc and not THE_THING.IsInfected(g) and (THE_THING.IsEntityArmed(g) or THE_THING.NPCHasFlamethrower(g)) then
							local gd = nPos:Distance(g:GetPos())
							if gd < bestGuardDist then
								bestGuardDist = gd
								bestGuard = g
							end
						end
					end
					if now >= (npc.NextAlertShout or 0) then
						npc.NextAlertShout = now + 4.5
						npc:EmitSound(math.random(1, 2) == 1 and "vo/npc/male01/help01.wav" or "vo/npc/male01/watchout.wav", 88, math.random(95, 108), 0.95)
					end
					local fleeGoal = nil
					if IsValid(bestGuard) then
						if bestGuardDist < 240 then
							-- Alert this guard directly to the Thing!
							local targetForNPC = IsValid(nearestThreat.NPCTargetBullseye) and nearestThreat.NPCTargetBullseye or nearestThreat
							if bestGuard.AddEntityRelationship then
								if targetForNPC ~= nearestThreat then
									bestGuard:AddEntityRelationship(nearestThreat, D_NU, 99)
									bestGuard:AddEntityRelationship(targetForNPC, D_HT, 99)
								else
									bestGuard:AddEntityRelationship(nearestThreat, D_HT, 99)
								end
								if bestGuard.UpdateEnemyMemory then bestGuard:UpdateEnemyMemory(targetForNPC, targetForNPC:GetPos()) end
								if bestGuard.SetEnemy then bestGuard:SetEnemy(targetForNPC) end
								if bestGuard.SetNPCState then bestGuard:SetNPCState(NPC_STATE_COMBAT) end
							end
						end
						-- Sprint behind/toward the guard away from the Thing!
						local away = (bestGuard:GetPos() - nearestThreat:GetPos()); away.z = 0
						if away:LengthSqr() > 1 then away:Normalize() else away = Vector(1, 0, 0) end
						fleeGoal = bestGuard:GetPos() + away * 95
					else
						local away = (nPos - nearestThreat:GetPos()); away.z = 0
						if away:LengthSqr() > 1 then away:Normalize() else away = Vector(1, 0, 0) end
						fleeGoal = nPos + away * 420
					end
					-- Open unlocked doors directly ahead while fleeing
					for _, d in ipairs(ents.FindInSphere(nPos + npc:GetForward() * 44, 84)) do
						if THE_THING.IsNPCWalkableDoor and THE_THING.IsNPCWalkableDoor(d, false, nPos) then
							d:Fire("Open", "", 0)
						end
					end
					npc:SetLastPosition(fleeGoal)
					npc:SetSchedule(SCHED_FORCED_GO_RUN)
				end
			end
		end
	end

	-- D. AUTONOMOUS NPC ROAMING, UNSTICKING & OPENING/CLOSING DOORS
	local allowDoorRoam = THE_THING.CVars.AutoRoamDoors and THE_THING.CVars.AutoRoamDoors:GetBool()
	for _, npc in ipairs(allNPCs) do
		if not THE_THING.PanickedNPCs[npc] and not npc.ThingSpecialistBusy and npc.SetLastPosition and npc.SetSchedule then
			local inCombat = IsValid(npc.GetEnemy and npc:GetEnemy())
			local nPos = npc:GetPos()

			-- Unstick NPCs frozen in stale schedules or immobile for > 8s!
			if not npc._lastPosCheck then
				npc._lastPosCheck = nPos
				npc._lastMoveTime = now
			elseif nPos:DistToSqr(npc._lastPosCheck) > (24 * 24) then
				npc._lastPosCheck = nPos
				npc._lastMoveTime = now
			elseif not inCombat and npc.ThingSpecialistRole ~= "security" and (now - (npc._lastMoveTime or now)) > 9.0 and npc.GetCurrentSchedule then
				local sched = npc:GetCurrentSchedule()
				if sched == SCHED_COMBAT_FACE or sched == SCHED_WAKE_ANGRY or sched == SCHED_FORCED_GO or sched == SCHED_FORCED_GO_RUN then
					npc._lastMoveTime = now
					npc:SetSchedule(SCHED_IDLE_WANDER)
				end
			end

			if allowDoorRoam then
				-- Open unlocked doors directly ahead & close them cleanly behind us!
				for _, door in ipairs(ents.FindInSphere(nPos + npc:GetForward() * 36, 72)) do
					if THE_THING.IsNPCWalkableDoor and THE_THING.IsNPCWalkableDoor(door, true, nPos) and now >= (door.NextNPCDoorUse or 0) then
						door.NextNPCDoorUse = now + 4.5
						door:Fire("Open", "", 0)
						timer.Simple(2.8, function()
							if IsValid(door) and THE_THING.IsNPCWalkableDoor and THE_THING.IsNPCWalkableDoor(door, true, nPos) then
								door:Fire("Close", "", 0)
							end
						end)
						break
					end
				end
			end

			-- Pick natural patrol destination when idle (respecting Scientist escort formation!)
			if (allowDoorRoam or (now - (npc._lastMoveTime or now)) > 11.0) and not inCombat and npc.ThingSpecialistRole ~= "security" and not IsValid(npc.ThingEscortingScientist) and now >= (npc.NextAutoRoam or 0) then
				npc.NextAutoRoam = now + math.Rand(6.5, 13.0)
				local goal = nPos + Vector(math.Rand(-380, 380), math.Rand(-380, 380), 0)
				if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
					local areas = navmesh.Find(nPos, 640, 96, 96)
					if areas and #areas > 0 then
						local a = areas[math.random(#areas)]
						if IsValid(a) then goal = a:GetRandomPoint() end
					end
				end
				npc:SetLastPosition(goal)
				npc:SetSchedule(SCHED_FORCED_GO)
			end
		end
	end
end)

-- 3. TRAP AWARENESS & AVOIDANCE LOOP (0.35s):
--    - Outpost Trappers crouch neatly underneath armed Laser Mines & Tripwire Flame Traps!
--    - Other uninfected NPCs spot armed traps ahead and actively steer around them!
timer.Create("TheThing_NPCTrapAvoidLoop", 0.35, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local now = CurTime()
	local traps = {}
	for _, cls in ipairs({ "ent_thing_lasermine", "ent_thing_flametrap" }) do
		for _, trp in ipairs(ents.FindByClass(cls)) do
			if IsValid(trp) and trp.GetArmed and trp:GetArmed() then
				local p0 = trp:GetPos()
				local p1 = (cls == "ent_thing_lasermine" and trp:GetLaserEnd()) or (trp.GetWireEnd and trp:GetWireEnd()) or p0
				local mid = (p1:LengthSqr() > 4) and ((p0 + p1) * 0.5) or p0
				table.insert(traps, { ent = trp, p0 = p0, p1 = p1, mid = mid })
			end
		end
	end
	if #traps == 0 then return end

	for _, npc in ipairs(ents.GetAll()) do
		if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye" then
			local nPos = npc:GetPos()
			local isTrapper = (npc.ThingSpecialistRole == "trapper" or npc.ThingSpecialistRole == "combine_trapper")
			for _, t in ipairs(traps) do
				local dMid = nPos:Distance(t.mid)
				local dBase = nPos:Distance(t.p0)
				if dMid < 125 or dBase < 125 then
					if isTrapper then
						-- Trapper ducks/crouches cleanly underneath the laser/tripwire!
						npc.ThingCrouchingUnderTrap = now + 1.6
						if npc.SetMovementActivity then
							npc:SetMovementActivity(ACT_WALK_CROUCH)
						end
						if npc:GetActivity() ~= ACT_WALK_CROUCH and npc:GetActivity() ~= ACT_CROUCHIDLE and npc.SelectWeightedSequence and npc:SelectWeightedSequence(ACT_WALK_CROUCH) >= 0 then
							npc:SetActivity(ACT_WALK_CROUCH)
						end
					elseif not THE_THING.IsInfected(npc) and not THE_THING.PanickedNPCs[npc] and now >= (npc.NextTrapAvoid or 0) then
						-- Other uninfected NPCs spot the laser/tripwire and steer safely away/around it!
						if THE_THING.HasClearSight(npc:EyePos(), t.mid, { npc, t.ent }) then
							npc.NextTrapAvoid = now + 1.4
							local away = nPos - t.mid
							away.z = 0
							if away:LengthSqr() < 1 then away = -npc:GetForward(); away.z = 0 end
							away:Normalize()
							local side = Vector(-away.y, away.x, 0)
							local safePos = nPos + (away * 0.7 + side * 0.7):GetNormalized() * 165
							if npc.SetLastPosition and npc.SetSchedule then
								npc:SetLastPosition(safePos)
								npc:SetSchedule(SCHED_FORCED_GO)
							end
						end
					end
					break
				end
			end
		end
	end
end)

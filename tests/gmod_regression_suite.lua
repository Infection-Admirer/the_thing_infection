-- Tier 2 Live In-Game GMod Regression & Integration Suite
-- Run on gm_outpost31 (server realm) via gmod_mcp eval_lua or lua_run:
--   local fn = CompileString(file.Read("addons/the_thing_infection/tests/gmod_regression_suite.lua", "GAME"), "gmod_regression_suite")
--   return fn()
-- Returns JSON { passed, failed, total, results }. Cleans up all spawned entities & restores player state.

local function RunRegressionSuite()
	if not SERVER then
		return util.TableToJSON({ ok = false, error = "Must run on SERVER realm" }, true)
	end

	local results = {}
	local spawned = {}
	local ply = Entity(1)
	local origPos, origAng, origHP, origMaxHP, origGod
	if IsValid(ply) and ply:IsPlayer() then
		origPos = ply:GetPos()
		origAng = ply:EyeAngles()
		origHP = ply:Health()
		origMaxHP = ply:GetMaxHealth()
		origGod = ply:HasGodMode()
		ply:GodEnable()
	end

	local function track(ent)
		if IsValid(ent) then
			spawned[#spawned + 1] = ent
		end
		return ent
	end

	local function cleanup()
		for _, ent in ipairs(spawned) do
			if IsValid(ent) then
				if ent.RemoveNPCTargetBullseye then ent:RemoveNPCTargetBullseye() end
				if ent.DetachFromHead then ent:DetachFromHead(false) end
				ent:Remove()
			end
		end
		spawned = {}
		-- Clean any extra Thing corpses/bullseyes spawned by test kills around the helipad
		for _, ent in ipairs(ents.FindInSphere(Vector(72, -1350, 24), 480)) do
			if IsValid(ent) then
				local c = ent:GetClass()
				if string.StartWith(c, "npc_thing_") or c == "npc_bullseye" or c == "ent_thing_fire_patch"
					or (c == "prop_ragdoll") or (c == "prop_physics" and string.find(string.lower(ent:GetModel() or ""), "the_thing", 1, true)) then
					ent:Remove()
				end
			end
		end
		if IsValid(ply) and ply:IsPlayer() then
			if origPos then ply:SetPos(origPos) end
			if origAng then ply:SetEyeAngles(origAng) end
			if origMaxHP then ply:SetMaxHealth(origMaxHP) end
			if origHP then ply:SetHealth(origHP) end
			if origGod then ply:GodEnable() else ply:GodDisable() end
		end
	end

	local function runTest(name, fn)
		local ok, err = pcall(fn)
		results[#results + 1] = {
			name = name,
			passed = ok and true or false,
			error = ok and "" or tostring(err),
		}
	end

	-- 1. Model tracking across eruption for all 5 humanoid Thing classes (Bug #3)
	runTest("model_tracking_erupt", function()
		local expectedMdl = "models/humans/group03/male_02.mdl"
		local variants = {
			"npc_thing_assimilator",
			"npc_thing_palmer",
			"npc_thing_splitface",
			"npc_thing_norris",
			"npc_thing_spitter",
		}
		for i, cls in ipairs(variants) do
			for vis = 1, 3 do
				local t = track(ents.Create(cls))
				assert(IsValid(t), "Failed to create " .. cls)
				t.ForcedVisualVariant = vis
				t.InitialVictimModel = expectedMdl
				t.InitialVictimSkin = 1
				t:SetPos(Vector(-100 + i * 45, -1380 + vis * 35, 16))
				t.NextMergeTime = CurTime() + 999
				t:Spawn()
				t:Activate()
				local gotMdl = string.lower(t:GetModel() or "")
				assert(gotMdl == expectedMdl, string.format("%s vis=%d overwrote model: got %s expected %s", cls, vis, gotMdl, expectedMdl))
				assert(t:GetSkin() == 1, string.format("%s vis=%d lost skin: got %d expected 1", cls, vis, t:GetSkin()))
				t:Remove()
			end
		end
	end)

	-- 2. Model tracking across PlayDead -> Wake -> Redisguise -> RevivableCorpse (Bug #3)
	runTest("model_tracking_lifecycle", function()
		local expectedMdl = "models/humans/group03/male_02.mdl"
		local t = track(ents.Create("npc_thing_norris"))
		t.ForcedVisualVariant = 2
		t.InitialVictimModel = expectedMdl
		t.InitialVictimSkin = 1
		t:SetPos(Vector(72, -1350, 16))
		t:Spawn(); t:Activate()

		local rag = track(THE_THING.TriggerPlayDead(t, ply))
		assert(IsValid(rag), "TriggerPlayDead failed")
		assert(string.lower(rag:GetModel() or "") == expectedMdl, "TriggerPlayDead lost model: " .. tostring(rag:GetModel()))
		assert(rag:GetSkin() == 1, "TriggerPlayDead lost skin: " .. tostring(rag:GetSkin()))

		local woke = track(THE_THING.WakePlayDeadThing(rag, true, ply))
		assert(IsValid(woke), "WakePlayDeadThing failed")
		assert(string.lower(woke:GetModel() or "") == expectedMdl, "WakePlayDeadThing lost model: " .. tostring(woke:GetModel()))

		local citizen = track(THE_THING.RedisguiseMonster(woke))
		assert(IsValid(citizen), "RedisguiseMonster failed")
		assert(string.lower(citizen:GetModel() or "") == expectedMdl, "RedisguiseMonster lost model: " .. tostring(citizen:GetModel()))
		citizen:Remove()

		local t2 = track(ents.Create("npc_thing_palmer"))
		t2.ForcedVisualVariant = 3
		t2.InitialVictimModel = expectedMdl
		t2.InitialVictimSkin = 1
		t2:SetPos(Vector(72, -1350, 16))
		t2:Spawn(); t2:Activate()
		local corpse = track(THE_THING.CreateRevivableCorpse(t2, DamageInfo()))
		assert(IsValid(corpse), "CreateRevivableCorpse failed")
		assert(string.lower(corpse:GetModel() or "") == expectedMdl, "CreateRevivableCorpse lost model: " .. tostring(corpse:GetModel()))
		local drec = THE_THING.DormantCorpses[corpse]
		assert(drec and string.lower(drec.model or "") == expectedMdl, "DormantCorpses lost model")
		t2:Remove()
		corpse:Remove()
	end)

	-- 3. Corpse burning for Blood Crawler & Severed Limb prop_physics corpses (Bugs #6 & #7)
	runTest("corpse_burn_bloodcrawler_and_limb", function()
		assert(isfunction(THE_THING.IsThingCorpseEntity), "Missing THE_THING.IsThingCorpseEntity")
		assert(isfunction(THE_THING.BurnCorpseEntity), "Missing THE_THING.BurnCorpseEntity")

		for i, cls in ipairs({ "npc_thing_bloodcrawler", "npc_thing_severed_limb" }) do
			local ent = track(ents.Create(cls))
			ent:SetPos(Vector(40 + i * 60, -1340, 16))
			ent:Spawn(); ent:Activate()
			local dmg = DamageInfo()
			dmg:SetDamage(999)
			dmg:SetDamageType(DMG_BULLET)
			dmg:SetAttacker(IsValid(ply) and ply or game.GetWorld())
			dmg:SetInflictor(IsValid(ply) and ply or game.GetWorld())
			ent:OnKilled(dmg)

			local corpse = nil
			for _, e in ipairs(ents.FindInSphere(Vector(40 + i * 60, -1340, 20), 120)) do
				if IsValid(e) and (e:GetClass() == "prop_physics" or e:GetClass() == "prop_ragdoll") then
					local m = string.lower(e:GetModel() or "")
					if (cls == "npc_thing_bloodcrawler" and string.find(m, "blood_crawler", 1, true))
						or (cls == "npc_thing_severed_limb" and string.find(m, "severed_limb", 1, true)) then
						corpse = track(e)
						break
					end
				end
			end
			assert(IsValid(corpse), cls .. " did not spawn a corpse prop")
			assert(THE_THING.IsThingCorpseEntity(corpse), cls .. " corpse not recognized by IsThingCorpseEntity")
			THE_THING.BurnCorpseEntity(corpse, 5)
			assert(corpse:IsOnFire(), cls .. " corpse failed to ignite via BurnCorpseEntity")
			assert(THE_THING.DormantCorpses[corpse] == nil, cls .. " corpse still in DormantCorpses after burning")
			corpse:Remove()
		end
	end)

	-- 4. Delayed infection reads CLEAN until expiry (standing design rule)
	runTest("delayed_infection_reads_clean", function()
		local npc = track(ents.Create("npc_citizen"))
		npc:SetPos(Vector(72, -1350, 16))
		npc:Spawn(); npc:Activate()
		local ok = THE_THING.ApplyDelayedInfection(npc, nil, "test")
		assert(ok == true, "ApplyDelayedInfection returned false")
		assert(THE_THING.IsInfected(npc) == false, "Delayed infection must read CLEAN on Blood Tests until incubation expires")
		THE_THING.DelayedInfections[npc] = nil
		npc:Remove()
	end)

	-- 5. Swinging paired double-door break safety (Bug #4)
	runTest("door_break_mid_swing", function()
		local door = nil
		for _, d in ipairs(ents.FindByClass("prop_door_rotating")) do
			if IsValid(d) and not d.ThingSmashedOpen and THE_THING.IsBreakableDoor(d) then
				door = d
				break
			end
		end
		assert(IsValid(door), "No breakable prop_door_rotating found on map")
		local origDoorHP = door.ThingDoorHP
		local origDoorMax = door.ThingDoorMaxHP
		door:Fire("Open", "", 0)
		local broke = THE_THING.DamageAndBreakDoor(door, ply, 999, door:GetForward())
		assert(broke == true, "DamageAndBreakDoor did not break door")
		assert(door.ThingSmashedOpen == true, "Door missing ThingSmashedOpen flag")
		assert(IsValid(door), "Door was removed synchronously instead of deferred safe retirement!")
		assert(THE_THING.IsBreakableDoor(door) == false, "Retired door still reports IsBreakableDoor == true")
		-- Restore map door state cleanly? Deferred retirement is irreversible, so note for live test runs.
		local _ = origDoorHP; _ = origDoorMax
	end)

	-- 6. Vent-crawl abort must never strand crawler StartSolid inside walls (Bug #2 / #5a)
	runTest("vent_abort_eject", function()
		local pIn = THE_THING.OutpostVentGraph.portals[1]
		local pOut = THE_THING.OutpostVentGraph.portals[12]
		local n = track(ents.Create("npc_thing_norris"))
		n:SetPos(pIn.roomPos)
		n:Spawn(); n:Activate()
		local started = THE_THING.StartVentCrawl(n, pIn, pOut)
		assert(started == true, "StartVentCrawl failed")
		-- Simulate mid-duct position inside wall chase
		n:SetPos(pIn.ductPos)
		THE_THING.FinishVentCrawl(n, true)
		local tr = util.TraceHull({
			start = n:GetPos(),
			endpos = n:GetPos(),
			mins = Vector(-13, -13, 0),
			maxs = Vector(13, 13, 70),
			filter = n,
			mask = MASK_NPCSOLID_BRUSHONLY,
		})
		assert(not tr.StartSolid, "Aborted vent crawler stranded StartSolid at " .. tostring(n:GetPos()))
		n:Remove()
	end)

	-- 7. Roster smoke check & merge host-death unlock safety (Bug #5)
	runTest("roster_and_merge_safety", function()
		local classes = { "npc_thing_norris", "npc_thing_amalgam", "npc_thing_spiderhead", "npc_thing_blair", "npc_thing_trueform" }
		for i, cls in ipairs(classes) do
			local e = track(ents.Create(cls))
			e:SetPos(Vector(-80 + i * 80, -1450, 16))
			e:Spawn(); e:Activate()
			assert(IsValid(e), "Failed spawning " .. cls)
			assert(e:GetNoDraw() == false, cls .. " spawned with NoDraw=true")
			assert(IsValid(e.NPCTargetBullseye), cls .. " missing NPCTargetBullseye")
			assert(isfunction(e.RunBehaviour), cls .. " missing RunBehaviour")
			if cls == "npc_thing_norris" then
				assert(string.lower(e:GetModel() or "") ~= "models/zombie/fast.mdl", "Norris must not use Fast.mdl")
			end
			e:Remove()
		end

		-- Simulate mid-merge host removal and verify partner unlocks cleanly via OnRemove
		local host = track(ents.Create("npc_thing_assimilator"))
		local partner = track(ents.Create("npc_thing_palmer"))
		host:SetPos(Vector(50, -1350, 16)); host:Spawn(); host:Activate()
		partner:SetPos(Vector(100, -1350, 16)); partner:Spawn(); partner:Activate()
		host.ActiveMergePartner = partner
		partner.IsMergingOrSplitting = true
		partner:SetAnimState(THE_THING.ANIM_MERGING or 3)
		if host.OnRemove then host:OnRemove() end
		host:Remove()
		assert(partner.IsMergingOrSplitting == false, "Partner remained locked after merge host removal!")
		assert(partner:GetAnimState() == 0, "Partner AnimState did not reset after merge host removal!")
		partner:Remove()
	end)

	-- 8. Core combat, custom ammo & live navmesh reachability
	runTest("core_weapons_and_navmesh", function()
		-- Verify key custom SWEP ammo IDs are registered
		local ammoNames = {
			"thing_napalm", "thing_plasma_fuel", "thing_12g_buck", "thing_357_magnum",
			"thing_556_fmj", "thing_762_ball", "thing_sniper_match",
		}
		for _, an in ipairs(ammoNames) do
			assert(game.GetAmmoID(an) > 0, "Unregistered custom ammo: " .. an)
		end

		if string.lower(game.GetMap() or "") == "gm_outpost31" and navmesh.IsLoaded() then
			local function reachable(fromPos, toPos)
				local a = navmesh.GetNearestNavArea(fromPos, false, 300, false, true)
				local b = navmesh.GetNearestNavArea(toPos, false, 300, false, true)
				if not IsValid(a) or not IsValid(b) then return false end
				local q = { a }
				local vis = { [a:GetID()] = true }
				local h = 1
				while h <= #q do
					local cur = q[h]; h = h + 1
					if cur:GetID() == b:GetID() then return true end
					for _, adj in ipairs(cur:GetAdjacentAreas()) do
						if IsValid(adj) and not vis[adj:GetID()] then
							vis[adj:GetID()] = true
							q[#q + 1] = adj
						end
					end
				end
				return false
			end
			assert(reachable(Vector(320, 720, 8), Vector(0, 550, 8)), "Kennel -> Hallway unreachable")
			assert(reachable(Vector(0, 550, 8), Vector(320, 720, 8)), "Hallway -> Kennel unreachable")
			assert(reachable(Vector(0, -500, -214), Vector(0, 0, 8)), "Basement -> Main Floor unreachable")
			assert(reachable(Vector(0, 0, 8), Vector(0, -500, -214)), "Main Floor -> Basement unreachable")
		end
	end)

	cleanup()

	local passed, failed = 0, 0
	for _, r in ipairs(results) do
		if r.passed then passed = passed + 1 else failed = failed + 1 end
	end

	return util.TableToJSON({
		passed = passed,
		failed = failed,
		total = #results,
		results = results,
	}, true)
end

return RunRegressionSuite()

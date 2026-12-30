-- The Thing: Outpost 31 Infection
-- Centralized configuration: swap models, sounds, NPC whitelists, and balance here.

THE_THING = THE_THING or {}

THE_THING.Config = {
	-- Swappable models (all defaults use native HL2 / GMod assets)
	Models = {
		AssimilatorFallback = {
			"models/Humans/Group03/male_02.mdl",
			"models/Humans/Group03/male_04.mdl",
			"models/Humans/Group03/male_07.mdl",
			"models/Humans/Group03/male_09.mdl",
			"models/Humans/Group03/female_01.mdl",
			"models/Humans/Group03/female_04.mdl",
		},
		ImitationPresets = {
			"models/Humans/Group03/male_01.mdl",
			"models/Humans/Group03/male_03.mdl",
			"models/Humans/Group03/male_06.mdl",
			"models/Humans/Group03/male_08.mdl",
			"models/Humans/Group03/female_02.mdl",
			"models/Humans/Group03/female_06.mdl",
		},
		SpiderHead = "models/the_thing/spider_head.mdl",
		SpiderHeadCarapace = "models/Gibs/HGIBS.mdl",
		Husky = "models/the_thing/husky.mdl",
		DogThing = "models/the_thing/dog_thing.mdl",
		PalmerThing = "models/the_thing/palmer_thing.mdl",
		SplitFaceThing = "models/the_thing/splitface_thing.mdl",
		BlairThing = "models/the_thing/blair_thing.mdl",
		BloodCrawler = "models/the_thing/blood_crawler.mdl",
		ImmobileThing = "models/the_thing/immobile_thing.mdl",
		NorrisChestSplit = "models/the_thing/norris_chest_split.mdl",
		NorrisClaws = "models/the_thing/norris_stalker_claws.mdl",
		SpitterBileSacs = "models/the_thing/spitter_bile_sacs.mdl",
		SpitterAcidJaw = "models/the_thing/spitter_acid_jaw_v2.mdl",
		BlairTendrilCrown = "models/the_thing/blair_tendril_crown.mdl",
		AmalgamTwinTorso = "models/the_thing/amalgam_twin_torso.mdl",
		AmalgamScythe = "models/the_thing/amalgam_scythe.mdl",
		AmalgamThing = "models/the_thing/amalgam_thing_v4.mdl",
		TrueForm = "models/the_thing/true_form_v2.mdl",
		SeveredLimbArm = "models/the_thing/severed_limb_arm_v2.mdl",
		SeveredLimbLeg = "models/the_thing/severed_limb_leg_v2.mdl",
		BloodTestView = "models/the_thing/v_thing_bloodtest.mdl",
		BloodTestWorld = "models/the_thing/w_thing_bloodtest.mdl",
		FlamethrowerView = "models/the_thing/v_thing_flamethrower.mdl",
		FlamethrowerWorld = "models/the_thing/w_thing_flamethrower.mdl",
		FlamethrowerMaterial = "models/the_thing/flamethrower_body",
		TendrilProp = "models/barnacle.mdl",
		FleshGibs = {
			"models/Gibs/Antlion_gib_small_2.mdl",
			"models/Gibs/Antlion_gib_medium_1.mdl",
			"models/Gibs/HGIBS_rib.mdl",
			"models/Gibs/HGIBS_spine.mdl",
		},
		FleshMaterial = "models/flesh",
		CharMaterial = "models/props_foliage/tree_deciduous_01a_trunk",
		PetriDish = "models/props_junk/metal_paintcan001a.mdl",
		FuelCan = "models/props_junk/gascan001a.mdl",
		OutbreakSpawner = "models/props_lab/kennel_physics.mdl",
		OutbreakSpawnerFallback = "models/props_junk/wood_crate001a.mdl",
		AcidSpit = "models/spitball_medium.mdl",
	},

	-- Swappable HL2 sound paths (layered & pitch-shifted in code for horror feel)
	Sounds = {
		Erupt = {
			"npc/fast_zombie/fz_scream1.wav",
			"npc/zombie_poison/pz_alert1.wav",
			"npc/zombie_poison/pz_alert2.wav",
		},
		Shriek = {
			"npc/headcrab_poison/ph_scream1.wav",
			"npc/headcrab_poison/ph_scream2.wav",
			"npc/headcrab_poison/ph_scream3.wav",
		},
		FleshTear = {
			"npc/barnacle/barnacle_crunch2.wav",
			"npc/barnacle/barnacle_crunch3.wav",
			"physics/flesh/flesh_squishy_impact_hard1.wav",
			"physics/flesh/flesh_squishy_impact_hard3.wav",
		},
		AssimilateQuiet = {
			"physics/flesh/flesh_bloody_break.wav",
			"npc/barnacle/barnacle_gulp1.wav",
			"npc/barnacle/barnacle_gulp2.wav",
		},
		SpiderSkitter = {
			"npc/headcrab_fast/attack1.wav",
			"npc/headcrab_fast/attack2.wav",
			"npc/headcrab_fast/idle1.wav",
		},
		DogGrowl = {
			"npc/antlion/idle1.wav",
			"npc/antlion/idle2.wav",
			"npc/antlion/distract1.wav",
		},
		BlairRoar = {
			"npc/zombie_poison/pz_call1.wav",
			"npc/antlion_guard/angry1.wav",
			"npc/antlion_guard/angry2.wav",
		},
		PainFire = {
			"npc/fast_zombie/fz_frenzy1.wav",
			"npc/zombie/zombie_pain1.wav",
			"npc/zombie/zombie_pain4.wav",
		},
		AcidSpit = "npc/barnacle/barnacle_gulp1.wav",
		AcidSpitFallback = "npc/barnacle/barnacle_gulp2.wav",
		WireHeat = "ambient/energy/spark1.wav",
		WireSizzle = "ambient/fire/mtov_flame2.wav",
		BloodDraw = "weapons/knife/knife_hit1.wav",
		BloodDrawFallback = "physics/flesh/flesh_impact_bullet1.wav",
		FlameLoop = "ambient/fire/fire_med_loop1.wav",
		FlameIgnite = "ambient/fire/ignite.wav",
		Heartbeat = "player/heartbeat1.wav",
		WindLoop = "ambient/wind/wind_rooftop1.wav",
	},

	-- Explicit whitelist of humanoid NPC classes eligible for in-place stealth infection
	InfectableNPCClasses = {
		["npc_citizen"] = true,
		["npc_combine_s"] = true,
		["npc_metropolice"] = true,
		["npc_alyx"] = true,
		["npc_barney"] = true,
		["npc_kleiner"] = true,
		["npc_eli"] = true,
		["npc_monk"] = true,
		["npc_breen"] = true,
		["npc_mossman"] = true,
		["npc_gman"] = true,
		["npc_vortigaunt"] = true,
		["npc_magnusson"] = true,
		["npc_odessa"] = true,
		["npc_fisherman"] = true,
		["npc_thing_husky"] = true,
	},

	-- Thing creature classes (used for friendly recognition and caps)
	ThingClasses = {
		["npc_thing_assimilator"] = true,
		["npc_thing_spiderhead"] = true,
		["npc_thing_dog"] = true,
		["npc_thing_palmer"] = true,
		["npc_thing_splitface"] = true,
		["npc_thing_norris"] = true,
		["npc_thing_spitter"] = true,
		["npc_thing_blair"] = true,
		["npc_thing_amalgam"] = true,
		["npc_thing_trueform"] = true,
		["npc_thing_severed_limb"] = true,
		["npc_thing_bloodcrawler"] = true,
		["npc_thing_immobile"] = true,
		["npc_thing_frozen"] = true,
	},

	-- Excluded non-biological / mechanical NPC classes
	NonInfectableClasses = {
		["npc_turret_floor"] = true,
		["npc_turret_ceiling"] = true,
		["npc_turret_ground"] = true,
		["npc_combine_camera"] = true,
		["npc_cscanner"] = true,
		["npc_clawscanner"] = true,
		["npc_manhack"] = true,
		["npc_rollermine"] = true,
		["npc_strider"] = true,
		["npc_combinegunship"] = true,
		["npc_helicopter"] = true,
		["npc_combinedropship"] = true,
		["npc_dog"] = true,
		["npc_antlionguard"] = true,
		["npc_barnacle"] = true,
		["npc_bullseye"] = true,
	},

	-- Base creature stats
	CorpseRevive = {
		Enabled = true,
		DelaySeconds = 14,
		ReviveHealthFraction = 0.65,
	},

	Stats = {
		Assimilator = {
			Health = 320,
			WalkSpeed = 125,
			RunSpeed = 290,
			MeleeDamage = 28,
			MeleeRange = 78,
			SpitCooldown = 7,
		},
		SpiderHead = {
			Health = 85,
			WalkSpeed = 180,
			RunSpeed = 365,
			MeleeDamage = 16,
			MeleeRange = 64,
			LeapCooldown = 4.5,
		},
		DogThing = {
			Health = 260,
			WalkSpeed = 110,
			RunSpeed = 335,
			MeleeDamage = 24,
			MeleeRange = 76,
			SpitCooldown = 5.5,
		},
		PalmerThing = {
			Health = 360,
			WalkSpeed = 135,
			RunSpeed = 305,
			MeleeDamage = 32,
			MeleeRange = 84,
			SpitCooldown = 5.0,
		},
		SplitFaceThing = {
			Health = 410,
			WalkSpeed = 120,
			RunSpeed = 275,
			MeleeDamage = 38,
			MeleeRange = 94,
			SpitCooldown = 6.5,
		},
		NorrisThing = {
			Health = 220,
			WalkSpeed = 155,
			RunSpeed = 355,
			MeleeDamage = 24,
			MeleeRange = 76,
			SpitCooldown = 5.2,
		},
		SpitterThing = {
			Health = 350,
			WalkSpeed = 100,
			RunSpeed = 225,
			MeleeDamage = 22,
			MeleeRange = 74,
			SpitCooldown = 4.6,
		},
		BlairThing = {
			Health = 1650,
			WalkSpeed = 130,
			RunSpeed = 268,
			MeleeDamage = 68,
			MeleeRange = 125,
			SpitCooldown = 4.2,
			SpawnSpiderCooldown = 13,
			GroundSlamCooldown = 8.5,
			GrappleCooldown = 7.0,
			TendrilStormCooldown = 11.5,
			ChargeCooldown = 10.5,
			RegenCooldown = 18.0,
		},
		AmalgamThing = {
			Health = 1600,
			WalkSpeed = 135,
			RunSpeed = 285,
			MeleeDamage = 64,
			MeleeRange = 128,
			SpitCooldown = 5.5,
			ShriekCooldown = 11.0,
			CleaveCooldown = 7.0,
			FissionCooldown = 13.0,
		},
		TrueForm = {
			Health = 9900, -- Overridden dynamically to 6x source boss HP when evolved
			WalkSpeed = 0,
			RunSpeed = 0,
			ClawDamage = 65,
			ClawRange = 320,
			ClawCooldown = 3.2,
			RoarDamage = 15,
			RoarRadius = 1400,
			RoarCooldown = 16.0,
			VomitCooldown = 9.5,
			VomitRange = 1200,
			GrabRange = 380,
			GrabCooldown = 14.0,
			SpawnCooldown = 18.0,
		},
		SeveredLimb = {
			Health = 65,
			WalkSpeed = 190,
			RunSpeed = 370,
			MeleeDamage = 12,
			MeleeRange = 58,
			LeapCooldown = 3.6,
		},
		BloodCrawler = {
			Health = 45,
			WalkSpeed = 175,
			RunSpeed = 310,
			MeleeDamage = 8,
			MeleeRange = 54,
			LeapCooldown = 4.0,
		},
		ImmobileThing = {
			Health = 420,
			WalkSpeed = 0,
			RunSpeed = 0,
			MeleeDamage = 30,
			MeleeRange = 86,
			SpitCooldown = 3.2,
			GrappleCooldown = 5.0,
		},
	},
}

-- Helper: safely pick a random entry from a table
function THE_THING.RandomFrom(tbl)
	if not istable(tbl) or #tbl == 0 then return nil end
	return tbl[math.random(1, #tbl)]
end

-- Helper: check if an entity is an active Thing monster
function THE_THING.IsThingMonster(ent)
	if not IsValid(ent) then return false end
	return THE_THING.Config.ThingClasses[ent:GetClass()] == true
end

-- Helper: line-of-sight check that sees cleanly THROUGH glass windows (func_breakable / func_breakable_surf / CONTENTS_WINDOW)
-- while remaining blocked by solid walls, closed doors, and boarded-up Window Barricades!
function THE_THING.HasClearSight(startPos, endPos, ignoreEnts)
	local filter = {}
	if istable(ignoreEnts) then
		for _, e in ipairs(ignoreEnts) do
			if IsValid(e) then table.insert(filter, e) end
		end
	elseif IsValid(ignoreEnts) then
		table.insert(filter, ignoreEnts)
	end

	local curStart = startPos
	local dir = endPos - startPos
	local totalLen = dir:Length()
	if totalLen < 1 then return true, nil end
	dir = dir / totalLen

	local seenWindow = nil
	-- Check whether a closed door OR breakable glass window lies along the sightline (closed doors ALWAYS block sight!)
	local trWin = util.TraceLine({
		start = startPos,
		endpos = endPos,
		filter = filter,
		mask = MASK_SOLID,
	})
	if trWin.Hit and IsValid(trWin.Entity) then
		local wcls = trWin.Entity:GetClass()
		if wcls == "prop_door_rotating" or wcls == "func_door" or wcls == "func_door_rotating" then
			return false, trWin.Entity
		end
		if wcls == "func_breakable" or wcls == "func_breakable_surf" then
			if IsValid(trWin.Entity.ThingBarricade) and not trWin.Entity.ThingBarricade.IsBroken then
				return false, trWin.Entity
			end
			seenWindow = trWin.Entity
		end
	end

	for _ = 1, 4 do
		local tr = util.TraceLine({
			start = curStart,
			endpos = endPos,
			filter = filter,
			mask = MASK_OPAQUE,
		})
		if not tr.Hit then
			return true, seenWindow
		end
		if IsValid(tr.Entity) then
			local cls = tr.Entity:GetClass()
			if cls == "npc_bullseye" then
				table.insert(filter, tr.Entity)
				curStart = tr.HitPos + dir * 4
			elseif cls == "func_breakable" or cls == "func_breakable_surf" then
				if IsValid(tr.Entity.ThingBarricade) and not tr.Entity.ThingBarricade.IsBroken then
					return false, tr.Entity
				end
				seenWindow = tr.Entity
				table.insert(filter, tr.Entity)
				curStart = tr.HitPos + dir * 6
			else
				return false, tr.Entity
			end
		else
			if tr.MatType == MAT_GLASS then
				curStart = tr.HitPos + dir * 8
			else
				return false, nil
			end
		end
	end
	return false, seenWindow
end

-- Helper: check if an NPC class can be infected in-place
function THE_THING.CanInfectNPC(ent)
	if not IsValid(ent) then return false end
	local cls = ent:GetClass()
	if cls == "npc_thing_husky" then
		return ent:Health() > 0
	end
	if not ent:IsNPC() then return false end
	if THE_THING.Config.ThingClasses[cls] then return false end
	if THE_THING.Config.NonInfectableClasses[cls] then return false end
	if ent:Health() <= 0 then return false end
	if THE_THING.Config.InfectableNPCClasses[cls] then return true end

	-- Generic humanoid fallback for third-party / VJ / citizen-derived NPCs
	local hull = ent.GetHullType and ent:GetHullType() or nil
	if hull == HULL_HUMAN then
		return true
	end
	return false
end

-- Register NPCs in Spawnmenu (must run on both SERVER and CLIENT so gm_spawnnpc authorizes them)
list.Set("NPC", "npc_thing_imitation", {
	Name = "Disguised Imitation (Stealth)",
	Class = "npc_thing_imitation",
	Category = "The Thing",
	Offset = 0,
})

list.Set("NPC", "npc_thing_assimilator", {
	Name = "Assimilator Thing",
	Class = "npc_thing_assimilator",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_spiderhead", {
	Name = "Norris Spider-Head",
	Class = "npc_thing_spiderhead",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_dog", {
	Name = "Kennel / Dog-Thing",
	Class = "npc_thing_dog",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_blair", {
	Name = "Blair-Thing (Apex Boss)",
	Class = "npc_thing_blair",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_amalgam", {
	Name = "Edvard-Adam Amalgam (Apex Boss)",
	Class = "npc_thing_amalgam",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_trueform", {
	Name = "THE TRUE FORM (5x Mega-Boss)",
	Class = "npc_thing_trueform",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_doctor", {
	Name = "Outpost Doctor",
	Class = "npc_thing_doctor",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_combine_doctor", {
	Name = "Combine Medic",
	Class = "npc_thing_combine_doctor",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_severed_limb", {
	Name = "Severed Thing Limb",
	Class = "npc_thing_severed_limb",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_husky", {
	Name = "Siberian Husky",
	Class = "npc_thing_husky",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_palmer", {
	Name = "Palmer-Thing (Chest-Maw)",
	Class = "npc_thing_palmer",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_splitface", {
	Name = "Split-Face / Bennings-Thing",
	Class = "npc_thing_splitface",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_norris", {
	Name = "Norris-Thing (Stalker)",
	Class = "npc_thing_norris",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_spitter", {
	Name = "Bile-Spitter Thing",
	Class = "npc_thing_spitter",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_immobile", {
	Name = "Immobile Grapple-Thing",
	Class = "npc_thing_immobile",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_bloodcrawler", {
	Name = "Blood Crawler",
	Class = "npc_thing_bloodcrawler",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_scientist", {
	Name = "Outpost Scientist",
	Class = "npc_thing_scientist",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_combine_scientist", {
	Name = "Combine Hazmat Scientist",
	Class = "npc_thing_combine_scientist",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_prepper", {
	Name = "Doomsday Prepper",
	Class = "npc_thing_prepper",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_combine_prepper", {
	Name = "Combine Hazmat Prepper",
	Class = "npc_thing_combine_prepper",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_trapper", {
	Name = "Outpost Trapper",
	Class = "npc_thing_trapper",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_combine_trapper", {
	Name = "Combine Trapper",
	Class = "npc_thing_combine_trapper",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_combine_flameteam", {
	Name = "Combine Flameteam",
	Class = "npc_thing_combine_flameteam",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_frozen", {
	Name = "Frozen Thing (Ice Block)",
	Class = "npc_thing_frozen",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_security", {
	Name = "Outpost Security Officer",
	Class = "npc_thing_security",
	Category = "The Thing",
})

list.Set("NPC", "npc_thing_combine_security", {
	Name = "Combine Security Officer",
	Class = "npc_thing_combine_security",
	Category = "The Thing",
})

-- Prevent Thing monsters from stacking on top of each other or wedging together (shared for prediction parity)
hook.Add("ShouldCollide", "TheThing_NoThingStacking", function(ent1, ent2)
	if THE_THING.IsThingMonster(ent1) and THE_THING.IsThingMonster(ent2) then
		return false
	end
end)

-- Shared parabolic arc trace for pressurized liquid-napalm flamethrower streams
function THE_THING.TraceLiquidFlameArc(origin, dir, maxRange, gravDrop, filter)
	dir = dir:GetNormalized()
	local steps = 6
	local points = { origin }
	local prevPt = origin
	local hit, hitWorld, hitPos, hitNormal, hitEntity = false, false, origin, Vector(0, 0, 1), NULL

	for i = 1, steps do
		local t = i / steps
		local nextPt = origin + dir * (maxRange * t) + Vector(0, 0, -gravDrop * t * t)
		local tr = util.TraceHull({
			start = prevPt,
			endpos = nextPt,
			mins = Vector(-6, -6, -6),
			maxs = Vector(6, 6, 6),
			mask = MASK_SOLID_BRUSHONLY,
			filter = filter,
		})
		if tr.Hit then
			table.insert(points, tr.HitPos)
			hit = true
			hitWorld = tr.HitWorld
			hitPos = tr.HitPos
			hitNormal = tr.HitNormal
			hitEntity = tr.Entity
			break
		else
			table.insert(points, nextPt)
			prevPt = nextPt
		end
	end

	if not hit then
		hitPos = points[#points]
		hitNormal = Vector(0, 0, 1)
	end

	return {
		hit = hit,
		hitWorld = hitWorld,
		hitPos = hitPos,
		hitNormal = hitNormal,
		hitEntity = hitEntity,
		points = points,
		maxRange = maxRange,
	}
end

-- Shortest distance from a point to a polyline arc, plus normalized progress [0..1] along the full arc
function THE_THING.DistToArcSegments(targetPos, arcPoints)
	local numSegs = #arcPoints - 1
	if numSegs < 1 then
		return targetPos:Distance(arcPoints[1] or vector_origin), 0
	end

	local bestDistSqr = math.huge
	local bestOverallFrac = 0

	for i = 1, numSegs do
		local a = arcPoints[i]
		local b = arcPoints[i + 1]
		local ab = b - a
		local lenSqr = ab:LengthSqr()
		local segT = 0
		if lenSqr > 0.0001 then
			segT = math.Clamp((targetPos - a):Dot(ab) / lenSqr, 0, 1)
		end
		local closest = a + ab * segT
		local dSqr = targetPos:DistToSqr(closest)
		if dSqr < bestDistSqr then
			bestDistSqr = dSqr
			bestOverallFrac = ((i - 1) + segT) / numSegs
		end
	end

	return math.sqrt(bestDistSqr), bestOverallFrac
end

-- Shared grapple slowdown while a disguised Thing is silently assimilating the player (still able to aim & fight back!)
hook.Add("SetupMove", "TheThing_SilentAssimilatePlayerGrip", function(ply, mv, cmd)
	if not IsValid(ply) or not ply:Alive() then return end
	if ply:GetNWFloat("TheThing_SilentAssimilateEnd", 0) > CurTime() and IsValid(ply:GetNWEntity("TheThing_SilentAssimilator")) then
		mv:SetMaxSpeed(mv:GetMaxSpeed() * 0.14)
		mv:SetMaxClientSpeed(mv:GetMaxClientSpeed() * 0.14)
		mv:SetButtons(bit.band(mv:GetButtons(), bit.bnot(IN_JUMP)))
	end
end)

-- The Thing: Outpost 31 Infection
-- Spawnmenu Utilities Panel ("Utilities -> The Thing -> Outpost 31 Controls")

THE_THING = THE_THING or {}

-- Register friendly killfeed / UI names for all Thing NPCs & entities
language.Add("npc_thing_assimilator", "Assimilator Thing")
language.Add("npc_thing_spiderhead", "Norris Spider-Head")
language.Add("npc_thing_dog", "Kennel / Dog-Thing")
language.Add("npc_thing_palmer", "Palmer-Thing (Chest-Maw)")
language.Add("npc_thing_splitface", "Split-Face / Bennings-Thing")
language.Add("npc_thing_norris", "Norris-Thing (Stalker)")
language.Add("npc_thing_spitter", "Bile-Spitter Thing")
language.Add("npc_thing_blair", "Blair-Thing")
language.Add("npc_thing_amalgam", "Edvard-Adam Amalgam")
language.Add("npc_thing_trueform", "THE TRUE FORM")
language.Add("npc_thing_doctor", "Outpost Doctor")
language.Add("npc_thing_combine_doctor", "Combine Medic")
language.Add("ent_thing_acid_pool", "Corrosive Acid Pool")
language.Add("ent_thing_trueform_vomit", "True Form Vomit")
language.Add("npc_thing_severed_limb", "Severed Thing Limb")
language.Add("npc_thing_imitation", "Disguised Imitation")
language.Add("npc_thing_husky", "Siberian Husky")
language.Add("ent_thing_petridish", "Blood Sample Petri Dish")
language.Add("ent_thing_fuelcan", "Napalm Fuel Canister")
language.Add("ent_thing_fire_patch", "Napalm Fire")
language.Add("ent_thing_acid_spit", "Thing Infection Fluid")
language.Add("ent_thing_outbreak", "Outbreak Kennel Spawner")
language.Add("npc_thing_bloodcrawler", "Blood Crawler")
language.Add("npc_thing_immobile", "Immobile Grapple-Thing")
language.Add("npc_thing_scientist", "Outpost Scientist")
language.Add("npc_thing_combine_scientist", "Combine Hazmat Scientist")
language.Add("npc_thing_prepper", "Doomsday Prepper")
language.Add("npc_thing_combine_prepper", "Combine Hazmat Prepper")
language.Add("npc_thing_trapper", "Outpost Trapper")
language.Add("npc_thing_combine_trapper", "Combine Trapper")
language.Add("npc_thing_combine_flameteam", "Combine Flameteam")
language.Add("npc_thing_frozen", "Frozen Thing")
language.Add("ent_thing_computer", "Thing-Counter Computer")
language.Add("npc_thing_security", "Outpost Security Officer")
language.Add("npc_thing_combine_security", "Combine Security Officer")
language.Add("ent_thing_camera", "Security Camera")
language.Add("ent_thing_camera_monitor", "Security Camera Console")
language.Add("weapon_thing_shotgun", "Outpost 12G Pump Shotgun")
language.Add("weapon_thing_heavy_shotgun", "Outpost 4G Heavy Shotgun")
language.Add("weapon_thing_extinguisher", "CO2 Fire Extinguisher")
language.Add("weapon_thing_pistol", "Outpost 9mm Semi-Auto Pistol")
language.Add("weapon_thing_ar", "Outpost 5.56mm Assault Rifle")
language.Add("weapon_thing_lmg", "Outpost 7.62mm LMG")
language.Add("weapon_thing_sniper", "Outpost .308 Sniper Rifle")
language.Add("weapon_thing_dual_pistols", "Dual 9mm Semi-Auto Pistols")
language.Add("weapon_thing_dual_revolvers", "Dual .357 Revolvers")
language.Add("weapon_thing_binoculars", "Outpost 31 Binoculars")
language.Add("weapon_thing_defib", "Outpost Defibrillator")
language.Add("ent_thing_ammo_crate", "Outpost Universal Ammo Crate")

local function SendDirectorAction(action, arg)
	net.Start("TheThing_DirectorAction")
		net.WriteString(action)
		net.WriteUInt(arg or 1, 8)
	net.SendToServer()
end

hook.Add("AddToolMenuCategories", "TheThing_AddUtilitiesCategory", function()
	spawnmenu.AddToolCategory("Utilities", "TheThing", "The Thing (Outpost 31)")
end)

hook.Add("PopulateToolMenu", "TheThing_PopulateUtilitiesMenu", function()
	spawnmenu.AddToolMenuOption("Utilities", "TheThing", "TheThing_OutpostControls", "Outpost 31 Controls", "", "", function(panel)
		panel:ClearControls()

		panel:Help("Outpost 31 Infection — Sandbox Outbreak Director & Settings")

		local btnGuide = panel:Button("Open Outpost 31 Field Manual (All Features & Guide)")
		btnGuide.DoClick = function()
			if THE_THING.OpenGuideMenu then
				THE_THING.OpenGuideMenu(false)
			else
				RunConsoleCommand("thing_guide")
			end
		end

		-- Outbreak Director Action Buttons
		local btnOutbreak1 = panel:Button("Start Secret Outbreak (Infect 1 Random NPC)")
		btnOutbreak1.DoClick = function()
			SendDirectorAction("outbreak", 1)
		end

		local btnOutbreak3 = panel:Button("Start Major Outbreak (Infect 3 Random NPCs)")
		btnOutbreak3.DoClick = function()
			SendDirectorAction("outbreak", 3)
		end

		local btnReveal = panel:Button("Force-Reveal All Hidden Imitations")
		btnReveal.DoClick = function()
			SendDirectorAction("reveal_all", 0)
		end

		local btnCure = panel:Button("Cure All Disguised NPCs & Players")
		btnCure.DoClick = function()
			SendDirectorAction("cure_all", 0)
		end

		local btnKill = panel:Button("Incinerate All Active Things & Dishes")
		btnKill.DoClick = function()
			SendDirectorAction("kill_all", 0)
		end

		panel:Help("--- Faction Side Switching ---")
		local btnFacRebel = panel:Button("Switch Player Side: Resistance (Rebels)")
		btnFacRebel.DoClick = function() RunConsoleCommand("thing_set_faction", "rebel") end
		local btnFacCombine = panel:Button("Switch Player Side: Combine")
		btnFacCombine.DoClick = function() RunConsoleCommand("thing_set_faction", "combine") end
		local btnFacNeutral = panel:Button("Switch Player Side: Neutral (Both Friendly)")
		btnFacNeutral.DoClick = function() RunConsoleCommand("thing_set_faction", "neutral") end

		panel:Help("--- Behavior & Infection Rules ---")
		panel:CheckBox("Aggressive Outbreak Mode (Skip Stealth Disguise)", "thing_aggressive_mode")
		panel:CheckBox("Allow Thing Attacks to Infect Players", "thing_player_infection")
		panel:CheckBox("Spawn Imitation Clones Wearing Slain Players' Models", "thing_player_clones")
		panel:CheckBox("Quick Blood Test Mode (Skip Physical Petri Dishes)", "thing_bloodtest_quick")
		panel:CheckBox("Unburned Thing Corpses Revive", "thing_corpse_revive_enable")
		panel:CheckBox("Shoot-Off Limb Severing (3s Crawling Thing Limbs)", "thing_limb_severing")
		panel:CheckBox("Active Things Consume / Assimilate Dead Corpses", "thing_corpse_feeding")
		panel:CheckBox("Isolated Things Re-Disguise Back Into Stealth Infected", "thing_allow_redisguise")
		panel:CheckBox("Active Things & Infected Players Can Break Doors", "thing_door_breaking")
		panel:CheckBox("Things Can Merge (+1 Bio) & Split (-1 Bio)", "thing_merge_split_enable")
		panel:CheckBox("Player Thing-Corpse 10s Revival Prompt", "thing_player_corpse_revive")
		panel:NumSlider("True Form Evolution Biomass", "thing_trueform_biomass", 3, 25, 0)
		panel:NumSlider("Defibrillator Revival Window (s)", "thing_defib_window", 5, 60, 0)
		panel:CheckBox("NPCs Can Hear Silent Assimilations Nearby", "thing_silent_hear_enable")
		panel:CheckBox("NPCs Autonomously Roam Rooms & Open/Close Doors", "thing_npc_autoroam_doors")

		panel:NumSlider("Corpse Revival Delay (s)", "thing_corpse_revive_time", 4, 60, 0)
		panel:NumSlider("Silent Assimilation Cooldown (s)", "thing_infection_cooldown", 2, 60, 0)
		panel:NumSlider("Witness Sightline Radius", "thing_witness_radius", 150, 1500, 0)
		panel:NumSlider("Silent Assimilation Hearing Radius", "thing_silent_hear_radius", 80, 700, 0)
		panel:NumSlider("Guards Following Each Scientist", "thing_scientist_guards", 0, 4, 0)
		panel:NumSlider("Dog-Thing -> Immobile Thing Chance", "thing_dog_immobile_chance", 0.0, 1.0, 2)
		panel:NumSlider("Fire / Explosive Damage Multiplier", "thing_fire_multiplier", 1.0, 6.0, 2)
		panel:NumSlider("Bullet Damage Taken by Things", "thing_bullet_resistance", 0.15, 1.25, 2)
		panel:NumSlider("Non-Fire Spider-Head Detach Chance", "thing_spiderhead_chance", 0.0, 1.0, 2)
		panel:NumSlider("Blair-Thing Evolution Assimilations", "thing_blair_threshold", 1, 10, 0)
		panel:NumSlider("Blood Test Culprit Reveal Radius", "thing_bloodtest_reveal_radius", 200, 2000, 0)
		panel:NumSlider("Max Active Thing Monsters", "thing_max_things", 4, 36, 0)

		panel:Help("--- Weapons, Ammo & Misfire ---")
		panel:CheckBox("Infinite Ammo for All Outpost 31 SWEPs", "thing_infinite_ammo")
		panel:CheckBox("Flamethrowers Can Accidentally Misfire", "thing_flamethrower_misfire")
		panel:NumSlider("Flamethrower Misfire Chance", "thing_flamethrower_misfire_chance", 0.02, 0.50, 2)

		panel:Help("--- Outpost 31 Map, Atmosphere & UI ---")
		panel:CheckBox("Outpost 31 Map: Spawn Weapons & Supply Kits", "thing_outpost_spawn_weapons")
		panel:CheckBox("Outpost 31 Map: Show Room Label Signs", "thing_outpost_room_labels")
		panel:CheckBox("Outpost 31 Map: Enable Special Features (Power/Seal/Gate/Alarm)", "thing_outpost_special_features")
		panel:CheckBox("Outpost 31 Map: Auto-Spawn Frozen Thing (Cold Storage)", "thing_outpost_spawn_frozen")
		panel:CheckBox("Outpost 31 Map: Auto-Spawn Security Cameras", "thing_outpost_spawn_cameras")
		panel:CheckBox("Outpost 31 Map: Overcast Daylight Mode (Off = Polar Twilight)", "thing_outpost_daylight")
		panel:CheckBox("Antarctic Blizzard, Whiteout Fog & Polar Wind", "thing_cl_blizzard")
		panel:CheckBox("Tension Heartbeat Audio Cues", "thing_cl_tension_audio")
		panel:CheckBox("Hide All Addon HUD Overlays", "thing_cl_hide_overlays")
		panel:CheckBox("Hide Thing Events in Chat Text Box", "thing_hide_chat_events")
		panel:CheckBox("Admin / Debug Infection ESP Overlay", "thing_cl_admin_esp")

		panel:Help("--- Community ---")
		local btnYT = panel:Button("Visit Infection Admirer on YouTube")
		btnYT.DoClick = function()
			gui.OpenURL("https://www.youtube.com/@InfectionAdmirer")
		end
	end)
end)

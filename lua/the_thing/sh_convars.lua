-- The Thing: Outpost 31 Infection
-- Replicated server ConVars & client atmosphere/ESP ConVars

THE_THING = THE_THING or {}

local svFlags = bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY)

THE_THING.CVars = {
	AggressiveMode = CreateConVar("thing_aggressive_mode", "0", svFlags, "0 = Stealth Infiltration (default), 1 = Immediate Aggressive Outbreak", 0, 1),
	PlayerInfection = CreateConVar("thing_player_infection", "1", svFlags, "Allow Thing attacks to secretly infect players and grant the Playable Thing SWEP", 0, 1),
	PlayerClones = CreateConVar("thing_player_clones", "1", svFlags, "Spawn a disguised Imitation NPC wearing a slain player's playermodel", 0, 1),
	InfectionCooldown = CreateConVar("thing_infection_cooldown", "12", svFlags, "Seconds between silent assimilations by an Imitation NPC", 2, 120),
	WitnessRadius = CreateConVar("thing_witness_radius", "550", svFlags, "Sightline radius within which witnesses prevent silent assimilation", 100, 2000),
	FireMultiplier = CreateConVar("thing_fire_multiplier", "2.5", svFlags, "Damage multiplier for fire & explosive damage against Thing creatures", 1.0, 10.0),
	BulletResistance = CreateConVar("thing_bullet_resistance", "0.90", svFlags, "Damage multiplier for conventional bullets against active Thing creatures", 0.1, 1.5),
	SpiderHeadChance = CreateConVar("thing_spiderhead_chance", "0.65", svFlags, "Chance (0-1) a Norris Spider-Head detaches on non-fire death", 0, 1),
	CorpseReviveEnable = CreateConVar("thing_corpse_revive_enable", THE_THING.Config.CorpseRevive.Enabled and "1" or "0", svFlags, "Revive unburned Thing corpses if they were not killed/charred by fire", 0, 1),
	CorpseReviveTime = CreateConVar("thing_corpse_revive_time", tostring(THE_THING.Config.CorpseRevive.DelaySeconds or 14), svFlags, "Seconds before an unburned Thing corpse revives into a live Thing", 4, 60),
	LimbSevering = CreateConVar("thing_limb_severing", "1", svFlags, "Allow shooting limbs off Things so severed arms/legs mutate into crawling Thing Limbs after 3s", 0, 1),
	AllowRedisguise = CreateConVar("thing_allow_redisguise", "1", svFlags, "Allow isolated active Things out of combat to transform back into disguised stealth infected", 0, 1),
	CorpseFeeding = CreateConVar("thing_corpse_feeding", "1", svFlags, "Allow active Things to devour unburned corpses for Biomass/HP or assimilate them into new Things", 0, 1),
	BlairThreshold = CreateConVar("thing_blair_threshold", "3", svFlags, "Assimilations required for an Assimilator to evolve into a Blair-Thing", 1, 15),
	MaxThings = CreateConVar("thing_max_things", "14", svFlags, "Maximum simultaneous active Thing monsters", 2, 50),
	BloodTestQuick = CreateConVar("thing_bloodtest_quick", "0", svFlags, "0 = Authentic two-step Petri Dish + heated wire, 1 = Handheld quick blood test", 0, 1),
	BloodTestRevealRadius = CreateConVar("thing_bloodtest_reveal_radius", "700", svFlags, "Radius within which a positive blood test forces the linked Imitation to erupt", 150, 3000),
	DelayedInfectionMin = CreateConVar("thing_delayed_infection_min", "20", svFlags, "Minimum seconds before a delayed infection (claws/fluid/crawler) activates (reads CLEAN on blood tests until then)", 5, 180),
	DelayedInfectionMax = CreateConVar("thing_delayed_infection_max", "45", svFlags, "Maximum seconds before a delayed infection activates", 10, 300),
	AutoRoamDoors = CreateConVar("thing_npc_autoroam_doors", "0", svFlags, "Allow idle NPCs to autonomously walk around and open/close doors on their own", 0, 1),
	DoorBreaking = CreateConVar("thing_door_breaking", "1", svFlags, "Allow active Things and transformed infected players to smash doors off their hinges", 0, 1),
	ScientistGuards = CreateConVar("thing_scientist_guards", "2", svFlags, "Number of nearby armed guards that automatically follow and protect each Scientist", 0, 4),
	DogImmobileChance = CreateConVar("thing_dog_immobile_chance", "0.35", svFlags, "Chance (0-1) a Dog-Thing or infected Husky mutates into an Immobile Grapple-Thing", 0, 1),
	SilentHearEnable = CreateConVar("thing_silent_hear_enable", "1", svFlags, "Allow uninfected NPCs in close proximity to hear silent assimilations and investigate", 0, 1),
	SilentHearRadius = CreateConVar("thing_silent_hear_radius", "340", svFlags, "Hearing radius (units) within which nearby NPCs hear silent assimilations", 80, 700),
	OutpostSpawnWeapons = CreateConVar("thing_outpost_spawn_weapons", "1", svFlags, "gm_outpost31: Spawn weapons, explosives, hazmat suit, and supply kits across Outpost 31", 0, 1),
	OutpostDaylight = CreateConVar("thing_outpost_daylight", "0", svFlags, "gm_outpost31 lighting: 0 = Polar Twilight / Dark Night (default), 1 = Overcast Polar Daylight", 0, 1),
	OutpostRoomLabels = CreateConVar("thing_outpost_room_labels", "1", svFlags, "gm_outpost31: Display room label signs throughout Outpost 31", 0, 1),
	OutpostSpecialFeatures = CreateConVar("thing_outpost_special_features", "1", svFlags, "gm_outpost31: Enable interactive map features (power breaker, infirmary blast seal, kennel bolt, alarm)", 0, 1),
	OutpostSpawnFrozenThing = CreateConVar("thing_outpost_spawn_frozen", "1", svFlags, "gm_outpost31: Automatically spawn the Frozen Thing in Cold Storage on map load", 0, 1),
	OutpostSpawnCameras = CreateConVar("thing_outpost_spawn_cameras", "1", svFlags, "gm_outpost31: Automatically spawn wall-mounted security cameras in important rooms", 0, 1),
	InfiniteAmmo = CreateConVar("thing_infinite_ammo", "0", svFlags, "Allow infinite ammo on all Outpost 31 SWEPs (0 = finite realistic ammo)", 0, 1),
	FlamethrowerMisfire = CreateConVar("thing_flamethrower_misfire", "0", svFlags, "Allow flamethrowers to sputter and misfire randomly", 0, 1),
	FlamethrowerMisfireChance = CreateConVar("thing_flamethrower_misfire_chance", "0.12", svFlags, "Chance (0.02-0.50) of flamethrower misfire per check when enabled", 0.02, 0.50),
	HideChatEvents = CreateConVar("thing_hide_chat_events", "0", svFlags, "Hide Thing event notifications from the chat text box", 0, 1),
	PlayerCorpseRevive = CreateConVar("thing_player_corpse_revive", "1", svFlags, "When a player becomes a Thing Corpse, prompt to Die Now or Revive as a Thing in 10s with held weapons", 0, 1),
	MergeSplitEnable = CreateConVar("thing_merge_split_enable", "1", svFlags, "Allow active Things to merge (+1 biomass) and split (-1 biomass) with custom animations", 0, 1),
	TrueFormBiomass = CreateConVar("thing_trueform_biomass", "10", svFlags, "Biomass required for an Apex Boss (Blair/Amalgam) to seek open space and evolve into The True Form", 3, 25),
	DefibWindow = CreateConVar("thing_defib_window", "20", svFlags, "Seconds after death during which a Defibrillator or Doctor NPC can revive a corpse", 5, 60),
}

-- Respect Garry's Mod's built-in "Disable Thinking" checkbox (ai_disabled 1) across all NextBots & AI loops
local aiDisabledCVar = GetConVar("ai_disabled")
function THE_THING.IsAIDisabled()
	if not aiDisabledCVar then
		aiDisabledCVar = GetConVar("ai_disabled")
	end
	return aiDisabledCVar and aiDisabledCVar:GetBool() or false
end

if CLIENT then
	THE_THING.ClientCVars = {
		Blizzard = CreateClientConVar("thing_cl_blizzard", "0", true, false, "Enable Outpost 31 Antarctic blizzard snow, fog, and polar wind", 0, 1),
		TensionAudio = CreateClientConVar("thing_cl_tension_audio", "1", true, false, "Enable low-bass heartbeat tension cues near Things & blood tests", 0, 1),
		AdminESP = CreateClientConVar("thing_cl_admin_esp", "0", true, true, "Admin/Sandbox debug overlay revealing disguised Imitations and infected players", 0, 1),
		HideOverlays = CreateClientConVar("thing_cl_hide_overlays", "0", true, false, "Hide all addon HUD banners, visor frames, gauges, and overlays", 0, 1),
		ShowGuideOnStart = CreateClientConVar("thing_cl_show_guide_on_start", "1", true, false, "Show Outpost 31 Field Manual automatically on first use", 0, 1),
	}
end

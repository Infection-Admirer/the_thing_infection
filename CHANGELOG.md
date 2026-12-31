# Changelog

All notable changes to **The Thing: Outpost 31 Infection** are documented here.

## [1.1.0] — 2026-12-30

### New Features
- **THE TRUE FORM Mega-Boss (`npc_thing_trueform`)**: Evolves when a Boss reaches **10 Biomass** (`thing_trueform_biomass`) and finds enough open space (`5×` boss size, `6×` source boss HP, immobile, `120%` fire damage with no burn effect, custom Boss HUD bar, full player tracking & animations). Abilities include spawning Normal Things, Roar (`15` dmg AoE), Vomit (`75%` delayed infect, blocked by intact Hazmat), Claw Swipes, and Grab-to-Biomass.
- **Thing Merge/Split & Procedural Animations**: Things can merge (`+1` Biomass) and split (`-1` Biomass) with custom animations (`thing_merge_split_enable`). Added per-variant procedural locomotion/attack animations (`sh_thing_anims.lua`) and distinct special abilities across the Thing roster.
- **8 New Custom-Modeled SWEPs & 38 Custom Ammo Types**:
  - Added **Outpost 9mm Semi-Auto Pistol**, **5.56mm Assault Rifle**, **7.62mm LMG**, **.308 Sniper Rifle**, **Dual 9mm Pistols** (`LMB` left / `RMB` right), **Dual .357 Revolvers** (reduced accuracy, reload animations, `MMB` ADS), **Outpost Defibrillator** (v3 rounded model), and **Outpost 31 Binoculars**.
  - Added **9 dedicated ammo box entities** and the **Outpost Universal Ammo Crate** covering all 38 custom ammo types with balanced stats.
- **Doctor / Medic NPCs & Player Revival Loop**:
  - Added **Outpost Doctor** (`npc_thing_doctor`) and **Combine Medic** (`npc_thing_combine_doctor`) who revive dead uninfected NPCs and players within **20s** (`thing_defib_window`).
  - Players slain by a Thing follow the 50/50 infected-corpse rule, get a **`Space` to die now / wait for revival** prompt, and infected player corpses get a **10s revive-as-Thing** prompt keeping held weapons (`thing_player_corpse_revive`). Reviving an infected corpse with a Defibrillator cuts off hands and turns them into a Thing corpse after 4s.
- **Flamethrower Overhaul**: Rebuilt M2 Napalm Flamethrower and Combine Pulse-Flamer with selectable fire modes, projectiles, plasma fire, heat/venting, and reload mechanics.

### AI, Balance & Visual Fixes
- **Husky & Prepper AI**: Overhauled Husky fight/flee behavior; toned down Doomsday Prepper random aggression and slowed trust gain.
- **Steam Community Bug Fixes**:
  - Fixed Amalgam (`amalgam_thing_v4.mdl`) and severed limbs (`severed_limb_arm_v2.mdl`, `severed_limb_leg_v2.mdl`) walking/orienting sideways.
  - Patched `maps/gm_outpost31.nav` to a single connected component (**720** NavAreas — fixed Kennel, Bunk B, bidirectional Basement stairs, removed 28 stray vent/duct areas) and added wall-ejection abort logic to `sv_vent_crawler.lua`.
  - Preserved victim model, skin, and bodygroups across Thing transformations and lifecycles.
  - Fixed crash when breaking swinging `prop_door_rotating` doors via deferred retirement.
  - Hardened Norris-Thing, Spider-Head, and merge sequences against freezing/invisibility.
  - Unified `THE_THING.IsThingCorpseEntity` and `THE_THING.BurnCorpseEntity` across all fire/incendiary call sites so **Blood Crawler** and **Severed Limb** corpses burn cleanly.
- **Pose, Vibration & Pacing Polish**:
  - Fixed ValveBiped arm/elbow abduction axes and forearm-aligned claws; removed floating Norris spine/scapula props and seated `norris_chest` forward.
  - Removed head-rocking and softened chest/spine/rib/torso rocking across Thing models.
  - Replaced variable-frequency `CurTime() * runFrac` phase modulation with per-entity **integrated phase** (`_ThingAnimPhase`) and smoothed `runFrac`, eliminating hand and torso vibration.
  - Consolidated transform, sneak, and vent-crawl bone poses into `sh_thing_anims.lua` running in `PreDrawOpaqueRenderables` (`isDraw3DSkybox` filter).
  - Calmed Thing `WalkSpeed`/`RunSpeed` (~15–22%) and procedural stride cadence (~33%).
  - Added `WalkUnarmed_all`, `Idle_Unarmed`, and `*_RIFLE` locomotion fallbacks in `PlaySafeActivity` so Combine Soldier Things no longer glide in `Idle1` or walk holding an invisible rifle.
  - Added **15 missing icons** (`npc_thing_doctor`, `npc_thing_combine_doctor`, `npc_thing_trueform`, `ent_thing_generator`, `ent_thing_ammo_crate`, 9 ammo boxes, and `maps/thumb/gm_outpost31.png`).

### Testing & Release Automation
- Added 2-tier test suite: **20 offline Tier 1 checks** (`tests/test_lua_static.py`, `test_assets.py`, `test_models.py`, `test_navmesh.py`) and live GMod regression suite (`tests/gmod_regression_suite.lua`).
- Added GitHub Actions CI (`.github/workflows/ci.yml`) and automated GitHub Release → Steam Workshop publishing (`.github/workflows/publish-workshop.yml`).
- Updated the in-game 7-tab Outpost 31 Field Manual (`cl_guide_menu.lua`) to **v1.1.0**.

---

## [1.0.0] — 2026-12-27 (Initial Release)

First public release of **The Thing: Outpost 31 Infection**, a 100% self-contained, zero-Workshop-dependency Garry's Mod Sandbox addon.

### Highlights
- **Stealth Infiltration & Outbreak Mechanics**
  - Disguised Imitations with 5-second silent assimilation sequences (on both NPCs and un-hazmatted players), close-range NPC hearing, and door-opening investigation.
  - Undetectable **20–45s delayed infections** (read **CLEAN** on Blood Tests until incubation completes) from claws, Infection Fluid, Blood Crawlers, Severed Limbs, and unburned corpse contact.
  - Fire and explosives kill Things permanently; non-fire kills leave dormant corpses that stay grounded and twitch before reviving (with either writhing tendrils or non-tentacle bone-cracking blood spasms) unless burned or blasted.
  - **2011-style shoot-off limb severing** (`thing_limb_severing`): severed limbs twitch on the ground and mutate into crawling Severed Thing Limbs after 3 seconds unless burned.
  - Rare **Play Dead** ambushes, **faction side switching** (`thing_set_faction rebel | combine | neutral`), Combine–Resistance outbreak truces, witness awareness, and persistent Trust.

- **12 Thing Variants & 2 Apex Bosses**
  - Cohesive base-model multi-look variants (3–4 looks per class) with bone-aligned custom horror anatomy and selective, wall-safe clotted-crimson tentacles.
  - Includes **Assimilator**, **Palmer (Chest-Maw)**, **Split-Face / Bennings**, **Norris-Thing (Stalker)**, **Bile-Spitter**, **Kennel / Dog-Thing**, **Norris Spider-Head** (10s QTE), **Blood Crawler**, **Immobile Grapple-Thing**, **Severed Thing Limb**, **Blair-Thing (1650 HP Apex Boss)**, and **Edvard-Adam Amalgam (1600 HP Apex Boss)** with custom HL2-style animated model (`amalgam_thing_v3.mdl`).

- **18 Custom-Modeled SWEPs & Selectable Ammo**
  - **Outpost 12G Pump Shotgun** & **4G Heavy Shotgun**: Zero-centered ADS, gun bash (`V` / `MMB` / `E+LMB`), and 5 ammo modes (`B` / `E+R`).
  - **Outpost .357 Revolver**: 5 balanced cylinder loads (*Magnum, Hollow Point, Incendiary, Armor-Piercing, Ratshot*).
  - **M2 Napalm Flamethrower**, **Combine Plasma Flamer**, **CO2 Fire Extinguisher**, **Molotov**, **Dynamite / Detonator / C4**, **Survival Knife**, **Cellular Purge Serum**, **Blood Test Kit**, **Barricade Hammer**, **Flame Trap**, **Laser Mine**, **Hazmat Patch Kit**, **Security Camera Kit**, **Playable Thing SWEP**, plus the **Infection Director** `gmod_tool`.

- **9 Specialist NPCs & Live CCTV Security**
  - **Outpost Scientist** & **Combine Hazmat Scientist** (with armed guard escorts), **Doomsday Prepper** & **Combine Hazmat Prepper**, **Outpost Trapper** & **Combine Trapper**, **Combine Flameteam** (55% fire resistance), **Outpost Security Officer** (`.357` + Molotovs), and **Combine Security Officer** (`AR2` + incendiary rounds + Molotovs).
  - Deployable, sabotagable, and repairable **Security Cameras** linked to the **Security Camera Console** and automatic Security Officer dispatch.

- **Included Map: `gm_outpost31` & Field Manual**
  - 9-room Polar Twilight compound (`thing_outpost_daylight` toggle), boltable Dog Kennel Gate, Infirmary Blast Seal, Power Breaker & repairable Main Generators, Radio Distress Alarm, Cold Storage Frozen Thing, Snow-Cat Bay, underground tunnels, NavMesh, and a 29-portal crawlable vent network.
  - Built-in 7-tab **Outpost 31 Field Manual** (`thing_guide` / `thing_help`) opening once on first use.
  - Complete GitHub documentation (`README.md`, `LICENSE`, `CONTRIBUTING.md`, `CONTRIBUTORS.md`, and `.github/` templates).

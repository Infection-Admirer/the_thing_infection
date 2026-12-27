# The Thing: Outpost 31 Infection — Project Overview & Agent Notes

100% self-contained, zero-Workshop-dependency Garry's Mod Sandbox addon inspired by *The Thing* (1982 & 2011). Currently at **v1.0.0** on `main`. Install or symlink/junction the repository folder into `garrysmod/addons/the_thing_infection/`.

## Core Architecture
- **Shared / Loader**: `lua/autorun/sh_the_thing_loader.lua`, `lua/the_thing/sh_config.lua`, `lua/the_thing/sh_convars.lua`.
- **Server Systems**:
  - `sv_infection_manager.lua` — Stealth infiltration, delayed infections (`20–45s`, **read CLEAN on Blood Tests until expiry**), silent assimilation animations + close-range NPC hearing & door-opening investigation, play-dead, pack chain-reveal, witness awareness, Sandbox Undo/Cleanup ownership transfer (`THE_THING.TransferUndoOwnership`).
  - `sv_combat_hooks.lua` — Fire/explosive (`DMG_BLAST`) permanent Thing kills, bullet scaling, `npc_bullseye` damage forwarding, Combine Flameteam 55% fire resistance, infected door breaking (`THE_THING.DamageAndBreakDoor`).
  - `sv_hazmat.lua` — Wearable HL2 Hazmat Suit (`ent_thing_hazmat`), Bio-Seal integrity buffer, Spider-Head/Blood Crawler immunity, 35% Thing damage reduction, Patch Kit repairs.
  - `sv_npc_tactics.lua` — NPC flamethrower firing, out-of-CQC corpse burning, shooting explosives near Things, Combine–Resistance truce, panic/comfort, autonomous roaming (`thing_npc_autoroam_doors`), trap avoidance & Trapper crouching.
  - `sv_specialists.lua` — 9 specialist NPCs: Outpost Scientist, Combine Hazmat Scientist (each escorted by `thing_scientist_guards` armed guards), Doomsday Prepper, Combine Hazmat Prepper, Outpost Trapper, Combine Trapper, Combine Flameteam, Outpost Security Officer, and Combine Security Officer.
  - `sv_outpost31_map.lua` & `sv_vent_crawler.lua` — `gm_outpost31` interactive buttons (Power Breaker, Infirmary Lock, Boltable Dog Kennel Gate, Radio Alarm), `thing_outpost_spawn_weapons`, Polar Twilight/Daylight lighting, and 6-line NPC/Thing vent crawling (respecting Vent Barricades).
- **Client UI / Visuals**: `cl_visuals_hud.lua` (bone-aligned HL2 horror props, selective darker clotted-crimson wall-safe tentacles, non-tentacle corpse revive spasms, Player QTE HUD, Admin ESP), `cl_atmosphere.lua`, `cl_spawnmenu.lua`, `cl_guide_menu.lua` (7-tab Field Manual).
- **Entities & Weapons**: 41 entity classes (Assimilator, Palmer, Split-Face, Norris, Bile-Spitter, Blair-Thing, Amalgam, Severed Limb, Dog-Thing, Husky, Spider-Head, Blood Crawler, Immobile Grapple-Thing, Imitation, Frozen Thing, 9 Specialists, Barricades, Traps, Explosives, Hazmat, Petri Dish, Fuel Can, Cameras, Monitor, Computer, Generator, Outbreak Spawner) and 18 custom-modeled SWEPs + `gmod_tool` Infection Director stool.
- **Map**: `maps/gm_outpost31.bsp` + `maps/gm_outpost31.nav` (825 NavAreas: 9-room main compound, smaller barred boltable kennel, Snow-Cat Bay, giant underground basement & tunnels connected to Blair's Ice Cavern, 6 crawlable vent lines, dense `info_node` graph).

## Standing User Preferences & Design Rules
- **No helicopter** on the Outpost 31 helipad.
- **Polar Twilight** is the default `gm_outpost31` lighting (with Overcast Daylight toggle via `thing_outpost_daylight`).
- **Darker clotted-crimson** tentacle color palette.
- **Delayed infections** must always read **CLEAN** on Blood Tests until the incubation timer expires (visible in Admin ESP).
- **Keep external dev/debug bridges separate** — never bundle them inside this addon.
- **Clean atomic Git commits** for each feature group or bugfix.

## Live Testing & Engine Gotchas (Important!)
- **Live Testing via `gmod-dev_gmod_dev_mcp`**: Use `eval_lua`, `capture_screenshot`, `run_console_command`, and `get_lua_errors` to verify changes live in GMod (always check for `0` Lua errors).
- **C++ NPCs vs. Lua NextBots**: Valve `npc_citizen`/`npc_combine_s` cannot shoot `base_nextbot` directly. Every active Thing maintains an **unparented, Think-synced `npc_bullseye`** positioned just above `maxs.z + 4` (`spawnflags = 0`, `COLLISION_GROUP_DEBRIS`). Always keep the Lua NextBot **`D_NU`** and set **`D_HT, 99`** *exclusively* on `NPCTargetBullseye` so C++ `BestEnemy()` never steals `m_hEnemy` off the bullseye.
- **Client Custom `.mdl` Check**: On `CLIENT`, `util.IsValidModel()` returns `false` for newly compiled unprecached models; use `file.Exists(mdl, "GAME")`.
- **NextBot Zero-Gravity & Death Quirks**: Call `loco:SetGravity(0)` and update position in `ENT:Think()` (66Hz) for suspended states (Immobile ceiling-hang, Spider-Head head-latch). Guard `Health() <= 0` in `OnInjured`/`Think` and use `CollapseToDeadBody()` for single-mesh custom `.mdl`s.
- **NPC Weapons & Holdtypes**: `npc_citizen` lacks animations for `weapon_357` (use `weapon_thing_revolver` with `"pistol"` holdtype + `CanBePickedUpByNPCs` + `NPCShoot_Primary`); `Combine_Soldier`/`Combine_Super_Soldier` animate cleanly with `"ar2"`/`"smg1"`, not `"rpg"`/`"shotgun"`.
- **Doorway & `prop_door_rotating` Rules**: Never set spawnflag `1024` (`SF_DOOR_NON_SOLID_TO_PLAYER`) on `prop_door_rotating` — use `8192` (`Use Closes`). HL2 `door01_left`/`door03_slotted_left` slabs are exact `46u` wide (`92u` double). Keep `Path("Follow")` lookahead tight (`36u`) for indoor doorways.
- **Proxy NPC Undo**: Any proxy entity or morphing Thing that replaces an entity must call `THE_THING.TransferUndoOwnership(oldEnt, newEnt)` before `oldEnt:Remove()`.
- **Map Recompile & Live Hot-Swap**: To overwrite `maps/gm_outpost31.bsp` without closing GMod, run `changelevel gm_flatgrass`, copy the compiled `.bsp`, then `changelevel gm_outpost31`. Compile custom models with `studiomdl.exe` and maps with `vbsp`/`vvis`/`vrad` from Garry's Mod `bin/`.
- **Build & Validation Scripts** (kept locally outside the published addon package):
  - `verify_addon.py` — static Lua syntax/net-string/entity validator
  - `build_outpost31_v4.py` — Outpost 31 v4 VMF & custom signage generator
  - `build_phase2_custom_sweps_and_icons.py` — custom SWEP `.mdl` + 3D Phong icon builder

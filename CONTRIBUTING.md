# Contributing

Contributions, bug reports, balance suggestions, and pull requests are welcome!

## Repository Layout
- `lua/autorun/sh_the_thing_loader.lua` — Master loader, version string (`1.1.0`), & net string registration
- `lua/the_thing/` — Shared config/ConVars/ammo/animations, server AI/combat/infection/revival/map systems, client HUD/atmosphere/cameras/Field Manual
- `lua/entities/` — **59** entity classes (Thing monsters, True Form, 11 specialists incl. Doctors/Medics, 9 ammo boxes + Universal Crate, traps, props, interactive map entities)
- `lua/weapons/` — **26** custom-modeled SWEPs + `gmod_tool` Infection Director stool
- `models/the_thing/`, `materials/` — Custom compiled `.mdl` assets, `.vtf`/`.vmt` materials, and 256×256 Spawnmenu icons
- `maps/gm_outpost31.bsp`, `maps/gm_outpost31.nav`, `maps/thumb/gm_outpost31.png` — Custom Outpost 31 map, single-component NavMesh (`720` areas), and map thumbnail
- `tests/` — Offline Tier 1 static/binary audit suite (`unittest`) & live Tier 2 GMod regression suite (`gmod_regression_suite.lua`)
- `.github/workflows/` — `ci.yml` (Tier 1 tests on push/PR) & `publish-workshop.yml` (Release → Steam Workshop publishing)

## Important Garry's Mod Engine Notes
- **C++ NPCs vs. Lua NextBots**: Keep Lua Thing NextBots `D_NU` toward HL2 NPCs and apply `D_HT, 99` *exclusively* on `ent.NPCTargetBullseye` (`ThingParent` back-link) so Valve's `BestEnemy()` never steals focus off the bullseye.
- **Procedural Bone Animations**: Keep `lua/the_thing/sh_thing_anims.lua` as the single owner of live Thing bone rotations; integrate locomotion phase incrementally with `dt` (`_ThingAnimPhase`) — never multiply `CurTime()` by `runFrac`. Run bone updates in `PreDrawOpaqueRenderables` filtering `bDepth or isDraw3DSkybox` (not `bSkybox`).
- **Combine Soldier Locomotion**: `models/combine_soldier.mdl` lacks unarmed `ACT_WALK`/`ACT_RUN`/`ACT_WALK_CROUCH`; always route locomotion through `ENT:PlaySafeActivity` (prefers `WalkUnarmed_all`/`Idle_Unarmed` with `*_RIFLE` fallbacks).
- **Door Breaking**: Never call `door:Remove()` synchronously on `prop_door_rotating` — use deferred retirement via `THE_THING.DamageAndBreakDoor`.
- **Corpse Burning**: Always check/burn Thing corpses via `THE_THING.IsThingCorpseEntity` and `THE_THING.BurnCorpseEntity` so both `prop_ragdoll` and `prop_physics` corpses (Blood Crawler, Severed Limb) burn consistently.
- **Custom Model Checks on `CLIENT`**: Use `file.Exists(mdl, "GAME")` rather than `util.IsValidModel()` for newly compiled unprecached models.
- **`SOLID_VPHYSICS` Collision**: Always compile a `$collisionmodel` (`.phy`) for shootable custom props or fall back to `PhysicsInitBox` + `SOLID_OBB`.
- **Undo/Cleanup Transfer**: Whenever one entity replaces another (eruption, morph, re-disguise, play-dead), call `THE_THING.TransferUndoOwnership(oldEnt, newEnt)` before `oldEnt:Remove()`.
- **No Workshop Dependencies**: Do not add external addon dependencies, obfuscation, `RunString`/`CompileString`, or remote `http.Fetch` calls.
- **Asset Hygiene**: Only submit original/procedural assets or references to stock HL2/GMod VPK paths. Do **not** submit ripped movie audio, posters, logos, or copyrighted third-party files.

## Testing Checklist Before Opening a PR
1. Run the offline Tier 1 suite (all **20** checks must pass):
   ```bash
   python -m unittest discover -s tests -t . -v
   ```
2. Test changed features live in Garry's Mod (singleplayer or local listen server), run `tests/gmod_regression_suite.lua` when touching core AI/combat/map systems, and verify **0 Lua errors**.
3. Test cleanup (Undo, kill/incinerate, `thing_kill_all`) and ensure no stray timers or entities remain.
4. Ensure every new `list.Set("NPC", ...)`, `ENT.Spawnable = true`, `SWEP.Spawnable = true`, and `maps/*.bsp` ships with a matching icon/thumbnail (enforced by `test_all_spawnmenu_items_and_maps_have_icons`).
5. Keep commits small, descriptive, and atomic (e.g., `fix(combat): ...`, `feat(ai): ...`).

## Balance Guideline
- Do **not** change shotgun ammo damage values, pellet counts, force, or special effects unless explicitly requested in the issue/PR discussion. Shotguns are balanced through non-damage mechanical levers (tube capacity, reserve cost, cadence, recoil, spread, ADS speed, max range).

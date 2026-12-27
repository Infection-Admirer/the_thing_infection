# Contributing

Contributions, bug reports, balance suggestions, and pull requests are welcome!

## Repository Layout
- `lua/autorun/sh_the_thing_loader.lua` — Master loader & net string registration
- `lua/the_thing/` — Shared config/ConVars, server AI/combat/infection/map systems, client HUD/atmosphere/cameras/Field Manual
- `lua/entities/` — 41 entity classes (Thing monsters, specialists, traps, props, interactive map entities)
- `lua/weapons/` — 18 custom-modeled SWEPs + `gmod_tool` Infection Director stool
- `models/the_thing/`, `materials/` — Custom compiled `.mdl` assets, `.vtf`/`.vmt` materials, and 256×256 Spawnmenu icons
- `maps/gm_outpost31.bsp` & `.nav` — Custom Outpost 31 map and NavMesh

## Important Garry's Mod Engine Notes
- **C++ NPCs vs. Lua NextBots**: Keep Lua Thing NextBots `D_NU` toward HL2 NPCs and apply `D_HT, 99` *exclusively* on `ent.NPCTargetBullseye` (`ThingParent` back-link) so Valve's `BestEnemy()` never steals focus off the bullseye.
- **Custom Model Checks on `CLIENT`**: Use `file.Exists(mdl, "GAME")` rather than `util.IsValidModel()` for newly compiled unprecached models.
- **`SOLID_VPHYSICS` Collision**: Always compile a `$collisionmodel` (`.phy`) for shootable custom props or fall back to `PhysicsInitBox` + `SOLID_OBB`.
- **Undo/Cleanup Transfer**: Whenever one entity replaces another (eruption, morph, re-disguise, play-dead), call `THE_THING.TransferUndoOwnership(oldEnt, newEnt)` before `oldEnt:Remove()`.
- **No Workshop Dependencies**: Do not add external addon dependencies, obfuscation, `RunString`/`CompileString`, or remote `http.Fetch` calls.
- **Asset Hygiene**: Only submit original/procedural assets or references to stock HL2/GMod VPK paths. Do **not** submit ripped movie audio, posters, logos, or copyrighted third-party files.

## Testing Checklist Before Opening a PR
1. Verify `addon.json` is valid JSON and no Lua syntax errors exist.
2. Test changed features live in Garry's Mod (singleplayer or local listen server) and verify **0 Lua errors**.
3. Test cleanup (Undo, kill/incinerate, `thing_kill_all`) and ensure no stray timers or entities remain.
4. Keep commits small, descriptive, and atomic (e.g., `fix(combat): ...`, `feat(ai): ...`).

## Balance Guideline
- Do **not** change shotgun ammo damage values, pellet counts, force, or special effects unless explicitly requested in the issue/PR discussion. Shotguns are balanced through non-damage mechanical levers (tube capacity, reserve cost, cadence, recoil, spread, ADS speed, max range).

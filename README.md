# The Thing: Outpost 31 Infection

A **100% self-contained, zero-Workshop-dependency** Garry's Mod Sandbox addon inspired by *The Thing* (1982 & 2011). Built with custom procedural 3D models, native Half-Life 2 assets (referenced by path only), stealth infiltration AI, blood testing, playable infection mechanics, CCTV security, automated tests, and the custom `gm_outpost31` map. Currently at **v1.1.0**.

> **Disclaimer**: This is an **unofficial, free, non-commercial fan-made addon** for Garry's Mod. It is not affiliated with, endorsed by, or sponsored by Universal Pictures or Valve Corporation. No movie audio, video, posters, logos, or redistributed Valve VPK assets are included.

---

## Key Features

### Stealth Infiltration, Revival & Outbreak Mechanics
- **Disguised Imitations**: Infected NPCs stay disguised until caught, cornered, burned, or tested. Alone with an uninfected victim (NPC or un-hazmatted player), they perform a 5-second silent assimilation sequence — nearby NPCs can hear the struggle, open doors to investigate, and expose the Thing.
- **Delayed Infections**: Claw strikes, Infection Fluid, Blood Crawlers, Severed Thing Limbs, True Form vomit, and unburned corpse contact can trigger undetectable **20–45s delayed infections** that read **CLEAN** on Blood Tests until incubation finishes.
- **Fire & Explosives Kill Permanently**: Active Things resist conventional bullets. Non-fire kills leave dormant corpses (including Blood Crawler and Severed Limb corpses) that stay grounded and twitch before reviving after ~14s unless burned or blasted.
- **Biomass Merge & Split**: Things can merge (`+1` Biomass) or split (`-1` Biomass to spawn another Thing) with custom writhing animations (`thing_merge_split_enable`).
- **2011-Style Shoot-Off Limb Severing**: Non-fire gunfire focused on a Thing's arms or legs severs them (`thing_limb_severing`). Severed limbs twitch on the floor and mutate into crawling **Severed Thing Limbs** after **3 seconds** unless burned!
- **Player Death, Defibrillator & Thing-Corpse Revival**: Players killed by a Thing face the same 50/50 infected-corpse chance as NPCs. On death, press `Space` to die immediately or wait up to **20s** (`thing_defib_window`) for revival via the **Outpost Defibrillator** or Doctor/Medic NPCs. Infected player corpses get a prompt to die now (`Space`) or revive as a Thing in **10s** keeping held weapons (`thing_player_corpse_revive`).
- **Selective, Wall-Safe Tentacles**: Only select Thing forms and looks sprout dark clotted-crimson tentacles; others rely cleanly on claws, maws, and bile sacs. All tentacles slide along walls, floors, ceilings, and closed doors instead of clipping through.
- **Factions, Witnessed Trust & Rare Play Dead Ambushes**: Switch player faction (`thing_set_faction rebel | combine | neutral`). Combine and Resistance hold a temporary truce during outbreaks. NPCs remember witnessed actions (burning corpses `+Trust`, breaking doors `−Trust`). Doomsday Preppers gain trust more slowly and no longer attack neutral bystanders randomly.

### 13 Thing Variants & 3 Apex Bosses (Multiple Looks Each)
Every Thing class uses smooth per-variant procedural locomotion/attack animations and rolls from **3–4 distinct cohesive visual looks** (preserving victim models across transformations!):
- **Assimilator Thing** (320 HP) — Pounce lunge & Infection Fluid spit.
- **Palmer-Thing** (360 HP) — Custom gaping Chest-Maw & tongue grapple yank.
- **Split-Face / Bennings-Thing** (410 HP) — Twin fused skulls, Bennings claw & panic shriek.
- **Norris-Thing (Stalker)** (220 HP) — Custom split ribcage maw, osseous scythe-claws & predatory pounce lunge.
- **Bile-Spitter Thing** (350 HP) — Custom bile glands & acid mandibles; triple bile volley & non-fire death rupture.
- **Kennel / Dog-Thing** (260 HP) — Disguised Siberian Husky (updated fight/flee AI) that erupts into twin-jet hunter or Immobile Thing.
- **Norris Spider-Head** (85 HP) — Hides from groups/flamers; 10s head-latch QTE on isolated victims.
- **Blood Crawler** (45 HP) — Bursts from positive Petri Dishes, hides under props, revives unless burned.
- **Immobile Grapple-Thing** (420 HP) — Ceiling-hanging limbless torso on 3 taut fleshy tendrils.
- **Severed Thing Limb** (65 HP) — Animated crawling forearm/leg mutated from severed limbs after 3s.
- **Blair-Thing (Apex Boss)** (1650 HP) — Ground-Slam, Tendril Grapple, Tendril Storm, door-smashing Bull-Rush Charge, Biomass Regeneration & bud-off.
- **Edvard-Adam Amalgam (Apex Boss)** (1600 HP) — Custom HL2-style animated twin-headed titan (`amalgam_thing_v4.mdl`) with Sonic Terror Roar, leaping Scythe Cleave, 5-shot Bile Fan & Biomass Fission.
- **THE TRUE FORM (Mega-Boss)** — Evolves when a Boss reaches **10 Biomass** (`thing_trueform_biomass`) and finds open space. `5×` boss size, `6×` source boss HP, immobile, takes `120%` fire damage (no burn effect), custom Boss HUD bar, spawns Normal Things, Roars (15 dmg AoE), Vomits (`75%` delayed infect; blocked by intact Hazmat), Claw Swipes, and Grab-to-Biomass attacks.

### 26 Custom-Modeled SWEPs & 38 Custom Ammo Types
- **Outpost 12G Pump & 4G Heavy Shotguns** (`-24%` move speed): Zero-centered ADS (`RMB`), Gun Bash (`V` / `MMB` / `E+LMB`), and 5 ammo modes (`B` / `E+R` timed swap).
- **Outpost .357 Revolver**: 5 balanced cylinder loads (*Magnum, Hollow Point, Incendiary, Armor-Piercing, Ratshot*).
- **New Firearms & Dual-Wield**: **9mm Semi-Auto Pistol**, **5.56mm Assault Rifle**, **7.62mm LMG**, **.308 Sniper Rifle**, **Dual 9mm Pistols** (`LMB` left / `RMB` right), and **Dual .357 Revolvers** (reduced accuracy, reload animations, `MMB` ADS).
- **Overhauled Flamethrowers**: M2 Napalm Flamethrower & Combine Plasma Flamer with selectable fire modes, heat/venting, reload, and napalm/plasma projectiles.
- **Medical, Recon & Survival Gear**: **Outpost Defibrillator** (20s revival; infected corpses lose hands & turn in 4s), **Outpost 31 Binoculars**, CO2 Fire Extinguisher, Molotov Cocktail, Dynamite / Detonator / C4, Survival Knife, Cure Serum, Blood Test Kit, Barricade Hammer, Flame Trap, Laser Mine, Hazmat Patch Kit, Security Camera Kit, and the **Playable Thing SWEP**.
- **9 Custom Ammo Boxes + Universal Ammo Crate**: Dedicated spawnable ammo entities covering all 38 custom ammo types with full Spawnmenu icons.

### 11 Specialist NPCs, CCTV & `gm_outpost31`
- **11 Specialist NPCs**: **Outpost Doctor** & **Combine Medic** (revive dead players/NPCs within 20s), Outpost Scientist & Combine Hazmat Scientist (with armed guard escorts), Doomsday Prepper & Combine Hazmat Prepper, Outpost Trapper & Combine Trapper, Combine Flameteam, Outpost Security Officer, and Combine Security Officer.
- **Custom Map (`gm_outpost31`)**: 9-room compound, boltable Dog Kennel Gate, Infirmary Blast Seal, Power Breaker & repairable Main Generators, Radio Distress Alarm, Cold Storage Frozen Thing, Snow-Cat Bay, underground tunnels, Polar Twilight/Daylight toggle, **29-portal crawlable vent network**, cleaned single-component NavMesh (`720` areas), and live map thumbnail (`maps/thumb/gm_outpost31.png`).
- **Built-In Field Manual**: Opens once on first use (`thing_guide` / `thing_help` or via **Utilities → The Thing**).

---

## Installation

### Steam Workshop
Subscribe on Steam Workshop and launch Garry's Mod — no additional required items.

### Manual / Local (from GitHub)
1. Download or clone this repository into your `garrysmod/addons/` directory:
   ```text
   GarrysMod/garrysmod/addons/the_thing_infection/
   ```
2. Launch Garry's Mod. Open **Utilities → The Thing (Outpost 31)** or type `thing_guide` in console.

---

## Essential Keybinds & Console Commands

| Input / Command | Action |
|---|---|
| `B` or `E + R` | Timed ammo swap (Shotguns & `.357` Revolver) |
| `V`, `Middle Mouse`, or `E + LMB` | Shotgun Gun Bash |
| `LMB` / `RMB` (Dual Pistols) | Fire left / right pistol independently |
| `Middle Mouse` (`MMB`) | Dual-Wield ADS |
| `RMB` | Iron sights (ADS) / secondary fire |
| `Space` | Die immediately on death / Thing-corpse prompt |
| `+E` | Interact with Outpost buttons, cameras, Hazmat suits & Petri Dishes |
| `thing_guide` / `thing_help` | Open the Outpost 31 Field Manual |
| `thing_set_faction rebel \| combine \| neutral` | Switch player faction allegiance |
| `thing_start_outbreak [n]` | Secretly infect `n` random NPCs (Admin/SP) |
| `thing_reveal_all` / `thing_cure_all` / `thing_kill_all` | Outbreak Director controls (Admin/SP) |
| `thing_merge_split_enable 0 \| 1` | Toggle Thing biomass merging & splitting |
| `thing_trueform_biomass <n>` | Biomass required for a Boss to evolve into THE TRUE FORM (default `10`) |
| `thing_defib_window <sec>` | Defibrillator / Medic revival window (default `20`) |
| `thing_player_corpse_revive 0 \| 1` | Toggle player 10s Thing-corpse revival prompt |
| `thing_limb_severing 0 \| 1` | Toggle 2011-style shoot-off limb severing |
| `thing_outpost_daylight 0 \| 1` | Toggle Polar Twilight / Overcast Daylight on `gm_outpost31` |
| `thing_cl_blizzard 0 \| 1` | Toggle Antarctic blizzard, fog & wind |
| `thing_cl_admin_esp 0 \| 1` | Toggle Admin/Sandbox debug ESP overlay |

---

## Testing & Automated Releases

- **Tier 1 offline suite** (runs automatically in CI via `.github/workflows/ci.yml`):
  ```bash
  python -m unittest discover -s tests -t . -v
  ```
- **Tier 2 live GMod regression suite**: `tests/gmod_regression_suite.lua`.
- **Steam Workshop publishing**: Non-prerelease GitHub Releases (and manual `workflow_dispatch`) run `.github/workflows/publish-workshop.yml`, which gates publishing behind the Tier 1 test suite and pushes via `gmod-workshop/workshop-upload@v1`.

---

## License & Third-Party Notices

Original Lua code, procedural 3D models, custom textures, icons, and map geometry are licensed under the [MIT License](LICENSE).

- **Valve / Half-Life 2 / Garry's Mod**: Stock sounds, base animations, and material references are loaded directly from the user's installed game VPKs and are **not** redistributed here.
- **Film Inspiration**: Inspired by *The Thing* (1982 & 2011), trademarks and copyrights belonging to their respective owners (Universal Pictures).

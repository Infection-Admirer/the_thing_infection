# Changelog

All notable changes to **The Thing: Outpost 31 Infection** are documented here.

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

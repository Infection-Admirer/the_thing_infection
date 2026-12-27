# The Thing: Outpost 31 Infection

A **100% self-contained, zero-Workshop-dependency** Garry's Mod Sandbox addon inspired by *The Thing* (1982 & 2011). Built with custom procedural 3D models, native Half-Life 2 assets (referenced by path only), stealth infiltration AI, blood testing, playable infection mechanics, CCTV security, and the custom `gm_outpost31` map.

> **Disclaimer**: This is an **unofficial, free, non-commercial fan-made addon** for Garry's Mod. It is not affiliated with, endorsed by, or sponsored by Universal Pictures or Valve Corporation. No movie audio, video, posters, logos, or redistributed Valve VPK assets are included.

---

## Key Features

### Stealth Infiltration & Outbreak Mechanics
- **Disguised Imitations**: Infected NPCs stay disguised until caught, cornered, burned, or tested. Alone with an uninfected victim (NPC or un-hazmatted player), they perform a 5-second silent assimilation sequence — nearby NPCs can hear the struggle, open doors to investigate, and expose the Thing.
- **Delayed Infections**: Claw strikes, Infection Fluid, Blood Crawlers, Severed Thing Limbs, and unburned corpse contact can trigger undetectable **20–45s delayed infections** that read **CLEAN** on Blood Tests until incubation finishes.
- **Fire & Explosives Kill Permanently**: Active Things resist conventional bullets. Non-fire kills leave dormant corpses that stay grounded and twitch before reviving after ~14s (using either writhing tendrils or non-tentacle bone-cracking blood spasms, and occasionally detaching a Spider-Head) unless burned or blasted.
- **Selective, Wall-Safe Tentacles**: Only select Thing forms and looks sprout dark clotted-crimson tentacles (e.g. Blair-Thing, Amalgam Looks 1–2, Dog-Thing Look 2, Palmer Look 2, Assimilator Looks 1 & 3); others rely cleanly on claws, maws, and bile sacs. All tentacles slide along walls, floors, ceilings, and closed doors instead of clipping through.
- **Rare Play Dead Ambushes**: Disguised Imitations and wounded human-form Things occasionally collapse into convincing fake ragdolls to ambush inspectors.
- **Factions & Witnessed Trust**: Switch player faction (`thing_set_faction rebel | combine | neutral`). During outbreaks, Combine and Resistance hold a temporary truce against Things. NPCs remember witnessed actions such as burning dormant corpses (+Trust) or breaking doors (−Trust).
- **2011-Style Shoot-Off Limb Severing**: Non-fire gunfire focused on a Thing's arms or legs severs them (`thing_limb_severing`). Severed limbs drop onto the floor, twitch, sprout tendrils, and mutate into crawling **Severed Thing Limbs** after **3 seconds** unless burned!

### 12 Thing Variants & 2 Apex Bosses (Multiple Visual Looks Each)
Every Thing class rolls from **3–4 distinct cohesive visual looks** built on its base silhouette with bone-aligned custom horror anatomy and selective tentacles:
- **Assimilator Thing** (320 HP) — Pounce lunge & Infection Fluid spit.
- **Palmer-Thing** (360 HP) — Custom gaping Chest-Maw & tongue grapple yank.
- **Split-Face / Bennings-Thing** (410 HP) — Twin fused skulls, Bennings claw & panic shriek.
- **Norris-Thing (Stalker)** (220 HP) — Custom split ribcage maw, osseous scythe-claws & predatory pounce lunge.
- **Bile-Spitter Thing** (350 HP) — Custom bile glands & acid mandibles; triple bile volley & non-fire death rupture (boils off safely when burned).
- **Kennel / Dog-Thing** (260 HP) — Disguised Siberian Husky that erupts into twin-jet hunter or Immobile Thing.
- **Norris Spider-Head** (85 HP) — Hides from groups/flamers; 10s head-latch QTE on isolated victims.
- **Blood Crawler** (45 HP) — Bursts from positive Petri Dishes, hides under props, revives unless burned.
- **Immobile Grapple-Thing** (420 HP) — Ceiling-hanging limbless torso on 3 taut fleshy tendrils.
- **Severed Thing Limb** (65 HP) — Animated crawling forearm/leg mutated from severed limbs after 3s.
- **Blair-Thing (Apex Boss)** (1650 HP) — Seismic Ground-Slam, Tendril Grapple, multi-target Tendril Storm, door-smashing Bull-Rush Charge, Biomass Regeneration & bud-off.
- **Edvard-Adam Amalgam (Apex Boss)** (1600 HP) — Custom all-flesh HL2 animated twin-headed titan with glass-shattering Sonic Terror Roar, leaping AoE Scythe Cleave, 5-shot Bile Fan, Biomass Fission & Devour Frenzy.

### 18 Custom-Modeled SWEPs & Selectable Ammo
- **Outpost 12G Pump Shotgun & 4G Heavy Shotgun** (`-24%` move speed): Zero-centered ADS (`RMB`), Gun Bash (`V` / `MMB` / `E+LMB`), and 5 ammo modes (`B` / `E+R` timed swap): *Buckshot, Slugs, Dragon's Breath, Flechette, Frag-13/Frag-4*.
- **Outpost .357 Revolver**: 5 balanced cylinder loads (*Magnum, Hollow Point, Incendiary, Armor-Piercing, Ratshot*).
- **Flamethrowers**: M2 Napalm Flamethrower & Combine Plasma Flamer with pressurized liquid-napalm arc jets.
- **Survival & Lab Gear**: CO2 Fire Extinguisher, Molotov Cocktail, Dynamite / Remote Detonator / C4, Outpost Survival Knife, Cellular Purge Serum (Cure), Blood Test Kit, Barricade Hammer (doors/windows/vents/repairs), Flame Trap, Laser Mine, Hazmat Patch Kit, Security Camera Kit, and the **Playable Thing SWEP**.

### Specialists, CCTV & `gm_outpost31`
- **9 Specialist NPCs**: Outpost Scientist & Combine Hazmat Scientist (with armed guard escorts), Doomsday Prepper & Combine Hazmat Prepper, Outpost Trapper & Combine Trapper, Combine Flameteam, Outpost Security Officer (CCTV responder with incendiary `.357` and Molotovs), and Combine Security Officer (`AR2` pulse rifle, incendiary rounds, Molotovs, CCTV responder).
- **Custom Map (`gm_outpost31`)**: 9-room compound, boltable Dog Kennel Gate, Infirmary Blast Seal, Power Breaker & repairable Main Generators, Radio Distress Alarm, Cold Storage Frozen Thing, Snow-Cat Bay, underground tunnels, Polar Twilight/Daylight toggle, and a **29-portal crawlable vent network**.
- **Built-In Field Manual**: Automatically opens once on first use (`thing_guide` / `thing_help` or via **Utilities → The Thing**).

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
| `RMB` | Iron sights (ADS) / secondary fire |
| `+E` | Interact with Outpost buttons, cameras, Hazmat suits & Petri Dishes |
| `thing_guide` / `thing_help` | Open the Outpost 31 Field Manual |
| `thing_set_faction rebel \| combine \| neutral` | Switch player faction allegiance |
| `thing_start_outbreak [n]` | Secretly infect `n` random NPCs (Admin/SP) |
| `thing_reveal_all` / `thing_cure_all` / `thing_kill_all` | Outbreak Director controls (Admin/SP) |
| `thing_limb_severing 0 \| 1` | Toggle 2011-style shoot-off limb severing |
| `thing_outpost_daylight 0 \| 1` | Toggle Polar Twilight / Overcast Daylight on `gm_outpost31` |
| `thing_cl_blizzard 0 \| 1` | Toggle Antarctic blizzard, fog & wind |
| `thing_cl_admin_esp 0 \| 1` | Toggle Admin/Sandbox debug ESP overlay |

---

## License & Third-Party Notices

Original Lua code, procedural 3D models, custom textures, icons, and map geometry are licensed under the [MIT License](LICENSE).

- **Valve / Half-Life 2 / Garry's Mod**: Stock sounds, base animations, and material references are loaded directly from the user's installed game VPKs and are **not** redistributed here.
- **Film Inspiration**: Inspired by *The Thing* (1982 & 2011), trademarks and copyrights belonging to their respective owners (Universal Pictures).

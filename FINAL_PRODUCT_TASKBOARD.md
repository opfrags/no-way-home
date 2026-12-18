# NO WAY HOME — FINAL PRODUCT POLISH & VISUAL PARITY TASKBOARD

**Document:** `FINAL_PRODUCT_TASKBOARD.md` *(Master Upgrade & Polish Board — Companion to `MISSION_TASKBOARD.md`, `TASKS.md`, and `FIXES_TASKBOARD.md`)*
**Repository:** `opfrags/no-way-home` (Godot 4.3 Forward+ / Blender 5.0 PBR)
**Setting Lock:** **100% Harare, Zimbabwe** (Zero Gweru · Zero Gun Shops · 4-Tier Shadow Heat Only · ZESA 12s/90s Blackouts)
**Owner Directive:** Take every existing game file, district, interior, vehicle, character rig, animation, shader, and UI screen currently in `opfrags/no-way-home` and iteratively upgrade them until the live playable game matches the exact photorealistic quality of `docs/visual_targets/` and the 20-video animation reference suite (`data/animations/master_20_video_animation_queue.json`).

> **Rolling Asset & Reference Upload Notice (Owner Directive):**
> More visual benchmark photos, character turnaround sheets (`docs/visual_targets/character_sheets/`), and remaining animation reference videos (`ANIM-04`–`ANIM-20`) are actively being uploaded to this repo. **For any asset or reference not yet uploaded, we will add it shortly—do NOT wait or block; proceed immediately with modeling, rigging, and polishing using the visual benchmarks, character sheets, and references already present in the repository.**

## MANDATORY VISUAL DIRECTION BENCHMARK (LOCKED TARGET LOOK — ALL AGENTS MUST MATCH)
**Master Polish Board:** [`FINAL_PRODUCT_TASKBOARD.md`](FINAL_PRODUCT_TASKBOARD.md) · **Visual Target Plates:** [`docs/visual_targets/`](docs/visual_targets/README.md)

Every district, interior, vehicle, character rig, animation, VFX pass, and UI HUD in `opfrags/no-way-home` MUST be iteratively upgraded until it matches our locked photorealistic Godot 4.3 Forward+ PBR target look:
- **Interiors, Props & Dark-Glass HUD (`SYS-08`):** `docs/visual_targets/sys08_flat3b_workbench_hud.jpg` — Warm practical lamps, authentic Zimbabwean 3-pin plugs & backup inverter battery, worn wood/concrete PBR, physical USD bill stacks, sleek dark-translucent minimal HUD.
- **Night Markets & Social Stealth (`NITE-01`):** `docs/visual_targets/nite01_queen_of_hearts_highlands.jpg` — Mature Jacaranda trees, warm amber festoon string-light bokeh, weathered timber stalls & footbridge, grounded Harare patrons & ZimTok creators.
- **Vehicles, Motorsport & Volumetrics (`NITE-02`):** `docs/visual_targets/nite02_donnybrook_burnouts.jpg` — True artist-modeled car silhouettes (BMW E30 325is Gusheshe, Mark X, Altezza), rubber-scuffed PBR asphalt, harsh floodlight shafts cutting through dense volumetric tyre smoke.
- **High-Density Streets & ZESA Blackouts (`NITE-03`):** `docs/visual_targets/nite03_kugusha_christmas_lights.jpg` — High-contrast December LED arches & precast durawalls vs. sudden pitch-dark ZESA blackout pockets, authentic Harare traffic (Honda Fit, HiAce kombis), corrugated-iron roofs.
- **Festivals, Crowds & Nightlife (`NITE-04`):** `docs/visual_targets/nite04_ama2k_fest_old_hararians.jpg` — Concert LED mainstage & volumetric beams, elevated timber/truss VIP decks, fenced backstage diesel generators, lively Zimbabwean crowds & street skits.

> **Hard Gate:** Zero low-poly blockouts, zero plastic/cartoon shading, zero floating feet. Every PR must upgrade existing game files toward `docs/visual_targets/` parity and `FINAL_PRODUCT_TASKBOARD.md` acceptance gates before merging to `main`.


## 1. FINAL PRODUCT UPGRADE STREAMS (`FP-01` to `FP-10` — 10-Agent Swarm Ready)
| Task ID | Status | Owner | Branch Rule | Target Game Files to Upgrade | Benchmark Target & Acceptance Criteria |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FP-01** | OPEN | UNCLAIMED | `agent/<name>/FP-01` | `scenes/world/`, `assets/environments/`, `scripts/v5/v5_day_night_cycle.gd` | **Forward+ Lighting, Tonemapping, Fog & ZESA Blackout Parity:** Upgrade all 14 Harare districts to ACES Filmic tonemapping, warm amber festoon bokeh, volumetric floodlight shafts, and true pitch-dark 12s/90s ZESA blackout contrast matching `nite01`–`nite04`. |
| **FP-02** | CLAIMED | `gemini-v20-char-anim-swarm` | `agent/gemini/FP-02` | `assets/characters/`, `scripts/v5/v5_player_controller.gd`, `data/characters/master_storyline_cast.json` | **Core Storyline Character Visual Overhaul (10 Cast):** Upgrade Tendai, Aria, Viper, Papa Gold, The Architect, Mai Moyo, Bheki, Mdhara Chibwe, Rumbi, and Inspector Chikwanda to photorealistic Blender PBR rigs (layered cloth, grounded soles `Y=0.000`, facial blendshapes) matching `nite01`/`nite04`. |
| **FP-03** | CLAIMED | `gemini-v20-char-anim-swarm` | `agent/gemini/FP-03` | `assets/characters/npcs/`, `data/characters/side_quest_unique_cast.json`, `data/characters/harare_14_districts_rotating_140_characters.json`, `scripts/systems/harare_location_character_rotator.gd` | **160-Character Unique Harare Cast & District Rotation:** Wire all 10 unique rotating characters per district (140 total across `LOC-01`–`LOC-14`) + 10 unique side-quest leads into `HarareLocationCharacterRotator` so every district feels alive with zero clones. |
| **FP-04** | CLAIMED | `gemini-v20-char-anim-swarm` | `agent/gemini/FP-04` | `assets/animations/`, `scripts/v5/v5_animation_driver.gd`, `data/animations/master_20_video_animation_queue.json` | **Locomotion, Fatigue & Stealth Mocap Parity (`ANIM-01`, `ANIM-02`, `ANIM-09`, `ANIM-10`):** Retarget & bake natural walk, jog, sprint, exhausted panting/catch-breath, crouch-walk, corner cover peek, durawall vault, relay hack, and unarmed CQC with 1:1 stride-to-velocity lock (zero foot sliding). |
| **FP-05** | OPEN | UNCLAIMED | `agent/<name>/FP-05` | `scripts/vehicles/`, `scripts/v4/v4_driveable_vehicle.gd`, `assets/models/vehicles/` | **Vehicle Photorealism, 3D Interiors & Smooth RHD Entry/Exit (`ANIM-03`, `ANIM-20`, `FIX-04`, `FIX-05`):** Upgrade all Harare vehicles (Honda Fit, HiAce Kombi, Hilux GD-6, E30 Gusheshe, Mark X, Altezza, Diesel Bowser, VIP Motorcade) with hinged doors, visible RHD interiors, seated AI drivers, volumetric tyre smoke (`nite02`), and smooth handle-grab/duck-in/steering animations. |
| **FP-06** | CLAIMED | `gemini-v20-char-anim-swarm` | `agent/gemini/FP-06` | `scripts/v5/v5_npc_crowd_manager.gd`, `assets/animations/` | **Living Harare Street-Life, ZimTok Skits & Crowd Animations (`ANIM-04`–`ANIM-08`, `ANIM-15`–`ANIM-19`):** Implement Aria fast-talk/badge-clone, ZimTok gimbal/ring-light skits, Copacabana kombi hwindis, Mbare/KwaMereki vendors & braai masters, Ama2K festival dancing, school kids in blazers, and ZESA blackout phone-torch reactions. |
| **FP-07** | CLAIMED | `sprite-antigravity` | `agent/sprite-antigravity/FP-07` | `scenes/world/zones/`, `assets/models/`, `assets/textures/` | **District PBR Material & Prop Dressing Overhaul (`LOC-01`–`LOC-14`):** Replace any remaining flat/blocky surfaces with weathered PBR concrete, precast durawalls, corrugated iron, scuffed wet asphalt, Jacaranda foliage, warm festoon strings, and authentic Harare signage matching `docs/visual_targets/`. |
| **FP-08** | OPEN | UNCLAIMED | `agent/<name>/FP-08` | `scenes/ui/`, `scripts/ui/`, `scripts/systems/sys08_usd_economy_and_endings.gd` | **Dark-Glass Minimal HUD & Diegetic Workbench UI (`sys08_flat3b_workbench_hud.jpg`, `ANIM-12`–`ANIM-14`):** Match the sleek translucent dark-glass HUD (Physical USD Wallet/Stash, 7-Pillar Harare Faction Trust bars, E01–E05 branching nodes, clean minimap, subtle `[E]` prompts) and Flat 3B micro-soldering / USD counting animations. |
| **FP-09** | OPEN | UNCLAIMED | `agent/<name>/FP-09` | `scripts/missions/nightlife/`, `scenes/missions/nightlife/` | **Nightlife & Cultural Event Missions Visual Polish (`NITE-01`–`NITE-04`):** Mount and light Queen of Hearts (`1 Hurworth Rd`), Donnybrook Burnouts, KuGusha Christmas Lights, and Ama2K Fest (`Old Hararians`) to 1:1 visual parity with `nite01`–`nite04` benchmark plates. |
| **FP-10** | OPEN | UNCLAIMED | `agent/<name>/FP-10` | `tests/`, `assets/renders/` | **Final Product Zero-Slop QA & Side-by-Side Parity Gate:** Automated headless Godot 4.3 regression suite + side-by-side in-engine screenshot comparison against every `docs/visual_targets/*.jpg` benchmark plate before any final merge to `main`. |

## 2. 20-VIDEO MASTER ANIMATION REFERENCE LIBRARY (`data/animations/master_20_video_animation_queue.json`)
- **Completed Reference Videos (3/20):** `ANIM-01` (Tendai Walk/Jog/Panting), `ANIM-02` (Stealth/Durawall Vault/Relay Hack), `ANIM-03` (Smooth RHD Vehicle Entry, Steering & Exit).
- **Queued Reference Videos (17/20):** `ANIM-04` Aria Fast-Talk & Badge Clone · `ANIM-05` ZimTok Creators & Skit Duo · `ANIM-06` Kombi Hwindi & Mbare/KwaMereki Vendors · `ANIM-07` Syndicate Enforcers, Viper RF Sweep & ZRP · `ANIM-08` Pedestrians & School Kids · `ANIM-09` Full Sprint & Heavy Breathing · `ANIM-10` Unarmed CQC & Sync Takedown · `ANIM-11` Scarce Gun Handling (CZ-75/TT-33) · `ANIM-12` Flat 3B Micro-Soldering & USD Counting · `ANIM-13` Harare Smartphone (Air-Gap/Radar/SIM Swap) · `ANIM-14` Register/Body/Safe Looting · `ANIM-15` VIP Boardroom & Megachurch Gestures · `ANIM-16` Harare Elders & Family Walk · `ANIM-17` Artisans (Welding/Barber/ZESA/Pit Crew) · `ANIM-18` Ama2K Fest Dancing & DJ/Busking · `ANIM-19` ZESA Blackout Crowd Reactions · `ANIM-20` Diesel Bowser Ladder Climb & Hatch Sabotage.

## 3. 160-CHARACTER UNIQUE HARARE CAST & ROTATION ARCHITECTURE
- **10 Core Storyline Characters:** `data/characters/master_storyline_cast.json`
- **10 Unique Side-Quest Leads (`S01`–`S06`, `NITE-01`–`NITE-04`):** `data/characters/side_quest_unique_cast.json`
- **140 Rotating District Characters (10 Unique Named NPCs per Location × 14 Districts `LOC-01`–`LOC-14`):** `data/characters/harare_14_districts_rotating_140_characters.json`
- **Dynamic Rotation Controller:** `scripts/systems/harare_location_character_rotator.gd`

## 4. 3D MODELER CHARACTER TURNAROUND SHEETS (`docs/visual_targets/character_sheets/`)
**Mandatory Modeling Rules for All Character Artists & Agents:**
- Model strictly in **Blender 5.0 PBR** for **Godot 4.3 Forward+** matching the exact photorealistic facial structure, height scale, layered cloth folds, skin roughness/SSS, and Harare streetwear/wardrobe shown in each turnaround sheet below.
- Use a unified **Godot 4 Humanoid skeleton** in clean **neutral A-pose** with shoe soles measured flush at local `Y = 0.000` (zero floating feet; `FIX-01` compliant).
- Separate layered accessories (Tendai's crossbody sling, Aria's leather tote, Viper's belt RF scanner & shades, Papa Gold's watch/signet/lapel pin, Mai Moyo's reed basket) as clean rigged/socketed sub-meshes.
- **Rolling Uploads:** Sheets `01`–`05` below are ready for modeling now; remaining core cast (`06`–`10`) and side-quest turnaround sheets are being uploaded next—**do not wait; begin modeling immediately using the sheets and references already in the repo.**

| Sheet | Character | Role | Target Height | Target Sheet File | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **01** | **Tendai Moyo** | Main Protagonist (locked to Ama2K video lead) | `1.78m` | `docs/visual_targets/character_sheets/01_tendai_moyo_turnaround.jpg` | **READY FOR MODELING** |
| **02** | **Aria Ndlovu** | Co-Protagonist (Harare Social Engineer) | `1.72m` | `docs/visual_targets/character_sheets/02_aria_ndlovu_turnaround.jpg` | **READY FOR MODELING** |
| **03** | **Viper (Kudzai Chikomo)** | Primary Antagonist (Syndicate Sweep Commander) | `1.90m` | `docs/visual_targets/character_sheets/03_viper_kudzai_turnaround.jpg` | **READY FOR MODELING** |
| **04** | **Papa Gold (Prophet Garikai)** | Antagonist (Megachurch & Gold Financier) | `1.85m` | `docs/visual_targets/character_sheets/04_papa_gold_turnaround.jpg` | **READY FOR MODELING** |
| **05** | **Mai Moyo** | Tendai's Mother (Emotional Anchor) | `1.66m` | `docs/visual_targets/character_sheets/05_mai_moyo_turnaround.jpg` | **READY FOR MODELING** |
| **06–10** | **The Architect, Bheki, Mdhara Chibwe, Rumbi, Insp. Chikwanda** | Core Storyline Cast (Batch 2) | Per spec | `docs/visual_targets/character_sheets/06..10_*.jpg` | Uploading next (use `master_storyline_cast.json` meanwhile) |

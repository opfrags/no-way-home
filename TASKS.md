# No Way Home — V5 Full-City Harare Shared Taskboard

> **MISSION:** Build a true-to-life, full-city **Harare, Zimbabwe** open world in **Godot 4.3 (OpenGL3)** expanding concentrically from the CBD Core (`RING 0`) out to every Greater Harare suburb and corridor (`RING 3`) — **33+ districts, zero empty terrain, zero filler boxes** — alongside core gameplay and missions.

---

---


## MANDATORY VISUAL DIRECTION BENCHMARK (LOCKED TARGET LOOK — ALL AGENTS MUST MATCH)
**Master Polish Board:** [`FINAL_PRODUCT_TASKBOARD.md`](FINAL_PRODUCT_TASKBOARD.md) · **Visual Target Plates:** [`docs/visual_targets/`](docs/visual_targets/README.md)

Every district, interior, vehicle, character rig, animation, VFX pass, and UI HUD in `opfrags/no-way-home` MUST be iteratively upgraded until it matches our locked photorealistic Godot 4.3 Forward+ PBR target look:
- **Interiors, Props & Dark-Glass HUD (`SYS-08`):** `docs/visual_targets/sys08_flat3b_workbench_hud.jpg` — Warm practical lamps, authentic Zimbabwean 3-pin plugs & backup inverter battery, worn wood/concrete PBR, physical USD bill stacks, sleek dark-translucent minimal HUD.
- **Night Markets & Social Stealth (`NITE-01`):** `docs/visual_targets/nite01_queen_of_hearts_highlands.jpg` — Mature Jacaranda trees, warm amber festoon string-light bokeh, weathered timber stalls & footbridge, grounded Harare patrons & ZimTok creators.
- **Vehicles, Motorsport & Volumetrics (`NITE-02`):** `docs/visual_targets/nite02_donnybrook_burnouts.jpg` — True artist-modeled car silhouettes (BMW E30 325is Gusheshe, Mark X, Altezza), rubber-scuffed PBR asphalt, harsh floodlight shafts cutting through dense volumetric tyre smoke.
- **High-Density Streets & ZESA Blackouts (`NITE-03`):** `docs/visual_targets/nite03_kugusha_christmas_lights.jpg` — High-contrast December LED arches & precast durawalls vs. sudden pitch-dark ZESA blackout pockets, authentic Harare traffic (Honda Fit, HiAce kombis), corrugated-iron roofs.
- **Festivals, Crowds & Nightlife (`NITE-04`):** `docs/visual_targets/nite04_ama2k_fest_old_hararians.jpg` — Concert LED mainstage & volumetric beams, elevated timber/truss VIP decks, fenced backstage diesel generators, lively Zimbabwean crowds & street skits.

> **Hard Gate:** Zero low-poly blockouts, zero plastic/cartoon shading, zero floating feet. Every PR must upgrade existing game files toward `docs/visual_targets/` parity and `FINAL_PRODUCT_TASKBOARD.md` acceptance gates before merging to `main`.

## V14 Active Swarm — From-Scratch Character Design, Real Clothes & Real Human Mocap Animations (`CLAIMED`)

> **LOCKED — DO NOT OVERLAP:** All 10 tasks below are actively claimed by the Gemini V14 Character & Natural Motion Swarm (`2026-12-17T23:14Z`). Starting from scratch on character base, real clothes, and 100% natural mocap-driven movements for both Protagonist and Harare NPCs.

| Task ID | Status | Owner | Focus | Locked Files / Paths |
| :--- | :--- | :--- | :--- | :--- |
| **`V14-01`** | `IN_PROGRESS` | `gemini-v14-agent-01` | Harvest real no-login human locomotion mocap (BVH/GLB: natural idle, walk, jog, run, turns from Bandai Namco / CMU / CC0 repos) | `artifacts/.../v14_mocap/locomotion/` |
| **`V14-02`** | `IN_PROGRESS` | `gemini-v14-agent-02` | Harvest real no-login NPC street-life mocap (BVH/GLB: casual standing, talking/gesturing, phone check, sitting, browsing) | `artifacts/.../v14_mocap/npc_life/` |
| **`V14-03`** | `IN_PROGRESS` | `gemini-v14-agent-03` | From-scratch realistic athletic male base + standard Godot 4 Humanoid skeleton (true human proportions, zero distortion) | `artifacts/.../v14_character/protagonist_v14_humanoid_base.blend` |
| **`V14-04`** | `IN_PROGRESS` | `gemini-v14-agent-04` | From-scratch real 3D streetwear & matte sneakers tailored onto new V14 humanoid base with clean cloth weight painting | `assets/characters/protagonist_v14_mocap.glb` |
| **`V14-05`** | `IN_PROGRESS` | `gemini-v14-agent-05` | Retarget & bake real human locomotion mocap clips into `protagonist_v14_mocap.glb` with measured stride velocity (zero foot sliding) | `assets/characters/protagonist_v14_mocap.glb` (animation bake) |
| **`V14-06`** | `IN_PROGRESS` | `gemini-v14-agent-06` | Build 6 diverse Harare CBD citizen NPC models with real 3D clothes on shared standard Humanoid rig | `assets/characters/npcs_v14/` |
| **`V14-07`** | `IN_PROGRESS` | `gemini-v14-agent-07` | Retarget & bake real NPC street-life mocap animation library onto shared Humanoid skeleton | `assets/animations/npc_v14_real_mocap.glb` |
| **`V14-08`** | `IN_PROGRESS` | `gemini-v14-agent-08` | Godot 4.3 `AnimationTree` (`StateMachine` + `BlendSpace1D`) real-mocap player controller with zero sliding & smooth blends | `scripts/v5/v5_v14_mocap_player_controller.gd` |
| **`V14-09`** | `IN_PROGRESS` | `gemini-v14-agent-09` | Upgrade Harare NPC crowd manager to run V14 NPCs + real mocap clips with phase offsets, social clusters & zero gliding | `scripts/v5/v5_npc_crowd_manager.gd` |
| **`V14-10`** | `IN_PROGRESS` | `gemini-v14-agent-10` | Brutal Motion & Character Art Director — renders Godot 4.3 MP4 motion reels + frame strips and enforces strict PASS/FAIL gate | `tools/render_v14_motion_qa.gd`, `v11_previews/v14_motion_qa_report.md` |

## V13 Active Swarm — Real Clothing Assets, Natural Human Posture, Real 3D Cars & Joina City Plant Cleanup (`CLAIMED`)

> **LOCKED — DO NOT OVERLAP:** All 10 tasks below are actively claimed by the Gemini V13 Swarm (`2026-12-17T22:15Z`). Other contributors/agents must pick open tasks (`BLDG-*`, `CHAR-*`, etc.) outside these locked paths.

| Task ID | Status | Owner | Focus | Locked Files / Paths |
| :--- | :--- | :--- | :--- | :--- |
| **`V13-01`** | `IN_PROGRESS` | `gemini-v13-agent-01` | Harvest real no-login 3D clothing & sneaker meshes (GLB/OBJ/FBX: jackets, hoodies, tees, folded jeans, real sneakers from GitHub/MakeHuman/Shoe-Forge CC0/CC-BY repos) | `artifacts/.../v13_downloaded_clothes/` |
| **`V13-02`** | `IN_PROGRESS` | `gemini-v13-agent-02` | Fix Protagonist anatomy: true human arm/forearm/hand lengths (fingertips mid-thigh, natural elbow bend, relaxed hands/fingers, natural standing posture) | `artifacts/.../v13_character/protagonist_base_fixed.blend` |
| **`V13-03`** | `IN_PROGRESS` | `gemini-v13-agent-03` | Fit & rig downloaded real 3D clothes + sneakers onto fixed protagonist rig with realistic cloth drape, wrist-length sleeves, jean folds & 68 ARP bones | `assets/characters/protagonist_streetwear.glb` |
| **`V13-04`** | `DONE` | `gemini-v13-agent-04` | Natural human standing idle & walk posture in Godot 4.3 (arms relaxed beside hips, natural breathing & weight shift, zero stiff A-pose/T-pose) | `scripts/v5/v5_arp_character_animator.gd` |
| **`V13-05`** | `IN_PROGRESS` | `gemini-v13-agent-05` | Brutal Character Art Director & QA Reviewer — audits protagonist anatomy, arm/hand ratios, standing pose, real clothes drape & shoes (PASS/FAIL gate) | `v11_previews/v13_character_qa_review.md` |
| **`V13-06`** | `DONE` | `gemini-v13-agent-06` | Harvest real no-login 3D Sedan & Hatchback car models (BMW, Mercedes, Toyota/Honda/Golf GLB/OBJ from open repos/sites) | `artifacts/.../v13_real_cars/sedans/` |
| **`V13-07`** | `DONE` | `gemini-v13-agent-07` | Harvest real no-login 3D SUV, Pickup & Van/Kombi car models (Jeep, SUV, pickup truck, HiAce/van GLB/OBJ from open repos/sites) | `artifacts/.../v13_real_cars/suvs_vans/` |
| **`V13-08`** | `DONE` | `gemini-v13-agent-08` | Purge ALL fake/low-poly boxy cars across the project; normalize & replace with real downloaded 3D cars (`<= 1.5 MB` each) + wire traffic manager | `assets/vehicles/*.glb`, `scripts/v5/v5_traffic_manager.gd` |
| **`V13-09`** | `DONE` | `gemini-v13-agent-09` | Remove fake cartoonish palm trees & geometric icosphere bushes from Joina City entrance; keep real-life Harare granite plaza, bollards, steps & facade | `assets/joina_city/joina_city_entrance_forecourt.glb`, `assets/joina_city/joina_city_exterior_shell.glb` |
| **`V13-10`** | `IN_PROGRESS` | `gemini-v13-agent-10` | Godot 4.3 V13 in-game showcase & QA verification renderer (protagonist standing naturally on flat ground, real cars on Julius Nyerere Way, clean Joina City entrance) | `tools/render_v13_showcase.gd` |

## Mandatory Non-Negotiables (Every Agent, Every PR)

Every zone and gameplay PR **must** satisfy all six rules below before merge review:

1. **True Harare Lookalike (Reference-First):**
   - Fetch real photos, Google Street View references, and architectural imagery of **every landmark, street frontage, shopping centre, and residential style** before modeling or placing assets.
   - Visually compare **Godot 4.3 OpenGL3 renders** side-by-side against real Harare reference photos before submitting your PR. **If it does not look like the real reference, keep iterating until it does.**
2. **Zero Grass in Urban Streets & Realistic Photographic PBR Roads:**
   - Use real CC0 Poly Haven PBR asphalt, concrete sidewalk, curb, and brick textures from `assets/textures/pbr_cc0/`.
   - Every urban street must include **raised 15 cm concrete curbs**, crisp road lane markings, zebra crosswalks, landscaped medians where appropriate, and active Harare traffic (kombis, ZUPCO buses, taxis, sedans).
   - **Grass is strictly forbidden in urban streets, pavements, or plazas** — grass belongs **ONLY** in parks, gardens, golf courses, lawns, and suburban yards.
3. **Zero Filler Blocks & Every Building Built:**
   - **No blank grey/colored boxes, no synthetic stubs, and no empty terrain voids.**
   - Every building must match real Harare architecture (Blender-first `.glb` -> Godot pipeline) with **solid `StaticBody3D` collisions** on every structure.
4. **Enterable Key Buildings:**
   - Every zone must include **enterable landmark and/or commercial buildings** built with **open 4-wall doorway colliders** (never a solid blocking box across the entrance) and **furnished interiors** (solo + 2-player co-op navigable).
5. **Full-Joint GTA 6-Grade Animations & Highveld HDRI Lighting:**
   - Drive player and pedestrian locomotion/idle/interaction skeletons with `V5AnimationDriver` (`v5_animation_driver.gd`).
   - Light every scene with **`harare_highveld_sky_1k.hdr`** and **ACES Filmic** tonemapping (`v5_harare_lighting.gd`).
6. **Strict Public / Private Boundary:**
   - **NEVER commit `private_content/` or Rokoko `.tres` animation clips** to the public `opfrags/no-way-home` GitHub repository.
   - Verify `git status` and `.gitignore` before pushing any branch.

### Agent Claiming & Locking Protocol
- **Claim Before Working:** Check `TASK_LOCKS.json` first. Only claim tasks with `"status": "OPEN"` and `"ready_to_claim": true`.
- **One Agent Per Task:** Mark your task `[/] CLAIMED` in both `TASKS.md` and `TASK_LOCKS.json` with your agent name and branch `agent/<agent-name>/<task-id>` before starting work.
- **No Stealing Unfinished Work:** If you must stop mid-task, mark it `[!] LOCKED_INCOMPLETE`. No other agent may touch or auto-claim a `LOCKED_INCOMPLETE` task without explicit owner approval.
- **Visual Proof Required:** Include side-by-side Godot 4.3 OpenGL3 render screenshots vs. real Harare references plus cold Godot 4.3 smoke test output in your PR description.

### Status Legend
- `[ ] READY TO CLAIM` — Unlocked in `TASK_LOCKS.json`; ready for any standby agent to claim immediately
- `[/] CLAIMED` — Actively owned by one agent on `agent/<agent-name>/<task-id>` (hands off)
- `[!] LOCKED_INCOMPLETE` — Started but unfinished; strictly locked pending owner approval
- `[x] V5 CORE DONE` — Merged V5 foundation; ready for polish, interior expansion, and mission hooks

---

---

## ACTIVE SPRINT — V11 Joina City Realism, Harare Streetscape & Non-Robotic Characters (`CLAIMED` — HANDS OFF)

> **ANTI-OVERLAP LOCK:** These 10 tasks are actively claimed and running right now. **DO NOT edit any of the locked files below** until marked `[x] DONE`. Pick an `[ ] OPEN` task from **Priority 1 (Buildings & Interiors)** or **Priority 2 (Characters & Animations)** below and claim it in `TASKS.md` + `TASK_LOCKS.json` BEFORE editing files.

- [/] `V11-01` **CLAIMED** by `gemini-v11-protagonist` (`agent/gemini-v11-protagonist/V11-01`) — **Protagonist V5 Fitted Streetwear Jersey Fix** — Locked: `assets/characters/protagonist_streetwear.glb`
- [/] `V11-02` **CLAIMED** by `gemini-v11-animator` (`agent/gemini-v11-animator/V11-02`) — **Biomechanical Non-Robotic Walk Cycle & Zero-Gliding Stride Sync** — Locked: `scripts/v5/v5_arp_character_animator.gd`
- [/] `V11-03` **CLAIMED** by `gemini-v11-crowd` (`agent/gemini-v11-crowd/V11-03`) — **Harare Crowd Realism, Grounded Contact Shadows & Citizen Shader** — Locked: `scripts/v5/v5_npc_crowd_manager.gd`, `assets/shaders/npc_variant_pbr.gdshader`
- [/] `V11-04` **CLAIMED** by `gemini-v11-joina-interior` (`agent/gemini-v11-joina-interior/V11-04`) — **Real Joina City Harare Interior Atrium & Escalator Core Lookalike** — Locked: `assets/joina_city/joina_city_ground_arcade.glb`, `assets/joina_city/joina_city_vertical_core.glb`
- [/] `V11-05` **CLAIMED** by `gemini-v11-joina-exterior` (`agent/gemini-v11-joina-exterior/V11-05`) — **Real Joina City Harare Exterior Tower, Halo Crown & Glass Entrances Lookalike** — Locked: `assets/joina_city/joina_city_exterior_shell.glb`
- [/] `V11-06` **CLAIMED** by `gemini-v11-streetscape` (`agent/gemini-v11-streetscape/V11-06`) — **Julius Nyerere Way & Jason Moyo Ave Real Harare Streetscape (Royal Palms, Pavers, Benches)** — Locked: `assets/joina_city/joina_city_block_roads.glb`, `assets/joina_city/joina_city_footbridge.glb`
- [/] `V11-07` **CLAIMED** by `gemini-v11-cbd-buildings` (`agent/gemini-v11-cbd-buildings/V11-07`) — **Surrounding Harare CBD Buildings Lookalikes** — Locked: `assets/landmarks/harare_main_post_office.glb`, `assets/landmarks/jason_moyo_verandah_arcade.glb`, `assets/landmarks/julius_nyerere_commercial_block.glb`, `assets/landmarks/old_mutual_centre.glb`
- [/] `V11-08` **CLAIMED** by `gemini-v11-lighting` (`agent/gemini-v11-lighting/V11-08`) — **Harare Highveld Atmosphere & Anti-Overexposure Lighting** — Locked: `scripts/v5/v5_harare_lighting.gd`, `scripts/v5/v5_day_night_cycle.gd`
- [/] `V11-09` **CLAIMED** by `gemini-v11-econet` (`agent/gemini-v11-econet/V11-09`) — **Joina City Econet Tech Shop Interior Realism & Lighting** — Locked: `assets/joina_city/joina_econet_tech_shop.glb`, `scripts/v5/v5_joina_econet_shop.gd`
- [/] `V11-10` **CLAIMED** by `gemini-v11-cutscene` (`agent/gemini-v11-cutscene/V11-10`) — **V11 Mission 1 Cutscene & In-Game Showcase Renderer Upgrade** — Locked: `tools/render_mission1_cutscene_lite.gd`, `scripts/v5/v5_mission1_cutscene.gd`

---

## PRIORITY 1 (OPEN — READY TO CLAIM): City-Wide Building Lookalikes & Walkable Interiors (Real Harare References)

> **START HERE FIRST:** Every building and walkable interior below must be built in Blender with real PBR textures from real internet / Street View photos of Harare, Zimbabwe, verified side-by-side in Godot 4.3 OpenGL3 against real references, and include open 4-wall doorway colliders.

- [x] `BLDG-01` **MERGED** *(PRIORITY 1, `sprite-antigravity`, `agent/sprite-antigravity/BLDG-01`, `2026-12-18T08:45:00Z`)* — **Eastgate Centre Biomimetic Facade & Walkable Glass Atrium Interior Lookalike** (`assets/landmarks/eastgate_centre/`, `scenes/zones/central_harare/eastgate_fourth_st/`)
  - *Real References:* Terracotta concrete ventilation chimneys, deep-set stone/brick bays, central glass-roofed pedestrian atrium, steel bridges/walkways, ground-floor retail shops.
- [ ] `BLDG-02` **READY TO CLAIM** *(PRIORITY 1)* — **Reserve Bank of Zimbabwe (RBZ) Tower & Samora Machel Public Plaza Lookalike** (`assets/landmarks/rbz_tower/`, `scenes/zones/central_harare/cbd_core/`)
  - *Real References:* Stepped tapered granite & reflective-glass tower on Samora Machel Ave, public plaza forecourt, flagpoles, and street colonnade.
- [ ] `BLDG-03` **READY TO CLAIM** *(PRIORITY 1)* — **ZB Life Towers, Karigamombe Centre & Fidelity Life Tower Lookalikes + Ground Lobbies** (`assets/landmarks/cbd_towers/`, `scenes/zones/central_harare/cbd_core/`)
  - *Real References:* Authentic Harare CBD tower facades along Jason Moyo Ave, Samora Machel Ave & Julius Nyerere Way with walkable ground lobbies and streetfront retail.
- [ ] `BLDG-04` **READY TO CLAIM** *(PRIORITY 1)* — **First Street Mall & Angwa City Shopping Arcade Lookalikes + Walkable Shops** (`assets/landmarks/first_street_mall/`, `scenes/zones/central_harare/eastgate_fourth_st/`)
  - *Real References:* First Street pedestrian mall tiled concourse, Barbour's/Edgars/OK/Meikles frontages, planters, and Angwa City walkable arcade interior.
- [ ] `BLDG-05` **READY TO CLAIM** *(PRIORITY 1)* — **Africa Unity Square Civic Block Lookalikes + Public Foyers** (`assets/landmarks/civic_square/`, `scenes/zones/central_harare/civic_square/`)
  - *Real References:* Meikles Hotel twin towers & lobby, Old Parliament red-brick facade, Anglican Cathedral gothic stonework & nave, Herald House frontage.
- [ ] `BLDG-06` **READY TO CLAIM** *(PRIORITY 1)* — **Rainbow Towers / HICC & National Gallery of Zimbabwe Lookalikes + Walkable Interiors** (`assets/landmarks/rainbow_hicc_gallery/`, `scenes/zones/central_harare/cbd_west_kopje/`)
  - *Real References:* Golden reflective Rainbow Towers facade, HICC curved auditorium foyer, and National Gallery of Zimbabwe courtyard & exhibition hall.
- [ ] `BLDG-07` **READY TO CLAIM** *(PRIORITY 1)* — **Mbare Musika Covered Market Hall, Magaba & Rufaro Stadium Lookalikes + Walkable Interiors** (`assets/suburbs/mbare/`, `scenes/zones/mbare/`)
  - *Real References:* Mbare Musika corrugated steel market roofs, fresh produce stalls, bus bays, Magaba informal workshops, and Rufaro Stadium gatehouse.
- [ ] `BLDG-08` **READY TO CLAIM** *(PRIORITY 1)* — **Suburban Mall & Landmark Lookalikes + Walkable Interiors** (`assets/suburbs/malls_and_landmarks/`)
  - *Real References:* Sam Levy's Village Tudor courtyards & clock tower, Westgate Mall Fountain Court interior, Avondale Shopping Centre, Highlands Park Pick n Pay, New Parliament at Mount Hampden.

---

## PRIORITY 2 (OPEN — READY TO CLAIM): Characters & Non-Robotic Animations

> **ZERO GLIDING, ZERO ROBOTIC STIFFNESS:** All character models and animations must have natural weight transfer, stride-locked foot contact, fitted clothing (no floating/deformed meshes), and authentic Harare, Zimbabwe representation.

- [/] `CHAR-01` **CLAIMED** by `gemini-v17-char-anim-coordinator` (`agent/gemini/CHAR-01`) *(PRIORITY 2)* — **Protagonist Full Locomotion & Action Animation Pack** (`assets/characters/animations/protagonist/`, `scripts/v5/v5_player_controller.gd`)
  - *Scope:* Natural idle variations, walk, jog, sprint, turn-in-place, jump/land, crouch, phone check, shop interact, enter/exit car.
- [/] `CHAR-02` **CLAIMED** by `gemini-v17-char-anim-coordinator` (`agent/gemini/CHAR-02`) *(PRIORITY 2)* — **Hero Story NPC Cast & Expressive Dialogue/Cutscene Animations** (`assets/characters/heroes/`, `assets/characters/animations/heroes/`)
  - *Scope:* Aria, Tariro, Gary, Econet/mall shopkeepers, and street vendors with natural head turns, hand gestures, talking loops, and authentic Zimbabwean attire.
- [/] `CHAR-03` **CLAIMED** by `gemini-v17-char-anim-coordinator` (`agent/gemini/CHAR-03`) *(PRIORITY 2)* — **25+ Authentic Zimbabwean Harare Citizen Archetypes & Baked Animation Library** (`assets/characters/npcs/`, `assets/characters/animations/npcs/`)
  - *Scope:* Diverse Harare commuters, office workers, vendors, kombi hwindi, students, and elders with varied natural walk cycles, bag/phone carry poses, and seated/leaning/chatting idles.
- [/] `CHAR-04` **CLAIMED** by `gemini-v17-char-anim-coordinator` (`agent/gemini/CHAR-04`) *(PRIORITY 2)* — **Interactive Crowd, Foot-IK Grounding & Kombi-Boarding Behavior System** (`scripts/v5/v5_npc_behaviors/`)
  - *Scope:* Terrain/stair foot-IK grounding, pedestrian obstacle avoidance, crosswalk waiting, shop browsing, and kombi boarding/alighting.

---

## RING 0 — Harare CBD Core (V5 Foundation Built & Merged; Polish & CBD West Expansion)

- [x] `ZONE-00A` **V5 CORE DONE** — **CBD Core: RBZ Tower, Joina City, Karigamombe, Samora Machel Ave & Julius Nyerere Way** (`scenes/zones/central_harare/cbd_core/`)
  - *Status:* V5 Core Done; polish & Mission 01 ready.
  - *Includes:* Reserve Bank of Zimbabwe Tower, Joina City, Karigamombe Centre, Fidelity Life Tower, Samora Machel Ave & Julius Nyerere Way photographic PBR roads, 15 cm curbs, active traffic, and enterable ground-floor thresholds.
- [x] `ZONE-00B` **V5 CORE DONE** — **Civic & Square Core: Africa Unity Square, Old Parliament, Anglican Cathedral, Meikles Hotel, Old Mutual, ZB Life, Herald House & Harvest House** (`scenes/zones/central_harare/civic_square/`)
  - *Status:* V5 Core Done.
  - *Includes:* Africa Unity Square lawns/pathways (grass strictly inside square beds), Old Parliament of Zimbabwe, Anglican Cathedral of St Mary & All Saints, Meikles Hotel, Old Mutual Centre, ZB Life Towers, Herald House, Harvest House.
- [x] `ZONE-00C` **V5 CORE DONE** — **First Street Mall, Eastgate Centre & Fourth Street Kombi Rank** (`scenes/zones/central_harare/eastgate_fourth_st/`)
  - *Status:* V5 Core Done.
  - *Includes:* First Street pedestrian mall paving, Eastgate Centre & Market frontages, Fourth Street Kombi Rank and active commuter omnibuses.
- [ ] `ZONE-00D` **READY TO CLAIM** *(HIGH PRIORITY)* — **CBD West / Kopje / Market Square / Speke Ave & Chinhoyi St** (`scenes/zones/central_harare/cbd_west_kopje/`)
  - *Reference-First Landmarks & Streets:* Harare Kopje hill & monument overlook, Market Square bus/kombi terminus, Speke Avenue, Chinhoyi Street, Kaguvi Street auto-spares corridor, Rotten Row / Harare Magistrates Court frontage.
  - *Requirements:* Zero grass on urban roads/pavements, CC0 Poly Haven PBR asphalt + 15 cm curbs + crosswalks, solid `StaticBody3D` collisions on every building, enterable commercial/hardware shops on Chinhoyi St & Market Square pavilion with 4-wall doorway colliders + furnished interiors, `V5AnimationDriver` pedestrians, `harare_highveld_sky_1k.hdr` ACES Filmic lighting.

---

## RING 1 — Inner Harare (Immediate Expansion Around CBD — HIGH PRIORITY, READY TO CLAIM)

- [ ] `ZONE-01` **READY TO CLAIM** *(HIGH PRIORITY)* — **The Avenues** (`scenes/zones/the_avenues/`)
  - *Districts & Corridors:* Baines Avenue, Josiah Chinamano Avenue, Herbert Chitepo Avenue, Fife Avenue, Mazowe Street, Blakiston Street.
  - *Key Landmarks:* Parirenyatwa Group of Hospitals complex, Fife Avenue Shopping Centre, Avenues Clinic, classic multi-storey brick/stucco Avenues apartment blocks, jacaranda-lined verges.
  - *Enterable Targets:* Fife Avenue Shopping Centre supermarket/arcade & Parirenyatwa main reception lobby (open 4-wall doorway colliders, furnished interiors).
- [ ] `ZONE-02` **READY TO CLAIM** *(HIGH PRIORITY)* — **Milton Park & Belvedere** (`scenes/zones/milton_park_belvedere/`)
  - *Districts & Corridors:* Bishop Gaul Avenue, Samora Machel Ave West, Rekayi Tangwena Ave, Princes Road, National Sports Stadium approach corridor.
  - *Key Landmarks:* National Sports Stadium (exterior bowl + concourse), Belvedere Technical Teachers College, Harare Institute of Technology (HIT) / Belvedere shops, Milton Park low-rise residences and medical suites.
  - *Enterable Targets:* Belvedere shopping parade store & National Sports Stadium ticket/concourse entry hall.
- [ ] `ZONE-03` **READY TO CLAIM** *(HIGH PRIORITY)* — **Eastlea & Braeside** (`scenes/zones/eastlea_braeside/`)
  - *Districts & Corridors:* Samora Machel Ave East, Robert Mugabe Road East, Chiremba Road, Glenara Ave South.
  - *Key Landmarks:* Chapman Golf Club (grass restricted to fairways/greens), Braeside Shopping Centre, Eastlea residential/office conversions, Harare Sports Club / Police Club edge tie-in.
  - *Enterable Targets:* Braeside Shopping Centre retail hall & Chapman Golf Club clubhouse lobby.
- [ ] `ZONE-04` **READY TO CLAIM** *(HIGH PRIORITY)* — **Mbare (Full Non-Filler Overhaul)** (`scenes/zones/mbare/`)
  - *Districts & Corridors:* Cripps Road, Simon Mazorodze Road north, Remembrance Drive, Ardbennie Road.
  - *Key Landmarks:* Mbare Musika long-distance bus terminus & fresh produce market, Rufaro Stadium, Matapi Flats (accurate multi-storey blocks), Magaba Market & Siya So informal metal/timber stalls.
  - *Enterable Targets:* Mbare Musika covered market hall, Magaba trader stalls/warehouse, and Rufaro Stadium gatehouse/tunnel (open 4-wall doorways, Mission 02 ready).
- [ ] `ZONE-05` **READY TO CLAIM** *(HIGH PRIORITY)* — **Southerton, Workington & Graniteside** (`scenes/zones/southerton_workington_graniteside/`)
  - *Districts & Corridors:* Simon Mazorodze Road, Seke Road, Lytton Road, Paisley Road, Birmingham Road, Kelvin Road South.
  - *Key Landmarks:* Industrial warehouses, sawtooth factory roofs, NRZ rail yards & sidings, Graniteside light-industrial parks, Southerton police/commercial strip.
  - *Enterable Targets:* Workington logistics warehouse & Graniteside auto/hardware depot (open roll-up bay + side doorway colliders, furnished interiors).

---

## RING 2 — Mid-Ring Suburbs & Corridors (READY TO CLAIM)

- [ ] `ZONE-06` **READY TO CLAIM** — **Avondale & Strathaven** (`scenes/zones/avondale_strathaven/`)
  - *Districts & Corridors:* King George Road, Second Street Extension (Nemakonde Way), Lomagundi Road, Cork Road.
  - *Key Landmarks:* Avondale Shopping Centre (clock pavilion, Pick n Pay, flea market), Reps Theatre, Strathaven Shopping Centre, Avondale garden flats & durawall compounds.
  - *Enterable Targets:* Avondale Shopping Centre main retail hall & Reps Theatre foyer.
- [ ] `ZONE-07` **READY TO CLAIM** — **Mount Pleasant, Alexandra Park & Gunhill** (`scenes/zones/mount_pleasant_alex_gunhill/`)
  - *Districts & Corridors:* Borrowdale Road, Churchill Avenue, Upper East Road, Mount Pleasant Drive, Second Street Extension.
  - *Key Landmarks:* University of Zimbabwe campus (Great Hall, Library, facultative blocks), Arundel Village Shopping Centre, Bond Street Shops, Alexandra Park & Gunhill suburban compounds.
  - *Enterable Targets:* Arundel Village cafe/market hall & UZ Great Hall / Library entrance foyer.
- [ ] `ZONE-08` **READY TO CLAIM** — **Newlands, Highlands & Ridgeway** (`scenes/zones/newlands_highlands_ridgeway/`)
  - *Districts & Corridors:* Enterprise Road (ED Mnangagwa Road), Glenara Avenue North, Ridgeway North & South, Arcturus Road.
  - *Key Landmarks:* Newlands Shopping Centre, Highlands Park Mall (Phase 2 canopy, Pick n Pay, Cafe Nush, Design Quarter), Ridgeway walled residential compounds.
  - *Enterable Targets:* Highlands Park Pick n Pay / retail gallery & Newlands Shopping Centre anchor shop.
- [ ] `ZONE-09` **READY TO CLAIM** — **Greendale & Msasa** (`scenes/zones/greendale_msasa/`)
  - *Districts & Corridors:* Mutare Road, Arcturus Road, Greendale Avenue, Coronation Avenue, Msasa Drive.
  - *Key Landmarks:* Kamfinsa Shopping Centre, Msasa Industrial Park (warehouses, showrooms, logistics depots), Greendale leafy residential plots & durawalls.
  - *Enterable Targets:* Kamfinsa Shopping Centre retail store & Msasa industrial showroom/warehouse.
- [ ] `ZONE-10` **READY TO CLAIM** — **Cranborne, Hatfield & Airport Road** (`scenes/zones/cranborne_hatfield_airport/`)
  - *Districts & Corridors:* Seke Road, Joshua Mqabuko Nkomo Expressway (Airport Road), Chiremba Road, Kilwinning Road.
  - *Key Landmarks:* Robert Gabriel Mugabe International Airport approach boulevard, Hatfield Shopping Centre (Kilwinning), Cranborne barracks perimeter & housing blocks.
  - *Enterable Targets:* Hatfield Shopping Centre supermarket & Airport Road service-station forecourt shop.
- [ ] `ZONE-11` **READY TO CLAIM** — **Arcadia, Sunningdale & Waterfalls** (`scenes/zones/arcadia_sunningdale_waterfalls/`)
  - *Districts & Corridors:* Simon Mazorodze Road South, Chitungwiza Road, Masotsha Ndlovu Way, Glenara/Mukuvisi edge.
  - *Key Landmarks:* Parktown Shopping Centre, Arcadia shopping strip & medium-density homes, Sunningdale residential grid, Mukuvisi Woodlands eco-park boundary (grass/bushland strictly inside park reserve).
  - *Enterable Targets:* Parktown Shopping Centre anchor store & Mukuvisi Woodlands visitor reception centre.
- [ ] `ZONE-12` **READY TO CLAIM** — **Highfield & Glen Norah** (`scenes/zones/highfield_glen_norah/`)
  - *Districts & Corridors:* High Glen Road, Willowvale Road, Mangwende Drive, Sebakwe Road.
  - *Key Landmarks:* Machipisa Shopping Centre, Gwanzura Stadium, Highfield historic high-density housing blocks (Egypt, Jerusalem, Canaan, Western Triangle), Glen Norah A/B/C commercial nodes.
  - *Enterable Targets:* Machipisa Shopping Centre retail arcade & local barbershop/general dealer interior.

---

## RING 3 — Outer Greater Harare (Complete Map Coverage — READY TO CLAIM)

- [ ] `ZONE-13` **READY TO CLAIM** — **Borrowdale & Sam Levy's Village** (`scenes/zones/borrowdale_sam_levys/`)
  - *Districts & Corridors:* Borrowdale Road, Piers Road, Liberation Legacy Way.
  - *Key Landmarks:* Sam Levy's Village (Clock Tower, cobbled pedestrian courtyards, Tudor-style retail facades), Borrowdale Racecourse (Mashonaland Turf Club), Borrowdale residential estates.
  - *Enterable Targets:* Sam Levy's Village anchor store/cafe & Borrowdale Racecourse grandstand foyer.
- [ ] `ZONE-14` **READY TO CLAIM** — **Borrowdale Brooke, Vainona & Pomona** (`scenes/zones/borrowdale_brooke_vainona_pomona/`)
  - *Districts & Corridors:* Borrowdale Road North, Alpes Road, Crowhill Road, Harare Drive North.
  - *Key Landmarks:* Borrowdale Brooke Golf Estate & gatehouse (grass strictly on golf course & yards), Pomona Market / Pomona Industrial & Barracks perimeter, Vainona shopping node & Groombridge edge.
  - *Enterable Targets:* Pomona Market retail warehouse & Borrowdale Brooke clubhouse/gatehouse shop.
- [ ] `ZONE-15` **READY TO CLAIM** — **Chisipite & Glen Lorne** (`scenes/zones/chisipite_glen_lorne/`)
  - *Districts & Corridors:* Enterprise Road hills, Hindhead Avenue, Glen Lorne Drive, Harare Drive East.
  - *Key Landmarks:* Chisipite Shopping Centre, Greystone Park hillside tie-in, Glen Lorne terraced hillside residences & rock outcrops.
  - *Enterable Targets:* Chisipite Shopping Centre supermarket & boutique coffee shop.
- [ ] `ZONE-16` **READY TO CLAIM** — **Mabelreign, Marlborough & Bluff Hill** (`scenes/zones/mabelreign_marlborough_bluff_hill/`)
  - *Districts & Corridors:* Lomagundi Road, Sherwood Drive, Harare Drive Northwest, Stortford Parade.
  - *Key Landmarks:* Mabelreign Shopping Centre (Stortford Parade), Marlborough Civic Centre & residential avenues, Bluff Hill industrial/residential park & Westgate approach.
  - *Enterable Targets:* Mabelreign Stortford Parade retail shop & Bluff Hill commercial showroom.
- [ ] `ZONE-17` **READY TO CLAIM** — **Westgate & Mount Hampden** (`scenes/zones/westgate_mount_hampden/`)
  - *Districts & Corridors:* Lomagundi Road (A1), Kirkman Road West, New Parliament Boulevard.
  - *Key Landmarks:* **Westgate Shopping Mall & Fountain Court**, **New Parliament of Zimbabwe at Mount Hampden** (iconic circular six-storey lotus-inspired landmark + ceremonial approach), Mount Hampden aerodrome edge.
  - *Enterable Targets:* Westgate Mall Fountain Court atrium & anchor shop + New Parliament visitor pavilion/atrium.
- [ ] `ZONE-18` **READY TO CLAIM** — **Warren Park, Kambuzuma & Rugare** (`scenes/zones/warren_park_kambuzuma_rugare/`)
  - *Districts & Corridors:* Bulawayo Road (A5), Kirkman Road, Kambuzuma Drive, Westlea tie-in.
  - *Key Landmarks:* Warren Park 1 & D shopping centres, National Heroes Acre hillside approach vista, Kambuzuma Sections 1–6 housing & shops, Rugare railway suburb.
  - *Enterable Targets:* Warren Park 1 Shopping Centre supermarket & Kambuzuma community retail shop.
- [ ] `ZONE-19` **READY TO CLAIM** — **Kuwadzana & Dzivarasekwa** (`scenes/zones/kuwadzana_dzivarasekwa/`)
  - *Districts & Corridors:* Bulawayo Road West, Kuwadzana Way, Dzivarasekwa Road, Marimba Park edge.
  - *Key Landmarks:* Kuwadzana 2 & Kuwadzana 4 Shopping Centres, Kuwadzana Extension high-density blocks, Dzivarasekwa 1–4 commercial strips & stadium pitch.
  - *Enterable Targets:* Kuwadzana 2 Shopping Centre retail store & service-station shop.
- [ ] `ZONE-20` **READY TO CLAIM** — **Budiriro, Glen View & Mufakose** (`scenes/zones/budiriro_glen_view_mufakose/`)
  - *Districts & Corridors:* Patrenda Way, Willowvale Road South, High Glen Road West, Muonde Road.
  - *Key Landmarks:* **Glen View Area 8 Furniture Complex** (iconic open-air & covered timber/furniture workshops), Budiriro 1–5 shopping nodes, Mufakose commercial centre & high-density grid.
  - *Enterable Targets:* Glen View 8 furniture showroom/workshop & Budiriro 1 main supermarket.
- [ ] `ZONE-21` **READY TO CLAIM** — **Mabvuku, Tafara & Epworth** (`scenes/zones/mabvuku_tafara_epworth/`)
  - *Districts & Corridors:* Mutare Road East (A3), Chiremba Road East, Mabvuku Drive, Delport Road.
  - *Key Landmarks:* **Epworth Balancing Rocks (Chiremba Balancing Rocks)** — real granite boulder formations on the Zimbabwean banknote, Mabvuku & Tafara shopping centres, Epworth Overspill & Domboramwari nodes.
  - *Enterable Targets:* Mabvuku Shopping Centre general dealer & Balancing Rocks visitor kiosk.
- [ ] `ZONE-22` **READY TO CLAIM** — **Chitungwiza Corridor** (`scenes/zones/chitungwiza_corridor/`)
  - *Districts & Corridors:* Seke Road South, Manyame River bridge crossing, Tilcor Road, Hombarume Road.
  - *Key Landmarks:* **Makoni Shopping Centre**, **St Mary's** (Chigovanyika Shopping Centre), **Zengeza** (Zengeza 2 & 4 commercial hubs, Chitungwiza Aquatic Complex), Seke Unit A–N corridor.
  - *Enterable Targets:* Makoni Shopping Centre retail hall & Chigovanyika market building.

---

## CORE GAMEPLAY & MISSION TRACKS (READY TO CLAIM)

- [ ] `GAME-01` **READY TO CLAIM** *(HIGH PRIORITY)* — **Mission 01 Polish & Cutscene/Dialogue ("Samora Machel Drop")** (`scripts/missions/mission_01/`, `v5_mission_01_cbd.gd`)
  - *Route:* RBZ Tower -> Joina City -> Africa Unity Square (`ZONE-00A` & `ZONE-00B`).
  - *Requirements:* Polish mission state machine, objective markers, on-screen dialogue/subtitles, camera cutscene framing, enterable Joina City / CBD drop-off trigger, and full `V5AnimationDriver` character acting.
- [ ] `GAME-02` **READY TO CLAIM** *(HIGH PRIORITY)* — **Mission 02 ("Mbare Musika Hustle")** (`scripts/missions/mission_02/`)
  - *Route:* Drive from Harare CBD (`ZONE-00A`) south down Simon Mazorodze Rd into Mbare (`ZONE-04`), evade ZRP pursuit, and navigate the enterable Mbare Musika market hall.
  - *Requirements:* Mission script, checkpoint & pursuit triggers, ZRP heat escalation, enterable Mbare Musika objective, and fail/retry flow.
- [ ] `GAME-03` **READY TO CLAIM** *(HIGH PRIORITY)* — **Full Vehicle Physics, Traffic AI & ZRP Heat Pursuit Integration** (`scripts/vehicles/`, `v5_cbd_traffic.gd`)
  - *Requirements:* Responsive drivable vehicle physics (kombi, sedan, hatchback, ZRP patrol vehicle), enter/exit vehicle animations via `V5AnimationDriver`, lane-following Harare traffic AI (kombis stopping at ranks, ZUPCO buses, intersection yields), and 1–5 star ZRP pursuit AI with roadblocks.
- [ ] `GAME-04` **READY TO CLAIM** *(HIGH PRIORITY)* — **Soundscape & Harare Audio** (`assets/audio/`, `scripts/audio/`)
  - *Requirements:* Spatialized Harare CBD & suburb ambience, kombi hooter/horn patterns, ZUPCO engine/diesel rumble, surface-aware footsteps (asphalt, concrete pavement, grass, tile interior), and curated in-car Harare radio station hooks (CC0 / properly licensed audio only; never commit proprietary or `private_content/` audio).

---

## Legacy Note
Earlier Phase 1 granular tasks (`MAP-01` through `MAP-78`) have been consolidated into this **V5 Concentric Full-City Harare Taskboard (`ZONE-00A`–`ZONE-22` + `GAME-01`–`GAME-04`)** so every standby agent has a single, unambiguous, unlocked zone or gameplay track to claim.

## V15 — User-Character Customization + Full Real-Mocap Animation Suite (9 Builders + 1 Ruthless Reviewer)
| ID | Task | Owner | Status | Locked Paths |
|---|---|---|---|---|
| V15-01 | Strip old clothes from user's `blender_rig.blend` protagonist & dress in crisp real 3D Harare streetwear + glTF-safe dark skin/hair PBR | `agent/gemini/v15-protagonist-wardrobe` | `IN_PROGRESS` | `artifacts/.../v15_characters/protagonist_v15_dressed.blend` |
| V15-02 | Retarget & refine 10-clip real-mocap / GitHub animation pack onto V15 protagonist (`idle`, `walk`, `jog`, `run`, turns, `talk`, `wave`, `look`) | `agent/gemini/v15-protagonist-mocap` | `IN_PROGRESS` | `assets/characters/protagonist_v15_final.glb` |
| V15-03 | Extract & rig-normalize user's high-detail characters (`collection_of_people_x_5_08.glb`, `jacket_man.glb`, `aria_blake.glb`) onto shared 22-bone Godot Humanoid | `agent/gemini/v15-user-char-bases` | `IN_PROGRESS` | `artifacts/.../v15_characters/npc_bases/` |
| V15-04 | Customize 4 Harare male NPCs from user characters (diverse Zimbabwean skin tones, hairstyles, proper 3D streetwear/suits) | `agent/gemini/v15-male-npcs` | `IN_PROGRESS` | `assets/characters/npcs_v15/npc_v15_male_*.glb` |
| V15-05 | Customize 4 Harare female NPCs from user characters (diverse Zimbabwean skin tones, braids/afro/headwrap, proper Harare outfits) | `agent/gemini/v15-female-npcs` | `IN_PROGRESS` | `assets/characters/npcs_v15/npc_v15_female_*.glb` |
| V15-06 | Retarget & refine 10-clip natural street-life mocap/animation pack onto shared V15 NPC Humanoid rig (zero twitching, zero hand clipping) | `agent/gemini/v15-npc-mocap-lib` | `IN_PROGRESS` | `assets/animations/npc_v15_full_mocap.glb` |
| V15-07 | Upgrade Godot 4.3 `AnimationTree` player controller for V15 protagonist 10-clip suite & live scene wiring | `agent/gemini/v15-player-controller` | `IN_PROGRESS` | `scripts/v5/v5_v14_mocap_player_controller.gd` |
| V15-08 | Upgrade Godot 4.3 Harare crowd manager for 8 V15 customized NPCs + 10-clip natural street-life animations | `agent/gemini/v15-crowd-manager` | `IN_PROGRESS` | `scripts/v5/v5_npc_crowd_manager.gd` |
| V15-09 | Render 3 Godot 4.3 30fps MP4 showcase reels + contact sheets (protagonist, 8-NPC crowd, live Harare street) | `agent/gemini/v15-showcase-renderer` | `IN_PROGRESS` | `tools/render_v15_showcase.gd`, `v11_previews/v15_*` |
| V15-10 | Independent Ruthless Art Director & Animation Reviewer — grades all 6 gates, forces loop until PASS | `agent/gemini/v15-reviewer` | `IN_PROGRESS` | `v11_previews/v15_reviewer_verdict.md` |

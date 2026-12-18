# NO WAY HOME — FIXES TEST BOARD (GitHub Taskboard)

> **UNREAL ENGINE 5.4/5.5 MIGRATION ACTIVE:** This board has been updated for **`NoWayHomeUE5/NoWayHome.uproject`** (**Lumen + Nanite + VSM + Chaos Vehicles + World Partition + Enhanced Input + Control Rig / IK Rig + C++20**). See [`UE5_MIGRATION_GUIDE.md`](UE5_MIGRATION_GUIDE.md) and [`FINAL_PRODUCT_TASKBOARD.md`](FINAL_PRODUCT_TASKBOARD.md) for completed `UE5-01`–`UE5-08` migration tracks.


**Board Name:** `Fixes Test Board` (`FIXES_TASKBOARD.md` — companion to `TASKS.md` & `MISSION_TASKBOARD.md`)  
**Repository:** `opfrags/No-Way-Home` (Unreal Engine 5.4/5.5 + Blender PBR Pipeline)  
**Priority:** **OWNER DIRECTIVE — TOP PRIORITY FOR NEXT PLAYABLE BUILD**  
**Lock Registry:** `TASK_LOCKS.json` (`fixes_test_board_locks`)  
**Created:** `2026-12-18` (from owner live playtest feedback on `game test 1`)

---


## MANDATORY VISUAL DIRECTION BENCHMARK (LOCKED TARGET LOOK — ALL AGENTS MUST MATCH)
**Master Polish Board:** [`FINAL_PRODUCT_TASKBOARD.md`](FINAL_PRODUCT_TASKBOARD.md) · **Visual Target Plates:** [`docs/visual_targets/`](docs/visual_targets/README.md)

Every district, interior, vehicle, character rig, animation, VFX pass, and UI HUD in `opfrags/no-way-home` MUST be iteratively upgraded until it matches our locked photorealistic Unreal Engine 5.4/5.5 Lumen + Nanite PBR target look:
- **Interiors, Props & Dark-Glass HUD (`SYS-08`):** `docs/visual_targets/sys08_flat3b_workbench_hud.jpg` — Warm practical lamps, authentic Zimbabwean 3-pin plugs & backup inverter battery, worn wood/concrete PBR, physical USD bill stacks, sleek dark-translucent minimal HUD.
- **Night Markets & Social Stealth (`NITE-01`):** `docs/visual_targets/nite01_queen_of_hearts_highlands.jpg` — Mature Jacaranda trees, warm amber festoon string-light bokeh, weathered timber stalls & footbridge, grounded Harare patrons & ZimTok creators.
- **Vehicles, Motorsport & Volumetrics (`NITE-02`):** `docs/visual_targets/nite02_donnybrook_burnouts.jpg` — True artist-modeled car silhouettes (BMW E30 325is Gusheshe, Mark X, Altezza), rubber-scuffed PBR asphalt, harsh floodlight shafts cutting through dense volumetric tyre smoke.
- **High-Density Streets & ZESA Blackouts (`NITE-03`):** `docs/visual_targets/nite03_kugusha_christmas_lights.jpg` — High-contrast December LED arches & precast durawalls vs. sudden pitch-dark ZESA blackout pockets, authentic Harare traffic (Honda Fit, HiAce kombis), corrugated-iron roofs.
- **Festivals, Crowds & Nightlife (`NITE-04`):** `docs/visual_targets/nite04_ama2k_fest_old_hararians.jpg` — Concert LED mainstage & volumetric beams, elevated timber/truss VIP decks, fenced backstage diesel generators, lively Zimbabwean crowds & street skits.

> **Hard Gate:** Zero low-poly blockouts, zero plastic/cartoon shading, zero floating feet. Every PR must upgrade existing game files toward `docs/visual_targets/` parity and `FINAL_PRODUCT_TASKBOARD.md` acceptance gates before merging to `main`.

## Kanban Board Overview (Trello-Style Status View)

### Backlog / Ready to Claim (`OPEN`)
- [ ] **`FIX-01`** *(P0 CRITICAL)* — **Ground-Contact & Anti-Floating Fix (Player & All NPCs Planted Flush on Ground)**
- [ ] **`FIX-02`** *(P0 CRITICAL)* — **Real Mocap Animated Characters (Player + All Harare CBD & District NPCs)**
- [ ] **`FIX-03`** *(P0 HIGH)* — **Natural Human NPC Street Behavior & Living Harare Pedestrian AI**
- [ ] **`FIX-04`** *(P0 CRITICAL)* — **Active Driving Traffic with Full 3D Car Interiors & Animated AI Drivers/Passengers Inside**
- [ ] **`FIX-05`** *(P0 CRITICAL)* — **GTA 6-Quality Smooth Vehicle Entry / Exit & Steering-Wheel Driving Animations**
- [ ] **`FIX-06`** *(P0 CRITICAL)* — **D3 / Real 3D Photo-Referenced Building Standard (All Textures, Real Signage, Modeled Doors Outside & Inside, 100% Enterable Interiors)**
- [ ] **`FIX-07`** *(P1 HIGH)* — **Missing GitHub `.glb` Binary Audit & Integrated-GPU / 8 GB Laptop Performance Stability**

### In Progress (`CLAIMED`)
*(None yet — claim a task in `TASK_LOCKS.json` on `main` first before branching `agent/<agent-name>/FIX-XX`.)*

### In Review / QA Gate
*(Requires live Unreal Engine 5 screenshots, motion strips, reference comparison board, and zero script/physics errors.)*

### Done (`MERGED`)
*(Completed and owner-verified fixes move here.)*

---

## Agent Claiming & Quality Rules (Mandatory)
1. **Claim First on `main`:** Set your `owner`, `branch` (`agent/<agent-name>/FIX-XX`), `status: "CLAIMED"`, and UTC timestamp in `TASK_LOCKS.json` (`fixes_test_board_locks`) and in this file BEFORE editing any code or assets.
2. **One Agent, One Task, Dedicated Branch:** Never edit directly on `main`. Open a PR with full visual & automated verification evidence.
3. **Commit All Required `.glb` & PBR Assets:** Do NOT merge scenes referencing `.glb` files that are not committed to GitHub (`assets/models/` or `assets/vehicles/`).
4. **No Fake Passes:** Every `FIX-*` task requires in-engine Unreal Engine 5 verification (real rendered screenshots/motion strips + headless checks) proving the bug is genuinely fixed.

---

## Detailed Task Specifications

---

### `FIX-01` — Ground-Contact & Anti-Floating Fix (Zero Air-Walking for Player & All NPCs)
- **Status:** `[ ] OPEN` | **Priority:** `P0 CRITICAL` | **Branch:** `agent/<agent-name>/FIX-01`
- **Owner Feedback Reproduced in Playtest (`game test 1`):**
  - The playable character is walking in the air instead of standing solidly on the ground/sidewalk/plaza surface.
  - Multiple Harare NPCs (especially around Joina City Plaza & arcade frontage) are standing/walking in mid-air on visible floating black shadow cards ~1–2 m off the ground.
- **Root Causes Identified in Codebase:**
  - `scripts/v5/v5_cbd_showcase_loader.cpp / Blueprint`: `get_ground_height()` currently returns a hardcoded `0.0`, ignoring raised granite plazas, sidewalks (`+0.14 m`), curbs, steps, ramps, and building floor slabs.
  - `scripts/v5/v5_player_controller.cpp / Blueprint`: Character mesh shoe-sole AABB offset vs `CapsuleShape3D` bottom drifts above the ground plane; missing continuous downward floor raycast + foot IK planting on curbs/steps/slabs.
  - `scripts/v5/v5_npc_crowd_manager.cpp / Blueprint`: Broken NPC spawn/ground-snap height + opaque floating black shadow-quad meshes rendered beneath NPC feet in mid-air.
  - `scripts/v5/v5_world_collision_builder.cpp / Blueprint`: Verify every plaza, Joina City forecourt, Eastgate atrium slab, sidewalk, road, and interior floor has flush Layer 1 (`world`) collision with zero invisible elevated collision boxes.
- **Required Deliverables:**
  1. Replace hardcoded `get_ground_height()` with true `PhysicsRayQueryParameters3D` downward sampling (mask `1`, excluding rooftops) for all spawns and teleports.
  2. Measure exact shoe-sole `min.y` on `protagonist_streetwear.glb`, `Freya.glb`, and every NPC `.glb` at load time and align local sole `Y = 0.000` strictly to the `ACharacter (UE5 CharacterMovementComponent)` capsule base (`|sole_y - floor_y| <= 0.015 m`).
  3. Remove all floating black shadow-quad planes under NPCs; use real soft decal/contact shadows projected directly onto the floor surface (`<= 0.01 m` above hit normal) or engine shadows.
  4. Enforce continuous per-frame floor grounding + smooth step-up (`<= 0.45 m` curbs/stairs) for both the player and all active NPCs so nobody ever floats or sinks into concrete.
  5. Add an automated Unreal Engine 5 ground-contact test (`tests/test_fix01_grounding.cpp / Blueprint`) that asserts `|foot_world_y - raycast_floor_y| <= 0.02 m` for the player and 100% of active NPCs across Joina Plaza, sidewalks, streets, and interiors.
- **Target Files:** `scripts/v5/v5_player_controller.cpp / Blueprint`, `scripts/v5/v5_npc_crowd_manager.cpp / Blueprint`, `scripts/v5/v5_cbd_showcase_loader.cpp / Blueprint`, `scripts/v5/v5_world_collision_builder.cpp / Blueprint`, `tests/test_fix01_grounding.cpp / Blueprint`.

---

### `FIX-02` — Real Mocap Animated Characters (Player + All Harare CBD & District NPCs)
- **Status:** `[ ] OPEN` | **Priority:** `P0 CRITICAL` | **Branch:** `agent/<agent-name>/FIX-02`
- **Owner Feedback:** Characters look unanimated/stiff. Put real animated characters into the live game for both the player and street NPCs.
- **Required Deliverables:**
  1. Ensure the playable protagonist (`protagonist_streetwear.glb` / V14 humanoid rig) and all active Harare NPCs use a unified, clean UE5 Mannequin / IK Rig Humanoid skeleton with real skeletal `AnimSequence / AnimMontage` + `AnimBlueprint / Motion Matching` (`AnimationNodeStateMachine` + `BlendSpace1D` / `BlendSpace2D`).
  2. Retarget & bake real human locomotion & life mocap clips (CC0/permissive sources such as CMU/Bandai-Namco/SFU/Mixamo-cleared or Blender-authored natural human mocap):
     - **Player:** Relaxed breathing idle (weight shifts, natural arms at sides — ZERO T-pose/A-pose), start-walk, walk, jog, sprint, sharp turn/pivot, deceleration stop, crouch idle/walk, jump takeoff/air/land, interact/door-open, phone-check, melee combo.
     - **NPCs:** Multiple varied walk gaits (brisk commuter, relaxed stroll, vendor carry), standing idle, chatting/gesturing with hands, checking smartphone, sitting on benches, leaning against walls/railings.
  3. Match locomotion animation stride speed 1:1 to `ACharacter (UE5 CharacterMovementComponent)` world velocity (zero moonwalking or foot sliding).
  4. Wire animated NPCs cleanly into `V5NPCCrowdManager` with per-NPC animation phase offsets so crowds never move in robotic unison.
  5. Deliver a Unreal Engine 5 multi-frame motion strip screenshot (`assets/renders/fix02_character_motion_strip.png`) + automated test (`tests/test_fix02_character_animations.cpp / Blueprint`) proving `>= 15` animated bones actively articulating every frame on both player and NPCs.
- **Target Files:** `scripts/v5/v5_animation_driver.cpp / Blueprint`, `scripts/v5/v5_arp_character_animator.cpp / Blueprint`, `scripts/v5/v5_player_controller.cpp / Blueprint`, `scripts/v5/v5_npc_crowd_manager.cpp / Blueprint`, `assets/characters/`, `assets/animations/`, `tests/test_fix02_character_animations.cpp / Blueprint`.

---

### `FIX-03` — Natural Human NPC Street Behavior & Living Harare Pedestrian AI
- **Status:** `[ ] OPEN` | **Priority:** `P0 HIGH` | **Branch:** `agent/<agent-name>/FIX-03`
- **Owner Feedback:** Characters must exhibit normal, believable human behavior on Harare streets instead of robotic wandering or standing motionless.
- **Required Deliverables:**
  1. **Sidewalk & Crosswalk Intelligence:** NPCs follow realistic sidewalk routes along Julius Nyerere Way, Jason Moyo Ave, Samora Machel Ave, First St Mall, and Joina Plaza; wait at kerbs for red traffic robots or oncoming vehicles before crossing zebra crosswalks.
  2. **Natural Social Micro-Behaviors:**
     - Pairs/trios of Harare citizens face each other and converse with head turns, subtle nods, and hand gestures.
     - Solo pedestrians occasionally pause to check their phones, inspect shopfronts/kiosks, buy from street vendors, sit on benches, or look up at passing kombis/traffic.
     - Authentic proximity reactions: glance toward the player when passing close, step aside cleanly (`personal_space >= 0.85 m`) instead of colliding, react when a car horn honks (`[H]`), seek shelter/speed up during Harare rain (`[G]`), and react to ZESA load-shedding blackouts (`[Z]`/`[X]`).
  3. **Zero Broken AI States:** Eliminate wall-walking, spinning in place, clipping through cars/buildings, or clustering in frozen piles.
  4. Verify with a 60-second autonomous soak test (`tests/test_fix03_npc_behavior.cpp / Blueprint`) logging waypoint progress, crosswalk stops, social cluster states, and zero stuck/phasing NPCs.
- **Target Files:** `scripts/v5/v5_npc_crowd_manager.cpp / Blueprint`, `scripts/v5/v5_npc_ambient_chatter.cpp / Blueprint`, `scripts/ai/`, `tests/test_fix03_npc_behavior.cpp / Blueprint`.

---

### `FIX-04` — Active Driving Traffic with Full 3D Car Interiors & Animated AI Drivers/Passengers Inside
- **Status:** `[ ] OPEN` | **Priority:** `P0 CRITICAL` | **Branch:** `agent/<agent-name>/FIX-04`
- **Owner Feedback:** Cars must actively drive on the roads, have real 3D interiors, and have real AI people sitting inside the cars (drivers + passengers).
- **Required Deliverables:**
  1. **Real 3D Modeled Car Interiors (All Driveable & Traffic Vehicles):**
     - Upgrade every vehicle `.glb` (`harare_kombi.glb`, `mushikashika_sedan.glb`, `harare_hilux_bakkie.glb`, `harare_suv_landcruiser.glb`, `harare_bmw_x4.glb`, `zrp_patrol_van.glb`, plus `VEH-01..08` models) in Blender to include:
       - Semi-transparent PBR automotive windshield, side windows, and rear glass (subtle tint & specular reflection, NEVER opaque black bricks).
       - Complete interior cabin visible from outside & inside: dashboard, instrument cluster, RHD steering wheel (Zimbabwe right-hand drive!), gearstick, front & rear seats (plus 15-seater bench layout in Kombis), door interior panels, pillars, headliner, and rear-view mirror.
       - Separate **hinged driver & passenger door meshes** pivoted cleanly at the front A-pillar hinge (required for `FIX-05` smooth door-open boarding!).
  2. **Animated AI Drivers & Passengers Inside Every Driving Car:**
     - Mount seated 3D human driver models inside every AI traffic vehicle (RHD right-hand driver seat, hands gripping steering wheel, subtle steering-wheel turn animation synchronized to lane turns, natural head glance).
     - Populate Kombis, Mushikashikas, and family cars with 1–4 seated AI passengers (and optional kombi hwindi by the sliding door) visible through the cabin glass.
  3. **Authentic Harare Driving Traffic AI:**
     - Cars actively drive along Zimbabwe **left-hand-traffic (LHT)** road lanes across the CBD (Samora Machel, Jason Moyo, Julius Nyerere, Robert Mugabe, Nelson Mandela, Fourth St).
     - Physical wheel spin & front-wheel steering, smooth braking behind stopped cars/pedestrians/red traffic robots, glowing headlights at dusk/night, brake lights on deceleration, and turn indicators at junctions.
     - Zero cars sinking into asphalt, floating above roads, or driving through buildings/sidewalks.
  4. Verify with rendered close-ups showing transparent cabin glass + interior dashboard + seated AI drivers/passengers + moving traffic test (`tests/test_fix04_traffic_interiors_ai.cpp / Blueprint`).
- **Target Files:** `assets/vehicles/*.glb`, `assets/models/vehicles/*.glb`, `scripts/v5/v5_harare_traffic_manager.cpp / Blueprint`, `scripts/v4/v4_driveable_vehicle.cpp / Blueprint`, `scripts/vehicles/`, `tests/test_fix04_traffic_interiors_ai.cpp / Blueprint`.

---

### `FIX-05` — GTA 6-Quality Smooth Vehicle Entry / Exit & Driving Animation System
- **Status:** `[ ] OPEN` | **Priority:** `P0 CRITICAL` | **Branch:** `agent/<agent-name>/FIX-05`
- **Owner Feedback:** Smooth, GTA 6-quality animation when getting into and out of cars (zero instant pop/teleport into the seat), plus proper animated seated driving inside the car interior.
- **Required Deliverables:**
  1. **Multi-Stage Seamless Boarding State Machine (`ENTERING_VEHICLE` -> `DRIVING` -> `EXITING_VEHICLE`):**
     - **Stage 1 — Approach & Align:** Pressing `[F]` within boarding range smoothly navigates and turns the player to the exact RHD door-handle alignment marker beside the vehicle (or nearest free passenger door in 2-player co-op).
     - **Stage 2 — Handle Grab & Door Swing:** Play smooth reach-for-handle animation; swing the vehicle's hinged 3D door open (`0° -> 68°` eased spring curve) with metallic door-latch audio cue.
     - **Stage 3 — Step-In & Seat Settle:** Play smooth enter-vehicle animation (duck head cleanly beneath door frame, step inner leg into footwell, pivot hips onto driver seat, pull trailing leg inside) with zero mesh clipping through roof or door sill.
     - **Stage 4 — Door Close & Wheel Grip:** Hand reaches out to pull door closed (`68° -> 0°` with heavy door-thud SFX); both hands blend onto the 3D steering wheel (IK-tracked to steering wheel rotation as the player steers left/right!).
     - **Stage 5 — Camera Glide:** Smooth cubic/spring camera transition from third-person over-the-shoulder walk cam into dynamic vehicle chase cam (plus optional `[Tab]`/`[V]` first-person interior dashboard driving view!).
  2. **Matching Smooth Exit Sequence:**
     - Pressing `[F]` brings/checks safe speed, opens the hinged door, plays smooth step-out animation placing feet cleanly on the road/kerb via floor raycast (`FIX-01` grounding!), stands upright, and swings the door shut behind the character.
     - Zero physics launch impulses (respect `ENGINE_NOTES.md` Rule #2: vehicle `collision_mask = 5`, player capsule disabled cleanly during seat transition and synced via `PhysicsServer3D.body_set_state` before re-enabling).
  3. Works smoothly across ALL driveable Harare vehicles (Honda Fit, Kombi, Hilux GD-6, Land Cruiser 300, BMW X4, Mushikashika, ZRP Van) in solo and 2-player local co-op.
  4. Verify with a frame-by-frame boarding & exit animation strip render (`assets/renders/fix05_vehicle_entry_strip.png`) + automated test (`tests/test_fix05_vehicle_entry_anim.cpp / Blueprint`).
- **Target Files:** `scripts/v5/v5_player_controller.cpp / Blueprint`, `scripts/v4/v4_driveable_vehicle.cpp / Blueprint`, `scripts/vehicles/veh01_honda_fit_controller.cpp / Blueprint`..`veh06_vip_motorcade_controller.cpp / Blueprint`, `assets/animations/`, `tests/test_fix05_vehicle_entry_anim.cpp / Blueprint`.

---

### `FIX-06` — D3 / Real 3D Photo-Referenced Building Standard (Full Reference Parity: Textures, Real Signage, Outside & Inside Doors, 100% Enterable Interiors)
- **Status:** `[ ] OPEN` | **Priority:** `P0 CRITICAL` | **Branch:** `agent/<agent-name>/FIX-06`
- **Owner Feedback:** *"We want every building to look like D3 [detailed real 3D]. Put a task for fixing D3: for every building they make, they should look for the reference and make it with the textures and everything, signs of the buildings, everything that is on those references — including the signs, the textures, the doors, inside the doors. All the doors should be enterable."*
- **Mandatory Building Standard (Applies to EVERY Building Across Harare — CBD & All Districts):**
  1. **Reference-First Requirement (Zero Guesswork):**
     - Before modeling ANY building (or upgrading an existing blockout/procedural OSM building), gather real Harare reference photos of that exact building into `assets/references/buildings/<building_id>/` (front elevation, side corners, street-level shopfronts, signage close-ups, entrance doors, and lobby/interior reference).
     - Include a side-by-side Reference Photo vs. Unreal Engine 5 Render comparison board in every PR.
  2. **True Architectural 3D Detail & Real PBR Textures (No Flat Boxes):**
     - Full 3D architectural relief in Blender: recessed window frames & mullions, balconies, colonnades, verandahs, concrete/brick cornices, pilasters, roof parapets, AC units, drainpipes, and ground plinths.
     - Embedded real PBR texture maps (Albedo, Normal, Roughness, Metallic, AO) matching Harare materials (sun-bleached concrete, terracotta face-brick, sandstone cladding, tinted storefront glass, painted plaster).
  3. **Authentic Real-Reference Building Signage & Storefronts:**
     - Model and texture **every real sign visible in the reference photos**: building name plaques, fascia shopfront boards, bank/retail/telecom/pharmacy signage, projecting blade signs, illuminated/neon signs, awnings, window displays, and Harare street address plates.
  4. **Real Modeled Doors — Detailed Exterior AND Interior Sides:**
     - Every entrance door must be modeled in 3D (glass double-doors, aluminum/timber frames, push/pull handles, kickplates, transoms, entrance steps/ramps, and lobby vestibules) with proper textures & lighting on **BOTH the outside facade and the inside lobby face** (no disappearing back-faces or blank grey inner walls!).
  5. **100% Enterable Doors & Walkable Furnished Interiors:**
     - **ALL building doors must be genuinely enterable** — NEVER seal a building with a solid outer box collider.
     - Use open doorway-cutout perimeter `StaticBody3D` hulls (minimum `2.0 m` clear width × `2.4 m` height) OR interactive swinging/sliding doors that open smoothly as the player approaches/interacts.
     - Behind EVERY enterable door, build a grounded, properly lit, furnished interior matching the building's real function (retail shop shelves/counters, banking hall teller desks, hotel reception & seating, office foyer & lifts, bar/cafe tables, stairs/atrium) with clean indoor camera pull-in and smooth solo + 2-player co-op walk-in / walk-out.
  6. **Audit & Upgrade Pipeline:**
     - Audit every existing CBD landmark (`34` landmarks) and OSM commercial frontage (`v5_cbd_architecture.cpp / Blueprint`) against this D3/3D standard, prioritizing high-visibility Joina City / Jason Moyo Ave / First St / Samora Machel Ave / Robert Mugabe Rd blocks first (following `BLDG-01` Eastgate's 21-part modular PBR + walkable atrium + 4 walk-in stores benchmark).
- **Target Files:** `assets/landmarks/`, `assets/blender/central_harare/`, `assets/references/buildings/`, `scripts/v5/v5_cbd_architecture.cpp / Blueprint`, `scripts/v5/v5_cbd_enterable_buildings.cpp / Blueprint`, `scripts/v5/v5_cbd_showcase_loader.cpp / Blueprint`, `tests/test_fix06_enterable_buildings_d3.cpp / Blueprint`.

---

### `FIX-07` — Missing GitHub `.glb` Binary Push Audit & Laptop/Integrated-GPU Stability Gate
- **Status:** `[ ] OPEN` | **Priority:** `P1 HIGH` | **Branch:** `agent/<agent-name>/FIX-07`
- **Issues Found During `game test 1` Assembly & Real-Hardware Testing:**
  1. **Missing `.glb` Binaries on GitHub `main`:** Scenes/handoffs for `VEH-01..06` (`assets/models/vehicles/veh01..06_pbr.glb`), `LOC-02` (`assets/models/avenues_loc02/*.glb`), and `LOC-11..14` (`assets/models/*_loc11..14/*.glb`) were merged without their binary `.glb` files. Commit and verify all missing `.glb` assets so every `.umap` resolves 100% of its `ext_resource` paths.
  2. **Unreal Engine 5.8 Strict-Typing Compatibility:** Upstream controllers (`LOC-04`, `LOC-05`, `LOC-06`, `LOC-12`) failed Unreal Engine 5.8 strict parse (`PackedStringArray([...])` in `const` and inferred Variant `:=`). Fix all 4 scripts on `main`.
  3. **Integrated-GPU / 8 GB Laptop Performance & VRAM Budget:**
     - Convert repeated streetscape props (`V5CBDStreetscape` — currently `13,661` separate `UStaticMeshComponent (Nanite)` nodes / `11,850` draw calls) to **`MultiUStaticMeshComponent (Nanite)`** + distance culling (`<= 85 m`), dropping draw calls from `11,850` to `< 800`.
     - Enforce VRAM-compressed / bounded textures (`<= 1024px` hero, `<= 512px` props/NPCs) and distance-based landmark streaming so total GPU VRAM stays **`< 750 MB`** (preventing `VkResult -2` `VK_ERROR_OUT_OF_DEVICE_MEMORY` crashes on 1 GB Intel UHD laptops) and frame rate hits **`>= 30 FPS`** in OpenGL Compatibility and **`>= 60 FPS`** on dedicated GPUs.
- **Target Files:** `assets/models/`, `scripts/v5/v5_cbd_streetscape.cpp / Blueprint`, `scripts/v5/v5_cbd_showcase_loader.cpp / Blueprint`, `scripts/world/{industrial_east_loc04,industrial_west_loc05,west_high_density_loc06,airport_loc12}/`, `NoWayHomeUE5/NoWayHome.uproject`.

---

## Pickup Order for Agent Swarms
1. **Wave A (Immediate Playability & Visual Feel):** `FIX-01` (Grounding) + `FIX-02` (Mocap Characters) + `FIX-04` (Driving Traffic + Interiors + AI Drivers) + `FIX-05` (GTA 6 Smooth Car Entry/Exit)
2. **Wave B (Living City & D3/3D Building Parity):** `FIX-03` (Natural Human NPC Behavior) + `FIX-06` (D3/3D Reference-First Buildings, Signage, Doors & 100% Enterable Interiors)
3. **Wave C (Asset Completeness & 30-60 FPS Laptop Polish):** `FIX-07` (Missing `.glb` Audit + MultiMesh Streetscape + VRAM Guardrails)

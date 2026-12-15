# No Way Home — Agent Handoff Log

Every agent must append a short entry here after each commit so the next agent can take over seamlessly.

---

### 2026-12-15 — Hermes (Phase 1 #5: enterable doorway system + solo/co-op walkability harness)
- **Priority note:** this work started before `90af1d6` locked Phase 1 (map-first). The enterable-building/doorway system is **Phase 1 task 5**, so it stays on main and is claimed `[/]`. The kombi enter/exit slice was built pre-lock; it is now **frozen** — no further Phase 2 work until the full Harare map is signed off, per `AGENTS.md` §1.
- **Built (verified headless in Godot 4.3-stable, 38/38 checks green):**
  - `scripts/world/doorway.gd` + `scripts/world/interior_zone.gd` — reusable two-way thresholds, per-player occupancy, interior instantiate/free streaming. Solo and co-op both proven.
  - `scripts/player/player_controller.gd`, `scripts/player/player_camera_rig.gd`, `scenes/player/player.tscn` — walk/sprint/crouch/jump, camera-relative movement, third-person spring arm. Capsule stand-ins; swapped for approved rigs later.
  - `scripts/core/game_context.gd` — `GameContext` autoload: solo vs local co-op, control authority, Tab switching.
  - `scripts/interaction/interactable.gd` — base class for every future "press E" verb.
  - `scripts/ui/game_hud.gd` + `scenes/ui/game_hud.tscn` — prompts, active character, mouse capture, F2 mode toggle.
  - `scenes/base/harare_blockout.tscn` (main scene) + `scenes/zones/central_harare/phone_shop_interior.tscn` — greybox street with one enterable shop. Engine primitives only; **no external assets imported**.
  - `project.godot` — `p1_`/`p2_` input map (keyboard + two pads), autoload, physics layer names, main scene, 60 Hz physics.
  - `scripts/vehicles/*` (pre-lock, frozen) — driver seat, pedestrian sensor, and fixes to `zim_vehicle_controller.gd` (null wheel exports had silently disabled the handbrake; forward is now −Z; vehicles must never mask the player layer or wheel raycasts launch the car).
  - `tests/core_tests.tscn` + `tests/run_core_tests.gd` — 38-check headless suite, exit code gates CI.
  - `ENGINE_NOTES.md` — seven reproduced Godot 4.3 gotchas. Read items 1 and 2 before authoring any scene.
- **Deleted/Pruned:** `scenes/zones/central_harare/.gitkeep`; temporary probes `tests/_probe.gd` / `tests/_probe.tscn` (deleted before commit).
- **How to test — solo:** F5 in Godot 4.3. WASD + mouse, `Tab` to become Tariro, `E` on the shop door (east side of the street) to enter, `E` on the inner door to leave.
- **How to test — co-op:** `F2`. P1 = WASD/mouse + `E`, P2 = arrows + `Enter` (or pad 2). Both enter the shop; it unloads only after the last player steps out.
- **How to test — headless:** `godot --headless --path . --import` then `godot --headless --path . res://tests/core_tests.tscn`.
- **Next pickup step:** Phase 1 task 1 — unified Harare terrain + road-network foundation from the real Harare road dataset, then zone-by-zone frontages in `scenes/zones/`. Every new enterable building should reuse `Doorway`/`InteriorZone` rather than inventing its own trigger.

### 2026-12-15 — Gemini (Map-First Priority Lock & Phase 2 Simulation Expansion)
- **Built:** Updated `AGENTS.md`, `TASKS.md`, and `README.md` to enforce a strict **Phase 1 (Full Harare Map) hard lock** across all 9+ agents—blocking vehicles, weapons, NPCs, civic dynamics (power/water loops, emergency services, street vendor AI), and missions until the full Harare map is finished and signed off.
- **Deleted/Pruned:** None.
- **Next for incoming agents:** Claim and complete Phase 1 Harare map tasks only (terrain/road network, Central Harare CBD, Highlands Park & Ridgeway, Mbare, Westgate, Borrowdale, and enterable buildings).

### 2026-12-15 — Gemini (Game Brief & Approval Gate Update)
- **Built:** Added `GAME_BRIEF.md` capturing the full Harare crime-thriller premise, solo + 2-player co-op design, and build-first / missions-second order. Updated `AGENTS.md` with the mandatory external-asset user approval gate and expanded `TASKS.md` to cover Mbare, Westgate, Borrowdale, weapons/combat, character switching, and NPC AI.
- **Deleted/Pruned:** None.

### 2026-12-15 — Gemini (Initial Workspace & Multi-Agent Setup)
- **Built:** Created private Godot 4 repo `opfrags/no-way-home` with Git LFS (`.gitattributes`), `.gitignore`, `project.godot`, 18 Zim vehicle folders, `VEHICLES_MANIFEST.md`, `scripts/vehicles/zim_vehicle_controller.gd`, zone folders (`highlands_park`, `central_harare`, `ridgeway`), `AGENTS.md`, `TASKS.md`, and `HANDOFF_LOG.md`.
- **Deleted/Pruned:** None (initial setup).

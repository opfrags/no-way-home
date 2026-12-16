# Handoff to Toji — MAP-43 Zone-Wide Blender & Public-Building Acceptance Pack

- **Task / Owner:** `MAP-43` (`gemini-art`)
- **Branch:** `agent/gemini-art/MAP-43`
- **Baseline `origin/main` SHA:** `1b2d3ebe2fdf7b4a88041853978802386a708c6b`
- **Isolated Worktree:** `/tmp/wt_map43` (zero shared runtime edits; strictly local work)

## 1. Deliverables Added
1. `docs/MAP43_BLENDER_AND_BUILDING_ACCEPTANCE_PACK.md` — Binding zone-wide acceptance pack for `MAP-44` through `MAP-76`, covering:
   - Pure-core glTF 2.0 export contract (`extensionsRequired: []`, `extensionsUsed: []`, `FLOAT32` `5126` `POSITION`/`NORMAL`/`TEXCOORD_0`, `UNSIGNED_SHORT`/`UNSIGNED_INT` indices, 4-byte alignment, `< 3.2 MB` hero GLB target, `tools/validate_glb_godot43.py` gate).
   - Godot 4.3 Forward+ ACES Filmic (`tonemap_mode = 3`, `tonemap_exposure = 1.05`) PBR material calibration table for Harare granite, red brick, terracotta, board-formed concrete, tarmac, smoked glazing, organic ellipsoid foliage, corrugated/painted steel, and highveld red-ochre soil — explicitly banning blown-out whites (`sRGB > 220`), neon-cyan glass, faceted cylinder/cone trees, and static toy vehicles.
   - Tiered LOD, `OccluderInstance3D`, collision, and performance budgets aligned with `HarareZoneStreamer` (`200 m` cells / `900 m` visibility) and gameplay-distance silhouette preservation.
   - Mandatory Pre-Submit Look-Alike Review protocol (daylight + golden-hour/low-light `1.65 m` player-eye, roofline/volume overview, and door-approach captures; `PASS` / `REWORK` / `HOLD` rubric; `reference-derived` vs. `surveyed` labeling without redistributing unlicensed imagery).
   - Public-building and interior boundary rules excluding private/restricted spaces and referencing **`MAP-28` / issue `#41`** for the eight existing entrance blockers without duplicating them.
2. `tools/godot43_lookalike_capture.gd` — Reusable Godot 4.3 `SceneTree` capture tool supporting any `.tscn` or `.glb` target (`--target=`, `--out-dir=`, `--eye-height=`, `--fov=`, `--yaw-deg=`, `--door-yaw-deg=`, `--door-dist=`, plus `LOOKALIKE_TARGET` / `LOOKALIKE_OUT_DIR` env vars), rendering ACES Filmic daylight and golden-hour/low-light player-eye (`1.65 m`), roofline/volume overview, and door-approach PNGs under `--rendering-driver opengl3`, and reporting exact world-space AABB dimensions and mesh/surface/triangle/material counts.
3. `HANDOFFS/gemini_art_map43.md` — This handoff note and verification receipt.

## 2. Real Godot 4.3 Verification (`4.3.stable.official.77dcf97d8`)

### A. Look-Alike Capture Script Verification (Eastgate Biomimetic Centre)
```bash
xvfb-run -a -s "-screen 0 640x360x24" /tmp/godot43/Godot_v4.3-stable_linux.x86_64 \
  --rendering-driver opengl3 --path /tmp/wt_map43 --script tools/godot43_lookalike_capture.gd
```
**Result:** Exit `0`, zero GDScript/scene errors.
- `TARGET`: `res://assets/blender/central_harare/eastgate_biomimetic_centre.glb`
- `AABB_SIZE_XYZ_M`: `83.6 x 38.92 x 62` (`AABB_MIN: (-41.8, -0.32, -29)`, `AABB_MAX: (41.8, 38.6, 33)`)
- `MESHES`: `1` | `SURFACES`: `18` | `TRIANGLES`: `25946` | `UNIQUE_MATERIALS`: `18` | `MISSING_MATERIAL_SURFACES`: `0`
- **Captured PNGs (1280×720, visually inspected):**
  - `/tmp/map43_lookalike_captures/eastgate_biomimetic_centre_daylight_eye.png`
  - `/tmp/map43_lookalike_captures/eastgate_biomimetic_centre_lowlight_eye.png`
  - `/tmp/map43_lookalike_captures/eastgate_biomimetic_centre_daylight_overview.png`
  - `/tmp/map43_lookalike_captures/eastgate_biomimetic_centre_daylight_door_approach.png`

### B. GLB Export Gate & Project Import Verification
```bash
python3 tools/validate_glb_godot43.py --validate assets/blender/central_harare/eastgate_biomimetic_centre.glb
/tmp/godot43/Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/wt_map43 --import
```
**Result:**
- `validate_glb_godot43.py`: `ok: true`, `size_mb: 3.02`, `triangles: 25946`, `materials: 18`, `images: 54`, `extensionsRequired: []`, `extensionsUsed: []`.
- Godot 4.3 `--import`: Exit `0`, `0` errors.

### C. Core Regression Suite
```bash
/tmp/godot43/Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/wt_map43 res://tests/core_tests.tscn
```
**Result:** Exit `0` — **`42 checks, 0 failures`** (zero regressions).

## 3. Scope Boundaries & Open Dependencies
- **Zero shared runtime modifications:** No changes to `scenes/`, `scripts/`, `project.godot`, or `TASK_LOCKS.json`.
- **Existing Entrance Blockers:** The eight pre-existing entrance failures remain tracked exclusively under `MAP-28` / issue `#41`; `MAP-43` references them without duplicating or modifying entrance runtime code.
- **Downstream Unblocked:** Zone lanes `MAP-44` through `MAP-76` can immediately adopt `docs/MAP43_BLENDER_AND_BUILDING_ACCEPTANCE_PACK.md` and `tools/godot43_lookalike_capture.gd` for mandatory author-side look-alike review before handoff.

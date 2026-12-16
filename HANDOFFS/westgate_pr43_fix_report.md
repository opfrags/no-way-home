# PR #43 Fix Report — Westgate Mall Fountain Court

**Scope:** Local-only fix for both PR #43 review blockers on `assets/blender/westgate/westgate_mall_fountain_court.glb` and its placement/collision in `scenes/zones/westgate/westgate_dressing.gd`.
**Task Lock Check (`TASK_LOCKS.json`):** `MAP-51` (`title: "Build Westgate"`, `zone_slug: "westgate"`) is currently `CLAIMED` by **`entry_west`** (`branch: agent/entry_west/MAP-51`). All scene edits are staged cleanly in `/tmp/fix_pr43/` (with a ready-to-apply unified diff at `/tmp/fix_pr43/westgate_dressing.patch`) so Toji / `entry_west` can merge without lock conflict.

---

## 1. Blocker 1 — Placement (~383 m Outside Mapped Westgate Precinct)

### Root Cause
In `scenes/zones/westgate/westgate_dressing.gd`, `WestgateMallFountainCourt` was placed at `lat = -17.7678, lon = 30.9738` (`HarareGeo.to_world` = `(-8308.34, 0.0, -6789.24)`), far southwest of the mapped Westgate Shopping Centre in `data/osm/westgate.json`:
- Nearest mapped Westgate mall wing vertex (`buildings[386]`, SW wing): **415.24 m** from the old origin (**~383 m** edge-to-edge accounting for the 58 × 48 m footprint half-extent).
- Mapped Westgate Shopping Centre open courtyard (enclosed by North wing `buildings[385]`, South wing `buildings[384]`, East wing `buildings[399]`, and West wing `buildings[405]`):
  - Max inscribed open circle radius: **51.42 m** (102.8 m clear diameter) centered at **`(-7932.0, -7211.0)`**.
  - Surrounding mall wings are aligned to ~10–11° clockwise (`yaw_deg = -10.0` in Godot Y-up).

### Before / After Coordinates
| Landmark | Before (`lat`, `lon`, `yaw`) | Before `HarareGeo` `(x, z)` | After (`lat`, `lon`, `yaw`) | After `HarareGeo` `(x, z)` | Distance to Mapped Precinct |
|---|---|---|---|---|---|
| **WestgateMallFountainCourt** | `-17.7678, 30.9738, -22.0°` | `(-8308.34, -6789.24)` | `-17.763986, 30.977351, -10.0°` | `(-7932.02, -7210.97)` | **0.0 m** (dead-center inside open courtyard; **22.12 m** min clearance to all 4 surrounding wings; shifted **565.25 m** NE) |
| **WestgateTrafficCircleMonument** *(conflict prevention)* | `-17.7640, 30.9775, 0.0°` | `(-7916.23, -7209.42)` | `-17.761855, 30.980053, 0.0°` | `(-7645.68, -7446.61)` | **0.0 m** (centered on actual OSM trunk roundabout `roads[1]`, `r = 43.3 m`; previously overlapped the east edge of the fountain court by 15.87 m) |

### Handoff Note for `entry_west` (`MAP-51`)
- In `data/osm/westgate.json`, `buildings[402]` (small L-shaped 20.9 × 21.0 m polygon at centroid `(-7940.72, -7206.08)`) sits inside the SW quadrant of the open courtyard. When `entry_west` updates `data/osm/westgate.json` or `westgate.tscn`, suppress/remove `buildings[402]` so generic OSM massing does not clip the hero Fountain Court plaza.

---

## 2. Blocker 2 — Collision & GLB Open-Court Walkability

### Root Cause
1. **`westgate_dressing.gd`:** Generated a single solid `BoxShape3D` of `Vector3(66.0, 22.0, 46.0)` centered at `y = 11.0` covering the entire footprint, blocking 100% of the open courtyard, colonnade archways, and enterable rooms.
2. **GLB Size:** The unoptimized PBR build in `rebuild_staging/assets/blender/westgate/westgate_mall_fountain_court.glb` was `12.34 MB` (512 px textures), exceeding the `< 3.2 MB` budget. Geometry audit confirmed zero invisible blocking slabs or oversized bounds (`X ∈ [-29.0, 29.0]`, `Y ∈ [0.0, 13.4]`, `Z ∈ [-22.7, 25.5]`).

### Fix Applied
1. **GLB Optimization (`/tmp/validate_and_opt_glb.py`, `max_dim=256`):**
   - Staged at `/tmp/fix_pr43/assets/blender/westgate/westgate_mall_fountain_court.glb`
   - Size: **2.82 MiB (2.96 MB)** (`< 3.2 MB` limit)
   - Format: Pure-core glTF 2.0, **`extensionsRequired: []`, `extensionsUsed: []`**, `ok: true`, `0 errors`
   - Geometry: `20,994` triangles, `22` materials, `66` embedded textures, `58.0 × 13.4 × 48.2 m`
2. **Per-Wing / Perimeter-Only Collision (`_add_fountain_court_perimeter_colliders` in `westgate_dressing.gd`, 40 primitive shapes):**
   - `CourtyardFloor`: `BoxShape3D(58.0, 0.27, 48.0)` at `(0.0, 0.135, 1.5)` — walkable paving surface at `y = 0.27 m`.
   - `CentralFountainBasin`: `CylinderShape3D(radius = 5.15, height = 5.8)` at `(0.0, 3.17, 3.0)` — solid centerpiece.
   - `ColonnadePier_00..12`: 13 pier boxes (`0.92 × 4.56 × 0.92 m`) at `r = 15.0 m` — keeps all 12 ground-floor 3.2 m archways open.
   - `ClosedWingBay_*` / `EnterableBayRearWall_*`: 8 closed retail wing blocks (`r = 19.2..25.0 m`) + rear-only walls for the 4 enterable ground-floor room bays (`[2, 5, 7, 9]`), keeping the hollow corridor (`r = 15.0..19.2 m`) and 4 shop interiors open.
   - `UpperArcadeBay_00..11`: 12 upper-story/roof blocks (`y = 4.83..11.5 m`) — ground floor (`y < 4.83 m`) stays 100% clear.
   - `SouthEntranceSign`: `BoxShape3D(7.4, 3.0, 1.2)` at `(0.0, 1.77, 20.5)` — open walkways on both sides.

---

## 3. Real Godot 4.3 Verification Results

Executed against `/tmp/wt_fix_pr43` using `/tmp/godot43/Godot_v4.3-stable_linux.x86_64`:
1. **`--headless --import`**: Passed (exit 0, clean GLB import).
2. **`tests/core_tests.tscn`**: Passed (**42 checks, 0 failures**).
3. **`test_westgate_pr43_walkability.gd`** (real `CharacterBody3D` player capsule `r = 0.35 m, h = 1.75 m`):
   - `WestgateMallFountainCourt` instantiated at `(-7932.024, 0, -7210.973)`, `yaw_deg = -10`, `MeshInstance3D count = 1`, `40` collider shapes.
   - **Stand on open courtyard floor:** landed at `local y = 0.270 m`, `is_on_floor = true`.
   - **Full 360° open courtyard walk (7 waypoints at `r ≈ 9.5–13 m`):** all 7/7 reached with `is_on_floor = true` (zero invisible box collision).
   - **Walk through open colonnade archway into hollow corridor (`r = 17.1 m`):** reached cleanly.
   - **Solid central fountain collision:** stopped at `r = 5.50 m` (`5.15 m` basin + `0.35 m` capsule radius).
   - **Solid closed perimeter wing collision:** stopped at `r = 18.85 m` (`19.20 m` inner wall - `0.35 m` capsule radius).

---

## 4. Staged Files
- `/tmp/fix_pr43/assets/blender/westgate/westgate_mall_fountain_court.glb`
- `/tmp/fix_pr43/scenes/zones/westgate/westgate_dressing.gd`
- `/tmp/fix_pr43/westgate_dressing.patch`
- `/tmp/fix_pr43/test_westgate_pr43_walkability.gd`
- `/tmp/fix_pr43/WESTGATE_FIX_REPORT.md`

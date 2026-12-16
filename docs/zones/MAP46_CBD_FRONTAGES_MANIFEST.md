# MAP-46 — Central Harare / First Street Frontages Manifest & Look-Alike Review

- **Task:** `MAP-46` (`gemini-cbd-frontages`, branch `agent/gemini-cbd-frontages/MAP-46`)
- **Baseline:** `origin/main` (`1b2d3ebe2fdf7b4a88041853978802386a708c6b`)
- **Scene & Script:** `scenes/zones/central_harare/frontages/cbd_frontages.tscn`, `scenes/zones/central_harare/frontages/cbd_frontages_dressing.gd`
- **OSM Extract:** `data/osm/cbd_frontages.json` (OpenStreetMap ODbL)
- **Hero Assets:** `assets/blender/central_harare/first_street_mall_canopy.glb`, `assets/blender/central_harare/africa_unity_square_fountain.glb`
- **Entrance Claims:** Preserved unchanged in `cbd_frontages.tscn` (`First Street Mall`, `OK First Street`, `Parliament of Zimbabwe`, `Harare Gardens Pavilion`) — tracked under `MAP-28` / issue `#41`.

## 1. HarareGeo Bounds & OSM Coverage Audit (`data/osm/cbd_frontages.json`)

Coordinate contract: `HarareGeo.to_world(lat, lon)` (`origin = -17.8292, 31.0522`, 1 unit = 1 m, `+X` east, `-Z` north, `+Y` up, ground `y = 0`).

| Metric | Measured Value |
|---|---|
| Declared `bbox` (`[lat_min, lat_max, lon_min, lon_max]`) | `[-17.826, -17.815, 31.045, 31.060]` |
| Declared `bbox` in `HarareGeo` metres | `X = [-763.01, +826.59]` (`W = 1,589.61 m`), `Z = [-1,570.15, -353.84]` (`D = 1,216.31 m`) |
| `ZoneBuilder.zone_center_world()` offset | `(+31.79, 0.00, -961.99)` |
| Actual unclipped OSM geometry extent | `X = [-2,088.31, +1,547.26]` (`3,635.57 m`), `Z = [-2,544.41, +381.14]` (`2,925.54 m`) |
| Road segments / Building footprints | `191` road segments (`24` named streets, `128` unnamed), `926` building footprints (`89` named) |
| 200 m streaming cells intersected (OSM data) | `117` cells (`118` runtime cells reported by `ZoneRoot`) |
| Buildings south of Samora Machel Ave (`Z > -350 m`) | `9` footprints (e.g., Reserve Bank of Zimbabwe at `(-290.5, -339.3)`, Monomatapa Hotel at `(-546.9, -339.6)`, Harare Civil Court at `(+68.5, -343.6)`) |

### Corridor Coverage Accounting

| Corridor | `cbd_frontages.json` (MAP-46) | `cbd_core.json` (MAP-45) | Status / Notes |
|---|---|---|---|
| **Samora Machel Avenue** | **9 segs** (`X=[-191.3, +1037.3]`, `Z=[-617.1, -329.9]`) | 19 segs (`X=[-1193.2, +969.8]`, `Z=[-614.7, -67.0]`) | Shared northern CBD seam; dressed with seam planters, bollards & lamps |
| **Kwame Nkrumah Avenue** | **1 seg** (`X=[-327.4, +849.9]`, `Z=[-442.9, -147.6]`) | 4 segs (`X=[-867.6, +849.9]`, `Z=[-442.9, -11.7]`) | Shared central transition seam |
| **First Street / First Street Mall** | **0 segs** (absent from northern extract) | **2 segs** (`X=[-363.3, -201.6]`, `Z=[-286.3, +353.6]`, bearing `+14.1°`) | Hero canopy + 124 m pedestrian promenade & arcades dressed in `cbd_frontages_dressing.gd`; road massing owned by `MAP-45` until `MAP-40`/`MAP-42` cell freeze |
| **Nelson Mandela Avenue** | **0 segs** (absent from northern extract) | **5 segs** (`X=[-1103.2, +654.1]`, `Z=[-257.2, +153.8]`) | North threshold of First Street Mall promenade dressed (`z = -60.5 m` local); carriageway in `MAP-45` |
| **Jason Moyo Avenue** | **0 segs** (absent from northern extract) | **4 segs** (`X=[-829.5, +285.5]`, `Z=[+40.7, +245.7]`) | South threshold of First Street Mall promenade dressed (`z = +60.5 m` local); carriageway in `MAP-45` |

## 2. Seam & Cell Overlap Accounting (`MAP-45` & `MAP-56`)

| Neighbor Zone | Overlap Cells (200 m grid) | Seam Coordinates (`HarareGeo` metres) | Coordination Requirement (`MAP-40` / `MAP-42`) |
|---|---|---|---|
| **CBD Core (`MAP-45`, `cbd_core.json`)** | **84 / 117 cells** overlap | Southern `cbd_frontages` bbox edge at `lat = -17.826` (`Z = -353.84 m`), `X = [-763.01, +614.65]`; First Street Mall hero anchor `(-288.24, 0.00, +3.32)` in cell `(-2, 0)`; Africa Unity Square `(+31.79, 0.00, +33.17)` in cell `(0, 0)` | Deduplicate overlapping cells and road/building massing once `MAP-40` cell ledger freezes ownership; `MAP-46` dressing uses `top_level = true` so world coordinates never drift |
| **Eastlea / Milton Park (`MAP-56`, `eastlea_milton_park.json`)** | **17 / 117 cells** overlap (currently synthetic stub: 6 roads, 6 buildings) | Eastern seam at `lon = 31.060` (`X = +826.59 m`, Seventh–Ninth St / Samora Machel Ave east) & northern Avenues seam at `lat = -17.815` (`Z = -1,570.15 m`, Josiah Tongogara Ave) | Re-verify road/terrain tie-ins when `MAP-56` replaces its synthetic stub with source-backed OSM data |
| **Unique to `cbd_frontages.json`** | **27 / 117 cells** (vs. `MAP-45` & `MAP-56`) | Primarily northern Avenues (`Z = -796 m` to `-1,570 m`) and eastern 6th–9th St frontage strip | Owned cleanly by northern frontage extract |

## 3. Hero Asset & World-Space Alignment Fixes Applied

1. **Critical `ZoneRoot` offset bug fixed (`top_level = true`):** `ZoneBuilder.build_into()` moves `CBDFrontages` (`ZoneRoot`) to `zone_center_world = (+31.79, 0, -961.99)` after child `_ready()` runs, which previously shifted `FirstStreetMallCanopy`, `AfricaUnitySquareFountain`, and all corridor streetlights **962 m north** of their true `HarareGeo` positions. Setting `top_level = true` + `global_transform = Transform3D.IDENTITY` in `cbd_frontages_dressing.gd` locks every landmark and street prop to exact 1:1 `HarareGeo` world coordinates.
2. **First Street Mall Canopy realigned to Harare's `+14.1°` CBD grid:**
   - Pure-core `first_street_mall_canopy.glb` (`3.18 MB`, `29,644` tris, `12` mats, `0` extensions, raw AABB `21.79 × 10.10 × 51.00 m` with length along local `Z`) was previously rotated `yaw_deg = 90.0` (perpendicular to First Street) and offset `18.4 m` west into the building block.
   - Re-anchored to `(-17.82923, 31.04948)` -> `(-288.24, 0.00, +3.32)` at `yaw_deg = 14.1°`, matching the exact OSM centerline bearing of `First Street Mall`.
   - Replaced the single solid `36 × 7 × 10 m` blocking box with twin outer arcade colonnade colliders (`x = ±9.6 m`, `2.4 × 5.5 × 51.0 m`), leaving the 16.8 m central pedestrian mall fully walkable.
3. **Africa Unity Square Fountain (`africa_unity_square_fountain.glb`):**
   - Pure-core GLB (`3.08 MB`, `21,692` tris, `13` mats, `0` extensions, `35.0 × 7.8 × 35.0 m`), aligned to `yaw_deg = 14.1°` at `(-17.8295, 31.0525)` -> `(+31.79, 0.00, +33.17)`, with central basin collider (`10.0 × 5.2 × 10.0 m`) so the paved plaza apron is walkable.
4. **Street-level Harare CBD dressing upgraded (`cbd_frontages_dressing.gd`):**
   - **Paving:** 124 m × 18.4 m interlocking terracotta & granite promenade with transverse granite banding, beveled kerbs, and cast-iron storm drains.
   - **Colonnade / Arcade Frontages:** Flanking east & west 28 m wings (north & south of the hero canopy) with grounded terrazzo plinths, fluted pilasters with bases/capitals, semi-transparent dark-bronze glazed shopfronts with warm dusk interior glow, painted Harare ochre/green/burgundy fascia boards, cantilevered veranda roofs, and clean back-wall collision.
   - **Street Furniture & Organic Foliage:** Cast-iron bollards with reflective amber bands at Nelson Mandela Ave & Jason Moyo Ave thresholds, granite masonry planter beds with understory shrubs + forked-trunk trees crowned by 18 varied organic leafy/jacaranda clusters, slatted Zimbabwean teak benches, civic wayfinding plinth, and multi-part warm-amber CBD streetlamps registered in `"harare_streetlights"`.
   - **Zero placeholders / zero static vehicles:** No low-poly blockout cubes and zero vehicles (Phase 2 `SYS-02`).

## 4. Mandatory Author-Side Look-Alike Review (Godot 4.3 OpenGL3)

Rendered directly from `/tmp/wt_map46` in Godot `4.3.stable.official.77dcf97d8` via `xvfb-run` + `--rendering-driver opengl3` (`cbd_frontages_godot43_review.png`, 1920×1080 2×2 contact sheet):

| Block / Landmark | Viewpoints Checked | Observed Result & Corrections Made | Verdict |
|---|---|---|---|
| **First Street Mall Hero Canopy (`first_street_mall_canopy.glb`)** | Daylight eye-level (`y=1.75 m`), dusk eye-level (`y=1.75 m`), daylight elevated overview | Realigned from `90°` to `+14.1°` and shifted `18.4 m` east onto true First Street centerline; arched steel-and-glass silhouette and "FIRST STREET MALL" sign read cleanly in both daylight and dusk | **PASS** |
| **First Street Mall Promenade & Flanking Colonnade Arcades** | Daylight & dusk eye-level (`y=1.75 m`), elevated overview | Initial render showed overly bright pastel terracotta pavers and occluded dusk shopfront glow; deepened ACES paving/stucco albedos, switched shop glazing to alpha-blended dark bronze so warm interior glow reads at dusk, and broke up tree canopies into 18 varied organic clusters | **PASS** |
| **Africa Unity Square Fountain & Perimeter (`africa_unity_square_fountain.glb`)** | Daylight 3/4 view (`y=5.5 m`) | 35×35 m fountain plinth, tiered water basin, organic trees, 4 corner streetlamps, perimeter bollards, and cardinal teak benches grounded cleanly with walkable apron | **PASS** |
| **Samora Machel Ave / Northern Avenues Seam (`cbd_frontages.json` 926 OSM buildings)** | Headless import + world-space bounds & seam audit | Seam planters, bollards, and 6 corridor streetlamps anchored in true `HarareGeo` space; individual bespoke shopfront facades north of Samora Machel Ave and deduplication of the 84 overlapping `MAP-45` cells await `MAP-40` cell ledger freeze and `MAP-42` streaming integration | **HOLD** (awaiting `MAP-40`/`MAP-42` cell freeze & `MAP-56` OSM intake) |
| **Enterable Shop Interiors (`First Street Mall`, `OK First Street`, `Parliament of Zimbabwe`, `Harare Gardens Pavilion`)** | `cbd_frontages.tscn` export verification | Existing entrance claims preserved verbatim; 0 runtime doorways matched in northern `cbd_frontages.json` extract (known pre-existing issue tracked under `MAP-28` / `#41`) | **HOLD** (`MAP-28` / `#41`) |

## 5. Verification Receipt

- **Godot Version:** `4.3.stable.official.77dcf97d8`
- `--headless --path /tmp/wt_map46 --import`: **Exit 0, 0 errors**
- `--headless --path /tmp/wt_map46 res://tests/core_tests.tscn`: **42 checks, 0 failures**
- `xvfb-run` + `--rendering-driver opengl3` review capture: `/tmp/out_map46/cbd_frontages_godot43_review.png` (`1920x1080`, daylight + dusk eye-level, overview, Africa Unity Square 3/4 view)

# MAP-50 — Ridgeway District Manifest & Author Look-Alike Review

- **Task / Owner:** `MAP-50` (`gemini-ridgeway`, branch `agent/gemini-ridgeway/MAP-50`)
- **Baseline:** `origin/main` (`1b2d3ebe2fdf7b4a88041853978802386a708c6b`)
- **Zone Scene:** `scenes/zones/ridgeway/ridgeway.tscn` (entrance claims unchanged; owned by `MAP-28` / `MAP-34` / issue `#41`)
- **Dressing Script:** `scenes/zones/ridgeway/ridgeway_dressing.gd`
- **OSM Extract:** `data/osm/ridgeway.json` (OpenStreetMap ODbL; real Overpass extract, 29 roads, 61 buildings)
- **Godot 4.3 Review Contact Sheet:** `/tmp/out_map50/ridgeway_godot43_review.png`

---

## 1. HarareGeo Bounds & 200 m Cell Coverage Accounting

World origin contract (`MAP_CONTRACT.md`): `(-17.8292, 31.0522)` (Samora Machel Ave × Julius Nyerere Way), `+X` east, `-Z` north, `+Y` up, ground `y = 0.0`, asphalt `y = 0.02`.

| Metric | Value |
|---|---|
| Declared WGS-84 Bbox | `lat [-17.8044, -17.7939]`, `lon [31.1035, 31.1090]` |
| Declared `HarareGeo` Envelope | `X [5436.45, 6019.31]` (`582.86 m` E–W), `Z [-3903.26, -2742.24]` (`1161.03 m` N–S) |
| Declared Area | `0.68 km²` |
| ZoneRoot Centre (`zone_center_world`) | `(-17.79915, 31.10625)` → `HarareGeo (5727.88, 0.0, -3322.75)` |
| Declared 200 m Streaming Cells | **28 cells** (`cx ∈ [27..30]`, `cz ∈ [-20..-14]`) |
| Runtime `ZoneBuilder` Streamed Cells | **105 cells** (includes unclipped Overpass arterial bleed across `18.44 km²`) |
| OSM Roads | **29** (1 trunk `ED Mnangagwa Road`, 1 secondary `Arcturus Road`, 3 tertiary `Ridgeway South`/`Ridgeway North`/`Montgomery Road`, 10 named residential streets, 12 service lanes, 2 paths) |
| OSM Buildings | **61** (57 inside declared bbox, 4 edge bleed; median footprint `317.2 m²`, range `25.5–817.5 m²`; 1 named: `Core Wellness Centre` at `HarareGeo (5602.8, -3789.0)`) |
| Enterable Doorways Matched | `0 / 4` declared in `ridgeway.tscn` (`enterable_names` preserved verbatim for `MAP-28` / `MAP-34` / issue `#41`) |

### 200 m Cell Status Summary (28 Declared In-Scope Cells)

- **Dressed Primary Spine Cells (10 cells: `cx ∈ [27..30]`, `cz ∈ [-19..-14]` along Ridgeway South, Boscobel Dr E, Grosvenor Rd):** Upgraded with ACES-calibrated precast durawalls, sliding steel gates, paved/gravel driveways, organic Jacaranda/Msasa verges, concrete kerbs, streetlamps, and two pure-core Blender `.glb` hero compounds.
- **Unresolved / Held Sub-Blocks (18 peripheral residential & arterial-bleed cells):** Background OSM building extrusions remain shared `ZoneBuilder` shells pending future residential plot-by-plot architectural passes and `MAP-31`/`MAP-32` terrain/road grade integration. Marked **HOLD** rather than claimed finished.
- **Zero Duplicate Ground Ownership Added:** All MAP-50 geometry is strictly inside Ridgeway's declared bbox (`X [5436.45, 6019.31]`, `Z [-3903.26, -2742.24]`).

---

## 2. Seam Coordination (`MAP-48` Highlands Park & `MAP-55` Chisipite / Glen Lorne)

| Neighbor Zone | Neighbor Bbox (`HarareGeo` m) | Boundary Relationship | Shared / Bridging Corridors & Seam Coordinates |
|---|---|---|---|
| **Highlands Park (`MAP-48`)** | `X [2946.07, 5065.54]`, `Z [-4334.50, -2344.17]` | `370.91 m` E–W gap between declared eastern edge (`lon 31.1000`) and Ridgeway western edge (`lon 31.1035`), bridged by unclipped Overpass arterials | `ED Mnangagwa Road` (enters Ridgeway NW at `X=5436, Z=-3899`), `Grosvenor Road` (`X=5436, Z=-3420` to junction `5628.2, -3577.4`), `Boscobel Drive East` (`X=5436, Z=-3315`), `Bayswater Road` (`X=5436, Z=-3120`), `Arcturus Road` (southern arterial seam `X=5436, Z=-3360`) |
| **Chisipite / Glen Lorne (`MAP-55`)** | `X [4535.67, 12271.75]`, `Z [-8536.31, -2675.89]` | **100% synthetic-stub containment** (`0.681 km²` overlap documented in `MAP39_HARARE_COVERAGE_AUDIT.md`) | Ridgeway retains authoritative real-OSM ownership inside `X [5436.45, 6019.31], Z [-3903.26, -2742.24]`. Eastern residential feeders crossing `X=6019.31`: `Newton Spicer Drive` (`Z=-3236..-4039`), `Kent Road` (`Z=-2650..-4264`), `Summerfield Close`, `Queens Close`, `Uplands Close`. `MAP-55` must clip/exclude Ridgeway's declared bbox when replacing its synthetic stub. |

---

## 3. Pure-Core Godot 4.3 Hero GLB Inventory

Both assets were sourced from `/tmp/opt_north_godot43/ridgeway/`, validated with `tools/validate_glb_godot43.py` (`ok: true`, `extensionsRequired: []`, `extensionsUsed: []`), and placed via `_to_zone_local()` (fixing the pre-existing `ZoneRoot` double-offset bug where `ridgeway_dressing.gd` previously spawned landmarks 6.6 km away).

| Asset | Local AABB (m) | Verts / Mats / Imgs | Placement (`lat, lon` → `HarareGeo`) | Clearance Audit |
|---|---|---|---|---|
| `ridgeway_north_estate_villa.glb` | `32.4 × 10.72 × 28.4` (`min_y = -0.24`) | 28,282 / 18 / 54 | `-17.798182, 31.106460` → `(5750.1, 0.0, -3429.8)`, `yaw = 119.7°` | `28.0 m` east of Ridgeway South; `50.9 m` clear of nearest OSM building (`b[21]`). Grounded granite plinth + paved driveway flush to kerb. |
| `ridgeway_corner_veranda.glb` | `29.12 × 7.89 × 22.42` (`min_y = -0.24`) | 24,049 / 17 / 51 | `-17.799749, 31.106780` → `(5784.0, 0.0, -3256.5)`, `yaw = -60.3°` | `28.0 m` west of Ridgeway South; `57.2 m` clear of nearest OSM building (`b[22]`). Grounded granite plinth + ochre gravel driveway flush to kerb. |

---

## 4. Mandatory Author-Side Look-Alike Review (Godot 4.3 Real Renders)

Captured in Godot `4.3.stable.official.77dcf97d8` via `xvfb-run` + `--rendering-driver opengl3` (`960×540` per panel, stitched to `/tmp/out_map50/ridgeway_godot43_review.png`) against Harare residential Highlands/Ridgeway references (`docs/HARARE_REFERENCE_GUIDE.md`: precast concrete durawalls `2.0–2.4 m` with electric-fence wire tops, dark steel sliding gates, plastered piers, red-ochre/grass verges, jacaranda & flat-topped msasa canopies, terracotta-roofed low-density villas).

### Iterations Performed Before Final Sign-Off
1. **Pass 1 → REWORK:** Caught critical `ZoneRoot` double-offset bug (parent `ZoneRoot.position = center` shifted all child dressing nodes +6.6 km off-map). Fixed with `_to_zone_local(lat, lon)` subtracting `ZONE_CENTER`.
2. **Pass 2 → REWORK:** Caught 180° flipped hero compound yaw (gates opened away from Ridgeway South), overly smooth sphere-like tree crowns, and hero driveways over-extending onto tarmac. Fixed compound yaw (`119.7°` / `-60.3°`), replaced smooth spheres with harmonically displaced organic foliage `ArrayMesh` + desaturated ACES Jacaranda/Msasa tones, and clipped driveways flush to the `4.0 m` kerb edge (`y = 0.018 < ASPHALT_Y = 0.02`).
3. **Pass 3 → Final Review:** Verified in daylight eye-level (×2), low-light dusk eye-level, and elevated overview.

### Block & Landmark Verdict Table

| Block / Landmark | Viewpoint Checked | Status | Observed Result & Evidence Limits |
|---|---|---|---|
| **Ridgeway North Estate Villa Compound** (`RS[5→6]` E) | Daylight eye-level on Ridgeway South + Overview | **PASS** | Pure-core PBR terracotta-roof villa sits solidly on grounded plinth behind segmented precast durawall, plastered gate piers with lanterns, sliding steel gate, and flush paved driveway. Zero building/road overlap. |
| **Ridgeway Corner Veranda Compound** (`RS[7→8]` W) | Daylight eye-level on Ridgeway South + Overview | **PASS** | Pure-core PBR veranda sits cleanly behind sliding steel gate, precast durawall, and compacted red-ochre gravel driveway flush with kerb. Zero overlap. |
| **Ridgeway South Residential Corridor** (`RS[01..11]`) | Daylight eye-level + Low-light dusk + Overview | **PASS** | Continuous concrete kerbs, red-ochre soil & grass verges, segmented durawalls with H-posts/coping/wire tops, recessed estate gates, organic Jacaranda & Msasa canopies, and aligned galvanised streetlamps (`harare_streetlights`). Zero low-poly placeholders or static toy vehicles. |
| **Cross-Street Verges** (`Boscobel Dr E`, `Grosvenor Rd`) | Overview | **PASS (Scope)** | Matching durawalls, organic trees, and junction streetlamps inside declared bbox, framing the western approaches toward Highlands Park (`MAP-48`). |
| **Background OSM Residential Footprints (61 buildings)** | Overview | **HOLD** | Rendered by shared `ZoneBuilder` (`scripts/map/building_mass.gd`, outside MAP-50 write scope) as unclad massing shells; requires future residential building kit / per-plot art pass and `MAP-31` terrain elevation integration. |
| **Public Enterable Thresholds (`ridgeway.tscn`)** | Runtime log (`0 enterable`) | **HOLD** | Retained verbatim for `MAP-28` / `MAP-34` / issue `#41`. Only 1 OSM building in `ridgeway.json` is named (`Core Wellness Centre`); do not fabricate private residential interiors. |

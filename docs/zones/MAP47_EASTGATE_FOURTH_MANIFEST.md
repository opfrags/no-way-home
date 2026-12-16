# MAP-47 Manifest — Eastgate Centre & Fourth Street (`eastgate_fourth_st`)

- **Task / Lane:** `MAP-47` (`gemini-eastgate`, branch `agent/gemini-eastgate/MAP-47`)
- **Baseline Commit:** `1b2d3ebe2fdf7b4a88041853978802386a708c6b` (`origin/main`)
- **Scene Path:** `scenes/zones/central_harare/eastgate_fourth_st/eastgate_fourth_st.tscn`
- **Dressing Script:** `scenes/zones/central_harare/eastgate_fourth_st/eastgate_fourth_st_dressing.gd`
- **OSM Extract:** `data/osm/eastgate_fourth.json` (ODbL, real Overpass extract; partial, unclipped bleed)
- **Coordinate Contract:** `HarareGeo` (`1 unit = 1 m`, `+X = east`, `-Z = north`, `+Y = up`, origin `Samora Machel Ave x Julius Nyerere Way` at `-17.8292, 31.0522`, ground `y = 0.0`, asphalt `y = 0.02`, markings `y = 0.04`).
- **Entrance Claims:** Preserved untouched under `MAP-28` / `MAP-35` / issue `#41` (`enterable_names = ["Eastgate Shopping Centre", "Fourth Street Rank", "Roadport Bus Terminus", "Eastgate Market Arcade"]`).

---

## 1. Zone Bounds & 200 m Cell Coverage Accounting (`HarareGeo` Metres)

| Metric | Value | Notes |
|---|---|---|
| Declared OSM BBox (`[min_lat, max_lat, min_lon, max_lon]`) | `[-17.8300, -17.8230, 31.0510, 31.0580]` | Declared area `0.58 km²` (`741.8 m × 774.0 m`) |
| Declared `HarareGeo` World Extents | `X ∈ [-127.17, +614.65] m`, `Z ∈ [-685.56, +88.46] m` | `ZoneRoot` center = `(+243.74, 0.0, -298.55) m` |
| Actual Unclipped Overpass Bleed Area | `3.89 km²` (S `0.50 km`, N `0.95 km`, W `0.61 km`, E `0.39 km`) | Unclipped arterial polylines extend beyond declared bbox |
| OSM Feature Counts | `128` roads, `388` buildings (`76` named) | Zero `osm_id` fields persisted (intake tracked under `MAP-41`) |
| Runtime Streaming Cells (`200 m`) | `53` cells built by `ZoneBuilder` | Includes bleed cells outside declared `4 × 4` core grid |
| Core Declared `200 m` Cells (`X: -200..800`, `Z: -800..200`) | `16` core cells (overlap subzone inside `cbd_core`) | Final single-owner assignment gated on `MAP-40` cell ledger |
| Southern Hero Sub-Block (`Eastgate Centre` / `Robert Mugabe Rd`) | `X ∈ [+110, +210] m`, `Z ∈ [+220, +310] m` (`lat -17.8316, lon 31.0537`) | **177 m SOUTH** of `eastgate_fourth.json` `Z_max = +88.46 m`; OSM footprints reside in `cbd_core.json` |

---

## 2. Corridor, Landmark & Building Footprint Audit

### 2.1 Merged Pure-Core Hero GLBs (Verified Godot 4.3 Clean)

| Landmark | Asset Path | World Anchor (`HarareGeo`) | Grid Yaw | Measured GLB AABB (`X × Y × Z m`) | Tris / Size / Mats / Ext | Collider Mode |
|---|---|---|---:|---|---|---|
| **Eastgate Centre** | `assets/blender/central_harare/eastgate_biomimetic_centre.glb` | `(-17.8316, 31.0537)` -> `(158.96, 0.0, 265.38) m` | `14.5°` | `83.60 × 38.92 × 62.00` (`Y ∈ [-0.32, 38.60]`, `Z ∈ [-29.0, 33.0]`) | `25,946` / `3.02 MB` / `18` / `[]` | Solid building box (`83.6 × 38.9 × 62.0 m`, offset `(0, 19.45, 2.0)`) |
| **Fourth Street Kombi Rank** | `assets/blender/central_harare/fourth_street_kombi_rank.glb` | `(-17.8290, 31.0558)` -> `(381.51, 0.0, -22.11) m` | `14.5°` | `57.61 × 14.50 × 38.06` (`Y ∈ [-0.28, 14.22]`, `Z ∈ [-19.08, 18.97]`) | `26,226` / `2.91 MB` / `29` / `[]` | Walkable rank floor (`64.4 × 0.28 × 44.9 m`) + canopy roof (`y = 6.2 m`) + dispatch booth (`5.2 × 3.6 × 5.2 m`) |

### 2.2 Street Corridor Coverage (`eastgate_fourth.json` vs `cbd_core.json`)

| Corridor | Present in `eastgate_fourth.json`? | `HarareGeo` Span (`X` / `Z` m) | Bearing | Coverage Status |
|---|---|---|---|---|
| **Fourth Street / Simon Muzenda St** | Yes (`2` secondary ways) | `X ∈ [-119.9, +358.8]`, `Z ∈ [-1522.0, +381.1]` | `104.0°` | Covered; connects directly past Kombi Rank west edge |
| **Fourth St Kombi Rank Bay Lanes** | Yes (`5+` parallel `service` ways) | `X ∈ [+280.9, +381.6]`, `Z ∈ [-47.8, +13.1]` | `15.0°` | Covered; aligned parallel to hero rank shelters (`14.5°` yaw) |
| **Second Street (Sam Nujoma St)** | Yes (`1` tertiary way) | `X ∈ [-153.4, +37.3]`, `Z ∈ [-188.3, +582.1]` | `104°` | Covered (unclipped southern bleed reaches Robert Mugabe Rd) |
| **Robert Mugabe Road** | **No** (present in `cbd_core.json`, `2` secondary ways) | `X ∈ [-1423.9, +843.7]`, `Z ∈ [+80.9, +598.6]` | `14.5°` | **HOLD** — south of `eastgate_fourth.json` bbox; relies on `MAP-45` / `MAP-41` intake |
| **Nelson Mandela Ave** | Yes (`4` secondary/tertiary ways) | `X ∈ [-742.4, +654.1]`, `Z ∈ [-257.2, +94.1]` | `14.1°` | Covered; primary east-west spine south of Rank |
| **George Silundika Ave** | Yes (`1` residential way) | `X ∈ [+72.9, +833.4]`, `Z ∈ [-301.3, -13.4]` | `20.7°` | Covered; bounds north edge of Rank block |
| **Jason Moyo Ave** | Yes (`1` tertiary way, 4 lanes) | `X ∈ [-76.9, +285.5]`, `Z ∈ [+40.7, +131.4]` | `14.1°` | Covered; south-west CBD connector |
| **Fifth St & Sixth St** | Yes (`1` residential way each) | Fifth: `X ∈ [+47.3, +575.0]`, `Z ∈ [-1576.7, +247.3]` | `106.1°` | Covered; Roadport & eastern seam approach |
| **Samora Machel Ave** | Yes (`9` trunk ways) | `X ∈ [-191.3, +969.8]`, `Z ∈ [-614.7, -314.4]` | `14.5°` | Covered; northern arterial spine into Eastlea |

### 2.3 Key Named Footprints & Missing OSM Landmarks

- **Present in `eastgate_fourth.json` (`388` total, `76` named):** `Roadport` (`bus_station`, center `(511.0, 109.0)`, `42.8 × 47.2 m`), `Old Mutual Centre` `(138.0, 21.3)`, `Standard Chartered Bank` `(232.5, 12.1)`, `Runhare House` `(148.0, -224.5)`, `Holiday Inn Hotel` `(402.7, -378.6)`, `Cresta Oasis Hotel` `(471.6, -257.6)`, `Kaguvi Building` `(194.5, -614.8)`, `Harare Civil Court` `(68.5, -343.6)`, `Parliament of Zimbabwe` `(-2.0, -129.2)`.
- **Missing from `eastgate_fourth.json` (reside in `cbd_core.json` south of `Z = +88.46 m`):**
  - `Eastgate Shopping Mall` (OSM center `(54.6, 248.5)`, `133.3 × 54.6 m`)
  - `Eastgate Market` (OSM center `(127.8, 313.5)`, `180.9 × 110.8 m`)
  - `OK Supermarket` (OSM center `(175.9, 227.5)`, `54.4 × 43.3 m`)
- **Local Footprint Overlap Flagged:** An unnamed OSM blockout footprint at `(404.0, -20.2)` (`20.4 × 12.6 m`, `22.6 m` from Rank anchor) slightly clips the NE corner of `FourthStreetKombiRank`'s raised sidewalk apron. Flagged for `ZoneBuilder` massing-exclusion when `MAP-42` integrates shared cell ownership.

---

## 3. Seam Coordinates with Neighboring Zones

| Neighbor Zone | Task ID | Shared Seam Coordinates (`HarareGeo` Metres) | Connecting Corridors | Current State & Required Handoff |
|---|---|---|---|---|
| **Central Harare CBD Core** | `MAP-45` | `100%` bbox overlap: `eastgate_fourth` (`X ∈ [-127.17, 614.65]`, `Z ∈ [-685.56, 88.46]`) lies completely inside `cbd_core` (`X ∈ [-763.01, 614.65]`, `Z ∈ [-796.13, 530.76]`). Eastgate hero `(158.96, 265.38)` sits inside `cbd_core` south of `eastgate_fourth`'s `Z_max`. | Robert Mugabe Rd, Jason Moyo Ave, Nelson Mandela Ave, George Silundika Ave, Samora Machel Ave, Second St (Sam Nujoma), Fourth St (Simon Muzenda) | **HOLD (`MAP-40`/`MAP-42`)** — single-owner 200 m cell split required to prevent duplicate road/building rendering & z-fighting when streamed simultaneously. |
| **Eastlea / Milton Park** | `MAP-56` | Eastern seam at `lon = 31.058` (`X = +614.65 m`, `Z ∈ [-685.56, +350.0]`). Note `eastlea_milton_park.json` is currently a synthetic stub (`6` roads, `6` buildings) whose declared bbox (`X ∈ [-2564.56, 3793.86]`, `Z ∈ [-3007.61, 641.33]`) swallows 100% of `eastgate_fourth`. | Samora Machel Ave (`Z ≈ -450..-314`), Kwame Nkrumah Ave (`Z ≈ -220`), George Silundika Ave (`Z ≈ -130`), Nelson Mandela Ave (`Z ≈ -30`), Robert Mugabe Rd (`Z ≈ +160`) | **HOLD (`MAP-56`/`MAP-40`)** — `eastlea_milton_park` stub must be replaced with clipped real OSM extract carved around `X = +614.65 m`. |
| **Mbare / Musika** | `MAP-49` | Southern approach gap: `eastgate_fourth` ends at `Z = +88.46 m` (Eastgate hero at `Z = +265.38 m`); `cbd_core` ends at `Z = +530.76 m`; `mbare` starts at `lat = -17.852` (`Z = +2521.09 m`, `X ∈ [-2352.62, -763.01]`). | Fourth St / Simon Muzenda St -> Seke Rd / Charter Rd / Cripps Rd (~`2.0 km` corridor gap through southern CBD & Arcadia/Graniteside) | **HOLD (`MAP-40`/`MAP-70`)** — intermediate cells (`Z ∈ [+530.76, +2521.09]`) require Arcadia (`MAP-70`) & `MAP-40` cell ownership before seamless Mbare traversal. |

---

## 4. Street-Level Realism Upgrades Implemented (`eastgate_fourth_st_dressing.gd`)

1. **Critical Coordinate-Frame Bug Fixed (`_align_to_world_origin`):** `ZoneBuilder.build_into()` sets `ZoneRoot.position = center` (`(243.74, 0, -298.55)`), so the prior `MAP-04` dressing script double-offset every landmark and streetlight by `+243.74 m` east and `-298.55 m` north (dropping Eastgate Centre directly onto Fourth Street Rank!). Connecting `zone_built` + deferred origin compensation (`position = -parent.position`) locks `EastgateFourthStDressing` to world `(0, 0, 0)`, placing all landmarks, aprons, crossings, and streetlamps at their exact `HarareGeo.to_world()` coordinates.
2. **Harare CBD Grid Alignment (`yaw_deg = 14.5°`):** Both hero landmarks, aprons, and crossings now match the measured `14.1°–15.0°` Harare CBD avenue bearing (aligning the three kombi rank canopies dead-parallel with the OSM `kind=service` rank bays).
3. **ACES-Calibrated Harare Street Surfaces & Grounded Bases:** Sub-grade stone foundation plinths (`y = -0.51..+0.11 m`), weathered asphalt service aprons (`y = 0.018 m`), raised concrete sidewalks (`y = 0.14 m`), continuous granite east/west curbs, alternating weathered yellow/charcoal Harare no-parking curb blocks along north/south frontages, and yellow edge lines (`y = 0.042 m`).
4. **Pedestrian Crossings & Street Furniture:** 5 weathered thermoplastic zebra crossings with flanking stop bars (`Eastgate North`, `Eastgate West`, `Fourth St Rank West`, `Fourth St Rank South`, `Roadport / Fifth St`), galvanized pedestrian channelizing guardrails & blue bay route stanchions at Fourth Street Rank, and yellow-banded dark steel bollards along Eastgate's drop-off apron.
5. **Daylight & Low-Light Illumination (`"harare_streetlights"` group):** 9 under-canopy bay fixtures at Fourth Street Kombi Rank (`3 × 3` grid at `y = 5.35 m`), 10 warm colonnade arcade uplights at Eastgate Centre (`y = 4.2 m`), and 14 multi-part galvanized single/double-arm Harare CBD streetlamps (`8.0 m` poles with concrete footing plinths, inspection collars, brackets, hoods, and warm sodium/LED diffusers).
6. **Hard Realism Rules Enforced:** Zero static low-poly/toy vehicles; zero faceted cylinder/pyramid trees; accurate measured GLB colliders (walkable rank apron + elevated roof + dispatch booth at Fourth Street; full `83.6 × 38.9 × 62.0 m` solid collider at Eastgate).

---

## 5. Mandatory Author-Side Look-Alike Review (Real Godot 4.3 OpenGL3)

- **Review Artifact:** `/tmp/out_map47/eastgate_fourth_godot43_review.png` (6 real Godot `4.3.stable.official.77dcf97d8` OpenGL3/Mesa frames at `1280×720` stitched into a `1636×1544` review sheet: daylight eye-level `y = 1.7 m`, low-light/dusk eye-level `y = 1.7 m`, and daylight overview for both Eastgate Centre and Fourth Street Kombi Rank).
- **Reference Basis:** Public Harare architectural & street references (Eastgate Centre terracotta passive-cooling chimneys, glass atrium & Robert Mugabe Rd frontage; Fourth Street / Simon Muzenda St Kombi Rank multi-bay steel truss shelters, high-mast lighting & channelized pedestrian boarding).

| Landmark / Block | Status | Observed Match & Corrections Made | Remaining Blocker / Evidence Gap |
|---|---|---|---|
| **Eastgate Biomimetic Centre (`eastgate_biomimetic_centre.glb` + apron/street)** | **PASS** (Hero & immediate street apron) | Terracotta masonry, diagonal external bracing, rooftop chimneys, glass atrium, arcade uplights, yellow/charcoal curbs, bollards, zebra crossings, and streetlamps all grounded cleanly in daylight and dusk with zero ACES blow-out. Double-offset bug fixed and verified in re-render. | Surrounding Robert Mugabe Rd & Eastgate Market OSM blocks sit in `cbd_core.json` (south of `eastgate_fourth.json` `Z_max = +88.46 m`); full block context awaits `MAP-40`/`MAP-41`/`MAP-45` integration. |
| **Fourth Street Kombi Rank (`fourth_street_kombi_rank.glb` + shelter lighting/bays)** | **PASS** (Hero & bay alignment; minor OSM clip flagged) | Three color-coded steel truss bay shelters, high-mast towers, organic Jacaranda trees, vendor kiosks, under-canopy dusk lighting, guardrails, curbs, zebra crossings, and zero toy vehicles align dead-parallel (`14.5°`) with OSM rank service lanes. | Unnamed OSM blockout building at `(404.0, -20.2)` slightly clips NE sidewalk apron; requires `ZoneBuilder` massing-exclusion in `MAP-42`. |
| **Eastgate Market & Robert Mugabe Rd South Block** | **HOLD** | Audited in `cbd_core.json` (`Eastgate Market` at `(127.8, 313.5)`, `180.9 × 110.8 m`; `Robert Mugabe Rd` `Z ∈ [80.9, 598.6]`). Not present in `eastgate_fourth.json`. | Requires `MAP-40` cell assignment + `MAP-41` clipped OSM intake + dedicated Eastgate Market architectural art pass before sign-off. |
| **Surrounding OSM Blockout Cells (53 cells, 388 buildings)** | **HOLD** | Extruded OSM massing and road ribbons render cleanly with zero holes and pass player street spawn + walk tests. | Generic extruded OSM massing blocks are temporary blockout shells per `HARARE_WHOLE_MAP_BUILD_BOARD.md`; bespoke facades/roofs for surrounding CBD blocks and `Roadport` remain for subsequent art/building passes. |
| **Public Enterable Doorways (4 declared)** | **HOLD (`MAP-28` / `#41`)** | Existing `enterable_names` preserved untouched per contract (`0/4` matched in `eastgate_fourth.json`, where Roadport is named `"Roadport"` rather than `"Roadport Bus Terminus"`). | Owned by `MAP-28` / `MAP-35` (issue `#41`); intentionally untouched. |

---

## 6. Real Godot 4.3 Verification Receipt

- **Engine:** `Godot Engine v4.3.stable.official.77dcf97d8`
- `Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/wt_map47 --import` -> **Exit 0, 0 errors**
- `Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/wt_map47 res://tests/core_tests.tscn` -> **42 checks, 0 failures** (Exit 0)
- `Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/wt_map47 res://tests/zone_smoke_tests.tscn` -> **539 checks, 8 failures** (zero regressions; Eastgate passes geometry, cells, OSM data, street stand, and `6.2 m` walk; all 8 failures are pre-existing `MAP-28` entrance checks)
- `xvfb-run` + `--rendering-driver opengl3 --windowed --resolution 1280x720` -> **6/6 daylight & dusk frames rendered** and stitched to `/tmp/out_map47/eastgate_fourth_godot43_review.png` (Exit 0)

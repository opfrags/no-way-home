# MAP-44 — Borrowdale / Sam Levy's Village Zone Manifest & Author-Side Look-Alike Review

- **Task:** `MAP-44` (`gemini-borrowdale`, branch `agent/gemini-borrowdale/MAP-44`)
- **Baseline `origin/main` SHA:** `1b2d3ebe2fdf7b4a88041853978802386a708c6b`
- **Date (UTC):** `2026-12-16`
- **Scene:** `scenes/zones/borrowdale/borrowdale.tscn` + `scenes/zones/borrowdale/borrowdale_dressing.gd`
- **OSM Extract:** `data/osm/borrowdale.json` (`OpenStreetMap (ODbL) via Overpass`, fetched `2026-12-15`)
- **Entrance Claims:** Existing `MAP-28` / GitHub issue `#41` and `MAP-34` (`entry_east`) entrance claims preserved untouched (`enterable_names` unchanged in `borrowdale.tscn`; `0` named OSM building footprints currently present in `data/osm/borrowdale.json`).
- **Hero GLBs:** Tested locally with the rebuilt Borrowdale PBR GLBs (`sam_levys_clock_tower.glb`, `borrowdale_racecourse_grandstand.glb` from `/tmp/opt_north_godot43/borrowdale/`). Binary GLBs are **not duplicated** in this zone manifest or committed in this zone lane (owned by PR #44).

---

## 1. `HarareGeo` Bounds, Cell Coverage & Feature Audit

World origin: **Samora Machel Ave × Julius Nyerere Way, Harare CBD (`-17.8292°`, `31.0522°`)** (`1 unit = 1 m`, `+X = east`, `-Z = north`, `+Y = up`, `M_PER_DEG_LAT = 110574.0`, `m_per_deg_lon = 105975.77 m/deg`).

| Metric | Value | Notes |
|---|---:|---|
| Declared BBox (`[S, N, W, E]`) | `[-17.766, -17.753, 31.084, 31.097]` | `1.99 km²` (`1377.66 m E–W × 1437.46 m N–S`) |
| `HarareGeo` BBox X (East) | `[3369.96, 4747.62] m` | 200 m cell columns `X = [16 .. 23]` (8 cols) |
| `HarareGeo` BBox Z (North) | `[-8425.74, -6988.28] m` | 200 m cell rows `Z = [-43 .. -35]` (9 rows) |
| Declared 200 m Cells | `72` cells | Runtime builds `151` cells due to unclipped Overpass way bleed |
| Actual Geometry Extent (X, Z) | `X: [2823.80, 8124.01] m`, `Z: [-17586.53, -6598.89] m` | `58.67 km²` envelope; `19` ways extend `>50 m` beyond bbox (notably `Liberation Legacy Way` 9.22 km north) — flagged for `MAP-41`/`MAP-42` intake clipping |
| Roads (`data/osm/borrowdale.json`) | `152` ways | `98` service, `38` residential, `7` pedestrian, `3` secondary (`Liberation Legacy Way`), `2` secondary_link, `2` tertiary (`Dornie Rd`, `Piers Rd`), `2` track |
| Buildings (`data/osm/borrowdale.json`) | `112` footprints | All tagged `kind: "yes"`, `0` named buildings, `0` persisted `osm_id`s; span `X: [3455.43, 4202.19] m`, `Z: [-7986.76, -7356.24] m` |
| Water / Park Polygons | `0` in extract | **HOLD (`MAP-41` intake):** No OSM water/park/turf polygons (e.g., Borrowdale Park Racecourse inner oval turf, Borrowdale Brook stream corridor) are serialized in `data/osm/borrowdale.json`. Racecourse verge turf strip is dressed locally in `borrowdale_dressing.gd`; full oval/brook topology awaits `MAP-41`. |
| Terrain Relief | Flat `y = 0` datum | **HOLD (`MAP-29`/`MAP-41`):** Borrowdale sits on undulating northern Harare Highveld terrain; awaiting shared source-based terrain integration (`MAP-29`). |

---

## 2. Seam Coordination Coordinates (`HarareGeo` Metres)

All seam crossings below are derived directly from `data/osm/borrowdale.json` ways intersecting the declared bbox edges (`S = -17.766`, `N = -17.753`, `W = 31.084`, `E = 31.097`).

### 2.1 West & South Seams — **Vainona / Pomona / Groombridge (`MAP-64`)**
*Note: `data/osm/vainona_pomona.json` is currently a synthetic stub (`6` roads, `6` buildings) whose declared bbox `[-17.775, -17.715, 31.028, 31.095]` overlaps `84.7%` of `borrowdale.json`. `MAP-40` cell ledger freezes ownership; Borrowdale coordinates these verified real-OSM crossings:*

| Crossing Road | Class | Edge | Lat, Lon | `HarareGeo` (X, Z) m |
|---|---|---|---|---|
| **Liberation Legacy Way (Borrowdale Rd)** | `secondary` | South (`-17.766`) | `-17.76600, 31.08735` | `(3725.0, -6988.3)` |
| **Kingsmead Road West** | `residential` | South (`-17.766`) | `-17.76600, 31.09187` | `(4204.0, -6988.3)` |
| **Balmoral Road** | `residential` | South / West | `-17.76600, 31.08425` | `(3396.5, -6988.3)` |
| **Dornie Road** | `tertiary` | West (`31.084`) | `-17.76263, 31.08400` | `(3370.0, -7360.9)` |
| **Edinburgh Road** | `residential` | West (`31.084`) | `-17.76178, 31.08400` | `(3370.0, -7454.9)` |
| **Fernlegh Road** | `residential` | West (`31.084`) | `-17.75989, 31.08400` | `(3370.0, -7663.9)` |
| **Garth Road** | `residential` | West (`31.084`) | `-17.75797, 31.08400` | `(3370.0, -7876.2)` |
| **Hawick Road** | `residential` | West (`31.084`) | `-17.75601, 31.08400` | `(3370.0, -8092.9)` |
| **Inverary Road** | `residential` | West (`31.084`) | `-17.75407, 31.08400` | `(3370.0, -8307.4)` |

### 2.2 East Seam — **Greystone Park (`MAP-68`)**
| Crossing Road | Class | Edge | Lat, Lon | `HarareGeo` (X, Z) m |
|---|---|---|---|---|
| **Piers Road** | `tertiary` | East (`31.097`) | `-17.75608, 31.09700` | `(4747.6, -8085.2)` |
| **Fairfield Close** | `residential` | East (`31.097`) | `-17.75597, 31.09700` | `(4747.6, -8097.3)` |
| **Kingsmead Road East** | `residential` | East (`31.097`) | `-17.76172, 31.09700` | `(4747.6, -7461.5)` |
| **Kerfield Lane** | `residential` | South-East | `-17.76600, 31.09641` | `(4685.1, -6988.3)` |

### 2.3 North Seam — **Borrowdale Brooke (`MAP-67`)**
| Crossing Road | Class | Edge | Lat, Lon | `HarareGeo` (X, Z) m |
|---|---|---|---|---|
| **Liberation Legacy Way (Borrowdale Rd)** | `secondary` | North (`-17.753`) | `-17.75300, 31.09142` | `(4156.0, -8425.7)` |
| **Campbell Avenue** | `residential` | North (`-17.753`) | `-17.75300, 31.08510` | `(3486.5, -8425.7)` |
| **Portmarnock Way** | `residential` | North (`-17.753`) | `-17.75300, 31.08713` | `(3701.7, -8425.7)` |
| **Dungarvan West Road** | `residential` | North (`-17.753`) | `-17.75300, 31.09156` | `(4171.1, -8425.7)` |
| **Grasmere Lane** | `residential` | North (`-17.753`) | `-17.75300, 31.09315` | `(4339.6, -8425.7)` |

---

## 3. Upgrades Implemented in `scenes/zones/borrowdale/borrowdale_dressing.gd`

1. **Critical World-Origin Double-Offset Bug Fixed:** `ZoneBuilder.build_into()` moves the parent `ZoneRoot` (`Borrowdale`) to `zone_center_world(data)` (`~(4058.8, 0, -7707.0)`). Previously, `BorrowdaleDressing` placed children using `HarareGeo.to_world(...)` in local space, doubling the offset (`~(8011, 0, -15303)` — 8+ km outside Borrowdale!). Setting `top_level = true` and `position = Vector3.ZERO` in `_ready()` anchors all Borrowdale landmarks, courtyards, and streetlights to their exact `HarareGeo` world coordinates.
2. **Hero Landmark Grounding & Orientation:**
   - **Sam Levy's Village Clock Tower** (`sam_levys_clock_tower.glb`): Positioned cleanly at `(-17.76022, 31.08968)` -> `(3971.9, 0.0, -7627.4)`, `yaw_deg = 180.0` so the iconic red-brick Clock Tower & arched arcade face directly into the open northern courtyard plaza with **zero overlap** against any OSM building footprint; seated on a `44 × 36 m` ACES-calibrated sandstone plinth with granite header kerbs and accurate `35.4 × 12.3 × 29.0 m` collision volume.
   - **Borrowdale Park Racecourse Grandstand** (`borrowdale_racecourse_grandstand.glb`): Grounded at `(-17.758, 31.0935)` -> `(4376.7, 0.0, -7872.9)`, `yaw_deg = 15.0` on an `86 × 54 m` weathered-concrete concourse plinth with accurate `78.0 × 30.9 × 46.5 m` collider, iconic white Borrowdale Park running rail (`96 m`), turf track verge, and dusk floodlight group hooks.
3. **Sam Levy's Village Courtyard & Verge Detailing:** Sandstone/terracotta paved promenade, raised terracotta masonry planters with trimmed hedges and subtle bougainvillea blossoms, slatted Zimbabwean teak & cast-iron benches, twin timber-and-canvas cafe pergolas, Village Directory kiosk, cast-iron heritage bollard lights, warm architectural facade uplights, and smooth multi-lobe organic shade trees (zero faceted cylinder trees, zero static toy vehicles).
4. **Liberation Legacy Way (Borrowdale Rd) Arterial Furniture:** `13` arterial cobra-head streetlights snapped to actual OSM `Liberation Legacy Way` centerline nodes with `±8.5 m` verge offsets + `5` Village/Piers Rd approach lights (all registered in `"harare_streetlights"` for `HarareDayNightCycle`), dressed-stone/precast Borrowdale estate walls, blue-and-white Harare street-name signposts, and a covered commuter shelter near the Village entrance.

---

## 4. Mandatory Author-Side Look-Alike Review (Godot 4.3 OpenGL3)

**Evidence Artifact:** `/tmp/out_map44/borrowdale_godot43_review.png` (rendered in `Godot v4.3.stable.official.77dcf97d8`, `--rendering-driver opengl3`, `HarareWorldEnvironment` ACES Filmic tonemapping, daylight `10:15–10:45` & dusk `18:07` CAT).

### Public References Cited
- **Ref 1:** Sam Levy's Village Official Site — *"Sam Levy's Village, established in 1990, open-air shopping, dining and entertainment destination, Borrowdale Road, Harare"* (`https://www.samlevysvillage.com/`, accessed `2026-12-16`).
- **Ref 2:** The Herald / Zimbabwe Situation — *"Sam Levy's Village undergoes extensive renovations"* (`https://www.zimbabwesituation.com/news/sam-levys-village-undergoes-extensive-renovations/`, published `2026-04-27`, accessed `2026-12-16`).
- **Ref 3:** ZimRacing — *"Racing at Borrowdale Park in Harare – Zimbabwe"* (`https://zimracing.com/author/zimracing/page/47/`, published `2020-03-31`, accessed `2026-12-16`).
- **Ref 4:** OpenStreetMap / GeoView Zimbabwe — *"Liberation Legacy Way (old_name: Borrowdale Road), secondary highway, Harare"* (`https://zw.geoview.info/liberation_legacy_way,398932121w`, OSM timestamp `2024-08-07`, accessed `2026-12-16`).
- **Ref 5:** Repo Visual Standard — `docs/HARARE_REFERENCE_GUIDE.md` (Borrowdale low-rise mall courtyards, red-tile/slate roofs, stone entrance walls, bougainvillea & palm accents, ACES Filmic highveld lighting).

### Feature-by-Feature Verdict

| Feature | Reference(s) | Author-Side Observation (Godot 4.3 Render) | Rework Performed Before Final Pass | Status |
|---|---|---|---|---|
| **Sam Levy's Village Clock Tower & Arcade** | Ref 1, Ref 2, Ref 5 | Rebuilt PBR red-brick arcade, circular clock face, white pilasters, ground-floor arches, and slate roof sit flush on the sandstone/granite plinth facing the open plaza; warm dusk uplights cleanly graze the brickwork. | Fixed `ZoneRoot` 2× world-offset bug (`top_level = true`); rotated `yaw_deg` from `0°` to `180°` after initial render exposed the rear facade; shifted `(-17.76022, 31.08968)` for zero OSM building overlap. | **PASS** |
| **Sam Levy's Village Courtyard, Pergolas & Foliage** | Ref 1, Ref 5 | Sandstone/terracotta promenade, teak benches, cafe pergolas, directory kiosk, heritage bollards, and organic multi-lobe shade trees read cleanly in both daylight and dusk with zero toy vehicles and zero faceted cylinder trees. | Lowered ACES paver/canvas albedos (`0.56 -> 0.36` sandstone) to eliminate midday highlight blow-out; replaced oversized planter spheres with trimmed hedge bases + fine bougainvillea clusters. | **PASS** |
| **Borrowdale Park Racecourse Grandstand & Rail** | Ref 3, Ref 5 | Rebuilt PBR grandstand with twin floodlight towers, cantilevered truss canopy, tiered green seating, concrete concourse, white running rail, and green turf verge reads accurately at eye level. | Grounded on `86 × 54 m` weathered-concrete plinth with `96 m` white running rail and turf verge; updated collider to exact `78.0 × 30.9 × 46.5 m` GLB bounds. | **PASS** |
| **Liberation Legacy Way Arterial Streetlights & Furniture** | Ref 4, Ref 5 | `13` arterial cobra-head streetlights follow true OSM road curvature on `±8.5 m` verges with dressed-stone perimeter walls, street signs, and commuter shelter; dusk toggle integrates with `HarareDayNightCycle`. | Replaced 4 off-road placeholder streetlight coords from `main` with 18 road-aligned arterial & approach lights. | **PASS** |
| **Surrounding OSM Retail/Suburban Massing Shells** | Ref 1, Ref 5 | Generic untextured `ZoneBuilder` massing blocks surround Sam Levy's courtyard in Shot 4 overview; functional as road-aligned block footprints, not bespoke retail storefronts. | Retained untouched per shared `scripts/map/` lock. | **HOLD** *(awaits `MAP-41` OSM named building intake + bespoke frontage pass)* |
| **Public Building Entrances (`enterable_names`)** | Ref 1, Ref 3 | `data/osm/borrowdale.json` has `0` named building polygons; `zone_smoke_tests.tscn` fails only on the known Borrowdale enterables check. | Preserved existing `MAP-28` / `#41` / `MAP-34` ownership untouched. | **HOLD** *(owned by `MAP-28` / `#41` / `MAP-34`)* |
| **Racecourse Full Track Oval, Brook & Terrain Relief** | Ref 3 | Flat `y = 0` datum; no OSM water/park polygons in `borrowdale.json`. | Added local grandstand turf verge strip; full oval & relief deferred to shared intake. | **HOLD** *(awaits `MAP-29` terrain & `MAP-41` water/park intake)* |

---

## 5. Godot 4.3 Verification Receipt

- **Engine:** `Godot Engine v4.3.stable.official.77dcf97d8`
- **`--headless --path . --import`:** `exit 0`, `0` script/parse/import errors.
- **`tests/core_tests.tscn`:** `exit 0`, **`42 checks, 0 failures`**.
- **OpenGL3 Render Pass (`xvfb-run` + `--rendering-driver opengl3`):** `exit 0`, `4/4` frames rendered (`1280×720`) and composited into `/tmp/out_map44/borrowdale_godot43_review.png`.

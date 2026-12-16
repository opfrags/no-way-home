# MAP-39: Independent Real-Harare OSM Coverage & District Extent Audit

- **Lane:** `MAP-39` (Phase 1 Verification — Independent Real-Harare Coverage Audit)
- **Repository / Baseline:** `opfrags/no-way-home` @ `main` (`5ae9e12697d0c1d7a91c3de8caa86e1bc91e2a3d`)
- **Audit Branch:** `agent/gemini-gis/MAP-39`
- **Audit Date (UTC):** `2026-12-16`
- **Machine-Readable Matrix:** [`data/audit/map39_harare_coverage_matrix.json`](../data/audit/map39_harare_coverage_matrix.json)
- **Privacy & Safety Gate:** Strictly district-level bounding boxes, aggregate road/building counts, public municipal centroids, and public OpenStreetMap (`relation`/`way`) reference IDs. **Zero private or sensitive entrance coordinates are published.**

## 1. Executive Summary & Headline Findings

An independent geometric and provenance audit of all **22** `data/osm/*.json` files on `main` reveals a sharp two-tier split between real OpenStreetMap (Overpass ODbL) extracts and hand-authored synthetic skeletal stubs:

| Metric | Real OSM Overpass Extracts (8 files) | Synthetic Skeletal Stubs (14 files) | Combined Total (22 files) |
|---|---:|---:|---:|
| District JSON files | 8 | 14 | 22 |
| Road segments | 1,485 (94.5%) | 86 (5.5%) | 1,571 |
| Building footprints | 7,043 (98.8%) | 85 (1.2%) | 7,128 |
| Gross declared bbox area | 18.48 km² | 560.15 km² | 578.64 km² |
| Net union declared area | **17.29 km²** | **515.05 km²** | **522.15 km²** |
| Mean road density | 80.36 roads/km² | 0.15 roads/km² | 2.72 roads/km² |
| Mean building density | 381.11 bldgs/km² | 0.15 bldgs/km² | 12.32 bldgs/km² |
| Persisted `osm_id`s in JSON | 0 / 8 | 0 / 14 | **0 / 22** |
| Files with unclipped geometry bleed | **8 / 8** | 0 / 14 | 8 / 22 |

### Critical Gaps Identified
1. **Only 17.29 km² of real OSM geometry exists** across Greater Harare's ~960 km² metropolitan footprint (~1.8% real-OSM coverage). The 14 Greater Harare ring files (`avondale_mount_pleasant` through `waterfalls_airport_road`) declare 515.05 km² net area but contain only **6–7 hand-authored roads and 6–7 placeholder buildings each** (no `source` or `fetched` metadata).
2. **Zero OSM IDs are persisted in any `data/osm/*.json` file.** All road objects contain only `['kind', 'lanes', 'name', 'pts']` and all building objects contain only `['kind', 'levels', 'name', 'pts']`. Without `osm_id`, incremental Overpass refreshes, cross-zone way deduplication, and ODbL feature provenance cannot be automated.
3. **Unclipped Overpass geometry bleed in all 8 real extracts.** Because Overpass returned complete ways intersecting each query box, `westgate.json` (declared 4.72 km²) bleeds across **198.68 km²** (14.19 km west, 8.20 km north), `borrowdale.json` (declared 1.99 km²) bleeds across **58.67 km²** (9.22 km north), and `ridgeway.json` (declared 0.68 km²) bleeds across **18.44 km²**. Simultaneous zone streaming will double-render shared arterials unless clipped or deduplicated.
4. **28 pairwise declared-bbox overlaps, including 6 complete (100%) containments:** `mbare` inside `southerton_workington`; `cbd_core`, `cbd_frontages`, and `eastgate_fourth` each 100% inside `eastlea_milton_park`; `eastgate_fourth` 100% inside `cbd_core`; and `ridgeway` 100% inside `chisipite_glen_lorne`.
5. **11 named Greater Harare suburbs/corridors fall completely outside every declared bbox (`uncovered_gap`):** Chitungwiza Corridor, Borrowdale Brooke, Greystone Park, Sunningdale, Arcadia, Rugare, Kambuzuma, Mufakose, Bluff Hill, Gunhill, and Mount Hampden. All 29 non-core primary suburbs are currently `synthetic_stub_only`.
6. **World Origin Contract Verified:** All 22 files conform to `MAP_CONTRACT.md` world origin `[-17.8292, 31.0522]` (Samora Machel Ave × Julius Nyerere Way).

## 2. District-by-District Extent & Density Table (`data/osm/*.json`)

| Zone (`data/osm/*.json`) | Provenance | `min_lat` | `max_lat` | `min_lon` | `max_lon` | Decl. Area (km²) | Geom. Area (km²) | Roads | Buildings | OSM IDs |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `avondale_mount_pleasant` | Synthetic Stub | -17.8080 | -17.7780 | 31.0300 | 31.0560 | 9.20 | 7.42 | 7 | 7 | None |
| `belvedere_warren_park` | Synthetic Stub | -17.8480 | -17.8120 | 30.9850 | 31.0360 | 21.66 | 18.69 | 6 | 6 | None |
| `borrowdale` | OSM Overpass | -17.7660 | -17.7530 | 31.0840 | 31.0970 | 1.99 | 58.67 | 152 | 112 | None |
| `budiriro_glen_view` | Synthetic Stub | -17.9350 | -17.8750 | 30.9150 | 30.9780 | 44.57 | 28.82 | 6 | 6 | None |
| `cbd_core` | OSM Overpass | -17.8340 | -17.8220 | 31.0450 | 31.0580 | 1.84 | 11.02 | 314 | 1078 | None |
| `cbd_frontages` | OSM Overpass | -17.8260 | -17.8150 | 31.0450 | 31.0600 | 1.95 | 10.71 | 191 | 926 | None |
| `chisipite_glen_lorne` | Synthetic Stub | -17.8050 | -17.7520 | 31.0950 | 31.1680 | 45.66 | 36.04 | 6 | 6 | None |
| `eastgate_fourth` | OSM Overpass | -17.8300 | -17.8230 | 31.0510 | 31.0580 | 0.58 | 3.89 | 128 | 388 | None |
| `eastlea_milton_park` | Synthetic Stub | -17.8350 | -17.8020 | 31.0280 | 31.0880 | 23.36 | 18.16 | 6 | 6 | None |
| `greendale_msasa` | Synthetic Stub | -17.8440 | -17.8040 | 31.0900 | 31.1450 | 25.95 | 16.97 | 6 | 6 | None |
| `hatfield_cranborne` | Synthetic Stub | -17.8960 | -17.8380 | 31.0580 | 31.1120 | 36.94 | 30.49 | 6 | 6 | None |
| `highfield_glen_norah` | Synthetic Stub | -17.9280 | -17.8720 | 30.9720 | 31.0220 | 33.02 | 26.46 | 6 | 6 | None |
| `highlands_park` | OSM Overpass | -17.8080 | -17.7900 | 31.0800 | 31.1000 | 4.25 | 27.72 | 187 | 378 | None |
| `kuwadzana_dzivarasekwa` | Synthetic Stub | -17.8550 | -17.7880 | 30.9150 | 30.9820 | 52.96 | 42.61 | 6 | 6 | None |
| `mabelreign_marlborough` | Synthetic Stub | -17.8050 | -17.7520 | 30.9850 | 31.0320 | 29.39 | 24.68 | 7 | 6 | None |
| `mabvuku_tafara_epworth` | Synthetic Stub | -17.9120 | -17.8250 | 31.1350 | 31.2150 | 82.09 | 66.33 | 6 | 6 | None |
| `mbare` | OSM Overpass | -17.8660 | -17.8520 | 31.0300 | 31.0450 | 2.48 | 8.87 | 235 | 3581 | None |
| `ridgeway` | OSM Overpass | -17.8044 | -17.7939 | 31.1035 | 31.1090 | 0.68 | 18.44 | 29 | 61 | None |
| `southerton_workington` | Synthetic Stub | -17.8850 | -17.8380 | 31.0000 | 31.0450 | 24.95 | 20.52 | 6 | 6 | None |
| `vainona_pomona` | Synthetic Stub | -17.7750 | -17.7150 | 31.0280 | 31.0950 | 47.45 | 41.62 | 6 | 6 | None |
| `waterfalls_airport_road` | Synthetic Stub | -17.9420 | -17.8750 | 31.0100 | 31.1150 | 82.95 | 56.26 | 6 | 6 | None |
| `westgate` | OSM Overpass | -17.7760 | -17.7560 | 30.9640 | 30.9840 | 4.72 | 198.68 | 249 | 519 | None |

**Union Envelopes:**
- **All 22 declared bboxes:** `[-17.9420, -17.7150, 30.9150, 31.2150]` (31.79 km E–W × 25.27 km N–S; 803.38 km² bounding envelope; **522.15 km²** net union area).
- **8 real Overpass declared bboxes:** `[-17.8660, -17.7530, 30.9640, 31.1090]` (15.37 km E–W × 12.58 km N–S; **17.29 km²** net union area).
- **All 22 actual geometry extents (including unclipped Overpass ways):** `[-17.9328, -17.6702, 30.8301, 31.2120]` (40.47 km E–W × 29.24 km N–S).

## 3. Overlap, Containment & Geometry Bleed Analysis

### 3.1 Complete (100%) Bbox Containments (6 pairs)

| Contained Zone | Containing Zone | Overlap Area (km²) | Containment % | Risk |
|---|---|---:|---:|---|
| `mbare` | `southerton_workington` | 2.477 | 100.0% | Duplicate road/building streaming & z-fighting |
| `cbd_frontages` | `eastlea_milton_park` | 1.947 | 100.0% | Duplicate road/building streaming & z-fighting |
| `cbd_core` | `eastlea_milton_park` | 1.840 | 100.0% | Duplicate road/building streaming & z-fighting |
| `ridgeway` | `chisipite_glen_lorne` | 0.681 | 100.0% | Duplicate road/building streaming & z-fighting |
| `eastgate_fourth` | `cbd_core` | 0.578 | 100.0% | Duplicate road/building streaming & z-fighting |
| `eastgate_fourth` | `eastlea_milton_park` | 0.578 | 100.0% | Duplicate road/building streaming & z-fighting |

### 3.2 Major Partial Bbox Overlaps (> 1.0 km²)

| Zone A | Zone B | Overlap Area (km²) | % of Smaller Zone | Overlap Bbox `[min_lat, max_lat, min_lon, max_lon]` |
|---|---|---:|---:|---|
| `hatfield_cranborne` | `waterfalls_airport_road` | 13.374 | 36.2% | `[-17.8960, -17.8750, 31.0580, 31.1120]` |
| `highfield_glen_norah` | `waterfalls_airport_road` | 7.500 | 22.7% | `[-17.9280, -17.8750, 31.0100, 31.0220]` |
| `belvedere_warren_park` | `southerton_workington` | 4.247 | 19.6% | `[-17.8480, -17.8380, 31.0000, 31.0360]` |
| `southerton_workington` | `waterfalls_airport_road` | 4.128 | 16.5% | `[-17.8850, -17.8750, 31.0100, 31.0450]` |
| `budiriro_glen_view` | `highfield_glen_norah` | 3.750 | 11.4% | `[-17.9280, -17.8750, 30.9720, 30.9780]` |
| `highfield_glen_norah` | `southerton_workington` | 3.373 | 13.5% | `[-17.8850, -17.8720, 31.0000, 31.0220]` |
| `greendale_msasa` | `mabvuku_tafara_epworth` | 2.241 | 8.6% | `[-17.8440, -17.8250, 31.1350, 31.1450]` |
| `belvedere_warren_park` | `eastlea_milton_park` | 2.171 | 10.0% | `[-17.8350, -17.8120, 31.0280, 31.0360]` |
| `avondale_mount_pleasant` | `eastlea_milton_park` | 1.841 | 20.0% | `[-17.8080, -17.8020, 31.0300, 31.0560]` |
| `borrowdale` | `vainona_pomona` | 1.688 | 84.7% | `[-17.7660, -17.7530, 31.0840, 31.0950]` |
| `greendale_msasa` | `hatfield_cranborne` | 1.557 | 6.0% | `[-17.8440, -17.8380, 31.0900, 31.1120]` |
| `mabelreign_marlborough` | `vainona_pomona` | 1.086 | 3.7% | `[-17.7750, -17.7520, 31.0280, 31.0320]` |

*(All 28 overlap pairs are recorded in `data/audit/map39_harare_coverage_matrix.json`.)*

### 3.3 Unclipped Overpass Geometry Bleed (8/8 Real Extracts)

| Zone | Decl. Area (km²) | Actual Geom. Area (km²) | South Bleed (km) | North Bleed (km) | West Bleed (km) | East Bleed (km) |
|---|---:|---:|---:|---:|---:|---:|
| `borrowdale` | 1.99 | 58.67 | 0.39 | 9.22 | 0.55 | 3.38 |
| `cbd_core` | 1.84 | 11.02 | 0.27 | 1.71 | 1.33 | 0.62 |
| `cbd_frontages` | 1.95 | 10.71 | 0.74 | 0.98 | 1.33 | 0.72 |
| `eastgate_fourth` | 0.58 | 3.89 | 0.50 | 0.95 | 0.61 | 0.39 |
| `highlands_park` | 4.25 | 27.72 | 1.77 | 0.87 | 1.37 | 2.48 |
| `mbare` | 2.48 | 8.87 | 0.94 | 0.57 | 1.14 | 0.17 |
| `ridgeway` | 0.68 | 18.44 | 2.07 | 2.21 | 1.28 | 1.52 |
| `westgate` | 4.72 | 198.68 | 0.70 | 8.20 | 14.19 | 1.55 |

## 4. Real Greater Harare Suburb & Corridor Coverage Audit

### 4.1 Primary Greater Harare Districts & Suburbs (35 audited)
- **Real OSM Overpass Covered:** 6 / 35 (`CBD`, `Borrowdale`, `Highlands`, `Ridgeway`, `Westgate`, `Mbare`)
- **Synthetic Stub Only (6–7 roads/bldgs):** 29 / 35
- **Uncovered Gap:** 0 / 35 (all 35 centroids sit inside a declared bbox, but 29 lack real OSM extracts)

| Suburb / District | Coverage Status | Covering Overpass Zone(s) | Covering Stub Zone(s) | Notes |
|---|---|---|---|---|
| CBD | OSM Overpass | `cbd_core`, `eastgate_fourth` | `eastlea_milton_park` | Central Business District (world origin Samora Machel x Julius Nyerere) |
| Avondale | Synthetic Stub Only | — | `avondale_mount_pleasant` | Inner-north commercial/residential suburb along King George & Nemakonde Way |
| Mount Pleasant | Synthetic Stub Only | — | `avondale_mount_pleasant` | Northern suburb including University of Zimbabwe & Arundel |
| Borrowdale | OSM Overpass | `borrowdale` | `vainona_pomona` | Northern suburb anchored by Sam Levy's Village & Liberation Legacy Way |
| Highlands | OSM Overpass | `highlands_park` | — | Northeastern suburb along Enterprise Road & Highlands Park |
| Ridgeway | OSM Overpass | `ridgeway` | `chisipite_glen_lorne` | Northeastern residential belt east of Highlands |
| Greendale | Synthetic Stub Only | — | `greendale_msasa` | Eastern suburb anchored by Kamfinsa & Athlone |
| Msasa | Synthetic Stub Only | — | `greendale_msasa` | Eastern industrial corridor along Mutare Road |
| Eastlea | Synthetic Stub Only | — | `eastlea_milton_park` | Inner-east suburb flanking Samora Machel Ave East |
| Milton Park | Synthetic Stub Only | — | `belvedere_warren_park`, `eastlea_milton_park` | Inner-west suburb between CBD and Belvedere |
| Belvedere | Synthetic Stub Only | — | `belvedere_warren_park` | Inner-west suburb south of Samora Machel Ave West |
| Warren Park | Synthetic Stub Only | — | `belvedere_warren_park` | Western high-density suburb along Bulawayo Road |
| Mabelreign | Synthetic Stub Only | — | `mabelreign_marlborough` | Northwestern suburb around Stortford Parade |
| Marlborough | Synthetic Stub Only | — | `mabelreign_marlborough` | Northwestern suburb north of Harare Drive |
| Westgate | OSM Overpass | `westgate` | — | Northwestern commercial hub along Nemakonde Way (Lomagundi Rd) |
| Mbare | OSM Overpass | `mbare` | `southerton_workington` | High-density southern inner suburb & Mbare Musika terminus |
| Southerton | Synthetic Stub Only | — | `southerton_workington` | Southern industrial & residential zone |
| Workington | Synthetic Stub Only | — | `belvedere_warren_park`, `southerton_workington` | Inner-southwest heavy industrial zone |
| Highfield | Synthetic Stub Only | — | `highfield_glen_norah` | Historic southwestern high-density suburb (Machipisa) |
| Glen Norah | Synthetic Stub Only | — | `highfield_glen_norah` | Southwestern high-density suburb |
| Budiriro | Synthetic Stub Only | — | `budiriro_glen_view` | Far southwestern high-density suburb |
| Glen View | Synthetic Stub Only | — | `budiriro_glen_view` | Southwestern high-density suburb east of Budiriro |
| Kuwadzana | Synthetic Stub Only | — | `kuwadzana_dzivarasekwa` | Far western high-density suburb along Bulawayo Road |
| Dzivarasekwa | Synthetic Stub Only | — | `kuwadzana_dzivarasekwa` | Northwestern high-density suburb south of Westgate |
| Hatfield | Synthetic Stub Only | — | `hatfield_cranborne`, `waterfalls_airport_road` | Southeastern suburb along Seke & Airport Roads |
| Cranborne | Synthetic Stub Only | — | `hatfield_cranborne` | Inner-southeast suburb north of Hatfield |
| Waterfalls | Synthetic Stub Only | — | `waterfalls_airport_road` | Southern suburb along Simon Mazorodze & Parktown |
| Airport Road | Synthetic Stub Only | — | `waterfalls_airport_road` | Joshua Mqabuko Nkomo Expressway corridor to RGM Intl Airport |
| Chisipite | Synthetic Stub Only | — | `chisipite_glen_lorne` | Northeastern suburb along Enterprise Road |
| Glen Lorne | Synthetic Stub Only | — | `chisipite_glen_lorne` | Far northeastern hillside suburb |
| Vainona | Synthetic Stub Only | — | `vainona_pomona` | Northern suburb west of Borrowdale |
| Pomona | Synthetic Stub Only | — | `vainona_pomona` | Northern suburb north of Vainona |
| Mabvuku | Synthetic Stub Only | — | `mabvuku_tafara_epworth` | Far eastern high-density suburb |
| Tafara | Synthetic Stub Only | — | `mabvuku_tafara_epworth` | Far eastern high-density suburb adjoining Mabvuku |
| Epworth | Synthetic Stub Only | — | `mabvuku_tafara_epworth` | Southeastern urban local board (OSM relation/5130399) |

### 4.2 Additional Greater Harare Suburbs & Corridors (21 audited)
- **Real OSM Overpass Covered:** 0 / 21
- **Synthetic Stub Only:** 10 / 21 (`Braeside`, `Parktown`, `Lochinvar`, `Marimba`, `Tynwald`, `Westlea`, `Emerald Hill`, `Strathaven`, `Alexandra Park`, `Groombridge`)
- **Uncovered Gaps (Outside All 22 Declared Bboxes):** **11 / 21** (`Chitungwiza Corridor`, `Borrowdale Brooke`, `Greystone Park`, `Sunningdale`, `Arcadia`, `Rugare`, `Kambuzuma`, `Mufakose`, `Bluff Hill`, `Gunhill`, `Mount Hampden`)

| Suburb / Corridor | Coverage Status | Covering Overpass Zone(s) | Covering Stub Zone(s) | Geographic Gap Notes |
|---|---|---|---|---|
| Chitungwiza Corridor | **UNCOVERED GAP** | — | — | Major satellite municipality south of Harare along Seke Road (~22 km S of CBD) |
| Borrowdale Brooke | **UNCOVERED GAP** | — | — | Far northern residential/golf estate northeast of Borrowdale |
| Greystone Park | **UNCOVERED GAP** | — | — | Northern suburb between Borrowdale and Glen Lorne |
| Sunningdale | **UNCOVERED GAP** | — | — | Inner-south suburb between Mbare and Hatfield along Seke Rd |
| Arcadia | **UNCOVERED GAP** | — | — | Inner-southeast suburb along Seke Road south of CBD |
| Braeside | Synthetic Stub Only | — | `hatfield_cranborne` | Inner-southeast suburb between Arcadia and Cranborne |
| Parktown | Synthetic Stub Only | — | `waterfalls_airport_road` | Southern commercial/residential node in Waterfalls |
| Lochinvar | Synthetic Stub Only | — | `highfield_glen_norah`, `southerton_workington` | Southwestern rail/industrial & residential suburb (Lochnivar) |
| Rugare | **UNCOVERED GAP** | — | — | Southwestern rail suburb west of Southerton |
| Kambuzuma | **UNCOVERED GAP** | — | — | Western high-density suburb between Warren Park and Mufakose |
| Mufakose | **UNCOVERED GAP** | — | — | Western high-density suburb north of Budiriro |
| Marimba | Synthetic Stub Only | — | `kuwadzana_dzivarasekwa` | Western residential suburb between Kambuzuma and Mufakose |
| Tynwald | Synthetic Stub Only | — | `kuwadzana_dzivarasekwa` | Western suburb between Dzivarasekwa and Mabelreign |
| Bluff Hill | **UNCOVERED GAP** | — | — | Northwestern suburb immediately south of Westgate |
| Westlea | Synthetic Stub Only | — | `belvedere_warren_park` | Western suburb between Warren Park and Mabelreign |
| Emerald Hill | Synthetic Stub Only | — | `mabelreign_marlborough` | Northwestern inner suburb west of Avondale |
| Strathaven | Synthetic Stub Only | — | `mabelreign_marlborough` | Inner-northwest suburb west of Avondale along Nemakonde Way |
| Alexandra Park | Synthetic Stub Only | — | `avondale_mount_pleasant` | Inner-north suburb east of Avondale / south of Mount Pleasant |
| Gunhill | **UNCOVERED GAP** | — | — | Inner-north suburb west of Highlands / east of Alexandra Park |
| Groombridge | Synthetic Stub Only | — | `vainona_pomona` | Northern suburb between Mount Pleasant and Vainona |
| Mount Hampden | **UNCOVERED GAP** | — | — | Far northwestern New Parliament & cyber-city growth corridor |

## 5. Verified Public OSM Reference IDs (Boundaries & Arterial Corridors)

All reference IDs below are strictly public administrative boundaries, public arterial corridors, or public municipal/commercial landmarks verified on OpenStreetMap (ODbL). Note official Harare road renamings reflected in current OSM tags: **Borrowdale Road -> Liberation Legacy Way** (`way/398932121`) and **Lomagundi Road -> Nemakonde Way** (`way/374691296`).

| OSM Reference | Category | Public Feature Name | Applicable Zones / Corridors |
|---|---|---|---|
| [`relation/195272`](https://www.openstreetmap.org/relation/195272) | `admin_boundary` | Zimbabwe (National Boundary) | `all` |
| [`relation/5130399`](https://www.openstreetmap.org/relation/5130399) | `admin_boundary` | Epworth (admin_level=8, 30.91 km2) | `mabvuku_tafara_epworth` |
| [`relation/5129308`](https://www.openstreetmap.org/relation/5129308) | `admin_boundary` | Epworth Ward 4 (admin_level=10) | `mabvuku_tafara_epworth` |
| [`relation/5129309`](https://www.openstreetmap.org/relation/5129309) | `admin_boundary` | Epworth Ward 5 (admin_level=10) | `mabvuku_tafara_epworth` |
| [`relation/9101317`](https://www.openstreetmap.org/relation/9101317) | `neighbourhood` | Msasa Park (neighbourhood polygon, 1.75 km2) | `greendale_msasa`, `hatfield_cranborne` |
| [`relation/1840647`](https://www.openstreetmap.org/relation/1840647) | `public_civic` | Harare Town House (public municipal townhall, Julius Nyerere Way) | `cbd_core`, `cbd_frontages` |
| [`relation/5936565`](https://www.openstreetmap.org/relation/5936565) | `public_transport` | Robert Gabriel Mugabe International Airport (public aerodrome) | `waterfalls_airport_road` |
| [`relation/6778527`](https://www.openstreetmap.org/relation/6778527) | `public_commercial` | Chitungwiza Town Center (public commercial centre) | `uncovered_chitungwiza_corridor` |
| [`way/25820614`](https://www.openstreetmap.org/way/25820614) | `arterial_road` | Samora Machel Road / R5 (old ref A3, trunk, Eastlea corridor) | `eastlea_milton_park`, `greendale_msasa` |
| [`way/25446818`](https://www.openstreetmap.org/way/25446818) | `arterial_road` | Samora Machel Avenue / R2 (old ref A5, trunk, Belvedere West corridor) | `belvedere_warren_park`, `cbd_core` |
| [`way/398932121`](https://www.openstreetmap.org/way/398932121) | `arterial_road` | Liberation Legacy Way (old_name: Borrowdale Road, secondary, north corridor) | `borrowdale`, `vainona_pomona`, `avondale_mount_pleasant` |
| [`way/374691296`](https://www.openstreetmap.org/way/374691296) | `arterial_road` | Nemakonde Way (old_name: Lomagundi Road, trunk, NW corridor) | `avondale_mount_pleasant`, `westgate`, `mabelreign_marlborough` |
| [`way/26333133`](https://www.openstreetmap.org/way/26333133) | `arterial_road` | Seke Road (primary, Arcadia / Graniteside corridor) | `uncovered_arcadia_sunningdale`, `hatfield_cranborne` |
| [`way/405498337`](https://www.openstreetmap.org/way/405498337) | `arterial_road` | Seke Road (primary, Graniteside corridor) | `uncovered_arcadia_sunningdale`, `mbare` |
| [`way/674216601`](https://www.openstreetmap.org/way/674216601) | `arterial_road` | Seke Road (primary, Logan Park / Hatfield / Chitungwiza corridor) | `hatfield_cranborne`, `waterfalls_airport_road`, `uncovered_chitungwiza_corridor` |
| [`way/217679616`](https://www.openstreetmap.org/way/217679616) | `arterial_road` | Enterprise Road (Newlands / Highlands corridor) | `highlands_park`, `chisipite_glen_lorne`, `eastlea_milton_park` |
| [`way/1346724996`](https://www.openstreetmap.org/way/1346724996) | `arterial_road` | Simon Mazorodze Road / A4 (trunk, Mbudzi / Waterfalls south corridor) | `waterfalls_airport_road`, `highfield_glen_norah`, `southerton_workington` |
| [`way/1346724987`](https://www.openstreetmap.org/way/1346724987) | `arterial_road` | Simon Mazorodze Road / A4 (trunk, Mbudzi interchange segment) | `waterfalls_airport_road`, `highfield_glen_norah` |

## 6. Prioritized Phase 1 Remediation Roadmap (For Follow-Up Lanes)

1. **Replace the 14 Synthetic Stubs with Real Overpass ODbL Extracts:** Run bbox-clipped Overpass queries for all 14 outer-ring district JSONs, persisting `osm_id`, `source`, and `fetched` metadata.
2. **Clip & Deduplicate the 8 Existing Overpass Extracts:** Clip polylines to declared zone boundaries (or deduplicate by `osm_id` at `ZoneBuilder` ingest) to eliminate the 198.68 km² `westgate` and 58.67 km² `borrowdale` bleed.
3. **Resolve the 6 Complete Bbox Containments:** Carve out inner core zones (`cbd_core`, `cbd_frontages`, `eastgate_fourth`, `mbare`, `ridgeway`, `borrowdale`) from overlapping outer stubs (`eastlea_milton_park`, `southerton_workington`, `chisipite_glen_lorne`, `vainona_pomona`) using non-overlapping Voronoi/suburb polygons or explicit exclusion rects.
4. **Close the 11 Uncovered Greater Harare Gaps:**
   - **Inner-ring dead holes (High Priority):** Arcadia & Sunningdale (Seke Rd link between CBD, Mbare & Hatfield), Gunhill (between Avondale/Mt Pleasant & Highlands), Bluff Hill (south of Westgate).
   - **Western high-density gap (High Priority):** Kambuzuma, Mufakose, and Rugare (currently a ~25 km² unmapped pocket between Warren Park/Kuwadzana and Budiriro/Highfield).
   - **Outer growth corridors (Medium Priority):** Borrowdale Brooke & Greystone Park (NE), Mount Hampden / New Parliament corridor (NW), and the Chitungwiza / Seke Road corridor (S).

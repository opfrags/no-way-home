# Harare Open-World Map Completion Index (`MAP-01` – `MAP-26`)

> **Coordinate Contract:** All districts are projected through `HarareGeo.to_world(lat, lon)` (`scripts/map/harare_geo.gd`) with world origin at Samora Machel Ave × Julius Nyerere Way (`-17.8292, 31.0522`), `1 unit = 1 m`, `+X = east`, `-Z = north`, `+Y = up`.
> **Unified Streamer Registry:** `scripts/world/environment/harare_full_map_manifest.gd` (`HarareFullMapManifest.register_all_zones(streamer)`).

---

## 1. Core Harare & Infrastructure Slots (`MAP-01` – `MAP-11`)

| Task | District / System | Owner | Status (`TASK_LOCKS.json`) | Scope / Scene Path | Notes |
|---|---|---|---|---|---|
| `MAP-01` | Master World Assembly | `hermes-01` | `CLAIMED` | `scenes/world/` | Top-level Harare world root & streamer host |
| `MAP-02` | Central Harare CBD — Landmarks | `hermes-02` | `CLAIMED` | `scenes/zones/central_harare/landmarks/` | Reserved slot `central_harare` (`-17.8292, 31.0522`) |
| `MAP-03` | Central Harare CBD — Frontages | `hermes-03` | `CLAIMED` | `scenes/zones/central_harare/frontages/` | Reserved slot `central_harare` |
| `MAP-04` | Central Harare CBD — Eastgate & 4th St | `hermes-04` | `CLAIMED` | `scenes/zones/central_harare/eastgate_fourth_st/` | Reserved slot `central_harare` |
| `MAP-05` | Highlands Park | `hermes-05` | `CLAIMED` | `scenes/zones/highlands_park/` | Reserved slot (`-17.8010, 31.0920`) |
| `MAP-06` | Ridgeway | `hermes-06` | `CLAIMED` | `scenes/zones/ridgeway/` | Reserved slot (`-17.8080, 31.0800`) |
| `MAP-07` | Mbare / Musika | `hermes-07` | `CLAIMED` | `scenes/zones/mbare/` | Reserved slot (`-17.8590, 31.0390`) |
| `MAP-08` | Westgate | `hermes-08` | `CLAIMED` | `scenes/zones/westgate/` | Reserved slot (`-17.7720, 30.9680`) |
| `MAP-09` | Borrowdale / Sam Levy's Village | `hermes-09` | `CLAIMED` | `scenes/zones/borrowdale/` | Reserved slot (`-17.7610, 31.0850`) |
| `MAP-10` | Shared Interior Framework | `hermes-10` | `CLAIMED` | `scripts/world/interiors/` | Interior streaming & doorway interaction hooks |
| `MAP-11` | World Environment, Day/Night & Streamer | `gemini` | `MERGED` (PR #1) | `scenes/world/environment/`, `scripts/world/environment/`, `docs/HARARE_REFERENCE_GUIDE.md` | `HarareZoneStreamer`, `HarareDayNightCycle`, sky & lighting |

---

## 2. Greater Harare District Ring (`MAP-12` – `MAP-25`) & Blender Upgrade (`MAP-26`)

| Task | District | Bounding Box `[lat_min, lat_max, lon_min, lon_max]` | Center `(lat, lon)` | Enterable Landmarks (`enterable_names`) | Blender `.glb` Hero Assets |
|---|---|---|---|---|---|
| `MAP-12` (+`MAP-26`) | **Avondale / Mount Pleasant** | `[-17.8080, -17.7780, 31.0300, 31.0560]` | `(-17.7930, 31.0430)` | Avondale Shopping Centre, Pick n Pay Avondale, Reps Theatre, Arundel Village | `assets/blender/avondale_mount_pleasant/avondale_clock_pavilion.glb`<br>`assets/blender/avondale_mount_pleasant/uz_great_hall.glb` |
| `MAP-13` (+`MAP-26`) | **Greendale / Msasa** | `[-17.8440, -17.8040, 31.0900, 31.1450]` | `(-17.8240, 31.1175)` | Kamfinsa Shopping Centre, Food Lovers Market Greendale, Athlone Shopping Centre, Msasa Auto & Hardware Depot | `assets/blender/greendale_msasa/kamfinsa_arcade.glb`<br>`assets/blender/greendale_msasa/msasa_gantry_crane.glb` |
| `MAP-14` | **Waterfalls / RGM Airport Road** | `[-17.9420, -17.8750, 31.0100, 31.1150]` | `(-17.9085, 31.0625)` | Parktown Shopping Centre, Zindoga Shopping Centre, RGM Airport Terminal Concourse, Airport Road Fuel & Service Plaza | `assets/blender/waterfalls_airport_road/rgm_airport_control_tower.glb`<br>`assets/blender/waterfalls_airport_road/airport_road_welcome_arch.glb` |
| `MAP-15` | **Belvedere / Warren Park** | `[-17.8480, -17.8120, 30.9850, 31.0360]` | `(-17.8300, 31.0105)` | Longcheng Plaza, Warren Park 1 Shopping Centre, Belvedere Square, National Sports Stadium | `assets/blender/belvedere_warren_park/national_sports_stadium_bowl.glb`<br>`assets/blender/belvedere_warren_park/longcheng_plaza_arch.glb` |
| `MAP-16` | **Mabelreign / Marlborough** | `[-17.8050, -17.7520, 30.9850, 31.0320]` | `(-17.7785, 31.0085)` | Mabelreign Shopping Centre, Marlborough Civic Centre, Civic Centre Shopping Mall, Ashdown Park Shops | `assets/blender/mabelreign_marlborough/stortford_parade_arcade.glb`<br>`assets/blender/mabelreign_marlborough/marlborough_water_tower.glb` |
| `MAP-17` | **Hatfield & Cranborne** | `[-17.8960, -17.8380, 31.0580, 31.1120]` | `(-17.8670, 31.0850)` | Kilwinning Shopping Centre, Braeside Shopping Centre, Queensdale Shopping Centre, Hatfield Police Station | `assets/blender/hatfield_cranborne/kilwinning_market_canopy.glb`<br>`assets/blender/hatfield_cranborne/cranborne_clock_monument.glb` |
| `MAP-18` | **Highfield / Glen Norah** | `[-17.9280, -17.8720, 30.9720, 31.0220]` | `(-17.9000, 30.9970)` | Machipisa Shopping Centre, Gwanzura Stadium, Glen Norah A Shops, Highfield Polyclinic *(see zone `.tscn`)* | `assets/blender/highfield_glen_norah/gwanzura_stadium_grandstand.glb`<br>`assets/blender/highfield_glen_norah/machipisa_market_hall.glb` |
| `MAP-19` | **Kuwadzana / Dzivarasekwa** | `[-17.8550, -17.7880, 30.9150, 30.9820]` | `(-17.8215, 30.9485)` | Kuwadzana 2 Shopping Centre, Kuwadzana 5 Shopping Centre, Crowborough North Shops, Dzivarasekwa Police Station | `assets/blender/kuwadzana_dzivarasekwa/kuwadzana_terminus_canopy.glb`<br>`assets/blender/kuwadzana_dzivarasekwa/dzivarasekwa_clock_plaza.glb` |
| `MAP-20` | **Chisipite & Glen Lorne** | `[-17.8050, -17.7520, 31.0950, 31.1680]` | `(-17.7785, 31.1315)` | Chisipite Shopping Centre, Glen Lorne Shopping Village, Rolfe Valley Shops, Highlands North Club | `assets/blender/chisipite_glen_lorne/chisipite_courtyard_pavilion.glb`<br>`assets/blender/chisipite_glen_lorne/glen_lorne_estate_gatehouse.glb` |
| `MAP-21` | **Budiriro / Glen View** | `[-17.9350, -17.8750, 30.9150, 30.9780]` | `(-17.9050, 30.9465)` | Glen View Area 8 Furniture Complex, Budiriro 1 Shopping Centre, Glen View 3 Shopping Centre, Budiriro Police Station | `assets/blender/budiriro_glen_view/glen_view_complex_hall.glb`<br>`assets/blender/budiriro_glen_view/budiriro_civic_hall.glb` |
| `MAP-22` | **Mabvuku / Tafara / Epworth** | `[-17.9120, -17.8250, 31.1350, 31.2150]` | `(-17.8685, 31.1750)` | Mabvuku Shopping Centre, Tafara Shopping Centre, Epworth Balancing Rocks Visitor Centre, Epworth Domboramwari Shops | `assets/blender/mabvuku_tafara_epworth/chiremba_balancing_rocks.glb`<br>`assets/blender/mabvuku_tafara_epworth/mabvuku_community_hall.glb` |
| `MAP-23` | **Southerton / Workington** *(Wave 2)* | `[-17.8900, -17.8420, 30.9980, 31.0460]` | `(-17.8660, 31.0220)` | Southerton Industrial Hub, Workington Hardware Exchange, Lochinvar Yard Office, Willowvale Service Centre | `assets/blender/southerton_workington/southerton_industrial_silo.glb`<br>`assets/blender/southerton_workington/workington_factory_hall.glb` |
| `MAP-24` | **Eastlea / Milton Park** *(Wave 2)* | `[-17.8380, -17.8060, 31.0550, 31.0930]` | `(-17.8220, 31.0740)` | Eastlea Shopping Centre, Milton Park Medical Centre, Samora Machel East Plaza, Belgravia Sports Club | `assets/blender/eastlea_milton_park/eastlea_shopping_canopy.glb`<br>`assets/blender/eastlea_milton_park/milton_park_sports_pavilion.glb` |
| `MAP-25` | **Vainona / Pomona** *(Wave 2)* | `[-17.7720, -17.7240, 31.0450, 31.0910]` | `(-17.7480, 31.0680)` | Pomona Wholesale Market, Vainona Shopping Centre, Borrowdale West Hardware, Rolf Valley Gate | `assets/blender/vainona_pomona/pomona_wholesale_arcade.glb`<br>`assets/blender/vainona_pomona/vainona_garden_pavilion.glb` |
| `MAP-26` | **MAP-12/13 Blender Upgrade & World Manifest** | Full Greater Harare (`MAP-01`–`MAP-25`) | `(-17.8292, 31.0522)` | Registers all 14 Gemini districts + Hermes `MAP-01`–`MAP-10` slots | Upgrades `MAP-12` & `MAP-13` with 4 PBR `.glb` hero landmarks + `HarareFullMapManifest` |

---

## 3. Verification Commands

### Headless Blender Regeneration (`MAP-26` Hero Landmarks)
```bash
blender --background --python assets/blender/avondale_mount_pleasant/build_avondale_landmarks.py
blender --background --python assets/blender/greendale_msasa/build_greendale_landmarks.py
```

### Binary glTF 2.0 Header & Chunk Validation
```bash
python3 - << 'EOF'
import struct, json, glob
for path in sorted(glob.glob("assets/blender/**/*.glb", recursive=True)):
    data = open(path, "rb").read()
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF" and version == 2 and length == len(data), f"Invalid GLB: {path}"
    jlen, jtype = struct.unpack_from("<II", data, 12)
    assert jtype == 0x4E4F534A
    gltf = json.loads(data[20:20+jlen])
    print(f"OK {path} ({len(data)} bytes, {len(gltf.get('materials', []))} PBR mats)")
EOF
```

### Godot 4.3 Headless Smoke & Core Test Gates (`MAP_CONTRACT.md`)
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```

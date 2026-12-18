# LOC-07 — Mid-Ring West PBR District Handoff (`ZoneRoot_MidRingWest`)

**Task ID:** `LOC-07`  
**Branch:** `agent/gemini/LOC-07`  
**Zone Root:** `ZoneRoot_MidRingWest`  
**Engine Target:** Godot 4.3 Forward+ (strict-typed GDScript, zero warnings)  
**World Contract:** `HarareGeo` (`1 unit = 1 m`, `+X east`, `-Z north`, `+Y up`, origin `(-17.8292, 31.0522)`)  
**Missions Supported:** `M02`, `M17`, `M25`, `S04_01`, `S04_02`, `S04_03`

## 1. Staged Deliverables Inventory

| Repo Path | Role |
| :--- | :--- |
| `scenes/world/zones/mid_ring_west_loc07/zone_root_mid_ring_west.tscn` | Master `ZoneRoot_MidRingWest` scene with 9 `HarareGeo`-aligned `Marker3D` precinct sockets, corridor lighting & anchor trees (`SecondStExtExJapCorridor`, `WestgateCorridor`, `BelvedereCorridor`), `ZesaMidRingWestRoot`, and `AmbienceCrowdRoot`. |
| `scenes/world/zones/mid_ring_west_loc07/avondale_shopping_centre.tscn` | Avondale Shopping Centre precinct scene (`HeroMount_AvondaleClockPavilion`, forecourt/plinth/7 Arts/cafe terrace/genset collision, Flea Market pergolas, King George parking & kombi bay, 4 `Area3D` interaction sockets, mains + ZESA genset/solar lighting). |
| `scenes/world/zones/mid_ring_west_loc07/mai_moyo_garden_flat.tscn` | Mai Moyo's Garden Flat interior scene in Avondale West (Layer-1 perimeter/partition/verandah/durawall collision, 6 `Area3D` interaction sockets, mains + 3kVA solar inverter + paraffin candle lighting, verandah & back-garden egress anchors). |
| `scripts/world/mid_ring_west_loc07/mid_ring_west_zone_controller.gd` | Strict-typed `MidRingWestZoneController` handling threaded precinct & optional GLB streaming (`240m / 650m / 1450m` LOD tiers + `150m` hysteresis), active corridor tracking, JSON manifest/socket resolution, and ZESA blackout propagation. |
| `scripts/world/mid_ring_west_loc07/mai_moyo_flat_controller.gd` | Strict-typed `MaiMoyoFlatController` managing Tanganda tea briefing, guest bed rest/heat cooldown, heirloom sideboard stash, shortwave radio scanner, dual egress gates, and ZESA mains/solar-inverter/paraffin-candle fallback switching. |
| `data/zones/loc07_mid_ring_west_manifest.json` | Canonical LOC-07 district manifest detailing `HarareGeo` bounds, LOD/collision constants, all 5 sub-precincts, verified repo GLB mounts, ZESA backup power profiles, ambience cues, and seam neighbors. |
| `data/zones/loc07_mid_ring_west_mission_sockets.json` | 18 `HarareGeo`-anchored mission sockets across `M02`, `M17`, `M25`, `S04_01`, `S04_02`, and `S04_03` with facing yaw, 4-Tier Shadow Heat ratings, ZESA blackout behaviors, and Bench Vision tags. |
| `HANDOFFS/LOC07_MID_RING_WEST_HANDOFF.md` | This handoff document. |

## 2. Precinct & Corridor Coordinates (`HarareGeo.to_world`)

- **Avondale Shopping Centre (`Socket_AvondaleShoppingCentre` / `Socket_AvondaleClockPavilion`):** `(-17.80209, 31.03754)` -> `(-1553.6, 0.0, -2997.7)`. Mounts existing verified `avondale_clock_pavilion.glb` alongside 7 Arts, Cafe Nush terrace, Flea Market pergolas, and 60kVA diesel genset service alley.
- **Mai Moyo's Garden Flat (`Socket_MaiMoyoGardenFlat`):** `(-17.80050, 31.03220)` -> `(-2119.5, 0.0, -3173.5)`. Quiet Avondale West safehouse & narrative hub with front verandah and back durawall escape gate.
- **Second Street Extension Ex-Jap Dealerships (`Socket_SecondStExt_ExJapSouth` / `North`):** `(-17.79850, 31.04580)` -> `(-678.2, 0.0, -3394.6)` and `(-17.79420, 31.04620)` -> `(-635.8, 0.0, -3870.1)`. Ex-Jap car-sale yards (Honda Fit GE6, Mark X, Altezza, Hilux GD-6) and `S04` street-race hub.
- **Westgate Corridor (`Socket_WestgateTrafficCircle` / `Socket_WestgateFountainCourt`):** `(-17.78320, 30.98080)` -> `(-7566.5, 0.0, -5086.4)` and `(-17.78150, 30.97650)` -> `(-8022.2, 0.0, -5274.4)`. Mounts existing verified `westgate_traffic_circle_monument.glb` and `westgate_mall_fountain_court.glb`.
- **Belvedere Corridor (`Socket_BelvedereCorridor` / `Socket_BelvedereLongchengArch`):** `(-17.83080, 31.01850)` -> `(-3571.3, 0.0, 176.9)` and `(-17.82950, 31.00680)` -> `(-4811.2, 0.0, 33.2)`. Mounts existing verified `longcheng_plaza_arch.glb` and Samora Machel West / Bishop Gaul Ave junction.

## 3. Mission Socket Coverage (`loc07_mid_ring_west_mission_sockets.json`)

- **`M02` (3 sockets):** `MRW_M02_MAI_MOYO_TEA_BRIEF`, `MRW_M02_AVONDALE_CAFE_TAIL`, `MRW_M02_SECONDST_EXJAP_CLUE`.
- **`M17` (3 sockets):** `MRW_M17_AVONDALE_FLEA_EXCHANGE`, `MRW_M17_SECONDST_INTERCEPT`, `MRW_M17_WESTGATE_CIRCLE_EXFIL`.
- **`M25` (3 sockets):** `MRW_M25_BELVEDERE_LONGCHENG_MEET`, `MRW_M25_BELVEDERE_GAUL_ROADBLOCK`, `MRW_M25_MAI_MOYO_BACK_GATE_EXFIL`.
- **`S04_01` (3 sockets):** `MRW_S04_01_DEALER_LOT_START`, `MRW_S04_01_AVONDALE_APRON_CHECKPOINT`, `MRW_S04_01_SECONDST_NORTH_FINISH`.
- **`S04_02` (3 sockets):** `MRW_S04_02_AVONDALE_LAUNCH`, `MRW_S04_02_WESTGATE_CIRCLE_APEX`, `MRW_S04_02_WESTGATE_FOUNTAIN_FINISH`.
- **`S04_03` (3 sockets):** `MRW_S04_03_BELVEDERE_GRID_START`, `MRW_S04_03_LONGCHENG_ARCH_PASS`, `MRW_S04_03_SECONDST_PAYOUT_FINISH`.

## 4. ZESA Grid, PBR Asset & Preview Gate Notes

- **ZESA Load-Shedding Ready:** All mains lamps are tagged `harare_streetlights` and toggled off on `set_zesa_blackout(true)`; backup solar/genset/inverter/candle lights are tagged `zesa_backup_power` and remain active or switch via `MaiMoyoFlatController`.
- **Existing Verified GLB Mounts:** `avondale_clock_pavilion.glb`, `westgate_mall_fountain_court.glb`, `westgate_traffic_circle_monument.glb`, and `longcheng_plaza_arch.glb` are wired via `optional_landmark_glbs` with safe `ResourceLoader.exists()` guards.
- **Pending Visual Preview Gate:** Dedicated high-res CC0 PBR `.glb` meshes for Mai Moyo's Garden Flat interior (`InteriorGeometryMount`) and Second St Ext dealership canopies must pass Blender Cycles / Godot 4.3 Daytime + ZESA Blackout screenshot review before merging `agent/gemini/LOC-07` to `main`.

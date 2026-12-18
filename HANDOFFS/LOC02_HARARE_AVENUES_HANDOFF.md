# LOC-02 Handoff — Harare Avenues PBR District (`ZoneRoot_Avenues`)

- **Task ID**: `LOC-02`
- **Branch**: `agent/gemini/LOC-02`
- **Owner**: `gemini-agent` (10-agent swarm `LOC02-A01` .. `LOC02-A10`)
- **Engine Contract**: Godot 4.3 Forward+, warnings-as-errors, 100% explicit static typing, `NodePath` exports + `get_node_or_null()`, HarareGeo (`1 unit = 1 m`, `+X` East, `-Z` North, `+Y` Up, ground `y = 0`, origin `(-17.8292, 31.0522)` at Samora Machel Ave × Julius Nyerere Way).
- **Setting Lock**: 100% Harare, Zimbabwe; zero gun shops; 4-Tier Shadow Heat only; exact `12.0 s` ZESA ATS switchover blind spot & `90.0 s` contaminated diesel window (`SYS-02` `ZesaGridController` compatible).
- **Supported Missions**: `M01`, `M02`, `M11`, `M14`, `M22`, `M27`.

---

## 1. Delivered Architecture & File Map (26 Files)

### Reference Manifest & Zone Controller (`LOC02-A01`, `LOC02-A02`)
- `assets/references/LOC-02/loc02_media_manifest.json` — Verified Harare Avenues architectural & street-level reference manifest (1950s–70s walk-up flats, fire escapes, JoJo tanks, Greenwood Park, Baines Medical Strip, Jacaranda corridors).
- `scenes/world/zones/avenues_loc02/zone_root_avenues.tscn` — Root container (`ZoneRoot_Avenues`) mounting all sub-scenes within `AABB(Vector3(-750, -25, -1350), Vector3(1400, 180, 1200))`.
- `scripts/world/avenues_loc02/avenues_zone_controller.gd` — Streaming/LOD/interior activation controller for `ZoneRoot_Avenues`.
- `scripts/world/avenues_loc02/avenues_filler_stripper.gd` — Runtime filler-flat stripper clearing legacy placeholder blocks inside Avenues bounds.

### 1950s–70s Walk-Up Apartment Blocks & Rooftop Traversal (`LOC02-A03`, `LOC02-A04`)
- `scenes/world/zones/avenues_loc02/avenues_walkup_blocks.tscn` — Places `ChitepoCourt`, `TongogaraMansions`, `FifeLodge`, and `MazoweFlats` with Layer-1 colliders, rooftop/balcony markers, and GLB mount sockets.
- `data/zones/loc02_avenues_walkups.json` — Block metadata, stucco/face-brick palettes, coordinates, and mission links.
- `assets/blender/avenues_loc02/build_avenues_walkup_pbr.py` — Headless Blender PBR generator (`18m × 12m × 13.5m` 4-story walk-up, recessed balconies, iron railings, louvered windows, rear breeze-block stairwell core). **Verified locally in Blender -> `avenues_walkup_block.glb` (318 KB).**
- `scenes/world/zones/avenues_loc02/avenues_fire_escapes_rooftops.tscn` — Exterior zigzag fire escapes (landings `3.2m`, `6.4m`, `9.6m`, `12.8m`), drop-down ladder pivot, rooftop JoJo water tank platform, and stealth cover markers.
- `scripts/world/avenues_loc02/fire_escape_traversal.gd` — Strictly-typed climb-area entry, drop-ladder release (`M01`/`M14` escapes), rooftop vantage detection, and Bench Vision highlight hook.
- `assets/blender/avenues_loc02/build_fire_escape_watertank_pbr.py` — Headless Blender PBR generator for steel zigzag fire escape + 5000L ribbed dark-green JoJo tank & galvanized pipework. **Verified locally in Blender -> `avenues_fire_escape_tank.glb` (259 KB).**

### Hero Interiors (`LOC02-A05`, `LOC02-A06`)
- `scenes/world/zones/avenues_loc02/flat_3b_safehouse.tscn` & `scripts/world/avenues_loc02/flat_3b_safehouse_controller.gd` — Flat 3B Safehouse interior (`9m × 7m × 3m`) with 6 interactive Area3D sockets (`BedRestSocket`, `WardrobeOutfitSocket`, `MissionCorkboardSocket`, `ContrabandStashSocket`, `BalconyOverlookSocket`, `FireEscapeWindowSocket`) and ZESA blackout inverter/candle fallback lighting.
- `assets/blender/avenues_loc02/build_flat_3b_safehouse_pbr.py` — Headless Blender PBR generator for Flat 3B cutaway room shell, parquet floor, mission corkboard, furniture, and wall inverter unit. **Verified locally in Blender -> `flat_3b_safehouse.glb` (56 KB).**
- `scenes/world/zones/avenues_loc02/kings_cutz_barbershop.tscn` & `scripts/world/avenues_loc02/kings_cutz_controller.gd` — King's Cutz Barbershop interior & storefront (`8m × 6.5m × 3.2m`) with 4 interactive Area3D sockets (`BarberChairSocket`, `StreetIntelRadioSocket`, `BackroomMeetSocket`, `ShopfrontEntrySocket`), Avenues rumor feed, `M01`/`M02`/`M14` triggers, and ZESA blackout emergency LED fallback.
- `assets/blender/avenues_loc02/build_kings_cutz_pbr.py` — Headless Blender PBR generator for King's Cutz tiled floor, green/gold/black accent wall, 3 barber chairs, framed mirrors, waiting bench, stereo, back-room door, and barber pole. **Verified locally in Blender -> `kings_cutz_barbershop.glb` (134 KB).**

### Corridors, ZESA Grid, Mission Sockets & Ambience (`LOC02-A07` .. `LOC02-A10`)
- `scenes/world/zones/avenues_loc02/avenues_corridors_greenwood.tscn` & `data/zones/loc02_avenues_corridors.json` — Herbert Chitepo Ave, Fife Ave, Baines Ave (Medical Strip), Josiah Tongogara Ave, Mazowe St, Blakiston St, Jacaranda canopies, streetlight circuits, curb cutouts, and Greenwood Park perimeter/stealth sightlines.
- `scenes/world/zones/avenues_loc02/zesa_avenues_grid.tscn` & `scripts/world/avenues_loc02/zesa_avenues_bridge.gd` — `SYS-02` `ZesaGridController` bridge enforcing exact `12.0 s` ATS blind spot & `90.0 s` contaminated diesel window on Baines/Fife Medical Strip gensets, instant `0.0 s` battery inverter kick-in at Flat 3B & King's Cutz, and stairwell dimming.
- `scripts/world/avenues_loc02/avenues_mission_socket_registry.gd` & `data/zones/loc02_avenues_mission_sockets.json` — 18 mission sockets across `M01`, `M02`, `M11`, `M14`, `M22`, `M27` with 4-Tier Shadow Heat tiers and Bench Vision tag queries.
- `scenes/world/zones/avenues_loc02/avenues_ambience_crowd_rig.tscn`, `scripts/world/avenues_loc02/avenues_ambience_audio_rig.gd`, & `data/zones/loc02_avenues_ambience_locomotion.json` — 5 spatial `AudioStreamPlayer3D` zones (Jacaranda wind/birds, Chitepo traffic, King's Cutz Zimdancehall/radio spillover, diesel/inverter blackout hum, Greenwood Park) and 4 pedestrian crowd patrol curves.

---

## 2. Blender Bake Commands (Headless Reproducibility)

Run from repository root with Blender 3.x/4.x to regenerate all 4 `.glb` assets under `assets/models/avenues_loc02/`:

```bash
blender --background --python assets/blender/avenues_loc02/build_avenues_walkup_pbr.py -- --out assets/models/avenues_loc02/avenues_walkup_block.glb
blender --background --python assets/blender/avenues_loc02/build_fire_escape_watertank_pbr.py -- --out assets/models/avenues_loc02/avenues_fire_escape_tank.glb
blender --background --python assets/blender/avenues_loc02/build_flat_3b_safehouse_pbr.py -- --out assets/models/avenues_loc02/flat_3b_safehouse.glb
blender --background --python assets/blender/avenues_loc02/build_kings_cutz_pbr.py -- --out assets/models/avenues_loc02/kings_cutz_barbershop.glb
```

## 3. Downstream Integration Notes
- **`SYS-02` (`ZesaGridController`)**: `ZesaAvenuesBridge` auto-registers `avenues_residential` and `avenues_baines_medical` (`avenues_baines_genset`) on `_ready()` if not already present, and subscribes to `district_power_changed`, `switchover_started`, `generator_online`, `generator_failed`, and `blind_spot_changed`.
- **Mission Scripts (`M01`, `M02`, `M11`, `M14`, `M22`, `M27`)**: Query `AvenuesMissionSocketRegistry.get_sockets_for_mission(mission_id)` and `get_sockets_by_bench_tag(tag)` for exact world positions and facing yaw.
## High-Detail Poly Haven CC0 Photogrammetry & PBR Upgrade (Verified 2026-12-18)
All four Blender generation scripts under `assets/blender/avenues_loc02/` were upgraded from placeholder primitives to photorealistic Cycles-verified CC0 PBR assets using real Harare Avenues architectural references and no-sign-in Poly Haven CC0 photogrammetry models and 1K–2K PBR texture maps:

1. **`build_avenues_walkup_pbr.py`** (`avenues_walkup_block.glb`, 18 MB, 74,226 verts / 68,212 faces):
   - Poly Haven CC0 textures: `beige_wall_001`, `brick_wall_001`, `chipped_concrete`, `metal_plate_02`, `corrugated_iron`.
2. **`build_fire_escape_watertank_pbr.py`** (`avenues_fire_escape_tank.glb`, 15 MB, 24,691 verts / 20,814 faces):
   - Poly Haven CC0 textures: `metal_plate_02`, `metal_grate_rusty`, `chipped_concrete`, `metal_plate`, `corrugated_iron`.
3. **`build_flat_3b_safehouse_pbr.py`** (`flat_3b_safehouse.glb`, 41 MB, 306,758 verts / 404,510 faces):
   - 17 Poly Haven CC0 photogrammetry models: `GothicBed_01`, `ClassicNightstand_01`, `alarm_clock_01`, `GothicCabinet_01`, `Sofa_01`, `ArmChair_01`, `CoffeeTable_01`, `Shelf_01`, `book_encyclopedia_set_01`, `Lantern_01`, `clipboard`, `classic_laptop`, `potted_plant_01`, `potted_plant_04`, `wooden_crate_01`, `ammo_box` (x2), `vintage_electric_kettle`.
   - Poly Haven CC0 textures: `herringbone_parquet`, `beige_wall_002`, `brown_floor_tiles`, `oak_wood_planks`, `metal_plate_02`.
4. **`build_kings_cutz_pbr.py`** (`kings_cutz_barbershop.glb`, 27 MB, 111,779 verts / 138,993 faces):
   - Poly Haven CC0 photogrammetry models: `BarberShopChair_01` (x3), `boombox`, `Sofa_01`, `WoodenTable_02`, `anthurium_botany_01`, `Shelf_01`, `all_purpose_cleaner` (x3), `bleach_bottle` (x2), `alarm_clock_01`.
   - Poly Haven CC0 textures: `checkered_pavement_tiles`, `beige_wall_001`, `brick_wall_001`, `dark_wooden_planks`, `metal_plate_02`, `granite_tile`.

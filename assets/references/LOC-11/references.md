# LOC-11 — South High Density Architectural Reference Brief (Harare & Chitungwiza, Zimbabwe)

**Zone:** `ZoneRoot_SouthHighDensity` (Seke Rd Corridor into Chitungwiza Unit L, Glen View Area 8 High-Density Homes & Durawalls, KuGusha Christmas Lights Festive Night-Drive Corridor)  
**Target PBR Assets:**  
- `assets/models/south_high_density_loc11/chitungwiza_glenview_pbr.glb`  
- `assets/models/south_high_density_loc11/kugusha_lights_corridor_pbr.glb`  
**Missions Supported:** `M15` (Chitungwiza Ghost — retired kernel engineer's rig), `S02_01`–`S02_04` (Glen View Area 8 / South High Density arc), `S03_01` (Seke Rd / Unit L contact), `S07_03` / `NITE-03` (KuGusha Christmas Lights Festive Run)  
**Real-Reference Verification Pass:** `2026-12-18` (100% CC0 image-based PBR Diffuse + Normal + Roughness textures packed into GLBs; zero untextured materials, zero low-poly vehicles, zero icosphere/blob trees)

---

## 1. Seke Road Corridor into Chitungwiza Unit L (Harare–Chitungwiza Artery)
- **Verified Harare–Chitungwiza Reference:** Seke Road (66.5 km Harare–Seke–Chitungwiza commuter artery connecting Harare CBD/Msasa/Hatfield south across the Manyame River into Chitungwiza's Seke Units A–P, including Unit L near Unit L Clinic and Unit L Shopping Centre).
- **Roadway & Verge Character:** Two-lane weathered dark asphalt (`asphalt_02`) with patched edges, concrete kerb segments, wide compacted Harare red-earth verges (`red_dirt_mud_01` / `red_laterite_soil_stones`), informal kombi lay-by bays (represented by clean `Marker3D` anchors in Godot — zero low-poly vehicle meshes), ZESA timber and concrete utility poles with overhead low-voltage conductors, and roadside corrugated-iron tuckshops/airtime booths.
- **Chitungwiza Unit L Residential Typology:** Compact `200m²–300m²` council-cession and title-deed high-density stands. Single-storey 3–4 bedroom family homes built in face-brick (`red_brick_03` / `red_brick_plaster_patch_02`) and rough-plastered masonry (`painted_plaster_wall`, `yellow_plaster_02`), grounded on `35cm` charcoal-black foundation plinths, topped with corrugated-iron / IBR pitched roofs (`corrugated_iron_02` / `rusty_corrugated_iron`), galvanized rooftop solar geysers, and black JoJo water tanks on welded steel angle-iron towers.
- **Retired Kernel Engineer's Corner Stand & Veranda/Interior Hook (`M15`):**
  - Fortified Unit L corner homestead enclosed by a `2.0m` sectional precast concrete durawall (`concrete_brick_wall_001` / `dirty_concrete`) with capped piers and a heavy sliding steel driveway gate.
  - Deep shaded front veranda (`stoep`) enclosed by white welded steel burglar grilles, recessed steel casement windows with slate sills, a wall-mounted solar inverter & lithium/lead-acid battery bank enclosure for ZESA outage resilience, and a roof-mounted Yagi directional antenna + small mesh dish.
  - Open veranda doorway and interior hook bay exposing a glowing multi-monitor / rack-mounted Linux kernel workstation bench (`ChitungwizaKernelRigInteriorHook`).
- **Verification Render:** `assets/renders/loc11/closeup_chitungwiza_glenview_day.png`

---

## 2. Glen View Area 8 High-Density Homes, Durawalls & Timber-Craft Edge
- **Verified Harare Reference:** Glen View Area 8 (south-western Harare high-density suburb famous for its densely packed residential stands and the sprawling Area 8 informal furniture manufacturing and timber-trading hub along 111th Crescent / 23rd Street).
- **Residential & Boundary Architecture:** Tight rectilinear high-density stands bordered by `1.8m–2.2m` sectional precast concrete durawalls (vertical ribbed concrete posts + horizontal slab panels + concrete coping caps) and welded steel pedestrian/driveway gates. Homes mix cream/ochre rough plaster, exposed red brick, corrugated-iron and oxide-red pitched roofs, steel burglar bars, and concrete stoep aprons.
- **Area 8 Craft & Furniture Edge:** Open-sided corrugated-iron carpentry lean-to sheds with timber rafters (`brown_planks_03` / `weathered_planks`), stacked hardwood planks and furniture frames, heavy timber workbenches, and dusty red-earth forecourts worn smooth by foot traffic and handcarts.
- **Verification Render:** `assets/renders/loc11/closeup_chitungwiza_glenview_day.png`

---

## 3. KuGusha Christmas Lights Festive Night-Drive Corridor (`S07_03` / `NITE-03`)
- **Verified Harare Festive Tradition Reference:** Harare's iconic December Christmas lights night-drive tradition (annual festive lights runs, residential & shopping-centre December lighting displays, and lively high-density December night street corridors).
- **Corridor Streetscape:** Dark weathered asphalt night-drive avenue flanked by ZESA utility poles, welded steel overhead festive gantries, high-density durawalls, and decorated home verandas.
- **Overhead Festive String Lights:** Sagging catenary cables criss-crossing the road every `7m–9m`, strung with dense warm-gold, ruby-red, emerald-green, and ice-blue festive bulb clusters plus illuminated overhead December star/arch frames that cast rich colored specular reflections across the asphalt.
- **Roadside Stalls & Generator Switchover:** Four timber-and-corrugated-iron festive roadside stalls (cold drinks, braai snacks, glowing string-lit canopies, stacked crates) paired with caged portable diesel/petrol backup generators and heavy rubberized power-distribution cables.
- **ZESA Blackout vs. Generator Switchover Gameplay Hook:** When ZESA municipal grid power drops, all ZESA corridor streetlamps cut out immediately while the KuGusha festive string lights and stall bulbs dip into a brief `2.0s` blackout window before roadside backup generators spin up and re-energize the festive corridor — creating the timed stealth/dead-drop and roof-relay climb window for `S07_03` (`NITE-03`).
- **Verification Render:** `assets/renders/loc11/closeup_kugusha_lights_night.png`

---

## 4. PBR Texture Sources (100% CC0 Poly Haven — Packed in GLBs)
All materials in `chitungwiza_glenview_pbr.glb` and `kugusha_lights_corridor_pbr.glb` use verified CC0 Poly Haven 1K PBR texture triplets (`_diff_1k.jpg`, `_nor_gl_1k.jpg`, `_rough_1k.jpg`) already mirrored in `assets/textures/`:
- `asphalt_02`, `red_dirt_mud_01`, `dirty_concrete`, `concrete_brick_wall_001`
- `painted_plaster_wall`, `yellow_plaster_02`, `red_brick_plaster_patch_02`, `red_brick_03`
- `corrugated_iron_02`, `rusty_corrugated_iron`, `rusty_metal_02`, `blue_metal_plate`, `green_metal_rust`
- `brown_planks_03`, `long_white_tiles`

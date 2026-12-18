# VEH-03 — Syndicate White Toyota Hilux GD-6 Twin-Cab Reference Brief (Harare, Zimbabwe)

**Asset ID:** `VEH-03`  
**Target PBR GLB:** `assets/models/vehicles/veh03_hilux_gd6_pbr.glb`  
**Godot Scene:** `scenes/vehicles/veh03_hilux_gd6.tscn`  
**Role:** Syndicate surveillance, Tier 1–3 Shadow Heat AI pursuit & cordon bakkie (`SYS-03`), featuring an interactable left-rear fuel flap sabotage hook.  
**Real-Reference Rebuild:** `2026-12-18` (1-to-1 matched to real Toyota Hilux 2.8 GD-6 Raider Double-Cab photo; beveled multi-station automotive surfaces + weighted normals; 100% packed CC0 PBR Diffuse + Normal + Roughness textures; zero untextured materials).

---

## 1. Primary Real Reference Media (Photo, Video & Ambience)
- **Primary 1:1 Reference Photo (Local):** `assets/references/VEH-03/ref_photos/toyota_hilux_gd6.jpg` (Glacier White 8th-gen Toyota Hilux 2.8 GD-6 Raider Double-Cab: wide black hexagonal grille, swept LED headlights with DRLs, tubular chrome nudge-bar/bull-bar with lower bash plate & twin round spotlights, deep vertical recessed fog-lamp pods with chrome C-bezels, black bonnet guard, body-colored sculpted wheel-arch flares, chrome mirrors & door handles, tubular chrome side steps, black lower door rub-strips, gloss-black multi-spoke off-road alloys with silver beadlock bolts & chunky A/T tires).
- **Real-World Proportions & Spec Sources:**
  - Toyota Hilux 2.8 GD-6 Double-Cab Legend/Raider road-test dimensions (`5,325 mm` L × `1,855 mm` W × `1,815 mm` H, `3,085 mm` wheelbase, `310 mm` ground clearance): `https://www.carmag.co.za/car-reviews/road-tests/test-figures-new-toyota-hilux-2-8gd-6-double-cab-legend-4x4/` and `https://www.carsguide.com.au/toyota/hilux/car-dimensions/2020`
  - Harare 4x4 bull-bar, roll-bar, side-step & smash-and-grab tinting trim references: `https://www.transhomeauto.co.zw/accessories` and `https://autoworld4x4.co.zw/styling-accessories/`
  - Zimbabwe post-2006 vehicle registration plate format (white reflective front, yellow reflective rear, black alphanumeric + `ZW` emblem): `https://en.wikipedia.org/wiki/Vehicle_registration_plates_of_Zimbabwe`
- **Reference Video & Sound/Ambience Pointers (Harare Syndicate Patrol):**
  - Toyota Hilux 2.8 GD-6 1GD-FTV 2.8L turbodiesel idle, turbo-spool, and aggressive hard-acceleration exhaust note (low-RPM diesel clatter transitioning to pressurized whistle on Tier 2/3 pursuit).
  - Harare urban corridor ambience: Samora Machel Ave / Borrowdale Rd tarmac tire roar, highveld sunlight glare on white clearcoat, and subtle red-earth dust plumes kicked up from unpaved shoulders.

---

## 2. 1-to-1 Automotive Proportions & Modeling Spec
- **Length:** `5.325 m` (body `-2.560 m` to `+2.580 m`, bull-bar tip `+2.700 m`)
- **Width:** `1.855 m` body (`1.930 m` across sculpted wheel-arch flares)
- **Height:** `1.815 m` roof crown (`0.310 m` ground clearance)
- **Wheelbase:** `3.085 m` (front axle `Y = +1.545 m`, rear axle `Y = -1.540 m`, wheel center `Z = 0.395 m`)
- **Geometry Discipline:** Multi-station automotive lofted hood/cab + separate open loadbox with ribbed matte-black bedliner, crisp shoulder crease, beveled edges + `WeightedNormal` modifier + `Auto Smooth`, zero blobby Subsurf.
- **Fascia & Trim:** Hexagonal black-and-chrome grille with Toyota oval badge, swept sharp LED projector headlights + DRL bars, tubular chrome steel bull-bar / nudge-bar with lower bash plate & twin auxiliary spotlights, deep recessed vertical fog-lamp pods, black bonnet guard, tubular chrome side steps, chrome wing mirrors & door handles, dark Syndicate-tinted glass with visible RHD interior silhouettes, black multi-spoke 6-lug alloys with silver beadlock bolts + visible brake rotors & calipers, and hinged `Hilux_FuelFlap_Interactable` on the left-rear bed flank.
- **Paint & Weathering:** Glossy Syndicate White clearcoat PBR (`Clearcoat = 1.0`) with subtle Harare red-dust lower-sill weathering (`Z = 0.34–0.58 m`).

---

## 3. Verification Renders & Comparison Board
- `assets/renders/veh03/veh03_hilux_hero_3q.png` (1280×720 Cycles front 3/4 hero view on Harare tarmac)
- `assets/renders/veh03/veh03_hilux_rear_fuelflap_detail.png` (1280×720 Cycles rear-left 3/4 loadbox & interactable fuel-flap detail view)
- Comparison Board: `ref_comparison_VEH03.png` (side-by-side `toyota_hilux_gd6.jpg` vs 3D Cycles hero render)

---

## 4. Artist-Modeled Base Mesh Attribution & Syndicate Upgrade
- **Base 3D Vehicle Mesh:** Staged real artist-modeled Toyota Hilux Double-Cab GLB (`toyota-hilux.glb`, decompressed from `EXT_meshopt_compression` via `gltfpack` and imported directly into Blender 5.0.1 with zero procedural body replacement).
- **Normalization & Syndicate Customizations:** Scaled to exact `5.325 m` length (`X = 0`, `Y = 0`, tires resting at `Z = 0.000 m`, Front = `+Y`), upgraded to Syndicate Gloss White automotive clearcoat (`Coat Weight = 1.0`) and dark privacy-tinted cabin glass, fitted with a tubular polished-chrome steel nudge/bull-bar with twin amber spotlights & brushed-steel bash plate, Zimbabwe license plates (`AFB 4821` white front / yellow rear), and articulated `Hilux_FuelFlap_Interactable` node aligned directly over the left-rear fuel door (`X = -0.972 m, Y = -1.04 m, Z = 0.99 m`).
- **Final GLB Audit:** `15,396,088` bytes (`14.68 MB`, `< 15 MB`), `9` meshes, `262,260` triangles, `29` exported PBR materials (`87` packed texture images, `0` untextured materials).

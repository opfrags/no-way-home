# Handoff — `BLDG-01` (`sprite-antigravity`): Eastgate Centre High-Detail Biomimetic Facade, Walkable Glass Atrium & Real Furnished Harare Stores

## Metadata (`AGENTS.md` Section 8)
- **Task:** `BLDG-01` — Eastgate Centre Biomimetic Facade & Walkable Glass Atrium Interior Lookalike
- **Owner / Agent:** `sprite-antigravity`
- **Branch:** `agent/sprite-antigravity/BLDG-01`
- **Scope Compliance:** Edited only `BLDG-01` assigned paths (`assets/landmarks/eastgate_centre/`, `scenes/zones/central_harare/eastgate_fourth_st/`, `HANDOFFS/BLDG-01.md`). Zero edits to shared engine files (`scripts/map/**`, `scripts/player/**`, `tests/**`, `project.godot`), zero edits to `V11-*`/`V15-*`/`LOC-*` locked files, and zero edits to `MAP-28`/`#41` entrance claims in `eastgate_fourth_st.tscn`. No `private_content/` or third-party 3D assets used.

---

## 1. Real Harare Architectural & Retail Reference Lock
Built directly from real Harare photography of **Eastgate Centre** (Mick Pearce / Ove Arup, 1996) including close-up crops of the ground-floor atrium retail arcade and street shopfronts:
- **Street-Level & Corner Exterior (`Eastgate_05` / `Eastgate_01` / `Eastgate_Centre__Harare__Zimbabwe.jpg`):**
  - Deep cantilevered precast reconstructed-stone horizontal overhangs across all 7 upper storeys, studded with rhythmic beveled crenellated "teeth" and scalloped underside corbels shielding warm rust-terracotta brick walls and tall recessed dark-mullioned windows.
  - Rusticated alternating stone quoin corner spines, recessed corner balconies with greenery, and perforated slotted concrete vertical stair towers on East & West elevations.
  - Four full-height projecting double-depth `X`-braced precast concrete pier towers with notched quoin jambs, stepped crenellated crowns, and roof masts.
  - Vertical circular steel trellis ring columns wrapped in delicate individual leaf-card climbing vines (with Harare flowering accents).
  - Ground-floor projecting sage-green steel podium canopy wrapping the street facades, crowned with Eastgate's signature **flared conical woven-steel basket sculptures**, miniature stone chimney-cap turrets, `X`-lattice podium parapets, and flagpoles.
  - Burnt red-terracotta sloped mansard roof parapet, **32 smooth 24-segment banded terracotta-brick exhaust chimneys** with mushroom-flared concrete crowns, and alternating triangular sawtooth glazed ventilation prisms.
- **Walkable Central Glass Atrium (`Zimbabwe_Harare_Eastgate_Shopping_Mall.jpg`):**
  - Glossy 1024px diagonal cream & dusty-terracotta terrazzo concourse floor with charcoal granite diamond inlays (open 16 m E/W portals + open 10 m N/S cross-arcades).
  - Real 3-piece bolted sage-green steel I-beam trusses & suspended skybridges with dense vertical pickets & gridded translucent undersides, open steel stairs with aluminum tread nosings, central mint-sage elevator tower, dark-granite water fountains, slatted waste bins, and **delicate multi-branch individual leaf-card indoor ficus trees** (zero sphere/cone trees).
- **Real Harare Ground-Floor Stores & Walk-In Furnished Interiors (`crop_atrium_shops.png` & `crop_street_shops.png`):**
  - Alternating banded terracotta-brick & precast stone quoin arcade piers, continuous sleek blue-slate sloped ribbed atrium canopy, double wavy steel sign brackets, printed sage-green rimmed circular hanging blade signs, smooth spherical frosted globe sconces, unobstructed albedo-backlit store fascia banners, and crystal-clear (`Alpha = 0.07`, `IOR = 1.10`) multi-pane display glass with textured plaster walls & 60×60 cm ceramic tile floors.
  - **4 truly walkable 4.6 × 5.6 m flagship stores** with open 2.16 m wide doorways, flanking potted ficus plants, and carved colliders directly off the atrium:
    1. **`HI-FI & APPLIANCES`** (`KENSWOOD HI-FI` homage — dark walnut slatwall feature back-wall, illuminated header board, 3 glowing 4K demo TVs, floor-standing tower speakers with circular woofer/tweeter cones & silver amp stacks, walnut slatted sales counter with glass vitrine & POS checkout, vertical dark window pylon)
    2. **`EASTGATE CAFE`** (wood/granite espresso counter, glass pastry case, backlit menu board, side-wall coffee shelves, indoor bistro tables, stools & spherical pendant globes)
    3. **`HARARE BOUTIQUE`** (chrome garment rails lined with colorful apparel, front-window display mannequins on granite pedestals, folded-goods island, checkout counter)
    4. **`ZIMTECH MOBILE`** (blue tech wall, glowing HD promo displays, glass smartphone showcase counters & repair bench)
  - **5 additional fully-dressed crystal-clear Harare retail typologies** with side-wall shelves & front-window risers across the remaining atrium & street bays: **`EASTGATE PHARMACY`** (green cross + stocked medicine shelves + front wellness display), **`FOOTWEAR & SHOES`** (`ZIM SHOES` — side/rear shoe racks + stepped front-window shoe riser + try-on benches), **`HARARE BOOKSHOP`** (floor-to-ceiling packed bookcases on rear & side walls + bestseller display table), **`EASTGATE GRILL`** (backlit menu board + stainless pass-through + counter), and **`CBD BANK & FOREX`** (navy/brass teller cubicles + recessed glowing ATM kiosk).

---

## 2. Files Created / Modified
- `assets/landmarks/eastgate_centre/build_eastgate_centre_blender.py` — High-detail headless Blender 4.3 (`bpy`) PBR generator (`52` PBR materials, `307,368` tris, pure-numpy signage/blade/TV-screen renderer, albedo-driven sign backlighting, O(1) beveled stone, leaf-card foliage, 9 real retail interior builders, and deterministic `<= 2.1 MB` modular `.glb` part exporter).
- `assets/landmarks/eastgate_centre/parts/eastgate_part_01.glb` .. `eastgate_part_21.glb` — 21 modular glTF 2.0 `.glb` parts (`23.4 MB` total, max part `2.1 MB`, `58` meshes, `52` PBR materials, `307,368` triangles, `0` missing materials).
- `scenes/zones/central_harare/eastgate_fourth_st/eastgate_fourth_st_dressing.gd` — Wired `EastgateBiomimeticCentre` to instantiate all 21 modular `.glb` parts with `walkable_eastgate_atrium` colliders (open E/W portals, open N/S cross-arcades, AND 4 carved walk-in flagship store alcoves with 2.16 m wide open doorways), 4-strip perimeter sidewalk ring, podium-aligned street lights/bollards, and interior atrium + walk-in store `OmniLight3D` fixtures.
- `HANDOFFS/BLDG-01.md` — This handoff note.

---

## 3. Verification Commands & Real Measured Results (Godot `4.3.stable.official.77dcf97d8`)

1. **Blender 4.3.2 Export & 1280×720 Cycles AgX Renders:**
   - Exit `0` — `21` modular `.glb` parts (`23.4 MB` total, max `2.1 MB`), `307,368` triangles, `52` PBR materials; exterior corner, roofline/chimneys, atrium overview, atrium retail arcade, walk-in `HI-FI & APPLIANCES` interior, and street shopfront shots visually verified against real Harare Eastgate reference crops.
2. **Godot 4.3 Modular GLB Audit:**
   - Exit `0` — `PARTS=21 MESHES=58 SURFACES=58 TRIANGLES=307368 MISSING_MAT=0`.
3. **Godot 4.3 Core Test Suite:**
   - `godot4 --headless --fixed-fps 60 --path . res://tests/core_tests.tscn`
   - Result: **PASS — `42 checks, 0 failures`**.
4. **Solo + 2-Player Co-op Atrium & Walk-In Store Physics Proof:**
   - `godot4 --headless --fixed-fps 60 --path . --script test_eastgate_walkthrough.gd`
   - Result: **PASS — `failures=0`**:
     - P1 & P2 grounded outside West/East portals (`Y = 0.140 m`) and walked freely >35 m into the atrium.
     - P1 walked cleanly out the open North cross-arcade onto the street (`Z = -60.02 m`).
     - Solid retail wing stopped P2 accurately at `Z = 7.65 m` (zero clipping).
     - P1 walked straight from the atrium (`Z = -6.0 m`) through the open 2.16 m doorway deep inside the furnished **`HI-FI & APPLIANCES`** store and stopped accurately at the rear wall (`local = (-14.15, 0.14, -13.45)`).

---

## 4. Merge & Pickup Status
- Pushed to `agent/sprite-antigravity/BLDG-01` and merged into `main` via Pull Request (`TASKS.md`, `TASK_LOCKS.json`, and `HANDOFF_LOG.md` updated in sync).
- Next open Priority 1 building lanes: `BLDG-02` (RBZ Tower), `BLDG-03` (National Heroes Acre), `BLDG-04` (Avondale Shopping Centre).

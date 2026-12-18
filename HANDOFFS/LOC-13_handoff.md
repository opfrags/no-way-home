# LOC-13 — Outer Granite (`ZoneRoot_OuterGranite`) Real-Reference PBR Rebuild Handoff

**Date:** `2026-12-18`  
**Status:** Rebuilt to Real-Reference Photorealistic Blender Cycles PBR Standards (`MISSION_TASKBOARD.md` compliant)  
**District:** Epworth Balancing Rocks (Chiremba "Money Rock" Formation), Domboshava Granite Domes, Harare Kopje Overlook, ZINARA Mazowe Rd Tollgate & Mabvuku Quarry  
**Missions Supported:** `M04` (Kopje Triangulation), `M18` (Balancing Act), `M19` (Crusher Run), `M20` (Northbound Toll), `S01_02`–`S01_04` (Echoes of the Bush Parts 2–4)

---

## 1. Real-World Reference Grounding (`assets/references/LOC-13/references.md`)
- Inspected all 3 downloaded anchor photos in `assets/references/LOC-13/ref_photos/`:
  - `epworth_balancing_rocks.jpg` — 4-tier Chiremba/Epworth stacked balancing granite tor formation, tiny contact neck, cantilevered upper-right bulbous prow, top-left counterbalance cap stone, crevice grass tuft, and Highveld bushveld trees/grass.
  - `domboshava_rocks.jpg` — Sweeping whaleback granite dome (dwala) with dark rainwater drainage streaks, ridge tors, and foreground boulders encrusted with bright orange-red crustose lichen (`Caloplaca`) & pale sage foliose lichen.
  - `zinara_tollgate.jpg` — Dark charcoal/black ribbed steel ZINARA booths, off-white roof fascia, bright yellow-framed cashier windows, purple `"Use a Steward Bank POS for your ZINARA payments"` & sky-blue `"EcoCash"` posters, bright yellow concrete crash-barrier islands with red-white side chevrons, bent yellow tubular steel crash hoops, diagonal red-white striped pivoting boom arms, and hooded 2-aspect traffic signal lights.
- Expanded `assets/references/LOC-13/references.md` with the full **50-photo reference slot matrix (`img_01..50.jpg`)**, **9 verified Harare YouTube reference videos**, and **6 field-audio ambience targets (`audio_01..06.wav`)**.

---

## 2. Rebuilt Real-Reference PBR `.glb` Assets (`assets/models/outer_granite_loc13/`)

| Asset | Size | Meshes | Materials | Packed Images | Untextured Materials |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `epworth_kopje_domboshava_pbr.glb` | 18,096 KB | 227 | 12 | 28 | **0** |
| `mazowe_tollgate_quarry_pbr.glb` | 46,581 KB | 218 | 25 | 45 | **0** |

### Highlights
- **`epworth_kopje_domboshava_pbr.glb`** (`assets/blender/outer_granite_loc13/build_epworth_kopje_domboshava.py`):
  - Sculpted 4-tier Chiremba/Epworth Balancing Rocks hero landmark with multi-octave 3D displacement, horizontal joint cleavage, tiny contact neck, overhanging upper-right prow, top-left capstone, and crevice grass tuft.
  - Domboshava foreground boulders with vivid bright orange-red crustose lichen & sage foliose lichen composited over Poly Haven CC0 granite PBR maps + sweeping background whaleback granite dome with perched ridge tors.
  - Harare Kopje dressed-granite steps, circular stone parapet, concrete triangulation pillar, engraved monument plaque, and bronze toposcope dial.
  - 160+ curved savanna grass blade tuft clusters + 10 sculpted multi-level branching Msasa/Acacia trees & 5 bushveld shrubs (**0 icosphere/blob trees**).
- **`mazowe_tollgate_quarry_pbr.glb`** (`assets/blender/outer_granite_loc13/build_mazowe_tollgate_quarry.py`):
  - 3 dark charcoal/black ribbed steel ZINARA toll booths with off-white fascia overhangs, bright yellow-framed cashier windows, and crisp PIL-authored purple **Steward Bank POS** & sky-blue **EcoCash** flanking posters.
  - Bright safety-yellow concrete crash-barrier islands with red-and-white reflective side chevrons + bent yellow tubular steel crash hoops flanking both sides of each island.
  - Diagonal red-and-white striped pivoting boom arms, hooded 2-aspect red/green traffic signals on yellow-banded white gantry poles, overhead **ZINARA • MAZOWE RD TOLLGATE** canopy, weathered highway tarmac with white lane markings, and stepped Mabvuku blasted granite quarry benches, primary jaw-crusher tower, inclined conveyor gallery, aggregate stockpiles, and warning signboard behind.

---

## 3. Cycles 1280×720 Preview Renders & Reference Comparison Board
- `assets/renders/loc13/closeup_epworth_kopje_granite_day.png` *(copied to `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/closeup_epworth_kopje_granite_day.png`)*
- `assets/renders/loc13/closeup_mazowe_tollgate_quarry_day.png` *(copied to `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/closeup_mazowe_tollgate_quarry_day.png`)*
- `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/ref_comparison_LOC13.png` — Side-by-side 1920×1240 Reference Photos vs. Blender Cycles PBR Comparison Board.
- All 3 preview/comparison images were visually inspected and verified for 1-to-1 reference accuracy, calibrated Highveld Nishita sky lighting, and zero alpha/texture defects.

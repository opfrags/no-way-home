# LOC-14 Real-Reference Rebuild Handoff — Lake Chivero, Donnybrook & Old Hararians

**Zone ID:** `LOC-14` (`ZoneRoot_ChiveroLeisure`)  
**Status:** **REBUILT & VERIFIED (Real-Reference Cycles PBR v2.0)**  
**Date:** 2026-12-18  
**Missions Supported:** `M16` (*Waterline*), `S07_02` (*Donnybrook Burnouts* / `NITE-02`), `S07_04` (*Ama2K Fest at Old Hararians* / `NITE-04`)  
**GitHub Push:** Not pushed (per directive).

---

## 1. Real-World Reference Grounding Completed
- Inspected real local reference photographs:
  - `assets/references/LOC-14/ref_photos/lake_chivero_lodge.jpg` (triple steep A-frame thatched roof, horizontal timber-slat gables, central dark-framed glass atrium gable, Zimbabwe natural stone masonry, 4-step circular stone entry stairs with twin white urn planters, front hedges & branching Msasa trees).
  - `assets/references/LOC-14/ref_photos/donnybrook_track.jpg` (Donnybrook Raceway Harare 9-turn circuit & infield spinning layout).
- Expanded `assets/references/LOC-14/references.md` with the full **50-photo slot breakdown** (`img_01..50.jpg` across Architecture/Streets, Interiors/ZESA Blackout Lighting, Props/Signage/Road Wear, Vehicles/Traffic, Characters/Crowd Motion) plus **10 verified real YouTube reference videos** (`vid_01..10`) and **6 field-audio ambience targets** (`audio_01..06`).

---

## 2. Rebuilt Real-Reference CC0 PBR GLBs (0 Untextured Materials Verified)
All three GLBs were rebuilt in Blender 3.4.1 with 100% Poly Haven CC0 PBR texture sets (`reed_roof_04`, `rock_wall_04`, `weathered_brown_planks`, `asphalt_02`, `rubber_tiles`, `metal_plate`, `corrugated_iron`, `concrete_wall_008`, `leafy_grass`, `bark_brown_02`, `red_laterite_soil_stones`) plus high-res composited PBR maps (burnout skidmarks, `"AMA2K FEST — HARARE"` LED wall, Donnybrook sponsor banners, Lake Chivero water ripples). Written to both `assets/models/chivero_leisure_loc14/` and `assets/models/chivero_events_loc14/`:

| GLB Asset | Size | Meshes | Embedded Images | Materials | Untextured Materials | Key Reference Fidelity |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| `lake_chivero_lodge_pbr.glb` | 9.97 MB | 628 | 29 | 15 | **0** | 1-to-1 match to `lake_chivero_lodge.jpg`: triple steep A-frame thatched roofs with scalloped eaves, horizontal timber-slat gables, central dark-framed glass atrium gable, rough Zimbabwe natural stone masonry walls + red fire extinguisher pier, 4-step circular stone entry stairs with twin white urns, weathered timber lakeside deck & pier on pilings over reflective Lake Chivero water, tall swaying reeds/papyrus, and branching Msasa trees. |
| `donnybrook_burnouts_pbr.glb` | 11.29 MB | 235 | 26 | 13 | **0** | Dark rubber-scarred tarmac spinning pit with layered circular burnout donut skidmarks, red-and-white motorsport apex kerbs, 3-high interlocking red-and-white stacked tyre safety barriers, precast Jersey walls, galvanized steel catch fencing, 4 lattice stadium floodlight towers, 5-tier concrete spectator grandstand with corrugated canopy & timing box, and non-mirrored `DONNYBROOK RACEWAY` sponsor banners. |
| `old_hararians_stage_pbr.glb` | 6.70 MB | 122 | 20 | 11 | **0** | Authentic Ama2K Fest mainstage at Old Hararians Sports Club (Milton Park): true 3D open-lattice heavy aluminum box-truss 4-tower rig & roof grid, glowing `AMA2K FEST — HARARE` LED backdrop wall + flanking IMAG screens, J-curved hung line-array PA speaker stacks & ground subwoofers, central DJ/performer booth & monitor wedges, steel front-of-house mojo barricade, and backstage silenced yellow diesel generator enclosure with cable ramps. |

---

## 3. Cycles 1280×720 Previews & Comparison Board (Visually Inspected)
- **Daytime Lake Chivero Lodge:**
  - `assets/renders/loc14/closeup_chivero_lodge_day.png`
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/closeup_chivero_lodge_day.png`
- **Dusk Donnybrook Burnouts & Old Hararians Ama2K Fest Stage:**
  - `assets/renders/loc14/closeup_donnybrook_oh_stage_dusk.png`
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/closeup_donnybrook_oh_stage_dusk.png`
- **Side-by-Side Reference vs 3D Render Comparison Board (1920×1280):**
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/ref_comparison_LOC14.png`

*(Note: Debian's system Blender 3.4.1 build is compiled without OpenImageDenoise; Cycles renders were clamped and denoised via OpenCV `fastNlMeansDenoisingColored` post-pass for clean, artifact-free 1280×720 output.)*

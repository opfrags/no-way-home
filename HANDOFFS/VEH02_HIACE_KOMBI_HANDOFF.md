# VEH-02: Toyota HiAce (H200) Harare Kombi — Asset Handoff

**Project:** No Way Home (Harare, Zimbabwe) — Godot 4.3 + Blender 5.0 PBR
**Date:** 2026-12-18
**Asset Status:** Upgraded to real artist-modeled 2012 Toyota HiAce H200 mesh + 2K PBR textures + Harare Kombi customizations (visually verified via Cycles OIDN renders & side-by-side reference comparison board).

## 1. Real-Mesh Upgrade Summary
- **Base Mesh Source:** `/dev/shm/real_cars_cache/hiace/cadnav.com_model/Models_G0404A514/Toyota HiAce.obj` (imported via `bpy.ops.wm.obj_import` in Blender 5.0.1, keeping the real curved HiAce van body, chrome grille, crystal headlights, semi-transparent glass, full 15-seater interior, and Toyota alloy wheels intact).
- **Normalized Dimensions & Orientation:**
  - Length: **4.695 m** (normalized from raw OBJ; Width 1.953 m, Height 1.996 m).
  - Centered at `X = 0, Y = 0`, tires resting cleanly on `Z = 0`.
  - Front nose faces `+Y` in Blender (exports to `-Z` forward in Godot 4.3, matching `ZimVehicleController`).
- **Real PBR Textures Wired:**
  - `Mat_HiAce_Body_Paint`: glossy white Harare Kombi clearcoat (`paint_white_albedo.png` + `Body_Metallic.png` + `Body_Normal_OpenGL.png`).
  - `Mat_HiAce_Glass`: `Glass_Base_Color.png` + `Glass_Metallic.png` + `Glass_Roughness.png` + `Glass_Opacity.png` + `Glass_Normal_OpenGL.png`.
  - `Mat_HiAce_Interior_Trim`: `Interior_Base_Color.png` + `Interior_Metallic.png` + `Interior_Roughness.png` + `Interior_Normal_OpenGL.png`.
- **Harare Kombi Customizations (Flush on Real Mesh):**
  - `Kombi_Livery_Stripe_Left` & `Kombi_Livery_Stripe_Right` (`Mat_Livery_Stripe`): shrinkwrap-projected Harare green/gold/red `"MBARE - COPACABANA - CBD"` flank livery stripes.
  - `Kombi_Windscreen_Route_Placard` (`Mat_Route_Board`): `"MBARE - COPACABANA - CBD"` windscreen route placard seated behind the lower windshield glass.
  - `Zim_License_Plate_Front` & `Zim_License_Plate_Rear` (`Mat_Zim_Plate_Front`, `Mat_Zim_Plate_Rear`): raycast-fitted Zimbabwe PSV plates (`AFH 4821` front white / rear yellow).

## 2. Binary GLB Audit (`assets/models/vehicles/veh02_hiace_kombi_pbr.glb`)
- **File Size:** `11.59 MB` (`12,150,700` bytes — under the `15 MB` budget)
- **Nodes:** `7` (`VEH02_HiAce_Kombi`, `HiAce_Body_RealMesh`, `Kombi_Livery_Stripe_Left`, `Kombi_Livery_Stripe_Right`, `Kombi_Windscreen_Route_Placard`, `Zim_License_Plate_Front`, `Zim_License_Plate_Rear`)
- **Meshes:** `6`
- **Vertices:** `9,219`
- **Triangles:** `14,244`
- **Materials:** `7` (`Mat_HiAce_Body_Paint`, `Mat_HiAce_Glass`, `Mat_HiAce_Interior_Trim`, `Mat_Livery_Stripe`, `Mat_Route_Board`, `Mat_Zim_Plate_Front`, `Mat_Zim_Plate_Rear`)
- **Packed Images / Textures:** `13` images / `14` textures
- **Untextured Materials:** `0`

## 3. Deliverable File Paths
- **GLB Model:** `assets/models/vehicles/veh02_hiace_kombi_pbr.glb`
- **Blender Build Script:** `assets/blender/vehicles/veh02_kombi/build_veh02_kombi.py`
- **Cycles OIDN Renders (1280×720):**
  - `assets/renders/veh02/veh02_kombi_hero_3q.png` (and `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/veh02_kombi_hero_3q.png`)
  - `assets/renders/veh02/veh02_kombi_sliding_door_detail.png` (and `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/veh02_kombi_sliding_door_detail.png`)
- **Reference Comparison Board (1920×1080):**
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/ref_comparison_VEH02.png`
- **Godot 4.3 Integration & Docs:**
  - `scenes/vehicles/veh02_hiace_kombi.tscn`
  - `scripts/vehicles/veh02_kombi_controller.gd`
  - `data/vehicles/veh02_hiace_kombi.json`
  - `tests/test_veh02_hiace_kombi.gd`
  - `assets/references/VEH-02/references.md`

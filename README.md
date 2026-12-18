# No Way Home — Harare, Zimbabwe (Unreal Engine 5.4/5.5) — SINGLE LIVE BUILD (`main` Root)

> **CRITICAL FOR ALL AGENTS & CONTRIBUTORS — READ FIRST:**
> - **Active Engine:** **Unreal Engine 5.4 / 5.5** (`NoWayHomeUE5/NoWayHome.uproject`, C++20 `Source/NoWayHome/`, Blueprints, **Lumen + Nanite + Virtual Shadow Maps (VSM) + Chaos Vehicles + World Partition + Enhanced Input + Control Rig / IK Rig**).
> - **There is ONLY ONE live version of the game:** the **UE5 project on `main`** (`NoWayHomeUE5/NoWayHome.uproject`). All superseded legacy builds have been archived to the `legacy/godot-4.3-archive` branch and purged from `main`.
> - **Setting Lock:** **100% Harare, Zimbabwe** (zero non-Harare cities, zero gun shops, 4-Tier Shadow Heat only, ZESA 12s/90s blackouts).
> - **Visual Benchmark Lock:** Every district, interior, vehicle, character rig, animation, VFX pass, and UI widget MUST match the locked photorealistic **Unreal Engine 5 Lumen + Nanite PBR** benchmark in [`docs/visual_targets/`](docs/visual_targets/README.md).
> - **Claim Before Working:** Check `FINAL_PRODUCT_TASKBOARD.md`, `MISSION_TASKBOARD.md`, `FIXES_TASKBOARD.md`, `TASKS.md`, and `TASK_LOCKS.json` on `main` and lock your task before editing any file.
> - **Privacy Boundary:** Never commit `private_content/` or private licensed motion-capture source files to this public repository.

## Quick Start (Unreal Engine 5.4 / 5.5)
1. Clone `main` with Git LFS enabled:
   ```bash
   git lfs install
   git clone https://github.com/opfrags/no-way-home.git
   ```
2. Open `NoWayHomeUE5/NoWayHome.uproject` in **Unreal Engine 5.4 or 5.5** (Visual Studio 2022 / Clang C++20 toolchain for `Source/NoWayHome/`).
3. Run the automated UE5 asset, audio & DataTable importer inside the Unreal Editor Python console or via `NoWayHomeUE5/Tools/UE5Import/LAUNCH_UE5_IMPORT.bat` (see [`UE5_MIGRATION_GUIDE.md`](UE5_MIGRATION_GUIDE.md) for full steps):
   ```python
   import runpy
   runpy.run_path("Tools/UE5Import/run_all_ue5_import.py", run_name="__main__")
   ```
4. Open the main playable Harare World Partition map: `/Game/Maps/L_Harare_Persistent.umap` and press **Play (PIE)**.

## Live Unreal Engine 5 Highlights (`main`)
- **Full-City Harare World Partition (`LOC-01`–`LOC-14`):** Streaming 14 Harare districts (CBD / Joina City / Eastgate Centre, The Avenues, Mbare, Graniteside & Msasa, Southerton & Workington, Warren Park & Highfield, Avondale / Westgate / Belvedere, Highlands & Queen of Hearts, Borrowdale, Mount Pleasant, South High Density, Airport Rd & RGM Intl, Outer Granite, Lake Chivero / Donnybrook / Old Hararians) with `150` Nanite architectural FBX meshes (`241` total verified FBXs), `6` Harare WAV soundscapes, and Lumen global illumination.
- **160-Character Unique Harare Cast (`ANWHHarareCrowdManager`):** 10 core storyline characters, 10 side-quest leads, and 140 rotating district citizens driven by our 16-body-type morph target master rig, 8 `2048x2048` Zimbabwean skin PBR sets, Control Rig / IK Rig locomotion, and `16` C++20-aligned `DT_*.json` DataTables (`1,984` rows) — zero clones inside any district.
- **Authentic Harare Chaos Vehicles (`Content/Vehicles/` & `DT_HarareVehicles.json`):** 8 RHD Zimbabwean Chaos vehicles (`SK_VEH_*` + `SM_VEH_*`) including Harare Kombi, Mushikashika Sedan, ZRP Patrol Van, Hilux Bakkie, Land Cruiser, Audi Q7, BMW X4, and Hyundai Tucson with Niagara volumetric tyre smoke.
- **56+ Hour Gold Mafia Storyline & Co-op:** 32 Main Missions (`M01`–`M32`), 5 Endings (`E01`–`E05`), 24 Faction Side Missions (`S01`–`S06`), and 4 Harare Nightlife Event Missions (`NITE-01`–`NITE-04`), playable solo (with seamless character switching) or in 2-player co-op.
- **Highveld Lighting & ZESA Blackouts:** Real-time Lumen Sky Atmosphere + Exponential Height Fog + Niagara volumetrics with 12s/90s ZESA power-cut blackout pockets and warm amber festoon string-light bokeh.

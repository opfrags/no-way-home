# No Way Home — Unreal Engine 5.4 / 5.5 Migration & Quick-Start Guide

This guide explains how to open **`NoWayHomeUE5/NoWayHome.uproject`**, run the automated UE5 Python asset, audio & DataTable importer, and verify the Harare open-world build in **Unreal Engine 5.4 or 5.5**.

> **Legacy Archive Notice:** The superseded pre-UE5 engine codebase has been preserved on the `legacy/godot-4.3-archive` branch for historical reference only. All active development happens exclusively inside `NoWayHomeUE5/` on `main`.

## 1. Prerequisites
- **Unreal Engine:** `5.4.4+` or `5.5.x` (Epic Games Launcher or source build) with the **Editor Scripting Utilities**, **Python Editor Script Plugin**, **Chaos Vehicles Plugin**, **Enhanced Input**, **Control Rig**, **IK Rig**, and **CommonUI** plugins enabled (pre-configured in `NoWayHome.uproject`).
- **C++20 Toolchain:**
  - **Windows:** Visual Studio 2022 (`Desktop development with C++`, `Game development with C++`, Windows 10/11 SDK).
  - **Linux:** Clang 16+ / UE5 bundled Linux toolchain.
- **Git + Git LFS:**
  ```bash
  git lfs install
  git clone https://github.com/opfrags/no-way-home.git
  cd no-way-home
  git lfs pull
  ```

## 2. Project Layout (`NoWayHomeUE5/`)
```text
NoWayHomeUE5/
├── NoWayHome.uproject                 # UE 5.4/5.5 project descriptor (17 plugins: Lumen, Nanite, Chaos, Enhanced Input)
├── Config/                            # DefaultEngine.ini, DefaultGame.ini, DefaultInput.ini, DefaultEditor.ini, DefaultScalability.ini
├── Source/
│   ├── NoWayHome.Target.cs
│   ├── NoWayHomeEditor.Target.cs
│   └── NoWayHome/                     # C++20 gameplay, Harare crowd manager, Chaos vehicles, ZESA blackout & mission subsystems
├── Content/
│   ├── Characters/                    # 16-body morph master rig, 11 core cast, 13 Harare NPCs, 4 side-quest leads (29 FBXs)
│   ├── Animations/                    # SKEL_NWH_Humanoid + 45 studio mocap A_*.fbx clips (30 fps)
│   ├── Vehicles/                      # 8 RHD Zimbabwean Chaos Vehicles (8 SK_VEH + 8 SM_VEH FBXs)
│   ├── Environment/Harare/            # 150 Nanite FBX meshes (CBD, Joina City, Eastgate Centre, LOC-07..10, 19 suburbs, props)
│   ├── Audio/                         # 6 Harare WAV soundscapes & UI SFX imported to /Game/Audio
│   ├── Data/                          # 16 C++20-aligned DT_*.json DataTables (1,984 rows, 0 .glb, 0 res://)
│   └── Maps/                          # World Partition L_Harare_Persistent.umap + LOC-01..LOC-14 Data Layers
└── Tools/
    ├── verify_ue5_project.py          # Zero-glitch structural & C++20 verifier
    └── UE5Import/
        ├── LAUNCH_UE5_IMPORT.bat      # One-click Windows headless UE5 importer
        └── run_all_ue5_import.py      # Master Python pipeline (Steps 01-04: textures, chars/anims, vehicles/env/audio, World Partition)
```

## 3. Opening & Compiling `NoWayHome.uproject`
1. **Generate Project Files (First Time Only):**
   - Right-click `NoWayHomeUE5/NoWayHome.uproject` → **Generate Visual Studio project files** (or run `GenerateProjectFiles.sh` on Linux).
2. **Build `NoWayHomeEditor`:**
   - Open `NoWayHome.sln` in Visual Studio 2022 (`Development Editor` / `Win64`) and build, **or** double-click `NoWayHome.uproject` and click **Yes** when prompted to rebuild missing C++ modules.
3. **Verify Shaders & Plugins:**
   - On first launch, Unreal Engine compiles Lumen, Nanite, and Virtual Shadow Map shaders into `DerivedDataCache/` (ignored by Git).

## 4. Running the Automated UE5 Importer (`Tools/UE5Import/run_all_ue5_import.py`)
The Python importer automates importing all `241` binary FBX meshes, `201` PNG + `110` JPG PBR textures, `6` Harare WAV soundscapes, `16` C++20-aligned `DT_*.json` DataTables, and building `/Game/Maps/L_Harare_Persistent.umap`.

### Option A — Inside Unreal Editor
1. Open **Tools → Execute Python Script…**
2. Select `NoWayHomeUE5/Tools/UE5Import/run_all_ue5_import.py`.
3. Watch the **Output Log** for completion and save all imported assets (`Ctrl+Shift+S`).

### Option B — Headless Command-Line (CI / Batch)
Run `NoWayHomeUE5/Tools/UE5Import/LAUNCH_UE5_IMPORT.bat` or:
```bash
UnrealEditor-Cmd.exe NoWayHomeUE5/NoWayHome.uproject \
  -run=pythonscript \
  -script=NoWayHomeUE5/Tools/UE5Import/run_all_ue5_import.py \
  -unattended -nop4 -nosplash
```

## 5. Playing & Testing Harare in PIE
1. Open `/Game/Maps/L_Harare_Persistent.umap` (World Partition enabled, configured as `EditorStartupMap` & `GameDefaultMap` in `DefaultEngine.ini`).
2. In the **World Partition** panel, load `DL_LOC01_CBD` (Joina City & Eastgate) or any district `DL_LOC01`–`DL_LOC14`.
3. Press **Alt+P (Play In Editor)** to test Tendai/Aria locomotion, Enhanced Input controls, RHD Chaos Vehicle entry/driving, 160-character district rotation, and ZESA 12s/90s blackout lighting.

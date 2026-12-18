# No Way Home — Unreal Engine 5.4 / 5.5 Migration & Quick-Start Guide

This guide explains how to open **`NoWayHomeUE5/NoWayHome.uproject`**, run the automated UE5 Python asset & DataTable importer, and verify the Harare open-world build in **Unreal Engine 5.4 or 5.5**.

> **Legacy Archive Notice:** The superseded pre-UE5 engine codebase has been preserved on the `legacy/godot-4.3-archive` branch for historical reference only. All active development happens exclusively inside `NoWayHomeUE5/` on `main`.

---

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
├── NoWayHome.uproject                 # UE 5.4/5.5 project descriptor (Lumen, Nanite, Chaos, Enhanced Input)
├── Config/                            # DefaultEngine.ini, DefaultGame.ini, DefaultInput.ini, DefaultScalability.ini
├── Source/
│   ├── NoWayHome.Target.cs
│   ├── NoWayHomeEditor.Target.cs
│   └── NoWayHome/                     # C++20 gameplay, Harare character rotator, Chaos vehicles, ZESA blackout & mission subsystems
├── Content/
│   ├── Characters/                    # 16-body morph master rig, 10 core cast, 160 Harare citizens, Control Rigs, Chaos Cloth
│   ├── Vehicles/                      # RHD Zimbabwean Chaos Vehicles (Kombi, Honda Fit, Hilux, E30 Gusheshe, Mark X, Bowser)
│   ├── Maps/                          # World Partition Harare_OpenWorld.umap + LOC-01..LOC-14 Data Layers
│   ├── DataTables/                    # Imported JSON -> UDataTable assets (160 cast, 14 districts, 65 missions, 20 anim packs)
│   ├── Materials/                     # Master PBR Materials (Skin SSS, Matte Cloth, Weathered Concrete, Asphalt, Glass)
│   └── UI/                            # Dark-Glass UMG / CommonUI HUD (`SYS-08` visual target parity)
└── Tools/
    └── UE5Import/
        └── run_all_ue5_import.py      # One-click UE5 Editor Python pipeline (FBX, textures, DataTables, Material Instances)
```

## 3. Opening & Compiling `NoWayHome.uproject`
1. **Generate Project Files (First Time Only):**
   - Right-click `NoWayHomeUE5/NoWayHome.uproject` → **Generate Visual Studio project files** (or run `GenerateProjectFiles.sh` on Linux).
2. **Build `NoWayHomeEditor`:**
   - Open `NoWayHome.sln` in Visual Studio 2022 (`Development Editor` / `Win64`) and build, **or** double-click `NoWayHome.uproject` and click **Yes** when prompted to rebuild missing C++ modules.
3. **Verify Shaders & Plugins:**
   - On first launch, Unreal Engine compiles Lumen, Nanite, and Virtual Shadow Map shaders into `DerivedDataCache/` (ignored by Git).

## 4. Running the Automated UE5 Importer (`Tools/UE5Import/run_all_ue5_import.py`)
The Python importer automates importing FBX/glTF meshes, 2048x2048 Zimbabwean skin PBR texture sets, 160-character visual registry DataTables, 14-district mission DataTables, and master Material Instance assignments.

### Option A — Inside Unreal Editor
1. Open **Tools → Execute Python Script…**
2. Select `NoWayHomeUE5/Tools/UE5Import/run_all_ue5_import.py`.
3. Watch the **Output Log** for `UE5_IMPORT_COMPLETE` and save all imported assets (`Ctrl+Shift+S`).

### Option B — Headless Command-Line (CI / Batch)
```bash
UnrealEditor-Cmd.exe NoWayHomeUE5/NoWayHome.uproject \
  -run=pythonscript \
  -script=NoWayHomeUE5/Tools/UE5Import/run_all_ue5_import.py \
  -unattended -nop4 -nosplash
```

## 5. Playing & Testing Harare in PIE
1. Open `/Game/Maps/Harare_OpenWorld.umap` (World Partition enabled).
2. In the **World Partition** panel, load `DL_LOC01_CBD` (Joina City & Copacabana) or any district `DL_LOC01`–`DL_LOC14`.
3. Press **Alt+P (Play In Editor)** to test Tendai/Aria locomotion, Enhanced Input controls, RHD Chaos Vehicle entry/driving, 160-character district rotation, and ZESA 12s/90s blackout lighting.
4. Run automated verification:
   ```bash
   UnrealEditor-Cmd.exe NoWayHomeUE5/NoWayHome.uproject \
     -ExecCmds="Automation RunTests NoWayHome; Quit" \
     -unattended -nop4 -NullRHI
   ```

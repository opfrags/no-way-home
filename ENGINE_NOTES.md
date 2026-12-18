# Engine Notes — Verified Unreal Engine 5.4 / 5.5 Architecture & Rules

Hard-won technical rules for `NoWayHomeUE5/NoWayHome.uproject` (`C++20` + Blueprints). Read this before authoring maps, Chaos Vehicles, Control Rigs, or C++ subsystems.

## 1. Coordinate System & Scale (`1 uu = 1 cm`, Z-Up, +X Forward)
- Unreal Engine 5 uses **Z-Up, Left-Handed, `+X` Forward, `+Y` Right**, with **`1 Unreal Unit = 1 cm`**.
- **Rule:** All Blender exports (`FBX 7.4 Binary` / `glTF 2.0`) MUST be oriented **`+X` Forward, `+Z` Up** at `1.0` metric scale (`100 cm = 1 m`), with character shoe soles flush at local **`Z = 0.0 cm`** (`FIX-01` anti-floating standard) and vehicle wheel contact patches flush at **`Z = 0.0 cm`**.

## 2. Lumen, Nanite & Virtual Shadow Maps (VSM)
- **Default Renderer:** DirectX 12 (Windows) / Vulkan SM6 (Linux) with **Lumen Global Illumination & Reflections**, **Nanite Virtualized Geometry**, and **Virtual Shadow Maps (VSM)** enabled in `Config/DefaultEngine.ini`.
- **Rule:** Enable Nanite on all static architectural landmarks, precast durawalls, corrugated iron roofs, road meshes, and dense street props. Do **NOT** enable Nanite on skeletal meshes or translucent glass/foliage cards that require custom vertex deformation.
- **ZESA 12s/90s Blackout Lighting:** Streetlights, shop signage, and interior practicals MUST tag into `UZesaPowerGridSubsystem` (`Emissive` parameter collection + Movable/Stationary Lumen lights) so ZESA blackouts drop districts into true pitch-dark contrast instantly without rebaking static lightmaps.

## 3. Chaos Vehicles & Right-Hand-Drive (RHD) Zimbabwean Traffic
- All drivable and AI vehicles inherit from `ANWHChaosVehicleBase` (`AWheeledVehiclePawn` + `UChaosWheeledVehicleMovementComponent`).
- **Collision Channels:** Vehicle wheel sweeps use the custom `ECC_WorldStatic` / `ECC_WorldDynamic` road trace channel and **MUST ignore** the `ECC_Pawn` capsule channel to prevent physics launch impulses when a player exits a vehicle. Pedestrian impacts are handled exclusively by `UBoxComponent` bumper sensors (`UNWHPedestrianImpactSensor`).
- **Suspension Baseline:** Default Kombi / Honda Fit tuning uses spring stiffness `45.0–65.0`, damping ratio `0.55–0.70`, max raise/drop `12 cm / 10 cm`, and anti-roll bar stiffness tuned per vehicle DataAsset (`DA_Vehicle_*`).
- **RHD Seating:** Zimbabwe drives on the **left** with **Right-Hand-Drive (`+Y` driver seat)** layouts. All `Socket_DriverSeat` transforms and entry/exit animations (`ANIM-03`) use the right-hand door as the driver side.

## 4. World Partition & 14 Harare Districts (`LOC-01`–`LOC-14`)
- `/Game/Maps/Harare_OpenWorld.umap` uses **World Partition** with Data Layers for each of the 14 Harare districts (`DL_LOC01_CBD` through `DL_LOC14_ChiveroLeisure`), plus HLODs for Highveld skyline continuity (Joina City, Reserve Bank Tower, Kopje, Borrowdale ridge).
- **Rule:** Never place all 14 districts into a single always-loaded sublevel. Assign every district actor and enterable interior to its corresponding World Partition Data Layer and streaming grid (`Grid_CityBlocks` 128m / `Grid_Interiors` 64m).

## 5. Character Pipeline — 16-Body Morphs, Control Rig, IK Rig & Chaos Cloth
- All 160 unique Harare citizens share the unified UE5 mannequin-compatible skeleton (`SK_Harare_Human_Master`) and 16 named Morph Targets (`01_Athletic_Male`..`16_Broad_Strong_Female`) driven by `UNWHBodyMorphComponent` and `UHarareCharacterRotatorSubsystem`.
- **Foot Grounding (`FIX-01`):** Every character Blueprint runs a **Control Rig Full-Body IK (FBIK)** foot-locking pass with ground line traces so feet plant flush on sidewalks, stairs, and Kopje slopes with zero sliding or hovering.
- **Real-Time Cloth:** Open jackets, chitenge skirts, hoodies, and ties use **UE5 Chaos Cloth** assets painted with vertex mobility weights (`0.0` pinned at collar/waist -> `1.0` free at hems).

## 6. Enhanced Input & Solo / 2-Player Co-op Switching
- All controls use **UE5 Enhanced Input** (`IMC_OnFoot`, `IMC_Driving`, `IMC_Workbench`, `IMC_Smartphone`, `IMC_Combat`).
- Solo players switch seamlessly between **Tendai/Munashe** and **Aria/Tariro** via `ANWHPlayerController::RequestCharacterSwitch()`; 2-player co-op splits via local split-screen or online `GameSession` replication with zero duplicated mission state.

## 7. Automated Import & Verification Workflow
```bash
# 1. Run UE5 headless Python asset & DataTable importer
UnrealEditor-Cmd.exe NoWayHomeUE5/NoWayHome.uproject -run=pythonscript -script=NoWayHomeUE5/Tools/UE5Import/run_all_ue5_import.py -unattended -nop4

# 2. Build C++20 Editor target (Windows / Linux)
Build.bat NoWayHomeEditor Win64 Development -Project="NoWayHomeUE5/NoWayHome.uproject" -WaitMutex

# 3. Run UE5 Automation Test Suite (headless)
UnrealEditor-Cmd.exe NoWayHomeUE5/NoWayHome.uproject -ExecCmds="Automation RunTests NoWayHome; Quit" -unattended -nop4 -NullRHI
```
- **Compiler Policy:** Treat C++20 warnings as errors (`bWarningsAsErrors = true` in `NoWayHome.Build.cs`). Every `UPROPERTY` / `UFUNCTION` exposed to Blueprints must include explicit category tags and doc comments.

# Real-Life Harare in Unreal Engine 5 (*No Way Home*)

To make **every street, building, and suburb of Harare 100% identical to real life** (instead of procedural placeholder boxes), `NoWayHomeUE5` is now wired for **Cesium for Unreal + Google Photorealistic 3D Tiles**.

## 4-Step Setup (5 Minutes, Free Dev Tier)
1. **Install Cesium for Unreal (Free)**: Open Epic Games Launcher -> **Fab / Marketplace** -> search **Cesium for Unreal** -> click **Install to Engine** (UE 5.4 or 5.5).
2. **Open `NoWayHomeUE5/NoWayHome.uproject`**: `CesiumForUnreal` is already enabled in `NoWayHome.uproject`.
3. **Connect Cesium ion**: In Unreal Editor, open **Window -> Cesium**, click **Connect to Cesium ion** (sign in free with Google/GitHub/Epic), then click **Token -> Create New Project Default Token**.
4. **Run the Real-Life Harare Script**: In UE5's Output Log (Python mode), run:
   ```
   py "Tools/UE5Import/07_setup_real_harare_cesium_3d_tiles.py"
   ```
   This removes all placeholder boxes, locks `CesiumGeoreference` to **Samora Machel Ave x Julius Nyerere Way (`-17.8292, 31.0522`, 1,490 m)**, streams **Google Photorealistic 3D Tiles (Asset `2275207`)** with physics collision enabled for driving and walking, sets Harare's real sun/sky (`UTC+2`), and places all 14 real-world Harare district GPS anchors (`LOC-01`..`LOC-14`).

## Replacing Specific Hero Buildings / Interiors Later
Use **CesiumCartographicPolygon** (built into Cesium for Unreal) to clip out any single real building (e.g., Joina City lobby, Flat 3B, or Queen of Hearts) and drop a custom photorealistic Blender/UE5 interior right into that exact real-world footprint.

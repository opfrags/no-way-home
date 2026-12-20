# Harare Full-City Multi-Agent Blender -> UE5 Build Plan (*No Way Home*)

Grounded directly in Unreal Sensei's *"Can AI Recreate Real Cities for Unreal Engine and Blender?"* workflow, adapted for **Harare, Zimbabwe** (`opfrags/no-way-home`) on CPU-only headless Blender with zero GPU rendering required.

## 1. Core Pipeline Rules (Locked Before Any Modeling)
1. **Real GPS & Aerial Scale Lock**: Every district shares one metric origin at **Samora Machel Ave x Julius Nyerere Way** (`-17.8292, 31.0522` -> `(0, 0, 0)`), with `1.0 Blender meter = 100 UE5 cm`.
2. **Isolated Per-District Files**: Each builder worker writes its own isolated `.blend` and `.glb` (`loc-01_harare_cbd_core.blend/.glb` .. `loc-14_chivero_donnybrook_oldhararians.blend/.glb` + `harare-roads_harare_arterial_roads.blend/.glb`) so parallel workers never overwrite each other.
3. **Standardized Procedural PBR Material Palette**: All 15 files share exact `M_Harare_*` material names (`M_Harare_CBDAsphalt_Wet`, `M_Harare_RainPuddle`, `M_Harare_ConcreteFacade`, `M_Harare_RedBrick`, `M_Harare_CurtainWallGlass`, `M_Harare_StructuralSteel`, `M_Harare_CorrugatedIBR`, `M_Harare_WeatheredTimber`, `M_Harare_PrecastDurawall`, `M_Harare_HighveldGrass`, `M_Harare_JacarandaCanopy`, `M_Harare_GraniteRock`, `M_Harare_LakeChiveroWater`, plus emissive `M_Harare_LED_Gold`, `M_Harare_LED_Purple`, `M_Harare_LED_Cyan`, `M_Harare_FestoonEmissive`) with procedural Noise-driven roughness and bump nodes.
4. **Fictional Local Harare Brands on Emissive LEDs**: `ZIM-GOLD BULLION`, `KARIGAMOMBE FINTECH`, `HARARE STATIC FM`, `HIGHVELD 5G`, `MBARE FRESH`, `KING'S CUTZ`, `KWAMEREKI GRILL`.
5. **Exteriors-First Full-City Scope**: Complete city-wide exterior silhouettes, landmark towers, arterial highways, wet boulevards, puddles, jacarandas, and streetlamps before spending compute on interior rooms.
6. **Early Unreal Engine 5 Import + Blue-Hour Wet Reflections**: Assemble immediately in `L_Harare_Persistent` via `06_build_full_harare_city_14_districts.py`, then run `05_harare_blue_hour_and_puddles.py` so Harare's emissive gold/purple/cyan LEDs reflect off wet asphalt puddles at dusk.

## 2. Orchestrator & 10-Worker Parallel Delegation Roster
- **Orchestrator (Team Captain)**: Locks GPS offsets, shared origin `(0,0,0)`, material namespace, and dispatches 10 concurrent headless Blender worker processes across 15 city build packages (`LOC-01`..`LOC-14` + `HARARE-ROADS`).
- **Workers 01-03 (Core Urban & Market Belt)**: `LOC-01` Harare CBD Core, `LOC-02` The Avenues, `LOC-03` Mbare Musika & Magaba.
- **Workers 04-06 (Industrial, Power & High-Density West)**: `LOC-04` Graniteside & Msasa Industrial, `LOC-05` Southerton / Workington ZESA, `LOC-06` Warren Park / Highfield / KwaMereki.
- **Workers 07-08 (Northern Suburbs & Estates)**: `LOC-07` Avondale / Westgate / Belvedere, `LOC-08` Highlands & Queen of Hearts, `LOC-09` Borrowdale Village & Brooke, `LOC-10` Mount Pleasant Megachurch.
- **Workers 09-10 (South Corridor, Airport, Granite Ring, Recreation & Arterial Highways)**: `LOC-11` KuGusha / Chitungwiza Unit L, `LOC-12` Airport Rd & RGM International, `LOC-13` Harare Kopje / Epworth / Domboshava, `LOC-14` Lake Chivero / Donnybrook / Old Hararians, `HARARE-ROADS` Full-City Arterial Network.
- **Independent QA Reviewer**: Audits every generated `.glb` and `.blend` for valid headers, non-empty geometry, `M_Harare_*` material namespace compliance, and exact GPS-to-UE5-cm transform math.

# LOC-08 Handoff — `ZoneRoot_Highlands` (Harare, Zimbabwe)

**Task ID:** `LOC-08`
**District:** `ZoneRoot_Highlands` (HarareGeo anchor `[4005.81, 0.0, -3339.33]`, Enterprise Rd / 1 Hurworth Rd / Highlands Park)
**Missions Supported:** `M06`, `M12`, `M13`, `M21`, `S07_01` (`NITE-01`)
**Engine / Pipeline:** Godot 4.3 Forward+ & Blender 4.3.2 PBR (AgX Cycles previews verified)

---

## 1. Blender 4.3 PBR Assets (`assets/models/highlands_loc08/`)

Every `.glb` is strictly `<= 2.5 MB`, uses Harare repo PBR maps + procedural/NumPy textures, crystal-clear glass, beveled trim, alpha leaf-card Msasa/Jacaranda foliage (zero sphere/cone trees, zero static cars), and audits in Godot 4.3 with **`0` missing materials**.

| Asset | File Size | Meshes / Surfaces | Triangles | Missing Materials | Builder Script |
| :--- | ---: | ---: | ---: | ---: | :--- |
| `highlands_solar_mansion.glb` | **1.777 MB** (1,863,268 B) | 652 / 652 | 13,008 | 0 | `assets/blender/highlands_loc08/build_highlands_solar_mansion_pbr.py` |
| `highlands_genset_and_vault.glb` | **0.739 MB** (775,024 B) | 229 / 229 | 6,476 | 0 | `assets/blender/highlands_loc08/build_highlands_genset_vault_pbr.py` |
| `queen_of_hearts_market.glb` | **1.423 MB** (1,491,940 B) | 399 / 399 | 13,324 | 0 | `assets/blender/highlands_loc08/build_queen_of_hearts_market_pbr.py` |
| `design_quarters_footbridge.glb` | **0.972 MB** (1,018,872 B) | 416 / 416 | 7,480 | 0 | `assets/blender/highlands_loc08/build_design_quarters_footbridge_pbr.py` |

Shared helper module: `assets/blender/highlands_loc08/highlands_pbr_common.py`

### Visual Preview Renders (960×540 Cycles AgX, 24 samples, denoised, visually inspected)
- `/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc08_previews/01_solar_mansion_durawall.png` — 3 m sandstone-coped durawall, 6-strand electric fence with insulators & yellow high-voltage plaques, motorized steel sliding gate & guardhouse with CCTV, double-storey luxury solar mansion with rooftop monocrystalline PV panels, cantilevered glass balcony, timber louvers, and leaf-card Msasa & Jacaranda trees.
- `/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc08_previews/02_queen_of_hearts_night_market.png` — 1 Hurworth Rd fairy-lit garden market courtyard with criss-crossing catenary festoon cables & glowing warm Edison bulbs, *"QUEEN OF HEARTS • 1 HURWORTH RD - HIGHLANDS"* backlit timber-and-brick craft bar with stocked bottle shelves, flanking artisan stalls, candlelit bistro tables, and leaf-card canopy trees.

---

## 2. Godot 4.3 Scenes (`scenes/world/zones/highlands_loc08/`)

- `zone_root_highlands.tscn` — Root `ZoneRoot_Highlands` (`HighlandsZoneController`, `HighlandsFillerStripper`, `HighlandsMissionSocketRegistry`, `MissionSockets` markers for `M06, M12, M13, M21, S07_01`, and all 6 mounted precinct/infrastructure scenes).
- `highlands_solar_mansion.tscn` — Fortified Solar Mansion compound with walkable courtyard/gate colliders, `ElectricFenceHazard` (`Area3D`), and `GateIntercomSocket`.
- `highlands_genset_vault.tscn` — Walkable 60kVA Generator House + flush stairwell ramp (`ConvexPolygonShape3D`) + Subterranean Vault (`HighlandsGensetVaultController`, `FuelValveSabotageSocket`, `VaultKeypadSocket`, `VaultBullionSocket`, white LED strips + 2 pulsing red emergency strobes).
- `queen_of_hearts_market.tscn` — 1 Hurworth Rd night market courtyard (`QueenOfHeartsNightlifeController`, `AriaBadgeCloneSocket`, `LocalPAMixerSocket`, 5 warm festoon/bar `OmniLight3D`s).
- `design_quarters_footbridge.tscn` — Contemporary Design Quarters glass/steel/timber retail pavilion + walkable arched pedestrian footbridge with `TendaiPARelaySocket` & `PARelayBeaconLight`.
- `zesa_highlands_grid.tscn` — `ZesaHighlandsBridge` (`zesa_listener` + `zesa_grid_controllers` + `zesa_power_consumer`) with feeder, electric fence energizer, 60kVA ATS, and solar LiFePO4 beacons.
- `highlands_ambience_crowd_rig.tscn` — `HighlandsAmbienceAudioRig` with 5 3D `AudioStreamPlayer3D` anchors and 5 patrol/crowd/TikTok-creator `Marker3D`s.

---

## 3. GDScript Controllers (`scripts/world/highlands_loc08/`)

- `highlands_zone_controller.gd` (`HighlandsZoneController`)
- `highlands_filler_stripper.gd` (`HighlandsFillerStripper`)
- `highlands_glb_mount.gd` (`HighlandsGlbMount` — resilient `ResourceLoader` / `GLTFDocument` mount)
- `zesa_highlands_bridge.gd` (`ZesaHighlandsBridge` — SYS-02 integration implementing exact **12.0 s** ATS switchover blind spot AND exact **90.0 s** contaminated-diesel sabotaged blackout, electric durawall disarm, vault red strobe trigger, rooftop solar LiFePO4 inverter tracking)
- `highlands_genset_vault_controller.gd` (`HighlandsGensetVaultController` — fuel valve sabotage, keypad blackout bypass, pulsing red vault emergency strobes, solo & co-op occupancy)
- `queen_of_hearts_nightlife_controller.gd` (`QueenOfHeartsNightlifeController` — `S07_01` / `NITE-01` Aria VIP badge clone + Tendai footbridge PA relay tap + festoon inverter fallback)
- `highlands_mission_socket_registry.gd` (`HighlandsMissionSocketRegistry` — loads `M06, M12, M13, M21, S07_01` sockets & Bench Vision / Street Read tags)
- `highlands_ambience_audio_rig.gd` (`HighlandsAmbienceAudioRig` — `DAY_UPTOWN`, `NIGHT_MARKET`, `ZESA_BLACKOUT`, `SABOTAGED_VAULT_ALERT`)

---

## 4. Data Manifests (`data/zones/`)

- `data/zones/loc08_highlands_mission_sockets.json`
- `data/zones/loc08_highlands_ambience_locomotion.json`
- `data/zones/loc08_highlands_precincts.json`

---

## 5. Verification (`tests/test_loc08_highlands.gd`)

Executed headless via Godot 4.3 (`~/.local/bin/godot4 --headless --path . --script res://tests/test_loc08_highlands.gd`):

- **Result:** `LOC-08 Summary: 105 checks, 0 failures` -> **`LOC08_HIGHLANDS_TEST_OK`** (exit code `0`, zero warnings, zero errors)
- Verified:
  - All 4 GLBs exist, `<= 2.5 MB`, load via `GLTFDocument`, and audit with `0` missing materials across 1,696 total meshes/surfaces.
  - All 7 scenes load & instantiate cleanly; `ZoneRoot_Highlands` wires all controllers and manifests.
  - All 5 missions (`M06`, `M12`, `M13`, `M21`, `S07_01`) present in both JSON registry and scene `Marker3D`s.
  - Live SYS-02 `ZesaGridController` integration: exact **12.0 s** ATS blind spot -> clean 60kVA genset pickup; contaminated diesel valve sabotage -> exact **90.0 s** extended blackout keeping electric durawall disarmed, vault red emergency strobes active, and vault keypad bypassable until utility bypass restores power.
  - `S07_01` / `NITE-01`: Aria VIP badge clone + Tendai Design Quarters Footbridge PA relay tap complete cleanly.
  - Real `CharacterBody3D` physics solo + 2-player co-op walk-in and walk-out verified through both the **60kVA Generator House -> Stairwell -> Subterranean Vault** (`y = 0.00 -> -3.60 -> 0.00`) AND **Queen of Hearts Night Market**.

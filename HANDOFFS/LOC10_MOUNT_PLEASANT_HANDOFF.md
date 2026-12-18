# LOC-10 Handoff — Mount Pleasant Megachurch Complex (`ZoneRoot_MountPleasant`)

- **Task ID**: `LOC-10`
- **District**: `ZoneRoot_MountPleasant` — Mount Pleasant Megachurch Complex (inspired by Harare Celebration Centre / contemporary Zimbabwean mega-auditorium architecture along Second St Ext / Churchill Ave / Borrowdale approach)
- **Engine Contract**: Godot 4.3 Forward+, 100% explicit static typing, `NodePath` exports + `get_node_or_null()`, HarareGeo (`1 unit = 1 m`, `+X` East, `-Z` North, `+Y` Up, district center `(-466.0, 0.0, -4489.0)`).
- **Setting Lock**: 100% Harare, Zimbabwe; zero gun shops; zero static toy cars on overflow parking apron; 4-Tier Shadow Heat only; exact `12.0 s` ZESA ATS switchover blind spot & `90.0 s` contaminated-diesel extended blackout (`SYS-02` `ZesaGridController` wired).
- **Supported Missions**: `M08` (*The Miracle Wash*), `M28` (*Prep: Public Burn*), `S03_01`, `S03_02`, `S03_03` (*The Prophet's Lamb I–III*).

---

## 1. Delivered Assets, Scenes, Scripts & Data (28 Files)

### Blender 4.3 PBR Scripts (`assets/blender/mount_pleasant_loc10/`)
- `assets/blender/mount_pleasant_loc10/pbr_materials_common.py` — Shared Blender 4.3 PBR toolkit using repo Harare textures (`facades/modern_concrete`, `sandstone`, `brick_terracotta`, `roof_concrete`, `harare_sidewalk_slabs`, `kerb_stone`, `asphalt_harare`, `grass_highveld`), disk-backed NumPy procedural PNG generators (`emit_from_albedo` LED stage screens, exterior fascia signage, AV multi-view monitor UI, acoustic Mukwa timber slats, alpha-masked Jacaranda blossom & Queen Palm frond leaf cards), Cycles AgX renderer (`960×540`, `24` samples, denoised), and strict `<= 2.5 MB` GLB size/material auditor.
- `assets/blender/mount_pleasant_loc10/build_megachurch_exterior_pbr.py` — Monumental contemporary faceted concrete/sandstone/brick sanctuary shell (`56m × 44m × 18m`), sweeping cantilevered curved portico & 8-column colonnade, bronze-framed glass curtain-wall atrium with **open grand foyer doors**, illuminated fascia signage, gold architectural cross spire, amphitheatre steps, twin flagpoles, leaf-card Jacaranda & Queen Palm avenues, and asphalt/kerb overflow parking apron (ZERO static cars).
- `assets/blender/mount_pleasant_loc10/build_megachurch_auditorium_pbr.py` — Walkable 6,000-seat amphitheatre auditorium interior: curved terraced burgundy-velvet seating bowl with central & radial aisles, elevated wide stage with twin side steps, vertical Mukwa/Teak acoustic timber slat backdrop with cove LEDs, panoramic glowing worship LED screen wall + twin angled IMAG screens, clear acrylic pulpit & drum shield, 3-tier choir risers, twin hung J-curve line-array speaker clusters + flown subwoofers, and overhead galvanized steel box lighting trusses with moving-head spots.
- `assets/blender/mount_pleasant_loc10/build_megachurch_av_vault_pbr.py` — Elevated walkable glass-fronted AV & Broadcast Control Booth (angled observation window, multi-fader mixing console, dual quad multi-view broadcast monitors, twin 19-inch rack-mount patch bays & glowing signal tap box, walkable side staircase) PLUS walkable backstage reinforced Tithe/Bullion Counting Vault (swung-open reinforced steel vault door with chrome wheel & keypad, currency/bullion counting tables, bill counters, strapped USD & gold bullion, steel safe racks, emergency red backup lamp).
- `assets/blender/mount_pleasant_loc10/build_megachurch_satellite_uplink_pbr.py` — Service-yard/rooftop Ku/C-band satellite broadcast uplink station (3.8m parabolic reflector dish with radial stiffening ribs, tripod feedhorn struts & LNB transceiver, galvanized lattice truss pedestal & motorized yoke), weatherproof RF encoder shelter + waveguide bridge + signal tap box, and 350 kVA acoustic-canopy standby diesel generator pad with ATS cabinet & accessible diesel fuel fill port.

### Exported PBR GLB Models (`assets/models/mount_pleasant_loc10/`) — Every File `<= 2.5 MB`, `0` Missing Materials
| GLB Asset | File Size | Meshes | Triangles | Missing Materials |
| :--- | ---: | ---: | ---: | ---: |
| `assets/models/mount_pleasant_loc10/megachurch_exterior_shell.glb` | **1.877 MB** | 239 | 9,154 | 0 |
| `assets/models/mount_pleasant_loc10/megachurch_auditorium_stage.glb` | **1.621 MB** | 249 | 20,426 | 0 |
| `assets/models/mount_pleasant_loc10/megachurch_av_booth_and_vault.glb` | **0.459 MB** | 176 | 5,220 | 0 |
| `assets/models/mount_pleasant_loc10/megachurch_satellite_uplink.glb` | **0.262 MB** | 72 | 2,436 | 0 |
| **Total (4 GLBs)** | **4.219 MB** | **736** | **37,236** | **0** |

### Cycles AgX Visual Preview Renders (Scratch, Visually Inspected)
- `/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc10_previews/01_megachurch_exterior.png` (960×540, 24 samples, Cycles AgX denoised)
- `/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc10_previews/02_auditorium_stage_av.png` (960×540, 24 samples, Cycles AgX denoised)

### Godot 4.3 Forward+ Scenes (`scenes/world/zones/mount_pleasant_loc10/`)
- `scenes/world/zones/mount_pleasant_loc10/zone_root_mount_pleasant.tscn`
- `scenes/world/zones/mount_pleasant_loc10/megachurch_exterior.tscn`
- `scenes/world/zones/mount_pleasant_loc10/megachurch_auditorium.tscn`
- `scenes/world/zones/mount_pleasant_loc10/megachurch_av_vault.tscn`
- `scenes/world/zones/mount_pleasant_loc10/megachurch_satellite_uplink.tscn`
- `scenes/world/zones/mount_pleasant_loc10/zesa_mount_pleasant_grid.tscn`
- `scenes/world/zones/mount_pleasant_loc10/mount_pleasant_ambience_crowd_rig.tscn`

### Strictly Typed GDScript Controllers (`scripts/world/mount_pleasant_loc10/`)
- `scripts/world/mount_pleasant_loc10/mount_pleasant_zone_controller.gd` (`MountPleasantZoneController`)
- `scripts/world/mount_pleasant_loc10/mount_pleasant_glb_mount.gd` (`MountPleasantGlbMount` — resilient `ResourceLoader` / `GLTFDocument` runtime mounter)
- `scripts/world/mount_pleasant_loc10/mount_pleasant_filler_stripper.gd` (`MountPleasantFillerStripper`)
- `scripts/world/mount_pleasant_loc10/choir_bass_acoustic_mask_controller.gd` (`ChoirBassAcousticMaskController` — `94.0 dB` choir bass crescendo wave masking footsteps/lockpicks/drilling + ZESA blackout drop to `52.0 dB` acoustic-only)
- `scripts/world/mount_pleasant_loc10/megachurch_av_vault_controller.gd` (`MegachurchAvVaultController` — AV booth signal tap, mixer bug, vault keypad bypass, bullion ledger capture, emergency red vault backup lamp)
- `scripts/world/mount_pleasant_loc10/satellite_uplink_controller.gd` (`SatelliteUplinkController` — Ku/C-band dish alignment, RF broadcast hijack for `M28`/`S03_03`, diesel sabotage hook for `S03_02`)
- `scripts/world/mount_pleasant_loc10/zesa_mount_pleasant_bridge.gd` (`ZesaMountPleasantBridge` — `SYS-02` `ZesaGridController` bridge + `zesa_grid_controllers` / `zesa_listener` enforcing exact `12.0 s` ATS blind spot & `90.0 s` contaminated-diesel blackout)
- `scripts/world/mount_pleasant_loc10/mount_pleasant_mission_socket_registry.gd` (`MountPleasantMissionSocketRegistry`)
- `scripts/world/mount_pleasant_loc10/mount_pleasant_ambience_audio_rig.gd` (`MountPleasantAmbienceAudioRig`)

### Data JSON Manifests (`data/zones/`)
- `data/zones/loc10_mount_pleasant_mission_sockets.json` (11 sockets across `M08`, `M28`, `S03_01`, `S03_02`, `S03_03`)
- `data/zones/loc10_mount_pleasant_ambience_locomotion.json` (94 dB choir bass curves, 5 spatial audio zones, 3 crowd density curves, 8 patrol waypoints)
- `data/zones/loc10_mount_pleasant_precincts.json` (`LOC-10` zone metadata, precinct map, ZESA 350 kVA genset spec)

---

## 2. Verification Summary (Godot 4.3.stable Headless)

Command:
```bash
~/.local/bin/godot4 --headless --path . --script res://tests/test_loc10_mount_pleasant.gd
```

Result:
- **`103 checks, 0 failures — LOC10_MOUNT_PLEASANT_TEST_OK` (exit code `0`)**
- Verified all 4 `.glb` files (`<= 2.5 MB`, `736` live mounted meshes, `0` missing materials), all 7 scenes, all 5 mission socket sets (`M08`, `M28`, `S03_01`, `S03_02`, `S03_03`), `94.0 dB` choir bass stealth masking & ZESA blackout acoustic drop, exact `12.0 s` ATS blind spot & `90.0 s` contaminated diesel blackout failover with vault emergency red lamp activation, AV/Vault/Satellite interactive hooks, filler stripper, and real `CharacterBody3D` solo & 2-player co-op walk-in/walk-out physics traversal through Auditorium, Elevated AV Booth, and Backstage Vault.

# VEH-02 Reference Sheet — Harare Toyota HiAce H200 Commuter Omnibus (Kombi)

**Project:** No Way Home (Harare, Zimbabwe — Godot 4.3 + Blender PBR)  
**Asset ID:** `VEH-02`  
**Date:** 2026-12-18  
**Primary Visual Reference Photo:** `assets/references/VEH-02/ref_photos/toyota_hiace_h200.jpg` (Toyota HiAce H200 Standard-Roof 5th-Generation Van / Commuter, Zimbabwe import profile)

---

## 1. Exact Real-World Dimensions (Toyota HiAce H200 Standard-Roof — 1-to-1 Lock)

| Parameter | Real-World Spec (mm) | Blender / Godot Scale (m) | Notes |
| --- | --- | --- | --- |
| **Overall Length** | 4,695 mm | **4.695 m** | Crisp flat-nose cab-over van (`+Y` forward in Blender, `-Z` forward in Godot) |
| **Overall Width** | 1,695 mm | **1.695 m** | Narrow-body H200 shell (excluding side mirrors; ~1.92 m with vertical mirrors) |
| **Overall Height** | 1,980 mm | **1.980 m** | Standard roof crown (~2.12 m with Harare roof rack & roof air vent) |
| **Wheelbase** | 2,570 mm | **2.570 m** | Front axle `Y = +1.34 m` (Godot `Z = -1.34 m`), Rear axle `Y = -1.23 m` (Godot `Z = +1.23 m`) |
| **Track Width** | 1,470 mm | **1.470 m** | Half-track `±0.735 m`, tight flush fitment inside sculpted wheel arches |
| **Ground Clearance** | 185 mm | **0.185 m** | Lower front bumper lip at `Z = 0.21 m`, rocker sill at `Z = 0.23 m` |
| **Wheel & Tire Spec** | 195/80R15C | Radius `0.335 m`, width `0.205 m` | 6-lug 15-inch commercial alloy/steel wheels with visible ventilated brake rotors & calipers |
| **Capacity / RHD** | 15-seater + driver/hwindi | RHD (`+X` driver) | Left-side (`-X` curb) animatable sliding door `SlidingDoor_Left` |

---

## 2. 1-to-1 Visual Breakdown from `toyota_hiace_h200.jpg`

- **Front Fascia & Grille:** Vertical stepped dual-bar chrome grille (`Z = 0.62–0.92 m`) with recessed horizontal black intake louvers behind it, topped by a short sloped nose hood (`Z = 0.92–1.14 m`) carrying the centered chrome Toyota oval emblem.
- **Headlights & Bumper:** Large rectangular crystal-clear multi-reflector headlights (`Z = 0.70–0.93 m`) wrapping cleanly into the front fenders with visible twin circular reflector bowls and amber corner turn signals; sculpted lower bumper with wide horizontal black central air dam, crisp lower aero lip, and deep vertical fog-lamp pockets on both corners.
- **Windshield & Mirrors:** Flush raked wrap-around windshield (`Z = 1.14–1.84 m`) with tight black frit border, dual parked wiper blades, interior windscreen route placard (`MBARE - COPACABANA - CBD`), and tall vertical side mirrors mounted on the lower front door window corner (matching the characteristic H200 front window drop-down sill).
- **Body Side & Sliding Door:** Crisp multi-station lofted flat-nose body with sharp horizontal shoulder crease below the beltline, subtle lower body rocker crease, recessed horizontal sliding-door track groove running along the left rear quarter panel, flush dark-tinted side glass band, and a **true open doorway cavity** behind `SlidingDoor_Left` revealing the full 15-seater cabin interior, stepwell, and RHD cockpit.
- **Rear Hatch & Bumper:** Vertical stepped tailgate with recessed number plate pocket, vertical wrap-around red/amber/clear tail lamps, rear window, and stepped black/body rear bumper.

---

## 3. Harare Kombi Route Liveries & Hwindi Ambience References

### Authentic Harare Livery Palette
- **Primary Route (`mbare_cbd` — Default Hero Livery):** Crisp white Toyota HiAce H200 body with bold **Harare White / Zimbabwe Green (`#117A3D`) / Crimson Red (`#C81E24`) / Gold (`#EAB822`)** racing stripe along the lower shoulder & sliding door, plus windscreen destination placard **`MBARE - COPACABANA - CBD`**.
- **Secondary Routes (Switchable in Godot `Veh02KombiController`):**
  - `chitungwiza_copacabana` — Royal Cobalt Blue / Sky Cyan / Gold (`CHITOWN - COPACABANA`)
  - `highfield_market_square` — Emerald Green / Sunburst Gold (`HIGHFIELD - MARKET SQ`)

### Real Harare Photo, Video & Hwindi Rank Ambience References
- **Photo Reference (Local):** `assets/references/VEH-02/ref_photos/toyota_hiace_h200.jpg` — Toyota HiAce H200 3/4 exterior geometry, grille, crystal headlights, bumper fog recesses, mirrors, and roof rack mounting stanchions.
- **Video References (Harare Kombi Traffic, Ranks & Hwindi Culture):**
  - *Copacabana, the busiest bus terminus in Harare Zimbabwe* (`https://www.youtube.com/watch?v=G1OqK-doPJY`) — Copacabana rank boarding flow, Mbare/Siyaso routes, tightly packed white Toyota HiAce kombis.
  - *Kombi drivers & Hwindi guys are causing havoc along Chinhoyi street* (`https://www.youtube.com/watch?v=AZMvDrX_SG8`) — Kenneth Kaunda Ave, Julius Nyerere Way, Jason Moyo & Chinhoyi St kombi driving behavior and hwindi door-hanging posture.
  - *The Amazing Kombis of Harare Zimbabwe in Africa* (`https://www.youtube.com/watch?v=Zg9jI7Z5cNY`) — Simon Mazorodze Rd & Rotten Row commuter omnibuses, rear-door & sliding-door passenger boarding, Harare road dust & liveries.
  - *Inside A Harare Kombi After 20 Years (Zimbabwe)* (`https://www.youtube.com/watch?v=OKPmcbeTL-g`) — Interior 15-seater vinyl bench layout, narrow aisle, hwindi fare collection (`$0.50–$1.00 USD`), and Beatrice/Simon Mazorodze Rd audio ambience.
- **Hwindi Ambience Cues:** Rapid rhythmic door-slap on the sliding door frame, overlapping calls (*"Mbare! Mbare Musika! Copacabana! Pinda tiende!"*), diesel 2KD/5L idle clatter, and fast two-stage sliding door slam once the last commuter steps onto the steel stepwell.

---

## 4. CC0 PBR Texture Provenance (Zero Untextured Materials)
All materials use real image-based CC0 1K PBR textures sourced from **Poly Haven** (`assets/textures/veh02_kombi/cc0/`) plus real Harare tarmac PBR maps (`assets/textures/pbr/asphalt_harare/` for Cycles studio ground), packed directly into `assets/models/vehicles/veh02_hiace_kombi_pbr.glb`:
- `metal_plate_02` (Diffuse, Normal GL, Roughness, Metallic) — Wheels, 6-lug hubs, brake rotors, chrome dual-bar grille, Toyota emblem, exhaust, stepwell.
- `blue_metal_plate` (Diffuse, Normal GL, Roughness) — Automotive clearcoat paint & livery stripe metallic micro-grain.
- `rubber_tiles` (Diffuse, Normal GL, Roughness) — Treaded commercial tires, window gaskets, lower bumper intake, mudflaps, roof rack.
- `fabric_leather_02` (Diffuse, Normal GL, Roughness) — 15-seater interior vinyl bench rows, driver cab seats, dashboard, interior door cards.
- `leather_white` (Diffuse, Normal GL, Roughness) — Automotive white clearcoat & glass/lens micro-surface normal/roughness variation.

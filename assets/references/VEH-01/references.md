# VEH-01 — Hero Honda Fit (2010 2nd-Gen GE6) Real-Reference Specification

**Project:** No Way Home (Harare, Zimbabwe) — Godot 4.3 + Blender 5.0 PBR  
**Asset ID:** `VEH-01`  
**Date:** 2026-12-18  
**Role:** Hero driveable ex-Jap hatchback (Munashe's daily/mission vehicle) with sculpted mono-volume GE6 wedge bodywork, detailed RHD cabin & cracked Harare dash, concealed trunk weapon/disguise stash, and toggleable Hood-Mounted EMP Coil assembly.

---

## 1. Primary Real-World Visual, Video & Ambience References

- **Primary Hero Reference Photo (Inspected 1-to-1):**
  - `assets/references/VEH-01/ref_photos/honda_fit_ge6.jpg` — 2010 JDM Honda Fit GE6 (Champagne-Silver Metallic, BE FORWARD Ref `BM527613`, front 3/4 exterior showing iconic cab-forward wedge hood with V-creases, steeply raked panoramic windshield, triangular A-pillar front quarter glass, swept-back triangular multi-reflector headlights, trapezoidal black honeycomb upper grille with chrome Honda "H" emblem, lower bumper air dam & corner creases, and flush 15" wheels).
- **Video & Walkaround References (MISSION_TASKBOARD.md):**
  - JDM Honda Fit GE6 (2008–2013) exterior 360° walkarounds & Harare CBD/Avenues ex-Jap commuter traffic footage (right-hand-drive `DBA-GE6` 1.3L i-VTEC).
  - Harare Mushikashika & private Honda Fit street-level reference clips (Samora Machel Ave, Julius Nyerere Way, Borrowdale Rd) showing sun-faded/cracked dashboard tops, post-2006 Zimbabwe yellow/white CVR registration plates (`AEI 3475`), and highveld tarmac reflections.
- **Audio / Ambience Reference Notes:**
  - L13A 1.3L i-VTEC idle & CVT acceleration whine, hollow compact hatchback door thud, rear tailgate gas-strut lift, and bench-tech EMP capacitor whine/discharge crackle over Harare CBD traffic ambience.

---

## 2. Exact Real-World Honda Fit GE6 Dimensions (1:1 Metric)

| Dimension / Parameter | JDM 2010 Honda Fit GE6 Spec | Model Target (Meters, 1:1) |
| :--- | :--- | :--- |
| **Overall Length** | **3,900 mm** | **3.900 m** (`Y: -1.950` to `+1.950`) |
| **Overall Width** | **1,695 mm** (excl. mirrors) | **1.695 m** (`X: -0.8475` to `+0.8475`) |
| **Overall Height** | **1,525 mm** | **1.525 m** (`Z: 0.000` to `1.525`) |
| **Wheelbase** | **2,500 mm** | **2.500 m** (Front axle `Y = +1.250`, Rear `Y = -1.250`) |
| **Track (Front / Rear)** | **1,490 mm** / **1,475 mm** | **1.490 m** (`X = ±0.745`) |
| **Ground Clearance** | **150 mm** | **0.150 m** |
| **Curb Weight** | **1,040 kg** | **1,040 kg** (`VehicleBody3D.mass`) |
| **Wheels & Tires** | **15" 7-spoke alloy** (`175/65R15`, 4×100 PCD) | Tire radius **0.295 m**, width **0.185 m**, 15" rim |
| **Steering Layout** | **Right-Hand Drive (RHD)** | RHD (`+X` right side in Godot `-Z` forward) |
| **Registration Plate** | Zimbabwe post-2006 CVR private | **`AEI 3475`** (Golden Yellow + green `ZW` badge) |

---

## 3. Key Real-Reference Styling Breakdown (`honda_fit_ge6.jpg`)

1. **Mono-Volume Cab-Forward Wedge:** Short, steeply sloped hood transitioning smoothly across a recessed black wiper cowl into a panoramic raked windshield (`~31°`) and tall crowned roofline.
2. **Sharp Creased Sheetmetal (No Blobby Subsurf):**
   - Dual hood **V-creases** converging from the A-pillar bases toward the upper grille corners.
   - Crisp rising **side beltline character crease** running from the front wheel-arch lip through the flush door handles into the rear taillights.
   - Clean lower door sill indentation & crisp flared wheel-arch lips with recessed black inner liners.
3. **Front Fascia:**
   - **Trapezoidal black honeycomb upper grille** tapering downward to a subtle V, with a 3D chrome **Honda "H" emblem** in a rounded-trapezoid bezel.
   - **Swept-back triangular multi-reflector headlights** flush with the front fenders: recessed chrome multi-facet reflector bowl, central round halogen reflector + bulb cap, amber corner signal, and curved clear glass lens.
   - Smooth sculpted bumper bridge, wide trapezoidal lower air dam with horizontal black slats, sculpted corner bumper creases, and **`AEI 3475`** Zimbabwe license plate.
4. **Greenhouse & Rear Hatch:**
   - Flush A-pillars framing the signature GE6 **triangular front quarter glass**, slim black B/C-pillar trim, oval body-colored wing mirrors on black triangular door bases, upright 5-door tailgate (`RearHatchPivot`), roof spoiler, and vertical-wraparound taillights.
5. **Hero Modifications (VEH-01):**
   - **Toggleable Hood-Mounted EMP Coil:** Low-profile bolted steel mounting plate, **wound copper toroidal coil**, capacitor discharge core (cyan emissive toggle), and **braided cable harness** routed into the windshield cowl.
   - **Detailed RHD Cabin & Trunk Stash:** Sun-baked cracked dark dashboard, triple-pod gauges, 3-spoke steering wheel, bolstered seats, 60/40 rear bench, and hinged trunk false-floor weapon/disguise stash.

---

## 4. CC0 PBR Texture Provenance (`assets/textures/veh01_honda_fit/`)

Every material uses packed image-based CC0 PBR textures (Diffuse/Albedo + OpenGL Normal + Roughness — **0 untextured materials**):

| Texture Set | CC0 Source | Application |
| :--- | :--- | :--- |
| `champagne_paint/` | Poly Haven `blue_metal_plate` (1K) tinted to Champagne-Silver Metallic (`YR-578M`) | Clearcoat body panels, hood, doors, tailgate, mirrors, spoiler |
| `brushed_alloy/` | Poly Haven `metal_plate` (1K) | 15" 7-spoke alloys, Honda "H" emblem, headlight reflectors, brake discs |
| `dark_metal_trim/` | Poly Haven `metal_plate_02` (1K) | Honeycomb grille, wiper cowl, window frames, EMP steel mount & braided harness |
| `cracked_leather_dash/` | Poly Haven `fabric_leather_02` (1K) | Sun-baked cracked Harare dashboard, steering wheel rim, armrests |
| `seat_fabric/` | Poly Haven `denim_fabric` (1K) | Bolstered front bucket seats, 60/40 rear bench, disguise pack |
| `tire_tread/` | Poly Haven `asphalt_02` (1K) + grooved tread composite | Sculpted 175/65R15 treaded rubber tires & weatherstrips |
| `emp_copper_metal/` | Poly Haven `rusty_metal_02` (1K) + copper tint | Hood-mounted toroidal EMP copper windings & busbars |
| `trunk_carpet/` | Poly Haven `dirty_carpet` (1K) | Trunk cargo bay & false-floor stash lid |
| `zim_plate/` | Poly Haven `metal_plate` (Nor/Rough) + embossed **`AEI 3475`** Zimbabwe CVR plate | Front & rear Zimbabwe license plates |

---

## 5. 3D Base Mesh Attribution (CC-BY 4.0)

- **Base Artist-Modeled Vehicle Mesh:** Honda Fit 3D hatchback mesh (staged from `honda-fit.glb`, licensed under **Creative Commons Attribution (CC-BY 4.0)**).
- **Modifications for *No Way Home* (`VEH-01`):**
  - Decompressed from `EXT_meshopt_compression` for native Blender 5.0 & Godot 4.3 import.
  - Normalized to exact 1:1 metric scale (**Length = 3.900 m**, centered `X = 0, Y = 0`, tires resting on `Z = 0`, front facing `+Y` in Blender / `-Z` forward in Godot 4.3).
  - Upgraded exterior body shell (`Color_L02`) to Metallic Champagne-Silver (`YR-578M`) automotive clearcoat PBR, tires (`tire1`) to CC0 rubber tread PBR, glass materials to glossy tinted clearcoat, and attached compact CC0 micro-grain swatch maps to every material (**48 PBR materials, 0 untextured**).
  - Added raycast-aligned Zimbabwe golden-yellow license plates (**`AEI 3475`**) front & rear and the toggleable copper toroidal **`HoodEMPCoil`** assembly + braided power harness.

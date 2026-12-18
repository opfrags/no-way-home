# HANDOFF — LOC-12: Harare Airport District (`ZoneRoot_Airport`) Real-Reference PBR Rebuild

**Date:** `2026-12-18`  
**Status:** **READY FOR REVIEW (Real-Reference Rebuild Complete — Do Not Push Until Approved)**  
**Zone:** `ZoneRoot_Airport` (Airport Road / Joshua Mqabuko Nkomo Expressway, R.G.M. International Airport Conical Control Tower & Terminal Podium, Cargo Terminal Customs Bay, Private Charter Hangar 04)  
**Missions Supported:** `M09` (*Ex-Jap Express*), `M10` (*Customs Clearance*), `M32` (*The Boardroom of Dust*), `E04` (Runway / Charter Escape Ending)

---

## 1. Summary of Real-Reference Rebuild Changes

Following Jeremy's rejection of the previous boxy/unreferenced renders, both LOC-12 hero GLBs were completely rebuilt from scratch against `assets/references/LOC-12/ref_photos/rgm_airport_tower.jpg` and verified Harare architectural references:

1. **`assets/models/airport_loc12/airport_rd_cargo_terminal_pbr.glb`** (`22.29 MB`)
   - **Hero Landmark (1-to-1 Match to `rgm_airport_tower.jpg`):** Iconic tapered white conical Great Zimbabwe-inspired RGM International Airport Control Tower with 4 horizontal 360° grey chevron/zigzag relief bands framing recessed dark-glazed triangular windows, curved navy-blue `"HARARE INTERNATIONAL AIRPORT"` upper-cone lettering, flared black-glazed octagonal ATC cab with dark corner mullions, cantilevered white octagonal cornice overhang, and white geometric star/triangle lattice pyramidal dome cap.
   - **Connected Terminal Podium:** Sweeping curved white cylindrical drum podium with continuous dark horizontal ribbon windows & white vertical mullions, linked to the two-story white terminal wing featuring three flat cantilevered entrance canopies on paired white concrete pylons braced by diagonal steel tension struts, fronted by a mounded green lawn and red flowering planter border.
   - **Airport Road Dual Carriageway & Royal Palm Median:** Four-lane weathered asphalt expressway with white dashed lane lines, yellow shoulder lines, Harare black-and-white kerbs, twin-arm streetlights, Zimbabwean green directional overhead gantry, and a wide `6m` central median planted with **12 multi-frond Royal Palms** (ringed pale-grey trunks, glossy green crownshafts, 18 arching pinnate fronds with individual angled leaflets — zero cones/blobs) set in **alternating grey crushed-gravel rectangles and lush green grass strips**, framed by **red-earth Zimbabwe Highveld veld**.
   - **Adjacent RGM Cargo Terminal & ZIMRA Customs Bay:** Corrugated-steel freight hall with cobalt-blue signage fascia, raised concrete dock with hazard edge, 3 roller-shutter freight bays with steel dock levelers & rubber bumpers, yellow-striped forklift customs inspection bay (`Anchor_VEH07_CustomsForklift`), brushed-aluminum ULD air-freight containers (`AKE 48210 ZW`), and wooden customs crates.

2. **`assets/models/airport_loc12/private_charter_hangar_pbr.glb`** (`14.47 MB`)
   - **Weathered Corrugated Steel Charter Hangar (`28m × 22m × 11.4m`):** Concrete dado plinth, weathered corrugated steel walls/roof, navy aviation fascia (`"PRIVATE CHARTER — HANGAR 04 • EXECUTIVE AVIATION APRON • FVRG / HARARE"`), **5 exposed interior Warren steel portal trusses** illuminated by warm high-bay LED fixtures, and **half-open heavy multi-leaf sliding steel hangar doors** riding on an overhead box-beam steel track and recessed floor guide rails.
   - **Executive Apron & Night Ops Infrastructure:** Attached white-plaster flight-ops wing, concrete apron with yellow taxiway lead-in centerline, nose-wheel stop-bar (`T`), and stand boundary markings (`Anchor_CharterStand04`), 3 tall halogen/LED apron floodlight masts with red aviation obstruction beacons, dedicated **JET A-1 Fuel Bowser Bay** (canopy, red crash bollards, fuel dispenser, above-ground tank, warning sign), stacked wooden customs crates & ULD container, caged 250 kVA ZESA standby diesel generator, and **perimeter alpha-cutout diamond chain-link security fence** with angled security arms and CAAZ/ZIMRA warning signage.

---

## 2. Binary glTF 2.0 & PBR Texture Audit

| Asset | File Size | Meshes | Materials | Embedded Images | Untextured Materials |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `assets/models/airport_loc12/airport_rd_cargo_terminal_pbr.glb` | `22.29 MB` | `347` | `25` | `46` | **`0`** |
| `assets/models/airport_loc12/private_charter_hangar_pbr.glb` | `14.47 MB` | `218` | `21` | `36` | **`0`** |

- **CC0 PBR Provenance:** 11 Poly Haven CC0 1K PBR sets (Diffuse + Normal + Roughness: `painted_plaster_wall`, `asphalt_02`, `brushed_concrete`, `worn_corrugated_iron`, `corrugated_iron_02`, `gravel`, `red_laterite_soil_stones`, `grass_ground`, `metal_plate_02`, `plywood`, `palm_bark`) + 23 custom high-res PBR image maps.
- **Zero Low-Poly Vehicles/Aircraft:** Clean runtime anchors (`Anchor_VEH07_CustomsForklift`, `Anchor_CharterStand04`) preserved.

---

## 3. Rendered Cycles 1280×720 Previews & Reference Comparison Board

- **Daylight Preview (Highveld Nishita Sky):**
  - `assets/renders/loc12/closeup_airport_rd_cargo_day.png`
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/closeup_airport_rd_cargo_day.png`
- **Night Preview (ZESA Blackout / Apron Floodlights):**
  - `assets/renders/loc12/closeup_charter_hangar_night.png`
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/closeup_charter_hangar_night.png`
- **Side-by-Side Reference vs 3D Render Comparison Board:**
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/ref_comparison_LOC12.png`
- **Reference Pack Expanded:** `assets/references/LOC-12/references.md` updated with full **50-photo slot breakdown** and **8 verified YouTube reference video / field-audio URLs**.
- **Git Push:** Not pushed to GitHub per instructions.

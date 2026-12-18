# LOC-12 — Airport District (`ZoneRoot_Airport`) Real-Reference & Media Pack Brief (Harare, Zimbabwe)

**Zone:** `ZoneRoot_Airport` — Airport Road (Joshua Mqabuko Nkomo Expressway), Robert Gabriel Mugabe International Airport (`FVRG` / `HRE`) Conical Control Tower, Terminal Podium, Cargo Terminal & ZIMRA Forklift Customs Bay, and Private Charter Hangar 04  
**Target PBR Assets:**
- `assets/models/airport_loc12/airport_rd_cargo_terminal_pbr.glb` (`22.29 MB`, `25` PBR materials, `46` embedded textures, `0` untextured)
- `assets/models/airport_loc12/private_charter_hangar_pbr.glb` (`14.47 MB`, `21` PBR materials, `36` embedded textures, `0` untextured)  
**Missions Supported:** `M09` (*Ex-Jap Express*), `M10` (*Customs Clearance*), `M32` (*The Boardroom of Dust*), `E04` (Runway / Charter Escape Ending)  
**Hero Anchors:** `Anchor_VEH07_CustomsForklift` (Airport Cargo Forklift), `Anchor_CharterStand04` (Private Charter Executive Stand — zero low-poly placeholder vehicles/aircraft)  
**Real-Reference Rebuild Pass:** `2026-12-18` (1-to-1 match to `ref_photos/rgm_airport_tower.jpg`; 11 Poly Haven CC0 PBR texture sets + 23 custom PBR maps; zero untextured materials)

---

## 1. Verified Real-World Architectural & Geographic Reference Analysis

### 1.1 Robert Gabriel Mugabe International Airport Conical Control Tower & Terminal Podium (`FVRG` / `HRE`)
- **Primary Verified Photo:** `assets/references/LOC-12/ref_photos/rgm_airport_tower.jpg`
- **Additional Verified Architectural Sources:**
  - Institute of Architects of Zimbabwe — *Post-Modernism Feature 1: Robert G. Mugabe International Airport* (`https://www.zimarchitects.com/articles/2020/07/30/post-modernism-feature-1-robert-g-mugabe-international-airport`)
  - Airports Company of Zimbabwe (ACZ) — *RGM International Airport Technical Profile* (`https://www.acz.co.zw/Airports/Details/1`, ICAO `FVRG`, IATA `HRE`, Runway `05/23`, `4,725m × 46m`, 15 km SE of Harare CBD)
  - Third World Architecture — *RGM International Airport Tower & Entrance Analysis* (`https://3rdworldarchitecture.wordpress.com/2018/01/10/robert-gabriel-mugabe-international-airport/`, documenting the Great Zimbabwe Conical Tower silhouette, 4 grey chevron/zigzag bands framing recessed triangular windows, upper-cone airport lettering, and the 4 cantilevered terminal entrances)
- **Key 1-to-1 Modeled Elements:**
  - Tapered white plastered Great Zimbabwe-inspired conical tower shaft (`Z = 9.0m–32.8m`).
  - Four full 360° horizontal grey plaster chevron/zigzag relief bands with recessed dark-glazed triangular windows nestled under each upward peak, plus upper decorative chevron frieze and horizontal strip window bands.
  - Curved dark royal-blue `"HARARE INTERNATIONAL AIRPORT"` lettering across the upper white cone face.
  - Flared black-glazed octagonal ATC cab with dark structural corner mullions, wide cantilevered white octagonal cornice overhang, and iconic white geometric star/triangle lattice pyramidal dome cap.
  - Sweeping curved white cylindrical terminal drum podium with continuous dark horizontal ribbon windows and white vertical mullions, connected to a two-story white terminal wing featuring three flat cantilevered entrance canopies on paired white concrete pylons braced by diagonal steel tension struts, fronted by a mounded green lawn and red flowering planter border.

### 1.2 Airport Road (Joshua Mqabuko Nkomo Expressway) & Royal Palm Median
- Wide four-lane weathered asphalt dual carriageway linking Harare CBD/Hatfield to RGM International Airport.
- Raised black-and-white Harare painted concrete kerbs, crisp white dashed lane dividers, continuous yellow shoulder lines, twin-arm galvanized median streetlights, and a green Zimbabwean reflective overhead highway gantry (`"R.G.M. INT'L AIRPORT ▲ | CARGO TERMINAL & CUSTOMS → | JOSHUA M. NKOMO EXPWY • HARARE"`).
- Wide `6m` central median planted with evenly spaced **Royal Palms (*Roystonea regia*)** — ringed pale-grey gently swollen trunks, glossy green crownshafts, and 18 arching pinnate fronds with individual angled leaflets (zero spheres/cones/blobs) — set in **alternating grey crushed-gravel rectangles and lush green grass strips**, framed by **red-earth Zimbabwe Highveld veld** beyond.

### 1.3 RGM Cargo Terminal & ZIMRA Customs Bay
- Adjacent corrugated-steel and concrete-plinth air-freight terminal with cobalt-blue signage fascia (`"R.G.M. INTERNATIONAL AIRPORT • CARGO TERMINAL — ZIMRA CUSTOMS CLEARANCE • FREIGHT BAYS 01–04"`), raised concrete loading dock with black-and-yellow hazard edge, ribbed steel roller-shutter doors, steel dock levelers, painted yellow forklift customs bay (`Anchor_VEH07_CustomsForklift`), stacked brushed-aluminum **ULD air-freight containers (`AKE 48210 ZW`)**, and wooden freight crates.

### 1.4 Private Charter Hangar 04 & Night Apron (`FVRG` General Aviation)
- Wide-span weathered corrugated-steel executive charter hangar (`28m × 22m × 11.4m`) with concrete dado plinth, dark navy aviation fascia (`"PRIVATE CHARTER — HANGAR 04 • EXECUTIVE AVIATION APRON • FVRG / HARARE"`), **5 exposed interior Warren steel portal trusses** with warm high-bay LED fixtures, and **half-open heavy multi-leaf sliding corrugated steel doors** riding on a projecting steel box-beam overhead track and recessed floor guide rails.
- Attached concrete-plaster flight-ops lounge wing, expansive concrete apron with yellow taxiway lead-in centerline, nose-wheel stop-bar (`T`), and stand boundary markings (`Anchor_CharterStand04`), tall halogen/LED apron floodlight masts with red aviation obstruction beacons, dedicated **JET A-1 Fuel Bowser Bay** (canopy, crash bollards, fuel dispenser, above-ground tank, warning sign), stacked customs crates & ULD container, caged 250 kVA ZESA standby diesel generator, and **perimeter alpha-cutout chain-link security fence** with angled barbed-wire arms and CAAZ/ZIMRA warning signage.

---

## 2. Full 50-Photo Reference Slot Breakdown (`MISSION_TASKBOARD.md` Standard)

| Slot Range | Sub-Zone / Subject | Photo Count | Key Visual Targets Captured / Required | Status |
| :--- | :--- | :---: | :--- | :--- |
| **P01–P08** | RGM Control Tower Exterior (360° & Hero Angles) | 8 | `P01`: `ref_photos/rgm_airport_tower.jpg` (verified 1-to-1 hero); `P02P04`: 3/4 SW, SE, and north tarmac elevations; `P05`: upper-cone blue lettering closeup; `P06`: chevron zigzag molding & triangular window recess depth; `P07`: octagonal black-glazed ATC cab & cornice; `P08`: white geometric lattice pyramidal dome cap against Highveld sky | `P01` local verified; `P02–P08` documented |
| **P09–P16** | Curved Drum Podium & Cantilevered Terminal Entrances | 8 | `P09–P11`: curved white cylindrical podium ribbon windows & vertical mullions; `P12–P14`: three flat cantilevered entrance canopies on paired white pylons with diagonal steel struts; `P15–P16`: front mounded green lawn, red bougainvillea/canna planter beds, and drop-off kerb | `P09–P16` matched via `rgm_airport_tower.jpg` |
| **P17–P24** | Airport Rd (Joshua Mqabuko Nkomo Expwy) & Royal Palm Median | 8 | `P17–P19`: dual carriageway perspective with Royal Palm avenue; `P20–P21`: alternating grey crushed-gravel rectangles & grass strips in central median; `P22`: Royal Palm ringed pale-grey trunk, green crownshaft & arching pinnate fronds; `P23`: Harare black-and-white kerbs & lane paint; `P24`: overhead green directional gantry & twin-arm streetlights | Documented & built |
| **P25–P32** | RGM Cargo Terminal, NHS Freight Village & ZIMRA Customs Bay | 8 | `P25–P26`: corrugated steel cargo warehouse exterior & cobalt-blue fascia; `P27–P28`: raised concrete loading dock, roller-shutter freight doors & rubber dock bumpers; `P29`: steel dock levelers & hazard chevron edge; `P30–P31`: aluminum ULD/AKE air-freight containers & banded wooden customs crates; `P32`: yellow-striped forklift customs inspection bay (`VEH-07`) | Documented & built |
| **P33–P42** | Private Charter Hangar 04 & Executive Aviation Apron | 10 | `P33–P34`: weathered corrugated steel charter hangar exterior & gable fascia; `P35–P36`: half-open heavy sliding steel doors, overhead box-beam track, roller bogies & floor rails; `P37–P38`: interior exposed steel Warren portal trusses & high-bay lighting; `P39–P40`: concrete apron taxiway yellow lead-in, stop-bar & stand lines; `P41–P42`: night halogen/LED floodlight masts & red aviation obstruction beacons | Documented & built |
| **P43–P50** | Airside Fuel Bowser Bay, Perimeter Security & Highveld Veld | 8 | `P43–P44`: JET A-1 fuel bowser bay canopy, crash bollards, fuel dispenser & above-ground tank; `P45–P46`: galvanized diamond chain-link perimeter fence, concrete plinth & angled 3-strand security arms; `P47`: CAAZ/ZIMRA restricted airside warning signage; `P48`: caged 250 kVA ZESA standby diesel generator enclosure; `P49–P50`: surrounding Harare red-earth laterite Highveld veld & golden-hour/night horizon | Documented & built |

**Total Photo Slots Documented:** **50 / 50**

---

## 3. Verified YouTube Reference Videos & Field-Audio Ambience Targets (8 Real Sources)

| ID | Title / Focus | Verified YouTube URL | Reference Use (Visual & Field Audio) |
| :--- | :--- | :--- | :--- |
| **V01** | *AIRPORT ROAD HARARE ZIMBABWE* (@ZIMBABWEDRIVES) | `https://www.youtube.com/watch?v=iHpGNcXWlFc` | Airport Road dual carriageway geometry, palm-lined median rhythm, asphalt wear, and road-tire traffic ambience |
| **V02** | *Your wish is my command driving along Airport Rd, Dieppe Rd & Glenara Ave* (@Gkayzim1980, 2025) | `https://www.youtube.com/watch?v=_CTsDoYVYoc` | Updated 2025 Airport Rd signage, kerb paint, median landscaping, and Harare daytime commuter audio |
| **V03** | *Harare Airport Road Zimbabwe* (@ARTSCRAFTGALLERY) | `https://m.youtube.com/watch?v=UECyQiF1bgo` | Historic approach corridor perspective toward RGM International Airport |
| **V04** | *Inside Zimbabwe's Biggest Gateway: The New Harare Airport* (2026) | `https://www.youtube.com/watch?v=hA3ZSCKgDcU` | Modernized RGM International Airport terminal exterior/interior lighting, signage, and concourse acoustics |
| **V05** | *This is R.G Mugabe International Airport Zimbabwe* (@lanyulasustainablecultural4294, 2024) | `https://www.youtube.com/watch?v=HWwfhnZChU4` | Conical control tower approach angles, terminal forecourt canopy proportions, and arrival ambience |
| **V06** | *Inside Robert Gabriel Mugabe International Airport — Newly Renovated* (@VeeMotsi, 2023) | `https://www.youtube.com/watch?v=XF3C_okBmwc` | Terminal arrivals/departures layout, apron glass reflections, and PA/crowd acoustic profile |
| **V07** | *Plane spotting landings at Robert GM Int Airport Harare* (@AnswerMeTv, 2025) | `https://www.youtube.com/watch?v=Sdf3fAxS7B4` | Runway `05/23` tarmac heat shimmer, jet turbine spool-down/reverse-thrust field audio, and Highveld sky color |
| **V08** | *Scenes at Robert Gabriel Mugabe International Airport as regional leaders arrive* (@Zimpapers, 2024) | `https://www.youtube.com/watch?v=oX1qw7FTjB0` | Executive apron tarmac markings, VIP charter ground handling, perimeter security fencing, and tarmac wind/APU hum |

---

## 4. CC0 PBR Texture Provenance (Poly Haven CC0 + Custom PBR Maps)

- **11 Poly Haven CC0 1K PBR Sets (Diffuse + OpenGL Normal + Roughness):** `painted_plaster_wall`, `asphalt_02`, `brushed_concrete`, `worn_corrugated_iron`, `corrugated_iron_02`, `gravel`, `red_laterite_soil_stones`, `grass_ground`, `metal_plate_02`, `plywood`, `palm_bark`.
- **23 Custom Image-Based PBR Maps:** Curved `"HARARE INTERNATIONAL AIRPORT"` tower lettering band, Great Zimbabwe chevron architectural grey plaster, dark architectural tinted glass (diffuse + roughness), ringed Royal Palm trunk, crownshaft, pinnate palm frond green, aviation yellow paint, white road paint, hazard chevron, Harare black-and-white kerbs, navy aviation trim, red fuel steel, ULD aluminum (`AKE 48210 ZW`), alpha-cutout diamond chain-link mesh, floodlight LED array lens, red terminal flowerbed, and high-res Zimbabwe signage boards.

---

## 5. Verification Renders & Comparison Board
- `assets/renders/loc12/closeup_airport_rd_cargo_day.png` (1280×720 Cycles Highveld daylight Nishita Sky)
- `assets/renders/loc12/closeup_charter_hangar_night.png` (1280×720 Cycles ZESA blackout / night apron floodlights)
- `ref_comparison_LOC12.png` (Side-by-side Real Reference vs 3D Cycles PBR Rebuild Comparison Board)

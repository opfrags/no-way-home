# VEH-06 — VIP & Government Motorcade Pack Real-World Reference Brief

**Date:** 2026-12-18  
**Pack Scope:** Four high-detail Harare VIP & Government Motorcade vehicles exported in `assets/models/vehicles/veh06_vip_motorcade_pbr.glb` with clean named root nodes:
1. `Viper_LC300_MatteBlack` — Viper Matte-Black Toyota Land Cruiser 300 (with M01 shortable rear-door child-lock relay interactable)
2. `Escort_Fortuner_SUV` — Toyota Fortuner Escort SUV
3. `Maybach_SClass_PapaGold` — Mercedes-Maybach S-Class "Papa Gold" Two-Tone Luxury Variant
4. `Govt_Motorcade_ExecSedan` — Government Motorcade Black Executive Sedan (with discreet roof/grille/dashboard blue-red-amber strobe hooks & fender flagstaffs)

---

## Local Photo & Video Reference Index (MISSION_TASKBOARD.md Aligned)

### Primary Visual Reference Photo (Inspected 1-to-1)
- `assets/references/VEH-06/ref_photos/land_cruiser_300.jpg` — Front 3/4 reference photograph of the Toyota Land Cruiser 300 (J300) showing the upright square-jawed vertical front fascia, deep U-shaped center concave hood power-dome scoop flanked by raised hood ridges, large trapezoidal 4-bar horizontal silver/chrome grille with centered Toyota oval emblem, slim horizontal triple-LED headlamps with bright amber L-shaped DRL bars, vertical black ribbed side bumper intakes, corner LED foglamps with L-shaped chrome surrounds, flat-planed raked windshield, squared trapezoidal wheel arches, and large wing mirrors.

### Verified Manufacturer, Spec & Harare Motorcade Web/Video References
1. **Toyota Land Cruiser 300 (J300) Official Brochure & Dimensions** — `https://www.toyotabharat.com/documents/brochures/e-brochure-lc-300.pdf` and `https://www.mongatoyota.in/showroom/lc300/` (4,985 mm L × 1,980–1,990 mm W × 1,945–1,955 mm H, 2,850 mm wheelbase).
2. **Toyota Fortuner (AN160 2nd-Gen Facelift) Specs & Styling** — `https://www.carexpert.co.nz/toyota/fortuner/2024` and `https://www.toyotarwanda.com/en/range/toyota-rwanda/fortuner` (4,795 mm L × 1,855 mm W × 1,835 mm H, 2,745 mm wheelbase, upswept rear C-pillar window kick).
3. **2026/2027 Mercedes-Maybach S 680 4MATIC Two-Tone ("Obsidian Black + Kalahari Gold")** — `https://www.mbusa.com/en/vehicles/model/s-class/maybach/s680z4`, `https://www.edmunds.com/mercedes-benz/maybach/2026/st-402100635/features-specs/`, `https://hollmann.international/vehicle/27G0062/`, and `https://xr793.com/wp-content/uploads/2023/10/2022-Mercedes-Benz-Maybach-S-Class-Specs-AUS.pdf` (5,469 mm L × 1,921 mm W × 1,510 mm H, 3,396 mm wheelbase, 15-bar vertical-slat chrome grille, upright hood star, monoblock dish alloys).
4. **Zimbabwe Republic Police (ZRP) Presidential & VIP Motorcade Protocol (Harare)** — `https://zrp.gov.zw/?p=7841` (ZRP Press Statement, 31 May 2024: Harare motorcade clearance, blue/red strobe protocols on Samora Machel Ave, Borrowdale Rd, and Airport Rd).

---

## 1. Viper Matte-Black Toyota Land Cruiser 300 (J300)
- **Real-World Dimensions:** Length **4,985 mm**, Width **1,980 mm**, Height **1,945 mm**, Wheelbase **2,850 mm**, Ground Clearance **230 mm**.
- **Hard-Surface Exterior Styling Cues (Matched 1-to-1 to `ref_photos/land_cruiser_300.jpg`):**
  - Massive square-jawed flagship SUV silhouette with boxy vertical nose and deep U-shaped center concave power-dome scoop on the hood flanked by raised outer hood ridges.
  - Huge vertical trapezoidal 4-bar horizontal silver/chrome grille with twin thin ribs per bar and centered 3D Toyota oval emblem, plus concealed red/blue VIP escort grille strobes.
  - Slim sharp horizontal triple-LED projector headlamps with bright amber L-shaped DRL bars, vertical black ribbed side bumper intakes directly below each headlamp, and recessed corner white LED foglamps with L-shaped chrome surrounds.
  - Squared-off muscular trapezoidal wheel arches over 20-inch machined 6-lug alloys with brake rotors & calipers, chrome/matte-black wing mirrors on stalks, flat-planed dark privacy glazing with crisp individual A/B/C/D pillars, illuminated running boards, and low-profile roof rails.
  - Finished in stealth **Satin Matte-Black** wrap.
- **Mission M01 Gameplay Hook:**
  - Separate shortable **Rear-Door Child-Lock Relay** panel (`ViperLC300_RearDoorChildLockRelay`) recessed into the right-rear door sill/B-pillar jamb (`12V CAN-BUS` copper-contact relay block) that can be shorted during Mission **M01** to lock or force-release the rear passenger compartment.
- **Zimbabwean Plate:** `AFZ 0300` (reflective white front / reflective yellow rear, black embossed characters).

## 2. Toyota Fortuner Escort SUV (AN160 Facelift)
- **Real-World Dimensions:** Length **4,795 mm**, Width **1,855 mm**, Height **1,835 mm**, Wheelbase **2,745 mm**, Ground Clearance **279 mm**.
- **Exterior Styling Cues:**
  - Sharp angular 2nd-gen Fortuner body-on-frame SUV profile featuring the signature upswept rear C-pillar window kick into a blackened D-pillar.
  - Trapezoidal dark-mesh grille with thick chrome wing top surround and concealed blue/red escort strobes, slim swept LED headlamps, sculpted fog-lamp pockets, side steps, roof rails, and 18-inch machined 6-lug alloys.
  - Finished in **Metallic Graphite Silver** with dark privacy tint—widely used as close-protection chase SUVs in Harare motorcades.
- **Zimbabwean Plate:** `AFG 2840`.

## 3. Mercedes-Maybach S680 "Papa Gold" Two-Tone (Z223)
- **Real-World Dimensions:** Length **5,469 mm**, Width **1,921 mm**, Height **1,510 mm**, Wheelbase **3,396 mm**.
- **Exterior Styling Cues:**
  - Ultra-long-wheelbase 3-box flagship luxury saloon with iconic **Maybach Two-Tone Paintwork**: **Kalahari / Champagne Gold Metallic** lower body paired with **Obsidian Black Metallic** upper bonnet, greenhouse, and trunk deck, separated by a crisp hand-finished chrome coachline.
  - Signature 15-bar vertical-slat chrome Maybach radiator grille + upright 3D hood star ornament, sleek LED headlamps, wide chrome B-pillar & full chrome window trim, dual trapezoid chrome exhausts, and signature 20-inch forged Maybach chrome monoblock dish alloys.
  - Represents Harare's ultra-wealthy "Gold Mafia" / VIP patron prestige tier.
- **Zimbabwean Plate:** `AGP 0001`.

## 4. Government Motorcade Escort Executive Sedan
- **Real-World Dimensions:** Length **5,180 mm**, Width **1,900 mm**, Height **1,480 mm**, Wheelbase **3,106 mm**.
- **Exterior Styling Cues:**
  - Crisp 3-box dark-navy/black executive saloon with chrome window surrounds, formal horizontal-slat chrome grille, multi-beam LED headlamps, 19-inch 10-spoke silver alloys, and twin front fender ceremonial flagstaff mounts.
  - Equipped with **concealed grille blue/red strobes**, **twin amber/blue dashboard visor strobes**, and a **discreet low-profile roof blue/red strobe bar** (matching Zimbabwe Republic Police & Presidential Motorcade escort protocols in Harare).
- **Zimbabwean Government Plate:** `GZW 0042`.

---

## 5. CC0 PBR Texture Sources
All materials are 100% image-based CC0 PBR (Diffuse + Normal + Roughness, packed into `veh06_vip_motorcade_pbr.glb`), sourced from the repo's CC0 automotive library (`assets/textures/veh01_honda_fit/` & `assets/textures/outer_granite_loc13/`) plus custom high-resolution signage/plate maps in `assets/textures/veh06_vip_motorcade/custom/`:
- `car_paint_metal` — Matte-Black LC300 wrap, Obsidian Black, Kalahari/Champagne Gold Metallic, Graphite Silver, and Govt Dark-Navy/Black automotive finishes.
- `brushed_alloy` — Machined 6-lug SUV alloys, Maybach forged monoblock dish wheels, chrome grilles, coachlines, exhaust finishers, and brake rotors.
- `dark_metal_trim` — Grille meshes, ribbed bumper intakes, window frames, roof rails, running boards, and underbody cladding.
- `rubber_tire` — Deep-tread SUV & saloon tires.
- `emp_copper_metal` — M01 rear-door child-lock relay copper terminals & brake caliper accents.
- `cracked_leather_dash` — Interior cabin seating/dash visible through tinted glass.
- `asphalt_02` — Harare tarmac lineup showcase pad (render only).

---

## 6. Real Artist-Modeled 3D Mesh Sources & CC-BY-4.0 Attributions (Upgraded 2026-12-18)

All four vehicles in `assets/models/vehicles/veh06_vip_motorcade_pbr.glb` use real artist-modeled automotive meshes imported in Blender 5.0.1, normalized to real-world lengths on `Z=0` facing `-Y` under named parent empties (`Viper_LandCruiser300`, `Escort_Fortuner`, `PapaGold_Maybach`, `Govt_Motorcade_Sedan`), and customized with Harare VIP finishes, dark privacy glass, Zimbabwean plates, M01 child-lock relay, concealed strobes, and diplomatic flag-staff:

1. **Viper Matte-Black Land Cruiser (`Viper_LandCruiser300`, 4.98 m)**
   - **Title:** *Toyota Land Cruiser J200 2017*
   - **Author:** `David_Holiday` (`https://sketchfab.com/David_Holiday`)
   - **Source:** `https://sketchfab.com/3d-models/toyota-land-cruiser-j200-2017-374e85a6e18743429f6d9c0e7bbffb3c`
   - **License:** `CC-BY-4.0` (`http://creativecommons.org/licenses/by/4.0/`)
   - **Harare Customizations:** Satin matte-black body paint, dark privacy glass, concealed red/blue grille strobes, Zimbabwe plates (`AFZ 0300`), and M01 shortable rear-door child-lock relay (`ViperLC300_RearDoorChildLockRelay`).

2. **Toyota Fortuner Escort SUV (`Escort_Fortuner`, 4.79 m)**
   - **Title:** *Toyota SW4 Fortuner*
   - **Author:** `Nieve5677` (`https://sketchfab.com/niev`)
   - **Source:** `https://sketchfab.com/3d-models/toyota-sw4-fortuner-379e4180f137480b9a8578e7da9184e2`
   - **License:** `CC-BY-4.0` (`http://creativecommons.org/licenses/by/4.0/`)
   - **Harare Customizations:** Glossy dark obsidian/gunmetal metallic paint, dark tinted glass, black rubber tires, and Zimbabwe plate (`AFG 2840`).

3. **Mercedes-Maybach "Papa Gold" (`PapaGold_Maybach`, 5.46 m)**
   - **Title:** *Mersedes- Benz Maybach GLS 600*
   - **Author:** `Black Snow` (`https://sketchfab.com/BlackSnow02`)
   - **Source:** `https://sketchfab.com/3d-models/mersedes-benz-maybach-gls-600-34c4687ba8204efaa7551afea9f5689f`
   - **License:** `CC-BY-4.0` (`http://creativecommons.org/licenses/by/4.0/`)
   - **Harare Customizations:** Two-tone Obsidian Black upper/hood/roof over Champagne Gold metallic lower body, dark privacy glass, and Zimbabwe VIP plate (`AGP 0001`).

4. **Government Motorcade S-Class Sedan (`Govt_Motorcade_Sedan`, 5.18 m)**
   - **Title:** *Mersedes-Benz S-class W221*
   - **Author:** `Black Snow` (`https://sketchfab.com/BlackSnow02`)
   - **Source:** `https://sketchfab.com/3d-models/mersedes-benz-s-class-w221-6b1c0ad55406406a8cf8177dc0a4f2b9`
   - **License:** `CC-BY-4.0` (`http://creativecommons.org/licenses/by/4.0/`)
   - **Harare Customizations:** Deep executive black paint, dark privacy glass, front-right fender diplomatic Zimbabwe flag-staff, concealed blue/red dashboard visor strobes, and Zimbabwe Government plate (`GZW 0042`).

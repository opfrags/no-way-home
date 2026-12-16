# PR #44 Fix Report — Highlands Park (`highlands_park_mall_pavilion.glb`)

## 1. Review Blocker Resolved
- **Blocker**: *"The Highlands Park model doesn’t match the architect’s frontage photos, and the PR doesn’t identify a different building it could represent."*
- **Root Cause Identified**: In `/working_dir/c_3751b31ea6c1fd78/rebuild_staging/build_highlands_ridgeway_pbr.py` (`build_highlands_park_mall_pavilion`, lines 1196–1363), the previous asset was a low single-story (`4.20 m`) terracotta face-brick pavilion with brick colonnade piers, a brick roof frieze, and open wooden pergola rafters — resembling a small generic suburban brick shed rather than Highland Park Shopping Centre's contemporary architecture.

## 2. Exact Building Represented
- **Real-World Subject**: **Highland Park Shopping Centre (Harare) — Phase 1 / Phase 2 Contemporary Retail Block Frontage**
- **Location**: Corner ED Mnangagwa Road (former Enterprise Road) & Arcturus Road, Highlands, Harare, Zimbabwe (`MAP-05` / `scenes/zones/highlands_park/highlands_park_dressing.gd`, anchor `HighlandsParkMallPavilion` at `-17.7995, 31.0905`, `yaw_deg: 18.0`, collider `54.0 × 12.0 × 32.0 m`).
- **Represented Architectural Frontage**: The contemporary double-height **Pick n Pay Court / Central Entrance Court / Café Nush Terrace** retail frontage block along the ED Mnangagwa Road pedestrian promenade, featuring:
  - Broad double-height recessed smoked-glass curtain-wall storefronts framed by dark charcoal-anodized aluminum mullions and transoms.
  - Bold full-width cantilevered steel-and-timber pedestrian canopy supported by sleek dark charcoal H-section steel portal columns on stone plinths, with warm slatted timber soffit/reveal and recessed warm LED downlights.
  - Four monolithic textured light-grey / Harare sandstone architectural feature piers framing the main entrance court (`X = ±5.20 m`) and anchoring the building corners (`X = ±15.45 m`), plus mid-wing pilasters (`X = ±10.40 m`).
  - Clean dark-grey standing-seam parapet and canopy fascia cladding with crisp contemporary signage bands (`HIGHLANDS PARK` primary parapet + center canopy, `PICK n PAY` west wing, `CAFE NUSH` east wing).
  - Wide paved pedestrian deck/apron with stepped curb and tactile trim, walkable open retail entrances into all three interior zones (Pick n Pay market, central lobby court, Café Nush roastery), modern outdoor dining terrace sets, sleek timber-and-steel benches, pedestrian bollard lights, low Harare sandstone planters with organic multi-cluster foliage, and **zero static toy vehicles**.

## 3. Dimensions & Geometry
- **World-Space AABB (`X × Y × Z`)**: **`34.47 m × 8.57 m × 16.43 m`**
  - `AABB_MIN`: `(-17.27, 0.00, -7.80)`
  - `AABB_MAX`: `(17.20, 8.57, 8.63)`
  - Main double-height retail block: `32.0 m (W) × 9.0 m (D) × 8.53 m (H)`; cantilevered steel-and-timber canopy projects `4.15 m` forward (`Z = +1.40` to `+5.55 m`); stepped paved pedestrian apron extends to `33.2 m × 16.2 m`.
  - Fits cleanly inside the existing scene collider (`54.0 × 12.0 × 32.0 m`) in `highlands_park_dressing.gd`.
- **Mesh & Topology**:
  - `1` combined mesh, `14` surfaces, **`9,380` triangles**, `0` missing-material surfaces.
  - Strict 1:1 meter scale, grounded at `Y = 0.00 m`, walkable open doorways (`4.5 m` central court, `2.8 m` Pick n Pay, `2.8 m` Café Nush).

## 4. PBR Materials & glTF 2.0 Validation
All materials use ACES Filmic-calibrated procedural PBR maps (albedo JPEG + normal PNG + ORM PNG) validated via `/tmp/validate_and_opt_glb.py`:

| Material | Architectural Role |
|---|---|
| `mat_harare_sandstone` | Textured light-grey / Harare sandstone ashlar feature piers, corner anchors, planters, curb plinth |
| `mat_charcoal_metal` | Dark charcoal-anodized aluminum curtain-wall mullions, H-section portal columns, fascia trims, chair frames |
| `mat_charcoal_standing_seam` | Dark-grey standing-seam upper parapet cladding, canopy roof/fascia, rooftop mechanical screens |
| `mat_smoked_glass` | Recessed smoked architectural curtain-wall glazing (`roughness 0.07`, subtle sky/interior reflection) |
| `mat_slatted_timber` | Warm slatted Zimbabwean mukwa/cedar canopy soffit, upper sun-louvres, tabletops, benches |
| `mat_promenade_paving` | Wide contemporary light-grey/warm granite pedestrian promenade deck |
| `mat_interior_tile` | Cream porcelain retail floor tile inside walkable shop bays |
| `mat_interior_plaster` | Clean warm-white interior partitions and ceiling deck |
| `mat_lush_foliage` | Organic multi-cluster subtropical planter shrubs & flanking courtyard accent trees |
| `mat_warm_light` | Emissive recessed soffit downlights, bollard light rings, and interior ceiling coves |
| `mat_sign_main_parapet` | Primary `HIGHLANDS PARK — ED MNANGAGWA RD • HARARE` upper parapet fascia sign |
| `mat_sign_canopy_center` | Center canopy `HIGHLANDS PARK — SHOPPING CENTRE` fascia band |
| `mat_sign_pnp` | West wing canopy `PICK n PAY — FRESH MARKET • COURT` fascia band |
| `mat_sign_nush` | East wing canopy `CAFE NUSH — TERRACE • ROASTERY • DINING` fascia band |

### `/tmp/validate_and_opt_glb.py` Output
- **Output Path**: `/tmp/fix_pr44/assets/blender/highlands_park/highlands_park_mall_pavilion.glb`
- **Validation**: `"ok": true`, `"errors": []`
- **File Size**: **`2.46 MB`** (strictly `< 3.2 MB` limit; base64 `3.28 MB`)
- **Pure-Core glTF 2.0**: `extensionsRequired: []`, `extensionsUsed: []`
- **Textures**: `42` embedded images (`14` materials × albedo/normal/ORM, `max_dim = 384`)

## 5. Godot 4.3 Verification
1. **Headless Import (`--headless --import`)**:
   - Command: `/tmp/godot43/Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/fix_pr44/godot_verify --import`
   - Result: **Exit code `0`**, **`0` errors**, **`0` warnings**.
2. **Real OpenGL3 Screenshot Render (`xvfb-run` + `--rendering-driver opengl3`)**:
   - Script: `/tmp/wt_map43/tools/godot43_lookalike_capture.gd` (`--eye-height=1.65`, `--yaw-deg=26.0`, `--door-yaw-deg=0.0`)
   - Verified stats printed by Godot 4.3:
     - `AABB_SIZE_XYZ_M: 34.47 x 8.57 x 16.43`
     - `MESHES: 1 | SURFACES: 14 | TRIANGLES: 9380 | UNIQUE_MATERIALS: 14 | MISSING_MATERIAL_SURFACES: 0`
   - Rendered 4 views (Daylight Player-Eye `1.65 m`, Low-Light Golden-Hour Player-Eye `1.65 m`, Daylight 3/4 Elevated Overview, Daylight Main Entrance Approach `1.65 m`) composited into:
     - **`/tmp/fix_pr44/highlands_park_godot43_review.png`** (`1956 × 1168` PNG).
   - Visual inspection confirms crisp readable signage, bold cantilevered canopy with warm timber soffit reveal and glowing recessed downlights, double-height smoked-glass curtain wall with charcoal mullions, textured Harare sandstone feature piers, modern outdoor Café Nush seating, organic planter foliage, and zero static vehicles.

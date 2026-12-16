# MAP-43 — Zone-Wide Blender, PBR Material, LOD & Public-Building Acceptance Pack

- **Task:** `MAP-43` (`gemini-art`, branch `agent/gemini-art/MAP-43`)
- **Applies To:** All Greater Harare zone build lanes (`MAP-44` through `MAP-76`) and final integration (`MAP-42`, `MAP-77`)
- **Engine Baseline:** Godot `4.3-stable` (`Forward+` in `project.godot`; OpenGL3/Mesa fallback for headless/Xvfb CI capture)
- **Companion Standards:** `docs/MAP_ALIGNMENT.md`, `docs/HARARE_WHOLE_MAP_BUILD_BOARD.md`, `docs/HARARE_REFERENCE_GUIDE.md`, `ENGINE_NOTES.md`, `MAP_CONTRACT.md`

This pack is the single binding art, export, material, LOD, and look-alike review standard for every zone author in `opfrags/no-way-home`. No zone PR or landmark GLB is ready for integrator (`toji`) handoff until it passes every automated gate and author-side Godot 4.3 look-alike check below.

---

## 1. Pure-Core glTF 2.0 Export Contract (Godot 4.3 Gate)

Every `.glb` committed under `assets/blender/<zone_slug>/` must conform to **pure-core glTF 2.0** so Godot 4.3 imports it cleanly without extension errors, missing textures, or runtime stalls.

### 1.1 Mandatory Binary & Schema Rules
| Requirement | Binding Standard | Rationale / Failure Mode Prevented |
|---|---|---|
| **glTF Extensions** | `extensionsRequired: []` and `extensionsUsed: []` | Godot 4.3 rejects `KHR_mesh_quantization` (`_parse_gltf_extensions: required extension 'KHR_mesh_quantization' is not supported`) and breaks UVs/materials on unsupported extensions. Never strip extension flags from quantized data; re-export cleanly from source. |
| **Vertex Attributes** | `POSITION`, `NORMAL`, `TEXCOORD_0` strictly `FLOAT` (`componentType = 5126`); `POSITION` must declare `min` and `max` | Prevents quantization import failures and ensures accurate Godot AABB / culling bounds. |
| **Index Buffers** | `UNSIGNED_SHORT` (`5123`, preferred when vertex count `<= 65,535`) or `UNSIGNED_INT` (`5125`) | Eliminates oversized 32-bit index overhead while preserving full Godot 4.3 mesh compatibility. |
| **Buffer Alignment** | Every `bufferView.byteOffset % 4 == 0`; JSON and BIN chunks padded to 4-byte boundaries | Required by glTF 2.0 spec and strict Godot 4.3 binary loader checks. |
| **Embedded Textures** | sRGB albedo/baseColor as JPEG (`image/jpeg`, quality `82–86`); linear non-color maps (`normalTexture`, `metallicRoughnessTexture`, `occlusionTexture`) as lossless PNG (`image/png`); OpenGL `Y+` tangent-space normals | Keeps hero GLBs compact while preventing JPEG block artifacts in normal/ORM maps. |
| **File Size Budget** | **`< 3.2 MB`** per hero landmark GLB (hard validator cap `3.40 MB` / `3,400,000` bytes); **`<= 1.8 MB`** per mid-block building; **`<= 0.8 MB`** per street prop | Prevents Git LFS bloat and keeps streaming load times fast across 200 m cells. |
| **Scale, Axes & Pivot** | `1.0` metric scale (`1 Godot unit = 1 metre`); `+X` east, `+Z` south, `+Y` up, `-Z` forward; base grounded at `Y = 0.0` with a single parent placement transform | Matches `docs/MAP_ALIGNMENT.md` and prevents double axis conversion or floating foundations. |

### 1.2 Blender Export Settings Checklist
When exporting from Blender (`File -> Export -> glTF 2.0 (.glb)` or Python `bpy.ops.export_scene.gltf`):
- **Format:** `glTF Binary (.glb)`
- **Transform:** `+Y Up` enabled; apply scale (`Ctrl+A -> Scale`) before export so node scales are `(1, 1, 1)`.
- **Data -> Mesh:** Export Normals + UVs; **disable** Draco mesh compression and **disable** `KHR_mesh_quantization`.
- **Materials:** Standard `Principled BSDF` only (Base Color, Metallic, Roughness, Normal Map, optional AO). Avoid Blender-only procedural shader nodes unless baked into embedded textures prior to export.
- **Post-Export Texture Optimization (if needed):**
  ```bash
  python3 tools/validate_glb_godot43.py <raw_export.glb> <optimized_asset.glb> 256
  ```

### 1.3 Mandatory Automated Export Gates
Every new or modified `.glb` must pass both commands with exit code `0`:
```bash
# 1. Pure-core glTF 2.0 & size gate
python3 tools/validate_glb_godot43.py --validate assets/blender/<zone_slug>/<asset>.glb

# 2. Real Godot 4.3 headless import gate (0 GLTF errors, 0 missing materials/textures)
Godot_v4.3-stable_linux.x86_64 --headless --path . --import
```

---

## 2. Godot 4.3 Forward+ ACES Filmic PBR Material Calibration

All zones render under `scenes/world/environment/harare_world_environment.tscn`:
- **Tonemapper:** ACES Filmic (`tonemap_mode = 3`, `tonemap_exposure = 1.05`)
- **Sun & Sky:** Harare latitude `-17.8292°`, midday `SunLight` `Color(1.0, 0.95, 0.88)` at `1.25` energy, `glow_bloom = 0.15`, `sdfgi_enabled = true`, highveld atmospheric fog (`fog_density = 0.00045`).

Under ACES Filmic + `1.25` sun + `0.15` bloom, uncalibrated bright albedos clip to chalky white and saturated blues turn neon. **Cap all matte architectural albedo sRGB channels at `<= 215` (linear luminance `<= 0.68`)** unless modelling a small specular metal highlight.

### 2.1 Harare Material Calibration Table
| Material Class | Harare Reference Use | sRGB Albedo Range (Hex / RGB) | Max Albedo Luminance (sRGB) | Roughness Range | Metallic | Normal / Detail Rules |
|---|---|---|---:|---:|---:|---|
| **Harare Granite / Stone Masonry** | Cathedral masonry, civic plinths, curbing, Chiremba kopje boulders | `#6E6A63`–`#969086` (`110–150`) | `<= 158` | `0.72–0.90` | `0.00` | Coarse mineral speckle + weathered lichen/dust in crevices; strong macro normal relief. |
| **Red Brick / Clay Face Brick** | Eastgate passive façade, Mbare dado walls, suburban boundary pillars | `#7B3F2E`–`#A4583E` (`123–164` R) | `<= 145` | `0.78–0.92` | `0.00` | Running-bond mortar joints recessed in normal + AO; subtle soot/rain streaking near sills. |
| **Terracotta / Louvers & Roof Tile** | Eastgate terracotta chimneys/louvers, Sam Levy's & Westgate tiled roofs | `#9C5638`–`#BC6F4B` (`156–188` R) | `<= 155` | `0.68–0.85` | `0.00` | Sun-baked matte finish; slight per-tile hue/value variation (`±6%`) to prevent tiled-plastic look. |
| **Board-Formed & Sun-Bleached Concrete** | CBD office towers, precast Eastgate arches, durawalls, sidewalks | `#8C877E`–`#B9B2A4` (`140–185`) | `<= 190` | `0.78–0.94` | `0.00` | Tie-rod holes, formwork seams, subtle ochre dust gradient near ground (`0–1.2 m`). Never pure white. |
| **Weathered Harare Tarmac & Markings** | CBD avenues, suburban arterials, mall parking courts | Tarmac `#303236`–`#4D5055`; faded lines `#B8B09C` / `#C4A246` | Tarmac `<= 85`; lines `<= 185` | `0.75–0.92` (`0.60` worn tracks) | `0.00` | Aggregate micro-grain, subtle patch seams, dusty red-ochre verge feathering. |
| **Smoked / Tinted Glazing** | RBZ Tower, Joina City curtain walls, Highlands Park & CBD storefronts | `#18242C`–`#2F3F48` (bronze tint `#2A2622`–`#3F3830`) | `<= 65` | `0.06–0.18` | `0.10–0.25` (curtain mullion frames `0.75–0.85`) | Dark tinted reflectance with subtle interior depth/blinds behind glass; **never flat cyan**. |
| **Organic Ellipsoid Foliage & Bark** | Jacaranda, Msasa, Bougainvillea, suburban hedges | Leaves `#364F2C`–`#5A6E38`; Jacaranda bloom `#6B5888`–`#8A75A6`; Bark `#4A3D32`–`#635344` | Leaves `<= 115`; bloom `<= 150` | `0.72–0.90` | `0.00` | Multi-cluster overlapping ellipsoid canopies + forked trunks; muted highveld tones, zero neon purple. |
| **Corrugated Iron / Painted Steel** | Mbare Musika sheds, Msasa industrial bays, sliding gates, canopies | Galvanized `#787E84`–`#9AA0A6`; painted `#3A4E5C` / `#7C3A32` | `<= 165` | `0.38–0.65` (rusted seams `0.80`) | `0.65–0.85` (painted `0.15–0.30`) | Crisp vertical rib normal map (matches `industrial_msasa`); subtle rust/dust at eaves. |
| **Harare Highveld Red-Ochre Soil** | Suburban road verges, Mbare shoulders, unpaved lots | `#7C4932`–`#9B6042` (`124–155` R) | `<= 135` | `0.86–0.96` | `0.00` | Granular earth normal; blend smoothly against tarmac kerbs and durawall footings. |

### 2.2 Banned Visual Artifacts (Automatic `REWORK`)
Any asset or zone exhibiting the following fails acceptance immediately:
1. **Blown-out whites:** Uncalibrated plaster, granite, concrete, or signage (`sRGB > 220`) clipping under ACES Filmic daylight.
2. **Neon-cyan or unshaded flat glass:** Bright `#00FFFF` / `#40C8FF` window quads or emissive blue rectangles instead of dark smoked/bronze architectural glazing.
3. **Faceted cylinder, cone, or pyramid trees:** Primitive low-poly conifer/lollipop silhouettes; all trees must use organic multi-cluster ellipsoid canopies with forked bark trunks.
4. **Static toy vehicles baked into buildings/zones:** Zero low-poly static cars/kombis inside architectural `.glb`s or zone meshes (drivable/parked vehicles belong to Phase 2 `SYS-02`).
5. **Unfinished blockout filler:** Flat untextured boxes, repeated generic cladding across distinct streets, blurry/unreadable hero signage, z-fighting trim, inverted normals, or floating slabs above sloped terrain.

---

## 3. LOD, Occlusion & Performance Budget Guidelines

Per `docs/HARARE_WHOLE_MAP_BUILD_BOARD.md`, **no polygon-count metric substitutes for eye-level visual review**, and **LODs are permitted only when they preserve silhouette and architectural read from gameplay distances**.

### 3.1 Asset Budgets by Tier
| Asset Tier | Triangle Target (LOD0) | Hard Ceiling | GLB Size | Materials | Texture Policy |
|---|---:|---:|---:|---:|---|
| **Hero Landmark** (CBD tower, Eastgate, stadium, major mall) | `10,000–35,000` | `50,000` (mega-complexes only) | **`< 3.2 MB`** | `<= 25` | `256–512 px` embedded JPEG albedo + PNG normal/ORM, or shared `1024 px` sets in `assets/textures/harare_facades/` |
| **Mid-Block / Public Building Shell** | `2,000–12,000` | `18,000` | `<= 1.8 MB` | `<= 10` | Reuse shared district PBR sets (`cbd_office`, `cbd_retail`, `residential_suburb`, `industrial_msasa`) where appropriate |
| **Street Furniture / Architectural Kit Prop** | `300–3,000` | `5,000` | `<= 0.8 MB` | `<= 4` | `256 px` embedded or shared atlas |

### 3.2 Gameplay-Distance LOD & Culling Rules
- **Streaming Envelope:** `HarareZoneStreamer` operates on `200 m` cells with a `900 m` visibility range (`docs/MAP_ALIGNMENT.md`).
- **Silhouette Preservation (`0–150 m`):** Keep primary massing, roof parapets, Eastgate-style chimneys/louvers, cantilevered canopies, and colonnade bays intact across LOD0 (`0–60 m`) and LOD1 (`60–150 m`). Never let LOD transitions pop away a building's roofline or leave gaps at window recesses.
- **Distance Simplification (`150–450 m`):** Collapse micro-bevels, window mullions, recessed interior corridors, and minor rooftop vents in LOD2/LOD3. Enable Godot 4.3 automatic mesh LOD generation on import (`meshes/generate_lods = true`) and verify no visible popping from street level.
- **Occlusion Culling:** Place an `OccluderInstance3D` (simple box/hull inset `0.5 m` inside opaque walls, never blocking doorways or transparent courtyards) inside large CBD towers, malls, and stadium stands.
- **Physics / Collision Hygiene:** Use simplified `StaticBody3D` + `BoxShape3D` / `ConvexPolygonShape3D` on physics Layer 1 (`world`) for walkable floors, stairs, ramps, and solid walls. Never generate concave trimesh colliders for foliage canopies, railings, or decorative louvers. Follow `ENGINE_NOTES.md` #1 (export `NodePath`, never node-typed `@export`, in hand-authored `.tscn` files) and #7 (explicit static typing — warnings are errors).

---

## 4. Mandatory Pre-Submit Look-Alike Review Protocol

Every zone author (`MAP-44` through `MAP-76`) must execute and pass an author-side look-alike review in **real Godot 4.3** before handing off to `toji`. Synthetic renders, Blender viewport screenshots, or clean headless imports do **not** satisfy this gate.

### 4.1 Required Camera Set & Lighting Specs
Run `tools/godot43_lookalike_capture.gd` against your zone `.tscn` or hero landmark `.glb` to generate all four required Godot 4.3 PNGs:

| Capture | Camera Height | FOV | Lighting Preset | What It Must Prove |
|---|---:|---:|---|---|
| **1. Daylight Player-Eye Exterior** (`*_daylight_eye.png`) | `1.65 m` above local ground | `65°` | Midday Harare sun (`1.25` energy, `Color(1.0, 0.95, 0.88)`), ACES Filmic `1.05` exposure | Proportions, floor-to-floor rhythm, material calibration (no blown-out whites / neon glass), ground contact, readable signage. |
| **2. Golden-Hour / Low-Light Player-Eye** (`*_lowlight_eye.png`) | `1.65 m` above local ground | `65°` | Low warm sun (~`10°` elevation, `0.70` energy, `Color(1.0, 0.62, 0.35)`), warm horizon sky, subtle cool fill (`0.18`) | Shadow casting, normal-map relief, roughness separation on glazing/tarmac, no glowing/self-lit albedo errors. |
| **3. Roofline / Volume Overview** (`*_daylight_overview.png`) | Elevated 3/4 oblique framing full AABB | `55°` | Midday Harare sun, ACES Filmic | Overall massing, roofline/chimney/canopy silhouette, footprint alignment, and seamless context/seam transition. |
| **4. Door Approach** (`*_daylight_door_approach.png`) | `1.65 m` above local ground (`6–12 m` from entry) | `60°` | Midday Harare sun, ACES Filmic | Claimed public entry threshold clearance (`>= 2.1 m H x 0.95 m W`; double doors `2.4 m x 2.0 m`), paved approach, zero floating steps or z-fighting. |

### 4.2 Running the Capture Script
Default smoke test (Eastgate Biomimetic Centre):
```bash
xvfb-run -a -s "-screen 0 640x360x24" /tmp/godot43/Godot_v4.3-stable_linux.x86_64 \
  --rendering-driver opengl3 --path . --script tools/godot43_lookalike_capture.gd
```

Custom zone `.tscn` or landmark `.glb` capture:
```bash
xvfb-run -a -s "-screen 0 1280x720x24" /tmp/godot43/Godot_v4.3-stable_linux.x86_64 \
  --rendering-driver opengl3 --path . --script tools/godot43_lookalike_capture.gd -- \
  --target=res://assets/blender/<zone_slug>/<landmark>.glb \
  --out-dir=/tmp/lookalike_<zone_slug> \
  --eye-height=1.65
```
Optional overrides: `--fov=65`, `--yaw-deg=35`, `--door-yaw-deg=0`, `--door-dist=10.0` (or environment variables `LOOKALIKE_TARGET`, `LOOKALIKE_OUT_DIR`). The script also prints exact Godot 4.3 world-space AABB dimensions (`X x Y x Z m`), mesh/surface/triangle counts, and material/missing-material counts for direct inclusion in your handoff table.

### 4.3 PASS / REWORK / HOLD Rubric
Inspect every captured Godot PNG side-by-side against dated real Harare references (Wikimedia Commons, public street-level photos, owner-approved reference packs, or public walkthroughs):

| Verdict | Criteria | Required Author Action |
|---|---|---|
| **PASS** | Silhouette, bay/floor rhythm, roofline, materials, weathering, ground contact, and door approach match the dated real reference in both daylight and low-light; zero banned artifacts; `validate_glb_godot43.py` and `core_tests.tscn` pass (`42/42`). | Include matched PNGs, reference links + dates, AABB metrics, and verification receipt in `HANDOFFS/<agent>_<task>.md`. Ready for `toji` review. |
| **REWORK** | Geometry proportions, story count, roofline, material luminance/roughness, glazing tint, foliage shape, or placement noticeably diverges from the reference, OR any banned artifact appears. | Fix actual geometry, textures, materials, or transforms in Blender/Godot and **re-run capture + comparison** before submitting. Never submit a `REWORK` item as finished. |
| **HOLD** | Public imagery/dimensions are insufficient to verify a façade, roof, entrance, or interior without guessing, OR an upstream dependency (`MAP-40` cell freeze, `MAP-41` relief, or `MAP-28/#41` entrance fix) blocks verification. | Keep the unresolved feature explicitly labeled **`HOLD`** with the exact missing reference/measurement named. Keep unrelated verified parts of the zone moving. |

### 4.4 Reference-Derived vs. Surveyed Labeling
Per `docs/HARARE_WHOLE_MAP_BUILD_BOARD.md`:
- **`surveyed`:** Dimensions, footprint, and elevation are verified against pinned OSM/municipal data and/or measured relief (`MAP-41`) with two independent anchor points (`docs/MAP_ALIGNMENT.md`).
- **`reference-derived`:** Built from triangulated dated public photographs, aerials, or public walkthroughs anchored to unchanged real features where a formal map/floor plan is absent. Record all source URLs, capture dates, known measurements, and which dimensions were inferred. **Never redistribute unlicensed reference photos in the repo** (store links + dates only) and **never claim `surveyed` accuracy from a visual estimate**.

---

## 5. Public-Building & Interior Boundary Rules

1. **Account for Every Public-Facing Shell:** Every public-facing building within your assigned 200 m cells must be represented with calibrated exterior materials, grounded foundations, and verified street/pavement transitions — never one hero landmark surrounded by unfinished boxes.
2. **Public Interiors Only Where Evidence Permits:** Model first public interior spaces (mall concourses, retail arcades, covered market sheds, public lobbies) **only** when verifiable public reference photos or public walkthroughs document the layout. Where interior evidence is missing, seal the doorway cleanly behind dark recessed glazing, mark the interior **`HOLD`**, and record the evidence gap rather than inventing a room.
3. **Strict Exclusion of Private & Restricted Spaces:** Do **not** model or speculate on:
   - Private residential house/apartment interiors or private backyards behind durawalls.
   - Bank vaults, cash-handling rooms, private corporate offices, or staff-only back-of-house corridors.
   - Police (ZRP), military, diplomatic, Parliament/government restricted interiors, or security/access-control layouts.
4. **Existing Entrance Blockers (`MAP-28` / Issue `#41`):**
   - The eight pre-existing public entrance failures in `tests/zone_smoke_tests.tscn` are owned and tracked exclusively under **`MAP-28` / [issue #41](https://github.com/opfrags/no-way-home/issues/41)**.
   - Zone authors (`MAP-44` through `MAP-76`) must **reference `MAP-28` / `#41`** for those eight blockers rather than duplicating issues, altering shared entrance scripts, or claiming those entrances fixed outside `MAP-28`.
   - New public entrances introduced in `MAP-44`–`MAP-76` must still pass door-approach visual review (`*_daylight_door_approach.png`) and maintain clean `2.1 m H x 0.95 m W` (single) or `2.4 m H x 2.0 m W` (double) walkable clearances.

---

## 6. Author Pre-Handoff Checklist (Copy Into Zone Handoffs)

Before opening or updating a zone handoff (`HANDOFFS/<agent>_<task>.md`), confirm every box:
- [ ] `python3 tools/validate_glb_godot43.py --validate <glb>` passes (`ok: true`, `extensionsRequired: []`, `extensionsUsed: []`, `< 3.2 MB`).
- [ ] `Godot_v4.3-stable_linux.x86_64 --headless --path . --import` exits `0` with `0` GLTF errors and `0` missing materials/textures.
- [ ] `tools/godot43_lookalike_capture.gd` executed in real Godot 4.3 (`--rendering-driver opengl3`) producing daylight eye-level, low-light eye-level, overview, and door-approach PNGs.
- [ ] Every captured frame graded (`PASS` / `REWORK` / `HOLD`) against dated Harare references (links + dates recorded; zero unlicensed reference images committed).
- [ ] Zero banned artifacts (no blown-out whites, neon-cyan glass, faceted cylinder trees, or static toy vehicles).
- [ ] `reference-derived` vs. `surveyed` labels applied accurately; private/restricted interiors excluded; `MAP-28` / `#41` referenced without duplication.
- [ ] `Godot_v4.3-stable_linux.x86_64 --headless --path . res://tests/core_tests.tscn` passes (`42/42`, `0` regressions).

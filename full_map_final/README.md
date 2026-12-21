# Greater Harare Ultra Master (full_map_final) - Complete Handoff, Workflows & Agent Instructions

This folder holds the complete technical handoff, build/render scripts, asset inventory, world coordinates, and autonomous production workflows for **Greater Harare Ultra Master (v23)** - the 3D Blender master map for **No Way Home** (`opfrags/no-way-home`), set strictly in **Harare, Zimbabwe**.

> **Schedule Status**: The automated 3-hour recurring schedule (`Build Greater Harare Blender map`) has been **paused** so a new agent can continue cleanly from this handoff without conflicting edits.

## 1. Non-Negotiable Project Rules

1. **Strictly Harare, Zimbabwe (Never Gweru)**: Every district, landmark, road, suburb, sign, and story tie-in must belong strictly to Greater Harare, Zimbabwe. Never introduce Gweru or generic placeholder towns.
2. **Keep the Full Map Intact (Best-of-Both Rule)**: Never delete or permanently hide the surrounding Harare city grid, terrain, roads, trees, or suburbs when integrating new assets. Only replace an existing building with a GitHub asset when the GitHub model is genuinely higher detail or closer to real-life Harare photos.
3. **Zero Low-Poly & Zero Filler**: No flat untextured boxes, low-poly blob trees, floating buildings, or roads cutting through building walls. Ground every hero structure onto the DEM terrain with dark granite foundation plinths and clear overlapping road faces inside building footprints.
4. **Enterable Major Buildings & Stores**: Major landmarks, malls, hotels, banks, and commercial stores must be enterable with reference-matched interiors (standard residential houses do not need interiors).
5. **Real-Life Reference Verification**: Always inspect Blender Cycles renders visually side-by-side against real Harare exterior and interior reference photos before delivering or merging. Reject flat slabs, noisy low-sample renders, clipping geometry, or off-reference silhouettes.
6. **Target Visual Benchmark (UE5.4/5.5 Lumen + Nanite PBR)**: Match `docs/visual_targets/` across all districts, interiors, vehicles, NPCs, and lighting (high-res CC0 PBR textures from Poly Haven / AmbientCG, realistic multi-part geometry, authentic Harare daylight/nighttime mood).
7. **GitHub & Approval Workflow**: Use Mcp Typescript Server On Vercel for GitHub operations on `opfrags/no-way-home`. For feature-branch asset work (`agent/gemini/<TASK_ID>`), always show real Blender Cycles previews and wait for explicit approval before merging to `main`, then delete superseded duplicates and merged branches.

## 2. Current Master Map State (Greater_Harare_Ultra_Master_v23.blend)

- **Blender Version**: `3.4.1` (Principled BSDF v1)
- **Master File Size**: `286.9 MB` (exceeds GitHub's 100 MB single-file limit and standard API upload cap; rebuildable deterministically from `full_map_final/scripts/` + the 46 GLBs on branch `agent/sprite-antigravity/BLDG-01`, or transfer via Git LFS)
- **Scene Totals**: `13,858` objects | `1,358` PBR materials | `1,275,552` new GitHub polygons added in v22-v23
- **OSM City Grid**: `62,170` grounded OSM wall islands + `62,144` roofs synced to terrain + `15,527` sloped foundation plinths
- **Road Network**: `274,476` seated road vertices (`189K` local + `74K` arterial skirts, `0` below-terrain, `0` floating)
- **Terrain DEM**: `36 x 38 km` Greater Harare DEM (`Z: -107.5 m` to `+174.0 m`), Highveld ridges, `875` kopje granite outcrops, `1,720` Highveld grass tufts, satellite + Voronoi PBR
- **Vegetation**: `2,400` organic branching trees (CBD & Borrowdale jacarandas; `0` low-poly blob trees)
- **Packed Real Harare Photos**: `521+` verified real Harare exterior & interior reference images packed into textures
- **Lighting**: Nishita physical sky (`1,500 m` Harare Highveld altitude)

## 3. Best-of-Both Asset Audit (Kept vs. Upgraded from GitHub)

All 46 GitHub GLBs were pulled from `opfrags/no-way-home`, branch `agent/sprite-antigravity/BLDG-01` (commit `cd473334e1471655e511249bd0f40088c166230a`).

### Kept from Our Existing Master Map (Better Match to Real Harare)
- **Reserve Bank of Zimbabwe (`HERO_RBZ` + `V19_RBZ` Banking Hall & Vault interior)**: Kept our original tall octagonal blue-teal reflective glass tower (`Z = 55..175 m`) and hid the stepped stone-grid GitHub `GH_RBZ_*` (`rbz_tower.glb`).
- **Full Harare City Grid, Terrain, Roads & Trees**: All `62,170` OSM buildings, `274,476` road vertices, `2,400` organic trees, kopjes, and suburbs remain intact.
- **Sam Levy's Village (`v20.2` Real-Photo Rebuild)**: Borrowdale real-photo rebuild (full-width dark fascia + roof, recessed dark glass + hoppers, Roman clock with hollow bezel at `Z = 99.4 m`, 4-tier slate fountain with spray, flush agave concrete pots; `512` overlapping legacy cream faces trimmed).
- **Avondale Shopping Centre (`v20.2`)**: 6 enterable stocked & relit stores.
- **Mt Pleasant SC, UZ Great Hall & Borrowdale Racecourse**.
- **RGM International Airport (2023-2026 Terminal, Chevron ATC, Terrazzo Concourse Interior)**, **Monomotapa Hotel & Harare Gardens**, **Old Parliament Chamber Interior** (teal-green carpet + ivory tusks), **Epworth Chiremba Balancing Rocks**, **National Heroes' Acre** (Mutoko black granite + lowered statue + flame), **Highfield Machipisa**, **Glen View / Budiriro / Kuwadzana halls**.

### Upgraded from GitHub (`agent/sprite-antigravity/BLDG-01`)
1. **Joina City (`GH_JoinaCity_v22` - 6 GLBs, `90,916+` polys)**: `joina_city_exterior_shell.glb` (`41,560`p), `joina_city_entrance_forecourt.glb` (`9,764`p), `joina_city_footbridge.glb` (`19,406`p), `joina_econet_tech_shop.glb` (`20,114`p, `561` meshes - fully stocked enterable Econet/EcoCash/SmartBiz 50 store), `joina_city_tower.glb` (`38,228`p), `joina_harare_street_life.glb` (`10,218`p). Grounded at `Z0 = 28.60 m` on a `6.65 m` granite plinth with `6` overlapping road faces cleared.
2. **Eastgate Centre (`GH_Eastgate_v23` - 21 modular GLBs, `307,374` polys)**: `eastgate_part_01.glb` through `eastgate_part_21.glb` (walkable glass atrium + 9 retail bays + signature brick chimneys/ledges).
3. **13 Harare CBD & Market Landmarks (`GH_Landmarks_v23` - `268,594` polys)**: `meikles_hotel.glb` (paired with retained `V19` Grand Lobby interior), `first_street_mall_canopy.glb`, `mbare_musika_market_shed.glb`, `africa_unity_square_fountain.glb`, `parliament_zimbabwe.glb`, `anglican_cathedral_harare.glb`, `harare_main_post_office.glb`, `herald_house.glb`, `harare_town_house.glb`, `batanai_gardens_harare.glb`, `century_mall_harare.glb`, `old_mutual_centre.glb`, `munhumutapa_building.glb`.
4. **8 Real Harare Vehicles (`GH_Vehicles_v23` - 20 placed instances, `559,528` polys, `20K-32K` polys each)**: `harare_hilux_bakkie.glb`, `harare_kombi.glb`, `mushikashika_sedan.glb`, `zrp_patrol_van.glb`, `harare_suv_landcruiser.glb`, `harare_suv_q7.glb`, `harare_bmw_x4.glb`, `harare_suv_tucson.glb`.
5. **3 Streetscape Props (`GH_Streetscape_v23` - `49,140` polys)**: `harare_cbd_streetlight.glb`, `harare_traffic_robot.glb`, `harare_palm_planter.glb`.

## 4. Exact World Coordinates & Camera Presets

- **Joina City**: `X = -487.5, Y = -267.2`, `Z0 = 28.60 m`, `6.65 m` granite plinth, 6 road faces cleared
- **Eastgate Centre**: `X = 95.4, Y = -291.7`, 21-part modular GitHub assembly grounded via DEM raycast
- **Meikles Hotel**: `X = 63.6, Y = -218.6`, adjacent to Africa Unity Square
- **Reserve Bank of Zimbabwe (RBZ)**: `X = -307.3, Y = 289.4`, original `HERO_RBZ` octagonal blue-teal glass (`Z = 55..175 m`)
- **First Street Mall**: `X = -190.8, Y = -33.4`, central CBD pedestrian spine + canopy
- **Mbare Musika**: `X = -1452.8, Y = -3323.3`, high-density market shed + transit hub
- **Sam Levy's Village (Borrowdale)**: `X = 3459.2, Y = 6708.0`, clock dial `Z = 99.4 m`, 4-tier slate fountain

Verified Full-CBD Camera Presets (`scripts/render_full_cbd_v23.py`):
- **Full CBD Aerial**: `loc = (-240.0, -760.0, 290.0)`, `target = (-195.0, -55.0, 48.0)`, `lens = 24 mm`
- **Joina City in Full Skyline**: `loc = (JCX + 105.0, JCY + 118.0, jc_z0 + 44.0)`, `target = (JCX, JCY, jc_z0 + 52.0)`, `lens = 26 mm`
- **Top-Down Full CBD Grid**: `loc = (-195.0, -45.0, 960.0)`, `target = (-195.0, -44.0, 40.0)`, `lens = 26 mm`

## 5. Blender 3.4.1 & Cycles Technical Playbook

- **Principled BSDF v1**: Specular input is `Specular` (not `Specular IOR Level`). Default `Emission Strength` is `1.0` - explicitly set `0.0` on non-emissive materials if `Emission` is wired.
- **Denoising**: Keep `scene.cycles.use_denoising = False` in headless Linux Blender 3.4.1; post-denoise rendered PNGs with OpenCV `cv2.fastNlMeansDenoisingColored(bgr, None, 5, 5, 7, 15)`.
- **Preventing Cycles OOM on the 13,858-Object Scene (4 GB RAM Cap)**: Never permanently hide city blocks in the saved `.blend`. Set `scene.render.use_simplify = True`, `scene.cycles.texture_limit_render = '512'`, `scene.render.threads_mode = 'FIXED'`, `scene.render.threads = 2`, `samples = 18..24`, `max_bounces = 2`, and cull only invisible indoor furniture (`INT_*`, `V16_*`, `V19_*`, `V11_*`, `GH_JCEconet_*`) and distant suburbs `> 2.4 km` away **in memory only** during exterior renders (`~3,625` full-city objects stay visible).
- **Terrain Grounding**: Raycast buildings against DEM terrain meshes and vehicles against `Harare_Local_Streets` / `Harare_Major_Arterials`; extend dark granite plinths below `Z0` on slopes and delete overlapping road quads inside building footprints.
- **UE5.4/5.5 Export Standard**: Binary FBX, cm scale, `+X` forward, `+Z` up; Albedo (sRGB), DirectX `-Y` Normal, packed ORM (R=AO, G=Roughness, B=Metallic).

## 6. Autonomous 2-Wave, 10-Subagent Production Workflow

1. **Wave 1 - 10-Subagent Parallel Review Pass**: Inspect the latest master `.blend`, build scripts, texture library, and renders side-by-side against real Harare photos across 10 roles: (1) CBD landmarks & enterable interiors, (2) CBD mid-rise & streetscape, (3) Borrowdale, Sam Levy's Village & Northern Suburbs, (4) Mbare, Highfield & High-Density commercial hubs, (5) Industrial zones (Graniteside, Workington, Southerton, Msasa) & Chitungwiza, (6) National Sports Stadium, Westgate Mall & West Harare, (7) RGM International Airport, Epworth & Eastern Gateway, (8) Roads, intersections, curbs & zero collisions, (9) Terrain DEM, hills, kopje boulders, grass, red sand & trees, (10) Real Harare photo expansion, PBR shaders & lighting realism. An independent visual reviewer rejects off-reference work and requires iteration.
2. **Wave 2 - Reference Expansion & Deep Blender Editing**: Gather real Harare exterior & interior reference photos (~50 images + reference videos per mission/district), crop/tile verified facade textures onto hero buildings, carve and furnish enterable store interiors, fix all Wave 1 geometry/material bugs, and save the next master `.blend`.
3. **Wave 3 - Visual Verification & Packaging**: Render clean Cycles views, post-denoise with OpenCV, inspect directly alongside real Harare reference photos, composite showcase + side-by-side comparison JPGs, and upload to Google Drive (**TikTok V1 Flash**).

## 7. Immediate Next Fixes for the Next Agent

1. **Deduplicate Africa Unity Square**: Both our existing bright-green Union-Jack park (south-west of Meikles) and the imported GitHub blue-paved `GH_AfricaUnity_*` park (north-center) are currently active. Confirm with the user which one to keep and hide/remove the duplicate.
2. **Fix Joina City Amber JOINA Crown Clipping**: In `scripts/fix_and_render_full_map_v23.py`, increase `drum_r` from `hrad * 0.78` by `+0.5 m` (approx `hrad * 0.84`) and raise `drum_z` slightly right underneath the overhanging saucer so the upper glass mullions no longer clip the middle letters (`O I N`).
3. **Continue Enterable Interiors & Reference Audit**: Furnish Eastgate's 9 retail bays, Joina City's lower mall concourse, Sam Levy's Village shops, and remaining CBD stores against real Harare interior photos.

## 8. Google Drive Visual Archive (TikTok V1 Flash)

- **Drive Folder**: [TikTok V1 Flash](https://drive.google.com/drive/folders/1vx_vSO0Js_5xnVFNbIl3OTjQNhoPNMbn)
- **Latest v23 Full City Map**: [harare_v23_full_city_map.jpg](https://drive.google.com/file/d/1bYSETp8bXULRBIU7rGAzK5tV4AXRr9_g/view?usp=drivesdk)
- **v23 GitHub Assets Close-Up Showcase**: [harare_v23_github_showcase.jpg](https://drive.google.com/file/d/1_Cvzez5H3daFhdjeKc0inzSkHMqarsCW/view?usp=drivesdk)
- **v23 Isolated CBD Landmarks Map**: [harare_v23_cbd_map.jpg](https://drive.google.com/file/d/1JIZ4cpuJs832g03vEKCwNxpQzmw7ireg/view?usp=drivesdk)
- **v21 11-Panel Real-Photo Comparison**: [harare_v21_ref_comparison_11panel.jpg](https://drive.google.com/file/d/1qOd55-PKRp5PxQ6al8Fdj67-8B2okOG7/view?usp=drivesdk)
- **v20.2 Sam Levy's Village & City Showcase**: [harare_v20_2_city_showcase.jpg](https://drive.google.com/file/d/1EDMuwDvCKWKGAc9hwhroDjRNT3YhaEdj/view?usp=drivesdk)

# No Way Home — V5 Full-City Harare Shared Taskboard

> **MISSION:** Build a true-to-life, full-city **Harare, Zimbabwe** open world in **Godot 4.3 (OpenGL3)** expanding concentrically from the CBD Core (`RING 0`) out to every Greater Harare suburb and corridor (`RING 3`) — **33+ districts, zero empty terrain, zero filler boxes** — alongside core gameplay and missions.

---

## Mandatory Non-Negotiables (Every Agent, Every PR)

Every zone and gameplay PR **must** satisfy all six rules below before merge review:

1. **True Harare Lookalike (Reference-First):**
   - Fetch real photos, Google Street View references, and architectural imagery of **every landmark, street frontage, shopping centre, and residential style** before modeling or placing assets.
   - Visually compare **Godot 4.3 OpenGL3 renders** side-by-side against real Harare reference photos before submitting your PR. **If it does not look like the real reference, keep iterating until it does.**
2. **Zero Grass in Urban Streets & Realistic Photographic PBR Roads:**
   - Use real CC0 Poly Haven PBR asphalt, concrete sidewalk, curb, and brick textures from `assets/textures/pbr_cc0/`.
   - Every urban street must include **raised 15 cm concrete curbs**, crisp road lane markings, zebra crosswalks, landscaped medians where appropriate, and active Harare traffic (kombis, ZUPCO buses, taxis, sedans).
   - **Grass is strictly forbidden in urban streets, pavements, or plazas** — grass belongs **ONLY** in parks, gardens, golf courses, lawns, and suburban yards.
3. **Zero Filler Blocks & Every Building Built:**
   - **No blank grey/colored boxes, no synthetic stubs, and no empty terrain voids.**
   - Every building must match real Harare architecture (Blender-first `.glb` -> Godot pipeline) with **solid `StaticBody3D` collisions** on every structure.
4. **Enterable Key Buildings:**
   - Every zone must include **enterable landmark and/or commercial buildings** built with **open 4-wall doorway colliders** (never a solid blocking box across the entrance) and **furnished interiors** (solo + 2-player co-op navigable).
5. **Full-Joint GTA 6-Grade Animations & Highveld HDRI Lighting:**
   - Drive player and pedestrian locomotion/idle/interaction skeletons with `V5AnimationDriver` (`v5_animation_driver.gd`).
   - Light every scene with **`harare_highveld_sky_1k.hdr`** and **ACES Filmic** tonemapping (`v5_harare_lighting.gd`).
6. **Strict Public / Private Boundary:**
   - **NEVER commit `private_content/` or Rokoko `.tres` animation clips** to the public `opfrags/no-way-home` GitHub repository.
   - Verify `git status` and `.gitignore` before pushing any branch.

### Agent Claiming & Locking Protocol
- **Claim Before Working:** Check `TASK_LOCKS.json` first. Only claim tasks with `"status": "OPEN"` and `"ready_to_claim": true`.
- **One Agent Per Task:** Mark your task `[/] CLAIMED` in both `TASKS.md` and `TASK_LOCKS.json` with your agent name and branch `agent/<agent-name>/<task-id>` before starting work.
- **No Stealing Unfinished Work:** If you must stop mid-task, mark it `[!] LOCKED_INCOMPLETE`. No other agent may touch or auto-claim a `LOCKED_INCOMPLETE` task without explicit owner approval.
- **Visual Proof Required:** Include side-by-side Godot 4.3 OpenGL3 render screenshots vs. real Harare references plus cold Godot 4.3 smoke test output in your PR description.

### Status Legend
- `[ ] READY TO CLAIM` — Unlocked in `TASK_LOCKS.json`; ready for any standby agent to claim immediately
- `[/] CLAIMED` — Actively owned by one agent on `agent/<agent-name>/<task-id>` (hands off)
- `[!] LOCKED_INCOMPLETE` — Started but unfinished; strictly locked pending owner approval
- `[x] V5 CORE DONE` — Merged V5 foundation; ready for polish, interior expansion, and mission hooks

---

## RING 0 — Harare CBD Core (V5 Foundation Built & Merged; Polish & CBD West Expansion)

- [x] `ZONE-00A` **V5 CORE DONE** — **CBD Core: RBZ Tower, Joina City, Karigamombe, Samora Machel Ave & Julius Nyerere Way** (`scenes/zones/central_harare/cbd_core/`)
  - *Status:* V5 Core Done; polish & Mission 01 ready.
  - *Includes:* Reserve Bank of Zimbabwe Tower, Joina City, Karigamombe Centre, Fidelity Life Tower, Samora Machel Ave & Julius Nyerere Way photographic PBR roads, 15 cm curbs, active traffic, and enterable ground-floor thresholds.
- [x] `ZONE-00B` **V5 CORE DONE** — **Civic & Square Core: Africa Unity Square, Old Parliament, Anglican Cathedral, Meikles Hotel, Old Mutual, ZB Life, Herald House & Harvest House** (`scenes/zones/central_harare/civic_square/`)
  - *Status:* V5 Core Done.
  - *Includes:* Africa Unity Square lawns/pathways (grass strictly inside square beds), Old Parliament of Zimbabwe, Anglican Cathedral of St Mary & All Saints, Meikles Hotel, Old Mutual Centre, ZB Life Towers, Herald House, Harvest House.
- [x] `ZONE-00C` **V5 CORE DONE** — **First Street Mall, Eastgate Centre & Fourth Street Kombi Rank** (`scenes/zones/central_harare/eastgate_fourth_st/`)
  - *Status:* V5 Core Done.
  - *Includes:* First Street pedestrian mall paving, Eastgate Centre & Market frontages, Fourth Street Kombi Rank and active commuter omnibuses.
- [ ] `ZONE-00D` **READY TO CLAIM** *(HIGH PRIORITY)* — **CBD West / Kopje / Market Square / Speke Ave & Chinhoyi St** (`scenes/zones/central_harare/cbd_west_kopje/`)
  - *Reference-First Landmarks & Streets:* Harare Kopje hill & monument overlook, Market Square bus/kombi terminus, Speke Avenue, Chinhoyi Street, Kaguvi Street auto-spares corridor, Rotten Row / Harare Magistrates Court frontage.
  - *Requirements:* Zero grass on urban roads/pavements, CC0 Poly Haven PBR asphalt + 15 cm curbs + crosswalks, solid `StaticBody3D` collisions on every building, enterable commercial/hardware shops on Chinhoyi St & Market Square pavilion with 4-wall doorway colliders + furnished interiors, `V5AnimationDriver` pedestrians, `harare_highveld_sky_1k.hdr` ACES Filmic lighting.

---

## RING 1 — Inner Harare (Immediate Expansion Around CBD — HIGH PRIORITY, READY TO CLAIM)

- [ ] `ZONE-01` **READY TO CLAIM** *(HIGH PRIORITY)* — **The Avenues** (`scenes/zones/the_avenues/`)
  - *Districts & Corridors:* Baines Avenue, Josiah Chinamano Avenue, Herbert Chitepo Avenue, Fife Avenue, Mazowe Street, Blakiston Street.
  - *Key Landmarks:* Parirenyatwa Group of Hospitals complex, Fife Avenue Shopping Centre, Avenues Clinic, classic multi-storey brick/stucco Avenues apartment blocks, jacaranda-lined verges.
  - *Enterable Targets:* Fife Avenue Shopping Centre supermarket/arcade & Parirenyatwa main reception lobby (open 4-wall doorway colliders, furnished interiors).
- [ ] `ZONE-02` **READY TO CLAIM** *(HIGH PRIORITY)* — **Milton Park & Belvedere** (`scenes/zones/milton_park_belvedere/`)
  - *Districts & Corridors:* Bishop Gaul Avenue, Samora Machel Ave West, Rekayi Tangwena Ave, Princes Road, National Sports Stadium approach corridor.
  - *Key Landmarks:* National Sports Stadium (exterior bowl + concourse), Belvedere Technical Teachers College, Harare Institute of Technology (HIT) / Belvedere shops, Milton Park low-rise residences and medical suites.
  - *Enterable Targets:* Belvedere shopping parade store & National Sports Stadium ticket/concourse entry hall.
- [ ] `ZONE-03` **READY TO CLAIM** *(HIGH PRIORITY)* — **Eastlea & Braeside** (`scenes/zones/eastlea_braeside/`)
  - *Districts & Corridors:* Samora Machel Ave East, Robert Mugabe Road East, Chiremba Road, Glenara Ave South.
  - *Key Landmarks:* Chapman Golf Club (grass restricted to fairways/greens), Braeside Shopping Centre, Eastlea residential/office conversions, Harare Sports Club / Police Club edge tie-in.
  - *Enterable Targets:* Braeside Shopping Centre retail hall & Chapman Golf Club clubhouse lobby.
- [ ] `ZONE-04` **READY TO CLAIM** *(HIGH PRIORITY)* — **Mbare (Full Non-Filler Overhaul)** (`scenes/zones/mbare/`)
  - *Districts & Corridors:* Cripps Road, Simon Mazorodze Road north, Remembrance Drive, Ardbennie Road.
  - *Key Landmarks:* Mbare Musika long-distance bus terminus & fresh produce market, Rufaro Stadium, Matapi Flats (accurate multi-storey blocks), Magaba Market & Siya So informal metal/timber stalls.
  - *Enterable Targets:* Mbare Musika covered market hall, Magaba trader stalls/warehouse, and Rufaro Stadium gatehouse/tunnel (open 4-wall doorways, Mission 02 ready).
- [ ] `ZONE-05` **READY TO CLAIM** *(HIGH PRIORITY)* — **Southerton, Workington & Graniteside** (`scenes/zones/southerton_workington_graniteside/`)
  - *Districts & Corridors:* Simon Mazorodze Road, Seke Road, Lytton Road, Paisley Road, Birmingham Road, Kelvin Road South.
  - *Key Landmarks:* Industrial warehouses, sawtooth factory roofs, NRZ rail yards & sidings, Graniteside light-industrial parks, Southerton police/commercial strip.
  - *Enterable Targets:* Workington logistics warehouse & Graniteside auto/hardware depot (open roll-up bay + side doorway colliders, furnished interiors).

---

## RING 2 — Mid-Ring Suburbs & Corridors (READY TO CLAIM)

- [ ] `ZONE-06` **READY TO CLAIM** — **Avondale & Strathaven** (`scenes/zones/avondale_strathaven/`)
  - *Districts & Corridors:* King George Road, Second Street Extension (Nemakonde Way), Lomagundi Road, Cork Road.
  - *Key Landmarks:* Avondale Shopping Centre (clock pavilion, Pick n Pay, flea market), Reps Theatre, Strathaven Shopping Centre, Avondale garden flats & durawall compounds.
  - *Enterable Targets:* Avondale Shopping Centre main retail hall & Reps Theatre foyer.
- [ ] `ZONE-07` **READY TO CLAIM** — **Mount Pleasant, Alexandra Park & Gunhill** (`scenes/zones/mount_pleasant_alex_gunhill/`)
  - *Districts & Corridors:* Borrowdale Road, Churchill Avenue, Upper East Road, Mount Pleasant Drive, Second Street Extension.
  - *Key Landmarks:* University of Zimbabwe campus (Great Hall, Library, facultative blocks), Arundel Village Shopping Centre, Bond Street Shops, Alexandra Park & Gunhill suburban compounds.
  - *Enterable Targets:* Arundel Village cafe/market hall & UZ Great Hall / Library entrance foyer.
- [ ] `ZONE-08` **READY TO CLAIM** — **Newlands, Highlands & Ridgeway** (`scenes/zones/newlands_highlands_ridgeway/`)
  - *Districts & Corridors:* Enterprise Road (ED Mnangagwa Road), Glenara Avenue North, Ridgeway North & South, Arcturus Road.
  - *Key Landmarks:* Newlands Shopping Centre, Highlands Park Mall (Phase 2 canopy, Pick n Pay, Cafe Nush, Design Quarter), Ridgeway walled residential compounds.
  - *Enterable Targets:* Highlands Park Pick n Pay / retail gallery & Newlands Shopping Centre anchor shop.
- [ ] `ZONE-09` **READY TO CLAIM** — **Greendale & Msasa** (`scenes/zones/greendale_msasa/`)
  - *Districts & Corridors:* Mutare Road, Arcturus Road, Greendale Avenue, Coronation Avenue, Msasa Drive.
  - *Key Landmarks:* Kamfinsa Shopping Centre, Msasa Industrial Park (warehouses, showrooms, logistics depots), Greendale leafy residential plots & durawalls.
  - *Enterable Targets:* Kamfinsa Shopping Centre retail store & Msasa industrial showroom/warehouse.
- [ ] `ZONE-10` **READY TO CLAIM** — **Cranborne, Hatfield & Airport Road** (`scenes/zones/cranborne_hatfield_airport/`)
  - *Districts & Corridors:* Seke Road, Joshua Mqabuko Nkomo Expressway (Airport Road), Chiremba Road, Kilwinning Road.
  - *Key Landmarks:* Robert Gabriel Mugabe International Airport approach boulevard, Hatfield Shopping Centre (Kilwinning), Cranborne barracks perimeter & housing blocks.
  - *Enterable Targets:* Hatfield Shopping Centre supermarket & Airport Road service-station forecourt shop.
- [ ] `ZONE-11` **READY TO CLAIM** — **Arcadia, Sunningdale & Waterfalls** (`scenes/zones/arcadia_sunningdale_waterfalls/`)
  - *Districts & Corridors:* Simon Mazorodze Road South, Chitungwiza Road, Masotsha Ndlovu Way, Glenara/Mukuvisi edge.
  - *Key Landmarks:* Parktown Shopping Centre, Arcadia shopping strip & medium-density homes, Sunningdale residential grid, Mukuvisi Woodlands eco-park boundary (grass/bushland strictly inside park reserve).
  - *Enterable Targets:* Parktown Shopping Centre anchor store & Mukuvisi Woodlands visitor reception centre.
- [ ] `ZONE-12` **READY TO CLAIM** — **Highfield & Glen Norah** (`scenes/zones/highfield_glen_norah/`)
  - *Districts & Corridors:* High Glen Road, Willowvale Road, Mangwende Drive, Sebakwe Road.
  - *Key Landmarks:* Machipisa Shopping Centre, Gwanzura Stadium, Highfield historic high-density housing blocks (Egypt, Jerusalem, Canaan, Western Triangle), Glen Norah A/B/C commercial nodes.
  - *Enterable Targets:* Machipisa Shopping Centre retail arcade & local barbershop/general dealer interior.

---

## RING 3 — Outer Greater Harare (Complete Map Coverage — READY TO CLAIM)

- [ ] `ZONE-13` **READY TO CLAIM** — **Borrowdale & Sam Levy's Village** (`scenes/zones/borrowdale_sam_levys/`)
  - *Districts & Corridors:* Borrowdale Road, Piers Road, Liberation Legacy Way.
  - *Key Landmarks:* Sam Levy's Village (Clock Tower, cobbled pedestrian courtyards, Tudor-style retail facades), Borrowdale Racecourse (Mashonaland Turf Club), Borrowdale residential estates.
  - *Enterable Targets:* Sam Levy's Village anchor store/cafe & Borrowdale Racecourse grandstand foyer.
- [ ] `ZONE-14` **READY TO CLAIM** — **Borrowdale Brooke, Vainona & Pomona** (`scenes/zones/borrowdale_brooke_vainona_pomona/`)
  - *Districts & Corridors:* Borrowdale Road North, Alpes Road, Crowhill Road, Harare Drive North.
  - *Key Landmarks:* Borrowdale Brooke Golf Estate & gatehouse (grass strictly on golf course & yards), Pomona Market / Pomona Industrial & Barracks perimeter, Vainona shopping node & Groombridge edge.
  - *Enterable Targets:* Pomona Market retail warehouse & Borrowdale Brooke clubhouse/gatehouse shop.
- [ ] `ZONE-15` **READY TO CLAIM** — **Chisipite & Glen Lorne** (`scenes/zones/chisipite_glen_lorne/`)
  - *Districts & Corridors:* Enterprise Road hills, Hindhead Avenue, Glen Lorne Drive, Harare Drive East.
  - *Key Landmarks:* Chisipite Shopping Centre, Greystone Park hillside tie-in, Glen Lorne terraced hillside residences & rock outcrops.
  - *Enterable Targets:* Chisipite Shopping Centre supermarket & boutique coffee shop.
- [ ] `ZONE-16` **READY TO CLAIM** — **Mabelreign, Marlborough & Bluff Hill** (`scenes/zones/mabelreign_marlborough_bluff_hill/`)
  - *Districts & Corridors:* Lomagundi Road, Sherwood Drive, Harare Drive Northwest, Stortford Parade.
  - *Key Landmarks:* Mabelreign Shopping Centre (Stortford Parade), Marlborough Civic Centre & residential avenues, Bluff Hill industrial/residential park & Westgate approach.
  - *Enterable Targets:* Mabelreign Stortford Parade retail shop & Bluff Hill commercial showroom.
- [ ] `ZONE-17` **READY TO CLAIM** — **Westgate & Mount Hampden** (`scenes/zones/westgate_mount_hampden/`)
  - *Districts & Corridors:* Lomagundi Road (A1), Kirkman Road West, New Parliament Boulevard.
  - *Key Landmarks:* **Westgate Shopping Mall & Fountain Court**, **New Parliament of Zimbabwe at Mount Hampden** (iconic circular six-storey lotus-inspired landmark + ceremonial approach), Mount Hampden aerodrome edge.
  - *Enterable Targets:* Westgate Mall Fountain Court atrium & anchor shop + New Parliament visitor pavilion/atrium.
- [ ] `ZONE-18` **READY TO CLAIM** — **Warren Park, Kambuzuma & Rugare** (`scenes/zones/warren_park_kambuzuma_rugare/`)
  - *Districts & Corridors:* Bulawayo Road (A5), Kirkman Road, Kambuzuma Drive, Westlea tie-in.
  - *Key Landmarks:* Warren Park 1 & D shopping centres, National Heroes Acre hillside approach vista, Kambuzuma Sections 1–6 housing & shops, Rugare railway suburb.
  - *Enterable Targets:* Warren Park 1 Shopping Centre supermarket & Kambuzuma community retail shop.
- [ ] `ZONE-19` **READY TO CLAIM** — **Kuwadzana & Dzivarasekwa** (`scenes/zones/kuwadzana_dzivarasekwa/`)
  - *Districts & Corridors:* Bulawayo Road West, Kuwadzana Way, Dzivarasekwa Road, Marimba Park edge.
  - *Key Landmarks:* Kuwadzana 2 & Kuwadzana 4 Shopping Centres, Kuwadzana Extension high-density blocks, Dzivarasekwa 1–4 commercial strips & stadium pitch.
  - *Enterable Targets:* Kuwadzana 2 Shopping Centre retail store & service-station shop.
- [ ] `ZONE-20` **READY TO CLAIM** — **Budiriro, Glen View & Mufakose** (`scenes/zones/budiriro_glen_view_mufakose/`)
  - *Districts & Corridors:* Patrenda Way, Willowvale Road South, High Glen Road West, Muonde Road.
  - *Key Landmarks:* **Glen View Area 8 Furniture Complex** (iconic open-air & covered timber/furniture workshops), Budiriro 1–5 shopping nodes, Mufakose commercial centre & high-density grid.
  - *Enterable Targets:* Glen View 8 furniture showroom/workshop & Budiriro 1 main supermarket.
- [ ] `ZONE-21` **READY TO CLAIM** — **Mabvuku, Tafara & Epworth** (`scenes/zones/mabvuku_tafara_epworth/`)
  - *Districts & Corridors:* Mutare Road East (A3), Chiremba Road East, Mabvuku Drive, Delport Road.
  - *Key Landmarks:* **Epworth Balancing Rocks (Chiremba Balancing Rocks)** — real granite boulder formations on the Zimbabwean banknote, Mabvuku & Tafara shopping centres, Epworth Overspill & Domboramwari nodes.
  - *Enterable Targets:* Mabvuku Shopping Centre general dealer & Balancing Rocks visitor kiosk.
- [ ] `ZONE-22` **READY TO CLAIM** — **Chitungwiza Corridor** (`scenes/zones/chitungwiza_corridor/`)
  - *Districts & Corridors:* Seke Road South, Manyame River bridge crossing, Tilcor Road, Hombarume Road.
  - *Key Landmarks:* **Makoni Shopping Centre**, **St Mary's** (Chigovanyika Shopping Centre), **Zengeza** (Zengeza 2 & 4 commercial hubs, Chitungwiza Aquatic Complex), Seke Unit A–N corridor.
  - *Enterable Targets:* Makoni Shopping Centre retail hall & Chigovanyika market building.

---

## CORE GAMEPLAY & MISSION TRACKS (READY TO CLAIM)

- [ ] `GAME-01` **READY TO CLAIM** *(HIGH PRIORITY)* — **Mission 01 Polish & Cutscene/Dialogue ("Samora Machel Drop")** (`scripts/missions/mission_01/`, `v5_mission_01_cbd.gd`)
  - *Route:* RBZ Tower -> Joina City -> Africa Unity Square (`ZONE-00A` & `ZONE-00B`).
  - *Requirements:* Polish mission state machine, objective markers, on-screen dialogue/subtitles, camera cutscene framing, enterable Joina City / CBD drop-off trigger, and full `V5AnimationDriver` character acting.
- [ ] `GAME-02` **READY TO CLAIM** *(HIGH PRIORITY)* — **Mission 02 ("Mbare Musika Hustle")** (`scripts/missions/mission_02/`)
  - *Route:* Drive from Harare CBD (`ZONE-00A`) south down Simon Mazorodze Rd into Mbare (`ZONE-04`), evade ZRP pursuit, and navigate the enterable Mbare Musika market hall.
  - *Requirements:* Mission script, checkpoint & pursuit triggers, ZRP heat escalation, enterable Mbare Musika objective, and fail/retry flow.
- [ ] `GAME-03` **READY TO CLAIM** *(HIGH PRIORITY)* — **Full Vehicle Physics, Traffic AI & ZRP Heat Pursuit Integration** (`scripts/vehicles/`, `v5_cbd_traffic.gd`)
  - *Requirements:* Responsive drivable vehicle physics (kombi, sedan, hatchback, ZRP patrol vehicle), enter/exit vehicle animations via `V5AnimationDriver`, lane-following Harare traffic AI (kombis stopping at ranks, ZUPCO buses, intersection yields), and 1–5 star ZRP pursuit AI with roadblocks.
- [ ] `GAME-04` **READY TO CLAIM** *(HIGH PRIORITY)* — **Soundscape & Harare Audio** (`assets/audio/`, `scripts/audio/`)
  - *Requirements:* Spatialized Harare CBD & suburb ambience, kombi hooter/horn patterns, ZUPCO engine/diesel rumble, surface-aware footsteps (asphalt, concrete pavement, grass, tile interior), and curated in-car Harare radio station hooks (CC0 / properly licensed audio only; never commit proprietary or `private_content/` audio).

---

## Legacy Note
Earlier Phase 1 granular tasks (`MAP-01` through `MAP-78`) have been consolidated into this **V5 Concentric Full-City Harare Taskboard (`ZONE-00A`–`ZONE-22` + `GAME-01`–`GAME-04`)** so every standby agent has a single, unambiguous, unlocked zone or gameplay track to claim.

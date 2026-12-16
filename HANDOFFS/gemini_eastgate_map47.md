# Handoff — MAP-47 (`gemini-eastgate`): Eastgate Centre & Fourth Street

- **Owner / Lane:** `gemini-eastgate` (`MAP-47` — Build Eastgate / Fourth Street)
- **Branch:** `agent/gemini-eastgate/MAP-47` (isolated worktree `/tmp/wt_map47` from `origin/main` `1b2d3ebe2fdf7b4a88041853978802386a708c6b`)
- **Scope Compliance:** Strictly local; zero edits to shared files (`scripts/map/`, `TASKS.md`, `TASK_LOCKS.json`, `tests/`). Existing `MAP-28` / `MAP-35` / issue `#41` entrance claims in `eastgate_fourth_st.tscn` preserved untouched.

---

## 1. Files Created / Modified

- `scenes/zones/central_harare/eastgate_fourth_st/eastgate_fourth_st_dressing.gd` — Fixed `ZoneRoot` double-offset coordinate bug (`_align_to_world_origin()`), aligned both merged pure-core hero GLBs (`eastgate_biomimetic_centre.glb`, `fourth_street_kombi_rank.glb`) to the `14.5°` Harare CBD street grid, upgraded colliders to measured GLB AABBs (with walkable rank bays at Fourth Street), and added ACES-calibrated aprons, raised sidewalks, yellow/charcoal Harare curbs, 5 thermoplastic zebra crossings, 9 rank shelter bay lights, 10 Eastgate arcade uplights, 14 multi-part streetlamps (`"harare_streetlights"`), guardrails, bay stanchions, and bollards. Zero static toy vehicles; zero faceted cylinder trees.
- `docs/zones/MAP47_EASTGATE_FOURTH_MANIFEST.md` — Full `HarareGeo` metres audit, corridor/footprint inventory, seam coordinates (`MAP-45`, `MAP-56`, `MAP-49`), 200 m cell accounting, and mandatory author-side look-alike review (`PASS`/`HOLD` per landmark/block).
- `HANDOFFS/gemini_eastgate_map47.md` — This handoff note.
- Review Render (local artifact): `/tmp/out_map47/eastgate_fourth_godot43_review.png` (6 real Godot 4.3 OpenGL3 daylight + dusk eye-level & overview frames).

---

## 2. Key Technical Discovery Fixed

- **Root Cause Found via Live Godot 4.3 Render:** `ZoneBuilder.build_into()` sets `ZoneRoot.position = center` (`(243.74, 0, -298.55) m` for `eastgate_fourth.json`), placing OSM roads/buildings in zone-local space. The prior `MAP-04` dressing script placed children at `HarareGeo.to_world(lat, lon)` without compensating for `ZoneRoot.position`, double-offsetting Eastgate Centre directly onto Fourth Street Kombi Rank and pushing Fourth Street Rank `385 m` northeast!
- **Fix:** `EastgateFourthStDressing` connects to `zone_built` (with `call_deferred("_align_to_world_origin")`) and sets `position = -parent.position`, locking the dressing root to world `(0, 0, 0)` so all `HarareGeo.to_world()` placements align 1:1 with OSM corridors without modifying shared `scripts/map/`.

---

## 3. Verification Receipt (Real Godot `4.3.stable.official.77dcf97d8`)

| Check | Command | Result |
|---|---|---|
| Headless Import | `Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/wt_map47 --import` | **PASS** (Exit 0, 0 errors) |
| Core Tests | `Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/wt_map47 res://tests/core_tests.tscn` | **PASS** (`42/42` checks, 0 failures) |
| Zone Smoke Tests | `Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/wt_map47 res://tests/zone_smoke_tests.tscn` | **531/539 PASS** (zero regressions; Eastgate passes geometry, 53 cells, OSM data, street stand, `6.2 m` walk; only the 8 pre-existing `MAP-28` entrance failures remain) |
| Visual Look-Alike Review | `xvfb-run` + `--rendering-driver opengl3 --windowed --resolution 1280x720` | **6/6 frames captured & inspected** (`/tmp/out_map47/eastgate_fourth_godot43_review.png`) |

---

## 4. Look-Alike Review Verdict & Open Holds for Integrator (`MAP-40` / `MAP-41` / `MAP-42` / `MAP-28`)

- **Eastgate Biomimetic Centre (Hero + Apron/Crossings/Lighting):** **PASS** — Grounded terracotta massing, rooftop chimneys, glass atrium, curbs, bollards, crossings, and daylight/dusk lighting verified at `y = 1.7 m` and overview.
- **Fourth Street Kombi Rank (Hero + Shelter Lighting/Bays):** **PASS** — Shelters, high-mast lighting, organic trees, guardrails, under-canopy dusk lighting, and zero toy vehicles align parallel (`14.5°`) to OSM kombi bay lanes. Minor NE apron clip against unnamed OSM blockout `(404.0, -20.2)` flagged for `MAP-42` massing-exclusion.
- **Eastgate Market & Robert Mugabe Rd South Context:** **HOLD** — Lies `177 m` south of `eastgate_fourth.json` (`Z_max = +88.46 m`) inside `cbd_core.json`; requires `MAP-40` single-owner 200 m cell split and `MAP-41` clipped OSM intake.
- **Neighbor Seams (`MAP-45`, `MAP-56`, `MAP-49`):**
  - `MAP-45` (`cbd_core`): `100%` bbox overlap with `eastgate_fourth` -> requires `MAP-40`/`MAP-42` cell deduplication.
  - `MAP-56` (`eastlea_milton_park`): eastern seam at `X = +614.65 m` (`lon = 31.058`); `eastlea_milton_park.json` is still a 6-road synthetic stub swallowing CBD.
  - `MAP-49` (`mbare`): `~2.0 km` gap between southern CBD (`Z = +530.76 m`) and Mbare (`Z = +2521.09 m`) awaiting Arcadia (`MAP-70`) & `MAP-40`.
- **Public Entrances (`MAP-28` / `MAP-35` / `#41`):** **HOLD** — Intentionally untouched; `Roadport` OSM building name mismatch and missing south-bbox Eastgate footprints remain owned by `MAP-28`/`MAP-35`.

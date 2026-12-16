# Handoff — `MAP-44` Borrowdale / Sam Levy's Village (`gemini-borrowdale`)

- **Branch:** `agent/gemini-borrowdale/MAP-44`
- **Baseline:** `origin/main` (`1b2d3ebe2fdf7b4a88041853978802386a708c6b`)
- **Date (UTC):** `2026-12-16`
- **Scope Compliance:** Edited **only** Borrowdale zone-owned text/script/doc paths (`scenes/zones/borrowdale/borrowdale_dressing.gd`, `docs/zones/MAP44_BORROWDALE_MANIFEST.md`, `HANDOFFS/gemini_borrowdale_map44.md`). Zero edits to `scripts/map/`, `TASKS.md`, `TASK_LOCKS.json`, or `tests/`. Existing `MAP-28` / issue `#41` / `MAP-34` entrance claims preserved untouched. Rebuilt Borrowdale PBR GLBs from `/tmp/opt_north_godot43/borrowdale/` were copied locally for Godot 4.3 verification only and are **not** duplicated or committed in this lane (owned by PR #44).

## Summary of Changes

1. **Fixed Critical Double-Origin Placement Bug (`borrowdale_dressing.gd`):**
   - `ZoneBuilder.build_into()` moves the `Borrowdale` `ZoneRoot` to `zone_center_world(data)` (`~(4058.8, 0, -7707.0)`). Setting `top_level = true` and `position = Vector3.ZERO` on `BorrowdaleDressing` stops children placed via `HarareGeo.to_world(lat, lon)` from being shifted twice (previously ~8+ km outside Borrowdale).
2. **Upgraded Sam Levy's Village & Borrowdale Park Racecourse Dressing (`borrowdale_dressing.gd`):**
   - Grounded `SamLevysClockTower` (`-17.76022, 31.08968`, `yaw_deg = 180.0`) on a `44 × 36 m` ACES-calibrated sandstone plinth facing the open northern plaza with zero OSM building overlap and exact `35.4 × 12.3 × 29.0 m` collision bounds.
   - Grounded `BorrowdaleRacecourseGrandstand` (`-17.758, 31.0935`, `yaw_deg = 15.0`) on an `86 × 54 m` weathered-concrete concourse with a `96 m` white running rail, turf track verge, and exact `78.0 × 30.9 × 46.5 m` collider.
   - Added Sam Levy's Village courtyard detailing (sandstone/terracotta promenades, raised planters with trimmed hedges & bougainvillea, teak/cast-iron benches, twin cafe pergolas, directory kiosk, heritage bollards, warm dusk uplights, and smooth multi-lobe organic trees — zero static toy vehicles, zero faceted cylinder trees).
   - Replaced 4 off-road placeholder streetlights with `18` arterial/approach cobra-head streetlights snapped to actual OSM `Liberation Legacy Way` / Village / `Piers Road` coordinates (`±8.5 m` verge offset), plus dressed-stone estate walls, Harare street signs, and a commuter shelter. All lights hook into `"harare_streetlights"` for `HarareDayNightCycle`.
3. **Completed OSM Coverage, Seam Audit & Author-Side Look-Alike Review (`docs/zones/MAP44_BORROWDALE_MANIFEST.md`):**
   - Documented `HarareGeo` bounds (`X: [3369.96, 4747.62] m`, `Z: [-8425.74, -6988.28] m`, 72 declared 200 m cells, 152 roads, 112 buildings, 0 water/park polygons, 19 ways with Overpass bleed).
   - Documented exact seam crossing coordinates for **Vainona (`MAP-64`)**, **Greystone Park (`MAP-68`)**, and **Borrowdale Brooke (`MAP-67`)**.
   - Completed mandatory author-side Godot 4.3 OpenGL3 look-alike review (`/tmp/out_map44/borrowdale_godot43_review.png`) with PASS/HOLD verdicts and dated public reference citations.

## Verification Receipt (`Godot v4.3.stable.official.77dcf97d8`)

- `--headless --path . --import`: **PASS** (`exit 0`, `0` errors)
- `tests/core_tests.tscn`: **PASS** (`42 checks, 0 failures`)
- `xvfb-run` + `--rendering-driver opengl3` visual verification: **PASS** (`4/4` daylight + dusk eye-level & overview frames rendered to `/tmp/out_map44/borrowdale_godot43_review.png`, visually inspected and reworked once to fix `ZoneRoot` offset, Clock Tower facing, ACES paver luminance, and planter hedge refinement).

## Open Holds & Integrator Notes

- **HOLD (`MAP-28` / `#41` / `MAP-34`):** `data/osm/borrowdale.json` contains `0` named buildings, so Borrowdale enterable doorway resolution remains owned by `MAP-28` / `MAP-34`.
- **HOLD (`MAP-40` / `MAP-41` / `MAP-42`):** `borrowdale.json` has `19` unclipped Overpass ways bleeding up to `9.22 km` north (`58.67 km²` envelope) and `84.7%` bbox overlap with synthetic stub `vainona_pomona.json`; requires shared cell clipping and water/park/terrain intake (`MAP-29` / `MAP-41`).
- **Local GLB Cleanup Note:** If committing from `/tmp/wt_map44`, do not stage the locally copied `.glb` files in `assets/blender/borrowdale/` (owned by PR #44).

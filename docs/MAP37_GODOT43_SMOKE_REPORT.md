# MAP-37 — Cold Godot 4.3 Import, GLB & Smoke Test Report

- **Repository / Commit Audited:** `opfrags/no-way-home` @ `main` (`02e9914e5643fb78e880dcf24bacd32f4bef5aef`)
- **Godot Version:** `4.3.stable.official.77dcf97d8` (clean detached worktree, `.godot/` purged before import)
- **GLB Pure-Core glTF 2.0 Audit:** **44 / 44 PASS** (`0` files with `KHR_mesh_quantization` or any other extensions). `24 / 44` PBR-textured on `main`; `20 / 44` untextured lightweight meshes (now rebuilt in Draft PR #43 West + North PR).
- **Cold Import (`--headless --import`):** **PASS** (exit `0`, `44 / 44` `.glb-*.scn` imported, `0` errors, `0` warnings).
- **Core Suite (`tests/core_tests.tscn`):** **PASS** — `42 checks, 0 failures` (exit `0`).
- **Full District Suite (`tests/zone_smoke_tests.tscn`):** **FAIL** — `539 checks, 8 failures` (`531` PASS, `8` FAIL, exit `1`, `0` GDScript errors).

## Verbatim Failing Checks (8 — tracked in Issue #41 / MAP-28)
1. `FAIL Borrowdale / Sam Levy's Village: enterables matched OSM names`
2. `FAIL Eastgate Centre & Fourth Street: enterables matched OSM names`
3. `FAIL Central Harare Frontages / First Street: enterables matched OSM names`
4. `FAIL Central Harare CBD Core: enterables matched OSM names`
5. `FAIL Highlands Park: enterables matched OSM names`
6. `FAIL Mbare / Musika: enterables matched OSM names`
7. `FAIL Ridgeway: enterables matched OSM names`
8. `FAIL Westgate: enterables matched OSM names`

## Additional QA Catch for Toji
`scenes/zones/highfield_glen_norah/highfield_glen_norah.tscn` currently points to `res://data/osm/chisipite_glen_lorne.json`, `zone_display_name = "Chisipite & Glen Lorne"`, and `chisipite_glen_lorne_dressing.gd`, causing Chisipite & Glen Lorne to run twice while Highfield / Glen Norah is skipped.

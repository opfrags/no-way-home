# Handoff Note — `MAP-52` (Avondale / Mount Pleasant / Alexandra Park)

## Metadata (AGENTS.md Section 8)
- **Lane / Task:** `MAP-52` — Build Avondale / Mount Pleasant / Alexandra Park (replace synthetic stub with real OSM-backed data)
- **Owner / Agent:** `gemini-avondale`
- **Branch:** `agent/gemini-avondale/MAP-52` (isolated worktree `/tmp/wt_map52` from `origin/main` @ `1b2d3ebe2fdf7b4a88041853978802386a708c6b`)
- **Date (UTC):** `2026-12-16`
- **Scope Compliance:** Zero edits to shared files (`scripts/map/`, `TASKS.md`, `TASK_LOCKS.json`, `tests/`). Local-only workflow (no GitHub/MCP push).

## What Changed (Exact Paths)
- `data/osm/avondale_mount_pleasant.json` — Replaced 7-road / 7-building synthetic stub with real, bbox-clipped OpenStreetMap ODbL data (`584` roads, `2,049` buildings, `23` parks/green spaces, `122` unique named streets, `72` named buildings, persisted `osm_id`, pinned ODbL provenance & `2026-12-16` UTC timestamp; zero geometry bleed outside `[-17.808, -17.778, 31.030, 31.056]`).
- `scenes/zones/avondale_mount_pleasant/avondale_mount_pleasant_dressing.gd` — New ACES-calibrated dressing script (replacing superseded `avondale_dressing.gd`): places rebuilt pure-core `avondale_clock_pavilion.glb` and `uz_great_hall.glb` on grounded two-step granite/travertine plinths with Layer-1 colliders, `22` organic multi-cluster Jacaranda trees (zero faceted cylinder trees), `3` grounded Avondale market pergolas, `4` civic benches + Alexandra Park / UZ green verges, and `17` `"harare_streetlights"` poles (zero static toy vehicles). All placements anchored in ZoneRoot-local space via `HarareGeo.to_world(lat, lon) - HarareGeo.to_world(-17.7930, 31.0430)`.
- `scenes/zones/avondale_mount_pleasant/avondale_mount_pleasant.tscn` — Wired to `avondale_mount_pleasant_dressing.gd` and 5 real OSM public enterables (`7 Arts`, `Cafe Nush`, `Reps Theatre`, `The Great Hall`, `Student's Union Building`).
- `scenes/zones/avondale_mount_pleasant/avondale_dressing.gd` — Deleted (superseded primitive blockout).
- `docs/zones/MAP52_AVONDALE_MP_MANIFEST.md` — Full zone manifest, OSM provenance, seam coordination ledger (CBD fringe, Marlborough `MAP-61`, Vainona `MAP-64`, Gunhill `MAP-75`), and look-alike review.
- `HANDOFFS/gemini_avondale_map52.md` — This handoff note.
- Local test assets copied (not tracked as text): `assets/blender/avondale_mount_pleasant/avondale_clock_pavilion.glb` and `uz_great_hall.glb` from `/tmp/opt_north_godot43/avondale_mount_pleasant/`.

## Verification Commands & Results (Godot `4.3.stable.official.77dcf97d8`)
1. **Headless Import:**
   - `/tmp/godot43/Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/wt_map52 --import`
   - Result: **exit 0, 0 errors**.
2. **Core Test Suite:**
   - `/tmp/godot43/Godot_v4.3-stable_linux.x86_64 --headless --path /tmp/wt_map52 res://tests/core_tests.tscn`
   - Result: **42 checks, 0 failures** (`42/42 PASS`).
3. **Zone Smoke Verification (`avondale_mount_pleasant.tscn`):**
   - Result: **31 checks, 0 failures** (`584` roads, `2,049` buildings, `227` streaming cells, `5/5` real OSM enterables wired & tested two-way, both hero GLBs loaded, `17` `"harare_streetlights"` registered, player spawned on real OSM tarmac and walked `5.1 m`).
4. **Native Godot 4.3 Visual Review (`xvfb-run` + `--rendering-driver opengl3`):**
   - Rendered 4-panel composite to `/tmp/out_map52/avondale_mp_godot43_review.png` (Avondale Clock Pavilion daylight & dusk eye-level `y=1.75 m`, UZ Great Hall daylight eye-level `y=1.75 m`, real OSM district overview).
   - **Author-Side Look-Alike Review:**
     - Real OSM geometry, seam clipping, hero GLBs on grounded ACES plinths, organic Jacarandas, dusk streetlights: **PASS**.
     - Non-hero surrounding OSM extrusions & bespoke public interiors: **HOLD** (expected Phase-1 blockout pending façade pass and `MAP-40`/`MAP-42` integration).

## Remaining Blockers / Follow-ups
- **Seam Cell Ledger (`MAP-40` / `MAP-42`):** South overlap (`-17.808..-17.802` with `eastlea_milton_park` stub), west overlap (`31.030..31.032` with `mabelreign_marlborough` stub), and north 330 m strip (`-17.778..-17.775` to `vainona_pomona` stub) require canonical cell assignment in `MAP-40` and shared streaming deduplication in `MAP-42`.
- **Bespoke Interiors & Non-Hero Façades:** The 5 verified OSM doorways currently stream `generic_shop_interior.tscn`, and non-hero OSM buildings remain `ZoneBuilder` massing.
- **Next Owner:** Integrator to review `/tmp/out_map52/avondale_mp_godot43_review.png`, adopt changed files from `/tmp/out_map52/`, and coordinate `MAP-40`/`MAP-42` seams with `MAP-56`, `MAP-61`, and `MAP-64`.

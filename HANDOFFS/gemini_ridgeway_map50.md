# Handoff — `MAP-50` (`gemini-ridgeway`, Ridgeway Residential Zone)

- **Branch:** `agent/gemini-ridgeway/MAP-50` (isolated worktree `/tmp/wt_map50`)
- **Baseline:** `origin/main` (`1b2d3ebe2fdf7b4a88041853978802386a708c6b`)
- **Scope Honored:** Strictly edited `scenes/zones/ridgeway/ridgeway_dressing.gd`, `docs/zones/MAP50_RIDGEWAY_MANIFEST.md`, and `HANDOFFS/gemini_ridgeway_map50.md`. Zero edits to `scripts/map/`, `TASKS.md`, `TASK_LOCKS.json`, `tests/`, or `ridgeway.tscn` entrance claims (`MAP-28` / `MAP-34` / issue `#41`).
- **Local Pure-Core GLBs Tested:** Copied `/tmp/opt_north_godot43/ridgeway/ridgeway_corner_veranda.glb` (`2.36 MB`) and `ridgeway_north_estate_villa.glb` (`2.47 MB`) into `/tmp/wt_map50/assets/blender/ridgeway/` for Godot 4.3 verification (`tools/validate_glb_godot43.py` passed with `ok: true`, `extensionsUsed: []`).

---

## What Changed

1. **`scenes/zones/ridgeway/ridgeway_dressing.gd` (Upgraded):**
   - Fixed the pre-existing `ZoneRoot` double-offset bug by introducing `_to_zone_local(lat, lon)` subtracting `ZONE_CENTER` (`HarareGeo.to_world(-17.79915, 31.10625)`), matching `ZoneBuilder.build_into()`. Previously, hero landmarks and streetlights spawned ~6.6 km off-map.
   - Repositioned and oriented both pure-core Blender `.glb` hero landmarks onto collision-free **Ridgeway South** frontage plots (`>= 28 m` from road centreline, `>= 50 m` from nearest OSM building footprint), mounted on grounded granite plinths (`0.32 m` below `y = 0`) with accurate `StaticBody3D` world-layer colliders.
   - Added ACES-calibrated Harare residential streetscape along **Ridgeway South** (`RS[01..11]`) and inner **Boscobel Drive East** / **Grosvenor Road** segments: segmented precast concrete durawalls (H-posts, coping caps, electric-fence wire brackets, world-layer collision), plastered masonry gate piers with warm pier-cap lanterns, dark-steel sliding estate gates with intercom posts, paved & red-ochre gravel driveways stopping flush at the kerb (`y = 0.018 < ASPHALT_Y`), concrete stormwater kerbs, red-ochre soil + grass verges, trimmed hedges, and harmonically displaced organic **Jacaranda** & flat-topped **Msasa** multi-branch trees.
   - Replaced the off-road 4-point streetlight list with properly aligned galvanised steel outreach streetlamps along Ridgeway South and cross-street junctions in the `"harare_streetlights"` group.
   - Zero low-poly placeholders and zero static toy vehicles.
2. **`docs/zones/MAP50_RIDGEWAY_MANIFEST.md` (New):**
   - Full OSM audit (`29` roads, `61` buildings, `28` declared 200 m cells, `105` runtime streamed cells), `HarareGeo` bounds, seam coordinates with **Highlands Park (`MAP-48`)** and **Chisipite / Glen Lorne (`MAP-55`)**, pure-core GLB inventory, and the mandatory author-side look-alike review table (`PASS` / `REWORK` / `HOLD`).
3. **Visual Evidence:** `/tmp/out_map50/ridgeway_godot43_review.png` (4-panel Godot `4.3.stable.official.77dcf97d8` contact sheet: daylight eye-level Villa approach, daylight eye-level Corner Veranda approach, low-light dusk corridor streetlamps, and daylight overview).

---

## Verification Commands & Results

```bash
GODOT=/tmp/godot43/Godot_v4.3-stable_linux.x86_64

# 1. Pure-core GLB validation
python3 tools/validate_glb_godot43.py \
  assets/blender/ridgeway/ridgeway_north_estate_villa.glb \
  assets/blender/ridgeway/ridgeway_corner_veranda.glb
# -> ok: true, errors: [], extensionsUsed: []

# 2. Headless Godot 4.3 import
$GODOT --headless --path /tmp/wt_map50 --import
# -> exit 0, 0 script/import errors

# 3. Core runtime test suite
$GODOT --headless --path /tmp/wt_map50 res://tests/core_tests.tscn
# -> exit 0, 42 checks, 0 failures

# 4. Real Godot 4.3 visual render (xvfb-run + opengl3)
xvfb-run -a -s "-screen 0 1280x720x24" $GODOT --path /tmp/wt_map50 \
  --rendering-driver opengl3 --windowed --resolution 960x540 \
  --script /tmp/capture_ridgeway_map50.gd
# -> [zone] Ridgeway: 29 roads, 61 buildings, 105 cells, 0 enterable
# -> 4/4 frames captured and stitched into /tmp/out_map50/ridgeway_godot43_review.png
```

---

## Remaining Blockers & Next Pickup Step

- **Public Entrances (`HOLD` — `MAP-28` / `MAP-34` / issue `#41`):** `ridgeway.tscn` declares 4 `enterable_names`, none of which exist in `data/osm/ridgeway.json` (which contains only 1 named building: `Core Wellness Centre`). Kept untouched per lock rules for `entry_east` (`MAP-34`) to resolve with verified public-entry evidence.
- **Chisipite / Glen Lorne Bbox Containment (`MAP-55`):** `chisipite_glen_lorne.json` currently 100% overlaps Ridgeway's declared bbox (`0.681 km²`). When `MAP-55` replaces its synthetic stub with real OSM data, it must clip/exclude Ridgeway's `X [5436.45, 6019.31], Z [-3903.26, -2742.24]` envelope to prevent duplicate rendering.
- **Background Residential Shells & Terrain (`HOLD` — `MAP-31` / `MAP-33`):** 61 OSM building footprints remain shared `ZoneBuilder` massing shells on flat `y = 0` ground until terrain elevation (`MAP-31`) and shared residential facade cladding land.
- **Next Pickup:** Integrator (`toji`) to review `/tmp/out_map50/ridgeway_godot43_review.png`, promote the two pure-core Ridgeway GLBs if cleared in `MAP-30`, and merge `agent/gemini-ridgeway/MAP-50` text changes alongside `MAP-48` (Highlands Park) seam checks.

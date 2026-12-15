# Handoff Note — `MAP-12` (Avondale & Mount Pleasant District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-12`
- **Status:** Ready for integrator smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md`)
- `data/osm/avondale_mount_pleasant.json` — Harare-projected road & landmark footprints for King George Rd, Lomagundi Rd, Second Street Extension, Cork Rd, The Chase, Churchill Ave, Quorn Ave, plus Avondale Shopping Centre, Pick n Pay Avondale, Reps Theatre, Avondale Flea Market, Arundel Village, Mount Pleasant Sports Club, and UZ South Gate Pavilion.
- `scenes/zones/avondale_mount_pleasant/avondale_mount_pleasant.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd`, `generic_shop_interior.tscn`, and 4 enterable landmarks (`Avondale Shopping Centre`, `Pick n Pay Avondale`, `Reps Theatre`, `Arundel Village`).
- `scenes/zones/avondale_mount_pleasant/avondale_dressing.gd` — Engine-primitive Jacaranda trees, Avondale Flea Market stalls, and `"harare_streetlights"` poles placed via `HarareGeo.to_world(lat, lon)` with `visibility_range_end` culling.

## Zero Shared-File Collisions
- Did not touch `scripts/map/**`, `scripts/player/**`, `tests/**`, `project.godot`, or any `hermes-01`..`hermes-10` folder.

## Verification Command for Integrator
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```

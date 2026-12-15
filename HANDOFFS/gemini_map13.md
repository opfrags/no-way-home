# Handoff Note — `MAP-13` (Greendale & Msasa District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-13`
- **Status:** Ready for integrator smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md`)
- `data/osm/greendale_msasa.json` — Real Harare coordinates for Mutare Road, Acturus Road, Greendale Avenue, Coronation Avenue, Msasa Road, Rhodesville Avenue, plus Kamfinsa Shopping Centre, Food Lovers Market Greendale, Athlone Shopping Centre, Msasa Industrial Park Block A, Msasa Auto & Hardware Depot, and Rhodesville Police Station.
- `scenes/zones/greendale_msasa/greendale_msasa.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `generic_shop_interior.tscn` with 4 enterable landmarks.
- `scenes/zones/greendale_msasa/greendale_msasa_dressing.gd` — Engine-primitive 20-ft Msasa industrial shipping containers (with Layer 1 collision), Msasa woodland trees, and `"harare_streetlights"` poles placed via `HarareGeo.to_world(lat, lon)`.

## Zero Shared-File Collisions
- Did not touch `scripts/map/**`, `scripts/player/**`, `tests/**`, `project.godot`, or any `hermes-01`..`hermes-10` folder.

## Verification Command for Integrator
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```

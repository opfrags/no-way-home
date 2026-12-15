# MAP_CONTRACT.md — how ten agents build one Harare without collisions

Phase 1 (Full Harare Map) is the only unlocked work. Read `AGENTS.md`,
`GAME_BRIEF.md` and `TASKS.md` first; this file is the technical contract that
makes parallel work safe.

## 1. World contract (fixed — do not change)

| rule | value |
|---|---|
| scale | 1 unit = 1 metre |
| axes | +X east, **-Z north**, +Y up |
| ground | y = 0 (asphalt 0.02, markings 0.04) |
| world origin | Samora Machel Ave x Julius Nyerere Way, -17.8292 / 31.0522 |
| projection | `HarareGeo.to_world(lat, lon)` — the ONLY way to place anything |
| streaming cell | 200 m, `visibility_range_end` 900 m |
| collision | layer 1 world, layer 2 players, layer 4 vehicles |

Zones sit at true distances from each other (Westgate ~9 km west, Borrowdale
~8 km north), so no district may invent a local origin.

## 2. Shared engine (owned by the integrator — do NOT edit)

```
scripts/map/harare_geo.gd        projection + polygon helpers
scripts/map/road_builder.gd      OSM centreline -> mitred asphalt ribbon
scripts/map/building_mass.gd     footprint -> walls + ear-clipped roof
scripts/map/zone_builder.gd      merged 200 m cells, collision, doorways, street_spawn()
scripts/map/zone_root.gd         ZoneRoot node: data_file -> built district
scripts/world/doorway.gd         two-way threshold (solo + co-op safe)
scripts/world/interior_zone.gd   streams an interior, frees it when empty
scenes/world/generic_shop_interior.tscn  default 10x10 m room until bespoke ones land
```

If you need a change in these, note it in your branch's handoff file instead of
editing them — ten agents editing one script is how branches get lost.

## 3. What a zone agent owns

Exactly these paths, nothing else:

```
scenes/zones/<your zone>/<your zone>.tscn        # tiny: ZoneRoot + exports
scenes/zones/<your zone>/**                      # your frontages, props, interiors
data/zones/<your zone>.json                      # optional overrides (enterables etc.)
HANDOFFS/<your lane>.md                          # your handoff note (one file per lane)
```

Never touch `TASKS.md`, `HANDOFF_LOG.md`, `README.md`, `AGENTS.md`,
`project.godot`, `scripts/map/**`, `scripts/player/**`, `tests/**` or another
lane's folders. The integrator merges and updates the shared boards.

## 4. Building a zone (the whole job, five steps)

1. Your data is `data/osm/<zone>.json` (real OpenStreetMap, ODbL — attribution in
   `data/osm/README.md`). Schema: `bbox`, `roads[{name,kind,lanes,pts}]`,
   `buildings[{name,kind,levels,pts}]`.
2. Create `scenes/zones/<zone>/<zone>.tscn`:
   ```ini
   [gd_scene load_steps=3 format=3]
   [ext_resource type="Script" path="res://scripts/map/zone_root.gd" id="1"]
   [ext_resource type="PackedScene" path="res://scenes/world/generic_shop_interior.tscn" id="2"]

   [node name="Mbare" type="Node3D"]
   script = ExtResource("1")
   data_file = "res://data/osm/mbare.json"
   zone_display_name = "Mbare / Musika"
   enterable_names = PackedStringArray("Musika", "Shop")
   interior_scene = ExtResource("2")
   ```
3. Pick the district's real enterables from the data (named buildings) and list
   them in `enterable_names`; `ZoneBuilder.attach_doorways()` gives each a
   two-way street door + streamed interior. Both players must walk in and out.
4. Add the district's character with engine primitives only (BoxMesh /
   CylinderMesh / CSG): market stalls and tarpaulin roofs in Mbare, palm streets
   andestate walls in Borrowdale, mall massing in Westgate. Comment every
   script per `AGENTS.md`.
5. Verify headless, then commit on YOUR branch (never push, never merge).

## 5. Acceptance gate (runs for every zone, automatically)

```bash
GODOT=/home/sprite/.hermes/cache/scratch/godot/Godot_v4.3-stable_linux.x86_64
$GODOT --headless --path . --import                       # after adding classes
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn    # must stay 38/38
```

`zone_smoke_tests.tscn` discovers every zone scene, builds it and asserts:
geometry exists, cells exist, collision spawns a player on tarmac, the player
walks 2 m without leaving the floor, and every declared enterable doorway
teleports in and back out. A zone that fails this is not done.

For placement use `ZoneBuilder.street_spawn(zone, near_local)` — spawning at a
zone centre usually lands inside a building mass, which looks like "movement is
broken" but is just a wall.

Input actions are `p1_move_forward/back/left/right`, `p1_sprint`, `p1_jump`,
`p1_crouch`, `p1_interact`, `p1_switch_character` (and `p2_*`). Pressing
`p1_up` does nothing — that is a vehicle action.

## 6. Hard rules from the owner

- **No third-party assets without explicit owner approval** (BlenderKit,
  Sketchfab, itch.io, CGTrader, TurboSquid). Everything now is engine primitives.
- OSM geodata is ODbL: keep `data/osm/README.md` attribution intact.
- Phase 2 (vehicles, weapons, NPCs, civic systems) and Phase 3 (missions) are
  frozen until the map is signed off. Do not add them.
- Delete superseded blockouts in the same commit; comment every `.gd` header.

## 7. Measured Godot 4.3 facts (save yourself the debugging)

See `ENGINE_NOTES.md`: node-typed `@export`s in hand-written `.tscn` files do not
bind (use `NodePath`), `class_name` needs an `--import` pass before tests run,
`GeometryInstance3D.SHADOW_CASTING_SETTING_ON` is the enum name, and never let a
vehicle mask the player layer.

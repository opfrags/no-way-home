# MAP-78 playable Godot assembly pilot

This adds a separate playable scene, not a new default. It uses the real player and HUD scenes, existing district geometry, the shared coordinate contract and one copy of the registered terrain surface. The world manifest tracks 20 district entries; the pilot mounts five scene layers across **Central Harare, Highlands Park, and Ridgeway**. The other districts, missing full-area connectors, and the AAA art/entrance work are not complete. F7/F8/F9 are **debug transfers**, not evidence of continuous roads between those areas.

## Private validation

On a separate copy/worktree, apply `git apply preview/map78/zone_builder-preview-only.patch` if the optional flat-fragment hook isn't installed yet. Prepare the local, attribution-reviewed Central and Highlands/Ridgeway fixture inputs, then run:

```sh
python3 preview/map78/combine_atlases.py /local/central_atlas.json /local/neighbors.json preview/map78/fixtures
godot --path . res://preview/map78/assembly_world.tscn
godot --headless --path . --fixed-fps 60 res://preview/map78/assembly_world.tscn -- --smoke
```

The patch only exists as a review artifact; this branch doesn't enable it or change the default scene. Without the measured files the preview fails closed; do not insert a generic flat floor. The atlas generator checks the shared source, per-tile hashes, duplicate cells and adjoining vertices. The private Godot 4.3 run verified 49 unique terrain chunks, five mounted district layers, both actual player pawns on terrain in all three start areas, and more than five metres of player movement in each area. This was not full local co-op route acceptance, a finished map, or realistic art approval.

Measured fixture files are not redistributed in this commit. Legacy road layers and building shells still need regrading and gated replacement; no tours, doors, certified public interiors, completed road joins, or phase sign-off are implied. Follow MAP-40/41/42, the whole-map task board and issue #41 when expanding.

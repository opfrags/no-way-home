# MAP-29 | Base terrain coverage and native probe

The 32 m resampled Copernicus GLO-30 DSM covers every sampled vertex in the repo's 22 current OSM extracts: 11,889 road vertices and 46,620 building vertices. Input vertices can repeat between extracts. This is evidence of elevation coverage over current mapped inputs, not a claim of complete built city or surveyed street grade.

The offline seed tool generated 413 one-kilometre terrain chunks covering those source edges, with 637 shared grid edges agreeing bit-for-bit. The isolated Godot 4.3 probe loaded and sampled six separate representative chunks (Central, Highlands Park, Ridgeway, Westgate, Borrowdale, and Mbare), with maximum floor ray error below 0.01 mm against the stored mesh. This is numerical evidence, not survey accuracy. No terrain is mounted in the default game world. No raw grid or licensed source image is included in this commit.

To reproduce with your authorized local terrain source:
1. Run `python tools/map_audit/plan_full_map_relief.py --atlas PATH_TO_LOCAL_ATLAS --repo . --out NEW_OUTPUT_DIRECTORY` (Pillow required).
2. Set `NWH_RELIEF_SEED` to that output and run Godot 4.3 headless with `--path . --script res://tests/tools/map29_atlas_probe.gd` after normal import. The probe does not run or mutate the standard game.

Next: Central opt-in integration with existing road/building sources, joined collision and rollback. The roads, entrance thresholds, source licensing notices and scenery must follow the same datum before runtime deployment. Draft PR #30 cannot merge until the eight real district entrance checks pass; no approved exception.

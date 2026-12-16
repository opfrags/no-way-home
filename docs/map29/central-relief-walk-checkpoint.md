# Central Harare elevation integration checkpoint

Private Godot 4.3 test against integration snapshot a24724df88f543336d85d9132cd04b57a3fa61b2. Main gameplay and PR #30 are unchanged.

| Existing Central section | Flat baseline walk | Trial spawn Y (relative to project datum) | Relief walk | Final foot offset from terrain |
|---|---:|---:|---:|---:|
| CBD Core | 5.771 m | +2.735 m | 5.771 m | <1 mm |
| Central Frontages / First Street | 5.771 m | +8.969 m | 5.770 m | <4 mm |
| Eastgate / Fourth Street | 5.772 m | +2.120 m | 5.771 m | <1 mm |

The test loaded the existing district scenes and shipping player, clipped overlapping flat ground, and walked ~5.77 m from each measured spawn. Native commands exited zero for both variants; headless dummy-renderer warnings remained during teardown. The 21-chunk trial previously cleared four crossings of the former Central internal seam. A separate native preview combined the relief, 38 draped road batches, and nine temporary building shells with corrected roof faces and isolated colliders. Neither test regrades all of the legacy district collision or approves real building entrances.

Keep the terrain switch off in the shipping game. Next: reconcile partial road coverage and legacy collision, prove longer connecting routes in solo and co-op, and clear all eight entrance failures before merging the release. This checkpoint adds no raw terrain datasets, third-party imagery, or private source files.

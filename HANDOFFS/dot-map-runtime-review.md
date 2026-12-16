# Map runtime candidate (draft)

Baseline `0075f95`. These narrow type conversions keep valid numeric OSM lane/level tags and the existing streetlight coordinates. No asset imports, data changes, mapped placements, deletions, or claims on existing map lanes. The release integrator should register a separate validation lane before further cross-zone implementation or merge.

Official Godot 4.3 headless: core test **38 checks, zero failures** before and after. The district suite originally ran **135 checks, 63 failures**; after the patch it ran **163 checks, 8 failures**, because additional districts could run their tests. It is not all green.

Remaining: Belvedere/Warren Park movement; enterable matching in Borrowdale, Eastgate/Fourth Street, Central Harare Frontages, Highlands Park, Mbare, Ridgeway and Westgate. Do not change tests or invent addresses to clear failures.

To retest, import with `godot --headless --path . --import`, then use `godot --headless --fixed-fps 60 --path . res://tests/core_tests.tscn` and `godot --headless --fixed-fps 60 --path . res://tests/zone_smoke_tests.tscn`. The GitHub city stays the base. Compare the real elevation datum, collision and verified entrances before replacing a district.

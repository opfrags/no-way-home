# Map runtime candidate (draft)

Baseline `0075f95`. These narrow type conversions keep valid numeric OSM lane/level tags and the existing streetlight coordinates. No asset imports, data changes, mapped placements, deletions, or claims on existing map lanes. The release integrator should register a separate validation lane before further cross-zone implementation or merge.

Official Godot 4.3 headless: core test **38 checks, zero failures** before and after. The district suite originally ran **135 checks, 63 failures**; after the patch it ran **163 checks, 8 failures**, because additional districts could run their tests. That first result was incomplete: the test called a removed InteriorZone method and aborted 15 entry checks. With the existing `is_loaded()` and `occupants.size()` API, the same assertions now run without GDScript exceptions: **539 checks, 530 pass, 9 fail**. The core suite remains 38/38.

Remaining: Belvedere/Warren Park movement; enterable matching in Borrowdale, Eastgate/Fourth Street, Central Harare Frontages, Highlands Park, Mbare, Ridgeway and Westgate. Do not change tests or invent addresses to clear failures.

To retest, import with `godot --headless --path . --import`, then use `godot --headless --fixed-fps 60 --path . res://tests/core_tests.tscn` and `godot --headless --fixed-fps 60 --path . res://tests/zone_smoke_tests.tscn`. The GitHub city stays the base. Compare the real elevation datum, collision and verified entrances before replacing a district.

## Belvedere street clearance
The default sample on Bulawayo Road was 0.35 m from the Longcheng Plaza footprint, effectively against the capsule radius. The fix picks the nearest mapped road sample with a 3 m clear start area, keeping collision, controls, road geometry and assertions unchanged. Repeat native probe: approximately 6.2 m of grounded walking instead of 0.1 m. Full Godot 4.3 rerun: **531/539** district checks, **38/38** core, no GDScript exceptions; eight remaining failures are all entrance matching. The evidence is not confirmation of actual public entrances or complete layouts.

## Synced branch; fixed cold import
Synced with `main` at `43c9a21`; no merge conflicts and no changes to main. Fresh Godot 4.3 import exposed a duplicate inherited `is_locked` property in `LockedDoorway`. The subclass now supplies its default through initialization, not a conflicting declaration. Regression verifies construction and lock/unlock/relock. **Clean import, 42/42 core checks, 531/539 district checks**. The eight separate real-building entry checks remain a Phase 1 merge gate.

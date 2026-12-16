# MAP-28 | Real entrance evidence and remaining gates

Runtime dependency: draft PR #30. The owner explicitly asked to hold the merge until all eight districts pass. Do not use generic rooms, rename arbitrary buildings, or change acceptance counts. This records source identity work, not new playable entries.

## Highlands Park: exact outline match, no entrance yet

- [OSM way 1454967688, version 1](https://www.openstreetmap.org/way/1454967688): building polygon; 28 distinct vertices. All 28 match row 375 (zero-based) in the pinned GitHub `data/osm/highlands_park.json` when normalized to six decimals; centroid distance 0.00 m. The next-nearest row is >58 m away. The data file SHA-256 is `584e100f0ce41c83aa80f5ed7b71bf6f392ca4be3d1af7c50a459042947f5080`.
- The adjoining [OSM site way 1454967687](https://www.openstreetmap.org/way/1454967687) carries the Highlands Park name. The building ring itself is unnamed and has no entrance nodes; the immediate public OSM extract likewise contains no entrance-tagged point.
- The [developer's ground-floor layout](https://highlandpark.co.zw/wp-content/uploads/2022/01/Highland-Park-Brochure-2022-Web.pdf#page=7) and [built architect photographs](https://www.architecturalplanningstudio.com/projects/highland-park-phase-1-and-2) show the mall court/anchor approach. The plan is not a surveyed threshold in repo coordinates. Preserve the distinct footprint ID, operator evidence and off-map Blender study. Do not turn the mall shell itself into the Pick n Pay door. Next: register the photographed approach to confirmed exterior anchors and prove the same threshold in both modes.

## Blocking district inventory

Counts are raw frozen polygons with matching name strings; they do not represent real entrance counts. The current generator guesses the longest-edge doorway and uses a generic room, so even name matches are not proof.

| District | Declared names with a frozen polygon name match | Remaining evidence |
|---|---:|---|
| Borrowdale | 0/4 | [Sam Levy’s Village operator map](https://www.samlevysvillage.com/map/) is a source lead; pin it to the exact buildings and thresholds. |
| Eastgate/Fourth Street | 0/4 | Roadport name is a lead only. Confirm entrances for separate Eastgate Centre, Eastgate Market and terminal/rank records. |
| Central Frontages | 0/4 | Check the declared facilities individually; a street or open garden is not a building entrance. |
| Central Core | 2/4 | “Miekles” is an alias candidate only. [Hyatt’s public entrance/accessibility information](https://www.hyatt.com/hyatt-regency/en-US/hrerh-hyatt-regency-harare-the-meikles/hotel-info) establishes the venue and public access, not a registered game threshold. |
| Highlands Park | 0/4 | Mall outline matched above; no verified in-world entry yet. |
| Mbare | 0/4 | [Official redevelopment record](https://mlg.gov.zw/?case-study=mbare-traders-market-construction): distinguish rebuilt market from any temporary site before matching. |
| Ridgeway | 0/4 | One named building in the dataset, none configured. Several speculative names need source verification; do not map private residences or guess interiors. |
| Westgate | 0/4 | Source contains no named building polygons; match mall and each approved public entry independently. |

All eight still fail. Leave acceptance tests unchanged and do not merge this evidence checkpoint as a gameplay fix.

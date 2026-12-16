# MAP-29 | Local terrain alignment checkpoint
GitHub is the canonical world; this proof does not replace any district. PR #30 stays in draft until the eight entrance checks pass.

## What lines up
- Converted the local atlas (longitude 31.053, latitude -17.825) to GitHub's map origin and axis convention. For local metres: X = 0.9999764267 × local X + 84.7789499; Z = 0.9993131496 × local Z - 464.4108. Both independently recorded Ridgeway world corners round-trip.
- Against same-name GitHub road polylines, Central Harare **294/294**, Highlands Park **88/95**, and Ridgeway **211/211** samples are within 2 m after the transform. These are sampled centreline points, not surveyed roads, and same-name matching is a diagnostic rather than a legal/geographic identity claim.
- All seven deviations are one Highlands Park ED Mnangagwa Road source way (OSM `213160461`); same-name residuals 10.8–421.1 m and several points have no nearby GitHub geometry. Investigate the differing extracts/spans using versioned OSM before replacing anything on that segment. Do not distort the terrain to hide coverage differences.
- The Highland–Ridgeway edge agrees at all 18 unique border vertices, with less than 0.001 mm vertical difference. This proves the original source seam only, not integration into GitHub or its road collision.

## Next gate
Preserve Y as elevation minus 1481.5 m (EGM2008), rather than adding terrain above the flat GitHub ground. A separate candidate must drape roads to the terrain and position buildings, spawn points, and door thresholds on the same datum; don't leave a competing flat collider. Check boundary transitions, bridge/underpass exclusions and both solo/co-op in Godot before runtime adoption. Central is the cleanest first candidate. Preserve all larger GitHub districts.

The [Copernicus WorldDEM-30 license](https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf) and [OpenStreetMap attribution requirements](https://www.openstreetmap.org/copyright) apply before sharing modified terrain or map data. This branch contains an audit and summary only, not the raw source grids, published reference imagery or character files.

Run the audit with `python tools/map_audit/compare_terrain_registration.py --dot-project PATH_TO_TERRAIN_SOURCE --github-project . --output registration.json`. It does not modify either project.

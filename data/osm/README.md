# Harare geodata — attribution and schema

These files are derived from **OpenStreetMap** and are licensed under the
**Open Database License (ODbL 1.0)**.

> Map data (c) OpenStreetMap contributors, ODbL 1.0 — https://www.openstreetmap.org/copyright

Any shipped build must keep this credit visible (credits screen / about box).
The data is factual geography (street centrelines and building footprints), not
a third-party 3D asset pack, so it is outside the asset approval gate in
`AGENTS.md`; all visible geometry is generated from engine primitives.

Fetched 2026-12-15 via the Overpass API, one file per Phase 1 district.

```json
{
  "zone": "cbd_core",
  "origin": [-17.8292, 31.0522],
  "bbox": [south, north, west, east],
  "roads":     [{"name": "Samora Machel Avenue", "kind": "primary", "lanes": "3",
                 "pts": [[lat, lon], ...]}],
  "buildings": [{"name": "Eastgate Centre", "kind": "retail", "levels": "5",
                 "pts": [[lat, lon], ...]}]
}
```

`scripts/map/harare_geo.gd` projects every point into world metres; no file may
be re-projected or re-centred by hand.

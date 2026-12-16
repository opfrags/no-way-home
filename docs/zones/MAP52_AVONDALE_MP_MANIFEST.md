# MAP-52 Zone Manifest — Avondale / Mount Pleasant / Alexandra Park

- **Task ID:** `MAP-52`
- **Owner / Agent:** `gemini-avondale`
- **Branch:** `agent/gemini-avondale/MAP-52` (branched from `origin/main` @ `1b2d3ebe2fdf7b4a88041853978802386a708c6b`)
- **Date (UTC):** `2026-12-16`
- **World Contract:** `1 unit = 1 m`, `+X east`, `-Z north`, `+Y up`, ground `y = 0.0`, shared Harare origin `(-17.8292, 31.0522)` via `HarareGeo.to_world(lat, lon)`.

## 1. Real OpenStreetMap Provenance & Coverage (Stub Replaced)

The prior synthetic stub (`7` roads, `7` buildings, no provenance) has been replaced in full with live, bbox-clipped OpenStreetMap data:

| Field | Value |
|---|---|
| Data file | `data/osm/avondale_mount_pleasant.json` (`608.1 KB`) |
| Source endpoint | `https://api.openstreetmap.org/api/0.6/map.json` (4 contiguous sub-tiles merged & deduplicated by `osm_id`) |
| License | Open Data Commons Open Database License (ODbL) v1.0 — © OpenStreetMap contributors |
| Fetch timestamp (UTC) | `2026-12-16` (`fetched_utc` embedded in JSON) |
| Declared & clipped bbox | `[-17.8080, -17.7780, 31.0300, 31.0560]` (`south, north, west, east`) |
| Zone center (`ZoneRoot`) | `(-17.7930, 31.0430)` |
| Clipped road segments | **584** (`122` unique named streets, Liang-Barsky clipped to bbox — zero geometry bleed) |
| Clipped building footprints | **2,049** (`72` named buildings with persisted `osm_id`) |
| Parks & green spaces | **23** (`5` named including `way/25820639` Belgravia Sports Club, `way/289318320` Tennis Courts, `way/289315153`/`289318244`/`404022568` Soccer Fields) |
| Streaming cells built (`200 m`) | **227** (`ZoneBuilder.build_into`, `visibility_range_end = 900 m`) |

### Coverage Sub-Districts Verified Inside Bbox
- **Avondale & Avondale Shopping Centre** (`-17.802, 31.036`): King George Rd, Cork Rd, `7 Arts` (`way/444418757`), `Cafe Nush` (`way/444418787`), `Mugg & Bean` (`way/444418799`), `Nando's` (`way/444418792`), `Reps Theatre` (`way/25446865`), `AvondaleClockPavilion` hero GLB.
- **Mount Pleasant & University of Zimbabwe** (`-17.784, 31.053`): Churchill Ave, Quorn Ave, Mount Pleasant Dr, `The Great Hall` (`way/297130203`), `Student's Union Building` (`way/297132055`), `Beit Hall` (`way/297132057`), `UZ Arts Building` (`way/297130971`), `UZ Commerce Building` (`way/297130382`), `Faculty of Engineering` (`way/297776742`), `UZGreatHall` hero GLB.
- **Alexandra Park & Belgravia** (`-17.795, 31.055`): Sam Nujoma St (2nd St. Extension), Churchill Ave, Belgravia Sports Club (`way/25820639`), leafy residential grid, Alexandra Park green verge & benches.

## 2. Hero Landmarks & ACES-Calibrated Street Dressing

Implemented in `scenes/zones/avondale_mount_pleasant/avondale_mount_pleasant_dressing.gd` (replacing superseded `avondale_dressing.gd`), anchored in ZoneRoot-local coordinates (`HarareGeo.to_world(lat, lon) - HarareGeo.to_world(-17.7930, 31.0430)`):

| Asset / Group | Location (`lat, lon`) | Grounding & Collision | Visual Notes |
|---|---|---|---|
| `AvondaleClockPavilion` (`avondale_clock_pavilion.glb`) | `(-17.80209, 31.03754)` | Two-step granite + ACES travertine plinth (`36 × 32 m`), GLB seated at `y = 0.20` (`min.y = -0.20`), Layer-1 `BoxShape3D` (`32.4 × 23.4 × 28.4 m`) | Pure-core rebuilt GLB (14 PBR materials, 42 embedded textures), ≥2.5 m clearance from OSM buildings |
| `UZGreatHall` (`uz_great_hall.glb`) | `(-17.78022, 31.05413)` | Two-step granite + ACES travertine plinth (`55 × 59 m`), GLB seated at `y = 0.20`, Layer-1 `BoxShape3D` (`50.2 × 20.7 × 54.8 m`) | Pure-core rebuilt GLB (16 PBR materials, 48 embedded textures), ≥2.8 m clearance from OSM buildings |
| Organic Jacaranda Avenues (`22` trees) | King George Rd, Sam Nujoma St, Churchill Ave, Alexandra Park, UZ campus | Grounded granite tree pits (`y = 0.0`) | Tapered 12-seg trunks + 3 diverging boughs + 8 overlapping smooth ellipsoid canopy clusters (3 ACES tones); **zero faceted cylinder trees** |
| Avondale Market Pergolas (`3`) & Civic Benches (`4`) | Avondale forecourt, Alexandra Park, UZ verge | Grounded granite pads (`y = 0.0`) | Steel posts, timber beams/counters, pitched canvas canopies; **zero static toy vehicles** |
| Streetlights (`17` poles + `OmniLight3D`) | Major avenues & all 3 seam approaches | Grounded granite bases (`y = 0.0`), registered in `"harare_streetlights"` | Warm ACES emissive luminaires & `20 m` dusk pools |

## 3. Public Enterable Buildings (`enterable_names`)

Wired in `scenes/zones/avondale_mount_pleasant/avondale_mount_pleasant.tscn` and verified two-way in Godot 4.3 headless smoke tests (`generic_shop_interior.tscn` until bespoke public interiors land):

1. `7 Arts` (`way/444418757`) — Avondale Shopping Centre
2. `Cafe Nush` (`way/444418787`) — Avondale Shopping Centre
3. `Reps Theatre` (`way/25446865`) — Belgravia / Avondale
4. `The Great Hall` (`way/297130203`) — University of Zimbabwe
5. `Student's Union Building` (`way/297132055`) — University of Zimbabwe

## 4. Seam Coordination Ledger (CBD Fringe, Marlborough `MAP-61`, Vainona `MAP-64`)

All road polylines are clipped strictly to `[-17.808, -17.778, 31.030, 31.056]` so zero geometry bleeds across seams. Boundary crossings documented for `MAP-40` / `MAP-42` handoff:

| Seam Edge | Neighbor Zone / Task | Real OSM Crossings (Clipped to Boundary) | Coordination Note |
|---|---|---|---|
| **South** (`lat = -17.8080`) | **CBD Fringe** / Eastlea-Milton Park (`MAP-56`) | `Sam Nujoma Street (2nd St. Extension)` (`way/1532811746`, `lon 31.04573`), `Leopold Takawira Avenue` (`way/25511987`, `lon 31.04027`), `Cork Road` (`way/25279945`, `lon 31.03620`), `Prince Edward Street` (`way/25302087`, `lon 31.03463`), `Mazowe Street` (`way/25279908`, `lon 31.04384`), `Fifth Street` (`way/25446755`, `lon 31.05138`) | Existing `eastlea_milton_park.json` stub overlaps `[-17.808, -17.802]`; `MAP-40`/`MAP-42` to carve shared cells cleanly when `MAP-56` replaces its stub. |
| **West** (`lon = 31.0300`) | **Marlborough / Mabelreign** (`MAP-61`) | `Nemakonde Way` (`way/25618908`, `lat -17.78145`), `Broadlands Road` (`way/25512038`, `lat -17.78024`), `Monmouth Road` (`way/25820606`, `lat -17.78396`), `Cambridge Road` (`way/25446683`, `lat -17.78642`), `Aberdeen Road West` (`way/25618783`, `lat -17.79109`), `Ridge Road` (`way/25512014`, `lat -17.79691`), `Bedford Road` (`way/25302057`, `lat -17.79923`), `Sydney Malunga Road` (`way/25302061`, `lat -17.80266`) | `MAP-61` stub currently extends to `lon 31.032`; coordinate `31.030` western seam cut in `MAP-40`/`MAP-61`. |
| **North** (`lat = -17.7780`) | **Vainona / Pomona / Groombridge** (`MAP-64`) | `Quorn Avenue` (`way/25446701`, `lon 31.05020`), `Pendennis Road` (`way/25279923`, `lon 31.05591`), `Epping Road` (`way/25446860`, `lon 31.05184`), `Saint Kilda Road` (`way/25512000`, `lon 31.05307`), `Tudeley Road` (`way/25618695`, `lon 31.04731`), `Charles Dauramanzi Road` (`way/370598736`, `lon 31.04416`), `Solomon Mutsvairo Road` (`way/1532811712`, `lon 31.03769`), `Woodholme Road` (`way/217679686`, `lon 31.03571`) | `MAP-64` stub starts at `lat -17.775`; `[-17.778, -17.775]` 330 m strip to be assigned by `MAP-40` cell ledger. |
| **East** (`lon = 31.0560`) | **Gunhill / Highlands Fringe** (`MAP-75`) | `Mount Pleasant Drive` (`way/25446725`, `lat -17.78001`), `Churchill Avenue` (`way/25446805`, `lat -17.78992`), `Clairwood Road` (`way/26305715`, `lat -17.79147`), `Shannon Road` (`way/26305716`, `lat -17.79329`) | Clean `31.056` east edge ready for `MAP-75` Gunhill intake. |

## 5. Mandatory Author-Side Look-Alike Review (Godot 4.3 Native Render)

- **Render Engine:** Godot `4.3.stable.official.77dcf97d8`, `--rendering-driver opengl3` under `xvfb-run`, ACES Filmic tonemapper (`TONE_MAPPER_ACES`).
- **Composite Frame:** `/tmp/out_map52/avondale_mp_godot43_review.png` (`1920 × 1080`, 4 panels: Avondale Clock Pavilion daylight eye-level `y = 1.75 m`, UZ Great Hall daylight eye-level `y = 1.75 m`, Avondale Clock Pavilion dusk low-light with `"harare_streetlights"`, and elevated real-OSM district overview).
- **Review Refinements Performed Before Final Capture:**
  1. Lowered travertine plinth albedo (`0.58, 0.53, 0.45` → `0.44, 0.40, 0.34`) to eliminate noon ACES specular/albedo clipping.
  2. Shifted UZ forecourt streetlight off the front colonnade sightline (`-17.78052, 31.05388` → `-17.78062, 31.05372`).
  3. Removed flat purple petal ground disc under Jacaranda tree pits so tree bases sit cleanly on architectural granite curbing.
- **Verdicts:**
  - **Real OSM Road / Footprint Topology & Seam Clipping:** **PASS**
  - **Hero GLB Landmarks (`AvondaleClockPavilion`, `UZGreatHall`), Plinth Grounding, Organic Jacarandas & Dusk Streetlights:** **PASS**
  - **Non-Hero OSM Block Façades & Bespoke Public Interiors:** **HOLD** — surrounding non-hero OSM buildings remain `ZoneBuilder` gray extrusions and the 5 verified doorways use `generic_shop_interior.tscn` until district-wide façade/interior and `MAP-40`/`MAP-42` elevation passes land.

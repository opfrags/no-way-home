# No Way Home — Harare Visual & Architectural Reference Standard

Shared realism guide for all Phase 1 map agents (`MAP-01` through `MAP-11`) so every district blends seamlessly into one authentic Harare, Zimbabwe world.

## 1. World Scale & Coordinate Standard
- **1 Godot unit = 1 meter.**
- **Story/Floor Height:** Standard Harare commercial ground floor = `3.8–4.5 m`; upper office floors = `3.2–3.5 m`; residential single-story = `2.8–3.0 m`; standard doorway = `2.1 m H x 0.95 m W` (double mall/shop doors = `2.4 m H x 2.0 m W`).
- **Road Widths:**
  - Major CBD avenues (Samora Machel, Julius Nyerere, Jason Moyo): `3.5 m` per lane + median/parking strips.
  - Suburban arterials (Enterprise Rd / Ridgeway / Borrowdale): `3.25 m` per lane with grass verges and open concrete/earth stormwater drains.
  - High-density lanes (Mbare): tighter `2.8–3.0 m` lanes with active pedestrian shoulders and vendor stalls.

## 2. District Visual Palettes
| District | Key Architectural Cues | Ground / Foliage & Props |
| --- | --- | --- |
| **Central Harare CBD** | Sun-bleached concrete, terracotta/brick passive-cooling louvers (Eastgate), stone masonry (Cathedral), glass-curtain towers (Reserve Bank, Old Mutual), ground-floor arcades | Paved brick/concrete sidewalks, faded white/yellow zebra crossings, blue-and-white street signs, jacaranda-lined avenues |
| **Highlands Park & Ridgeway** | Modern retail canopies, glass storefronts (Pick n Pay, Cafe Nush, Design Quarter), paved open courtyards; Ridgeway precast concrete durawalls (`2.0–2.4 m`), razor/electric wire tops, steel sliding gates | Red-ochre Harare highveld soil on verges, trimmed hedges, msasa & jacaranda trees, security guard booths |
| **Mbare** | Dense concrete-block flats, corrugated iron/asbestos roofing, bustling open-air Mbare Musika stalls, covered kombi/bus terminus bays | Worn tarmac, compacted red-earth shoulders, market tarps, hand-painted signage |
| **Westgate & Borrowdale** | Low-rise shopping mall courtyards (Westgate, Sam Levy's Village), red-tile/slate roofs, wide paved parking lots, manicured hedges | Wide tarred avenues, stone entrance walls, bougainvillea & palm accents |

## 3. Lighting & Performance Targets
- **Atmosphere:** Use `scenes/world/environment/harare_world_environment.tscn` (Harare latitude `-17.8292°`, ACES Filmic tonemapping, SDFGI, crisp highveld haze).
- **Optimization:** Add `OccluderInstance3D` inside large CBD and mall structures, enable automatic LODs on imported `.glb` meshes, and register each completed district in `HarareZoneStreamer` (`scripts/world/environment/harare_zone_streamer.gd`).

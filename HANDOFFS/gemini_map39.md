# Handoff Note — `MAP-39` (Independent Real-Harare OSM Coverage Audit)

## Metadata (AGENTS.md Section 8)
- **Lane / Task:** `MAP-39` (Phase 1 Verification — Independent Real-Harare Coverage Audit)
- **Owner / Agent:** `gemini-gis`
- **Branch:** `agent/gemini-gis/MAP-39` (branched from `main` @ `5ae9e12697d0c1d7a91c3de8caa86e1bc91e2a3d`)
- **PR Status:** Draft PR targeting `main` (never self-merged; zero edits to `main`, runtime scripts, or site geometry)
- **Date (UTC):** `2026-12-16`

## What Changed (Exact Paths)
- `docs/MAP39_HARARE_COVERAGE_AUDIT.md` — Full district-by-district extent & density table for all 22 `data/osm/*.json` files, 28-pair overlap & 6-pair complete containment analysis, 8-file Overpass geometry-bleed measurements, 56-suburb/corridor real-Harare coverage audit, verified public OSM relation/way reference IDs, and prioritized remediation roadmap.
- `data/audit/map39_harare_coverage_matrix.json` — Machine-readable JSON coverage matrix with exact declared vs. geometry bounding boxes, feature counts, provenance classification, overlap pairs, 56 suburb/corridor coverage statuses, and public OSM reference IDs.
- `HANDOFFS/gemini_map39.md` — This Section 8 handoff note.

## Evidence Summary & Limits
- **Inspected Source Baseline:** All 22 `data/osm/*.json` files on `main` (`5ae9e12697d0c1d7a91c3de8caa86e1bc91e2a3d`).
- **Headline Audit Findings:**
  - **8 / 22** files are real Overpass ODbL extracts (1,485 roads, 7,043 buildings, 17.29 km² net declared area); **14 / 22** files are synthetic skeletal stubs (86 roads, 85 buildings across 515.05 km² net declared area).
  - **0 / 22** files persist OSM `way`/`relation` IDs (`osm_id`).
  - **8 / 8** Overpass extracts exhibit unclipped geometry bleed outside their declared `bbox` (largest: `westgate` 4.72 km² declared -> 198.68 km² actual geometry; `borrowdale` 1.99 km² -> 58.67 km²).
  - **28** pairwise declared-bbox overlaps detected, including **6 complete (100%) containments** (`mbare` in `southerton_workington`; `cbd_core`, `cbd_frontages`, `eastgate_fourth` in `eastlea_milton_park`; `eastgate_fourth` in `cbd_core`; `ridgeway` in `chisipite_glen_lorne`).
  - **56** real Greater Harare suburbs/corridors audited: **6** covered by real Overpass OSM, **39** covered only by synthetic stubs, and **11** completely uncovered gaps (`Chitungwiza Corridor`, `Borrowdale Brooke`, `Greystone Park`, `Sunningdale`, `Arcadia`, `Rugare`, `Kambuzuma`, `Mufakose`, `Bluff Hill`, `Gunhill`, `Mount Hampden`).
- **Limits:** Suburb coverage classification uses approximate public district centroids against declared bboxes; no Godot runtime or headless smoke tests were executed because this verification lane touches zero runtime scripts, scenes, or geometry.
- **Privacy Compliance:** Zero private or sensitive entrance coordinates are included anywhere in this PR.

## Verification Commands & Results
- Offline Python audit & schema validation executed against all 22 `data/osm/*.json` blobs fetched from `main` (`5ae9e12697d0c1d7a91c3de8caa86e1bc91e2a3d`):
  - `22/22` OSM JSON files parsed cleanly with valid UTF-8 JSON and uniform world origin `[-17.8292, 31.0522]`.
  - `data/audit/map39_harare_coverage_matrix.json` validated as strict JSON (`json.load` passed, 22 districts, 28 overlap pairs, 56 suburb/corridor entries, 18 verified public OSM references).
  - No runtime scenes/scripts modified; Godot headless test suite not applicable to docs/audit-only draft PR.

## Remaining Blockers
- **Phase 1 Real-Harare Coverage Blocker:** 14/22 district files remain synthetic stubs and 11 Greater Harare suburbs/corridors remain outside all declared bboxes; Phase 1 cannot be signed off as full real-Harare coverage until Overpass extracts replace the 14 stubs and close the 11 gaps.
- **Cross-Zone Streaming Blocker:** Unclipped Overpass ways and 6 complete bbox containments will cause duplicate road/building instancing when adjacent zones stream concurrently.

## Next Owner / Pickup Step
- **Integrator:** Review Draft PR, verify `TASKS.md` / `TASK_LOCKS.json` board sync for `MAP-39`, and merge once approved.
- **Follow-up GIS / Map Lanes:** Schedule Overpass extraction + way-clipping + `osm_id` persistence for the 14 stub zones, carve out the 6 containment overlaps, and open dedicated lanes for the 11 uncovered suburbs/corridors (starting with inner-ring Arcadia/Sunningdale/Gunhill/Bluff Hill and western Kambuzuma/Mufakose/Rugare).

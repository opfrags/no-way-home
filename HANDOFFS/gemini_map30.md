# Handoff — `MAP-30` (Gemini Worker)

- **Lane:** `MAP-30` (`Review local art against current GitHub assets`)
- **Branch:** `agent/gemini/MAP-30`
- **Baseline `main`:** `a1dafcf97be4105970c31ecba05f4e88647f9d3c`
- **Updated (UTC):** `2026-12-16T07:51:23Z`

## What Changed
- `docs/MAP30_ART_REVIEW_AND_PLACEMENT_AUDIT.md` — Full 44-site comparison table (`main` baseline vs. local 1:1 walkable PBR candidates), rights/provenance clearance, texture-size optimization gate, 6 manifest path mismatches, and hold-out list for 11 unmatched Phase 2/3 `.glb` files.
- `data/art/map30_asset_comparison.json` — Machine-readable audit dataset for all 44 mapped sites and 11 held-out Phase 2/3 assets.
- `tools/verify_map30_placements.py` — Zero-dependency Python validator checking glTF 2.0 headers for all 44 mapped sites and flagging broken `res://assets/blender/...` paths in `harare_full_map_manifest.gd`.

## Evidence & Limits
- All 44 local landmark candidates were verified on disk (valid glTF 2.0 headers, 10,118–66,474 tris each, 30–87 embedded PBR textures, 1:1 meter dimensions) and visually previewed across 6 Z-buffered exterior + cutaway interior contact sheets.
- **Limit / Blocker before binary replacement:** Local candidates average 11.1 MB each due to embedded uncompressed PNG maps. No `.glb` binaries were overwritten in this PR pending texture-footprint optimization (`< 2.5 MB` target) and explicit owner approval per `AGENTS.md` Section 4 & Section 8.

## Test Commands
- `python3 tools/verify_map30_placements.py`

## Next Pickup Step
- Integrator (`toji`) / Owner: review `docs/MAP30_ART_REVIEW_AND_PLACEMENT_AUDIT.md` and approve the priority district batch (e.g., Central Harare CBD + Highlands Park) for texture-optimized `.glb` replacement once `MAP-28` clears the 8 entrance failures.

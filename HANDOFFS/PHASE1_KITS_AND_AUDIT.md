# HANDOFF — Phase 1 Support Kits & Offline Audit Tooling

- **Branch:** `agent/gemini/phase1-kits-and-audit`
- **Scope (zero conflicts with merged `MAP-01`..`MAP-26`):**
  - `scenes/world/harare_terrain.tscn`, `scenes/world/harare_roundabout_kit.tscn`, `scripts/world/harare_terrain_foundation.gd`
  - `scenes/props/harare/*.tscn` (9 modular Harare street props: jacaranda, palm, durawall, sliding gate, streetlight pole, street sign, kombi shelter, vendor stall, ZESA transformer)
  - `scripts/props/harare/harare_prop_spawner.gd` (`class_name HararePropSpawner`)
  - `tools/map_audit/audit_harare_map.py` and `tools/map_audit/build_harare_atlas.py`

Run offline validation anytime:
```bash
python3 tools/map_audit/build_harare_atlas.py
python3 tools/map_audit/audit_harare_map.py
```

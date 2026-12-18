# SYS-03 — 4-Tier Shadow Heat AI Director (live V13 build)

**Owner:** hermes-agent · **Branch:** `agent/hermes/SYS-03` · **Status:** delivered, tests green (mounted in live V13 loader)

## Files
- `scripts/systems/shadow_heat_director.gd` — `class_name ShadowHeatDirector` (extends `Node`)
- `scripts/systems/zesa_grid_controller.gd` — added `get_registered_districts()` + `trigger_citywide_blackout(duration, reason)` for Tier 4
- `scripts/v5/v5_cbd_showcase_loader.gd` — step 31 `_setup_sys03_shadow_heat_director()`, `get_shadow_heat_node()`, summary key `sys03_shadow_heat`
- `tests/test_shadow_heat.gd` — unit suite (26 checks)
- `tests/test_sys03_live_scene.gd` — live V13 scene smoke test (18 checks)

## Tiers (never a siren-chasing GTA pursuit)
| Tier | Name | Trigger | Effect / API |
| :--- | :--- | :--- | :--- |
| 0 | CLEAR | heat < 15 | `get_tier_name() == "CLEAR"` |
| 1 | STATIC_SPOTTERS | heat ≥ 15 | 4 lookouts at CBD corners (Joina, RBZ, Eastgate, Africa Unity Sq) report sightings within 28 m (`report_spotter_sighting`), never chase |
| 2 | SILENT_ZRP_BOXIN | heat ≥ 40 | `boxin_requested(center, 120 m)` around last known position; `is_boxin_active()`; no lights/sirens |
| 3 | VIPERS_SWEEP | heat ≥ 65 | `sweep_dispatched("viper_sweep_01", target)`; `is_air_gap_required()`; RF trace active unless `set_air_gap_mode(true)` |
| 4 | CITYWIDE_BLACKOUT | heat ≥ 90 | `citywide_blackout_requested(120 s)` → `ZesaGridController.trigger_citywide_blackout(...)` (feeder off, 12 s genset blind spot, 90 s extended if diesel contaminated) |

Heat (0..100): `add_heat(amount, reason)` / `report_noise(pos, loudness)` / `report_spotter_sighting(id, pos)`; decays `decay_per_second` (1.5/s) only while `set_player_seen(false)`.
Escalation requires qualifying heat sustained for `escalation_delay_s` (2.5 s) → one tier per step, never skips. De-escalation requires heat below `threshold − 6` for `deescalation_delay_s` (4 s).
Signals: `heat_changed`, `tier_changed`, `spotter_sighting`, `boxin_requested`, `sweep_dispatched`, `citywide_blackout_requested`, `air_gap_required`.
Live scene debug keys: **B** +30 heat, **Y** clear heat.

## Verify
```
godot --headless --path . --script res://tests/test_shadow_heat.gd          # SYS03_SHADOW_HEAT_TEST_OK
godot --headless --path . --script res://tests/test_sys03_live_scene.gd     # SYS03_LIVE_SCENE_OK
```

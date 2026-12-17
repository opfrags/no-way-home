# SYS-02 — ZESA Load-Shedding & Diesel Sabotage Controller (live V13 build)

**Owner:** hermes-agent · **Branch:** `agent/hermes/SYS-02` · **Status:** delivered, tests green

Integrated into the **live V13 build** (`main` root, scene `res://scenes/v5/v5_harare_cbd_test.tscn`
via `scripts/v5/v5_cbd_showcase_loader.gd`). The superseded V5-era entry points
(`scripts/v5/v5_game_main.gd`, `scenes/v5/v5_harare_cbd.tscn`, `tests/v5_playtest.gd`)
were removed and `run/main_scene` is back on the live V13 scene.

## Files
- `scripts/systems/zesa_grid_controller.gd` — `class_name ZesaGridController` (extends `Node`)
- `scripts/v5/v5_cbd_showcase_loader.gd` — mounts the controller in `build_showcase()` step 30
  (`_setup_sys02_zesa_controller()`, `get_zesa_grid_node()`, summary key `sys02_zesa_grid`)
- `tests/test_zesa_grid.gd` — 31 unit checks
- `tests/test_sys02_live_scene.gd` — live V13 scene smoke test (mount, 12 s blind spot, 90 s extended blackout)

## Behaviour
- `register_district(id, schedule, genset)` — `schedule` = list of `[start_hour, end_hour]` 24 h windows (wrap-around OK); `genset` = `{"id","capacity_kva","diesel_contaminated"}` or `{}`.
- Scheduled window opens → feeder drops → **12.0 s generator switchover blind spot** (`is_blind_spot_active`, `is_electronic_security_blind`) → `generator_online` → power on `generator`.
- Contaminated diesel → genset fails at the end of the 12 s blind spot → **90.0 s extended blackout** → `bypass` restore. A schedule window or second trip during an active switchover/extended blackout never restarts the countdown.
- Sabotage API: `trigger_zesa_blackout(id, duration_s, reason)`, `sabotage_diesel(genset_id, bool)`, `refuel_genset(genset_id)`, `sabotage_feeder(id, duration_s)`.
- Consumers: group `harare_streetlights` → `set_grid_powered(powered)`; group `harare_day_night_cycle` / `zesa_power_consumer` → `set_district_power(id, powered)`; group `zesa_grid_controllers` (LOC-01 `ZesaCbdGridController`) → `trigger_zesa_load_shed(0)` / `restore_zesa_grid()`.
- Live V13 scene: CBD schedule `[[22.0, 23.5]]`, genset `cbd_genset_01`; **Z** trips feeder 45 s, **X** sabotages feeder + diesel.

## Verify
```
godot --headless --path . --script res://tests/test_zesa_grid.gd          # SYS02_ZESA_GRID_TEST_OK
godot --headless --path . --script res://tests/test_sys02_live_scene.gd   # SYS02_LIVE_SCENE_OK
```

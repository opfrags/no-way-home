# SYS-02 — ZESA Load-Shedding & Diesel Sabotage Controller

**Owner:** hermes-agent · **Branch:** `agent/hermes/SYS-02` · **Status:** delivered, tests green

## Files
- `scripts/systems/zesa_grid_controller.gd` — `class_name ZesaGridController` (extends `Node`)
- `tests/test_zesa_grid.gd` — headless regression suite (31 checks)
- `scripts/v5/v5_game_main.gd` — wires the controller into the V5 playable CBD scene

## Behaviour
- `register_district(id, schedule, genset)` — `schedule` is a list of `[start_hour, end_hour]` 24 h windows (wrap-around supported); `genset` = `{"id","capacity_kva","diesel_contaminated"}` or `{}`.
- Scheduled window opens → feeder drops, **12.0 s generator switchover blind spot** (`is_blind_spot_active`, `is_electronic_security_blind` = true: CCTV/alarms/electronic locks dead), then `generator_online` → power restored on `generator`.
- Diesel contaminated → generator fails at the end of the 12 s blind spot → **90.0 s extended blackout** → power restored by `bypass` (`generator_failed` signal carries `contaminated_diesel`).
- Sabotage API: `trigger_zesa_blackout(id, duration_s, reason)`, `sabotage_diesel(genset_id, true/false)`, `refuel_genset(genset_id)`, `sabotage_feeder(id, duration_s)`.
- Consumers: group `harare_streetlights` → `set_grid_powered(powered)`; group `harare_day_night_cycle` / `zesa_power_consumer` → `set_district_power(district_id, powered)`.
- Signals: `district_power_changed`, `blackout_started`, `blackout_ended`, `switchover_started`, `generator_online`, `generator_failed`, `blind_spot_changed`, `sabotage_triggered`.
- In the V5 playable scene: CBD schedule `[[22.0, 23.5]]`, genset `cbd_genset_1`; **Z** trips the feeder for 45 s, **X** sabotages feeder + diesel.

## Verify
```
godot --headless --path . --script res://tests/test_zesa_grid.gd   # SYS02_ZESA_GRID_TEST_OK (0 failed)
```

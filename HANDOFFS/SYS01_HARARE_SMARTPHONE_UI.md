# SYS-01 — In-Game Harare Smartphone UI

**Date:** 2026-12-18 · **Engine:** Godot 4.3 Forward+ (strict-typed GDScript) · **Setting:** 100% Harare, Zimbabwe · **Status:** staged, headless tests green (49/49 PASS)

## Staged Files
All deliverables are staged under `batch3_staged/SYS-01/` mirroring `opfrags/no-way-home` repo paths:
- `scripts/ui/harare_smartphone_controller.gd` — `class_name HarareSmartphoneController` (`extends CanvasLayer`)
- `scripts/ui/zimtok_feed_controller.gd` — `class_name ZimTokFeedController` (`extends Node`)
- `scenes/ui/harare_smartphone_ui.tscn` — `CanvasLayer` / `Control` dark-bezel smartphone UI + IMEI Radar overlay + `ZimTokFeed` child node
- `data/ui/sys01_smartphone_apps.json` — Harare carrier & spare SIM pool, physical USD bill denominations, Flat 3B rent tracker, phone repair jobs, mission dialogue threads, 3 Harare cell towers (Joina City, RBZ Tower, Harare Kopje), and ZESA Harare feeder metadata
- `data/ui/sys01_zimtok_skits.json` — Authentic Harare ambient skits + reactive skits for completed missions, ZESA load-shedding, diesel sabotage, Viper's Sweep, and citywide blackouts (zero Gweru references)
- `tests/test_sys01_harare_smartphone.gd` — 49-check Godot 4.3 headless regression suite integrating live `ZesaGridController` and `ShadowHeatDirector`
- `HANDOFFS/SYS01_HARARE_SMARTPHONE_UI.md` — this handoff summary

## Features & Signal Integrations
1. **Physical USD Cash Ledger**: Tracks exact physical USD denominations (`$100/$50/$20/$10/$5/$2/$1`), Flat 3B (Baines Ave) rent due/paid (`pay_rent`), and phone repair bench jobs (`log_repair_job`, `complete_repair_job`). Signals: `cash_ledger_changed`, `rent_paid`, `repair_job_completed`. Optional binding to `HarareEconomyManager` via `bind_economy_manager()`.
2. **Air-Gap Mode Toggle (SYS-03 Integration)**: `set_air_gap_mode(enabled)` / `toggle_air_gap_mode()` kills GPS & minimap (`gps_state_changed`, `minimap_visibility_requested`), blocks outgoing calls/SMS/radar pings, switches ZimTok to offline cache, and calls `set_air_gap_mode(enabled)` on bound `shadow_heat_director` nodes to break Viper's Sweep RF trace (`rf_trace_active == false`).
3. **IMEI Ping Radar**: Three-tower Harare triangulation minigame/overlay (`start_imei_ping`, `sample_tower_bearing`) using Joina City Rooftop Mast, RBZ Tower Repeater, and Harare Kopje Hill Sector. Emits `imei_ping_updated` and `imei_target_locked`; blocked during Air-Gap Mode; spikes RF signature (`rf_signature_spiked`) and adds trace heat if used during Viper's Sweep.
4. **Burner SIM Swap**: `swap_burner_sim()` rotates active SIM/MSISDN/IMEI from the Harare spare pool (Econet 4G, NetOne LTE, Telecel Edge), resets `rf_signature_exposure` to `0.0`, drops `cell_tower_locked` (`cell_tower_lock_dropped`), emits `burner_sim_swapped`, and applies `-12.0` heat relief to `shadow_heat_director`.
5. **Calls & Texts Inbox**: Threaded crew & mission dialogue inbox (`Tariro`, `Gary`, `Cousin Tinashe`, `Mbare Fence`, `Baba Chipo`) with unread tracking, `receive_message`, `reply_to_thread` (`dialogue_choice_selected`), `start_call` (`call_started`), and `end_call` (`call_ended`).
6. **ZESA Schedule App (SYS-02 Integration)**: Auto-discovers nodes in both `zesa_grid_controllers` and `zesa_grid_controller` (plus `bind_zesa_controller()`), joins `zesa_power_consumer`, and listens to `district_power_changed`, `blackout_started`, `blackout_ended`, `switchover_started`, `generator_online`, `generator_failed`, and `blind_spot_changed`. Surfaces live Harare load-shedding stage (`1–4`), 12.0 s genset switchover blind-spot countdown, and 90.0 s extended blackout countdown after diesel sabotage.
7. **Live ZimTok Viral Skit Feed**: `ZimTokFeedController` renders Harare ambient skits, tracks likes/shares/trending hashtags, and injects reactive skits on `notify_mission_completed()`, `notify_street_event()`, ZESA blackouts, diesel sabotage, and Shadow Heat Tier 3/4 escalations.

## Notes on Reference Sources
- `bible/06_GTA6_Gameplay_Systems_and_Zim_Community.md` and `ambient_world/ZimTok_Skits_and_Nightlife_Barks.md` returned HTTP 404 on `opfrags/no-way-home/main` at staging time; all Harare lore, districts, characters, and signal contracts were grounded directly in `GAME_BRIEF.md`, `scripts/phone/burner_phone_os.gd`, `scripts/systems/zesa_grid_controller.gd`, `scripts/systems/shadow_heat_director.gd`, `scripts/economy/harare_economy_manager.gd`, `HANDOFFS/SYS02_ZESA_GRID.md`, and `HANDOFFS/SYS03_SHADOW_HEAT_AI.md`.

## Verify
```bash
godot --headless --path . --script res://tests/test_sys01_harare_smartphone.gd
# Expected: SYS01_HARARE_SMARTPHONE_TEST_OK (0 failed)
```

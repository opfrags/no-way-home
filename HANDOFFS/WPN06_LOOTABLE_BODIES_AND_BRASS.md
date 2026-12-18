# WPN-06 — GTA 6-Style Persistent Lootable Bodies & Brass Policing System

**Task:** `WPN-06` · **Project:** `opfrags/no-way-home` (Godot 4.3 Forward+, strict-typed GDScript, 100% Harare, Zimbabwe) · **Date:** 2026-12-18

## Staged Files
- `scripts/systems/persistent_body_loot_manager.gd` — `class_name PersistentBodyLootManager` (extends `Node`)
- `scripts/systems/brass_policing_manager.gd` — `class_name BrassPolicingManager` (extends `Node`)
- `scenes/systems/persistent_lootable_body.tscn` — Self-contained settled-body scene with `SettledCollider`, `InteractionArea` (`2.0m`), `LootAnchor`, `BloodDecalAnchor`, and diegetic `PromptLabel3D`
- `data/systems/wpn06_loot_and_brass_config.json` — Canonical Harare caliber metadata, scarcity-bound archetype loot tables, vehicle boot capacities, and district forensic sweep multipliers
- `tests/test_wpn06_loot_and_brass.gd` — Headless Godot 4.3 regression test suite (36 assertions)

## System Summary

### 1. Persistent Lootable Bodies (`PersistentBodyLootManager`)
- **Persistence (No Instant Despawn):** Downed (`UNCONSCIOUS`) and deceased (`DECEASED`) NPCs persist indefinitely inside the active city block, active mission perimeters, or vehicle trunks, and remain for `900s` (15 in-game minutes) after the player leaves the block (`advance(delta)`).
- **Scarcity-Enforced Physical Looting (`begin_search`, `advance_search`, `loot_body`):**
  - `2.2s` pat-down search (`[E] Search Body`), no double-looting.
  - **Individual Bullets (`9x19mm`, `9x18mm`, `7.62x25mm`, `12ga`):** Strictly dropped **only** by armed archetypes (`syndicate_enforcer`, `syndicate_lieutenant`, `dirty_handler_zrp`), 1–3 loose rounds. Civilians/unarmed NPCs strictly drop `0` bullets.
  - **Physical USD Bills:** Decomposed into exact `$1 / $5 / $10 / $20 / $50 / $100` notes (`decompose_usd_into_bills`).
  - **Burner Phones, Keys & RFID Keycards:** Extracted into the returned `loot_bundle` and optionally applied to any `InventoryComponent`-compatible node (`add_key`, `ammo`).
- **Drag, Carry & Concealment (`start_carry`, `update_carried_body_position`, `drop_body`, `stow_carried_body_in_trunk`):**
  - `COLLAR_DRAG`: `0.6s` grab, `0.45x` walk speed, weapon draw allowed.
  - `FIREMAN_CARRY`: `1.4s` grab, `0.60x` walk speed, blocks weapon draw.
  - **Lethal-Only Blood Trail:** Dragging/carrying a lethal body stamps `blood_trail_points` every `1.5m` (detectable by sweepers with flashlights within `6.0m`); non-lethal takedowns leave zero blood trail.
  - **Shadow & Vehicle Boot Concealment:** Dropping in `< 15 lux` shadow or stowing in a registered vehicle boot (`honda_fit`/`toyota_mark_x`/`toyota_altezza`/`bmw_e30_gusheshe`: 1; `toyota_lc300`/`peugeot_504`: 2; `toyota_hiace_kombi`/`toyota_hilux_gd6`: 3) prevents patrol discovery.
- **Signals:** `body_registered`, `body_search_started`, `body_looted`, `body_carry_started`, `body_dropped`, `body_stowed_in_trunk`, `body_removed_from_trunk`, `body_discovered`, `blood_trail_created`, `body_expired`.

### 2. Physical Brass Policing (`BrassPolicingManager`)
- **Persistent Ground Casings (`eject_casing`):** Fired brass (`9x19mm`, `9x18mm`, `7.62x25mm`, `12ga`) persists with district-scaled forensic risk timers (`cbd_core` `0.75x`, `borrowdale` `0.80x`, `avenues` `0.85x`, `graniteside` `1.35x`, `domboshava` `1.75x`).
- **Kneel & Police (`begin_policing_nearest`, `advance_policing`, `cancel_policing`):** Requires `is_kneeling == true` within `1.8m` for `2.0s` per casing (pauses forensic timer while collecting; cancels if standing up). Collected casings eliminate forensic trail and increment `get_policed_brass_counts()`.
- **Forensic Sweep (`advance`, `trigger_forensic_sweep`):** Unpoliced casings discovered by ZRP/Syndicate sweeps add caliber-weighted Shadow Heat and raise the persistent district forensic heat floor in `cbd_core`, `avenues`, and `borrowdale` (`+1.0` for 9mm, `+1.5` for 7.62x25mm, `+2.0` for 12ga).
- **Signals:** `casing_ejected`, `policing_started`, `policing_cancelled`, `casing_policed`, `forensic_sweep_triggered`, `district_forensic_floor_changed`.

### 3. SYS-03 (`ShadowHeatDirector`) Integration
- Both managers resolve `ShadowHeatDirector` automatically via scene group `"shadow_heat_director"` or explicit `set_shadow_heat_director(node)`.
- Exposed body discovery by ZRP/Syndicate patrols sets `last_known_position` and calls `add_heat(42.0, ...)` — qualifying directly for **Tier 2 (`SILENT_ZRP_BOXIN`, threshold 40.0)**. Concealing bodies in shadows or vehicle trunks prevents discovery (`0.0` heat), while a corrupt ZRP roadblock `inspect_vehicle_trunk()` spikes `+45.0` heat.

## Verify
```bash
godot --headless --path . --script res://tests/test_wpn06_loot_and_brass.gd
# Expected: WPN06_LOOT_AND_BRASS_TEST_OK (exit 0)
```

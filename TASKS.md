# No Way Home — Full-City Harare Shared Taskboard (Unreal Engine 5.4/5.5)

> **UNREAL ENGINE 5.4/5.5 MIGRATION COMPLETE (`UE5-01`–`UE5-10` — DUAL-REVIEWER APPROVED):**
> Active live project: **`NoWayHomeUE5/NoWayHome.uproject`** (**Lumen + Nanite + VSM + Chaos Vehicles + World Partition + Enhanced Input + Control Rig / IK Rig + C++20**).
> Legacy Godot 4.3 history and full historical task logs are preserved on the **`legacy/godot-4.3-archive`** branch.

## Companion Taskboards (`main`)
- **[`FINAL_PRODUCT_TASKBOARD.md`](FINAL_PRODUCT_TASKBOARD.md)** — Master UE5 Polish & Visual Target Parity Board (`UE5-01`–`UE5-10` COMPLETE, `FP-01`–`FP-10`).
- **[`FIXES_TASKBOARD.md`](FIXES_TASKBOARD.md)** — Top Owner Priority Playtest Fixes Board (`FIX-01`–`FIX-07`).
- **[`MISSION_TASKBOARD.md`](MISSION_TASKBOARD.md)** — 64+ Hour Harare Gold Mafia Storyline, 14 Districts (`LOC-01`–`LOC-14`), Vehicles (`VEH-01`–`VEH-08`), Weapons (`WPN-01`–`WPN-06`), Systems (`SYS-01`–`SYS-08`), NPCs (`NPC-01`–`NPC-08`), Nightlife (`NITE-01`–`NITE-04`), and Missions (`MSN-01`–`MSN-12`).
- **[`TASK_LOCKS.json`](TASK_LOCKS.json)** — Canonical anti-collision lock registry.

## Mandatory Standards
- **Setting Lock:** 100% Harare, Zimbabwe (zero Gweru, zero gun shops, 4-Tier Shadow Heat only, ZESA 12s/90s blackouts).
- **Visual Target Lock:** Match [`docs/visual_targets/`](docs/visual_targets/README.md) photorealistic Lumen + Nanite PBR quality across all 14 Harare World Partition districts.
- **Asset Pipeline:** Blender PBR → UE5 FBX 7.4 Binary (`+X` Forward, `+Z` Up, cm scale, DirectX `-Y` normal maps) → `NoWayHomeUE5/Tools/UE5Import/run_all_ue5_import.py`.

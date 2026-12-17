# No Way Home — Harare, Zimbabwe (Godot 4.3) — SINGLE LIVE BUILD (`main` Root)

> **CRITICAL FOR ALL AGENTS & CONTRIBUTORS — READ FIRST:**
> - **There is ONLY ONE live version of the game:** the **repository root (`/project.godot`) on the `main` branch** (currently **V13**, superseding all V3–V12 builds).
> - **All old version folders (`v6/`) and obsolete `v3`/`v4`/`v5`/`v6` branches have been REMOVED** so nobody accidentally edits outdated files.
> - **Why do `scenes/v5/`, `scripts/v5/`, and `data/v5/` have `v5` in their folder names?** Those are the **LIVE V13 production paths** kept for Godot 4.3 `res://` reference compatibility. Do **NOT** look for a separate `v9/` or `v13/` folder, and do **NOT** create duplicate versioned folders—always work directly in the repo root on `main`!
> - **Claim Before Working:** Check `TASKS.md` and `TASK_LOCKS.json` on `main` and claim/lock your task before editing any file.
> - **Replace Old With New:** Whenever you push an updated asset or script, replace the old file in place (or delete superseded files) so no stale duplicates remain.
> - **Privacy Boundary:** Never commit `private_content/` or private Rokoko `.tres` files to this public repository.

## Quick Start (Godot 4.3)
1. Clone `main` (`git clone https://github.com/opfrags/no-way-home.git`).
2. Open `/project.godot` in **Godot 4.3 (`4.3.stable`)**.
3. Run the main playable Harare CBD scene: `res://scenes/v5/v5_harare_cbd_test.tscn`.

## Current Merged V13 Highlights (Live on `main`)
- **Joina City Harare V13**: Real-reference curved silver-grey Alucobond corner entrance, 3D black `JOINA CITY` lettering + tower emblem, recessed glass doors, cantilevered canopy, east stair flights, stainless bollards, recessed Pick n Pay / Edgars / Steward Bank / Econet bays, with all fake palms and icosphere bushes removed.
- **8 Real High-Detail 3D Vehicles (`assets/vehicles/`)**: BMW X4, BMW M5 Sedan, Audi Q7, Toyota Land Cruiser, Toyota Hilux Bakkie, Hyundai Tucson, Mercedes-Benz Sprinter ZRP Van, and HiAce/Delica Kombi (all low-poly boxy cars purged).
- **Zero-Gliding Biomechanical Locomotion & Natural Standing Posture**: `scripts/v5/v5_arp_character_animator.gd`, Harare crowd manager (`v5_npc_crowd_manager.gd`), Highveld lighting (`v5_harare_lighting.gd`), and day-night cycle (`v5_day_night_cycle.gd`).

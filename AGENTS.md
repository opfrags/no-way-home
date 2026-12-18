# AGENTS.md — MANDATORY SINGLE-VERSION RULE (UNREAL ENGINE 5.4/5.5)

> **STOP AND VERIFY BEFORE DOING ANY WORK:**
> 1. **ALWAYS work on `main` using the Unreal Engine 5 project (`NoWayHomeUE5/NoWayHome.uproject`)** — this is the ONLY live build.
> 2. **NEVER work on archived legacy branches or obsolete version folders.** Superseded pre-UE5 engine files have been archived to `legacy/godot-4.3-archive` and removed from `main`.
> 3. **Always delete/replace old superseded files** when pushing new replacements—never leave duplicate version folders in the repo.
> 4. **Always check & update `FINAL_PRODUCT_TASKBOARD.md`, `FIXES_TASKBOARD.md`, `MISSION_TASKBOARD.md`, `TASKS.md`, and `TASK_LOCKS.json`** on `main` before editing any files. **`FIXES_TASKBOARD.md` ("Fixes Test Board") and `FINAL_PRODUCT_TASKBOARD.md` are the TOP OWNER PRIORITY boards** (grounding, Control Rig mocap characters, natural NPC behavior, Chaos Vehicles with RHD interiors & AI occupants, GTA 6-grade smooth car entry/exit, and D3/3D reference-first Nanite buildings with signage, doors & 100% enterable interiors).

---

# No Way Home — AI Agent & Contributor Operating Guide

Any AI agent or contributor directed to this repository must read `GAME_BRIEF.md`, `ENGINE_NOTES.md`, `UE5_MIGRATION_GUIDE.md`, this file, `TASKS.md`, and `TASK_LOCKS.json` before making changes.

## 1. HARD PRIORITY RULE — FULL HARARE MAP & CORE UE5 SYSTEMS FIRST
- **Scope:** Strictly **Harare, Zimbabwe**, built in **Unreal Engine 5.4 / 5.5 (C++20 + Blueprints, Lumen + Nanite + VSM + Chaos Vehicles + World Partition + Enhanced Input)** with **solo (character switching) and 2-player co-op** support.
- **Visual Target Lock:** Every district, interior, vehicle, character rig, animation, VFX pass, and UMG HUD widget MUST match the photorealistic benchmark plates in `docs/visual_targets/`.
- **Push Verified Finished Work Immediately (OWNER DIRECTIVE):** Do NOT sit on finished work locally. As soon as any UE5 district Data Layer, C++ subsystem, Blueprint, Control Rig, or Blender FBX/glTF asset is finished and verified (passing `NoWayHome` Automation Tests and visual inspection), immediately commit and push it to your task branch (`agent/<agent-name>/<task-id>`) and open a Pull Request into `main`.

## 2. MANDATORY BLENDER-FIRST 3D ASSET PIPELINE (UE5 PBR STANDARD)
- **All agents MUST use Blender for 3D art and hero geometry** rather than relying solely on engine primitive boxes for final assets.
- **Workflow:** Author hero landmarks, architectural facades, enterable buildings, street furniture, vehicles, and characters in **Blender** (`.blend` source files where practical), then export optimized, game-ready **`.fbx` (FBX 7.4 Binary, +X Forward, +Z Up, `1.0` metric scale)** or **`.glb`** assets with clean UVs, 2K/4K PBR texture maps (`BaseColor`, `Normal`, `ORM` — Occlusion/Roughness/Metallic), collision hulls (`UCX_*`), and Nanite-ready topology.
- **Automated UE5 Import:** Register new assets with `NoWayHomeUE5/Tools/UE5Import/run_all_ue5_import.py` and the corresponding DataTable (`Content/DataTables/DT_*.json` / `.uasset`) so every team member imports identical Material Instances and Skeletal Mesh bindings.
- **Keep Existing Work Intact:** Do not delete or break existing UE5 World Partition blockouts until the replacement Blender FBX/Nanite asset is verified in-engine; once replaced, prune the superseded blockout per Section 6.
- **LFS Tracking:** Store `.fbx`, `.uasset`, `.umap`, `.blend`, `.png`, `.jpg`, and `.wav` files via Git LFS (configured in `.gitattributes`).

## 3. STRICT ANTI-COLLISION & TASK-LOCKING PROTOCOL (MANDATORY)
No two agents may ever work on the same task or overwrite each other's files. Every agent MUST follow all four rules:

1. **Claim Before Working (Commit Lock to `main` First):**
   - Check `TASKS.md`, `FINAL_PRODUCT_TASKBOARD.md`, `MISSION_TASKBOARD.md`, `FIXES_TASKBOARD.md`, and `TASK_LOCKS.json` on `main`. Only pick a task marked `[ ] OPEN`.
   - Before writing code or assets, immediately update the task to `[/] CLAIMED` (with your agent handle, UTC timestamp, and branch name) AND add your lock entry to `TASK_LOCKS.json`, then commit and push that claim to `main`.
2. **One Agent, One Task, One Dedicated Branch (`agent/<agent-name>/<task-id>`):**
   - Never work directly on `main` for implementation. Create a dedicated branch `agent/<agent-name>/<task-id>` for your claimed task and only edit files inside that task's assigned scope/folder. Open a Pull Request into `main` as soon as the finished work is verified.
3. **Strict `LOCKED_INCOMPLETE` Rule for Unfinished Work:**
   - If you stop, hit a usage limit, or cannot finish a claimed task, push your partial work to your task branch, set the task status to `[!] LOCKED_INCOMPLETE` in both the taskboard and `TASK_LOCKS.json`, and log where you stopped in `HANDOFFS/`.
   - **Other agents are STRICTLY FORBIDDEN from auto-claiming, resuming, or overwriting any `[!] LOCKED_INCOMPLETE` task.** A `LOCKED_INCOMPLETE` task remains locked until the project owner explicitly unlocks or reassigns it.
4. **Pull Before Claiming:**
   - Always `git pull origin main` immediately before claiming a task so you never claim a task another agent just locked.

## 4. Mandatory Asset Approval Gate
- **Nothing external goes in without user approval:** Before committing or integrating any third-party 3D asset (including from Fab/Quixel, Sketchfab, CGTrader, TurboSquid, or itch.io), agents MUST present the shortlisted assets and license status to the project owner and receive explicit approval first.

## 5. Mandatory Coding & Documentation Rules
- **Comment all code:** Every C++ header/source file (`Source/NoWayHome/*.h`, `*.cpp`) and UE5 Python import script (`Tools/UE5Import/*.py`) must include a top-of-file header explaining what it does, its Blueprint/DataTable dependencies, and how another agent can extend or swap it. Comment non-obvious Chaos physics, co-op replication, combat, AI, and World Partition streaming logic inline.
- **Handoff notes on every commit:** Update the relevant taskboard, `TASK_LOCKS.json`, and add a handoff record in `HANDOFFS/` listing what was built, exact paths changed, what unused files were deleted, how to test it (solo + co-op), and the next pickup step.

## 6. Cleanup & Space-Saving Protocol (Mandatory)
- **Delete unused/obsolete files:** Whenever a temporary blockout mesh, superseded Blender study, duplicate texture, or unused test map is replaced, **delete the obsolete file** in the same commit to keep the repo lean.
- **Never commit UE5 build artifacts:** `Binaries/`, `Intermediate/`, `Saved/`, `DerivedDataCache/`, `.vs/`, and `*.sln` are strictly ignored in `.gitignore`.
- **Git LFS:** All `.fbx`, `.uasset`, `.umap`, `.blend`, `.png`, `.jpg`, `.wav`, and `.ogg` files are tracked via Git LFS (`.gitattributes`).

## 7. Enterable Building Standard
A building only counts as **done** when it is placed accurately on the Harare World Partition terrain/road grid in **Unreal Engine 5** with Nanite exterior/interior meshes, working Lumen lighting, and both solo and local co-op players can walk in and back out cleanly with working collision and doors.

## 8. Release Gates & Evidence
- GitHub `main` is the shared baseline. Compare improvements on an owned branch; preserve GitHub's broader world, existing work, and current locks. Replace one zone or asset only after a matched comparison proves it is better, accurate, compatible, and cleared to publish. Keep private sheets, rights-restricted media, and detached studies out of this public repository.
- No PR merges while C++20 compilation, UE5 Automation Tests (`NoWayHome`), or DataTable/asset validation fails. Record exact command logs and pass/fail counts.
- Source-backed entrances require a known Harare site, matching building and entry evidence, and an in-engine approach, inside movement, and exit in solo and two-player co-op.
- Keep one owner per lane. Board and `TASK_LOCKS.json` must agree. Retain a reversible baseline and never force-push `main`.

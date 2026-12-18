# AGENTS.md — MANDATORY SINGLE-VERSION RULE (NO OLD FILES)

> **STOP AND VERIFY BEFORE DOING ANY WORK:**
> 1. **ALWAYS work on `main` at the repository root (`/project.godot`)** — this is the ONLY live build (currently **V13**, superseding V3–V12).
> 2. **NEVER work on old branches or old version folders.** The old `v6/` folder and obsolete `v3`/`v4`/`v5`/`v6` feature branches have been deleted.
> 3. **Internal path note:** `scenes/v5/`, `scripts/v5/`, and `data/v5/` at the root ARE the live latest V13 files (named `v5` solely to preserve Godot `res://` UIDs/paths).
> 4. **Always delete/replace old superseded files** when pushing new replacements—never leave duplicate version folders in the repo.
> 5. **Always check & update `FIXES_TASKBOARD.md`, `TASKS.md`, and `TASK_LOCKS.json`** on `main` before editing any files. **`FIXES_TASKBOARD.md` ("Fixes Test Board") is the TOP OWNER PRIORITY board for the next playable build** (grounding, animated characters, natural NPC behavior, driving traffic with interiors & AI occupants, GTA 6 smooth car entry/exit animations, and D3/3D reference-first buildings with signage, doors & 100% enterable interiors).

---

# No Way Home — AI Agent & Contributor Operating Guide

Any AI agent or contributor directed to this repository must read `GAME_BRIEF.md`, this file, `TASKS.md`, and `TASK_LOCKS.json` before making changes.

## 1. HARD PRIORITY RULE — FULL HARARE MAP FIRST
- **ALL agents pointed at this repository (including all active workers) MUST work exclusively on completing the full Harare map FIRST.**
- **DO NOT touch** vehicles, weapons/combat, NPCs/AI, civic dynamics, or missions until **every task under Phase 1 (Full Harare Map) in `TASKS.md` is completed and signed off.**
- **Scope:** Strictly **Harare, Zimbabwe**, built in **Godot 4.3 (Forward+)** with **solo (character switching) and 2-player co-op** support.
- **Push Verified Finished Work Immediately (OWNER DIRECTIVE):** Do NOT sit on finished work locally. As soon as any zone, scene, landmark, script, or Blender `.glb` asset is finished and verified (passing `tests/core_tests.tscn` / `tests/zone_smoke_tests.tscn` or in-engine checks), immediately commit and push it to your task branch (`agent/<agent-name>/<task-id>`) and open a Pull Request into `main`.

## 2. MANDATORY BLENDER-FIRST 3D ASSET PIPELINE (OWNER DIRECTIVE)
- **All agents MUST use Blender for 3D art and hero geometry** rather than relying solely on raw Godot primitive boxes for final assets.
- **Workflow:** Author hero landmarks, architectural facades, enterable buildings, street furniture, vehicles, and characters in **Blender** (`.blend` source files where practical), then export optimized, game-ready **`.glb`** assets (with clean UVs, PBR materials, LODs, and collision shapes) to drop directly into Godot 4.3 `ZoneRoot` / scene sockets alongside the procedural Harare road and terrain grid.
- **Keep Existing Work Intact:** Do not delete or break existing Godot primitive blockouts until the replacement Blender `.glb` asset is verified in-engine; once replaced, prune the superseded blockout per Section 6.
- **LFS Tracking:** Store `.blend` and `.glb` files under the appropriate `assets/` or zone folder — Git LFS already tracks `.blend`, `.glb`, `.gltf`, and textures via `.gitattributes`.

## 3. STRICT ANTI-COLLISION & TASK-LOCKING PROTOCOL (MANDATORY)
No two agents may ever work on the same task or overwrite each other's files. Every agent MUST follow all four rules:

1. **Claim Before Working (Commit Lock to `main` First):**
   - Check both `TASKS.md` and `TASK_LOCKS.json` on `main`. Only pick a task marked `[ ] OPEN`.
   - Before writing code or assets, immediately update the task in `TASKS.md` to `[/] CLAIMED` (with your agent handle, UTC timestamp, and branch name) AND add your lock entry to `TASK_LOCKS.json`, then commit and push that claim to `main`.
2. **One Agent, One Task, One Dedicated Branch (`agent/<agent-name>/<task-id>`):**
   - Never work directly on `main` for implementation. Create a dedicated branch `agent/<agent-name>/<task-id>` for your claimed task and only edit files inside that task's assigned scope/folder. Open a Pull Request into `main` as soon as the finished work is verified.
3. **Strict `LOCKED_INCOMPLETE` Rule for Unfinished Work:**
   - If you stop, hit a usage limit, or cannot finish a claimed task, push your partial work to your task branch, set the task status to `[!] LOCKED_INCOMPLETE` in both `TASKS.md` and `TASK_LOCKS.json`, and log where you stopped in `HANDOFF_LOG.md`.
   - **Other agents are STRICTLY FORBIDDEN from auto-claiming, resuming, or overwriting any `[!] LOCKED_INCOMPLETE` task.** A `LOCKED_INCOMPLETE` task remains locked until the project owner explicitly unlocks or reassigns it.
4. **Pull Before Claiming:**
   - Always `git pull origin main` immediately before claiming a task so you never claim a task another agent just locked.

## 4. Mandatory Asset Approval Gate
- **Nothing external goes in without user approval:** Before committing or integrating any third-party 3D asset (including from `https://repeatloader.itch.io/`, Sketchfab, CGTrader, or TurboSquid), agents MUST present the shortlisted assets to the project owner and receive explicit approval first.

## 5. Mandatory Coding & Documentation Rules
- **Comment all code:** Every `.gd` script must include a top-of-file header explaining what the script does, its required node hierarchy, exported parameters, and how another agent can extend or swap it. Comment non-obvious physics, co-op, combat, AI, and streaming logic inline.
- **Handoff notes on every commit:** Update `TASKS.md`, `TASK_LOCKS.json`, and append an entry to `HANDOFF_LOG.md` listing what was built, exact paths changed, what unused files were deleted, how to test it (solo + co-op), and the next pickup step.

## 6. Cleanup & Space-Saving Protocol (Mandatory)
- **Delete unused/obsolete files:** Whenever a temporary blockout mesh, superseded Blender study, duplicate texture, or unused test scene is replaced, **delete the obsolete file** in the same commit to keep the repo lean.
- **Git LFS:** All `.glb`, `.gltf`, `.fbx`, `.blend`, `.png`, `.jpg`, `.wav`, and `.ogg` files are tracked via Git LFS (`.gitattributes`). Export optimized, game-ready `.glb` meshes with LODs and collision shapes.

## 7. Enterable Building Standard
A building only counts as **done** when it is placed accurately on the Harare road/terrain grid in Godot 4 and both solo and local co-op players can walk in and back out cleanly with working collision and lighting.

## 8. Release gates and evidence
- GitHub `main` is the shared baseline. Compare improvements on an owned branch; preserve GitHub's broader world, existing work and current locks. Replace one zone or asset only after a matched comparison proves it is better, accurate, compatible, and cleared to publish. Keep private sheets, rights-restricted media, and detached studies out of this public repository.
- A merged lane is not a gameplay pass or a Phase 1 sign-off. A draft can be shared before approval, but no Phase 1 runtime PR merges while the core or district suite is failing or a script exception stops checks. An exit code and a partial count are not enough: check logs and record both counts and skipped or aborted checks. Do not lower acceptance thresholds, rename guessed footprints, or hide missing entrances to turn the board green.
- Source-backed entrances require a known site, matching building and entry evidence, and an in-engine approach, inside movement and exit in solo and two-player co-op. Generic rooms can test the system but never count as a completed real building. If public evidence is insufficient, mark the precise dependency as blocked and keep it out of the finished count.
- Keep one owner per lane. For every handoff, include exact commit and PR, what changed, evidence links and limits, test commands and results, remaining blockers, and the next owner or pickup step. Board and lock file must agree. Integrator merges only the verified reviewed scope; retain a reversible baseline and never force-push main.

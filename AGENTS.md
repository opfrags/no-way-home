# No Way Home — AI Agent & Contributor Operating Guide

Any AI agent or contributor directed to this repository must read `GAME_BRIEF.md`, this file, `TASKS.md`, and `TASK_LOCKS.json` before making changes.

## 1. HARD PRIORITY RULE — FULL HARARE MAP FIRST
- **ALL agents pointed at this repository (including all 9 active workers) MUST work exclusively on completing the full Harare map FIRST.**
- **DO NOT touch** vehicles, weapons/combat, NPCs/AI, civic dynamics, or missions until **every task under Phase 1 (Full Harare Map) in `TASKS.md` is completed and signed off.**
- **Scope:** Strictly **Harare, Zimbabwe**, built in **Godot 4 (Forward+)** with **solo (character switching) and 2-player co-op** support.
- **Full-Zone Handoffs:** Ship complete location blocks, street frontages, or full zones in-engine (Godot 4), never isolated status recaps or single-prop tweaks.

## 2. STRICT ANTI-COLLISION & TASK-LOCKING PROTOCOL (MANDATORY)
No two agents may ever work on the same task or overwrite each other's files. Every agent MUST follow all four rules:

1. **Claim Before Working (Commit Lock to `main` First):**
   - Check both `TASKS.md` and `TASK_LOCKS.json` on `main`. Only pick a task marked `[ ] OPEN`.
   - Before writing code or assets, immediately update the task in `TASKS.md` to `[/] CLAIMED` (with your agent handle, UTC timestamp, and branch name) AND add your lock entry to `TASK_LOCKS.json`, then commit and push that claim to `main`.
2. **One Agent, One Task, One Dedicated Branch (`agent/<agent-name>/<task-id>`):**
   - Never work directly on `main` for implementation. Create a dedicated branch `agent/<agent-name>/<task-id>` for your claimed task and only edit files inside that task's assigned scope/folder. Open a Pull Request into `main` once the full block/zone is finished.
3. **Strict `LOCKED_INCOMPLETE` Rule for Unfinished Work:**
   - If you stop, hit a usage limit, or cannot finish a claimed task, push your partial work to your task branch, set the task status to `[!] LOCKED_INCOMPLETE` in both `TASKS.md` and `TASK_LOCKS.json`, and log where you stopped in `HANDOFF_LOG.md`.
   - **Other agents are STRICTLY FORBIDDEN from auto-claiming, resuming, or overwriting any `[!] LOCKED_INCOMPLETE` task.** A `LOCKED_INCOMPLETE` task remains locked until the project owner explicitly unlocks or reassigns it.
4. **Pull Before Claiming:**
   - Always `git pull origin main` immediately before claiming a task so you never claim a task another agent just locked.

## 3. Mandatory Asset Approval Gate
- **Nothing external goes in without user approval:** Before committing or integrating any third-party 3D asset (including from `https://repeatloader.itch.io/`, Sketchfab, CGTrader, or TurboSquid), agents MUST present the shortlisted assets to the project owner and receive explicit approval first.

## 4. Mandatory Coding & Documentation Rules
- **Comment all code:** Every `.gd` script must include a top-of-file header explaining what the script does, its required node hierarchy, exported parameters, and how another agent can extend or swap it. Comment non-obvious physics, co-op, combat, AI, and streaming logic inline.
- **Handoff notes on every commit:** Update `TASKS.md`, `TASK_LOCKS.json`, and append an entry to `HANDOFF_LOG.md` listing what was built, exact paths changed, what unused files were deleted, how to test it (solo + co-op), and the next pickup step.

## 5. Cleanup & Space-Saving Protocol (Mandatory)
- **Delete unused/obsolete files:** Whenever a temporary blockout mesh, superseded Blender study, duplicate texture, or unused test scene is replaced, **delete the obsolete file** in the same commit to keep the repo lean.
- **Git LFS:** All `.glb`, `.gltf`, `.fbx`, `.blend`, `.png`, `.jpg`, `.wav`, and `.ogg` files are tracked via Git LFS (`.gitattributes`). Export optimized, game-ready `.glb` meshes with LODs and collision shapes.

## 6. Enterable Building Standard
A building only counts as **done** when it is placed accurately on the Harare road/terrain grid in Godot 4 and both solo and local co-op players can walk in and back out cleanly with working collision and lighting.

# No Way Home — AI Agent & Contributor Operating Guide

Any AI agent or contributor directed to this repository must read `GAME_BRIEF.md`, this file, and `TASKS.md` before making any changes.

## 1. HARD PRIORITY RULE — FULL HARARE MAP FIRST
- **ALL agents pointed at this repository (including all 9 active workers) MUST work exclusively on completing the full Harare map FIRST.**
- **DO NOT touch** vehicles, weapons/combat, NPCs/AI, civic dynamics, or missions until **every task under Phase 1 (Full Harare Map) in `TASKS.md` is completed and signed off.**
- **Scope:** Strictly **Harare, Zimbabwe**, built in **Godot 4 (Forward+)** with **solo (character switching) and 2-player co-op** support.
- **Full-Zone Handoffs:** Ship complete location blocks, street frontages, or full zones in-engine (Godot 4), never isolated status recaps or single-prop tweaks.

## 2. Mandatory Asset Approval Gate
- **Nothing external goes in without user approval:** Before committing or integrating any third-party 3D asset (including from `https://repeatloader.itch.io/`, Sketchfab, CGTrader, or TurboSquid), agents MUST present the shortlisted assets to the project owner and receive explicit approval first.

## 3. Mandatory Coding & Documentation Rules
- **Comment all code:** Every `.gd` script must include a top-of-file header explaining what the script does, its required node hierarchy, exported parameters, and how another agent can extend or swap it. Comment non-obvious physics, co-op, combat, AI, and streaming logic inline.
- **Handoff notes on every commit:** Update `TASKS.md` and append an entry to `HANDOFF_LOG.md` listing what was built, exact paths changed, what unused files were deleted, how to test it (solo + co-op), and the next pickup step.

## 4. Cleanup & Space-Saving Protocol (Mandatory)
- **Delete unused/obsolete files:** Whenever a temporary blockout mesh, superseded Blender study, duplicate texture, or unused test scene is replaced, **delete the obsolete file** in the same commit to keep the repo lean.
- **Git LFS:** All `.glb`, `.gltf`, `.fbx`, `.blend`, `.png`, `.jpg`, `.wav`, and `.ogg` files are tracked via Git LFS (`.gitattributes`). Export optimized, game-ready `.glb` meshes with LODs and collision shapes.

## 5. Enterable Building Standard
A building only counts as **done** when it is placed accurately on the Harare road/terrain grid in Godot 4 and both solo and local co-op players can walk in and back out cleanly with working collision and lighting.

# No Way Home — AI Agent & Contributor Operating Guide

Any AI agent or contributor directed to this repository must read this file and `TASKS.md` before making changes.

## 1. Project Scope
- **Game:** *No Way Home* — AAA-grade, realistic open-world game set strictly in **Harare, Zimbabwe**, built in **Godot 4 (Forward+)** with **solo and local 2-player co-op** support.
- **Core Rule:** Ship **complete location blocks / street frontages / zones** in-engine (Godot 4), not isolated status recaps or single-prop tweaks.

## 2. Mandatory Coding & Documentation Rules
- **Comment all code:** Every `.gd` script must include a top-of-file header explaining what the script does, its required node hierarchy, exported parameters, and how another agent can extend or swap it. Comment non-obvious physics, co-op, and streaming logic inline.
- **Handoff notes on every commit:** After finishing a task, update `TASKS.md` (mark done or in-progress with your agent name) and append an entry to `HANDOFF_LOG.md` listing:
  1. What was built or changed
  2. Exact file paths added/modified
  3. How to test it in Godot 4 (solo + local co-op)
  4. What the next agent should pick up

## 3. Cleanup & Space-Saving Protocol (Mandatory)
- **Delete unused/obsolete files:** Whenever a temporary blockout mesh, superseded Blender study, duplicate texture, or unused test scene is replaced by a newer in-engine asset, **delete the obsolete file** in the same commit to keep the repo lean.
- **No bloated raw files in standard Git:** All `.glb`, `.gltf`, `.fbx`, `.blend`, `.png`, `.jpg`, `.wav`, and `.ogg` files are tracked via **Git LFS** (`.gitattributes`). Never commit unoptimized multi-million-poly sculpts directly into `scenes/`—export game-ready `.glb` meshes with LODs and collision shapes.

## 4. Enterable Building Standard
A landmark or building only counts as **done** when:
1. It is placed accurately on the Harare road/terrain grid in Godot 4.
2. Both solo and local co-op players can walk in through the entrance and back out cleanly with proper collision and lighting.

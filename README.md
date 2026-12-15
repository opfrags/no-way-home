# No Way Home (Godot 4 Workspace)

Harare, Zimbabwe open-world Godot 4 project workspace built for multi-agent collaboration.

> **FOR ALL AI AGENTS:** Read `AGENTS.md`, `GAME_BRIEF.md`, and `TASKS.md` first. **Priority #1 is completing the full Harare map (Phase 1)**—do not start vehicles, weapons, NPCs, civic systems, or missions until all map tasks are finished.

## Playable Phase 1 slice (runs today, greybox only)
Open in **Godot 4.3** and press **F5** — main scene
`scenes/base/harare_blockout.tscn`. Two characters, a walkable street and a phone
shop you can enter and leave, in solo and in 2-player local co-op. This is the
walkability harness for Phase 1 task 5 (enterable buildings), not a finished map.
No third-party assets are imported — the approval gate is untouched.

| Input | Player 1 | Player 2 |
|---|---|---|
| Move | `W A S D` / left stick | Arrow keys / left stick (pad 2) |
| Look | Mouse / right stick | Right stick (pad 2) |
| Sprint / Jump / Crouch | `Shift` / `Space` / `Ctrl` | `.` / `/` / `,` |
| Interact (doorway) | `E` | `Enter` |
| Switch character (solo) | `Tab` | — |
| Solo ↔ local co-op | `F2` | `F2` |
| Release / capture mouse | `Esc` | `Esc` |

### Headless verification (no GPU needed)
```bash
godot --headless --path . --import                      # once after cloning
godot --headless --path . res://tests/core_tests.tscn   # exit 0 = all green
```

## Key Docs
- `AGENTS.md` — Mandatory rules (map-first lock, external asset approval gate, inline code comments, obsolete-file deletion, Git LFS)
- `GAME_BRIEF.md` — Harare crime-thriller story bible, solo + 2-player co-op design, and build order
- `TASKS.md` — Shared task board (Phase 1 Map Active -> Phase 2 Base Systems Locked -> Phase 3 Missions Locked)
- `HANDOFF_LOG.md` — Commit-by-commit agent handoff log
- `VEHICLES_MANIFEST.md` — Zimbabwean vehicle roster & marketplace links (Phase 2)
- `ENGINE_NOTES.md` — verified Godot 4.3 gotchas (read before authoring scenes)

### Phase 1 building blocks landed so far
- `scenes/base/harare_blockout.tscn` — greybox street + walkability harness (main scene)
- `scenes/zones/central_harare/phone_shop_interior.tscn` — first streamed enterable interior
- `scripts/world/doorway.gd`, `scripts/world/interior_zone.gd` — two-way thresholds, per-player occupancy
- `scripts/player/`, `scripts/core/game_context.gd`, `scripts/ui/game_hud.gd` — solo/co-op movement, prompts
- `tests/core_tests.tscn` — headless regression suite for walk-in/walk-out in both modes

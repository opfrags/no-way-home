# HANDOFF: WPN-03 — Scarce Scavenged Drops (Harare, Zimbabwe)

- **Task ID**: `WPN-03`
- **Repository**: `opfrags/no-way-home` (*No Way Home*, Godot 4.3 Forward+, strict-typed GDScript)
- **Date**: `2026-12-18`
- **Setting & Policy**: 100% Harare, Zimbabwe. **Zero gun shops** — both weapons and their ammunition exist strictly as scarce scavenged drops.

## 1. Delivered Files
| Repo Path | Purpose |
|---|---|
| `assets/blender/weapons/wpn03_scavenged_drops/build_wpn03_scavenged_pbr.py` | Blender 3.4+ procedural + Poly Haven CC0 1K PBR builder, GLB exporter, and Cycles 960x540 studio renderer |
| `assets/models/weapons/wpn03_scavenged_drops_pbr.glb` | Combined PBR glTF 2.0 binary containing `WPN03_Makarov_PM` and `WPN03_SawedOff_DB` with animation pivots |
| `assets/renders/wpn03/preview_wpn03_scavenged_drops.png` | Cycles 960x540 (16 samples, `MANUAL` world sampling @ 128, denoising off) hero render — visually inspected |
| `scenes/weapons/wpn03_makarov_pm.tscn` | Godot 4.3 scene for Syndicate Makarov PM with `MuzzlePoint`, `EjectionPoint`, `PickupArea`, and audio players |
| `scenes/weapons/wpn03_sawed_off_db.tscn` | Godot 4.3 scene for Sawed-Off Double-Barrel Shotgun with dual muzzle markers, break-action pivot binding, and audio players |
| `scripts/weapons/wpn03_scavenged_controller.gd` | Strict-typed `Wpn03ScavengedController` implementing Makarov stovepipe/FTE jam + Tap-Rack clear and DB break-action 2-shell reload with 4-shell cap |
| `data/weapons/wpn03_scavenged_drops.json` | Data-driven ballistics, malfunction curves, S05_04 scarce drop cap, and `zero_gun_shops: true` policy |
| `tests/test_wpn03_scavenged_drops.gd` | Headless `SceneTree` verification test covering JSON policy, Makarov jam/Tap-Rack state machine, and DB 4-shell scarcity cap |

## 2. Weapon Mechanics & Pivots
### Syndicate Makarov PM (`wpn03_makarov_pm`)
- **Specs**: 9x18mm Makarov, 8-round single-stack magazine, reddish-brown checkered bakelite wraparound grip with circular star medallion, worn blued steel slide with angled rear serrations and plum-blued thumb safety.
- **Stovepipe / FTE Jam Model**: `calculate_makarov_jam_probability()` combines base jam chance (`0.085`), per-shot fouling (`+0.012`), and low-condition wear penalty (`(1.0 - condition) * 0.14`), clamped to `[0.03, 0.45]`.
- **Tap-Rack Clearing**: On jam (`JamState.STOVEPIPE_FTE`), `Makarov_Slide_Pivot` locks rearward (`-0.022m`) and `Makarov_Stovepipe_Casing` becomes visible. Calling `perform_tap_rack_step()` executes Step 1 (`tap_magazine` -> `TAP_SEATED`) and Step 2 (`rack_slide` -> `NONE`), ejecting the brass casing, restoring fire capability, and clearing `0.025` fouling.

### Sawed-Off Double-Barrel Shotgun (`wpn03_sawed_off_db`)
- **Specs**: 12-gauge side-by-side sawed-off dual barrels, weathered hardwood pistol-grip stock & forend, boxlock receiver with cross-hinge pin, top opening lever, exposed dual hammers, and double triggers.
- **S05_04 Scarce Reserve Cap**: Chamber holds 2 shells; `reserve_ammo` is hard-capped at `4` shells (`DB_MAX_SCARCE_RESERVE = 4`) matching the S05_04 mission cache. `add_scavenged_ammo()` blocks any `"shop"`/`"vendor"` source tags.
- **Break-Action Reload**: `open_break_action()` rotates `DB_BarrelAssembly_Pivot` to `-42.0°` on X (blocking fire while open); `reload_sawed_off_break_action()` loads up to `mini(2 - ammo_in_weapon, reserve_ammo)` shells and snaps the breech closed.

## 3. PBR Asset Provenance (CC0 1.0 — Poly Haven 1K)
- `metal_plate` (1K Roughness) — worn blued/gunmetal specular variation
- `rusty_metal_02` (1K Diffuse, Roughness, Normal GL) — weathered steel patina & receiver surface detail
- `dark_wood` (1K Diffuse, Roughness, Normal GL) — weathered hardwood stock/forend grain & bakelite micro-roughness

## 4. Verification Summary
- Blender 3.4.1 (`blender -b -t 2`) exported `wpn03_scavenged_drops_pbr.glb` cleanly with all Makarov & Sawed-Off DB sub-meshes and animation pivots (`Makarov_Slide_Pivot`, `Makarov_Stovepipe_Casing`, `DB_BarrelAssembly_Pivot`).
- `preview_wpn03_scavenged_drops.png` (960x540) visually verified via `view_file`: both complete weapons clearly framed, distinct reddish-brown checkered bakelite grip on Makarov PM, weathered wood stock/forend and dual barrels on Sawed-Off DB.
- JSON syntax, strict GDScript type annotations, and Godot 4.3 `.tscn` resource paths verified.

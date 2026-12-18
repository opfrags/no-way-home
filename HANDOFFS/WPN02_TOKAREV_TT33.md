# WPN-02 Handoff — Vintage Tokarev TT-33 (7.62×25mm)

- **Repository**: `opfrags/no-way-home` (*No Way Home*, Godot 4.3 Forward+, 100% Harare, Zimbabwe)
- **Task ID**: `WPN-02`
- **Unlock Mission**: `S01_04`
- **Date**: 2026-12-18

## Summary of Deliverables

| Repo Path | Description |
| :--- | :--- |
| `assets/blender/weapons/wpn02_tt33/build_wpn02_tt33_pbr.py` | Reproducible headless Blender 3.4.1 PBR builder (`blender -b -t 2`) using Poly Haven CC0 1K maps (`blue_metal_plate`, `metal_plate_02`, `brown_leather`) with Cycles `MANUAL` sampling (`sample_map_resolution = 128`, `samples = 16`, `use_denoising = False`, `960x540`). |
| `assets/models/weapons/wpn02_tt33_pbr.glb` | Packed glTF 2.0 hero Tokarev TT-33 pistol (`TT33_Frame`, `TT33_Slide`, `TT33_Barrel`, `TT33_Hammer`, `TT33_Trigger`, `TT33_Grip_Left/Right`, `TT33_Magazine`) plus hidden-at-runtime `TT33_Display_Extras` containing spare 8-rd magazine and physical 7.62×25mm bottleneck brass casing mesh templates. |
| `assets/renders/wpn02/preview_wpn02_tt33.png` | 960×540 Cycles studio preview render visually verified via `view_file`. |
| `scenes/weapons/wpn02_tt33.tscn` | Godot 4.3 weapon scene wiring `Wpn02TT33Controller`, `wpn02_tt33_pbr.glb`, `MuzzleMarker`, `MuzzleFlashLight`, `EjectionPortMarker`, and `FireCrackAudio`. |
| `scripts/weapons/wpn02_tt33_controller.gd` | Strict-typed GDScript controller (`Wpn02TT33Controller`) implementing 8-round single-stack magazine, exposed hammer half-cock safety toggle, unsuppressable 164 dB / 145 m acoustic alert emission, high muzzle flash, slide blowback/lock, and pooled `RigidBody3D` 7.62×25mm brass casing drops. |
| `data/weapons/wpn02_tt33.json` | Weapon statistics, Harare lore, ballistic/acoustic metadata, and Poly Haven CC0 PBR provenance. |
| `tests/test_wpn02_tt33.gd` | Headless Godot 4.3 `SceneTree` verification script covering 8-rd mag/slide-lock, half-cock safety toggle, suppressor rejection + 164 dB alert, physical brass casing pooling, and reload completion. |

## Visual & Historical Fidelity Notes
- **Worn Blued/Parkerized Steel**: Powered by Poly Haven CC0 1K `blue_metal_plate` & `metal_plate_02` (Diffuse, Roughness, OpenGL Normal) with dark Soviet blued patina and burnished wear on barrel bushing, hammer, and trigger.
- **Iconic TT-33 Silhouette**: 10 wide vertical rear slide serrations, rounded top slide profile, blade front sight, dovetail rear sight, welded oval trigger guard with straight-pull sliding trigger, slide stop lever, and exposed checkered spur hammer.
- **Bakelite Star Grips**: Vertically ribbed dark brown/black phenolic bakelite grip panels featuring the embossed circular 5-point star medallion on both sides.
- **7.62×25mm Tokarev Ammunition**: Authentic bottleneck brass casings (25.1 mm length, rimless extraction groove, tapered shoulder) plus 8-round single-stack steel magazine with floorplate lanyard loop.

## Integration Hooks for Harare Gameplay
- Connect `Wpn02TT33Controller.acoustic_alert_emitted(origin, radius_m, decibels)` to Harare AI / ZRP stealth perception bus (`164.0 dB`, `145.0 m` radius).
- Bind weapon safety input to `toggle_half_cock_safety()`; UI can listen to `half_cock_safety_changed(is_safe)`.
- Attachment bench UI should call `try_attach_suppressor()` and display the `attachment_rejected` reason.

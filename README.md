# No Way Home (Godot 4 Workspace)

Harare, Zimbabwe open-world Godot 4 project workspace configured with Git LFS for 3D vehicle `.glb` assets, zone folders (**Highlands Park**, **Central Harare**, **Ridgeway**), and a starter `VehicleBody3D` controller ready for solo and local co-op integration.

## Structure
- `assets/vehicles/` — 18 Zimbabwean base vehicle folders (kombis, mushikashika, ex-Japs, bakkies, executive & commercial)
- `scenes/zones/` — Zone folders for `highlands_park`, `central_harare`, and `ridgeway`
- `scripts/vehicles/zim_vehicle_controller.gd` — Starter `VehicleBody3D` driving controller with handbrake drift and configurable input prefixes for local co-op
- `VEHICLES_MANIFEST.md` — Direct marketplace links and target folders for sourcing Zim vehicle `.glb` models

## Adding 3D Cars
1. Run `git lfs install` once after cloning.
2. Download `.glb` models (de-badged/edited in Blender for commercial use) and place them into the matching folder in `assets/vehicles/`.
3. Commit and push normally—`.gitattributes` automatically tracks `.glb`, `.blend`, `.fbx`, and textures with Git LFS.

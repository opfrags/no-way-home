# Engine Notes — verified Godot 4.3 behaviour

Hard-won facts, each reproduced in this repo before being written down. Read
this before adding scenes or physics; every one of these silently breaks work
otherwise. `tests/core_tests.tscn` guards the physics ones.

## 1. Node-typed `@export`s do not resolve in hand-authored `.tscn` files
```gdscript
@export var destination: Marker3D          # stays null at runtime
destination = NodePath("../Marker")        # written in the .tscn -> NOT resolved
```
Verified with a minimal probe on 4.3-stable: the node export prints `<null>`
while `@export var path: NodePath` + `get_node_or_null(path)` returns the node.
**Rule:** every scene authored outside the Godot editor must export `NodePath`
and resolve it in `_ready()`. `Doorway`, `VehicleSeat` and
`ZimVehicleController.rear_*_wheel_path` all follow this. The original
controller's `VehicleWheel3D` exports were silently null, which disabled the
handbrake slide entirely.

## 2. Never put the player layer in a vehicle's `collision_mask`
`VehicleWheel3D` raycasts use the `VehicleBody3D`'s own mask — there is no
separate wheel mask in 4.3. With the player capsule in that mask, a driver
stepping out beside the car was launched to **70+ m/s** and the kombi sank a
metre into the ground, in a single physics step.
**Rule:** vehicles use `collision_mask = 5` (world | vehicle). Pedestrians are
detected by `VehiclePedestrianSensor` (Area3D, mask 2) which emits
`pedestrian_struck(player, speed)` for the future combat system.

## 3. Sync the physics transform when teleporting a body
`global_position = x` followed by re-enabling a collision shape in the same
frame can resolve penetration against the stale server transform.
**Rule:** call `PhysicsServer3D.body_set_state(get_rid(),
BODY_STATE_TRANSFORM, global_transform)` after moving, before enabling shapes.
See `PlayerController._sync_physics_transform()`.

## 4. Forward is −Z
Godot pushes a `VehicleBody3D` along **+Z** for a positive `engine_force`, but
this project (and glTF) treats −Z as forward. `ZimVehicleController` negates
throttle, and the blockout kombi puts its steering axle at −Z. Keep imported
cars facing −Z or the fleet will drive backwards.

## 5. Autoloads do not exist for `--script` main loops
`godot --headless --script res://tests/foo.gd` fails with
`Identifier not found: GameContext`. Run tests as a **scene** instead
(`tests/core_tests.tscn`), which boots autoloads exactly like the real game.

## 6. Suspension defaults matter
`wheel_rest_length` left at its 0.15 default with `suspension_travel = 0.3` and
stiffness 40 made the kombi bounce and fly. The stable blockout setup is
rest length 0.28, travel 0.25, stiffness 12, max force 8000, damping 0.6 / 0.7.

## 7. Headless verification workflow
```bash
godot --headless --path . --import                      # imports + parses all scripts
godot --headless --path . res://tests/core_tests.tscn   # gameplay regression
godot --headless --path . --quit-after 150              # boots the main scene
```
Warnings are errors in this project's GDScript settings — an inferred
`var x := some_variant.new()` will fail the import. Type it explicitly.

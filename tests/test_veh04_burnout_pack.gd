extends SceneTree
## Headless integration test suite for VEH-04 (Ex-Jap & Burnout Pack).
## Run with: godot --headless --script res://tests/test_veh04_burnout_pack.gd

const SCENE_PATH := "res://scenes/vehicles/veh04_burnout_pack.tscn"
const DATA_PATH := "res://data/vehicles/veh04_burnout_pack.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run_all_tests")


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] ", message)
	else:
		_failed += 1
		printerr("[FAIL] ", message)


func _run_all_tests() -> void:
	print("=== VEH-04 Ex-Jap & Burnout Pack Integration Tests ===")
	_test_data_manifest()
	_test_scene_and_variant_selector()
	_test_drift_physics_and_tire_smoke()

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_data_manifest() -> void:
	var abs_path := ProjectSettings.globalize_path(DATA_PATH)
	_assert(FileAccess.file_exists(abs_path), "VEH-04 data JSON exists")
	var data = JSON.parse_string(FileAccess.get_file_as_string(abs_path))
	_assert(data is Dictionary, "VEH-04 data JSON parses as Dictionary")
	if not (data is Dictionary):
		return
	_assert(data.get("pack_id") == "VEH-04", "pack_id == VEH-04")
	var variants: Dictionary = data.get("variants", {})
	for vid in ["mark_x", "altezza", "e30_gusheshe"]:
		_assert(variants.has(vid), "Manifest contains variant: " + vid)


func _test_scene_and_variant_selector() -> void:
	var packed := load(SCENE_PATH) as PackedScene
	_assert(packed != null, "veh04_burnout_pack.tscn loads")
	if packed == null:
		return

	var car := packed.instantiate() as Veh04DriftBurnoutController
	_assert(car != null, "Instantiates as Veh04DriftBurnoutController")
	root.add_child(car)

	# Critical ZimVehicleController safety rule: never include pedestrian layer (2)
	_assert((car.collision_mask & 2) == 0, "VehicleBody3D collision_mask excludes pedestrian layer 2")
	_assert(car.rear_left_wheel != null and car.rear_right_wheel != null, "Rear wheel NodePaths resolved")

	# Test all 3 variants
	_assert(car.set_variant("mark_x"), "Switches to Toyota Mark X")
	_assert(is_equal_approx(car.mass, 1550.0), "Mark X curb mass == 1550 kg")

	_assert(car.set_variant("altezza"), "Switches to Toyota Altezza")
	_assert(is_equal_approx(car.mass, 1350.0), "Altezza curb mass == 1350 kg")

	_assert(car.set_variant("e30_gusheshe"), "Switches to BMW E30 325iS Gusheshe")
	_assert(is_equal_approx(car.mass, 1147.0), "E30 Gusheshe curb mass == 1147 kg")

	car.queue_free()


func _test_drift_physics_and_tire_smoke() -> void:
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		return
	var car := packed.instantiate() as Veh04DriftBurnoutController
	root.add_child(car)

	# Slip angle calculation test (10 m/s forward, 6 m/s sideways -> ~30.96 deg)
	var slip := car.compute_slip_angle_deg(Vector3(6.0, 0.0, -10.0), Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0))
	_assert(slip > 29.0 and slip < 33.0, "Drift slip angle calculation accurate (~31 deg)")

	# Burnout & volumetric tire smoke hook test
	var smoke_l := car.get_node_or_null("SmokeEmitter_RL") as GPUParticles3D
	var smoke_r := car.get_node_or_null("SmokeEmitter_RR") as GPUParticles3D
	_assert(smoke_l != null and smoke_r != null, "Rear volumetric tire smoke GPUParticles3D nodes present")
	_assert(not smoke_l.emitting and not smoke_r.emitting, "Tire smoke off at rest")

	car.trigger_test_burnout(0.9, 1.0)
	_assert(car.get_drift_state_name() == "BURNOUT_SPIN", "Burnout state transitions to BURNOUT_SPIN")
	_assert(car.smoke_intensity >= 0.85, "Tire smoke intensity scales with burnout")
	_assert(smoke_l.emitting and smoke_r.emitting, "Both rear GPUParticles3D emitters active during burnout")

	car.queue_free()

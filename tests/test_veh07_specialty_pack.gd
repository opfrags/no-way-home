extends SceneTree
## Headless strict-typed verification suite for VEH-07 Specialty Vehicles Pack
## Run: godot --headless --script res://tests/test_veh07_specialty_pack.gd

const DATA_PATH: String = "res://data/vehicles/veh07_specialty_pack.json"
const CONTROLLER_SCRIPT_PATH: String = "res://scripts/vehicles/veh07_specialty_controller.gd"

var _failures: Array[String] = []


func _init() -> void:
	_test_manifest_json()
	_test_peugeot_504_controller()
	_test_armored_van_controller()
	_test_cargo_forklift_controller()
	_test_chivero_boat_controller()

	if _failures.is_empty():
		print("[PASS] VEH-07 Specialty Vehicles Pack: all checks passed.")
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _test_manifest_json() -> void:
	_assert_true(FileAccess.file_exists(DATA_PATH), "Missing manifest JSON: " + DATA_PATH)
	if not FileAccess.file_exists(DATA_PATH):
		return
	var raw: String = FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	_assert_true(parsed is Dictionary, "Manifest JSON root must be a Dictionary")
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed as Dictionary
	_assert_true(str(data.get("pack_id", "")) == "VEH-07", "pack_id must be VEH-07")
	_assert_true(str(data.get("setting", "")) == "Harare, Zimbabwe", "setting must be Harare, Zimbabwe")
	var vehicles: Variant = data.get("vehicles", [])
	_assert_true(vehicles is Array and (vehicles as Array).size() == 4, "Expected exactly 4 vehicles in manifest")


func _make_controller(kind: Veh07SpecialtyController.VehicleKind, vid: String) -> Veh07SpecialtyController:
	var ctrl: Veh07SpecialtyController = Veh07SpecialtyController.new()
	ctrl.vehicle_kind = kind
	ctrl.vehicle_id = vid
	ctrl._ready()
	return ctrl


func _test_peugeot_504_controller() -> void:
	var p504: Veh07SpecialtyController = _make_controller(
		Veh07SpecialtyController.VehicleKind.PEUGEOT_504, "veh07_peugeot_504"
	)
	_assert_true(p504.is_right_hand_drive, "Peugeot 504 must default to RHD for Harare, Zimbabwe")
	_assert_true(p504.passenger_capacity == 5, "Peugeot 504 bench seats must seat 5")
	p504.step_control(1.0, 0.25, 0.0, 0.5)
	_assert_true(p504.current_speed_mps > 0.0, "Peugeot 504 must accelerate forward")
	p504.set_headlamps(true)
	_assert_true(p504.headlamps_enabled, "Peugeot 504 headlamps must toggle on")
	p504.free()


func _test_armored_van_controller() -> void:
	var van: Veh07SpecialtyController = _make_controller(
		Veh07SpecialtyController.VehicleKind.ARMORED_VAN, "veh07_armored_van"
	)
	_assert_true(van.vault_locked, "Armored Van vault must start locked")
	var hp_after: float = van.apply_ballistic_damage(100.0)
	_assert_true(is_equal_approx(hp_after, 1175.0), "75% ballistic reduction on 100 dmg should leave 1175 HP")
	var breached: bool = van.breach_vault()
	_assert_true(breached and not van.vault_locked, "Armored Van vault breach must unlock vault")
	van.set_strobes(true)
	_assert_true(van.strobes_active, "Armored Van roof strobes must activate")
	van.free()


func _test_cargo_forklift_controller() -> void:
	var fl: Veh07SpecialtyController = _make_controller(
		Veh07SpecialtyController.VehicleKind.CARGO_FORKLIFT, "veh07_cargo_forklift"
	)
	_assert_true(fl.passenger_capacity == 1, "Forklift capacity must be 1 operator")
	var lifted: float = fl.set_fork_height(5.0)
	_assert_true(is_equal_approx(lifted, fl.fork_max_height_m), "Fork height must clamp to fork_max_height_m")
	var lowered: float = fl.set_fork_height(-2.0)
	_assert_true(is_equal_approx(lowered, fl.fork_min_height_m), "Fork height must clamp to fork_min_height_m")
	_assert_true(fl.attach_cargo_pallet("pallet_rgm_gold_01"), "Forklift must attach cargo pallet")
	_assert_true(not fl.attach_cargo_pallet("pallet_second"), "Forklift must reject second pallet while loaded")
	_assert_true(fl.detach_cargo_pallet() == "pallet_rgm_gold_01", "Forklift must return detached pallet ID")
	fl.free()


func _test_chivero_boat_controller() -> void:
	var boat: Veh07SpecialtyController = _make_controller(
		Veh07SpecialtyController.VehicleKind.CHIVERO_BOAT, "veh07_chivero_boat"
	)
	boat.water_level_y = 1.5
	boat.step_control(1.0, 0.3, 0.0, 0.5)
	boat._physics_process(0.5)
	_assert_true(boat.current_speed_mps > 0.0, "Lake Chivero boat must accelerate under throttle")
	_assert_true(boat.prop_spin_rad > 0.0, "Outboard propeller must spin under throttle")
	_assert_true(boat.global_position.y > 0.0, "Boat buoyancy must pull hull toward water_level_y")
	boat.free()

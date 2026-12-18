extends SceneTree
## =============================================================================
## VEH-01 — Hero Honda Fit (GE6) Headless Automated Test Suite (Godot 4.3)
## Run:
##   godot --headless --path . --script res://tests/test_veh01_honda_fit.gd
## =============================================================================

var _pass: int = 0
var _fail: int = 0


class DummyEmpTarget extends Node3D:
	var disabled_for: float = 0.0
	var pulse_origin: Vector3 = Vector3.ZERO

	func on_emp_disabled(duration_s: float, origin: Vector3) -> void:
		disabled_for = duration_s
		pulse_origin = origin


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  [PASS] " + label)
	else:
		_fail += 1
		print("  [FAIL] " + label)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== VEH-01 HERO HONDA FIT (GE6) TEST SUITE ===")

	# 1. File & Data Manifest checks
	_check(FileAccess.file_exists("res://assets/references/VEH-01/references.md"), "references.md exists")
	_check(FileAccess.file_exists("res://assets/models/vehicles/veh01_honda_fit_pbr.glb"), "veh01_honda_fit_pbr.glb exists")
	_check(FileAccess.file_exists("res://data/vehicles/veh01_honda_fit.json"), "veh01_honda_fit.json exists")
	_check(FileAccess.file_exists("res://scenes/vehicles/veh01_honda_fit.tscn"), "veh01_honda_fit.tscn exists")
	_check(FileAccess.file_exists("res://scripts/vehicles/veh01_honda_fit_controller.gd"), "veh01_honda_fit_controller.gd exists")

	var json_file := FileAccess.open("res://data/vehicles/veh01_honda_fit.json", FileAccess.READ)
	var cfg: Variant = JSON.parse_string(json_file.get_as_text()) if json_file else null
	_check(typeof(cfg) == TYPE_DICTIONARY, "veh01_honda_fit.json parses as Dictionary")
	if typeof(cfg) == TYPE_DICTIONARY:
		_check(str(cfg.get("vehicle_id", "")) == "VEH-01", "JSON vehicle_id == VEH-01")
		_check(str(cfg.get("registration_plate", "")) == "AEI 3475", "JSON Zimbabwe registration_plate == AEI 3475")
		var dims: Dictionary = cfg.get("dimensions_m", {})
		_check(absf(float(dims.get("wheelbase", 0.0)) - 2.50) < 0.02, "JSON wheelbase matches GE6 2.50 m")
		_check(absf(float(dims.get("length", 0.0)) - 3.90) < 0.05, "JSON length matches GE6 3.90 m")

	# 2. Scene instantiation & hierarchy checks
	var packed := load("res://scenes/vehicles/veh01_honda_fit.tscn") as PackedScene
	_check(packed != null, "veh01_honda_fit.tscn loads as PackedScene")
	if packed == null:
		_finish()
		return

	var car := packed.instantiate()
	root.add_child(car)
	for i in 4:
		await physics_frame

	_check(car is VehicleBody3D, "Root is VehicleBody3D")
	_check(car is ZimVehicleController, "Controller extends ZimVehicleController")
	_check(int(car.collision_layer) == 4 and int(car.collision_mask) == 5, "Collision contract: layer=4, mask=5 (never collides with player layer 2)")
	_check(car.get_node_or_null("WheelFL") is VehicleWheel3D, "WheelFL VehicleWheel3D mounted")
	_check(car.get_node_or_null("WheelFR") is VehicleWheel3D, "WheelFR VehicleWheel3D mounted")
	_check(car.get_node_or_null("WheelRL") is VehicleWheel3D, "WheelRL VehicleWheel3D mounted")
	_check(car.get_node_or_null("WheelRR") is VehicleWheel3D, "WheelRR VehicleWheel3D mounted")
	_check(car.get_node_or_null("DriverSeat") != null, "DriverSeat (RHD) mounted")
	_check(car.get_node_or_null("PassengerSeat") != null, "PassengerSeat mounted")
	_check(car.get_node_or_null("TrunkInteract") != null, "TrunkInteract mounted")
	_check(car.get_node_or_null("PedestrianSensor") != null, "PedestrianSensor mounted")
	_check(car.get_node_or_null("DriverExitMarker") is Marker3D, "DriverExitMarker mounted")
	_check(car.get_node_or_null("PassengerExitMarker") is Marker3D, "PassengerExitMarker mounted")

	# 3. EMP Coil Toggle & Discharge Tests
	_check(not bool(car.get("emp_armed")), "EMP coil starts disarmed by default")
	var blocked_pulse: Dictionary = car.call("trigger_emp_pulse")
	_check(not bool(blocked_pulse.get("fired", true)), "EMP pulse refuses to fire while disarmed")

	var armed_now: bool = bool(car.call("toggle_emp_coil"))
	_check(armed_now and bool(car.get("emp_armed")), "toggle_emp_coil() arms EMP coil")
	var emp_light := car.get_node_or_null("EMPCoilLight") as OmniLight3D
	_check(emp_light != null and emp_light.visible, "EMPCoilLight illuminates when armed")

	# Spawn an in-range and out-of-range syndicate target
	var near_target := DummyEmpTarget.new()
	near_target.add_to_group("syndicate_vehicles")
	near_target.position = Vector3(8.0, 0.0, 0.0)
	root.add_child(near_target)

	var far_target := DummyEmpTarget.new()
	far_target.add_to_group("syndicate_vehicles")
	far_target.position = Vector3(45.0, 0.0, 0.0)
	root.add_child(far_target)

	var pulse_res: Dictionary = car.call("trigger_emp_pulse")
	_check(bool(pulse_res.get("fired", false)), "trigger_emp_pulse() fires when armed")
	_check(int(pulse_res.get("affected", 0)) == 1, "EMP pulse affects exactly 1 in-range target")
	_check(near_target.disabled_for >= 11.9, "In-range target disabled for 12 s")
	_check(far_target.disabled_for == 0.0, "Out-of-range target unaffected")

	var cooldown_res: Dictionary = car.call("trigger_emp_pulse")
	_check(not bool(cooldown_res.get("fired", true)) and str(cooldown_res.get("reason", "")) == "cooldown", "EMP cooldown prevents instant re-fire")

	# 4. Trunk Stash Open/Close & Inventory Hook Tests
	_check(not bool(car.get("is_trunk_open")), "Trunk starts closed")
	var opened: bool = bool(car.call("toggle_trunk"))
	_check(opened and bool(car.get("is_trunk_open")), "toggle_trunk() opens rear hatch & stash")

	var default_items: Array = car.call("get_stash_items")
	_check(default_items.size() == 3, "Trunk stash loads 3 default hero items (CZ-75 + 2 disguises)")
	var weapons: Array = car.call("get_stash_items", "weapon")
	_check(weapons.size() == 1 and str(weapons[0].get("item_id", "")) == "wpn_cz75_worn", "Weapon category filter returns Worn CZ-75")

	var stored_ok: bool = bool(car.call("store_stash_item", "wpn_suppressor_mk1", "mod", "Bheki Mk. I Oil-Filter Suppressor", 1))
	_check(stored_ok and (car.call("get_stash_items") as Array).size() == 4, "store_stash_item() adds new item to trunk stash")

	var withdrawn: Dictionary = car.call("withdraw_stash_item", "wpn_cz75_worn", 1)
	_check(str(withdrawn.get("item_id", "")) == "wpn_cz75_worn" and int(withdrawn.get("quantity", 0)) == 1, "withdraw_stash_item() removes and returns Worn CZ-75")
	_check((car.call("get_stash_items", "weapon") as Array).is_empty(), "Weapon slot empty after withdrawing CZ-75")

	# 5. Seamless Enter/Exit Seat Hook Tests (RHD Driver + Front Passenger)
	var munashe := Node3D.new()
	var tariro := Node3D.new()
	root.add_child(munashe)
	root.add_child(tariro)

	var seat1: String = str(car.call("enter_vehicle", munashe, "driver", "p1_"))
	_check(seat1 == "driver" and bool(car.get("is_occupied")), "Munashe enters RHD driver seat & sets is_occupied=true")
	_check(not bool(car.get("is_trunk_open")), "Entering driver seat auto-closes open trunk")

	var seat2: String = str(car.call("enter_vehicle", tariro, "passenger_front", "p2_"))
	_check(seat2 == "passenger_front", "Tariro enters front passenger seat cleanly")

	var exit_pos_driver: Vector3 = car.call("exit_vehicle", munashe)
	_check(not bool(car.get("is_occupied")), "Driver exit clears is_occupied")
	_check(exit_pos_driver.x > 1.2, "RHD Driver exits safely to +X side clear of wheels")

	var exit_pos_pass: Vector3 = car.call("exit_vehicle", tariro)
	_check(exit_pos_pass.x < -1.2, "Front Passenger exits safely to -X side clear of wheels")

	_finish()


func _finish() -> void:
	print("VEH01_HONDA_FIT_TESTS_%s (%d passed, %d failed)" % ["OK" if _fail == 0 else "FAIL", _pass, _fail])
	quit(0 if _fail == 0 else 1)

extends SceneTree

## Headless unit tests for WPN-05 (Tendai's Bench-Tech & Non-Lethal Toolkit)
## Run via: godot --headless --script res://tests/test_wpn05_bench_tech.gd

const ControllerScript := preload("res://scripts/weapons/wpn05_bench_tech_controller.gd")

var _failures: Array[String] = []
var _passed: int = 0


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failures.append("FAIL: " + msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failures.append("FAIL: %s (expected=%s actual=%s)" % [msg, str(expected), str(actual)])


func _initialize() -> void:
	_test_tool_wheel_and_specs()
	_test_battery_and_recharge()
	_test_rfid_and_induction_cloners()
	_test_capacitor_taser_cooldown()
	_test_emp_coil_pulse_radius()
	_test_diesel_sabotage_m12_loc08()

	if _failures.is_empty():
		print("[WPN-05 TESTS] ALL PASSED (%d assertions)" % _passed)
		quit(0)
	else:
		for f: String in _failures:
			push_error(f)
			print(f)
		print("[WPN-05 TESTS] FAILED (%d failures, %d passed)" % [_failures.size(), _passed])
		quit(1)


func _make_ctrl() -> Wpn05BenchTechController:
	var ctrl: Wpn05BenchTechController = ControllerScript.new()
	ctrl.load_toolkit_data("res://data/weapons/wpn05_bench_tech.json")
	return ctrl


func _test_tool_wheel_and_specs() -> void:
	var ctrl: Wpn05BenchTechController = _make_ctrl()
	_assert_eq(ctrl.get_active_tool_id(), Wpn05BenchTechController.ToolId.MICRO_SOLDERING_IRON, "Default active tool is Micro-Soldering Iron")
	var cycled: Wpn05BenchTechController.ToolId = ctrl.cycle_tool(-1)
	_assert_eq(cycled, Wpn05BenchTechController.ToolId.DIESEL_SABOTAGE_KIT, "Cycle -1 wraps to Diesel Sabotage Kit")
	cycled = ctrl.cycle_tool(1)
	_assert_eq(cycled, Wpn05BenchTechController.ToolId.MICRO_SOLDERING_IRON, "Cycle +1 wraps back to Micro-Soldering Iron")
	_assert_true(ctrl.select_tool(Wpn05BenchTechController.ToolId.TITANIUM_SPUDGER), "Select Titanium Spudger succeeds")
	var spudger_spec: Dictionary = ctrl.get_tool_spec(Wpn05BenchTechController.ToolId.TITANIUM_SPUDGER)
	_assert_eq(str(spudger_spec.get("id", "")), "titanium_spudger", "Spudger spec ID matches")
	ctrl.free()


func _test_battery_and_recharge() -> void:
	var ctrl: Wpn05BenchTechController = _make_ctrl()
	# Discharge taser 4 times (25% each) across cooldowns to deplete battery
	for i: int in range(4):
		var res: Dictionary = ctrl.fire_capacitor_taser("guard_%d" % i, 1.0)
		_assert_true(bool(res.get("ok", false)), "Taser discharge #%d succeeds" % i)
		ctrl.step_simulation(5.0)
	_assert_eq(ctrl.get_charge_state(Wpn05BenchTechController.ToolId.CAPACITOR_TASER), Wpn05BenchTechController.ChargeState.DEPLETED, "Taser reaches DEPLETED after 4 discharges")
	var fail_res: Dictionary = ctrl.fire_capacitor_taser("guard_5", 1.0)
	_assert_eq(str(fail_res.get("reason", "")), "low_battery", "Depleted taser refuses to fire")
	ctrl.recharge_all_usb_c(5.0)
	_assert_true(ctrl.get_battery_pct(Wpn05BenchTechController.ToolId.CAPACITOR_TASER) >= 50.0, "USB-C recharge restores taser battery")
	ctrl.free()


func _test_rfid_and_induction_cloners() -> void:
	var ctrl: Wpn05BenchTechController = _make_ctrl()
	_assert_true(ctrl.start_rfid_clone("badge_highlands_security_01", 1), "RFID clone starts")
	ctrl.step_simulation(1.6)
	_assert_true(ctrl.is_rfid_cloning(), "RFID clone still running halfway")
	_assert_true(ctrl.get_rfid_clone_progress() >= 0.45, "RFID clone progress advances")
	ctrl.step_simulation(2.0)
	_assert_true(not ctrl.is_rfid_cloning(), "RFID clone finishes")
	_assert_true(ctrl.has_cloned_badge("badge_highlands_security_01"), "Cloned badge cached")

	_assert_true(ctrl.start_induction_clone("transponder_hilux_convoy", 125), "Induction cloner starts")
	ctrl.step_simulation(4.2)
	_assert_true(ctrl.has_cloned_transponder("transponder_hilux_convoy"), "Cloned transponder cached")
	ctrl.free()


func _test_capacitor_taser_cooldown() -> void:
	var ctrl: Wpn05BenchTechController = _make_ctrl()
	var far_res: Dictionary = ctrl.fire_capacitor_taser("guard_far", 3.2)
	_assert_eq(str(far_res.get("reason", "")), "out_of_range", "Taser rejects target beyond 1.6m range")
	var hit_res: Dictionary = ctrl.fire_capacitor_taser("guard_close", 1.1)
	_assert_true(bool(hit_res.get("ok", false)) and bool(hit_res.get("non_lethal", false)), "Taser stuns close target non-lethally")
	var cd_res: Dictionary = ctrl.fire_capacitor_taser("guard_close_2", 1.1)
	_assert_eq(str(cd_res.get("reason", "")), "cooldown", "Taser enforces cooldown")
	ctrl.step_simulation(4.6)
	_assert_eq(ctrl.get_cooldown_remaining_s(Wpn05BenchTechController.ToolId.CAPACITOR_TASER), 0.0, "Taser cooldown clears after 4.6s")
	ctrl.free()


func _test_emp_coil_pulse_radius() -> void:
	var ctrl: Wpn05BenchTechController = _make_ctrl()
	_assert_eq(ctrl.get_emp_pulse_radius_m(), 6.5, "EMP pulse radius is 6.5m")
	_assert_true(ctrl.deploy_emp_coil(Vector3(10.0, 0.8, -5.0), "LandCruiser_Hood"), "EMP coil deploys on hood")
	var targets: Array[Dictionary] = [
		{"id": "vehicle_ecu_01", "position": Vector3(11.0, 0.8, -5.0)},
		{"id": "gate_cam_02", "position": Vector3(15.5, 2.0, -5.0)},
		{"id": "distant_drone_03", "position": Vector3(25.0, 4.0, -5.0)},
	]
	var affected: Array[String] = ctrl.trigger_emp_pulse(targets)
	_assert_eq(affected.size(), 2, "EMP hits exactly 2 targets within 6.5m radius")
	_assert_true(affected.has("vehicle_ecu_01") and affected.has("gate_cam_02"), "EMP affects inside-radius targets")
	_assert_true(not affected.has("distant_drone_03"), "EMP ignores outside-radius target")
	ctrl.free()


func _test_diesel_sabotage_m12_loc08() -> void:
	var ctrl: Wpn05BenchTechController = _make_ctrl()
	var wrong_states: Array[String] = ["GRID_NORMAL"]
	_assert_true(not ctrl.begin_diesel_sabotage("Socket_M12_GeneratorFuelValve", wrong_states), "Rejects sabotage when 60kVA genset not online")
	var valid_states: Array[String] = ["GRID_NORMAL", "GENSET_60KVA_ONLINE"]
	_assert_true(ctrl.begin_diesel_sabotage("Socket_M12_GeneratorFuelValve", valid_states), "Starts M12/LOC-08 diesel sabotage on valid socket")
	ctrl.step_simulation(4.6)
	_assert_true(ctrl.is_generator_blackout_active(), "90s generator blackout activates upon sabotage completion")
	_assert_true(ctrl.get_blackout_remaining_s() > 89.0, "Blackout timer starts at ~90s")
	ctrl.step_simulation(90.5)
	_assert_true(not ctrl.is_generator_blackout_active(), "Blackout timer ends after 90s")
	ctrl.free()

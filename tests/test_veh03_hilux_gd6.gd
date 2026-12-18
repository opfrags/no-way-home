# ==============================================================================
# VEH-03: Syndicate White Toyota Hilux 2.8 GD-6 Twin-Cab Unit & Smoke Test
# Validates:
#   1. veh03_hilux_gd6.tscn loads & instantiates as Veh03HiluxGd6Controller (HarareVehicle)
#   2. data/vehicles/veh03_hilux_gd6.json loads cleanly with VEH-03 metadata
#   3. 4 VehicleWheel3D nodes, FuelFlapAnchor, FuelFlapInteractArea & BullbarSpot lights present
#   4. Tier 1-3 Shadow Heat AI transitions (IDLE -> TIER1_SURVEILLANCE -> TIER2_SILENT_BOXIN ->
#      TIER3_VIPERS_SWEEP) + air-gap RF trace defeat + bullbar spotlight gating
#   5. Interactable fuel flap open/close/sabotage -> pursuit engine stall & neutralization
#
# Run headless:
#   godot --headless --path . --script res://tests/test_veh03_hilux_gd6.gd
# ==============================================================================
extends SceneTree

const HiluxControllerScript = preload("res://scripts/vehicles/veh03_hilux_gd6_controller.gd")
const HILUX_SCENE_PATH: String = "res://scenes/vehicles/veh03_hilux_gd6.tscn"

var _checks: int = 0
var _failures: int = 0
var _ran: bool = false


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("[PASS] ", label)
	else:
		_failures += 1
		printerr("[FAIL] ", label)


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	print("=== VEH-03 Syndicate Toyota Hilux GD-6 Unit & Smoke Test ===")
	_check(ResourceLoader.exists(HILUX_SCENE_PATH), "VEH-03 scene exists: %s" % HILUX_SCENE_PATH)
	var packed := ResourceLoader.load(HILUX_SCENE_PATH) as PackedScene
	_check(packed != null, "VEH-03 PackedScene loads")
	if packed != null:
		var inst := packed.instantiate()
		_check(inst is HiluxControllerScript, "Root uses Veh03HiluxGd6Controller")
		if inst is HiluxControllerScript:
			root.add_child(inst)
			_test_structure_and_data(inst)
			_test_shadow_heat_tiers(inst)
			_test_fuel_flap_sabotage(inst)
			inst.free()
		elif inst != null:
			inst.free()

	print("\nVEH-03 Summary: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("VEH03_HILUX_GD6_TEST_OK")
	quit(0 if _failures == 0 else 1)
	return true


func _test_structure_and_data(veh: Node3D) -> void:
	var data: Dictionary = veh.get("vehicle_data")
	_check(str(data.get("veh_task_id", "")) == "VEH-03", "JSON data loaded with veh_task_id == VEH-03")
	_check(veh.get_node_or_null("FuelFlapAnchor") is Marker3D, "FuelFlapAnchor Marker3D present")
	_check(veh.get_node_or_null("FuelFlapInteractArea") is Area3D, "FuelFlapInteractArea Area3D present")
	_check(veh.get_node_or_null("BullbarSpotLeft") is SpotLight3D, "BullbarSpotLeft SpotLight3D present")
	_check(veh.get_node_or_null("BullbarSpotRight") is SpotLight3D, "BullbarSpotRight SpotLight3D present")
	for wn in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		_check(veh.get_node_or_null(wn) is VehicleWheel3D, "4x4 VehicleWheel3D present: %s" % wn)


func _test_shadow_heat_tiers(veh: Node3D) -> void:
	var mode_log: Array[String] = []
	veh.connect("shadow_heat_mode_changed", func(_tier: int, mname: String) -> void:
		mode_log.append(mname)
	)

	veh.call("apply_shadow_heat_tier", 1)
	_check(str(veh.call("get_pursuit_mode_name")) == "TIER1_SURVEILLANCE", "Tier 1 enters TIER1_SURVEILLANCE")
	_check(not bool(veh.get("bullbar_spots_active")), "Tier 1 keeps bullbar LED spots off")

	veh.call("apply_shadow_heat_tier", 2, Vector3(40, 0, -20))
	_check(str(veh.call("get_pursuit_mode_name")) == "TIER2_SILENT_BOXIN", "Tier 2 enters TIER2_SILENT_BOXIN")
	_check(not bool(veh.get("bullbar_spots_active")), "Tier 2 silent cordon keeps bullbar spots off")
	_check(is_equal_approx(float(veh.call("get_active_speed_cap_kmh")), 78.0), "Tier 2 speed cap is 78 km/h")

	veh.call("apply_shadow_heat_tier", 3, Vector3(120, 0, -80))
	_check(str(veh.call("get_pursuit_mode_name")) == "TIER3_VIPERS_SWEEP", "Tier 3 enters TIER3_VIPERS_SWEEP")
	_check(bool(veh.get("bullbar_spots_active")), "Tier 3 activates bullbar LED spotlights")
	_check(bool(veh.get("rf_trace_locked")), "Tier 3 locks RF trace when player is not in air-gap mode")

	veh.call("set_player_air_gap_mode", true)
	_check(not bool(veh.get("rf_trace_locked")), "Air-gap mode breaks Tier 3 RF trace lock")
	_check(mode_log.size() >= 3, "shadow_heat_mode_changed emitted across Tier 1-3 transitions")


func _test_fuel_flap_sabotage(veh: Node3D) -> void:
	var sabotaged_events: Array[String] = []
	var stalled_flag := [false]
	veh.connect("fuel_flap_sabotaged", func(contam: String, _actor: String) -> void:
		sabotaged_events.append(contam)
	)
	veh.connect("engine_stalled_by_sabotage", func() -> void:
		stalled_flag[0] = true
	)

	_check(bool(veh.call("open_fuel_flap")), "open_fuel_flap() opens left-rear fuel flap")
	_check(bool(veh.call("sabotage_fuel_tank", "munashe", "water_sugar_slurry")), "sabotage_fuel_tank() contaminates fuel tank")
	_check(sabotaged_events.size() == 1 and sabotaged_events[0] == "water_sugar_slurry", "fuel_flap_sabotaged signal emitted")

	veh.call("advance_sabotage_timer", 8.5)
	_check(bool(veh.get("engine_stalled")), "Engine stalls after sabotage delay during pursuit")
	_check(stalled_flag[0], "engine_stalled_by_sabotage signal emitted")
	_check(str(veh.call("get_pursuit_mode_name")) == "DISABLED_SABOTAGED", "Pursuit mode transitions to DISABLED_SABOTAGED")
	_check(is_equal_approx(float(veh.call("get_active_speed_cap_kmh")), 0.0), "Stalled vehicle speed cap drops to 0 km/h")

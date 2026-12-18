# ==============================================================================
# LOC-04: ZoneRoot_IndustrialEast Unit & Smoke Test
# Validates:
#   1. All 3 precinct scenes + ZoneRoot_IndustrialEast load & instantiate cleanly
#   2. Controller wiring (Zone, FillerStripper, BhekiBench, 3x MsasaValves, OptionalGlbMounts)
#   3. All 10 mission sockets (M03, M04, M10, M12, M24, M29, S05_01..S05_04) in manifest & scene
#   4. VEH-05 Bay 2 bowser anchor & WPN-04 suppressor socket presence
#   5. Msasa Bay 2 valve sabotage transitions, pressure drop, hazard alarm & 3-valve completion
#   6. Bheki foundry bench Mk.I (4-shot) & Mk.II (10-shot) craft state, forge glow & ZESA gating
#   7. Zero filler meshes in shipped scenes & IndustrialEastFillerStripper runtime stripping
#
# Run headless:
#   godot --headless --path . --script res://tests/test_loc04_industrial_east.gd
# ==============================================================================
extends SceneTree

const ZoneControllerScript = preload("res://scripts/world/industrial_east_loc04/industrial_east_zone_controller.gd")
const FillerStripperScript = preload("res://scripts/world/industrial_east_loc04/industrial_east_filler_stripper.gd")
const BhekiBenchScript = preload("res://scripts/world/industrial_east_loc04/bheki_foundry_bench.gd")
const FuelValveScript = preload("res://scripts/world/industrial_east_loc04/msasa_fuel_valve_sabotage.gd")
const OptionalGlbMountScript = preload("res://scripts/world/industrial_east_loc04/industrial_east_optional_glb_mount.gd")

const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/industrial_east_loc04/zone_root_industrial_east.tscn"
const PRECINCT_SCENES: Dictionary = {
	"GranitesideYardsPrecinct": "res://scenes/world/zones/industrial_east_loc04/graniteside_yards_precinct.tscn",
	"BhekiFoundryInterior": "res://scenes/world/zones/industrial_east_loc04/bheki_foundry_interior.tscn",
	"MsasaFuelDepotPrecinct": "res://scenes/world/zones/industrial_east_loc04/msasa_fuel_depot_precinct.tscn",
}
const REQUIRED_MISSIONS: Array[String] = [
	"M03", "M04", "M10", "M12", "M24", "M29",
	"S05_01", "S05_02", "S05_03", "S05_04",
]
const FORBIDDEN_FILLER_PREFIXES: Array[String] = [
	"IndustrialEast_Filler", "Graniteside_Filler", "Msasa_Filler",
	"FillerBlock", "Placeholder_", "Blockout_", "LegacyIndustrial_", "Greybox_",
]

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

	print("=== LOC-04 Industrial East Unit & Smoke Test ===")
	_test_precinct_scenes()
	var zone_root: Node3D = _test_zone_root_wiring()
	if zone_root != null:
		_test_mission_sockets_and_anchors(zone_root)
		_test_zesa_industrial_feeder(zone_root)
		_test_bheki_foundry_bench(zone_root)
		_test_msasa_valve_sabotage(zone_root)
		_test_zero_filler_and_stripper(zone_root)
		zone_root.free()

	print("\nLOC-04 Summary: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
	return true


func _test_precinct_scenes() -> void:
	for precinct_name: String in PRECINCT_SCENES.keys():
		var path: String = PRECINCT_SCENES[precinct_name]
		_check(ResourceLoader.exists(path), "Precinct path exists: %s" % path)
		var packed := ResourceLoader.load(path) as PackedScene
		_check(packed != null, "Precinct PackedScene loads: %s" % precinct_name)
		if packed != null:
			var inst := packed.instantiate()
			_check(inst != null and inst is Node3D, "Precinct instantiates as Node3D: %s" % precinct_name)
			if inst != null:
				inst.free()


func _test_zone_root_wiring() -> Node3D:
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_IndustrialEast scene exists")
	var packed := ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_IndustrialEast PackedScene loads")
	if packed == null:
		return null

	var inst := packed.instantiate()
	_check(inst is ZoneControllerScript, "ZoneRoot_IndustrialEast uses IndustrialEastZoneController")
	if not (inst is ZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var precinct_root: Node = ctrl.get_node_or_null(ctrl.get("precinct_sockets_path"))
	var nav_region: Node = ctrl.get_node_or_null(ctrl.get("nav_region_path"))

	_check(stripper is FillerStripperScript, "FillerStripper wired (IndustrialEastFillerStripper)")
	_check(precinct_root != null, "PrecinctSockets container present")
	_check(nav_region is NavigationRegion3D, "IndustrialEastNavMesh NavigationRegion3D present")

	if precinct_root != null:
		for precinct_name: String in PRECINCT_SCENES.keys():
			_check(precinct_root.get_node_or_null(precinct_name) != null, "Precinct instanced under PrecinctSockets: %s" % precinct_name)

		var gran_model := precinct_root.get_node_or_null("GranitesideYardsPrecinct/GranitesideFoundryModel")
		var msasa_model := precinct_root.get_node_or_null("MsasaFuelDepotPrecinct/MsasaFuelDepotModel")
		_check(gran_model is OptionalGlbMountScript, "GranitesideFoundryModel uses IndustrialEastOptionalGlbMount")
		_check(msasa_model is OptionalGlbMountScript, "MsasaFuelDepotModel uses IndustrialEastOptionalGlbMount")

	return ctrl


func _test_mission_sockets_and_anchors(ctrl: Node3D) -> void:
	var manifest: Dictionary = ctrl.call("get_manifest")
	_check(not manifest.is_empty() and str(manifest.get("zone_id", "")) == "LOC-04", "Manifest loaded with zone_id LOC-04")
	var anchors: Dictionary = manifest.get("mission_anchors", {})

	for mission_id: String in REQUIRED_MISSIONS:
		_check(anchors.has(mission_id), "Manifest contains mission anchor: %s" % mission_id)
		var marker: Variant = ctrl.call("find_mission_socket_marker", mission_id)
		_check(marker != null and marker is Marker3D, "Scene Marker3D socket present for mission: %s" % mission_id)

	var bowser_anchor: Variant = ctrl.call("get_veh05_bowser_anchor")
	_check(bowser_anchor != null and bowser_anchor is Marker3D, "VEH-05 Bay 2 bowser anchor Marker3D present")
	if bowser_anchor is Marker3D:
		var m := bowser_anchor as Marker3D
		_check(str(m.get_meta(&"vehicle_id", "")) == "VEH-05", "Bowser anchor metadata vehicle_id == VEH-05")
		_check(str(m.get_meta(&"bay_id", "")) == "bay_2", "Bowser anchor metadata bay_id == bay_2")

	var bench: Variant = ctrl.call("get_bheki_bench")
	_check(bench != null and bench is BhekiBenchScript, "BhekiFoundryBench present in scene")
	if bench is Node3D:
		var wpn_socket: Variant = bench.call("get_suppressor_socket")
		_check(wpn_socket != null and wpn_socket is Marker3D, "WPN-04 suppressor crafting Marker3D socket present")
		if wpn_socket is Marker3D:
			_check(str((wpn_socket as Marker3D).get_meta(&"weapon_id", "")) == "WPN-04", "WPN-04 socket metadata weapon_id == WPN-04")


func _test_zesa_industrial_feeder(ctrl: Node3D) -> void:
	var zesa_lights := get_nodes_in_group(&"industrial_east_zesa_lights")
	_check(zesa_lights.size() >= 6, "At least 6 ZESA industrial lights registered (found %d)" % zesa_lights.size())

	ctrl.call("set_district_power", "industrial_east_feeder", false)
	var all_off := true
	for l in zesa_lights:
		if l is Light3D and (l as Light3D).visible:
			all_off = false
	_check(all_off, "All industrial_east_zesa_lights extinguished on ZESA blackout")
	_check(is_equal_approx(float(ctrl.call("get_effective_noise_floor_db", "bheki_foundry_interior")), 63.0), "Foundry blackout noise floor drops to 63.0 dB")

	ctrl.call("set_district_power", "industrial_east_feeder", true)
	var all_on := true
	for l in zesa_lights:
		if l is Light3D and not (l as Light3D).visible:
			all_on = false
	_check(all_on, "All industrial_east_zesa_lights restored when ZESA returns")
	_check(is_equal_approx(float(ctrl.call("get_effective_noise_floor_db", "bheki_foundry_interior")), 71.0), "Foundry powered noise floor restored to 71.0 dB")


func _test_bheki_foundry_bench(ctrl: Node3D) -> void:
	var bench: Node3D = ctrl.call("get_bheki_bench") as Node3D
	if bench == null:
		return

	var completed_events: Array[Dictionary] = []
	bench.connect(&"craft_completed", func(tier: int, shots: int) -> void:
		completed_events.append({"tier": tier, "shots": shots})
	)

	# Mk.I Oil-Filter (4 shots) works even during ZESA blackout
	ctrl.call("on_zesa_grid_state_changed", false)
	_check(bool(bench.get("forge_lit")), "Coal forge remains lit during ZESA blackout")
	_check(not bool(bench.call("can_craft_tier", BhekiBenchScript.SuppressorTier.MK2_MACHINED_MONOCORE)), "Mk.II lathe craft blocked during ZESA blackout")
	_check(bool(bench.call("start_craft", BhekiBenchScript.SuppressorTier.MK1_OIL_FILTER)), "Mk.I Oil-Filter craft starts during ZESA blackout")
	_check(int(bench.get("state")) == BhekiBenchScript.CraftState.CRAFTING_MK1, "Bench enters CRAFTING_MK1 state")
	var active_energy: float = float(bench.call("get_current_forge_energy"))
	_check(active_energy > float(bench.get("idle_forge_energy")), "Forge glow energy boosts during crafting")
	bench.call("advance_craft", 4.0)
	_check(int(bench.get("state")) == BhekiBenchScript.CraftState.MK1_READY, "Bench transitions to MK1_READY after 4s")
	var mk1_item: Dictionary = bench.call("claim_suppressor")
	_check(int(mk1_item.get("durability_shots", 0)) == 4 and str(mk1_item.get("weapon_id", "")) == "WPN-04", "Claimed Mk.I suppressor has 4-shot durability")
	_check(int(bench.get("state")) == BhekiBenchScript.CraftState.IDLE, "Bench returns to IDLE after claiming Mk.I")

	# Mk.II Machined Monocore (10 shots) requires ZESA power
	ctrl.call("on_zesa_grid_state_changed", true)
	_check(bool(bench.call("start_craft", BhekiBenchScript.SuppressorTier.MK2_MACHINED_MONOCORE)), "Mk.II Machined Monocore craft starts when ZESA powered")
	bench.call("advance_craft", 8.0)
	_check(int(bench.get("state")) == BhekiBenchScript.CraftState.MK2_READY, "Bench transitions to MK2_READY after 8s")
	var mk2_item: Dictionary = bench.call("claim_suppressor")
	_check(int(mk2_item.get("durability_shots", 0)) == 10, "Claimed Mk.II suppressor has 10-shot durability")
	_check(completed_events.size() == 2, "craft_completed emitted twice (Mk.I & Mk.II)")


func _test_msasa_valve_sabotage(ctrl: Node3D) -> void:
	var valves: Array = ctrl.call("get_msasa_valves")
	_check(valves.size() == 3, "Exactly 3 Msasa Bay 2 sabotagable fuel valves present (found %d)" % valves.size())
	if valves.size() != 3:
		return

	var alarm_events: Array[Dictionary] = []
	var completed_flag: Array[bool] = [false]
	ctrl.connect(&"depot_hazard_alarm_changed", func(active: bool, count: int) -> void:
		alarm_events.append({"active": active, "count": count})
	)
	ctrl.connect(&"bay2_sabotage_completed", func() -> void:
		completed_flag[0] = true
	)

	# Full state transition test on Valve 1
	var v0: Node3D = valves[0] as Node3D
	var v0_alarms: Array[String] = []
	v0.connect(&"hazard_alarm_triggered", func(vid: String, _bid: String, _p: float) -> void:
		v0_alarms.append(vid)
	)
	_check(int(v0.get("state")) == FuelValveScript.ValveState.SEALED, "Valve 1 starts SEALED")
	_check(bool(v0.call("begin_sabotage")), "Valve 1 begin_sabotage succeeds")
	_check(int(v0.get("state")) == FuelValveScript.ValveState.TAMPERING, "Valve 1 enters TAMPERING")
	v0.call("advance_sabotage", 1.5)
	_check(float(v0.get("current_pressure_bar")) < float(v0.get("nominal_pressure_bar")), "Valve 1 pressure drops during tampering")
	v0.call("advance_sabotage", 1.5)
	_check(int(v0.get("state")) == FuelValveScript.ValveState.SABOTAGED, "Valve 1 enters SABOTAGED after 3.0s")
	_check(bool(v0.get("hazard_alarm_active")) and v0_alarms.size() == 1, "Valve 1 triggers hazard_alarm_triggered signal")
	var beacon := v0.get_node_or_null("HazardBeaconLight")
	_check(beacon is OmniLight3D and (beacon as OmniLight3D).visible, "Valve 1 HazardBeaconLight turns visible on alarm")
	_check(bool(v0.call("vent_line")), "Valve 1 transitions SABOTAGED -> VENTED")
	_check(is_equal_approx(float(v0.get("current_pressure_bar")), 0.0), "Valve 1 pressure reaches 0.0 bar when VENTED")

	# Sabotage remaining 2 valves to trigger bay2_sabotage_completed
	(valves[1] as Node3D).call("complete_sabotage")
	(valves[2] as Node3D).call("complete_sabotage")
	_check(int(ctrl.call("get_sabotaged_valve_count")) == 3, "Zone controller reports 3/3 valves sabotaged")
	_check(completed_flag[0], "Zone controller emitted bay2_sabotage_completed when all 3 valves sabotaged")
	_check(not alarm_events.is_empty() and bool(ctrl.get("depot_hazard_alarm_active")), "Zone depot_hazard_alarm_active is true")


func _test_zero_filler_and_stripper(ctrl: Node3D) -> void:
	# Verify zero filler or primitive blockout nodes exist inside shipped ZoneRoot_IndustrialEast
	var filler_found := 0
	var stack: Array[Node] = [ctrl]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for prefix in FORBIDDEN_FILLER_PREFIXES:
			if n.name.begins_with(prefix):
				filler_found += 1
		if n.is_in_group(&"industrial_east_filler") or n.is_in_group(&"legacy_placeholder") or n.is_in_group(&"blockout_mesh"):
			filler_found += 1
		for c in n.get_children():
			stack.append(c)
	_check(filler_found == 0, "Zero legacy filler/placeholder nodes in shipped ZoneRoot_IndustrialEast (found %d)" % filler_found)

	# Verify runtime stripper removes injected fillers outside protected zone root
	var filler_a := Node3D.new()
	filler_a.name = "Placeholder_OldWarehouse"
	filler_a.position = Vector3(10.0, 0.0, 10.0)
	root.add_child(filler_a)

	var filler_b := Node3D.new()
	filler_b.name = "Greybox_FuelTank"
	filler_b.position = Vector3(-25.0, 0.0, 5.0)
	root.add_child(filler_b)

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var stripped_count: int = int(stripper.call("strip_legacy_fillers"))
	_check(stripped_count == 2, "IndustrialEastFillerStripper stripped 2 injected legacy fillers (got %d)" % stripped_count)
	_check(is_instance_valid(ctrl) and ctrl.get_child_count() >= 3, "Protected ZoneRoot_IndustrialEast untouched by filler stripper")

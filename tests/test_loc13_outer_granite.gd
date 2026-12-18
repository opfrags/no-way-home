# ==============================================================================
# LOC-13: ZoneRoot_OuterGranite Unit & Smoke Test
# Validates:
#   1. All 4 precinct scenes load & instantiate cleanly as Node3D
#   2. ZoneRoot_OuterGranite mounts all 4 precincts, FillerStripper & manifest JSON
#   3. All 7 mission sockets (M04, M18, M19, M20, S01_02, S01_03, S01_04) in manifest & scene
#   4. ZESA grid blackout toggles all outer_granite_zesa_lights and triggers tollgate fail-open
#   5. MazoweTollgateBoomController: toll payment raise, lockdown block, boom angle & collider toggle
#   6. OuterGraniteFillerStripper: strips in-bounds placeholders, preserves zone landmarks
#
# Run headless:
#   godot --headless --path . --script res://tests/test_loc13_outer_granite.gd
# ==============================================================================
extends SceneTree

const ZoneControllerScript = preload("res://scripts/world/outer_granite_loc13/outer_granite_zone_controller.gd")
const BoomControllerScript = preload("res://scripts/world/outer_granite_loc13/mazowe_tollgate_boom_controller.gd")
const FillerStripperScript = preload("res://scripts/world/outer_granite_loc13/outer_granite_filler_stripper.gd")

const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/outer_granite_loc13/zone_root_outer_granite.tscn"
const PRECINCT_SCENES: Dictionary = {
	"HarareKopjeOverlookPrecinct": "res://scenes/world/zones/outer_granite_loc13/harare_kopje_overlook_precinct.tscn",
	"EpworthDomboshavaGranitePrecinct": "res://scenes/world/zones/outer_granite_loc13/epworth_domboshava_granite_precinct.tscn",
	"MabvukuQuarryPrecinct": "res://scenes/world/zones/outer_granite_loc13/mabvuku_quarry_precinct.tscn",
	"MazoweTollgatePrecinct": "res://scenes/world/zones/outer_granite_loc13/mazowe_tollgate_precinct.tscn",
}
const REQUIRED_MISSIONS: Array[String] = ["M04", "M18", "M19", "M20", "S01_02", "S01_03", "S01_04"]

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

	print("=== LOC-13 Outer Granite Unit & Smoke Test ===")
	_test_precinct_scenes()
	var zone_root: Node3D = _test_zone_root_wiring()
	if zone_root != null:
		_test_mission_sockets(zone_root)
		_test_zesa_and_tollgate_booms(zone_root)
		_test_filler_stripper(zone_root)
		zone_root.free()

	print("\nLOC-13 Summary: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("LOC13_OUTER_GRANITE_TEST_OK")
	quit(0 if _failures == 0 else 1)
	return true


func _test_precinct_scenes() -> void:
	for precinct_name: String in PRECINCT_SCENES.keys():
		var path: String = PRECINCT_SCENES[precinct_name]
		_check(ResourceLoader.exists(path), "Precinct scene exists: %s" % path)
		var packed := ResourceLoader.load(path) as PackedScene
		_check(packed != null, "Precinct PackedScene loads: %s" % precinct_name)
		if packed != null:
			var inst := packed.instantiate()
			_check(inst != null and inst is Node3D, "Precinct instantiates as Node3D: %s" % precinct_name)
			if inst != null:
				inst.free()


func _test_zone_root_wiring() -> Node3D:
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_OuterGranite scene exists")
	var packed := ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_OuterGranite PackedScene loads")
	if packed == null:
		return null

	var inst := packed.instantiate()
	_check(inst is ZoneControllerScript, "ZoneRoot_OuterGranite uses OuterGraniteZoneController")
	if not (inst is ZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var precinct_root: Node = ctrl.get_node_or_null(ctrl.get("precinct_sockets_path"))
	var manifest: Dictionary = ctrl.get("manifest_data")

	_check(stripper is FillerStripperScript, "FillerStripper wired (OuterGraniteFillerStripper)")
	_check(precinct_root != null, "PrecinctSockets container present")
	_check(str(manifest.get("zone_id", "")) == "LOC-13", "Manifest loaded with zone_id == LOC-13")

	if precinct_root != null:
		for precinct_name: String in PRECINCT_SCENES.keys():
			_check(
				precinct_root.get_node_or_null(precinct_name) != null,
				"Precinct instanced under PrecinctSockets: %s" % precinct_name
			)

	return ctrl


func _test_mission_sockets(ctrl: Node3D) -> void:
	var manifest: Dictionary = ctrl.get("manifest_data")
	var missions_dict: Dictionary = manifest.get("missions", {}) as Dictionary

	for mission_id: String in REQUIRED_MISSIONS:
		_check(missions_dict.has(mission_id), "Manifest contains mission entry: %s" % mission_id)
		var marker: Variant = ctrl.call("find_mission_socket_marker", mission_id)
		_check(marker != null and marker is Marker3D, "Scene Marker3D socket present for mission: %s" % mission_id)


func _test_zesa_and_tollgate_booms(ctrl: Node3D) -> void:
	var boom: Node3D = ctrl.call("get_tollgate_boom_controller") as Node3D
	_check(boom != null and boom is BoomControllerScript, "MazoweTollgateBoomController registered")
	if boom == null:
		return

	var zesa_lights := get_nodes_in_group(&"outer_granite_zesa_lights")
	_check(zesa_lights.size() >= 8, "At least 8 ZESA lights registered in outer_granite_zesa_lights (found %d)" % zesa_lights.size())

	# Powered baseline: booms closed, lights on
	ctrl.call("on_zesa_grid_state_changed", true)
	_check(not bool(boom.call("is_lane_raised", "northbound")), "Northbound boom closed under normal ZESA power")
	_check(not bool(boom.call("pay_toll_and_raise", "northbound", 1.0)), "Underpayment rejected at Mazowe tollgate")
	_check(bool(boom.call("pay_toll_and_raise", "northbound", 3.0)), "Valid USD 3.00 toll raises northbound boom")
	_check(bool(boom.call("is_lane_raised", "northbound")), "Northbound boom reports raised after payment")
	_check(is_equal_approx(float(boom.call("get_boom_angle_deg", "northbound")), 82.0), "Raised boom angle == 82.0 deg")

	# Lockdown blocks raising and closes booms
	boom.call("set_lockdown", true)
	_check(not bool(boom.call("is_lane_raised", "northbound")), "Lockdown closes northbound boom")
	_check(not bool(boom.call("pay_toll_and_raise", "southbound", 5.0)), "Lockdown rejects toll raise")
	boom.call("set_lockdown", false)

	# ZESA blackout extinguishes all outer_granite_zesa_lights and triggers fail-open on booms
	ctrl.call("on_zesa_grid_state_changed", false)
	var all_off := true
	for l in zesa_lights:
		if l is Light3D and (l as Light3D).visible:
			all_off = false
	_check(all_off, "All outer_granite_zesa_lights extinguished on ZESA blackout")
	_check(bool(boom.call("is_lane_raised", "southbound")), "Southbound boom fails open during ZESA blackout")
	_check(bool(boom.call("is_lane_raised", "northbound")), "Northbound boom fails open during ZESA blackout")


func _test_filler_stripper(ctrl: Node3D) -> void:
	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	if stripper == null:
		return

	var fake_filler := Node3D.new()
	fake_filler.name = "Epworth_Filler_Sphere01"
	fake_filler.position = Vector3(40.0, 0.0, -20.0)
	root.add_child(fake_filler)

	var removed: int = int(stripper.call("strip_legacy_fillers"))
	_check(removed >= 1, "OuterGraniteFillerStripper removes in-bounds legacy filler (removed %d)" % removed)
	_check(fake_filler.is_queued_for_deletion(), "Legacy filler queued for deletion")
	_check(not ctrl.is_queued_for_deletion(), "ZoneRoot_OuterGranite preserved during filler strip")

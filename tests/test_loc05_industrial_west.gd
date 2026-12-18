# ==============================================================================
# LOC-05: ZoneRoot_IndustrialWest Unit & Smoke Test
# Validates:
#   1. All 3 precinct scenes load & instantiate cleanly as Node3D
#   2. ZoneRoot_IndustrialWest mounts all 3 precincts, FillerStripper & manifest JSON
#   3. All 5 mission sockets (M09, M12, M13, M24, S05_02) in manifest & scene markers
#   4. WorkingtonSubstationSwitchgear: zesa_grid_controllers bridge, feeder trip,
#      arc flash burst & decay, and M12/M13 blackout cascade propagation
#   5. RailSidingSwitchController: MAIN_LINE / SIDING_SPUR transitions, signal, lock
#   6. IndustrialWestFillerStripper: strips in-bounds placeholders, keeps landmarks
#
# Run headless:
#   godot --headless --path . --script res://tests/test_loc05_industrial_west.gd
# ==============================================================================
extends SceneTree

const ZoneControllerScript = preload("res://scripts/world/industrial_west_loc05/industrial_west_zone_controller.gd")
const SwitchgearScript = preload("res://scripts/world/industrial_west_loc05/workington_substation_switchgear.gd")
const RailSwitchScript = preload("res://scripts/world/industrial_west_loc05/rail_siding_switch_controller.gd")
const FillerStripperScript = preload("res://scripts/world/industrial_west_loc05/industrial_west_filler_stripper.gd")

const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/industrial_west_loc05/zone_root_industrial_west.tscn"
const PRECINCT_SCENES: Dictionary = {
	"WorkingtonZesaSubstationPrecinct": "res://scenes/world/zones/industrial_west_loc05/workington_zesa_substation_precinct.tscn",
	"SouthertonLyttonYardsPrecinct": "res://scenes/world/zones/industrial_west_loc05/southerton_lytton_yards_precinct.tscn",
	"NrzRailSidingsCorridor": "res://scenes/world/zones/industrial_west_loc05/nrz_rail_sidings_corridor.tscn",
}
const REQUIRED_MISSIONS: Array[String] = ["M09", "M12", "M13", "M24", "S05_02"]

var _checks: int = 0
var _failures: int = 0
var _ran: bool = false


class MockPeerZesaController extends Node:
	var shed_calls: Array[float] = []
	var restore_calls: int = 0

	func trigger_zesa_load_shed(duration_seconds: float = 0.0) -> void:
		shed_calls.append(duration_seconds)

	func restore_zesa_grid() -> void:
		restore_calls += 1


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

	print("=== LOC-05 Industrial West Unit & Smoke Test ===")
	_test_precinct_scenes()
	var zone_root: Node3D = _test_zone_root_wiring()
	if zone_root != null:
		_test_mission_sockets(zone_root)
		_test_substation_switchgear_and_cascade(zone_root)
		_test_rail_siding_switch(zone_root)
		_test_filler_stripper(zone_root)
		zone_root.free()

	print("\nLOC-05 Summary: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("LOC05_INDUSTRIAL_WEST_TEST_OK")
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
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_IndustrialWest scene exists")
	var packed := ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_IndustrialWest PackedScene loads")
	if packed == null:
		return null

	var inst := packed.instantiate()
	_check(inst is ZoneControllerScript, "ZoneRoot_IndustrialWest uses IndustrialWestZoneController")
	if not (inst is ZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var precinct_root: Node = ctrl.get_node_or_null(ctrl.get("precinct_sockets_path"))
	var manifest: Dictionary = ctrl.get("manifest_data")

	_check(stripper is FillerStripperScript, "FillerStripper wired (IndustrialWestFillerStripper)")
	_check(precinct_root != null, "PrecinctSockets container present")
	_check(str(manifest.get("zone_id", "")) == "LOC-05", "Manifest loaded with zone_id == LOC-05")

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


func _test_substation_switchgear_and_cascade(ctrl: Node3D) -> void:
	var switchgear: Node3D = ctrl.call("get_substation_switchgear") as Node3D
	_check(switchgear != null and switchgear is SwitchgearScript, "WorkingtonSubstationSwitchgear registered")
	if switchgear == null:
		return

	_check(switchgear.is_in_group(&"zesa_grid_controllers"), "Switchgear registered in zesa_grid_controllers group")
	_check(bool(switchgear.call("is_energized")), "Switchgear starts ENERGIZED")

	var zesa_lights := get_nodes_in_group(&"industrial_west_zesa_lights")
	_check(zesa_lights.size() >= 10, "At least 10 ZESA lights registered in industrial_west_zesa_lights (found %d)" % zesa_lights.size())

	var peer := MockPeerZesaController.new()
	peer.add_to_group(&"zesa_grid_controllers")
	root.add_child(peer)

	var arc_events: Array[Dictionary] = []
	var cascade_events: Array[Dictionary] = []
	switchgear.connect("arc_flash_triggered", func(intensity: float, dur: float) -> void:
		arc_events.append({"intensity": intensity, "duration": dur})
	)
	switchgear.connect("blackout_cascade_triggered", func(mission_id: String, districts: PackedStringArray, dur: float) -> void:
		cascade_events.append({"mission_id": mission_id, "districts": districts, "duration": dur})
	)

	# Feeder trip + arc flash burst
	var tripped: bool = bool(switchgear.call("trip_feeder", "feeder_workington_132kv", "M12_recon_test", true))
	_check(tripped, "trip_feeder() succeeds from ENERGIZED state")
	_check(not bool(switchgear.call("is_energized")), "Switchgear no longer ENERGIZED after trip")
	_check(bool(switchgear.call("is_arc_flash_active")), "Arc flash light burst active after trip")
	_check(arc_events.size() == 1, "arc_flash_triggered emitted on trip")
	_check(not bool(ctrl.get("zesa_powered")), "ZoneRoot_IndustrialWest zesa_powered set false on trip")

	# Decay arc flash
	switchgear.call("_physics_process", 2.0)
	_check(not bool(switchgear.call("is_arc_flash_active")), "Arc flash light burst decays to inactive")

	# M13 blackout cascade
	var summary: Dictionary = switchgear.call("trigger_blackout_cascade", "M13", 90.0) as Dictionary
	_check(bool(switchgear.call("is_cascade_active")), "Switchgear enters BLACKOUT_CASCADE on M13 trigger")
	_check(cascade_events.size() == 1 and str(cascade_events[0]["mission_id"]) == "M13", "blackout_cascade_triggered emitted for M13")
	_check(peer.shed_calls.size() == 1 and is_equal_approx(peer.shed_calls[0], 90.0), "Cascade propagated to peer zesa_grid_controllers node")
	_check(str(summary.get("mission_id", "")) == "M13", "Cascade summary returns mission_id M13")

	# Restore feeder & bridge methods
	switchgear.call("restore_feeder", true)
	_check(bool(switchgear.call("is_energized")), "restore_feeder() returns switchgear to ENERGIZED")
	_check(peer.restore_calls == 1, "restore_feeder() propagates restore_zesa_grid to peer controller")
	_check(bool(ctrl.get("zesa_powered")), "ZoneRoot_IndustrialWest zesa_powered restored to true")

	switchgear.call("trigger_zesa_load_shed", 30.0)
	_check(not bool(switchgear.call("is_energized")), "zesa_grid_controllers bridge trigger_zesa_load_shed() trips switchgear")
	switchgear.call("restore_zesa_grid")
	_check(bool(switchgear.call("is_energized")), "zesa_grid_controllers bridge restore_zesa_grid() restores switchgear")

	peer.free()


func _test_rail_siding_switch(ctrl: Node3D) -> void:
	var rail_sw: Node3D = ctrl.call("get_rail_siding_switch") as Node3D
	_check(rail_sw != null and rail_sw is RailSwitchScript, "RailSidingSwitchController registered")
	if rail_sw == null:
		return

	_check(str(rail_sw.call("get_state_name")) == "MAIN_LINE", "Rail siding switch defaults to MAIN_LINE")
	var transitions: Array[Dictionary] = []
	rail_sw.connect("siding_switch_state_changed", func(new_s: int, prev_s: int, actor: String) -> void:
		transitions.append({"new": new_s, "prev": prev_s, "actor": actor})
	)

	rail_sw.call("toggle_switch", "tendai")
	_check(str(rail_sw.call("get_state_name")) == "SIDING_SPUR", "toggle_switch() moves switch to SIDING_SPUR")
	_check(bool(rail_sw.call("is_routed_to_siding")), "is_routed_to_siding() is true on SIDING_SPUR")
	_check(transitions.size() == 1 and str(transitions[0]["actor"]) == "tendai", "siding_switch_state_changed emitted with actor_id")

	# Lock guard
	rail_sw.set("locked", true)
	var locked_attempt: bool = bool(rail_sw.call("set_switch_state", RailSwitchScript.SidingSwitchState.MAIN_LINE, "guard"))
	_check(not locked_attempt and str(rail_sw.call("get_state_name")) == "SIDING_SPUR", "Locked rail switch rejects state change")
	rail_sw.set("locked", false)

	rail_sw.call("toggle_switch", "tendai")
	_check(str(rail_sw.call("get_state_name")) == "MAIN_LINE", "Second toggle_switch() returns switch to MAIN_LINE")


func _test_filler_stripper(ctrl: Node3D) -> void:
	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	if stripper == null:
		return
	var dummy_filler := Node3D.new()
	dummy_filler.name = "Placeholder_SouthertonShed"
	dummy_filler.position = Vector3(20.0, 0.0, 10.0)
	root.add_child(dummy_filler)

	var removed: int = int(stripper.call("strip_legacy_fillers"))
	_check(removed >= 1, "FillerStripper removed in-bounds Placeholder_SouthertonShed (removed=%d)" % removed)
	_check(dummy_filler.is_queued_for_deletion(), "Placeholder_SouthertonShed queued for deletion")
	_check(not ctrl.is_queued_for_deletion(), "Protected ZoneRoot_IndustrialWest preserved by FillerStripper")

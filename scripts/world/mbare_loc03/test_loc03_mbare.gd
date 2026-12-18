# ==============================================================================
# LOC-03: ZoneRoot_Mbare Unit & Smoke Test
# Validates:
#   1. All 5 dedicated precinct scene paths load & instantiate cleanly
#   2. ZoneRoot_Mbare mounts all 5 precincts + MbareProps under PrecinctSockets
#      and wires all 5 controllers (Zone, FillerStripper, CrowdNav, Ambience, Registry)
#   3. All 6 mission sockets (M03, M18, M31, E05, S02_02, S02_03) in registry & scenes
#   4. ZESA blackout acoustic deltas, ZESA light toggling, and 12s Siyaso genset switchover
#   5. Crowd-blend threshold & signal emission logic in MbareCrowdNavController
#
# Run headless:
#   godot --headless --path . --script res://scripts/world/mbare_loc03/test_loc03_mbare.gd
# ==============================================================================
extends SceneTree

const MbareZoneControllerScript = preload("res://scripts/world/mbare_loc03/mbare_zone_controller.gd")
const MbareFillerStripperScript = preload("res://scripts/world/mbare_loc03/mbare_filler_stripper.gd")
const MbareCrowdNavControllerScript = preload("res://scripts/world/mbare_loc03/mbare_crowd_nav_controller.gd")
const MbareAmbienceAudioRigScript = preload("res://scripts/world/mbare_loc03/mbare_ambience_audio_rig.gd")
const MbareMissionSocketRegistryScript = preload("res://scripts/world/mbare_loc03/mbare_mission_socket_registry.gd")
const MbareAlternatorGensetScript = preload("res://scripts/world/mbare_loc03/mbare_alternator_genset.gd")

const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/mbare_loc03/zone_root_mbare.tscn"
const PRECINCT_SCENES: Dictionary = {
	"MbareMusikaPrecinct": "res://scenes/world/zones/mbare_loc03/mbare_musika_precinct.tscn",
	"MagabaSiyasoYards": "res://scenes/world/zones/mbare_loc03/magaba_siyaso_yards.tscn",
	"MatapiFlatsPrecinct": "res://scenes/world/zones/mbare_loc03/matapi_flats_precinct.tscn",
	"StodartHallPrecinct": "res://scenes/world/zones/mbare_loc03/stodart_hall_precinct.tscn",
	"MbareFlyoverCorridor": "res://scenes/world/zones/mbare_loc03/mbare_flyover_corridor.tscn",
}
const REQUIRED_MISSIONS: Array[String] = [
	"M03", "M18", "M31", "E05", "S02_02", "S02_03"
]
const EXPECTED_ACOUSTIC_DELTAS: Dictionary = {
	"musika_wholesale": {"powered": 74.0, "blackout": 68.0},
	"siyaso_metalworks": {"powered": 79.0, "blackout": 77.0},
	"matapi_courtyard": {"powered": 64.0, "blackout": 55.0},
	"stodart_forecourt": {"powered": 58.0, "blackout": 50.0},
	"flyover_interchange": {"powered": 81.0, "blackout": 78.0},
}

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

	print("=== LOC-03 Mbare Unit & Smoke Test ===")
	_test_precinct_scenes()
	var zone_root: Node3D = _test_zone_root_wiring()
	if zone_root != null:
		_test_mission_sockets(zone_root)
		_test_zesa_blackout_and_genset(zone_root)
		_test_crowd_blend_logic(zone_root)
		zone_root.free()

	print("\nLOC-03 Summary: %d checks, %d failures" % [_checks, _failures])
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
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_Mbare scene exists")
	var packed := ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_Mbare PackedScene loads")
	if packed == null:
		return null

	var inst := packed.instantiate()
	_check(inst is MbareZoneControllerScript, "ZoneRoot_Mbare uses MbareZoneController")
	if not (inst is MbareZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var registry: Node = ctrl.get_node_or_null(ctrl.get("mission_registry_path"))
	var ambience: Node = ctrl.get_node_or_null(ctrl.get("ambience_rig_path"))
	var crowd_nav: Node = ctrl.get_node_or_null(ctrl.get("crowd_nav_path"))
	var precinct_root: Node = ctrl.get_node_or_null(ctrl.get("precinct_sockets_path"))

	_check(stripper is MbareFillerStripperScript, "FillerStripper wired (MbareFillerStripper)")
	_check(registry is MbareMissionSocketRegistryScript, "MissionSocketRegistry wired (MbareMissionSocketRegistry)")
	_check(ambience is MbareAmbienceAudioRigScript, "AmbienceCrowdRig wired (MbareAmbienceAudioRig)")
	_check(crowd_nav is MbareCrowdNavControllerScript, "CrowdBlendNavMesh wired (MbareCrowdNavController)")
	_check(precinct_root != null, "PrecinctSockets container present")

	if precinct_root != null:
		for precinct_name: String in PRECINCT_SCENES.keys():
			_check(precinct_root.get_node_or_null(precinct_name) != null, "Precinct instanced under PrecinctSockets: %s" % precinct_name)
		_check(precinct_root.get_node_or_null("MbareProps") != null, "MbareProps mounted under PrecinctSockets")

	return ctrl


func _test_mission_sockets(ctrl: Node3D) -> void:
	var registry: Node = ctrl.get_node_or_null(ctrl.get("mission_registry_path"))
	_check(registry != null, "Registry accessible for mission socket check")
	if registry == null:
		return

	for mission_id: String in REQUIRED_MISSIONS:
		_check(registry.call("has_mission", mission_id), "Registry contains mission socket: %s" % mission_id)
		var pos: Vector3 = registry.call("get_mission_position", mission_id)
		_check(pos != Vector3.ZERO, "Registry mission position non-zero: %s -> %s" % [mission_id, str(pos)])
		var marker: Variant = ctrl.call("find_mission_socket_marker", mission_id)
		_check(marker != null and marker is Marker3D, "Scene Marker3D socket present for mission: %s" % mission_id)


func _test_zesa_blackout_and_genset(ctrl: Node3D) -> void:
	var ambience: Node = ctrl.get_node_or_null(ctrl.get("ambience_rig_path"))
	_check(ambience != null, "AmbienceCrowdRig accessible for ZESA delta checks")
	if ambience == null:
		return

	# Powered state
	ctrl.call("on_zesa_grid_state_changed", true)
	var zesa_lights := get_nodes_in_group(&"mbare_zesa_lights")
	_check(zesa_lights.size() >= 10, "At least 10 ZESA lights registered in mbare_zesa_lights (found %d)" % zesa_lights.size())
	var all_on := true
	for l in zesa_lights:
		if l is Light3D and not (l as Light3D).visible:
			all_on = false
	_check(all_on, "All mbare_zesa_lights visible when ZESA powered")

	for zone_id: String in EXPECTED_ACOUSTIC_DELTAS.keys():
		var expected_on: float = EXPECTED_ACOUSTIC_DELTAS[zone_id]["powered"]
		var actual_on: float = float(ambience.call("get_effective_noise_floor_db", zone_id))
		_check(is_equal_approx(actual_on, expected_on), "ZESA ON noise floor %s: %.1f dB (expected %.1f)" % [zone_id, actual_on, expected_on])

	# Blackout state
	ctrl.call("on_zesa_grid_state_changed", false)
	var all_off := true
	for l in zesa_lights:
		if l is Light3D and (l as Light3D).visible:
			all_off = false
	_check(all_off, "All mbare_zesa_lights extinguished on ZESA blackout")

	for zone_id: String in EXPECTED_ACOUSTIC_DELTAS.keys():
		var expected_off: float = EXPECTED_ACOUSTIC_DELTAS[zone_id]["blackout"]
		var actual_off: float = float(ambience.call("get_effective_noise_floor_db", zone_id))
		_check(is_equal_approx(actual_off, expected_off), "ZESA BLACKOUT noise floor %s: %.1f dB (expected %.1f)" % [zone_id, actual_off, expected_off])

	# Siyaso makeshift alternator genset 12s switchover check
	var gensets := get_nodes_in_group(&"mbare_zesa_genset")
	_check(gensets.size() == 1 and gensets[0] is MbareAlternatorGensetScript, "Siyaso MbareAlternatorGenset registered")
	if gensets.size() == 1 and gensets[0] is MbareAlternatorGensetScript:
		var genset: Node3D = gensets[0] as Node3D
		_check(is_equal_approx(float(genset.get("ats_switchover_seconds")), 12.0), "Siyaso genset ATS switchover is 12.0s")
		_check(int(genset.get("state")) == MbareAlternatorGensetScript.SwitchoverState.SWITCHING_OVER, "Siyaso genset enters SWITCHING_OVER on blackout")
		genset.call("_physics_process", 6.0)
		_check(not bool(genset.call("is_running")) and is_equal_approx(float(genset.get("switchover_remaining")), 6.0), "Siyaso genset still counting down at 6s")
		genset.call("_physics_process", 6.0)
		_check(bool(genset.call("is_running")), "Siyaso genset comes ONLINE after 12s")
		ctrl.call("on_zesa_grid_state_changed", true)
		_check(not bool(genset.call("is_running")) and int(genset.get("state")) == MbareAlternatorGensetScript.SwitchoverState.STANDBY, "Siyaso genset returns to STANDBY when ZESA restores")


func _test_crowd_blend_logic(ctrl: Node3D) -> void:
	var crowd_nav: Node = ctrl.get_node_or_null(ctrl.get("crowd_nav_path"))
	_check(crowd_nav != null, "CrowdBlendNavMesh accessible for threshold checks")
	if crowd_nav == null:
		return

	var signal_events: Array[Dictionary] = []
	crowd_nav.connect("crowd_blend_state_changed", func(is_blended: bool, nearby: int) -> void:
		signal_events.append({"blended": is_blended, "nearby": nearby})
	)

	var player_pos := Vector3.ZERO
	# Below threshold (2 NPCs within 2.4m, 1 outside at 3.5m)
	var sparse_npcs := PackedVector3Array([
		Vector3(1.0, 0.0, 0.0),
		Vector3(-1.5, 0.0, 0.5),
		Vector3(3.5, 0.0, 0.0),
	])
	var res_sparse: bool = bool(crowd_nav.call("evaluate_player_crowd_blend", player_pos, sparse_npcs))
	_check(not res_sparse, "Crowd blend FALSE with only 2 NPCs inside 2.4m radius")
	_check(signal_events.is_empty(), "No blend signal emitted when staying unblended")

	# At threshold (3 NPCs within 2.4m)
	var dense_npcs := PackedVector3Array([
		Vector3(1.0, 0.0, 0.0),
		Vector3(-1.5, 0.0, 0.5),
		Vector3(0.0, 0.0, 2.3),
		Vector3(5.0, 0.0, 0.0),
	])
	var res_dense: bool = bool(crowd_nav.call("evaluate_player_crowd_blend", player_pos, dense_npcs))
	_check(res_dense, "Crowd blend TRUE with 3 NPCs inside 2.4m radius")
	_check(signal_events.size() == 1 and signal_events[0]["blended"] == true and signal_events[0]["nearby"] == 3, "crowd_blend_state_changed emitted (true, 3)")

	# Leaving crowd -> back to unblended
	var empty_npcs := PackedVector3Array([Vector3(10.0, 0.0, 0.0)])
	var res_exit: bool = bool(crowd_nav.call("evaluate_player_crowd_blend", player_pos, empty_npcs))
	_check(not res_exit, "Crowd blend FALSE after exiting crowd radius")
	_check(signal_events.size() == 2 and signal_events[1]["blended"] == false and signal_events[1]["nearby"] == 0, "crowd_blend_state_changed emitted (false, 0)")

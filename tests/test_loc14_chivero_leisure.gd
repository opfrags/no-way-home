# ==============================================================================
# LOC-14: ZoneRoot_ChiveroLeisure Unit & Smoke Test
# Validates:
#   1. All 3 precinct scenes load & instantiate cleanly as Node3D
#   2. ZoneRoot_ChiveroLeisure mounts all 3 precincts, FillerStripper & manifest JSON
#   3. All 3 mission sockets (M16, S07_02, S07_04) present in manifest & scene
#   4. ChiveroBoatVehicleAnchor: VEH-07 Lake Chivero Boat metadata, zero low-poly
#      placeholder policy, external vehicle mount/clear signals
#   5. Ama2kBurnoutEventController: Donnybrook floodlights + burnout stealth cover
#      (S07_02) and Ama2K stage wash lights + backstage genset fallback (S07_04)
#   6. ZESA blackout toggles chivero_leisure_zesa_lights while gensets keep rigs lit
#   7. ChiveroLeisureFillerStripper: strips in-bounds placeholders, preserves landmarks
#
# Run headless:
#   godot --headless --path . --script res://tests/test_loc14_chivero_leisure.gd
# ==============================================================================
extends SceneTree

const ZoneControllerScript = preload("res://scripts/world/chivero_leisure_loc14/chivero_leisure_zone_controller.gd")
const EventControllerScript = preload("res://scripts/world/chivero_leisure_loc14/ama2k_burnout_event_controller.gd")
const BoatAnchorScript = preload("res://scripts/world/chivero_leisure_loc14/chivero_boat_vehicle_anchor.gd")
const FillerStripperScript = preload("res://scripts/world/chivero_leisure_loc14/chivero_leisure_filler_stripper.gd")

const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/chivero_leisure_loc14/zone_root_chivero_leisure.tscn"
const PRECINCT_SCENES: Dictionary = {
	"LakeChiveroLodgePrecinct": "res://scenes/world/zones/chivero_leisure_loc14/lake_chivero_lodge_precinct.tscn",
	"DonnybrookBurnoutsPrecinct": "res://scenes/world/zones/chivero_leisure_loc14/donnybrook_burnouts_precinct.tscn",
	"OldHarariansStagePrecinct": "res://scenes/world/zones/chivero_leisure_loc14/old_hararians_stage_precinct.tscn",
}
const REQUIRED_MISSIONS: Array[String] = ["M16", "S07_02", "S07_04"]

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

	print("=== LOC-14 Chivero Leisure Unit & Smoke Test ===")
	_test_precinct_scenes()
	var zone_root: Node3D = _test_zone_root_wiring()
	if zone_root != null:
		_test_mission_sockets(zone_root)
		_test_boat_vehicle_anchor(zone_root)
		_test_event_rigs_and_zesa(zone_root)
		_test_filler_stripper(zone_root)
		zone_root.free()

	print("\nLOC-14 Summary: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("LOC14_CHIVERO_LEISURE_TEST_OK")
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
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_ChiveroLeisure scene exists")
	var packed := ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_ChiveroLeisure PackedScene loads")
	if packed == null:
		return null

	var inst := packed.instantiate()
	_check(inst is ZoneControllerScript, "ZoneRoot_ChiveroLeisure uses ChiveroLeisureZoneController")
	if not (inst is ZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var precinct_root: Node = ctrl.get_node_or_null(ctrl.get("precinct_sockets_path"))
	var manifest: Dictionary = ctrl.get("manifest_data")

	_check(stripper is FillerStripperScript, "FillerStripper wired (ChiveroLeisureFillerStripper)")
	_check(precinct_root != null, "PrecinctSockets container present")
	_check(str(manifest.get("zone_id", "")) == "LOC-14", "Manifest loaded with zone_id == LOC-14")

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


func _test_boat_vehicle_anchor(ctrl: Node3D) -> void:
	var anchor: Marker3D = ctrl.call("get_lake_chivero_boat_anchor") as Marker3D
	_check(anchor != null and anchor is BoatAnchorScript, "ChiveroBoatVehicleAnchor registered for VEH-07")
	if anchor == null:
		return

	var meta: Dictionary = anchor.call("get_anchor_metadata") as Dictionary
	_check(str(meta.get("vehicle_id", "")) == "veh07_lake_chivero_boat", "Anchor vehicle_id is veh07_lake_chivero_boat")
	_check(not bool(meta.get("allow_low_poly_placeholder", true)), "Zero low-poly boat placeholder policy enforced")

	var mount_events: Array[String] = []
	anchor.connect("vehicle_mounted", func(vid: String, _vnode: Node3D) -> void:
		mount_events.append(vid)
	)

	var mock_boat := Node3D.new()
	mock_boat.name = "MockChiveroBoat"
	var mounted_ok: bool = bool(anchor.call("mount_external_vehicle", mock_boat))
	_check(mounted_ok and bool(anchor.call("is_vehicle_mounted")), "External VEH-07 Lake Chivero Boat mounts cleanly onto anchor")
	_check(mount_events.size() == 1 and mount_events[0] == "veh07_lake_chivero_boat", "vehicle_mounted signal emitted")

	anchor.call("clear_vehicle")
	_check(not bool(anchor.call("is_vehicle_mounted")), "clear_vehicle() clears boat anchor cleanly")


func _test_event_rigs_and_zesa(ctrl: Node3D) -> void:
	var pit_ctrl: Node3D = ctrl.call("get_event_controller_by_mode", "donnybrook_burnouts") as Node3D
	var stage_ctrl: Node3D = ctrl.call("get_event_controller_by_mode", "ama2k_stage") as Node3D
	_check(pit_ctrl != null and pit_ctrl is EventControllerScript, "DonnybrookPitController registered")
	_check(stage_ctrl != null and stage_ctrl is EventControllerScript, "Ama2kStageController registered")
	if pit_ctrl == null or stage_ctrl == null:
		return

	_check(int(pit_ctrl.call("get_rig_light_count")) == 4, "4 floodlight mast rigs bound to DonnybrookPitController")
	_check(int(stage_ctrl.call("get_rig_light_count")) == 3, "3 concert wash rigs bound to Ama2kStageController")

	var zesa_lights := get_nodes_in_group(&"chivero_leisure_zesa_lights")
	_check(zesa_lights.size() >= 9, "At least 9 ZESA lights registered in chivero_leisure_zesa_lights (found %d)" % zesa_lights.size())

	# Test burnout stealth acoustic boost (S07_02)
	pit_ctrl.call("set_burnout_intensity", 1.0)
	_check(is_equal_approx(float(pit_ctrl.call("get_effective_noise_floor_db")), 94.0), "Donnybrook burnout full-rev noise floor reaches 94.0 dB")
	_check(bool(pit_ctrl.call("is_stealth_acoustic_cover_active")), "Donnybrook acoustic stealth cover active during burnouts")

	# Test ZESA blackout + genset backup resilience
	ctrl.call("on_zesa_grid_state_changed", false)
	var all_zesa_off := true
	for l in zesa_lights:
		if l is Light3D and (l as Light3D).visible:
			all_zesa_off = false
	_check(all_zesa_off, "All chivero_leisure_zesa_lights extinguished on ZESA blackout")
	_check(bool(stage_ctrl.call("is_rig_powered")), "Ama2K backstage diesel genset keeps stage powered during ZESA blackout")
	_check(is_equal_approx(float(stage_ctrl.call("get_effective_noise_floor_db")), 88.0), "Ama2K genset noise floor is 88.0 dB")

	# Disabling genset drops stage into blackout
	stage_ctrl.call("set_genset_backup_enabled", false)
	_check(not bool(stage_ctrl.call("is_rig_powered")), "Ama2K stage shuts down when backstage genset disabled during blackout")
	stage_ctrl.call("set_genset_backup_enabled", true)
	ctrl.call("on_zesa_grid_state_changed", true)


func _test_filler_stripper(ctrl: Node3D) -> void:
	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	if stripper == null:
		return
	var dummy_filler := Node3D.new()
	dummy_filler.name = "Placeholder_ChiveroBox"
	dummy_filler.position = Vector3(24.0, 0.0, -18.0)
	root.add_child(dummy_filler)

	var removed: int = int(stripper.call("strip_legacy_fillers"))
	_check(removed >= 1, "FillerStripper removed in-bounds Placeholder_ChiveroBox (removed=%d)" % removed)
	_check(dummy_filler.is_queued_for_deletion(), "Placeholder_ChiveroBox queued for deletion")
	_check(not ctrl.is_queued_for_deletion(), "Protected ZoneRoot_ChiveroLeisure preserved by FillerStripper")

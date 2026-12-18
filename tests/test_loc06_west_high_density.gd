# ==============================================================================
# LOC-06: ZoneRoot_WestHighDensity Unit & Smoke Test
# Validates:
#   1. All 3 precinct scenes load & instantiate cleanly as Node3D
#   2. ZoneRoot_WestHighDensity mounts all 3 precincts, FillerStripper & manifest JSON
#   3. All 7 mission sockets (M07, M21, M29, E05, S01_01, S02_01, S02_04) in manifest & scene
#   4. KwaMerekiBraaiAmbience: ember flicker, ZESA blackout noise delta & persistent ember glow
#   5. ChibweYardVehicleAnchor: VEH-07 1978 Peugeot 504 metadata, zero low-poly placeholder policy,
#      external vehicle mount/clear signals
#   6. WestHighDensityFillerStripper: strips in-bounds placeholders, preserves zone landmarks
#
# Run headless:
#   godot --headless --path . --script res://tests/test_loc06_west_high_density.gd
# ==============================================================================
extends SceneTree

const ZoneControllerScript = preload("res://scripts/world/west_high_density_loc06/west_high_density_zone_controller.gd")
const BraaiAmbienceScript = preload("res://scripts/world/west_high_density_loc06/kwamereki_braai_ambience.gd")
const VehicleAnchorScript = preload("res://scripts/world/west_high_density_loc06/chibwe_yard_vehicle_anchor.gd")
const FillerStripperScript = preload("res://scripts/world/west_high_density_loc06/west_high_density_filler_stripper.gd")

const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/west_high_density_loc06/zone_root_west_high_density.tscn"
const PRECINCT_SCENES: Dictionary = {
	"KwaMerekiGochiGochiPrecinct": "res://scenes/world/zones/west_high_density_loc06/kwamereki_gochigochi_precinct.tscn",
	"HighfieldMachipisaPrecinct": "res://scenes/world/zones/west_high_density_loc06/highfield_machipisa_precinct.tscn",
	"MdharaChibweYardPrecinct": "res://scenes/world/zones/west_high_density_loc06/mdhara_chibwe_yard_precinct.tscn",
}
const REQUIRED_MISSIONS: Array[String] = ["M07", "M21", "M29", "E05", "S01_01", "S02_01", "S02_04"]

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

	print("=== LOC-06 West High Density Unit & Smoke Test ===")
	_test_precinct_scenes()
	var zone_root: Node3D = _test_zone_root_wiring()
	if zone_root != null:
		_test_mission_sockets(zone_root)
		_test_braai_ambience_and_zesa(zone_root)
		_test_chibwe_vehicle_anchor(zone_root)
		_test_filler_stripper(zone_root)
		zone_root.free()

	print("\nLOC-06 Summary: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("LOC06_WEST_HIGH_DENSITY_TEST_OK")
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
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_WestHighDensity scene exists")
	var packed := ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_WestHighDensity PackedScene loads")
	if packed == null:
		return null

	var inst := packed.instantiate()
	_check(inst is ZoneControllerScript, "ZoneRoot_WestHighDensity uses WestHighDensityZoneController")
	if not (inst is ZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var precinct_root: Node = ctrl.get_node_or_null(ctrl.get("precinct_sockets_path"))
	var manifest: Dictionary = ctrl.get("manifest_data")

	_check(stripper is FillerStripperScript, "FillerStripper wired (WestHighDensityFillerStripper)")
	_check(precinct_root != null, "PrecinctSockets container present")
	_check(str(manifest.get("zone_id", "")) == "LOC-06", "Manifest loaded with zone_id == LOC-06")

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


func _test_braai_ambience_and_zesa(ctrl: Node3D) -> void:
	var amb: Node3D = ctrl.call("get_braai_ambience") as Node3D
	_check(amb != null and amb is BraaiAmbienceScript, "KwaMerekiBraaiAmbience registered")
	if amb == null:
		return

	_check(int(amb.call("get_ember_light_count")) == 3, "3 braai ember lights bound to KwaMerekiBraaiAmbience")
	var zesa_lights := get_nodes_in_group(&"west_high_density_zesa_lights")
	_check(zesa_lights.size() >= 8, "At least 8 ZESA lights registered in west_high_density_zesa_lights (found %d)" % zesa_lights.size())

	var amb_events: Array[Dictionary] = []
	amb.connect("zesa_ambience_changed", func(powered: bool, db: float) -> void:
		amb_events.append({"powered": powered, "db": db})
	)

	ctrl.call("on_zesa_grid_state_changed", true)
	_check(is_equal_approx(float(amb.call("get_effective_noise_floor_db")), 72.0), "Powered KwaMereki noise floor is 72.0 dB")
	_check(bool(amb.call("is_wiretap_noise_cover_active")), "Wiretap acoustic cover active when powered")

	ctrl.call("on_zesa_grid_state_changed", false)
	var all_off := true
	for l in zesa_lights:
		if l is Light3D and (l as Light3D).visible:
			all_off = false
	_check(all_off, "All west_high_density_zesa_lights extinguished on ZESA blackout")
	_check(is_equal_approx(float(amb.call("get_effective_noise_floor_db")), 69.0), "Blackout KwaMereki noise floor is 69.0 dB")
	_check(bool(amb.call("is_wiretap_noise_cover_active")), "Wiretap acoustic cover persists during blackout")

	# Braai ember lights remain lit even during ZESA blackout
	amb.call("_physics_process", 0.25)
	var embers_lit := true
	for e in get_nodes_in_group(&"loc06_braai_ember_fx"):
		if e is Light3D and not (e as Light3D).visible:
			embers_lit = false
	_check(embers_lit, "Braai ember lights remain visible during ZESA blackout")
	_check(amb_events.size() >= 2, "zesa_ambience_changed emitted on ZESA transitions")


func _test_chibwe_vehicle_anchor(ctrl: Node3D) -> void:
	var anchor: Marker3D = ctrl.call("get_chibwe_vehicle_anchor") as Marker3D
	_check(anchor != null and anchor is VehicleAnchorScript, "ChibweYardVehicleAnchor registered for VEH-07")
	if anchor == null:
		return

	var meta: Dictionary = anchor.call("get_anchor_metadata") as Dictionary
	_check(str(meta.get("vehicle_id", "")) == "veh07_peugeot_504_1978", "Anchor vehicle_id is veh07_peugeot_504_1978")
	_check(not bool(meta.get("allow_low_poly_placeholder", true)), "Zero low-poly car placeholder policy enforced")

	var mount_events: Array[String] = []
	anchor.connect("vehicle_mounted", func(vid: String, _vnode: Node3D) -> void:
		mount_events.append(vid)
	)

	var mock_peugeot := Node3D.new()
	mock_peugeot.name = "MockPeugeot504"
	var mounted_ok: bool = bool(anchor.call("mount_external_vehicle", mock_peugeot))
	_check(mounted_ok and bool(anchor.call("is_vehicle_mounted")), "External VEH-07 Peugeot 504 mounts cleanly onto anchor")
	_check(mount_events.size() == 1 and mount_events[0] == "veh07_peugeot_504_1978", "vehicle_mounted signal emitted")

	anchor.call("clear_vehicle")
	_check(not bool(anchor.call("is_vehicle_mounted")), "clear_vehicle() clears anchor cleanly")


func _test_filler_stripper(ctrl: Node3D) -> void:
	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	if stripper == null:
		return
	var dummy_filler := Node3D.new()
	dummy_filler.name = "Placeholder_HighfieldBox"
	dummy_filler.position = Vector3(12.0, 0.0, 8.0)
	root.add_child(dummy_filler)

	var removed: int = int(stripper.call("strip_legacy_fillers"))
	_check(removed >= 1, "FillerStripper removed in-bounds Placeholder_HighfieldBox (removed=%d)" % removed)
	_check(dummy_filler.is_queued_for_deletion(), "Placeholder_HighfieldBox queued for deletion")
	_check(not ctrl.is_queued_for_deletion(), "Protected ZoneRoot_WestHighDensity preserved by FillerStripper")

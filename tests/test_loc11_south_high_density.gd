# ==============================================================================
# LOC-11: ZoneRoot_SouthHighDensity Unit & Smoke Test
# Validates:
#   1. All 3 precinct scenes load & instantiate cleanly as Node3D
#   2. ZoneRoot_SouthHighDensity mounts all 3 precincts, FillerStripper & manifest JSON
#   3. All 7 mission sockets (M15, S02_01, S02_02, S02_03, S02_04, S03_01, S07_03) in manifest & scene
#   4. Retired Kernel Engineer's rig interior/veranda hook present with M15 metadata
#   5. KuGushaFestiveLightsController: ZESA grid -> blackout dip (stealth window) ->
#      backup generator switchover & glare factor transitions + light visibility
#   6. Vehicle anchors enforce zero low-poly placeholder policy
#   7. SouthHighDensityFillerStripper: strips in-bounds placeholders, preserves zone landmarks
#
# Run headless:
#   godot --headless --path . --script res://tests/test_loc11_south_high_density.gd
# ==============================================================================
extends SceneTree

const ZoneControllerScript = preload("res://scripts/world/south_high_density_loc11/south_high_density_zone_controller.gd")
const FestiveLightsScript = preload("res://scripts/world/south_high_density_loc11/kugusha_festive_lights_controller.gd")
const FillerStripperScript = preload("res://scripts/world/south_high_density_loc11/south_high_density_filler_stripper.gd")

const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/south_high_density_loc11/zone_root_south_high_density.tscn"
const PRECINCT_SCENES: Dictionary = {
	"SekeChitungwizaUnitLPrecinct": "res://scenes/world/zones/south_high_density_loc11/seke_chitungwiza_unit_l_precinct.tscn",
	"GlenViewArea8Precinct": "res://scenes/world/zones/south_high_density_loc11/glen_view_area8_precinct.tscn",
	"KuGushaChristmasLightsPrecinct": "res://scenes/world/zones/south_high_density_loc11/kugusha_christmas_lights_precinct.tscn",
}
const REQUIRED_MISSIONS: Array[String] = ["M15", "S02_01", "S02_02", "S02_03", "S02_04", "S03_01", "S07_03"]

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

	print("=== LOC-11 South High Density Unit & Smoke Test ===")
	_test_precinct_scenes()
	var zone_root: Node3D = _test_zone_root_wiring()
	if zone_root != null:
		_test_mission_sockets(zone_root)
		_test_kernel_rig_hook_and_vehicle_anchors(zone_root)
		_test_kugusha_festive_lights_and_zesa(zone_root)
		_test_filler_stripper(zone_root)
		zone_root.free()

	print("\nLOC-11 Summary: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("LOC11_SOUTH_HIGH_DENSITY_TEST_OK")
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
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_SouthHighDensity scene exists")
	var packed := ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_SouthHighDensity PackedScene loads")
	if packed == null:
		return null

	var inst := packed.instantiate()
	_check(inst is ZoneControllerScript, "ZoneRoot_SouthHighDensity uses SouthHighDensityZoneController")
	if not (inst is ZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var precinct_root: Node = ctrl.get_node_or_null(ctrl.get("precinct_sockets_path"))
	var manifest: Dictionary = ctrl.get("manifest_data")

	_check(stripper is FillerStripperScript, "FillerStripper wired (SouthHighDensityFillerStripper)")
	_check(precinct_root != null, "PrecinctSockets container present")
	_check(str(manifest.get("zone_id", "")) == "LOC-11", "Manifest loaded with zone_id == LOC-11")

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


func _test_kernel_rig_hook_and_vehicle_anchors(ctrl: Node3D) -> void:
	var rig_hook: Marker3D = ctrl.call("get_kernel_engineer_rig_hook") as Marker3D
	_check(rig_hook != null, "Retired kernel engineer rig veranda/interior hook present")
	if rig_hook != null:
		_check(str(rig_hook.get_meta(&"mission_id", "")) == "M15", "Kernel rig hook bound to mission M15")
		_check(bool(rig_hook.get_meta(&"veranda_accessible", false)), "Kernel rig hook veranda_accessible == true")

	var anchors := get_nodes_in_group(&"loc11_vehicle_anchor")
	_check(anchors.size() >= 3, "At least 3 clean Marker3D vehicle anchors registered (found %d)" % anchors.size())
	var zero_lowpoly := true
	for a in anchors:
		if not (a is Marker3D) or bool(a.get_meta(&"allow_low_poly_placeholder", true)):
			zero_lowpoly = false
	_check(zero_lowpoly, "All LOC-11 vehicle anchors are clean Marker3Ds enforcing zero low-poly placeholders")


func _test_kugusha_festive_lights_and_zesa(ctrl: Node3D) -> void:
	var festive: Node3D = ctrl.call("get_kugusha_lights_controller") as Node3D
	_check(festive != null and festive is FestiveLightsScript, "KuGushaFestiveLightsController registered")
	if festive == null:
		return

	_check(int(festive.call("get_festive_light_count")) == 4, "4 festive arch lights bound to KuGushaFestiveLightsController")
	_check(int(festive.call("get_stall_light_count")) == 2, "2 roadside stall tungsten lights bound to KuGushaFestiveLightsController")

	var zesa_lights := get_nodes_in_group(&"south_high_density_zesa_lights")
	_check(zesa_lights.size() >= 8, "At least 8 ZESA lights registered in south_high_density_zesa_lights (found %d)" % zesa_lights.size())

	var mode_events: Array[String] = []
	festive.connect("power_mode_changed", func(mode: String, _zesa: bool, _gen: bool) -> void:
		mode_events.append(mode)
	)

	# 1. ZESA powered
	ctrl.call("on_zesa_grid_state_changed", true)
	_check(str(festive.call("get_power_mode")) == "zesa_grid", "Powered mode is zesa_grid")
	_check(is_equal_approx(float(festive.call("get_effective_glare_factor")), 1.0), "Powered glare factor is 1.0")

	# 2. ZESA blackout -> immediate blackout dip (stealth switchover window)
	ctrl.call("on_zesa_grid_state_changed", false)
	var all_zesa_off := true
	for l in zesa_lights:
		if l is Light3D and (l as Light3D).visible:
			all_zesa_off = false
	_check(all_zesa_off, "All south_high_density_zesa_lights extinguished on ZESA blackout")
	_check(str(festive.call("get_power_mode")) == "blackout_dip", "Blackout triggers blackout_dip window")
	_check(bool(festive.call("is_stealth_switchover_window_active")), "Stealth switchover window active during dip")
	_check(is_equal_approx(float(festive.call("get_effective_glare_factor")), 0.12), "Blackout dip glare factor drops to 0.12")

	# 3. Backup generator kicks in after switchover delay
	festive.call("_physics_process", 2.2)
	_check(str(festive.call("get_power_mode")) == "backup_generator", "Backup generator engages after switchover delay")
	_check(not bool(festive.call("is_stealth_switchover_window_active")), "Stealth window closes once generator re-energizes festive arches")
	_check(is_equal_approx(float(festive.call("get_effective_glare_factor")), 0.78), "Generator mode glare factor is 0.78")
	var festive_relit := true
	for fl in get_nodes_in_group(&"loc11_festive_string_light"):
		if fl is Light3D and not (fl as Light3D).visible:
			festive_relit = false
	_check(festive_relit, "Festive overhead string lights re-lit on backup generator")
	_check(mode_events.size() >= 3, "power_mode_changed emitted across ZESA -> dip -> generator transitions")


func _test_filler_stripper(ctrl: Node3D) -> void:
	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	if stripper == null:
		return
	var dummy_filler := Node3D.new()
	dummy_filler.name = "Placeholder_ChitungwizaBox"
	dummy_filler.position = Vector3(16.0, 0.0, 12.0)
	root.add_child(dummy_filler)

	var removed: int = int(stripper.call("strip_legacy_fillers"))
	_check(removed >= 1, "FillerStripper removed in-bounds Placeholder_ChitungwizaBox (removed=%d)" % removed)
	_check(dummy_filler.is_queued_for_deletion(), "Placeholder_ChitungwizaBox queued for deletion")
	_check(not ctrl.is_queued_for_deletion(), "Protected ZoneRoot_SouthHighDensity preserved by FillerStripper")

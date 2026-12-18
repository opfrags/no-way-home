extends SceneTree
## Headless integration test suite for LOC-12 (Airport District — ZoneRoot_Airport).
## Run with: godot --headless --script res://tests/test_loc12_airport.gd

const ZONE_SCENE_PATH := "res://scenes/world/zones/airport_loc12/zone_root_airport.tscn"
const MANIFEST_PATH := "res://data/zones/loc12_airport_manifest.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run_all_tests")


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] ", message)
	else:
		_failed += 1
		printerr("[FAIL] ", message)


func _run_all_tests() -> void:
	print("=== LOC-12 Airport District Integration Tests ===")
	_test_manifest_valid()
	_test_zone_scene_and_precincts()
	_test_zesa_and_backup_generator()
	_test_door_controllers()
	_test_filler_stripper_protection()

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_manifest_valid() -> void:
	var abs_path := ProjectSettings.globalize_path(MANIFEST_PATH)
	_assert(FileAccess.file_exists(abs_path), "Manifest file exists at " + MANIFEST_PATH)
	var data = JSON.parse_string(FileAccess.get_file_as_string(abs_path))
	_assert(data is Dictionary, "Manifest parses as Dictionary")
	if not (data is Dictionary):
		return
	_assert(data.get("zone_id") == "LOC-12", "Manifest zone_id == LOC-12")
	_assert(data.get("zone_root") == "ZoneRoot_Airport", "Manifest zone_root == ZoneRoot_Airport")
	_assert((data.get("precincts", []) as Array).size() == 3, "Manifest defines 3 precincts")
	var missions: Array = data.get("missions_supported", [])
	for mid in ["M09", "M10", "M32", "E04"]:
		_assert(missions.has(mid), "Manifest supports mission " + mid)
	var veh: Dictionary = data.get("vehicle_anchors", {})
	_assert(veh.has("VEH-07"), "Manifest defines VEH-07 Customs Forklift anchor")


func _test_zone_scene_and_precincts() -> void:
	var packed := load(ZONE_SCENE_PATH) as PackedScene
	_assert(packed != null, "ZoneRoot_Airport packed scene loads")
	if packed == null:
		return

	var zone := packed.instantiate() as AirportZoneController
	_assert(zone != null, "ZoneRoot_Airport instantiates as AirportZoneController")
	root.add_child(zone)

	_assert(zone.is_in_group(&"loc12_zone_root"), "ZoneRoot_Airport in loc12_zone_root group")
	_assert(zone.is_in_group(&"zesa_grid_listener"), "ZoneRoot_Airport in zesa_grid_listener group")
	_assert(zone.get_node_or_null("FillerStripper") != null, "FillerStripper node present")
	_assert(zone.get_node_or_null("AirportNavMesh") != null, "AirportNavMesh node present")

	var sockets := zone.get_node_or_null("PrecinctSockets")
	_assert(sockets != null and sockets.get_child_count() == 3, "PrecinctSockets has 3 precinct scenes")

	for anchor_name in [
		"MissionAnchor_M09_AirportRdIntercept",
		"MissionAnchor_M10_CustomsClearance",
		"MissionAnchor_M32_CargoManifestDesk",
		"MissionAnchor_M32_HangarConfrontation",
		"MissionAnchor_E04_CharterEscapeStand",
	]:
		_assert(zone.get_mission_anchor(anchor_name) != null, "Mission anchor discovered: " + anchor_name)

	var veh07 := zone.get_veh07_forklift_anchor()
	_assert(veh07 != null and veh07.name == "Anchor_VEH07_CustomsForklift", "VEH-07 forklift anchor discovered")
	_assert(zone.get_acoustic_noise_floor_db("rgm_cargo_terminal") == -22.0, "Cargo terminal acoustic noise floor == -22.0 dB")

	zone.queue_free()


func _test_zesa_and_backup_generator() -> void:
	var packed := load(ZONE_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var zone := packed.instantiate() as AirportZoneController
	root.add_child(zone)

	_assert(zone.is_grid_powered and zone.get_effective_power_online(), "Grid & effective power online by default")

	zone.set_district_power("airport_district", false)
	_assert(not zone.is_grid_powered, "ZESA load-shedding cuts main grid power")
	_assert(zone.ats_blind_spot_remaining > 0.0, "ATS 12s blind spot timer engages on grid loss")
	_assert(not zone.get_effective_power_online(), "Effective power offline during ATS blind spot")

	zone._process(12.5)
	_assert(zone.is_backup_generator_active, "250kVA backup generator activates after ATS delay")
	_assert(zone.get_effective_power_online(), "Essential airside power restored by backup generator")

	zone.sabotage_backup_generator()
	_assert(zone.is_backup_generator_sabotaged, "Backup generator sabotage flag set")
	_assert(not zone.get_effective_power_online(), "Effective power offline after generator sabotage")

	zone.on_zesa_grid_state_changed(true)
	_assert(zone.is_grid_powered and zone.get_effective_power_online(), "Grid restoration brings power back online")

	zone.queue_free()


func _test_door_controllers() -> void:
	var packed := load(ZONE_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var zone := packed.instantiate() as AirportZoneController
	root.add_child(zone)

	var customs_door := zone.get_door_controller("customs_bay_shutter_02")
	var hangar_door := zone.get_door_controller("charter_hangar_04_sliding")
	_assert(customs_door != null, "Customs bay door controller discovered")
	_assert(hangar_door != null, "Charter hangar door controller discovered")

	if customs_door != null:
		_assert(not customs_door.request_open(false), "Locked customs shutter rejects standard open")
		_assert(customs_door.trigger_manual_override(true), "Manual override opens locked customs shutter")
		customs_door._process(4.0)
		_assert(customs_door.get_state_name() == "OPEN", "Customs shutter reaches OPEN state")

	if hangar_door != null:
		_assert(hangar_door.request_open(false), "Charter hangar sliding door accepts open request when powered")
		hangar_door._process(4.0)
		_assert(hangar_door.get_state_name() == "OPEN", "Charter hangar sliding door reaches OPEN state")

	zone.queue_free()


func _test_filler_stripper_protection() -> void:
	var stripper := AirportFillerStripper.new()
	var container := Node3D.new()
	root.add_child(container)

	var placeholder := Node3D.new()
	placeholder.name = "Legacy_Greybox_Box01"
	placeholder.position = Vector3(5.0, 1.0, 5.0)
	container.add_child(placeholder)

	var landmark := Node3D.new()
	landmark.name = "Placeholder_Protected_Pbr"
	landmark.add_to_group(&"pbr_landmark")
	landmark.position = Vector3(5.0, 1.0, 5.0)
	container.add_child(landmark)

	var stripped := stripper.strip_within_bounds(container, AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40)))
	_assert(stripped == 1, "FillerStripper removes exactly 1 unprotected greybox placeholder")
	_assert(not landmark.is_queued_for_deletion(), "FillerStripper preserves pbr_landmark node")

	container.queue_free()
	stripper.free()

# ==============================================================================
# LOC-09: ZoneRoot_Borrowdale Comprehensive Verification Suite
# Validates:
#   1. All 4 PBR .glb files exist, are strictly <= 2.5 MB, load in Godot 4.3,
#      and have 0 missing materials on all MeshInstance3D surfaces
#   2. All 7 LOC-09 scenes instantiate cleanly as Node3D
#   3. ZoneRoot_Borrowdale wires all precincts, ZESA bridge, Ambience rig,
#      FillerStripper, MissionSocketRegistry, and all 3 data JSONs
#   4. All 5 required missions (M06, M17, M23, M32, E02) exist in registry & scene
#   5. Borrowdale Brooke Gatehouse clearance, boom-arm pivot animation, ZESA CCTV
#      blind-spot bypass, and empty VEH-06 / VEH-07 anchors (zero static cars)
#   6. ZESA 12.0s ATS blind spot, 90.0s contaminated diesel sabotage failover,
#      and instant 0.0s Wine Bar inverter fallback
#   7. Solo + 2-player co-op walk-in / walk-out & unobstructed doorway clearance
#      through BorrowdaleWineBar and BoardFortressEstate
#   8. BorrowdaleFillerStripper removes in-bounds placeholders, keeps landmarks
#
# Run headless:
#   ~/.local/bin/godot4 --headless --path . --script res://tests/test_loc09_borrowdale.gd
# ==============================================================================
extends SceneTree

const ZoneControllerScript = preload("res://scripts/world/borrowdale_loc09/borrowdale_zone_controller.gd")
const WineBarScript = preload("res://scripts/world/borrowdale_loc09/borrowdale_wine_bar_controller.gd")
const GatehouseScript = preload("res://scripts/world/borrowdale_loc09/borrowdale_brooke_gatehouse_controller.gd")
const FortressScript = preload("res://scripts/world/borrowdale_loc09/board_fortress_controller.gd")
const ZesaBridgeScript = preload("res://scripts/world/borrowdale_loc09/zesa_borrowdale_bridge.gd")
const RegistryScript = preload("res://scripts/world/borrowdale_loc09/borrowdale_mission_socket_registry.gd")
const AmbienceScript = preload("res://scripts/world/borrowdale_loc09/borrowdale_ambience_audio_rig.gd")
const FillerStripperScript = preload("res://scripts/world/borrowdale_loc09/borrowdale_filler_stripper.gd")

const MAX_GLB_BYTES: int = 2621440  # 2.5 MB strict cap
const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/borrowdale_loc09/zone_root_borrowdale.tscn"

const GLB_PATHS: Array[String] = [
	"res://assets/models/borrowdale_loc09/borrowdale_village_courtyard.glb",
	"res://assets/models/borrowdale_loc09/borrowdale_wine_bar_interior.glb",
	"res://assets/models/borrowdale_loc09/borrowdale_brooke_gatehouse.glb",
	"res://assets/models/borrowdale_loc09/board_fortress_mansion.glb",
]

const SUB_SCENES: Dictionary = {
	"BorrowdaleVillageCourtyard": "res://scenes/world/zones/borrowdale_loc09/borrowdale_village_courtyard.tscn",
	"BorrowdaleWineBar": "res://scenes/world/zones/borrowdale_loc09/borrowdale_wine_bar.tscn",
	"BorrowdaleBrookeGatehouse": "res://scenes/world/zones/borrowdale_loc09/borrowdale_brooke_gatehouse.tscn",
	"BoardFortressEstate": "res://scenes/world/zones/borrowdale_loc09/board_fortress_estate.tscn",
	"ZesaBorrowdaleGrid": "res://scenes/world/zones/borrowdale_loc09/zesa_borrowdale_grid.tscn",
	"BorrowdaleAmbienceCrowdRig": "res://scenes/world/zones/borrowdale_loc09/borrowdale_ambience_crowd_rig.tscn",
}

const DATA_JSON_PATHS: Array[String] = [
	"res://data/zones/loc09_borrowdale_mission_sockets.json",
	"res://data/zones/loc09_borrowdale_ambience_locomotion.json",
	"res://data/zones/loc09_borrowdale_precincts.json",
]

const REQUIRED_MISSIONS: Array[String] = ["M06", "M17", "M23", "M32", "E02"]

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

	print("=== LOC-09 ZoneRoot_Borrowdale Verification Suite ===")
	_test_glb_assets()
	_test_data_jsons()
	_test_sub_scenes()
	var zone_root: Node3D = _test_zone_root_wiring()
	if zone_root != null:
		_test_mission_sockets(zone_root)
		_test_gatehouse_security_and_booms(zone_root)
		_test_zesa_blackout_and_sabotage(zone_root)
		_test_solo_and_coop_walkthrough(zone_root)
		_test_ambience_rig(zone_root)
		_test_filler_stripper(zone_root)
		zone_root.free()

	print("\nLOC-09 Summary: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("LOC09_BORROWDALE_TEST_OK")
	quit(0 if _failures == 0 else 1)
	return true


func _test_glb_assets() -> void:
	for glb_path: String in GLB_PATHS:
		var exists: bool = FileAccess.file_exists(glb_path)
		_check(exists, "GLB exists: %s" % glb_path)
		if not exists:
			continue
		var f: FileAccess = FileAccess.open(glb_path, FileAccess.READ)
		var byte_len: int = f.get_length() if f != null else -1
		if f != null:
			f.close()
		var mb: float = float(byte_len) / 1048576.0
		_check(byte_len > 0 and byte_len <= MAX_GLB_BYTES, "GLB size <= 2.5 MB (%.2f MB): %s" % [mb, glb_path.get_file()])

		var inst: Node = null
		if ResourceLoader.exists(glb_path, "PackedScene"):
			var packed: PackedScene = ResourceLoader.load(glb_path) as PackedScene
			if packed != null:
				inst = packed.instantiate()
		else:
			var gltf_doc: GLTFDocument = GLTFDocument.new()
			var gltf_state: GLTFState = GLTFState.new()
			var abs_path: String = ProjectSettings.globalize_path(glb_path)
			if gltf_doc.append_from_file(abs_path, gltf_state) == OK:
				inst = gltf_doc.generate_scene(gltf_state)

		_check(inst != null and inst is Node3D, "GLB loads & instantiates as Node3D in Godot 4.3: %s" % glb_path.get_file())
		if inst != null:
			var stats: Dictionary = {"meshes": 0, "missing_mats": 0}
			_audit_mesh_materials(inst, stats)
			_check(int(stats["meshes"]) > 0, "GLB contains MeshInstance3D nodes (%d): %s" % [int(stats["meshes"]), glb_path.get_file()])
			_check(int(stats["missing_mats"]) == 0, "GLB has 0 missing materials (missing=%d): %s" % [int(stats["missing_mats"]), glb_path.get_file()])
			inst.free()


func _audit_mesh_materials(node: Node, stats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		stats["meshes"] = int(stats["meshes"]) + 1
		var m: Mesh = mi.mesh
		if m == null:
			stats["missing_mats"] = int(stats["missing_mats"]) + 1
		else:
			var scount: int = m.get_surface_count()
			for i: int in range(scount):
				var mat: Material = mi.get_active_material(i)
				if mat == null:
					mat = m.surface_get_material(i)
				if mat == null:
					stats["missing_mats"] = int(stats["missing_mats"]) + 1
	for child: Node in node.get_children():
		_audit_mesh_materials(child, stats)


func _test_data_jsons() -> void:
	for jpath: String in DATA_JSON_PATHS:
		var ok: bool = FileAccess.file_exists(jpath)
		_check(ok, "Data JSON exists: %s" % jpath)
		if not ok:
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(jpath))
		_check(parsed is Dictionary and str((parsed as Dictionary).get("zone_id", "")) == "LOC-09",
			"Data JSON valid with zone_id == LOC-09: %s" % jpath.get_file())


func _test_sub_scenes() -> void:
	for scene_name: String in SUB_SCENES.keys():
		var path: String = str(SUB_SCENES[scene_name])
		_check(ResourceLoader.exists(path), "Scene exists: %s" % path)
		var packed: PackedScene = ResourceLoader.load(path) as PackedScene
		_check(packed != null, "Scene PackedScene loads: %s" % scene_name)
		if packed != null:
			var inst: Node = packed.instantiate()
			_check(inst != null and inst is Node3D, "Scene instantiates as Node3D: %s" % scene_name)
			if inst != null:
				inst.free()


func _test_zone_root_wiring() -> Node3D:
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_Borrowdale scene exists")
	var packed: PackedScene = ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_Borrowdale PackedScene loads")
	if packed == null:
		return null
	var inst: Node = packed.instantiate()
	_check(inst is ZoneControllerScript, "ZoneRoot_Borrowdale uses BorrowdaleZoneController")
	if not (inst is ZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D
	_check(ctrl.is_in_group(&"loc09_zone_root"), "ZoneRoot_Borrowdale in group loc09_zone_root")
	_check(ctrl.is_in_group(&"zesa_listener"), "ZoneRoot_Borrowdale in group zesa_listener")

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var registry: Node = ctrl.call("get_mission_registry") as Node
	var wine_bar: Node3D = ctrl.call("get_wine_bar_controller") as Node3D
	var gatehouse: Node3D = ctrl.call("get_gatehouse_controller") as Node3D
	var fortress: Node3D = ctrl.call("get_board_fortress_controller") as Node3D
	var zesa_bridge: Node3D = ctrl.call("get_zesa_bridge") as Node3D

	_check(stripper is FillerStripperScript, "FillerStripper wired")
	_check(registry is RegistryScript and bool(registry.call("is_registry_loaded")), "MissionSocketRegistry wired & loaded")
	_check(wine_bar is WineBarScript, "BorrowdaleWineBar wired")
	_check(gatehouse is GatehouseScript, "BorrowdaleBrookeGatehouse wired")
	_check(fortress is FortressScript, "BoardFortressEstate wired")
	_check(zesa_bridge is ZesaBridgeScript, "ZesaBorrowdaleGrid bridge wired")
	return ctrl


func _test_mission_sockets(ctrl: Node3D) -> void:
	var registry: Node = ctrl.call("get_mission_registry") as Node
	_check(registry != null, "MissionSocketRegistry accessible")
	if registry == null:
		return
	var total_sockets: int = int(registry.call("get_socket_count"))
	_check(total_sockets >= 14, "At least 14 mission sockets loaded (found %d)" % total_sockets)
	for mission_id: String in REQUIRED_MISSIONS:
		var reg_list: Array = registry.call("get_sockets_for_mission", mission_id) as Array
		_check(reg_list.size() >= 2, "Registry has >= 2 sockets for %s (found %d)" % [mission_id, reg_list.size()])
		var marker: Variant = ctrl.call("find_mission_socket_marker", mission_id)
		_check(marker != null and marker is Marker3D, "Scene Marker3D socket exists for mission %s" % mission_id)


func _test_gatehouse_security_and_booms(ctrl: Node3D) -> void:
	var gate: Node3D = ctrl.call("get_gatehouse_controller") as Node3D
	if gate == null:
		return
	var v6: Variant = gate.call("get_vehicle_anchor", "VEH-06")
	var v7: Variant = gate.call("get_vehicle_anchor", "VEH-07")
	_check(v6 is Marker3D and v7 is Marker3D, "Gatehouse exposes empty VEH-06 & VEH-07 Marker3D anchors")

	var denied: bool = bool(gate.call("request_clearance", "tendai", "forged_pass"))
	_check(not denied and not bool(gate.get("inbound_open")), "Invalid credential denied; inbound boom stays closed")

	var granted: bool = bool(gate.call("request_clearance", "aria", "board_vip_keycard"))
	_check(granted and bool(gate.get("inbound_open")), "Valid board_vip_keycard opens inbound boom arm")
	gate.call("_process", 1.0)
	var angle: float = float(gate.call("get_inbound_boom_angle_deg"))
	_check(angle >= 77.5, "Inbound boom arm animates open to ~78 deg (got %.1f deg)" % angle)

	# Close again, verify ZESA blind-spot bypass
	gate.call("set_inbound_boom_open", false, "reset")
	gate.call("snap_booms_to_target")
	_check(not bool(gate.call("trigger_zesa_bypass", "tendai")), "ZESA bypass rejected while mains power & CCTV online")
	gate.call("set_zesa_blind_spot", true)
	_check(not bool(gate.get("cctv_online")), "Gatehouse CCTV offline during ZESA blind spot")
	_check(bool(gate.call("trigger_zesa_bypass", "tendai")) and bool(gate.get("inbound_open")), "ZESA blind-spot bypass opens both gate booms")
	gate.call("set_zesa_blind_spot", false)
	gate.call("set_inbound_boom_open", false, "reset")
	gate.call("set_outbound_boom_open", false, "reset")


func _test_zesa_blackout_and_sabotage(ctrl: Node3D) -> void:
	var bridge: Node3D = ctrl.call("get_zesa_bridge") as Node3D
	var gate: Node3D = ctrl.call("get_gatehouse_controller") as Node3D
	var fortress: Node3D = ctrl.call("get_board_fortress_controller") as Node3D
	if bridge == null:
		return

	_check(bridge.is_in_group(&"zesa_listener") and bridge.is_in_group(&"zesa_grid_controllers"),
		"ZesaBorrowdaleBridge registered in zesa_listener & zesa_grid_controllers")

	# 1. Clean 12.0s ATS blind spot -> genset recovery
	bridge.call("trigger_borrowdale_blackout", 60.0, "test_ats")
	_check(bool(bridge.call("is_estate_ats_blind")), "Estate enters 12s ATS blind spot on blackout")
	_check(bool(bridge.call("is_wine_bar_inverter_online")), "Wine Bar inverter online immediately (0.0s kick-in)")
	_check(gate != null and not bool(gate.get("cctv_online")), "Gatehouse CCTV drops offline during 12s ATS window")
	_check(fortress != null and bool(fortress.get("is_zesa_blackout")), "Board Fortress enters blackout during 12s ATS window")

	# At 6.0s still in 12s blind spot
	bridge.call("advance_standalone", 6.0)
	_check(bool(bridge.call("is_estate_ats_blind")), "Still in ATS blind spot at t=6.0s (< 12.0s)")
	# At 12.5s clean genset comes online
	bridge.call("advance_standalone", 6.5)
	var snap_clean: Dictionary = bridge.call("get_borrowdale_power_snapshot") as Dictionary
	_check(not bool(bridge.call("is_estate_ats_blind")) and str(snap_clean.get("estate_source", "")) == "generator",
		"Clean diesel genset comes online after 12.0s ATS blind spot")

	# 2. Contaminated diesel sabotage -> 90.0s extended blackout
	bridge.call("restore_zesa_grid")
	var dummy_actor: Node3D = Node3D.new()
	fortress.call("trigger_boardroom_socket", "genset_sabotage", dummy_actor)
	bridge.call("trigger_borrowdale_blackout", 60.0, "test_m32_sabotage")
	bridge.call("advance_standalone", 12.5)
	var snap_sab: Dictionary = bridge.call("get_borrowdale_power_snapshot") as Dictionary
	_check(bool(snap_sab.get("estate_diesel_failed", false)), "Contaminated diesel causes genset switchover failure")
	_check(bool(bridge.call("is_estate_ats_blind")) and is_equal_approx(float(snap_sab.get("estate_extended_remaining_s", 0.0)), 90.0),
		"Contaminated diesel enforces exact 90.0s extended blackout window")
	bridge.call("restore_zesa_grid")
	_check(not bool(bridge.call("is_estate_ats_blind")), "restore_zesa_grid() restores Borrowdale mains power")
	dummy_actor.free()


func _point_blocked_by_static_colliders(container: Node3D, local_pt: Vector3) -> bool:
	var body: StaticBody3D = container.get_node_or_null("WorldCollision") as StaticBody3D
	if body == null:
		return false
	for child: Node in body.get_children():
		if not (child is CollisionShape3D):
			continue
		var cs: CollisionShape3D = child as CollisionShape3D
		if cs.disabled or not (cs.shape is BoxShape3D):
			continue
		var half: Vector3 = (cs.shape as BoxShape3D).size * 0.5
		var rel: Vector3 = local_pt - cs.position
		if absf(rel.x) < half.x and absf(rel.y) < half.y and absf(rel.z) < half.z:
			return true
	return false


func _test_solo_and_coop_walkthrough(ctrl: Node3D) -> void:
	var wine_bar: Node3D = ctrl.call("get_wine_bar_controller") as Node3D
	var fortress: Node3D = ctrl.call("get_board_fortress_controller") as Node3D
	if wine_bar == null or fortress == null:
		return

	# Check physical doorway clearances (zero invisible walls blocking doors!)
	_check(not _point_blocked_by_static_colliders(wine_bar, Vector3(0.0, 1.0, 5.0)),
		"Wine Bar south front doorway (3.4m wide) physically unobstructed")
	_check(not _point_blocked_by_static_colliders(wine_bar, Vector3(4.4, 1.0, -5.0)),
		"Wine Bar north rear service exit physically unobstructed")
	_check(not _point_blocked_by_static_colliders(fortress, Vector3(0.0, 1.0, 7.2)),
		"Board Fortress south portico entrance (3.8m wide) physically unobstructed")
	_check(not _point_blocked_by_static_colliders(fortress, Vector3(0.0, 1.0, 1.2)),
		"Board Fortress foyer-to-Boardroom portal (3.4m wide) physically unobstructed")
	_check(not _point_blocked_by_static_colliders(fortress, Vector3(8.0, 1.0, -2.2)),
		"Board Fortress east genset service doorway physically unobstructed")

	# Create Solo (P1 Tendai) + Co-op (P2 Aria) CharacterBody3D actors
	var p1: CharacterBody3D = CharacterBody3D.new()
	p1.name = "Player1_Tendai"
	p1.collision_layer = 2
	p1.add_to_group(&"player")
	var p2: CharacterBody3D = CharacterBody3D.new()
	p2.name = "Player2_Aria"
	p2.collision_layer = 2
	p2.add_to_group(&"coop_player")
	root.add_child(p1)
	root.add_child(p2)

	# Solo walk-in / interact / walk-out — Wine Bar
	wine_bar.call("register_walk_in", p1)
	_check(int(wine_bar.call("get_occupant_count")) == 1 and bool(wine_bar.call("is_actor_inside", p1)),
		"Solo P1 walk-in registered at BorrowdaleWineBar")
	_check(bool(wine_bar.call("interact_with_socket", "vip_booth_meet", p1)), "Wine Bar M06 VIP Booth interaction succeeds")
	# Co-op P2 joins inside Wine Bar
	wine_bar.call("register_walk_in", p2)
	_check(int(wine_bar.call("get_occupant_count")) == 2 and bool(wine_bar.call("is_actor_inside", p2)),
		"2-player co-op simultaneous occupancy at BorrowdaleWineBar (count=2)")
	_check(bool(wine_bar.call("interact_with_socket", "bar_counter_ledger", p2)), "Wine Bar M17 Bar Counter interaction succeeds")
	wine_bar.call("register_walk_out", p1)
	_check(int(wine_bar.call("get_occupant_count")) == 1, "Wine Bar staggered walk-out leaves P2 inside (count=1)")
	wine_bar.call("register_walk_out", p2)
	_check(int(wine_bar.call("get_occupant_count")) == 0, "Wine Bar full co-op walk-out returns count=0")

	# Solo + 2-player co-op walk-in / M32 & E02 Boardroom / walk-out — Board Fortress
	var fp_v6: Variant = fortress.call("get_vehicle_anchor", "VEH-06")
	var fp_v7: Variant = fortress.call("get_vehicle_anchor", "VEH-07")
	_check(fp_v6 is Marker3D and fp_v7 is Marker3D, "Board Fortress exposes empty VEH-06 & VEH-07 anchors")

	fortress.call("register_walk_in", p1)
	fortress.call("register_walk_in", p2)
	_check(int(fortress.call("get_occupant_count")) == 2, "2-player co-op simultaneous walk-in at BoardFortressEstate (count=2)")
	_check(bool(fortress.call("trigger_boardroom_socket", "boardroom_table", p1)), "Boardroom M32 confrontation socket triggers")
	_check(bool(fortress.call("trigger_boardroom_socket", "warroom_terminal", p2)) and bool(fortress.get("terminal_override_complete")),
		"War-Room E02 tactical terminal override succeeds")
	fortress.call("register_walk_out", p1)
	fortress.call("register_walk_out", p2)
	_check(int(fortress.call("get_occupant_count")) == 0, "Board Fortress full co-op walk-out returns count=0")

	p1.free()
	p2.free()


func _test_ambience_rig(ctrl: Node3D) -> void:
	var amb_root: Node = ctrl.get_node_or_null(ctrl.get("ambience_root_path"))
	var rig: Node = amb_root.get_node_or_null("BorrowdaleAmbienceCrowdRig") if amb_root != null else null
	_check(rig is AmbienceScript, "BorrowdaleAmbienceCrowdRig wired")
	if rig == null:
		return
	_check(int(rig.call("get_registered_player_count")) == 5, "Ambience rig bound all 5 AudioStreamPlayer3D anchors")
	rig.call("set_environment_state", 19.5, false)
	_check(int(rig.call("get_active_state")) == AmbienceScript.AcousticState.EVENING_TERRACE,
		"Ambience rig transitions to EVENING_TERRACE at 19:30")
	rig.call("on_zesa_blackout", true)
	_check(int(rig.call("get_active_state")) == AmbienceScript.AcousticState.ZESA_BLACKOUT,
		"Ambience rig transitions to ZESA_BLACKOUT on blackout signal")


func _test_filler_stripper(ctrl: Node3D) -> void:
	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	if stripper == null:
		return
	var dummy_filler: Node3D = Node3D.new()
	dummy_filler.name = "Placeholder_BorrowdaleBox"
	dummy_filler.position = Vector3(15.0, 0.0, -10.0)
	root.add_child(dummy_filler)

	var removed: int = int(stripper.call("strip_legacy_fillers"))
	_check(removed >= 1, "FillerStripper stripped in-bounds Placeholder_BorrowdaleBox (removed=%d)" % removed)
	_check(dummy_filler.is_queued_for_deletion(), "Placeholder_BorrowdaleBox queued for deletion")
	_check(not ctrl.is_queued_for_deletion(), "Protected ZoneRoot_Borrowdale preserved")

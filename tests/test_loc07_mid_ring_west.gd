# ==============================================================================
# LOC-07: ZoneRoot_MidRingWest Automated Verification Suite (Godot 4.3 Headless)
# Validates:
#   1. All 7 scenes exist, load as PackedScene, and instantiate cleanly
#   2. All 4 PBR .glb files exist, are <= 2.5 MB, parse cleanly, and have 0 missing materials
#   3. ZoneRoot_MidRingWest mounts all 4 precincts, FillerStripper, Registry, ZESA, Ambience
#   4. All 6 mission sockets (M02, M17, M25, S04_01, S04_02, S04_03) in registry & scene
#   5. Second St Ext dealerships have 6 VEH-04/VEH-08 anchor markers & ZERO static vehicles
#   6. SYS-02 ZESA grid blackout, 12.0s ATS blind spot, 90.0s diesel sabotage, & Mai Moyo
#      0.0s inverter backup lighting fallback + interactive sockets
#   7. MidRingWestFillerStripper strips in-bounds placeholders while protecting landmarks
#   8. Real physics CharacterBody3D solo + 2-player co-op walk-in & walk-out through
#      Mai Moyo's open garden flat doorway + solid perimeter wall verification
#
# Run headless:
#   ~/.local/bin/godot4 --headless --path . --script res://tests/test_loc07_mid_ring_west.gd
# ==============================================================================
extends SceneTree

const ZoneControllerScript = preload("res://scripts/world/mid_ring_west_loc07/mid_ring_west_zone_controller.gd")
const FillerStripperScript = preload("res://scripts/world/mid_ring_west_loc07/mid_ring_west_filler_stripper.gd")
const MissionRegistryScript = preload("res://scripts/world/mid_ring_west_loc07/mid_ring_west_mission_socket_registry.gd")
const MaiMoyoScript = preload("res://scripts/world/mid_ring_west_loc07/mai_moyo_garden_flat_controller.gd")
const ZesaBridgeScript = preload("res://scripts/world/mid_ring_west_loc07/zesa_mid_ring_west_bridge.gd")
const AmbienceRigScript = preload("res://scripts/world/mid_ring_west_loc07/mid_ring_west_ambience_audio_rig.gd")
const ZesaGridControllerScript = preload("res://scripts/systems/zesa_grid_controller.gd")

const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/mid_ring_west_loc07/zone_root_mid_ring_west.tscn"
const SUB_SCENES: Dictionary = {
	"AvondaleShoppingCentre": "res://scenes/world/zones/mid_ring_west_loc07/avondale_shopping_centre.tscn",
	"MaiMoyoGardenFlat": "res://scenes/world/zones/mid_ring_west_loc07/mai_moyo_garden_flat.tscn",
	"SecondStDealerships": "res://scenes/world/zones/mid_ring_west_loc07/second_st_dealerships.tscn",
	"WestgateBelvedere": "res://scenes/world/zones/mid_ring_west_loc07/westgate_belvedere.tscn",
	"ZesaMidRingWestGrid": "res://scenes/world/zones/mid_ring_west_loc07/zesa_mid_ring_west_grid.tscn",
	"MidRingWestAmbienceCrowdRig": "res://scenes/world/zones/mid_ring_west_loc07/mid_ring_west_ambience_crowd_rig.tscn",
}
const GLB_ASSETS: Array[String] = [
	"res://assets/models/mid_ring_west_loc07/avondale_shopping_arcade.glb",
	"res://assets/models/mid_ring_west_loc07/mai_moyo_garden_flat.glb",
	"res://assets/models/mid_ring_west_loc07/second_st_dealership_yard.glb",
	"res://assets/models/mid_ring_west_loc07/westgate_belvedere_plaza.glb",
]
const REQUIRED_MISSIONS: Array[String] = ["M02", "M17", "M25", "S04_01", "S04_02", "S04_03"]
const MAX_GLB_BYTES: int = 2621440  # 2.5 MB strict cap

var _checks: int = 0
var _failures: int = 0
var _started: bool = false


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("[PASS] ", label)
	else:
		_failures += 1
		printerr("[FAIL] ", label)


func _process(_delta: float) -> bool:
	if _started:
		return false
	_started = true
	_run_all_tests()
	return false


func _run_all_tests() -> void:
	print("=== LOC-07 Mid-Ring West (ZoneRoot_MidRingWest) Verification Suite ===")
	_test_glb_assets()
	_test_sub_scenes()

	var zesa_sys: Node = ZesaGridControllerScript.new()
	zesa_sys.name = "ZesaGridController"
	zesa_sys.set("auto_tick", false)
	root.add_child(zesa_sys)

	var zone_root: Node3D = _test_zone_root_wiring()
	if zone_root != null:
		_test_mission_sockets(zone_root)
		_test_dealership_vehicle_anchors(zone_root)
		_test_zesa_blackout_and_inverter(zone_root, zesa_sys)
		_test_filler_stripper(zone_root)
		await _test_mai_moyo_walkability_solo_and_coop(zone_root)
		zone_root.queue_free()

	zesa_sys.queue_free()
	await process_frame

	print("\nLOC-07 Summary: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("LOC07_MID_RING_WEST_TEST_OK")
	quit(0 if _failures == 0 else 1)


func _test_glb_assets() -> void:
	for glb_path: String in GLB_ASSETS:
		var exists: bool = FileAccess.file_exists(glb_path)
		_check(exists, "GLB exists: %s" % glb_path)
		if not exists:
			continue
		var f: FileAccess = FileAccess.open(glb_path, FileAccess.READ)
		var sz: int = f.get_length() if f != null else -1
		if f != null:
			f.close()
		_check(sz > 0 and sz <= MAX_GLB_BYTES, "GLB size <= 2.5 MB (%d B / %.3f MB): %s" % [sz, float(sz) / 1048576.0, glb_path.get_file()])

		var gltf_doc: GLTFDocument = GLTFDocument.new()
		var gltf_state: GLTFState = GLTFState.new()
		var abs_path: String = ProjectSettings.globalize_path(glb_path)
		var err: Error = gltf_doc.append_from_file(abs_path, gltf_state)
		_check(err == OK, "GLB parses cleanly via GLTFDocument: %s" % glb_path.get_file())
		if err != OK:
			continue
		var gen: Node = gltf_doc.generate_scene(gltf_state)
		_check(gen != null, "GLB generates scene node: %s" % glb_path.get_file())
		if gen != null:
			var stats: Dictionary = {"meshes": 0, "surfaces": 0, "missing_mats": 0, "tris": 0}
			_audit_mesh_tree(gen, stats)
			_check(int(stats["meshes"]) >= 5, "GLB has >= 5 MeshInstance3D nodes (%d): %s" % [int(stats["meshes"]), glb_path.get_file()])
			_check(int(stats["tris"]) >= 200, "GLB has high-detail geometry (%d tris): %s" % [int(stats["tris"]), glb_path.get_file()])
			_check(int(stats["missing_mats"]) == 0, "GLB has 0 missing materials (missing=%d): %s" % [int(stats["missing_mats"]), glb_path.get_file()])
			gen.free()


func _audit_mesh_tree(node: Node, stats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mi.mesh
		if mesh != null:
			stats["meshes"] = int(stats["meshes"]) + 1
			var surf_count: int = mesh.get_surface_count()
			stats["surfaces"] = int(stats["surfaces"]) + surf_count
			for s: int in range(surf_count):
				var mat: Material = mi.get_active_material(s)
				if mat == null:
					mat = mesh.surface_get_material(s)
				if mat == null:
					stats["missing_mats"] = int(stats["missing_mats"]) + 1
				var arrays: Array = mesh.surface_get_arrays(s)
				if arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
					stats["tris"] = int(stats["tris"]) + int((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
				elif arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
					stats["tris"] = int(stats["tris"]) + int((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
	for child: Node in node.get_children():
		_audit_mesh_tree(child, stats)


func _test_sub_scenes() -> void:
	for sc_name: String in SUB_SCENES.keys():
		var path: String = str(SUB_SCENES[sc_name])
		_check(ResourceLoader.exists(path), "Sub-scene exists: %s" % path)
		var packed: PackedScene = ResourceLoader.load(path) as PackedScene
		_check(packed != null, "Sub-scene PackedScene loads: %s" % sc_name)
		if packed != null:
			var inst: Node = packed.instantiate()
			_check(inst != null and inst is Node3D, "Sub-scene instantiates as Node3D: %s" % sc_name)
			if inst != null:
				inst.free()


func _test_zone_root_wiring() -> Node3D:
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_MidRingWest scene exists")
	var packed: PackedScene = ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_MidRingWest PackedScene loads")
	if packed == null:
		return null

	var inst: Node = packed.instantiate()
	_check(inst is ZoneControllerScript, "ZoneRoot_MidRingWest uses MidRingWestZoneController")
	if not (inst is ZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var reg: Node = ctrl.get_node_or_null(ctrl.get("mission_registry_path"))
	var zesa_bridge: Node = ctrl.call("get_zesa_bridge") as Node
	var amb_rig: Node = ctrl.call("get_ambience_rig") as Node
	var moyo: Node = ctrl.call("get_mai_moyo_controller") as Node
	var manifest: Dictionary = ctrl.get("manifest_data") as Dictionary

	_check(stripper is FillerStripperScript, "FillerStripper wired (MidRingWestFillerStripper)")
	_check(reg is MissionRegistryScript, "MissionSocketRegistry wired (MidRingWestMissionSocketRegistry)")
	_check(zesa_bridge is ZesaBridgeScript, "ZesaMidRingWestBridge wired")
	_check(amb_rig is AmbienceRigScript, "MidRingWestAmbienceAudioRig wired (5 players=%s)" % str(int(amb_rig.call("get_player_count")) == 5))
	_check(moyo is MaiMoyoScript, "MaiMoyoGardenFlatController wired")
	_check(str(manifest.get("zone_id", "")) == "LOC-07", "Manifest loaded with zone_id == LOC-07")
	_check(ctrl.is_in_group(&"zesa_listener"), "ZoneRoot_MidRingWest in zesa_listener group")
	return ctrl


func _test_mission_sockets(ctrl: Node3D) -> void:
	var reg: Node = ctrl.call("get_mission_registry") as Node
	_check(reg != null and bool(reg.call("is_registry_loaded")), "MissionSocketRegistry loaded JSON")
	if reg == null:
		return
	for mission_id: String in REQUIRED_MISSIONS:
		var list: Array = reg.call("get_sockets_for_mission", mission_id) as Array
		_check(list.size() >= 1, "Registry contains mission sockets for %s (count=%d)" % [mission_id, list.size()])
		var marker: Variant = ctrl.call("find_mission_socket_marker", mission_id)
		_check(marker != null and marker is Marker3D, "Scene Marker3D socket present for mission: %s" % mission_id)

	var inv_tags: Array = reg.call("get_sockets_by_bench_tag", "safehouse_inverter") as Array
	var veh_tags: Array = reg.call("get_sockets_by_bench_tag", "veh04_anchor") as Array
	_check(inv_tags.size() >= 2, "Bench Vision tag 'safehouse_inverter' indexed (%d)" % inv_tags.size())
	_check(veh_tags.size() >= 3, "Bench Vision tag 'veh04_anchor' indexed (%d)" % veh_tags.size())


func _test_dealership_vehicle_anchors(ctrl: Node3D) -> void:
	var anchors: Array = ctrl.call("get_vehicle_anchor_markers") as Array
	_check(anchors.size() == 6, "SecondStDealerships has 6 empty VEH-04/VEH-08 anchor markers (found %d)" % anchors.size())

	var dealer: Node = ctrl.get_node_or_null("PrecinctSockets/SecondStDealerships")
	var static_car_hits: int = _count_static_vehicle_meshes(dealer)
	_check(static_car_hits == 0, "SecondStDealerships contains ZERO static toy vehicle meshes (hits=%d)" % static_car_hits)


func _count_static_vehicle_meshes(node: Node) -> int:
	if node == null:
		return 0
	var hits: int = 0
	var nm: String = String(node.name).to_lower()
	if node is MeshInstance3D:
		for tok: String in ["car", "vehicle", "sedan", "suv", "hilux", "markx", "vitz", "wheel_mesh"]:
			if nm.contains(tok):
				hits += 1
				break
	for child: Node in node.get_children():
		hits += _count_static_vehicle_meshes(child)
	return hits


func _test_zesa_blackout_and_inverter(ctrl: Node3D, zesa_sys: Node) -> void:
	var bridge: Node = ctrl.call("get_zesa_bridge") as Node
	var moyo: Node = ctrl.call("get_mai_moyo_controller") as Node
	var amb: Node = ctrl.call("get_ambience_rig") as Node
	_check(bridge.is_in_group(&"zesa_grid_controllers"), "ZesaMidRingWestBridge in zesa_grid_controllers group")

	var zesa_lights: Array[Node] = get_nodes_in_group(&"mid_ring_west_zesa_lights")
	_check(zesa_lights.size() >= 12, "At least 12 ZESA lights registered in mid_ring_west_zesa_lights (found %d)" % zesa_lights.size())

	# Trigger blackout -> 12.0s ATS blind spot + instant 0.0s Mai Moyo inverter fallback
	bridge.call("trigger_zesa_load_shed", 60.0)
	_check(bool(bridge.call("is_ats_blind_spot_active")), "Avondale commercial enters 12.0s ATS blind spot on load-shed")
	_check(str(moyo.call("get_power_mode")) == "inverter", "Mai Moyo Garden Flat instantly switches to inverter backup mode")
	var inv_lamp: OmniLight3D = moyo.get_node_or_null("Lighting/InverterEmergencyLamp") as OmniLight3D
	var main_lamp: OmniLight3D = moyo.get_node_or_null("Lighting/MainLoungeLight") as OmniLight3D
	_check(inv_lamp != null and inv_lamp.visible and main_lamp != null and not main_lamp.visible, "Mai Moyo blackout lighting swaps MainLoungeLight OFF -> InverterEmergencyLamp ON")
	_check(int(amb.call("get_active_state")) == AmbienceRigScript.AcousticState.ZESA_BLACKOUT, "Ambience rig transitions to ZESA_BLACKOUT acoustic state")

	# Advance SYS-02 ZesaGridController past 12.0s -> Avondale genset comes online
	zesa_sys.call("advance", 12.5)
	_check(not bool(bridge.call("is_ats_blind_spot_active")), "Avondale standby genset clears blind spot after 12.0s ATS window")

	# Restore, contaminate Avondale diesel, trigger blackout -> 90.0s extended blackout after 12.0s
	bridge.call("restore_zesa_grid")
	_check(str(moyo.call("get_power_mode")) == "mains", "Mai Moyo Garden Flat returns to mains power on grid restore")

	bridge.call("sabotage_avondale_diesel", true)
	bridge.call("trigger_zesa_load_shed", 60.0)
	zesa_sys.call("advance", 12.5)
	var snap: Dictionary = bridge.call("get_power_snapshot") as Dictionary
	_check(bool(snap.get("diesel_failed", false)), "Contaminated diesel triggers Avondale genset failure after 12.0s ATS")
	_check(bool(bridge.call("is_ats_blind_spot_active")), "90.0s extended diesel sabotage blackout keeps Avondale blind")

	# Test Mai Moyo interactive socket + candle fallback toggle
	var interacted: bool = bool(moyo.call("interact_with_socket", "inverter_panel", moyo))
	_check(interacted, "Mai Moyo 'inverter_panel' socket interaction succeeds")
	var fallback_mode: String = str(moyo.call("toggle_blackout_fallback"))
	_check(fallback_mode == "candle", "Mai Moyo fallback toggles cleanly to candle mode")
	moyo.call("toggle_blackout_fallback")

	# Clean restore
	bridge.call("sabotage_avondale_diesel", false)
	bridge.call("restore_zesa_grid")


func _test_filler_stripper(ctrl: Node3D) -> void:
	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	if stripper == null:
		return
	var dummy_filler: Node3D = Node3D.new()
	dummy_filler.name = "Placeholder_AvondaleBlockout"
	dummy_filler.position = Vector3(-1610.0, 0.0, -2830.0)
	root.add_child(dummy_filler)

	var removed: int = int(stripper.call("strip_legacy_fillers"))
	_check(removed >= 1, "MidRingWestFillerStripper removed in-bounds Placeholder_AvondaleBlockout (removed=%d)" % removed)
	_check(dummy_filler.is_queued_for_deletion(), "Placeholder_AvondaleBlockout queued for deletion")
	_check(not ctrl.is_queued_for_deletion(), "Protected ZoneRoot_MidRingWest preserved by FillerStripper")


func _make_test_actor(actor_name: String, world_pos: Vector3) -> CharacterBody3D:
	var body: CharacterBody3D = CharacterBody3D.new()
	body.name = actor_name
	body.collision_layer = 2
	body.collision_mask = 1
	body.add_to_group(&"player")
	body.add_to_group(&"coop_player")
	var col: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.875, 0.0)
	body.add_child(col)
	body.position = world_pos
	return body


func _walk_actor_toward(actor: CharacterBody3D, target_world: Vector3, max_steps: int = 85, speed: float = 4.5) -> void:
	for _i: int in range(max_steps):
		var delta_xz: Vector3 = Vector3(target_world.x - actor.global_position.x, 0.0, target_world.z - actor.global_position.z)
		if delta_xz.length() <= 0.22:
			actor.velocity = Vector3(0.0, -2.0, 0.0)
			actor.move_and_slide()
			await physics_frame
			break
		var dir: Vector3 = delta_xz.normalized()
		actor.velocity = Vector3(dir.x * speed, -4.0, dir.z * speed)
		actor.move_and_slide()
		await physics_frame


func _test_mai_moyo_walkability_solo_and_coop(ctrl: Node3D) -> void:
	var moyo: Node3D = ctrl.call("get_mai_moyo_controller") as Node3D
	_check(moyo != null, "MaiMoyoGardenFlat ready for physics walk-in/walk-out test")
	if moyo == null:
		return

	var base: Vector3 = moyo.global_position
	var p1: CharacterBody3D = _make_test_actor("Player1_Tendai", base + Vector3(0.0, 0.15, 6.2))
	var p2: CharacterBody3D = _make_test_actor("Player2_Aria", base + Vector3(0.35, 0.15, 6.6))
	root.add_child(p1)
	root.add_child(p2)

	# Settle physics for 3 frames
	for _f: int in range(3):
		p1.velocity = Vector3(0.0, -4.0, 0.0)
		p2.velocity = Vector3(0.0, -4.0, 0.0)
		p1.move_and_slide()
		p2.move_and_slide()
		await physics_frame

	# 1. Solo walk-in: Player 1 walks through wide open doorway (z = +3.4) into lounge (z = 0.0)
	await _walk_actor_toward(p1, base + Vector3(0.0, 0.1, 3.4), 50)
	await _walk_actor_toward(p1, base + Vector3(-1.1, 0.1, -0.2), 70)
	var p1_local_in: Vector3 = p1.global_position - base
	_check(p1_local_in.z < 0.6 and p1.is_on_floor(), "Solo walk-in through Mai Moyo doorway reached interior (local=%s, on_floor=%s)" % [str(p1_local_in), str(p1.is_on_floor())])
	_check(bool(moyo.call("is_actor_inside", p1)), "MaiMoyoGardenFlat registered Player 1 inside interior occupancy area")

	# 2. 2-Player Co-op simultaneous walk-in: Player 2 walks through doorway while Player 1 is inside
	await _walk_actor_toward(p2, base + Vector3(0.0, 0.1, 3.4), 60)
	await _walk_actor_toward(p2, base + Vector3(0.8, 0.1, -0.4), 70)
	var p2_local_in: Vector3 = p2.global_position - base
	var occ_both: Array = moyo.call("get_occupants") as Array
	_check(p2_local_in.z < 0.6 and p2.is_on_floor(), "Co-op Player 2 walk-in through Mai Moyo doorway reached interior (local=%s)" % str(p2_local_in))
	_check(occ_both.size() == 2, "2-Player Co-op both actors simultaneously inside Mai Moyo flat (occupants=%d)" % occ_both.size())

	# 3. Solo + Co-op walk-out back through doorway onto veranda approach
	await _walk_actor_toward(p1, base + Vector3(0.0, 0.1, 3.4), 70)
	await _walk_actor_toward(p1, base + Vector3(-0.3, 0.1, 6.2), 60)
	await _walk_actor_toward(p2, base + Vector3(0.0, 0.1, 3.4), 70)
	await _walk_actor_toward(p2, base + Vector3(0.4, 0.1, 6.2), 60)
	var p1_local_out: Vector3 = p1.global_position - base
	var p2_local_out: Vector3 = p2.global_position - base
	var occ_after: Array = moyo.call("get_occupants") as Array
	_check(p1_local_out.z > 5.2 and p2_local_out.z > 5.2, "Solo + Co-op walk-out exited back through doorway onto veranda (p1.z=%.2f, p2.z=%.2f)" % [p1_local_out.z, p2_local_out.z])
	_check(occ_after.size() == 0, "Mai Moyo occupancy cleanly returns to 0 after co-op walk-out")

	# 4. Solid perimeter wall check (walking into South-West brick wall x = -3.2 stops outside z > 3.7)
	p1.global_position = base + Vector3(-3.2, 0.15, 4.6)
	await _walk_actor_toward(p1, base + Vector3(-3.2, 0.15, 0.0), 45)
	var wall_local: Vector3 = p1.global_position - base
	_check(wall_local.z >= 3.65, "Solid red-brick perimeter wall blocks clipping outside doorway (stopped at z=%.2f)" % wall_local.z)

	p1.queue_free()
	p2.queue_free()
	await physics_frame

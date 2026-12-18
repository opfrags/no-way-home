# ==============================================================================
# LOC-08: ZoneRoot_Highlands Full Verification & Physics Walk-In/Walk-Out Suite
# Validates:
#   1. All 7 scenes load & instantiate cleanly as Node3D
#   2. All 4 GLBs exist, are strictly <= 2.5 MB, and audit with 0 missing materials
#   3. ZoneRoot_Highlands mounts all 4 precincts, ZESA bridge, Ambience rig,
#      FillerStripper, MissionSocketRegistry, and manifests
#   4. All 5 required mission sockets (M06, M12, M13, M21, S07_01) exist in JSON & scene
#   5. ZESA 12.0s ATS switchover + 90.0s sabotaged generator blackout +
#      electric durawall disarm + vault red emergency strobe & keypad bypass
#   6. Queen of Hearts S07_01/NITE-01 Aria badge clone + Tendai PA relay tap
#   7. Ambience audio profiles & FillerStripper runtime verification
#   8. Real CharacterBody3D physics solo + 2-player co-op walk-in/walk-out
#      through 60kVA Generator House -> Subterranean Vault AND Queen of Hearts Market
#
# Run headless:
#   ~/.local/bin/godot4 --headless --path . --script res://tests/test_loc08_highlands.gd
# ==============================================================================
extends SceneTree

const ZoneControllerScript = preload("res://scripts/world/highlands_loc08/highlands_zone_controller.gd")
const FillerStripperScript = preload("res://scripts/world/highlands_loc08/highlands_filler_stripper.gd")
const ZesaBridgeScript = preload("res://scripts/world/highlands_loc08/zesa_highlands_bridge.gd")
const GensetVaultScript = preload("res://scripts/world/highlands_loc08/highlands_genset_vault_controller.gd")
const NightlifeScript = preload("res://scripts/world/highlands_loc08/queen_of_hearts_nightlife_controller.gd")
const MissionRegistryScript = preload("res://scripts/world/highlands_loc08/highlands_mission_socket_registry.gd")
const AmbienceRigScript = preload("res://scripts/world/highlands_loc08/highlands_ambience_audio_rig.gd")
const ZesaGridControllerScript = preload("res://scripts/systems/zesa_grid_controller.gd")

const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/highlands_loc08/zone_root_highlands.tscn"
const PRECINCT_SCENES: Dictionary = {
	"HighlandsSolarMansion": "res://scenes/world/zones/highlands_loc08/highlands_solar_mansion.tscn",
	"HighlandsGensetVault": "res://scenes/world/zones/highlands_loc08/highlands_genset_vault.tscn",
	"QueenOfHeartsMarket": "res://scenes/world/zones/highlands_loc08/queen_of_hearts_market.tscn",
	"DesignQuartersFootbridge": "res://scenes/world/zones/highlands_loc08/design_quarters_footbridge.tscn",
	"ZesaHighlandsGrid": "res://scenes/world/zones/highlands_loc08/zesa_highlands_grid.tscn",
	"HighlandsAmbienceCrowdRig": "res://scenes/world/zones/highlands_loc08/highlands_ambience_crowd_rig.tscn",
}
const GLB_PATHS: Array[String] = [
	"res://assets/models/highlands_loc08/highlands_solar_mansion.glb",
	"res://assets/models/highlands_loc08/highlands_genset_and_vault.glb",
	"res://assets/models/highlands_loc08/queen_of_hearts_market.glb",
	"res://assets/models/highlands_loc08/design_quarters_footbridge.glb",
]
const REQUIRED_MISSIONS: Array[String] = ["M06", "M12", "M13", "M21", "S07_01"]
const MAX_GLB_BYTES: int = 2621440  # 2.5 MB exact

var _checks: int = 0
var _failures: int = 0
var _phase: int = 0
var _zone_root: Node3D = null
var _physics_frames: int = 0


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("[PASS] ", label)
	else:
		_failures += 1
		printerr("[FAIL] ", label)


func _physics_process(delta: float) -> bool:
	_physics_frames += 1
	if _phase == 0:
		_phase = 1
		print("=== LOC-08 ZoneRoot_Highlands Verification Suite ===")
		_test_glb_assets_audit()
		_test_precinct_scenes()
		_zone_root = _test_zone_root_wiring()
		if _zone_root != null:
			_test_mission_sockets(_zone_root)
			_test_zesa_12s_and_90s_sabotage(_zone_root)
			_test_queen_of_hearts_nite01(_zone_root)
			_test_ambience_and_filler_stripper(_zone_root)
		return false

	# Wait 2 physics frames so StaticBody3D world colliders are active in PhysicsServer3D
	if _phase == 1 and _physics_frames >= 3:
		_phase = 2
		if _zone_root != null:
			_test_solo_and_coop_walk_through(_zone_root, delta)
			_zone_root.free()
			_zone_root = null

		print("\nLOC-08 Summary: %d checks, %d failures" % [_checks, _failures])
		if _failures == 0:
			print("LOC08_HIGHLANDS_TEST_OK")
		quit(0 if _failures == 0 else 1)
		return true

	return false


func _test_glb_assets_audit() -> void:
	for glb_path: String in GLB_PATHS:
		var abs_path: String = ProjectSettings.globalize_path(glb_path)
		var exists: bool = FileAccess.file_exists(glb_path)
		_check(exists, "GLB exists: %s" % glb_path)
		if not exists:
			continue

		var f: FileAccess = FileAccess.open(glb_path, FileAccess.READ)
		var byte_len: int = f.get_length() if f != null else 0
		if f != null:
			f.close()
		var mb: float = float(byte_len) / (1024.0 * 1024.0)
		_check(byte_len > 1024 and byte_len <= MAX_GLB_BYTES, "GLB size <= 2.5 MB: %s (%.3f MB)" % [glb_path.get_file(), mb])

		# Parse via GLTFDocument so audit works identically whether imported or raw
		var gltf_doc := GLTFDocument.new()
		var gltf_state := GLTFState.new()
		var err: Error = gltf_doc.append_from_file(abs_path, gltf_state)
		_check(err == OK, "GLTFDocument loads cleanly: %s" % glb_path.get_file())
		if err == OK:
			var gen_root: Node = gltf_doc.generate_scene(gltf_state)
			_check(gen_root != null, "GLTFDocument generates scene tree: %s" % glb_path.get_file())
			if gen_root != null:
				var audit: Dictionary = {"meshes": 0, "surfaces": 0, "missing_materials": 0}
				_audit_node_materials(gen_root, audit)
				_check(
					int(audit["meshes"]) > 10 and int(audit["missing_materials"]) == 0,
					"GLB material audit (%s): meshes=%d, surfaces=%d, missing_materials=%d" % [
						glb_path.get_file(), int(audit["meshes"]), int(audit["surfaces"]), int(audit["missing_materials"])
					]
				)
				gen_root.free()


func _audit_node_materials(node: Node, audit: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			audit["meshes"] = int(audit["meshes"]) + 1
			var surf_count: int = mi.mesh.get_surface_count()
			for si: int in range(surf_count):
				audit["surfaces"] = int(audit["surfaces"]) + 1
				var mat: Material = mi.get_active_material(si)
				if mat == null:
					mat = mi.mesh.surface_get_material(si)
				if mat == null:
					audit["missing_materials"] = int(audit["missing_materials"]) + 1
	for child: Node in node.get_children():
		_audit_node_materials(child, audit)


func _test_precinct_scenes() -> void:
	for pname: String in PRECINCT_SCENES.keys():
		var path: String = str(PRECINCT_SCENES[pname])
		_check(ResourceLoader.exists(path), "Precinct scene exists: %s" % path)
		var packed := ResourceLoader.load(path) as PackedScene
		_check(packed != null, "Precinct PackedScene loads: %s" % pname)
		if packed != null:
			var inst: Node = packed.instantiate()
			_check(inst != null and inst is Node3D, "Precinct instantiates as Node3D: %s" % pname)
			if inst != null:
				inst.free()


func _test_zone_root_wiring() -> Node3D:
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_Highlands scene exists")
	var packed := ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_Highlands PackedScene loads")
	if packed == null:
		return null

	var inst: Node = packed.instantiate()
	_check(inst is ZoneControllerScript, "ZoneRoot_Highlands uses HighlandsZoneController")
	if not (inst is ZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	var reg: Node = ctrl.get_node_or_null(ctrl.get("mission_registry_path"))
	var bridge: Node = ctrl.call("get_zesa_bridge") as Node
	var gv: Node = ctrl.call("get_genset_vault_controller") as Node
	var qoh: Node = ctrl.call("get_nightlife_controller") as Node
	var amb: Node = ctrl.call("get_ambience_rig") as Node
	var manifest: Dictionary = ctrl.get("manifest_data")

	_check(stripper is FillerStripperScript, "FillerStripper wired (HighlandsFillerStripper)")
	_check(reg is MissionRegistryScript, "MissionSocketRegistry wired (HighlandsMissionSocketRegistry)")
	_check(bridge is ZesaBridgeScript, "ZesaHighlandsBridge mounted & reachable")
	_check(gv is GensetVaultScript, "HighlandsGensetVaultController mounted & reachable")
	_check(qoh is NightlifeScript, "QueenOfHeartsNightlifeController mounted & reachable")
	_check(amb is AmbienceRigScript, "HighlandsAmbienceAudioRig mounted & reachable")
	_check(str(manifest.get("zone_id", "")) == "LOC-08", "Manifest JSON loaded with zone_id == LOC-08")
	_check(ctrl.is_in_group(&"zesa_listener"), "ZoneRoot_Highlands in zesa_listener group")
	_check(bridge != null and bridge.is_in_group(&"zesa_grid_controllers"), "ZesaHighlandsBridge in zesa_grid_controllers group")

	return ctrl


func _test_mission_sockets(ctrl: Node3D) -> void:
	var reg: Node = ctrl.call("get_mission_registry") as Node
	_check(reg != null and bool(reg.call("is_registry_loaded")), "MissionSocketRegistry JSON loaded cleanly")
	if reg == null:
		return

	for mission_id: String in REQUIRED_MISSIONS:
		var reg_sockets: Array = reg.call("get_sockets_for_mission", mission_id) as Array
		_check(reg_sockets.size() >= 1, "MissionSocketRegistry has sockets for %s (count=%d)" % [mission_id, reg_sockets.size()])
		var marker: Variant = ctrl.call("find_mission_socket_marker", mission_id)
		_check(marker != null and marker is Marker3D, "Scene Marker3D socket present for %s" % mission_id)


func _test_zesa_12s_and_90s_sabotage(ctrl: Node3D) -> void:
	var bridge: Node = ctrl.call("get_zesa_bridge") as Node
	var gv: Node = ctrl.call("get_genset_vault_controller") as Node
	if bridge == null or gv == null:
		return

	# Mount a live SYS-02 ZesaGridController at 12:00 (outside scheduled windows) and bind it!
	var sys02: Node = ZesaGridControllerScript.new()
	sys02.set("auto_tick", false)
	sys02.set("start_time_hours", 12.0)
	root.add_child(sys02)
	bridge.call("bind_zesa_controller", sys02)

	var fence_events: Array[bool] = []
	var strobe_events: Array[bool] = []
	bridge.connect("electric_fence_state_changed", func(armed: bool, _reason: String) -> void:
		fence_events.append(armed)
	)
	bridge.connect("vault_emergency_strobe_changed", func(active: bool) -> void:
		strobe_events.append(active)
	)

	# Initial energized state
	_check(bool(bridge.call("is_electric_fence_armed")), "Electric durawall fence starts ARMED")
	_check(not bool(bridge.call("is_vault_red_strobe_active")), "Vault red emergency strobe starts OFF")
	_check(not bool(gv.call("unlock_vault_keypad", "tendai", false)), "Vault keypad rejects unauthorized entry while powered")

	# --- Phase A: Exact 12.0s ATS Switchover (clean diesel) ---
	bridge.call("trigger_zesa_load_shed", 45.0)
	_check(bool(bridge.call("is_ats_blind_spot_active")), "12s ATS switchover blind spot activates on ZESA blackout")
	_check(is_equal_approx(float(bridge.call("get_blackout_remaining_s")), 12.0), "ATS switchover blind spot starts at exact 12.0s")
	_check(not bool(bridge.call("is_electric_fence_armed")), "Electric durawall fence DISARMED during 12s ATS blind spot")
	_check(bool(bridge.call("is_vault_red_strobe_active")), "Vault switches to RED emergency strobe during 12s blind spot")
	_check(bool(gv.call("is_vault_emergency_strobe_active")), "GensetVaultController receives red emergency strobe signal")
	_check(bool(bridge.call("is_solar_inverter_online")), "Solar PV + LiFePO4 inverter remains online during blackout")

	# Mid-way through 12s window (at 6.0s): still blind
	bridge.call("advance_simulation", 6.0)
	_check(bool(bridge.call("is_ats_blind_spot_active")) and not bool(bridge.call("is_electric_fence_armed")), "Still in ATS blind spot & fence disarmed at t=6.0s")

	# Past 12.0s (t=12.5s): clean 60kVA diesel genset picks up load
	bridge.call("advance_simulation", 6.5)
	var snap_gen: Dictionary = bridge.call("get_power_snapshot") as Dictionary
	_check(str(snap_gen.get("compound_source", "")) == "generator", "Clean 60kVA genset comes online after 12.0s ATS switchover")
	_check(bool(bridge.call("is_electric_fence_armed")), "Electric durawall fence re-armed when 60kVA genset takes load")
	_check(not bool(bridge.call("is_vault_red_strobe_active")), "Vault red strobe turns off when 60kVA genset restores vault power")

	# Restore clean grid before testing sabotaged 90s blackout
	bridge.call("advance_simulation", 40.0)
	bridge.call("restore_zesa_grid")

	# --- Phase B: Exact 90.0s Sabotaged Generator Blackout (contaminated diesel) ---
	var sab_ok: bool = bool(gv.call("sabotage_fuel_valve", "tendai", false))
	_check(sab_ok and bool(bridge.call("is_diesel_contaminated")), "60kVA fuel valve sabotage contaminates diesel tank")

	bridge.call("trigger_zesa_load_shed", 30.0)
	_check(bool(bridge.call("is_ats_blind_spot_active")), "Sabotaged blackout begins with 12.0s ATS cranking window")

	# Advance past 12.0s in realistic 0.5s ticks -> genset stalls on contaminated diesel -> exact 90.0s extended blackout!
	for _t: int in range(24):
		bridge.call("advance_simulation", 0.5)
	var rem_90: float = float(bridge.call("get_blackout_remaining_s"))
	_check(bool(bridge.call("is_sabotaged_blackout_active")), "Contaminated diesel stalls 60kVA genset into extended sabotaged blackout")
	_check(rem_90 >= 89.4 and rem_90 <= 90.1, "Sabotaged blackout duration is exact 90.0s (got %.2fs)" % rem_90)
	_check(not bool(bridge.call("is_electric_fence_armed")), "Electric durawall fence remains DISARMED during 90s sabotaged blackout")
	_check(bool(bridge.call("is_vault_red_strobe_active")), "Vault remains on RED emergency strobe during 90s sabotaged blackout")
	_check(bool(gv.call("unlock_vault_keypad", "tendai", false)), "Vault keypad bypass succeeds during 90s sabotaged blackout")

	# Mid-way at +45s: still dark!
	bridge.call("advance_simulation", 45.0)
	_check(bool(bridge.call("is_sabotaged_blackout_active")) and not bool(bridge.call("is_electric_fence_armed")), "Still dark & fence disarmed at +45s of 90s window")

	# Past 90s (+46s): utility bypass restores power
	bridge.call("advance_simulation", 46.0)
	_check(not bool(bridge.call("is_sabotaged_blackout_active")), "Utility bypass ends sabotaged blackout after 90.0s")
	_check(bool(bridge.call("is_electric_fence_armed")), "Electric durawall fence re-arms on utility bypass")
	_check(fence_events.size() >= 4 and strobe_events.size() >= 4, "Electric fence & vault strobe state signals emitted cleanly")

	sys02.free()


func _test_queen_of_hearts_nite01(ctrl: Node3D) -> void:
	var qoh: Node = ctrl.call("get_nightlife_controller") as Node
	if qoh == null:
		return
	var pa_sock: Variant = qoh.call("get_footbridge_pa_relay_socket")
	_check(pa_sock != null and pa_sock is Area3D, "Design Quarters Footbridge TendaiPARelaySocket bound & reachable")
	var badge_sock: Node = qoh.get_node_or_null(qoh.get("badge_clone_socket_path"))
	_check(badge_sock != null and badge_sock is Area3D, "Queen of Hearts AriaBadgeCloneSocket present")

	var nite01_done: Array[bool] = []
	qoh.connect("nite01_objectives_completed", func() -> void:
		nite01_done.append(true)
	)
	_check(bool(qoh.call("clone_vip_badge", "aria", "HLD_VIP_QOH_07")), "Aria VIP badge clone succeeds at Queen of Hearts")
	_check(bool(qoh.call("tap_pa_relay", "tendai", 462.725)), "Tendai PA relay tap succeeds on Design Quarters Footbridge")
	_check(bool(qoh.call("is_nite01_objectives_complete")), "S07_01 / NITE-01 objectives complete after badge clone + PA relay tap")
	_check(nite01_done.size() == 1, "nite01_objectives_completed signal emitted")


func _test_ambience_and_filler_stripper(ctrl: Node3D) -> void:
	var amb: Node = ctrl.call("get_ambience_rig") as Node
	if amb != null:
		amb.call("set_environment_state", 11.0, false, false)
		_check(int(amb.call("get_active_state")) == AmbienceRigScript.AcousticState.DAY_UPTOWN, "Ambience switches to DAY_UPTOWN at 11:00")
		amb.call("set_environment_state", 21.0, false, false)
		_check(int(amb.call("get_active_state")) == AmbienceRigScript.AcousticState.NIGHT_MARKET, "Ambience switches to NIGHT_MARKET at 21:00")
		amb.call("set_environment_state", 21.0, true, false)
		_check(int(amb.call("get_active_state")) == AmbienceRigScript.AcousticState.ZESA_BLACKOUT, "Ambience switches to ZESA_BLACKOUT on blackout")
		amb.call("set_environment_state", 21.0, true, true)
		_check(int(amb.call("get_active_state")) == AmbienceRigScript.AcousticState.SABOTAGED_VAULT_ALERT, "Ambience switches to SABOTAGED_VAULT_ALERT on vault sabotage")

	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))
	if stripper != null:
		var dummy_filler := Node3D.new()
		dummy_filler.name = "Placeholder_HighlandsVilla"
		dummy_filler.position = Vector3(12.0, 0.0, -20.0)
		root.add_child(dummy_filler)
		var removed: int = int(stripper.call("strip_legacy_fillers"))
		_check(removed >= 1, "HighlandsFillerStripper removed in-bounds Placeholder_HighlandsVilla (removed=%d)" % removed)
		_check(dummy_filler.is_queued_for_deletion(), "Placeholder_HighlandsVilla queued for deletion")
		_check(not ctrl.is_queued_for_deletion(), "Protected ZoneRoot_Highlands preserved by FillerStripper")


func _make_walk_actor(actor_name: String, start_pos: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = actor_name
	body.collision_layer = 2
	body.collision_mask = 1
	body.floor_max_angle = deg_to_rad(48.0)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.875, 0.0)
	body.add_child(col)
	body.position = start_pos
	root.add_child(body)
	return body


func _walk_actor_waypoints(actor: CharacterBody3D, waypoints: Array[Vector3], speed: float = 4.2, _dt: float = 0.05) -> bool:
	for wp: Vector3 in waypoints:
		var reached: bool = false
		for _step: int in range(360):
			var to_wp: Vector3 = wp - actor.global_position
			var horiz := Vector3(to_wp.x, 0.0, to_wp.z)
			if horiz.length() < 0.45 and absf(to_wp.y) < 0.85:
				reached = true
				break
			var dir: Vector3 = horiz.normalized() if horiz.length() > 0.001 else Vector3.ZERO
			var vy: float = 0.0 if actor.is_on_floor() else -4.5
			actor.velocity = Vector3(dir.x * speed, vy, dir.z * speed)
			actor.move_and_slide()
		if not reached:
			printerr("  [WALK MISS] %s stuck at %s heading to %s" % [actor.name, str(actor.global_position), str(wp)])
			return false
	return true


func _test_solo_and_coop_walk_through(ctrl: Node3D, _delta: float) -> void:
	var gv: Node3D = ctrl.call("get_genset_vault_controller") as Node3D
	var qoh: Node3D = ctrl.call("get_nightlife_controller") as Node3D
	if gv == null or qoh == null:
		return

	# World origin of HighlandsGensetVault is (22, 0, -52)
	var gv_orig: Vector3 = gv.global_position
	var vault_in_route: Array[Vector3] = [
		gv_orig + Vector3(0.0, 0.05, 1.5),    # inside 60kVA Generator House south door
		gv_orig + Vector3(0.0, 0.05, -2.0),   # top of stairwell
		gv_orig + Vector3(0.0, -3.55, -6.5),  # bottom of ramp, through open vault door
		gv_orig + Vector3(-1.4, -3.55, -9.5), # deep inside subterranean vault beside bullion racks
	]
	var vault_out_route: Array[Vector3] = [
		gv_orig + Vector3(0.0, -3.55, -6.3),  # exit open vault door
		gv_orig + Vector3(0.0, 0.05, -2.0),   # climb stairwell ramp back to genset house
		gv_orig + Vector3(0.0, 0.05, 3.6),    # exit south doorway back to compound
	]

	# 1. SOLO walk-in & walk-out through 60kVA Generator House -> Subterranean Vault
	var solo_tendai := _make_walk_actor("SoloTendai", gv_orig + Vector3(0.0, 0.05, 3.6))
	var solo_in: bool = _walk_actor_waypoints(solo_tendai, vault_in_route)
	if solo_in:
		gv.call("register_occupant", "tendai", "subterranean_vault")
	_check(solo_in and solo_tendai.global_position.y < -3.0, "SOLO walk-in succeeds: Generator House -> Stairwell -> Subterranean Vault (y=%.2f)" % solo_tendai.global_position.y)
	_check(int(gv.call("get_occupant_count")) == 1, "Vault occupancy tracks SOLO actor (count=1)")

	var solo_out: bool = _walk_actor_waypoints(solo_tendai, vault_out_route)
	if solo_out:
		gv.call("unregister_occupant", "tendai")
	_check(solo_out and solo_tendai.global_position.y > -0.4, "SOLO walk-out succeeds: Subterranean Vault -> Compound exterior (y=%.2f)" % solo_tendai.global_position.y)
	solo_tendai.free()

	# 2. 2-PLAYER CO-OP walk-in & walk-out through Subterranean Vault (Tendai + Aria)
	var coop_p1 := _make_walk_actor("CoopTendai_Vault", gv_orig + Vector3(-0.35, 0.05, 3.8))
	var coop_p2 := _make_walk_actor("CoopAria_Vault", gv_orig + Vector3(0.35, 0.05, 4.4))
	var p1_in: bool = _walk_actor_waypoints(coop_p1, vault_in_route)
	var p2_in: bool = _walk_actor_waypoints(coop_p2, [
		gv_orig + Vector3(0.0, 0.05, 1.5),
		gv_orig + Vector3(0.0, 0.05, -2.0),
		gv_orig + Vector3(0.0, -3.55, -6.5),
		gv_orig + Vector3(1.6, -3.55, -9.5),
	])
	if p1_in:
		gv.call("register_occupant", "tendai", "subterranean_vault")
	if p2_in:
		gv.call("register_occupant", "aria", "subterranean_vault")
	_check(p1_in and p2_in and int(gv.call("get_occupant_count")) == 2, "2-PLAYER CO-OP walk-in succeeds inside Subterranean Vault (occupants=2)")

	var p1_out: bool = _walk_actor_waypoints(coop_p1, vault_out_route)
	var p2_out: bool = _walk_actor_waypoints(coop_p2, vault_out_route)
	gv.call("unregister_occupant", "tendai")
	gv.call("unregister_occupant", "aria")
	_check(p1_out and p2_out and int(gv.call("get_occupant_count")) == 0, "2-PLAYER CO-OP walk-out succeeds cleanly from Subterranean Vault (occupants=0)")
	coop_p1.free()
	coop_p2.free()

	# 3. 2-PLAYER CO-OP walk-in & walk-out through Queen of Hearts Night Market (1 Hurworth Rd)
	var qoh_orig: Vector3 = qoh.global_position
	var mkt_p1 := _make_walk_actor("CoopTendai_Market", qoh_orig + Vector3(-1.0, 0.05, 11.8))
	var mkt_p2 := _make_walk_actor("CoopAria_Market", qoh_orig + Vector3(1.0, 0.05, 11.8))
	var m1_in: bool = _walk_actor_waypoints(mkt_p1, [
		qoh_orig + Vector3(-0.8, 0.05, 6.0),
		qoh_orig + Vector3(-0.8, 0.05, -3.2),  # craft bar front
	])
	var m2_in: bool = _walk_actor_waypoints(mkt_p2, [
		qoh_orig + Vector3(0.8, 0.05, 6.0),
		qoh_orig + Vector3(0.8, 0.05, -3.2),   # Aria VIP badge clone spot
	])
	if m1_in:
		qoh.call("register_occupant", "tendai")
	if m2_in:
		qoh.call("register_occupant", "aria")
	_check(m1_in and m2_in and int(qoh.call("get_occupant_count")) == 2, "2-PLAYER CO-OP walk-in succeeds through Queen of Hearts Night Market (occupants=2)")

	var m1_out: bool = _walk_actor_waypoints(mkt_p1, [qoh_orig + Vector3(-1.0, 0.05, 12.0)])
	var m2_out: bool = _walk_actor_waypoints(mkt_p2, [qoh_orig + Vector3(1.0, 0.05, 12.0)])
	qoh.call("unregister_occupant", "tendai")
	qoh.call("unregister_occupant", "aria")
	_check(m1_out and m2_out and int(qoh.call("get_occupant_count")) == 0, "2-PLAYER CO-OP walk-out succeeds cleanly from Queen of Hearts Night Market (occupants=0)")
	mkt_p1.free()
	mkt_p2.free()

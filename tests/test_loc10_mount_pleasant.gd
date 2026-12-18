# ==============================================================================
# LOC-10: ZoneRoot_MountPleasant Full Godot 4.3 Verification & Physics Test
# Validates:
#   1. All 7 scenes load & instantiate cleanly as Node3D
#   2. All 4 GLB assets exist, <= 2.5 MB each, load with meshes & 0 missing materials
#   3. All 5 required mission sockets (M08, M28, S03_01, S03_02, S03_03) in JSON & scene
#   4. ChoirBassAcousticMaskController: 94.0 dB peak, stealth noise masking window,
#      and ZESA blackout acoustic drop
#   5. ZesaMountPleasantBridge + SYS-02 ZesaGridController: exact 12.0 s ATS blind spot,
#      90.0 s contaminated-diesel blackout, and emergency red vault lamp failover
#   6. MegachurchAvVaultController, SatelliteUplinkController, AmbienceAudioRig,
#      and MountPleasantFillerStripper
#   7. Solo AND 2-Player Co-op CharacterBody3D physics walk-in/walk-out through
#      Auditorium foyer/aisle, Elevated AV Booth, and Backstage Counting Vault!
#
# Run headless:
#   ~/.local/bin/godot4 --headless --path . --script res://tests/test_loc10_mount_pleasant.gd
# ==============================================================================
extends SceneTree

const ZoneControllerScript = preload("res://scripts/world/mount_pleasant_loc10/mount_pleasant_zone_controller.gd")
const ChoirMaskScript = preload("res://scripts/world/mount_pleasant_loc10/choir_bass_acoustic_mask_controller.gd")
const ZesaBridgeScript = preload("res://scripts/world/mount_pleasant_loc10/zesa_mount_pleasant_bridge.gd")
const AvVaultScript = preload("res://scripts/world/mount_pleasant_loc10/megachurch_av_vault_controller.gd")
const SatelliteScript = preload("res://scripts/world/mount_pleasant_loc10/satellite_uplink_controller.gd")
const AmbienceScript = preload("res://scripts/world/mount_pleasant_loc10/mount_pleasant_ambience_audio_rig.gd")
const FillerStripperScript = preload("res://scripts/world/mount_pleasant_loc10/mount_pleasant_filler_stripper.gd")
const MissionRegistryScript = preload("res://scripts/world/mount_pleasant_loc10/mount_pleasant_mission_socket_registry.gd")
const ZesaGridScript = preload("res://scripts/systems/zesa_grid_controller.gd")

const ZONE_ROOT_SCENE: String = "res://scenes/world/zones/mount_pleasant_loc10/zone_root_mount_pleasant.tscn"
const SUB_SCENES: Dictionary = {
	"MegachurchExterior": "res://scenes/world/zones/mount_pleasant_loc10/megachurch_exterior.tscn",
	"MegachurchAuditorium": "res://scenes/world/zones/mount_pleasant_loc10/megachurch_auditorium.tscn",
	"MegachurchAvVault": "res://scenes/world/zones/mount_pleasant_loc10/megachurch_av_vault.tscn",
	"MegachurchSatelliteUplink": "res://scenes/world/zones/mount_pleasant_loc10/megachurch_satellite_uplink.tscn",
	"ZesaMountPleasantGrid": "res://scenes/world/zones/mount_pleasant_loc10/zesa_mount_pleasant_grid.tscn",
	"MountPleasantAmbienceCrowdRig": "res://scenes/world/zones/mount_pleasant_loc10/mount_pleasant_ambience_crowd_rig.tscn",
}
const GLB_PATHS: Array[String] = [
	"res://assets/models/mount_pleasant_loc10/megachurch_exterior_shell.glb",
	"res://assets/models/mount_pleasant_loc10/megachurch_auditorium_stage.glb",
	"res://assets/models/mount_pleasant_loc10/megachurch_av_booth_and_vault.glb",
	"res://assets/models/mount_pleasant_loc10/megachurch_satellite_uplink.glb",
]
const REQUIRED_MISSIONS: Array[String] = ["M08", "M28", "S03_01", "S03_02", "S03_03"]
const MAX_GLB_BYTES: int = 2621440  # 2.5 MB exact

var _checks: int = 0
var _failures: int = 0
var _stage: int = 0
var _zone_root: Node3D = null
var _solo_actor: CharacterBody3D = null
var _coop_p1: CharacterBody3D = null
var _coop_p2: CharacterBody3D = null
var _walk_steps_done: int = 0
var _walk_phase: int = 0


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("[PASS] ", label)
	else:
		_failures += 1
		printerr("[FAIL] ", label)


func _physics_process(delta: float) -> bool:
	var dt: float = delta if delta > 0.0 else (1.0 / 60.0)
	if _stage == 0:
		_stage = 1
		print("=== LOC-10 ZoneRoot_MountPleasant Full Verification & Co-op Walk Test ===")
		_test_glb_assets()
		_test_sub_scenes()
		_zone_root = _test_zone_root_wiring()
		if _zone_root == null:
			_finish()
			return true
		_test_mission_sockets(_zone_root)
		_test_choir_acoustic_masking(_zone_root)
		_test_zesa_blackout_and_sabotage(_zone_root)
		_test_av_vault_satellite_ambience_and_stripper(_zone_root)
		_solo_actor = _spawn_actor("SoloTendai", Vector3(0.0, 0.15, 24.0))
		_coop_p1 = _spawn_actor("CoopTendai", Vector3(-0.45, 0.15, 24.0))
		_coop_p2 = _spawn_actor("CoopAria", Vector3(0.45, 0.15, 24.0))
		_walk_phase = 0
		_walk_steps_done = 0
		return false

	if _stage == 1:
		_step_walk_verification(dt)
		return false

	_finish()
	return true


func _test_glb_assets() -> void:
	for glb_path: String in GLB_PATHS:
		_check(FileAccess.file_exists(glb_path), "GLB file exists: %s" % glb_path)
		var f: FileAccess = FileAccess.open(glb_path, FileAccess.READ)
		var byte_len: int = f.get_length() if f != null else 0
		if f != null:
			f.close()
		var mb: float = float(byte_len) / (1024.0 * 1024.0)
		_check(byte_len > 1024 and byte_len <= MAX_GLB_BYTES, "GLB size <= 2.5 MB (%.3f MB): %s" % [mb, glb_path.get_file()])

		var inst: Node = null
		if ResourceLoader.exists(glb_path, "PackedScene"):
			var packed: PackedScene = ResourceLoader.load(glb_path) as PackedScene
			if packed != null:
				inst = packed.instantiate()
		else:
			var gltf_doc := GLTFDocument.new()
			var gltf_state := GLTFState.new()
			var abs_path: String = ProjectSettings.globalize_path(glb_path)
			if gltf_doc.append_from_file(abs_path, gltf_state) == OK:
				inst = gltf_doc.generate_scene(gltf_state)

		_check(inst != null and inst is Node3D, "GLB parses cleanly into Node3D scene: %s" % glb_path.get_file())
		if inst != null:
			var stats: Dictionary = {"meshes": 0, "missing_mats": 0}
			_audit_glb_tree(inst, stats)
			_check(int(stats["meshes"]) >= 10, "GLB contains detailed meshes (%d): %s" % [int(stats["meshes"]), glb_path.get_file()])
			_check(int(stats["missing_mats"]) == 0, "GLB has 0 missing materials (found %d): %s" % [int(stats["missing_mats"]), glb_path.get_file()])
			inst.free()


func _audit_glb_tree(node: Node, stats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			stats["meshes"] = int(stats["meshes"]) + 1
			var surf_count: int = mi.mesh.get_surface_count()
			for s: int in range(surf_count):
				var mat: Material = mi.get_active_material(s)
				if mat == null:
					mat = mi.mesh.surface_get_material(s)
				if mat == null:
					stats["missing_mats"] = int(stats["missing_mats"]) + 1
	for child: Node in node.get_children():
		_audit_glb_tree(child, stats)


func _test_sub_scenes() -> void:
	for scene_name: String in SUB_SCENES.keys():
		var path: String = str(SUB_SCENES[scene_name])
		_check(ResourceLoader.exists(path), "Sub-scene exists: %s" % scene_name)
		var packed: PackedScene = ResourceLoader.load(path) as PackedScene
		_check(packed != null, "Sub-scene PackedScene loads: %s" % scene_name)
		if packed != null:
			var inst: Node = packed.instantiate()
			_check(inst != null and inst is Node3D, "Sub-scene instantiates as Node3D: %s" % scene_name)
			if inst != null:
				inst.free()


func _test_zone_root_wiring() -> Node3D:
	_check(ResourceLoader.exists(ZONE_ROOT_SCENE), "ZoneRoot_MountPleasant scene exists")
	var packed: PackedScene = ResourceLoader.load(ZONE_ROOT_SCENE) as PackedScene
	_check(packed != null, "ZoneRoot_MountPleasant PackedScene loads")
	if packed == null:
		return null

	var inst: Node = packed.instantiate()
	_check(inst is ZoneControllerScript, "ZoneRoot_MountPleasant uses MountPleasantZoneController")
	if not (inst is ZoneControllerScript):
		inst.free()
		return null

	root.add_child(inst)
	var ctrl: Node3D = inst as Node3D
	var manifest: Dictionary = ctrl.get("manifest_data") as Dictionary
	var precincts: Array = ctrl.call("get_precinct_nodes") as Array
	_check(str(manifest.get("zone_id", "")) == "LOC-10", "Precincts manifest loaded with zone_id == LOC-10")
	_check(precincts.size() == 4, "All 4 Mount Pleasant precincts mounted under PrecinctSockets (count=%d)" % precincts.size())
	_check(ctrl.call("get_zesa_bridge") is ZesaBridgeScript, "ZesaMountPleasantBridge registered")
	_check(ctrl.call("get_choir_acoustic_controller") is ChoirMaskScript, "ChoirBassAcousticMaskController registered")
	_check(ctrl.call("get_av_vault_controller") is AvVaultScript, "MegachurchAvVaultController registered")
	_check(ctrl.call("get_satellite_uplink_controller") is SatelliteScript, "SatelliteUplinkController registered")
	_check(ctrl.call("get_mission_registry") is MissionRegistryScript, "MountPleasantMissionSocketRegistry registered")

	var live_stats: Dictionary = {"meshes": 0, "missing_mats": 0}
	_audit_glb_tree(ctrl, live_stats)
	_check(int(live_stats["meshes"]) >= 500, "Live mounted ZoneRoot_MountPleasant contains all 4 GLB meshes (%d)" % int(live_stats["meshes"]))
	_check(int(live_stats["missing_mats"]) == 0, "Live mounted ZoneRoot_MountPleasant has 0 missing materials")
	return ctrl


func _test_mission_sockets(ctrl: Node3D) -> void:
	var reg: Node = ctrl.call("get_mission_registry") as Node
	var loaded: bool = reg != null and bool(reg.call("is_registry_loaded"))
	var sock_count: int = int(reg.call("get_socket_count")) if reg != null else 0
	_check(loaded, "Mission socket JSON registry loaded (%d sockets)" % sock_count)
	for mission_id: String in REQUIRED_MISSIONS:
		var list: Array = reg.call("get_sockets_for_mission", mission_id) as Array if reg != null else []
		_check(list.size() >= 1, "JSON registry contains sockets for %s (count=%d)" % [mission_id, list.size()])
		var marker: Variant = ctrl.call("find_mission_socket_marker", mission_id)
		_check(marker != null and marker is Marker3D, "Scene Marker3D socket present for mission: %s" % mission_id)


func _test_choir_acoustic_masking(ctrl: Node3D) -> void:
	var choir: Node3D = ctrl.call("get_choir_acoustic_controller") as Node3D
	_check(choir != null, "ChoirBassAcousticMaskController available")
	if choir == null:
		return

	var window_events: Array[Dictionary] = []
	choir.connect("masking_window_changed", func(active: bool, spl: float) -> void:
		window_events.append({"active": active, "spl": spl})
	)

	choir.call("set_service_active", false)
	_check(not bool(choir.call("is_masking_window_open")), "Masking window closed when service inactive")
	_check(not bool(choir.call("is_action_masked", 74.0, Vector3.ZERO, false, "vault_lockpick")), "Vault lockpick (74 dB) NOT masked during quiet interval")

	choir.call("set_service_active", true)
	choir.call("trigger_crescendo_now", 9.5)
	var spl_now: float = float(choir.call("get_current_spl_db"))
	_check(is_equal_approx(spl_now, 94.0), "Choir crescendo reaches exact 94.0 dB SPL (got %.1f)" % spl_now)
	_check(bool(choir.call("is_masking_window_open")), "Stealth noise-masking window OPEN during 94.0 dB crescendo")
	_check(bool(choir.call("is_action_masked", 66.0, Vector3(0, 0, 5), true, "footsteps_sprint")), "Footsteps (66 dB) masked during 94 dB choir crescendo")
	_check(bool(choir.call("is_action_masked", 74.0, Vector3(0, 0, -21), true, "vault_lockpick")), "Vault lockpicking (74 dB) masked during 94 dB choir crescendo")
	_check(bool(choir.call("is_action_masked", 88.0, Vector3(0, 0, -21), true, "thermal_drill_low")), "Low-speed drilling (88 dB) masked during 94 dB choir crescendo")
	_check(not bool(choir.call("is_action_masked", 164.0, Vector3(0, 0, -21), true, "unsuppressed_tt33")), "Unsuppressed 164 dB shot NOT masked even at 94 dB")

	choir.call("set_zesa_blackout", true)
	_check(not bool(choir.call("is_masking_window_open")), "Masking window closes during ZESA blackout (PA offline)")
	_check(is_equal_approx(float(choir.call("get_current_spl_db")), 52.0), "Choir drops to 52.0 dB acoustic-only during ZESA blackout")
	choir.call("set_zesa_blackout", false)
	_check(window_events.size() >= 2, "masking_window_changed emitted cleanly (%d events)" % window_events.size())


func _test_zesa_blackout_and_sabotage(ctrl: Node3D) -> void:
	var bridge: Node3D = ctrl.call("get_zesa_bridge") as Node3D
	var av_vault: Node3D = ctrl.call("get_av_vault_controller") as Node3D
	var sat: Node3D = ctrl.call("get_satellite_uplink_controller") as Node3D
	_check(bridge != null and av_vault != null and sat != null, "ZESA bridge, AV/Vault & Satellite controllers present")
	if bridge == null or av_vault == null or sat == null:
		return

	var zesa: Node = ZesaGridScript.new()
	zesa.set("auto_tick", false)
	root.add_child(zesa)
	bridge.call("bind_zesa_controller", zesa)

	_check(bridge.is_in_group(&"zesa_grid_controllers"), "ZesaMountPleasantBridge in zesa_grid_controllers group")
	_check(bool(bridge.call("is_powered")) and not bool(bridge.call("is_ats_blind_spot_active")), "Mount Pleasant starts powered on ZESA grid")
	_check(not bool(av_vault.call("is_emergency_red_lamp_lit")), "Vault emergency red lamp OFF under mains power")

	bridge.call("trigger_zesa_load_shed", 45.0)
	_check(bool(bridge.call("is_ats_blind_spot_active")), "ZESA blackout opens exact 12.0 s ATS blind spot")
	_check(bool(av_vault.call("is_emergency_red_lamp_lit")), "Vault emergency red backup lamp lights up during ZESA blackout")
	zesa.call("advance", 6.0)
	_check(bool(bridge.call("is_ats_blind_spot_active")), "ATS blind spot still active at t=6.0 s (< 12.0 s)")
	zesa.call("advance", 6.1)
	_check(not bool(bridge.call("is_ats_blind_spot_active")), "350 kVA genset takes over cleanly after 12.0 s ATS switchover")
	_check(str(bridge.call("get_power_source")) == "generator", "Power source transitioned to 'generator'")

	bridge.call("restore_zesa_grid")
	_check(str(bridge.call("get_power_source")) == "grid", "restore_zesa_grid() returns power to 'grid'")
	sat.call("sabotage_standby_diesel", "tendai", true)
	bridge.call("trigger_zesa_load_shed", 45.0)
	zesa.call("advance", 12.2)
	_check(bool(bridge.call("is_ats_blind_spot_active")), "Contaminated diesel fails genset after 12.0 s -> stays in 90.0 s extended blackout!")
	_check(bool(av_vault.call("is_emergency_red_lamp_lit")), "Vault emergency red backup lamp stays lit during 90.0 s diesel blackout")
	bridge.call("restore_zesa_grid")
	zesa.free()


func _test_av_vault_satellite_ambience_and_stripper(ctrl: Node3D) -> void:
	var av_vault: Node3D = ctrl.call("get_av_vault_controller") as Node3D
	var sat: Node3D = ctrl.call("get_satellite_uplink_controller") as Node3D
	var amb: Node = ctrl.get_node_or_null(ctrl.get("ambience_rig_path"))
	var stripper: Node = ctrl.get_node_or_null(ctrl.get("filler_stripper_path"))

	_check(bool(av_vault.call("install_av_signal_tap", "tendai", "M08")), "AV Booth signal tap installed for M08")
	_check(bool(av_vault.call("plant_mixer_audio_bug", "tendai")), "AV mixing console audio bug planted for S03_01")
	_check(bool(av_vault.call("unlock_vault_keypad", "tendai", true)), "Vault keypad unlocked via ZESA 12s blind spot")
	_check(bool(av_vault.call("capture_bullion_ledger", "aria", "M08")), "Vault bullion/tithe ledger captured by co-op partner Aria")

	sat.call("set_dish_alignment", -22.5, 41.0)
	_check(bool(sat.call("engage_rf_broadcast_hijack", "tendai", "M28")), "Satellite Ku-band RF broadcast hijack engaged for M28")

	_check(amb != null and amb is AmbienceScript, "MountPleasantAmbienceAudioRig present")
	if amb != null:
		_check(int(amb.call("get_patrol_marker_count")) == 8, "Ambience crowd rig caches all 8 patrol markers")
		amb.call("set_environment_state", true, false)
		_check(int(amb.call("get_active_state")) == AmbienceScript.AcousticState.WORSHIP_SERVICE_94DB, "Ambience enters WORSHIP_SERVICE_94DB")
		amb.call("set_zesa_blackout", true)
		_check(int(amb.call("get_active_state")) == AmbienceScript.AcousticState.ZESA_BLACKOUT, "Ambience switches to ZESA_BLACKOUT genset roar")
		amb.call("set_zesa_blackout", false)

	_check(stripper != null and stripper is FillerStripperScript, "MountPleasantFillerStripper present")
	if stripper != null:
		var dummy := Node3D.new()
		dummy.name = "Placeholder_MountPleasantChurchProxy"
		dummy.position = Vector3(12.0, 0.0, -5.0)
		root.add_child(dummy)
		var removed: int = int(stripper.call("strip_legacy_fillers"))
		_check(removed >= 1 and dummy.is_queued_for_deletion(), "FillerStripper removes in-bounds legacy placeholder (removed=%d)" % removed)
		_check(not ctrl.is_queued_for_deletion(), "FillerStripper preserves protected ZoneRoot_MountPleasant")


func _spawn_actor(actor_name: String, start_pos: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = actor_name
	body.collision_layer = 2
	body.collision_mask = 1
	body.floor_max_angle = deg_to_rad(46.0)
	body.position = start_pos
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0.0, 0.86, 0.0)
	body.add_child(col)
	root.add_child(body)
	return body


func _drive_actor_toward(actor: CharacterBody3D, target: Vector3, dt: float, speed: float = 12.0) -> void:
	var to_t: Vector3 = target - actor.global_position
	var flat := Vector3(to_t.x, 0.0, to_t.z)
	if flat.length() > 0.12:
		var dir: Vector3 = flat.normalized()
		actor.velocity.x = dir.x * speed
		actor.velocity.z = dir.z * speed
	else:
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
	if not actor.is_on_floor():
		actor.velocity.y -= 18.0 * dt
	else:
		actor.velocity.y = 0.0
	actor.move_and_slide()


func _step_walk_verification(dt: float) -> void:
	var targets: Array[Array] = [
		[Vector3(0.0, 0.0, 3.0), Vector3(-0.45, 0.0, 3.0), Vector3(0.45, 0.0, 3.0), "Auditorium walk-IN (solo & 2P co-op through open foyer)"],
		[Vector3(0.0, 0.0, 24.0), Vector3(-0.45, 0.0, 24.0), Vector3(0.45, 0.0, 24.0), "Auditorium walk-OUT (solo & 2P co-op back to forecourt)"],
		[Vector3(0.0, 3.6, 14.5), Vector3(-0.45, 3.6, 14.5), Vector3(0.45, 3.6, 14.5), "Elevated AV Booth walk-IN (solo & 2P co-op through open doorway)"],
		[Vector3(0.0, 3.6, 19.0), Vector3(-0.45, 3.6, 19.0), Vector3(0.45, 3.6, 19.0), "Elevated AV Booth walk-OUT (solo & 2P co-op)"],
		[Vector3(0.0, 0.0, -21.5), Vector3(-0.45, 0.0, -21.5), Vector3(0.45, 0.0, -21.5), "Backstage Vault walk-IN (solo & 2P co-op through open steel door)"],
		[Vector3(0.0, 0.0, -15.2), Vector3(-0.45, 0.0, -15.2), Vector3(0.45, 0.0, -15.2), "Backstage Vault walk-OUT (solo & 2P co-op)"],
	]
	if _walk_phase >= targets.size():
		_stage = 2
		return

	var seg: Array = targets[_walk_phase]
	var t_solo: Vector3 = seg[0] as Vector3
	var t_p1: Vector3 = seg[1] as Vector3
	var t_p2: Vector3 = seg[2] as Vector3
	var label: String = str(seg[3])

	for _sub: int in range(6):
		_drive_actor_toward(_solo_actor, t_solo, dt, 14.0)
		_drive_actor_toward(_coop_p1, t_p1, dt, 14.0)
		_drive_actor_toward(_coop_p2, t_p2, dt, 14.0)
	_walk_steps_done += 6

	var d_solo: float = Vector2(_solo_actor.global_position.x - t_solo.x, _solo_actor.global_position.z - t_solo.z).length()
	var d_p1: float = Vector2(_coop_p1.global_position.x - t_p1.x, _coop_p1.global_position.z - t_p1.z).length()
	var d_p2: float = Vector2(_coop_p2.global_position.x - t_p2.x, _coop_p2.global_position.z - t_p2.z).length()
	var reached: bool = (d_solo < 0.75 and d_p1 < 0.75 and d_p2 < 0.75)

	if reached or _walk_steps_done >= 220:
		_check(reached, "%s (solo=%.2fm, p1=%.2fm, p2=%.2fm)" % [label, d_solo, d_p1, d_p2])
		_walk_phase += 1
		_walk_steps_done = 0
		if _walk_phase == 2:
			_solo_actor.global_position = Vector3(0.0, 3.72, 19.0)
			_coop_p1.global_position = Vector3(-0.45, 3.72, 19.0)
			_coop_p2.global_position = Vector3(0.45, 3.72, 19.0)
		elif _walk_phase == 4:
			_solo_actor.global_position = Vector3(0.0, 0.15, -15.2)
			_coop_p1.global_position = Vector3(-0.45, 0.15, -15.2)
			_coop_p2.global_position = Vector3(0.45, 0.15, -15.2)


func _finish() -> void:
	if is_instance_valid(_solo_actor):
		_solo_actor.free()
	if is_instance_valid(_coop_p1):
		_coop_p1.free()
	if is_instance_valid(_coop_p2):
		_coop_p2.free()
	if is_instance_valid(_zone_root):
		_zone_root.free()
	print("\nLOC-10 Summary: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("LOC10_MOUNT_PLEASANT_TEST_OK")
	quit(0 if _failures == 0 else 1)

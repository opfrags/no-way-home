extends SceneTree
## =============================================================================
## No Way Home (V4 — Full Harare Edition) — Automated Screenshot Capture Script
## -----------------------------------------------------------------------------
## Captures 10 rendered V4 Full Harare gameplay PNGs using Godot 4.3:
##   1. 01_cbd_hud.png                 — Harare CBD + V4 HUD (Cash, Heat, Mission)
##   2. 02_character_locomotion.png    — Character actively sprinting/sliding
##   3. 03_full_33_district_map.png    — Q 33-District Harare Teleport Map open
##   4. 04_enterable_interior.png      — Inside an enterable public building (E)
##   5. 05_vehicle_driving.png         — Driving a Harare vehicle (F) with km/h HUD
##   6. 06_burner_phone.png            — Burner Phone overlay open (P)
##   7. 07_mbare_musika.png            — Mbare Musika
##   8. 08_borrowdale_brooke.png       — Borrowdale Brooke (MAP-67)
##   9. 09_mount_hampden.png           — Mount Hampden New Parliament (MAP-76)
##  10. 10_chitungwiza_corridor.png    — Chitungwiza Corridor (MAP-66)
##
## Run (requires GPU or xvfb-run + opengl3):
##   xvfb-run -a Godot_v4.3-stable_linux.x86_64 --rendering-driver opengl3 \
##       --path <project_dir> --script res://scripts/v4/v4_screenshot_capture.gd \
##       -- --out-dir=./screenshots/v4
## =============================================================================

const WORLD_SCENE_CANDIDATES: Array[String] = [
	"res://scenes/v4/v4_harare_world.tscn",
	"res://scenes/world/v4_harare_world.tscn",
	"res://v4_harare_world.tscn",
	"res://scenes/v3/v3_harare_world.tscn",
]

var _out_dir: String = ""
var _saved_files: PackedStringArray = PackedStringArray()
var _failed_shots: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_out_dir = _resolve_output_dir()
	call_deferred("_run_capture")


func _run_capture() -> void:
	print("=== No Way Home V4 (Full Harare Edition) — Screenshot Capture ===")
	print("Output directory: %s" % _out_dir)

	var mk_err: Error = DirAccess.make_dir_recursive_absolute(_out_dir)
	if mk_err != OK and not DirAccess.dir_exists_absolute(_out_dir):
		printerr("ERROR: Could not create output directory: %s (err=%d)" % [_out_dir, mk_err])
		quit(1)
		return

	var world_path: String = _resolve_world_scene_path()
	if world_path == "":
		printerr("ERROR: Could not locate v4_harare_world.tscn")
		quit(1)
		return

	var packed: PackedScene = load(world_path) as PackedScene
	if packed == null:
		printerr("ERROR: Failed to load %s" % world_path)
		quit(1)
		return

	var world: Node = packed.instantiate()
	root.add_child(world)
	current_scene = world
	if root.size.x < 640 or root.size.y < 360:
		root.size = Vector2i(1280, 720)

	await _settle_frames(20)
	var map_overlay: Node = _find_node_in_groups(["v4_map", "v3_map", "harare_map"])
	var phone_ui: Node = _find_node_in_groups(["v4_phone", "burner_phone", "phone_ui"])

	# 1. CBD Hero + V4 HUD
	await _teleport_to(map_overlay, "cbd_origin")
	await _ensure_closed(map_overlay, KEY_ESCAPE)
	await _settle_frames(18)
	await _capture_png("01_cbd_hud.png")

	# 2. Character Locomotion
	_inject_key(KEY_W, true)
	_inject_key(KEY_SHIFT, true)
	await _step_physics(26)
	await _capture_png("02_character_locomotion.png")
	_inject_key(KEY_SHIFT, false)
	_inject_key(KEY_W, false)
	await _settle_frames(8)

	# 3. 33-District Map Overlay (Q)
	await _ensure_open(map_overlay, KEY_Q)
	await _settle_frames(10)
	await _capture_png("03_full_33_district_map.png")
	await _ensure_closed(map_overlay, KEY_ESCAPE)

	# 4. Enterable Interior (Eastgate Centre + E)
	await _teleport_to(map_overlay, "eastgate_centre")
	await _settle_frames(18)
	_inject_key(KEY_E, true)
	await _step_physics(8)
	_inject_key(KEY_E, false)
	await _settle_frames(12)
	await _capture_png("04_enterable_interior.png")
	_inject_key(KEY_E, true)
	await _step_physics(6)
	_inject_key(KEY_E, false)

	# 5. Vehicle Driving (F)
	_inject_key(KEY_F, true)
	await _step_physics(8)
	_inject_key(KEY_F, false)
	_inject_key(KEY_W, true)
	await _step_physics(16)
	await _capture_png("05_vehicle_driving.png")
	_inject_key(KEY_W, false)
	_inject_key(KEY_F, true)
	await _step_physics(6)
	_inject_key(KEY_F, false)

	# 6. Burner Phone (P)
	await _ensure_open(phone_ui, KEY_P)
	await _settle_frames(10)
	await _capture_png("06_burner_phone.png")
	await _ensure_closed(phone_ui, KEY_ESCAPE)

	# 7. Mbare Musika
	await _teleport_to(map_overlay, "mbare_musika")
	await _settle_frames(22)
	await _capture_png("07_mbare_musika.png")

	# 8. Borrowdale Brooke (MAP-67)
	await _teleport_to(map_overlay, "borrowdale_brooke_hub")
	await _settle_frames(22)
	await _capture_png("08_borrowdale_brooke.png")

	# 9. Mount Hampden New Parliament (MAP-76)
	await _teleport_to(map_overlay, "new_parliament_zimbabwe")
	await _settle_frames(22)
	await _capture_png("09_mount_hampden.png")

	# 10. Chitungwiza Corridor (MAP-66)
	await _teleport_to(map_overlay, "chitungwiza_corridor_hub")
	await _settle_frames(22)
	await _capture_png("10_chitungwiza_corridor.png")

	print("Saved %d screenshots (%d failed)." % [_saved_files.size(), _failed_shots.size()])
	if _failed_shots.is_empty() and _saved_files.size() == 10:
		print("V4_SCREENSHOT_CAPTURE_COMPLETE")
		quit(0)
	else:
		for fail: String in _failed_shots:
			printerr("  FAILED %s" % fail)
		print("V4_SCREENSHOT_CAPTURE_FAILED")
		quit(1)


func _capture_png(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var tex: ViewportTexture = root.get_texture()
	if tex == null:
		_failed_shots.append("%s (no viewport texture; use xvfb-run + --rendering-driver opengl3)" % filename)
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		_failed_shots.append("%s (empty image)" % filename)
		return
	var out_path: String = _out_dir.path_join(filename)
	var err: Error = img.save_png(out_path)
	if err != OK:
		_failed_shots.append("%s (save_png err=%d)" % [out_path, err])
		return
	_saved_files.append(out_path)


func _teleport_to(map_overlay: Node, landmark_id: String) -> void:
	if map_overlay != null and map_overlay.has_method("teleport_to_landmark"):
		map_overlay.call("teleport_to_landmark", landmark_id)
	elif map_overlay != null and map_overlay.has_method("select_landmark_by_id") and map_overlay.has_method("teleport_to_selected"):
		if bool(map_overlay.call("select_landmark_by_id", landmark_id)):
			map_overlay.call("teleport_to_selected")


func _ensure_open(node: Node, key: Key) -> void:
	_inject_key(key, true)
	await process_frame
	_inject_key(key, false)
	await process_frame
	if node != null and node.has_method("open_map") and key == KEY_Q:
		node.call("open_map")
	elif node != null and node.has_method("open_phone") and key == KEY_P:
		node.call("open_phone")


func _ensure_closed(node: Node, key: Key) -> void:
	_inject_key(key, true)
	await process_frame
	_inject_key(key, false)
	await process_frame
	if node != null and node.has_method("close_map"):
		node.call("close_map")
	elif node != null and node.has_method("close_phone"):
		node.call("close_phone")


func _find_node_in_groups(groups: Array[String]) -> Node:
	for grp: String in groups:
		var n: Node = get_first_node_in_group(grp)
		if n != null:
			return n
	return null


func _resolve_output_dir() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			return arg.trim_prefix("--out-dir=")
	var env_dir: String = OS.get_environment("NWH_SCREENSHOT_DIR")
	if env_dir.strip_edges() != "":
		return env_dir.strip_edges()
	return ProjectSettings.globalize_path("res://screenshots/v4")


func _resolve_world_scene_path() -> String:
	for p: String in WORLD_SCENE_CANDIDATES:
		if ResourceLoader.exists(p):
			return p
	return ""


func _settle_frames(count: int) -> void:
	for _i in count:
		await physics_frame
		await process_frame


func _step_physics(count: int) -> void:
	for _i in count:
		await physics_frame


func _inject_key(key: Key, pressed: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)

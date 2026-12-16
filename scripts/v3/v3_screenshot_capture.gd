extends SceneTree
## =============================================================================
## No Way Home (V3) — Automated Gameplay Screenshot Capture Script
## -----------------------------------------------------------------------------
## Captures real rendered V3 gameplay PNGs using Godot 4.3:
##   1. 01_cbd_hero.png           — Harare CBD hero shot with HUD
##   2. 02_character_locomotion.png — Character actively walking/running
##   3. 03_harare_map_overlay.png — `Q` Harare Fast-Travel Map open
##   4. 04_eastgate.png           — Teleported to Eastgate Centre
##   5. 05_mbare.png              — Teleported to Mbare Musika
##   6. 06_highlands_park.png     — Teleported to Highlands Park
##
## Run (requires a rendering backend — e.g. GPU or xvfb-run + opengl3):
##   xvfb-run -a Godot_v4.3-stable_linux.x86_64 --rendering-driver opengl3 \
##       --path <project_dir> --script res://scripts/v3/v3_screenshot_capture.gd \
##       -- --out-dir=/path/to/output_screenshots
## =============================================================================

const WORLD_SCENE_CANDIDATES: Array[String] = [
	"res://scenes/v3/v3_harare_world.tscn",
	"res://scenes/world/v3_harare_world.tscn",
	"res://v3_harare_world.tscn",
]

var _out_dir: String = ""
var _saved_files: PackedStringArray = PackedStringArray()
var _failed_shots: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_out_dir = _resolve_output_dir()
	call_deferred("_run_capture")


func _run_capture() -> void:
	print("=== No Way Home V3 — Screenshot Capture ===")
	print("Output directory: %s" % _out_dir)

	var mk_err: Error = DirAccess.make_dir_recursive_absolute(_out_dir)
	if mk_err != OK and not DirAccess.dir_exists_absolute(_out_dir):
		printerr("ERROR: Could not create output directory: %s (err=%d)" % [_out_dir, mk_err])
		quit(1)
		return

	var world_path: String = _resolve_world_scene_path()
	if world_path == "":
		printerr("ERROR: Could not locate v3_harare_world.tscn")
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

	# Ensure crisp 1280x720 capture resolution when running standalone.
	if root.size.x < 640 or root.size.y < 360:
		root.size = Vector2i(1280, 720)

	await _settle_frames(20)

	var player: Node = _find_player(world)
	var map_overlay: Node = _find_map_overlay(world)

	# Shot 1: CBD Hero Shot
	await _teleport_if_available(world, map_overlay, "cbd_origin", ["cbd_origin", "cbd", "central harare", "first street"])
	await _ensure_map_closed(map_overlay)
	await _settle_frames(18)
	await _capture_png("01_cbd_hero.png")

	# Shot 2: Character Walking / Running in action
	_press_locomotion(true, true)
	await _step_physics(28)
	await _capture_png("02_character_locomotion.png")
	_press_locomotion(false, false)
	await _settle_frames(10)

	# Shot 3: Q Teleport Map Overlay Open
	await _ensure_map_open(map_overlay)
	await _settle_frames(12)
	await _capture_png("03_harare_map_overlay.png")

	# Shot 4: Eastgate
	await _teleport_if_available(world, map_overlay, "eastgate_centre", ["eastgate_centre", "eastgate"])
	await _ensure_map_closed(map_overlay)
	await _settle_frames(24)
	await _capture_png("04_eastgate.png")

	# Shot 5: Mbare
	await _teleport_if_available(world, map_overlay, "mbare_musika", ["mbare_musika", "mbare", "musika"])
	await _ensure_map_closed(map_overlay)
	await _settle_frames(24)
	await _capture_png("05_mbare.png")

	# Shot 6: Highlands Park
	await _teleport_if_available(world, map_overlay, "highlands_park_district", ["highlands_park_district", "highlands_park_mall", "highlands"])
	await _ensure_map_closed(map_overlay)
	await _settle_frames(24)
	await _capture_png("06_highlands_park.png")

	if player != null:
		print("Final player position: %s" % str(_get_node_position(player)))

	print("Saved %d screenshots (%d failed)." % [_saved_files.size(), _failed_shots.size()])
	for f in _saved_files:
		print("  SAVED  %s" % f)
	for fail in _failed_shots:
		printerr("  FAILED %s" % fail)

	if _failed_shots.is_empty() and _saved_files.size() == 6:
		print("V3_SCREENSHOT_CAPTURE_COMPLETE")
		quit(0)
	else:
		print("V3_SCREENSHOT_CAPTURE_FAILED")
		quit(1)


func _capture_png(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var tex: ViewportTexture = root.get_texture()
	if tex == null:
		_failed_shots.append("%s (no viewport texture — do not use --headless; use xvfb-run + --rendering-driver opengl3)" % filename)
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		_failed_shots.append("%s (empty image — renderer unavailable in --headless mode)" % filename)
		return
	var out_path: String = _out_dir.path_join(filename)
	var err: Error = img.save_png(out_path)
	if err != OK:
		_failed_shots.append("%s (save_png error %d)" % [out_path, err])
		return
	_saved_files.append(out_path)


func _resolve_output_dir() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			return arg.trim_prefix("--out-dir=")
	var env_dir: String = OS.get_environment("NWH_SCREENSHOT_DIR")
	if env_dir.strip_edges() != "":
		return env_dir.strip_edges()
	return ProjectSettings.globalize_path("res://screenshots/v3")


func _resolve_world_scene_path() -> String:
	for path in WORLD_SCENE_CANDIDATES:
		if ResourceLoader.exists(path):
			return path
	return ""


func _settle_frames(count: int) -> void:
	for _i in count:
		await physics_frame
		await process_frame


func _step_physics(count: int) -> void:
	for _i in count:
		await physics_frame


func _press_locomotion(forward: bool, sprint: bool) -> void:
	for act in ["p1_move_forward", "move_forward", "ui_up"]:
		if InputMap.has_action(act):
			if forward:
				Input.action_press(act)
			else:
				Input.action_release(act)
	for act in ["p1_sprint", "sprint", "run"]:
		if InputMap.has_action(act):
			if sprint:
				Input.action_press(act)
			else:
				Input.action_release(act)
	_inject_key(KEY_W, forward)
	_inject_key(KEY_SHIFT, sprint)


func _ensure_map_open(map_node: Node) -> void:
	if map_node == null or _is_map_open(map_node):
		return
	_inject_key(KEY_Q, true)
	await process_frame
	_inject_key(KEY_Q, false)
	await process_frame
	if not _is_map_open(map_node) and map_node.has_method("open_map"):
		map_node.call("open_map")
	elif not _is_map_open(map_node) and map_node.has_method("toggle_map"):
		map_node.call("toggle_map")


func _ensure_map_closed(map_node: Node) -> void:
	if map_node == null or not _is_map_open(map_node):
		return
	_inject_key(KEY_ESCAPE, true)
	await process_frame
	_inject_key(KEY_ESCAPE, false)
	await process_frame
	if _is_map_open(map_node) and map_node.has_method("close_map"):
		map_node.call("close_map")


func _teleport_if_available(world: Node, map_node: Node, label: String, keywords: Array) -> void:
	if map_node != null and map_node.has_method("select_landmark_by_id") and map_node.has_method("teleport_to_selected"):
		if bool(map_node.call("select_landmark_by_id", label)):
			map_node.call("teleport_to_selected")
			return
	var targets: Array[Node] = [map_node, world]
	var methods: Array[String] = [
		"teleport_to_landmark",
		"teleport_to",
		"fast_travel_to",
		"select_landmark",
		"teleport_player_to_landmark",
	]
	for target in targets:
		if target == null:
			continue
		for m in methods:
			if target.has_method(m):
				var res: Variant = target.call(m, label)
				if res == null or bool(res):
					return
				for kw in keywords:
					var res_kw: Variant = target.call(m, str(kw))
					if res_kw == null or bool(res_kw):
						return
	if map_node != null:
		var btn: Button = _find_matching_button(map_node, keywords)
		if btn != null:
			btn.emit_signal("pressed")


func _is_map_open(map_node: Node) -> bool:
	if map_node == null or not is_instance_valid(map_node):
		return false
	if map_node.has_method("is_map_open"):
		return bool(map_node.call("is_map_open"))
	if "is_open" in map_node:
		return bool(map_node.get("is_open"))
	if map_node is CanvasItem:
		return (map_node as CanvasItem).visible
	if map_node is CanvasLayer:
		return (map_node as CanvasLayer).visible
	return false


func _find_player(world: Node) -> Node:
	for grp in ["v3_player", "player", "players"]:
		var n: Node = get_first_node_in_group(grp)
		if n != null:
			return n
	return _find_first_by_type(world, "CharacterBody3D")


func _find_map_overlay(world: Node) -> Node:
	for grp in ["v3_map", "harare_map", "map_overlay"]:
		var n: Node = get_first_node_in_group(grp)
		if n != null:
			return n
	return _find_by_name_contains(world, ["hararemap", "mapoverlay", "v3map", "teleportmap"])


func _find_matching_button(node: Node, keywords: Array) -> Button:
	if node is Button:
		var b: Button = node as Button
		var txt: String = (b.text + " " + b.name).to_lower()
		for kw in keywords:
			if txt.contains(str(kw).to_lower()):
				return b
	for child in node.get_children():
		var found: Button = _find_matching_button(child, keywords)
		if found != null:
			return found
	return null


func _get_node_position(node: Node) -> Vector3:
	if node is Node3D:
		return (node as Node3D).global_position
	return Vector3.ZERO


func _inject_key(key: Key, pressed: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _find_first_by_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for child in node.get_children():
		var found: Node = _find_first_by_type(child, type_name)
		if found != null:
			return found
	return null


func _find_by_name_contains(node: Node, patterns: Array[String]) -> Node:
	var lname: String = node.name.to_lower()
	for p in patterns:
		if lname.contains(p):
			return node
	for child in node.get_children():
		var found: Node = _find_by_name_contains(child, patterns)
		if found != null:
			return found
	return null

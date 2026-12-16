extends SceneTree
## =============================================================================
## No Way Home (V5) — 8-View High-Res (1280x720) OpenGL3 Renderer (Subagent 9)
## -----------------------------------------------------------------------------
## Captures 8 high-res (1280x720) views into /tmp/v5_ref_check/renders/ (or --out-dir):
##   01_samora_machel_rbz_karigamombe.png       — Street-level Samora Machel Ave (RBZ + Karigamombe + asphalt + traffic)
##   02_jason_moyo_joina_meikles_old_mutual.png — Street-level Jason Moyo Ave (Joina City + Meikles + Old Mutual)
##   03_cbd_aerial_no_grass.png                 — Elevated Harare CBD aerial overview (full skyline, zero grass)
##   04_africa_unity_square_parliament_cathedral.png — Africa Unity Square (Parliament + Anglican Cathedral + Fountain)
##   05_interior_lobby_joina_city.png           — Interior concourse view inside enterable Joina City (Mission 1 drop)
##   06_freya_mid_stride_walk.png               — Close-up 3/4 view of Freya mid-stride walk
##   07_first_st_eastgate_corridor.png          — First Street Mall + Eastgate Biomimetic Centre + pedestrians
##   08_fourth_street_kombi_rank.png            — Fourth Street Kombi Rank + live kombi traffic
##
## Run:
##   xvfb-run -a Godot_v4.3-stable_linux.x86_64 --rendering-driver opengl3 \
##       --path <project_dir> --script res://scripts/v5/v5_render_views.gd \
##       -- --out-dir=/tmp/v5_ref_check/renders
## =============================================================================

const DEFAULT_OUT_DIR: String = "/tmp/v5_ref_check/renders"
const RENDER_WIDTH: int = 1280
const RENDER_HEIGHT: int = 720

const SHOWCASE_LOADER_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_cbd_showcase_loader.gd",
	"res://v5_staging/integration/v5_cbd_showcase_loader.gd",
	"res://v5_cbd_showcase_loader.gd",
]

const V4_WORLD_SCENE_CANDIDATES: PackedStringArray = [
	"res://scenes/v4/v4_harare_world.tscn",
	"res://v4_harare_world.tscn",
]

var _out_dir: String = DEFAULT_OUT_DIR
var _force_v4_smoke: bool = false
var _saved_files: PackedStringArray = PackedStringArray()
var _failed_shots: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			_out_dir = arg.trim_prefix("--out-dir=")
		elif arg == "--v4-smoke":
			_force_v4_smoke = true
	call_deferred("_run_renders")


func _run_renders() -> void:
	print("=== No Way Home (V5) — 8-View High-Res (1280x720) OpenGL3 Renderer ===")
	print("Output directory: %s" % _out_dir)

	var mk_err: Error = DirAccess.make_dir_recursive_absolute(_out_dir)
	if mk_err != OK and not DirAccess.dir_exists_absolute(_out_dir):
		printerr("ERROR: Failed to create output directory: %s (err=%d)" % [_out_dir, mk_err])
		quit(1)
		return

	if root.size.x != RENDER_WIDTH or root.size.y != RENDER_HEIGHT:
		root.size = Vector2i(RENDER_WIDTH, RENDER_HEIGHT)

	var scene_root: Node3D = _mount_world_or_showcase()
	if scene_root == null:
		printerr("ERROR: Could not mount V5 showcase or V4 world.")
		quit(1)
		return

	root.add_child(scene_root)
	current_scene = scene_root
	await _settle_frames(22)

	var cam := Camera3D.new()
	cam.name = "V5RenderCamera"
	cam.fov = 54.0
	cam.near = 0.1
	cam.far = 6500.0
	scene_root.add_child(cam)
	cam.current = true

	var ground_fn: Callable = Callable(scene_root, "get_ground_height") if scene_root.has_method("get_ground_height") else Callable()

	# 1. Street-level Samora Machel Ave (RBZ Tower + Karigamombe Centre + asphalt + traffic)
	await _render_view(
		cam, "01_samora_machel_rbz_karigamombe.png",
		_grounded_pos(ground_fn, -215.0, -280.0, 6.5),
		_grounded_pos(ground_fn, -355.0, -295.0, 28.0)
	)

	# 2. Street-level Jason Moyo Ave (Joina City + Meikles Hotel + Old Mutual Centre)
	await _render_view(
		cam, "02_jason_moyo_joina_meikles_old_mutual.png",
		_grounded_pos(ground_fn, -420.0, 158.0, 9.0),
		_grounded_pos(ground_fn, -517.37, 267.18, 34.0)
	)

	# 3. Elevated Harare CBD Aerial Overview (full 15-landmark skyline, zero grass on streets)
	await _render_view(
		cam, "03_cbd_aerial_no_grass.png",
		_grounded_pos(ground_fn, -160.0, 460.0, 340.0),
		_grounded_pos(ground_fn, -140.0, -40.0, 12.0)
	)

	# 4. Africa Unity Square (Parliament of Zimbabwe + Anglican Cathedral + Fountain)
	await _render_view(
		cam, "04_africa_unity_square_parliament_cathedral.png",
		_grounded_pos(ground_fn, 55.0, 62.0, 11.0),
		_grounded_pos(ground_fn, -22.0, -85.0, 12.0)
	)

	# 5. Interior Lobby View (inside enterable Joina City concourse with Mission 1 briefcase drop)
	await _render_interior_lobby_view(scene_root, cam, ground_fn)

	# 6. Freya Close-Up Mid-Stride Walk (outside RBZ Tower on Samora Machel Ave)
	await _render_character_walk_closeup(scene_root, cam, ground_fn)

	# 7. First Street Mall + Eastgate Biomimetic Centre + Commercial Blocks
	await _render_view(
		cam, "07_first_st_eastgate_corridor.png",
		_grounded_pos(ground_fn, -35.0, 305.0, 22.0),
		_grounded_pos(ground_fn, 54.60, 248.48, 16.0)
	)

	# 8. Fourth Street Kombi Rank + Live Traffic
	await _render_view(
		cam, "08_fourth_street_kombi_rank.png",
		_grounded_pos(ground_fn, 325.0, 38.0, 14.0),
		_grounded_pos(ground_fn, 385.0, -20.0, 5.0)
	)

	print("V5 renders complete: %d saved, %d failed." % [_saved_files.size(), _failed_shots.size()])
	if _failed_shots.is_empty():
		print("V5_RENDER_VIEWS_COMPLETE")
		quit(0)
	else:
		for f: String in _failed_shots:
			printerr("  FAILED: %s" % f)
		print("V5_RENDER_VIEWS_FAILED")
		quit(1)


func _render_interior_lobby_view(scene_root: Node3D, cam: Camera3D, ground_fn: Callable) -> void:
	# Position camera just inside the north open doorway of Joina City Mall Concourse
	# looking into the furnished atrium & Mission 1 contact/briefcase drop.
	var joina_center: Vector3 = _grounded_pos(ground_fn, -517.37, 267.18, 0.0)
	var ent: Node = scene_root.call("get_enterables_node") if scene_root.has_method("get_enterables_node") else null
	if is_instance_valid(ent) and ent.has_method("get_building_info"):
		var jinfo: Dictionary = ent.call("get_building_info", "joina_city_mall")
		if jinfo.has("world_pos") and jinfo["world_pos"] is Vector3:
			joina_center = jinfo["world_pos"] as Vector3

	var cam_pos: Vector3 = joina_center + Vector3(0.0, 2.35, -13.5)
	var look_target: Vector3 = joina_center + Vector3(0.0, 1.85, 4.0)
	cam.fov = 62.0
	await _render_view(cam, "05_interior_lobby_joina_city.png", cam_pos, look_target)
	cam.fov = 54.0


func _render_character_walk_closeup(scene_root: Node3D, cam: Camera3D, ground_fn: Callable) -> void:
	var freya: Node3D = null
	if scene_root.has_method("get_freya_node"):
		freya = scene_root.call("get_freya_node") as Node3D
	if freya == null:
		freya = _find_node_by_names(scene_root, ["Freya", "V5AnimationDriver", "V4Player", "V4FallbackPlayer"])

	var drv: Node = null
	if scene_root.has_method("get_animation_driver"):
		drv = scene_root.call("get_animation_driver") as Node

	if is_instance_valid(drv):
		if drv.has_method("set_locomotion_state"):
			drv.call("set_locomotion_state", "walk", 1.25)
		elif drv.has_method("play_state"):
			drv.call("play_state", "walk")
		elif drv.has_method("update_locomotion"):
			drv.call("update_locomotion", 0.016, "walk", 1.8, 0.0, 0.0, 1.8, 5.6)

	var target_pos: Vector3 = freya.global_position if is_instance_valid(freya) else _grounded_pos(ground_fn, -290.46, -305.0, 0.0)
	for _i in 22:
		if is_instance_valid(drv) and drv.has_method("update_locomotion"):
			drv.call("update_locomotion", 0.016, "walk", 1.8, 0.0, 0.0, 1.8, 5.6)
		await physics_frame
		await process_frame

	cam.global_position = target_pos + Vector3(1.65, 1.32, 2.05)
	cam.look_at(target_pos + Vector3(0.0, 0.92, 0.0), Vector3.UP)
	cam.current = true
	await _settle_frames(4)
	await _capture_png("06_freya_mid_stride_walk.png")


func _mount_world_or_showcase() -> Node3D:
	if not _force_v4_smoke:
		for cand: String in SHOWCASE_LOADER_CANDIDATES:
			if ResourceLoader.exists(cand) or FileAccess.file_exists(cand):
				var scr: Script = load(cand) as Script
				if scr != null:
					var inst: Variant = scr.new()
					if inst is Node3D:
						return inst as Node3D

	for v4_path: String in V4_WORLD_SCENE_CANDIDATES:
		if ResourceLoader.exists(v4_path):
			var packed: PackedScene = load(v4_path) as PackedScene
			if packed != null:
				var w: Node = packed.instantiate()
				if w is Node3D:
					return w as Node3D
	return null


func _render_view(cam: Camera3D, filename: String, cam_pos: Vector3, look_target: Vector3) -> void:
	cam.global_position = cam_pos
	cam.look_at(look_target, Vector3.UP)
	cam.current = true
	await _settle_frames(10)
	await _capture_png(filename)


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
	print("  [CAPTURED] %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])


func _grounded_pos(ground_fn: Callable, x: float, z: float, height_offset: float) -> Vector3:
	var gy: float = 0.0
	if ground_fn.is_valid():
		gy = float(ground_fn.call(x, z))
	return Vector3(x, gy + height_offset, z)


func _find_node_by_names(root_node: Node, names: PackedStringArray) -> Node3D:
	for n: String in names:
		var found: Node = root_node.find_child(n, true, false)
		if found is Node3D:
			return found as Node3D
	return null


func _settle_frames(count: int) -> void:
	for _i in count:
		await physics_frame
		await process_frame

extends SceneTree
## MAP-43 Reusable Godot 4.3 Pre-Submit Look-Alike Capture Script
##
## Loads any zone `.tscn` or landmark `.glb`, sets up Harare ACES Filmic daylight
## and golden-hour/low-light lighting, captures player-eye (1.65 m), roofline/volume
## overview, and door-approach PNGs via `--rendering-driver opengl3`, and prints
## world-space AABB dimensions, mesh/surface/triangle counts, and material counts.
##
## Default verification run (Eastgate Biomimetic Centre):
##   xvfb-run -a -s "-screen 0 640x360x24" /tmp/godot43/Godot_v4.3-stable_linux.x86_64 \
##     --rendering-driver opengl3 --path . --script tools/godot43_lookalike_capture.gd
##
## Custom zone/landmark run:
##   xvfb-run -a -s "-screen 0 1280x720x24" /tmp/godot43/Godot_v4.3-stable_linux.x86_64 \
##     --rendering-driver opengl3 --path . --script tools/godot43_lookalike_capture.gd -- \
##     --target=res://assets/blender/central_harare/eastgate_biomimetic_centre.glb \
##     --out-dir=/tmp/map43_lookalike_captures --eye-height=1.65

const DEFAULT_TARGET: String = "res://assets/blender/central_harare/eastgate_biomimetic_centre.glb"
const DEFAULT_OUT_DIR: String = "/tmp/map43_lookalike_captures"
const DEFAULT_EYE_HEIGHT: float = 1.65
const DEFAULT_FOV: float = 65.0
const SETTLE_FRAMES_PER_SHOT: int = 4

var _target_path: String = DEFAULT_TARGET
var _out_dir: String = DEFAULT_OUT_DIR
var _eye_height: float = DEFAULT_EYE_HEIGHT
var _eye_fov: float = DEFAULT_FOV
var _yaw_deg: float = 32.0
var _door_yaw_deg: float = 0.0
var _door_dist_override: float = -1.0

var _stage_root: Node3D = null
var _world_env: WorldEnvironment = null
var _sky_mat: ProceduralSkyMaterial = null
var _sun_light: DirectionalLight3D = null
var _fill_light: DirectionalLight3D = null
var _camera: Camera3D = null

var _shots: Array[Dictionary] = []
var _shot_index: int = 0
var _frame_wait: int = 0
var _ready_to_capture: bool = false
var _failed: bool = false


func _initialize() -> void:
	_parse_args()
	var err_mk: Error = DirAccess.make_dir_recursive_absolute(_out_dir)
	if err_mk != OK:
		printerr("[MAP-43] ERROR: Failed to create output directory: ", _out_dir, " (code=", err_mk, ")")
		_failed = true
		quit(1)
		return

	_stage_root = Node3D.new()
	_stage_root.name = "LookAlikeCaptureStage"
	get_root().add_child(_stage_root)

	var target_node: Node = _load_target(_target_path)
	if target_node == null:
		printerr("[MAP-43] ERROR: Failed to load target: ", _target_path)
		_failed = true
		quit(1)
		return

	_stage_root.add_child(target_node)

	var stats: Dictionary = _collect_scene_stats(target_node)
	var bounds: AABB = stats["aabb"] as AABB
	var has_bounds: bool = stats["has_bounds"] as bool
	if not has_bounds:
		bounds = AABB(Vector3(-10.0, 0.0, -10.0), Vector3(20.0, 10.0, 20.0))

	_print_stats(_target_path, stats, bounds)

	# If target is a standalone .glb, add a calibrated matte Harare ground pad so
	# player-eye and low-light shots show real shadow grounding.
	if _target_path.to_lower().ends_with(".glb") or _target_path.to_lower().ends_with(".gltf"):
		_add_ground_plane(bounds)

	_setup_lighting_and_camera()
	_build_shot_list(bounds)
	_apply_shot(_shots[0])
	_frame_wait = SETTLE_FRAMES_PER_SHOT + 2
	_ready_to_capture = true


func _process(_delta: float) -> bool:
	if _failed:
		quit(1)
		return true
	if not _ready_to_capture:
		return false

	if _frame_wait > 0:
		_frame_wait -= 1
		return false

	var shot: Dictionary = _shots[_shot_index]
	var out_path: String = shot["path"] as String
	var tex: ViewportTexture = get_root().get_texture()
	if tex == null:
		printerr("[MAP-43] ERROR: Root viewport texture is null (ensure --rendering-driver opengl3 under Xvfb, not --headless).")
		quit(1)
		return true

	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		printerr("[MAP-43] ERROR: Captured image is empty for shot: ", shot["name"])
		quit(1)
		return true

	var save_err: Error = img.save_png(out_path)
	if save_err != OK:
		printerr("[MAP-43] ERROR: Failed to save PNG: ", out_path, " (code=", save_err, ")")
		quit(1)
		return true

	print("[MAP-43] CAPTURED ", shot["name"], " -> ", out_path, " (", img.get_width(), "x", img.get_height(), ")")

	_shot_index += 1
	if _shot_index >= _shots.size():
		print("[MAP-43] COMPLETE: Wrote ", _shots.size(), " look-alike capture PNGs to ", _out_dir)
		quit(0)
		return true

	_apply_shot(_shots[_shot_index])
	_frame_wait = SETTLE_FRAMES_PER_SHOT
	return false


func _parse_args() -> void:
	var env_target: String = OS.get_environment("LOOKALIKE_TARGET")
	if not env_target.is_empty():
		_target_path = env_target
	var env_out: String = OS.get_environment("LOOKALIKE_OUT_DIR")
	if not env_out.is_empty():
		_out_dir = env_out

	var all_args: PackedStringArray = PackedStringArray()
	for a: String in OS.get_cmdline_user_args():
		all_args.append(a)
	for a: String in OS.get_cmdline_args():
		if a.begins_with("--target=") or a.begins_with("--out-dir=") or a.begins_with("--eye-height=") or a.begins_with("--fov=") or a.begins_with("--yaw-deg=") or a.begins_with("--door-yaw-deg=") or a.begins_with("--door-dist="):
			all_args.append(a)

	for arg: String in all_args:
		if arg.begins_with("--target="):
			_target_path = arg.substr("--target=".length())
		elif arg.begins_with("--out-dir="):
			_out_dir = arg.substr("--out-dir=".length())
		elif arg.begins_with("--eye-height="):
			_eye_height = float(arg.substr("--eye-height=".length()))
		elif arg.begins_with("--fov="):
			_eye_fov = float(arg.substr("--fov=".length()))
		elif arg.begins_with("--yaw-deg="):
			_yaw_deg = float(arg.substr("--yaw-deg=".length()))
		elif arg.begins_with("--door-yaw-deg="):
			_door_yaw_deg = float(arg.substr("--door-yaw-deg=".length()))
		elif arg.begins_with("--door-dist="):
			_door_dist_override = float(arg.substr("--door-dist=".length()))

	if not _target_path.begins_with("res://") and not _target_path.begins_with("/"):
		_target_path = "res://" + _target_path


func _load_target(path: String) -> Node:
	var lower: String = path.to_lower()
	if lower.ends_with(".tscn") or lower.ends_with(".scn"):
		var res: Resource = ResourceLoader.load(path)
		if res is PackedScene:
			var packed: PackedScene = res as PackedScene
			return packed.instantiate()
		return null

	if lower.ends_with(".glb") or lower.ends_with(".gltf"):
		# Prefer Godot's imported PackedScene when available; fall back to direct
		# runtime GLTFDocument loading so unimported worktrees still capture cleanly.
		if path.begins_with("res://") and ResourceLoader.exists(path):
			var imported_res: Resource = ResourceLoader.load(path)
			if imported_res is PackedScene:
				var imported_scene: PackedScene = imported_res as PackedScene
				return imported_scene.instantiate()

		var abs_path: String = ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
		if not FileAccess.file_exists(abs_path):
			printerr("[MAP-43] ERROR: GLB file does not exist: ", abs_path)
			return null

		var gltf_doc: GLTFDocument = GLTFDocument.new()
		var gltf_state: GLTFState = GLTFState.new()
		var err: Error = gltf_doc.append_from_file(abs_path, gltf_state)
		if err != OK:
			printerr("[MAP-43] ERROR: GLTFDocument.append_from_file failed (code=", err, ") for ", abs_path)
			return null
		return gltf_doc.generate_scene(gltf_state)

	printerr("[MAP-43] ERROR: Unsupported target extension (expected .tscn, .scn, .glb, or .gltf): ", path)
	return null


func _collect_scene_stats(root_node: Node) -> Dictionary:
	var state: Dictionary = {
		"mesh_count": 0,
		"surface_count": 0,
		"triangle_count": 0,
		"missing_material_surfaces": 0,
		"unique_materials": {},
		"has_bounds": false,
		"aabb": AABB(),
	}
	_walk_stats(root_node, Transform3D.IDENTITY, state)
	var unique_mats: Dictionary = state["unique_materials"] as Dictionary
	return {
		"mesh_count": state["mesh_count"],
		"surface_count": state["surface_count"],
		"triangle_count": state["triangle_count"],
		"material_count": unique_mats.size(),
		"missing_material_surfaces": state["missing_material_surfaces"],
		"has_bounds": state["has_bounds"],
		"aabb": state["aabb"],
	}


func _walk_stats(node: Node, parent_xform: Transform3D, state: Dictionary) -> void:
	var current_xform: Transform3D = parent_xform
	if node is Node3D:
		var n3d: Node3D = node as Node3D
		current_xform = parent_xform * n3d.transform

	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mi.mesh
		if mesh != null:
			state["mesh_count"] = int(state["mesh_count"]) + 1
			var local_aabb: AABB = mesh.get_aabb()
			var world_aabb: AABB = _transform_aabb(current_xform, local_aabb)
			if not bool(state["has_bounds"]):
				state["aabb"] = world_aabb
				state["has_bounds"] = true
			else:
				var prev_aabb: AABB = state["aabb"] as AABB
				state["aabb"] = prev_aabb.merge(world_aabb)

			var sc: int = mesh.get_surface_count()
			state["surface_count"] = int(state["surface_count"]) + sc
			var unique_mats: Dictionary = state["unique_materials"] as Dictionary
			for s: int in range(sc):
				var mat: Material = mi.get_active_material(s)
				if mat == null:
					state["missing_material_surfaces"] = int(state["missing_material_surfaces"]) + 1
				else:
					unique_mats[mat.get_instance_id()] = true
				var arrays: Array = mesh.surface_get_arrays(s)
				if arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] != null:
					var idx_arr: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
					state["triangle_count"] = int(state["triangle_count"]) + int(idx_arr.size() / 3)
				elif arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] != null:
					var vert_arr: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
					state["triangle_count"] = int(state["triangle_count"]) + int(vert_arr.size() / 3)

	for i: int in range(node.get_child_count()):
		_walk_stats(node.get_child(i), current_xform, state)


func _transform_aabb(xform: Transform3D, box: AABB) -> AABB:
	var p: Vector3 = box.position
	var s: Vector3 = box.size
	var corners: Array[Vector3] = [
		Vector3(p.x, p.y, p.z),
		Vector3(p.x + s.x, p.y, p.z),
		Vector3(p.x, p.y + s.y, p.z),
		Vector3(p.x, p.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z),
		Vector3(p.x + s.x, p.y, p.z + s.z),
		Vector3(p.x, p.y + s.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z + s.z),
	]
	var out_box: AABB = AABB(xform * corners[0], Vector3.ZERO)
	for i: int in range(1, corners.size()):
		out_box = out_box.expand(xform * corners[i])
	return out_box


func _print_stats(target: String, stats: Dictionary, bounds: AABB) -> void:
	var sz: Vector3 = bounds.size
	var mn: Vector3 = bounds.position
	var mx: Vector3 = bounds.position + bounds.size
	print("[MAP-43] TARGET: ", target)
	print("[MAP-43] AABB_SIZE_XYZ_M: ", String.num(sz.x, 2), " x ", String.num(sz.y, 2), " x ", String.num(sz.z, 2))
	print("[MAP-43] AABB_MIN: (", String.num(mn.x, 2), ", ", String.num(mn.y, 2), ", ", String.num(mn.z, 2), ")  AABB_MAX: (", String.num(mx.x, 2), ", ", String.num(mx.y, 2), ", ", String.num(mx.z, 2), ")")
	print("[MAP-43] MESHES: ", stats["mesh_count"], " | SURFACES: ", stats["surface_count"], " | TRIANGLES: ", stats["triangle_count"], " | UNIQUE_MATERIALS: ", stats["material_count"], " | MISSING_MATERIAL_SURFACES: ", stats["missing_material_surfaces"])


func _add_ground_plane(bounds: AABB) -> void:
	var extent: float = maxf(maxf(bounds.size.x, bounds.size.z) * 5.0, 200.0)
	var plane_mesh: PlaneMesh = PlaneMesh.new()
	plane_mesh.size = Vector2(extent, extent)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	# Calibrated weathered Harare tarmac/paving apron (matte roughness 0.88).
	mat.albedo_color = Color(0.24, 0.25, 0.27, 1.0)
	mat.roughness = 0.88
	mat.metallic = 0.0
	plane_mesh.material = mat

	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "CaptureGroundApron"
	ground.mesh = plane_mesh
	var center: Vector3 = bounds.get_center()
	ground.position = Vector3(center.x, bounds.position.y - 0.02, center.z)
	_stage_root.add_child(ground)


func _setup_lighting_and_camera() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.ground_bottom_color = Color(0.14, 0.13, 0.11, 1.0)
	_sky_mat.sun_angle_max = 1.5
	_sky_mat.sun_curve = 0.12

	var sky: Sky = Sky.new()
	sky.sky_material = _sky_mat

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_bloom = 0.12
	env.fog_enabled = true
	env.fog_density = 0.00045
	env.fog_sky_affect = 0.25

	_world_env = WorldEnvironment.new()
	_world_env.name = "CaptureWorldEnvironment"
	_world_env.environment = env
	_stage_root.add_child(_world_env)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "CaptureSunLight"
	_sun_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_sun_light.shadow_enabled = true
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun_light.directional_shadow_max_distance = 250.0
	_stage_root.add_child(_sun_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "CaptureFillLight"
	_fill_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_fill_light.shadow_enabled = false
	_stage_root.add_child(_fill_light)

	_camera = Camera3D.new()
	_camera.name = "CaptureCamera"
	_camera.near = 0.2
	_camera.far = 1500.0
	_camera.current = true
	_stage_root.add_child(_camera)


func _build_shot_list(bounds: AABB) -> void:
	var stem: String = _target_path.get_file().get_basename()
	var center: Vector3 = bounds.get_center()
	var base_y: float = bounds.position.y
	var horiz_radius: float = Vector2(bounds.size.x * 0.5, bounds.size.z * 0.5).length()
	var height: float = maxf(bounds.size.y, 4.0)

	# Player-eye exterior distance: far enough to frame the full façade and roofline cleanly.
	var eye_dist: float = maxf(horiz_radius * 1.65 + height * 0.55, 22.0)
	var yaw_rad: float = deg_to_rad(_yaw_deg)
	var eye_dir: Vector3 = Vector3(sin(yaw_rad), 0.0, cos(yaw_rad)).normalized()
	var eye_pos: Vector3 = Vector3(center.x, base_y + _eye_height, center.z) + eye_dir * eye_dist
	var eye_target: Vector3 = Vector3(center.x, base_y + clampf(height * 0.42, _eye_height, 24.0), center.z)

	# Elevated 3/4 roofline/volume overview.
	var ov_dist: float = maxf(horiz_radius * 2.0 + height * 0.9, 36.0)
	var ov_yaw: float = deg_to_rad(_yaw_deg + 15.0)
	var ov_dir: Vector3 = Vector3(sin(ov_yaw), 0.0, cos(ov_yaw)).normalized()
	var ov_pos: Vector3 = Vector3(center.x, base_y + maxf(height * 1.15, 18.0), center.z) + ov_dir * ov_dist
	var ov_target: Vector3 = Vector3(center.x, base_y + height * 0.35, center.z)

	# Closer door-approach shot at player eye height (1.65 m).
	var door_yaw: float = deg_to_rad(_door_yaw_deg)
	var door_dir: Vector3 = Vector3(sin(door_yaw), 0.0, cos(door_yaw)).normalized()
	var front_half: float = absf(door_dir.x) * (bounds.size.x * 0.5) + absf(door_dir.z) * (bounds.size.z * 0.5)
	var door_standoff: float = _door_dist_override if _door_dist_override > 0.0 else clampf(front_half * 0.35, 7.0, 14.0)
	var door_pos: Vector3 = Vector3(center.x, base_y + _eye_height, center.z) + door_dir * (front_half + door_standoff)
	var door_target: Vector3 = Vector3(center.x, base_y + _eye_height + 0.6, center.z) + door_dir * (front_half * 0.75)

	_shots = [
		{
			"name": "daylight_eye",
			"preset": "daylight",
			"pos": eye_pos,
			"target": eye_target,
			"fov": _eye_fov,
			"path": _out_dir.path_join(stem + "_daylight_eye.png"),
		},
		{
			"name": "lowlight_eye",
			"preset": "lowlight",
			"pos": eye_pos,
			"target": eye_target,
			"fov": _eye_fov,
			"path": _out_dir.path_join(stem + "_lowlight_eye.png"),
		},
		{
			"name": "daylight_overview",
			"preset": "daylight",
			"pos": ov_pos,
			"target": ov_target,
			"fov": 55.0,
			"path": _out_dir.path_join(stem + "_daylight_overview.png"),
		},
		{
			"name": "daylight_door_approach",
			"preset": "daylight",
			"pos": door_pos,
			"target": door_target,
			"fov": 60.0,
			"path": _out_dir.path_join(stem + "_daylight_door_approach.png"),
		},
	]


func _apply_shot(shot: Dictionary) -> void:
	var preset: String = shot["preset"] as String
	if preset == "lowlight":
		# Harare golden-hour / low-light preset aligned with HarareDayNightCycle.
		_sky_mat.sky_top_color = Color(0.24, 0.30, 0.52, 1.0)
		_sky_mat.sky_horizon_color = Color(0.95, 0.56, 0.30, 1.0)
		_sky_mat.ground_horizon_color = Color(0.62, 0.36, 0.20, 1.0)
		_world_env.environment.fog_light_color = Color(0.76, 0.52, 0.36, 1.0)
		_world_env.environment.tonemap_exposure = 0.95

		_sun_light.light_color = Color(1.0, 0.62, 0.35, 1.0)
		_sun_light.light_energy = 0.72
		_sun_light.rotation_degrees = Vector3(-11.0, 62.0, 0.0)

		_fill_light.visible = true
		_fill_light.light_color = Color(0.58, 0.70, 0.92, 1.0)
		_fill_light.light_energy = 0.18
		_fill_light.rotation_degrees = Vector3(-35.0, -118.0, 0.0)
	else:
		# Harare highveld daylight preset aligned with harare_world_environment.tscn.
		_sky_mat.sky_top_color = Color(0.18, 0.44, 0.82, 1.0)
		_sky_mat.sky_horizon_color = Color(0.68, 0.80, 0.92, 1.0)
		_sky_mat.ground_horizon_color = Color(0.45, 0.52, 0.60, 1.0)
		_world_env.environment.fog_light_color = Color(0.72, 0.78, 0.86, 1.0)
		_world_env.environment.tonemap_exposure = 1.05

		_sun_light.light_color = Color(1.0, 0.95, 0.88, 1.0)
		_sun_light.light_energy = 1.25
		_sun_light.rotation_degrees = Vector3(-42.0, 32.0, 0.0)

		_fill_light.visible = true
		_fill_light.light_color = Color(0.75, 0.84, 0.96, 1.0)
		_fill_light.light_energy = 0.16
		_fill_light.rotation_degrees = Vector3(-28.0, -148.0, 0.0)

	_camera.fov = shot["fov"] as float
	var cam_pos: Vector3 = shot["pos"] as Vector3
	var cam_target: Vector3 = shot["target"] as Vector3
	_camera.look_at_from_position(cam_pos, cam_target, Vector3.UP)

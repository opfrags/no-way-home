extends Node3D
## Detached exhibit: review navigation, not georegistered map placement.
const ASSET := "res://assets/blender/central_harare/eastgate_biomimetic_centre.glb"
const PIN := "bc78dab3fd59b43035155cb7e2cd57fe99acc4074a6a6809e8ad72dacdf668d6"
var _focus := Vector3.ZERO
var _radius := 0.0
var _angle := 0.0
var _camera: Camera3D

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var location := ASSET
	if args.has("--smoke"):
		var i := args.find("--fixture")
		if i >= 0 and i + 1 < args.size():
			location = args[i + 1]
	if not FileAccess.file_exists(location) or FileAccess.get_sha256(location) != PIN:
		push_error("Eastgate review: missing or changed landmark bytes")
		get_tree().quit(2)
		return
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(location), state) != OK:
		push_error("Eastgate review: model import failed")
		get_tree().quit(2)
		return
	var exhibit := doc.generate_scene(state) as Node3D
	if exhibit == null:
		get_tree().quit(2)
		return
	add_child(exhibit)
	var meshes := exhibit.find_children("*", "MeshInstance3D", true, false)
	var bounds := AABB()
	var first := true
	for node in meshes:
		var mesh_node := node as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			continue
		var bb: AABB = mesh_node.global_transform * mesh_node.get_aabb()
		bounds = bb if first else bounds.merge(bb)
		first = false
	if first or bounds.size.length() < 1.0:
		get_tree().quit(2)
		return
	_focus = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	_radius = Vector2(bounds.size.x, bounds.size.z).length() * 0.5 + 17.0
	_make_review_stage()
	_camera = Camera3D.new()
	_camera.fov = 65.0
	add_child(_camera)
	_camera.make_current()
	_position_camera()
	if args.has("--smoke"):
		var initial := _camera.position
		_step(1.0, 0.65)
		var circle := Vector2(_camera.position.x - _focus.x, _camera.position.z - _focus.z).length()
		var ok := initial.distance_to(_camera.position) > 1.0 and absf(circle - _radius) < 0.001
		ok = ok and is_equal_approx(_camera.position.y, _focus.y + 1.65)
		print("EASTGATE_REVIEW ", "PASS" if ok else "FAIL", " meshes=", meshes.size(), " bounds=", bounds.size, " eye=", _camera.position.y - _focus.y)
		exhibit.queue_free()
		await get_tree().process_frame
		get_tree().quit(0 if ok else 1)

func _process(delta: float) -> void:
	if not is_instance_valid(_camera):
		return
	var direction := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	if not is_zero_approx(direction):
		_step(direction, delta)

func _step(direction: float, delta: float) -> void:
	_angle = fposmod(_angle + direction * delta * 4.0 / _radius, TAU)
	_position_camera()

func _position_camera() -> void:
	_camera.position = _focus + Vector3(sin(_angle) * _radius, 1.65, cos(_angle) * _radius)
	_camera.look_at(_focus + Vector3.UP * 9.0)

func _make_review_stage() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.57, 0.65, 0.75)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.77, 0.81)
	world.environment.ambient_light_energy = 0.63
	add_child(world)
	var pad := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (_radius * 3.1)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.30, 0.31, 0.31)
	material.roughness = 0.91
	plane.material = material
	pad.mesh = plane
	pad.position = _focus - Vector3.UP * 0.015
	add_child(pad)
	var hud := CanvasLayer.new()
	add_child(hud)
	var label := Label.new()
	label.text = "EASTGATE CENTRE | DETACHED ART REVIEW\nA/D or Left/Right: walk around · Not placed on the Harare map"
	label.position = Vector2(22, 20)
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.03))
	label.add_theme_constant_override("outline_size", 5)
	hud.add_child(label)

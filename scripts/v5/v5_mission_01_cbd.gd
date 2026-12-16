class_name V5Mission01CBD
extends Node3D
## =============================================================================
## No Way Home (V5) — Playable Mission 01: "Samora Machel Drop"
## -----------------------------------------------------------------------------
## 3-Stage playable mission directly inside the Harare CBD core:
##   Stage 1: Spawn outside Reserve Bank of Zimbabwe (Samora Machel Ave) ->
##            navigate live CBD streets to Joina City Mall entrance.
##   Stage 2: Walk inside the enterable Joina City concourse through open doors
##            to meet the contact & collect the briefcase (3D glowing beacon +
##            proximity trigger).
##   Stage 3: Exit Joina City and reach Africa Unity Square / First Street Mall
##            extraction point to complete Mission 01 (with HUD objective banner,
##            live distance meter, and Mission Complete state).
## =============================================================================

signal stage_changed(stage_id: int, objective_text: String)
signal briefcase_collected()
signal mission_completed(mission_id: String)

const MISSION_ID: String = "mission_01_samora_machel_drop"
const MISSION_TITLE: String = "MISSION 01: SAMORA MACHEL DROP"

const STAGE_INACTIVE: int = 0
const STAGE_HEAD_TO_JOINA: int = 1
const STAGE_ENTER_JOINA_PICKUP: int = 2
const STAGE_EXTRACT_AUS_FIRST_ST: int = 3
const STAGE_COMPLETE: int = 4

## Authoritative Harare CBD OSM coordinates matching V5CBDEnterableBuildings
const DEFAULT_SPAWN_RBZ: Vector3 = Vector3(-290.46, 0.0, -305.0)
const DEFAULT_JOINA_ENTRANCE: Vector3 = Vector3(-517.37, 0.0, 245.0)
const DEFAULT_JOINA_CONCOURSE: Vector3 = Vector3(-517.37, 0.25, 267.18)
const DEFAULT_EXTRACT_AUS_FIRST_ST: Vector3 = Vector3(31.79, 0.0, 10.0)

const RADIUS_JOINA_ENTRANCE: float = 16.0
const RADIUS_BRIEFCASE_PICKUP: float = 6.0
const RADIUS_EXTRACTION: float = 14.0

@export var auto_start: bool = true

var player_node: Node3D = null
var _ground_fn: Callable = Callable()

var spawn_pos: Vector3 = DEFAULT_SPAWN_RBZ
var joina_entrance_pos: Vector3 = DEFAULT_JOINA_ENTRANCE
var joina_concourse_pos: Vector3 = DEFAULT_JOINA_CONCOURSE
var extraction_pos: Vector3 = DEFAULT_EXTRACT_AUS_FIRST_ST

var _stage: int = STAGE_INACTIVE
var _briefcase_taken: bool = false
var _pulse_time: float = 0.0

# 3D Mission Visuals
var beacon_root: Node3D = null
var _beacon_ring: MeshInstance3D = null
var _beacon_beam: MeshInstance3D = null
var _beacon_light: OmniLight3D = null
var briefcase_root: Node3D = null

# HUD Objective Banner
var hud_layer: CanvasLayer = null
var _hud_title_label: Label = null
var _hud_stage_label: Label = null
var _hud_objective_label: Label = null
var _hud_distance_label: Label = null


func _ready() -> void:
	_build_beacon_visuals()
	_build_briefcase_and_contact()
	_build_hud_banner()
	if auto_start and _stage == STAGE_INACTIVE:
		start_mission()


func setup(
	player: Node3D = null,
	ground_fn: Callable = Callable(),
	anchors: Dictionary = {}
) -> Dictionary:
	player_node = player
	_ground_fn = ground_fn

	if anchors.has("rbz_spawn") and anchors["rbz_spawn"] is Vector3:
		spawn_pos = anchors["rbz_spawn"] as Vector3
	if anchors.has("joina_entrance") and anchors["joina_entrance"] is Vector3:
		joina_entrance_pos = anchors["joina_entrance"] as Vector3
	if anchors.has("joina_concourse") and anchors["joina_concourse"] is Vector3:
		joina_concourse_pos = anchors["joina_concourse"] as Vector3
	if anchors.has("extraction") and anchors["extraction"] is Vector3:
		extraction_pos = anchors["extraction"] as Vector3

	spawn_pos = _grounded(spawn_pos, 0.0)
	joina_entrance_pos = _grounded(joina_entrance_pos, 0.0)
	joina_concourse_pos = _grounded(joina_concourse_pos, 0.25)
	extraction_pos = _grounded(extraction_pos, 0.0)

	if beacon_root == null:
		_build_beacon_visuals()
	if briefcase_root == null:
		_build_briefcase_and_contact()
	if hud_layer == null:
		_build_hud_banner()

	briefcase_root.position = joina_concourse_pos
	start_mission()
	return get_mission_summary()


func start_mission() -> void:
	_briefcase_taken = false
	if is_instance_valid(briefcase_root):
		briefcase_root.visible = true
		briefcase_root.position = joina_concourse_pos
	_set_stage(STAGE_HEAD_TO_JOINA)


func _process(delta: float) -> void:
	_pulse_time += delta

	if is_instance_valid(_beacon_ring) and beacon_root.visible:
		_beacon_ring.rotate_y(delta * 1.4)
		var s: float = 1.0 + 0.08 * sin(_pulse_time * 3.2)
		_beacon_ring.scale = Vector3(s, 1.0, s)

	if is_instance_valid(briefcase_root) and briefcase_root.visible:
		var case_mesh: Node = briefcase_root.get_node_or_null("BriefcaseMesh")
		if case_mesh is Node3D:
			(case_mesh as Node3D).rotate_y(delta * 1.1)
			(case_mesh as Node3D).position.y = 0.85 + 0.08 * sin(_pulse_time * 2.8)

	if _stage >= STAGE_HEAD_TO_JOINA and _stage <= STAGE_EXTRACT_AUS_FIRST_ST:
		if is_instance_valid(player_node):
			evaluate_proximity(player_node.global_position)
		_refresh_hud_distance()


func evaluate_proximity(actor_pos: Vector3) -> bool:
	var flat_actor := Vector2(actor_pos.x, actor_pos.z)
	match _stage:
		STAGE_HEAD_TO_JOINA:
			var target2 := Vector2(joina_entrance_pos.x, joina_entrance_pos.z)
			if flat_actor.distance_to(target2) <= RADIUS_JOINA_ENTRANCE:
				_set_stage(STAGE_ENTER_JOINA_PICKUP)
				return true
		STAGE_ENTER_JOINA_PICKUP:
			var target2 := Vector2(joina_concourse_pos.x, joina_concourse_pos.z)
			if flat_actor.distance_to(target2) <= RADIUS_BRIEFCASE_PICKUP:
				_briefcase_taken = true
				if is_instance_valid(briefcase_root):
					briefcase_root.visible = false
				briefcase_collected.emit()
				_set_stage(STAGE_EXTRACT_AUS_FIRST_ST)
				return true
		STAGE_EXTRACT_AUS_FIRST_ST:
			var target2 := Vector2(extraction_pos.x, extraction_pos.z)
			if flat_actor.distance_to(target2) <= RADIUS_EXTRACTION:
				_set_stage(STAGE_COMPLETE)
				mission_completed.emit(MISSION_ID)
				return true
	return false


func get_current_stage() -> int:
	return _stage


func get_stage_name() -> String:
	match _stage:
		STAGE_HEAD_TO_JOINA:
			return "Stage 1/3 — Samora Machel to Joina City"
		STAGE_ENTER_JOINA_PICKUP:
			return "Stage 2/3 — Joina City Concourse Drop"
		STAGE_EXTRACT_AUS_FIRST_ST:
			return "Stage 3/3 — Africa Unity Square Extraction"
		STAGE_COMPLETE:
			return "COMPLETE"
		_:
			return "Inactive"


func get_objective_text() -> String:
	match _stage:
		STAGE_HEAD_TO_JOINA:
			return "Head from Reserve Bank of Zimbabwe down Samora Machel Ave to Joina City Mall."
		STAGE_ENTER_JOINA_PICKUP:
			return "Enter Joina City concourse through the open doors and collect the briefcase from your contact."
		STAGE_EXTRACT_AUS_FIRST_ST:
			return "Exit Joina City and reach the extraction point at Africa Unity Square / First Street Mall."
		STAGE_COMPLETE:
			return "Mission 01 Complete — Samora Machel Drop secured!"
		_:
			return "Mission standby."


func get_waypoint_position() -> Vector3:
	match _stage:
		STAGE_HEAD_TO_JOINA:
			return joina_entrance_pos
		STAGE_ENTER_JOINA_PICKUP:
			return joina_concourse_pos
		STAGE_EXTRACT_AUS_FIRST_ST:
			return extraction_pos
		_:
			return extraction_pos


func get_distance_to_objective() -> float:
	if _stage == STAGE_COMPLETE or _stage == STAGE_INACTIVE:
		return 0.0
	var ref_pos: Vector3 = player_node.global_position if is_instance_valid(player_node) else spawn_pos
	var wp: Vector3 = get_waypoint_position()
	return Vector2(ref_pos.x, ref_pos.z).distance_to(Vector2(wp.x, wp.z))


func is_completed() -> bool:
	return _stage == STAGE_COMPLETE


func has_hud_banner() -> bool:
	return is_instance_valid(hud_layer) and is_instance_valid(_hud_objective_label)


func get_mission_summary() -> Dictionary:
	return {
		"mission_id": MISSION_ID,
		"title": MISSION_TITLE,
		"stage": _stage,
		"stage_name": get_stage_name(),
		"objective": get_objective_text(),
		"waypoint": get_waypoint_position(),
		"distance_m": get_distance_to_objective(),
		"briefcase_collected": _briefcase_taken,
		"completed": is_completed(),
		"hud_active": has_hud_banner(),
		"beacon_active": is_instance_valid(beacon_root),
	}


func _set_stage(new_stage: int) -> void:
	_stage = new_stage
	var wp: Vector3 = get_waypoint_position()
	if is_instance_valid(beacon_root):
		beacon_root.visible = (_stage >= STAGE_HEAD_TO_JOINA and _stage <= STAGE_EXTRACT_AUS_FIRST_ST)
		beacon_root.position = wp
	_refresh_hud_text()
	_refresh_hud_distance()
	stage_changed.emit(_stage, get_objective_text())


func _build_beacon_visuals() -> void:
	if beacon_root != null and is_instance_valid(beacon_root):
		return
	beacon_root = Node3D.new()
	beacon_root.name = "Mission01Beacon"
	add_child(beacon_root)

	_beacon_ring = MeshInstance3D.new()
	_beacon_ring.name = "BeaconRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.65
	ring_mesh.outer_radius = 2.05
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 12
	_beacon_ring.mesh = ring_mesh
	_beacon_ring.position = Vector3(0.0, 0.25, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.78, 0.18, 0.92)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.75, 0.15)
	ring_mat.emission_energy_multiplier = 2.6
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_ring.material_override = ring_mat
	beacon_root.add_child(_beacon_ring)

	_beacon_beam = MeshInstance3D.new()
	_beacon_beam.name = "BeaconLightBeam"
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.35
	beam_mesh.bottom_radius = 1.45
	beam_mesh.height = 18.0
	beam_mesh.radial_segments = 16
	_beacon_beam.mesh = beam_mesh
	_beacon_beam.position = Vector3(0.0, 9.0, 0.0)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.82, 0.25, 0.18)
	beam_mat.emission_enabled = true
	beam_mat.emission = Color(1.0, 0.80, 0.22)
	beam_mat.emission_energy_multiplier = 1.5
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_beam.material_override = beam_mat
	beacon_root.add_child(_beacon_beam)

	_beacon_light = OmniLight3D.new()
	_beacon_light.name = "BeaconOmniLight"
	_beacon_light.position = Vector3(0.0, 2.2, 0.0)
	_beacon_light.light_color = Color(1.0, 0.82, 0.35)
	_beacon_light.light_energy = 2.2
	_beacon_light.omni_range = 14.0
	beacon_root.add_child(_beacon_light)


func _build_briefcase_and_contact() -> void:
	if briefcase_root != null and is_instance_valid(briefcase_root):
		return
	briefcase_root = Node3D.new()
	briefcase_root.name = "JoinaBriefcaseDrop"
	briefcase_root.position = joina_concourse_pos
	add_child(briefcase_root)

	var case_mi := MeshInstance3D.new()
	case_mi.name = "BriefcaseMesh"
	var box := BoxMesh.new()
	box.size = Vector3(0.56, 0.38, 0.16)
	case_mi.mesh = box
	case_mi.position = Vector3(0.0, 0.85, 0.0)
	var case_mat := StandardMaterial3D.new()
	case_mat.albedo_color = Color(0.14, 0.11, 0.09)
	case_mat.metallic = 0.55
	case_mat.roughness = 0.32
	case_mat.emission_enabled = true
	case_mat.emission = Color(0.95, 0.72, 0.18)
	case_mat.emission_energy_multiplier = 0.65
	case_mi.material_override = case_mat
	briefcase_root.add_child(case_mi)

	var table_mi := MeshInstance3D.new()
	table_mi.name = "DropPedestal"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.48
	cyl.height = 0.72
	table_mi.mesh = cyl
	table_mi.position = Vector3(0.0, 0.36, 0.0)
	var table_mat := StandardMaterial3D.new()
	table_mat.albedo_color = Color(0.24, 0.25, 0.27)
	table_mat.roughness = 0.45
	table_mi.material_override = table_mat
	briefcase_root.add_child(table_mi)

	var contact := Node3D.new()
	contact.name = "Mission01Contact"
	contact.position = Vector3(1.15, 0.0, 0.0)
	var body_mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 1.35
	body_mi.mesh = cap
	body_mi.position = Vector3(0.0, 0.90, 0.0)
	var coat_mat := StandardMaterial3D.new()
	coat_mat.albedo_color = Color(0.16, 0.20, 0.28)
	coat_mat.roughness = 0.72
	body_mi.material_override = coat_mat
	contact.add_child(body_mi)
	briefcase_root.add_child(contact)


func _build_hud_banner() -> void:
	if hud_layer != null and is_instance_valid(hud_layer):
		return
	hud_layer = CanvasLayer.new()
	hud_layer.name = "Mission01HUD"
	hud_layer.layer = 12
	add_child(hud_layer)

	var panel := PanelContainer.new()
	panel.name = "ObjectiveBanner"
	panel.position = Vector2(20.0, 20.0)
	panel.custom_minimum_size = Vector2(460.0, 102.0)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.13, 0.84)
	style.border_color = Color(0.95, 0.74, 0.18, 0.95)
	style.border_width_left = 4
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	hud_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	_hud_title_label = Label.new()
	_hud_title_label.text = MISSION_TITLE
	_hud_title_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.26))
	vbox.add_child(_hud_title_label)

	_hud_stage_label = Label.new()
	_hud_stage_label.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	vbox.add_child(_hud_stage_label)

	_hud_objective_label = Label.new()
	_hud_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_objective_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.97))
	vbox.add_child(_hud_objective_label)

	_hud_distance_label = Label.new()
	_hud_distance_label.add_theme_color_override("font_color", Color(0.68, 0.94, 0.72))
	vbox.add_child(_hud_distance_label)


func _refresh_hud_text() -> void:
	if is_instance_valid(_hud_stage_label):
		_hud_stage_label.text = get_stage_name()
	if is_instance_valid(_hud_objective_label):
		_hud_objective_label.text = get_objective_text()


func _refresh_hud_distance() -> void:
	if not is_instance_valid(_hud_distance_label):
		return
	if _stage == STAGE_COMPLETE:
		_hud_distance_label.text = "Status: Extraction Complete"
	else:
		_hud_distance_label.text = "Waypoint Distance: %d m" % int(round(get_distance_to_objective()))


func _grounded(p: Vector3, y_offset: float) -> Vector3:
	var gy: float = 0.0
	if _ground_fn.is_valid():
		gy = float(_ground_fn.call(p.x, p.z))
	return Vector3(p.x, gy + y_offset, p.z)

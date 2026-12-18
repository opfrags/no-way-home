extends ZimVehicleController
class_name Veh05DieselBowserController
## =============================================================================
## No Way Home — VEH-05 (10,000L Rigid Diesel Bowser) Controller — Mission M12
## -----------------------------------------------------------------------------
## Extends ZimVehicleController (VehicleBody3D, forward = -Z, rear = +Z).
## Adds:
##   1. Resilient PBR GLB mount (assets/models/vehicles/veh05_diesel_bowser_pbr.glb)
##   2. Climbable rear steel ladder Area3D & climb hooks (start/finish/exit)
##   3. Sabotagable top catwalk manhole hatch state machine (LOCKED -> OPEN -> SABOTAGED)
##      emitting Mission M12 sabotage signals and disabling vehicle propulsion.
##   4. Headlights & amber roof hazard beacon toggles.
## =============================================================================

enum HatchState {
	LOCKED,
	OPEN,
	SABOTAGED,
}

signal ladder_climb_started(actor: Node3D)
signal ladder_climb_completed(actor: Node3D)
signal ladder_climb_exited(actor: Node3D)

signal catwalk_hatch_opened(actor: Node3D)
signal catwalk_hatch_sabotaged(actor: Node3D, payload_id: String)
signal m12_diesel_bowser_sabotaged(bowser: Node3D, actor: Node3D, payload_id: String)

const VEHICLE_ID: String = "VEH-05"
const MISSION_ID: String = "M12"
const TANK_CAPACITY_LITRES: int = 10000
const UN_HAZMAT_CODE: String = "UN 1202"
const DEFAULT_GLB_PATH: String = "res://assets/models/vehicles/veh05_diesel_bowser_pbr.glb"

@export var vehicle_display_name: String = "10,000L Diesel Bowser (VEH-05)"
@export var glb_model_path: String = DEFAULT_GLB_PATH
@export var auto_mount_pbr_glb: bool = true
@export var headlights_enabled: bool = false
@export var hazard_beacon_enabled: bool = true
@export var beacon_pulse_hz: float = 1.8

var hatch_state: HatchState = HatchState.LOCKED
var diesel_contaminated: bool = false
var sabotage_payload_id: String = ""
var engine_disabled: bool = false

var actors_in_ladder_zone: Array[Node3D] = []
var actors_in_hatch_zone: Array[Node3D] = []
var active_climber: Node3D = null
var actors_on_catwalk: Array[Node3D] = []

var _rear_ladder_area: Area3D = null
var _top_hatch_area: Area3D = null
var _ladder_bottom_marker: Marker3D = null
var _catwalk_top_marker: Marker3D = null
var _sabotage_hatch_socket: Marker3D = null
var _visual_mount: Node3D = null
var _headlight_left: Light3D = null
var _headlight_right: Light3D = null
var _roof_beacon_light: Light3D = null
var _beacon_phase: float = 0.0
var _base_engine_power: float = 4200.0


func _ready() -> void:
	super._ready()
	_base_engine_power = engine_power
	_cache_nodes()
	_connect_areas()
	if auto_mount_pbr_glb:
		ensure_pbr_model_mounted()
	set_headlights_enabled(headlights_enabled)
	set_hazard_beacon_enabled(hazard_beacon_enabled)


func _cache_nodes() -> void:
	_rear_ladder_area = get_node_or_null("RearLadderClimbArea") as Area3D
	_top_hatch_area = get_node_or_null("TopCatwalkHatchArea") as Area3D
	_ladder_bottom_marker = get_node_or_null("LadderBottomMarker") as Marker3D
	_catwalk_top_marker = get_node_or_null("CatwalkTopMarker") as Marker3D
	_sabotage_hatch_socket = get_node_or_null("M12_SabotageHatchSocket") as Marker3D
	_visual_mount = get_node_or_null("VisualMount") as Node3D
	_headlight_left = get_node_or_null("HeadlightLeft") as Light3D
	_headlight_right = get_node_or_null("HeadlightRight") as Light3D
	_roof_beacon_light = get_node_or_null("RoofAmberBeacon") as Light3D


func _connect_areas() -> void:
	if _rear_ladder_area:
		if not _rear_ladder_area.body_entered.is_connected(_on_ladder_body_entered):
			_rear_ladder_area.body_entered.connect(_on_ladder_body_entered)
		if not _rear_ladder_area.body_exited.is_connected(_on_ladder_body_exited):
			_rear_ladder_area.body_exited.connect(_on_ladder_body_exited)
	if _top_hatch_area:
		if not _top_hatch_area.body_entered.is_connected(_on_hatch_body_entered):
			_top_hatch_area.body_entered.connect(_on_hatch_body_entered)
		if not _top_hatch_area.body_exited.is_connected(_on_hatch_body_exited):
			_top_hatch_area.body_exited.connect(_on_hatch_body_exited)


func _physics_process(delta: float) -> void:
	if engine_disabled or hatch_state == HatchState.SABOTAGED:
		engine_force = 0.0
		brake = brake_power
		return
	super._physics_process(delta)


func _process(delta: float) -> void:
	if _roof_beacon_light and hazard_beacon_enabled:
		_beacon_phase += delta * beacon_pulse_hz * TAU
		var pulse := 0.35 + 0.65 * (0.5 + 0.5 * sin(_beacon_phase))
		_roof_beacon_light.light_energy = 2.6 * pulse


## Resiliently mount the PBR GLB if not already instanced under VisualMount.
func ensure_pbr_model_mounted() -> bool:
	if _visual_mount == null:
		return false
	if _visual_mount.get_child_count() > 0:
		return true
	if glb_model_path.is_empty():
		return false
	if ResourceLoader.exists(glb_model_path):
		var packed := load(glb_model_path) as PackedScene
		if packed:
			var inst := packed.instantiate()
			inst.name = "BowserPBRModel"
			_visual_mount.add_child(inst)
			return true
	# Runtime fallback via GLTFDocument if unimported in headless runs
	var abs_path := ProjectSettings.globalize_path(glb_model_path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(abs_path, state) == OK:
			var scene := doc.generate_scene(state)
			if scene:
				scene.name = "BowserPBRModel"
				_visual_mount.add_child(scene)
				return true
	return false


# -----------------------------------------------------------------------------
# Climbable Rear Ladder Hooks (Mission M12 Ingress)
# -----------------------------------------------------------------------------

func _on_ladder_body_entered(body: Node3D) -> void:
	if body != null and not actors_in_ladder_zone.has(body):
		actors_in_ladder_zone.append(body)


func _on_ladder_body_exited(body: Node3D) -> void:
	if body != null:
		actors_in_ladder_zone.erase(body)


func can_start_ladder_climb(actor: Node3D, ignore_proximity: bool = false) -> bool:
	if actor == null:
		return false
	if active_climber != null and active_climber != actor:
		return false
	if ignore_proximity:
		return true
	return actors_in_ladder_zone.has(actor) or _is_near_marker(actor, _ladder_bottom_marker, 2.5)


func start_ladder_climb(actor: Node3D, ignore_proximity: bool = false) -> bool:
	if not can_start_ladder_climb(actor, ignore_proximity):
		return false
	active_climber = actor
	ladder_climb_started.emit(actor)
	return true


func finish_ladder_climb(actor: Node3D) -> Vector3:
	var target_pos := get_catwalk_top_position()
	if actor != null:
		if active_climber == actor:
			active_climber = null
		if not actors_on_catwalk.has(actor):
			actors_on_catwalk.append(actor)
		if actor.is_inside_tree():
			actor.global_position = target_pos
		else:
			actor.position = target_pos
		ladder_climb_completed.emit(actor)
	return target_pos


func exit_ladder_climb(actor: Node3D) -> Vector3:
	var target_pos := get_ladder_bottom_position()
	if actor != null:
		if active_climber == actor:
			active_climber = null
		actors_on_catwalk.erase(actor)
		if actor.is_inside_tree():
			actor.global_position = target_pos
		else:
			actor.position = target_pos
		ladder_climb_exited.emit(actor)
	return target_pos


func is_actor_on_catwalk(actor: Node3D) -> bool:
	return actor != null and actors_on_catwalk.has(actor)


func get_ladder_bottom_position() -> Vector3:
	if _ladder_bottom_marker:
		return _ladder_bottom_marker.global_position if _ladder_bottom_marker.is_inside_tree() else _ladder_bottom_marker.position
	return Vector3(0.50, 0.15, 4.10)


func get_catwalk_top_position() -> Vector3:
	if _catwalk_top_marker:
		return _catwalk_top_marker.global_position if _catwalk_top_marker.is_inside_tree() else _catwalk_top_marker.position
	return Vector3(0.15, 2.52, 2.60)


func get_sabotage_hatch_position() -> Vector3:
	if _sabotage_hatch_socket:
		return _sabotage_hatch_socket.global_position if _sabotage_hatch_socket.is_inside_tree() else _sabotage_hatch_socket.position
	return Vector3(0.0, 2.66, 1.65)


# -----------------------------------------------------------------------------
# Top Catwalk Sabotagable Manhole Hatch State Machine (Mission M12 Objective)
# -----------------------------------------------------------------------------

func _on_hatch_body_entered(body: Node3D) -> void:
	if body != null and not actors_in_hatch_zone.has(body):
		actors_in_hatch_zone.append(body)


func _on_hatch_body_exited(body: Node3D) -> void:
	if body != null:
		actors_in_hatch_zone.erase(body)


func can_interact_with_hatch(actor: Node3D, ignore_proximity: bool = false) -> bool:
	if actor == null or hatch_state == HatchState.SABOTAGED:
		return false
	if ignore_proximity:
		return true
	return actors_in_hatch_zone.has(actor) or actors_on_catwalk.has(actor) or _is_near_marker(actor, _sabotage_hatch_socket, 2.2)


func open_catwalk_hatch(actor: Node3D, ignore_proximity: bool = false) -> bool:
	if hatch_state != HatchState.LOCKED:
		return false
	if not can_interact_with_hatch(actor, ignore_proximity):
		return false
	hatch_state = HatchState.OPEN
	catwalk_hatch_opened.emit(actor)
	return true


func sabotage_catwalk_hatch(actor: Node3D, payload_id: String = "m12_diesel_contaminant", ignore_proximity: bool = false) -> bool:
	if hatch_state == HatchState.SABOTAGED:
		return false
	if not can_interact_with_hatch(actor, ignore_proximity):
		return false
	# Auto-open hatch if player triggers sabotage directly from LOCKED
	if hatch_state == HatchState.LOCKED:
		hatch_state = HatchState.OPEN
		catwalk_hatch_opened.emit(actor)

	hatch_state = HatchState.SABOTAGED
	diesel_contaminated = true
	sabotage_payload_id = payload_id
	engine_disabled = true
	is_occupied = false
	engine_power = 0.0
	set_hazard_beacon_enabled(true)

	catwalk_hatch_sabotaged.emit(actor, payload_id)
	m12_diesel_bowser_sabotaged.emit(self, actor, payload_id)
	return true


func reset_bowser_state() -> void:
	hatch_state = HatchState.LOCKED
	diesel_contaminated = false
	sabotage_payload_id = ""
	engine_disabled = false
	engine_power = _base_engine_power
	active_climber = null
	actors_on_catwalk.clear()


# -----------------------------------------------------------------------------
# Lighting & Diagnostics
# -----------------------------------------------------------------------------

func set_headlights_enabled(enabled: bool) -> void:
	headlights_enabled = enabled
	if _headlight_left:
		_headlight_left.visible = enabled
	if _headlight_right:
		_headlight_right.visible = enabled


func set_hazard_beacon_enabled(enabled: bool) -> void:
	hazard_beacon_enabled = enabled
	if _roof_beacon_light:
		_roof_beacon_light.visible = enabled


func get_hatch_state_name() -> String:
	match hatch_state:
		HatchState.LOCKED:
			return "LOCKED"
		HatchState.OPEN:
			return "OPEN"
		HatchState.SABOTAGED:
			return "SABOTAGED"
		_:
			return "UNKNOWN"


func _is_near_marker(actor: Node3D, marker: Marker3D, max_dist: float) -> bool:
	if actor == null or marker == null:
		return false
	var a_pos := actor.global_position if actor.is_inside_tree() else actor.position
	var m_pos := marker.global_position if marker.is_inside_tree() else marker.position
	return a_pos.distance_to(m_pos) <= max_dist

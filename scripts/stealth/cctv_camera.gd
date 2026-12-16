extends Node3D
class_name CCTVCamera
## =============================================================================
## No Way Home — CCTVCamera (SYS-12)
## Sweeping security camera for RBZ Tower, Eastgate, and Borrowdale compounds
## with 3D detection cone, line-of-sight check, alert signal, and disable/hack.
## =============================================================================

enum CompoundPreset {
	RBZ_TOWER,
	EASTGATE,
	BORROWDALE,
	CUSTOM,
}

enum CameraState {
	PATROLLING,
	SUSPICIOUS,
	ALERTED,
	DISABLED,
	HACKED,
}

signal target_spotted(camera: CCTVCamera, target: Node3D)
signal alert_triggered(camera: CCTVCamera, target: Node3D, location: Vector3, severity: int)
signal alert_cleared(camera: CCTVCamera)
signal camera_disabled(camera: CCTVCamera, duration: float)
signal camera_hacked(camera: CCTVCamera, hacker: Node, duration: float)
signal camera_restored(camera: CCTVCamera)
signal detection_progress_changed(progress: float)

@export_group("Compound Configuration")
@export var compound_preset: CompoundPreset = CompoundPreset.RBZ_TOWER
@export var compound_label: String = "RBZ Tower"
@export var alert_severity: int = 2

@export_group("Sweep Motion")
@export var pivot_node_path: NodePath = NodePath("")
@export var sweep_angle_degrees: float = 90.0
@export var sweep_speed_deg_per_sec: float = 28.0
@export var pause_at_ends_sec: float = 1.2
@export var pitch_tilt_degrees: float = -22.0

@export_group("Detection Cone")
@export var detection_range: float = 18.0
@export var cone_half_angle_degrees: float = 27.5
@export var detection_rate: float = 0.55
@export var decay_rate: float = 0.35
@export var low_light_sensitivity: float = 0.35
@export var target_group: StringName = &"player"
@export_flags_3d_physics var los_collision_mask: int = 1
@export var target_height_offset: float = 1.2

var state: CameraState = CameraState.PATROLLING
var detection_progress: float = 0.0
var is_feed_looped: bool = false
var current_target: Node3D = null

var _pivot: Node3D = null
var _base_yaw_rad: float = 0.0
var _sweep_offset_deg: float = 0.0
var _sweep_direction: float = 1.0
var _pause_timer: float = 0.0
var _offline_timer: float = 0.0
var _active_meter: StealthMeter = null


func _ready() -> void:
	_apply_compound_preset()
	_pivot = _resolve_pivot()
	_base_yaw_rad = _pivot.rotation.y
	_pivot.rotation.x = deg_to_rad(pitch_tilt_degrees)


func _physics_process(delta: float) -> void:
	if state == CameraState.DISABLED or state == CameraState.HACKED:
		if _offline_timer > 0.0:
			_offline_timer -= delta
			if _offline_timer <= 0.0:
				restore()
		return

	var seen_target := _scan_for_target()
	if seen_target != null:
		_handle_target_seen(seen_target, delta)
	else:
		_handle_no_target(delta)
		_update_sweep(delta)


func disable(duration: float = -1.0) -> void:
	if state == CameraState.DISABLED:
		if duration > 0.0:
			_offline_timer = maxf(_offline_timer, duration)
		return
	_release_target_observation()
	state = CameraState.DISABLED
	is_feed_looped = false
	_offline_timer = duration if duration > 0.0 else -1.0
	_set_detection_progress(0.0)
	camera_disabled.emit(self, duration)


func hack(hacker: Node = null, duration: float = 30.0, loop_feed: bool = true) -> void:
	_release_target_observation()
	state = CameraState.HACKED
	is_feed_looped = loop_feed
	_offline_timer = duration if duration > 0.0 else -1.0
	_set_detection_progress(0.0)
	camera_hacked.emit(self, hacker, duration)


func restore() -> void:
	if state != CameraState.DISABLED and state != CameraState.HACKED:
		return
	state = CameraState.PATROLLING
	is_feed_looped = false
	_offline_timer = 0.0
	_set_detection_progress(0.0)
	camera_restored.emit(self)


func is_operational() -> bool:
	return state != CameraState.DISABLED and state != CameraState.HACKED


func is_point_in_cone(world_point: Vector3) -> bool:
	var origin := _pivot.global_position if _pivot != null else global_position
	var to_point := world_point - origin
	var dist := to_point.length()
	if dist <= 0.001 or dist > detection_range:
		return false
	var forward := -(_pivot.global_transform.basis.z if _pivot != null else global_transform.basis.z).normalized()
	var cos_angle := forward.dot(to_point / dist)
	return cos_angle >= cos(deg_to_rad(cone_half_angle_degrees))


func _apply_compound_preset() -> void:
	match compound_preset:
		CompoundPreset.RBZ_TOWER:
			compound_label = "RBZ Tower"
			detection_range = 22.0
			cone_half_angle_degrees = 26.0
			sweep_angle_degrees = 95.0
			sweep_speed_deg_per_sec = 32.0
			detection_rate = 0.70
			low_light_sensitivity = 0.55
			alert_severity = 3
		CompoundPreset.EASTGATE:
			compound_label = "Eastgate"
			detection_range = 16.0
			cone_half_angle_degrees = 32.0
			sweep_angle_degrees = 110.0
			sweep_speed_deg_per_sec = 24.0
			detection_rate = 0.50
			low_light_sensitivity = 0.30
			alert_severity = 1
		CompoundPreset.BORROWDALE:
			compound_label = "Borrowdale Compound"
			detection_range = 20.0
			cone_half_angle_degrees = 28.0
			sweep_angle_degrees = 85.0
			sweep_speed_deg_per_sec = 26.0
			detection_rate = 0.60
			low_light_sensitivity = 0.65
			alert_severity = 2
		CompoundPreset.CUSTOM:
			pass


func _resolve_pivot() -> Node3D:
	if not pivot_node_path.is_empty():
		var node := get_node_or_null(pivot_node_path)
		if node is Node3D:
			return node as Node3D
	var child_pivot := get_node_or_null("Pivot")
	if child_pivot is Node3D:
		return child_pivot as Node3D
	return self


func _update_sweep(delta: float) -> void:
	if sweep_angle_degrees <= 0.0 or sweep_speed_deg_per_sec <= 0.0:
		return
	if _pause_timer > 0.0:
		_pause_timer -= delta
		return

	var half_sweep := sweep_angle_degrees * 0.5
	_sweep_offset_deg += _sweep_direction * sweep_speed_deg_per_sec * delta
	if _sweep_offset_deg >= half_sweep:
		_sweep_offset_deg = half_sweep
		_sweep_direction = -1.0
		_pause_timer = pause_at_ends_sec
	elif _sweep_offset_deg <= -half_sweep:
		_sweep_offset_deg = -half_sweep
		_sweep_direction = 1.0
		_pause_timer = pause_at_ends_sec

	_pivot.rotation.y = _base_yaw_rad + deg_to_rad(_sweep_offset_deg)


func _scan_for_target() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null

	var candidates := tree.get_nodes_in_group(target_group)
	var closest: Node3D = null
	var closest_dist_sq := INF
	var origin := _pivot.global_position

	for candidate in candidates:
		if not (candidate is Node3D):
			continue
		var target := candidate as Node3D
		var target_pos := target.global_position + Vector3(0.0, target_height_offset, 0.0)
		if not is_point_in_cone(target_pos):
			continue
		if not _has_line_of_sight(origin, target_pos, target):
			continue
		var dist_sq := origin.distance_squared_to(target_pos)
		if dist_sq < closest_dist_sq:
			closest_dist_sq = dist_sq
			closest = target

	return closest


func _has_line_of_sight(origin: Vector3, target_pos: Vector3, target: Node3D) -> bool:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return true

	var query := PhysicsRayQueryParameters3D.create(origin, target_pos, los_collision_mask)
	query.collide_with_areas = false
	var result := world.direct_space_state.intersect_ray(query)
	if result.is_empty():
		return true

	var collider: Object = result.get("collider")
	if collider == target:
		return true
	if collider is Node and target.is_ancestor_of(collider as Node):
		return true
	return false


func _handle_target_seen(target: Node3D, delta: float) -> void:
	if current_target != target:
		_release_target_observation()
		current_target = target
		_active_meter = _find_stealth_meter(target)
		if _active_meter != null:
			_active_meter.register_observer(self)
		target_spotted.emit(self, target)

	var dist := _pivot.global_position.distance_to(target.global_position)
	var distance_factor := clampf(1.25 - (dist / maxf(1.0, detection_range)) * 0.5, 0.5, 1.25)

	var exposure_factor := 1.0
	if _active_meter != null and is_instance_valid(_active_meter):
		exposure_factor = maxf(low_light_sensitivity, _active_meter.visibility)
		_active_meter.register_detection(detection_rate * distance_factor * delta, self, true)

	var gain := detection_rate * distance_factor * exposure_factor * delta
	_set_detection_progress(detection_progress + gain)

	if detection_progress >= 1.0:
		if state != CameraState.ALERTED:
			state = CameraState.ALERTED
			alert_triggered.emit(self, target, target.global_position, alert_severity)
			if _active_meter != null and is_instance_valid(_active_meter):
				_active_meter.force_compromised(self, alert_severity)
	elif state == CameraState.PATROLLING:
		state = CameraState.SUSPICIOUS


func _handle_no_target(delta: float) -> void:
	if current_target != null:
		_release_target_observation()

	if detection_progress > 0.0:
		_set_detection_progress(detection_progress - decay_rate * delta)

	if detection_progress <= 0.0 and state != CameraState.PATROLLING:
		var was_alerted := state == CameraState.ALERTED
		state = CameraState.PATROLLING
		if was_alerted:
			alert_cleared.emit(self)


func _release_target_observation() -> void:
	if _active_meter != null and is_instance_valid(_active_meter):
		_active_meter.clear_observer(self)
	_active_meter = null
	current_target = null


func _set_detection_progress(value: float) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	if not is_equal_approx(clamped, detection_progress):
		detection_progress = clamped
		detection_progress_changed.emit(detection_progress)


func _find_stealth_meter(target: Node) -> StealthMeter:
	if target is StealthMeter:
		return target as StealthMeter
	for child in target.get_children():
		if child is StealthMeter:
			return child as StealthMeter
	return null

class_name Veh04DriftBurnoutController
extends ZimVehicleController
## =============================================================================
## No Way Home — VEH-04 Ex-Jap & Burnout Pack Controller
## (Toyota Mark X / Crown Athlete, Toyota Altezza / Lexus, BMW E30 "Gusheshe")
## -----------------------------------------------------------------------------
## Extends ZimVehicleController with:
##   1. Runtime variant switching across the 3 named GLB root nodes
##      (Toyota_MarkX_Drift, Toyota_Altezza_Drift, BMW_E30_Gusheshe)
##      using data/vehicles/veh04_burnout_pack.json
##   2. Drift slip-angle physics & Donnybrook stationary/donut burnout control
##   3. Volumetric rear tire-smoke GPUParticles3D hooks driven by slip & tire temp
## =============================================================================

enum DriftState {
	GRIP,
	INITIATING,
	DRIFTING,
	BURNOUT_SPIN,
}

signal variant_changed(variant_id: String, display_name: String)
signal drift_state_changed(new_state: int, state_name: String, slip_angle_deg: float)
signal tire_smoke_intensity_changed(intensity: float, tire_temp_norm: float)
signal burnout_score_tick(delta_points: float, total_points: float)

const PACK_ID: String = "VEH-04"
const DEFAULT_DATA_PATH: String = "res://data/vehicles/veh04_burnout_pack.json"

const VARIANT_NODE_MAP: Dictionary = {
	"mark_x": "Toyota_MarkX_Drift",
	"altezza": "Toyota_Altezza_Drift",
	"e30_gusheshe": "BMW_E30_Gusheshe",
}

@export var data_json_path: String = DEFAULT_DATA_PATH
@export_enum("mark_x", "altezza", "e30_gusheshe") var active_variant: String = "e30_gusheshe"
@export var visual_root_path: NodePath = NodePath("VisualModel")
@export var front_left_wheel_path: NodePath = NodePath("WheelFL")
@export var front_right_wheel_path: NodePath = NodePath("WheelFR")
@export var smoke_left_path: NodePath = NodePath("SmokeEmitter_RL")
@export var smoke_right_path: NodePath = NodePath("SmokeEmitter_RR")

## Drift & burnout tuning parameters (overridden per-variant from JSON)
@export var drift_rear_friction: float = 1.05
@export var burnout_rear_friction: float = 0.55
@export var drift_min_slip_deg: float = 12.0
@export var drift_max_slip_deg: float = 52.0
@export var countersteer_assist: float = 0.35
@export var smoke_slip_threshold: float = 0.28
@export var tire_heat_rate: float = 0.42
@export var tire_cool_rate: float = 0.18

var pack_data: Dictionary = {}
var variant_display_name: String = "BMW E30 325iS Gusheshe"
var drift_state: int = DriftState.GRIP
var current_slip_angle_deg: float = 0.0
var smoke_intensity: float = 0.0
var tire_temp_norm: float = 0.0
var drift_score_total: float = 0.0
var burnout_active: bool = false

var _visual_root: Node3D = null
var _front_left_wheel: VehicleWheel3D = null
var _front_right_wheel: VehicleWheel3D = null
var _smoke_left: GPUParticles3D = null
var _smoke_right: GPUParticles3D = null


func _ready() -> void:
	super._ready()
	add_to_group(&"veh04_burnout_vehicle")
	add_to_group(&"donnybrook_burnout_eligible")

	_visual_root = get_node_or_null(visual_root_path) as Node3D
	_front_left_wheel = get_node_or_null(front_left_wheel_path) as VehicleWheel3D
	_front_right_wheel = get_node_or_null(front_right_wheel_path) as VehicleWheel3D
	_smoke_left = get_node_or_null(smoke_left_path) as GPUParticles3D
	_smoke_right = get_node_or_null(smoke_right_path) as GPUParticles3D

	_load_pack_data()
	set_variant(active_variant)
	_apply_tire_smoke(0.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_occupied:
		_update_drift_telemetry(delta, 0.0, 0.0, false)
		return

	var left_act := (active_driver_prefix + "left") if active_driver_prefix != "" else "ui_left"
	var right_act := (active_driver_prefix + "right") if active_driver_prefix != "" else "ui_right"
	var up_act := (active_driver_prefix + "up") if active_driver_prefix != "" else "ui_up"
	var down_act := (active_driver_prefix + "down") if active_driver_prefix != "" else "ui_down"
	var hb_act := (active_driver_prefix + "handbrake") if active_driver_prefix != "" else "ui_accept"

	var steer_input := Input.get_axis(right_act, left_act)
	var accel_input := Input.get_axis(down_act, up_act)
	var handbrake := Input.is_action_pressed(hb_act)

	# Burnout / spinning mode: throttle + handbrake engages locked rear spin
	if handbrake and accel_input > 0.25:
		burnout_active = true
		engine_force = -accel_input * engine_power * 1.25
		brake = brake_power * 0.35
		_set_rear_friction(burnout_rear_friction)
	else:
		burnout_active = false

	_update_drift_telemetry(delta, accel_input, steer_input, handbrake)


func set_variant(variant_id: String) -> bool:
	if not VARIANT_NODE_MAP.has(variant_id):
		return false
	active_variant = variant_id

	# Toggle visibility of the 3 named GLB root nodes
	if _visual_root != null:
		for vid in VARIANT_NODE_MAP.keys():
			var node_name: String = VARIANT_NODE_MAP[vid]
			var vnode := _find_child_by_name(_visual_root, node_name)
			if vnode is Node3D:
				(vnode as Node3D).visible = (vid == variant_id)

	# Apply real-world physics & wheelbase parameters from JSON
	var variants: Dictionary = pack_data.get("variants", {})
	if variants.has(variant_id):
		var vcfg: Dictionary = variants[variant_id]
		variant_display_name = str(vcfg.get("display_name", variant_id))
		mass = float(vcfg.get("curb_mass_kg", mass))
		var phys: Dictionary = vcfg.get("drift_physics", {})
		engine_power = float(phys.get("engine_power", engine_power))
		max_steer = float(phys.get("max_steer_rad", max_steer))
		normal_rear_friction = float(phys.get("normal_rear_friction", normal_rear_friction))
		drift_rear_friction = float(phys.get("drift_rear_friction", drift_rear_friction))
		burnout_rear_friction = float(phys.get("burnout_rear_friction", burnout_rear_friction))
		handbrake_friction = float(phys.get("handbrake_friction", handbrake_friction))
		countersteer_assist = float(phys.get("countersteer_assist", countersteer_assist))

		var dims: Dictionary = vcfg.get("dimensions_m", {})
		var half_wb := float(dims.get("wheelbase", 2.65)) * 0.5
		var half_tr := float(dims.get("track", 1.50)) * 0.5
		var wheel_r := float(dims.get("tire_radius", 0.31))
		_reposition_wheels(half_wb, half_tr, wheel_r)

	variant_changed.emit(active_variant, variant_display_name)
	return true


func get_available_variants() -> PackedStringArray:
	return PackedStringArray(["mark_x", "altezza", "e30_gusheshe"])


func compute_slip_angle_deg(vel: Vector3, forward_dir: Vector3, right_dir: Vector3) -> float:
	var horiz := Vector3(vel.x, 0.0, vel.z)
	if horiz.length() < 1.2:
		return 0.0
	var fwd_speed := horiz.dot(forward_dir)
	var lat_speed := horiz.dot(right_dir)
	return rad_to_deg(atan2(absf(lat_speed), maxf(absf(fwd_speed), 0.5)))


func get_drift_state_name() -> String:
	match drift_state:
		DriftState.GRIP:
			return "GRIP"
		DriftState.INITIATING:
			return "INITIATING"
		DriftState.DRIFTING:
			return "DRIFTING"
		DriftState.BURNOUT_SPIN:
			return "BURNOUT_SPIN"
	return "UNKNOWN"


func trigger_test_burnout(intensity: float = 0.85, duration_delta: float = 0.5) -> void:
	burnout_active = intensity > 0.1
	tire_temp_norm = clampf(tire_temp_norm + intensity * tire_heat_rate * duration_delta, 0.0, 1.0)
	_set_drift_state(DriftState.BURNOUT_SPIN if burnout_active else DriftState.GRIP)
	_apply_tire_smoke(clampf(intensity, 0.0, 1.0))


func _update_drift_telemetry(delta: float, accel_input: float, steer_input: float, handbrake: bool) -> void:
	var forward_dir := -global_transform.basis.z.normalized()
	var right_dir := global_transform.basis.x.normalized()
	current_slip_angle_deg = compute_slip_angle_deg(linear_velocity, forward_dir, right_dir)
	var speed_mps := linear_velocity.length()

	var target_state := DriftState.GRIP
	var raw_smoke := 0.0

	if burnout_active:
		target_state = DriftState.BURNOUT_SPIN
		raw_smoke = clampf(0.65 + absf(accel_input) * 0.35, 0.0, 1.0)
	elif current_slip_angle_deg >= drift_min_slip_deg and speed_mps >= 4.5:
		target_state = DriftState.DRIFTING
		_set_rear_friction(drift_rear_friction)
		# Subtle counter-steer stability assist so Donnybrook drifts feel controllable
		var lat_sign := signf(linear_velocity.dot(right_dir))
		steering = clampf(steering + lat_sign * countersteer_assist * delta, -max_steer, max_steer)
		raw_smoke = clampf((current_slip_angle_deg - drift_min_slip_deg) / maxf(drift_max_slip_deg - drift_min_slip_deg, 1.0), 0.25, 1.0)
	elif handbrake and speed_mps >= 3.0:
		target_state = DriftState.INITIATING
		raw_smoke = 0.35

	if raw_smoke >= smoke_slip_threshold:
		tire_temp_norm = minf(1.0, tire_temp_norm + tire_heat_rate * raw_smoke * delta)
	else:
		tire_temp_norm = maxf(0.0, tire_temp_norm - tire_cool_rate * delta)

	if target_state == DriftState.DRIFTING or target_state == DriftState.BURNOUT_SPIN:
		var pts := (raw_smoke * 120.0 + current_slip_angle_deg * 2.5) * delta
		drift_score_total += pts
		burnout_score_tick.emit(pts, drift_score_total)

	_set_drift_state(target_state)
	var final_smoke := raw_smoke * (0.45 + 0.55 * tire_temp_norm) if raw_smoke >= smoke_slip_threshold else 0.0
	_apply_tire_smoke(final_smoke)


func _set_drift_state(new_state: int) -> void:
	if drift_state == new_state:
		return
	drift_state = new_state
	drift_state_changed.emit(drift_state, get_drift_state_name(), current_slip_angle_deg)


func _apply_tire_smoke(intensity: float) -> void:
	smoke_intensity = clampf(intensity, 0.0, 1.0)
	var should_emit := smoke_intensity > 0.05
	for emitter in [_smoke_left, _smoke_right]:
		if is_instance_valid(emitter):
			emitter.emitting = should_emit
			emitter.amount_ratio = clampf(smoke_intensity, 0.1, 1.0)
	tire_smoke_intensity_changed.emit(smoke_intensity, tire_temp_norm)


func _reposition_wheels(half_wb: float, half_tr: float, wheel_r: float) -> void:
	# Project forward = -Z, Right = +X
	var wheel_map := [
		[_front_left_wheel, Vector3(-half_tr, wheel_r, -half_wb)],
		[_front_right_wheel, Vector3(half_tr, wheel_r, -half_wb)],
		[rear_left_wheel, Vector3(-half_tr, wheel_r, half_wb)],
		[rear_right_wheel, Vector3(half_tr, wheel_r, half_wb)],
	]
	for entry in wheel_map:
		var w: VehicleWheel3D = entry[0]
		if is_instance_valid(w):
			w.position = entry[1]
			w.wheel_radius = wheel_r


func _load_pack_data() -> void:
	var abs_path := ProjectSettings.globalize_path(data_json_path)
	if not FileAccess.file_exists(abs_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(abs_path))
	if parsed is Dictionary:
		pack_data = parsed


func _find_child_by_name(node: Node, target_name: String) -> Node:
	if node.name == target_name:
		return node
	for child in node.get_children():
		var found := _find_child_by_name(child, target_name)
		if found != null:
			return found
	return null

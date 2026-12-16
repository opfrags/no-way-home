extends Node
class_name HarareWeatherManager
## =============================================================================
## No Way Home — HarareWeatherManager (SYS-11)
## Dynamic Harare Highveld weather controller (1,480m elevation) managing
## weather state transitions, summer thunderstorm lightning flash timers,
## wet-road friction multipliers for HarareVehicle, and visibility fog hooks.
## =============================================================================

enum WeatherState {
	CLEAR_HIGHVELD,
	OVERCAST,
	SUMMER_THUNDERSTORM,
	DRY_HAZE,
}

signal weather_changed(new_state: WeatherState, previous_state: WeatherState)
signal lightning_flashed(intensity: float)
signal road_friction_changed(friction_multiplier: float)
signal visibility_fog_updated(fog_density: float, fog_color: Color, aerial_perspective: float)

const STATE_CONFIG: Dictionary = {
	WeatherState.CLEAR_HIGHVELD: {
		"name": "Clear Highveld",
		"friction_multiplier": 1.0,
		"fog_density": 0.0004,
		"fog_color": Color(0.76, 0.85, 0.96, 1.0),
		"aerial_perspective": 0.25,
		"rain_emitting": false,
		"rain_ratio": 0.0,
	},
	WeatherState.OVERCAST: {
		"name": "Overcast",
		"friction_multiplier": 0.94,
		"fog_density": 0.0022,
		"fog_color": Color(0.60, 0.64, 0.70, 1.0),
		"aerial_perspective": 0.45,
		"rain_emitting": false,
		"rain_ratio": 0.0,
	},
	WeatherState.SUMMER_THUNDERSTORM: {
		"name": "Summer Thunderstorm",
		"friction_multiplier": 0.58,
		"fog_density": 0.0085,
		"fog_color": Color(0.32, 0.37, 0.45, 1.0),
		"aerial_perspective": 0.75,
		"rain_emitting": true,
		"rain_ratio": 1.0,
	},
	WeatherState.DRY_HAZE: {
		"name": "Dry Haze",
		"friction_multiplier": 0.92,
		"fog_density": 0.0048,
		"fog_color": Color(0.82, 0.72, 0.56, 1.0),
		"aerial_perspective": 0.65,
		"rain_emitting": false,
		"rain_ratio": 0.0,
	},
}

@export var initial_weather: WeatherState = WeatherState.CLEAR_HIGHVELD
@export var transition_speed: float = 0.65
@export var auto_cycle_enabled: bool = false
@export var state_duration_seconds: float = 240.0

@export_group("Scene Hooks")
@export var world_environment: WorldEnvironment = null
@export var rain_particles: GPUParticles3D = null
@export var lightning_light: DirectionalLight3D = null

@export_group("Lightning")
@export var lightning_min_interval: float = 6.0
@export var lightning_max_interval: float = 18.0
@export var lightning_flash_duration: float = 0.35
@export var lightning_peak_intensity: float = 3.5

var current_weather: WeatherState = WeatherState.CLEAR_HIGHVELD
var current_road_friction_multiplier: float = 1.0
var current_fog_density: float = 0.0004
var current_fog_color: Color = Color(0.76, 0.85, 0.96, 1.0)
var current_aerial_perspective: float = 0.25

var _target_friction: float = 1.0
var _target_fog_density: float = 0.0004
var _target_fog_color: Color = Color(0.76, 0.85, 0.96, 1.0)
var _target_aerial_perspective: float = 0.25

var _cycle_timer: float = 0.0
var _lightning_cooldown: float = 0.0
var _lightning_flash_remaining: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	set_weather(initial_weather, true)
	_schedule_next_lightning()


func _process(delta: float) -> void:
	if auto_cycle_enabled:
		_cycle_timer += delta
		if _cycle_timer >= state_duration_seconds:
			_cycle_timer = 0.0
			var next_index: int = (int(current_weather) + 1) % WeatherState.size()
			set_weather(next_index as WeatherState)

	_update_transitions(delta)
	_update_lightning(delta)


func set_weather(new_state: WeatherState, immediate: bool = false) -> void:
	var previous_state: WeatherState = current_weather
	current_weather = new_state

	var cfg: Dictionary = STATE_CONFIG.get(new_state, STATE_CONFIG[WeatherState.CLEAR_HIGHVELD])
	_target_friction = float(cfg["friction_multiplier"])
	_target_fog_density = float(cfg["fog_density"])
	_target_fog_color = cfg["fog_color"] as Color
	_target_aerial_perspective = float(cfg["aerial_perspective"])

	if rain_particles != null:
		rain_particles.emitting = bool(cfg["rain_emitting"])
		rain_particles.amount_ratio = float(cfg["rain_ratio"])

	if new_state == WeatherState.SUMMER_THUNDERSTORM:
		_schedule_next_lightning()
	else:
		_lightning_flash_remaining = 0.0
		_set_lightning_light_energy(0.0)

	if immediate:
		current_road_friction_multiplier = _target_friction
		current_fog_density = _target_fog_density
		current_fog_color = _target_fog_color
		current_aerial_perspective = _target_aerial_perspective
		_apply_fog_hook()
		road_friction_changed.emit(current_road_friction_multiplier)
		visibility_fog_updated.emit(current_fog_density, current_fog_color, current_aerial_perspective)
		apply_friction_to_all_vehicles()

	if previous_state != new_state:
		weather_changed.emit(new_state, previous_state)


func get_weather_name(state: WeatherState = current_weather) -> String:
	var cfg: Dictionary = STATE_CONFIG.get(state, STATE_CONFIG[WeatherState.CLEAR_HIGHVELD])
	return str(cfg["name"])


func get_road_friction_multiplier() -> float:
	return current_road_friction_multiplier


func get_visibility_fog_params() -> Dictionary:
	return {
		"fog_density": current_fog_density,
		"fog_color": current_fog_color,
		"aerial_perspective": current_aerial_perspective,
	}


func trigger_lightning_flash(intensity: float = -1.0) -> void:
	var peak: float = lightning_peak_intensity if intensity < 0.0 else intensity
	_lightning_flash_remaining = lightning_flash_duration
	_set_lightning_light_energy(peak)
	lightning_flashed.emit(peak)


func apply_friction_to_vehicle(vehicle: HarareVehicle) -> void:
	if vehicle == null:
		return
	for child in vehicle.get_children():
		if child is VehicleWheel3D:
			var wheel: VehicleWheel3D = child as VehicleWheel3D
			if not wheel.has_meta("base_friction_slip"):
				wheel.set_meta("base_friction_slip", wheel.wheel_friction_slip)
			var base_slip: float = float(wheel.get_meta("base_friction_slip"))
			wheel.wheel_friction_slip = base_slip * current_road_friction_multiplier


func apply_friction_to_all_vehicles() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group("vehicles"):
		if node is HarareVehicle:
			apply_friction_to_vehicle(node as HarareVehicle)


func _update_transitions(delta: float) -> void:
	var step: float = clampf(delta * transition_speed, 0.0, 1.0)

	var prev_friction: float = current_road_friction_multiplier
	current_road_friction_multiplier = lerpf(current_road_friction_multiplier, _target_friction, step)
	if not is_equal_approx(prev_friction, current_road_friction_multiplier):
		road_friction_changed.emit(current_road_friction_multiplier)
		apply_friction_to_all_vehicles()

	var prev_density: float = current_fog_density
	var prev_color: Color = current_fog_color
	var prev_aerial: float = current_aerial_perspective

	current_fog_density = lerpf(current_fog_density, _target_fog_density, step)
	current_fog_color = current_fog_color.lerp(_target_fog_color, step)
	current_aerial_perspective = lerpf(current_aerial_perspective, _target_aerial_perspective, step)

	if (
		not is_equal_approx(prev_density, current_fog_density)
		or not prev_color.is_equal_approx(current_fog_color)
		or not is_equal_approx(prev_aerial, current_aerial_perspective)
	):
		_apply_fog_hook()
		visibility_fog_updated.emit(current_fog_density, current_fog_color, current_aerial_perspective)


func _apply_fog_hook() -> void:
	if world_environment == null or world_environment.environment == null:
		return
	var env: Environment = world_environment.environment
	env.fog_enabled = current_fog_density > 0.00005
	env.fog_density = current_fog_density
	env.fog_light_color = current_fog_color
	env.fog_aerial_perspective = current_aerial_perspective


func _update_lightning(delta: float) -> void:
	if _lightning_flash_remaining > 0.0:
		_lightning_flash_remaining = maxf(0.0, _lightning_flash_remaining - delta)
		var norm: float = _lightning_flash_remaining / maxf(lightning_flash_duration, 0.001)
		_set_lightning_light_energy(lightning_peak_intensity * norm * norm)

	if current_weather != WeatherState.SUMMER_THUNDERSTORM:
		return

	_lightning_cooldown -= delta
	if _lightning_cooldown <= 0.0:
		trigger_lightning_flash()
		_schedule_next_lightning()


func _schedule_next_lightning() -> void:
	var lo: float = minf(lightning_min_interval, lightning_max_interval)
	var hi: float = maxf(lightning_min_interval, lightning_max_interval)
	_lightning_cooldown = _rng.randf_range(lo, hi)


func _set_lightning_light_energy(energy: float) -> void:
	if lightning_light == null:
		return
	lightning_light.light_energy = energy
	lightning_light.visible = energy > 0.01

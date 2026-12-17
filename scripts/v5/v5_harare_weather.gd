class_name V5HarareWeather
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare Dynamic Weather & Highveld Rain Controller
## -----------------------------------------------------------------------------
## Authentic Harare Highveld (~1,490m elevation) weather system designed for
## both Forward+ (Vulkan/D3D12) and OpenGL3 Compatibility (gl_compatibility):
##   - [G] hotkey cycles between 3 Harare weather states with smooth cubic
##     atmosphere transitions and a subtle non-intrusive HUD toast:
##       0: Clear Highveld Sun      (default crisp Zimbabwe sky)
##       1: Harare Afternoon Clouds (cooler diffused light, subtle haze, gentle wind)
##       2: Highveld Tropical Rain  (3D GPUParticles3D rain volume following the
##                                   player camera cleanly, dramatic overcast
##                                   sky/fog mood, subtle procedural rain bed)
##   - Public API:
##       func setup(p_player: Node3D) -> void
##       func set_weather(mode_index: int) -> void
##   - Harmonizes cleanly with V5HarareLighting & V5DayNightCycle without
##     spawning duplicate DirectionalLight3D or WorldEnvironment nodes.
## =============================================================================

signal weather_changed(weather_id: String, weather_index: int, display_label: String)

enum WeatherMode {
	CLEAR_HIGHVELD_SUN = 0,
	HARARE_AFTERNOON_CLOUDS = 1,
	HIGHVELD_TROPICAL_RAIN = 2,
}

const WEATHER_STATES: Array[Dictionary] = [
	{
		"id": "clear_sun",
		"name": "Clear Highveld Sun",
		"toast": "Weather: Clear Highveld Sun",
		"accent": Color(0.98, 0.78, 0.34, 1.0),
		"sun_energy_mult": 1.0,
		"sun_color_tint": Color(1.0, 1.0, 1.0),
		"sun_color_blend": 0.0,
		"sun_angular_add": 0.0,
		"ambient_energy_mult": 1.0,
		"ambient_color_tint": Color(1.0, 1.0, 1.0),
		"ambient_color_blend": 0.0,
		"exposure_offset": 0.0,
		"contrast_offset": 0.0,
		"saturation_offset": 0.0,
		"fog_density_add": 0.0,
		"fog_color_target": Color(0.84, 0.78, 0.70),
		"fog_color_blend": 0.0,
		"fog_light_energy_mult": 1.0,
		"fog_sun_scatter_mult": 1.0,
		"fog_sky_affect_add": 0.0,
		"fog_aerial_add": 0.0,
		"sky_top_target": Color(0.18, 0.42, 0.76),
		"sky_mid_target": Color(0.62, 0.74, 0.86),
		"sky_horizon_target": Color(0.92, 0.82, 0.68),
		"sky_tint_blend": 0.0,
		"cloud_coverage_target": 0.36,
		"cloud_coverage_blend": 0.0,
		"cloud_lit_target": Color(0.98, 0.94, 0.88),
		"cloud_shadow_target": Color(0.46, 0.52, 0.62),
		"sky_energy_mult": 1.0,
		"vol_fog_density_add": 0.0,
		"rain_intensity": 0.0,
		"wind_intensity": 0.0,
		"rain_audio_weight": 0.0,
		"wind_audio_weight": 0.0,
	},
	{
		"id": "afternoon_clouds",
		"name": "Harare Afternoon Clouds",
		"toast": "Weather: Harare Afternoon Clouds",
		"accent": Color(0.66, 0.79, 0.94, 1.0),
		"sun_energy_mult": 0.68,
		"sun_color_tint": Color(0.84, 0.89, 0.96),
		"sun_color_blend": 0.48,
		"sun_angular_add": 1.45,
		"ambient_energy_mult": 1.08,
		"ambient_color_tint": Color(0.60, 0.69, 0.80),
		"ambient_color_blend": 0.45,
		"exposure_offset": 0.02,
		"contrast_offset": -0.04,
		"saturation_offset": -0.10,
		"fog_density_add": 0.0022,
		"fog_color_target": Color(0.72, 0.77, 0.83),
		"fog_color_blend": 0.55,
		"fog_light_energy_mult": 0.88,
		"fog_sun_scatter_mult": 0.45,
		"fog_sky_affect_add": 0.16,
		"fog_aerial_add": 0.12,
		"sky_top_target": Color(0.34, 0.44, 0.56),
		"sky_mid_target": Color(0.58, 0.64, 0.71),
		"sky_horizon_target": Color(0.74, 0.78, 0.82),
		"sky_tint_blend": 0.58,
		"cloud_coverage_target": 0.78,
		"cloud_coverage_blend": 0.82,
		"cloud_lit_target": Color(0.84, 0.87, 0.91),
		"cloud_shadow_target": Color(0.42, 0.47, 0.55),
		"sky_energy_mult": 0.88,
		"vol_fog_density_add": 0.0045,
		"rain_intensity": 0.0,
		"wind_intensity": 0.55,
		"rain_audio_weight": 0.0,
		"wind_audio_weight": 0.65,
	},
	{
		"id": "tropical_rain",
		"name": "Highveld Tropical Rain",
		"toast": "Weather: Highveld Tropical Rain",
		"accent": Color(0.40, 0.72, 0.96, 1.0),
		"sun_energy_mult": 0.34,
		"sun_color_tint": Color(0.64, 0.72, 0.84),
		"sun_color_blend": 0.78,
		"sun_angular_add": 3.20,
		"ambient_energy_mult": 0.92,
		"ambient_color_tint": Color(0.36, 0.44, 0.54),
		"ambient_color_blend": 0.72,
		"exposure_offset": -0.05,
		"contrast_offset": 0.03,
		"saturation_offset": -0.18,
		"fog_density_add": 0.0064,
		"fog_color_target": Color(0.44, 0.49, 0.56),
		"fog_color_blend": 0.82,
		"fog_light_energy_mult": 0.64,
		"fog_sun_scatter_mult": 0.14,
		"fog_sky_affect_add": 0.34,
		"fog_aerial_add": 0.20,
		"sky_top_target": Color(0.18, 0.23, 0.30),
		"sky_mid_target": Color(0.31, 0.36, 0.44),
		"sky_horizon_target": Color(0.45, 0.50, 0.57),
		"sky_tint_blend": 0.86,
		"cloud_coverage_target": 0.96,
		"cloud_coverage_blend": 0.95,
		"cloud_lit_target": Color(0.50, 0.55, 0.62),
		"cloud_shadow_target": Color(0.18, 0.21, 0.27),
		"sky_energy_mult": 0.68,
		"vol_fog_density_add": 0.0110,
		"rain_intensity": 1.0,
		"wind_intensity": 1.0,
		"rain_audio_weight": 1.0,
		"wind_audio_weight": 0.45,
	},
]

const SILENT_DB: float = -80.0
const TOAST_LAYER_ORDER: int = 91

@export_group("Weather Behavior")
@export var start_weather_index: int = WeatherMode.CLEAR_HIGHVELD_SUN
@export var transition_duration: float = 2.0
@export var enable_hotkey: bool = true
@export var show_toast_hud: bool = true

@export_group("Rain & Wind Volume")
@export var rain_height_offset: float = 15.5
@export var rain_forward_bias: float = 4.5
@export var rain_particles_forward_plus: int = 2000
@export var rain_particles_compat: int = 1100
@export var wind_particles_forward_plus: int = 200
@export var wind_particles_compat: int = 110

@export_group("Audio Levels (dB)")
@export var rain_max_db: float = -13.5
@export var wind_max_db: float = -22.5
@export var audio_enabled: bool = true

## External references (discovered automatically or bound via setup())
var _player: Node3D = null
var _sun_light: DirectionalLight3D = null
var _world_env: WorldEnvironment = null
var _day_night_cycle: Node = null
var _audio_manager: Node = null

## Weather transition state
var _current_index: int = WeatherMode.CLEAR_HIGHVELD_SUN
var _active_weather: Dictionary = {}
var _from_weather: Dictionary = {}
var _to_weather: Dictionary = {}
var _transition_elapsed: float = 0.0
var _transition_time: float = 2.0
var _is_transitioning: bool = false
var _initialized: bool = false
var _compat_renderer: bool = false
var _audio_muted: bool = false
var _rig_lookup_cooldown: float = 0.0
var _wind_phase: float = 0.0

## Baseline snapshot captured from the existing lighting/sky rig
var _has_baseline: bool = false
var _baseline: Dictionary = {}

## 3D Particle nodes (following the player camera cleanly)
var _rain_anchor: Node3D = null
var _rain_particles: GPUParticles3D = null
var _rain_process_mat: ParticleProcessMaterial = null
var _wind_particles: GPUParticles3D = null
var _wind_process_mat: ParticleProcessMaterial = null

## Procedural audio bed players
var _rain_audio_player: AudioStreamPlayer = null
var _wind_audio_player: AudioStreamPlayer = null
var _rain_stream: AudioStreamWAV = null
var _wind_stream: AudioStreamWAV = null

## Subtle HUD toast nodes
var _toast_layer: CanvasLayer = null
var _toast_panel: PanelContainer = null
var _toast_dot: ColorRect = null
var _toast_label: Label = null
var _toast_tween: Tween = null


func _ready() -> void:
	name = "V5HarareWeather"
	_compat_renderer = _detect_compatibility_renderer()
	call_deferred("_ensure_initialized")


func _exit_tree() -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()


# =============================================================================
# PUBLIC API
# =============================================================================

## Binds the weather controller to the player node and initializes all weather
## subsystems (3D rain/wind volumes, procedural rain audio bed, and HUD toast).
func setup(p_player: Node3D) -> void:
	_player = p_player
	_ensure_initialized()
	_update_rain_volume_position(true)


## Smoothly transitions to one of the 3 Harare weather states:
##   0 = Clear Highveld Sun
##   1 = Harare Afternoon Clouds
##   2 = Highveld Tropical Rain
func set_weather(mode_index: int) -> void:
	_ensure_initialized()
	var target_idx: int = posmod(mode_index, WEATHER_STATES.size())
	_transition_to_weather(target_idx, transition_duration, true)


## Cycles to the next Harare weather state (bound to the [G] hotkey).
func cycle_weather() -> void:
	_ensure_initialized()
	var next_idx: int = (_current_index + 1) % WEATHER_STATES.size()
	set_weather(next_idx)


## Explicitly binds lighting nodes when integrating with a custom scene rig.
func bind_lighting_nodes(target_sun: DirectionalLight3D, target_world_env: WorldEnvironment) -> void:
	_sun_light = target_sun
	_world_env = target_world_env
	_capture_baseline_from_rig(true)
	if _initialized and not _active_weather.is_empty():
		_apply_weather_to_rig(_active_weather)


func set_audio_muted(muted: bool) -> void:
	_audio_muted = muted
	_update_audio_mix()


func get_weather_index() -> int:
	return _current_index


func get_weather_id() -> String:
	return str(WEATHER_STATES[posmod(_current_index, WEATHER_STATES.size())]["id"])


func get_weather_name() -> String:
	return str(WEATHER_STATES[posmod(_current_index, WEATHER_STATES.size())]["name"])


func get_status_summary() -> Dictionary:
	var cfg: Dictionary = WEATHER_STATES[posmod(_current_index, WEATHER_STATES.size())]
	return {
		"weather_id": str(cfg["id"]),
		"weather_index": _current_index,
		"weather_name": str(cfg["name"]),
		"is_transitioning": _is_transitioning,
		"rain_intensity": float(_active_weather.get("rain_intensity", 0.0)),
		"wind_intensity": float(_active_weather.get("wind_intensity", 0.0)),
		"compatibility_renderer": _compat_renderer,
		"sun_bound": is_instance_valid(_sun_light),
		"world_env_bound": is_instance_valid(_world_env),
		"player_bound": is_instance_valid(_player),
		"rain_emitting": is_instance_valid(_rain_particles) and _rain_particles.emitting,
	}


# =============================================================================
# INITIALIZATION & LIFECYCLE
# =============================================================================

func _ensure_initialized() -> void:
	if _initialized:
		_resolve_scene_references()
		if not _has_baseline:
			_capture_baseline_from_rig(false)
		return

	_compat_renderer = _detect_compatibility_renderer()
	_resolve_scene_references()
	_capture_baseline_from_rig(false)
	_build_particle_systems()
	_build_audio_beds()
	if show_toast_hud:
		_build_toast_ui()

	_current_index = posmod(start_weather_index, WEATHER_STATES.size())
	_active_weather = WEATHER_STATES[_current_index].duplicate(true)
	_is_transitioning = false
	_initialized = true

	_apply_weather_to_rig(_active_weather)
	_apply_particles_state(_active_weather)
	_update_audio_mix()
	_update_rain_volume_position(true)

	var start_cfg: Dictionary = WEATHER_STATES[_current_index]
	weather_changed.emit(str(start_cfg["id"]), _current_index, str(start_cfg["name"]))


func _process(delta: float) -> void:
	if not _initialized or delta <= 0.0:
		return

	_wind_phase += delta

	# Periodically re-check scene references if lighting/audio spawned after us.
	if not is_instance_valid(_sun_light) or not is_instance_valid(_world_env):
		_rig_lookup_cooldown -= delta
		if _rig_lookup_cooldown <= 0.0:
			_rig_lookup_cooldown = 0.75
			_resolve_scene_references()
			if not _has_baseline:
				_capture_baseline_from_rig(false)
				_apply_weather_to_rig(_active_weather)

	# Keep the 3D rain & wind volumes centered cleanly around the active camera.
	_update_rain_volume_position(false)

	# Advance smooth cubic weather transition.
	if _is_transitioning:
		_transition_elapsed += delta
		var t_raw: float = clampf(_transition_elapsed / maxf(_transition_time, 0.001), 0.0, 1.0)
		var t_smooth: float = _ease_in_out_cubic(t_raw)
		_active_weather = _interpolate_weather(_from_weather, _to_weather, t_smooth)
		_apply_weather_to_rig(_active_weather)
		_apply_particles_state(_active_weather)

		if t_raw >= 1.0:
			_is_transitioning = false
			_active_weather = _to_weather.duplicate(true)
			_apply_weather_to_rig(_active_weather)
			_apply_particles_state(_active_weather)

	# Subtle live wind gust modulation for Afternoon Clouds & Tropical Rain.
	var wind_w: float = float(_active_weather.get("wind_intensity", 0.0))
	if wind_w > 0.01:
		_update_live_wind_gusts(wind_w)

	_update_audio_mix()


func _unhandled_key_input(event: InputEvent) -> void:
	if not enable_hotkey:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.keycode != KEY_G:
		return
	if kev.ctrl_pressed or kev.alt_pressed or kev.meta_pressed:
		return
	if _is_input_blocked_by_ui():
		return

	cycle_weather()
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


# =============================================================================
# TRANSITIONS & INTERPOLATION
# =============================================================================

func _transition_to_weather(target_idx: int, duration_sec: float, announce: bool) -> void:
	_current_index = posmod(target_idx, WEATHER_STATES.size())
	var target: Dictionary = WEATHER_STATES[_current_index].duplicate(true)

	# Refresh baseline if we have not yet captured the scene's lighting rig.
	if not _has_baseline:
		_capture_baseline_from_rig(false)

	if duration_sec <= 0.01 or _active_weather.is_empty():
		_is_transitioning = false
		_active_weather = target
		_apply_weather_to_rig(_active_weather)
		_apply_particles_state(_active_weather)
	else:
		_from_weather = _active_weather.duplicate(true)
		_to_weather = target
		_transition_time = duration_sec
		_transition_elapsed = 0.0
		_is_transitioning = true

	_update_audio_mix()

	if announce:
		_show_weather_toast(str(target["toast"]), target["accent"] as Color)

	weather_changed.emit(str(target["id"]), _current_index, str(target["name"]))


func _interpolate_weather(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	return {
		"id": str(b.get("id", "custom")),
		"name": str(b.get("name", "Harare Weather")),
		"toast": str(b.get("toast", "")),
		"accent": (a["accent"] as Color).lerp(b["accent"] as Color, t),
		"sun_energy_mult": lerpf(float(a["sun_energy_mult"]), float(b["sun_energy_mult"]), t),
		"sun_color_tint": (a["sun_color_tint"] as Color).lerp(b["sun_color_tint"] as Color, t),
		"sun_color_blend": lerpf(float(a["sun_color_blend"]), float(b["sun_color_blend"]), t),
		"sun_angular_add": lerpf(float(a["sun_angular_add"]), float(b["sun_angular_add"]), t),
		"ambient_energy_mult": lerpf(float(a["ambient_energy_mult"]), float(b["ambient_energy_mult"]), t),
		"ambient_color_tint": (a["ambient_color_tint"] as Color).lerp(b["ambient_color_tint"] as Color, t),
		"ambient_color_blend": lerpf(float(a["ambient_color_blend"]), float(b["ambient_color_blend"]), t),
		"exposure_offset": lerpf(float(a["exposure_offset"]), float(b["exposure_offset"]), t),
		"contrast_offset": lerpf(float(a["contrast_offset"]), float(b["contrast_offset"]), t),
		"saturation_offset": lerpf(float(a["saturation_offset"]), float(b["saturation_offset"]), t),
		"fog_density_add": lerpf(float(a["fog_density_add"]), float(b["fog_density_add"]), t),
		"fog_color_target": (a["fog_color_target"] as Color).lerp(b["fog_color_target"] as Color, t),
		"fog_color_blend": lerpf(float(a["fog_color_blend"]), float(b["fog_color_blend"]), t),
		"fog_light_energy_mult": lerpf(float(a["fog_light_energy_mult"]), float(b["fog_light_energy_mult"]), t),
		"fog_sun_scatter_mult": lerpf(float(a["fog_sun_scatter_mult"]), float(b["fog_sun_scatter_mult"]), t),
		"fog_sky_affect_add": lerpf(float(a["fog_sky_affect_add"]), float(b["fog_sky_affect_add"]), t),
		"fog_aerial_add": lerpf(float(a["fog_aerial_add"]), float(b["fog_aerial_add"]), t),
		"sky_top_target": (a["sky_top_target"] as Color).lerp(b["sky_top_target"] as Color, t),
		"sky_mid_target": (a["sky_mid_target"] as Color).lerp(b["sky_mid_target"] as Color, t),
		"sky_horizon_target": (a["sky_horizon_target"] as Color).lerp(b["sky_horizon_target"] as Color, t),
		"sky_tint_blend": lerpf(float(a["sky_tint_blend"]), float(b["sky_tint_blend"]), t),
		"cloud_coverage_target": lerpf(float(a["cloud_coverage_target"]), float(b["cloud_coverage_target"]), t),
		"cloud_coverage_blend": lerpf(float(a["cloud_coverage_blend"]), float(b["cloud_coverage_blend"]), t),
		"cloud_lit_target": (a["cloud_lit_target"] as Color).lerp(b["cloud_lit_target"] as Color, t),
		"cloud_shadow_target": (a["cloud_shadow_target"] as Color).lerp(b["cloud_shadow_target"] as Color, t),
		"sky_energy_mult": lerpf(float(a["sky_energy_mult"]), float(b["sky_energy_mult"]), t),
		"vol_fog_density_add": lerpf(float(a["vol_fog_density_add"]), float(b["vol_fog_density_add"]), t),
		"rain_intensity": lerpf(float(a["rain_intensity"]), float(b["rain_intensity"]), t),
		"wind_intensity": lerpf(float(a["wind_intensity"]), float(b["wind_intensity"]), t),
		"rain_audio_weight": lerpf(float(a["rain_audio_weight"]), float(b["rain_audio_weight"]), t),
		"wind_audio_weight": lerpf(float(a["wind_audio_weight"]), float(b["wind_audio_weight"]), t),
	}


# =============================================================================
# SCENE DISCOVERY & HARMONIOUS RIG APPLICATION
# =============================================================================

func _resolve_scene_references() -> void:
	var search_root: Node = _get_scene_search_root()
	if search_root == null:
		return

	var stack: Array[Node] = [search_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if not is_instance_valid(_sun_light) and cur is DirectionalLight3D:
			_sun_light = cur as DirectionalLight3D
		elif not is_instance_valid(_world_env) and cur is WorldEnvironment:
			_world_env = cur as WorldEnvironment
		elif not is_instance_valid(_day_night_cycle) and cur.has_signal("preset_changed") and cur.has_method("get_current_preset"):
			_day_night_cycle = cur
			if not _day_night_cycle.is_connected("preset_changed", Callable(self, "_on_day_night_preset_changed")):
				_day_night_cycle.connect("preset_changed", Callable(self, "_on_day_night_preset_changed"))
		elif not is_instance_valid(_audio_manager) and cur.has_signal("mute_toggled") and cur.has_method("toggle_mute"):
			_audio_manager = cur
			if not _audio_manager.is_connected("mute_toggled", Callable(self, "_on_audio_manager_mute_toggled")):
				_audio_manager.connect("mute_toggled", Callable(self, "_on_audio_manager_mute_toggled"))
		for child: Node in cur.get_children():
			stack.append(child)


func _on_day_night_preset_changed(_preset_id: String, _preset_index: int, _display_label: String) -> void:
	if is_instance_valid(_day_night_cycle) and _day_night_cycle.has_method("get_current_preset"):
		var preset_var: Variant = _day_night_cycle.call("get_current_preset")
		if preset_var is Dictionary and not (preset_var as Dictionary).is_empty():
			_capture_baseline_from_day_night_preset(preset_var as Dictionary)
			if _current_index != WeatherMode.CLEAR_HIGHVELD_SUN:
				_apply_weather_to_rig(_active_weather)


func _on_audio_manager_mute_toggled(is_muted: bool) -> void:
	set_audio_muted(is_muted)


func _capture_baseline_from_day_night_preset(preset: Dictionary) -> void:
	_baseline = {
		"sun_energy": float(preset.get("sun_energy", 1.85)),
		"sun_color": preset.get("sun_color", Color(1.0, 0.86, 0.64)) as Color,
		"sun_angular_distance": float(preset.get("sun_angular_distance", 0.80)),
		"ambient_color": preset.get("ambient_color", Color(0.54, 0.64, 0.78)) as Color,
		"ambient_energy": float(preset.get("ambient_energy", 0.48)),
		"exposure": float(preset.get("exposure", 0.82)),
		"contrast": float(preset.get("adjustment_contrast", 1.10)),
		"saturation": float(preset.get("adjustment_saturation", 0.96)),
		"fog_color": preset.get("fog_color", Color(0.84, 0.76, 0.65)) as Color,
		"fog_light_energy": float(preset.get("fog_light_energy", 0.85)),
		"fog_density": float(preset.get("fog_density", 0.0028)),
		"fog_sun_scatter": float(preset.get("fog_sun_scatter", 0.42)),
		"fog_sky_affect": float(preset.get("fog_sky_affect", 0.35)),
		"fog_aerial_perspective": float(preset.get("fog_aerial_perspective", 0.55)),
		"sky_top": preset.get("sky_top", Color(0.24, 0.36, 0.56)) as Color,
		"sky_mid": preset.get("sky_mid", Color(0.84, 0.56, 0.44)) as Color,
		"sky_horizon": preset.get("sky_horizon", Color(0.95, 0.62, 0.30)) as Color,
		"cloud_lit_color": preset.get("cloud_lit_color", Color(0.98, 0.78, 0.54)) as Color,
		"cloud_shadow_color": preset.get("cloud_shadow_color", Color(0.38, 0.36, 0.44)) as Color,
		"cloud_coverage": float(preset.get("cloud_coverage", 0.40)),
		"sky_energy": float(preset.get("sky_energy", 1.02)),
		"vol_fog_density": float(preset.get("vol_fog_density", 0.008)),
	}
	_has_baseline = true


func _capture_baseline_from_rig(force: bool) -> void:
	if _has_baseline and not force:
		return

	var snap: Dictionary = {
		"sun_energy": 1.85,
		"sun_color": Color(1.0, 0.86, 0.64),
		"sun_angular_distance": 0.80,
		"ambient_color": Color(0.54, 0.64, 0.78),
		"ambient_energy": 0.48,
		"exposure": 0.82,
		"contrast": 1.10,
		"saturation": 0.96,
		"fog_color": Color(0.84, 0.76, 0.65),
		"fog_light_energy": 0.85,
		"fog_density": 0.0028,
		"fog_sun_scatter": 0.42,
		"fog_sky_affect": 0.35,
		"fog_aerial_perspective": 0.55,
		"sky_top": Color(0.24, 0.36, 0.56),
		"sky_mid": Color(0.84, 0.56, 0.44),
		"sky_horizon": Color(0.95, 0.62, 0.30),
		"cloud_lit_color": Color(0.98, 0.78, 0.54),
		"cloud_shadow_color": Color(0.38, 0.36, 0.44),
		"cloud_coverage": 0.40,
		"sky_energy": 1.02,
		"vol_fog_density": 0.008,
	}

	if is_instance_valid(_sun_light):
		snap["sun_energy"] = _sun_light.light_energy
		snap["sun_color"] = _sun_light.light_color
		snap["sun_angular_distance"] = _sun_light.light_angular_distance

	if is_instance_valid(_world_env) and _world_env.environment != null:
		var env: Environment = _world_env.environment
		snap["ambient_color"] = env.ambient_light_color
		snap["ambient_energy"] = env.ambient_light_energy
		snap["exposure"] = env.tonemap_exposure
		snap["contrast"] = env.adjustment_contrast
		snap["saturation"] = env.adjustment_saturation
		snap["fog_color"] = env.fog_light_color
		snap["fog_light_energy"] = env.fog_light_energy
		snap["fog_density"] = env.fog_density
		snap["fog_sun_scatter"] = env.fog_sun_scatter
		snap["fog_sky_affect"] = env.fog_sky_affect
		snap["fog_aerial_perspective"] = env.fog_aerial_perspective
		snap["vol_fog_density"] = env.volumetric_fog_density

		if env.sky != null and env.sky.sky_material != null:
			var sky_mat: Material = env.sky.sky_material
			if sky_mat is ShaderMaterial:
				var smat: ShaderMaterial = sky_mat as ShaderMaterial
				snap["sky_top"] = _read_shader_color(smat, "sky_top_color", snap["sky_top"] as Color)
				snap["sky_mid"] = _read_shader_color(smat, "sky_mid_color", snap["sky_mid"] as Color)
				snap["sky_horizon"] = _read_shader_color(smat, "sky_horizon_color", snap["sky_horizon"] as Color)
				snap["cloud_lit_color"] = _read_shader_color(smat, "cloud_lit_color", snap["cloud_lit_color"] as Color)
				snap["cloud_shadow_color"] = _read_shader_color(smat, "cloud_shadow_color", snap["cloud_shadow_color"] as Color)
				snap["cloud_coverage"] = _read_shader_float(smat, "cloud_coverage", float(snap["cloud_coverage"]))
				snap["sky_energy"] = _read_shader_float(smat, "sky_energy", float(snap["sky_energy"]))
			elif sky_mat is ProceduralSkyMaterial:
				var proc: ProceduralSkyMaterial = sky_mat as ProceduralSkyMaterial
				snap["sky_top"] = proc.sky_top_color
				snap["sky_horizon"] = proc.sky_horizon_color
				snap["sky_energy"] = proc.sky_energy_multiplier

		_has_baseline = true

	_baseline = snap


func _apply_weather_to_rig(w: Dictionary) -> void:
	if _baseline.is_empty():
		_capture_baseline_from_rig(false)

	# 1. Directional Sun Light (softened & cooled under clouds/rain)
	if is_instance_valid(_sun_light):
		var base_energy: float = float(_baseline["sun_energy"])
		var base_col: Color = _baseline["sun_color"] as Color
		var base_ang: float = float(_baseline["sun_angular_distance"])
		_sun_light.light_energy = maxf(0.15, base_energy * float(w["sun_energy_mult"]))
		_sun_light.light_color = base_col.lerp(w["sun_color_tint"] as Color, float(w["sun_color_blend"]))
		_sun_light.light_angular_distance = clampf(base_ang + float(w["sun_angular_add"]), 0.3, 8.0)

	# 2. WorldEnvironment (Fog, Ambient, Grading, Sky Material — 100% Compat + Forward+ safe)
	if is_instance_valid(_world_env) and _world_env.environment != null:
		var env: Environment = _world_env.environment

		var base_amb_col: Color = _baseline["ambient_color"] as Color
		env.ambient_light_color = base_amb_col.lerp(w["ambient_color_tint"] as Color, float(w["ambient_color_blend"]))
		env.ambient_light_energy = clampf(float(_baseline["ambient_energy"]) * float(w["ambient_energy_mult"]), 0.18, 1.2)

		env.tonemap_exposure = clampf(float(_baseline["exposure"]) + float(w["exposure_offset"]), 0.55, 1.35)
		env.adjustment_enabled = true
		env.adjustment_contrast = clampf(float(_baseline["contrast"]) + float(w["contrast_offset"]), 0.85, 1.35)
		env.adjustment_saturation = clampf(float(_baseline["saturation"]) + float(w["saturation_offset"]), 0.55, 1.25)

		# Exponential atmospheric fog (safe on OpenGL3 Compatibility & Forward+)
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		var base_fog_col: Color = _baseline["fog_color"] as Color
		env.fog_light_color = base_fog_col.lerp(w["fog_color_target"] as Color, float(w["fog_color_blend"]))
		env.fog_light_energy = clampf(float(_baseline["fog_light_energy"]) * float(w["fog_light_energy_mult"]), 0.25, 1.5)
		env.fog_density = clampf(float(_baseline["fog_density"]) + float(w["fog_density_add"]), 0.0005, 0.025)
		env.fog_sun_scatter = clampf(float(_baseline["fog_sun_scatter"]) * float(w["fog_sun_scatter_mult"]), 0.0, 1.0)
		env.fog_sky_affect = clampf(float(_baseline["fog_sky_affect"]) + float(w["fog_sky_affect_add"]), 0.0, 0.92)
		env.fog_aerial_perspective = clampf(float(_baseline["fog_aerial_perspective"]) + float(w["fog_aerial_add"]), 0.0, 1.0)

		# Strict dual-tier renderer gate: Volumetric Fog only on Forward+ when already enabled
		if _compat_renderer:
			env.volumetric_fog_enabled = false
		elif env.volumetric_fog_enabled:
			env.volumetric_fog_density = clampf(
				float(_baseline["vol_fog_density"]) + float(w["vol_fog_density_add"]),
				0.001,
				0.04
			)

		# Sky material (works with V5HarareLighting's ShaderMaterial AND ProceduralSkyMaterial)
		if env.sky != null and env.sky.sky_material != null:
			_apply_weather_to_sky(env.sky.sky_material, w)


func _apply_weather_to_sky(sky_mat: Material, w: Dictionary) -> void:
	var tint_blend: float = float(w["sky_tint_blend"])
	var cov_blend: float = float(w["cloud_coverage_blend"])
	var sky_top: Color = (_baseline["sky_top"] as Color).lerp(w["sky_top_target"] as Color, tint_blend)
	var sky_mid: Color = (_baseline["sky_mid"] as Color).lerp(w["sky_mid_target"] as Color, tint_blend)
	var sky_hor: Color = (_baseline["sky_horizon"] as Color).lerp(w["sky_horizon_target"] as Color, tint_blend)
	var cloud_lit: Color = (_baseline["cloud_lit_color"] as Color).lerp(w["cloud_lit_target"] as Color, tint_blend)
	var cloud_shd: Color = (_baseline["cloud_shadow_color"] as Color).lerp(w["cloud_shadow_target"] as Color, tint_blend)
	var cloud_cov: float = lerpf(float(_baseline["cloud_coverage"]), float(w["cloud_coverage_target"]), cov_blend)
	var sky_energy: float = clampf(float(_baseline["sky_energy"]) * float(w["sky_energy_mult"]), 0.35, 1.45)

	if sky_mat is ShaderMaterial:
		var smat: ShaderMaterial = sky_mat as ShaderMaterial
		smat.set_shader_parameter("sky_top_color", sky_top)
		smat.set_shader_parameter("sky_mid_color", sky_mid)
		smat.set_shader_parameter("sky_horizon_color", sky_hor)
		smat.set_shader_parameter("cloud_lit_color", cloud_lit)
		smat.set_shader_parameter("cloud_shadow_color", cloud_shd)
		smat.set_shader_parameter("cloud_coverage", cloud_cov)
		smat.set_shader_parameter("sky_energy", sky_energy)
	elif sky_mat is ProceduralSkyMaterial:
		var proc: ProceduralSkyMaterial = sky_mat as ProceduralSkyMaterial
		proc.sky_top_color = sky_top
		proc.sky_horizon_color = sky_hor
		proc.sky_energy_multiplier = sky_energy


# =============================================================================
# 3D GPUPARTICLES3D RAIN VOLUME & HIGHVELD WIND DRIFT
# =============================================================================

func _build_particle_systems() -> void:
	if is_instance_valid(_rain_anchor):
		return

	_rain_anchor = Node3D.new()
	_rain_anchor.name = "HarareWeatherVolumeAnchor"
	add_child(_rain_anchor)

	# --- 1. Highveld Tropical Rain GPUParticles3D ---
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "HighveldRainParticles"
	_rain_particles.amount = rain_particles_compat if _compat_renderer else rain_particles_forward_plus
	_rain_particles.amount_ratio = 0.0
	_rain_particles.lifetime = 1.45
	_rain_particles.preprocess = 0.65
	_rain_particles.speed_scale = 1.0
	_rain_particles.local_coords = false
	_rain_particles.emitting = false
	_rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain_particles.visibility_aabb = AABB(Vector3(-32.0, -36.0, -32.0), Vector3(64.0, 46.0, 64.0))

	_rain_process_mat = ParticleProcessMaterial.new()
	_rain_process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_rain_process_mat.emission_box_extents = Vector3(19.0, 2.2, 19.0)
	_rain_process_mat.direction = Vector3(0.16, -1.0, 0.08)
	_rain_process_mat.spread = 3.2
	_rain_process_mat.gravity = Vector3(1.8, -24.5, 0.9)
	_rain_process_mat.initial_velocity_min = 17.0
	_rain_process_mat.initial_velocity_max = 25.0
	_rain_process_mat.scale_min = 0.72
	_rain_process_mat.scale_max = 1.28
	_rain_process_mat.color = Color(0.80, 0.88, 0.96, 0.56)
	_rain_particles.process_material = _rain_process_mat

	# Crisp translucent rain streak QuadMesh (BILLBOARD_FIXED_Y keeps streaks vertical & camera-facing)
	var rain_mesh := QuadMesh.new()
	rain_mesh.size = Vector2(0.024, 0.78)
	var rain_mat := StandardMaterial3D.new()
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rain_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rain_mat.vertex_color_use_as_albedo = true
	rain_mat.albedo_color = Color(0.84, 0.91, 0.98, 0.52)
	rain_mat.no_depth_test = false
	rain_mesh.material = rain_mat
	_rain_particles.draw_pass_1 = rain_mesh

	_rain_anchor.add_child(_rain_particles)

	# --- 2. Gentle Highveld Wind / Haze Motes GPUParticles3D ---
	_wind_particles = GPUParticles3D.new()
	_wind_particles.name = "HighveldWindMotes"
	_wind_particles.amount = wind_particles_compat if _compat_renderer else wind_particles_forward_plus
	_wind_particles.amount_ratio = 0.0
	_wind_particles.lifetime = 3.6
	_wind_particles.preprocess = 1.0
	_wind_particles.local_coords = false
	_wind_particles.emitting = false
	_wind_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wind_particles.visibility_aabb = AABB(Vector3(-28.0, -18.0, -28.0), Vector3(56.0, 26.0, 56.0))
	_wind_particles.position = Vector3(0.0, -9.0, 0.0)

	_wind_process_mat = ParticleProcessMaterial.new()
	_wind_process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_wind_process_mat.emission_box_extents = Vector3(16.0, 5.5, 16.0)
	_wind_process_mat.direction = Vector3(1.0, -0.06, 0.35)
	_wind_process_mat.spread = 18.0
	_wind_process_mat.gravity = Vector3(0.6, -0.18, 0.25)
	_wind_process_mat.initial_velocity_min = 1.8
	_wind_process_mat.initial_velocity_max = 3.8
	_wind_process_mat.scale_min = 0.55
	_wind_process_mat.scale_max = 1.20
	_wind_process_mat.color = Color(0.86, 0.89, 0.94, 0.18)
	_wind_particles.process_material = _wind_process_mat

	var mote_mesh := QuadMesh.new()
	mote_mesh.size = Vector2(0.075, 0.075)
	var mote_mat := StandardMaterial3D.new()
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mote_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mote_mat.vertex_color_use_as_albedo = true
	mote_mat.albedo_color = Color(0.88, 0.91, 0.96, 0.22)
	mote_mesh.material = mote_mat
	_wind_particles.draw_pass_1 = mote_mesh

	_rain_anchor.add_child(_wind_particles)


func _apply_particles_state(w: Dictionary) -> void:
	var rain_i: float = clampf(float(w.get("rain_intensity", 0.0)), 0.0, 1.0)
	var wind_i: float = clampf(float(w.get("wind_intensity", 0.0)), 0.0, 1.0)

	if is_instance_valid(_rain_particles):
		_rain_particles.amount_ratio = rain_i
		_rain_particles.emitting = rain_i > 0.02

	if is_instance_valid(_wind_particles):
		_wind_particles.amount_ratio = wind_i
		_wind_particles.emitting = wind_i > 0.02


func _update_live_wind_gusts(wind_intensity: float) -> void:
	var gust: float = sin(_wind_phase * 0.65) * 0.45 + sin(_wind_phase * 1.43) * 0.25
	if is_instance_valid(_rain_process_mat):
		_rain_process_mat.gravity = Vector3(1.8 + gust * 1.4 * wind_intensity, -24.5, 0.9 + gust * 0.7 * wind_intensity)
	if is_instance_valid(_wind_process_mat):
		_wind_process_mat.gravity = Vector3(0.75 + gust * 0.65 * wind_intensity, -0.18, 0.28 + gust * 0.35 * wind_intensity)


func _update_rain_volume_position(snap_immediately: bool) -> void:
	if not is_inside_tree() or not is_instance_valid(_rain_anchor) or not _rain_anchor.is_inside_tree():
		return

	var target_pos: Vector3 = global_position
	var forward_xz: Vector3 = Vector3.ZERO
	var vp: Viewport = get_viewport()
	var active_cam: Camera3D = vp.get_camera_3d() if vp != null else null

	if is_instance_valid(active_cam) and active_cam.is_inside_tree():
		target_pos = active_cam.global_position
		var cam_fwd: Vector3 = -active_cam.global_transform.basis.z
		cam_fwd.y = 0.0
		if cam_fwd.length_squared() > 0.0001:
			forward_xz = cam_fwd.normalized()
	elif is_instance_valid(_player) and _player.is_inside_tree():
		target_pos = _player.global_position
		var p_fwd: Vector3 = -_player.global_transform.basis.z
		p_fwd.y = 0.0
		if p_fwd.length_squared() > 0.0001:
			forward_xz = p_fwd.normalized()

	var desired: Vector3 = target_pos + Vector3(0.0, rain_height_offset, 0.0) + forward_xz * rain_forward_bias
	if snap_immediately:
		_rain_anchor.global_position = desired
	else:
		_rain_anchor.global_position = _rain_anchor.global_position.lerp(desired, 0.35)


# =============================================================================
# SUBTLE PROCEDURAL RAIN & HIGHVELD BREEZE AUDIO BEDS
# =============================================================================

func _build_audio_beds() -> void:
	if not audio_enabled:
		return
	if is_instance_valid(_rain_audio_player):
		return

	_rain_stream = _synthesize_rain_bed_wav(3.2, 22050)
	_wind_stream = _synthesize_wind_bed_wav(3.0, 22050)

	_rain_audio_player = AudioStreamPlayer.new()
	_rain_audio_player.name = "HighveldRainAudioBed"
	_rain_audio_player.stream = _rain_stream
	_rain_audio_player.volume_db = SILENT_DB
	add_child(_rain_audio_player)

	_wind_audio_player = AudioStreamPlayer.new()
	_wind_audio_player.name = "HighveldWindAudioBed"
	_wind_audio_player.stream = _wind_stream
	_wind_audio_player.volume_db = SILENT_DB
	add_child(_wind_audio_player)


func _update_audio_mix() -> void:
	if not audio_enabled:
		return

	var rain_w: float = 0.0 if _audio_muted else clampf(float(_active_weather.get("rain_audio_weight", 0.0)), 0.0, 1.0)
	var wind_w: float = 0.0 if _audio_muted else clampf(float(_active_weather.get("wind_audio_weight", 0.0)), 0.0, 1.0)

	if is_instance_valid(_rain_audio_player) and _rain_audio_player.is_inside_tree():
		if rain_w > 0.01:
			if not _rain_audio_player.playing:
				_rain_audio_player.play()
			_rain_audio_player.volume_db = lerpf(-44.0, rain_max_db, sqrt(rain_w))
		else:
			_rain_audio_player.volume_db = SILENT_DB
			if _rain_audio_player.playing:
				_rain_audio_player.stop()

	if is_instance_valid(_wind_audio_player) and _wind_audio_player.is_inside_tree():
		if wind_w > 0.01:
			if not _wind_audio_player.playing:
				_wind_audio_player.play()
			var breeze_lfo: float = 0.85 + 0.15 * sin(_wind_phase * 0.55)
			_wind_audio_player.volume_db = lerpf(-48.0, wind_max_db, sqrt(wind_w) * breeze_lfo)
		else:
			_wind_audio_player.volume_db = SILENT_DB
			if _wind_audio_player.playing:
				_wind_audio_player.stop()


## Generates a seamless looping 16-bit PCM rain ambience bed (soft filtered
## rainfall wash + light raindrop patter) with zero external asset dependencies.
func _synthesize_rain_bed_wav(duration_sec: float, mix_rate: int) -> AudioStreamWAV:
	var sample_count: int = maxi(1024, int(duration_sec * float(mix_rate)))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(sample_count)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20260404
	var lp1: float = 0.0
	var lp2: float = 0.0
	var hp_prev: float = 0.0
	var drop_env: float = 0.0

	for i: int in range(sample_count):
		var white: float = rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.78 + white * 0.22
		lp2 = lp2 * 0.92 + lp1 * 0.08
		var mid_patter: float = lp1 - lp2
		var hiss: float = (white - hp_prev) * 0.06
		hp_prev = white

		if rng.randf() < 0.0022:
			drop_env = rng.randf_range(0.18, 0.42)
		drop_env *= 0.965
		var drop: float = white * drop_env * 0.35

		var breath: float = 0.92 + 0.08 * sin(TAU * float(i) / float(sample_count))
		buf[i] = clampf((lp2 * 0.55 + mid_patter * 0.72 + hiss + drop) * breath * 0.65, -0.95, 0.95)

	return _pack_looping_pcm16_wav(buf, mix_rate)


## Generates a soft, seamless looping Highveld breeze bed for overcast afternoons.
func _synthesize_wind_bed_wav(duration_sec: float, mix_rate: int) -> AudioStreamWAV:
	var sample_count: int = maxi(1024, int(duration_sec * float(mix_rate)))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(sample_count)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20260405
	var lp1: float = 0.0
	var lp2: float = 0.0
	var lp3: float = 0.0

	for i: int in range(sample_count):
		var white: float = rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.93 + white * 0.07
		lp2 = lp2 * 0.96 + lp1 * 0.04
		lp3 = lp3 * 0.985 + lp2 * 0.015
		var swell: float = 0.75 + 0.25 * sin(TAU * float(i) / float(sample_count))
		buf[i] = clampf((lp2 - lp3 * 0.45) * swell * 1.4, -0.90, 0.90)

	return _pack_looping_pcm16_wav(buf, mix_rate)


func _pack_looping_pcm16_wav(samples: PackedFloat32Array, mix_rate: int) -> AudioStreamWAV:
	var n: int = samples.size()
	var fade_len: int = mini(n / 16, 2048)
	for i: int in range(fade_len):
		var a: float = float(i) / float(maxi(fade_len, 1))
		var tail_idx: int = n - fade_len + i
		samples[i] = lerpf(samples[tail_idx], samples[i], a)

	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var s16: int = clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		var u16: int = s16 & 0xFFFF
		pcm[i * 2] = u16 & 0xFF
		pcm[i * 2 + 1] = (u16 >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = pcm
	return wav


# =============================================================================
# SUBTLE ON-SCREEN WEATHER TOAST HUD
# =============================================================================

func _build_toast_ui() -> void:
	if is_instance_valid(_toast_layer):
		return

	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "HarareWeatherToastLayer"
	_toast_layer.layer = TOAST_LAYER_ORDER
	add_child(_toast_layer)

	var anchor := Control.new()
	anchor.name = "WeatherToastAnchor"
	anchor.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	anchor.offset_top = 74.0
	anchor.offset_bottom = 128.0
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(anchor)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(center)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "WeatherToastPanel"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_panel.visible = false

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.13, 0.82)
	style.border_color = Color(0.66, 0.79, 0.94, 0.82)
	style.set_border_width_all(1)
	style.set_corner_radius_all(16)
	style.content_margin_left = 16.0
	style.content_margin_right = 18.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_toast_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_toast_panel)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(hbox)

	_toast_dot = ColorRect.new()
	_toast_dot.custom_minimum_size = Vector2(9.0, 9.0)
	_toast_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_toast_dot.color = Color(0.98, 0.78, 0.34, 1.0)
	_toast_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_toast_dot)

	_toast_label = Label.new()
	_toast_label.text = str(WEATHER_STATES[WeatherMode.CLEAR_HIGHVELD_SUN]["toast"])
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1.0))
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_toast_label)


func _show_weather_toast(message: String, accent_color: Color) -> void:
	if not show_toast_hud:
		return
	if not is_instance_valid(_toast_panel):
		_build_toast_ui()
	if not is_instance_valid(_toast_label):
		return

	_toast_label.text = message
	if is_instance_valid(_toast_dot):
		_toast_dot.color = accent_color

	var sb: StyleBox = _toast_panel.get_theme_stylebox("panel")
	if sb is StyleBoxFlat:
		var flat: StyleBoxFlat = sb as StyleBoxFlat
		flat.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.85)

	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	if not is_inside_tree():
		return
	_toast_panel.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(_hide_toast_panel)


func _hide_toast_panel() -> void:
	if is_instance_valid(_toast_panel):
		_toast_panel.visible = false


# =============================================================================
# HELPERS & GODOT 4.3 SAFE RENDERER DETECTION
# =============================================================================

func _get_scene_search_root() -> Node:
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			if tree.current_scene != null:
				return tree.current_scene
			return tree.root
	var top: Node = self
	while top.get_parent() != null:
		top = top.get_parent()
	return top


func _is_input_blocked_by_ui() -> bool:
	var vp: Viewport = get_viewport()
	if vp != null:
		var focus_owner: Control = vp.gui_get_focus_owner()
		if focus_owner is LineEdit or focus_owner is TextEdit:
			return true
	if is_instance_valid(_player) and bool(_player.get("is_dialogue_open")):
		return true
	var parent_node: Node = get_parent()
	if parent_node != null:
		var pc: Variant = parent_node.get("player_controller")
		if pc is Node and is_instance_valid(pc) and bool((pc as Node).get("is_dialogue_open")):
			return true
	return false


func _detect_compatibility_renderer() -> bool:
	# Godot 4.3 safe detection (never calls Godot 4.4-only RenderingServer.get_current_rendering_method()).
	if RenderingServer.get_rendering_device() == null:
		return true
	var args: PackedStringArray = OS.get_cmdline_args()
	for i: int in range(args.size() - 1):
		if args[i] == "--rendering-method":
			return str(args[i + 1]).begins_with("gl_compatibility")
	var method: String = str(
		ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method")
	)
	if not method.is_empty():
		return method.begins_with("gl_compatibility")
	return false


static func _read_shader_color(smat: ShaderMaterial, param_name: String, fallback: Color) -> Color:
	var val: Variant = smat.get_shader_parameter(param_name)
	if val is Color:
		return val as Color
	return fallback


static func _read_shader_float(smat: ShaderMaterial, param_name: String, fallback: float) -> float:
	var val: Variant = smat.get_shader_parameter(param_name)
	if val is float or val is int:
		return float(val)
	return fallback


static func _ease_in_out_cubic(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	if x < 0.5:
		return 4.0 * x * x * x
	return 1.0 - pow(-2.0 * x + 2.0, 3.0) * 0.5

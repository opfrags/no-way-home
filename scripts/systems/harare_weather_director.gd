class_name HarareWeatherDirector
extends Node
## =============================================================================
## No Way Home — SYS-07: Dynamic Harare Weather Director
## -----------------------------------------------------------------------------
## Strict-typed Godot 4.3 Forward+ weather controller for Harare, Zimbabwe
## (1,483m Highveld elevation). Manages:
##   - Highveld sun, golden hour, overcast, sudden summer thunderstorms,
##     post-storm drizzle, and dry winter haze presets.
##   - Rain slickness & road friction curves + visibility/fog curves.
##   - Lightning-to-thunderclap strike scheduling with 168.0 dB peak acoustic
##     masking windows that mask 164.0 dB TT-33 / unsuppressed gunshots.
## =============================================================================

enum WeatherPreset {
	HIGHVELD_CLEAR_SUN,
	HIGHVELD_GOLDEN_HOUR,
	HIGHVELD_OVERCAST,
	HARARE_SUMMER_THUNDERSTORM,
	POST_STORM_DRIZZLE,
	DRY_WINTER_HAZE,
}

signal weather_changed(new_preset: WeatherPreset, previous_preset: WeatherPreset)
signal rain_slickness_updated(slickness: float, road_friction: float)
signal visibility_updated(visibility_m: float, fog_density: float)
signal lightning_flashed(intensity: float, thunder_delay_s: float)
signal thunderclap_started(peak_spl_db: float, mask_window_s: float)
signal thunderclap_ended()

const DEFAULT_PRESETS_PATH: String = "res://data/weather/sys07_harare_weather_presets.json"
const LN10: float = 2.302585092994046
const TT33_REFERENCE_SPL_DB: float = 164.0
const DEFAULT_THUNDER_PEAK_SPL_DB: float = 168.0
const DEFAULT_THUNDER_MASK_WINDOW_S: float = 1.85
const DEFAULT_THUNDER_DECAY_TAIL_S: float = 2.6

const PRESET_KEYS: Dictionary = {
	WeatherPreset.HIGHVELD_CLEAR_SUN: "HIGHVELD_CLEAR_SUN",
	WeatherPreset.HIGHVELD_GOLDEN_HOUR: "HIGHVELD_GOLDEN_HOUR",
	WeatherPreset.HIGHVELD_OVERCAST: "HIGHVELD_OVERCAST",
	WeatherPreset.HARARE_SUMMER_THUNDERSTORM: "HARARE_SUMMER_THUNDERSTORM",
	WeatherPreset.POST_STORM_DRIZZLE: "POST_STORM_DRIZZLE",
	WeatherPreset.DRY_WINTER_HAZE: "DRY_WINTER_HAZE",
}

@export var presets_json_path: String = DEFAULT_PRESETS_PATH
@export var initial_preset: WeatherPreset = WeatherPreset.HIGHVELD_CLEAR_SUN
@export var auto_tick: bool = true
@export var transition_speed: float = 0.65
@export var auto_storm_strikes: bool = true

@export_group("Scene Hooks")
@export var world_environment: WorldEnvironment = null
@export var sun_light: DirectionalLight3D = null
@export var lightning_light: DirectionalLight3D = null
@export var rain_particles: GPUParticles3D = null

var current_preset: WeatherPreset = WeatherPreset.HIGHVELD_CLEAR_SUN
var current_rain_intensity: float = 0.0
var current_rain_slickness: float = 0.0
var current_road_friction: float = 1.0
var current_visibility_m: float = 1800.0
var current_fog_density: float = 0.0004
var current_fog_color: Color = Color(0.76, 0.85, 0.96, 1.0)
var current_aerial_perspective: float = 0.22
var current_sun_elevation_deg: float = 68.0
var current_sun_energy: float = 1.35
var current_sun_color: Color = Color(1.0, 0.969, 0.902, 1.0)
var current_ambient_weather_spl_db: float = 42.0

var _presets: Dictionary = {}
var _slickness_curve: Array[Dictionary] = []
var _visibility_curve: Array[Dictionary] = []
var _thunder_cfg: Dictionary = {}

var _target_rain_intensity: float = 0.0
var _target_fog_color: Color = Color(0.76, 0.85, 0.96, 1.0)
var _target_aerial_perspective: float = 0.22
var _target_sun_elevation_deg: float = 68.0
var _target_sun_energy: float = 1.35
var _target_sun_color: Color = Color(1.0, 0.969, 0.902, 1.0)
var _target_ambient_weather_spl_db: float = 42.0
var _target_thunder_enabled: bool = false

var _strike_cooldown_s: float = 10.0
var _lightning_flash_remaining_s: float = 0.0
var _pending_thunder_delay_s: float = -1.0
var _thunder_active: bool = false
var _thunder_peak_spl_db: float = DEFAULT_THUNDER_PEAK_SPL_DB
var _thunder_mask_window_s: float = DEFAULT_THUNDER_MASK_WINDOW_S
var _thunder_elapsed_s: float = 0.0
var _thunder_decay_tail_s: float = DEFAULT_THUNDER_DECAY_TAIL_S
var _current_thunder_spl_db: float = 0.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"harare_weather_director")
	_rng.randomize()
	load_presets_from_json(presets_json_path)
	set_weather_preset(initial_preset, true)
	_schedule_next_strike()


func _process(delta: float) -> void:
	if auto_tick:
		advance(delta)


func load_presets_from_json(path: String) -> bool:
	_load_builtin_defaults()
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return false
	var root_dict: Dictionary = parsed as Dictionary
	var presets_raw: Variant = root_dict.get("presets", {})
	if presets_raw is Dictionary:
		var presets_dict: Dictionary = presets_raw as Dictionary
		for key_var: Variant in presets_dict.keys():
			var key_str: String = String(key_var)
			var val: Variant = presets_dict[key_var]
			if val is Dictionary:
				_presets[key_str] = val as Dictionary

	var curves_raw: Variant = root_dict.get("curves", {})
	if curves_raw is Dictionary:
		var curves_dict: Dictionary = curves_raw as Dictionary
		var slick_raw: Variant = curves_dict.get("rain_slickness_curve", [])
		if slick_raw is Array:
			var parsed_slick: Array[Dictionary] = _to_dict_array(slick_raw as Array)
			if not parsed_slick.is_empty():
				_slickness_curve = parsed_slick
		var vis_raw: Variant = curves_dict.get("visibility_curve", [])
		if vis_raw is Array:
			var parsed_vis: Array[Dictionary] = _to_dict_array(vis_raw as Array)
			if not parsed_vis.is_empty():
				_visibility_curve = parsed_vis

	var thunder_raw: Variant = root_dict.get("thunderclap_masking", {})
	if thunder_raw is Dictionary:
		_thunder_cfg = (thunder_raw as Dictionary).duplicate(true)
		_thunder_decay_tail_s = float(_thunder_cfg.get("decay_tail_s", DEFAULT_THUNDER_DECAY_TAIL_S))
	return true


func set_weather_preset(new_preset: WeatherPreset, immediate: bool = false) -> void:
	var previous: WeatherPreset = current_preset
	current_preset = new_preset
	var key: String = String(PRESET_KEYS.get(new_preset, "HIGHVELD_CLEAR_SUN"))
	var cfg: Dictionary = _presets.get(key, _presets["HIGHVELD_CLEAR_SUN"]) as Dictionary

	_target_rain_intensity = clampf(float(cfg.get("rain_intensity", 0.0)), 0.0, 1.0)
	_target_fog_color = Color.html(String(cfg.get("fog_color_hex", "#C2D9F5")))
	_target_aerial_perspective = clampf(float(cfg.get("aerial_perspective", 0.22)), 0.0, 1.0)
	_target_sun_elevation_deg = float(cfg.get("sun_elevation_deg", 68.0))
	_target_sun_energy = float(cfg.get("sun_energy", 1.35))
	_target_sun_color = Color.html(String(cfg.get("sun_color_hex", "#FFF7E6")))
	_target_ambient_weather_spl_db = float(cfg.get("ambient_weather_spl_db", 42.0))
	_target_thunder_enabled = bool(cfg.get("thunder_enabled", false))

	if immediate:
		current_rain_intensity = _target_rain_intensity
		current_fog_color = _target_fog_color
		current_aerial_perspective = _target_aerial_perspective
		current_sun_elevation_deg = _target_sun_elevation_deg
		current_sun_energy = _target_sun_energy
		current_sun_color = _target_sun_color
		current_ambient_weather_spl_db = _target_ambient_weather_spl_db
		_recompute_curves_and_hooks(true)

	if new_preset != previous:
		weather_changed.emit(new_preset, previous)


func set_weather_preset_by_name(preset_name: String, immediate: bool = false) -> bool:
	for preset_val: Variant in PRESET_KEYS.keys():
		if String(PRESET_KEYS[preset_val]) == preset_name:
			set_weather_preset(int(preset_val) as WeatherPreset, immediate)
			return true
	return false


func get_preset_name(preset: WeatherPreset = current_preset) -> String:
	return String(PRESET_KEYS.get(preset, "HIGHVELD_CLEAR_SUN"))


func get_loaded_preset_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for key_var: Variant in _presets.keys():
		names.append(String(key_var))
	return names


func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	var step: float = clampf(delta * transition_speed, 0.0, 1.0)
	var prev_slick: float = current_rain_slickness
	var prev_vis: float = current_visibility_m

	current_rain_intensity = lerpf(current_rain_intensity, _target_rain_intensity, step)
	current_fog_color = current_fog_color.lerp(_target_fog_color, step)
	current_aerial_perspective = lerpf(current_aerial_perspective, _target_aerial_perspective, step)
	current_sun_elevation_deg = lerpf(current_sun_elevation_deg, _target_sun_elevation_deg, step)
	current_sun_energy = lerpf(current_sun_energy, _target_sun_energy, step)
	current_sun_color = current_sun_color.lerp(_target_sun_color, step)
	current_ambient_weather_spl_db = lerpf(current_ambient_weather_spl_db, _target_ambient_weather_spl_db, step)

	_recompute_curves_and_hooks(false)
	if absf(current_rain_slickness - prev_slick) > 0.002:
		rain_slickness_updated.emit(current_rain_slickness, current_road_friction)
	if absf(current_visibility_m - prev_vis) > 1.0:
		visibility_updated.emit(current_visibility_m, current_fog_density)

	_advance_lightning_and_thunder(delta)


func evaluate_rain_slickness(rain_intensity: float) -> float:
	return _sample_curve(_slickness_curve, "rain_intensity", "slickness", clampf(rain_intensity, 0.0, 1.0))


func evaluate_road_friction(rain_intensity: float) -> float:
	return _sample_curve(_slickness_curve, "rain_intensity", "road_friction", clampf(rain_intensity, 0.0, 1.0))


func evaluate_visibility_m(rain_intensity: float) -> float:
	var key: String = get_preset_name(current_preset)
	if rain_intensity <= 0.001 and _presets.has(key):
		return float((_presets[key] as Dictionary).get("visibility_m", 1800.0))
	return _sample_curve(_visibility_curve, "rain_intensity", "visibility_m", clampf(rain_intensity, 0.0, 1.0))


func evaluate_fog_density(rain_intensity: float) -> float:
	var key: String = get_preset_name(current_preset)
	if rain_intensity <= 0.001 and _presets.has(key):
		return float((_presets[key] as Dictionary).get("fog_density", 0.0004))
	return _sample_curve(_visibility_curve, "rain_intensity", "fog_density", clampf(rain_intensity, 0.0, 1.0))


func trigger_lightning_strike(thunder_delay_s: float = 0.35, peak_spl_db: float = DEFAULT_THUNDER_PEAK_SPL_DB, mask_window_s: float = DEFAULT_THUNDER_MASK_WINDOW_S) -> void:
	var flash_dur: float = float(_thunder_cfg.get("lightning_flash_duration_s", 0.35))
	_lightning_flash_remaining_s = maxf(0.05, flash_dur)
	_thunder_peak_spl_db = maxf(120.0, peak_spl_db)
	_thunder_mask_window_s = maxf(0.4, mask_window_s)
	var clamped_delay: float = maxf(0.0, thunder_delay_s)
	lightning_flashed.emit(3.5, clamped_delay)
	if clamped_delay <= 0.001:
		trigger_thunderclap(_thunder_peak_spl_db, _thunder_mask_window_s)
	else:
		_pending_thunder_delay_s = clamped_delay


func trigger_thunderclap(peak_spl_db: float = DEFAULT_THUNDER_PEAK_SPL_DB, mask_window_s: float = DEFAULT_THUNDER_MASK_WINDOW_S) -> void:
	_pending_thunder_delay_s = -1.0
	_thunder_active = true
	_thunder_peak_spl_db = maxf(120.0, peak_spl_db)
	_thunder_mask_window_s = maxf(0.4, mask_window_s)
	_thunder_elapsed_s = 0.0
	_current_thunder_spl_db = _thunder_peak_spl_db
	thunderclap_started.emit(_thunder_peak_spl_db, _thunder_mask_window_s)


func is_thunderclap_masking_active() -> bool:
	var threshold: float = float(_thunder_cfg.get("mask_threshold_spl_db", TT33_REFERENCE_SPL_DB))
	return _thunder_active and _thunder_elapsed_s <= _thunder_mask_window_s and _current_thunder_spl_db >= threshold


func get_thunderclap_mask_remaining_s() -> float:
	if not is_thunderclap_masking_active():
		return 0.0
	return maxf(0.0, _thunder_mask_window_s - _thunder_elapsed_s)


func get_current_thunderclap_spl_db() -> float:
	return _current_thunder_spl_db


func can_thunder_mask_shot(shot_spl_db: float = TT33_REFERENCE_SPL_DB) -> bool:
	return _thunder_active and _current_thunder_spl_db >= shot_spl_db


func get_current_weather_noise_db() -> float:
	var base_db: float = maxf(0.0, current_ambient_weather_spl_db)
	if _current_thunder_spl_db <= 0.0:
		return base_db
	if base_db <= 0.0:
		return _current_thunder_spl_db
	var sum_lin: float = pow(10.0, base_db / 10.0) + pow(10.0, _current_thunder_spl_db / 10.0)
	return 10.0 * (log(sum_lin) / LN10)


func get_weather_snapshot() -> Dictionary:
	return {
		"preset": get_preset_name(current_preset),
		"rain_intensity": current_rain_intensity,
		"rain_slickness": current_rain_slickness,
		"road_friction": current_road_friction,
		"visibility_m": current_visibility_m,
		"fog_density": current_fog_density,
		"ambient_weather_spl_db": current_ambient_weather_spl_db,
		"thunderclap_spl_db": _current_thunder_spl_db,
		"thunderclap_masking_active": is_thunderclap_masking_active(),
		"thunderclap_mask_remaining_s": get_thunderclap_mask_remaining_s(),
	}


func _advance_lightning_and_thunder(delta: float) -> void:
	if _lightning_flash_remaining_s > 0.0:
		_lightning_flash_remaining_s = maxf(0.0, _lightning_flash_remaining_s - delta)
		if lightning_light != null:
			var flash_dur: float = maxf(0.05, float(_thunder_cfg.get("lightning_flash_duration_s", 0.35)))
			lightning_light.light_energy = 3.5 * (_lightning_flash_remaining_s / flash_dur)
	elif lightning_light != null and lightning_light.light_energy > 0.0:
		lightning_light.light_energy = 0.0

	if _pending_thunder_delay_s >= 0.0:
		_pending_thunder_delay_s -= delta
		if _pending_thunder_delay_s <= 0.0:
			trigger_thunderclap(_thunder_peak_spl_db, _thunder_mask_window_s)

	if _thunder_active:
		_thunder_elapsed_s += delta
		var total_dur: float = _thunder_mask_window_s + _thunder_decay_tail_s
		if _thunder_elapsed_s <= _thunder_mask_window_s:
			var ratio: float = _thunder_elapsed_s / maxf(0.05, _thunder_mask_window_s)
			var floor_mask: float = minf(_thunder_peak_spl_db, float(_thunder_cfg.get("mask_threshold_spl_db", TT33_REFERENCE_SPL_DB)))
			_current_thunder_spl_db = lerpf(_thunder_peak_spl_db, floor_mask, ratio * 0.75)
		elif _thunder_elapsed_s < total_dur:
			var tail_ratio: float = (_thunder_elapsed_s - _thunder_mask_window_s) / maxf(0.1, _thunder_decay_tail_s)
			var floor_mask: float = minf(_thunder_peak_spl_db, float(_thunder_cfg.get("mask_threshold_spl_db", TT33_REFERENCE_SPL_DB)))
			_current_thunder_spl_db = lerpf(floor_mask, 55.0, tail_ratio)
		else:
			_thunder_active = false
			_current_thunder_spl_db = 0.0
			thunderclap_ended.emit()

	if _target_thunder_enabled and auto_storm_strikes and not _thunder_active and _pending_thunder_delay_s < 0.0:
		_strike_cooldown_s -= delta
		if _strike_cooldown_s <= 0.0:
			var delay_min: float = float(_thunder_cfg.get("lightning_to_thunder_min_s", 0.15))
			var delay_max: float = float(_thunder_cfg.get("lightning_to_thunder_max_s", 1.1))
			var win_min: float = float(_thunder_cfg.get("min_mask_window_s", 1.4))
			var win_max: float = float(_thunder_cfg.get("max_mask_window_s", 2.4))
			var peak: float = float(_thunder_cfg.get("peak_spl_db", DEFAULT_THUNDER_PEAK_SPL_DB))
			trigger_lightning_strike(_rng.randf_range(delay_min, delay_max), peak, _rng.randf_range(win_min, win_max))
			_schedule_next_strike()


func _schedule_next_strike() -> void:
	var min_int: float = float(_thunder_cfg.get("storm_strike_min_interval_s", 7.0))
	var max_int: float = float(_thunder_cfg.get("storm_strike_max_interval_s", 19.0))
	_strike_cooldown_s = _rng.randf_range(min_int, max_int)


func _recompute_curves_and_hooks(emit_signals: bool) -> void:
	current_rain_slickness = evaluate_rain_slickness(current_rain_intensity)
	current_road_friction = evaluate_road_friction(current_rain_intensity)
	current_visibility_m = evaluate_visibility_m(current_rain_intensity)
	current_fog_density = evaluate_fog_density(current_rain_intensity)

	if emit_signals:
		rain_slickness_updated.emit(current_rain_slickness, current_road_friction)
		visibility_updated.emit(current_visibility_m, current_fog_density)

	if world_environment != null and world_environment.environment != null:
		var env: Environment = world_environment.environment
		env.fog_enabled = true
		env.fog_density = current_fog_density
		env.fog_light_color = current_fog_color
		env.fog_aerial_perspective = current_aerial_perspective

	if sun_light != null:
		sun_light.light_energy = current_sun_energy
		sun_light.light_color = current_sun_color
		sun_light.rotation_degrees.x = -current_sun_elevation_deg

	if rain_particles != null:
		rain_particles.emitting = current_rain_intensity > 0.05
		rain_particles.amount_ratio = clampf(current_rain_intensity, 0.0, 1.0)


func _sample_curve(curve: Array[Dictionary], x_key: String, y_key: String, x_val: float) -> float:
	if curve.is_empty():
		return 0.0
	if x_val <= float(curve[0].get(x_key, 0.0)):
		return float(curve[0].get(y_key, 0.0))
	var last_idx: int = curve.size() - 1
	if x_val >= float(curve[last_idx].get(x_key, 1.0)):
		return float(curve[last_idx].get(y_key, 0.0))
	for i: int in range(last_idx):
		var x0: float = float(curve[i].get(x_key, 0.0))
		var x1: float = float(curve[i + 1].get(x_key, 1.0))
		if x_val >= x0 and x_val <= x1:
			var span: float = maxf(0.0001, x1 - x0)
			var t: float = (x_val - x0) / span
			return lerpf(float(curve[i].get(y_key, 0.0)), float(curve[i + 1].get(y_key, 0.0)), t)
	return float(curve[last_idx].get(y_key, 0.0))


func _to_dict_array(raw_arr: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Variant in raw_arr:
		if item is Dictionary:
			result.append(item as Dictionary)
	return result


func _load_builtin_defaults() -> void:
	_presets = {
		"HIGHVELD_CLEAR_SUN": {
			"sun_elevation_deg": 68.0, "sun_energy": 1.35, "sun_color_hex": "#FFF7E6",
			"fog_density": 0.0004, "fog_color_hex": "#C2D9F5", "aerial_perspective": 0.22,
			"visibility_m": 1800.0, "rain_intensity": 0.0, "ambient_weather_spl_db": 42.0, "thunder_enabled": false,
		},
		"HIGHVELD_GOLDEN_HOUR": {
			"sun_elevation_deg": 14.0, "sun_energy": 1.05, "sun_color_hex": "#FFB86C",
			"fog_density": 0.0011, "fog_color_hex": "#E8B78C", "aerial_perspective": 0.36,
			"visibility_m": 1450.0, "rain_intensity": 0.0, "ambient_weather_spl_db": 44.0, "thunder_enabled": false,
		},
		"HIGHVELD_OVERCAST": {
			"sun_elevation_deg": 42.0, "sun_energy": 0.62, "sun_color_hex": "#CBD4DF",
			"fog_density": 0.0024, "fog_color_hex": "#99A3B2", "aerial_perspective": 0.48,
			"visibility_m": 950.0, "rain_intensity": 0.08, "ambient_weather_spl_db": 54.0, "thunder_enabled": false,
		},
		"HARARE_SUMMER_THUNDERSTORM": {
			"sun_elevation_deg": 28.0, "sun_energy": 0.28, "sun_color_hex": "#6E7F94",
			"fog_density": 0.0088, "fog_color_hex": "#525E73", "aerial_perspective": 0.78,
			"visibility_m": 210.0, "rain_intensity": 1.0, "ambient_weather_spl_db": 78.0, "thunder_enabled": true,
		},
		"POST_STORM_DRIZZLE": {
			"sun_elevation_deg": 32.0, "sun_energy": 0.55, "sun_color_hex": "#B7C6D6",
			"fog_density": 0.0042, "fog_color_hex": "#7D8B9C", "aerial_perspective": 0.56,
			"visibility_m": 520.0, "rain_intensity": 0.32, "ambient_weather_spl_db": 64.0, "thunder_enabled": false,
		},
		"DRY_WINTER_HAZE": {
			"sun_elevation_deg": 48.0, "sun_energy": 0.92, "sun_color_hex": "#E2C391",
			"fog_density": 0.0048, "fog_color_hex": "#D1B88F", "aerial_perspective": 0.65,
			"visibility_m": 680.0, "rain_intensity": 0.0, "ambient_weather_spl_db": 46.0, "thunder_enabled": false,
		},
	}
	_slickness_curve = [
		{"rain_intensity": 0.0, "slickness": 0.0, "road_friction": 1.0},
		{"rain_intensity": 0.25, "slickness": 0.42, "road_friction": 0.78},
		{"rain_intensity": 0.5, "slickness": 0.65, "road_friction": 0.68},
		{"rain_intensity": 0.75, "slickness": 0.78, "road_friction": 0.62},
		{"rain_intensity": 1.0, "slickness": 0.85, "road_friction": 0.58},
	]
	_visibility_curve = [
		{"rain_intensity": 0.0, "visibility_m": 1800.0, "fog_density": 0.0004},
		{"rain_intensity": 0.25, "visibility_m": 820.0, "fog_density": 0.0028},
		{"rain_intensity": 0.5, "visibility_m": 460.0, "fog_density": 0.0052},
		{"rain_intensity": 0.75, "visibility_m": 300.0, "fog_density": 0.0072},
		{"rain_intensity": 1.0, "visibility_m": 210.0, "fog_density": 0.0088},
	]
	_thunder_cfg = {
		"peak_spl_db": DEFAULT_THUNDER_PEAK_SPL_DB,
		"tt33_reference_spl_db": TT33_REFERENCE_SPL_DB,
		"mask_threshold_spl_db": TT33_REFERENCE_SPL_DB,
		"default_mask_window_s": DEFAULT_THUNDER_MASK_WINDOW_S,
		"min_mask_window_s": 1.4,
		"max_mask_window_s": 2.4,
		"decay_tail_s": DEFAULT_THUNDER_DECAY_TAIL_S,
		"lightning_flash_duration_s": 0.35,
		"lightning_to_thunder_min_s": 0.15,
		"lightning_to_thunder_max_s": 1.1,
		"storm_strike_min_interval_s": 7.0,
		"storm_strike_max_interval_s": 19.0,
	}

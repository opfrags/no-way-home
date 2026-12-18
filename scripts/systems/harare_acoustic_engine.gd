class_name HarareAcousticEngine
extends Node
## =============================================================================
## No Way Home — SYS-07: Field-Audio Ambience & Crowd Acoustic Engine
## -----------------------------------------------------------------------------
## Strict-typed Godot 4.3 acoustic masking engine for all 14 Harare districts
## (LOC-01 through LOC-14). Combines active field-audio layers using true
## logarithmic dB SPL summation:
##     L_total = 10 * log10(sum_i(10^(L_i / 10)))
##
## Acoustic layers:
##   1. District crowd noise floor (e.g. Mbare Musika, Copacabana, CBD, sub-zones)
##   2. Industrial hum floor (e.g. Graniteside 83 dB, Workington 85 dB)
##   3. Mount Pleasant (LOC-10) 94.0 dB choir bass crescendo cycle
##   4. ZESA blackout silence-to-12s-diesel-generator roar curve (+ 90s sabotage)
##   5. Weather & 168 dB thunderclap masking layer (bound to HarareWeatherDirector)
##   6. Dynamic transient masking layers registered at runtime
## =============================================================================

enum ZesaAudioPhase {
	GRID_NORMAL,
	BLACKOUT_DROP,
	SILENCE_BLIND_SPOT_12S,
	GENSET_CRANK_RAMP,
	GENSET_STEADY_ROAR,
	SABOTAGED_EXTENDED_SILENCE,
}

signal district_profile_loaded(district_id: String, district_name: String)
signal zesa_audio_phase_changed(new_phase: ZesaAudioPhase, phase_name: String, generator_spl_db: float)
signal choir_crescendo_changed(active: bool, spl_db: float)
signal ambient_spl_updated(total_spl_db: float, breakdown: Dictionary)
signal sound_masking_evaluated(event_name: String, masked: bool, effective_spl_db: float, ambient_spl_db: float)

const DEFAULT_ACOUSTICS_PATH: String = "res://data/audio/sys07_district_acoustics.json"
const LN10: float = 2.302585092994046
const TT33_UNSUPPRESSED_SPL_DB: float = 164.0
const CHOIR_PEAK_SPL_DB: float = 94.0

@export var acoustics_json_path: String = DEFAULT_ACOUSTICS_PATH
@export var initial_district_id: String = "LOC-01"
@export var auto_tick: bool = true
@export var time_of_day_hours: float = 14.0
@export var weather_director_path: NodePath = NodePath("")

var current_district_id: String = ""
var current_sub_zone_id: String = ""
var current_district_profile: Dictionary = {}

var _districts: Dictionary = {}
var _zesa_curve: Dictionary = {
	"grid_drop_duration_s": 0.35,
	"silence_blind_spot_s": 12.0,
	"genset_crank_duration_s": 3.5,
	"genset_ramp_to_roar_s": 5.5,
	"sabotaged_extended_silence_s": 90.0,
}

var _zesa_phase: ZesaAudioPhase = ZesaAudioPhase.GRID_NORMAL
var _zesa_phase_elapsed_s: float = 0.0
var _zesa_sabotaged_diesel: bool = false

var _choir_service_active: bool = true
var _choir_cycle_elapsed_s: float = 0.0
var _choir_manual_crescendo_remaining_s: float = 0.0
var _choir_was_crescendo: bool = false

var _weather_director: HarareWeatherDirector = null
var _extra_sources: Dictionary = {} # source_id -> {"spl_db": float, "remaining_s": float}
var _last_emitted_spl_db: float = -1.0


func _ready() -> void:
	add_to_group(&"harare_acoustic_engine")
	add_to_group(&"zesa_power_consumer")
	add_to_group(&"zesa_listener")
	load_acoustics_database(acoustics_json_path)
	if not weather_director_path.is_empty():
		var candidate: Node = get_node_or_null(weather_director_path)
		if candidate is HarareWeatherDirector:
			bind_weather_director(candidate as HarareWeatherDirector)
	if not initial_district_id.is_empty():
		load_district_profile(initial_district_id)


func _process(delta: float) -> void:
	if auto_tick:
		advance(delta)


## Pure dB SPL logarithmic energy summation: 10 * log10(sum(10^(dB / 10))).
static func combine_spl_db(levels_db: PackedFloat64Array) -> float:
	var energy_sum: float = 0.0
	for level: float in levels_db:
		if level > 0.0:
			energy_sum += pow(10.0, level / 10.0)
	if energy_sum <= 0.0:
		return 0.0
	return 10.0 * (log(energy_sum) / LN10)


## Free-field inverse-square SPL attenuation over distance (reference 1.0 m).
static func distance_attenuate_spl_db(source_spl_db: float, distance_m: float, reference_m: float = 1.0) -> float:
	if source_spl_db <= 0.0:
		return 0.0
	var safe_ref: float = maxf(0.1, reference_m)
	var safe_dist: float = maxf(safe_ref, distance_m)
	var loss_db: float = 20.0 * (log(safe_dist / safe_ref) / LN10)
	return maxf(0.0, source_spl_db - loss_db)


func load_acoustics_database(path: String) -> bool:
	_districts.clear()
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

	var curve_raw: Variant = root_dict.get("zesa_audio_curve", {})
	if curve_raw is Dictionary:
		var curve_dict: Dictionary = curve_raw as Dictionary
		for key_var: Variant in curve_dict.keys():
			_zesa_curve[String(key_var)] = float(curve_dict[key_var])

	var dist_raw: Variant = root_dict.get("districts", {})
	if dist_raw is Dictionary:
		var dist_dict: Dictionary = dist_raw as Dictionary
		for id_var: Variant in dist_dict.keys():
			var dist_id: String = String(id_var)
			var entry: Variant = dist_dict[id_var]
			if entry is Dictionary:
				_districts[dist_id] = (entry as Dictionary).duplicate(true)
	return not _districts.is_empty()


func load_district_profile(district_id: String, sub_zone_id: String = "") -> Dictionary:
	if not _districts.has(district_id):
		return {}
	current_district_id = district_id
	current_sub_zone_id = sub_zone_id
	current_district_profile = (_districts[district_id] as Dictionary).duplicate(true)
	_choir_cycle_elapsed_s = 0.0
	_choir_manual_crescendo_remaining_s = 0.0
	_choir_was_crescendo = false
	district_profile_loaded.emit(district_id, String(current_district_profile.get("name", district_id)))
	return current_district_profile


func set_sub_zone(sub_zone_id: String) -> void:
	current_sub_zone_id = sub_zone_id


func get_loaded_district_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for i: int in range(1, 15):
		var key: String = "LOC-%02d" % i
		if _districts.has(key):
			ids.append(key)
	for key_var: Variant in _districts.keys():
		var key_str: String = String(key_var)
		if not ids.has(key_str):
			ids.append(key_str)
	return ids


func has_district(district_id: String) -> bool:
	return _districts.has(district_id)


func bind_weather_director(director: HarareWeatherDirector) -> void:
	_weather_director = director


func bind_zesa_controller(zesa_controller: Node) -> void:
	if zesa_controller == null:
		return
	if zesa_controller.has_signal("blackout_started"):
		var cb_start: Callable = Callable(self, "_on_sys02_blackout_started")
		if not zesa_controller.is_connected("blackout_started", cb_start):
			zesa_controller.connect("blackout_started", cb_start)
	if zesa_controller.has_signal("blackout_ended"):
		var cb_end: Callable = Callable(self, "_on_sys02_blackout_ended")
		if not zesa_controller.is_connected("blackout_ended", cb_end):
			zesa_controller.connect("blackout_ended", cb_end)
	if zesa_controller.has_signal("generator_failed"):
		var cb_fail: Callable = Callable(self, "_on_sys02_generator_failed")
		if not zesa_controller.is_connected("generator_failed", cb_fail):
			zesa_controller.connect("generator_failed", cb_fail)


func set_time_of_day_hours(hours: float) -> void:
	time_of_day_hours = fposmod(hours, 24.0)


func set_choir_service_active(active: bool) -> void:
	_choir_service_active = active
	if not active:
		_choir_manual_crescendo_remaining_s = 0.0


func trigger_choir_crescendo(duration_s: float = 9.5) -> void:
	if not _is_choir_district() or _is_zesa_unpowered():
		return
	_choir_service_active = true
	_choir_manual_crescendo_remaining_s = maxf(0.5, duration_s)
	_evaluate_choir_signal()


func trigger_zesa_blackout(sabotaged_diesel: bool = false) -> void:
	_zesa_sabotaged_diesel = sabotaged_diesel
	_choir_manual_crescendo_remaining_s = 0.0
	_set_zesa_phase(ZesaAudioPhase.BLACKOUT_DROP)


func restore_zesa_grid() -> void:
	_zesa_sabotaged_diesel = false
	_set_zesa_phase(ZesaAudioPhase.GRID_NORMAL)


## SYS-02 ZesaGridController consumer hook.
func set_district_power(district_id: String, powered: bool) -> void:
	if district_id != current_district_id and not district_id.is_empty():
		return
	if powered:
		if _zesa_phase == ZesaAudioPhase.SILENCE_BLIND_SPOT_12S or _zesa_phase == ZesaAudioPhase.BLACKOUT_DROP:
			_set_zesa_phase(ZesaAudioPhase.GENSET_CRANK_RAMP)
		elif _zesa_phase == ZesaAudioPhase.SABOTAGED_EXTENDED_SILENCE:
			restore_zesa_grid()
	else:
		trigger_zesa_blackout(_zesa_sabotaged_diesel)


func register_acoustic_source(source_id: String, spl_db: float, duration_s: float = -1.0) -> void:
	if source_id.is_empty():
		return
	_extra_sources[source_id] = {
		"spl_db": maxf(0.0, spl_db),
		"remaining_s": duration_s,
	}


func unregister_acoustic_source(source_id: String) -> void:
	_extra_sources.erase(source_id)


func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	_advance_zesa_curve(delta)
	_advance_choir_cycle(delta)
	_advance_extra_sources(delta)

	var total_spl: float = get_combined_ambient_spl_db()
	if absf(total_spl - _last_emitted_spl_db) >= 0.25:
		_last_emitted_spl_db = total_spl
		ambient_spl_updated.emit(total_spl, get_layer_breakdown_db())


func get_zesa_audio_phase() -> ZesaAudioPhase:
	return _zesa_phase


func get_zesa_audio_phase_name() -> String:
	match _zesa_phase:
		ZesaAudioPhase.GRID_NORMAL:
			return "GRID_NORMAL"
		ZesaAudioPhase.BLACKOUT_DROP:
			return "BLACKOUT_DROP"
		ZesaAudioPhase.SILENCE_BLIND_SPOT_12S:
			return "SILENCE_BLIND_SPOT_12S"
		ZesaAudioPhase.GENSET_CRANK_RAMP:
			return "GENSET_CRANK_RAMP"
		ZesaAudioPhase.GENSET_STEADY_ROAR:
			return "GENSET_STEADY_ROAR"
		ZesaAudioPhase.SABOTAGED_EXTENDED_SILENCE:
			return "SABOTAGED_EXTENDED_SILENCE"
	return "UNKNOWN"


func is_zesa_silence_window_active() -> bool:
	return _zesa_phase == ZesaAudioPhase.SILENCE_BLIND_SPOT_12S or _zesa_phase == ZesaAudioPhase.SABOTAGED_EXTENDED_SILENCE


func is_generator_roar_active() -> bool:
	return _zesa_phase == ZesaAudioPhase.GENSET_STEADY_ROAR or (_zesa_phase == ZesaAudioPhase.GENSET_CRANK_RAMP and get_generator_roar_spl_db() >= 68.0)


func get_crowd_noise_floor_db() -> float:
	if current_district_profile.is_empty():
		return 0.0
	var base_db: float = 0.0
	var sub_zones_raw: Variant = current_district_profile.get("sub_zones", {})
	if not current_sub_zone_id.is_empty() and sub_zones_raw is Dictionary:
		var sub_dict: Dictionary = sub_zones_raw as Dictionary
		if sub_dict.has(current_sub_zone_id):
			base_db = float(sub_dict[current_sub_zone_id])
	if base_db <= 0.0:
		var day_db: float = float(current_district_profile.get("day_crowd_db", 60.0))
		var night_db: float = float(current_district_profile.get("night_crowd_db", 50.0))
		var day_weight: float = _compute_day_weight(time_of_day_hours)
		base_db = lerpf(night_db, day_db, day_weight)
	if _zesa_phase != ZesaAudioPhase.GRID_NORMAL:
		base_db += float(current_district_profile.get("zesa_blackout_crowd_delta_db", -5.0))
	return maxf(0.0, base_db)


func get_industrial_hum_spl_db() -> float:
	if current_district_profile.is_empty():
		return 0.0
	var base_hum: float = float(current_district_profile.get("industrial_hum_db", 0.0))
	match _zesa_phase:
		ZesaAudioPhase.GRID_NORMAL:
			return base_hum
		ZesaAudioPhase.BLACKOUT_DROP:
			var drop_dur: float = maxf(0.05, float(_zesa_curve.get("grid_drop_duration_s", 0.35)))
			return lerpf(base_hum, 0.0, clampf(_zesa_phase_elapsed_s / drop_dur, 0.0, 1.0))
		ZesaAudioPhase.SILENCE_BLIND_SPOT_12S, ZesaAudioPhase.SABOTAGED_EXTENDED_SILENCE:
			return 0.0
		ZesaAudioPhase.GENSET_CRANK_RAMP:
			return maxf(0.0, base_hum - 14.0)
		ZesaAudioPhase.GENSET_STEADY_ROAR:
			return maxf(0.0, base_hum - 6.0)
	return base_hum


func get_grid_hum_spl_db() -> float:
	if current_district_profile.is_empty():
		return 0.0
	var grid_db: float = float(current_district_profile.get("grid_hum_db", 45.0))
	if _zesa_phase == ZesaAudioPhase.GRID_NORMAL:
		return grid_db
	if _zesa_phase == ZesaAudioPhase.BLACKOUT_DROP:
		var drop_dur: float = maxf(0.05, float(_zesa_curve.get("grid_drop_duration_s", 0.35)))
		return lerpf(grid_db, 0.0, clampf(_zesa_phase_elapsed_s / drop_dur, 0.0, 1.0))
	return 0.0


func get_generator_roar_spl_db() -> float:
	if current_district_profile.is_empty():
		return 0.0
	var roar_db: float = float(current_district_profile.get("generator_roar_db", 82.0))
	match _zesa_phase:
		ZesaAudioPhase.GENSET_STEADY_ROAR:
			return roar_db
		ZesaAudioPhase.GENSET_CRANK_RAMP:
			var crank_s: float = maxf(0.1, float(_zesa_curve.get("genset_crank_duration_s", 3.5)))
			var ramp_s: float = maxf(0.1, float(_zesa_curve.get("genset_ramp_to_roar_s", 5.5)))
			if _zesa_phase_elapsed_s <= crank_s:
				var crank_t: float = clampf(_zesa_phase_elapsed_s / crank_s, 0.0, 1.0)
				return lerpf(58.0, roar_db - 6.0, crank_t)
			var ramp_t: float = clampf((_zesa_phase_elapsed_s - crank_s) / ramp_s, 0.0, 1.0)
			return lerpf(roar_db - 6.0, roar_db, ramp_t)
		_:
			return 0.0


func get_choir_bass_spl_db() -> float:
	if not _is_choir_district():
		return 0.0
	var cfg: Dictionary = current_district_profile["choir_bass"] as Dictionary
	if not _choir_service_active:
		return float(cfg.get("quiet_interval_db", 46.0))
	if _is_zesa_unpowered():
		return float(cfg.get("blackout_acoustic_only_db", 52.0))
	if _choir_manual_crescendo_remaining_s > 0.0:
		return float(cfg.get("peak_spl_db", CHOIR_PEAK_SPL_DB))
	var window_s: float = float(cfg.get("crescendo_window_s", 9.5))
	if _choir_cycle_elapsed_s < window_s:
		return float(cfg.get("peak_spl_db", CHOIR_PEAK_SPL_DB))
	return float(cfg.get("ambient_service_db", 68.0))


func is_choir_masking_active() -> bool:
	if not _is_choir_district() or _is_zesa_unpowered():
		return false
	var cfg: Dictionary = current_district_profile["choir_bass"] as Dictionary
	var threshold: float = float(cfg.get("masking_threshold_db", 82.0))
	return get_choir_bass_spl_db() >= threshold


func get_layer_breakdown_db() -> Dictionary:
	var weather_ambient_db: float = 0.0
	var thunder_db: float = 0.0
	if _weather_director != null:
		weather_ambient_db = maxf(0.0, _weather_director.current_ambient_weather_spl_db)
		thunder_db = maxf(0.0, _weather_director.get_current_thunderclap_spl_db())

	var extra_levels: PackedFloat64Array = PackedFloat64Array()
	for src_var: Variant in _extra_sources.values():
		if src_var is Dictionary:
			extra_levels.append(float((src_var as Dictionary).get("spl_db", 0.0)))
	var extra_db: float = combine_spl_db(extra_levels)

	return {
		"crowd_db": get_crowd_noise_floor_db(),
		"industrial_hum_db": get_industrial_hum_spl_db(),
		"grid_hum_db": get_grid_hum_spl_db(),
		"generator_roar_db": get_generator_roar_spl_db(),
		"choir_bass_db": get_choir_bass_spl_db(),
		"weather_ambient_db": weather_ambient_db,
		"thunderclap_db": thunder_db,
		"extra_sources_db": extra_db,
	}


func get_combined_ambient_spl_db() -> float:
	var breakdown: Dictionary = get_layer_breakdown_db()
	var levels: PackedFloat64Array = PackedFloat64Array([
		float(breakdown["crowd_db"]),
		float(breakdown["industrial_hum_db"]),
		float(breakdown["grid_hum_db"]),
		float(breakdown["generator_roar_db"]),
		float(breakdown["choir_bass_db"]),
		float(breakdown["weather_ambient_db"]),
		float(breakdown["thunderclap_db"]),
		float(breakdown["extra_sources_db"]),
	])
	return combine_spl_db(levels)


## Primary masking API for weapon and stealth controllers.
func evaluate_sound_masking(event_spl_db: float, event_name: String = "", distance_to_listener_m: float = 1.0, masking_margin_db: float = 0.0) -> Dictionary:
	var effective_spl: float = distance_attenuate_spl_db(event_spl_db, distance_to_listener_m, 1.0)
	var breakdown: Dictionary = get_layer_breakdown_db()
	var ambient_spl: float = get_combined_ambient_spl_db()
	var snr_db: float = effective_spl - ambient_spl
	var masked: bool = (ambient_spl + masking_margin_db) >= effective_spl

	var thunder_masked: bool = float(breakdown["thunderclap_db"]) + masking_margin_db >= effective_spl and float(breakdown["thunderclap_db"]) > 0.0
	var generator_masked: bool = float(breakdown["generator_roar_db"]) + masking_margin_db >= effective_spl and float(breakdown["generator_roar_db"]) > 0.0
	var choir_masked: bool = float(breakdown["choir_bass_db"]) + masking_margin_db >= effective_spl and is_choir_masking_active()
	var industrial_masked: bool = float(breakdown["industrial_hum_db"]) + masking_margin_db >= effective_spl and float(breakdown["industrial_hum_db"]) > 0.0
	var crowd_masked: bool = float(breakdown["crowd_db"]) + masking_margin_db >= effective_spl and float(breakdown["crowd_db"]) > 0.0

	var sources: PackedStringArray = PackedStringArray()
	if thunder_masked:
		sources.append("thunderclap")
	if choir_masked:
		sources.append("mount_pleasant_choir_bass")
	if generator_masked:
		sources.append("zesa_diesel_generator")
	if industrial_masked:
		sources.append("industrial_hum")
	if crowd_masked:
		sources.append("district_crowd")
	if masked and sources.is_empty():
		sources.append("combined_ambient")

	sound_masking_evaluated.emit(event_name, masked, effective_spl, ambient_spl)
	return {
		"event_name": event_name,
		"district_id": current_district_id,
		"source_spl_db": event_spl_db,
		"effective_spl_db": effective_spl,
		"ambient_spl_db": ambient_spl,
		"snr_db": snr_db,
		"masked": masked,
		"masking_sources": sources,
		"thunderclap_masked": thunder_masked,
		"generator_masked": generator_masked,
		"choir_masked": choir_masked,
	}


## Weapon controller shortcut (default 164.0 dB TT-33 / unsuppressed gunshot).
func is_gunshot_masked(gunshot_spl_db: float = TT33_UNSUPPRESSED_SPL_DB, distance_to_listener_m: float = 1.0) -> bool:
	var result: Dictionary = evaluate_sound_masking(gunshot_spl_db, "gunshot", distance_to_listener_m, 0.0)
	return bool(result.get("masked", false))


## Stealth controller shortcut (footsteps, lockpicking, thermal drill, suppressed sidearm).
func is_stealth_action_masked(action_spl_db: float, action_name: String = "stealth_action", distance_to_listener_m: float = 1.0) -> bool:
	var result: Dictionary = evaluate_sound_masking(action_spl_db, action_name, distance_to_listener_m, 0.0)
	return bool(result.get("masked", false))


func _advance_zesa_curve(delta: float) -> void:
	if _zesa_phase == ZesaAudioPhase.GRID_NORMAL or _zesa_phase == ZesaAudioPhase.GENSET_STEADY_ROAR:
		return
	_zesa_phase_elapsed_s += delta
	match _zesa_phase:
		ZesaAudioPhase.BLACKOUT_DROP:
			var drop_s: float = float(_zesa_curve.get("grid_drop_duration_s", 0.35))
			if _zesa_phase_elapsed_s >= drop_s:
				_set_zesa_phase(ZesaAudioPhase.SILENCE_BLIND_SPOT_12S)
		ZesaAudioPhase.SILENCE_BLIND_SPOT_12S:
			var blind_s: float = float(_zesa_curve.get("silence_blind_spot_s", 12.0))
			if _zesa_phase_elapsed_s >= blind_s:
				if _zesa_sabotaged_diesel:
					_set_zesa_phase(ZesaAudioPhase.SABOTAGED_EXTENDED_SILENCE)
				else:
					_set_zesa_phase(ZesaAudioPhase.GENSET_CRANK_RAMP)
		ZesaAudioPhase.GENSET_CRANK_RAMP:
			var total_ramp_s: float = float(_zesa_curve.get("genset_crank_duration_s", 3.5)) + float(_zesa_curve.get("genset_ramp_to_roar_s", 5.5))
			if _zesa_phase_elapsed_s >= total_ramp_s:
				_set_zesa_phase(ZesaAudioPhase.GENSET_STEADY_ROAR)
		ZesaAudioPhase.SABOTAGED_EXTENDED_SILENCE:
			var ext_s: float = float(_zesa_curve.get("sabotaged_extended_silence_s", 90.0))
			if _zesa_phase_elapsed_s >= ext_s:
				restore_zesa_grid()


func _advance_choir_cycle(delta: float) -> void:
	if not _is_choir_district():
		return
	var cfg: Dictionary = current_district_profile["choir_bass"] as Dictionary
	if _choir_manual_crescendo_remaining_s > 0.0:
		_choir_manual_crescendo_remaining_s = maxf(0.0, _choir_manual_crescendo_remaining_s - delta)
	elif _choir_service_active and not _is_zesa_unpowered():
		var cycle_s: float = maxf(4.0, float(cfg.get("crescendo_cycle_s", 24.0)))
		_choir_cycle_elapsed_s = fposmod(_choir_cycle_elapsed_s + delta, cycle_s)
	_evaluate_choir_signal()


func _advance_extra_sources(delta: float) -> void:
	var expired: PackedStringArray = PackedStringArray()
	for id_var: Variant in _extra_sources.keys():
		var id_str: String = String(id_var)
		var entry: Dictionary = _extra_sources[id_var] as Dictionary
		var rem: float = float(entry.get("remaining_s", -1.0))
		if rem >= 0.0:
			rem -= delta
			entry["remaining_s"] = rem
			if rem <= 0.0:
				expired.append(id_str)
	for id_str: String in expired:
		_extra_sources.erase(id_str)


func _set_zesa_phase(new_phase: ZesaAudioPhase) -> void:
	_zesa_phase = new_phase
	_zesa_phase_elapsed_s = 0.0
	zesa_audio_phase_changed.emit(_zesa_phase, get_zesa_audio_phase_name(), get_generator_roar_spl_db())
	_evaluate_choir_signal()


func _evaluate_choir_signal() -> void:
	var active: bool = is_choir_masking_active()
	if active != _choir_was_crescendo:
		_choir_was_crescendo = active
		choir_crescendo_changed.emit(active, get_choir_bass_spl_db())


func _is_choir_district() -> bool:
	if current_district_profile.is_empty() or not current_district_profile.has("choir_bass"):
		return false
	var choir_raw: Variant = current_district_profile["choir_bass"]
	return (choir_raw is Dictionary) and bool((choir_raw as Dictionary).get("enabled", false))


func _is_zesa_unpowered() -> bool:
	return _zesa_phase == ZesaAudioPhase.BLACKOUT_DROP or _zesa_phase == ZesaAudioPhase.SILENCE_BLIND_SPOT_12S or _zesa_phase == ZesaAudioPhase.SABOTAGED_EXTENDED_SILENCE


func _compute_day_weight(hours: float) -> float:
	if hours >= 7.0 and hours <= 18.0:
		return 1.0
	if hours >= 22.0 or hours <= 5.0:
		return 0.0
	if hours > 5.0 and hours < 7.0:
		return (hours - 5.0) / 2.0
	return 1.0 - ((hours - 18.0) / 4.0)


func _on_sys02_blackout_started(district_id: String, _duration_s: float, _reason: String) -> void:
	if district_id == current_district_id or district_id.is_empty():
		trigger_zesa_blackout(_zesa_sabotaged_diesel)


func _on_sys02_blackout_ended(district_id: String, _reason: String) -> void:
	if district_id == current_district_id or district_id.is_empty():
		restore_zesa_grid()


func _on_sys02_generator_failed(district_id: String, _genset_id: String, _reason: String) -> void:
	if district_id == current_district_id or district_id.is_empty():
		_zesa_sabotaged_diesel = true
		_set_zesa_phase(ZesaAudioPhase.SABOTAGED_EXTENDED_SILENCE)

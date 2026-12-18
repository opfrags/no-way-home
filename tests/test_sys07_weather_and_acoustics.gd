extends SceneTree
## =============================================================================
## Headless regression test for SYS-07 — Dynamic Harare Weather, Field-Audio
## Ambience & Crowd Acoustic Engine.
## Run: godot --headless --path . --script res://tests/test_sys07_weather_and_acoustics.gd
## =============================================================================

const WeatherScript: Script = preload("res://scripts/systems/harare_weather_director.gd")
const AcousticScript: Script = preload("res://scripts/systems/harare_acoustic_engine.gd")
const SystemScene: PackedScene = preload("res://scenes/systems/harare_weather_and_acoustics.tscn")

var _pass_count: int = 0
var _fail_count: int = 0


func _check(ok: bool, label: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if ok:
		_pass_count += 1
	else:
		_fail_count += 1


func _approx(a: float, b: float, tol: float = 0.05) -> bool:
	return absf(a - b) <= tol


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== SYS-07 Harare Weather & Acoustic Engine Tests ===")

	# ------------------------------------------------------------------
	# A. Pure dB SPL logarithmic summation & distance attenuation math
	# ------------------------------------------------------------------
	var eq_pair: float = AcousticScript.combine_spl_db(PackedFloat64Array([70.0, 70.0]))
	_check(_approx(eq_pair, 73.0103, 0.01), "A1 combine_spl_db(70, 70) == 73.01 dB")

	var dom_pair: float = AcousticScript.combine_spl_db(PackedFloat64Array([94.0, 60.0]))
	_check(_approx(dom_pair, 94.0017, 0.01), "A2 combine_spl_db(94, 60) == 94.00 dB")

	var triple: float = AcousticScript.combine_spl_db(PackedFloat64Array([80.0, 80.0, 80.0]))
	_check(_approx(triple, 84.7712, 0.01), "A3 combine_spl_db(80, 80, 80) == 84.77 dB")

	var empty_db: float = AcousticScript.combine_spl_db(PackedFloat64Array([0.0, -5.0]))
	_check(_approx(empty_db, 0.0, 0.001), "A4 combine_spl_db ignores non-positive levels")

	var atten_10m: float = AcousticScript.distance_attenuate_spl_db(100.0, 10.0, 1.0)
	_check(_approx(atten_10m, 80.0, 0.01), "A5 distance_attenuate_spl_db(100 dB @ 10m) == 80.0 dB")

	# ------------------------------------------------------------------
	# B. Weather Director: Highveld presets, curves & thunderclap masking
	# ------------------------------------------------------------------
	var weather: HarareWeatherDirector = WeatherScript.new() as HarareWeatherDirector
	weather.name = "TestWeatherDirector"
	weather.auto_tick = false
	weather.auto_storm_strikes = false
	root.add_child(weather)

	_check(weather.get_loaded_preset_names().size() >= 6, "B1 loaded all 6 Harare weather presets")

	weather.set_weather_preset(HarareWeatherDirector.WeatherPreset.HIGHVELD_CLEAR_SUN, true)
	_check(_approx(weather.current_road_friction, 1.0, 0.01) and _approx(weather.current_rain_slickness, 0.0, 0.01), "B2 Highveld clear sun has dry tarmac friction 1.0")
	_check(_approx(weather.current_visibility_m, 1800.0, 5.0), "B3 Highveld clear sun visibility == 1800m")

	weather.set_weather_preset(HarareWeatherDirector.WeatherPreset.HIGHVELD_GOLDEN_HOUR, true)
	_check(_approx(weather.current_sun_elevation_deg, 14.0, 0.5) and _approx(weather.current_visibility_m, 1450.0, 5.0), "B4 Highveld golden hour sun elevation 14 deg & 1450m visibility")

	weather.set_weather_preset(HarareWeatherDirector.WeatherPreset.HARARE_SUMMER_THUNDERSTORM, true)
	_check(_approx(weather.current_rain_slickness, 0.85, 0.02) and _approx(weather.current_road_friction, 0.58, 0.02), "B5 Summer thunderstorm rain slickness 0.85 & friction 0.58")
	_check(_approx(weather.current_visibility_m, 210.0, 5.0), "B6 Summer thunderstorm visibility drops to 210m")

	var mid_slick: float = weather.evaluate_rain_slickness(0.5)
	var mid_vis: float = weather.evaluate_visibility_m(0.5)
	_check(_approx(mid_slick, 0.65, 0.02) and _approx(mid_vis, 460.0, 5.0), "B7 rain slickness & visibility curves interpolate at 0.5 intensity")

	_check(not weather.can_thunder_mask_shot(164.0), "B8 TT-33 164 dB shot NOT masked before thunderclap")
	weather.trigger_thunderclap(168.0, 1.85)
	_check(weather.is_thunderclap_masking_active(), "B9 thunderclap masking window opens immediately")
	_check(weather.can_thunder_mask_shot(164.0), "B10 thunderclap masks 164 dB TT-33 unsuppressed gunshot")
	weather.advance(1.0)
	_check(weather.is_thunderclap_masking_active() and weather.can_thunder_mask_shot(164.0), "B11 thunderclap still masks TT-33 at t=1.0s inside 1.85s window")
	weather.advance(3.6)
	_check(not weather.is_thunderclap_masking_active() and not weather.can_thunder_mask_shot(164.0), "B12 thunderclap window closes & decays cleanly after tail")

	# ------------------------------------------------------------------
	# C. Acoustic Engine: All 14 Harare Districts (LOC-01..LOC-14)
	# ------------------------------------------------------------------
	var acoustics: HarareAcousticEngine = AcousticScript.new() as HarareAcousticEngine
	acoustics.name = "TestAcousticEngine"
	acoustics.auto_tick = false
	acoustics.bind_weather_director(weather)
	root.add_child(acoustics)

	var district_ids: PackedStringArray = acoustics.get_loaded_district_ids()
	_check(district_ids.size() == 14, "C1 loaded exactly 14 Harare districts (LOC-01..LOC-14)")
	var all_present: bool = true
	for i: int in range(1, 15):
		var loc_id: String = "LOC-%02d" % i
		if not acoustics.has_district(loc_id):
			all_present = false
	_check(all_present, "C2 every district ID LOC-01 through LOC-14 exists in acoustics DB")

	# Reset weather to clear sun so district floors are isolated
	weather.set_weather_preset(HarareWeatherDirector.WeatherPreset.HIGHVELD_CLEAR_SUN, true)
	acoustics.set_time_of_day_hours(13.0)

	# Copacabana (LOC-01) & Mbare Musika (LOC-03) crowd floors
	acoustics.load_district_profile("LOC-01", "copacabana_rank")
	_check(_approx(acoustics.get_crowd_noise_floor_db(), 78.0, 0.1), "C3 LOC-01 Copacabana crowd floor == 78.0 dB")

	acoustics.load_district_profile("LOC-03", "musika_wholesale")
	_check(_approx(acoustics.get_crowd_noise_floor_db(), 74.0, 0.1), "C4 LOC-03 Mbare Musika crowd floor == 74.0 dB")
	_check(acoustics.is_stealth_action_masked(66.0, "footsteps_sprint"), "C5 Mbare ambient masks 66 dB sprint footsteps")

	# Graniteside (LOC-04) & Workington (LOC-05) industrial hum
	acoustics.load_district_profile("LOC-04")
	_check(_approx(acoustics.get_industrial_hum_spl_db(), 83.0, 0.1), "C6 LOC-04 Graniteside industrial hum == 83.0 dB")

	acoustics.load_district_profile("LOC-05")
	_check(_approx(acoustics.get_industrial_hum_spl_db(), 85.0, 0.1), "C7 LOC-05 Workington industrial hum == 85.0 dB")
	_check(acoustics.is_stealth_action_masked(74.0, "lockpick_vault"), "C8 Workington industrial hum masks 74 dB vault lockpicking")

	# ------------------------------------------------------------------
	# D. Mount Pleasant (LOC-10) 94 dB Choir Bass Masking Layer
	# ------------------------------------------------------------------
	acoustics.load_district_profile("LOC-10")
	acoustics.trigger_choir_crescendo(9.5)
	_check(_approx(acoustics.get_choir_bass_spl_db(), 94.0, 0.1) and acoustics.is_choir_masking_active(), "D1 LOC-10 choir bass crescendo reaches 94.0 dB")
	var drill_eval: Dictionary = acoustics.evaluate_sound_masking(88.0, "thermal_drill_low")
	_check(bool(drill_eval["masked"]) and bool(drill_eval["choir_masked"]), "D2 94 dB choir bass masks 88 dB thermal drill")
	_check(acoustics.is_stealth_action_masked(92.0, "suppressed_cz75_mk1"), "D3 94 dB choir bass masks 92 dB suppressed CZ-75")
	_check(not acoustics.is_gunshot_masked(164.0), "D4 94 dB choir bass does NOT mask 164 dB unsuppressed TT-33")

	# Thunderclap + LOC-10 masks TT-33
	weather.set_weather_preset(HarareWeatherDirector.WeatherPreset.HARARE_SUMMER_THUNDERSTORM, true)
	weather.trigger_thunderclap(168.0, 1.85)
	var tt33_eval: Dictionary = acoustics.evaluate_sound_masking(164.0, "tt33_unsuppressed")
	_check(bool(tt33_eval["masked"]) and bool(tt33_eval["thunderclap_masked"]), "D5 active thunderclap masks 164 dB TT-33 via acoustic engine API")
	weather.advance(5.0)
	weather.set_weather_preset(HarareWeatherDirector.WeatherPreset.HIGHVELD_CLEAR_SUN, true)

	# ------------------------------------------------------------------
	# E. ZESA Blackout Silence-to-12s-Diesel-Generator Roar Curve
	# ------------------------------------------------------------------
	acoustics.load_district_profile("LOC-01")
	_check(acoustics.get_zesa_audio_phase() == HarareAcousticEngine.ZesaAudioPhase.GRID_NORMAL, "E1 starts in GRID_NORMAL")
	acoustics.trigger_zesa_blackout(false)
	_check(acoustics.get_zesa_audio_phase() == HarareAcousticEngine.ZesaAudioPhase.BLACKOUT_DROP, "E2 enters BLACKOUT_DROP on grid trip")

	acoustics.advance(0.4)
	_check(acoustics.get_zesa_audio_phase() == HarareAcousticEngine.ZesaAudioPhase.SILENCE_BLIND_SPOT_12S, "E3 enters 12s SILENCE_BLIND_SPOT_12S after 0.35s drop")
	_check(acoustics.is_zesa_silence_window_active() and _approx(acoustics.get_generator_roar_spl_db(), 0.0, 0.01), "E4 generator SPL is 0.0 dB during 12s ZESA silence window")

	acoustics.advance(11.5)
	_check(acoustics.get_zesa_audio_phase() == HarareAcousticEngine.ZesaAudioPhase.SILENCE_BLIND_SPOT_12S, "E5 still silent at 11.5s into 12s ZESA blind spot")

	acoustics.advance(0.6)
	_check(acoustics.get_zesa_audio_phase() == HarareAcousticEngine.ZesaAudioPhase.GENSET_CRANK_RAMP, "E6 diesel generator begins crank/ramp right after 12.0s")

	acoustics.advance(9.5)
	_check(acoustics.get_zesa_audio_phase() == HarareAcousticEngine.ZesaAudioPhase.GENSET_STEADY_ROAR, "E7 reaches GENSET_STEADY_ROAR after crank+ramp")
	_check(_approx(acoustics.get_generator_roar_spl_db(), 84.0, 0.1) and acoustics.is_generator_roar_active(), "E8 LOC-01 steady diesel generator roar == 84.0 dB")
	var gen_mask: Dictionary = acoustics.evaluate_sound_masking(74.0, "lockpick_vault")
	_check(bool(gen_mask["masked"]) and bool(gen_mask["generator_masked"]), "E9 steady diesel generator roar masks 74 dB vault lockpicking")

	# Sabotaged diesel -> 90s extended silence
	acoustics.restore_zesa_grid()
	acoustics.trigger_zesa_blackout(true)
	acoustics.advance(0.4)
	acoustics.advance(12.1)
	_check(acoustics.get_zesa_audio_phase() == HarareAcousticEngine.ZesaAudioPhase.SABOTAGED_EXTENDED_SILENCE, "E10 sabotaged diesel enters 90s SABOTAGED_EXTENDED_SILENCE after 12s")
	_check(_approx(acoustics.get_generator_roar_spl_db(), 0.0, 0.01), "E11 sabotaged diesel produces 0.0 dB generator output")

	# ------------------------------------------------------------------
	# F. Scene instantiation & wiring smoke check
	# ------------------------------------------------------------------
	var scene_root: Node = SystemScene.instantiate()
	root.add_child(scene_root)
	var sc_weather: Node = scene_root.get_node_or_null("HarareWeatherDirector")
	var sc_acoustics: Node = scene_root.get_node_or_null("HarareAcousticEngine")
	_check(sc_weather is HarareWeatherDirector and sc_acoustics is HarareAcousticEngine, "F1 harare_weather_and_acoustics.tscn instantiates both directors")

	print("SYS-07 Tests complete: %d passed, %d failed" % [_pass_count, _fail_count])
	if _fail_count == 0:
		print("SYS07_WEATHER_AND_ACOUSTICS_TEST_OK")
		quit(0)
	else:
		quit(1)

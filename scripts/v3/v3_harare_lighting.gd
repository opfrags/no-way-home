extends Node3D
class_name V3HarareLighting
## V3HarareLighting — Authentic Harare Highveld (1,490m) Sky, Lighting & Streetlight Controller
## Built for No Way Home (Game Version 3, Godot 4.3).
##
## Features:
## - Highveld (1,490m altitude, -17.83 deg S) ProceduralSkyMaterial + WorldEnvironment
##   + DirectionalLight3D (SunLight & MoonLight) tuned for natural, glare-free lighting.
## - Laptop-friendly ACES Filmic tonemapping (exposure 0.95, white 6.0, glow disabled,
##   SDFGI/SSIL/SSR/SSAO/volumetric fog disabled, 220m blended directional shadows).
## - 4 curated presets cycled cleanly with [T]:
##     0: "Morning (08:30)"       — Sun 0.95, crisp warm highveld morning
##     1: "Harare Noon (13:00)"   — Sun 1.15, natural balanced highveld midday
##     2: "Golden Dusk (17:45)"   — Sun 0.85, warm highveld sunset + streetlights on
##     3: "Harare Night (21:00)"  — Moon 0.20, clear highveld night + full streetlights
## - Optional slow continuous day/night cycle toggled with [Shift+T] or `toggle_auto_cycle()`.
## - Automatic warm, low-glare streetlight & building-window emissive control for nodes in
##   `"harare_streetlights"` and `"harare_windows"` (shadows disabled on streetlights for FPS).

## Emitted whenever the active preset or time-of-day phase changes.
signal time_of_day_changed(preset_name: String, is_night: bool)
## Emitted when streetlights switch between off (day) and on (dusk/night).
signal streetlights_toggled(enabled: bool)
## Emitted when streetlight/window intensity changes significantly (0.0 .. 1.0).
signal streetlight_intensity_changed(intensity: float)
## Emitted when the optional slow continuous day/night cycle is toggled.
signal auto_cycle_toggled(enabled: bool)

enum Preset {
	MORNING = 0,
	HARARE_NOON = 1,
	GOLDEN_DUSK = 2,
	HARARE_NIGHT = 3,
}

const PRESET_MORNING := "Morning (08:30)"
const PRESET_NOON := "Harare Noon (13:00)"
const PRESET_DUSK := "Golden Dusk (17:45)"
const PRESET_NIGHT := "Harare Night (21:00)"

const GROUP_STREETLIGHTS := &"harare_streetlights"
const GROUP_WINDOWS := &"harare_windows"
const META_BASE_LIGHT_ENERGY := &"_v3_harare_base_light_energy"

## Harare geographic latitude (approx. 17.83 deg South) for authentic northern solar arc.
@export_range(-90.0, 90.0, 0.01) var latitude_deg: float = -17.8292
## Initial preset applied on _ready().
@export var initial_preset: Preset = Preset.HARARE_NOON
## Enable keyboard hotkeys: [T] cycles presets, [Shift+T] toggles slow day/night cycle.
@export var enable_hotkeys: bool = true
## Smooth blend duration in seconds when cycling presets with [T] (0.0 for instant snap).
@export_range(0.0, 5.0, 0.05) var preset_transition_seconds: float = 1.15

@export_group("Optional Slow Day/Night Cycle")
## When true, time advances continuously and smoothly interpolates between Harare keyframes.
@export var auto_cycle_enabled: bool = false
## Real-world minutes for a full 24-hour Harare cycle when auto_cycle_enabled is true.
@export_range(1.0, 1440.0, 1.0) var day_length_minutes: float = 48.0
## Current in-game clock in 24-hour decimal hours (0.0 .. 24.0).
@export_range(0.0, 24.0, 0.01) var time_of_day_hours: float = 13.0

@export_group("Scene References")
@export var world_environment: WorldEnvironment
@export var sun_light: DirectionalLight3D
@export var moon_light: DirectionalLight3D

@export_group("Streetlights & Windows (Low-Glare Pools)")
## Warm sodium/LED color for low-glare streetlight pools.
@export var warm_streetlight_color: Color = Color(1.0, 0.82, 0.56, 1.0)
## Maximum streetlight Omni/Spot light energy so characters never blow out under lamps.
@export_range(0.2, 4.0, 0.05) var max_streetlight_energy: float = 1.65
## Maximum specular response on streetlights to prevent harsh character shine.
@export_range(0.0, 1.0, 0.05) var streetlight_specular: float = 0.20
## Warm sodium/amber emissive tint applied to building windows at dusk/night.
@export var warm_window_color: Color = Color(1.0, 0.78, 0.46, 1.0)
## Maximum emissive multiplier for lenses and windows (prevents harsh glare).
@export_range(0.2, 3.0, 0.05) var max_emissive_energy: float = 1.35
## Master grid power toggle (supports future ZESA load-shedding integration).
@export var grid_powered: bool = true

## Curated Harare Highveld (1,490m) lighting presets — balanced & glare-free.
const PRESET_CONFIGS: Array[Dictionary] = [
	{
		"name": PRESET_MORNING,
		"hour": 8.5,
		"is_night": false,
		"sun_pitch_deg": -31.0,
		"sun_yaw_deg": 68.0,
		"sun_color": Color(1.0, 0.93, 0.84, 1.0),
		"sun_energy": 0.95,
		"moon_pitch_deg": -25.0,
		"moon_yaw_deg": -112.0,
		"moon_color": Color(0.66, 0.77, 0.95, 1.0),
		"moon_energy": 0.0,
		"sky_top": Color(0.17, 0.43, 0.78, 1.0),
		"sky_horizon": Color(0.82, 0.77, 0.69, 1.0),
		"sky_curve": 0.16,
		"ground_bottom": Color(0.18, 0.15, 0.12, 1.0),
		"ground_horizon": Color(0.54, 0.48, 0.42, 1.0),
		"sun_angle_max": 24.0,
		"sun_curve": 0.14,
		"sky_energy": 0.95,
		"ambient_sky_contribution": 0.65,
		"ambient_color": Color(0.72, 0.78, 0.86, 1.0),
		"ambient_energy": 0.55,
		"exposure": 0.95,
		"fog_color": Color(0.80, 0.76, 0.69, 1.0),
		"fog_density": 0.00050,
		"fog_depth_begin": 55.0,
		"fog_depth_end": 480.0,
		"fog_aerial_perspective": 0.30,
		"fog_sun_scatter": 0.22,
		"fog_sky_affect": 0.20,
		"streetlight_intensity": 0.0,
		"window_emissive_intensity": 0.0,
	},
	{
		"name": PRESET_NOON,
		"hour": 13.0,
		"is_night": false,
		"sun_pitch_deg": -64.0,
		"sun_yaw_deg": 18.0,
		"sun_color": Color(1.0, 0.97, 0.92, 1.0),
		"sun_energy": 1.15,
		"moon_pitch_deg": -20.0,
		"moon_yaw_deg": -162.0,
		"moon_color": Color(0.66, 0.77, 0.95, 1.0),
		"moon_energy": 0.0,
		"sky_top": Color(0.13, 0.39, 0.80, 1.0),
		"sky_horizon": Color(0.66, 0.79, 0.91, 1.0),
		"sky_curve": 0.15,
		"ground_bottom": Color(0.20, 0.16, 0.13, 1.0),
		"ground_horizon": Color(0.52, 0.50, 0.47, 1.0),
		"sun_angle_max": 20.0,
		"sun_curve": 0.12,
		"sky_energy": 1.0,
		"ambient_sky_contribution": 0.65,
		"ambient_color": Color(0.74, 0.81, 0.90, 1.0),
		"ambient_energy": 0.55,
		"exposure": 0.95,
		"fog_color": Color(0.75, 0.80, 0.86, 1.0),
		"fog_density": 0.00030,
		"fog_depth_begin": 80.0,
		"fog_depth_end": 620.0,
		"fog_aerial_perspective": 0.35,
		"fog_sun_scatter": 0.14,
		"fog_sky_affect": 0.16,
		"streetlight_intensity": 0.0,
		"window_emissive_intensity": 0.0,
	},
	{
		"name": PRESET_DUSK,
		"hour": 17.75,
		"is_night": false,
		"sun_pitch_deg": -9.0,
		"sun_yaw_deg": -74.0,
		"sun_color": Color(1.0, 0.64, 0.36, 1.0),
		"sun_energy": 0.85,
		"moon_pitch_deg": -24.0,
		"moon_yaw_deg": 106.0,
		"moon_color": Color(0.62, 0.74, 0.94, 1.0),
		"moon_energy": 0.03,
		"sky_top": Color(0.18, 0.23, 0.45, 1.0),
		"sky_horizon": Color(0.92, 0.52, 0.28, 1.0),
		"sky_curve": 0.19,
		"ground_bottom": Color(0.12, 0.09, 0.08, 1.0),
		"ground_horizon": Color(0.46, 0.30, 0.22, 1.0),
		"sun_angle_max": 32.0,
		"sun_curve": 0.16,
		"sky_energy": 0.88,
		"ambient_sky_contribution": 0.65,
		"ambient_color": Color(0.68, 0.48, 0.38, 1.0),
		"ambient_energy": 0.52,
		"exposure": 0.95,
		"fog_color": Color(0.80, 0.52, 0.36, 1.0),
		"fog_density": 0.00060,
		"fog_depth_begin": 45.0,
		"fog_depth_end": 420.0,
		"fog_aerial_perspective": 0.38,
		"fog_sun_scatter": 0.35,
		"fog_sky_affect": 0.24,
		"streetlight_intensity": 0.72,
		"window_emissive_intensity": 0.68,
	},
	{
		"name": PRESET_NIGHT,
		"hour": 21.0,
		"is_night": true,
		"sun_pitch_deg": 24.0,
		"sun_yaw_deg": -115.0,
		"sun_color": Color(0.10, 0.12, 0.20, 1.0),
		"sun_energy": 0.0,
		"moon_pitch_deg": -48.0,
		"moon_yaw_deg": 32.0,
		"moon_color": Color(0.64, 0.76, 0.95, 1.0),
		"moon_energy": 0.20,
		"sky_top": Color(0.018, 0.028, 0.068, 1.0),
		"sky_horizon": Color(0.075, 0.088, 0.138, 1.0),
		"sky_curve": 0.22,
		"ground_bottom": Color(0.025, 0.025, 0.035, 1.0),
		"ground_horizon": Color(0.06, 0.058, 0.075, 1.0),
		"sun_angle_max": 12.0,
		"sun_curve": 0.15,
		"sky_energy": 0.42,
		"ambient_sky_contribution": 0.65,
		"ambient_color": Color(0.18, 0.23, 0.34, 1.0),
		"ambient_energy": 0.42,
		"exposure": 0.95,
		"fog_color": Color(0.08, 0.095, 0.145, 1.0),
		"fog_density": 0.00048,
		"fog_depth_begin": 50.0,
		"fog_depth_end": 350.0,
		"fog_aerial_perspective": 0.18,
		"fog_sun_scatter": 0.04,
		"fog_sky_affect": 0.18,
		"streetlight_intensity": 1.0,
		"window_emissive_intensity": 1.0,
	},
]

var _env: Environment
var _sky_material: ProceduralSkyMaterial

var _current_preset_index: int = Preset.HARARE_NOON
var _current_preset_name: String = PRESET_NOON
var _is_night: bool = false
var _streetlights_on: bool = false
var _current_streetlight_intensity: float = -1.0
var _current_window_intensity: float = -1.0

var _active_state: Dictionary = {}
var _transition_from: Dictionary = {}
var _transition_to: Dictionary = {}
var _transition_elapsed: float = 0.0
var _transitioning: bool = false

## Cached base emission energies keyed by material instance_id so shared materials never drift.
var _base_material_emissions: Dictionary = {}
## Explicitly registered building-window materials for instant dusk/night warm glow control.
var _registered_window_materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	_resolve_scene_nodes()
	_enforce_laptop_friendly_environment()
	_connect_tree_signals()

	_current_preset_index = clampi(int(initial_preset), 0, PRESET_CONFIGS.size() - 1)
	var cfg := PRESET_CONFIGS[_current_preset_index]
	_active_state = cfg.duplicate(true)
	time_of_day_hours = float(cfg["hour"])
	_apply_state(_active_state, true)
	_emit_phase_if_needed(String(cfg["name"]), bool(cfg["is_night"]), true)
	call_deferred("_refresh_all_streetlights_and_windows")


func _unhandled_input(event: InputEvent) -> void:
	if not enable_hotkeys:
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_T:
			if key_event.ctrl_pressed or key_event.alt_pressed or key_event.meta_pressed:
				return
			if key_event.shift_pressed:
				toggle_auto_cycle()
			else:
				cycle_preset()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _transitioning:
		_transition_elapsed += delta
		var t := 1.0
		if preset_transition_seconds > 0.001:
			t = clampf(_transition_elapsed / preset_transition_seconds, 0.0, 1.0)
		var eased := t * t * (3.0 - 2.0 * t)
		_active_state = _lerp_states(_transition_from, _transition_to, eased)
		_apply_state(_active_state, false)
		if t >= 1.0:
			_transitioning = false
			_active_state = _transition_to.duplicate(true)
			_apply_state(_active_state, true)
		return

	if auto_cycle_enabled:
		var hours_per_second := 24.0 / (maxf(day_length_minutes, 1.0) * 60.0)
		time_of_day_hours = fposmod(time_of_day_hours + delta * hours_per_second, 24.0)
		_active_state = _sample_cycle_state(time_of_day_hours)
		_apply_state(_active_state, false)
		var phase_info := _classify_hour(time_of_day_hours)
		_emit_phase_if_needed(String(phase_info["name"]), bool(phase_info["is_night"]), false)


## Cycles cleanly to the next curated Harare preset (Morning -> Noon -> Golden Dusk -> Night).
func cycle_preset() -> void:
	var next_index := (_current_preset_index + 1) % PRESET_CONFIGS.size()
	set_preset(next_index, preset_transition_seconds > 0.0)


## Applies a specific preset by enum/index (0..3). Pauses auto-cycle so the chosen look holds.
func set_preset(preset_index: int, smooth: bool = true) -> void:
	var clamped := clampi(preset_index, 0, PRESET_CONFIGS.size() - 1)
	if auto_cycle_enabled:
		set_auto_cycle_enabled(false)

	_current_preset_index = clamped
	var target := PRESET_CONFIGS[clamped]
	time_of_day_hours = float(target["hour"])

	if smooth and preset_transition_seconds > 0.001 and not _active_state.is_empty():
		_transition_from = _active_state.duplicate(true)
		_transition_to = target.duplicate(true)
		_transition_elapsed = 0.0
		_transitioning = true
	else:
		_transitioning = false
		_active_state = target.duplicate(true)
		_apply_state(_active_state, true)

	_emit_phase_if_needed(String(target["name"]), bool(target["is_night"]), false)


## Applies a preset by exact name (case-insensitive substring match supported).
func set_preset_by_name(preset_name: String, smooth: bool = true) -> bool:
	var needle := preset_name.strip_edges().to_lower()
	for i in range(PRESET_CONFIGS.size()):
		var candidate := String(PRESET_CONFIGS[i]["name"]).to_lower()
		if candidate == needle or candidate.begins_with(needle):
			set_preset(i, smooth)
			return true
	return false


## Toggles the optional slow continuous day/night cycle.
func toggle_auto_cycle() -> void:
	set_auto_cycle_enabled(not auto_cycle_enabled)


## Explicitly enables or disables the slow continuous day/night cycle.
func set_auto_cycle_enabled(enabled: bool) -> void:
	if auto_cycle_enabled == enabled:
		return
	auto_cycle_enabled = enabled
	if auto_cycle_enabled:
		_transitioning = false
	auto_cycle_toggled.emit(auto_cycle_enabled)


## Sets the Harare power grid state (e.g. for ZESA load-shedding events) and refreshes lights.
func set_grid_powered(powered: bool) -> void:
	if grid_powered == powered:
		return
	grid_powered = powered
	_apply_streetlights_and_windows(
		float(_active_state.get("streetlight_intensity", 0.0)),
		float(_active_state.get("window_emissive_intensity", 0.0)),
		true
	)


## Registers a shared building-window StandardMaterial3D so its warm glow tracks dusk & night.
func register_building_window_material(
	mat: StandardMaterial3D,
	base_emission_energy: float = 1.25,
	custom_warm_color: Color = Color(-1.0, -1.0, -1.0, 1.0)
) -> void:
	if mat == null:
		return
	var mat_id := mat.get_instance_id()
	_base_material_emissions[mat_id] = clampf(base_emission_energy, 0.1, max_emissive_energy)
	if custom_warm_color.r >= 0.0:
		mat.emission = custom_warm_color
	elif mat.emission == Color.BLACK:
		mat.emission = warm_window_color
	if not _registered_window_materials.has(mat):
		_registered_window_materials.append(mat)
	_apply_material_emissive(mat, _effective_intensity(float(_active_state.get("window_emissive_intensity", 0.0))))


## Returns the currently active preset name (e.g., "Harare Noon (13:00)").
func get_current_preset_name() -> String:
	return _current_preset_name


## Returns true when the current lighting state is nighttime.
func is_night() -> bool:
	return _is_night


## Returns true when streetlights are currently illuminated (Golden Dusk or Harare Night).
func are_streetlights_on() -> bool:
	return _streetlights_on


## Returns the current streetlight intensity in [0.0, 1.0].
func get_streetlight_intensity() -> float:
	return maxf(_current_streetlight_intensity, 0.0)


## Returns all 4 curated preset names in cycle order.
func get_preset_names() -> PackedStringArray:
	var names := PackedStringArray()
	for cfg in PRESET_CONFIGS:
		names.append(String(cfg["name"]))
	return names


func _resolve_scene_nodes() -> void:
	if world_environment == null:
		world_environment = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if sun_light == null:
		sun_light = get_node_or_null("SunLight") as DirectionalLight3D
	if moon_light == null:
		moon_light = get_node_or_null("MoonLight") as DirectionalLight3D

	if world_environment != null and world_environment.environment != null:
		_env = world_environment.environment
		if _env.sky != null:
			_sky_material = _env.sky.sky_material as ProceduralSkyMaterial


func _enforce_laptop_friendly_environment() -> void:
	if _env != null:
		# ACES Filmic tonemapping tuned for natural, glare-free character & world rendering.
		_env.tonemap_mode = Environment.TONE_MAPPER_ACES
		_env.tonemap_exposure = 0.95
		_env.tonemap_white = 6.0
		# Disable glow/bloom so bright surfaces and characters never blow out or shine.
		_env.glow_enabled = false
		_env.glow_bloom = 0.0
		_env.glow_intensity = 0.0
		# Explicitly disable heavy GI/SSR/volumetrics for smooth laptop FPS.
		_env.sdfgi_enabled = false
		_env.ssil_enabled = false
		_env.ssr_enabled = false
		_env.ssao_enabled = false
		_env.volumetric_fog_enabled = false
		# Subtle distance-based atmospheric fog.
		_env.fog_enabled = true
		_env.fog_mode = Environment.FOG_MODE_DEPTH

	if sun_light != null:
		sun_light.light_specular = 0.35
		sun_light.shadow_enabled = true
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.directional_shadow_max_distance = 220.0
		sun_light.directional_shadow_blend_splits = true
		sun_light.directional_shadow_fade_start = 0.85

	if moon_light != null:
		moon_light.light_specular = 0.20
		moon_light.shadow_enabled = true
		moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		moon_light.directional_shadow_max_distance = 120.0
		moon_light.directional_shadow_blend_splits = true


func _connect_tree_signals() -> void:
	var tree := get_tree()
	if tree != null and not tree.node_added.is_connected(_on_tree_node_added):
		tree.node_added.connect(_on_tree_node_added)


func _on_tree_node_added(node: Node) -> void:
	if not is_inside_tree():
		return
	if node.is_in_group(GROUP_STREETLIGHTS):
		call_deferred("_sync_single_streetlight_node", node)
	elif node.is_in_group(GROUP_WINDOWS):
		call_deferred("_sync_single_window_node", node)


func _refresh_all_streetlights_and_windows() -> void:
	if not is_inside_tree():
		return
	_apply_streetlights_and_windows(
		float(_active_state.get("streetlight_intensity", 0.0)),
		float(_active_state.get("window_emissive_intensity", 0.0)),
		true
	)


func _sync_single_streetlight_node(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var eff := _effective_intensity(float(_active_state.get("streetlight_intensity", 0.0)))
	_apply_to_streetlight_node(node, eff, eff > 0.02)


func _sync_single_window_node(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var eff := _effective_intensity(float(_active_state.get("window_emissive_intensity", 0.0)))
	_apply_to_window_node(node, eff, eff > 0.02)


func _apply_state(state: Dictionary, force_lights: bool) -> void:
	var sun_energy := float(state["sun_energy"])
	var moon_energy := float(state["moon_energy"])

	if sun_light != null:
		sun_light.rotation_degrees = Vector3(
			float(state["sun_pitch_deg"]),
			float(state["sun_yaw_deg"]),
			0.0
		)
		sun_light.light_color = state["sun_color"] as Color
		sun_light.light_energy = sun_energy
		sun_light.visible = sun_energy > 0.01

	if moon_light != null:
		moon_light.rotation_degrees = Vector3(
			float(state["moon_pitch_deg"]),
			float(state["moon_yaw_deg"]),
			0.0
		)
		moon_light.light_color = state["moon_color"] as Color
		moon_light.light_energy = moon_energy
		moon_light.visible = moon_energy > 0.01

	if _sky_material != null:
		_sky_material.sky_top_color = state["sky_top"] as Color
		_sky_material.sky_horizon_color = state["sky_horizon"] as Color
		_sky_material.sky_curve = float(state["sky_curve"])
		_sky_material.ground_bottom_color = state["ground_bottom"] as Color
		_sky_material.ground_horizon_color = state["ground_horizon"] as Color
		_sky_material.sun_angle_max = float(state["sun_angle_max"])
		_sky_material.sun_curve = float(state["sun_curve"])
		_sky_material.sky_energy_multiplier = float(state["sky_energy"])

	if _env != null:
		_env.ambient_light_sky_contribution = float(state["ambient_sky_contribution"])
		_env.ambient_light_color = state["ambient_color"] as Color
		_env.ambient_light_energy = float(state["ambient_energy"])
		_env.tonemap_exposure = float(state["exposure"])
		_env.fog_light_color = state["fog_color"] as Color
		_env.fog_density = float(state["fog_density"])
		_env.fog_depth_begin = float(state["fog_depth_begin"])
		_env.fog_depth_end = float(state["fog_depth_end"])
		_env.fog_aerial_perspective = float(state["fog_aerial_perspective"])
		_env.fog_sun_scatter = float(state["fog_sun_scatter"])
		_env.fog_sky_affect = float(state["fog_sky_affect"])

	_apply_streetlights_and_windows(
		float(state["streetlight_intensity"]),
		float(state["window_emissive_intensity"]),
		force_lights
	)


func _effective_intensity(raw_intensity: float) -> float:
	if not grid_powered:
		return 0.0
	return clampf(raw_intensity, 0.0, 1.0)


func _apply_streetlights_and_windows(
	raw_streetlight: float,
	raw_window: float,
	force: bool
) -> void:
	var street_eff := _effective_intensity(raw_streetlight)
	var window_eff := _effective_intensity(raw_window)

	var street_changed := force or absf(street_eff - _current_streetlight_intensity) >= 0.015
	var window_changed := force or absf(window_eff - _current_window_intensity) >= 0.015

	if not street_changed and not window_changed:
		return

	_current_streetlight_intensity = street_eff
	_current_window_intensity = window_eff

	var should_be_on := street_eff > 0.02
	var toggled := should_be_on != _streetlights_on
	_streetlights_on = should_be_on

	var tree := get_tree()
	if tree != null:
		if street_changed:
			for node in tree.get_nodes_in_group(GROUP_STREETLIGHTS):
				_apply_to_streetlight_node(node, street_eff, should_be_on)
		if window_changed:
			for node in tree.get_nodes_in_group(GROUP_WINDOWS):
				_apply_to_window_node(node, window_eff, window_eff > 0.02)

	if window_changed:
		var alive_mats: Array[StandardMaterial3D] = []
		for mat in _registered_window_materials:
			if is_instance_valid(mat):
				_apply_material_emissive(mat, window_eff)
				alive_mats.append(mat)
		_registered_window_materials = alive_mats

	if toggled:
		streetlights_toggled.emit(_streetlights_on)
	if street_changed:
		streetlight_intensity_changed.emit(_current_streetlight_intensity)


func _apply_to_streetlight_node(node: Node, intensity: float, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	if node.has_method("set_streetlight_intensity"):
		node.call("set_streetlight_intensity", intensity)
	if node.has_method("set_dusk_active"):
		node.call("set_dusk_active", enabled)
	if node.has_method("set_grid_powered"):
		node.call("set_grid_powered", enabled and grid_powered)

	_apply_lights_and_emissives_recursive(node, intensity, enabled, false)


func _apply_to_window_node(node: Node, intensity: float, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	if node.has_method("set_window_emissive"):
		node.call("set_window_emissive", intensity)
	if node.has_method("set_dusk_active"):
		node.call("set_dusk_active", enabled)

	_apply_lights_and_emissives_recursive(node, intensity, enabled, true)


func _apply_lights_and_emissives_recursive(
	node: Node,
	intensity: float,
	enabled: bool,
	force_window_emission: bool
) -> void:
	if node is Light3D and not (node is DirectionalLight3D):
		var light := node as Light3D
		# Disable shadow casting on streetlights for high laptop FPS.
		light.shadow_enabled = false
		# Keep warm, low-glare pools so characters never shine or blow out under lamps.
		light.light_specular = minf(light.light_specular, streetlight_specular)
		if not light.has_meta(META_BASE_LIGHT_ENERGY):
			var clamped_base := clampf(light.light_energy, 0.25, max_streetlight_energy)
			light.set_meta(META_BASE_LIGHT_ENERGY, clamped_base)
			if light.light_color == Color.WHITE:
				light.light_color = warm_streetlight_color
		var base_energy := float(light.get_meta(META_BASE_LIGHT_ENERGY))
		light.light_energy = base_energy * intensity
		light.visible = enabled

	if node is MeshInstance3D:
		var mesh_inst := node as MeshInstance3D
		_apply_mesh_emissives(mesh_inst, intensity, force_window_emission)

	for child in node.get_children():
		_apply_lights_and_emissives_recursive(child, intensity, enabled, force_window_emission)


func _apply_mesh_emissives(
	mesh_inst: MeshInstance3D,
	intensity: float,
	force_window_emission: bool
) -> void:
	if mesh_inst.material_override is StandardMaterial3D:
		var ov_mat := mesh_inst.material_override as StandardMaterial3D
		if force_window_emission or ov_mat.emission_enabled or _base_material_emissions.has(ov_mat.get_instance_id()):
			_apply_material_emissive(ov_mat, intensity, force_window_emission)

	var surface_count := mesh_inst.get_surface_override_material_count()
	for i in range(surface_count):
		var mat := mesh_inst.get_surface_override_material(i)
		if mat == null and mesh_inst.mesh != null and i < mesh_inst.mesh.get_surface_count():
			mat = mesh_inst.mesh.surface_get_material(i)
		if mat is StandardMaterial3D:
			var std_mat := mat as StandardMaterial3D
			if force_window_emission or std_mat.emission_enabled or _base_material_emissions.has(std_mat.get_instance_id()):
				_apply_material_emissive(std_mat, intensity, force_window_emission)


func _apply_material_emissive(
	mat: StandardMaterial3D,
	intensity: float,
	force_warm_color: bool = false
) -> void:
	var mat_id := mat.get_instance_id()
	if not _base_material_emissions.has(mat_id):
		var base_val := mat.emission_energy_multiplier
		if base_val <= 0.01:
			base_val = 1.25
		_base_material_emissions[mat_id] = minf(base_val, max_emissive_energy)
	var base_energy := float(_base_material_emissions[mat_id])
	if force_warm_color and mat.emission == Color.BLACK:
		mat.emission = warm_window_color
	mat.emission_enabled = intensity > 0.01
	mat.emission_energy_multiplier = base_energy * intensity


func _emit_phase_if_needed(preset_name: String, night_flag: bool, force: bool) -> void:
	if not force and preset_name == _current_preset_name and night_flag == _is_night:
		return
	_current_preset_name = preset_name
	_is_night = night_flag
	time_of_day_changed.emit(_current_preset_name, _is_night)


func _classify_hour(hour: float) -> Dictionary:
	if hour >= 5.5 and hour < 10.5:
		return {"name": PRESET_MORNING, "is_night": false}
	elif hour >= 10.5 and hour < 16.5:
		return {"name": PRESET_NOON, "is_night": false}
	elif hour >= 16.5 and hour < 19.0:
		return {"name": PRESET_DUSK, "is_night": false}
	return {"name": PRESET_NIGHT, "is_night": true}


func _sample_cycle_state(hour: float) -> Dictionary:
	# Keyframes sorted around the 24-hour Harare clock:
	# 08:30 Morning -> 13:00 Harare Noon -> 17:45 Golden Dusk -> 21:00 Harare Night -> wraps to 08:30.
	var count := PRESET_CONFIGS.size()
	var prev_idx := count - 1
	var next_idx := 0

	for i in range(count):
		var h_i := float(PRESET_CONFIGS[i]["hour"])
		var h_next := float(PRESET_CONFIGS[(i + 1) % count]["hour"])
		if i < count - 1:
			if hour >= h_i and hour < h_next:
				prev_idx = i
				next_idx = i + 1
				break
		else:
			if hour >= h_i or hour < h_next:
				prev_idx = i
				next_idx = 0
				break

	var a := PRESET_CONFIGS[prev_idx]
	var b := PRESET_CONFIGS[next_idx]
	var h_a := float(a["hour"])
	var h_b := float(b["hour"])
	var span := fposmod(h_b - h_a, 24.0)
	var elapsed := fposmod(hour - h_a, 24.0)
	var t := clampf(elapsed / maxf(span, 0.001), 0.0, 1.0)
	var smooth_t := t * t * (3.0 - 2.0 * t)
	return _lerp_states(a, b, smooth_t)


func _lerp_states(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	out["name"] = b["name"] if t >= 0.5 else a["name"]
	out["is_night"] = b["is_night"] if t >= 0.5 else a["is_night"]

	var float_keys := [
		"sun_pitch_deg", "sun_energy",
		"moon_pitch_deg", "moon_energy",
		"sky_curve", "sun_angle_max", "sun_curve", "sky_energy",
		"ambient_sky_contribution", "ambient_energy", "exposure",
		"fog_density", "fog_depth_begin", "fog_depth_end",
		"fog_aerial_perspective", "fog_sun_scatter", "fog_sky_affect",
		"streetlight_intensity", "window_emissive_intensity",
	]
	for key in float_keys:
		out[key] = lerpf(float(a[key]), float(b[key]), t)

	# Shortest-arc angular lerp for yaw so the sun/moon never spin backward.
	out["sun_yaw_deg"] = rad_to_deg(lerp_angle(deg_to_rad(float(a["sun_yaw_deg"])), deg_to_rad(float(b["sun_yaw_deg"])), t))
	out["moon_yaw_deg"] = rad_to_deg(lerp_angle(deg_to_rad(float(a["moon_yaw_deg"])), deg_to_rad(float(b["moon_yaw_deg"])), t))

	var color_keys := [
		"sun_color", "moon_color",
		"sky_top", "sky_horizon", "ground_bottom", "ground_horizon",
		"ambient_color", "fog_color",
	]
	for key in color_keys:
		out[key] = (a[key] as Color).lerp(b[key] as Color, t)

	return out

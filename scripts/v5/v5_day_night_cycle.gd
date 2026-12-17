class_name V5DayNightCycle
extends Node
## =============================================================================
## No Way Home (V5) — Harare Highveld Day-Night & Dynamic Atmosphere Controller
## -----------------------------------------------------------------------------
## Harmonizes with V5HarareLighting by binding to and smoothly driving the
## existing DirectionalLight3D ("HighveldAfternoonSun") and WorldEnvironment
## ("HarareWorldEnvironment") rather than spawning conflicting duplicate lights.
##
## Features:
##   - 4 signature Harare Highveld (1,490m altitude) presets:
##       0: 08:00 — Harare Morning
##       1: 13:00 — Highveld Midday
##       2: 17:15 — Harare Golden Hour (Default)
##       3: 21:00 — Joina City Night
##   - Crisp cerulean-cobalt zenith Color(0.14, 0.34, 0.68), warm sunlit
##     horizon (midday Color(0.86, 0.78, 0.68); golden hour Color(0.95, 0.68, 0.42)),
##     warm African earth/terracotta ground bounce Color(0.36, 0.28, 0.22),
##     zero-overexposure ACES grading (exposure=0.88, white=6.0, contrast=1.08,
##     saturation=1.12), and subtle warm dusty-amber depth haze (density=0.0014,
##     aerial_perspective=0.35).
##   - Smooth 1.5s cubic transition on [T] preset cycling + on-screen clock toast.
##   - [Shift+T] toggles continuous live 24-hour Harare sun & atmosphere flow.
##   - Dual-tier Godot 4.3 renderer safety (OpenGL3 Compatibility + Forward+):
##     zero Godot 4.4+ APIs, Forward+-only volumetric fog gated safely.
## =============================================================================

signal preset_changed(preset_id: String, preset_index: int, display_label: String)
signal time_of_day_updated(hour_24: float, formatted_time: String, preset_id: String)
signal live_progression_toggled(enabled: bool)

const DEFAULT_PRESET_INDEX: int = 2 # 17:15 — Harare Golden Hour

const PRESETS: Array[Dictionary] = [
	{
		"id": "morning",
		"hour": 8.0,
		"name": "Harare Morning",
		"toast": "08:00 — Harare Morning",
		"sun_rot_deg": Vector3(-24.0, 72.0, 0.0),
		"sun_energy": 1.60,
		"sun_color": Color(1.0, 0.92, 0.78),
		"sun_angular_distance": 0.70,
		"ambient_color": Color(0.54, 0.68, 0.86),
		"ambient_energy": 0.56,
		"ambient_sky_contribution": 0.68,
		"exposure": 0.88,
		"tonemap_white": 6.0,
		"adjustment_contrast": 1.08,
		"adjustment_saturation": 1.12,
		"glow_intensity": 0.30,
		"glow_bloom": 0.05,
		"glow_hdr_threshold": 1.35,
		"fog_color": Color(0.86, 0.79, 0.68),
		"fog_light_energy": 0.82,
		"fog_density": 0.0016,
		"fog_sun_scatter": 0.40,
		"fog_sky_affect": 0.28,
		"fog_aerial_perspective": 0.35,
		"sky_top": Color(0.14, 0.36, 0.70),
		"sky_mid": Color(0.46, 0.64, 0.82),
		"sky_horizon": Color(0.90, 0.78, 0.62),
		"ground_horizon": Color(0.64, 0.50, 0.38),
		"ground_bottom": Color(0.36, 0.28, 0.22),
		"sun_core_color": Color(1.0, 0.95, 0.84),
		"sun_halo_color": Color(1.0, 0.84, 0.56),
		"cloud_lit_color": Color(0.98, 0.90, 0.78),
		"cloud_shadow_color": Color(0.42, 0.48, 0.60),
		"cloud_coverage": 0.32,
		"sun_disc_size": 0.019,
		"sky_energy": 1.02,
		"vol_fog_density": 0.0042,
		"vol_fog_albedo": Color(0.88, 0.82, 0.72),
		"vol_fog_emission": Color(0.14, 0.12, 0.09),
		"vol_fog_emission_energy": 0.03,
		"shadow_max_distance": 220.0,
	},
	{
		"id": "midday",
		"hour": 13.0,
		"name": "Highveld Midday",
		"toast": "13:00 — Highveld Midday",
		"sun_rot_deg": Vector3(-58.0, -24.0, 0.0),
		"sun_energy": 1.75,
		"sun_color": Color(1.0, 0.941, 0.839), # #FFF0D6 warm Harare sunlight
		"sun_angular_distance": 0.55,
		"ambient_color": Color(0.56, 0.70, 0.88), # Subtle cool Highveld sky bounce
		"ambient_energy": 0.58,
		"ambient_sky_contribution": 0.70,
		"exposure": 0.88,
		"tonemap_white": 6.0,
		"adjustment_contrast": 1.08,
		"adjustment_saturation": 1.12,
		"glow_intensity": 0.28,
		"glow_bloom": 0.04,
		"glow_hdr_threshold": 1.42,
		"fog_color": Color(0.86, 0.78, 0.66), # Warm dusty-amber Highveld haze
		"fog_light_energy": 0.82,
		"fog_density": 0.0014,
		"fog_sun_scatter": 0.35,
		"fog_sky_affect": 0.25,
		"fog_aerial_perspective": 0.35,
		"sky_top": Color(0.14, 0.34, 0.68), # Deep cerulean-cobalt Highveld zenith
		"sky_mid": Color(0.38, 0.58, 0.82),
		"sky_horizon": Color(0.86, 0.78, 0.68), # Warm sunlit midday horizon
		"ground_horizon": Color(0.66, 0.52, 0.40),
		"ground_bottom": Color(0.36, 0.28, 0.22), # Warm African earth/terracotta bounce
		"sun_core_color": Color(1.0, 0.96, 0.88),
		"sun_halo_color": Color(1.0, 0.90, 0.72),
		"cloud_lit_color": Color(0.98, 0.95, 0.90),
		"cloud_shadow_color": Color(0.48, 0.56, 0.68),
		"cloud_coverage": 0.24,
		"sun_disc_size": 0.017,
		"sky_energy": 1.02,
		"vol_fog_density": 0.0032,
		"vol_fog_albedo": Color(0.88, 0.82, 0.72),
		"vol_fog_emission": Color(0.12, 0.11, 0.09),
		"vol_fog_emission_energy": 0.03,
		"shadow_max_distance": 240.0,
	},
	{
		"id": "golden_hour",
		"hour": 17.25,
		"name": "Harare Golden Hour",
		"toast": "17:15 — Harare Golden Hour",
		"sun_rot_deg": Vector3(-22.0, -64.0, 0.0),
		"sun_energy": 1.75,
		"sun_color": Color(1.0, 0.941, 0.839), # #FFF0D6 warm Harare sunlight
		"sun_angular_distance": 0.75,
		"ambient_color": Color(0.52, 0.64, 0.84), # Subtle cool Highveld sky bounce
		"ambient_energy": 0.58,
		"ambient_sky_contribution": 0.65,
		"exposure": 0.88,
		"tonemap_white": 6.0,
		"adjustment_contrast": 1.08,
		"adjustment_saturation": 1.12,
		"glow_intensity": 0.32,
		"glow_bloom": 0.05,
		"glow_hdr_threshold": 1.35,
		"fog_color": Color(0.88, 0.77, 0.62), # Warm dusty-amber Highveld haze
		"fog_light_energy": 0.82,
		"fog_density": 0.0014,
		"fog_sun_scatter": 0.45,
		"fog_sky_affect": 0.28,
		"fog_aerial_perspective": 0.35,
		"sky_top": Color(0.14, 0.34, 0.68), # Deep cerulean-cobalt Highveld zenith
		"sky_mid": Color(0.68, 0.58, 0.56),
		"sky_horizon": Color(0.95, 0.68, 0.42), # Warm sunlit golden-hour horizon
		"ground_horizon": Color(0.68, 0.50, 0.36),
		"ground_bottom": Color(0.36, 0.28, 0.22), # Warm African earth/terracotta bounce
		"sun_core_color": Color(1.0, 0.941, 0.839),
		"sun_halo_color": Color(1.0, 0.76, 0.40),
		"cloud_lit_color": Color(0.98, 0.78, 0.54),
		"cloud_shadow_color": Color(0.34, 0.34, 0.44),
		"cloud_coverage": 0.38,
		"sun_disc_size": 0.020,
		"sky_energy": 1.00,
		"vol_fog_density": 0.0040,
		"vol_fog_albedo": Color(0.90, 0.80, 0.66),
		"vol_fog_emission": Color(0.16, 0.12, 0.08),
		"vol_fog_emission_energy": 0.04,
		"shadow_max_distance": 220.0,
	},
	{
		"id": "night",
		"hour": 21.0,
		"name": "Joina City Night",
		"toast": "21:00 — Joina City Night",
		"sun_rot_deg": Vector3(-42.0, -135.0, 0.0),
		"sun_energy": 0.36,
		"sun_color": Color(0.56, 0.68, 0.94),
		"sun_angular_distance": 1.10,
		"ambient_color": Color(0.10, 0.14, 0.28),
		"ambient_energy": 0.34,
		"ambient_sky_contribution": 0.48,
		"exposure": 0.92,
		"tonemap_white": 6.0,
		"adjustment_contrast": 1.10,
		"adjustment_saturation": 1.12,
		"glow_intensity": 0.88,
		"glow_bloom": 0.22,
		"glow_hdr_threshold": 0.85,
		"fog_color": Color(0.08, 0.09, 0.16),
		"fog_light_energy": 0.42,
		"fog_density": 0.0022,
		"fog_sun_scatter": 0.15,
		"fog_sky_affect": 0.36,
		"fog_aerial_perspective": 0.35,
		"sky_top": Color(0.02, 0.03, 0.09),
		"sky_mid": Color(0.05, 0.07, 0.17),
		"sky_horizon": Color(0.11, 0.13, 0.24),
		"ground_horizon": Color(0.08, 0.07, 0.10),
		"ground_bottom": Color(0.06, 0.05, 0.05),
		"sun_core_color": Color(0.84, 0.90, 1.0),
		"sun_halo_color": Color(0.28, 0.38, 0.65),
		"cloud_lit_color": Color(0.18, 0.22, 0.36),
		"cloud_shadow_color": Color(0.04, 0.05, 0.10),
		"cloud_coverage": 0.30,
		"sun_disc_size": 0.015,
		"sky_energy": 0.78,
		"vol_fog_density": 0.0068,
		"vol_fog_albedo": Color(0.18, 0.22, 0.36),
		"vol_fog_emission": Color(0.05, 0.06, 0.12),
		"vol_fog_emission_energy": 0.05,
		"shadow_max_distance": 160.0,
	},
]

# Smooth dawn bridge used only during continuous 24h progression so night -> morning warms naturally.
const DAWN_BRIDGE_KEYFRAME: Dictionary = {
	"id": "dawn_bridge",
	"hour": 5.75,
	"name": "Harare Dawn",
	"toast": "05:45 — Harare Dawn",
	"sun_rot_deg": Vector3(-8.0, 84.0, 0.0),
	"sun_energy": 0.78,
	"sun_color": Color(1.0, 0.78, 0.56),
	"sun_angular_distance": 0.95,
	"ambient_color": Color(0.32, 0.40, 0.60),
	"ambient_energy": 0.44,
	"ambient_sky_contribution": 0.58,
	"exposure": 0.88,
	"tonemap_white": 6.0,
	"adjustment_contrast": 1.08,
	"adjustment_saturation": 1.12,
	"glow_intensity": 0.52,
	"glow_bloom": 0.11,
	"glow_hdr_threshold": 1.12,
	"fog_color": Color(0.64, 0.56, 0.52),
	"fog_light_energy": 0.64,
	"fog_density": 0.0018,
	"fog_sun_scatter": 0.42,
	"fog_sky_affect": 0.32,
	"fog_aerial_perspective": 0.35,
	"sky_top": Color(0.10, 0.18, 0.38),
	"sky_mid": Color(0.48, 0.38, 0.46),
	"sky_horizon": Color(0.92, 0.62, 0.40),
	"ground_horizon": Color(0.42, 0.32, 0.26),
	"ground_bottom": Color(0.24, 0.18, 0.15),
	"sun_core_color": Color(1.0, 0.92, 0.76),
	"sun_halo_color": Color(1.0, 0.68, 0.38),
	"cloud_lit_color": Color(0.96, 0.70, 0.50),
	"cloud_shadow_color": Color(0.24, 0.22, 0.34),
	"cloud_coverage": 0.36,
	"sun_disc_size": 0.020,
	"sky_energy": 0.90,
	"vol_fog_density": 0.0055,
	"vol_fog_albedo": Color(0.64, 0.56, 0.52),
	"vol_fog_emission": Color(0.12, 0.10, 0.11),
	"vol_fog_emission_energy": 0.04,
	"shadow_max_distance": 195.0,
}

@export var auto_initialize_on_ready: bool = true
@export var start_preset_index: int = DEFAULT_PRESET_INDEX
@export var preset_transition_duration: float = 1.5
@export var live_progression_enabled: bool = false
## Speed of continuous time flow when [Shift+T] is enabled (in-game hours per real minute).
@export var hours_per_real_minute: float = 1.0
@export var enable_hotkeys: bool = true
@export var show_toast_hud: bool = true

var harare_lighting: Node = null
var sun_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null

var current_preset_index: int = DEFAULT_PRESET_INDEX
var current_hour: float = 17.25

var _active_state: Dictionary = {}
var _from_state: Dictionary = {}
var _to_state: Dictionary = {}
var _transition_elapsed: float = 0.0
var _transition_duration: float = 1.5
var _is_transitioning: bool = false
var _initialized: bool = false
var _compat_renderer: bool = false
var _last_emitted_minute: int = -1

var _toast_layer: CanvasLayer = null
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_dot: ColorRect = null
var _toast_tween: Tween = null


func _ready() -> void:
	_compat_renderer = _detect_compatibility_renderer()
	if auto_initialize_on_ready:
		call_deferred("_initialize_cycle")


func setup(lighting_rig: Node = null) -> Dictionary:
	if lighting_rig != null:
		harare_lighting = lighting_rig
	_initialize_cycle()
	return get_status_summary()


func bind_lighting_rig(lighting_rig: Node) -> bool:
	harare_lighting = lighting_rig
	sun_light = null
	world_env = null
	return _resolve_lighting_nodes()


func bind_nodes(target_sun: DirectionalLight3D, target_world_env: WorldEnvironment) -> void:
	sun_light = target_sun
	world_env = target_world_env


func _initialize_cycle() -> void:
	if _initialized and is_instance_valid(sun_light) and is_instance_valid(world_env):
		return
	_compat_renderer = _detect_compatibility_renderer()
	_resolve_lighting_nodes()
	if show_toast_hud and _toast_layer == null:
		_build_toast_ui()

	current_preset_index = posmod(start_preset_index, PRESETS.size())
	var start_cfg: Dictionary = PRESETS[current_preset_index].duplicate(true)
	current_hour = float(start_cfg["hour"])
	_active_state = start_cfg
	_apply_state_to_rig(_active_state)
	_initialized = true

	preset_changed.emit(
		str(start_cfg["id"]),
		current_preset_index,
		str(start_cfg["toast"])
	)
	time_of_day_updated.emit(current_hour, format_hour_24(current_hour), str(start_cfg["id"]))


func _process(delta: float) -> void:
	if not _initialized:
		return

	if not is_instance_valid(sun_light) or not is_instance_valid(world_env):
		if not _resolve_lighting_nodes():
			return

	if _is_transitioning:
		_transition_elapsed += delta
		var t_raw: float = clampf(_transition_elapsed / maxf(_transition_duration, 0.001), 0.0, 1.0)
		var t_smooth: float = _ease_in_out_cubic(t_raw)
		_active_state = _interpolate_states(_from_state, _to_state, t_smooth)
		current_hour = float(_active_state["hour"])
		_apply_state_to_rig(_active_state)
		_emit_minute_update_if_needed(str(_to_state.get("id", "custom")))

		if t_raw >= 1.0:
			_is_transitioning = false
			_active_state = _to_state.duplicate(true)
			current_hour = float(_active_state["hour"])
			_apply_state_to_rig(_active_state)
		return

	if live_progression_enabled:
		var delta_hours: float = (hours_per_real_minute / 60.0) * delta
		current_hour = fposmod(current_hour + delta_hours, 24.0)
		_active_state = _sample_continuous_state(current_hour)
		_apply_state_to_rig(_active_state)
		current_preset_index = _nearest_preset_index(current_hour)
		_emit_minute_update_if_needed(str(PRESETS[current_preset_index]["id"]))


func _unhandled_input(event: InputEvent) -> void:
	if not enable_hotkeys:
		return
	if _is_input_blocked_by_ui():
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_T:
			if kev.shift_pressed:
				toggle_live_progression()
			else:
				cycle_preset()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()


func cycle_preset() -> Dictionary:
	var next_idx: int = (current_preset_index + 1) % PRESETS.size()
	return transition_to_preset(next_idx, preset_transition_duration, true)


func set_preset(preset_index: int, smooth: bool = true, announce: bool = true) -> Dictionary:
	var duration: float = preset_transition_duration if smooth else 0.0
	return transition_to_preset(preset_index, duration, announce)


func set_preset_by_id(preset_id: String, smooth: bool = true, announce: bool = true) -> Dictionary:
	var key: String = preset_id.strip_edges().to_lower()
	for i: int in range(PRESETS.size()):
		if str(PRESETS[i]["id"]) == key:
			return set_preset(i, smooth, announce)
	return get_current_preset()


func transition_to_preset(
	preset_index: int,
	duration_sec: float = -1.0,
	announce: bool = true
) -> Dictionary:
	if not _initialized:
		_initialize_cycle()

	current_preset_index = posmod(preset_index, PRESETS.size())
	var target: Dictionary = PRESETS[current_preset_index].duplicate(true)

	# Pause continuous progression when manually selecting a preset so the chosen mood holds.
	if live_progression_enabled:
		live_progression_enabled = false
		live_progression_toggled.emit(false)

	var use_duration: float = preset_transition_duration if duration_sec < 0.0 else duration_sec
	if use_duration <= 0.01 or _active_state.is_empty():
		_is_transitioning = false
		_active_state = target
		current_hour = float(target["hour"])
		_apply_state_to_rig(_active_state)
	else:
		_from_state = _active_state.duplicate(true)
		_to_state = target
		_transition_duration = use_duration
		_transition_elapsed = 0.0
		_is_transitioning = true

	var toast_text: String = str(target["toast"])
	if announce:
		show_clock_toast(toast_text, _accent_color_for_preset(str(target["id"])))

	preset_changed.emit(str(target["id"]), current_preset_index, toast_text)
	time_of_day_updated.emit(float(target["hour"]), format_hour_24(float(target["hour"])), str(target["id"]))
	return target


func toggle_live_progression() -> bool:
	return set_live_progression(not live_progression_enabled, true)


func set_live_progression(enabled: bool, announce: bool = true) -> bool:
	if not _initialized:
		_initialize_cycle()
	live_progression_enabled = enabled
	if live_progression_enabled:
		_is_transitioning = false
		_active_state = _sample_continuous_state(current_hour)
		_apply_state_to_rig(_active_state)

	if announce:
		var state_label: String = "Live Time Flow: ON" if live_progression_enabled else "Live Time Flow: OFF"
		var accent: Color = Color(0.45, 0.88, 0.62) if live_progression_enabled else Color(0.86, 0.72, 0.44)
		show_clock_toast("%s — %s" % [format_hour_24(current_hour), state_label], accent)

	live_progression_toggled.emit(live_progression_enabled)
	return live_progression_enabled


func set_time_hours(hour_24: float, announce: bool = false) -> void:
	if not _initialized:
		_initialize_cycle()
	_is_transitioning = false
	current_hour = fposmod(hour_24, 24.0)
	_active_state = _sample_continuous_state(current_hour)
	_apply_state_to_rig(_active_state)
	current_preset_index = _nearest_preset_index(current_hour)
	var nearest_name: String = str(PRESETS[current_preset_index]["name"])
	if announce:
		show_clock_toast(
			"%s — %s" % [format_hour_24(current_hour), nearest_name],
			_accent_color_for_preset(str(PRESETS[current_preset_index]["id"]))
		)
	time_of_day_updated.emit(
		current_hour,
		format_hour_24(current_hour),
		str(PRESETS[current_preset_index]["id"])
	)


func get_current_preset() -> Dictionary:
	return PRESETS[posmod(current_preset_index, PRESETS.size())].duplicate(true)


func get_time_string() -> String:
	return format_hour_24(current_hour)


func get_status_summary() -> Dictionary:
	var preset: Dictionary = PRESETS[posmod(current_preset_index, PRESETS.size())]
	return {
		"preset_id": str(preset["id"]),
		"preset_index": current_preset_index,
		"preset_name": str(preset["name"]),
		"toast": str(preset["toast"]),
		"hour_24": current_hour,
		"formatted_time": format_hour_24(current_hour),
		"live_progression_enabled": live_progression_enabled,
		"is_transitioning": _is_transitioning,
		"transition_duration": preset_transition_duration,
		"compatibility_renderer": _compat_renderer,
		"sun_bound": is_instance_valid(sun_light),
		"world_env_bound": is_instance_valid(world_env),
	}


static func format_hour_24(hour_value: float) -> String:
	var wrapped: float = fposmod(hour_value, 24.0)
	var total_minutes: int = int(round(wrapped * 60.0)) % (24 * 60)
	var h: int = total_minutes / 60
	var m: int = total_minutes % 60
	return "%02d:%02d" % [h, m]


# ---------------------------------------------------------------------------
# Existing Rig Binding (Zero Duplicate Lights or WorldEnvironments)
# ---------------------------------------------------------------------------

func _resolve_lighting_nodes() -> bool:
	# 1. Prefer an explicitly bound or discovered V5HarareLighting instance.
	if not is_instance_valid(harare_lighting):
		harare_lighting = _find_harare_lighting_node()

	if is_instance_valid(harare_lighting):
		if not is_instance_valid(sun_light) and harare_lighting.has_method("get_sun_light"):
			var sl: Variant = harare_lighting.call("get_sun_light")
			if sl is DirectionalLight3D:
				sun_light = sl as DirectionalLight3D
		if not is_instance_valid(world_env) and harare_lighting.has_method("get_world_environment"):
			var we: Variant = harare_lighting.call("get_world_environment")
			if we is WorldEnvironment:
				world_env = we as WorldEnvironment

	# 2. Fallback: locate existing DirectionalLight3D & WorldEnvironment in the active scene.
	if not is_instance_valid(sun_light) or not is_instance_valid(world_env):
		var search_root: Node = _get_scene_search_root()
		if search_root != null:
			var stack: Array[Node] = [search_root]
			while not stack.is_empty():
				var cur: Node = stack.pop_back()
				if not is_instance_valid(sun_light) and cur is DirectionalLight3D:
					sun_light = cur as DirectionalLight3D
				elif not is_instance_valid(world_env) and cur is WorldEnvironment:
					world_env = cur as WorldEnvironment
				if is_instance_valid(sun_light) and is_instance_valid(world_env):
					break
				for child: Node in cur.get_children():
					stack.append(child)

	return is_instance_valid(sun_light) and is_instance_valid(world_env)


func _find_harare_lighting_node() -> Node:
	var search_root: Node = _get_scene_search_root()
	if search_root == null:
		return null
	var stack: Array[Node] = [search_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is V5HarareLighting:
			return cur
		if cur.has_method("get_sun_light") and cur.has_method("get_world_environment"):
			return cur
		for child: Node in cur.get_children():
			stack.append(child)
	return null


func _get_scene_search_root() -> Node:
	var tree: SceneTree = get_tree()
	if tree != null:
		if tree.current_scene != null:
			return tree.current_scene
		return tree.root
	var top: Node = self
	while top.get_parent() != null:
		top = top.get_parent()
	return top


# ---------------------------------------------------------------------------
# Rig Application (Godot 4.3 OpenGL3 Compatibility + Forward+ Safe)
# ---------------------------------------------------------------------------

func _apply_state_to_rig(state: Dictionary) -> void:
	if is_instance_valid(sun_light):
		sun_light.rotation_degrees = state["sun_rot_deg"] as Vector3
		sun_light.light_energy = float(state["sun_energy"])
		sun_light.light_color = state["sun_color"] as Color
		sun_light.light_angular_distance = float(state["sun_angular_distance"])
		sun_light.shadow_enabled = true
		sun_light.shadow_opacity = 0.78
		sun_light.shadow_blur = 1.5
		var max_dist: float = float(state.get("shadow_max_distance", 220.0))
		sun_light.directional_shadow_mode = (
			DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if _compat_renderer
			else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		)
		sun_light.directional_shadow_max_distance = minf(max_dist, 120.0) if _compat_renderer else max_dist

	if is_instance_valid(world_env) and world_env.environment != null:
		var env: Environment = world_env.environment

		# Tonemap & Grading (Zero Overexposure ACES Filmic)
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = float(state["exposure"])
		env.tonemap_white = float(state["tonemap_white"])
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = float(state["adjustment_contrast"])
		env.adjustment_saturation = float(state["adjustment_saturation"])

		# Ambient Sky Fill (subtle cool-sky bounce against warm sunlight)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_color = state["ambient_color"] as Color
		env.ambient_light_energy = float(state["ambient_energy"])
		env.ambient_light_sky_contribution = float(state["ambient_sky_contribution"])
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

		# Glow / Bloom (restrained in daylight; boosted at night for Joina City LEDs)
		env.glow_enabled = true
		env.glow_intensity = float(state["glow_intensity"])
		env.glow_bloom = float(state["glow_bloom"])
		env.glow_hdr_threshold = float(state["glow_hdr_threshold"])
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

		# Atmospheric Highveld Fog (Exponential — Forward+ & OpenGL3 Compatibility safe)
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_light_color = state["fog_color"] as Color
		env.fog_light_energy = float(state["fog_light_energy"])
		env.fog_density = float(state["fog_density"])
		env.fog_sun_scatter = float(state["fog_sun_scatter"])
		env.fog_sky_affect = float(state["fog_sky_affect"])
		env.fog_aerial_perspective = float(state["fog_aerial_perspective"])

		# Dual-tier renderer safety: never enable SDFGI/SSR; gate Volumetric Fog to Forward+
		env.sdfgi_enabled = false
		env.ssr_enabled = false
		if _compat_renderer:
			env.ssao_enabled = false
			env.ssil_enabled = false
			env.volumetric_fog_enabled = false
		elif env.volumetric_fog_enabled:
			env.volumetric_fog_density = float(state["vol_fog_density"])
			env.volumetric_fog_albedo = state["vol_fog_albedo"] as Color
			env.volumetric_fog_emission = state["vol_fog_emission"] as Color
			env.volumetric_fog_emission_energy = float(state["vol_fog_emission_energy"])

		# Sky Material (harmonizes with both V5HarareLighting's ShaderMaterial and ProceduralSkyMaterial)
		if env.sky != null and env.sky.sky_material != null:
			_apply_sky_material_state(env.sky.sky_material, state)


func _apply_sky_material_state(sky_mat: Material, state: Dictionary) -> void:
	if sky_mat is ShaderMaterial:
		var smat: ShaderMaterial = sky_mat as ShaderMaterial
		smat.set_shader_parameter("sky_top_color", state["sky_top"] as Color)
		smat.set_shader_parameter("sky_mid_color", state["sky_mid"] as Color)
		smat.set_shader_parameter("sky_horizon_color", state["sky_horizon"] as Color)
		smat.set_shader_parameter("ground_horizon_color", state["ground_horizon"] as Color)
		smat.set_shader_parameter("ground_bottom_color", state["ground_bottom"] as Color)
		smat.set_shader_parameter("sun_core_color", state["sun_core_color"] as Color)
		smat.set_shader_parameter("sun_halo_color", state["sun_halo_color"] as Color)
		smat.set_shader_parameter("cloud_lit_color", state["cloud_lit_color"] as Color)
		smat.set_shader_parameter("cloud_shadow_color", state["cloud_shadow_color"] as Color)
		smat.set_shader_parameter("cloud_coverage", float(state["cloud_coverage"]))
		smat.set_shader_parameter("sun_disc_size", float(state["sun_disc_size"]))
		smat.set_shader_parameter("sky_energy", float(state["sky_energy"]))
	elif sky_mat is ProceduralSkyMaterial:
		var proc: ProceduralSkyMaterial = sky_mat as ProceduralSkyMaterial
		proc.sky_top_color = state["sky_top"] as Color
		proc.sky_horizon_color = state["sky_horizon"] as Color
		proc.ground_horizon_color = state["ground_horizon"] as Color
		proc.ground_bottom_color = state["ground_bottom"] as Color
		proc.sky_energy_multiplier = float(state["sky_energy"])
		proc.ground_energy_multiplier = clampf(float(state["sky_energy"]), 0.45, 1.15)


# ---------------------------------------------------------------------------
# State Interpolation & Continuous 24h Curve
# ---------------------------------------------------------------------------

func _sample_continuous_state(hour_24: float) -> Dictionary:
	var keyframes: Array[Dictionary] = [
		DAWN_BRIDGE_KEYFRAME,
		PRESETS[0], # 08:00 Morning
		PRESETS[1], # 13:00 Midday
		PRESETS[2], # 17:15 Golden Hour
		PRESETS[3], # 21:00 Joina City Night
	]
	var h: float = fposmod(hour_24, 24.0)
	var count: int = keyframes.size()

	for i: int in range(count):
		var cur_kf: Dictionary = keyframes[i]
		var next_kf: Dictionary = keyframes[(i + 1) % count]
		var h0: float = float(cur_kf["hour"])
		var h1: float = float(next_kf["hour"])

		if h1 > h0:
			if h >= h0 and h <= h1:
				var span: float = maxf(h1 - h0, 0.001)
				var t: float = clampf((h - h0) / span, 0.0, 1.0)
				return _interpolate_states(cur_kf, next_kf, _smoothstep_01(t), h)
		else:
			# Wrap across midnight (21:00 -> 24:00/00:00 -> 05:45)
			if h >= h0 or h <= h1:
				var span_wrap: float = (24.0 - h0) + h1
				var dist: float = (h - h0) if h >= h0 else ((24.0 - h0) + h)
				var t_wrap: float = clampf(dist / maxf(span_wrap, 0.001), 0.0, 1.0)
				# Hold deep night steady until pre-dawn (~65% of the night span), then ease into dawn.
				var night_curve: float = clampf((t_wrap - 0.62) / 0.38, 0.0, 1.0)
				return _interpolate_states(cur_kf, next_kf, _smoothstep_01(night_curve), h)

	return PRESETS[DEFAULT_PRESET_INDEX].duplicate(true)


func _interpolate_states(
	a: Dictionary,
	b: Dictionary,
	t: float,
	override_hour: float = -1.0
) -> Dictionary:
	var rot_a: Vector3 = a["sun_rot_deg"] as Vector3
	var rot_b: Vector3 = b["sun_rot_deg"] as Vector3
	var rot_out := Vector3(
		rad_to_deg(lerp_angle(deg_to_rad(rot_a.x), deg_to_rad(rot_b.x), t)),
		rad_to_deg(lerp_angle(deg_to_rad(rot_a.y), deg_to_rad(rot_b.y), t)),
		rad_to_deg(lerp_angle(deg_to_rad(rot_a.z), deg_to_rad(rot_b.z), t))
	)

	var hour_out: float = override_hour
	if hour_out < 0.0:
		var ha: float = float(a["hour"])
		var hb: float = float(b["hour"])
		var diff: float = fposmod(hb - ha + 12.0, 24.0) - 12.0
		hour_out = fposmod(ha + diff * t, 24.0)

	return {
		"id": str(b.get("id", "custom")),
		"hour": hour_out,
		"name": str(b.get("name", "Harare")),
		"toast": str(b.get("toast", "")),
		"sun_rot_deg": rot_out,
		"sun_energy": lerpf(float(a["sun_energy"]), float(b["sun_energy"]), t),
		"sun_color": (a["sun_color"] as Color).lerp(b["sun_color"] as Color, t),
		"sun_angular_distance": lerpf(float(a["sun_angular_distance"]), float(b["sun_angular_distance"]), t),
		"ambient_color": (a["ambient_color"] as Color).lerp(b["ambient_color"] as Color, t),
		"ambient_energy": lerpf(float(a["ambient_energy"]), float(b["ambient_energy"]), t),
		"ambient_sky_contribution": lerpf(
			float(a["ambient_sky_contribution"]), float(b["ambient_sky_contribution"]), t
		),
		"exposure": lerpf(float(a["exposure"]), float(b["exposure"]), t),
		"tonemap_white": lerpf(float(a["tonemap_white"]), float(b["tonemap_white"]), t),
		"adjustment_contrast": lerpf(float(a["adjustment_contrast"]), float(b["adjustment_contrast"]), t),
		"adjustment_saturation": lerpf(float(a["adjustment_saturation"]), float(b["adjustment_saturation"]), t),
		"glow_intensity": lerpf(float(a["glow_intensity"]), float(b["glow_intensity"]), t),
		"glow_bloom": lerpf(float(a["glow_bloom"]), float(b["glow_bloom"]), t),
		"glow_hdr_threshold": lerpf(float(a["glow_hdr_threshold"]), float(b["glow_hdr_threshold"]), t),
		"fog_color": (a["fog_color"] as Color).lerp(b["fog_color"] as Color, t),
		"fog_light_energy": lerpf(float(a["fog_light_energy"]), float(b["fog_light_energy"]), t),
		"fog_density": lerpf(float(a["fog_density"]), float(b["fog_density"]), t),
		"fog_sun_scatter": lerpf(float(a["fog_sun_scatter"]), float(b["fog_sun_scatter"]), t),
		"fog_sky_affect": lerpf(float(a["fog_sky_affect"]), float(b["fog_sky_affect"]), t),
		"fog_aerial_perspective": lerpf(float(a["fog_aerial_perspective"]), float(b["fog_aerial_perspective"]), t),
		"sky_top": (a["sky_top"] as Color).lerp(b["sky_top"] as Color, t),
		"sky_mid": (a["sky_mid"] as Color).lerp(b["sky_mid"] as Color, t),
		"sky_horizon": (a["sky_horizon"] as Color).lerp(b["sky_horizon"] as Color, t),
		"ground_horizon": (a["ground_horizon"] as Color).lerp(b["ground_horizon"] as Color, t),
		"ground_bottom": (a["ground_bottom"] as Color).lerp(b["ground_bottom"] as Color, t),
		"sun_core_color": (a["sun_core_color"] as Color).lerp(b["sun_core_color"] as Color, t),
		"sun_halo_color": (a["sun_halo_color"] as Color).lerp(b["sun_halo_color"] as Color, t),
		"cloud_lit_color": (a["cloud_lit_color"] as Color).lerp(b["cloud_lit_color"] as Color, t),
		"cloud_shadow_color": (a["cloud_shadow_color"] as Color).lerp(b["cloud_shadow_color"] as Color, t),
		"cloud_coverage": lerpf(float(a["cloud_coverage"]), float(b["cloud_coverage"]), t),
		"sun_disc_size": lerpf(float(a["sun_disc_size"]), float(b["sun_disc_size"]), t),
		"sky_energy": lerpf(float(a["sky_energy"]), float(b["sky_energy"]), t),
		"vol_fog_density": lerpf(float(a["vol_fog_density"]), float(b["vol_fog_density"]), t),
		"vol_fog_albedo": (a["vol_fog_albedo"] as Color).lerp(b["vol_fog_albedo"] as Color, t),
		"vol_fog_emission": (a["vol_fog_emission"] as Color).lerp(b["vol_fog_emission"] as Color, t),
		"vol_fog_emission_energy": lerpf(
			float(a["vol_fog_emission_energy"]), float(b["vol_fog_emission_energy"]), t
		),
		"shadow_max_distance": lerpf(float(a["shadow_max_distance"]), float(b["shadow_max_distance"]), t),
	}


func _nearest_preset_index(hour_24: float) -> int:
	var best_idx: int = DEFAULT_PRESET_INDEX
	var best_dist: float = 999.0
	for i: int in range(PRESETS.size()):
		var ph: float = float(PRESETS[i]["hour"])
		var d: float = absf(fposmod(hour_24 - ph + 12.0, 24.0) - 12.0)
		if d < best_dist:
			best_dist = d
			best_idx = i
	return best_idx


func _emit_minute_update_if_needed(preset_id: String) -> void:
	var total_minutes: int = int(round(fposmod(current_hour, 24.0) * 60.0)) % (24 * 60)
	if total_minutes != _last_emitted_minute:
		_last_emitted_minute = total_minutes
		time_of_day_updated.emit(current_hour, format_hour_24(current_hour), preset_id)


# ---------------------------------------------------------------------------
# Clean On-Screen Clock Toast HUD
# ---------------------------------------------------------------------------

func _build_toast_ui() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "HarareClockToastLayer"
	_toast_layer.layer = 90
	add_child(_toast_layer)

	var anchor := Control.new()
	anchor.name = "ToastAnchor"
	anchor.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	anchor.offset_top = 24.0
	anchor.offset_bottom = 84.0
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(anchor)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(center)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "ClockToastPanel"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_panel.visible = false

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.12, 0.84)
	style.border_color = Color(0.92, 0.68, 0.34, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(18)
	style.content_margin_left = 18.0
	style.content_margin_right = 20.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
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
	_toast_dot.color = Color(0.98, 0.74, 0.34, 1.0)
	_toast_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_toast_dot)

	_toast_label = Label.new()
	_toast_label.text = str(PRESETS[DEFAULT_PRESET_INDEX]["toast"])
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.add_theme_color_override("font_color", Color(0.97, 0.96, 0.93, 1.0))
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_toast_label)


func show_clock_toast(message: String, accent_color: Color = Color(0.98, 0.74, 0.34, 1.0)) -> void:
	if not show_toast_hud:
		return
	if _toast_panel == null or not is_instance_valid(_toast_panel):
		_build_toast_ui()
	if _toast_label == null or not is_instance_valid(_toast_label):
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

	_toast_panel.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(2.4)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(_hide_toast_panel)


func _hide_toast_panel() -> void:
	if is_instance_valid(_toast_panel):
		_toast_panel.visible = false


# ---------------------------------------------------------------------------
# Helpers & Godot 4.3 Safe Renderer Detection
# ---------------------------------------------------------------------------

func _accent_color_for_preset(preset_id: String) -> Color:
	match preset_id:
		"morning":
			return Color(0.96, 0.84, 0.54, 1.0)
		"midday":
			return Color(0.56, 0.82, 1.0, 1.0)
		"golden_hour":
			return Color(0.98, 0.70, 0.32, 1.0)
		"night":
			return Color(0.54, 0.68, 1.0, 1.0)
		_:
			return Color(0.94, 0.78, 0.48, 1.0)


func _is_input_blocked_by_ui() -> bool:
	var vp: Viewport = get_viewport()
	if vp != null:
		var focus_owner: Control = vp.gui_get_focus_owner()
		if focus_owner is LineEdit or focus_owner is TextEdit:
			return true
	var parent_node: Node = get_parent()
	if parent_node != null:
		var pc: Variant = parent_node.get("player_controller")
		if pc is Node and is_instance_valid(pc) and bool((pc as Node).get("is_dialogue_open")):
			return true
	return false


func _detect_compatibility_renderer() -> bool:
	# Godot 4.3 safe detection (never calls Godot 4.4-only RenderingServer.get_current_rendering_method()).
	# OpenGL3 Compatibility and headless dummy backends have no RenderingDevice.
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


static func _ease_in_out_cubic(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	if x < 0.5:
		return 4.0 * x * x * x
	return 1.0 - pow(-2.0 * x + 2.0, 3.0) * 0.5


static func _smoothstep_01(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

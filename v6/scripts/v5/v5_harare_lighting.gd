class_name V5HarareLighting
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare CBD Golden-Hour Sunset & Highveld Lighting
## -----------------------------------------------------------------------------
## Matched to real user target reference: Golden-Hour Sunset over Harare CBD:
##   - Low glowing golden-amber sun near horizon (-14 deg elevation, -72 deg yaw)
##     casting long dramatic raking shadows across streets and facades:
##     Color(1.0, 0.80, 0.52), energy 2.05, 4-split PSSM (max_distance 360m,
##     bias 0.04, normal_bias 1.4, blur 1.2).
##   - Procedural Golden-Hour Sunset Sky Shader (100% Godot 4.3 Forward+ and
##     OpenGL3 Compatibility safe, zero HDRI/PanoramaSkyMaterial artifacts):
##     luminous golden-yellow sun core & corona -> warm apricot/amber-orange
##     horizon Color(0.95, 0.62, 0.30) -> soft peach-pink mid-sky -> cool dusty
##     slate-blue/lavender zenith Color(0.24, 0.36, 0.56) with soft backlit
##     high-altitude sunset clouds.
##   - Ambient & Bounce: AMBIENT_SOURCE_SKY (sky contribution 0.60, energy 0.50,
##     cool slate-blue fallback) so shadowed sides stay luminous slate-blue while
##     sunlit faces glow warm gold.
##   - Atmospheric Depth Fog: FOG_MODE_DEPTH (220m..1100m, Color(0.92, 0.68, 0.44),
##     sun_scatter 0.35) blending distant Harare skyline into the sunset horizon.
##   - Tonemap & Glow: ACES (exposure 1.05, white 6.0), subtle warm bloom
##     (glow_bloom 0.12, glow_intensity 0.45, glow_hdr_threshold 1.15), and
##     automatic OpenGL3 Compatibility safety guards (zero Forward+-only errors).
## =============================================================================

signal lighting_ready(summary: Dictionary)

const GOLDEN_SUNSET_SKY_SHADER_CODE: String = """
shader_type sky;

uniform vec3 sky_top_color : source_color = vec3(0.24, 0.36, 0.56);
uniform vec3 sky_mid_color : source_color = vec3(0.84, 0.56, 0.44);
uniform vec3 sky_horizon_color : source_color = vec3(0.95, 0.62, 0.30);
uniform vec3 ground_horizon_color : source_color = vec3(0.64, 0.46, 0.34);
uniform vec3 ground_bottom_color : source_color = vec3(0.20, 0.17, 0.18);
uniform vec3 sun_core_color : source_color = vec3(1.0, 0.96, 0.78);
uniform vec3 sun_halo_color : source_color = vec3(1.0, 0.74, 0.32);
uniform vec3 cloud_lit_color : source_color = vec3(0.98, 0.70, 0.42);
uniform vec3 cloud_shadow_color : source_color = vec3(0.38, 0.31, 0.38);
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.44;
uniform float sun_disc_size : hint_range(0.005, 0.08) = 0.022;
uniform float sky_energy : hint_range(0.2, 3.0) = 1.05;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm4(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p = rot * p * 2.05 + vec2(7.3, 13.7);
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	vec3 sun_dir = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : normalize(vec3(-0.92, 0.24, -0.30));
	float sun_dot = max(dot(dir, sun_dir), 0.0);

	// 3-stop Golden-Hour Harare sunset gradient: apricot horizon -> peach-pink mid -> dusty slate-blue zenith
	float h_mid = smoothstep(0.0, 0.16, max(y, 0.0));
	float h_top = smoothstep(0.11, 0.48, max(y, 0.0));
	vec3 sky_col = mix(sky_horizon_color, sky_mid_color, h_mid);
	sky_col = mix(sky_col, sky_top_color, h_top);

	// Broad warm golden-amber solar scatter band along the horizon near the sun
	float horizon_band = exp(-abs(y) * 4.6);
	float wide_glow = pow(sun_dot, 3.5) * 0.55 + pow(sun_dot, 14.0) * 0.80;
	sky_col += sun_halo_color * wide_glow * (0.40 + 0.60 * horizon_band);

	// Wispy high-altitude sunset clouds (skip heavy FBM during low-res cubemap bake)
	if (y > 0.02 && !AT_CUBEMAP_PASS) {
		vec2 uv = dir.xz / (y + 0.14) * 0.48;
		// Stretch slightly for realistic Highveld stratus/altocumulus streaks
		uv.y *= 0.58;
		float n1 = fbm4(uv + vec2(1.4, -0.8));
		float n2 = fbm4(uv * 2.3 + vec2(n1 * 0.75, 3.2));
		float combined = n1 * 0.65 + n2 * 0.35;
		float density = smoothstep(1.0 - cloud_coverage - 0.10, 0.72, combined);
		float horizon_fade = smoothstep(0.02, 0.11, y) * (1.0 - smoothstep(0.55, 0.90, y));
		float cloud_mask = density * horizon_fade * 0.78;

		// Backlit golden-apricot cloud rims facing the sun, dusty mauve-slate undersides away from sun
		float rim = clamp(pow(sun_dot, 2.0) * 0.78 + (1.0 - density) * 0.32, 0.0, 1.0);
		vec3 cloud_col = mix(cloud_shadow_color, cloud_lit_color, rim);
		cloud_col += sun_core_color * pow(sun_dot, 9.0) * 0.45;
		sky_col = mix(sky_col, cloud_col, cloud_mask);
	}

	// Luminous low golden-yellow sun disc + soft solar corona
	float sun_angle = acos(clamp(dot(dir, sun_dir), -1.0, 1.0));
	float corona = exp(-sun_angle / (sun_disc_size * 3.8)) * 0.95;
	float disc = smoothstep(sun_disc_size * 1.25, sun_disc_size * 0.55, sun_angle);
	sky_col += sun_halo_color * corona;
	sky_col = mix(sky_col, sun_core_color * 2.8, disc * smoothstep(-0.02, 0.02, y));

	// Ground hemisphere (warm urban dusk bounce)
	float g_blend = smoothstep(0.0, -0.28, y);
	vec3 ground_col = mix(ground_horizon_color, ground_bottom_color, g_blend);
	float horizon_mix = smoothstep(-0.02, 0.02, y);
	COLOR = mix(ground_col, sky_col, horizon_mix) * sky_energy;
}
"""

const PRESETS: Dictionary = {
	"golden_hour": {
		"sun_rot_deg": Vector3(-14.0, -72.0, 0.0),
		"sun_energy": 2.05,
		"sun_color": Color(1.0, 0.80, 0.52),
		"sun_angular_distance": 0.85,
		"ambient_color": Color(0.48, 0.56, 0.72),
		"ambient_energy": 0.50,
		"ambient_sky_contribution": 0.60,
		"exposure": 1.05,
		"tonemap_white": 6.0,
		"adjustment_contrast": 1.06,
		"adjustment_saturation": 1.08,
		"glow_intensity": 0.45,
		"glow_bloom": 0.12,
		"glow_hdr_threshold": 1.15,
		"fog_color": Color(0.92, 0.68, 0.44),
		"fog_depth_begin": 220.0,
		"fog_depth_end": 1100.0,
		"fog_depth_curve": 1.15,
		"fog_density": 0.78,
		"fog_sun_scatter": 0.35,
		"fog_sky_affect": 0.30,
		"sky_mode": "sunset_shader",
		"sky_top": Color(0.24, 0.36, 0.56),
		"sky_mid": Color(0.84, 0.56, 0.44),
		"sky_horizon": Color(0.95, 0.62, 0.30),
		"ground_bottom": Color(0.20, 0.17, 0.18),
		"ground_horizon": Color(0.64, 0.46, 0.34),
		"shadow_max_distance": 360.0,
	},
	"afternoon": {
		"sun_rot_deg": Vector3(-40.0, -48.0, 0.0),
		"sun_energy": 1.95,
		"sun_color": Color(1.0, 0.96, 0.89),
		"sun_angular_distance": 0.55,
		"ambient_color": Color(0.76, 0.84, 0.94),
		"ambient_energy": 0.55,
		"ambient_sky_contribution": 0.65,
		"exposure": 1.05,
		"tonemap_white": 6.0,
		"adjustment_contrast": 1.06,
		"adjustment_saturation": 1.08,
		"glow_intensity": 0.18,
		"glow_bloom": 0.04,
		"glow_hdr_threshold": 1.25,
		"fog_color": Color(0.74, 0.82, 0.90),
		"fog_depth_begin": 260.0,
		"fog_depth_end": 1150.0,
		"fog_depth_curve": 1.0,
		"fog_density": 0.45,
		"fog_sun_scatter": 0.14,
		"fog_sky_affect": 0.25,
		"sky_mode": "procedural",
		"sky_top": Color(0.16, 0.42, 0.78),
		"sky_horizon": Color(0.66, 0.78, 0.88),
		"ground_bottom": Color(0.32, 0.28, 0.24),
		"ground_horizon": Color(0.55, 0.50, 0.44),
		"shadow_max_distance": 320.0,
	},
	"noon": {
		"sun_rot_deg": Vector3(-58.0, -34.0, 0.0),
		"sun_energy": 2.05,
		"sun_color": Color(1.0, 0.98, 0.93),
		"sun_angular_distance": 0.55,
		"ambient_color": Color(0.78, 0.86, 0.95),
		"ambient_energy": 0.58,
		"ambient_sky_contribution": 0.65,
		"exposure": 1.04,
		"tonemap_white": 6.0,
		"adjustment_contrast": 1.05,
		"adjustment_saturation": 1.06,
		"glow_intensity": 0.16,
		"glow_bloom": 0.04,
		"glow_hdr_threshold": 1.25,
		"fog_color": Color(0.76, 0.84, 0.92),
		"fog_depth_begin": 280.0,
		"fog_depth_end": 1200.0,
		"fog_depth_curve": 1.0,
		"fog_density": 0.40,
		"fog_sun_scatter": 0.12,
		"fog_sky_affect": 0.25,
		"sky_mode": "procedural",
		"sky_top": Color(0.14, 0.40, 0.78),
		"sky_horizon": Color(0.68, 0.80, 0.90),
		"ground_bottom": Color(0.34, 0.30, 0.26),
		"ground_horizon": Color(0.56, 0.52, 0.46),
		"shadow_max_distance": 320.0,
	},
}

@export var auto_build_on_ready: bool = true
@export var default_preset: String = "golden_hour"

var sun_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var environment_res: Environment = null
var sky_res: Sky = null

var _sky_type: String = "procedural_sunset_shader"
var _active_preset: String = "golden_hour"
var _summary: Dictionary = {}
var _showcase_loader_bound: bool = false
var _last_tod_index: int = 0
var _sunset_shader: Shader = null


func _ready() -> void:
	if auto_build_on_ready and world_env == null:
		build_lighting(default_preset)


func setup(_unused: Variant = null) -> Dictionary:
	return build_lighting(default_preset)


func build_lighting(preset_name: String = "golden_hour") -> Dictionary:
	_active_preset = preset_name if PRESETS.has(preset_name) else "golden_hour"
	var cfg: Dictionary = PRESETS[_active_preset] as Dictionary

	_ensure_sun_light(cfg)
	_ensure_world_environment(cfg)
	_bind_showcase_loader()
	call_deferred("_enforce_highveld_calibration")

	_refresh_summary()
	lighting_ready.emit(_summary)
	return _summary


func set_time_preset(preset_name: String) -> Dictionary:
	return build_lighting(preset_name)


func get_lighting_summary() -> Dictionary:
	return _summary


func get_world_environment() -> WorldEnvironment:
	return world_env


func get_sun_light() -> DirectionalLight3D:
	return sun_light


func is_hdri_loaded() -> bool:
	return false


func is_compatibility_renderer() -> bool:
	if RenderingServer.get_rendering_device() == null:
		return true
	var method: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
	return method.begins_with("gl_compatibility")


func _get_active_renderer_label() -> String:
	if RenderingServer.get_rendering_device() == null:
		return "gl_compatibility"
	return str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))


func _bind_showcase_loader() -> void:
	if _showcase_loader_bound:
		return
	var cur: Node = get_parent()
	while cur != null:
		if cur.has_signal("time_of_day_changed"):
			var cb := Callable(self, "_on_showcase_time_of_day_changed")
			if not cur.is_connected("time_of_day_changed", cb):
				cur.connect("time_of_day_changed", cb)
			_showcase_loader_bound = true
			return
		cur = cur.get_parent()


func _enforce_highveld_calibration() -> void:
	if not is_inside_tree():
		return
	_bind_showcase_loader()
	if _last_tod_index == 0 or _last_tod_index == 1:
		var cfg: Dictionary = PRESETS["golden_hour"] as Dictionary
		_active_preset = "golden_hour"
		_ensure_sun_light(cfg)
		_ensure_world_environment(cfg)
		_refresh_summary()


func _on_showcase_time_of_day_changed(_preset_name: String, preset_index: int) -> void:
	_last_tod_index = preset_index
	if preset_index == 0 or preset_index == 1:
		# Boot default (index 0) and Golden Sunset (index 1) both render the target
		# Golden-Hour Harare CBD Sunset lighting from the user's reference screenshot.
		var cfg: Dictionary = PRESETS["golden_hour"] as Dictionary
		_active_preset = "golden_hour"
		_ensure_sun_light(cfg)
		_ensure_world_environment(cfg)
		_refresh_summary()
		return

	# For alternate Time-of-Day presets (Dusk / Night / Dawn), preserve the loader's
	# palette and sun direction while upgrading shadow precision, sky sun disk, depth fog,
	# tonemap/adjustments, and OpenGL3 Compatibility safety.
	if is_instance_valid(sun_light):
		_apply_sun_shadow_calibration(sun_light, 360.0)

	if is_instance_valid(world_env) and world_env.environment != null:
		var env: Environment = world_env.environment
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var proc: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial
			proc.sky_curve = 0.14
			proc.ground_curve = 0.06
			proc.sun_angle_max = 2.0
			proc.sun_curve = 0.04
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_white = 6.0
		env.ambient_light_sky_contribution = 0.60
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.08
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 220.0
		env.fog_depth_end = 1100.0
		env.fog_depth_curve = 1.15
		env.fog_density = 0.65
		env.fog_sky_affect = 0.28
		_apply_renderer_safety_guards(env)
		environment_res = env
		_refresh_summary()


func _ensure_sun_light(cfg: Dictionary) -> void:
	if sun_light == null or not is_instance_valid(sun_light):
		var existing: Node = get_node_or_null("HighveldAfternoonSun")
		if existing is DirectionalLight3D:
			sun_light = existing as DirectionalLight3D
		else:
			sun_light = DirectionalLight3D.new()
			sun_light.name = "HighveldAfternoonSun"
			add_child(sun_light)

	sun_light.rotation_degrees = cfg["sun_rot_deg"] as Vector3
	sun_light.light_energy = float(cfg["sun_energy"])
	sun_light.light_color = cfg["sun_color"] as Color
	sun_light.light_angular_distance = float(cfg.get("sun_angular_distance", 0.85))
	_apply_sun_shadow_calibration(sun_light, float(cfg.get("shadow_max_distance", 360.0)))


func _apply_sun_shadow_calibration(light: DirectionalLight3D, max_dist: float) -> void:
	# Clean long soft 4-split PSSM shadows across Harare CBD avenues & facades
	light.shadow_enabled = true
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.4
	light.shadow_blur = 1.2
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	light.directional_shadow_max_distance = max_dist
	light.directional_shadow_blend_splits = true
	light.directional_shadow_fade_start = 0.85


func _ensure_world_environment(cfg: Dictionary) -> void:
	if world_env == null or not is_instance_valid(world_env):
		var existing: Node = get_node_or_null("HarareWorldEnvironment")
		if existing is WorldEnvironment:
			world_env = existing as WorldEnvironment
		else:
			world_env = WorldEnvironment.new()
			world_env.name = "HarareWorldEnvironment"
			add_child(world_env)

	var sky_mat: Material = _build_sky_material(cfg)
	sky_res = Sky.new()
	sky_res.sky_material = sky_mat
	sky_res.radiance_size = Sky.RADIANCE_SIZE_256

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky_res

	# ACES Filmic tonemapping + subtle color grading (Forward+ & OpenGL3 safe)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(cfg["exposure"])
	env.tonemap_white = float(cfg["tonemap_white"])
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = float(cfg.get("adjustment_contrast", 1.06))
	env.adjustment_saturation = float(cfg.get("adjustment_saturation", 1.08))

	# Warm dusk-blue sky ambient so shadowed facades stay luminous slate-blue while sunlit faces glow gold
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = cfg.get("ambient_color", Color(0.48, 0.56, 0.72)) as Color
	env.ambient_light_sky_contribution = float(cfg["ambient_sky_contribution"])
	env.ambient_light_energy = float(cfg["ambient_energy"])
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Subtle warm bloom so low sun & sunlit highlights glow softly without blowing out textures
	env.glow_enabled = true
	env.glow_intensity = float(cfg.get("glow_intensity", 0.45))
	env.glow_bloom = float(cfg.get("glow_bloom", 0.12))
	env.glow_hdr_threshold = float(cfg.get("glow_hdr_threshold", 1.15))
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	# Warm golden-amber horizon atmospheric depth haze blending distant Harare skyline
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = float(cfg.get("fog_depth_begin", 220.0))
	env.fog_depth_end = float(cfg.get("fog_depth_end", 1100.0))
	env.fog_depth_curve = float(cfg.get("fog_depth_curve", 1.15))
	env.fog_density = float(cfg.get("fog_density", 0.78))
	env.fog_light_color = cfg["fog_color"] as Color
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = float(cfg.get("fog_sun_scatter", 0.35))
	env.fog_sky_affect = float(cfg.get("fog_sky_affect", 0.30))

	_apply_renderer_safety_guards(env)

	environment_res = env
	world_env.environment = env


func _apply_renderer_safety_guards(env: Environment) -> void:
	# Explicitly disable Forward+-only heavy GI/reflection passes that cause
	# unsupported warnings or artifacts in OpenGL3 Compatibility mode.
	env.sdfgi_enabled = false
	env.ssr_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false

	if is_compatibility_renderer():
		env.ssao_enabled = false
	else:
		# Subtle SSAO for architectural depth in Forward+
		env.ssao_enabled = true
		env.ssao_radius = 1.2
		env.ssao_intensity = 1.15
		env.ssao_power = 1.5
		env.ssao_detail = 0.4
		env.ssao_horizon = 0.08
		env.ssao_light_affect = 0.2


func _build_sky_material(cfg: Dictionary) -> Material:
	if str(cfg.get("sky_mode", "procedural")) == "sunset_shader":
		if _sunset_shader == null:
			_sunset_shader = Shader.new()
			_sunset_shader.code = GOLDEN_SUNSET_SKY_SHADER_CODE
		var smat := ShaderMaterial.new()
		smat.shader = _sunset_shader
		smat.set_shader_parameter("sky_top_color", cfg["sky_top"] as Color)
		smat.set_shader_parameter("sky_mid_color", cfg.get("sky_mid", Color(0.84, 0.56, 0.44)) as Color)
		smat.set_shader_parameter("sky_horizon_color", cfg["sky_horizon"] as Color)
		smat.set_shader_parameter("ground_horizon_color", cfg["ground_horizon"] as Color)
		smat.set_shader_parameter("ground_bottom_color", cfg["ground_bottom"] as Color)
		_sky_type = "procedural_sunset_shader"
		return smat

	_sky_type = "procedural"
	var proc := ProceduralSkyMaterial.new()
	proc.sky_top_color = cfg["sky_top"] as Color
	proc.sky_horizon_color = cfg["sky_horizon"] as Color
	proc.sky_curve = 0.14
	proc.sky_energy_multiplier = 1.0
	proc.ground_bottom_color = cfg["ground_bottom"] as Color
	proc.ground_horizon_color = cfg["ground_horizon"] as Color
	proc.ground_curve = 0.06
	proc.ground_energy_multiplier = 1.0
	proc.sun_angle_max = 2.0
	proc.sun_curve = 0.04
	return proc


func _refresh_summary() -> void:
	_summary = {
		"preset": _active_preset,
		"hdri_loaded": false,
		"hdri_path": "",
		"sky_type": _sky_type,
		"renderer_method": _get_active_renderer_label(),
		"compatibility_safe": true,
		"sun_energy": sun_light.light_energy if is_instance_valid(sun_light) else 0.0,
		"sun_rot_deg": sun_light.rotation_degrees if is_instance_valid(sun_light) else Vector3.ZERO,
		"shadow_max_distance": (
			sun_light.directional_shadow_max_distance if is_instance_valid(sun_light) else 0.0
		),
		"tonemap_mode": "ACES",
		"tonemap_exposure": environment_res.tonemap_exposure if environment_res != null else 1.05,
		"tonemap_white": environment_res.tonemap_white if environment_res != null else 6.0,
		"adjustment_enabled": environment_res.adjustment_enabled if environment_res != null else false,
		"glow_enabled": environment_res.glow_enabled if environment_res != null else false,
		"glow_bloom": environment_res.glow_bloom if environment_res != null else 0.12,
		"glow_intensity": environment_res.glow_intensity if environment_res != null else 0.45,
		"ambient_sky_contribution": (
			environment_res.ambient_light_sky_contribution if environment_res != null else 0.60
		),
		"ambient_light_energy": (
			environment_res.ambient_light_energy if environment_res != null else 0.50
		),
		"fog_enabled": environment_res.fog_enabled if environment_res != null else false,
		"fog_mode": "DEPTH",
		"fog_depth_begin": environment_res.fog_depth_begin if environment_res != null else 220.0,
		"fog_depth_end": environment_res.fog_depth_end if environment_res != null else 1100.0,
		"fog_density": environment_res.fog_density if environment_res != null else 0.78,
		"fog_sun_scatter": environment_res.fog_sun_scatter if environment_res != null else 0.35,
		"ssao_enabled": environment_res.ssao_enabled if environment_res != null else false,
		"reflections_enabled": (
			environment_res.reflected_light_source == Environment.REFLECTION_SOURCE_SKY
			if environment_res != null else false
		),
		"sun_shadows_enabled": sun_light.shadow_enabled if is_instance_valid(sun_light) else false,
	}

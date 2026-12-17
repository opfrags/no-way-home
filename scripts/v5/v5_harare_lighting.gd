class_name V5HarareLighting
extends Node3D
## =============================================================================
## No Way Home (V5/V8) — Harare CBD Highveld Atmosphere & Dual-Tier Lighting
## -----------------------------------------------------------------------------
## Authentic Harare Highveld (1,490m altitude) atmosphere calibrated for both
## Forward+ (PC Vulkan/D3D12) and OpenGL3 Compatibility (gl_compatibility):
##   - Safe Godot 4.3 renderer detection (CLI --rendering-method +
##     ProjectSettings.get_setting_with_override; never calls Godot 4.4-only
##     RenderingServer.get_current_rendering_method()).
##   - Crisp Zimbabwean Highveld Sky: deep cerulean-cobalt zenith
##     Color(0.14, 0.34, 0.68), warm sunlit horizon (Color(0.86, 0.78, 0.68) at
##     midday; Color(0.95, 0.68, 0.42) at golden hour), and warm African
##     earth/terracotta ground bounce Color(0.36, 0.28, 0.22).
##   - Zero-Overexposure ACES Filmic Grading: TONE_MAPPER_ACES,
##     tonemap_exposure = 0.88, tonemap_white = 6.0, adjustment_contrast = 1.08,
##     adjustment_saturation = 1.12.
##   - Subtle Warm Dusty-Amber Highveld Depth Haze: FOG_MODE_EXPONENTIAL,
##     fog_density = 0.0014, fog_aerial_perspective = 0.35.
##   - Balanced Sunlight & Cool-Sky Bounce: sun_energy = 1.75, warm #FFF0D6
##     sunlight, ambient_light_energy = 0.58.
## =============================================================================

signal lighting_ready(summary: Dictionary)

const GOLDEN_SUNSET_SKY_SHADER_CODE: String = """
shader_type sky;

uniform vec3 sky_top_color : source_color = vec3(0.14, 0.34, 0.68);
uniform vec3 sky_mid_color : source_color = vec3(0.68, 0.58, 0.56);
uniform vec3 sky_horizon_color : source_color = vec3(0.95, 0.68, 0.42);
uniform vec3 ground_horizon_color : source_color = vec3(0.68, 0.50, 0.36);
uniform vec3 ground_bottom_color : source_color = vec3(0.36, 0.28, 0.22);
uniform vec3 sun_core_color : source_color = vec3(1.0, 0.941, 0.839);
uniform vec3 sun_halo_color : source_color = vec3(1.0, 0.76, 0.40);
uniform vec3 cloud_lit_color : source_color = vec3(0.98, 0.78, 0.54);
uniform vec3 cloud_shadow_color : source_color = vec3(0.34, 0.34, 0.44);
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.38;
uniform float sun_disc_size : hint_range(0.005, 0.08) = 0.020;
uniform float sky_energy : hint_range(0.2, 3.0) = 1.00;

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

float fbm3(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p = rot * p * 2.05 + vec2(7.3, 13.7);
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	vec3 sun_dir = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : normalize(vec3(-0.84, 0.37, -0.40));
	float sun_dot = max(dot(dir, sun_dir), 0.0);

	// 3-stop Harare Highveld sky gradient: warm sunlit horizon -> soft mid -> deep cerulean-cobalt zenith
	float h_mid = smoothstep(0.0, 0.18, max(y, 0.0));
	float h_top = smoothstep(0.12, 0.50, max(y, 0.0));
	vec3 sky_col = mix(sky_horizon_color, sky_mid_color, h_mid);
	sky_col = mix(sky_col, sky_top_color, h_top);

	// Restrained warm golden-amber solar scatter along the horizon near the sun
	float horizon_band = exp(-abs(y) * 5.0);
	float wide_glow = pow(sun_dot, 3.8) * 0.42 + pow(sun_dot, 14.0) * 0.56;
	sky_col += sun_halo_color * wide_glow * (0.35 + 0.65 * horizon_band);

	// High-altitude Zimbabwean dry-season clouds (skip heavy FBM during low-res cubemap bake)
	if (y > 0.02 && !AT_CUBEMAP_PASS) {
		vec2 uv = dir.xz / (y + 0.14) * 0.48;
		uv.y *= 0.58;
		float n1 = fbm3(uv + vec2(1.4, -0.8));
		float n2 = value_noise(uv * 2.3 + vec2(n1 * 0.75, 3.2));
		float combined = n1 * 0.68 + n2 * 0.32;
		float density = smoothstep(1.0 - cloud_coverage - 0.10, 0.72, combined);
		float horizon_fade = smoothstep(0.02, 0.11, y) * (1.0 - smoothstep(0.55, 0.90, y));
		float cloud_mask = density * horizon_fade * 0.74;

		float rim = clamp(pow(sun_dot, 2.0) * 0.78 + (1.0 - density) * 0.32, 0.0, 1.0);
		vec3 cloud_col = mix(cloud_shadow_color, cloud_lit_color, rim);
		cloud_col += sun_core_color * pow(sun_dot, 9.0) * 0.32;
		sky_col = mix(sky_col, cloud_col, cloud_mask);
	}

	// Crisp Highveld sun disc + soft solar corona (controlled HDR peak to avoid whiteout)
	float sun_angle = acos(clamp(dot(dir, sun_dir), -1.0, 1.0));
	float corona = exp(-sun_angle / (sun_disc_size * 3.6)) * 0.68;
	float disc = smoothstep(sun_disc_size * 1.25, sun_disc_size * 0.55, sun_angle);
	sky_col += sun_halo_color * corona;
	sky_col = mix(sky_col, sun_core_color * 2.0, disc * smoothstep(-0.02, 0.02, y));

	// Ground hemisphere (warm African red-earth / terracotta bounce instead of sterile grey)
	float g_blend = smoothstep(0.0, -0.28, y);
	vec3 ground_col = mix(ground_horizon_color, ground_bottom_color, g_blend);
	float horizon_mix = smoothstep(-0.02, 0.02, y);
	COLOR = mix(ground_col, sky_col, horizon_mix) * sky_energy;
}
"""

const PRESETS: Dictionary = {
	"golden_hour": {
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
		"sky_mode": "sunset_shader",
		"sky_top": Color(0.14, 0.34, 0.68), # Deep cerulean-cobalt Highveld zenith
		"sky_mid": Color(0.68, 0.58, 0.56),
		"sky_horizon": Color(0.95, 0.68, 0.42), # Warm sunlit golden-hour horizon
		"ground_bottom": Color(0.36, 0.28, 0.22), # Warm African earth/terracotta bounce
		"ground_horizon": Color(0.68, 0.50, 0.36),
		"shadow_max_distance": 220.0,
	},
	"afternoon": {
		"sun_rot_deg": Vector3(-36.0, -48.0, 0.0),
		"sun_energy": 1.75,
		"sun_color": Color(1.0, 0.941, 0.839), # #FFF0D6 warm Harare sunlight
		"sun_angular_distance": 0.65,
		"ambient_color": Color(0.56, 0.68, 0.86),
		"ambient_energy": 0.58,
		"ambient_sky_contribution": 0.70,
		"exposure": 0.88,
		"tonemap_white": 6.0,
		"adjustment_contrast": 1.08,
		"adjustment_saturation": 1.12,
		"glow_intensity": 0.30,
		"glow_bloom": 0.05,
		"glow_hdr_threshold": 1.40,
		"fog_color": Color(0.86, 0.78, 0.66), # Warm dusty-amber Highveld haze
		"fog_light_energy": 0.82,
		"fog_density": 0.0014,
		"fog_sun_scatter": 0.40,
		"fog_sky_affect": 0.26,
		"fog_aerial_perspective": 0.35,
		"sky_mode": "procedural",
		"sky_top": Color(0.14, 0.34, 0.68), # Deep cerulean-cobalt Highveld zenith
		"sky_horizon": Color(0.86, 0.78, 0.68), # Warm sunlit Highveld horizon
		"ground_bottom": Color(0.36, 0.28, 0.22), # Warm African earth/terracotta bounce
		"ground_horizon": Color(0.66, 0.52, 0.38),
		"shadow_max_distance": 220.0,
	},
	"noon": {
		"sun_rot_deg": Vector3(-56.0, -34.0, 0.0),
		"sun_energy": 1.75,
		"sun_color": Color(1.0, 0.941, 0.839), # #FFF0D6 warm Harare sunlight
		"sun_angular_distance": 0.55,
		"ambient_color": Color(0.56, 0.70, 0.88),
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
		"sky_mode": "procedural",
		"sky_top": Color(0.14, 0.34, 0.68), # Deep cerulean-cobalt Highveld zenith
		"sky_horizon": Color(0.86, 0.78, 0.68), # Warm sunlit midday horizon
		"ground_bottom": Color(0.36, 0.28, 0.22), # Warm African earth/terracotta bounce
		"ground_horizon": Color(0.64, 0.52, 0.40),
		"shadow_max_distance": 220.0,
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
	return _get_active_renderer_label().begins_with("gl_compatibility")


func _get_active_renderer_label() -> String:
	# Godot 4.3 safe renderer detection: never use RenderingServer.get_current_rendering_method()
	# (added in Godot 4.4). Check CLI --rendering-method override first, then ProjectSettings.
	var args: PackedStringArray = OS.get_cmdline_args()
	for i: int in range(args.size() - 1):
		if args[i] == "--rendering-method":
			return str(args[i + 1])
	var setting_method: String = str(
		ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method")
	)
	if not setting_method.is_empty():
		return setting_method
	return "gl_compatibility" if RenderingServer.get_rendering_device() == null else "forward_plus"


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
		var cfg: Dictionary = PRESETS["golden_hour"] as Dictionary
		_active_preset = "golden_hour"
		_ensure_sun_light(cfg)
		_ensure_world_environment(cfg)
		_refresh_summary()
		return

	# For alternate Time-of-Day presets (Dusk / Night / Dawn), preserve the loader's
	# palette and sun direction while enforcing calibrated ACES, Highveld fog, shadows,
	# and safe dual-tier Forward+/Compatibility graphics features.
	if is_instance_valid(sun_light):
		_apply_sun_shadow_calibration(sun_light, 220.0)

	if is_instance_valid(world_env) and world_env.environment != null:
		var env: Environment = world_env.environment
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var proc: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial
			proc.sky_curve = 0.14
			proc.ground_curve = 0.06
			proc.sun_angle_max = 2.0
			proc.sun_curve = 0.04
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 0.88
		env.tonemap_white = 6.0
		env.ambient_light_sky_contribution = 0.65
		env.ambient_light_energy = 0.58
		env.glow_enabled = true
		env.glow_intensity = 0.32
		env.glow_bloom = 0.05
		env.glow_hdr_threshold = 1.35
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = 1.08
		env.adjustment_saturation = 1.12
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_light_color = Color(0.88, 0.77, 0.62)
		env.fog_light_energy = 0.82
		env.fog_density = 0.0014
		env.fog_sky_affect = 0.28
		env.fog_sun_scatter = 0.45
		env.fog_aerial_perspective = 0.35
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
	sun_light.light_angular_distance = float(cfg.get("sun_angular_distance", 0.75))
	_apply_sun_shadow_calibration(sun_light, float(cfg.get("shadow_max_distance", 220.0)))


func _apply_sun_shadow_calibration(light: DirectionalLight3D, max_dist: float) -> void:
	var compat: bool = is_compatibility_renderer()
	light.shadow_enabled = true
	light.shadow_bias = 0.045
	light.shadow_normal_bias = 1.0
	light.shadow_blur = 1.5
	light.shadow_opacity = 0.78
	light.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if compat
		else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	)
	light.directional_shadow_max_distance = minf(max_dist, 120.0) if compat else max_dist
	light.directional_shadow_blend_splits = true
	light.directional_shadow_fade_start = 0.82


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

	# Zero-overexposure ACES Filmic tonemapping + rich filmic Harare color grading
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(cfg.get("exposure", 0.88))
	env.tonemap_white = float(cfg.get("tonemap_white", 6.0))
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = float(cfg.get("adjustment_contrast", 1.08))
	env.adjustment_saturation = float(cfg.get("adjustment_saturation", 1.12))

	# Subtle cool-sky ambient bounce paired with warm terracotta ground bounce for sunlit vs shaded contrast
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = cfg.get("ambient_color", Color(0.52, 0.64, 0.84)) as Color
	env.ambient_light_sky_contribution = float(cfg.get("ambient_sky_contribution", 0.65))
	env.ambient_light_energy = float(cfg.get("ambient_energy", 0.58))
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Restrained bloom so sunlit tiles/stone never blow out to white
	env.glow_enabled = true
	env.glow_intensity = float(cfg.get("glow_intensity", 0.32))
	env.glow_bloom = float(cfg.get("glow_bloom", 0.05))
	env.glow_hdr_threshold = float(cfg.get("glow_hdr_threshold", 1.35))
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Subtle Warm Dusty-Amber Highveld Depth Haze (Exponential — Forward+ & Compatibility)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = cfg.get("fog_color", Color(0.88, 0.77, 0.62)) as Color
	env.fog_light_energy = float(cfg.get("fog_light_energy", 0.82))
	env.fog_density = float(cfg.get("fog_density", 0.0014))
	env.fog_sky_affect = float(cfg.get("fog_sky_affect", 0.28))
	env.fog_sun_scatter = float(cfg.get("fog_sun_scatter", 0.45))
	env.fog_aerial_perspective = float(cfg.get("fog_aerial_perspective", 0.35))

	_apply_renderer_safety_guards(env)

	environment_res = env
	world_env.environment = env


func _apply_renderer_safety_guards(env: Environment) -> void:
	# Keep SDFGI/SSR off for stability & budget; gate SSAO/SSIL/Volumetric Fog to Forward+ only
	# so OpenGL3 Compatibility never emits errors or rendering artifacts.
	env.sdfgi_enabled = false
	env.ssr_enabled = false

	if is_compatibility_renderer():
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.volumetric_fog_enabled = false
	else:
		# Forward+ only: architectural contact AO, warm indirect bounce, and subtle dusty sunbeam fog
		env.ssao_enabled = true
		env.ssao_radius = 1.6
		env.ssao_intensity = 1.65
		env.ssao_power = 1.5
		env.ssao_detail = 0.5
		env.ssao_horizon = 0.06
		env.ssao_light_affect = 0.22

		env.ssil_enabled = true
		env.ssil_radius = 3.5
		env.ssil_intensity = 0.65
		env.ssil_sharpness = 0.98
		env.ssil_normal_rejection = 1.0

		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.0040
		env.volumetric_fog_anisotropy = 0.62
		env.volumetric_fog_albedo = Color(0.90, 0.80, 0.66)
		env.volumetric_fog_emission = Color(0.16, 0.12, 0.08)
		env.volumetric_fog_emission_energy = 0.04
		env.volumetric_fog_length = 110.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_ambient_inject = 0.12
		env.volumetric_fog_sky_affect = 0.18
		env.volumetric_fog_temporal_reprojection_enabled = true
		env.volumetric_fog_temporal_reprojection_amount = 0.9


func _build_sky_material(cfg: Dictionary) -> Material:
	if str(cfg.get("sky_mode", "procedural")) == "sunset_shader":
		if _sunset_shader == null:
			_sunset_shader = Shader.new()
			_sunset_shader.code = GOLDEN_SUNSET_SKY_SHADER_CODE
		var smat := ShaderMaterial.new()
		smat.shader = _sunset_shader
		smat.set_shader_parameter("sky_top_color", cfg["sky_top"] as Color)
		smat.set_shader_parameter("sky_mid_color", cfg.get("sky_mid", Color(0.68, 0.58, 0.56)) as Color)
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
		"tonemap_exposure": environment_res.tonemap_exposure if environment_res != null else 0.88,
		"tonemap_white": environment_res.tonemap_white if environment_res != null else 6.0,
		"adjustment_enabled": environment_res.adjustment_enabled if environment_res != null else false,
		"adjustment_contrast": environment_res.adjustment_contrast if environment_res != null else 1.08,
		"adjustment_saturation": environment_res.adjustment_saturation if environment_res != null else 1.12,
		"glow_enabled": environment_res.glow_enabled if environment_res != null else false,
		"glow_bloom": environment_res.glow_bloom if environment_res != null else 0.05,
		"glow_intensity": environment_res.glow_intensity if environment_res != null else 0.32,
		"ambient_sky_contribution": (
			environment_res.ambient_light_sky_contribution if environment_res != null else 0.65
		),
		"ambient_light_energy": (
			environment_res.ambient_light_energy if environment_res != null else 0.58
		),
		"fog_enabled": environment_res.fog_enabled if environment_res != null else false,
		"fog_mode": "EXPONENTIAL",
		"fog_light_color": environment_res.fog_light_color if environment_res != null else Color(0.88, 0.77, 0.62),
		"fog_light_energy": environment_res.fog_light_energy if environment_res != null else 0.82,
		"fog_density": environment_res.fog_density if environment_res != null else 0.0014,
		"fog_sky_affect": environment_res.fog_sky_affect if environment_res != null else 0.28,
		"fog_sun_scatter": environment_res.fog_sun_scatter if environment_res != null else 0.45,
		"fog_aerial_perspective": environment_res.fog_aerial_perspective if environment_res != null else 0.35,
		"ssao_enabled": environment_res.ssao_enabled if environment_res != null else false,
		"ssil_enabled": environment_res.ssil_enabled if environment_res != null else false,
		"volumetric_fog_enabled": environment_res.volumetric_fog_enabled if environment_res != null else false,
		"reflections_enabled": (
			environment_res.reflected_light_source == Environment.REFLECTION_SOURCE_SKY
			if environment_res != null else false
		),
		"sun_shadows_enabled": sun_light.shadow_enabled if is_instance_valid(sun_light) else false,
	}

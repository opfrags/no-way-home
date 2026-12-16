class_name V5HarareLighting
extends Node3D
## =============================================================================
## No Way Home (V5) — Realistic Harare Highveld Lighting & HDRI Sky
## -----------------------------------------------------------------------------
## Wires the CC0 Highveld HDRI sky (res://assets/lighting/harare_highveld_sky_1k.hdr)
## into PanoramaSkyMaterial + WorldEnvironment with:
##   - ACES Filmic tonemapping
##   - Crisp Harare afternoon DirectionalLight3D with soft 4-split PCF shadows
##   - Subtle SSAO for architectural grounding & recessed colonnades
##   - Real sky reflections on glass skyscrapers (RBZ, Joina City, Old Mutual,
##     Karigamombe Centre, Fidelity Life Tower)
##   - Warm Harare Highveld aerial perspective atmosphere
## =============================================================================

signal lighting_ready(summary: Dictionary)

const HDRI_CANDIDATES: PackedStringArray = [
	"res://assets/lighting/harare_highveld_sky_1k.hdr",
	"res://v5_staging/lighting/harare_highveld_sky_1k.hdr",
]

const PRESETS: Dictionary = {
	"afternoon": {
		"sun_rot_deg": Vector3(-42.0, -48.0, 0.0),
		"sun_energy": 1.55,
		"sun_color": Color(1.0, 0.94, 0.84),
		"ambient_energy": 0.55,
		"exposure": 1.05,
		"fog_color": Color(0.84, 0.85, 0.88),
		"fog_density": 0.00016,
		"sky_top": Color(0.16, 0.42, 0.80),
		"sky_horizon": Color(0.76, 0.83, 0.90),
	},
	"noon": {
		"sun_rot_deg": Vector3(-62.0, -30.0, 0.0),
		"sun_energy": 1.65,
		"sun_color": Color(1.0, 0.98, 0.93),
		"ambient_energy": 0.60,
		"exposure": 1.00,
		"fog_color": Color(0.80, 0.85, 0.92),
		"fog_density": 0.00013,
		"sky_top": Color(0.14, 0.44, 0.84),
		"sky_horizon": Color(0.70, 0.82, 0.94),
	},
	"golden_hour": {
		"sun_rot_deg": Vector3(-18.0, -76.0, 0.0),
		"sun_energy": 1.25,
		"sun_color": Color(1.0, 0.76, 0.48),
		"ambient_energy": 0.42,
		"exposure": 1.08,
		"fog_color": Color(0.92, 0.72, 0.54),
		"fog_density": 0.00022,
		"sky_top": Color(0.22, 0.34, 0.62),
		"sky_horizon": Color(0.95, 0.66, 0.42),
	},
}

@export var auto_build_on_ready: bool = true
@export var default_preset: String = "afternoon"

var sun_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var environment_res: Environment = null
var sky_res: Sky = null

var _hdri_loaded: bool = false
var _hdri_path: String = ""
var _sky_type: String = "procedural"
var _active_preset: String = "afternoon"
var _summary: Dictionary = {}


func _ready() -> void:
	if auto_build_on_ready and world_env == null:
		build_lighting(default_preset)


func setup(_unused: Variant = null) -> Dictionary:
	return build_lighting(default_preset)


func build_lighting(preset_name: String = "afternoon") -> Dictionary:
	_active_preset = preset_name if PRESETS.has(preset_name) else "afternoon"
	var cfg: Dictionary = PRESETS[_active_preset] as Dictionary

	_ensure_sun_light(cfg)
	_ensure_world_environment(cfg)

	_summary = {
		"preset": _active_preset,
		"hdri_loaded": _hdri_loaded,
		"hdri_path": _hdri_path,
		"sky_type": _sky_type,
		"tonemap_mode": "ACES",
		"ssao_enabled": environment_res.ssao_enabled if environment_res != null else false,
		"reflections_enabled": (
			environment_res.reflected_light_source == Environment.REFLECTION_SOURCE_SKY
			if environment_res != null else false
		),
		"sun_shadows_enabled": sun_light.shadow_enabled if sun_light != null else false,
	}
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
	return _hdri_loaded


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
	sun_light.light_angular_distance = 0.65

	# Crisp afternoon sunlight with soft 4-split PCF shadows
	sun_light.shadow_enabled = true
	sun_light.shadow_bias = 0.04
	sun_light.shadow_normal_bias = 1.2
	sun_light.shadow_blur = 1.65
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 450.0
	sun_light.directional_shadow_blend_splits = true
	sun_light.directional_shadow_fade_start = 0.85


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

	# ACES Filmic tonemapping
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(cfg["exposure"])
	env.tonemap_white = 6.0

	# Sky ambient + real sky reflections on glass skyscrapers (RBZ, Joina, Old Mutual, Karigamombe)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.ambient_light_energy = float(cfg["ambient_energy"])
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Subtle SSAO for architectural depth
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.35
	env.ssao_power = 1.5
	env.ssao_detail = 0.4
	env.ssao_horizon = 0.08
	env.ssao_light_affect = 0.2

	# Subtle glow for sunlit glass skyscraper highlights
	env.glow_enabled = true
	env.glow_intensity = 0.26
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.15

	# Warm Harare Highveld atmospheric haze
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = cfg["fog_color"] as Color
	env.fog_light_energy = 1.05
	env.fog_sun_scatter = 0.18
	env.fog_density = float(cfg["fog_density"])
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.25

	environment_res = env
	world_env.environment = env


func _build_sky_material(cfg: Dictionary) -> Material:
	var tex: Texture2D = _load_hdri_texture()
	if tex != null:
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = tex
		pano.energy_multiplier = 1.08
		pano.filter = true
		_hdri_loaded = true
		_sky_type = "panorama_hdri"
		return pano

	_hdri_loaded = false
	_sky_type = "procedural_fallback"
	var proc := ProceduralSkyMaterial.new()
	proc.sky_top_color = cfg["sky_top"] as Color
	proc.sky_horizon_color = cfg["sky_horizon"] as Color
	proc.ground_bottom_color = Color(0.24, 0.22, 0.20)
	proc.ground_horizon_color = Color(0.58, 0.56, 0.52)
	proc.sun_angle_max = 28.0
	proc.sun_curve = 0.12
	return proc


func _load_hdri_texture() -> Texture2D:
	for cand: String in HDRI_CANDIDATES:
		if ResourceLoader.exists(cand):
			var res: Resource = load(cand)
			if res is Texture2D:
				_hdri_path = cand
				return res as Texture2D

		var abs_path: String = ProjectSettings.globalize_path(cand)
		if FileAccess.file_exists(abs_path):
			var img := Image.new()
			var err: Error = img.load(abs_path)
			if err == OK and not img.is_empty():
				var img_tex: ImageTexture = ImageTexture.create_from_image(img)
				if img_tex != null:
					_hdri_path = cand
					return img_tex
	return null

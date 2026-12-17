shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Joina City V8 Precast Stone Cladding, Concrete Curbs & Speke Ave Pavers Shader
// Optimized: cuts 6 inline noise calls down to 3 lightweight evaluations
// (2-octave macro + 1 micro grain) using dFdx/dFdy screen-space normal detail.
// Grime-tuned: desaturates bright sidewalks/pavers ~20%, caps blinding whites,
// injects warm Highveld dust & subtle grime stains across flat pavers and walls.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.85;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

uniform float weathering_scale : hint_range(0.02, 1.0) = 0.16;
uniform float weathering_strength : hint_range(0.0, 0.6) = 0.26;
uniform vec4 weather_warm_tint : source_color = vec4(0.84, 0.76, 0.63, 1.0);
uniform float sun_bleach_guard : hint_range(0.6, 1.0) = 0.82;
uniform float desaturate_amount : hint_range(0.0, 0.6) = 0.22;

uniform float roughness_base : hint_range(0.2, 1.0) = 0.84;
uniform float roughness_variation : hint_range(0.0, 0.35) = 0.12;
uniform float micro_grain_scale : hint_range(2.0, 48.0) = 14.0;
uniform float micro_normal_strength : hint_range(0.0, 0.5) = 0.15;

uniform float ground_grime_height : hint_range(0.0, 3.0) = 0.75;
uniform float ground_grime_strength : hint_range(0.0, 1.0) = 0.48;
uniform vec4 ground_grime_color : source_color = vec4(0.26, 0.21, 0.16, 1.0);
uniform vec4 dust_color : source_color = vec4(0.68, 0.58, 0.44, 1.0);
uniform float flat_dust_strength : hint_range(0.0, 0.6) = 0.22;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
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

// Fast 2-octave FBM
float fbm2(vec2 p) {
	float v = 0.65 * value_noise(p);
	v += 0.35 * value_noise(p * 2.13 + vec2(9.2, 4.7));
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 base_col = texture(albedo_tex, uv).rgb * albedo_color.rgb;

	// Desaturate overly bright/neon sidewalks & Speke Ave pavers by ~20%.
	float luma = dot(base_col, vec3(0.299, 0.587, 0.114));
	base_col = mix(base_col, vec3(luma), desaturate_amount);

	// Triplanar-friendly 2D projection derived from world position.
	vec2 w_coord = mix(
		v_world_pos.xy + vec2(v_world_pos.z * 0.65, 0.0),
		v_world_pos.xz,
		smoothstep(0.55, 0.85, abs(v_world_normal.y))
	);

	// World-space tonal weathering & Highveld ochre warmth (prevents sterile white slabs).
	float w_noise = fbm2(w_coord * weathering_scale);
	float tone_shift = mix(1.0 - weathering_strength * 0.55, 1.0 + weathering_strength * 0.25, w_noise);
	vec3 weathered_col = base_col * tone_shift;
	weathered_col = mix(
		weathered_col,
		weathered_col * weather_warm_tint.rgb,
		smoothstep(0.40, 0.82, w_noise) * weathering_strength
	);

	// Hard anti-blowout cap for sunlit stone & pavers under Harare afternoon sun.
	weathered_col = min(weathered_col * sun_bleach_guard, vec3(0.76));

	// Single micro-grain sample + screen-space derivative normal (zero extra noise taps).
	float g_c = value_noise(w_coord * micro_grain_scale);
	float gx = dFdx(g_c) * micro_normal_strength * 6.0;
	float gy = dFdy(g_c) * micro_normal_strength * 6.0;
	vec3 micro_nmap = normalize(vec3(-gx, -gy, 1.0)) * 0.5 + 0.5;

	if (use_normal_map) {
		vec3 tex_n = texture(normal_tex, uv).rgb;
		NORMAL_MAP = mix(tex_n, micro_nmap, 0.25);
		NORMAL_MAP_DEPTH = normal_scale;
	} else {
		NORMAL_MAP = micro_nmap;
		NORMAL_MAP_DEPTH = clamp(micro_normal_strength * 2.4, 0.0, 1.0);
	}

	// Ground splash grime on vertical walls/curbs + subtle Highveld dust & foot-traffic stains on flat pavers.
	float up_mask = smoothstep(0.60, 0.90, v_world_normal.y);
	float vertical_mask = 1.0 - smoothstep(0.65, 0.92, abs(v_world_normal.y));
	float grime_edge_noise = (g_c - 0.5) * (ground_grime_height * 0.45);
	float grime_t = smoothstep(ground_grime_height + grime_edge_noise, 0.0, max(v_world_pos.y, 0.0));
	float wall_grime = grime_t * vertical_mask * ground_grime_strength;

	float flat_dust = up_mask * smoothstep(0.35, 0.78, w_noise) * flat_dust_strength;
	float flat_stain = up_mask * smoothstep(0.66, 0.90, 1.0 - w_noise) * 0.16;

	vec3 final_col = mix(weathered_col, dust_color.rgb, clamp(flat_dust, 0.0, 0.35));
	final_col = mix(final_col, ground_grime_color.rgb, clamp(wall_grime + flat_stain, 0.0, 0.80));

	float final_roughness = roughness_base
		+ (g_c - 0.5) * roughness_variation
		+ (w_noise - 0.5) * (roughness_variation * 0.65);
	final_roughness = mix(final_roughness, 0.95, clamp(wall_grime * 0.65 + flat_dust, 0.0, 0.85));

	ALBEDO = final_col;
	METALLIC = 0.0;
	ROUGHNESS = clamp(final_roughness, 0.38, 0.98);
	SPECULAR = 0.28;
}

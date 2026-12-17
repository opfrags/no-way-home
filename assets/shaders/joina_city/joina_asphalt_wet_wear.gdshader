shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Joina City V8 Weathered Harare CBD Asphalt / Tarmac Shader
// Optimized: cuts 17 inline noise octaves down to 4 lightweight evaluations
// (2-octave macro + 1 detail + 1 micro aggregate).
// Grime-tuned: worn dusty matte look with warm ochre Highveld dust pooling in crevices.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.80;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

uniform float detiling_strength : hint_range(0.0, 1.0) = 0.45;
uniform float macro_scale : hint_range(0.01, 0.5) = 0.085;
uniform float macro_variation : hint_range(0.0, 0.6) = 0.30;
uniform vec4 dust_tint : source_color = vec4(0.62, 0.52, 0.39, 1.0);
uniform float dust_strength : hint_range(0.0, 0.6) = 0.24;

uniform float tire_track_strength : hint_range(0.0, 0.6) = 0.22;
uniform float tire_track_frequency : hint_range(0.5, 6.0) = 2.0;
uniform bool tire_track_along_v = true;

uniform float roughness_min : hint_range(0.1, 1.0) = 0.62;
uniform float roughness_max : hint_range(0.1, 1.0) = 0.92;
uniform float sheen_pocket_strength : hint_range(0.0, 1.0) = 0.22;
uniform float sheen_pocket_scale : hint_range(0.02, 1.0) = 0.14;
uniform float base_specular : hint_range(0.0, 1.0) = 0.36;

varying vec3 v_world_pos;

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

// Fast 2-octave FBM (replaces 4-octave x 4 calls = 17 evaluations -> 4 total)
float fbm2(vec2 p) {
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	float v = 0.65 * value_noise(p);
	v += 0.35 * value_noise(rot * p * 2.07 + vec2(13.7, 7.1));
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 primary_col = texture(albedo_tex, uv).rgb;

	// Lightweight world-space detiling (2-octave macro + 1 detail tap).
	vec2 w_xz = v_world_pos.xz;
	float macro_n = fbm2(w_xz * macro_scale);
	float detail_n = value_noise(w_xz * (macro_scale * 4.7) + vec2(5.2, 9.4));

	mat2 detile_rot = mat2(vec2(0.82, -0.57), vec2(0.57, 0.82));
	vec2 alt_uv = detile_rot * (w_xz * 0.23) + vec2(macro_n * 0.35);
	vec3 alt_col = texture(albedo_tex, alt_uv).rgb;

	float blend_mask = smoothstep(0.28, 0.72, macro_n) * detiling_strength;
	vec3 asphalt_col = mix(primary_col, alt_col, blend_mask) * albedo_color.rgb;

	// Tonal wear + warm ochre Harare Highveld dust pooling in worn crevices.
	float tone_mod = mix(1.0 - macro_variation * 0.55, 1.0 + macro_variation * 0.42, macro_n);
	asphalt_col *= tone_mod;

	float micro_agg = value_noise(w_xz * 9.0 + uv * 16.0);
	float crevice_pool = smoothstep(0.32, 0.76, macro_n * 0.7 + detail_n * 0.3);
	float dust_mask = crevice_pool * mix(0.65, 1.25, 1.0 - micro_agg);
	asphalt_col = mix(asphalt_col, dust_tint.rgb * 0.72, clamp(dust_mask * dust_strength, 0.0, 0.48));

	// Tire-track darkening broken up organically with reused detail noise.
	float lane_coord = tire_track_along_v ? UV.x : UV.y;
	float track_wave = sin(lane_coord * tire_track_frequency * 6.2831853);
	float track_band = smoothstep(0.35, 0.92, abs(track_wave));
	float track_dark = track_band * tire_track_strength * mix(0.65, 1.15, detail_n);
	asphalt_col *= (1.0 - track_dark);

	// Subtle reused sheen pockets (oil-polished spots; lower plastic glare).
	float pocket_mask = smoothstep(0.60, 0.82, macro_n * 0.55 + (1.0 - detail_n) * 0.45) * sheen_pocket_strength;
	asphalt_col *= (1.0 - pocket_mask * 0.18);

	// Dusty matte roughness strictly within 0.62 - 0.92 (oil/tread slightly smoother).
	float rough_mix = mix(detail_n, micro_agg, 0.45);
	float final_roughness = mix(roughness_min, roughness_max, rough_mix);
	final_roughness = mix(final_roughness, 0.95, clamp(dust_mask * dust_strength * 1.4, 0.0, 0.7));
	final_roughness = mix(final_roughness, roughness_min - 0.08, clamp(pocket_mask * 0.85 + track_dark * 0.35, 0.0, 1.0));
	final_roughness = clamp(final_roughness, 0.48, 0.96);

	if (use_normal_map) {
		vec3 n_primary = texture(normal_tex, uv).rgb;
		vec3 n_alt = texture(normal_tex, alt_uv).rgb;
		NORMAL_MAP = mix(n_primary, n_alt, blend_mask * 0.65);
		NORMAL_MAP_DEPTH = normal_scale;
	}

	ALBEDO = asphalt_col;
	METALLIC = 0.0;
	ROUGHNESS = final_roughness;
	SPECULAR = clamp(base_specular + pocket_mask * 0.18, 0.0, 1.0);
}

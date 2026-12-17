shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Joina City V8 Basement Parking B1 — Troweled Garage Concrete Shader
// Optimized: cuts 14 inline noise evaluations (3x 4-octave FBM + 2 value_noise)
// down to 3 lightweight evaluations (2-octave macro + 1 oil/detail tap).
// Grime-tuned: deepens oil & tire-track contrast, lowers sterile brightness,
// and adds fwidth() anti-aliasing on expansion joints.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility) renderers.

group_uniforms Base_Material;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.72;
uniform vec4 albedo_color : source_color = vec4(0.48, 0.47, 0.45, 1.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

group_uniforms Concrete_Breakup;
uniform float detiling_strength : hint_range(0.0, 1.0) = 0.44;
uniform float trowel_scale : hint_range(0.05, 2.0) = 0.24;
uniform float trowel_variation : hint_range(0.0, 0.4) = 0.22;
uniform float joint_grid_scale : hint_range(0.05, 1.0) = 0.16;
uniform float joint_darken : hint_range(0.0, 0.5) = 0.30;

group_uniforms Tire_And_Oil_Patches;
uniform float tire_track_strength : hint_range(0.0, 0.6) = 0.36;
uniform float tire_track_frequency : hint_range(0.2, 4.0) = 0.45;
uniform float oil_patch_scale : hint_range(0.05, 1.0) = 0.19;
uniform float oil_patch_strength : hint_range(0.0, 1.0) = 0.62;
uniform vec4 oil_tint : source_color = vec4(0.12, 0.13, 0.15, 1.0);

group_uniforms Roughness_And_Sheen;
uniform float roughness_min : hint_range(0.2, 0.6) = 0.36;
uniform float roughness_max : hint_range(0.6, 1.0) = 0.90;
uniform float base_specular : hint_range(0.0, 1.0) = 0.44;
uniform float damp_clearcoat : hint_range(0.0, 1.0) = 0.32;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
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

// Fast 2-octave FBM (replaces 3x 4-octave FBM + 2 value_noise = 14 -> 3 total evaluations)
float fbm2(vec2 p) {
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	float v = 0.65 * value_noise(p);
	v += 0.35 * value_noise(rot * p * 2.03 + vec2(17.3, 9.7));
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec2 w_xz = v_world_pos.xz;

	vec3 primary_col = texture(albedo_tex, uv).rgb;
	float macro_n = fbm2(w_xz * trowel_scale);
	float micro_n = value_noise(w_xz * (trowel_scale * 5.0) + vec2(8.1, 14.3));

	// Rotated world-space detiling tap so large basement bays never show grid repeats.
	mat2 detile_rot = mat2(vec2(0.84, -0.54), vec2(0.54, 0.84));
	vec2 alt_uv = detile_rot * (w_xz * 0.22) + vec2(macro_n * 0.25);
	vec3 alt_col = texture(albedo_tex, alt_uv).rgb;
	float blend_mask = smoothstep(0.30, 0.72, macro_n) * detiling_strength;
	vec3 col = mix(primary_col, alt_col, blend_mask) * albedo_color.rgb;

	// Power-trowel tonal swirl breakup.
	float swirl_mod = mix(1.0 - trowel_variation * 0.65, 1.0 + trowel_variation * 0.40, macro_n);
	col *= swirl_mod;

	// Anti-aliased saw-cut concrete expansion joints (~6m bays in world space).
	vec2 joint_cell = fract(w_xz * joint_grid_scale);
	vec2 joint_edge = min(joint_cell, 1.0 - joint_cell);
	float min_joint = min(joint_edge.x, joint_edge.y);
	float j_aa = max(fwidth(min_joint), 0.002);
	float joint_mask = 1.0 - smoothstep(0.005 - j_aa, 0.005 + j_aa, min_joint);
	col *= mix(1.0, 1.0 - joint_darken, joint_mask);

	// Deepened dual-lane tire-track rubber wear & smooth tread sheen.
	float track_wave = abs(sin(w_xz.x * tire_track_frequency * 3.1415926));
	float track_band = smoothstep(0.38, 0.90, track_wave);
	float tire_mask = clamp(track_band * tire_track_strength * mix(0.60, 1.25, micro_n), 0.0, 0.82);
	col *= (1.0 - tire_mask * 0.46);

	// Deeper organic oil/damp seep patches in parking bays (reusing macro_n + micro_n).
	float oil_field = macro_n * 0.65 + (1.0 - micro_n) * 0.35;
	float oil_mask = smoothstep(0.54, 0.76, oil_field) * oil_patch_strength;
	col = mix(col, col * oil_tint.rgb * 1.15, oil_mask * 0.75);

	// Roughness breakup strictly bounded to 0.36 - 0.90.
	float dry_rough = mix(roughness_min + 0.18, roughness_max, clamp(mix(macro_n, micro_n, 0.50), 0.0, 1.0));
	float smooth_factor = clamp(oil_mask * 0.95 + tire_mask * 0.65, 0.0, 1.0);
	float final_rough = mix(dry_rough, roughness_min, smooth_factor);
	final_rough = clamp(final_rough + joint_mask * 0.10, roughness_min, roughness_max);

	if (use_normal_map) {
		vec3 n_primary = texture(normal_tex, uv).rgb;
		vec3 n_alt = texture(normal_tex, alt_uv).rgb;
		NORMAL_MAP = mix(n_primary, n_alt, blend_mask * 0.55);
		NORMAL_MAP_DEPTH = normal_scale;
	}

	ALBEDO = col;
	METALLIC = oil_mask * 0.08;
	ROUGHNESS = final_rough;
	SPECULAR = clamp(base_specular + smooth_factor * 0.24, 0.0, 0.92);
	CLEARCOAT = clamp((oil_mask * 0.80 + tire_mask * 0.28) * damp_clearcoat, 0.0, 0.58);
	CLEARCOAT_ROUGHNESS = mix(0.24, 0.10, oil_mask);
}

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Joina City V8 — Coarse Burgundy/Maroon Shopfront Pilaster Stucco Shader
// Optimized: cuts 12 inline noise evaluations (3x 4-octave FBM) down to 3 lightweight
// evaluations using dFdx/dFdy screen-space normal detail.
// Grime-tuned: subtle vertical rain-streak weathering & Highveld ochre dust near base.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility) renderers.

group_uniforms Base_Material;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(0.44, 0.13, 0.16, 1.0);
uniform float albedo_tex_blend : hint_range(0.0, 1.0) = 1.0;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

group_uniforms Plaster_Finish;
uniform float roughness_min : hint_range(0.0, 1.0) = 0.80;
uniform float roughness_max : hint_range(0.0, 1.0) = 0.94;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular : hint_range(0.0, 1.0) = 0.30;
uniform float stucco_scale : hint_range(4.0, 128.0) = 32.0;
uniform float bump_strength : hint_range(0.0, 1.5) = 0.45;

group_uniforms Crevice_And_Weathering;
uniform vec4 crevice_warm_tint : source_color = vec4(0.24, 0.08, 0.07, 1.0);
uniform float ao_strength : hint_range(0.0, 1.0) = 0.54;
uniform float ao_light_affect : hint_range(0.0, 1.0) = 0.25;
uniform float rain_streak_strength : hint_range(0.0, 0.6) = 0.22;
uniform vec4 dust_tint : source_color = vec4(0.58, 0.48, 0.36, 1.0);
uniform float base_dust_height : hint_range(0.2, 4.0) = 1.6;
uniform float base_dust_strength : hint_range(0.0, 0.6) = 0.28;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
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

// Fast 2-octave plaster noise (replaces 3x 4-octave FBM = 12 -> 3 total noise taps)
float fbm2(vec2 p) {
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float v = 0.65 * value_noise(p);
	v += 0.35 * value_noise(rot * p * 2.13 + vec2(7.1, 3.3));
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec4 tex_sample = texture(albedo_tex, uv);

	// 2-octave plaster heightfield + screen-space derivative bump (zero extra noise calls).
	float h_c = fbm2(uv * stucco_scale);
	float dx = dFdx(h_c) * bump_strength * 5.0;
	float dy = dFdy(h_c) * bump_strength * 5.0;
	vec3 n_map = normalize(vec3(-dx, -dy, 1.0)) * 0.5 + 0.5;

	// Subtle vertical rain-streak weathering (stretched along world Y).
	vec2 streak_uv = vec2((v_world_pos.x + v_world_pos.z) * 1.15, v_world_pos.y * 0.18);
	float streak_n = value_noise(streak_uv);
	float rain_mask = smoothstep(0.42, 0.84, streak_n) * rain_streak_strength;

	// Warm Highveld ochre dust splashing up near wall base.
	float base_t = 1.0 - smoothstep(0.0, base_dust_height, max(v_world_pos.y, 0.0));
	float base_dust = base_t * smoothstep(0.28, 0.78, h_c * 0.55 + streak_n * 0.45) * base_dust_strength;

	// Warm crevice shading in plaster pits.
	float crevice = clamp(1.0 - smoothstep(0.24, 0.68, h_c), 0.0, 1.0);
	float ao = mix(1.0, 1.0 - crevice * 0.65, ao_strength);

	vec3 tex_col = mix(albedo_color.rgb, tex_sample.rgb * albedo_color.rgb, albedo_tex_blend);
	vec3 final_col = mix(tex_col, mix(tex_col, crevice_warm_tint.rgb, 0.55), crevice * ao_strength * 0.55);
	// Darken softly along rain streaks, then dust the base with warm Harare ochre.
	final_col *= (1.0 - rain_mask * 0.38);
	final_col = mix(final_col, dust_tint.rgb, clamp(base_dust, 0.0, 0.42));

	ALBEDO = final_col;
	METALLIC = metallic;
	ROUGHNESS = clamp(mix(roughness_min, roughness_max, h_c) + base_dust * 0.10, roughness_min, 0.97);
	SPECULAR = specular * (1.0 - base_dust * 0.45);
	NORMAL_MAP = n_map;
	NORMAL_MAP_DEPTH = bump_strength;
	AO = ao;
	AO_LIGHT_AFFECT = ao_light_affect;
}

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Joina City V8 Interior — Polished Granite & Porcelain Floor Tile Shader
// Optimized: cuts redundant noise evaluations down to 2 taps, adds fwidth()
// anti-aliasing on tile grout lines to prevent grazing shimmer.
// Calibrated: reduces mirror-like skybox reflection distortion, removes fake
// night-glowing EMISSION hack, and adds scuffed roughness variation along macro noise.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility) renderers.

group_uniforms Base_Material;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(0.95, 0.93, 0.89, 1.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

group_uniforms Surface_Finish;
uniform float roughness_min : hint_range(0.0, 1.0) = 0.14;
uniform float roughness_max : hint_range(0.0, 1.0) = 0.34;
uniform float scuff_strength : hint_range(0.0, 0.4) = 0.14;
uniform float metallic : hint_range(0.0, 1.0) = 0.04;
uniform float specular : hint_range(0.0, 1.0) = 0.56;
uniform float clearcoat_amount : hint_range(0.0, 1.0) = 0.46;
uniform float clearcoat_roughness : hint_range(0.0, 1.0) = 0.14;

group_uniforms Grout_And_Reflection;
uniform float tile_grid_scale : hint_range(0.5, 16.0) = 4.0;
uniform float grout_width : hint_range(0.002, 0.08) = 0.016;
uniform float grout_bevel_width : hint_range(0.004, 0.12) = 0.036;
uniform float grout_bevel_strength : hint_range(0.0, 1.0) = 0.22;
uniform float grout_roughness_boost : hint_range(0.0, 0.55) = 0.36;
uniform float grout_darken : hint_range(0.0, 0.5) = 0.20;
uniform vec4 fresnel_tint : source_color = vec4(1.0, 0.97, 0.92, 1.0);
uniform vec4 sky_sheen_tint : source_color = vec4(0.96, 0.94, 0.90, 1.0);
uniform float fresnel_strength : hint_range(0.0, 1.0) = 0.18;
uniform float fresnel_f0 : hint_range(0.01, 0.25) = 0.04;

group_uniforms World_Variation;
uniform float world_variation_scale : hint_range(0.02, 2.0) = 0.18;
uniform float world_warmth_strength : hint_range(0.0, 0.25) = 0.10;
uniform vec3 warm_shift_color : source_color = vec3(1.03, 0.99, 0.92);
uniform vec3 cool_shift_color : source_color = vec3(0.95, 0.94, 0.91);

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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec4 tex_sample = texture(albedo_tex, uv);

	// Two lightweight world-space noise taps: broad macro wear + fine foot-traffic scuffs.
	vec2 wp = v_world_pos.xz * world_variation_scale;
	float macro_noise = value_noise(wp);
	float scuff_noise = value_noise(wp * 4.2 + vec2(11.3, 4.7));
	float variation = mix(macro_noise, scuff_noise, 0.35);

	vec3 tone_tint = mix(cool_shift_color, warm_shift_color, variation);
	vec3 varied_albedo = mix(vec3(1.0), tone_tint, world_warmth_strength);

	// Anti-aliased micro-grout & beveled tile lip in UV tile space using fwidth().
	vec2 grid_uv = uv * tile_grid_scale;
	vec2 cell = fract(grid_uv);
	vec2 edge_dist = min(cell, 1.0 - cell);
	float min_edge = min(edge_dist.x, edge_dist.y);
	float aa = max(fwidth(min_edge), 0.002);
	float grout_mask = 1.0 - smoothstep(grout_width - aa, grout_width + aa, min_edge);

	// Fade harsh bevel shimmer smoothly at grazing distances.
	float dist_fade = clamp(1.0 - length(fwidth(grid_uv)) * 1.4, 0.0, 1.0);
	float bevel_x = (1.0 - smoothstep(grout_width, grout_width + grout_bevel_width, edge_dist.x)) * (cell.x < 0.5 ? -1.0 : 1.0);
	float bevel_y = (1.0 - smoothstep(grout_width, grout_width + grout_bevel_width, edge_dist.y)) * (cell.y < 0.5 ? -1.0 : 1.0);
	float bevel_mask = clamp(abs(bevel_x) + abs(bevel_y), 0.0, 1.0) * (1.0 - grout_mask) * dist_fade;
	NORMAL = normalize(NORMAL + (TANGENT * bevel_x + BINORMAL * bevel_y) * (grout_bevel_strength * dist_fade * (1.0 - grout_mask)));

	// Subtle per-tile tonal diversity.
	vec2 tile_id = floor(grid_uv);
	float tile_jitter = (hash21(tile_id) - 0.5) * 0.04;

	vec3 base_col = tex_sample.rgb * albedo_color.rgb * (varied_albedo + tile_jitter);
	// Cap overly bright pure-white porcelain so atrium highlights never blow out.
	base_col = min(base_col, vec3(0.84));
	base_col *= mix(1.0, 1.0 + 0.03 * bevel_mask, 1.0 - grout_mask);
	base_col *= mix(1.0, 1.0 - grout_darken, grout_mask);

	// Scuffed roughness variation along macro noise (reduces mirror-like skybox distortion).
	float scuff_mask = smoothstep(0.42, 0.80, macro_noise * 0.6 + scuff_noise * 0.4);
	float slab_roughness = mix(roughness_min, roughness_max, clamp(0.25 + 0.55 * scuff_noise + 0.20 * macro_noise, 0.0, 1.0));
	slab_roughness += scuff_mask * scuff_strength;
	float final_roughness = clamp(slab_roughness + grout_mask * grout_roughness_boost, roughness_min, 0.72);

	// Restrained Schlick Fresnel specular (no fake EMISSION glow at night).
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float schlick = fresnel_f0 + (1.0 - fresnel_f0) * pow(1.0 - ndotv, 4.5);
	float coat_factor = clearcoat_amount * (1.0 - grout_mask * 0.92) * (1.0 - scuff_mask * 0.45);

	ALBEDO = base_col;
	METALLIC = metallic * (1.0 - grout_mask);
	ROUGHNESS = final_roughness;
	SPECULAR = clamp(specular + schlick * fresnel_strength * 0.36, 0.0, 0.94);
	CLEARCOAT = clamp(coat_factor, 0.0, 0.78);
	CLEARCOAT_ROUGHNESS = clamp(clearcoat_roughness + scuff_mask * 0.12 + grout_mask * 0.42, 0.05, 0.62);
}

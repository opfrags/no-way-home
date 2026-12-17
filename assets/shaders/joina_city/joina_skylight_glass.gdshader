shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Joina City Interior — Sunlit Pitched Atrium Skylight Glazing Shader
// Translucent sky-tinted glass (~0.22 alpha), soft Fresnel sky glint, subtle
// mullion/dust micro-variation, and gentle warm daylight scatter.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility) renderers.

group_uniforms Base_Material;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float albedo_tex_blend : hint_range(0.0, 1.0) = 0.22;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

group_uniforms Glass_Tint_And_Alpha;
uniform vec4 sky_tint : source_color = vec4(0.76, 0.88, 0.96, 1.0);
uniform vec4 warm_scatter_color : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform float base_alpha : hint_range(0.05, 0.85) = 0.22;
uniform float roughness_base : hint_range(0.02, 0.35) = 0.07;
uniform float metallic : hint_range(0.0, 1.0) = 0.04;
uniform float specular : hint_range(0.0, 1.0) = 0.82;

group_uniforms Fresnel_And_Scatter;
uniform float fresnel_power : hint_range(1.0, 8.0) = 3.6;
uniform float fresnel_glint_strength : hint_range(0.0, 1.0) = 0.38;
uniform float fresnel_alpha_boost : hint_range(0.0, 0.5) = 0.24;
uniform float daylight_scatter_strength : hint_range(0.0, 0.8) = 0.18;

group_uniforms Mullion_And_Dust;
uniform float mullion_grid_scale : hint_range(0.5, 16.0) = 2.0;
uniform float mullion_width : hint_range(0.002, 0.08) = 0.015;
uniform vec4 mullion_color : source_color = vec4(0.24, 0.26, 0.29, 1.0);
uniform float mullion_opacity : hint_range(0.0, 1.0) = 0.72;
uniform float dust_scale : hint_range(2.0, 64.0) = 18.0;
uniform float dust_strength : hint_range(0.0, 0.25) = 0.09;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.7);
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

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec4 tex_sample = texture(albedo_tex, uv);

	// Soft dust micro-variation across glazing panes.
	float dust = mix(value_noise(uv * dust_scale), value_noise(uv * dust_scale * 2.3 + vec2(5.2, 8.1)), 0.4);
	float dust_mask = dust * dust_strength;

	// Subtle architectural mullion frame lines.
	vec2 pane = fract(uv * mullion_grid_scale);
	vec2 edge_d = min(pane, 1.0 - pane);
	float mullion_mask = 1.0 - smoothstep(mullion_width * 0.45, mullion_width, min(edge_d.x, edge_d.y));

	// Soft Fresnel sky glint & gentle grazing opacity boost.
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, fresnel_power);

	// Gentle warm daylight scatter (softest near center, catching sun dust).
	float scatter = daylight_scatter_strength * (0.45 + 0.55 * dust);

	vec3 glass_col = mix(sky_tint.rgb, tex_sample.rgb * sky_tint.rgb, albedo_tex_blend);
	glass_col = mix(glass_col, warm_scatter_color.rgb, clamp(scatter + dust_mask * 0.8, 0.0, 0.65));

	float glass_alpha = clamp(base_alpha + fresnel * fresnel_alpha_boost + dust_mask * 0.35, 0.05, 0.92);

	ALBEDO = mix(glass_col, mullion_color.rgb, mullion_mask);
	ALPHA = mix(glass_alpha, mullion_opacity, mullion_mask);
	METALLIC = mix(metallic, 0.65, mullion_mask);
	ROUGHNESS = mix(clamp(roughness_base + dust_mask * 0.45, 0.02, 0.55), 0.38, mullion_mask);
	SPECULAR = mix(specular, 0.6, mullion_mask);
	EMISSION = (sky_tint.rgb * fresnel * fresnel_glint_strength + warm_scatter_color.rgb * scatter * 0.45) * (1.0 - mullion_mask);
}

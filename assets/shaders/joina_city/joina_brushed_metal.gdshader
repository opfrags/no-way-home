shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Joina City Interior — Brushed Stainless Steel & Dark Anodized Aluminum Shader
// For balustrades, curved stair handrails, elevator steel trusses, and escalator decks.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility) renderers.

group_uniforms Base_Material;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(0.84, 0.85, 0.87, 1.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

group_uniforms Metal_Properties;
uniform float metallic : hint_range(0.0, 1.0) = 0.89;
uniform float roughness_min : hint_range(0.0, 1.0) = 0.22;
uniform float roughness_max : hint_range(0.0, 1.0) = 0.38;
uniform float specular : hint_range(0.0, 1.0) = 0.78;

group_uniforms Brushed_Grain;
uniform float brush_scale : hint_range(4.0, 256.0) = 88.0;
uniform float brush_stretch : hint_range(2.0, 64.0) = 18.0;
uniform float brush_angle : hint_range(-3.14159, 3.14159) = 0.0;
uniform float brush_albedo_contrast : hint_range(0.0, 0.25) = 0.07;

group_uniforms Edge_Rim_Highlight;
uniform vec4 rim_color : source_color = vec4(0.95, 0.97, 1.0, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.5;
uniform float rim_intensity : hint_range(0.0, 1.0) = 0.16;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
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

vec2 rotate_uv(vec2 p, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec4 tex_sample = texture(albedo_tex, uv);

	// Directional brushed grain stretched along local X (rotated by brush_angle).
	vec2 grain_uv = rotate_uv(uv, brush_angle);
	float streak_fine = value_noise(vec2(grain_uv.x * (brush_scale / brush_stretch), grain_uv.y * brush_scale));
	float streak_coarse = value_noise(vec2(grain_uv.x * (brush_scale * 0.25 / brush_stretch), grain_uv.y * (brush_scale * 0.42)));
	float grain = mix(streak_fine, streak_coarse, 0.35);

	// Modulate roughness strictly within 0.22–0.38 range for realistic brushed metal sheen.
	float brushed_roughness = mix(roughness_min, roughness_max, grain);

	// Subtle tonal streak variation while preserving albedo_tex faithfully.
	float albedo_mod = 1.0 + (grain - 0.5) * 2.0 * brush_albedo_contrast;
	vec3 base_col = tex_sample.rgb * albedo_color.rgb * albedo_mod;

	// Subtle edge rim highlight (Fresnel) for crisp handrails and truss silhouettes.
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, rim_power) * rim_intensity;

	ALBEDO = clamp(base_col, 0.0, 1.0);
	METALLIC = clamp(metallic, 0.85, 0.92);
	ROUGHNESS = brushed_roughness;
	SPECULAR = specular;
	EMISSION = rim_color.rgb * base_col * rim;
}

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Joina City Interior — Double-Sided Subsurface Backlit Foliage Leaf Shader
// Translucent sunlit/atrium backlit foliage with subtle multi-frequency HVAC/breeze
// vertex sway so branching indoor atrium trees & planters feel alive.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility) renderers.

group_uniforms Base_Material;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(0.24, 0.48, 0.20, 1.0);
uniform float tex_blend : hint_range(0.0, 1.0) = 0.85;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform float alpha_scissor : hint_range(0.0, 0.95) = 0.42;

group_uniforms Subsurface_And_Finish;
uniform vec4 backlight_color : source_color = vec4(0.48, 0.72, 0.22, 1.0);
uniform float backlight_strength : hint_range(0.0, 2.0) = 0.68;
uniform float roughness_base : hint_range(0.15, 0.95) = 0.46;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.36;
uniform float color_variation : hint_range(0.0, 0.35) = 0.14;

group_uniforms Wind_And_HVAC_Sway;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.35;
uniform float sway_amplitude : hint_range(0.0, 0.15) = 0.024;
uniform float flutter_speed : hint_range(0.0, 10.0) = 3.40;
uniform float flutter_amplitude : hint_range(0.0, 0.05) = 0.009;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	vec3 world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Subtle height-weighted sway so lower trunk attachment stays anchored while canopy tips breathe.
	float height_weight = clamp(VERTEX.y * 0.45 + 0.35, 0.0, 1.2);
	float phase = world_p.x * 1.37 + world_p.z * 1.73 + world_p.y * 0.65;

	float primary_x = sin(TIME * sway_speed + phase) * sway_amplitude;
	float primary_z = cos(TIME * (sway_speed * 0.82) + phase * 1.15) * sway_amplitude * 0.85;
	float flutter_y = sin(TIME * flutter_speed + phase * 3.1) * flutter_amplitude;

	VERTEX.x += primary_x * height_weight;
	VERTEX.z += primary_z * height_weight;
	VERTEX.y += flutter_y * height_weight;

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec4 tex_sample = texture(albedo_tex, uv);

	// Natural chlorophyll hue/value diversity across branching clusters.
	float leaf_var = hash21(floor(v_world_pos.xz * 2.5 + v_world_pos.yy * 1.7));
	vec3 warm_leaf = vec3(1.08, 1.04, 0.88);
	vec3 deep_leaf = vec3(0.86, 0.96, 0.88);
	vec3 var_tint = mix(deep_leaf, warm_leaf, leaf_var);
	vec3 tone_mod = mix(vec3(1.0), var_tint, color_variation);

	vec3 base_tex = mix(vec3(1.0), tex_sample.rgb, tex_blend);
	vec3 final_albedo = base_tex * albedo_color.rgb * tone_mod;

	// Subtle waxy cuticle Fresnel sheen on top leaf surfaces.
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, 3.0);

	ALBEDO = final_albedo;
	ALPHA = tex_sample.a * albedo_color.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	METALLIC = 0.0;
	ROUGHNESS = clamp(roughness_base - rim * 0.10, 0.24, 0.85);
	SPECULAR = clamp(specular_amount + rim * 0.14, 0.0, 0.75);
	// Translucent subsurface backlit transmission for sunlit atrium & skylight glow.
	BACKLIGHT = backlight_color.rgb * backlight_strength * tone_mod;
}

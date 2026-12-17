shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Joina City Interior — Ster-Kinekor Magenta-Pink & Electric-Blue Neon Cove LED Shader (Upgraded)
// Vibrant bloom-ready neon core with smooth Gaussian-like cove falloff,
// Fresnel grazing luminescence, and subtle living pulse via TIME.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility) renderers.

group_uniforms Base_Material;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float albedo_tex_strength : hint_range(0.0, 1.0) = 0.28;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

group_uniforms Cove_Gradient;
uniform vec4 cove_color_primary : source_color = vec4(0.95, 0.10, 0.60, 1.0);
uniform vec4 cove_color_secondary : source_color = vec4(0.10, 0.42, 1.00, 1.0);
uniform float color_mix : hint_range(0.0, 1.0) = 0.0;
uniform float use_gradient : hint_range(0.0, 1.0) = 0.60;
uniform float gradient_axis_vertical : hint_range(0.0, 1.0) = 0.0;
uniform float falloff_softness : hint_range(0.15, 2.5) = 1.05;
uniform float edge_floor : hint_range(0.0, 0.8) = 0.22;

group_uniforms Emission_And_Pulse;
uniform float emission_energy : hint_range(0.0, 6.0) = 2.45;
uniform float core_hotness : hint_range(0.0, 1.0) = 0.32;
uniform float fresnel_glow_boost : hint_range(0.0, 1.0) = 0.28;
uniform float saturation_clamp : hint_range(0.5, 1.0) = 0.96;
uniform float pulse_speed : hint_range(0.0, 4.0) = 0.80;
uniform float pulse_amplitude : hint_range(0.0, 0.35) = 0.08;
uniform float phase_offset : hint_range(0.0, 6.28318) = 0.0;

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec4 tex_sample = texture(albedo_tex, uv);

	// Select primary-to-secondary blend along horizontal or vertical cove strip axis.
	float axis_t = mix(UV.x, UV.y, gradient_axis_vertical);
	float cross_t = mix(UV.y, UV.x, gradient_axis_vertical);

	vec3 grad_col = mix(cove_color_primary.rgb, cove_color_secondary.rgb, clamp(axis_t, 0.0, 1.0));
	vec3 solid_col = mix(cove_color_primary.rgb, cove_color_secondary.rgb, color_mix);
	vec3 led_col = mix(solid_col, grad_col, use_gradient);

	// Preserve UV-mapped texture detail when supplied.
	vec3 base_col = mix(led_col, led_col * tex_sample.rgb, albedo_tex_strength);

	// Smooth luminous falloff from LED strip core to recessed cove walls.
	float center_dist = abs(cross_t - 0.5) * 2.0;
	float core_mask = exp(-center_dist * center_dist * 3.2);
	float smooth_falloff = mix(edge_floor, 1.0, pow(clamp(1.0 - center_dist, 0.0, 1.0), falloff_softness));
	float falloff = mix(smooth_falloff, 1.0, core_mask * 0.45);

	// Subtle breathing pulse via TIME (keeps Ster-Kinekor lobby vibrant without flicker).
	float pulse = 1.0 + sin(TIME * pulse_speed + phase_offset) * pulse_amplitude;

	// Bloom-safe saturation normalization with subtle hot luminous center.
	float max_ch = max(base_col.r, max(base_col.g, base_col.b));
	vec3 safe_col = max_ch > 0.001 ? (base_col / max_ch) * min(max_ch, saturation_clamp) : base_col;
	vec3 hot_core = mix(safe_col, vec3(1.0, 0.94, 0.98), core_mask * core_hotness);

	// Gentle grazing-angle Fresnel boost so recessed coves bloom cleanly from across the lobby.
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel_boost = 1.0 + pow(1.0 - ndotv, 2.5) * fresnel_glow_boost;

	ALBEDO = safe_col * 0.72;
	ROUGHNESS = 0.22;
	METALLIC = 0.0;
	EMISSION = hot_core * (emission_energy * falloff * pulse * fresnel_boost);
}

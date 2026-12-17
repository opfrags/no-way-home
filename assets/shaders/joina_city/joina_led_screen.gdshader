shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Joina City Outdoor LED Billboard & Backlit Signage Shader
// Used for 2026 Plaza LED, NW 3D Corner LED, 360 Crown LED, and backlit signs.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

uniform float emission_strength : hint_range(0.0, 4.0) = 1.15;
uniform float pixel_density : hint_range(24.0, 512.0) = 180.0;
uniform vec2 pixel_aspect = vec2(1.0, 1.0);
uniform float pixel_mask_strength : hint_range(0.0, 1.0) = 0.30;

uniform float scan_speed : hint_range(0.0, 5.0) = 0.85;
uniform float scan_intensity : hint_range(0.0, 0.5) = 0.08;
uniform float scan_bar_frequency : hint_range(0.5, 16.0) = 2.0;
uniform float flicker_intensity : hint_range(0.0, 0.1) = 0.015;

uniform float screen_roughness : hint_range(0.05, 0.8) = 0.22;
uniform float screen_metallic : hint_range(0.0, 1.0) = 0.12;
uniform float screen_specular : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 tex_rgb = texture(albedo_tex, uv).rgb * albedo_color.rgb;

	// Fine procedural LED pixel-matrix pitch mask.
	vec2 grid_uv = uv * pixel_density * pixel_aspect;
	vec2 cell = fract(grid_uv) - 0.5;
	float dot_dist = length(cell * vec2(1.08, 1.08));
	float diode_mask = 1.0 - smoothstep(0.28, 0.52, dot_dist);

	// Subtle horizontal row divider typical of modular outdoor LED cabinets.
	float row_gap = smoothstep(0.0, 0.18, abs(cell.y - 0.0));
	float matrix_mask = mix(1.0, mix(0.62, 1.06, diode_mask) * mix(0.92, 1.0, row_gap), pixel_mask_strength);

	// Slight RGB subpixel horizontal cadence.
	float sub_phase = fract(grid_uv.x) * 3.0;
	vec3 sub_tint = vec3(
		smoothstep(0.0, 0.5, 1.0 - abs(sub_phase - 0.5)),
		smoothstep(0.0, 0.5, 1.0 - abs(sub_phase - 1.5)),
		smoothstep(0.0, 0.5, 1.0 - abs(sub_phase - 2.5))
	);
	vec3 subpixel_mod = mix(vec3(1.0), mix(vec3(0.86), vec3(1.12), sub_tint), pixel_mask_strength * 0.22);

	// Subtle animated vertical scan shimmer via TIME.
	float sweep = sin((uv.y * scan_bar_frequency - TIME * scan_speed) * 6.2831853) * 0.5 + 0.5;
	float fine_line = sin(uv.y * pixel_density * 3.1415926) * 0.5 + 0.5;
	float scan_mod = 1.0 + (pow(max(sweep, 0.0001), 3.0) * 0.75 + fine_line * 0.25 - 0.35) * scan_intensity;

	// Very subtle power-rail micro shimmer.
	float flicker = 1.0 + sin(TIME * 19.0) * sin(TIME * 7.3) * flicker_intensity;

	vec3 screen_color = tex_rgb * matrix_mask * subpixel_mod;

	// Keep muted dark-bezel albedo so unlit black LED areas retain depth under sun.
	ALBEDO = screen_color * 0.22;
	EMISSION = screen_color * emission_strength * scan_mod * flicker;
	METALLIC = screen_metallic;
	ROUGHNESS = screen_roughness;
	SPECULAR = screen_specular;
}

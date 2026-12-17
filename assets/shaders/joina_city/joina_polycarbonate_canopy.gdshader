shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Joina City Ribbed Translucent White Polycarbonate Awning / Canopy Shader
// For cantilevered Jason Moyo & Inez Terrace entrance canopies.
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(0.92, 0.95, 0.97, 1.0);
uniform float tex_blend : hint_range(0.0, 1.0) = 0.35;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

uniform float rib_frequency : hint_range(4.0, 120.0) = 42.0;
uniform float rib_depth : hint_range(0.0, 1.0) = 0.28;
uniform bool rib_axis_u = true;

uniform vec4 transmission_color : source_color = vec4(0.84, 0.93, 0.98, 1.0);
uniform float transmission_strength : hint_range(0.0, 1.5) = 0.55;
uniform float backlit_ambient : hint_range(0.0, 0.6) = 0.14;

uniform float canopy_roughness : hint_range(0.05, 0.8) = 0.24;
uniform float canopy_specular : hint_range(0.0, 1.0) = 0.62;
uniform float canopy_alpha : hint_range(0.3, 1.0) = 0.82;

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 tex_col = texture(albedo_tex, uv).rgb;
	vec3 base_col = mix(albedo_color.rgb, tex_col * albedo_color.rgb, tex_blend);

	// Parallel corrugation ribs along U or V axis.
	float rib_coord = rib_axis_u ? uv.x : uv.y;
	float phase = rib_coord * rib_frequency * 6.2831853;
	float rib_height = sin(phase) * 0.5 + 0.5;
	float rib_slope = cos(phase) * rib_depth;

	// Build clean tangent-space normal for specular catching across corrugation ribs.
	vec3 rib_n = rib_axis_u ? normalize(vec3(-rib_slope, 0.0, 1.0)) : normalize(vec3(0.0, -rib_slope, 1.0));
	NORMAL_MAP = rib_n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = clamp(rib_depth * 2.0, 0.0, 1.2);

	// Soft rib valley shading.
	float rib_shade = mix(1.0 - rib_depth * 0.28, 1.04, rib_height);
	vec3 shaded_col = base_col * rib_shade;

	// Soft backlit daylight transmission (visible especially when standing under the awning).
	vec3 n_view = normalize(NORMAL);
	vec3 v_view = normalize(VIEW);
	float ndotv = clamp(dot(n_view, v_view), 0.0, 1.0);
	float glow_falloff = mix(0.65, 1.0, rib_height);
	float sky_transmit = mix(0.35, 1.0, ndotv) * backlit_ambient * glow_falloff;

	ALBEDO = shaded_col;
	BACKLIGHT = transmission_color.rgb * transmission_strength * glow_falloff;
	EMISSION = transmission_color.rgb * sky_transmit;
	METALLIC = 0.04;
	ROUGHNESS = clamp(canopy_roughness + (1.0 - rib_height) * 0.08, 0.05, 0.8);
	SPECULAR = canopy_specular;
	ALPHA = clamp(mix(canopy_alpha - 0.06, canopy_alpha + 0.05, rib_height), 0.3, 0.98);
}

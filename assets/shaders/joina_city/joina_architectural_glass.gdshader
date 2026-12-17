shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

// Joina City Architectural Glass (Curtain Wall & Storefront)
// Compatible with Godot 4.3 Forward+ and OpenGL3 (Compatibility).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.35;

uniform vec4 glass_tint : source_color = vec4(0.11, 0.34, 0.42, 1.0);
uniform float tex_blend : hint_range(0.0, 1.0) = 0.55;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

uniform float base_alpha : hint_range(0.05, 1.0) = 0.44;
uniform float fresnel_alpha_boost : hint_range(0.0, 1.0) = 0.72;
uniform float fresnel_f0 : hint_range(0.02, 0.25) = 0.04;
uniform float fresnel_power : hint_range(1.0, 8.0) = 5.0;

uniform float glass_roughness : hint_range(0.08, 0.14) = 0.10;
uniform float glass_metallic : hint_range(0.0, 1.0) = 0.18;
uniform float glass_specular : hint_range(0.0, 1.0) = 0.82;

uniform vec4 sky_zenith_color : source_color = vec4(0.18, 0.44, 0.68, 1.0);
uniform vec4 sky_horizon_color : source_color = vec4(0.62, 0.76, 0.84, 1.0);
uniform vec4 ground_bounce_color : source_color = vec4(0.14, 0.16, 0.15, 1.0);
uniform float reflection_strength : hint_range(0.0, 1.5) = 0.52;
uniform float edge_darken_strength : hint_range(0.0, 0.8) = 0.28;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec4 tex_col = texture(albedo_tex, uv);

	// Blend base texture with signature Joina City blue-teal curtain wall tint.
	vec3 base_col = mix(glass_tint.rgb, tex_col.rgb * glass_tint.rgb * 1.45, tex_blend);

	// Normal setup (supports optional baked curtain-wall mullion/pane normal map).
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	vec3 n_view = normalize(NORMAL);
	vec3 v_view = normalize(VIEW);
	float ndotv = clamp(dot(n_view, v_view), 0.0, 1.0);

	// Schlick Fresnel approximation for realistic dielectric glass reflectivity.
	float fresnel = fresnel_f0 + (1.0 - fresnel_f0) * pow(max(1.0 - ndotv, 0.0001), fresnel_power);

	// World-space vertical reflection gradient (Harare sky zenith -> horizon -> ground bounce).
	vec3 ref_view = reflect(-v_view, n_view);
	vec3 ref_world = normalize((INV_VIEW_MATRIX * vec4(ref_view, 0.0)).xyz);
	float up_factor = clamp(ref_world.y, -1.0, 1.0);

	vec3 sky_grad = mix(sky_horizon_color.rgb, sky_zenith_color.rgb, smoothstep(0.0, 0.72, max(up_factor, 0.0)));
	vec3 env_bounce = mix(ground_bounce_color.rgb, sky_grad, smoothstep(-0.35, 0.08, up_factor));

	// Gentle dark edge depth so glass panes never flatten to opaque grey.
	float edge_depth = mix(1.0, 1.0 - edge_darken_strength, pow(max(1.0 - ndotv, 0.0001), 2.2));
	vec3 deep_base = base_col * edge_depth;

	// Subtle per-pane height/micro variation to avoid dead flat sheen across the tower.
	float micro_var = sin(v_world_pos.x * 0.45 + v_world_pos.y * 0.25) * 0.015;
	float final_roughness = clamp(glass_roughness + micro_var, 0.08, 0.14);

	ALBEDO = mix(deep_base, env_bounce, clamp(fresnel * reflection_strength, 0.0, 0.85));
	EMISSION = env_bounce * (fresnel * reflection_strength * 0.24);
	METALLIC = clamp(glass_metallic + fresnel * 0.32, 0.0, 0.85);
	ROUGHNESS = final_roughness;
	SPECULAR = glass_specular;
	ALPHA = clamp(mix(base_alpha, 0.94, fresnel * fresnel_alpha_boost) * tex_col.a, 0.05, 0.96);
}

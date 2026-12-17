shader_type spatial;
render_mode blend_mix, depth_draw_opaque, depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Freya Real-Time Hair Physics & Anisotropic Sheen Shader (Godot 4.3)
// 100% OpenGL3 Compatibility + Forward+ safe.

group_uniforms BaseMaterial;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_scale : hint_range(-4.0, 4.0) = 1.0;
uniform float use_normal_map : hint_range(0.0, 1.0) = 1.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.5;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.0;
uniform float specular_value : hint_range(0.0, 1.0) = 0.5;

group_uniforms ScalpPinning;
uniform float scalp_y = 1.61;
uniform float tip_y = 1.032;
uniform float head_offset_y = 0.0;
uniform float weight_power : hint_range(0.5, 3.0) = 1.35;
uniform float physics_strength : hint_range(0.0, 2.0) = 1.0;
uniform float max_displacement : hint_range(0.02, 0.4) = 0.18;

group_uniforms HairPhysics;
uniform vec3 hair_velocity_lag = vec3(0.0, 0.0, 0.0);
uniform float hair_bounce = 0.0;
uniform vec3 wind_dir = vec3(0.75, 0.06, 0.66);
uniform float wind_strength : hint_range(0.0, 2.0) = 0.28;
uniform float wind_speed : hint_range(0.1, 6.0) = 2.1;

group_uniforms HairHighlight;
uniform vec3 sun_direction = vec3(0.45, 0.78, 0.43);
uniform vec3 aniso_highlight_color : source_color = vec3(1.0, 0.91, 0.78);
uniform float aniso_highlight_strength : hint_range(0.0, 1.0) = 0.24;
uniform float aniso_exponent : hint_range(4.0, 96.0) = 28.0;
uniform float aniso_shift : hint_range(-0.5, 0.5) = 0.12;

varying float v_tip_weight;

void vertex() {
	// Safe GLSL ES 3.00 smoothstep (always guarantees edge0 < edge1).
	// 0.0 at crown/roots (>= scalp_y), smoothly ramping to 1.0 at lower tips (<= tip_y).
	float low_y = min(tip_y, scalp_y - 0.001);
	float high_y = max(scalp_y, low_y + 0.001);
	float local_y = VERTEX.y - head_offset_y;
	float raw_mask = 1.0 - smoothstep(low_y, high_y, local_y);
	float tip_weight = pow(clamp(raw_mask, 0.0, 1.0), weight_power) * physics_strength;
	v_tip_weight = tip_weight;

	if (tip_weight > 0.0001) {
		// Multi-harmonic Harare Highveld breeze flutter with per-strand phase offset
		// so individual hair cards ripple organically instead of moving as a rigid block.
		float strand_phase = VERTEX.x * 11.5 + VERTEX.z * 9.0 + UV.x * 6.2831853;
		float vertical_phase = local_y * 7.0;
		float t = TIME * wind_speed;

		float primary_wave = sin(t * 1.15 + strand_phase - vertical_phase);
		float secondary_wave = cos(t * 2.05 + strand_phase * 1.65 + vertical_phase * 0.5);
		float flutter = (primary_wave * 0.65 + secondary_wave * 0.35);

		float wind_len = length(wind_dir);
		vec3 safe_wind_dir = wind_len > 0.0001 ? (wind_dir / wind_len) : vec3(1.0, 0.0, 0.0);
		vec3 wind_cross = normalize(vec3(-safe_wind_dir.z, 0.0, safe_wind_dir.x) + vec3(0.0001, 0.0, 0.0));

		// Breeze pushes strands along wind direction with subtle lateral flutter
		vec3 wind_offset = safe_wind_dir * (0.014 * wind_strength * (0.55 + 0.45 * primary_wave));
		wind_offset += wind_cross * (0.008 * wind_strength * flutter);
		wind_offset.y += 0.004 * wind_strength * secondary_wave;

		// Radial outward direction from head centerline for natural splay on bounce/speed
		vec2 radial_xz = vec2(VERTEX.x, VERTEX.z);
		float radial_len = length(radial_xz);
		vec3 radial_dir = radial_len > 0.001 ? vec3(radial_xz.x / radial_len, 0.0, radial_xz.y / radial_len) : vec3(0.0, 0.0, -1.0);

		// Secondary motion: velocity lag + footstep/landing bounce + outward flare
		float lag_speed = length(hair_velocity_lag);
		vec3 bounce_offset = vec3(0.0, hair_bounce, 0.0);
		vec3 splay_offset = radial_dir * (abs(hair_bounce) * 0.24 + lag_speed * 0.12);

		// Combine and weight by scalp-pinned mask (higher power on lag keeps mid-strands graceful)
		vec3 total_offset = (hair_velocity_lag + bounce_offset + splay_offset) * tip_weight;
		total_offset += wind_offset * (tip_weight * (0.65 + 0.35 * raw_mask));

		// Clamp total displacement to prevent extreme stretching on teleports/spikes
		float disp_len = length(total_offset);
		if (disp_len > max_displacement) {
			total_offset *= (max_displacement / disp_len);
		}

		VERTEX += total_offset;
	}
}

void fragment() {
	vec4 tex_albedo = texture(albedo_texture, UV);
	vec3 base_rgb = tex_albedo.rgb * albedo_color.rgb;
	float base_alpha = tex_albedo.a * albedo_color.a;

	ALBEDO = base_rgb;
	ALPHA = base_alpha;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
	SPECULAR = specular_value;

	if (use_normal_map > 0.5) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	// Subtle Kajiya-Kay-inspired anisotropic warm sunlight highlight along hair strands.
	// Uses view-space BINORMAL/NORMAL and world sun_direction (Forward+ & OpenGL3 safe).
	vec3 n_view = normalize(NORMAL);
	vec3 b_view = normalize(BINORMAL);
	vec3 v_view = normalize(VIEW);
	vec3 l_view = normalize((VIEW_MATRIX * vec4(normalize(sun_direction), 0.0)).xyz);
	vec3 h_view = normalize(l_view + v_view);

	// Shift strand tangent slightly along normal with subtle UV strand variation
	float strand_noise = sin(UV.x * 160.0) * 0.04;
	vec3 shifted_t = normalize(b_view + n_view * (aniso_shift + strand_noise));
	float t_dot_h = dot(shifted_t, h_view);
	float sin_t_h = sqrt(max(0.0, 1.0 - t_dot_h * t_dot_h));
	float aniso_band = pow(sin_t_h, aniso_exponent);

	// Softly gate highlight by sun-facing side + grazing rim sheen at tips
	float sun_wrap = clamp(dot(n_view, l_view) * 0.5 + 0.5, 0.0, 1.0);
	float fresnel_rim = pow(1.0 - clamp(abs(dot(n_view, v_view)), 0.0, 1.0), 3.0);
	vec3 sheen = aniso_highlight_color * aniso_highlight_strength * (aniso_band * sun_wrap + fresnel_rim * 0.18 * (0.4 + 0.6 * v_tip_weight));

	// Tint sheen gently by hair albedo so dark/colored hair stays natural
	ALBEDO = clamp(base_rgb + sheen * (0.45 + 0.55 * base_rgb), vec3(0.0), vec3(1.5));
}

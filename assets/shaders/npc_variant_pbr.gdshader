shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// ============================================================================
// NPC Variant PBR Shader — "No Way Home" (Harare, Zimbabwe)
// Godot 4.3 Compatibility (opengl3) & Forward+ (Vulkan) safe.
//
// Separates skin pixels from clothing/hair pixels on single-atlas baked NPC
// textures so melanin-rich skin tones and outfit colorways can be varied
// independently while preserving photogrammetry micro-shading, AO, and folds.
//
// Wave 6 Polish:
//   - Prevents Black Zimbabwean skin tones (deep_espresso, rich_mahogany,
//     warm_ebony, dark_chestnut, warm_bronze) from crushing to flat black under
//     indoor Joina City Mall lighting (opengl3 Compatibility) via:
//       * Gentle specular/subsurface lift (ROUGHNESS = 0.45, SPECULAR = 0.54)
//       * Minimum ambient albedo retention: max(albedo, skin_target_rgb * 0.42)
//       * Subtle warm Fresnel rim + indoor bounce retention on skin pixels only
// ============================================================================

group_uniforms BaseAlbedo;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 base_color_factor : source_color = vec4(1.0, 1.0, 1.0, 1.0);

group_uniforms SkinMelanin;
// Suggested Harare/Zimbabwean melanin palette presets (sRGB):
//   Deep Espresso : vec3(0.16, 0.10, 0.07)
//   Warm Ebony    : vec3(0.21, 0.13, 0.09)
//   Rich Mahogany : vec3(0.29, 0.17, 0.11)
//   Dark Chestnut : vec3(0.36, 0.22, 0.14)
//   Warm Bronze   : vec3(0.45, 0.29, 0.19)
uniform vec3 skin_target_rgb : source_color = vec3(0.24, 0.14, 0.09);
uniform float skin_melanin_strength : hint_range(0.0, 1.0) = 0.85;
uniform float skin_roughness_override : hint_range(0.25, 0.85) = 0.45;
uniform float skin_ref_luma : hint_range(0.35, 0.85) = 0.58;
uniform float skin_subsurface_warmth : hint_range(0.0, 0.40) = 0.18;
uniform float skin_specular : hint_range(0.0, 1.0) = 0.54;
uniform float skin_ambient_floor : hint_range(0.25, 0.65) = 0.42;
uniform float skin_rim_strength : hint_range(0.0, 0.35) = 0.14;
uniform float skin_indoor_ambient_lift : hint_range(0.0, 0.25) = 0.075;

group_uniforms ClothingVariant;
uniform float cloth_hue_shift : hint_range(-0.5, 0.5) = 0.0;
uniform float cloth_sat_scale : hint_range(0.4, 1.5) = 1.0;
uniform float cloth_val_scale : hint_range(0.4, 1.4) = 1.0;
uniform vec3 cloth_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float cloth_tint_mix : hint_range(0.0, 0.5) = 0.15;
uniform float cloth_roughness : hint_range(0.4, 1.0) = 0.82;

group_uniforms SurfaceDetail;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform bool use_normal_map = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_scale : hint_range(-2.0, 2.0) = 1.0;

// --- Color Space Helpers (GLES3 / Forward+ Parity) ---

vec3 linear_to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	vec3 lo = c * 12.92;
	vec3 hi = pow(c, vec3(1.0 / 2.4)) * 1.055 - 0.055;
	return mix(lo, hi, step(vec3(0.0031308), c));
}

vec3 srgb_to_linear(vec3 c) {
	c = max(c, vec3(0.0));
	vec3 lo = c / 12.92;
	vec3 hi = pow((c + 0.055) / 1.055, vec3(2.4));
	return mix(lo, hi, step(vec3(0.04045), c));
}

vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-6;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

float smooth_band(float val, float lo, float hi, float feather) {
	return smoothstep(lo - feather, lo + feather, val) * (1.0 - smoothstep(hi - feather, hi + feather, val));
}

// --- Smart YCbCr + RGB + HSV Skin Mask ---

float compute_skin_mask(vec3 srgb, vec3 hsv, float luma) {
	// BT.601 full-range YCbCr normalized to [0..1]
	float cb = -0.168736 * srgb.r - 0.331264 * srgb.g + 0.500000 * srgb.b + 0.5;
	float cr =  0.500000 * srgb.r - 0.418688 * srgb.g - 0.081312 * srgb.b + 0.5;

	float cb_ok = smooth_band(cb, 0.30, 0.50, 0.035);
	float cr_ok = smooth_band(cr, 0.52, 0.72, 0.035);

	// Warm skin channel ordering (R > G > B and R - B > 0.04) with soft edges
	float rg_ok = smoothstep(-0.01, 0.03, srgb.r - srgb.g);
	float gb_ok = smoothstep(-0.015, 0.025, srgb.g - srgb.b);
	float rb_ok = smoothstep(0.02, 0.06, srgb.r - srgb.b);

	// Reject sclera/white cloth (low sat), neon/red cloth (high sat), and dark hair/pants (low luma)
	float sat_ok = smooth_band(hsv.y, 0.08, 0.65, 0.05);
	float luma_ok = smoothstep(0.11, 0.18, luma);

	float raw_mask = cb_ok * cr_ok * rg_ok * gb_ok * rb_ok * sat_ok * luma_ok;
	return smoothstep(0.05, 0.90, raw_mask);
}

void fragment() {
	vec4 tex_sample = texture(albedo_tex, UV) * base_color_factor;
	vec3 raw_rgb = clamp(tex_sample.rgb, vec3(0.0), vec3(1.0));

	// Convert to perceptual sRGB [0..1] regardless of renderer (opengl3 vs Forward+)
	vec3 srgb = OUTPUT_IS_SRGB ? raw_rgb : linear_to_srgb(raw_rgb);
	vec3 target_skin_srgb = OUTPUT_IS_SRGB ? skin_target_rgb : linear_to_srgb(skin_target_rgb);
	vec3 target_cloth_tint = OUTPUT_IS_SRGB ? cloth_tint : linear_to_srgb(cloth_tint);

	float luma = dot(srgb, vec3(0.299, 0.587, 0.114));
	vec3 hsv = rgb_to_hsv(srgb);

	// 1. Soft skin pixel detection
	float skin_mask = compute_skin_mask(srgb, hsv, luma);

	// 2. Melanin skin transformation preserving photogrammetry micro-shading & AO
	//    Lifted detail floor (0.45) + warm subsurface bell + ambient retention floor
	//    ensure deep_espresso / warm_ebony / rich_mahogany never crush to flat black indoors.
	float detail = clamp(luma / max(skin_ref_luma, 0.35), 0.45, 1.35);
	float midtone_bell = smoothstep(0.42, 0.80, detail) * (1.0 - smoothstep(0.88, 1.32, detail));
	vec3 sss_undertone = vec3(1.0, 0.45, 0.22) * target_skin_srgb * (midtone_bell * skin_subsurface_warmth);
	// Preserve subtle natural lip/cheek blush from original texture
	float blush = clamp((srgb.r - srgb.g) - 0.14, 0.0, 0.25);
	vec3 melanin_skin = target_skin_srgb * detail + sss_undertone + vec3(0.26, 0.04, 0.03) * blush * detail;
	// Minimum ambient retention floor: max(albedo, skin_target_rgb * 0.42)
	vec3 skin_floor_srgb = target_skin_srgb * skin_ambient_floor;
	melanin_skin = max(melanin_skin, skin_floor_srgb);
	vec3 skin_srgb = mix(srgb, clamp(melanin_skin, vec3(0.0), vec3(1.0)), skin_melanin_strength);
	skin_srgb = max(skin_srgb, skin_floor_srgb * skin_melanin_strength);

	// 3. Independent clothing recoloring (skip very dark hair/shoes/pupils via smooth luma gate)
	float cloth_active = smoothstep(0.06, 0.11, luma);
	vec3 cloth_hsv = hsv;
	cloth_hsv.x = fract(cloth_hsv.x + cloth_hue_shift);
	cloth_hsv.y = clamp(cloth_hsv.y * cloth_sat_scale, 0.0, 1.0);
	cloth_hsv.z = clamp(cloth_hsv.z * cloth_val_scale, 0.0, 1.0);
	vec3 shifted_cloth = hsv_to_rgb(cloth_hsv);
	vec3 tinted_cloth = mix(shifted_cloth, shifted_cloth * target_cloth_tint, cloth_tint_mix);
	vec3 cloth_srgb = mix(srgb, clamp(tinted_cloth, vec3(0.0), vec3(1.0)), cloth_active);

	// 4. Composite final albedo & PBR material response
	vec3 final_srgb = clamp(mix(cloth_srgb, skin_srgb, skin_mask), vec3(0.0), vec3(1.0));
	vec3 final_albedo = OUTPUT_IS_SRGB ? final_srgb : srgb_to_linear(final_srgb);
	vec3 skin_target_out = OUTPUT_IS_SRGB ? target_skin_srgb : srgb_to_linear(target_skin_srgb);
	// Enforce output-space floor on skin pixels so opengl3 Compatibility & Forward+ both stay legible
	vec3 skin_floor_out = skin_target_out * skin_ambient_floor;
	ALBEDO = mix(final_albedo, max(final_albedo, skin_floor_out), skin_mask * skin_melanin_strength);
	ROUGHNESS = mix(cloth_roughness, skin_roughness_override, skin_mask);
	SPECULAR = mix(0.35, skin_specular, skin_mask);
	METALLIC = metallic * (1.0 - skin_mask);

	// 5. Subtle warm Fresnel rim & indoor ambient retention on skin pixels only
	//    Keeps facial features, cheekbones, and expressions readable under indoor mall lights
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float skin_rim = pow(max(1.0 - ndotv, 0.0001), 2.6) * skin_rim_strength;
	vec3 warm_rim_tint = vec3(1.08, 0.88, 0.74);
	EMISSION = skin_target_out * warm_rim_tint * (skin_indoor_ambient_lift + skin_rim) * skin_mask;

	if (use_normal_map) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}
}

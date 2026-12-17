shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// ============================================================================
// NPC Variant PBR Shader — "No Way Home" (Harare, Zimbabwe)
// Godot 4.3 Compatibility (opengl3) & Forward+ (Vulkan) safe.
//
// Reliably separates skin regions from clothing/hair/shoes on single-atlas
// baked photogrammetry NPC textures (and supports explicit per-material
// force_skin_override for multi-material rigs) so pale stock textures are
// cleanly transformed into authentic, warm, melanin-rich Black Zimbabwean
// skin tones (warm caramel-brown to deep mahogany-ebony) with realistic
// subsurface warmth, NEVER greyscale and NEVER washed-out pale.
//
// Clothing regions receive authentic Harare fabric colorways with realistic
// matte fabric roughness (0.72-0.88) and metallic = 0.0.
// ============================================================================

group_uniforms BaseAlbedo;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 base_color_factor : source_color = vec4(1.0, 1.0, 1.0, 1.0);

group_uniforms SkinMelanin;
// Authentic Harare / Zimbabwean melanin palette presets (sRGB):
//   Deep Ebony        : vec3(0.16, 0.095, 0.065)
//   Deep Espresso     : vec3(0.20, 0.12,  0.08)
//   Rich Mahogany     : vec3(0.26, 0.15,  0.095)
//   Warm Chestnut     : vec3(0.32, 0.19,  0.12)
//   Warm Umber        : vec3(0.38, 0.23,  0.145)
//   Warm Caramel      : vec3(0.45, 0.28,  0.175)
uniform vec3 skin_target_rgb : source_color = vec3(0.26, 0.15, 0.095);
uniform float skin_melanin_strength : hint_range(0.0, 1.0) = 0.94;
uniform float force_skin_override : hint_range(0.0, 1.0) = 0.0;
uniform float skin_roughness_override : hint_range(0.25, 0.85) = 0.44;
uniform float skin_ref_luma : hint_range(0.35, 0.85) = 0.66;
uniform float skin_subsurface_warmth : hint_range(0.0, 0.45) = 0.22;
uniform float skin_specular : hint_range(0.0, 1.0) = 0.54;
uniform float skin_ambient_floor : hint_range(0.25, 0.65) = 0.40;
uniform float skin_rim_strength : hint_range(0.0, 0.35) = 0.14;
uniform float skin_indoor_ambient_lift : hint_range(0.0, 0.25) = 0.075;

group_uniforms ClothingVariant;
uniform float cloth_hue_shift : hint_range(-0.5, 0.5) = 0.0;
uniform float cloth_sat_scale : hint_range(0.4, 1.5) = 1.0;
uniform float cloth_val_scale : hint_range(0.4, 1.4) = 1.0;
uniform vec3 cloth_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float cloth_tint_mix : hint_range(0.0, 0.85) = 0.36;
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

// --- Robust YCbCr + RGB + HSV Skin Mask ---
// Catches BOTH warm peach/tan stock skin AND cool/pinkish pale European skin
// (where B slightly exceeds G on lit cheeks/faces/arms), while still rejecting
// white/neutral-grey fabric, blue/green/cyan clothing, neon reds, and dark hair.

float compute_skin_mask(vec3 srgb, vec3 hsv, float luma) {
	// BT.601 full-range YCbCr normalized to [0..1]
	float cb = -0.168736 * srgb.r - 0.331264 * srgb.g + 0.500000 * srgb.b + 0.5;
	float cr =  0.500000 * srgb.r - 0.418688 * srgb.g - 0.081312 * srgb.b + 0.5;

	float cb_ok = smooth_band(cb, 0.28, 0.515, 0.035);
	float cr_ok = smooth_band(cr, 0.508, 0.74, 0.032);

	// R leads G and B on both peachy and pinkish pale skin; allow slight pink where B > G
	float rg_ok = smoothstep(0.005, 0.045, srgb.r - srgb.g);
	float rb_ok = smoothstep(0.015, 0.055, srgb.r - srgb.b);
	float gb_ok = smoothstep(-0.06, 0.01, srgb.g - srgb.b);

	// Reject pure white/neutral grey (very low sat), vivid red/orange fabric (high sat), and black hair
	float sat_ok = smooth_band(hsv.y, 0.065, 0.62, 0.04);
	float luma_ok = smoothstep(0.10, 0.18, luma);

	float raw_mask = cb_ok * cr_ok * rg_ok * rb_ok * gb_ok * sat_ok * luma_ok;
	return smoothstep(0.08, 0.72, raw_mask);
}

void fragment() {
	vec4 tex_sample = texture(albedo_tex, UV) * base_color_factor;
	vec3 raw_rgb = clamp(tex_sample.rgb, vec3(0.0), vec3(1.0));

	// Convert to perceptual sRGB [0..1] regardless of renderer (opengl3 vs Forward+)
	vec3 srgb = OUTPUT_IS_SRGB ? raw_rgb : linear_to_srgb(raw_rgb);
	vec3 target_skin_srgb = OUTPUT_IS_SRGB ? skin_target_rgb : linear_to_srgb(skin_target_rgb);
	vec3 target_cloth_tint = OUTPUT_IS_SRGB ? cloth_tint : linear_to_srgb(cloth_tint);

	// Guarantee target skin tone always retains warm melanin chroma (never greyscale/washed-out)
	float tgt_luma = dot(target_skin_srgb, vec3(0.299, 0.587, 0.114));
	vec3 warm_fallback_skin = vec3(0.26, 0.15, 0.095);
	float tgt_chroma = max(target_skin_srgb.r - target_skin_srgb.b, 0.0);
	if (tgt_luma > 0.44 || tgt_chroma < 0.045) {
		target_skin_srgb = mix(target_skin_srgb, warm_fallback_skin, 0.75);
	}

	float luma = dot(srgb, vec3(0.299, 0.587, 0.114));
	vec3 hsv = rgb_to_hsv(srgb);

	// 1. Skin pixel detection (combined with optional material-level skin override)
	float skin_mask = max(compute_skin_mask(srgb, hsv, luma), force_skin_override);
	float eff_melanin = clamp(skin_melanin_strength, 0.0, 1.0);

	// 2. Melanin skin transformation preserving photogrammetry micro-shading & AO
	//    Compressed gamma detail curve keeps pale stock highlights from washing out
	//    rich Zimbabwean skin tones while preserving facial contours and crease AO.
	float luma_ratio = clamp(luma / max(skin_ref_luma, 0.35), 0.25, 1.35);
	float detail = clamp(pow(luma_ratio, 0.72), 0.52, 1.14);
	float midtone_bell = smoothstep(0.44, 0.82, detail) * (1.0 - smoothstep(0.88, 1.24, detail));

	// Warm red-amber subsurface hemoglobin scattering in midtones (prevents grey/ashy skin)
	vec3 sss_undertone = vec3(1.0, 0.42, 0.18) * target_skin_srgb * (midtone_bell * skin_subsurface_warmth);
	// Preserve subtle natural lip/cheek blush from original texture
	float blush = clamp((srgb.r - srgb.g) - 0.12, 0.0, 0.22);
	vec3 melanin_skin = target_skin_srgb * detail + sss_undertone + vec3(0.24, 0.04, 0.025) * blush * detail;

	// Minimum ambient retention floor so deep mahogany/ebony never crushes to flat black indoors
	vec3 skin_floor_srgb = target_skin_srgb * skin_ambient_floor;
	melanin_skin = max(melanin_skin, skin_floor_srgb);
	vec3 skin_srgb = mix(srgb, clamp(melanin_skin, vec3(0.0), vec3(1.0)), eff_melanin);
	skin_srgb = max(skin_srgb, skin_floor_srgb * eff_melanin);

	// 3. Independent Harare clothing recoloring (skip very dark hair/shoes/pupils)
	float cloth_active = smoothstep(0.07, 0.14, luma);
	vec3 cloth_hsv = hsv;
	cloth_hsv.x = fract(cloth_hsv.x + cloth_hue_shift);
	cloth_hsv.y = clamp(cloth_hsv.y * cloth_sat_scale, 0.0, 1.0);
	cloth_hsv.z = clamp(cloth_hsv.z * cloth_val_scale, 0.0, 1.0);
	vec3 shifted_cloth = hsv_to_rgb(cloth_hsv);
	// Luminance-balanced dye tint preserves fabric folds while reading cleanly as Harare palettes
	float cloth_luma = max(dot(shifted_cloth, vec3(0.299, 0.587, 0.114)), 0.12);
	vec3 dyed_cloth = mix(shifted_cloth * target_cloth_tint * 1.12, target_cloth_tint * clamp(cloth_luma * 1.25, 0.22, 1.08), 0.42);
	vec3 tinted_cloth = mix(shifted_cloth, clamp(dyed_cloth, vec3(0.0), vec3(1.0)), cloth_tint_mix);
	vec3 cloth_srgb = mix(srgb, clamp(tinted_cloth, vec3(0.0), vec3(1.0)), cloth_active);

	// 4. Composite final albedo & PBR material response
	vec3 final_srgb = clamp(mix(cloth_srgb, skin_srgb, skin_mask), vec3(0.0), vec3(1.0));
	vec3 final_albedo = OUTPUT_IS_SRGB ? final_srgb : srgb_to_linear(final_srgb);
	vec3 skin_target_out = OUTPUT_IS_SRGB ? target_skin_srgb : srgb_to_linear(target_skin_srgb);

	// Enforce output-space floor on skin pixels so opengl3 Compatibility & Forward+ stay legible
	vec3 skin_floor_out = skin_target_out * skin_ambient_floor;
	ALBEDO = mix(final_albedo, max(final_albedo, skin_floor_out), skin_mask * eff_melanin);
	ROUGHNESS = mix(clamp(cloth_roughness, 0.72, 0.88), skin_roughness_override, skin_mask);
	SPECULAR = mix(0.32, skin_specular, skin_mask);
	METALLIC = metallic * (1.0 - skin_mask);

	// 5. Subtle warm Fresnel rim & indoor ambient retention on skin pixels only
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float skin_rim = pow(max(1.0 - ndotv, 0.0001), 2.6) * skin_rim_strength;
	vec3 warm_rim_tint = vec3(1.10, 0.86, 0.70);
	EMISSION = skin_target_out * warm_rim_tint * (skin_indoor_ambient_lift + skin_rim) * skin_mask;

	if (use_normal_map) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}
}

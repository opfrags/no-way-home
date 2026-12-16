class_name BuildingMass
extends RefCounted
## =============================================================================
## No Way Home — BuildingMass (Harare OSM footprints -> PBR architectural masses)
## -----------------------------------------------------------------------------
## Pass 3 Deep Visual Upgrade:
## Extrudes OSM building footprints into sunlit architectural masses batched
## into a shared SurfaceTool:
##   1. World-space metric UV tiling (`meters_per_tile`, default 4.0 m x 3.2 m)
##      anchored to ground level with zero stretched textures or inverted normals.
##   2. Ground-floor plinth collar + mid-facade shopfront cornice trim band at
##      first-floor height (3.2 m) on multi-storey buildings.
##   3. Protruding roof cornice ledges, raised 3D parapet walls with overhanging
##      coping caps, and recessed ear-clipped roof decks.
##   4. Rooftop mechanical penthouse, HVAC chiller units, and elevated water-tank
##      detail blocks on taller CBD/commercial footprints (strictly inset-tested
##      against concave footprints).
##   5. PBR facade material helper loading 1024x1024 albedo, Sobel normal,
##      roughness, and metallic maps for Harare's 4 architectural typologies.
## =============================================================================

const FLOOR_HEIGHT: float = 3.2
const BAY_WIDTH: float = 4.0

const PLINTH_HEIGHT: float = 0.52
const PLINTH_OVERHANG: float = 0.14
const MID_CORNICE_HEIGHT: float = 0.22
const MID_CORNICE_OVERHANG: float = 0.18

const CORNICE_OVERHANG: float = 0.28
const CORNICE_HEIGHT: float = 0.26
const PARAPET_THICKNESS: float = 0.32
const PARAPET_MIN_HEIGHT: float = 0.50
const PARAPET_MAX_HEIGHT: float = 1.00
const COPING_HEIGHT: float = 0.12
const COPING_OVERHANG: float = 0.08
const ROOF_RECESS_DEPTH: float = 0.28
const MAX_MITER_RATIO: float = 1.75

const FACADE_TEX_DIR: String = "res://assets/textures/facades"
const FACADE_TEX_FALLBACK_DIR: String = "res://assets/textures/harare_facades"


static func height_for(kind: String, levels: String) -> float:
	if levels != "":
		var n: int = int(levels)
		if n > 0:
			return clampf(float(n) * FLOOR_HEIGHT, 3.0, 160.0)
	match kind:
		"commercial", "office", "retail", "hotel":
			return 12.0
		"apartments", "residential":
			return 9.0
		"industrial", "warehouse":
			return 7.0
		"church", "cathedral", "civic", "public", "government":
			return 10.0
		"house", "detached", "semidetached_house", "bungalow":
			return 4.5
		"roof", "shed", "garage", "kiosk":
			return 2.8
		_:
			return 6.0


## Maps an OSM building kind (or explicit style key) to one of Harare's 4 PBR facade sets.
static func facade_style_for(kind: String) -> String:
	var k: String = kind.strip_edges().to_lower()
	match k:
		"cbd_office", "office", "commercial", "hotel", "civic", "public", "government", "hospital", "university", "bank":
			return "cbd_office"
		"cbd_retail", "retail", "shop", "supermarket", "marketplace", "kiosk", "church", "cathedral", "restaurant", "mbare":
			return "cbd_retail"
		"residential_suburb", "residential", "apartments", "house", "detached", "semidetached_house", "bungalow", "terrace", "dormitory", "borrowdale":
			return "residential_suburb"
		"industrial_msasa", "industrial", "warehouse", "factory", "manufacture", "service", "garage", "shed", "roof", "hangar", "msasa":
			return "industrial_msasa"
		_:
			return "cbd_office"


## Builds a StandardMaterial3D wired with Harare's 1024x1024 seamless PBR facade maps
## (_albedo.png, _normal.png, _roughness.png, _metallic.png) and metric / optional triplanar tiling.
static func create_pbr_facade_material(
	kind: String,
	use_triplanar: bool = false,
	meters_per_tile: Vector2 = Vector2(BAY_WIDTH, FLOOR_HEIGHT)
) -> StandardMaterial3D:
	var style: String = facade_style_for(kind)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.resource_name = "HarareFacade_%s" % style

	var albedo_tex: Texture2D = _load_facade_texture(style, "albedo")
	var normal_tex: Texture2D = _load_facade_texture(style, "normal")
	var rough_tex: Texture2D = _load_facade_texture(style, "roughness")
	var metal_tex: Texture2D = _load_facade_texture(style, "metallic")

	if albedo_tex != null:
		mat.albedo_texture = albedo_tex
	else:
		mat.albedo_color = Color(0.76, 0.72, 0.65)

	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 1.1

	if rough_tex != null:
		mat.roughness = 1.0
		mat.roughness_texture = rough_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.roughness = 0.85

	if metal_tex != null:
		mat.metallic = 1.0
		mat.metallic_texture = metal_tex
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.metallic = 0.0

	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat = true

	var tile_w: float = maxf(meters_per_tile.x, 0.5)
	var tile_h: float = maxf(meters_per_tile.y, 0.5)

	if use_triplanar:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_triplanar_sharpness = 4.0
		mat.uv1_scale = Vector3(1.0 / tile_w, 1.0 / tile_h, 1.0 / tile_w)
	else:
		# BuildingMass.add_building() already emits world-space metric UVs
		# scaled by `meters_per_tile`.
		mat.uv1_triplanar = false
		mat.uv1_scale = Vector3.ONE

	return mat


## Extrudes one closed OSM footprint (world-space XZ, y = base_y) with:
##   - World-space metric facade UVs (`meters_per_tile`, default 4.0 m x 3.2 m)
##   - Ground-floor plinth collar & mid-facade shopfront cornice trim band
##   - Protruding roof cornice ledge, 3D parapet wall + overhanging coping cap
##   - Recessed ear-clipped roof deck + rooftop HVAC/water-tank blocks on taller footprints
static func add_building(
	st: SurfaceTool,
	poly: PackedVector2Array,
	height: float,
	base_y: float = 0.0,
	meters_per_tile: Vector2 = Vector2(BAY_WIDTH, FLOOR_HEIGHT)
) -> void:
	if poly.size() < 3 or height <= 0.0:
		return

	var pts: PackedVector2Array = _clean_polygon(poly)
	if pts.size() < 3:
		return

	# OSM ways are inconsistently wound; normalise so outward normals face away from building interior.
	if HarareGeo.signed_area_xz(pts) < 0.0:
		pts.reverse()

	var tile_w: float = maxf(meters_per_tile.x, 0.5)
	var tile_h: float = maxf(meters_per_tile.y, 0.5)
	var top_y: float = base_y + height
	var has_crown: bool = height >= 3.2
	var has_mid_cornice: bool = height >= FLOOR_HEIGHT * 2.0
	var cornice_h: float = minf(CORNICE_HEIGHT, height * 0.06) if has_crown else 0.0
	var parapet_h: float = clampf(height * 0.075, PARAPET_MIN_HEIGHT, PARAPET_MAX_HEIGHT) if has_crown else 0.0
	var recess_d: float = minf(ROOF_RECESS_DEPTH, height * 0.08) if has_crown else 0.0
	var wall_top_y: float = top_y - cornice_h

	# 1. Main facade walls with world-space metric UVs (anchored cleanly to ground base_y).
	var n_pts: int = pts.size()
	var v_bottom: float = 0.0
	var v_wall_top: float = -(wall_top_y - base_y) / tile_h
	for i: int in n_pts:
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[(i + 1) % n_pts]
		var seg_len: float = a2.distance_to(b2)
		if seg_len < 0.05:
			continue
		var a: Vector3 = Vector3(a2.x, base_y, a2.y)
		var b: Vector3 = Vector3(b2.x, base_y, b2.y)
		var c: Vector3 = Vector3(b2.x, wall_top_y, b2.y)
		var d: Vector3 = Vector3(a2.x, wall_top_y, a2.y)
		var outward: Vector3 = Vector3(b2.y - a2.y, 0.0, -(b2.x - a2.x)).normalized()
		var u1: float = seg_len / tile_w
		_quad_uv(st, a, b, c, d, outward,
			Vector2(0.0, v_bottom), Vector2(u1, v_bottom),
			Vector2(u1, v_wall_top), Vector2(0.0, v_wall_top))

	# 2. Ground-floor plinth collar (grounds building onto sidewalk).
	if has_crown:
		var plinth_top_y: float = base_y + minf(PLINTH_HEIGHT, height * 0.14)
		_add_projecting_band(st, pts, base_y, plinth_top_y, PLINTH_OVERHANG, base_y, tile_w, tile_h, false)

	# 3. Ground-floor shopfront cornice / stringcourse trim band at first-floor line (3.2 m).
	if has_mid_cornice:
		var mid_y0: float = base_y + FLOOR_HEIGHT - MID_CORNICE_HEIGHT * 0.5
		var mid_y1: float = mid_y0 + MID_CORNICE_HEIGHT
		if mid_y1 < wall_top_y - 0.5:
			_add_projecting_band(st, pts, mid_y0, mid_y1, MID_CORNICE_OVERHANG, base_y, tile_w, tile_h, true)

	# 4. Protruding upper roof cornice ledge (soffit + outer fascia + top drip shelf).
	if has_crown and cornice_h > 0.01:
		_add_projecting_band(st, pts, wall_top_y, top_y, CORNICE_OVERHANG, base_y, tile_w, tile_h, true)

	# 5. 3D rooftop parapet wall + overhanging coping ledge + recessed roof deck + rooftop mechanicals.
	if has_crown and parapet_h > 0.05:
		var inner_pts: PackedVector2Array = _offset_ring_miter(pts, -PARAPET_THICKNESS)
		if _is_valid_inner_ring(pts, inner_pts):
			var parapet_body_top: float = top_y + maxf(parapet_h - COPING_HEIGHT, 0.15)
			var coping_top_y: float = parapet_body_top + COPING_HEIGHT
			var deck_y: float = top_y - recess_d
			var v_p0: float = -(top_y - base_y) / tile_h
			var v_p1: float = -(parapet_body_top - base_y) / tile_h
			var v_in_bot: float = -(deck_y - base_y) / tile_h

			# Parapet outer & inner vertical walls
			for i: int in n_pts:
				var j: int = (i + 1) % n_pts
				var p0: Vector2 = pts[i]
				var p1: Vector2 = pts[j]
				var q0: Vector2 = inner_pts[i]
				var q1: Vector2 = inner_pts[j]
				var seg_out: float = p0.distance_to(p1)
				var seg_in: float = q0.distance_to(q1)
				if seg_out < 0.05:
					continue
				var outward: Vector3 = Vector3(p1.y - p0.y, 0.0, -(p1.x - p0.x)).normalized()
				var inward: Vector3 = -outward

				_quad_uv(st,
					Vector3(p0.x, top_y, p0.y),
					Vector3(p1.x, top_y, p1.y),
					Vector3(p1.x, parapet_body_top, p1.y),
					Vector3(p0.x, parapet_body_top, p0.y),
					outward,
					Vector2(0.0, v_p0), Vector2(seg_out / tile_w, v_p0),
					Vector2(seg_out / tile_w, v_p1), Vector2(0.0, v_p1))

				if seg_in >= 0.02:
					_quad_uv(st,
						Vector3(q1.x, deck_y, q1.y),
						Vector3(q0.x, deck_y, q0.y),
						Vector3(q0.x, parapet_body_top, q0.y),
						Vector3(q1.x, parapet_body_top, q1.y),
						inward,
						Vector2(0.0, v_in_bot), Vector2(seg_in / tile_w, v_in_bot),
						Vector2(seg_in / tile_w, v_p1), Vector2(0.0, v_p1))

			# Overhanging parapet coping cap (projects slightly outward & inward over parapet rim)
			var cope_out: PackedVector2Array = _offset_ring_miter(pts, COPING_OVERHANG)
			var cope_in_cand: PackedVector2Array = _offset_ring_miter(inner_pts, -COPING_OVERHANG)
			var cope_in: PackedVector2Array = cope_in_cand if _is_valid_inner_ring(inner_pts, cope_in_cand) else inner_pts
			var v_c0: float = -(parapet_body_top - base_y) / tile_h
			var v_c1: float = -(coping_top_y - base_y) / tile_h

			for i: int in n_pts:
				var j: int = (i + 1) % n_pts
				var p0: Vector2 = pts[i]
				var p1: Vector2 = pts[j]
				var q0: Vector2 = inner_pts[i]
				var q1: Vector2 = inner_pts[j]
				var co0: Vector2 = cope_out[i]
				var co1: Vector2 = cope_out[j]
				var ci0: Vector2 = cope_in[i]
				var ci1: Vector2 = cope_in[j]
				var seg_co: float = co0.distance_to(co1)
				if seg_co < 0.05:
					continue
				var outward: Vector3 = Vector3(co1.y - co0.y, 0.0, -(co1.x - co0.x)).normalized()
				var inward: Vector3 = -outward

				# Outer coping underside lip
				_quad_uv(st,
					Vector3(p1.x, parapet_body_top, p1.y),
					Vector3(p0.x, parapet_body_top, p0.y),
					Vector3(co0.x, parapet_body_top, co0.y),
					Vector3(co1.x, parapet_body_top, co1.y),
					Vector3.DOWN,
					Vector2(p1.x / tile_w, p1.y / tile_w), Vector2(p0.x / tile_w, p0.y / tile_w),
					Vector2(co0.x / tile_w, co0.y / tile_w), Vector2(co1.x / tile_w, co1.y / tile_w))

				# Outer coping fascia
				_quad_uv(st,
					Vector3(co0.x, parapet_body_top, co0.y),
					Vector3(co1.x, parapet_body_top, co1.y),
					Vector3(co1.x, coping_top_y, co1.y),
					Vector3(co0.x, coping_top_y, co0.y),
					outward,
					Vector2(0.0, v_c0), Vector2(seg_co / tile_w, v_c0),
					Vector2(seg_co / tile_w, v_c1), Vector2(0.0, v_c1))

				# Top horizontal coping surface (facing UP)
				_quad_uv(st,
					Vector3(co0.x, coping_top_y, co0.y),
					Vector3(co1.x, coping_top_y, co1.y),
					Vector3(ci1.x, coping_top_y, ci1.y),
					Vector3(ci0.x, coping_top_y, ci0.y),
					Vector3.UP,
					Vector2(co0.x / tile_w, co0.y / tile_w), Vector2(co1.x / tile_w, co1.y / tile_w),
					Vector2(ci1.x / tile_w, ci1.y / tile_w), Vector2(ci0.x / tile_w, ci0.y / tile_w))

				# Inner coping fascia + underside lip
				var seg_ci: float = ci0.distance_to(ci1)
				if seg_ci >= 0.02:
					_quad_uv(st,
						Vector3(ci1.x, parapet_body_top, ci1.y),
						Vector3(ci0.x, parapet_body_top, ci0.y),
						Vector3(ci0.x, coping_top_y, ci0.y),
						Vector3(ci1.x, coping_top_y, ci1.y),
						inward,
						Vector2(0.0, v_c0), Vector2(seg_ci / tile_w, v_c0),
						Vector2(seg_ci / tile_w, v_c1), Vector2(0.0, v_c1))

					_quad_uv(st,
						Vector3(q0.x, parapet_body_top, q0.y),
						Vector3(q1.x, parapet_body_top, q1.y),
						Vector3(ci1.x, parapet_body_top, ci1.y),
						Vector3(ci0.x, parapet_body_top, ci0.y),
						Vector3.DOWN,
						Vector2(q0.x / tile_w, q0.y / tile_w), Vector2(q1.x / tile_w, q1.y / tile_w),
						Vector2(ci1.x / tile_w, ci1.y / tile_w), Vector2(ci0.x / tile_w, ci0.y / tile_w))

			_add_roof_deck(st, inner_pts, deck_y, tile_w)

			# 6. Rooftop mechanical penthouse, HVAC chillers & Harare water-tank blocks
			#    on taller CBD/commercial footprints.
			if height >= 9.0:
				_add_rooftop_details(st, inner_pts, deck_y, height, base_y, tile_w, tile_h)
			return

	# Fallback roof cap for tiny/narrow footprints or low sheds/kiosks.
	_add_roof_deck(st, pts, top_y, tile_w)


## Adds an outward-projecting horizontal architectural band (plinth or cornice trim)
## with optional downward-facing soffit, outward vertical fascia, and upward top shelf.
static func _add_projecting_band(
	st: SurfaceTool,
	pts: PackedVector2Array,
	y0: float,
	y1: float,
	overhang: float,
	base_y: float,
	tile_w: float,
	tile_h: float,
	include_soffit: bool
) -> void:
	var n_pts: int = pts.size()
	var outer_pts: PackedVector2Array = _offset_ring_miter(pts, overhang)
	var v0: float = -(y0 - base_y) / tile_h
	var v1: float = -(y1 - base_y) / tile_h

	for i: int in n_pts:
		var j: int = (i + 1) % n_pts
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[j]
		var o0: Vector2 = outer_pts[i]
		var o1: Vector2 = outer_pts[j]
		var seg_len: float = o0.distance_to(o1)
		if seg_len < 0.05:
			continue
		var u_len: float = seg_len / tile_w
		var outward: Vector3 = Vector3(o1.y - o0.y, 0.0, -(o1.x - o0.x)).normalized()

		if include_soffit:
			_quad_uv(st,
				Vector3(p1.x, y0, p1.y),
				Vector3(p0.x, y0, p0.y),
				Vector3(o0.x, y0, o0.y),
				Vector3(o1.x, y0, o1.y),
				Vector3.DOWN,
				Vector2(p1.x / tile_w, p1.y / tile_w),
				Vector2(p0.x / tile_w, p0.y / tile_w),
				Vector2(o0.x / tile_w, o0.y / tile_w),
				Vector2(o1.x / tile_w, o1.y / tile_w))

		_quad_uv(st,
			Vector3(o0.x, y0, o0.y),
			Vector3(o1.x, y0, o1.y),
			Vector3(o1.x, y1, o1.y),
			Vector3(o0.x, y1, o0.y),
			outward,
			Vector2(0.0, v0), Vector2(u_len, v0),
			Vector2(u_len, v1), Vector2(0.0, v1))

		_quad_uv(st,
			Vector3(o0.x, y1, o0.y),
			Vector3(o1.x, y1, o1.y),
			Vector3(p1.x, y1, p1.y),
			Vector3(p0.x, y1, p0.y),
			Vector3.UP,
			Vector2(o0.x / tile_w, o0.y / tile_w),
			Vector2(o1.x / tile_w, o1.y / tile_w),
			Vector2(p1.x / tile_w, p1.y / tile_w),
			Vector2(p0.x / tile_w, p0.y / tile_w))


## Places deterministic rooftop penthouse, HVAC chiller units, and an octagonal
## Harare water tank strictly inside the recessed roof deck polygon.
static func _add_rooftop_details(
	st: SurfaceTool,
	inner_pts: PackedVector2Array,
	deck_y: float,
	building_h: float,
	base_y: float,
	tile_w: float,
	tile_h: float
) -> void:
	var roof_area: float = absf(HarareGeo.signed_area_xz(inner_pts))
	if roof_area < 55.0:
		return

	var cen: Vector2 = HarareGeo.centroid_xz(inner_pts)
	var min_x: float = INF
	var max_x: float = -INF
	var min_z: float = INF
	var max_z: float = -INF
	for p: Vector2 in inner_pts:
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_z = minf(min_z, p.y)
		max_z = maxf(max_z, p.y)

	var span_x: float = max_x - min_x
	var span_z: float = max_z - min_z
	if span_x < 6.0 or span_z < 6.0:
		return

	# 1. Central elevator/staircase mechanical penthouse block
	var ph_w: float = clampf(span_x * 0.28, 2.8, 7.2)
	var ph_d: float = clampf(span_z * 0.24, 2.4, 6.0)
	var ph_h: float = clampf(building_h * 0.14, 1.8, 3.0)
	var ph_c: Vector2 = cen
	if _rect_inside_polygon(inner_pts, ph_c, ph_w * 0.5 + 0.6, ph_d * 0.5 + 0.6):
		_add_box_metric(st, ph_c, deck_y, ph_w, ph_h, ph_d, base_y, tile_w, tile_h)
		# Crisp penthouse cap lip
		_add_box_metric(st, ph_c, deck_y + ph_h, ph_w + 0.24, 0.14, ph_d + 0.24, base_y, tile_w, tile_h)

	# 2. Compact HVAC chiller unit offset to one side of penthouse
	var hvac_c: Vector2 = Vector2(cen.x + ph_w * 0.5 + 1.8, cen.y - ph_d * 0.15)
	if _rect_inside_polygon(inner_pts, hvac_c, 1.4, 1.1):
		_add_box_metric(st, hvac_c, deck_y, 2.2, 1.15, 1.5, base_y, tile_w, tile_h)

	# 3. Secondary HVAC or elevated octagonal Harare rooftop water tank on opposite side
	var tank_c: Vector2 = Vector2(cen.x - ph_w * 0.5 - 1.7, cen.y + ph_d * 0.15)
	if _rect_inside_polygon(inner_pts, tank_c, 1.35, 1.35):
		# Concrete stand plinth + octagonal tank drum
		_add_box_metric(st, tank_c, deck_y, 1.6, 0.55, 1.6, base_y, tile_w, tile_h)
		_add_octagon_drum(st, tank_c, deck_y + 0.55, 0.88, 1.75, base_y, tile_w, tile_h)


static func _rect_inside_polygon(poly: PackedVector2Array, center: Vector2, hx: float, hz: float) -> bool:
	var corners: Array[Vector2] = [
		Vector2(center.x - hx, center.y - hz),
		Vector2(center.x + hx, center.y - hz),
		Vector2(center.x + hx, center.y + hz),
		Vector2(center.x - hx, center.y + hz),
		center,
	]
	for c: Vector2 in corners:
		if not Geometry2D.is_point_in_polygon(c, poly):
			return false
	return true


## Emits a closed axis-aligned 3D box (4 side walls + top cap) with outward CW normals & metric UVs.
static func _add_box_metric(
	st: SurfaceTool,
	center: Vector2,
	y0: float,
	w: float,
	h: float,
	d: float,
	base_y: float,
	tile_w: float,
	tile_h: float
) -> void:
	var hx: float = w * 0.5
	var hz: float = d * 0.5
	var y1: float = y0 + h
	var ring: PackedVector2Array = PackedVector2Array([
		Vector2(center.x - hx, center.y - hz),
		Vector2(center.x + hx, center.y - hz),
		Vector2(center.x + hx, center.y + hz),
		Vector2(center.x - hx, center.y + hz),
	])
	if HarareGeo.signed_area_xz(ring) < 0.0:
		ring.reverse()

	var v0: float = -(y0 - base_y) / tile_h
	var v1: float = -(y1 - base_y) / tile_h
	for i: int in 4:
		var a2: Vector2 = ring[i]
		var b2: Vector2 = ring[(i + 1) % 4]
		var seg_len: float = a2.distance_to(b2)
		var outward: Vector3 = Vector3(b2.y - a2.y, 0.0, -(b2.x - a2.x)).normalized()
		_quad_uv(st,
			Vector3(a2.x, y0, a2.y),
			Vector3(b2.x, y0, b2.y),
			Vector3(b2.x, y1, b2.y),
			Vector3(a2.x, y1, a2.y),
			outward,
			Vector2(0.0, v0), Vector2(seg_len / tile_w, v0),
			Vector2(seg_len / tile_w, v1), Vector2(0.0, v1))

	_add_roof_deck(st, ring, y1, tile_w)


## Emits an 8-sided vertical rooftop water tank drum with outward CW normals & metric UVs.
static func _add_octagon_drum(
	st: SurfaceTool,
	center: Vector2,
	y0: float,
	radius: float,
	h: float,
	base_y: float,
	tile_w: float,
	tile_h: float
) -> void:
	var sides: int = 8
	var ring: PackedVector2Array = PackedVector2Array()
	ring.resize(sides)
	for i: int in sides:
		var ang: float = TAU * float(i) / float(sides)
		ring[i] = Vector2(center.x + cos(ang) * radius, center.y + sin(ang) * radius)
	if HarareGeo.signed_area_xz(ring) < 0.0:
		ring.reverse()

	var y1: float = y0 + h
	var v0: float = -(y0 - base_y) / tile_h
	var v1: float = -(y1 - base_y) / tile_h
	for i: int in sides:
		var a2: Vector2 = ring[i]
		var b2: Vector2 = ring[(i + 1) % sides]
		var seg_len: float = a2.distance_to(b2)
		var outward: Vector3 = Vector3(b2.y - a2.y, 0.0, -(b2.x - a2.x)).normalized()
		_quad_uv(st,
			Vector3(a2.x, y0, a2.y),
			Vector3(b2.x, y0, b2.y),
			Vector3(b2.x, y1, b2.y),
			Vector3(a2.x, y1, a2.y),
			outward,
			Vector2(0.0, v0), Vector2(seg_len / tile_w, v0),
			Vector2(seg_len / tile_w, v1), Vector2(0.0, v1))

	_add_roof_deck(st, ring, y1, tile_w)


static func _add_roof_deck(st: SurfaceTool, poly: PackedVector2Array, y_level: float, tile_w: float) -> void:
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	if tris.is_empty():
		return
	for i: int in range(0, tris.size() - 2, 3):
		var p0: Vector2 = poly[tris[i]]
		var p1: Vector2 = poly[tris[i + 1]]
		var p2: Vector2 = poly[tris[i + 2]]
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p0.x / tile_w, p0.y / tile_w))
		st.add_vertex(Vector3(p0.x, y_level, p0.y))
		st.set_uv(Vector2(p2.x / tile_w, p2.y / tile_w))
		st.add_vertex(Vector3(p2.x, y_level, p2.y))
		st.set_uv(Vector2(p1.x / tile_w, p1.y / tile_w))
		st.add_vertex(Vector3(p1.x, y_level, p1.y))


static func _quad_uv(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	n: Vector3,
	uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2
) -> void:
	st.set_normal(n)
	st.set_uv(uv_a); st.add_vertex(a)
	st.set_uv(uv_b); st.add_vertex(b)
	st.set_uv(uv_c); st.add_vertex(c)
	st.set_normal(n)
	st.set_uv(uv_a); st.add_vertex(a)
	st.set_uv(uv_c); st.add_vertex(c)
	st.set_uv(uv_d); st.add_vertex(d)


## Removes duplicate consecutive vertices and closing-point repeats from OSM rings.
static func _clean_polygon(poly: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in poly:
		if out.is_empty() or out[out.size() - 1].distance_to(p) >= 0.05:
			out.append(p)
	while out.size() > 1 and out[0].distance_to(out[out.size() - 1]) < 0.05:
		out.resize(out.size() - 1)
	return out


## Offsets a normalized outward-wound XZ polygon by `delta` (+outward, -inward)
## while preserving 1-to-1 vertex correspondence with a clamped miter limit.
static func _offset_ring_miter(pts: PackedVector2Array, delta: float) -> PackedVector2Array:
	var n: int = pts.size()
	var result: PackedVector2Array = PackedVector2Array()
	result.resize(n)
	for i: int in n:
		var prev: Vector2 = pts[(i - 1 + n) % n]
		var curr: Vector2 = pts[i]
		var next: Vector2 = pts[(i + 1) % n]

		var e0: Vector2 = (curr - prev).normalized()
		var e1: Vector2 = (next - curr).normalized()
		var n0: Vector2 = Vector2(e0.y, -e0.x)
		var n1: Vector2 = Vector2(e1.y, -e1.x)

		var bisector: Vector2 = n0 + n1
		var bis_len: float = bisector.length()
		if bis_len < 0.001:
			result[i] = curr + n0 * delta
		else:
			bisector /= bis_len
			var denom: float = maxf(bisector.dot(n0), 1.0 / MAX_MITER_RATIO)
			var miter_dist: float = clampf(delta / denom, -absf(delta) * MAX_MITER_RATIO, absf(delta) * MAX_MITER_RATIO)
			result[i] = curr + bisector * miter_dist
	return result


## Ensures an inward-offset ring did not collapse, invert winding, or flip edges.
static func _is_valid_inner_ring(outer: PackedVector2Array, inner: PackedVector2Array) -> bool:
	if outer.size() != inner.size() or inner.size() < 3:
		return false
	var area_out: float = HarareGeo.signed_area_xz(outer)
	var area_in: float = HarareGeo.signed_area_xz(inner)
	if area_in <= 1.0 or (area_out > 0.0 and area_in <= 0.0):
		return false
	var n: int = outer.size()
	for i: int in n:
		var j: int = (i + 1) % n
		var eo: Vector2 = outer[j] - outer[i]
		var ei: Vector2 = inner[j] - inner[i]
		if eo.dot(ei) <= 0.0:
			return false
	return true


static func _load_facade_texture(style: String, channel: String) -> Texture2D:
	var primary: String = "%s/%s_%s.png" % [FACADE_TEX_DIR, style, channel]
	var tex: Texture2D = _load_texture(primary)
	if tex != null:
		return tex
	var fallback: String = "%s/%s_%s.png" % [FACADE_TEX_FALLBACK_DIR, style, channel]
	return _load_texture(fallback)


static func _load_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.new()
		if img.load(abs_path) == OK:
			return ImageTexture.create_from_image(img)
	return null

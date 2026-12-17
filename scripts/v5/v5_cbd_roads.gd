class_name V5CBDRoads
extends Node3D
## =============================================================================
## No Way Home (V5) — Wave-8 Real Harare CBD Tarmac, Kerb, Gutter & Alleyways
## -----------------------------------------------------------------------------
## Strict non-clipping vertical stack (ZERO raised sidewalk slabs over roads,
## ZERO physics colliders, ZERO midpoint deduplication gaps, ZERO void floats):
##   - V5CBDUrbanGround at Y = 0.000m is the continuous concrete sidewalk base.
##   - Connected CBD sanitary alleyways / service lanes (4.5m): Y = 0.040m
##   - Weathered grey-charcoal PBR aggregate tarmac roads:      Y = 0.045m
##   - Concrete kerbside drainage gutters (0.35m wide):         Y = 0.048m
##   - Intersection asphalt junction pads:                      Y = 0.054m
##   - Slightly weathered white & double-yellow markings:       Y = 0.070m
##   - Beveled 0.15m concrete kerbstones + alternating black-and-white painted
##     Harare CBD corner kerbs within 10m of every intersection (trimmed clear
##     of junction pads and intersecting roads/alleyway openings).
##   - Every road segment is Liang-Barsky clipped to [-1280, 1280] so zero roads
##     float over the world edge; smooth bend caps emitted at bends; CW +Y
##     winding order preserved intact (min_normal_y == 1.0).
##   - Truly isolated 0-connection floating driveway islands are filtered out
##     while preserving real connected CBD sanitary alleyways / service lanes.
## =============================================================================

const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0

const DEFAULT_CBD_JSON_PATH: String = "res://data/osm/cbd_core.json"

## World clip bounds (strictly inside the 2600m x 2600m ground plane).
const CLIP_MIN_XZ: float = -1280.0
const CLIP_MAX_XZ: float = 1280.0

## Strict vertical stack (meters) — depth-buffer safe clearance above Y = 0.000m.
const Y_ALLEY: float = 0.040
const Y_ASPHALT: float = 0.045
const Y_GUTTER: float = 0.048
const Y_JUNCTION_PAD: float = 0.054
const Y_MARKING: float = 0.070
const Y_MARKINGS: float = Y_MARKING
const Y_KERB_BOTTOM: float = 0.000
const Y_KERB_BEVEL: float = 0.115
const Y_KERB_TOP: float = 0.150
const Y_CURB_TOP: float = Y_KERB_TOP

## Kerb, gutter, alleyway, and UV calibration constants.
const ASPHALT_UV_TILE_M: float = 3.8
const ALLEY_UV_TILE_M: float = 3.4
const ALLEY_WIDTH_M: float = 4.5
const GUTTER_WIDTH_M: float = 0.35
const KERB_WIDTH_M: float = 0.24
const KERB_BEVEL_M: float = 0.04
const KERB_JUNCTION_CLEAR_M: float = 0.8
const KERB_CORNER_PAINT_DIST_M: float = 10.0
const KERB_CORNER_STRIPE_LEN_M: float = 1.25
const KERB_INTERSECTION_TRIM_M: float = 14.0
const BEND_CAP_DOT_THRESHOLD: float = 0.999

## Disconnected island filter thresholds.
const MIN_STUB_LEN_M: float = 35.0
const TINY_SERVICE_SLIVER_LEN_M: float = 15.0
const STUB_CONNECT_DIST_M: float = 2.5

const SEGMENT_SUBDIV_CBD_M: float = 10.0
const INTERSECTION_MERGE_DIST_M: float = 16.0
const DASH_LEN_M: float = 3.0
const GAP_LEN_M: float = 4.5
const LANE_WIDTH_M: float = 3.25

## CC0 1K PBR texture paths (Poly Haven weathered Harare tarmac + concrete kerb stone).
const TEX_ASPHALT_ALBEDO: String = "res://assets/textures/pbr/asphalt_harare/albedo.jpg"
const TEX_ASPHALT_NORMAL: String = "res://assets/textures/pbr/asphalt_harare/normal.jpg"
const TEX_ASPHALT_ROUGH: String = "res://assets/textures/pbr/asphalt_harare/roughness.jpg"

const TEX_KERB_ALBEDO: String = "res://assets/textures/pbr/kerb_stone/albedo.jpg"
const TEX_KERB_NORMAL: String = "res://assets/textures/pbr/kerb_stone/normal.jpg"
const TEX_KERB_ROUGH: String = "res://assets/textures/pbr/kerb_stone/roughness.jpg"

const CBD_CORE_STREET_TOKENS: Array[String] = [
	"samora machel",
	"julius nyerere",
	"jason moyo",
	"nelson mandela",
	"robert mugabe",
	"first street",
	"second street",
	"sam nujoma",
	"third street",
	"fourth street",
	"muzenda",
	"leopold takawira",
	"kwame nkrumah",
	"george silundika",
	"kenneth kaunda",
	"patrice lumumba",
	"agostinho neto",
	"ahmed ben bella",
]

const MEDIAN_BOULEVARD_TOKENS: Array[String] = [
	"samora machel",
	"julius nyerere",
]

const ROAD_WIDTH_BY_KIND: Dictionary = {
	"motorway": 14.0,
	"trunk": 13.0,
	"trunk_link": 9.0,
	"primary": 11.6,
	"secondary": 9.8,
	"tertiary": 8.6,
	"residential": 7.2,
	"unclassified": 6.8,
	"living_street": 5.8,
	"service": ALLEY_WIDTH_M,
	"alley": ALLEY_WIDTH_M,
}

const MARKED_KINDS: Dictionary = {
	"motorway": true,
	"trunk": true,
	"primary": true,
	"secondary": true,
	"tertiary": true,
	"residential": true,
}

static var _cached_asphalt_mat: StandardMaterial3D = null
static var _cached_alley_mat: StandardMaterial3D = null
static var _cached_gutter_mat: StandardMaterial3D = null
static var _cached_marking_white_mat: StandardMaterial3D = null
static var _cached_marking_yellow_mat: StandardMaterial3D = null
static var _cached_curb_mat: StandardMaterial3D = null
static var _cached_curb_black_mat: StandardMaterial3D = null
static var _cached_curb_white_mat: StandardMaterial3D = null
static var _tex_cache: Dictionary = {}

var _ground_height_fn: Callable = Callable()
var _road_count: int = 0
var _alley_count: int = 0
var _segment_count: int = 0
var _intersection_count: int = 0
var _bend_cap_count: int = 0
var _filtered_stub_count: int = 0
var _gutter_segment_count: int = 0
var _corner_kerb_segment_count: int = 0


static func m_per_deg_lon() -> float:
	return 111320.0 * cos(deg_to_rad(ORIGIN_LAT))


static func latlon_to_world_xz(lat: float, lon: float) -> Vector2:
	return Vector2(
		(lon - ORIGIN_LON) * m_per_deg_lon(),
		-(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	)


static func _is_alley_kind(kind: String) -> bool:
	return kind == "service" or kind == "alley"


func setup(
	ground_height_fn: Callable = Callable(),
	json_path: String = DEFAULT_CBD_JSON_PATH,
	_build_colliders: bool = false
) -> Dictionary:
	_ground_height_fn = ground_height_fn
	return build_from_osm_json(json_path, ground_height_fn, false)


func build_from_osm_json(
	json_path: String = DEFAULT_CBD_JSON_PATH,
	ground_height_fn: Callable = Callable(),
	_build_colliders: bool = false
) -> Dictionary:
	_ground_height_fn = ground_height_fn
	var roads_data: Array = []
	if not json_path.is_empty() and FileAccess.file_exists(json_path):
		var txt: String = FileAccess.get_file_as_string(json_path)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			var raw_roads: Variant = (parsed as Dictionary).get("roads", [])
			if raw_roads is Array:
				roads_data = raw_roads as Array
	return build_cbd_network(roads_data, ground_height_fn, false)


func build_cbd_network(
	roads_data: Array,
	ground_height_fn: Callable = Callable(),
	_build_colliders: bool = false
) -> Dictionary:
	_ground_height_fn = ground_height_fn
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

	_road_count = 0
	_alley_count = 0
	_segment_count = 0
	_intersection_count = 0
	_bend_cap_count = 0
	_filtered_stub_count = 0
	_gutter_segment_count = 0
	_corner_kerb_segment_count = 0

	if roads_data.is_empty():
		return {
			"road_count": 0,
			"alley_count": 0,
			"segment_count": 0,
			"intersection_count": 0,
			"bend_cap_count": 0,
			"filtered_stub_count": 0,
			"gutter_segment_count": 0,
			"corner_kerb_segment_count": 0,
			"colliders": 0,
		}

	var st_asphalt := SurfaceTool.new()
	st_asphalt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_asphalt: bool = false

	var st_alley := SurfaceTool.new()
	st_alley.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_alley: bool = false

	var st_gutter := SurfaceTool.new()
	st_gutter.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_gutter: bool = false

	var st_junctions := SurfaceTool.new()
	st_junctions.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_junctions: bool = false

	var st_white := SurfaceTool.new()
	st_white.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_white: bool = false

	var st_yellow := SurfaceTool.new()
	st_yellow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_yellow: bool = false

	var st_kerb := SurfaceTool.new()
	st_kerb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_kerb: bool = false

	var st_kerb_black := SurfaceTool.new()
	st_kerb_black.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_kerb_black: bool = false

	var st_kerb_white := SurfaceTool.new()
	st_kerb_white.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_kerb_white: bool = false

	# 1. Parse and Liang-Barsky clip all vehicular road & alleyway polylines into [-1280, 1280]^2.
	var raw_parsed_roads: Array[Dictionary] = []

	for road_var: Variant in roads_data:
		if not (road_var is Dictionary):
			continue
		var road: Dictionary = road_var as Dictionary
		var kind: String = str(road.get("kind", "residential")).to_lower()
		if not ROAD_WIDTH_BY_KIND.has(kind):
			continue
		var raw_pts: Variant = road.get("pts", [])
		if not (raw_pts is Array) or (raw_pts as Array).size() < 2:
			continue

		var road_name: String = str(road.get("name", ""))
		var lanes: int = _parse_lanes(road.get("lanes", 2), kind)
		var width: float = _compute_road_width(kind, lanes, road_name)
		var is_boulevard: bool = _matches_any_token(road_name, MEDIAN_BOULEVARD_TOKENS)
		var is_cbd_core: bool = _matches_any_token(road_name, CBD_CORE_STREET_TOKENS)
		var is_alley: bool = _is_alley_kind(kind)

		var world_pts := PackedVector2Array()
		for pt_var: Variant in (raw_pts as Array):
			if pt_var is Array and (pt_var as Array).size() >= 2:
				var pt_arr: Array = pt_var as Array
				var p2: Vector2 = latlon_to_world_xz(float(pt_arr[0]), float(pt_arr[1]))
				if world_pts.is_empty() or world_pts[world_pts.size() - 1].distance_squared_to(p2) > 0.25:
					world_pts.append(p2)
		if world_pts.size() < 2:
			continue

		# Clip polyline into one or more continuous clipped chains strictly inside [-1280, 1280]^2.
		var clipped_chains: Array[PackedVector2Array] = _clip_polyline_liang_barsky(
			world_pts, CLIP_MIN_XZ, CLIP_MAX_XZ, CLIP_MIN_XZ, CLIP_MAX_XZ
		)
		for chain: PackedVector2Array in clipped_chains:
			if chain.size() < 2:
				continue
			var total_len: float = _polyline_length(chain)
			if total_len < 0.25:
				continue
			var road_id: int = raw_parsed_roads.size()
			raw_parsed_roads.append({
				"id": road_id,
				"name": road_name,
				"kind": kind,
				"lanes": lanes,
				"width": width,
				"half_w": width * 0.5,
				"is_boulevard": is_boulevard,
				"is_cbd_core": is_cbd_core,
				"is_alley": is_alley,
				"pts": chain,
				"total_len": total_len,
			})

	# 1b. Filter out truly isolated 0-connection floating driveway islands while
	#     preserving real connected CBD sanitary alleyways / service lanes.
	var parsed_roads: Array[Dictionary] = _filter_disconnected_stubs(raw_parsed_roads)
	_filtered_stub_count = raw_parsed_roads.size() - parsed_roads.size()

	var all_segments: Array[Dictionary] = []
	for new_idx: int in range(parsed_roads.size()):
		var entry: Dictionary = parsed_roads[new_idx]
		entry["id"] = new_idx
		var chain: PackedVector2Array = entry["pts"] as PackedVector2Array
		var road_name: String = str(entry["name"])
		var kind: String = str(entry["kind"])
		var lanes: int = int(entry["lanes"])
		var width: float = float(entry["width"])
		var half_w: float = float(entry["half_w"])
		var is_boulevard: bool = bool(entry["is_boulevard"])
		var is_alley: bool = bool(entry["is_alley"])

		for i: int in range(chain.size() - 1):
			var a2: Vector2 = chain[i]
			var b2: Vector2 = chain[i + 1]
			var d2: Vector2 = b2 - a2
			var l2: float = d2.length()
			if l2 < 0.25:
				continue
			all_segments.append({
				"road_id": new_idx,
				"name": road_name,
				"kind": kind,
				"lanes": lanes,
				"width": width,
				"half_w": half_w,
				"is_boulevard": is_boulevard,
				"is_alley": is_alley,
				"a": a2,
				"b": b2,
				"ab": d2,
				"len": l2,
				"len_sq": maxf(l2 * l2, 0.0001),
				"dir": d2 / l2,
			})

	# 2. Detect street-to-street intersections for junction pads, crosswalks,
	#    and black-and-white Harare CBD corner kerbs (within 10m of junctions).
	var intersections: Array[Dictionary] = _detect_intersections(all_segments)
	_intersection_count = intersections.size()

	# Spatial hash of all road + alleyway segments for kerb-cut & tarmac checks.
	var seg_hash: Dictionary = _build_segment_spatial_hash(all_segments, 28.0)

	# 3. Emit continuous weathered Harare tarmac quads (Y = 0.045m), narrower
	#    connected sanitary alleyways (4.5m at Y = 0.040m), concrete drainage
	#    gutters (0.35m at Y = 0.048m), beveled 0.15m kerbstones with alternating
	#    black-and-white corner kerbs within 10m of junctions, and slightly
	#    weathered road paint markings (Y = 0.070m).
	for entry: Dictionary in parsed_roads:
		var road_id: int = int(entry["id"])
		var kind: String = str(entry["kind"])
		var lanes: int = int(entry["lanes"])
		var width: float = float(entry["width"])
		var half_w: float = float(entry["half_w"])
		var is_boulevard: bool = bool(entry["is_boulevard"])
		var is_cbd_core: bool = bool(entry["is_cbd_core"])
		var is_alley: bool = bool(entry["is_alley"])
		var has_markings: bool = (not is_alley) and (MARKED_KINDS.has(kind) or is_cbd_core)
		var has_kerbs: bool = not is_alley
		var pts: PackedVector2Array = entry["pts"] as PackedVector2Array

		var target_st: SurfaceTool = st_alley if is_alley else st_asphalt
		var surface_y: float = Y_ALLEY if is_alley else Y_ASPHALT
		var uv_tile_m: float = ALLEY_UV_TILE_M if is_alley else ASPHALT_UV_TILE_M

		var accum_dist: float = 0.0
		var road_emitted: bool = false

		for i: int in range(pts.size() - 1):
			var a2: Vector2 = pts[i]
			var b2: Vector2 = pts[i + 1]
			var seg_vec: Vector2 = b2 - a2
			var seg_len: float = seg_vec.length()
			if seg_len < 0.2:
				continue

			var fwd: Vector2 = seg_vec / seg_len
			var right := Vector2(-fwd.y, fwd.x)

			var a_l2: Vector2 = a2 - right * half_w
			var a_r2: Vector2 = a2 + right * half_w
			var b_l2: Vector2 = b2 - right * half_w
			var b_r2: Vector2 = b2 + right * half_w

			var v0: float = accum_dist / uv_tile_m
			var v1: float = (accum_dist + seg_len) / uv_tile_m
			var u_span: float = width / uv_tile_m

			_add_flat_quad_y(
				target_st,
				a_l2, a_r2, b_r2, b_l2,
				surface_y,
				Vector2(0.0, v0), Vector2(u_span, v0), Vector2(u_span, v1), Vector2(0.0, v1)
			)
			if is_alley:
				has_alley = true
			else:
				has_asphalt = true
			road_emitted = true
			_segment_count += 1

			# Smooth bend cap at polyline bends.
			if i > 0:
				var prev_vec: Vector2 = pts[i] - pts[i - 1]
				if prev_vec.length_squared() > 0.04:
					var prev_fwd: Vector2 = prev_vec.normalized()
					if prev_fwd.dot(fwd) < BEND_CAP_DOT_THRESHOLD:
						_emit_bend_cap(target_st, a2, prev_fwd, fwd, half_w, surface_y, uv_tile_m)
						_bend_cap_count += 1

			if not has_markings and not has_kerbs:
				accum_dist += seg_len
				continue

			# Subdivide long segments for clean lane dashes, gutters & corner kerb stripes.
			var sub_steps: int = maxi(1, int(ceil(seg_len / SEGMENT_SUBDIV_CBD_M)))
			var sub_dist: float = accum_dist
			for s: int in range(sub_steps):
				var t0: float = float(s) / float(sub_steps)
				var t1: float = float(s + 1) / float(sub_steps)
				var p0: Vector2 = a2.lerp(b2, t0)
				var p1: Vector2 = a2.lerp(b2, t1)
				var sub_len: float = p0.distance_to(p1)
				if sub_len < 0.15:
					continue
				var sub_mid: Vector2 = (p0 + p1) * 0.5

				# Thermoplastic lane markings strictly on asphalt (trimmed clear of intersection centers & clip edges).
				var inside_clip: bool = (
					p0.x > CLIP_MIN_XZ + 1.0 and p0.x < CLIP_MAX_XZ - 1.0
					and p0.y > CLIP_MIN_XZ + 1.0 and p0.y < CLIP_MAX_XZ - 1.0
					and p1.x > CLIP_MIN_XZ + 1.0 and p1.x < CLIP_MAX_XZ - 1.0
					and p1.y > CLIP_MIN_XZ + 1.0 and p1.y < CLIP_MAX_XZ - 1.0
				)
				if has_markings and inside_clip and not _is_near_any_intersection(sub_mid, intersections, half_w + 3.5):
					var cycle: float = DASH_LEN_M + GAP_LEN_M
					var phase: float = fmod(sub_dist, cycle)
					if is_boulevard:
						var num_dividers: int = maxi(1, lanes - 1)
						if phase < DASH_LEN_M:
							var end_t: float = minf(1.0, (DASH_LEN_M - phase) / maxf(sub_len, 0.01))
							var p_dash: Vector2 = p0.lerp(p1, end_t)
							for d_idx: int in range(num_dividers):
								var frac: float = float(d_idx + 1) / float(num_dividers + 1)
								var off: float = lerpf(-half_w + 0.5, half_w - 0.5, frac)
								_emit_flat_stripe(st_white, p0, p_dash, right, off - 0.075, off + 0.075, Y_MARKING)
							has_white = true
					elif lanes >= 4 or width >= 11.2:
						# Double yellow centerline
						_emit_flat_stripe(st_yellow, p0, p1, right, -0.22, -0.08, Y_MARKING)
						_emit_flat_stripe(st_yellow, p0, p1, right, 0.08, 0.22, Y_MARKING)
						has_yellow = true
						if phase < DASH_LEN_M and half_w >= 5.2:
							var end_t2: float = minf(1.0, (DASH_LEN_M - phase) / maxf(sub_len, 0.01))
							var p_dash2: Vector2 = p0.lerp(p1, end_t2)
							var l_off: float = half_w * 0.5
							_emit_flat_stripe(st_white, p0, p_dash2, right, -l_off - 0.07, -l_off + 0.07, Y_MARKING)
							_emit_flat_stripe(st_white, p0, p_dash2, right, l_off - 0.07, l_off + 0.07, Y_MARKING)
							has_white = true
					else:
						# Two-lane road: dashed white centerline
						if phase < DASH_LEN_M:
							var end_t3: float = minf(1.0, (DASH_LEN_M - phase) / maxf(sub_len, 0.01))
							var p_dash3: Vector2 = p0.lerp(p1, end_t3)
							_emit_flat_stripe(st_white, p0, p_dash3, right, -0.075, 0.075, Y_MARKING)
							has_white = true

				# Beveled 0.15m concrete kerbstones + 0.35m concrete drainage gutters +
				# alternating black-and-white Harare CBD corner kerbs within 10m of junctions.
				if has_kerbs:
					var d_edge_0: float = _min_dist_to_junction_edge(p0, intersections)
					var d_edge_1: float = _min_dist_to_junction_edge(p1, intersections)
					var d_edge_m: float = _min_dist_to_junction_edge(sub_mid, intersections)
					var min_edge: float = minf(d_edge_m, minf(d_edge_0, d_edge_1))

					var near_junction_zone: bool = min_edge <= (KERB_CORNER_PAINT_DIST_M + sub_len * 0.5)
					var kerb_steps: int = 1
					if near_junction_zone:
						kerb_steps = maxi(1, int(ceil(sub_len / KERB_CORNER_STRIPE_LEN_M)))

					for k: int in range(kerb_steps):
						var kt0: float = float(k) / float(kerb_steps)
						var kt1: float = float(k + 1) / float(kerb_steps)
						var kp0: Vector2 = p0.lerp(p1, kt0)
						var kp1: Vector2 = p0.lerp(p1, kt1)
						var klen: float = kp0.distance_to(kp1)
						if klen < 0.12:
							continue
						var kmid: Vector2 = (kp0 + kp1) * 0.5
						var kdist0: float = sub_dist + sub_len * kt0
						var kdist1: float = sub_dist + sub_len * kt1
						var kv0: float = kdist0 / 3.2
						var kv1: float = kdist1 / 3.2

						var km_edge: float = _min_dist_to_junction_edge(kmid, intersections)
						if (
							km_edge < KERB_JUNCTION_CLEAR_M
							or _min_dist_to_junction_edge(kp0, intersections) < KERB_JUNCTION_CLEAR_M * 0.5
							or _min_dist_to_junction_edge(kp1, intersections) < KERB_JUNCTION_CLEAR_M * 0.5
						):
							continue

						var is_corner_painted: bool = km_edge <= KERB_CORNER_PAINT_DIST_M
						var stripe_idx: int = int(floor((kdist0 + klen * 0.5) / KERB_CORNER_STRIPE_LEN_M))
						var paint_black: bool = (stripe_idx % 2) == 0

						for side: float in [-1.0, 1.0]:
							var kerb_probe_a: Vector2 = kp0 + right * (side * (half_w + KERB_WIDTH_M * 0.5))
							var kerb_probe_b: Vector2 = kp1 + right * (side * (half_w + KERB_WIDTH_M * 0.5))
							var kerb_probe_m: Vector2 = kmid + right * (side * (half_w + KERB_WIDTH_M * 0.5))
							if (
								not _point_on_other_road(kerb_probe_a, road_id, all_segments, seg_hash, 0.45)
								and not _point_on_other_road(kerb_probe_b, road_id, all_segments, seg_hash, 0.45)
								and not _point_on_other_road(kerb_probe_m, road_id, all_segments, seg_hash, 0.45)
							):
								if is_corner_painted:
									if paint_black:
										_emit_outer_kerb(st_kerb_black, kp0, kp1, right, half_w, side, kv0, kv1)
										has_kerb_black = true
									else:
										_emit_outer_kerb(st_kerb_white, kp0, kp1, right, half_w, side, kv0, kv1)
										has_kerb_white = true
									_corner_kerb_segment_count += 1
								else:
									_emit_outer_kerb(st_kerb, kp0, kp1, right, half_w, side, kv0, kv1)
									has_kerb = true

								# Emit 0.35m concrete drainage gutter strip at Y = 0.048m along kerb edge.
								_emit_gutter_strip(st_gutter, kp0, kp1, right, half_w, side, kv0, kv1)
								has_gutter = true
								_gutter_segment_count += 1

				sub_dist += sub_len

			accum_dist += seg_len

		if road_emitted:
			if is_alley:
				_alley_count += 1
			else:
				_road_count += 1

	# 4. Emit intersection asphalt junction pads at Y = 0.054m and zebra crosswalks/stop bars at Y = 0.070m.
	for idata: Dictionary in intersections:
		var center2: Vector2 = idata["pos"] as Vector2
		var pad_r: float = float(idata["pad_radius"])
		_emit_junction_pad(st_junctions, center2, pad_r, Y_JUNCTION_PAD)
		has_junctions = true

		var arms: Array = idata["arms"] as Array
		if arms.size() >= 3:
			if _emit_intersection_markings(st_white, center2, arms, pad_r, all_segments, seg_hash, intersections):
				has_white = true

	# 5. Commit batched SurfaceTool meshes (ZERO StaticBody3D / CollisionShape3D!).
	if has_asphalt:
		st_asphalt.generate_normals()
		st_asphalt.generate_tangents()
		var mi_asphalt := MeshInstance3D.new()
		mi_asphalt.name = "CBDAsphaltMesh"
		mi_asphalt.mesh = st_asphalt.commit()
		mi_asphalt.material_override = get_asphalt_material()
		mi_asphalt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_asphalt)

	if has_alley:
		st_alley.generate_normals()
		st_alley.generate_tangents()
		var mi_alley := MeshInstance3D.new()
		mi_alley.name = "CBDAlleywaysMesh"
		mi_alley.mesh = st_alley.commit()
		mi_alley.material_override = get_alley_material()
		mi_alley.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_alley)

	if has_gutter:
		st_gutter.generate_normals()
		st_gutter.generate_tangents()
		var mi_gutter := MeshInstance3D.new()
		mi_gutter.name = "CBDConcreteGutters"
		mi_gutter.mesh = st_gutter.commit()
		mi_gutter.material_override = get_gutter_material()
		mi_gutter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_gutter)

	if has_junctions:
		st_junctions.generate_normals()
		st_junctions.generate_tangents()
		var mi_junc := MeshInstance3D.new()
		mi_junc.name = "CBDIntersectionJunctionPads"
		mi_junc.mesh = st_junctions.commit()
		mi_junc.material_override = get_asphalt_material()
		mi_junc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_junc)

	if has_white:
		st_white.generate_normals()
		var mi_white := MeshInstance3D.new()
		mi_white.name = "CBDWhiteMarkings"
		mi_white.mesh = st_white.commit()
		mi_white.material_override = get_white_marking_material()
		mi_white.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_white)

	if has_yellow:
		st_yellow.generate_normals()
		var mi_yellow := MeshInstance3D.new()
		mi_yellow.name = "CBDYellowMarkings"
		mi_yellow.mesh = st_yellow.commit()
		mi_yellow.material_override = get_yellow_marking_material()
		mi_yellow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_yellow)

	if has_kerb:
		st_kerb.generate_normals()
		st_kerb.generate_tangents()
		var mi_kerb := MeshInstance3D.new()
		mi_kerb.name = "CBDOuterKerbs"
		mi_kerb.mesh = st_kerb.commit()
		mi_kerb.material_override = get_curb_material()
		mi_kerb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_kerb)

	if has_kerb_black:
		st_kerb_black.generate_normals()
		st_kerb_black.generate_tangents()
		var mi_kb := MeshInstance3D.new()
		mi_kb.name = "CBDCornerKerbsBlack"
		mi_kb.mesh = st_kerb_black.commit()
		mi_kb.material_override = get_kerb_black_material()
		mi_kb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_kb)

	if has_kerb_white:
		st_kerb_white.generate_normals()
		st_kerb_white.generate_tangents()
		var mi_kw := MeshInstance3D.new()
		mi_kw.name = "CBDCornerKerbsWhite"
		mi_kw.mesh = st_kerb_white.commit()
		mi_kw.material_override = get_kerb_white_material()
		mi_kw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_kw)

	return {
		"road_count": _road_count,
		"alley_count": _alley_count,
		"segment_count": _segment_count,
		"intersection_count": _intersection_count,
		"bend_cap_count": _bend_cap_count,
		"filtered_stub_count": _filtered_stub_count,
		"gutter_segment_count": _gutter_segment_count,
		"corner_kerb_segment_count": _corner_kerb_segment_count,
		"colliders": 0,
	}


# ---------------------------------------------------------------------------
# Isolated 0-Connection Floating Driveway Island Filtering
# ---------------------------------------------------------------------------

static func _polyline_length(pts: PackedVector2Array) -> float:
	var total: float = 0.0
	for i: int in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	return total


static func _filter_disconnected_stubs(raw_roads: Array[Dictionary]) -> Array[Dictionary]:
	# Build a lightweight segment list + spatial hash across all raw clipped roads
	# so endpoint connectivity tests run in O(1) average time.
	var probe_segs: Array[Dictionary] = []
	for entry: Dictionary in raw_roads:
		var rid: int = int(entry["id"])
		var pts: PackedVector2Array = entry["pts"] as PackedVector2Array
		var hw: float = float(entry["half_w"])
		for i: int in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var ab: Vector2 = b - a
			var lsq: float = ab.length_squared()
			if lsq < 0.04:
				continue
			probe_segs.append({
				"road_id": rid,
				"a": a,
				"b": b,
				"ab": ab,
				"len_sq": lsq,
				"half_w": hw,
			})

	var cell_m: float = 36.0
	var seg_hash: Dictionary = _build_segment_spatial_hash(probe_segs, cell_m)
	var connect_sq: float = STUB_CONNECT_DIST_M * STUB_CONNECT_DIST_M

	var kept: Array[Dictionary] = []
	for entry: Dictionary in raw_roads:
		var rid: int = int(entry["id"])
		var pts: PackedVector2Array = entry["pts"] as PackedVector2Array

		var start_connected: bool = _endpoint_connects_to_other_road(
			pts[0], rid, probe_segs, seg_hash, cell_m, connect_sq
		)
		var end_connected: bool = _endpoint_connects_to_other_road(
			pts[pts.size() - 1], rid, probe_segs, seg_hash, cell_m, connect_sq
		)
		var conn_count: int = (1 if start_connected else 0) + (1 if end_connected else 0)

		# Keep every connected street AND every connected CBD sanitary alleyway / service lane!
		if conn_count >= 1:
			kept.append(entry)
			continue

		# Drop truly isolated 0-connection floating driveway islands (e.g. detached
		# Dominican Convent parking/driveway patches) unless an interior segment
		# genuinely intersects the connected road network.
		if not _polyline_intersects_other_road(pts, rid, probe_segs, seg_hash, cell_m):
			continue

		kept.append(entry)

	return kept


static func _polyline_intersects_other_road(
	pts: PackedVector2Array,
	self_road_id: int,
	probe_segs: Array[Dictionary],
	seg_hash: Dictionary,
	cell_m: float
) -> bool:
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var min_cx: int = int(floor((minf(a.x, b.x) - 4.0) / cell_m))
		var max_cx: int = int(floor((maxf(a.x, b.x) + 4.0) / cell_m))
		var min_cz: int = int(floor((minf(a.y, b.y) - 4.0) / cell_m))
		var max_cz: int = int(floor((maxf(a.y, b.y) + 4.0) / cell_m))
		for cx: int in range(min_cx, max_cx + 1):
			for cz: int in range(min_cz, max_cz + 1):
				var key := Vector2i(cx, cz)
				if not seg_hash.has(key):
					continue
				var bucket: PackedInt32Array = seg_hash[key] as PackedInt32Array
				for seg_idx: int in bucket:
					var seg: Dictionary = probe_segs[seg_idx]
					if int(seg["road_id"]) == self_road_id:
						continue
					var oa: Vector2 = seg["a"] as Vector2
					var ob: Vector2 = seg["b"] as Vector2
					var hit: Variant = Geometry2D.segment_intersects_segment(a, b, oa, ob)
					if hit is Vector2:
						return true
	return false


static func _endpoint_connects_to_other_road(
	p: Vector2,
	self_road_id: int,
	probe_segs: Array[Dictionary],
	seg_hash: Dictionary,
	cell_m: float,
	connect_sq: float
) -> bool:
	var cx: int = int(floor(p.x / cell_m))
	var cz: int = int(floor(p.y / cell_m))
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			var key := Vector2i(cx + dx, cz + dz)
			if not seg_hash.has(key):
				continue
			var bucket: PackedInt32Array = seg_hash[key] as PackedInt32Array
			for seg_idx: int in bucket:
				var seg: Dictionary = probe_segs[seg_idx]
				if int(seg["road_id"]) == self_road_id:
					continue
				var proj: Vector2 = _closest_point_on_seg(
					p, seg["a"] as Vector2, seg["ab"] as Vector2, float(seg["len_sq"])
				)
				if p.distance_squared_to(proj) <= connect_sq:
					return true
	return false


# ---------------------------------------------------------------------------
# Liang-Barsky 2D Segment & Polyline Clipping to [-1280, 1280]^2
# ---------------------------------------------------------------------------

static func _clip_segment_liang_barsky(
	a: Vector2,
	b: Vector2,
	min_x: float,
	max_x: float,
	min_z: float,
	max_z: float
) -> Dictionary:
	var dx: float = b.x - a.x
	var dz: float = b.y - a.y
	var t0: float = 0.0
	var t1: float = 1.0

	var p_arr: Array[float] = [-dx, dx, -dz, dz]
	var q_arr: Array[float] = [a.x - min_x, max_x - a.x, a.y - min_z, max_z - a.y]

	for i: int in range(4):
		var p: float = p_arr[i]
		var q: float = q_arr[i]
		if absf(p) < 1e-8:
			if q < 0.0:
				return {"ok": false}
		else:
			var r: float = q / p
			if p < 0.0:
				if r > t1:
					return {"ok": false}
				if r > t0:
					t0 = r
			else:
				if r < t0:
					return {"ok": false}
				if r < t1:
					t1 = r

	if t1 <= t0 + 1e-6:
		return {"ok": false}
	return {
		"ok": true,
		"a": Vector2(a.x + t0 * dx, a.y + t0 * dz),
		"b": Vector2(a.x + t1 * dx, a.y + t1 * dz),
	}


static func _clip_polyline_liang_barsky(
	pts: PackedVector2Array,
	min_x: float,
	max_x: float,
	min_z: float,
	max_z: float
) -> Array[PackedVector2Array]:
	var chains: Array[PackedVector2Array] = []
	var cur := PackedVector2Array()
	for i: int in range(pts.size() - 1):
		var res: Dictionary = _clip_segment_liang_barsky(pts[i], pts[i + 1], min_x, max_x, min_z, max_z)
		if not bool(res.get("ok", false)):
			if cur.size() >= 2:
				chains.append(cur)
			cur = PackedVector2Array()
			continue
		var ca: Vector2 = res["a"] as Vector2
		var cb: Vector2 = res["b"] as Vector2
		if cur.is_empty():
			cur.append(ca)
			cur.append(cb)
		elif cur[cur.size() - 1].distance_squared_to(ca) <= 0.04:
			if cur[cur.size() - 1].distance_squared_to(cb) > 0.04:
				cur.append(cb)
		else:
			if cur.size() >= 2:
				chains.append(cur)
			cur = PackedVector2Array([ca, cb])
	if cur.size() >= 2:
		chains.append(cur)
	return chains


# ---------------------------------------------------------------------------
# Intersection Detection & Spatial Hash
# ---------------------------------------------------------------------------

func _detect_intersections(all_segments: Array[Dictionary]) -> Array[Dictionary]:
	var raw_hits: Array[Dictionary] = []

	# Spatial grid for fast segment-segment intersection testing (main vehicular roads only).
	var cell_m: float = 40.0
	var grid: Dictionary = _build_segment_spatial_hash(all_segments, cell_m)
	var tested_pairs: Dictionary = {}

	for key_var: Variant in grid.keys():
		var bucket: PackedInt32Array = grid[key_var] as PackedInt32Array
		var n: int = bucket.size()
		for bi: int in range(n):
			var i: int = bucket[bi]
			var sa: Dictionary = all_segments[i]
			if bool(sa.get("is_alley", false)):
				continue
			var rid_a: int = int(sa["road_id"])
			var a1: Vector2 = sa["a"] as Vector2
			var a2: Vector2 = sa["b"] as Vector2
			var dir_a: Vector2 = sa["dir"] as Vector2
			var hw_a: float = float(sa["half_w"])

			for bj: int in range(bi + 1, n):
				var j: int = bucket[bj]
				var sb: Dictionary = all_segments[j]
				if bool(sb.get("is_alley", false)):
					continue
				var rid_b: int = int(sb["road_id"])
				if rid_a == rid_b:
					continue
				var lo: int = mini(i, j)
				var hi: int = maxi(i, j)
				var pkey: int = (lo << 20) | hi
				if tested_pairs.has(pkey):
					continue
				tested_pairs[pkey] = true

				var dir_b: Vector2 = sb["dir"] as Vector2
				# Ignore nearly parallel overlapping segments
				if absf(dir_a.dot(dir_b)) > 0.94:
					continue

				var b1: Vector2 = sb["a"] as Vector2
				var b2: Vector2 = sb["b"] as Vector2
				var hit: Variant = Geometry2D.segment_intersects_segment(a1, a2, b1, b2)
				var hit_pos: Vector2 = Vector2.ZERO
				var found: bool = false
				if hit is Vector2:
					hit_pos = hit as Vector2
					found = true
				else:
					# Check T-junction endpoint proximity (within 1.5m)
					for ep: Vector2 in [a1, a2]:
						var proj: Vector2 = _closest_point_on_seg(ep, b1, sb["ab"] as Vector2, float(sb["len_sq"]))
						if ep.distance_squared_to(proj) <= 2.25:
							hit_pos = proj
							found = true
							break

				if not found:
					continue

				raw_hits.append({
					"pos": hit_pos,
					"max_hw": maxf(hw_a, float(sb["half_w"])),
					"seg_a": sa,
					"seg_b": sb,
				})

	# Cluster nearby hits within INTERSECTION_MERGE_DIST_M into canonical intersections.
	var merged: Array[Dictionary] = []
	var merge_sq: float = INTERSECTION_MERGE_DIST_M * INTERSECTION_MERGE_DIST_M
	for h: Dictionary in raw_hits:
		var hp: Vector2 = h["pos"] as Vector2
		var m_idx: int = -1
		for idx: int in range(merged.size()):
			if (merged[idx]["pos"] as Vector2).distance_squared_to(hp) <= merge_sq:
				m_idx = idx
				break
		if m_idx == -1:
			merged.append({
				"pos": hp,
				"sum_pos": hp,
				"count": 1,
				"max_hw": float(h["max_hw"]),
				"arms": [],
			})
			m_idx = merged.size() - 1
		else:
			var cur: Dictionary = merged[m_idx]
			var cnt: int = int(cur["count"]) + 1
			var sp: Vector2 = (cur["sum_pos"] as Vector2) + hp
			cur["count"] = cnt
			cur["sum_pos"] = sp
			cur["pos"] = sp / float(cnt)
			cur["max_hw"] = maxf(float(cur["max_hw"]), float(h["max_hw"]))

		var target: Dictionary = merged[m_idx]
		var arms: Array = target["arms"] as Array
		for s_dict: Dictionary in [h["seg_a"] as Dictionary, h["seg_b"] as Dictionary]:
			var s_dir: Vector2 = s_dict["dir"] as Vector2
			var s_w: float = float(s_dict["width"])
			var s_lanes: int = int(s_dict["lanes"])
			var s_kind: String = str(s_dict["kind"])
			if MARKED_KINDS.has(s_kind):
				var sa_pt: Vector2 = s_dict["a"] as Vector2
				var sb_pt: Vector2 = s_dict["b"] as Vector2
				if (sb_pt - hp).dot(s_dir) > 2.5:
					_try_add_arm(arms, s_dir, s_w, s_lanes)
				if (hp - sa_pt).dot(s_dir) > 2.5:
					_try_add_arm(arms, -s_dir, s_w, s_lanes)

	for m: Dictionary in merged:
		var hw: float = float(m["max_hw"])
		m["pad_radius"] = clampf(hw + 1.8, 5.0, 9.8)

	return merged


static func _build_segment_spatial_hash(all_segments: Array[Dictionary], cell_m: float) -> Dictionary:
	var grid: Dictionary = {}
	for idx: int in range(all_segments.size()):
		var seg: Dictionary = all_segments[idx]
		var a: Vector2 = seg["a"] as Vector2
		var b: Vector2 = seg["b"] as Vector2
		var pad: float = float(seg["half_w"]) + 2.0
		var min_cx: int = int(floor((minf(a.x, b.x) - pad) / cell_m))
		var max_cx: int = int(floor((maxf(a.x, b.x) + pad) / cell_m))
		var min_cz: int = int(floor((minf(a.y, b.y) - pad) / cell_m))
		var max_cz: int = int(floor((maxf(a.y, b.y) + pad) / cell_m))
		for cx: int in range(min_cx, max_cx + 1):
			for cz: int in range(min_cz, max_cz + 1):
				var key := Vector2i(cx, cz)
				if not grid.has(key):
					grid[key] = PackedInt32Array()
				var bucket: PackedInt32Array = grid[key] as PackedInt32Array
				bucket.append(idx)
				grid[key] = bucket
	return grid


static func _point_on_other_road(
	p: Vector2,
	ignore_road_id: int,
	all_segments: Array[Dictionary],
	seg_hash: Dictionary,
	extra_margin: float
) -> bool:
	var cell_m: float = 28.0
	var cx: int = int(floor(p.x / cell_m))
	var cz: int = int(floor(p.y / cell_m))
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			var key := Vector2i(cx + dx, cz + dz)
			if not seg_hash.has(key):
				continue
			var bucket: PackedInt32Array = seg_hash[key] as PackedInt32Array
			for seg_idx: int in bucket:
				var seg: Dictionary = all_segments[seg_idx]
				if int(seg["road_id"]) == ignore_road_id:
					continue
				var proj: Vector2 = _closest_point_on_seg(p, seg["a"] as Vector2, seg["ab"] as Vector2, float(seg["len_sq"]))
				var r: float = float(seg["half_w"]) + extra_margin
				if p.distance_squared_to(proj) <= r * r:
					return true
	return false


static func _closest_point_on_seg(p: Vector2, a: Vector2, ab: Vector2, len_sq: float) -> Vector2:
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return a + ab * t


static func _is_near_any_intersection(p: Vector2, intersections: Array[Dictionary], radius_m: float) -> bool:
	var r_sq: float = radius_m * radius_m
	for idata: Dictionary in intersections:
		if (idata["pos"] as Vector2).distance_squared_to(p) <= r_sq:
			return true
	return false


static func _min_dist_to_junction_edge(p: Vector2, intersections: Array[Dictionary]) -> float:
	var best: float = 1e9
	for idata: Dictionary in intersections:
		var c: Vector2 = idata["pos"] as Vector2
		var pad_r: float = float(idata["pad_radius"])
		var d: float = p.distance_to(c) - pad_r
		if d < best:
			best = d
	return best


# ---------------------------------------------------------------------------
# Geometry Emitters (Asphalt, Bend Caps, Junction Pads, Gutters, Kerbs, Markings)
# ---------------------------------------------------------------------------

static func _emit_bend_cap(
	st: SurfaceTool,
	center: Vector2,
	prev_fwd: Vector2,
	next_fwd: Vector2,
	half_w: float,
	y: float,
	uv_tile_m: float = ASPHALT_UV_TILE_M
) -> void:
	# Emit a smooth outer-corner fan wedge filling the gap at a sharp bend.
	var cross_val: float = prev_fwd.x * next_fwd.y - prev_fwd.y * next_fwd.x
	var side: float = -1.0 if cross_val > 0.0 else 1.0
	var r_prev := Vector2(-prev_fwd.y, prev_fwd.x) * (side * half_w)
	var r_next := Vector2(-next_fwd.y, next_fwd.x) * (side * half_w)

	var a0: float = atan2(r_prev.y, r_prev.x)
	var a1: float = atan2(r_next.y, r_next.x)
	var diff: float = wrapf(a1 - a0, -PI, PI)
	if absf(diff) < 0.05:
		return

	var steps: int = maxi(2, int(ceil(absf(diff) / 0.35)))
	var vc := Vector3(center.x, y, center.y)
	var uv_c := Vector2(center.x / uv_tile_m, center.y / uv_tile_m)

	for s: int in range(steps):
		var ang0: float = a0 + diff * (float(s) / float(steps))
		var ang1: float = a0 + diff * (float(s + 1) / float(steps))
		var p0 := Vector2(center.x + cos(ang0) * half_w, center.y + sin(ang0) * half_w)
		var p1 := Vector2(center.x + cos(ang1) * half_w, center.y + sin(ang1) * half_w)
		var v0 := Vector3(p0.x, y, p0.y)
		var v1 := Vector3(p1.x, y, p1.y)
		var uv0 := Vector2(p0.x / uv_tile_m, p0.y / uv_tile_m)
		var uv1 := Vector2(p1.x / uv_tile_m, p1.y / uv_tile_m)

		# Godot 4 front faces are wound CW when viewed from +Y (produces Vector3.UP normal).
		if diff > 0.0:
			_add_tri(st, vc, v0, v1, uv_c, uv0, uv1)
		else:
			_add_tri(st, vc, v1, v0, uv_c, uv1, uv0)


static func _emit_junction_pad(st: SurfaceTool, center: Vector2, radius: float, y: float) -> void:
	var sides: int = 12
	var vc := Vector3(center.x, y, center.y)
	var uv_c := Vector2(center.x / ASPHALT_UV_TILE_M, center.y / ASPHALT_UV_TILE_M)
	for i: int in range(sides):
		var a0: float = (float(i) / float(sides)) * TAU
		var a1: float = (float(i + 1) / float(sides)) * TAU
		var p0 := Vector2(center.x + cos(a0) * radius, center.y + sin(a0) * radius)
		var p1 := Vector2(center.x + cos(a1) * radius, center.y + sin(a1) * radius)
		# Godot 4 front faces are wound CW when viewed from +Y (produces Vector3.UP normal).
		_add_tri(
			st,
			vc,
			Vector3(p0.x, y, p0.y),
			Vector3(p1.x, y, p1.y),
			uv_c,
			Vector2(p0.x / ASPHALT_UV_TILE_M, p0.y / ASPHALT_UV_TILE_M),
			Vector2(p1.x / ASPHALT_UV_TILE_M, p1.y / ASPHALT_UV_TILE_M)
		)


static func _emit_gutter_strip(
	st_gutter: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	right: Vector2,
	half_w: float,
	side: float,
	v0: float,
	v1: float
) -> void:
	# Realistic 0.35m concrete drainage gutter strip at Y = 0.048m along road kerb edge.
	var inner_off: float = side * maxf(0.2, half_w - GUTTER_WIDTH_M)
	var outer_off: float = side * half_w
	var a_in: Vector2 = a2 + right * inner_off
	var b_in: Vector2 = b2 + right * inner_off
	var a_out: Vector2 = a2 + right * outer_off
	var b_out: Vector2 = b2 + right * outer_off

	_add_flat_quad_y(
		st_gutter,
		a_in, a_out, b_out, b_in,
		Y_GUTTER,
		Vector2(0.0, v0), Vector2(0.35, v0), Vector2(0.35, v1), Vector2(0.0, v1)
	)


static func _emit_outer_kerb(
	st_kerb: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	right: Vector2,
	half_w: float,
	side: float,
	v0: float,
	v1: float
) -> void:
	# Crisp beveled 0.15m raised concrete kerbstone profile:
	# vertical face (0.00 -> 0.115m) + 45-deg road-facing bevel (0.115 -> 0.150m) +
	# flat top (0.150m) + vertical outer sidewalk-facing edge.
	var in_off: float = side * half_w
	var bev_off: float = side * (half_w + KERB_BEVEL_M)
	var out_off: float = side * (half_w + KERB_WIDTH_M)

	var a_in: Vector2 = a2 + right * in_off
	var b_in: Vector2 = b2 + right * in_off
	var a_bev: Vector2 = a2 + right * bev_off
	var b_bev: Vector2 = b2 + right * bev_off
	var a_out: Vector2 = a2 + right * out_off
	var b_out: Vector2 = b2 + right * out_off

	var a_in_bot := Vector3(a_in.x, Y_KERB_BOTTOM, a_in.y)
	var b_in_bot := Vector3(b_in.x, Y_KERB_BOTTOM, b_in.y)
	var a_in_bev := Vector3(a_in.x, Y_KERB_BEVEL, a_in.y)
	var b_in_bev := Vector3(b_in.x, Y_KERB_BEVEL, b_in.y)
	var a_bev_top := Vector3(a_bev.x, Y_KERB_TOP, a_bev.y)
	var b_bev_top := Vector3(b_bev.x, Y_KERB_TOP, b_bev.y)
	var a_out_top := Vector3(a_out.x, Y_KERB_TOP, a_out.y)
	var b_out_top := Vector3(b_out.x, Y_KERB_TOP, b_out.y)
	var a_out_bot := Vector3(a_out.x, Y_KERB_BOTTOM, a_out.y)
	var b_out_bot := Vector3(b_out.x, Y_KERB_BOTTOM, b_out.y)

	if side > 0.0:
		_add_quad(st_kerb, a_in_bot, a_in_bev, b_in_bev, b_in_bot, Vector2(0.0, v0), Vector2(0.22, v0), Vector2(0.22, v1), Vector2(0.0, v1))
		_add_quad(st_kerb, a_in_bev, a_bev_top, b_bev_top, b_in_bev, Vector2(0.22, v0), Vector2(0.34, v0), Vector2(0.34, v1), Vector2(0.22, v1))
		_add_quad(st_kerb, a_bev_top, a_out_top, b_out_top, b_bev_top, Vector2(0.34, v0), Vector2(0.78, v0), Vector2(0.78, v1), Vector2(0.34, v1))
		_add_quad(st_kerb, a_out_top, a_out_bot, b_out_bot, b_out_top, Vector2(0.78, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.78, v1))
	else:
		_add_quad(st_kerb, a_in_bev, a_in_bot, b_in_bot, b_in_bev, Vector2(0.0, v0), Vector2(0.22, v0), Vector2(0.22, v1), Vector2(0.0, v1))
		_add_quad(st_kerb, a_bev_top, a_in_bev, b_in_bev, b_bev_top, Vector2(0.22, v0), Vector2(0.34, v0), Vector2(0.34, v1), Vector2(0.22, v1))
		_add_quad(st_kerb, a_out_top, a_bev_top, b_bev_top, b_out_top, Vector2(0.34, v0), Vector2(0.78, v0), Vector2(0.78, v1), Vector2(0.34, v1))
		_add_quad(st_kerb, a_out_bot, a_out_top, b_out_top, b_out_bot, Vector2(0.78, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.78, v1))


static func _point_on_any_asphalt(
	p: Vector2,
	all_segments: Array[Dictionary],
	seg_hash: Dictionary,
	inset_m: float = 0.15
) -> bool:
	var cell_m: float = 28.0
	var cx: int = int(floor(p.x / cell_m))
	var cz: int = int(floor(p.y / cell_m))
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			var key := Vector2i(cx + dx, cz + dz)
			if not seg_hash.has(key):
				continue
			var bucket: PackedInt32Array = seg_hash[key] as PackedInt32Array
			for seg_idx: int in bucket:
				var seg: Dictionary = all_segments[seg_idx]
				if bool(seg.get("is_alley", false)):
					continue
				var a: Vector2 = seg["a"] as Vector2
				var ab: Vector2 = seg["ab"] as Vector2
				var lsq: float = float(seg["len_sq"])
				var t: float = (p - a).dot(ab) / lsq
				if t < 0.0 or t > 1.0:
					continue
				var proj: Vector2 = a + ab * t
				var r: float = maxf(0.5, float(seg["half_w"]) - inset_m)
				if p.distance_squared_to(proj) <= r * r:
					return true
	return false


static func _point_on_any_tarmac(
	p: Vector2,
	all_segments: Array[Dictionary],
	seg_hash: Dictionary,
	intersections: Array[Dictionary],
	inset_m: float = 0.20
) -> bool:
	if _point_on_any_asphalt(p, all_segments, seg_hash, inset_m):
		return true
	for idata: Dictionary in intersections:
		var c: Vector2 = idata["pos"] as Vector2
		var r: float = maxf(0.5, float(idata["pad_radius"]) * 0.94 - inset_m)
		if c.distance_squared_to(p) <= r * r:
			return true
	return false


static func _stripe_all_corners_on_tarmac(
	a2: Vector2,
	b2: Vector2,
	right: Vector2,
	left_off: float,
	right_off: float,
	all_segments: Array[Dictionary],
	seg_hash: Dictionary,
	intersections: Array[Dictionary],
	inset_m: float = 0.20
) -> bool:
	var c0: Vector2 = a2 + right * left_off
	var c1: Vector2 = a2 + right * right_off
	var c2: Vector2 = b2 + right * right_off
	var c3: Vector2 = b2 + right * left_off
	var cm: Vector2 = (a2 + b2) * 0.5 + right * ((left_off + right_off) * 0.5)
	return (
		_point_on_any_tarmac(c0, all_segments, seg_hash, intersections, inset_m)
		and _point_on_any_tarmac(c1, all_segments, seg_hash, intersections, inset_m)
		and _point_on_any_tarmac(c2, all_segments, seg_hash, intersections, inset_m)
		and _point_on_any_tarmac(c3, all_segments, seg_hash, intersections, inset_m)
		and _point_on_any_tarmac(cm, all_segments, seg_hash, intersections, inset_m)
	)


static func _emit_intersection_markings(
	st_white: SurfaceTool,
	center2: Vector2,
	arms: Array,
	pad_r: float,
	all_segments: Array[Dictionary],
	seg_hash: Dictionary,
	intersections: Array[Dictionary] = []
) -> bool:
	var emitted: bool = false
	for arm_var: Variant in arms:
		if not (arm_var is Dictionary):
			continue
		var arm: Dictionary = arm_var as Dictionary
		var out_dir: Vector2 = arm["dir"] as Vector2
		var arm_w: float = float(arm["width"])
		var half_w: float = arm_w * 0.5
		var right := Vector2(-out_dir.y, out_dir.x)

		var setback: float = clampf(pad_r + 1.5, 6.0, 11.0)
		var cw_depth: float = 2.8
		var cw_start: Vector2 = center2 + out_dir * setback
		var cw_end: Vector2 = center2 + out_dir * (setback + cw_depth)
		var cw_mid: Vector2 = (cw_start + cw_end) * 0.5
		var edge_probe: float = maxf(0.5, half_w - 0.65)

		# Strict asphalt-underneath check: ZERO floating crosswalks!
		if not (
			_point_on_any_tarmac(cw_start, all_segments, seg_hash, intersections, 0.20)
			and _point_on_any_tarmac(cw_mid, all_segments, seg_hash, intersections, 0.20)
			and _point_on_any_tarmac(cw_end, all_segments, seg_hash, intersections, 0.20)
			and _point_on_any_tarmac(cw_mid - right * edge_probe, all_segments, seg_hash, intersections, 0.15)
			and _point_on_any_tarmac(cw_mid + right * edge_probe, all_segments, seg_hash, intersections, 0.15)
		):
			continue

		# Zebra stripes strictly inside asphalt width (-half_w + 0.45 .. +half_w - 0.45)
		var stripe_w: float = 0.48
		var stripe_gap: float = 0.55
		var step: float = stripe_w + stripe_gap
		var usable_w: float = maxf(2.0, arm_w - 1.1)
		var count: int = int(floor(usable_w / step))
		if count >= 2:
			var start_off: float = -0.5 * float(count - 1) * step
			for s_idx: int in range(count):
				var off: float = start_off + float(s_idx) * step
				var l_off: float = off - stripe_w * 0.5
				var r_off: float = off + stripe_w * 0.5
				if _stripe_all_corners_on_tarmac(
					cw_start, cw_end, right, l_off, r_off,
					all_segments, seg_hash, intersections, 0.20
				):
					_emit_flat_stripe(
						st_white, cw_start, cw_end, right,
						l_off, r_off,
						Y_MARKING
					)
					emitted = true

		# Thick white stop bar strictly on surviving asphalt (all 4 corners verified)
		var stop_a: Vector2 = center2 + out_dir * (setback + cw_depth + 1.0)
		var stop_b: Vector2 = center2 + out_dir * (setback + cw_depth + 1.45)
		if _stripe_all_corners_on_tarmac(
			stop_a, stop_b, right, -half_w + 0.45, half_w - 0.45,
			all_segments, seg_hash, intersections, 0.20
		):
			_emit_flat_stripe(
				st_white, stop_a, stop_b, right,
				-half_w + 0.45, half_w - 0.45,
				Y_MARKING
			)
			emitted = true
	return emitted


static func _try_add_arm(arms: Array, dir: Vector2, width: float, lanes: int) -> void:
	if dir.length_squared() < 0.01:
		return
	for existing_var: Variant in arms:
		if existing_var is Dictionary:
			var ed: Vector2 = (existing_var as Dictionary)["dir"] as Vector2
			if ed.dot(dir) > 0.85:
				return
	arms.append({
		"dir": dir,
		"width": width,
		"lanes": lanes,
	})


static func _emit_flat_stripe(
	st: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	right: Vector2,
	left_off: float,
	right_off: float,
	y: float
) -> void:
	var al: Vector2 = a2 + right * left_off
	var ar: Vector2 = a2 + right * right_off
	var br: Vector2 = b2 + right * right_off
	var bl: Vector2 = b2 + right * left_off
	_add_flat_quad_y(
		st, al, ar, br, bl, y,
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
	)


static func _add_flat_quad_y(
	st: SurfaceTool,
	p0: Vector2,
	p1: Vector2,
	p2: Vector2,
	p3: Vector2,
	y: float,
	uv0: Vector2,
	uv1: Vector2,
	uv2: Vector2,
	uv3: Vector2
) -> void:
	var v0 := Vector3(p0.x, y, p0.y)
	var v1 := Vector3(p1.x, y, p1.y)
	var v2 := Vector3(p2.x, y, p2.y)
	var v3 := Vector3(p3.x, y, p3.y)
	# Ensure upward-facing CW winding when viewed from +Y: (v2 - v0).cross(v3 - v0).y > 0
	var cross_y: float = (v2 - v0).cross(v3 - v0).y
	if cross_y >= 0.0:
		_add_quad(st, v0, v1, v2, v3, uv0, uv1, uv2, uv3)
	else:
		_add_quad(st, v0, v3, v2, v1, uv0, uv3, uv2, uv1)


static func _add_quad(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	uv0: Vector2,
	uv1: Vector2,
	uv2: Vector2,
	uv3: Vector2
) -> void:
	# Godot 4 front faces use CW winding: emit (p0, p3, p2) and (p0, p2, p1)
	# so roads/markings/gutters face +Y and all kerb faces face cleanly outward.
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv3)
	st.add_vertex(p3)
	st.set_uv(uv2)
	st.add_vertex(p2)

	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv2)
	st.add_vertex(p2)
	st.set_uv(uv1)
	st.add_vertex(p1)


static func _add_tri(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	uv0: Vector2,
	uv1: Vector2,
	uv2: Vector2
) -> void:
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_uv(uv2)
	st.add_vertex(p2)


static func _matches_any_token(road_name: String, tokens: Array[String]) -> bool:
	var lower: String = road_name.to_lower()
	for t: String in tokens:
		if lower.contains(t):
			return true
	return false


static func _parse_lanes(raw: Variant, kind: String) -> int:
	if raw is int:
		return clampi(raw as int, 1, 6)
	if raw is float:
		return clampi(int(raw), 1, 6)
	var s: String = str(raw).strip_edges()
	if s.is_valid_int():
		return clampi(s.to_int(), 1, 6)
	match kind:
		"trunk", "primary":
			return 3
		"secondary", "tertiary":
			return 2
		"service", "alley":
			return 1
		_:
			return 2


static func _compute_road_width(kind: String, lanes: int, road_name: String) -> float:
	if _is_alley_kind(kind):
		return ALLEY_WIDTH_M
	var base: float = float(ROAD_WIDTH_BY_KIND.get(kind, 7.2))
	var lane_w: float = float(lanes) * LANE_WIDTH_M
	if _matches_any_token(road_name, CBD_CORE_STREET_TOKENS):
		return maxf(base, lane_w)
	return maxf(base, lane_w * 0.9)


# ---------------------------------------------------------------------------
# CC0 PBR Materials (Weathered Harare Tarmac, Alleyways, Gutters, Kerbs, Paint)
# ---------------------------------------------------------------------------

static func _load_texture(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			tex = res as Texture2D

	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.new()
			if img.load(abs_path) == OK and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)

	_tex_cache[res_path] = tex
	return tex


static func get_asphalt_material() -> StandardMaterial3D:
	if _cached_asphalt_mat != null:
		return _cached_asphalt_mat
	var mat := StandardMaterial3D.new()
	# Weathered medium-dark grey-charcoal Harare aggregate tarmac (NOT pitch-black tar).
	mat.albedo_color = Color(0.50, 0.51, 0.54)
	mat.roughness = 0.88
	mat.metallic = 0.0
	mat.metallic_specular = 0.18
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var t_alb: Texture2D = _load_texture(TEX_ASPHALT_ALBEDO)
	if t_alb != null:
		mat.albedo_texture = t_alb
	var t_nor: Texture2D = _load_texture(TEX_ASPHALT_NORMAL)
	if t_nor != null:
		mat.normal_enabled = true
		mat.normal_texture = t_nor
		mat.normal_scale = 0.65
	var t_rgh: Texture2D = _load_texture(TEX_ASPHALT_ROUGH)
	if t_rgh != null:
		mat.roughness_texture = t_rgh

	_cached_asphalt_mat = mat
	return mat


static func get_alley_material() -> StandardMaterial3D:
	if _cached_alley_mat != null:
		return _cached_alley_mat
	var mat := StandardMaterial3D.new()
	# Weathered dark-grey concrete/tarmac Harare CBD sanitary alleyway surface.
	mat.albedo_color = Color(0.46, 0.46, 0.45)
	mat.roughness = 0.92
	mat.metallic = 0.0
	mat.metallic_specular = 0.14
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var t_alb: Texture2D = _load_texture(TEX_ASPHALT_ALBEDO)
	if t_alb != null:
		mat.albedo_texture = t_alb
	var t_nor: Texture2D = _load_texture(TEX_ASPHALT_NORMAL)
	if t_nor != null:
		mat.normal_enabled = true
		mat.normal_texture = t_nor
		mat.normal_scale = 0.72
	var t_rgh: Texture2D = _load_texture(TEX_ASPHALT_ROUGH)
	if t_rgh != null:
		mat.roughness_texture = t_rgh

	_cached_alley_mat = mat
	return mat


static func get_gutter_material() -> StandardMaterial3D:
	if _cached_gutter_mat != null:
		return _cached_gutter_mat
	var mat := StandardMaterial3D.new()
	# Weathered concrete kerbside drainage gutter.
	mat.albedo_color = Color(0.58, 0.57, 0.54)
	mat.roughness = 0.90
	mat.metallic = 0.0
	mat.metallic_specular = 0.14
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var t_alb: Texture2D = _load_texture(TEX_KERB_ALBEDO)
	if t_alb != null:
		mat.albedo_texture = t_alb
	var t_nor: Texture2D = _load_texture(TEX_KERB_NORMAL)
	if t_nor != null:
		mat.normal_enabled = true
		mat.normal_texture = t_nor
		mat.normal_scale = 0.45
	var t_rgh: Texture2D = _load_texture(TEX_KERB_ROUGH)
	if t_rgh != null:
		mat.roughness_texture = t_rgh

	_cached_gutter_mat = mat
	return mat


static func get_white_marking_material() -> StandardMaterial3D:
	if _cached_marking_white_mat != null:
		return _cached_marking_white_mat
	var mat := StandardMaterial3D.new()
	# Slightly weathered Harare thermoplastic white road paint (not neon white).
	mat.albedo_color = Color(0.86, 0.85, 0.82)
	mat.roughness = 0.82
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	var t_rgh: Texture2D = _load_texture(TEX_ASPHALT_ROUGH)
	if t_rgh != null:
		mat.roughness_texture = t_rgh
	_cached_marking_white_mat = mat
	return mat


static func get_yellow_marking_material() -> StandardMaterial3D:
	if _cached_marking_yellow_mat != null:
		return _cached_marking_yellow_mat
	var mat := StandardMaterial3D.new()
	# Slightly weathered Harare double-yellow centerline thermoplastic paint.
	mat.albedo_color = Color(0.84, 0.66, 0.18)
	mat.roughness = 0.82
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	var t_rgh: Texture2D = _load_texture(TEX_ASPHALT_ROUGH)
	if t_rgh != null:
		mat.roughness_texture = t_rgh
	_cached_marking_yellow_mat = mat
	return mat


static func get_curb_material() -> StandardMaterial3D:
	if _cached_curb_mat != null:
		return _cached_curb_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.58, 0.56, 0.53)
	mat.roughness = 0.90
	mat.metallic = 0.0
	mat.metallic_specular = 0.16
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var t_alb: Texture2D = _load_texture(TEX_KERB_ALBEDO)
	if t_alb != null:
		mat.albedo_texture = t_alb
	var t_nor: Texture2D = _load_texture(TEX_KERB_NORMAL)
	if t_nor != null:
		mat.normal_enabled = true
		mat.normal_texture = t_nor
		mat.normal_scale = 0.60
	var t_rgh: Texture2D = _load_texture(TEX_KERB_ROUGH)
	if t_rgh != null:
		mat.roughness_texture = t_rgh

	_cached_curb_mat = mat
	return mat


static func get_kerb_black_material() -> StandardMaterial3D:
	if _cached_curb_black_mat != null:
		return _cached_curb_black_mat
	var mat := StandardMaterial3D.new()
	# Harare CBD intersection corner kerbstone: matte painted black over concrete grain.
	mat.albedo_color = Color(0.11, 0.11, 0.12)
	mat.roughness = 0.86
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var t_nor: Texture2D = _load_texture(TEX_KERB_NORMAL)
	if t_nor != null:
		mat.normal_enabled = true
		mat.normal_texture = t_nor
		mat.normal_scale = 0.50
	var t_rgh: Texture2D = _load_texture(TEX_KERB_ROUGH)
	if t_rgh != null:
		mat.roughness_texture = t_rgh

	_cached_curb_black_mat = mat
	return mat


static func get_kerb_white_material() -> StandardMaterial3D:
	if _cached_curb_white_mat != null:
		return _cached_curb_white_mat
	var mat := StandardMaterial3D.new()
	# Harare CBD intersection corner kerbstone: weathered painted white over concrete grain.
	mat.albedo_color = Color(0.87, 0.86, 0.83)
	mat.roughness = 0.84
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var t_nor: Texture2D = _load_texture(TEX_KERB_NORMAL)
	if t_nor != null:
		mat.normal_enabled = true
		mat.normal_texture = t_nor
		mat.normal_scale = 0.50
	var t_rgh: Texture2D = _load_texture(TEX_KERB_ROUGH)
	if t_rgh != null:
		mat.roughness_texture = t_rgh

	_cached_curb_white_mat = mat
	return mat

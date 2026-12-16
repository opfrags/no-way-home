class_name V5CBDRoads
extends Node3D
## Harare V5 CBD Draped Road, Crosswalk & Median Network.
##
## Builds the Harare CBD core road network from OSM JSON data:
##   - Samora Machel Ave, Julius Nyerere Way, Jason Moyo Ave, Nelson Mandela Ave,
##     Robert Mugabe Rd, First St, Second St (Sam Nujoma), Third St,
##     Fourth St / Simon Muzenda St, Leopold Takawira St, and connecting CBD streets.
##   - Multi-lane dark weathered asphalt with procedural PBR albedo, roughness,
##     and normal micro-grain (zero flat plastic ribbons), terrain-draped vertex-by-vertex.
##   - Raised concrete sidewalks & curbs flanking every CBD street.
##   - Samora Machel Ave & Julius Nyerere Way concrete-curbed central medians
##     with dark mulch planter beds and palm-tree planters (no grass sprawl).
##   - Crisp white dashed lane dividers, stop bars, LHT turning arrows, and
##     zebra pedestrian crosswalks at major CBD intersections (including
##     Samora Machel x Julius Nyerere by RBZ Tower and Jason Moyo x Julius Nyerere
##     by Joina City).

const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0

const DEFAULT_CBD_JSON_PATH: String = "res://data/osm/cbd_core.json"

const ROAD_ELEVATION_OFFSET_M: float = 0.07
const ROAD_CROWN_OFFSET_M: float = 0.020
const MARKING_ELEVATION_OFFSET_M: float = 0.092
const SIDEWALK_HEIGHT_M: float = 0.19
const SIDEWALK_WIDTH_M: float = 2.30
const CURB_WIDTH_M: float = 0.22
const SKIRT_DROP_M: float = 0.24

const MEDIAN_HEIGHT_M: float = 0.22
const MEDIAN_CURB_WIDTH_M: float = 0.20
const MEDIAN_MIN_WIDTH_M: float = 1.60
const MEDIAN_MAX_WIDTH_M: float = 3.80
const PALM_SPACING_M: float = 16.5

const SEGMENT_SUBDIV_CBD_M: float = 6.0
const SEGMENT_DEDUP_CELL_M: float = 4.5
const INTERSECTION_CELL_M: float = 16.0
const DASH_LEN_M: float = 3.0
const GAP_LEN_M: float = 4.5
const LANE_WIDTH_M: float = 3.25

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
]

const MEDIAN_BOULEVARD_TOKENS: Array[String] = [
	"samora machel",
	"julius nyerere",
]

const ROAD_WIDTH_BY_KIND: Dictionary = {
	"motorway": 14.0,
	"trunk": 13.0,
	"primary": 11.6,
	"secondary": 9.8,
	"tertiary": 8.6,
	"residential": 7.2,
	"unclassified": 6.8,
	"living_street": 5.8,
	"service": 4.6,
	"pedestrian": 8.0,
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
static var _cached_marking_white_mat: StandardMaterial3D = null
static var _cached_marking_yellow_mat: StandardMaterial3D = null
static var _cached_sidewalk_mat: StandardMaterial3D = null
static var _cached_curb_mat: StandardMaterial3D = null
static var _cached_planter_soil_mat: StandardMaterial3D = null
static var _cached_palm_trunk_mat: StandardMaterial3D = null
static var _cached_palm_frond_mat: StandardMaterial3D = null

var _ground_height_fn: Callable = Callable()
var _road_count: int = 0
var _intersection_count: int = 0
var _palm_count: int = 0


static func m_per_deg_lon() -> float:
	return 111320.0 * cos(deg_to_rad(ORIGIN_LAT))


static func latlon_to_world_xz(lat: float, lon: float) -> Vector2:
	return Vector2(
		(lon - ORIGIN_LON) * m_per_deg_lon(),
		-(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	)


func setup(
	ground_height_fn: Callable = Callable(),
	json_path: String = DEFAULT_CBD_JSON_PATH,
	build_colliders: bool = false
) -> Dictionary:
	_ground_height_fn = ground_height_fn
	return build_from_osm_json(json_path, ground_height_fn, build_colliders)


func build_from_osm_json(
	json_path: String = DEFAULT_CBD_JSON_PATH,
	ground_height_fn: Callable = Callable(),
	build_colliders: bool = false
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
	return build_cbd_network(roads_data, ground_height_fn, build_colliders)


func build_cbd_network(
	roads_data: Array,
	ground_height_fn: Callable = Callable(),
	build_colliders: bool = false
) -> Dictionary:
	_ground_height_fn = ground_height_fn
	for child: Node in get_children():
		child.queue_free()

	_road_count = 0
	_intersection_count = 0
	_palm_count = 0

	if roads_data.is_empty():
		return {
			"road_count": 0,
			"intersection_count": 0,
			"palm_count": 0,
		}

	var st_asphalt := SurfaceTool.new()
	st_asphalt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_asphalt: bool = false

	var st_white := SurfaceTool.new()
	st_white.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_white: bool = false

	var st_yellow := SurfaceTool.new()
	st_yellow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_yellow: bool = false

	var st_sidewalk := SurfaceTool.new()
	st_sidewalk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_sidewalk: bool = false

	var st_curb := SurfaceTool.new()
	st_curb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_curb: bool = false

	var st_soil := SurfaceTool.new()
	st_soil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_soil: bool = false

	# Pre-collect boulevard carriageway segments (Samora Machel & Julius Nyerere)
	# so we can pair opposing carriageways and place unified central medians.
	var boulevard_segments: Array[Dictionary] = []
	var parsed_roads: Array[Dictionary] = []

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
		var world_pts := PackedVector2Array()
		for pt_var: Variant in (raw_pts as Array):
			if pt_var is Array and (pt_var as Array).size() >= 2:
				var pt_arr: Array = pt_var as Array
				var p2: Vector2 = latlon_to_world_xz(float(pt_arr[0]), float(pt_arr[1]))
				if world_pts.is_empty() or world_pts[world_pts.size() - 1].distance_squared_to(p2) > 0.25:
					world_pts.append(p2)
		if world_pts.size() < 2:
			continue

		var is_boulevard: bool = _matches_any_token(road_name, MEDIAN_BOULEVARD_TOKENS)
		var is_cbd_core: bool = _matches_any_token(road_name, CBD_CORE_STREET_TOKENS)
		var stations: PackedVector2Array = _subdivide_polyline(world_pts, SEGMENT_SUBDIV_CBD_M)
		if stations.size() < 2:
			continue

		var entry: Dictionary = {
			"name": road_name,
			"kind": kind,
			"lanes": lanes,
			"width": width,
			"is_boulevard": is_boulevard,
			"is_cbd_core": is_cbd_core,
			"is_pedestrian": (kind == "pedestrian"),
			"stations": stations,
		}
		parsed_roads.append(entry)

		if is_boulevard:
			for i: int in range(stations.size() - 1):
				var a2: Vector2 = stations[i]
				var b2: Vector2 = stations[i + 1]
				var seg_v: Vector2 = b2 - a2
				var seg_l: float = seg_v.length()
				if seg_l < 0.5:
					continue
				boulevard_segments.append({
					"name": road_name,
					"a": a2,
					"b": b2,
					"mid": (a2 + b2) * 0.5,
					"dir": seg_v / seg_l,
					"half_w": width * 0.5,
				})

	# Intersection tracking: cell_key -> { "pos": Vector2, "arms": Array[Dictionary], "road_names": Dictionary }
	var intersections: Dictionary = {}
	var claimed_segments: Dictionary = {}
	var claimed_median_cells: Dictionary = {}
	var palm_positions: Array[Vector3] = []

	for r_idx: int in range(parsed_roads.size()):
		var entry: Dictionary = parsed_roads[r_idx]
		var road_name: String = str(entry["name"])
		var kind: String = str(entry["kind"])
		var lanes: int = int(entry["lanes"])
		var width: float = float(entry["width"])
		var half_w: float = width * 0.5
		var is_boulevard: bool = bool(entry["is_boulevard"])
		var is_cbd_core: bool = bool(entry["is_cbd_core"])
		var is_pedestrian: bool = bool(entry["is_pedestrian"])
		var has_markings: bool = (not is_pedestrian) and (MARKED_KINDS.has(kind) or is_cbd_core)
		var stations: PackedVector2Array = entry["stations"] as PackedVector2Array

		# Record intersection vertices for crosswalks, stop bars, and turn arrows.
		if not is_pedestrian and (is_cbd_core or MARKED_KINDS.has(kind)):
			var road_id_key: String = road_name if not road_name.is_empty() else ("%s_%d" % [kind, r_idx])
			for i: int in range(stations.size()):
				var p: Vector2 = stations[i]
				var dir: Vector2 = Vector2.RIGHT
				if i + 1 < stations.size():
					dir = (stations[i + 1] - p).normalized()
				elif i > 0:
					dir = (p - stations[i - 1]).normalized()
				var cell_key: String = _quantize_key(p, INTERSECTION_CELL_M)
				if not intersections.has(cell_key):
					intersections[cell_key] = {
						"pos": p,
						"road_names": {road_id_key: true},
						"arms": [],
						"is_cbd_core": is_cbd_core,
					}
				var idata: Dictionary = intersections[cell_key] as Dictionary
				(idata["road_names"] as Dictionary)[road_id_key] = true
				if is_cbd_core:
					idata["is_cbd_core"] = true
				# Store unique arm directions approaching/leaving this intersection.
				var arms: Array = idata["arms"] as Array
				if i > 0:
					_try_add_arm(arms, (stations[i - 1] - p).normalized(), width, lanes, is_boulevard, road_name)
				if i + 1 < stations.size():
					_try_add_arm(arms, (stations[i + 1] - p).normalized(), width, lanes, is_boulevard, road_name)

		var accum_dist: float = 0.0
		var road_emitted: bool = false

		for i: int in range(stations.size() - 1):
			var a2: Vector2 = stations[i]
			var b2: Vector2 = stations[i + 1]
			var seg_vec: Vector2 = b2 - a2
			var seg_len: float = seg_vec.length()
			if seg_len < 0.2:
				continue

			var mid2: Vector2 = (a2 + b2) * 0.5
			var seg_key: String = _quantize_key(mid2, SEGMENT_DEDUP_CELL_M)
			if claimed_segments.has(seg_key):
				accum_dist += seg_len
				continue
			claimed_segments[seg_key] = true

			var fwd: Vector2 = seg_vec / seg_len
			var right: Vector2 = Vector2(-fwd.y, fwd.x)
			var right_a: Vector2 = _station_right(stations, i, right)
			var right_b: Vector2 = _station_right(stations, i + 1, right)

			var a_l2: Vector2 = a2 - right_a * half_w
			var a_r2: Vector2 = a2 + right_a * half_w
			var b_l2: Vector2 = b2 - right_b * half_w
			var b_r2: Vector2 = b2 + right_b * half_w

			var ya_l: float = _sample_ground(a_l2.x, a_l2.y) + ROAD_ELEVATION_OFFSET_M
			var ya_c: float = _sample_ground(a2.x, a2.y) + ROAD_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M
			var ya_r: float = _sample_ground(a_r2.x, a_r2.y) + ROAD_ELEVATION_OFFSET_M

			var yb_l: float = _sample_ground(b_l2.x, b_l2.y) + ROAD_ELEVATION_OFFSET_M
			var yb_c: float = _sample_ground(b2.x, b2.y) + ROAD_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M
			var yb_r: float = _sample_ground(b_r2.x, b_r2.y) + ROAD_ELEVATION_OFFSET_M

			var va_l := Vector3(a_l2.x, ya_l, a_l2.y)
			var va_c := Vector3(a2.x, ya_c, a2.y)
			var va_r := Vector3(a_r2.x, ya_r, a_r2.y)
			var vb_l := Vector3(b_l2.x, yb_l, b_l2.y)
			var vb_c := Vector3(b2.x, yb_c, b2.y)
			var vb_r := Vector3(b_r2.x, yb_r, b_r2.y)

			# Tile UVs cleanly in meters (6m per tile) so asphalt micro-grain stays crisp.
			var v0: float = accum_dist / 6.0
			var v1: float = (accum_dist + seg_len) / 6.0
			var u_span: float = width / 6.0

			if is_pedestrian:
				# Pedestrian mall (e.g., First Street Mall): paved stone surface instead of asphalt.
				_add_quad(st_sidewalk, va_l, va_c, vb_c, vb_l, Vector2(0.0, v0), Vector2(u_span * 0.5, v0), Vector2(u_span * 0.5, v1), Vector2(0.0, v1))
				_add_quad(st_sidewalk, va_c, va_r, vb_r, vb_c, Vector2(u_span * 0.5, v0), Vector2(u_span, v0), Vector2(u_span, v1), Vector2(u_span * 0.5, v1))
				has_sidewalk = true
			else:
				_add_quad(st_asphalt, va_l, va_c, vb_c, vb_l, Vector2(0.0, v0), Vector2(u_span * 0.5, v0), Vector2(u_span * 0.5, v1), Vector2(0.0, v1))
				_add_quad(st_asphalt, va_c, va_r, vb_r, vb_c, Vector2(u_span * 0.5, v0), Vector2(u_span, v0), Vector2(u_span, v1), Vector2(u_span * 0.5, v1))
				has_asphalt = true

			road_emitted = true

			# Multi-lane crisp white dashed lane dividers & edge/center markings.
			if has_markings:
				var cycle: float = DASH_LEN_M + GAP_LEN_M
				var phase: float = fmod(accum_dist, cycle)
				if is_boulevard:
					# Dual-carriageway one-way: emit (lanes - 1) dashed white lane dividers.
					var num_dividers: int = maxi(1, lanes - 1)
					if phase < DASH_LEN_M:
						var draw_end_t: float = minf(1.0, (DASH_LEN_M - phase) / maxf(seg_len, 0.01))
						var b_dash: Vector2 = a2.lerp(b2, draw_end_t)
						for d_idx: int in range(num_dividers):
							var frac: float = float(d_idx + 1) / float(num_dividers + 1)
							var off: float = lerpf(-half_w, half_w, frac)
							var crown_add: float = ROAD_CROWN_OFFSET_M * (1.0 - absf(off) / maxf(half_w, 0.1))
							_emit_draped_stripe(
								st_white, a2, b_dash, right_a, right_b,
								off - 0.075, off + 0.075,
								MARKING_ELEVATION_OFFSET_M + crown_add
							)
						has_white = true
				else:
					# Two-way CBD street: double yellow center if >= 4 lanes, else white dashed centerline + outer lane dashes.
					if lanes >= 4:
						for side_sign: float in [-1.0, 1.0]:
							var y_off: float = side_sign * 0.15
							_emit_draped_stripe(
								st_yellow, a2, b2, right_a, right_b,
								y_off - 0.07, y_off + 0.07,
								MARKING_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M
							)
						has_yellow = true
						if phase < DASH_LEN_M:
							var draw_end_t2: float = minf(1.0, (DASH_LEN_M - phase) / maxf(seg_len, 0.01))
							var b_dash2: Vector2 = a2.lerp(b2, draw_end_t2)
							for side_sign: float in [-1.0, 1.0]:
								var l_off: float = side_sign * (half_w * 0.5)
								_emit_draped_stripe(
									st_white, a2, b_dash2, right_a, right_b,
									l_off - 0.07, l_off + 0.07,
									MARKING_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M * 0.5
								)
							has_white = true
					else:
						if phase < DASH_LEN_M:
							var draw_end_t3: float = minf(1.0, (DASH_LEN_M - phase) / maxf(seg_len, 0.01))
							var b_dash3: Vector2 = a2.lerp(b2, draw_end_t3)
							_emit_draped_stripe(
								st_white, a2, b_dash3, right_a, right_b,
								-0.08, 0.08,
								MARKING_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M
							)
							has_white = true

			# Determine which sides get raised concrete sidewalks & curbs.
			# On dual-carriageway boulevards (Samora Machel & Julius Nyerere), check if an
			# opposing carriageway sits within 48m; if so, place sidewalk only on the outer
			# side and build the landscaped curbed median between the two carriageways!
			var emit_left_sw: bool = true
			var emit_right_sw: bool = true
			if is_boulevard:
				var opp_info: Dictionary = _find_opposing_carriageway(mid2, fwd, boulevard_segments)
				if bool(opp_info.get("found", false)):
					var opp_mid: Vector2 = opp_info["opp_mid"] as Vector2
					var to_opp: Vector2 = opp_mid - mid2
					var side_dot: float = to_opp.dot(right)
					var opp_half_w: float = float(opp_info["opp_half_w"])
					var center_dist: float = to_opp.length()
					var clear_gap: float = center_dist - half_w - opp_half_w
					if side_dot > 0.0:
						emit_right_sw = false
					else:
						emit_left_sw = false

					# Emit unified central median once per opposing pair cell.
					var median_mid: Vector2 = (mid2 + opp_mid) * 0.5
					var med_key: String = _quantize_key(median_mid, 5.0)
					if clear_gap >= MEDIAN_MIN_WIDTH_M and not claimed_median_cells.has(med_key):
						claimed_median_cells[med_key] = true
						var med_w: float = clampf(clear_gap - 0.5, MEDIAN_MIN_WIDTH_M, MEDIAN_MAX_WIDTH_M)
						var med_a: Vector2 = median_mid - fwd * (seg_len * 0.5)
						var med_b: Vector2 = median_mid + fwd * (seg_len * 0.5)
						_emit_central_median(
							st_curb, st_soil,
							med_a, med_b, right, med_w, v0, v1
						)
						has_curb = true
						has_soil = true
						# Place palm-tree planters at regular intervals along the median.
						if fmod(accum_dist, PALM_SPACING_M) < seg_len:
							var py: float = _sample_ground(median_mid.x, median_mid.y) + MEDIAN_HEIGHT_M
							palm_positions.append(Vector3(median_mid.x, py, median_mid.y))

			if emit_left_sw:
				_emit_sidewalk_and_curb_side(
					st_sidewalk, st_curb,
					a2, b2, right_a, right_b,
					half_w, -1.0, v0, v1
				)
				has_sidewalk = true
				has_curb = true
			if emit_right_sw:
				_emit_sidewalk_and_curb_side(
					st_sidewalk, st_curb,
					a2, b2, right_a, right_b,
					half_w, 1.0, v0, v1
				)
				has_sidewalk = true
				has_curb = true

			accum_dist += seg_len

		if road_emitted:
			_road_count += 1

	# Build zebra pedestrian crosswalks, stop bars, and turning arrows at major CBD intersections.
	for cell_key: String in intersections.keys():
		var idata: Dictionary = intersections[cell_key] as Dictionary
		var road_set: Dictionary = idata["road_names"] as Dictionary
		var arms: Array = idata["arms"] as Array
		if road_set.size() < 2 or arms.size() < 3:
			continue
		var center2: Vector2 = idata["pos"] as Vector2
		var emitted_int: bool = _emit_intersection_markings(st_white, center2, arms)
		if emitted_int:
			has_white = true
			_intersection_count += 1

	# Commit batched SurfaceTool meshes (minimal draw calls).
	if has_asphalt:
		st_asphalt.generate_normals()
		var asphalt_mesh: ArrayMesh = st_asphalt.commit()
		var mi_asphalt := MeshInstance3D.new()
		mi_asphalt.name = "CBDAsphaltMesh"
		mi_asphalt.mesh = asphalt_mesh
		mi_asphalt.material_override = get_asphalt_material()
		mi_asphalt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_asphalt)

		if build_colliders:
			var body := StaticBody3D.new()
			body.name = "CBDRoadCollider"
			var col := CollisionShape3D.new()
			col.shape = asphalt_mesh.create_trimesh_shape()
			body.add_child(col)
			add_child(body)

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

	if has_sidewalk:
		st_sidewalk.generate_normals()
		var mi_sw := MeshInstance3D.new()
		mi_sw.name = "CBDSidewalksMesh"
		mi_sw.mesh = st_sidewalk.commit()
		mi_sw.material_override = get_sidewalk_material()
		mi_sw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_sw)

	if has_curb:
		st_curb.generate_normals()
		var mi_curb := MeshInstance3D.new()
		mi_curb.name = "CBDCurbsAndMediansMesh"
		mi_curb.mesh = st_curb.commit()
		mi_curb.material_override = get_curb_material()
		mi_curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi_curb)

	if has_soil:
		st_soil.generate_normals()
		var mi_soil := MeshInstance3D.new()
		mi_soil.name = "CBDMedianPlanterBeds"
		mi_soil.mesh = st_soil.commit()
		mi_soil.material_override = get_planter_soil_material()
		mi_soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_soil)

	if not palm_positions.is_empty():
		_build_median_palms(palm_positions)
		_palm_count = palm_positions.size()

	return {
		"road_count": _road_count,
		"intersection_count": _intersection_count,
		"palm_count": _palm_count,
	}


# ---------------------------------------------------------------------------
# Sidewalks, Curbs & Landscaped Central Medians
# ---------------------------------------------------------------------------

func _emit_sidewalk_and_curb_side(
	st_sw: SurfaceTool,
	st_curb: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	right_a: Vector2,
	right_b: Vector2,
	half_w: float,
	side: float,
	v0: float,
	v1: float
) -> void:
	var inner_off: float = side * half_w
	var curb_off: float = side * (half_w + CURB_WIDTH_M)
	var outer_off: float = side * (half_w + CURB_WIDTH_M + SIDEWALK_WIDTH_M)

	var a_in2: Vector2 = a2 + right_a * inner_off
	var b_in2: Vector2 = b2 + right_b * inner_off
	var a_cb2: Vector2 = a2 + right_a * curb_off
	var b_cb2: Vector2 = b2 + right_b * curb_off
	var a_out2: Vector2 = a2 + right_a * outer_off
	var b_out2: Vector2 = b2 + right_b * outer_off

	var ya_in: float = _sample_ground(a_in2.x, a_in2.y)
	var yb_in: float = _sample_ground(b_in2.x, b_in2.y)
	var ya_cb: float = _sample_ground(a_cb2.x, a_cb2.y)
	var yb_cb: float = _sample_ground(b_cb2.x, b_cb2.y)
	var ya_out: float = _sample_ground(a_out2.x, a_out2.y)
	var yb_out: float = _sample_ground(b_out2.x, b_out2.y)

	var a_road_edge := Vector3(a_in2.x, ya_in + ROAD_ELEVATION_OFFSET_M, a_in2.y)
	var b_road_edge := Vector3(b_in2.x, yb_in + ROAD_ELEVATION_OFFSET_M, b_in2.y)
	var a_curb_top_in := Vector3(a_in2.x, ya_in + SIDEWALK_HEIGHT_M, a_in2.y)
	var b_curb_top_in := Vector3(b_in2.x, yb_in + SIDEWALK_HEIGHT_M, b_in2.y)
	var a_curb_top_out := Vector3(a_cb2.x, ya_cb + SIDEWALK_HEIGHT_M, a_cb2.y)
	var b_curb_top_out := Vector3(b_cb2.x, yb_cb + SIDEWALK_HEIGHT_M, b_cb2.y)
	var a_sw_out := Vector3(a_out2.x, ya_out + SIDEWALK_HEIGHT_M, a_out2.y)
	var b_sw_out := Vector3(b_out2.x, yb_out + SIDEWALK_HEIGHT_M, b_out2.y)
	var a_sw_skirt := Vector3(a_out2.x, ya_out - SKIRT_DROP_M, a_out2.y)
	var b_sw_skirt := Vector3(b_out2.x, yb_out - SKIRT_DROP_M, b_out2.y)

	if side > 0.0:
		_add_quad(st_curb, a_road_edge, a_curb_top_in, b_curb_top_in, b_road_edge, Vector2(0.0, v0), Vector2(0.2, v0), Vector2(0.2, v1), Vector2(0.0, v1))
		_add_quad(st_curb, a_curb_top_in, a_curb_top_out, b_curb_top_out, b_curb_top_in, Vector2(0.2, v0), Vector2(0.5, v0), Vector2(0.5, v1), Vector2(0.2, v1))
		_add_quad(st_sw, a_curb_top_out, a_sw_out, b_sw_out, b_curb_top_out, Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.0, v1))
		_add_quad(st_sw, a_sw_out, a_sw_skirt, b_sw_skirt, b_sw_out, Vector2(0.0, v0), Vector2(0.15, v0), Vector2(0.15, v1), Vector2(0.0, v1))
	else:
		_add_quad(st_curb, a_curb_top_in, a_road_edge, b_road_edge, b_curb_top_in, Vector2(0.0, v0), Vector2(0.2, v0), Vector2(0.2, v1), Vector2(0.0, v1))
		_add_quad(st_curb, a_curb_top_out, a_curb_top_in, b_curb_top_in, b_curb_top_out, Vector2(0.2, v0), Vector2(0.5, v0), Vector2(0.5, v1), Vector2(0.2, v1))
		_add_quad(st_sw, a_sw_out, a_curb_top_out, b_curb_top_out, b_sw_out, Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.0, v1))
		_add_quad(st_sw, a_sw_skirt, a_sw_out, b_sw_out, b_sw_skirt, Vector2(0.0, v0), Vector2(0.15, v0), Vector2(0.15, v1), Vector2(0.0, v1))


func _emit_central_median(
	st_curb: SurfaceTool,
	st_soil: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	right: Vector2,
	median_w: float,
	v0: float,
	v1: float
) -> void:
	var half_m: float = median_w * 0.5
	var inner_m: float = maxf(0.35, half_m - MEDIAN_CURB_WIDTH_M)

	var al_out: Vector2 = a2 - right * half_m
	var al_in: Vector2 = a2 - right * inner_m
	var ar_in: Vector2 = a2 + right * inner_m
	var ar_out: Vector2 = a2 + right * half_m

	var bl_out: Vector2 = b2 - right * half_m
	var bl_in: Vector2 = b2 - right * inner_m
	var br_in: Vector2 = b2 + right * inner_m
	var br_out: Vector2 = b2 + right * half_m

	var y_al_o: float = _sample_ground(al_out.x, al_out.y)
	var y_al_i: float = _sample_ground(al_in.x, al_in.y)
	var y_ar_i: float = _sample_ground(ar_in.x, ar_in.y)
	var y_ar_o: float = _sample_ground(ar_out.x, ar_out.y)

	var y_bl_o: float = _sample_ground(bl_out.x, bl_out.y)
	var y_bl_i: float = _sample_ground(bl_in.x, bl_in.y)
	var y_br_i: float = _sample_ground(br_in.x, br_in.y)
	var y_br_o: float = _sample_ground(br_out.x, br_out.y)

	# Left curb face & top
	var a_lo_bot := Vector3(al_out.x, y_al_o + ROAD_ELEVATION_OFFSET_M - 0.05, al_out.y)
	var b_lo_bot := Vector3(bl_out.x, y_bl_o + ROAD_ELEVATION_OFFSET_M - 0.05, bl_out.y)
	var a_lo_top := Vector3(al_out.x, y_al_o + MEDIAN_HEIGHT_M, al_out.y)
	var b_lo_top := Vector3(bl_out.x, y_bl_o + MEDIAN_HEIGHT_M, bl_out.y)
	var a_li_top := Vector3(al_in.x, y_al_i + MEDIAN_HEIGHT_M, al_in.y)
	var b_li_top := Vector3(bl_in.x, y_bl_i + MEDIAN_HEIGHT_M, bl_in.y)

	# Right curb face & top
	var a_ri_top := Vector3(ar_in.x, y_ar_i + MEDIAN_HEIGHT_M, ar_in.y)
	var b_ri_top := Vector3(br_in.x, y_br_i + MEDIAN_HEIGHT_M, br_in.y)
	var a_ro_top := Vector3(ar_out.x, y_ar_o + MEDIAN_HEIGHT_M, ar_out.y)
	var b_ro_top := Vector3(br_out.x, y_br_o + MEDIAN_HEIGHT_M, br_out.y)
	var a_ro_bot := Vector3(ar_out.x, y_ar_o + ROAD_ELEVATION_OFFSET_M - 0.05, ar_out.y)
	var b_ro_bot := Vector3(br_out.x, y_br_o + ROAD_ELEVATION_OFFSET_M - 0.05, br_out.y)

	_add_quad(st_curb, a_lo_bot, a_lo_top, b_lo_top, b_lo_bot, Vector2(0.0, v0), Vector2(0.25, v0), Vector2(0.25, v1), Vector2(0.0, v1))
	_add_quad(st_curb, a_lo_top, a_li_top, b_li_top, b_lo_top, Vector2(0.25, v0), Vector2(0.5, v0), Vector2(0.5, v1), Vector2(0.25, v1))
	_add_quad(st_curb, a_ri_top, a_ro_top, b_ro_top, b_ri_top, Vector2(0.5, v0), Vector2(0.75, v0), Vector2(0.75, v1), Vector2(0.5, v1))
	_add_quad(st_curb, a_ro_top, a_ro_bot, b_ro_bot, b_ro_top, Vector2(0.75, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.75, v1))

	# Dark volcanic mulch / soil bed inside the concrete median (no grass sprawl).
	var a_soil_l := Vector3(al_in.x, y_al_i + MEDIAN_HEIGHT_M - 0.04, al_in.y)
	var a_soil_r := Vector3(ar_in.x, y_ar_i + MEDIAN_HEIGHT_M - 0.04, ar_in.y)
	var b_soil_l := Vector3(bl_in.x, y_bl_i + MEDIAN_HEIGHT_M - 0.04, bl_in.y)
	var b_soil_r := Vector3(br_in.x, y_br_i + MEDIAN_HEIGHT_M - 0.04, br_in.y)
	_add_quad(st_soil, a_soil_l, a_soil_r, b_soil_r, b_soil_l, Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.0, v1))


func _build_median_palms(palm_positions: Array[Vector3]) -> void:
	var palms_root := Node3D.new()
	palms_root.name = "CBDMedianPalms"

	# 1. Concrete circular planter rims via MultiMeshInstance3D.
	var planter_mesh := CylinderMesh.new()
	planter_mesh.top_radius = 0.72
	planter_mesh.bottom_radius = 0.76
	planter_mesh.height = 0.24
	planter_mesh.radial_segments = 12

	var mm_planter := MultiMesh.new()
	mm_planter.transform_format = MultiMesh.TRANSFORM_3D
	mm_planter.mesh = planter_mesh
	mm_planter.instance_count = palm_positions.size()

	# 2. Ringed palm trunks via MultiMeshInstance3D.
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.14
	trunk_mesh.bottom_radius = 0.24
	trunk_mesh.height = 5.2
	trunk_mesh.radial_segments = 8

	var mm_trunk := MultiMesh.new()
	mm_trunk.transform_format = MultiMesh.TRANSFORM_3D
	mm_trunk.mesh = trunk_mesh
	mm_trunk.instance_count = palm_positions.size()

	# 3. Palm crown fronds (6 arched fronds per palm) via MultiMeshInstance3D.
	var frond_mesh := BoxMesh.new()
	frond_mesh.size = Vector3(0.42, 0.05, 2.35)

	var fronds_per_palm: int = 6
	var mm_fronds := MultiMesh.new()
	mm_fronds.transform_format = MultiMesh.TRANSFORM_3D
	mm_fronds.mesh = frond_mesh
	mm_fronds.instance_count = palm_positions.size() * fronds_per_palm

	for i: int in range(palm_positions.size()):
		var p: Vector3 = palm_positions[i]
		mm_planter.set_instance_transform(i, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.08, 0.0)))
		var yaw: float = fmod(float(i) * 1.618, TAU)
		var trunk_basis := Basis.from_euler(Vector3(0.03, yaw, 0.02))
		mm_trunk.set_instance_transform(i, Transform3D(trunk_basis, p + Vector3(0.0, 2.6, 0.0)))

		var crown_pos: Vector3 = p + Vector3(0.0, 5.15, 0.0)
		for f: int in range(fronds_per_palm):
			var f_yaw: float = yaw + (float(f) / float(fronds_per_palm)) * TAU
			var f_basis := Basis.from_euler(Vector3(-0.34, f_yaw, 0.0))
			var f_offset: Vector3 = f_basis * Vector3(0.0, 0.0, 1.05)
			mm_fronds.set_instance_transform(i * fronds_per_palm + f, Transform3D(f_basis, crown_pos + f_offset))

	var mmi_planter := MultiMeshInstance3D.new()
	mmi_planter.name = "PalmPlanterRims"
	mmi_planter.multimesh = mm_planter
	mmi_planter.material_override = get_curb_material()
	palms_root.add_child(mmi_planter)

	var mmi_trunk := MultiMeshInstance3D.new()
	mmi_trunk.name = "PalmTrunks"
	mmi_trunk.multimesh = mm_trunk
	mmi_trunk.material_override = get_palm_trunk_material()
	palms_root.add_child(mmi_trunk)

	var mmi_fronds := MultiMeshInstance3D.new()
	mmi_fronds.name = "PalmFronds"
	mmi_fronds.multimesh = mm_fronds
	mmi_fronds.material_override = get_palm_frond_material()
	palms_root.add_child(mmi_fronds)

	add_child(palms_root)


# ---------------------------------------------------------------------------
# Intersections: Zebra Crosswalks, Stop Bars & Turning Arrows
# ---------------------------------------------------------------------------

func _emit_intersection_markings(
	st_white: SurfaceTool,
	center2: Vector2,
	arms: Array
) -> bool:
	var emitted: bool = false
	for arm_var: Variant in arms:
		if not (arm_var is Dictionary):
			continue
		var arm: Dictionary = arm_var as Dictionary
		var out_dir: Vector2 = arm["dir"] as Vector2
		var arm_w: float = float(arm["width"])
		var lanes: int = int(arm["lanes"])
		var half_w: float = arm_w * 0.5
		var right: Vector2 = Vector2(-out_dir.y, out_dir.x)

		# Set crosswalk back from intersection core (~6.5m to 9.5m depending on width).
		var setback: float = clampf(half_w + 2.4, 5.5, 10.5)
		var cw_depth: float = 3.0
		var cw_start: Vector2 = center2 + out_dir * setback
		var cw_end: Vector2 = center2 + out_dir * (setback + cw_depth)

		# 1. Zebra pedestrian crosswalk stripes across the carriageway.
		var stripe_w: float = 0.50
		var stripe_gap: float = 0.55
		var step: float = stripe_w + stripe_gap
		var usable_w: float = maxf(2.4, arm_w - 0.9)
		var count: int = int(floor(usable_w / step))
		var start_off: float = -0.5 * float(count - 1) * step
		for s_idx: int in range(count):
			var off: float = start_off + float(s_idx) * step
			_emit_draped_stripe(
				st_white, cw_start, cw_end, right, right,
				off - stripe_w * 0.5, off + stripe_w * 0.5,
				MARKING_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M * 0.4
			)
		emitted = true

		# 2. Thick white stop bar behind the crosswalk.
		var stop_a: Vector2 = center2 + out_dir * (setback + cw_depth + 1.1)
		var stop_b: Vector2 = center2 + out_dir * (setback + cw_depth + 1.55)
		_emit_draped_stripe(
			st_white, stop_a, stop_b, right, right,
			-half_w + 0.35, half_w - 0.35,
			MARKING_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M * 0.5
		)

		# 3. Turning / straight arrows in approach lanes (8m behind stop bar).
		var arrow_base: Vector2 = center2 + out_dir * (setback + cw_depth + 7.5)
		var lane_count: int = maxi(1, mini(lanes, 4))
		for l_idx: int in range(lane_count):
			var frac: float = (float(l_idx) + 0.5) / float(lane_count)
			var lane_off: float = lerpf(-half_w + 0.5, half_w - 0.5, frac)
			var arrow_pos: Vector2 = arrow_base + right * lane_off
			# Point arrow toward intersection (-out_dir).
			var arrow_fwd: Vector2 = -out_dir
			var arrow_type: String = "straight"
			if lane_count >= 2:
				if l_idx == 0:
					arrow_type = "left"
				elif l_idx == lane_count - 1:
					arrow_type = "right"
			_emit_turn_arrow(st_white, arrow_pos, arrow_fwd, arrow_type)

	return emitted


func _emit_turn_arrow(
	st: SurfaceTool,
	pos: Vector2,
	fwd: Vector2,
	arrow_type: String
) -> void:
	var right: Vector2 = Vector2(-fwd.y, fwd.x)
	var y_off: float = MARKING_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M * 0.5

	# Stem
	var stem_a: Vector2 = pos - fwd * 1.3
	var stem_b: Vector2 = pos + fwd * 0.9
	_emit_draped_stripe(st, stem_a, stem_b, right, right, -0.11, 0.11, y_off)

	# Arrowhead (triangle built as degenerate/tapered quad)
	var head_base: Vector2 = pos + fwd * 0.75
	var head_tip: Vector2 = pos + fwd * 1.55
	var p_bl := Vector3((head_base - right * 0.34).x, _sample_ground((head_base - right * 0.34).x, (head_base - right * 0.34).y) + y_off, (head_base - right * 0.34).y)
	var p_br := Vector3((head_base + right * 0.34).x, _sample_ground((head_base + right * 0.34).x, (head_base + right * 0.34).y) + y_off, (head_base + right * 0.34).y)
	var p_tip := Vector3(head_tip.x, _sample_ground(head_tip.x, head_tip.y) + y_off, head_tip.y)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(p_bl)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(p_br)
	st.set_uv(Vector2(0.5, 1.0))
	st.add_vertex(p_tip)

	if arrow_type == "left" or arrow_type == "right":
		var sign_dir: float = -1.0 if arrow_type == "left" else 1.0
		var branch_start: Vector2 = pos + fwd * 0.1
		var branch_end: Vector2 = pos + fwd * 0.55 + right * (sign_dir * 0.65)
		var b_fwd: Vector2 = (branch_end - branch_start).normalized()
		var b_right: Vector2 = Vector2(-b_fwd.y, b_fwd.x)
		_emit_draped_stripe(st, branch_start, branch_end, b_right, b_right, -0.09, 0.09, y_off)


func _try_add_arm(
	arms: Array,
	dir: Vector2,
	width: float,
	lanes: int,
	is_boulevard: bool,
	road_name: String
) -> void:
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
		"is_boulevard": is_boulevard,
		"name": road_name,
	})


func _find_opposing_carriageway(
	mid: Vector2,
	fwd: Vector2,
	boulevard_segments: Array[Dictionary]
) -> Dictionary:
	var best_dist: float = 48.0
	var best_entry: Dictionary = {}
	for seg: Dictionary in boulevard_segments:
		var o_dir: Vector2 = seg["dir"] as Vector2
		if fwd.dot(o_dir) > -0.72:
			continue
		var o_mid: Vector2 = seg["mid"] as Vector2
		var d: float = mid.distance_to(o_mid)
		if d < best_dist and d > 5.0:
			best_dist = d
			best_entry = seg
	if best_entry.is_empty():
		return {"found": false}
	return {
		"found": true,
		"opp_mid": best_entry["mid"],
		"opp_half_w": best_entry["half_w"],
	}


# ---------------------------------------------------------------------------
# Geometry Helpers
# ---------------------------------------------------------------------------

func _emit_draped_stripe(
	st: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	right_a: Vector2,
	right_b: Vector2,
	left_off: float,
	right_off: float,
	y_offset: float
) -> void:
	var a_l2: Vector2 = a2 + right_a * left_off
	var a_r2: Vector2 = a2 + right_a * right_off
	var b_l2: Vector2 = b2 + right_b * left_off
	var b_r2: Vector2 = b2 + right_b * right_off

	var va_l := Vector3(a_l2.x, _sample_ground(a_l2.x, a_l2.y) + y_offset, a_l2.y)
	var va_r := Vector3(a_r2.x, _sample_ground(a_r2.x, a_r2.y) + y_offset, a_r2.y)
	var vb_l := Vector3(b_l2.x, _sample_ground(b_l2.x, b_l2.y) + y_offset, b_l2.y)
	var vb_r := Vector3(b_r2.x, _sample_ground(b_r2.x, b_r2.y) + y_offset, b_r2.y)

	_add_quad(st, va_l, va_r, vb_r, vb_l, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))


func _sample_ground(x: float, z: float) -> float:
	if _ground_height_fn.is_valid():
		return float(_ground_height_fn.call(x, z))
	return 0.0


static func _subdivide_polyline(pts: PackedVector2Array, max_step_m: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.is_empty():
		return out
	out.append(pts[0])
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var dist: float = a.distance_to(b)
		if dist < 0.15:
			continue
		var steps: int = maxi(1, int(ceil(dist / max_step_m)))
		for s: int in range(1, steps + 1):
			out.append(a.lerp(b, float(s) / float(steps)))
	return out


static func _station_right(stations: PackedVector2Array, idx: int, fallback: Vector2) -> Vector2:
	var n: int = stations.size()
	if n < 2:
		return fallback
	var d_prev: Vector2 = Vector2.ZERO
	var d_next: Vector2 = Vector2.ZERO
	if idx > 0:
		var v: Vector2 = stations[idx] - stations[idx - 1]
		if v.length_squared() > 0.0001:
			d_prev = v.normalized()
	if idx + 1 < n:
		var v2: Vector2 = stations[idx + 1] - stations[idx]
		if v2.length_squared() > 0.0001:
			d_next = v2.normalized()
	var tangent: Vector2 = d_prev + d_next
	if tangent.length_squared() < 0.0001:
		return fallback
	tangent = tangent.normalized()
	return Vector2(-tangent.y, tangent.x)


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
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_uv(uv2)
	st.add_vertex(p2)

	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv2)
	st.add_vertex(p2)
	st.set_uv(uv3)
	st.add_vertex(p3)


static func _quantize_key(p: Vector2, cell_m: float) -> String:
	return "%d_%d" % [int(round(p.x / cell_m)), int(round(p.y / cell_m))]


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
		"secondary":
			return 2
		"tertiary":
			return 2
		_:
			return 2


static func _compute_road_width(kind: String, lanes: int, road_name: String) -> float:
	var base: float = float(ROAD_WIDTH_BY_KIND.get(kind, 7.2))
	var lane_w: float = float(lanes) * LANE_WIDTH_M
	if _matches_any_token(road_name, CBD_CORE_STREET_TOKENS):
		return maxf(base, lane_w)
	return maxf(base, lane_w * 0.9)


# ---------------------------------------------------------------------------
# Procedural PBR Materials (Dark Micro-Grain Asphalt, Concrete, Planters)
# ---------------------------------------------------------------------------

static func get_asphalt_material() -> StandardMaterial3D:
	if _cached_asphalt_mat != null:
		return _cached_asphalt_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.89, 0.90)
	mat.roughness = 0.92
	mat.metallic = 0.0

	# High-frequency micro-grain aggregate noise for realistic dark asphalt.
	var grain_noise := FastNoiseLite.new()
	grain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grain_noise.frequency = 0.24
	grain_noise.fractal_octaves = 5
	grain_noise.fractal_lacunarity = 2.2
	grain_noise.seed = 5021

	var albedo_grad := Gradient.new()
	albedo_grad.set_color(0, Color(0.10, 0.105, 0.115))
	albedo_grad.set_color(1, Color(0.21, 0.215, 0.225))

	var albedo_tex := NoiseTexture2D.new()
	albedo_tex.width = 512
	albedo_tex.height = 512
	albedo_tex.seamless = true
	albedo_tex.noise = grain_noise
	albedo_tex.color_ramp = albedo_grad
	mat.albedo_texture = albedo_tex

	# Procedural PBR roughness map (micro-grain specular breakup, no plastic sheen).
	var rough_grad := Gradient.new()
	rough_grad.set_color(0, Color(0.76, 0.76, 0.76))
	rough_grad.set_color(1, Color(0.98, 0.98, 0.98))

	var rough_tex := NoiseTexture2D.new()
	rough_tex.width = 256
	rough_tex.height = 256
	rough_tex.seamless = true
	rough_tex.noise = grain_noise
	rough_tex.color_ramp = rough_grad
	mat.roughness_texture = rough_tex

	# Procedural normal map for asphalt aggregate grain.
	var norm_tex := NoiseTexture2D.new()
	norm_tex.width = 256
	norm_tex.height = 256
	norm_tex.seamless = true
	norm_tex.as_normal_map = true
	norm_tex.bump_strength = 4.8
	norm_tex.noise = grain_noise
	mat.normal_enabled = true
	mat.normal_texture = norm_tex
	mat.normal_scale = 0.75

	_cached_asphalt_mat = mat
	return mat


static func get_white_marking_material() -> StandardMaterial3D:
	if _cached_marking_white_mat != null:
		return _cached_marking_white_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.91, 0.88)
	mat.roughness = 0.68
	_cached_marking_white_mat = mat
	return mat


static func get_yellow_marking_material() -> StandardMaterial3D:
	if _cached_marking_yellow_mat != null:
		return _cached_marking_yellow_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.93, 0.74, 0.14)
	mat.roughness = 0.66
	_cached_marking_yellow_mat = mat
	return mat


static func get_sidewalk_material() -> StandardMaterial3D:
	if _cached_sidewalk_mat != null:
		return _cached_sidewalk_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.84, 0.80)
	mat.roughness = 0.88

	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	noise.fractal_octaves = 4
	noise.seed = 5022

	var grad := Gradient.new()
	grad.set_color(0, Color(0.56, 0.54, 0.50))
	grad.set_color(1, Color(0.74, 0.71, 0.66))

	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	mat.albedo_texture = tex

	var norm_tex := NoiseTexture2D.new()
	norm_tex.width = 128
	norm_tex.height = 128
	norm_tex.seamless = true
	norm_tex.as_normal_map = true
	norm_tex.bump_strength = 2.6
	norm_tex.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = norm_tex
	mat.normal_scale = 0.45

	_cached_sidewalk_mat = mat
	return mat


static func get_curb_material() -> StandardMaterial3D:
	if _cached_curb_mat != null:
		return _cached_curb_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.58, 0.56, 0.52)
	mat.roughness = 0.85
	_cached_curb_mat = mat
	return mat


static func get_planter_soil_material() -> StandardMaterial3D:
	if _cached_planter_soil_mat != null:
		return _cached_planter_soil_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.17, 0.13)
	mat.roughness = 0.96
	_cached_planter_soil_mat = mat
	return mat


static func get_palm_trunk_material() -> StandardMaterial3D:
	if _cached_palm_trunk_mat != null:
		return _cached_palm_trunk_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.34, 0.26)
	mat.roughness = 0.90
	_cached_palm_trunk_mat = mat
	return mat


static func get_palm_frond_material() -> StandardMaterial3D:
	if _cached_palm_frond_mat != null:
		return _cached_palm_frond_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.42, 0.16)
	mat.roughness = 0.78
	_cached_palm_frond_mat = mat
	return mat

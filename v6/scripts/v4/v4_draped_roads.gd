class_name V4DrapedRoads
extends RefCounted
## Greater Harare V4 Terrain-Draped Road & Traffic Robot Builder (MAP-41).
##
## Reads real OSM road polylines from each district's JSON and builds segmented,
## vertex-by-vertex terrain-draped asphalt ribbons (+0.07m above get_ground_height)
## with PBR weathered asphalt materials, dashed center lines, raised sidewalks &
## curbs on CBD and arterial avenues, and Harare traffic robots at major
## intersections. Uses cross-district spatial hashing so adjacent districts never
## create overlapping meshes, z-fighting, or doubled colliders across seams.

const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0

const ROAD_ELEVATION_OFFSET_M: float = 0.07
const ROAD_CROWN_OFFSET_M: float = 0.018
const MARKING_ELEVATION_OFFSET_M: float = 0.088
const SIDEWALK_HEIGHT_M: float = 0.19
const SIDEWALK_WIDTH_M: float = 2.1
const CURB_WIDTH_M: float = 0.22
const SKIRT_DROP_M: float = 0.22

const SEGMENT_SUBDIV_ARTERIAL_M: float = 7.0
const SEGMENT_SUBDIV_LOCAL_M: float = 10.0
const SEGMENT_DEDUP_CELL_M: float = 6.0
const INTERSECTION_CELL_M: float = 18.0
const MAX_ROBOTS_PER_DISTRICT: int = 24
const DASH_LEN_M: float = 3.2
const GAP_LEN_M: float = 4.2

const ROAD_WIDTH_BY_KIND: Dictionary = {
	"motorway": 14.0,
	"motorway_link": 8.0,
	"trunk": 13.0,
	"trunk_link": 8.0,
	"primary": 11.2,
	"primary_link": 7.5,
	"secondary": 9.4,
	"secondary_link": 7.0,
	"tertiary": 8.0,
	"tertiary_link": 6.5,
	"residential": 6.4,
	"unclassified": 6.2,
	"living_street": 5.4,
	"service": 4.4,
	"track": 3.8,
}

const ARTERIAL_KINDS: Dictionary = {
	"motorway": true,
	"trunk": true,
	"primary": true,
	"secondary": true,
}

const MAJOR_MARKED_KINDS: Dictionary = {
	"motorway": true,
	"trunk": true,
	"primary": true,
	"secondary": true,
	"tertiary": true,
}

static var _cached_asphalt_mat: StandardMaterial3D = null
static var _cached_marking_white_mat: StandardMaterial3D = null
static var _cached_marking_yellow_mat: StandardMaterial3D = null
static var _cached_sidewalk_mat: StandardMaterial3D = null
static var _cached_curb_mat: StandardMaterial3D = null
static var _cached_pole_mat: StandardMaterial3D = null
static var _cached_housing_mat: StandardMaterial3D = null
static var _cached_red_lens_mat: StandardMaterial3D = null
static var _cached_amber_lens_mat: StandardMaterial3D = null
static var _cached_green_lens_mat: StandardMaterial3D = null


static func m_per_deg_lon() -> float:
	return 111320.0 * cos(deg_to_rad(ORIGIN_LAT))


static func latlon_to_world_xz(lat: float, lon: float) -> Vector2:
	return Vector2(
		(lon - ORIGIN_LON) * m_per_deg_lon(),
		-(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	)


## Loads a district OSM JSON file and builds all terrain-draped road geometry
## under a new Node3D container. Returns a dictionary with:
##   node: Node3D
##   claimed_segments: PackedStringArray
##   claimed_intersections: PackedStringArray
##   road_count: int
##   robot_count: int
static func load_and_build_district_roads(
	district_id: String,
	json_path: String,
	ground_height_fn: Callable,
	archetype: String = "suburban",
	shared_claimed_segments: Dictionary = {},
	shared_claimed_intersections: Dictionary = {},
	build_colliders: bool = false
) -> Dictionary:
	var roads_data: Array = []
	if not json_path.is_empty() and FileAccess.file_exists(json_path):
		var txt: String = FileAccess.get_file_as_string(json_path)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			var raw_roads: Variant = (parsed as Dictionary).get("roads", [])
			if raw_roads is Array:
				roads_data = raw_roads as Array
	return build_roads_for_district(
		district_id,
		roads_data,
		ground_height_fn,
		archetype,
		shared_claimed_segments,
		shared_claimed_intersections,
		build_colliders
	)


## Builds segmented, terrain-draped asphalt ribbons, dashed centerlines,
## sidewalks/curbs, and Harare traffic robots from an OSM roads Array.
static func build_roads_for_district(
	district_id: String,
	roads_data: Array,
	ground_height_fn: Callable,
	archetype: String = "suburban",
	shared_claimed_segments: Dictionary = {},
	shared_claimed_intersections: Dictionary = {},
	build_colliders: bool = false
) -> Dictionary:
	var root := Node3D.new()
	root.name = "DrapedRoads_%s" % district_id

	var claimed_segs := PackedStringArray()
	var claimed_ints := PackedStringArray()
	var is_cbd: bool = (archetype == "cbd" or archetype == "commercial")

	if roads_data.is_empty():
		return {
			"node": root,
			"claimed_segments": claimed_segs,
			"claimed_intersections": claimed_ints,
			"road_count": 0,
			"robot_count": 0,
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

	# Track arterial node hits for Harare traffic robot intersection detection.
	# cell_key -> { "pos": Vector2, "roads": Dictionary, "dirs": Array[Vector2] }
	var intersection_hits: Dictionary = {}
	var built_roads: int = 0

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
		var lanes: int = _parse_lanes(road.get("lanes", 2))
		var width: float = _compute_road_width(kind, lanes)
		var is_arterial: bool = ARTERIAL_KINDS.has(kind)
		var has_markings: bool = MAJOR_MARKED_KINDS.has(kind)
		var double_yellow: bool = (kind == "motorway" or kind == "trunk" or lanes >= 4)
		var add_sidewalk: bool = is_cbd or is_arterial
		var subdiv_m: float = SEGMENT_SUBDIV_ARTERIAL_M if is_arterial else SEGMENT_SUBDIV_LOCAL_M

		# Convert lat/lon polyline into world XZ coordinates.
		var world_pts: PackedVector2Array = PackedVector2Array()
		for pt_var: Variant in (raw_pts as Array):
			if pt_var is Array and (pt_var as Array).size() >= 2:
				var pt_arr: Array = pt_var as Array
				var p2: Vector2 = latlon_to_world_xz(float(pt_arr[0]), float(pt_arr[1]))
				if world_pts.is_empty() or world_pts[world_pts.size() - 1].distance_squared_to(p2) > 0.25:
					world_pts.append(p2)

		if world_pts.size() < 2:
			continue

		# Register major-road vertices for traffic robot intersection detection.
		if has_markings:
			var road_id_key: String = road_name if not road_name.is_empty() else ("%s_%d" % [kind, built_roads])
			for i: int in range(world_pts.size()):
				var p: Vector2 = world_pts[i]
				var dir: Vector2 = Vector2.RIGHT
				if i + 1 < world_pts.size():
					dir = (world_pts[i + 1] - p).normalized()
				elif i > 0:
					dir = (p - world_pts[i - 1]).normalized()
				var cell_key: String = _quantize_key(p, INTERSECTION_CELL_M)
				if not intersection_hits.has(cell_key):
					intersection_hits[cell_key] = {
						"pos": p,
						"roads": {road_id_key: true},
						"dirs": [dir],
						"is_arterial": is_arterial,
					}
				else:
					var entry: Dictionary = intersection_hits[cell_key]
					(entry["roads"] as Dictionary)[road_id_key] = true
					(entry["dirs"] as Array).append(dir)
					if is_arterial:
						entry["is_arterial"] = true

		# Subdivide into terrain-conforming stations and filter deduplicated segments.
		var stations: PackedVector2Array = _subdivide_polyline(world_pts, subdiv_m)
		if stations.size() < 2:
			continue

		var road_emitted: bool = false
		var accum_dist: float = 0.0
		var half_w: float = width * 0.5

		for i: int in range(stations.size() - 1):
			var a2: Vector2 = stations[i]
			var b2: Vector2 = stations[i + 1]
			var seg_vec: Vector2 = b2 - a2
			var seg_len: float = seg_vec.length()
			if seg_len < 0.2:
				continue

			# Cross-district seam deduplication by quantized segment midpoint.
			var mid2: Vector2 = (a2 + b2) * 0.5
			var seg_key: String = _quantize_key(mid2, SEGMENT_DEDUP_CELL_M)
			if shared_claimed_segments.has(seg_key):
				accum_dist += seg_len
				continue
			shared_claimed_segments[seg_key] = district_id
			claimed_segs.append(seg_key)

			var fwd: Vector2 = seg_vec / seg_len
			var right: Vector2 = Vector2(-fwd.y, fwd.x)

			# Compute smooth mitered normals at A and B to eliminate seam cracks.
			var right_a: Vector2 = _station_right(stations, i, right)
			var right_b: Vector2 = _station_right(stations, i + 1, right)

			# Sample ground height at every left, center, and right vertex (ZERO flat planes!).
			var a_l2: Vector2 = a2 - right_a * half_w
			var a_r2: Vector2 = a2 + right_a * half_w
			var b_l2: Vector2 = b2 - right_b * half_w
			var b_r2: Vector2 = b2 + right_b * half_w

			var ya_l: float = _sample_ground(ground_height_fn, a_l2.x, a_l2.y) + ROAD_ELEVATION_OFFSET_M
			var ya_c: float = _sample_ground(ground_height_fn, a2.x, a2.y) + ROAD_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M
			var ya_r: float = _sample_ground(ground_height_fn, a_r2.x, a_r2.y) + ROAD_ELEVATION_OFFSET_M

			var yb_l: float = _sample_ground(ground_height_fn, b_l2.x, b_l2.y) + ROAD_ELEVATION_OFFSET_M
			var yb_c: float = _sample_ground(ground_height_fn, b2.x, b2.y) + ROAD_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M
			var yb_r: float = _sample_ground(ground_height_fn, b_r2.x, b_r2.y) + ROAD_ELEVATION_OFFSET_M

			var va_l := Vector3(a_l2.x, ya_l, a_l2.y)
			var va_c := Vector3(a2.x, ya_c, a2.y)
			var va_r := Vector3(a_r2.x, ya_r, a_r2.y)
			var vb_l := Vector3(b_l2.x, yb_l, b_l2.y)
			var vb_c := Vector3(b2.x, yb_c, b2.y)
			var vb_r := Vector3(b_r2.x, yb_r, b_r2.y)

			var v0: float = accum_dist / 8.0
			var v1: float = (accum_dist + seg_len) / 8.0

			# Crowned 2-strip asphalt ribbon (left half + right half).
			_add_quad(st_asphalt, va_l, va_c, vb_c, vb_l, Vector2(0.0, v0), Vector2(0.5, v0), Vector2(0.5, v1), Vector2(0.0, v1))
			_add_quad(st_asphalt, va_c, va_r, vb_r, vb_c, Vector2(0.5, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.5, v1))

			# Ground-tucked edge skirts on non-sidewalk roads so steep cross-slopes never gap.
			if not add_sidewalk:
				var va_ls := Vector3(a_l2.x, ya_l - SKIRT_DROP_M, a_l2.y)
				var vb_ls := Vector3(b_l2.x, yb_l - SKIRT_DROP_M, b_l2.y)
				var va_rs := Vector3(a_r2.x, ya_r - SKIRT_DROP_M, a_r2.y)
				var vb_rs := Vector3(b_r2.x, yb_r - SKIRT_DROP_M, b_r2.y)
				_add_quad(st_asphalt, va_ls, va_l, vb_l, vb_ls, Vector2(0.0, v0), Vector2(0.05, v0), Vector2(0.05, v1), Vector2(0.0, v1))
				_add_quad(st_asphalt, va_r, va_rs, vb_rs, vb_r, Vector2(0.95, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.95, v1))

			has_asphalt = true
			road_emitted = true

			# Dashed white centerlines or double yellow arterial medians.
			if has_markings:
				if double_yellow:
					for side_sign: float in [-1.0, 1.0]:
						var off: float = side_sign * 0.16
						var line_w: float = 0.08
						_emit_draped_stripe(
							st_yellow, a2, b2, right_a, right_b,
							off - line_w, off + line_w,
							ground_height_fn, MARKING_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M
						)
					has_yellow = true
				else:
					var cycle: float = DASH_LEN_M + GAP_LEN_M
					var phase: float = fmod(accum_dist, cycle)
					if phase < DASH_LEN_M:
						var draw_end_t: float = minf(1.0, (DASH_LEN_M - phase) / maxf(seg_len, 0.01))
						var b_dash: Vector2 = a2.lerp(b2, draw_end_t)
						_emit_draped_stripe(
							st_white, a2, b_dash, right_a, right_b,
							-0.09, 0.09,
							ground_height_fn, MARKING_ELEVATION_OFFSET_M + ROAD_CROWN_OFFSET_M
						)
						has_white = true

			# Sidewalks and raised curbs on CBD and arterial avenues.
			if add_sidewalk:
				_emit_sidewalk_and_curb(
					st_sidewalk, st_curb,
					a2, b2, right_a, right_b,
					half_w, ground_height_fn, v0, v1
				)
				has_sidewalk = true
				has_curb = true

			accum_dist += seg_len

		if road_emitted:
			built_roads += 1

	# Finalize batched meshes (1 draw call per material per district).
	if has_asphalt:
		st_asphalt.generate_normals()
		var asphalt_mesh: ArrayMesh = st_asphalt.commit()
		var mi_asphalt := MeshInstance3D.new()
		mi_asphalt.name = "AsphaltMesh"
		mi_asphalt.mesh = asphalt_mesh
		mi_asphalt.material_override = get_asphalt_material()
		mi_asphalt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi_asphalt)

		if build_colliders:
			var body := StaticBody3D.new()
			body.name = "RoadCollider"
			var col := CollisionShape3D.new()
			col.shape = asphalt_mesh.create_trimesh_shape()
			body.add_child(col)
			root.add_child(body)

	if has_white:
		st_white.generate_normals()
		var mi_white := MeshInstance3D.new()
		mi_white.name = "CenterLinesWhite"
		mi_white.mesh = st_white.commit()
		mi_white.material_override = get_white_marking_material()
		mi_white.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi_white)

	if has_yellow:
		st_yellow.generate_normals()
		var mi_yellow := MeshInstance3D.new()
		mi_yellow.name = "MedianLinesYellow"
		mi_yellow.mesh = st_yellow.commit()
		mi_yellow.material_override = get_yellow_marking_material()
		mi_yellow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi_yellow)

	if has_sidewalk:
		st_sidewalk.generate_normals()
		var mi_sw := MeshInstance3D.new()
		mi_sw.name = "SidewalksMesh"
		mi_sw.mesh = st_sidewalk.commit()
		mi_sw.material_override = get_sidewalk_material()
		mi_sw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi_sw)

	if has_curb:
		st_curb.generate_normals()
		var mi_curb := MeshInstance3D.new()
		mi_curb.name = "CurbsMesh"
		mi_curb.mesh = st_curb.commit()
		mi_curb.material_override = get_curb_material()
		mi_curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi_curb)

	# Place Harare traffic robots at major intersections (deduplicated across districts).
	var robot_count: int = 0
	var robots_root := Node3D.new()
	robots_root.name = "HarareTrafficRobots"
	for cell_key: String in intersection_hits.keys():
		if robot_count >= MAX_ROBOTS_PER_DISTRICT:
			break
		if shared_claimed_intersections.has(cell_key):
			continue
		var entry: Dictionary = intersection_hits[cell_key]
		var road_set: Dictionary = entry["roads"] as Dictionary
		if road_set.size() < 2:
			continue
		if not bool(entry.get("is_arterial", false)) and not is_cbd:
			continue

		shared_claimed_intersections[cell_key] = district_id
		claimed_ints.append(cell_key)

		var pos2: Vector2 = entry["pos"] as Vector2
		var dirs: Array = entry["dirs"] as Array
		var dir0: Vector2 = (dirs[0] as Vector2) if not dirs.is_empty() else Vector2.RIGHT
		var robot_node: Node3D = _build_harare_traffic_robot_cluster(
			pos2, dir0, ground_height_fn, robot_count
		)
		robots_root.add_child(robot_node)
		robot_count += 1

	if robot_count > 0:
		root.add_child(robots_root)
	else:
		robots_root.queue_free()

	return {
		"node": root,
		"claimed_segments": claimed_segs,
		"claimed_intersections": claimed_ints,
		"road_count": built_roads,
		"robot_count": robot_count,
	}


static func _emit_sidewalk_and_curb(
	st_sw: SurfaceTool,
	st_curb: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	right_a: Vector2,
	right_b: Vector2,
	half_w: float,
	ground_height_fn: Callable,
	v0: float,
	v1: float
) -> void:
	for side: float in [-1.0, 1.0]:
		var inner_off: float = side * half_w
		var curb_off: float = side * (half_w + CURB_WIDTH_M)
		var outer_off: float = side * (half_w + CURB_WIDTH_M + SIDEWALK_WIDTH_M)

		var a_in2: Vector2 = a2 + right_a * inner_off
		var b_in2: Vector2 = b2 + right_b * inner_off
		var a_cb2: Vector2 = a2 + right_a * curb_off
		var b_cb2: Vector2 = b2 + right_b * curb_off
		var a_out2: Vector2 = a2 + right_a * outer_off
		var b_out2: Vector2 = b2 + right_b * outer_off

		var ya_in: float = _sample_ground(ground_height_fn, a_in2.x, a_in2.y)
		var yb_in: float = _sample_ground(ground_height_fn, b_in2.x, b_in2.y)
		var ya_cb: float = _sample_ground(ground_height_fn, a_cb2.x, a_cb2.y)
		var yb_cb: float = _sample_ground(ground_height_fn, b_cb2.x, b_cb2.y)
		var ya_out: float = _sample_ground(ground_height_fn, a_out2.x, a_out2.y)
		var yb_out: float = _sample_ground(ground_height_fn, b_out2.x, b_out2.y)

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
			# Right side: road edge -> curb face -> curb top -> sidewalk top -> outer skirt
			_add_quad(st_curb, a_road_edge, a_curb_top_in, b_curb_top_in, b_road_edge, Vector2(0.0, v0), Vector2(0.2, v0), Vector2(0.2, v1), Vector2(0.0, v1))
			_add_quad(st_curb, a_curb_top_in, a_curb_top_out, b_curb_top_out, b_curb_top_in, Vector2(0.2, v0), Vector2(0.5, v0), Vector2(0.5, v1), Vector2(0.2, v1))
			_add_quad(st_sw, a_curb_top_out, a_sw_out, b_sw_out, b_curb_top_out, Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.0, v1))
			_add_quad(st_sw, a_sw_out, a_sw_skirt, b_sw_skirt, b_sw_out, Vector2(0.0, v0), Vector2(0.15, v0), Vector2(0.15, v1), Vector2(0.0, v1))
		else:
			# Left side: wind consistently so normals point UP (+Y) and outward.
			_add_quad(st_curb, a_curb_top_in, a_road_edge, b_road_edge, b_curb_top_in, Vector2(0.0, v0), Vector2(0.2, v0), Vector2(0.2, v1), Vector2(0.0, v1))
			_add_quad(st_curb, a_curb_top_out, a_curb_top_in, b_curb_top_in, b_curb_top_out, Vector2(0.2, v0), Vector2(0.5, v0), Vector2(0.5, v1), Vector2(0.2, v1))
			_add_quad(st_sw, a_sw_out, a_curb_top_out, b_curb_top_out, b_sw_out, Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.0, v1))
			_add_quad(st_sw, a_sw_skirt, a_sw_out, b_sw_out, b_sw_skirt, Vector2(0.0, v0), Vector2(0.15, v0), Vector2(0.15, v1), Vector2(0.0, v1))


static func _emit_draped_stripe(
	st: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	right_a: Vector2,
	right_b: Vector2,
	left_off: float,
	right_off: float,
	ground_height_fn: Callable,
	y_offset: float
) -> void:
	var a_l2: Vector2 = a2 + right_a * left_off
	var a_r2: Vector2 = a2 + right_a * right_off
	var b_l2: Vector2 = b2 + right_b * left_off
	var b_r2: Vector2 = b2 + right_b * right_off

	var va_l := Vector3(a_l2.x, _sample_ground(ground_height_fn, a_l2.x, a_l2.y) + y_offset, a_l2.y)
	var va_r := Vector3(a_r2.x, _sample_ground(ground_height_fn, a_r2.x, a_r2.y) + y_offset, a_r2.y)
	var vb_l := Vector3(b_l2.x, _sample_ground(ground_height_fn, b_l2.x, b_l2.y) + y_offset, b_l2.y)
	var vb_r := Vector3(b_r2.x, _sample_ground(ground_height_fn, b_r2.x, b_r2.y) + y_offset, b_r2.y)

	_add_quad(st, va_l, va_r, vb_r, vb_l, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))


## Builds a 2-pole diagonal Harare traffic robot intersection cluster
## (cantilevered steel mast, 3-aspect vertical red/amber/green head).
static func _build_harare_traffic_robot_cluster(
	center2: Vector2,
	dir: Vector2,
	ground_height_fn: Callable,
	idx: int
) -> Node3D:
	var cluster := Node3D.new()
	cluster.name = "TrafficRobot_%d" % idx
	cluster.add_to_group("v4_traffic_robots")

	var fwd: Vector2 = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	var right: Vector2 = Vector2(-fwd.y, fwd.x)
	var corner_dist: float = 7.4

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.08
	pole_mesh.bottom_radius = 0.11
	pole_mesh.height = 5.4
	pole_mesh.radial_segments = 8

	var arm_mesh := CylinderMesh.new()
	arm_mesh.top_radius = 0.055
	arm_mesh.bottom_radius = 0.07
	arm_mesh.height = 3.2
	arm_mesh.radial_segments = 6

	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.36, 1.08, 0.28)

	var lens_mesh := SphereMesh.new()
	lens_mesh.radius = 0.11
	lens_mesh.height = 0.22
	lens_mesh.radial_segments = 8
	lens_mesh.rings = 4

	var pole_mat: StandardMaterial3D = get_pole_material()
	var housing_mat: StandardMaterial3D = get_housing_material()
	var red_mat: StandardMaterial3D = get_lens_material("red")
	var amber_mat: StandardMaterial3D = get_lens_material("amber")
	var green_mat: StandardMaterial3D = get_lens_material("green")

	# Two opposing corner robots per intersection keeps draw count low while reading clearly.
	for corner_idx: int in range(2):
		var s: float = 1.0 if corner_idx == 0 else -1.0
		var c2: Vector2 = center2 + (fwd * s + right * s) * corner_dist
		var gy: float = _sample_ground(ground_height_fn, c2.x, c2.y)

		var stand := Node3D.new()
		stand.position = Vector3(c2.x, gy, c2.y)
		var yaw: float = atan2(fwd.x * -s, fwd.y * -s)
		stand.rotation.y = yaw

		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.material_override = pole_mat
		pole.position = Vector3(0.0, 2.7, 0.0)
		stand.add_child(pole)

		var arm := MeshInstance3D.new()
		arm.mesh = arm_mesh
		arm.material_override = pole_mat
		arm.rotation.z = PI * 0.5
		arm.position = Vector3(1.5, 5.15, 0.0)
		stand.add_child(arm)

		var head := MeshInstance3D.new()
		head.mesh = head_mesh
		head.material_override = housing_mat
		head.position = Vector3(2.8, 4.75, 0.0)
		stand.add_child(head)

		# Three-aspect Zimbabwe traffic robot lenses (Red top, Amber mid, Green bottom).
		var lens_specs: Array = [
			[0.32, red_mat],
			[0.0, amber_mat],
			[-0.32, green_mat],
		]
		for spec: Array in lens_specs:
			var lens := MeshInstance3D.new()
			lens.mesh = lens_mesh
			lens.material_override = spec[1] as StandardMaterial3D
			lens.position = Vector3(2.8, 4.75 + float(spec[0]), 0.13)
			stand.add_child(lens)

		cluster.add_child(stand)

	return cluster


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
	var tangent: Vector2 = (d_prev + d_next)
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


static func _sample_ground(ground_height_fn: Callable, x: float, z: float) -> float:
	if ground_height_fn.is_valid():
		return float(ground_height_fn.call(x, z))
	return 0.0


static func _quantize_key(p: Vector2, cell_m: float) -> String:
	return "%d_%d" % [int(round(p.x / cell_m)), int(round(p.y / cell_m))]


static func _parse_lanes(raw: Variant) -> int:
	if raw is int:
		return clampi(raw as int, 1, 6)
	if raw is float:
		return clampi(int(raw), 1, 6)
	var s: String = str(raw).strip_edges()
	if s.is_valid_int():
		return clampi(s.to_int(), 1, 6)
	return 2


static func _compute_road_width(kind: String, lanes: int) -> float:
	var base: float = float(ROAD_WIDTH_BY_KIND.get(kind, 6.4))
	if lanes >= 4 and base < 12.0:
		return maxf(base, float(lanes) * 3.1)
	return base


# ---------------------------------------------------------------------------
# Cached PBR Materials (weathered Harare asphalt, markings, concrete curbs)
# ---------------------------------------------------------------------------

static func get_asphalt_material() -> StandardMaterial3D:
	if _cached_asphalt_mat != null:
		return _cached_asphalt_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.24, 0.25)
	mat.roughness = 0.89
	mat.metallic = 0.0

	var disk_albedo: String = "res://assets/textures/pbr/asphalt_albedo.png"
	if ResourceLoader.exists(disk_albedo):
		mat.albedo_texture = load(disk_albedo) as Texture2D
		mat.albedo_color = Color(0.85, 0.85, 0.85)
		var disk_norm: String = "res://assets/textures/pbr/asphalt_normal.png"
		if ResourceLoader.exists(disk_norm):
			mat.normal_enabled = true
			mat.normal_texture = load(disk_norm) as Texture2D
			mat.normal_scale = 0.7
	else:
		# Procedural weathered Harare tar PBR albedo + normal map.
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.085
		noise.fractal_octaves = 4
		noise.seed = 4108

		var grad := Gradient.new()
		grad.set_color(0, Color(0.15, 0.15, 0.16))
		grad.set_color(1, Color(0.29, 0.28, 0.27))

		var tex := NoiseTexture2D.new()
		tex.width = 256
		tex.height = 256
		tex.seamless = true
		tex.noise = noise
		tex.color_ramp = grad
		mat.albedo_texture = tex

		var n_tex := NoiseTexture2D.new()
		n_tex.width = 256
		n_tex.height = 256
		n_tex.seamless = true
		n_tex.as_normal_map = true
		n_tex.bump_strength = 4.0
		n_tex.noise = noise
		mat.normal_enabled = true
		mat.normal_texture = n_tex
		mat.normal_scale = 0.65

	_cached_asphalt_mat = mat
	return mat


static func get_white_marking_material() -> StandardMaterial3D:
	if _cached_marking_white_mat != null:
		return _cached_marking_white_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.87, 0.82)
	mat.roughness = 0.72
	_cached_marking_white_mat = mat
	return mat


static func get_yellow_marking_material() -> StandardMaterial3D:
	if _cached_marking_yellow_mat != null:
		return _cached_marking_yellow_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.74, 0.16)
	mat.roughness = 0.68
	_cached_marking_yellow_mat = mat
	return mat


static func get_sidewalk_material() -> StandardMaterial3D:
	if _cached_sidewalk_mat != null:
		return _cached_sidewalk_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.65, 0.59)
	mat.roughness = 0.86
	var noise := FastNoiseLite.new()
	noise.frequency = 0.06
	noise.fractal_octaves = 3
	noise.seed = 4109
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	var grad := Gradient.new()
	grad.set_color(0, Color(0.58, 0.55, 0.50))
	grad.set_color(1, Color(0.75, 0.72, 0.66))
	tex.color_ramp = grad
	mat.albedo_texture = tex
	_cached_sidewalk_mat = mat
	return mat


static func get_curb_material() -> StandardMaterial3D:
	if _cached_curb_mat != null:
		return _cached_curb_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.54, 0.52, 0.48)
	mat.roughness = 0.84
	_cached_curb_mat = mat
	return mat


static func get_pole_material() -> StandardMaterial3D:
	if _cached_pole_mat != null:
		return _cached_pole_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.23, 0.25)
	mat.metallic = 0.65
	mat.roughness = 0.42
	_cached_pole_mat = mat
	return mat


static func get_housing_material() -> StandardMaterial3D:
	if _cached_housing_mat != null:
		return _cached_housing_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.11, 0.11, 0.12)
	mat.metallic = 0.25
	mat.roughness = 0.5
	_cached_housing_mat = mat
	return mat


static func get_lens_material(aspect: String) -> StandardMaterial3D:
	match aspect:
		"red":
			if _cached_red_lens_mat == null:
				_cached_red_lens_mat = StandardMaterial3D.new()
				_cached_red_lens_mat.albedo_color = Color(0.95, 0.15, 0.12)
				_cached_red_lens_mat.emission_enabled = true
				_cached_red_lens_mat.emission = Color(1.0, 0.18, 0.12)
				_cached_red_lens_mat.emission_energy_multiplier = 2.6
			return _cached_red_lens_mat
		"amber":
			if _cached_amber_lens_mat == null:
				_cached_amber_lens_mat = StandardMaterial3D.new()
				_cached_amber_lens_mat.albedo_color = Color(0.98, 0.68, 0.08)
				_cached_amber_lens_mat.emission_enabled = true
				_cached_amber_lens_mat.emission = Color(1.0, 0.72, 0.1)
				_cached_amber_lens_mat.emission_energy_multiplier = 1.6
			return _cached_amber_lens_mat
		_:
			if _cached_green_lens_mat == null:
				_cached_green_lens_mat = StandardMaterial3D.new()
				_cached_green_lens_mat.albedo_color = Color(0.12, 0.92, 0.36)
				_cached_green_lens_mat.emission_enabled = true
				_cached_green_lens_mat.emission = Color(0.15, 1.0, 0.4)
				_cached_green_lens_mat.emission_energy_multiplier = 2.4
			return _cached_green_lens_mat

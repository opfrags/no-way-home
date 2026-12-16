class_name V5CBDStreetscape
extends Node3D
## =============================================================================
## No Way Home — V5CBDStreetscape (V5 Subagent 7: CBD Streetscape Props & Vegetation)
## -----------------------------------------------------------------------------
## Populates Harare CBD sidewalks and medians with grounded, multi-segment
## procedural PBR streetscape props and vegetation (zero floating props,
## zero low-poly cones/cylinders):
##   - Samora Machel Ave palm trees (curved ringed trunks + layered fronds) in
##     chamfered concrete median planters
##   - Blooming Harare jacaranda trees (branching trunks + purple blossom
##     clusters) along First St / Africa Unity Square / Jason Moyo Ave
##   - Harare streetlamps (twin-arm steel poles with warm emissive lanterns)
##   - Traffic robots (red/amber/green signal heads at CBD intersections)
##   - Granite bollards (chamfered Mashonaland grey granite + reflective band)
##   - Bus/kombi shelters (steel frame, curved IBR roof, bench, route sign)
##   - Shop awnings (verandah-post-grounded striped canopies)
##   - Newspaper/vendor kiosks (corner booth, pitched roof, display rack)
##   - Street trash bins (pedestal-grounded slatted drum + domed rain hood)
## =============================================================================

const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0

const ROAD_ELEVATION_OFFSET_M: float = 0.07
const SIDEWALK_HEIGHT_M: float = 0.19
const SIDEWALK_SETBACK_EXTRA_M: float = 1.15
const AWNING_SETBACK_EXTRA_M: float = 2.05
const MIN_PROP_SEPARATION_M: float = 2.6
const INTERSECTION_SNAP_M: float = 16.0
const DEFAULT_CBD_JSON_PATH: String = "res://data/osm/cbd_core.json"

@export var auto_build_on_ready: bool = false
@export var enable_lamp_lights: bool = true
@export var streetscape_seed: int = 19800418

var _ground_height_fn: Callable = Callable()
var _built: bool = false
var _spawn_counts: Dictionary = {
	"palm_trees": 0,
	"median_planters": 0,
	"jacaranda_trees": 0,
	"streetlamps": 0,
	"traffic_robots": 0,
	"granite_bollards": 0,
	"kombi_shelters": 0,
	"shop_awnings": 0,
	"vendor_kiosks": 0,
	"trash_bins": 0,
}

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}


func _ready() -> void:
	if auto_build_on_ready and not _built:
		build_streetscape(_ground_height_fn)


func setup(ground_height_fn: Callable = Callable(), roads_data: Array = []) -> Dictionary:
	return build_streetscape(ground_height_fn, roads_data)


func get_spawn_summary() -> Dictionary:
	var summary: Dictionary = _spawn_counts.duplicate(true)
	var total: int = 0
	for k: Variant in _spawn_counts.keys():
		total += int(_spawn_counts[k])
	summary["total_props"] = total
	return summary


func build_streetscape(ground_height_fn: Callable = Callable(), roads_data: Array = []) -> Dictionary:
	_ground_height_fn = ground_height_fn
	_clear_children()
	for k: Variant in _spawn_counts.keys():
		_spawn_counts[k] = 0

	_ensure_materials()
	_ensure_meshes()

	var resolved_roads: Array = roads_data
	if resolved_roads.is_empty():
		resolved_roads = _load_cbd_roads_or_fallback()

	var rng := RandomNumberGenerator.new()
	rng.seed = streetscape_seed

	var occupied_cells: Dictionary = {}
	var containers: Dictionary = {}
	for group_name: String in [
		"SamoraPalms",
		"JacarandaTrees",
		"Streetlamps",
		"TrafficRobots",
		"GraniteBollards",
		"KombiShelters",
		"ShopAwnings",
		"VendorKiosks",
		"StreetTrashBins",
	]:
		var grp := Node3D.new()
		grp.name = group_name
		add_child(grp)
		containers[group_name] = grp

	# 1. Samora Machel Ave median planters + palm trees
	_populate_samora_palms(resolved_roads, containers["SamoraPalms"] as Node3D, occupied_cells, rng)

	# 2. Blooming Harare jacaranda trees along First St, Africa Unity Square, and Jason Moyo Ave
	_populate_jacarandas(resolved_roads, containers["JacarandaTrees"] as Node3D, occupied_cells, rng)

	# 3. CBD streetlamps along primary/secondary/tertiary & First St Mall
	_populate_streetlamps(resolved_roads, containers["Streetlamps"] as Node3D, occupied_cells, rng)

	# 4. Traffic robots at CBD intersections
	_populate_traffic_robots(resolved_roads, containers["TrafficRobots"] as Node3D, rng)

	# 5. Granite bollards along First St Mall, Africa Unity Square, and key corners
	_populate_granite_bollards(resolved_roads, containers["GraniteBollards"] as Node3D, occupied_cells)

	# 6. Bus/kombi shelters along Samora Machel, Julius Nyerere, Jason Moyo, Nelson Mandela
	_populate_kombi_shelters(resolved_roads, containers["KombiShelters"] as Node3D, occupied_cells)

	# 7. Shop awnings along First St Mall, Jason Moyo Ave, Nelson Mandela Ave
	_populate_shop_awnings(resolved_roads, containers["ShopAwnings"] as Node3D, occupied_cells, rng)

	# 8. Newspaper/vendor kiosks at busy CBD corners & First St Mall
	_populate_vendor_kiosks(resolved_roads, containers["VendorKiosks"] as Node3D, occupied_cells, rng)

	# 9. Street trash bins along sidewalks
	_populate_trash_bins(resolved_roads, containers["StreetTrashBins"] as Node3D, occupied_cells)

	_built = true
	return get_spawn_summary()


func _clear_children() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


func _sample_ground(x: float, z: float) -> float:
	if _ground_height_fn.is_valid():
		return float(_ground_height_fn.call(x, z))
	return 0.0


func _sample_sidewalk_y(x: float, z: float) -> float:
	return _sample_ground(x, z) + SIDEWALK_HEIGHT_M


func _sample_median_y(x: float, z: float) -> float:
	return _sample_ground(x, z) + ROAD_ELEVATION_OFFSET_M


static func _m_per_deg_lon() -> float:
	return 111320.0 * cos(deg_to_rad(ORIGIN_LAT))


static func _latlon_to_xz(lat: float, lon: float) -> Vector2:
	return Vector2(
		(lon - ORIGIN_LON) * _m_per_deg_lon(),
		-(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	)


func _load_cbd_roads_or_fallback() -> Array:
	if FileAccess.file_exists(DEFAULT_CBD_JSON_PATH):
		var txt: String = FileAccess.get_file_as_string(DEFAULT_CBD_JSON_PATH)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			var raw_roads: Variant = (parsed as Dictionary).get("roads", [])
			if raw_roads is Array and not (raw_roads as Array).is_empty():
				return raw_roads as Array
	return _get_fallback_cbd_roads()


static func _get_fallback_cbd_roads() -> Array:
	# Canonical Harare CBD polylines matching HarareGeo world origin (-17.8292, 31.0522).
	return [
		{
			"name": "Samora Machel Avenue",
			"kind": "trunk",
			"pts_xz": [Vector2(-620.0, -222.0), Vector2(-363.0, -286.0), Vector2(-186.0, -314.0), Vector2(48.0, -388.0), Vector2(265.0, -427.0)],
		},
		{
			"name": "First Street Mall",
			"kind": "pedestrian",
			"pts_xz": [Vector2(-327.0, -148.0), Vector2(-264.0, 102.0), Vector2(-202.0, 354.0)],
		},
		{
			"name": "First Street",
			"kind": "residential",
			"pts_xz": [Vector2(-363.0, -286.0), Vector2(-327.0, -148.0)],
		},
		{
			"name": "Jason Moyo Avenue",
			"kind": "tertiary",
			"pts_xz": [Vector2(-580.0, 220.0), Vector2(-397.0, 209.0), Vector2(-77.0, 131.0), Vector2(285.0, 41.0)],
		},
		{
			"name": "Nelson Mandela Avenue",
			"kind": "tertiary",
			"pts_xz": [Vector2(-580.0, 70.0), Vector2(-260.0, -25.0), Vector2(220.0, -148.0)],
		},
		{
			"name": "Julius Nyerere Way",
			"kind": "primary",
			"pts_xz": [Vector2(-460.0, -320.0), Vector2(-370.0, 10.0), Vector2(-280.0, 340.0)],
		},
		{
			"name": "Second Street",
			"kind": "secondary",
			"pts_xz": [Vector2(-240.0, -290.0), Vector2(-165.0, 110.0), Vector2(-115.0, 340.0)],
		},
		{
			"name": "Third Street",
			"kind": "secondary",
			"pts_xz": [Vector2(-120.0, -320.0), Vector2(-60.0, 110.0), Vector2(-15.0, 330.0)],
		},
	]


func _extract_road_xz(road: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	if road.has("pts_xz"):
		var raw_xz: Variant = road.get("pts_xz", [])
		if raw_xz is Array:
			for p: Variant in raw_xz:
				if p is Vector2:
					out.append(p as Vector2)
	elif road.has("pts"):
		var raw_pts: Variant = road.get("pts", [])
		if raw_pts is Array:
			for p: Variant in raw_pts:
				if p is Array and (p as Array).size() >= 2:
					var pair: Array = p as Array
					out.append(_latlon_to_xz(float(pair[0]), float(pair[1])))
	return out


static func _road_half_width(kind: String) -> float:
	match kind:
		"motorway", "trunk":
			return 6.5
		"primary":
			return 5.6
		"secondary":
			return 4.7
		"tertiary":
			return 4.0
		"pedestrian":
			return 4.5
		_:
			return 3.2


func _claim_spot(occupied: Dictionary, pos_xz: Vector2, min_dist: float = MIN_PROP_SEPARATION_M) -> bool:
	var cell_size: float = maxf(min_dist, 1.0)
	var cx: int = int(floor(pos_xz.x / cell_size))
	var cz: int = int(floor(pos_xz.y / cell_size))
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			var key := "%d_%d" % [cx + dx, cz + dz]
			if occupied.has(key):
				var existing: Vector2 = occupied[key] as Vector2
				if existing.distance_to(pos_xz) < min_dist:
					return false
	occupied["%d_%d" % [cx, cz]] = pos_xz
	return true


func _sample_polyline(pts: PackedVector2Array, interval_m: float, start_offset_m: float = 0.0) -> Array[Dictionary]:
	var samples: Array[Dictionary] = []
	if pts.size() < 2 or interval_m <= 0.1:
		return samples
	var accum: float = start_offset_m
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg_vec: Vector2 = b - a
		var seg_len: float = seg_vec.length()
		if seg_len < 0.2:
			continue
		var fwd: Vector2 = seg_vec / seg_len
		var right := Vector2(-fwd.y, fwd.x)
		var dist: float = accum
		while dist <= seg_len:
			var p: Vector2 = a + fwd * dist
			samples.append({"pos": p, "fwd": fwd, "right": right})
			dist += interval_m
		accum = dist - seg_len
	return samples


# =============================================================================
# POPULATORS
# =============================================================================

func _populate_samora_palms(roads: Array, parent: Node3D, occupied: Dictionary, rng: RandomNumberGenerator) -> void:
	var seen_cells: Dictionary = {}
	for r_var: Variant in roads:
		if not (r_var is Dictionary):
			continue
		var road: Dictionary = r_var as Dictionary
		var rname: String = String(road.get("name", "")).to_lower()
		if not ("samora machel" in rname):
			continue
		var pts: PackedVector2Array = _extract_road_xz(road)
		var samples: Array[Dictionary] = _sample_polyline(pts, 22.0, 8.0)
		for s: Dictionary in samples:
			var center_xz: Vector2 = s["pos"] as Vector2
			var fwd: Vector2 = s["fwd"] as Vector2
			# Deduplicate dual carriageway median so we don't double-place palms on parallel lanes
			var med_key := "%d_%d" % [int(round(center_xz.x / 18.0)), int(round(center_xz.y / 18.0))]
			if seen_cells.has(med_key):
				continue
			seen_cells[med_key] = true
			if not _claim_spot(occupied, center_xz, 6.0):
				continue

			var y: float = _sample_median_y(center_xz.x, center_xz.y)
			var yaw: float = atan2(fwd.x, fwd.y)
			_spawn_median_planter_with_palm(parent, Vector3(center_xz.x, y, center_xz.y), yaw, rng)


func _spawn_median_planter_with_palm(parent: Node3D, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var holder := Node3D.new()
	holder.name = "SamoraPalmPlanter_%d" % int(_spawn_counts["palm_trees"])
	holder.position = pos
	holder.rotation = Vector3(0.0, yaw, 0.0)
	parent.add_child(holder)

	var planter_mi := MeshInstance3D.new()
	planter_mi.mesh = _meshes["median_planter"] as Mesh
	holder.add_child(planter_mi)
	_spawn_counts["median_planters"] = int(_spawn_counts["median_planters"]) + 1

	var variant: int = rng.randi_range(0, 2)
	var palm_mi := MeshInstance3D.new()
	palm_mi.mesh = _meshes["palm_%d" % variant] as Mesh
	palm_mi.position = Vector3(0.0, 0.28, 0.0) # Planted inside planter soil bed
	palm_mi.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
	var sc: float = rng.randf_range(0.92, 1.12)
	palm_mi.scale = Vector3(sc, sc, sc)
	holder.add_child(palm_mi)
	_spawn_counts["palm_trees"] = int(_spawn_counts["palm_trees"]) + 1


func _populate_jacarandas(roads: Array, parent: Node3D, occupied: Dictionary, rng: RandomNumberGenerator) -> void:
	# First St, Jason Moyo Ave, Nelson Mandela Ave sidewalks
	for r_var: Variant in roads:
		if not (r_var is Dictionary):
			continue
		var road: Dictionary = r_var as Dictionary
		var rname: String = String(road.get("name", "")).to_lower()
		var is_target: bool = ("first street" in rname) or ("jason moyo" in rname) or ("nelson mandela" in rname) or ("third street" in rname)
		if not is_target:
			continue
		var pts: PackedVector2Array = _extract_road_xz(road)
		var half_w: float = _road_half_width(String(road.get("kind", "tertiary")))
		var setback: float = half_w + SIDEWALK_SETBACK_EXTRA_M
		var samples: Array[Dictionary] = _sample_polyline(pts, 24.0, 10.0)
		for idx: int in range(samples.size()):
			var s: Dictionary = samples[idx]
			var side: float = 1.0 if (idx % 2 == 0) else -1.0
			var pos_xz: Vector2 = (s["pos"] as Vector2) + (s["right"] as Vector2) * (side * setback)
			if not _claim_spot(occupied, pos_xz, 7.5):
				continue
			var y: float = _sample_sidewalk_y(pos_xz.x, pos_xz.y)
			_spawn_jacaranda(parent, Vector3(pos_xz.x, y, pos_xz.y), rng)

	# Africa Unity Square perimeter & inner promenade (between Jason Moyo, Nelson Mandela, Second St, Third St)
	var aus_center := Vector2(-115.0, 118.0)
	var aus_offsets: Array[Vector2] = [
		Vector2(-24.0, -18.0), Vector2(0.0, -20.0), Vector2(24.0, -18.0),
		Vector2(-26.0, 0.0), Vector2(26.0, 0.0),
		Vector2(-24.0, 18.0), Vector2(0.0, 20.0), Vector2(24.0, 18.0),
	]
	for off: Vector2 in aus_offsets:
		var p_xz: Vector2 = aus_center + off
		if _claim_spot(occupied, p_xz, 7.0):
			var y: float = _sample_sidewalk_y(p_xz.x, p_xz.y)
			_spawn_jacaranda(parent, Vector3(p_xz.x, y, p_xz.y), rng)


func _spawn_jacaranda(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var variant: int = rng.randi_range(0, 2)
	var tree_node := Node3D.new()
	tree_node.name = "Jacaranda_%d" % int(_spawn_counts["jacaranda_trees"])
	tree_node.position = pos
	tree_node.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
	var sc: float = rng.randf_range(0.9, 1.15)
	tree_node.scale = Vector3(sc, sc, sc)
	parent.add_child(tree_node)

	var mi := MeshInstance3D.new()
	mi.mesh = _meshes["jacaranda_%d" % variant] as Mesh
	tree_node.add_child(mi)
	_spawn_counts["jacaranda_trees"] = int(_spawn_counts["jacaranda_trees"]) + 1


func _populate_streetlamps(roads: Array, parent: Node3D, occupied: Dictionary, rng: RandomNumberGenerator) -> void:
	for r_var: Variant in roads:
		if not (r_var is Dictionary):
			continue
		var road: Dictionary = r_var as Dictionary
		var kind: String = String(road.get("kind", ""))
		if not (kind in ["trunk", "primary", "secondary", "tertiary", "pedestrian"]):
			continue
		var pts: PackedVector2Array = _extract_road_xz(road)
		var half_w: float = _road_half_width(kind)
		var setback: float = half_w + 0.65
		var samples: Array[Dictionary] = _sample_polyline(pts, 32.0, 5.0)
		for idx: int in range(samples.size()):
			var s: Dictionary = samples[idx]
			var side: float = 1.0 if (idx % 2 == 0) else -1.0
			var fwd: Vector2 = s["fwd"] as Vector2
			var right: Vector2 = s["right"] as Vector2
			var pos_xz: Vector2 = (s["pos"] as Vector2) + right * (side * setback)
			if not _claim_spot(occupied, pos_xz, 6.0):
				continue
			var y: float = _sample_sidewalk_y(pos_xz.x, pos_xz.y)
			var yaw: float = atan2(fwd.x, fwd.y)
			var lamp := Node3D.new()
			lamp.name = "HarareStreetlamp_%d" % int(_spawn_counts["streetlamps"])
			lamp.position = Vector3(pos_xz.x, y, pos_xz.y)
			lamp.rotation = Vector3(0.0, yaw, 0.0)
			lamp.add_to_group("harare_streetlights")
			parent.add_child(lamp)

			var mi := MeshInstance3D.new()
			mi.mesh = _meshes["streetlamp"] as Mesh
			lamp.add_child(mi)

			if enable_lamp_lights and (int(_spawn_counts["streetlamps"]) % 2 == 0) and rng.randf() < 0.75:
				var light := OmniLight3D.new()
				light.light_color = Color(1.0, 0.82, 0.52)
				light.light_energy = 1.4
				light.omni_range = 14.0
				light.omni_attenuation = 1.4
				light.position = Vector3(0.0, 5.85, 0.0)
				lamp.add_child(light)

			_spawn_counts["streetlamps"] = int(_spawn_counts["streetlamps"]) + 1


func _populate_traffic_robots(roads: Array, parent: Node3D, rng: RandomNumberGenerator) -> void:
	# Detect intersections between major CBD road segments
	var segments: Array[Dictionary] = []
	for r_var: Variant in roads:
		if not (r_var is Dictionary):
			continue
		var road: Dictionary = r_var as Dictionary
		var kind: String = String(road.get("kind", ""))
		if not (kind in ["trunk", "primary", "secondary", "tertiary"]):
			continue
		var rname: String = String(road.get("name", ""))
		var pts: PackedVector2Array = _extract_road_xz(road)
		for i: int in range(pts.size() - 1):
			var d: Vector2 = pts[i + 1] - pts[i]
			if d.length_squared() < 0.25:
				continue
			segments.append({"a": pts[i], "b": pts[i + 1], "fwd": d.normalized(), "name": rname})

	var placed_intersections: Dictionary = {}
	for i: int in range(segments.size()):
		var sa: Dictionary = segments[i]
		var a1: Vector2 = sa["a"] as Vector2
		var a2: Vector2 = sa["b"] as Vector2
		for j: int in range(i + 1, segments.size()):
			var sb: Dictionary = segments[j]
			if String(sa["name"]) == String(sb["name"]) and not String(sa["name"]).is_empty():
				continue
			var hit: Variant = Geometry2D.segment_intersects_segment(a1, a2, sb["a"] as Vector2, sb["b"] as Vector2)
			if not (hit is Vector2):
				continue
			var pa: Vector2 = hit as Vector2
			var key := "%d_%d" % [int(round(pa.x / INTERSECTION_SNAP_M)), int(round(pa.y / INTERSECTION_SNAP_M))]
			if placed_intersections.has(key):
				continue
			placed_intersections[key] = true
			var fwd: Vector2 = sa["fwd"] as Vector2
			var right := Vector2(-fwd.y, fwd.x)
			for corner_idx: int in range(2):
				var sign_a: float = 1.0 if corner_idx == 0 else -1.0
				var corner_xz: Vector2 = pa + (fwd * (6.8 * sign_a)) + (right * (6.8 * sign_a))
				var y: float = _sample_sidewalk_y(corner_xz.x, corner_xz.y)
				var yaw: float = atan2(fwd.x, fwd.y) + (PI if corner_idx == 1 else 0.0)
				var robot := Node3D.new()
				robot.name = "TrafficRobot_%d" % int(_spawn_counts["traffic_robots"])
				robot.position = Vector3(corner_xz.x, y, corner_xz.y)
				robot.rotation = Vector3(0.0, yaw, 0.0)
				robot.add_to_group("v5_traffic_robots")
				parent.add_child(robot)

				var mi := MeshInstance3D.new()
				mi.mesh = _meshes["traffic_robot_%d" % (rng.randi() % 2)] as Mesh
				robot.add_child(mi)
				_spawn_counts["traffic_robots"] = int(_spawn_counts["traffic_robots"]) + 1

func _populate_granite_bollards(roads: Array, parent: Node3D, occupied: Dictionary) -> void:
	for r_var: Variant in roads:
		if not (r_var is Dictionary):
			continue
		var road: Dictionary = r_var as Dictionary
		var rname: String = String(road.get("name", "")).to_lower()
		var is_ped_zone: bool = ("first street" in rname) or ("jason moyo" in rname)
		if not is_ped_zone:
			continue
		var pts: PackedVector2Array = _extract_road_xz(road)
		var half_w: float = _road_half_width(String(road.get("kind", "pedestrian")))
		var setback: float = half_w + 0.38
		var samples: Array[Dictionary] = _sample_polyline(pts, 7.5, 2.0)
		for s: Dictionary in samples:
			for side: float in [-1.0, 1.0]:
				var pos_xz: Vector2 = (s["pos"] as Vector2) + (s["right"] as Vector2) * (side * setback)
				if not _claim_spot(occupied, pos_xz, 2.2):
					continue
				var y: float = _sample_sidewalk_y(pos_xz.x, pos_xz.y)
				var mi := MeshInstance3D.new()
				mi.name = "GraniteBollard_%d" % int(_spawn_counts["granite_bollards"])
				mi.mesh = _meshes["granite_bollard"] as Mesh
				mi.position = Vector3(pos_xz.x, y, pos_xz.y)
				parent.add_child(mi)
				_spawn_counts["granite_bollards"] = int(_spawn_counts["granite_bollards"]) + 1


func _populate_kombi_shelters(roads: Array, parent: Node3D, occupied: Dictionary) -> void:
	for r_var: Variant in roads:
		if not (r_var is Dictionary):
			continue
		var road: Dictionary = r_var as Dictionary
		var rname: String = String(road.get("name", "")).to_lower()
		if not (("samora machel" in rname) or ("julius nyerere" in rname) or ("jason moyo" in rname) or ("nelson mandela" in rname)):
			continue
		var pts: PackedVector2Array = _extract_road_xz(road)
		var half_w: float = _road_half_width(String(road.get("kind", "tertiary")))
		var setback: float = half_w + 1.35
		var samples: Array[Dictionary] = _sample_polyline(pts, 95.0, 28.0)
		for idx: int in range(samples.size()):
			var s: Dictionary = samples[idx]
			var side: float = 1.0 if (idx % 2 == 0) else -1.0
			var fwd: Vector2 = s["fwd"] as Vector2
			var right: Vector2 = s["right"] as Vector2
			var pos_xz: Vector2 = (s["pos"] as Vector2) + right * (side * setback)
			if not _claim_spot(occupied, pos_xz, 6.5):
				continue
			var y: float = _sample_sidewalk_y(pos_xz.x, pos_xz.y)
			# Face shelter opening toward the road
			var inward: Vector2 = -right * side
			var yaw: float = atan2(inward.x, inward.y)
			var shelter := MeshInstance3D.new()
			shelter.name = "KombiShelter_%d" % int(_spawn_counts["kombi_shelters"])
			shelter.mesh = _meshes["kombi_shelter"] as Mesh
			shelter.position = Vector3(pos_xz.x, y, pos_xz.y)
			shelter.rotation = Vector3(0.0, yaw, 0.0)
			parent.add_child(shelter)
			_spawn_counts["kombi_shelters"] = int(_spawn_counts["kombi_shelters"]) + 1


func _populate_shop_awnings(roads: Array, parent: Node3D, occupied: Dictionary, rng: RandomNumberGenerator) -> void:
	for r_var: Variant in roads:
		if not (r_var is Dictionary):
			continue
		var road: Dictionary = r_var as Dictionary
		var rname: String = String(road.get("name", "")).to_lower()
		if not (("first street" in rname) or ("jason moyo" in rname) or ("nelson mandela" in rname)):
			continue
		var pts: PackedVector2Array = _extract_road_xz(road)
		var half_w: float = _road_half_width(String(road.get("kind", "tertiary")))
		var setback: float = half_w + AWNING_SETBACK_EXTRA_M
		var samples: Array[Dictionary] = _sample_polyline(pts, 18.0, 6.0)
		for idx: int in range(samples.size()):
			var s: Dictionary = samples[idx]
			var side: float = 1.0 if (idx % 2 == 0) else -1.0
			var right: Vector2 = s["right"] as Vector2
			var pos_xz: Vector2 = (s["pos"] as Vector2) + right * (side * setback)
			if not _claim_spot(occupied, pos_xz, 4.5):
				continue
			var y: float = _sample_sidewalk_y(pos_xz.x, pos_xz.y)
			var toward_road: Vector2 = -right * side
			var yaw: float = atan2(toward_road.x, toward_road.y)
			var awning := MeshInstance3D.new()
			awning.name = "ShopAwning_%d" % int(_spawn_counts["shop_awnings"])
			awning.mesh = _meshes["shop_awning_%d" % (rng.randi() % 3)] as Mesh
			awning.position = Vector3(pos_xz.x, y, pos_xz.y)
			awning.rotation = Vector3(0.0, yaw, 0.0)
			parent.add_child(awning)
			_spawn_counts["shop_awnings"] = int(_spawn_counts["shop_awnings"]) + 1


func _populate_vendor_kiosks(roads: Array, parent: Node3D, occupied: Dictionary, rng: RandomNumberGenerator) -> void:
	for r_var: Variant in roads:
		if not (r_var is Dictionary):
			continue
		var road: Dictionary = r_var as Dictionary
		var rname: String = String(road.get("name", "")).to_lower()
		if not (("first street" in rname) or ("julius nyerere" in rname) or ("jason moyo" in rname)):
			continue
		var pts: PackedVector2Array = _extract_road_xz(road)
		var half_w: float = _road_half_width(String(road.get("kind", "tertiary")))
		var setback: float = half_w + 1.45
		var samples: Array[Dictionary] = _sample_polyline(pts, 58.0, 16.0)
		for idx: int in range(samples.size()):
			var s: Dictionary = samples[idx]
			var side: float = -1.0 if (idx % 2 == 0) else 1.0
			var right: Vector2 = s["right"] as Vector2
			var pos_xz: Vector2 = (s["pos"] as Vector2) + right * (side * setback)
			if not _claim_spot(occupied, pos_xz, 4.5):
				continue
			var y: float = _sample_sidewalk_y(pos_xz.x, pos_xz.y)
			var toward_road: Vector2 = -right * side
			var yaw: float = atan2(toward_road.x, toward_road.y) + rng.randf_range(-0.12, 0.12)
			var kiosk := MeshInstance3D.new()
			kiosk.name = "VendorKiosk_%d" % int(_spawn_counts["vendor_kiosks"])
			kiosk.mesh = _meshes["vendor_kiosk"] as Mesh
			kiosk.position = Vector3(pos_xz.x, y, pos_xz.y)
			kiosk.rotation = Vector3(0.0, yaw, 0.0)
			parent.add_child(kiosk)
			_spawn_counts["vendor_kiosks"] = int(_spawn_counts["vendor_kiosks"]) + 1


func _populate_trash_bins(roads: Array, parent: Node3D, occupied: Dictionary) -> void:
	for r_var: Variant in roads:
		if not (r_var is Dictionary):
			continue
		var road: Dictionary = r_var as Dictionary
		var kind: String = String(road.get("kind", ""))
		if not (kind in ["trunk", "primary", "secondary", "tertiary", "pedestrian"]):
			continue
		var pts: PackedVector2Array = _extract_road_xz(road)
		var half_w: float = _road_half_width(kind)
		var setback: float = half_w + 0.55
		var samples: Array[Dictionary] = _sample_polyline(pts, 38.0, 14.0)
		for idx: int in range(samples.size()):
			var s: Dictionary = samples[idx]
			var side: float = -1.0 if (idx % 2 == 0) else 1.0
			var pos_xz: Vector2 = (s["pos"] as Vector2) + (s["right"] as Vector2) * (side * setback)
			if not _claim_spot(occupied, pos_xz, 3.0):
				continue
			var y: float = _sample_sidewalk_y(pos_xz.x, pos_xz.y)
			var bin := MeshInstance3D.new()
			bin.name = "TrashBin_%d" % int(_spawn_counts["trash_bins"])
			bin.mesh = _meshes["trash_bin"] as Mesh
			bin.position = Vector3(pos_xz.x, y, pos_xz.y)
			parent.add_child(bin)
			_spawn_counts["trash_bins"] = int(_spawn_counts["trash_bins"]) + 1


# =============================================================================
# PROCEDURAL PBR MATERIALS
# =============================================================================

func _ensure_materials() -> void:
	if not _mats.is_empty():
		return
	_mats["concrete"] = _make_mat(Color(0.56, 0.55, 0.52), 0.88, 0.0)
	_mats["soil"] = _make_mat(Color(0.24, 0.17, 0.11), 0.96, 0.0)
	_mats["palm_bark"] = _make_mat(Color(0.38, 0.31, 0.23), 0.90, 0.0)
	_mats["palm_crown"] = _make_mat(Color(0.34, 0.43, 0.21), 0.78, 0.0)
	_mats["palm_frond"] = _make_mat(Color(0.18, 0.41, 0.15), 0.68, 0.0, true)
	_mats["jacaranda_bark"] = _make_mat(Color(0.31, 0.25, 0.21), 0.92, 0.0)
	_mats["jacaranda_blossom_a"] = _make_mat(Color(0.49, 0.31, 0.66), 0.74, 0.0)
	_mats["jacaranda_blossom_b"] = _make_mat(Color(0.61, 0.42, 0.79), 0.72, 0.0)
	_mats["steel_dark"] = _make_mat(Color(0.14, 0.16, 0.18), 0.38, 0.78)
	_mats["steel_galv"] = _make_mat(Color(0.46, 0.49, 0.52), 0.42, 0.72)
	_mats["lamp_glow"] = _make_emissive_mat(Color(1.0, 0.88, 0.62), Color(1.0, 0.80, 0.44), 2.2)
	_mats["robot_yellow"] = _make_mat(Color(0.88, 0.68, 0.10), 0.48, 0.15)
	_mats["robot_red"] = _make_emissive_mat(Color(0.95, 0.12, 0.10), Color(1.0, 0.15, 0.10), 2.6)
	_mats["robot_amber"] = _make_emissive_mat(Color(0.98, 0.62, 0.08), Color(1.0, 0.62, 0.05), 2.2)
	_mats["robot_green"] = _make_emissive_mat(Color(0.12, 0.88, 0.34), Color(0.10, 0.95, 0.35), 2.6)
	_mats["granite"] = _make_mat(Color(0.43, 0.44, 0.46), 0.78, 0.04)
	_mats["reflective_amber"] = _make_emissive_mat(Color(0.92, 0.74, 0.18), Color(0.92, 0.72, 0.16), 0.45)
	_mats["kombi_blue"] = _make_mat(Color(0.12, 0.31, 0.55), 0.46, 0.42)
	_mats["timber_bench"] = _make_mat(Color(0.48, 0.30, 0.16), 0.82, 0.0)
	_mats["awning_green"] = _make_mat(Color(0.12, 0.38, 0.24), 0.75, 0.05, true)
	_mats["awning_burgundy"] = _make_mat(Color(0.54, 0.14, 0.18), 0.75, 0.05, true)
	_mats["awning_ochre"] = _make_mat(Color(0.76, 0.54, 0.16), 0.74, 0.05, true)
	_mats["awning_cream"] = _make_mat(Color(0.89, 0.86, 0.78), 0.78, 0.02, true)
	_mats["kiosk_green"] = _make_mat(Color(0.14, 0.42, 0.22), 0.58, 0.25)
	_mats["paper_display"] = _make_mat(Color(0.86, 0.84, 0.79), 0.82, 0.0)
	_mats["bin_green"] = _make_mat(Color(0.11, 0.34, 0.20), 0.48, 0.45)


static func _make_mat(albedo: Color, rough: float, metal: float, double_sided: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _make_emissive_mat(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.24
	m.metallic = 0.05
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m


# =============================================================================
# PROCEDURAL MULTI-SURFACE MESH BUILDERS (ZERO LOW-POLY CONES/CYLINDERS)
# =============================================================================

func _ensure_meshes() -> void:
	if not _meshes.is_empty():
		return
	_meshes["median_planter"] = _build_median_planter_mesh()
	for i: int in range(3):
		_meshes["palm_%d" % i] = _build_palm_tree_mesh(i)
		_meshes["jacaranda_%d" % i] = _build_jacaranda_tree_mesh(i)
		_meshes["shop_awning_%d" % i] = _build_shop_awning_mesh(i)
	_meshes["streetlamp"] = _build_streetlamp_mesh()
	_meshes["traffic_robot_0"] = _build_traffic_robot_mesh(0)
	_meshes["traffic_robot_1"] = _build_traffic_robot_mesh(2)
	_meshes["granite_bollard"] = _build_granite_bollard_mesh()
	_meshes["kombi_shelter"] = _build_kombi_shelter_mesh()
	_meshes["vendor_kiosk"] = _build_vendor_kiosk_mesh()
	_meshes["trash_bin"] = _build_trash_bin_mesh()


func _commit_surfaces(surface_defs: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for sdef_var: Variant in surface_defs:
		var sdef: Dictionary = sdef_var as Dictionary
		var st: SurfaceTool = sdef["st"] as SurfaceTool
		st.generate_normals()
		var arr: Array = st.commit_to_arrays()
		if arr.size() <= Mesh.ARRAY_VERTEX:
			continue
		var verts: Variant = arr[Mesh.ARRAY_VERTEX]
		if not (verts is PackedVector3Array) or (verts as PackedVector3Array).is_empty():
			continue
		var surf_idx: int = mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(surf_idx, sdef["mat"] as Material)
	return mesh


func _build_median_planter_mesh() -> ArrayMesh:
	var st_conc := SurfaceTool.new()
	st_conc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_soil := SurfaceTool.new()
	st_soil.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Chamfered concrete curb planter (2.2m x 2.2m, sunk -0.15m into roadbed, rises +0.36m)
	_add_box(st_conc, Vector3(0.0, 0.08, 0.0), Vector3(2.2, 0.46, 2.2))
	_add_box(st_conc, Vector3(0.0, 0.34, 0.0), Vector3(2.32, 0.08, 2.32))
	# Recessed dark soil bed inside planter rim
	_add_box(st_soil, Vector3(0.0, 0.32, 0.0), Vector3(1.88, 0.14, 1.88))

	return _commit_surfaces([
		{"st": st_conc, "mat": _mats["concrete"]},
		{"st": st_soil, "mat": _mats["soil"]},
	])


func _build_palm_tree_mesh(variant: int) -> ArrayMesh:
	var st_bark := SurfaceTool.new()
	st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_crown := SurfaceTool.new()
	st_crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_frond := SurfaceTool.new()
	st_frond.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Curved multi-segment palm trunk (12 radial sides, 11 rings with leaf-scar ridges)
	var lean_x: float = [-0.55, 0.42, -0.28][variant]
	var lean_z: float = [0.35, -0.45, 0.50][variant]
	var total_h: float = [6.8, 7.6, 6.2][variant]
	var rings: Array[Dictionary] = []
	var steps: int = 10
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var curve: float = sin(t * PI * 0.85)
		var pos := Vector3(lean_x * curve, -0.08 + t * total_h, lean_z * curve)
		var rad: float = lerpf(0.29, 0.15, t)
		if i % 2 == 1 and i > 0 and i < steps:
			rad *= 1.07 # Subtle palm ring scar
		rings.append({"pos": pos, "r": rad})
	_add_lofted_tube(st_bark, rings, 12, true, false)

	var top_pos: Vector3 = rings[rings.size() - 1]["pos"] as Vector3
	# Smooth green crownshaft
	var cs_rings: Array[Dictionary] = [
		{"pos": top_pos + Vector3(0.0, -0.1, 0.0), "r": 0.17},
		{"pos": top_pos + Vector3(0.0, 0.32, 0.0), "r": 0.21},
		{"pos": top_pos + Vector3(0.0, 0.65, 0.0), "r": 0.14},
	]
	_add_lofted_tube(st_crown, cs_rings, 12, false, true)

	# 16 layered arching palm fronds with central rachis + angled leaflet blades
	var frond_origin: Vector3 = top_pos + Vector3(0.0, 0.52, 0.0)
	for f: int in range(16):
		var layer: int = f / 8 # 0 = lower drooping, 1 = upper arching
		var az: float = (float(f % 8) / 8.0) * TAU + (0.39 if layer == 1 else 0.0)
		var pitch: float = 0.22 if layer == 0 else 0.58
		var flen: float = 2.45 if layer == 0 else 2.05
		_add_palm_frond(st_frond, frond_origin, az, pitch, flen)

	return _commit_surfaces([
		{"st": st_bark, "mat": _mats["palm_bark"]},
		{"st": st_crown, "mat": _mats["palm_crown"]},
		{"st": st_frond, "mat": _mats["palm_frond"]},
	])


func _add_palm_frond(st: SurfaceTool, origin: Vector3, azimuth: float, start_pitch: float, length: float) -> void:
	var dir_xz := Vector3(sin(azimuth), 0.0, cos(azimuth))
	var side_xz := Vector3(cos(azimuth), 0.0, -sin(azimuth))
	var segs: int = 6
	var prev_pt: Vector3 = origin
	for i: int in range(1, segs + 1):
		var t: float = float(i) / float(segs)
		var arch_y: float = sin(t * PI * 0.72) * (length * 0.38 * start_pitch) - (t * t * length * 0.42)
		var pt: Vector3 = origin + dir_xz * (t * length) + Vector3(0.0, arch_y, 0.0)
		var blade_w: float = sin(t * PI) * 0.42 + 0.05
		var prev_w: float = sin((float(i - 1) / float(segs)) * PI) * 0.42 + 0.04
		var drop: float = 0.08 * blade_w
		# Left leaflet wing
		_add_quad(
			st,
			prev_pt,
			pt,
			pt + side_xz * blade_w - Vector3(0.0, drop, 0.0),
			prev_pt + side_xz * prev_w - Vector3(0.0, drop, 0.0)
		)
		# Right leaflet wing
		_add_quad(
			st,
			prev_pt - side_xz * prev_w - Vector3(0.0, drop, 0.0),
			pt - side_xz * blade_w - Vector3(0.0, drop, 0.0),
			pt,
			prev_pt
		)
		prev_pt = pt


func _build_jacaranda_tree_mesh(variant: int) -> ArrayMesh:
	var st_bark := SurfaceTool.new()
	st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_blossom_a := SurfaceTool.new()
	st_blossom_a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_blossom_b := SurfaceTool.new()
	st_blossom_b.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Flared root buttress & main trunk splitting into 4 main boughs
	var trunk_h: float = [2.6, 2.9, 2.4][variant]
	_add_lofted_tube(st_bark, [
		{"pos": Vector3(0.0, -0.10, 0.0), "r": 0.42},
		{"pos": Vector3(0.04, 0.65, -0.02), "r": 0.30},
		{"pos": Vector3(-0.03, 1.55, 0.04), "r": 0.25},
		{"pos": Vector3(0.0, trunk_h, 0.0), "r": 0.22},
	], 12, true, false)

	var fork := Vector3(0.0, trunk_h - 0.12, 0.0)
	var bough_dirs: Array[Vector3] = [
		Vector3(1.15, 1.85, 0.65),
		Vector3(-1.10, 1.95, 0.72),
		Vector3(0.55, 2.05, -1.18),
		Vector3(-0.78, 1.75, -0.95),
	]
	for b_idx: int in range(bough_dirs.size()):
		var tip: Vector3 = fork + bough_dirs[b_idx]
		var mid: Vector3 = fork.lerp(tip, 0.5) + Vector3(0.0, 0.25, 0.0)
		_add_lofted_tube(st_bark, [
			{"pos": fork, "r": 0.16},
			{"pos": mid, "r": 0.11},
			{"pos": tip, "r": 0.07},
		], 10, false, true)

		# Secondary branchlet
		var sub_tip: Vector3 = mid + Vector3(bough_dirs[b_idx].z * 0.45, 0.95, -bough_dirs[b_idx].x * 0.45)
		_add_lofted_tube(st_bark, [
			{"pos": mid, "r": 0.08},
			{"pos": sub_tip, "r": 0.045},
		], 8, false, true)

		# Organic multi-lobed purple blossom clusters (subdivided UV spheres, zero cones)
		var target_st: SurfaceTool = st_blossom_a if (b_idx % 2 == 0) else st_blossom_b
		_add_ellipsoid(target_st, tip + Vector3(0.0, 0.35, 0.0), Vector3(1.65, 1.15, 1.55), 14, 9)
		_add_ellipsoid(st_blossom_b if (b_idx % 2 == 0) else st_blossom_a, sub_tip + Vector3(0.0, 0.25, 0.0), Vector3(1.25, 0.92, 1.25), 12, 8)

	# Crown centerpiece blossom cloud
	_add_ellipsoid(st_blossom_b, fork + Vector3(0.0, 2.35, 0.0), Vector3(1.95, 1.25, 1.85), 14, 9)

	return _commit_surfaces([
		{"st": st_bark, "mat": _mats["jacaranda_bark"]},
		{"st": st_blossom_a, "mat": _mats["jacaranda_blossom_a"]},
		{"st": st_blossom_b, "mat": _mats["jacaranda_blossom_b"]},
	])


func _build_streetlamp_mesh() -> ArrayMesh:
	var st_steel := SurfaceTool.new()
	st_steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_glow := SurfaceTool.new()
	st_glow.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Fluted octagonal plinth + 12-sided tapered pole sunk -0.08m into sidewalk
	_add_lofted_tube(st_steel, [
		{"pos": Vector3(0.0, -0.08, 0.0), "r": 0.19},
		{"pos": Vector3(0.0, 0.45, 0.0), "r": 0.17},
		{"pos": Vector3(0.0, 0.58, 0.0), "r": 0.105},
		{"pos": Vector3(0.0, 5.65, 0.0), "r": 0.065},
		{"pos": Vector3(0.0, 5.82, 0.0), "r": 0.09},
	], 12, true, true)

	# Twin sweeping curved swan-neck arms (+X and -X)
	for side: float in [-1.0, 1.0]:
		var arm_pts: Array[Dictionary] = []
		for i: int in range(6):
			var t: float = float(i) / 5.0
			var ax: float = side * (0.06 + t * 1.15)
			var ay: float = 5.45 + sin(t * PI * 0.72) * 0.75
			arm_pts.append({"pos": Vector3(ax, ay, 0.0), "r": lerpf(0.045, 0.032, t)})
		_add_lofted_tube(st_steel, arm_pts, 8, false, true)

		var tip_x: float = side * 1.21
		var tip_y: float = 5.45 + sin(PI * 0.72) * 0.75
		# Lantern cap hood
		_add_lofted_tube(st_steel, [
			{"pos": Vector3(tip_x, tip_y + 0.06, 0.0), "r": 0.24},
			{"pos": Vector3(tip_x, tip_y + 0.16, 0.0), "r": 0.06},
		], 10, true, true)
		# Warm emissive lantern diffuser
		_add_ellipsoid(st_glow, Vector3(tip_x, tip_y - 0.05, 0.0), Vector3(0.18, 0.12, 0.18), 10, 6)

	return _commit_surfaces([
		{"st": st_steel, "mat": _mats["steel_dark"]},
		{"st": st_glow, "mat": _mats["lamp_glow"]},
	])


func _build_traffic_robot_mesh(active_phase: int) -> ArrayMesh:
	var st_pole := SurfaceTool.new()
	st_pole.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_yellow := SurfaceTool.new()
	st_yellow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_red := SurfaceTool.new()
	st_red.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_amber := SurfaceTool.new()
	st_amber.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_green := SurfaceTool.new()
	st_green.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Grounded pole with yellow high-visibility lower bands (Harare CBD standard)
	_add_lofted_tube(st_pole, [
		{"pos": Vector3(0.0, -0.08, 0.0), "r": 0.14},
		{"pos": Vector3(0.0, 0.28, 0.0), "r": 0.12},
		{"pos": Vector3(0.0, 4.95, 0.0), "r": 0.08},
	], 12, true, true)

	_add_lofted_tube(st_yellow, [
		{"pos": Vector3(0.0, 0.35, 0.0), "r": 0.125},
		{"pos": Vector3(0.0, 0.65, 0.0), "r": 0.122},
	], 12, true, true)
	_add_lofted_tube(st_yellow, [
		{"pos": Vector3(0.0, 0.95, 0.0), "r": 0.118},
		{"pos": Vector3(0.0, 1.25, 0.0), "r": 0.115},
	], 12, true, true)

	# Cantilever mast arm
	_add_lofted_tube(st_pole, [
		{"pos": Vector3(0.0, 4.65, 0.0), "r": 0.065},
		{"pos": Vector3(-1.35, 4.82, 0.0), "r": 0.055},
		{"pos": Vector3(-2.65, 4.82, 0.0), "r": 0.048},
	], 10, false, true)

	# Dual signal heads: one on pole, one overhead on mast arm
	for head_pos: Vector3 in [Vector3(0.0, 3.05, 0.16), Vector3(-2.35, 4.28, 0.0)]:
		_add_box(st_pole, head_pos, Vector3(0.38, 1.06, 0.26))
		# Visor hoods above each lens
		for idx: int in range(3):
			var ly: float = head_pos.y + (0.31 - float(idx) * 0.31)
			_add_box(st_pole, Vector3(head_pos.x, ly + 0.11, head_pos.z + 0.17), Vector3(0.24, 0.04, 0.14))
			var lens_st: SurfaceTool = st_red if idx == 0 else (st_amber if idx == 1 else st_green)
			if idx != active_phase:
				lens_st = st_pole
			_add_ellipsoid(lens_st, Vector3(head_pos.x, ly, head_pos.z + 0.12), Vector3(0.10, 0.10, 0.06), 10, 6)

	return _commit_surfaces([
		{"st": st_pole, "mat": _mats["steel_dark"]},
		{"st": st_yellow, "mat": _mats["robot_yellow"]},
		{"st": st_red, "mat": _mats["robot_red"]},
		{"st": st_amber, "mat": _mats["robot_amber"]},
		{"st": st_green, "mat": _mats["robot_green"]},
	])


func _build_granite_bollard_mesh() -> ArrayMesh:
	var st_granite := SurfaceTool.new()
	st_granite.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_band := SurfaceTool.new()
	st_band.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Chamfered Mashonaland grey granite bollard sunk -0.08m into sidewalk
	_add_lofted_tube(st_granite, [
		{"pos": Vector3(0.0, -0.08, 0.0), "r": 0.17},
		{"pos": Vector3(0.0, 0.10, 0.0), "r": 0.165},
		{"pos": Vector3(0.0, 0.72, 0.0), "r": 0.14},
		{"pos": Vector3(0.0, 0.84, 0.0), "r": 0.115},
		{"pos": Vector3(0.0, 0.89, 0.0), "r": 0.05},
	], 8, true, true)

	# Recessed reflective amber collar band
	_add_lofted_tube(st_band, [
		{"pos": Vector3(0.0, 0.54, 0.0), "r": 0.148},
		{"pos": Vector3(0.0, 0.62, 0.0), "r": 0.145},
	], 8, false, false)

	return _commit_surfaces([
		{"st": st_granite, "mat": _mats["granite"]},
		{"st": st_band, "mat": _mats["reflective_amber"]},
	])


func _build_kombi_shelter_mesh() -> ArrayMesh:
	var st_frame := SurfaceTool.new()
	st_frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_roof := SurfaceTool.new()
	st_roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_bench := SurfaceTool.new()
	st_bench.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 4 corner posts sunk -0.08m into sidewalk
	for px: float in [-1.85, 1.85]:
		for pz: float in [-0.62, 0.62]:
			var h: float = 2.38 if pz < 0.0 else 2.55
			_add_lofted_tube(st_frame, [
				{"pos": Vector3(px, -0.08, pz), "r": 0.055},
				{"pos": Vector3(px, h, pz), "r": 0.05},
			], 10, true, true)

	# Rear windbreak slats
	for sy: float in [0.65, 1.05, 1.45, 1.85]:
		_add_box(st_frame, Vector3(0.0, sy, -0.62), Vector3(3.62, 0.18, 0.04))

	# Curved/sloped IBR roof canopy
	_add_box(st_roof, Vector3(0.0, 2.52, 0.04), Vector3(4.15, 0.08, 1.75))
	# Route/Stop sign post on right corner
	_add_lofted_tube(st_frame, [
		{"pos": Vector3(2.15, -0.08, 0.45), "r": 0.04},
		{"pos": Vector3(2.15, 2.75, 0.45), "r": 0.036},
	], 8, true, true)
	_add_box(st_roof, Vector3(2.15, 2.48, 0.45), Vector3(0.46, 0.56, 0.05))

	# Slatted timber waiting bench
	for leg_x: float in [-1.25, 0.0, 1.25]:
		_add_box(st_frame, Vector3(leg_x, 0.18, -0.25), Vector3(0.08, 0.52, 0.42))
	for slat_z: float in [-0.40, -0.25, -0.10]:
		_add_box(st_bench, Vector3(0.0, 0.46, slat_z), Vector3(3.15, 0.05, 0.11))

	return _commit_surfaces([
		{"st": st_frame, "mat": _mats["steel_dark"]},
		{"st": st_roof, "mat": _mats["kombi_blue"]},
		{"st": st_bench, "mat": _mats["timber_bench"]},
	])


func _build_shop_awning_mesh(variant: int) -> ArrayMesh:
	var st_frame := SurfaceTool.new()
	st_frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_primary := SurfaceTool.new()
	st_primary.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_stripe := SurfaceTool.new()
	st_stripe.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Grounded verandah support posts so awnings never float
	for px: float in [-2.35, 2.35]:
		_add_lofted_tube(st_frame, [
			{"pos": Vector3(px, -0.08, 0.72), "r": 0.055},
			{"pos": Vector3(px, 2.65, 0.72), "r": 0.048},
		], 10, true, true)
	_add_box(st_frame, Vector3(0.0, 2.65, 0.72), Vector3(4.85, 0.07, 0.07))

	# Sloped canopy panels with alternating cream stripes
	var panel_count: int = 8
	var total_w: float = 4.90
	var pw: float = total_w / float(panel_count)
	for i: int in range(panel_count):
		var cx: float = -total_w * 0.5 + pw * (float(i) + 0.5)
		var target_st: SurfaceTool = st_primary if (i % 2 == 0) else st_stripe
		var back_top := Vector3(cx, 3.25, -0.75)
		var front_bot := Vector3(cx, 2.68, 0.85)
		_add_quad(
			target_st,
			back_top + Vector3(-pw * 0.5, 0.0, 0.0),
			back_top + Vector3(pw * 0.5, 0.0, 0.0),
			front_bot + Vector3(pw * 0.5, 0.0, 0.0),
			front_bot + Vector3(-pw * 0.5, 0.0, 0.0)
		)
		# Front valance drop
		_add_quad(
			target_st,
			front_bot + Vector3(-pw * 0.5, 0.0, 0.0),
			front_bot + Vector3(pw * 0.5, 0.0, 0.0),
			front_bot + Vector3(pw * 0.5, -0.22, 0.0),
			front_bot + Vector3(-pw * 0.5, -0.22, 0.0)
		)

	var primary_mat: Material = _mats["awning_green"] if variant == 0 else (_mats["awning_burgundy"] if variant == 1 else _mats["awning_ochre"])
	return _commit_surfaces([
		{"st": st_frame, "mat": _mats["steel_dark"]},
		{"st": st_primary, "mat": primary_mat},
		{"st": st_stripe, "mat": _mats["awning_cream"]},
	])


func _build_vendor_kiosk_mesh() -> ArrayMesh:
	var st_body := SurfaceTool.new()
	st_body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_roof := SurfaceTool.new()
	st_roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_paper := SurfaceTool.new()
	st_paper.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Kiosk booth base sunk -0.08m into sidewalk
	_add_box(st_body, Vector3(0.0, 0.96, 0.0), Vector3(1.85, 2.08, 1.35))
	# Overhanging pitched roof
	_add_box(st_roof, Vector3(0.0, 2.12, 0.12), Vector3(2.25, 0.12, 1.85))
	# Fold-down counter ledge
	_add_box(st_roof, Vector3(0.0, 0.92, 0.84), Vector3(1.75, 0.06, 0.38))
	# Angled newspaper & magazine display stacks
	for nx: float in [-0.55, 0.0, 0.55]:
		_add_box(st_paper, Vector3(nx, 0.99, 0.84), Vector3(0.38, 0.08, 0.28))
		_add_box(st_paper, Vector3(nx, 1.48, 0.70), Vector3(0.36, 0.44, 0.05))

	return _commit_surfaces([
		{"st": st_body, "mat": _mats["kiosk_green"]},
		{"st": st_roof, "mat": _mats["steel_galv"]},
		{"st": st_paper, "mat": _mats["paper_display"]},
	])


func _build_trash_bin_mesh() -> ArrayMesh:
	var st_post := SurfaceTool.new()
	st_post.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_bin := SurfaceTool.new()
	st_bin.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Pedestal post sunk -0.08m into sidewalk
	_add_lofted_tube(st_post, [
		{"pos": Vector3(0.0, -0.08, 0.0), "r": 0.075},
		{"pos": Vector3(0.0, 0.38, 0.0), "r": 0.055},
		{"pos": Vector3(0.0, 1.18, 0.0), "r": 0.045},
	], 10, true, true)

	# 10-sided ribbed bin drum
	_add_lofted_tube(st_bin, [
		{"pos": Vector3(0.0, 0.28, 0.0), "r": 0.22},
		{"pos": Vector3(0.0, 0.82, 0.0), "r": 0.25},
		{"pos": Vector3(0.0, 0.86, 0.0), "r": 0.27},
	], 10, true, true)

	# Domed rain hood cap
	_add_lofted_tube(st_bin, [
		{"pos": Vector3(0.0, 1.04, 0.0), "r": 0.26},
		{"pos": Vector3(0.0, 1.16, 0.0), "r": 0.16},
		{"pos": Vector3(0.0, 1.21, 0.0), "r": 0.04},
	], 10, true, true)

	return _commit_surfaces([
		{"st": st_post, "mat": _mats["steel_dark"]},
		{"st": st_bin, "mat": _mats["bin_green"]},
	])


# =============================================================================
# GEOMETRY PRIMITIVE HELPERS
# =============================================================================

static func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(p1)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(p2)

	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(p3)


static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var p000 := center + Vector3(-hx, -hy, -hz)
	var p100 := center + Vector3(hx, -hy, -hz)
	var p110 := center + Vector3(hx, hy, -hz)
	var p010 := center + Vector3(-hx, hy, -hz)
	var p001 := center + Vector3(-hx, -hy, hz)
	var p101 := center + Vector3(hx, -hy, hz)
	var p111 := center + Vector3(hx, hy, hz)
	var p011 := center + Vector3(-hx, hy, hz)

	_add_quad(st, p001, p101, p111, p011) # +Z
	_add_quad(st, p100, p000, p010, p110) # -Z
	_add_quad(st, p101, p100, p110, p111) # +X
	_add_quad(st, p000, p001, p011, p010) # -X
	_add_quad(st, p011, p111, p110, p010) # +Y
	_add_quad(st, p000, p100, p101, p001) # -Y


static func _add_lofted_tube(
	st: SurfaceTool,
	rings: Array[Dictionary],
	sides: int,
	cap_bottom: bool,
	cap_top: bool
) -> void:
	if rings.size() < 2 or sides < 3:
		return
	var ring_verts: Array = []
	for i: int in range(rings.size()):
		var pos: Vector3 = rings[i]["pos"] as Vector3
		var r: float = float(rings[i]["r"])
		var tangent := Vector3.UP
		if i < rings.size() - 1:
			var d: Vector3 = (rings[i + 1]["pos"] as Vector3) - pos
			if d.length_squared() > 0.0001:
				tangent = d.normalized()
		elif i > 0:
			var d: Vector3 = pos - (rings[i - 1]["pos"] as Vector3)
			if d.length_squared() > 0.0001:
				tangent = d.normalized()
		var ref_up := Vector3.FORWARD if absf(tangent.dot(Vector3.UP)) > 0.92 else Vector3.UP
		var right: Vector3 = tangent.cross(ref_up).normalized()
		var fwd: Vector3 = right.cross(tangent).normalized()

		var verts: Array[Vector3] = []
		for s: int in range(sides):
			var ang: float = (float(s) / float(sides)) * TAU
			verts.append(pos + (right * cos(ang) + fwd * sin(ang)) * r)
		ring_verts.append(verts)

	for i: int in range(rings.size() - 1):
		var a: Array[Vector3] = ring_verts[i] as Array[Vector3]
		var b: Array[Vector3] = ring_verts[i + 1] as Array[Vector3]
		for s: int in range(sides):
			var sn: int = (s + 1) % sides
			_add_quad(st, a[s], a[sn], b[sn], b[s])

	if cap_bottom:
		var bot_pos: Vector3 = rings[0]["pos"] as Vector3
		var bot_v: Array[Vector3] = ring_verts[0] as Array[Vector3]
		for s: int in range(sides):
			var sn: int = (s + 1) % sides
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(bot_pos)
			st.set_uv(Vector2(1.0, 0.0))
			st.add_vertex(bot_v[sn])
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(bot_v[s])

	if cap_top:
		var top_idx: int = rings.size() - 1
		var top_pos: Vector3 = rings[top_idx]["pos"] as Vector3
		var top_v: Array[Vector3] = ring_verts[top_idx] as Array[Vector3]
		for s: int in range(sides):
			var sn: int = (s + 1) % sides
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(top_pos)
			st.set_uv(Vector2(0.0, 1.0))
			st.add_vertex(top_v[s])
			st.set_uv(Vector2(1.0, 1.0))
			st.add_vertex(top_v[sn])


static func _add_ellipsoid(
	st: SurfaceTool,
	center: Vector3,
	radii: Vector3,
	lon_segs: int,
	lat_segs: int
) -> void:
	for la: int in range(lat_segs):
		var phi0: float = -PI * 0.5 + (float(la) / float(lat_segs)) * PI
		var phi1: float = -PI * 0.5 + (float(la + 1) / float(lat_segs)) * PI
		for lo: int in range(lon_segs):
			var th0: float = (float(lo) / float(lon_segs)) * TAU
			var th1: float = (float(lo + 1) / float(lon_segs)) * TAU
			var p00 := center + Vector3(cos(phi0) * cos(th0) * radii.x, sin(phi0) * radii.y, cos(phi0) * sin(th0) * radii.z)
			var p10 := center + Vector3(cos(phi0) * cos(th1) * radii.x, sin(phi0) * radii.y, cos(phi0) * sin(th1) * radii.z)
			var p11 := center + Vector3(cos(phi1) * cos(th1) * radii.x, sin(phi1) * radii.y, cos(phi1) * sin(th1) * radii.z)
			var p01 := center + Vector3(cos(phi1) * cos(th0) * radii.x, sin(phi1) * radii.y, cos(phi1) * sin(th0) * radii.z)
			_add_quad(st, p00, p10, p11, p01)

extends Node
class_name HarareGPSRouter
## =============================================================================
## No Way Home — HarareGPSRouter (SYS-09)
## Converts active mission lat/lon waypoints via HarareGeo.to_world(), computes
## planar distance and compass bearing, and generates turn-by-turn Harare street
## corridor breadcrumbs across major arterial roads.
## =============================================================================

signal waypoint_changed(label: String, world_pos: Vector3)
signal route_updated(breadcrumbs: Array[Dictionary], total_distance_m: float, bearing_deg: float)
signal waypoint_reached(label: String)

## Major Harare arterial corridor intersections used for street-level GPS routing.
const CORRIDOR_NODES := [
	{"id": "africa_unity_sq", "street": "Samora Machel Ave", "lat": -17.8295, "lon": 31.0525, "neighbors": ["samora_cbd_w", "fourth_st_rank", "eastgate_cbd", "julius_nyerere_n"]},
	{"id": "samora_cbd_w", "street": "Samora Machel Ave", "lat": -17.8266, "lon": 31.0490, "neighbors": ["africa_unity_sq", "lomagundi_avondale", "julius_nyerere_n", "mazorodze_south"]},
	{"id": "fourth_st_rank", "street": "Simon Muzenda St (4th St)", "lat": -17.8290, "lon": 31.0558, "neighbors": ["africa_unity_sq", "eastgate_cbd", "enterprise_eastlea"]},
	{"id": "eastgate_cbd", "street": "Robert Mugabe Rd", "lat": -17.8316, "lon": 31.0537, "neighbors": ["africa_unity_sq", "fourth_st_rank", "seke_rd_south", "mazorodze_south"]},
	{"id": "julius_nyerere_n", "street": "Julius Nyerere Way", "lat": -17.8205, "lon": 31.0512, "neighbors": ["africa_unity_sq", "samora_cbd_w", "borrowdale_belgravia", "enterprise_eastlea"]},
	{"id": "mazorodze_south", "street": "Simon Mazorodze Rd", "lat": -17.8445, "lon": 31.0442, "neighbors": ["samora_cbd_w", "eastgate_cbd", "mbare_musika", "seke_rd_south"]},
	{"id": "mbare_musika", "street": "Mbare Musika Rd", "lat": -17.8588, "lon": 31.0385, "neighbors": ["mazorodze_south", "seke_rd_south"]},
	{"id": "seke_rd_south", "street": "Seke Rd", "lat": -17.8615, "lon": 31.0640, "neighbors": ["eastgate_cbd", "mazorodze_south", "mbare_musika", "airport_rd_junction"]},
	{"id": "airport_rd_junction", "street": "Joshua Mqabuko Nkomo Expwy", "lat": -17.9120, "lon": 31.0928, "neighbors": ["seke_rd_south"]},
	{"id": "borrowdale_belgravia", "street": "Borrowdale Rd", "lat": -17.7950, "lon": 31.0660, "neighbors": ["julius_nyerere_n", "sam_levys_village", "enterprise_highlands"]},
	{"id": "sam_levys_village", "street": "Borrowdale Rd", "lat": -17.7605, "lon": 31.0895, "neighbors": ["borrowdale_belgravia", "ridgeway_north"]},
	{"id": "enterprise_eastlea", "street": "Enterprise Rd", "lat": -17.8210, "lon": 31.0735, "neighbors": ["fourth_st_rank", "julius_nyerere_n", "enterprise_highlands"]},
	{"id": "enterprise_highlands", "street": "Enterprise Rd", "lat": -17.8065, "lon": 31.0905, "neighbors": ["enterprise_eastlea", "borrowdale_belgravia", "ridgeway_north"]},
	{"id": "ridgeway_north", "street": "Ridgeway North", "lat": -17.7985, "lon": 31.1060, "neighbors": ["enterprise_highlands", "sam_levys_village"]},
	{"id": "lomagundi_avondale", "street": "Lomagundi Rd", "lat": -17.7980, "lon": 31.0185, "neighbors": ["samora_cbd_w", "westgate_mall"]},
	{"id": "westgate_mall", "street": "Lomagundi Rd", "lat": -17.7678, "lon": 30.9738, "neighbors": ["lomagundi_avondale"]},
]

const CARDINAL_POINTS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

@export var arrival_radius_m: float = 18.0
@export var direct_route_threshold_m: float = 120.0

var has_active_waypoint: bool = false
var active_waypoint_label: String = ""
var active_waypoint_lat: float = -17.8292
var active_waypoint_lon: float = 31.0522
var active_waypoint_world: Vector3 = Vector3.ZERO

var current_distance_m: float = 0.0
var current_bearing_deg: float = 0.0
var current_route_points: PackedVector3Array = PackedVector3Array()
var current_breadcrumbs: Array[Dictionary] = []

var _corridor_cache: Dictionary = {}
var _arrival_emitted: bool = false


func _ready() -> void:
	_ensure_corridor_cache()


func bind_mission_manager(manager: MissionManager) -> void:
	if manager == null:
		return
	if not manager.stage_advanced.is_connected(_on_mission_stage_advanced):
		manager.stage_advanced.connect(_on_mission_stage_advanced)
	if not manager.mission_completed.is_connected(_on_mission_completed):
		manager.mission_completed.connect(_on_mission_completed)


func set_waypoint_latlon(lat: float, lon: float, label: String = "") -> Vector3:
	active_waypoint_lat = lat
	active_waypoint_lon = lon
	var world_pos: Vector3 = HarareGeo.to_world(lat, lon)
	set_waypoint_world(world_pos, label)
	return world_pos


func set_waypoint_from_mission_stage(stage: Dictionary) -> Vector3:
	var lat: float = float(stage.get("lat", -17.8292))
	var lon: float = float(stage.get("lon", 31.0522))
	var label: String = str(stage.get("objective", "Mission Waypoint"))
	return set_waypoint_latlon(lat, lon, label)


func set_waypoint_world(world_pos: Vector3, label: String = "") -> void:
	active_waypoint_world = world_pos
	active_waypoint_label = label if label != "" else "Waypoint"
	has_active_waypoint = true
	_arrival_emitted = false
	waypoint_changed.emit(active_waypoint_label, active_waypoint_world)


func clear_waypoint() -> void:
	has_active_waypoint = false
	active_waypoint_label = ""
	active_waypoint_world = Vector3.ZERO
	current_distance_m = 0.0
	current_bearing_deg = 0.0
	current_route_points = PackedVector3Array()
	current_breadcrumbs.clear()
	_arrival_emitted = false
	route_updated.emit(current_breadcrumbs, 0.0, 0.0)


func compute_distance(from_pos: Vector3, to_pos: Vector3) -> float:
	var delta_xz := Vector2(to_pos.x - from_pos.x, to_pos.z - from_pos.z)
	return delta_xz.length()


## Returns compass bearing in degrees [0, 360), where 0 = North (-Z) and 90 = East (+X).
func compute_bearing(from_pos: Vector3, to_pos: Vector3) -> float:
	var dx: float = to_pos.x - from_pos.x
	var dz: float = to_pos.z - from_pos.z
	if is_zero_approx(dx) and is_zero_approx(dz):
		return 0.0
	return fposmod(rad_to_deg(atan2(dx, -dz)), 360.0)


func bearing_to_cardinal(bearing_deg: float) -> String:
	var idx: int = int(floor(fposmod(bearing_deg + 22.5, 360.0) / 45.0)) % 8
	return CARDINAL_POINTS[idx]


func update_route(origin_world: Vector3) -> Array[Dictionary]:
	if not has_active_waypoint:
		current_route_points = PackedVector3Array()
		current_breadcrumbs.clear()
		current_distance_m = 0.0
		current_bearing_deg = 0.0
		return current_breadcrumbs

	_ensure_corridor_cache()
	var direct_dist: float = compute_distance(origin_world, active_waypoint_world)
	current_bearing_deg = compute_bearing(origin_world, active_waypoint_world)

	if direct_dist <= arrival_radius_m:
		current_distance_m = direct_dist
		current_route_points = PackedVector3Array([origin_world, active_waypoint_world])
		current_breadcrumbs = [{
			"position": active_waypoint_world,
			"street": active_waypoint_label,
			"maneuver": "arrive",
			"instruction": "Arrived at %s" % active_waypoint_label,
			"distance_m": direct_dist,
			"bearing_deg": current_bearing_deg,
		}]
		route_updated.emit(current_breadcrumbs, current_distance_m, current_bearing_deg)
		if not _arrival_emitted:
			_arrival_emitted = true
			waypoint_reached.emit(active_waypoint_label)
		return current_breadcrumbs

	var path_nodes: Array[Dictionary] = []
	if direct_dist > direct_route_threshold_m and not _corridor_cache.is_empty():
		var start_id: String = _find_nearest_corridor_node(origin_world)
		var end_id: String = _find_nearest_corridor_node(active_waypoint_world)
		if start_id != "" and end_id != "":
			path_nodes = _find_shortest_corridor_path(start_id, end_id)

	var points := PackedVector3Array()
	var streets: Array[String] = []
	points.append(origin_world)
	streets.append("")

	for node_info in path_nodes:
		var node_pos: Vector3 = node_info["world_pos"]
		if compute_distance(points[points.size() - 1], node_pos) > 12.0:
			points.append(node_pos)
			streets.append(str(node_info["street"]))

	if compute_distance(points[points.size() - 1], active_waypoint_world) > 4.0:
		points.append(active_waypoint_world)
		streets.append(active_waypoint_label)

	current_route_points = points
	current_breadcrumbs = _build_breadcrumbs(points, streets)
	current_distance_m = _compute_polyline_distance(points)
	if points.size() >= 2:
		current_bearing_deg = compute_bearing(points[0], points[1])

	route_updated.emit(current_breadcrumbs, current_distance_m, current_bearing_deg)
	return current_breadcrumbs


func get_next_instruction() -> String:
	if current_breadcrumbs.is_empty():
		return "No active waypoint"
	return str(current_breadcrumbs[0].get("instruction", ""))


func _ensure_corridor_cache() -> void:
	if not _corridor_cache.is_empty():
		return
	for entry in CORRIDOR_NODES:
		var node_id: String = str(entry["id"])
		var lat: float = float(entry["lat"])
		var lon: float = float(entry["lon"])
		var world_pos: Vector3 = HarareGeo.to_world(lat, lon)
		_corridor_cache[node_id] = {
			"id": node_id,
			"street": str(entry["street"]),
			"world_pos": world_pos,
			"neighbors": entry["neighbors"],
		}


func _find_nearest_corridor_node(world_pos: Vector3) -> String:
	var best_id: String = ""
	var best_dist: float = INF
	for node_id in _corridor_cache.keys():
		var info: Dictionary = _corridor_cache[node_id]
		var d: float = compute_distance(world_pos, info["world_pos"])
		if d < best_dist:
			best_dist = d
			best_id = str(node_id)
	return best_id


func _find_shortest_corridor_path(start_id: String, end_id: String) -> Array[Dictionary]:
	if start_id == end_id:
		return [_corridor_cache[start_id]]

	var dist: Dictionary = {}
	var prev: Dictionary = {}
	var unvisited: Array[String] = []

	for node_id in _corridor_cache.keys():
		var key: String = str(node_id)
		dist[key] = INF
		unvisited.append(key)
	dist[start_id] = 0.0

	while not unvisited.is_empty():
		var current_id: String = unvisited[0]
		var best_val: float = float(dist[current_id])
		for candidate_id in unvisited:
			var val: float = float(dist[candidate_id])
			if val < best_val:
				best_val = val
				current_id = candidate_id

		unvisited.erase(current_id)
		if current_id == end_id or best_val == INF:
			break

		var current_info: Dictionary = _corridor_cache[current_id]
		var current_pos: Vector3 = current_info["world_pos"]
		var neighbors: Array = current_info["neighbors"]
		for raw_neighbor in neighbors:
			var neighbor_id: String = str(raw_neighbor)
			if not _corridor_cache.has(neighbor_id):
				continue
			var neighbor_pos: Vector3 = _corridor_cache[neighbor_id]["world_pos"]
			var alt: float = best_val + compute_distance(current_pos, neighbor_pos)
			if alt < float(dist[neighbor_id]):
				dist[neighbor_id] = alt
				prev[neighbor_id] = current_id

	var reversed: Array[Dictionary] = []
	var cursor: String = end_id
	while cursor != "":
		if _corridor_cache.has(cursor):
			reversed.append(_corridor_cache[cursor])
		if cursor == start_id:
			break
		cursor = str(prev.get(cursor, ""))

	reversed.reverse()
	return reversed


func _build_breadcrumbs(points: PackedVector3Array, streets: Array[String]) -> Array[Dictionary]:
	var crumbs: Array[Dictionary] = []
	if points.size() < 2:
		return crumbs

	var prev_bearing: float = compute_bearing(points[0], points[1])
	for i in range(1, points.size()):
		var seg_start: Vector3 = points[i - 1]
		var seg_end: Vector3 = points[i]
		var seg_dist: float = compute_distance(seg_start, seg_end)
		var seg_bearing: float = compute_bearing(seg_start, seg_end)
		var street_name: String = streets[i] if i < streets.size() and streets[i] != "" else "Harare Road"
		var is_last: bool = (i == points.size() - 1)

		var maneuver: String = "continue"
		var instruction: String = ""
		if i == 1 and not is_last:
			maneuver = "depart"
			instruction = "Head %s toward %s" % [bearing_to_cardinal(seg_bearing), street_name]
		elif is_last:
			maneuver = "arrive"
			instruction = "Arrive at %s (%dm)" % [active_waypoint_label, int(round(seg_dist))]
		else:
			var turn_delta: float = _signed_angle_delta(prev_bearing, seg_bearing)
			maneuver = _classify_turn(turn_delta)
			instruction = _format_turn_instruction(maneuver, street_name)

		crumbs.append({
			"position": seg_end,
			"street": street_name,
			"maneuver": maneuver,
			"instruction": instruction,
			"distance_m": seg_dist,
			"bearing_deg": seg_bearing,
		})
		prev_bearing = seg_bearing

	return crumbs


func _signed_angle_delta(from_deg: float, to_deg: float) -> float:
	return fposmod(to_deg - from_deg + 180.0, 360.0) - 180.0


func _classify_turn(delta_deg: float) -> String:
	var abs_delta: float = absf(delta_deg)
	if abs_delta < 20.0:
		return "continue"
	if abs_delta > 150.0:
		return "u_turn"
	if abs_delta < 55.0:
		return "slight_right" if delta_deg > 0.0 else "slight_left"
	return "turn_right" if delta_deg > 0.0 else "turn_left"


func _format_turn_instruction(maneuver: String, street_name: String) -> String:
	match maneuver:
		"turn_left":
			return "Turn left onto %s" % street_name
		"turn_right":
			return "Turn right onto %s" % street_name
		"slight_left":
			return "Keep left onto %s" % street_name
		"slight_right":
			return "Keep right onto %s" % street_name
		"u_turn":
			return "Make a U-turn toward %s" % street_name
		_:
			return "Continue on %s" % street_name


func _compute_polyline_distance(points: PackedVector3Array) -> float:
	var total: float = 0.0
	for i in range(1, points.size()):
		total += compute_distance(points[i - 1], points[i])
	return total


func _on_mission_stage_advanced(_mission_id: String, _stage_index: int, objective: String, waypoint: Vector3) -> void:
	set_waypoint_world(waypoint, objective)


func _on_mission_completed(_mission_id: String) -> void:
	clear_waypoint()

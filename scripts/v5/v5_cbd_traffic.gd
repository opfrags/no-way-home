class_name V5CBDTraffic
extends Node3D
## =============================================================================
## No Way Home (V5) — Subagent 1: Harare CBD Living Road Traffic System
## =============================================================================
## Populates Harare CBD streets (Samora Machel Ave, Julius Nyerere Way,
## Jason Moyo Ave, Nelson Mandela Ave, Robert Mugabe Rd, Sam Nujoma St,
## Fourth St, Leopold Takawira St, George Silundika Ave, Kwame Nkrumah Ave)
## with 56 detailed multi-part vehicles:
##   - 14 Harare commuter kombis (white/blue stripe liveries + roof racks)
##   -  6 ZUPCO transit buses (white/green/gold livery + roof AC pods)
##   - 10 Harare yellow/white taxis (glowing TAXI roof sign)
##   - 12 Sedans & Toyota Hilux pickups (flatbed + roll bar)
##   - 14 Parked curb-bay vehicles (StaticBody3D colliders)
##
## Features:
##   - Real OSM polyline lane following from res://data/osm/cbd_core.json
##     (Zimbabwe Left-Hand Traffic lane offsets + fallback arterial loops)
##   - Smooth corner turning, wheel rotation, and headway yielding
##   - Emissive headlight & taillight materials
##   - CharacterBody3D colliders on moving traffic & StaticBody3D on parked cars
## =============================================================================

signal traffic_ready(summary: Dictionary)

const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0
const DEFAULT_CBD_JSON_PATH: String = "res://data/osm/cbd_core.json"

## Road surface height offset matching V5CBDUrbanGround / V5CBDRoads
const ROAD_SURFACE_Y_OFFSET: float = 0.085
const LHT_LANE_OFFSET_M: float = 1.95
const TURN_SMOOTH_SPEED: float = 5.5
const HEADWAY_MIN_DIST_M: float = 9.5

const TARGET_MOVING_KOMBIS: int = 14
const TARGET_MOVING_ZUPCO: int = 6
const TARGET_MOVING_TAXIS: int = 10
const TARGET_MOVING_SEDANS: int = 6
const TARGET_MOVING_HILUX: int = 6
const TARGET_PARKED_VEHICLES: int = 14

const DRIVABLE_KINDS: Dictionary = {
	"motorway": true,
	"trunk": true,
	"primary": true,
	"secondary": true,
	"tertiary": true,
	"residential": true,
}

const PRIORITY_CBD_STREETS: Array[String] = [
	"samora machel",
	"julius nyerere",
	"jason moyo",
	"nelson mandela",
	"robert mugabe",
	"sam nujoma",
	"fourth street",
	"muzenda",
	"leopold takawira",
	"george silundika",
	"kwame nkrumah",
	"kenneth kaunda",
]

@export var auto_build_on_ready: bool = true
@export var enable_movement: bool = true

var _ground_height_fn: Callable = Callable()
var _routes: Array[Dictionary] = []
var _moving_agents: Array[Dictionary] = []
var _parked_nodes: Array[StaticBody3D] = []
var _summary: Dictionary = {}
var _rng := RandomNumberGenerator.new()

## Shared PBR materials (cached per instance for minimal draw-call overhead)
var _mat_tire: StandardMaterial3D = null
var _mat_rim: StandardMaterial3D = null
var _mat_glass: StandardMaterial3D = null
var _mat_bumper: StandardMaterial3D = null
var _mat_chrome: StandardMaterial3D = null
var _mat_headlight: StandardMaterial3D = null
var _mat_taillight: StandardMaterial3D = null
var _mat_taxi_sign: StandardMaterial3D = null
var _mat_white: StandardMaterial3D = null
var _mat_kombi_blue: StandardMaterial3D = null
var _mat_kombi_stripe_red: StandardMaterial3D = null
var _mat_kombi_stripe_gold: StandardMaterial3D = null
var _mat_zupco_green: StandardMaterial3D = null
var _mat_zupco_gold: StandardMaterial3D = null
var _mat_taxi_yellow: StandardMaterial3D = null
var _mat_bed_liner: StandardMaterial3D = null
var _body_palette: Array[StandardMaterial3D] = []


func _ready() -> void:
	_rng.seed = 20260418
	if auto_build_on_ready and _moving_agents.is_empty() and _parked_nodes.is_empty():
		build_traffic()


func setup(
	ground_height_fn: Callable = Callable(),
	json_path: String = DEFAULT_CBD_JSON_PATH
) -> Dictionary:
	return build_traffic(ground_height_fn, json_path)


func build_traffic(
	ground_height_fn: Callable = Callable(),
	json_path: String = DEFAULT_CBD_JSON_PATH
) -> Dictionary:
	_ground_height_fn = ground_height_fn
	_rng.seed = 20260418
	_clear_traffic()
	_ensure_materials()
	_build_cbd_routes(json_path)

	var moving_root := Node3D.new()
	moving_root.name = "MovingTraffic"
	add_child(moving_root)

	var parked_root := Node3D.new()
	parked_root.name = "ParkedCurbVehicles"
	add_child(parked_root)

	var counts: Dictionary = {
		"kombis": 0,
		"zupco_buses": 0,
		"taxis": 0,
		"sedans": 0,
		"hilux_pickups": 0,
		"parked": 0,
	}

	var spawn_plan: Array[String] = []
	for _i in range(TARGET_MOVING_KOMBIS):
		spawn_plan.append("kombi")
	for _i in range(TARGET_MOVING_ZUPCO):
		spawn_plan.append("zupco")
	for _i in range(TARGET_MOVING_TAXIS):
		spawn_plan.append("taxi")
	for _i in range(TARGET_MOVING_SEDANS):
		spawn_plan.append("sedan")
	for _i in range(TARGET_MOVING_HILUX):
		spawn_plan.append("hilux")

	var route_count: int = _routes.size()
	if route_count > 0:
		for idx: int in range(spawn_plan.size()):
			var vtype: String = spawn_plan[idx]
			var route_idx: int = idx % route_count
			var route: Dictionary = _routes[route_idx]
			var total_len: float = float(route["total_len"])
			if total_len < 12.0:
				continue
			# Distribute evenly along each route to avoid initial bunching
			var slot_on_route: int = int(idx / route_count)
			var start_dist: float = fmod(float(slot_on_route) * 42.0 + _rng.randf_range(0.0, 14.0), total_len)
			var direction: int = 1 if (idx % 2 == 0) else -1
			var agent: Dictionary = _spawn_moving_vehicle(moving_root, vtype, idx, route_idx, start_dist, direction)
			_moving_agents.append(agent)
			match vtype:
				"kombi":
					counts["kombis"] = int(counts["kombis"]) + 1
				"zupco":
					counts["zupco_buses"] = int(counts["zupco_buses"]) + 1
				"taxi":
					counts["taxis"] = int(counts["taxis"]) + 1
				"sedan":
					counts["sedans"] = int(counts["sedans"]) + 1
				"hilux":
					counts["hilux_pickups"] = int(counts["hilux_pickups"]) + 1

	# Spawn parked vehicles along real CBD curb bays
	counts["parked"] = _spawn_parked_curb_vehicles(parked_root, TARGET_PARKED_VEHICLES)

	var total_vehicles: int = _moving_agents.size() + _parked_nodes.size()
	_summary = {
		"total_vehicles": total_vehicles,
		"moving_vehicles": _moving_agents.size(),
		"parked_vehicles": _parked_nodes.size(),
		"route_count": _routes.size(),
		"breakdown": counts,
	}
	traffic_ready.emit(_summary)
	return _summary


func get_vehicle_count() -> int:
	return _moving_agents.size() + _parked_nodes.size()


func get_traffic_summary() -> Dictionary:
	return _summary


func _physics_process(delta: float) -> void:
	if not enable_movement or _moving_agents.is_empty() or _routes.is_empty():
		return

	var clamped_dt: float = minf(delta, 0.05)

	for i: int in range(_moving_agents.size()):
		var agent: Dictionary = _moving_agents[i]
		var body: CharacterBody3D = agent["body"] as CharacterBody3D
		if not is_instance_valid(body):
			continue

		var route_idx: int = int(agent["route_idx"])
		var route: Dictionary = _routes[route_idx]
		var total_len: float = float(route["total_len"])
		var base_speed: float = float(agent["speed"])
		var cur_dist: float = float(agent["dist"])
		var dir_sign: int = int(agent["dir"])

		# Simple headway yielding: slow down if another vehicle on same route & direction is close ahead
		var speed_factor: float = 1.0
		for j: int in range(_moving_agents.size()):
			if i == j:
				continue
			var other: Dictionary = _moving_agents[j]
			if int(other["route_idx"]) != route_idx or int(other["dir"]) != dir_sign:
				continue
			var other_dist: float = float(other["dist"])
			var ahead: float = (other_dist - cur_dist) * float(dir_sign)
			if ahead < 0.0:
				ahead += total_len
			if ahead > 0.1 and ahead < HEADWAY_MIN_DIST_M:
				speed_factor = minf(speed_factor, clampf((ahead - 4.5) / (HEADWAY_MIN_DIST_M - 4.5), 0.12, 1.0))

		var active_speed: float = base_speed * speed_factor
		cur_dist += active_speed * clamped_dt * float(dir_sign)
		# Ping-pong / loop smoothly along route
		if cur_dist >= total_len:
			cur_dist = fmod(cur_dist, total_len)
		elif cur_dist < 0.0:
			cur_dist = fmod(cur_dist + total_len * 4.0, total_len)
		agent["dist"] = cur_dist

		var sample: Dictionary = _sample_route_pose(route, cur_dist, dir_sign)
		var target_pos_xz: Vector2 = sample["pos"] as Vector2
		var target_fwd: Vector2 = sample["fwd"] as Vector2
		var gy: float = _sample_ground(target_pos_xz.x, target_pos_xz.y) + ROAD_SURFACE_Y_OFFSET

		var target_yaw: float = atan2(target_fwd.x, target_fwd.y)
		var cur_yaw: float = float(agent["yaw"])
		cur_yaw = lerp_angle(cur_yaw, target_yaw, clampf(TURN_SMOOTH_SPEED * clamped_dt, 0.0, 1.0))
		agent["yaw"] = cur_yaw

		body.global_position = Vector3(target_pos_xz.x, gy, target_pos_xz.y)
		body.rotation = Vector3(0.0, cur_yaw, 0.0)

		# Spin wheels proportionally to linear travel
		var wheel_radius: float = float(agent["wheel_radius"])
		var spin_step: float = (active_speed * clamped_dt) / maxf(wheel_radius, 0.2)
		var wheels: Array = agent["wheels"] as Array
		for w_var: Variant in wheels:
			if w_var is Node3D and is_instance_valid(w_var as Node3D):
				(w_var as Node3D).rotate_x(spin_step)


# ---------------------------------------------------------------------------
# OSM CBD Route Extraction & Lane Sampling (Zimbabwe Left-Hand Traffic)
# ---------------------------------------------------------------------------

static func _m_per_deg_lon() -> float:
	return 111320.0 * cos(deg_to_rad(ORIGIN_LAT))


static func _latlon_to_world_xz(lat: float, lon: float) -> Vector2:
	return Vector2(
		(lon - ORIGIN_LON) * _m_per_deg_lon(),
		-(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	)


func _build_cbd_routes(json_path: String) -> void:
	_routes.clear()

	if not json_path.is_empty() and FileAccess.file_exists(json_path):
		var txt: String = FileAccess.get_file_as_string(json_path)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			var raw_roads: Variant = (parsed as Dictionary).get("roads", [])
			if raw_roads is Array:
				for road_var: Variant in (raw_roads as Array):
					if not (road_var is Dictionary):
						continue
					var road: Dictionary = road_var as Dictionary
					var kind: String = str(road.get("kind", "")).to_lower()
					if not DRIVABLE_KINDS.has(kind):
						continue
					var rname: String = str(road.get("name", ""))
					var is_priority: bool = _matches_priority_street(rname)
					if not is_priority and kind != "primary" and kind != "trunk":
						continue
					var raw_pts: Variant = road.get("pts", [])
					if not (raw_pts is Array) or (raw_pts as Array).size() < 2:
						continue
					var pts := PackedVector2Array()
					for pt_var: Variant in (raw_pts as Array):
						if pt_var is Array and (pt_var as Array).size() >= 2:
							var arr: Array = pt_var as Array
							var p2: Vector2 = _latlon_to_world_xz(float(arr[0]), float(arr[1]))
							# Keep within CBD core window
							if absf(p2.x) <= 850.0 and p2.y >= -650.0 and p2.y <= 800.0:
								if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(p2) > 4.0:
									pts.append(p2)
					if pts.size() >= 2:
						var route: Dictionary = _compile_route(rname if not rname.is_empty() else kind, pts)
						if float(route["total_len"]) >= 65.0:
							_routes.append(route)
					if _routes.size() >= 24:
						break

	# Fallback canonical Harare CBD arterial routes if OSM JSON is missing or sparse
	if _routes.size() < 6:
		var fallback_defs: Array[Dictionary] = [
			{"name": "Samora Machel Ave", "pts": PackedVector2Array([Vector2(-760.0, -285.0), Vector2(760.0, -285.0)])},
			{"name": "Kwame Nkrumah Ave", "pts": PackedVector2Array([Vector2(-700.0, -185.0), Vector2(700.0, -185.0)])},
			{"name": "Nelson Mandela Ave", "pts": PackedVector2Array([Vector2(-700.0, -55.0), Vector2(680.0, -55.0)])},
			{"name": "Jason Moyo Ave", "pts": PackedVector2Array([Vector2(-720.0, 155.0), Vector2(680.0, 155.0)])},
			{"name": "Robert Mugabe Rd", "pts": PackedVector2Array([Vector2(-760.0, 315.0), Vector2(760.0, 315.0)])},
			{"name": "Julius Nyerere Way", "pts": PackedVector2Array([Vector2(-500.0, -560.0), Vector2(-500.0, 660.0)])},
			{"name": "Sam Nujoma St", "pts": PackedVector2Array([Vector2(-45.0, -520.0), Vector2(-45.0, 560.0)])},
			{"name": "Fourth St (S.V. Muzenda)", "pts": PackedVector2Array([Vector2(275.0, -520.0), Vector2(275.0, 560.0)])},
		]
		for fdef: Dictionary in fallback_defs:
			_routes.append(_compile_route(str(fdef["name"]), fdef["pts"] as PackedVector2Array))


func _compile_route(route_name: String, pts: PackedVector2Array) -> Dictionary:
	var cum := PackedFloat32Array([0.0])
	var total: float = 0.0
	for i: int in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
		cum.append(total)
	return {
		"name": route_name,
		"pts": pts,
		"cum": cum,
		"total_len": total,
	}


func _sample_route_pose(route: Dictionary, dist: float, dir_sign: int) -> Dictionary:
	var pts: PackedVector2Array = route["pts"] as PackedVector2Array
	var cum: PackedFloat32Array = route["cum"] as PackedFloat32Array
	var total: float = float(route["total_len"])
	var d: float = clampf(dist, 0.0, maxf(total - 0.01, 0.0))

	var seg_i: int = 0
	for i: int in range(cum.size() - 1):
		if d >= cum[i] and d <= cum[i + 1]:
			seg_i = i
			break

	var a: Vector2 = pts[seg_i]
	var b: Vector2 = pts[mini(seg_i + 1, pts.size() - 1)]
	var seg_len: float = maxf(cum[seg_i + 1] - cum[seg_i], 0.001)
	var t: float = clampf((d - cum[seg_i]) / seg_len, 0.0, 1.0)
	var center_p: Vector2 = a.lerp(b, t)
	var fwd: Vector2 = (b - a).normalized()
	if dir_sign < 0:
		fwd = -fwd
	# Zimbabwe Left-Hand Traffic: shift to the LEFT of travel direction
	var left_vec := Vector2(fwd.y, -fwd.x)
	var lane_p: Vector2 = center_p + left_vec * LHT_LANE_OFFSET_M
	return {
		"pos": lane_p,
		"fwd": fwd,
	}


static func _matches_priority_street(road_name: String) -> bool:
	var lower: String = road_name.to_lower()
	for tok: String in PRIORITY_CBD_STREETS:
		if lower.contains(tok):
			return true
	return false


func _sample_ground(x: float, z: float) -> float:
	if _ground_height_fn.is_valid():
		var v: Variant = _ground_height_fn.call(x, z)
		if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
			var fv: float = float(v)
			if is_finite(fv):
				return fv
	return 0.0


# ---------------------------------------------------------------------------
# Spawning Moving Traffic (CharacterBody3D) & Parked Vehicles (StaticBody3D)
# ---------------------------------------------------------------------------

func _spawn_moving_vehicle(
	parent: Node3D,
	vtype: String,
	idx: int,
	route_idx: int,
	start_dist: float,
	dir_sign: int
) -> Dictionary:
	var body := CharacterBody3D.new()
	body.name = "Traffic_%s_%02d" % [vtype.capitalize(), idx]
	body.collision_layer = 2
	body.collision_mask = 1 | 2

	var spec: Dictionary = _build_vehicle_geometry(body, vtype, idx)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var col_size: Vector3 = spec["col_size"] as Vector3
	box.size = col_size
	col.shape = box
	col.position = Vector3(0.0, col_size.y * 0.5 + 0.15, 0.0)
	body.add_child(col)

	var route: Dictionary = _routes[route_idx]
	var pose: Dictionary = _sample_route_pose(route, start_dist, dir_sign)
	var p2: Vector2 = pose["pos"] as Vector2
	var fwd: Vector2 = pose["fwd"] as Vector2
	var yaw: float = atan2(fwd.x, fwd.y)
	var gy: float = _sample_ground(p2.x, p2.y) + ROAD_SURFACE_Y_OFFSET

	body.position = Vector3(p2.x, gy, p2.y)
	body.rotation = Vector3(0.0, yaw, 0.0)
	parent.add_child(body)

	var speed: float = 9.5
	match vtype:
		"zupco":
			speed = _rng.randf_range(6.8, 8.8)
		"kombi":
			speed = _rng.randf_range(9.5, 13.0)
		"taxi":
			speed = _rng.randf_range(9.0, 12.2)
		"hilux":
			speed = _rng.randf_range(8.8, 11.8)
		_:
			speed = _rng.randf_range(8.5, 11.5)

	return {
		"body": body,
		"type": vtype,
		"route_idx": route_idx,
		"dist": start_dist,
		"dir": dir_sign,
		"speed": speed,
		"yaw": yaw,
		"wheels": spec["wheels"],
		"wheel_radius": float(spec["wheel_radius"]),
	}


func _spawn_parked_curb_vehicles(parent: Node3D, count: int) -> int:
	var spawned: int = 0
	var parked_types: Array[String] = ["sedan", "hilux", "taxi", "kombi", "sedan", "hilux"]
	if _routes.is_empty():
		return 0

	for i: int in range(count):
		var route_idx: int = (i * 3) % _routes.size()
		var route: Dictionary = _routes[route_idx]
		var total_len: float = float(route["total_len"])
		if total_len < 30.0:
			continue
		var dist: float = clampf(18.0 + float((i * 29) % int(maxf(total_len - 36.0, 10.0))), 10.0, total_len - 10.0)
		var dir_sign: int = 1 if (i % 2 == 0) else -1
		var pose: Dictionary = _sample_route_pose(route, dist, dir_sign)
		var lane_p: Vector2 = pose["pos"] as Vector2
		var fwd: Vector2 = pose["fwd"] as Vector2
		# Push outward toward the left curb bay (+2.25m from travel lane)
		var left_vec := Vector2(fwd.y, -fwd.x)
		var bay_p: Vector2 = lane_p + left_vec * 2.25
		var gy: float = _sample_ground(bay_p.x, bay_p.y) + ROAD_SURFACE_Y_OFFSET

		var vtype: String = parked_types[i % parked_types.size()]
		var sb := StaticBody3D.new()
		sb.name = "Parked_%s_%02d" % [vtype.capitalize(), i]
		sb.collision_layer = 1 | 2
		sb.collision_mask = 0

		var spec: Dictionary = _build_vehicle_geometry(sb, vtype, 100 + i)
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var col_size: Vector3 = spec["col_size"] as Vector3
		box.size = col_size
		col.shape = box
		col.position = Vector3(0.0, col_size.y * 0.5 + 0.15, 0.0)
		sb.add_child(col)

		sb.position = Vector3(bay_p.x, gy, bay_p.y)
		sb.rotation = Vector3(0.0, atan2(fwd.x, fwd.y), 0.0)
		parent.add_child(sb)
		_parked_nodes.append(sb)
		spawned += 1

	return spawned


# ---------------------------------------------------------------------------
# Detailed Multi-Part Harare Vehicle Builders (+Z = Forward)
# ---------------------------------------------------------------------------

func _build_vehicle_geometry(root_node: Node3D, vtype: String, variant_idx: int) -> Dictionary:
	match vtype:
		"kombi":
			return _build_harare_kombi(root_node, variant_idx)
		"zupco":
			return _build_zupco_bus(root_node)
		"taxi":
			return _build_harare_taxi(root_node)
		"hilux":
			return _build_hilux_pickup(root_node, variant_idx)
		_:
			return _build_sedan(root_node, variant_idx)


func _build_harare_kombi(root_node: Node3D, variant_idx: int) -> Dictionary:
	# Iconic white/blue Harare commuter omnibus (Toyota HiAce style) + roof rack + stripes
	var stripe_mat: StandardMaterial3D = _mat_kombi_blue
	if variant_idx % 3 == 1:
		stripe_mat = _mat_kombi_stripe_red
	elif variant_idx % 3 == 2:
		stripe_mat = _mat_kombi_stripe_gold

	# Lower body & upper van cabin
	_add_box(root_node, Vector3(1.76, 0.72, 4.72), Vector3(0.0, 0.68, 0.0), _mat_white)
	_add_box(root_node, Vector3(1.72, 0.88, 4.55), Vector3(0.0, 1.46, -0.05), _mat_white)
	# Signature horizontal livery stripe + blue lower skirt
	_add_box(root_node, Vector3(1.79, 0.22, 4.74), Vector3(0.0, 0.88, 0.0), stripe_mat)
	_add_box(root_node, Vector3(1.78, 0.20, 4.68), Vector3(0.0, 0.42, 0.0), _mat_kombi_blue)
	# Wrap-around tinted windows & windshield
	_add_box(root_node, Vector3(1.75, 0.56, 3.65), Vector3(0.0, 1.44, -0.22), _mat_glass)
	_add_box(root_node, Vector3(1.58, 0.58, 0.14), Vector3(0.0, 1.44, 2.24), _mat_glass)
	# Heavy-duty metal roof luggage rack (rails + crossbars)
	_add_box(root_node, Vector3(0.06, 0.14, 3.40), Vector3(-0.72, 1.97, -0.20), _mat_bumper)
	_add_box(root_node, Vector3(0.06, 0.14, 3.40), Vector3(0.72, 1.97, -0.20), _mat_bumper)
	for cz: float in [-1.65, -0.85, 0.0, 0.85, 1.40]:
		_add_box(root_node, Vector3(1.48, 0.05, 0.06), Vector3(0.0, 2.02, cz), _mat_chrome)
	# Front & rear bumpers + grille
	_add_box(root_node, Vector3(1.80, 0.22, 0.18), Vector3(0.0, 0.40, 2.38), _mat_bumper)
	_add_box(root_node, Vector3(1.80, 0.22, 0.18), Vector3(0.0, 0.40, -2.38), _mat_bumper)
	_add_box(root_node, Vector3(0.96, 0.24, 0.08), Vector3(0.0, 0.72, 2.37), _mat_bumper)
	# Headlights & taillights
	_add_lights(root_node, 0.64, 0.74, 2.37, -2.37)
	var wheels: Array[Node3D] = _add_four_wheels(root_node, 0.84, 1.42, -1.42, 0.34, 0.22)
	return {"wheels": wheels, "wheel_radius": 0.34, "col_size": Vector3(1.85, 2.05, 4.85)}


func _build_zupco_bus(root_node: Node3D) -> Dictionary:
	# ZUPCO Harare commuter bus (white upper body, green & gold livery, roof AC pods)
	_add_box(root_node, Vector3(2.42, 1.12, 9.60), Vector3(0.0, 1.00, 0.0), _mat_zupco_green)
	_add_box(root_node, Vector3(2.40, 1.38, 9.50), Vector3(0.0, 2.22, 0.0), _mat_white)
	# Gold & green ZUPCO beltline stripe
	_add_box(root_node, Vector3(2.45, 0.20, 9.62), Vector3(0.0, 1.54, 0.0), _mat_zupco_gold)
	# Long panoramic side windows & front windshield
	_add_box(root_node, Vector3(2.44, 0.82, 8.20), Vector3(0.0, 2.24, -0.15), _mat_glass)
	_add_box(root_node, Vector3(2.18, 1.05, 0.14), Vector3(0.0, 2.15, 4.76), _mat_glass)
	# Destination route header board
	_add_box(root_node, Vector3(1.50, 0.26, 0.12), Vector3(0.0, 2.74, 4.78), _mat_taxi_sign)
	# Dual roof AC units
	_add_box(root_node, Vector3(1.55, 0.26, 1.80), Vector3(0.0, 3.04, 1.40), _mat_white)
	_add_box(root_node, Vector3(1.55, 0.26, 1.80), Vector3(0.0, 3.04, -1.80), _mat_white)
	# Bumpers
	_add_box(root_node, Vector3(2.46, 0.28, 0.22), Vector3(0.0, 0.52, 4.82), _mat_bumper)
	_add_box(root_node, Vector3(2.46, 0.28, 0.22), Vector3(0.0, 0.52, -4.82), _mat_bumper)
	# Headlights & taillights
	_add_lights(root_node, 0.92, 0.88, 4.82, -4.82)
	var wheels: Array[Node3D] = _add_four_wheels(root_node, 1.14, 3.05, -2.95, 0.46, 0.28)
	return {"wheels": wheels, "wheel_radius": 0.46, "col_size": Vector3(2.50, 3.15, 9.80)}


func _build_harare_taxi(root_node: Node3D) -> Dictionary:
	# Yellow/white Harare metered taxi sedan with glowing TAXI roof sign
	_add_box(root_node, Vector3(1.74, 0.58, 4.38), Vector3(0.0, 0.62, 0.0), _mat_taxi_yellow)
	_add_box(root_node, Vector3(1.52, 0.54, 2.18), Vector3(0.0, 1.16, -0.18), _mat_white)
	_add_box(root_node, Vector3(1.55, 0.42, 1.90), Vector3(0.0, 1.16, -0.18), _mat_glass)
	# White checkered/accent door band
	_add_box(root_node, Vector3(1.77, 0.14, 3.80), Vector3(0.0, 0.72, 0.0), _mat_white)
	# Glowing TAXI roof sign
	_add_box(root_node, Vector3(0.56, 0.18, 0.24), Vector3(0.0, 1.52, 0.05), _mat_taxi_sign)
	# Bumpers
	_add_box(root_node, Vector3(1.76, 0.20, 0.18), Vector3(0.0, 0.40, 2.20), _mat_bumper)
	_add_box(root_node, Vector3(1.76, 0.20, 0.18), Vector3(0.0, 0.40, -2.20), _mat_bumper)
	_add_lights(root_node, 0.62, 0.68, 2.20, -2.20)
	var wheels: Array[Node3D] = _add_four_wheels(root_node, 0.82, 1.32, -1.32, 0.32, 0.21)
	return {"wheels": wheels, "wheel_radius": 0.32, "col_size": Vector3(1.80, 1.65, 4.50)}


func _build_hilux_pickup(root_node: Node3D, variant_idx: int) -> Dictionary:
	# Toyota Hilux double-cab pickup (very common in Harare) with open cargo bed & chrome roll bar
	var paint: StandardMaterial3D = _body_palette[variant_idx % _body_palette.size()]
	# Lower chassis & fenders
	_add_box(root_node, Vector3(1.84, 0.66, 5.10), Vector3(0.0, 0.72, 0.0), paint)
	# Double cab
	_add_box(root_node, Vector3(1.68, 0.68, 2.15), Vector3(0.0, 1.38, 0.35), paint)
	_add_box(root_node, Vector3(1.71, 0.50, 1.85), Vector3(0.0, 1.38, 0.35), _mat_glass)
	# Dark bed liner recess in rear cargo bed
	_add_box(root_node, Vector3(1.58, 0.14, 1.68), Vector3(0.0, 1.02, -1.56), _mat_bed_liner)
	# Chrome sports roll bar behind cab
	_add_box(root_node, Vector3(1.56, 0.07, 0.07), Vector3(0.0, 1.68, -0.78), _mat_chrome)
	_add_box(root_node, Vector3(0.07, 0.64, 0.07), Vector3(-0.74, 1.36, -0.78), _mat_chrome)
	_add_box(root_node, Vector3(0.07, 0.64, 0.07), Vector3(0.74, 1.36, -0.78), _mat_chrome)
	# Heavy bullbar / bumpers
	_add_box(root_node, Vector3(1.88, 0.24, 0.22), Vector3(0.0, 0.48, 2.56), _mat_bumper)
	_add_box(root_node, Vector3(1.88, 0.22, 0.20), Vector3(0.0, 0.48, -2.56), _mat_bumper)
	_add_lights(root_node, 0.66, 0.80, 2.56, -2.56)
	var wheels: Array[Node3D] = _add_four_wheels(root_node, 0.88, 1.56, -1.52, 0.38, 0.25)
	return {"wheels": wheels, "wheel_radius": 0.38, "col_size": Vector3(1.92, 1.80, 5.25)}


func _build_sedan(root_node: Node3D, variant_idx: int) -> Dictionary:
	var paint: StandardMaterial3D = _body_palette[(variant_idx + 2) % _body_palette.size()]
	_add_box(root_node, Vector3(1.74, 0.56, 4.44), Vector3(0.0, 0.60, 0.0), paint)
	_add_box(root_node, Vector3(1.52, 0.52, 2.22), Vector3(0.0, 1.12, -0.15), paint)
	_add_box(root_node, Vector3(1.55, 0.40, 1.94), Vector3(0.0, 1.12, -0.15), _mat_glass)
	_add_box(root_node, Vector3(1.76, 0.18, 0.18), Vector3(0.0, 0.38, 2.24), _mat_bumper)
	_add_box(root_node, Vector3(1.76, 0.18, 0.18), Vector3(0.0, 0.38, -2.24), _mat_bumper)
	_add_lights(root_node, 0.62, 0.66, 2.23, -2.23)
	var wheels: Array[Node3D] = _add_four_wheels(root_node, 0.82, 1.34, -1.34, 0.32, 0.21)
	return {"wheels": wheels, "wheel_radius": 0.32, "col_size": Vector3(1.80, 1.48, 4.56)}


func _add_lights(root_node: Node3D, x_off: float, y_pos: float, z_front: float, z_rear: float) -> void:
	for sx: float in [-1.0, 1.0]:
		_add_box(root_node, Vector3(0.28, 0.14, 0.06), Vector3(sx * x_off, y_pos, z_front), _mat_headlight)
		_add_box(root_node, Vector3(0.28, 0.14, 0.06), Vector3(sx * x_off, y_pos, z_rear), _mat_taillight)


func _add_four_wheels(
	root_node: Node3D,
	half_track: float,
	front_z: float,
	rear_z: float,
	radius: float,
	width: float
) -> Array[Node3D]:
	var wheels: Array[Node3D] = []
	var offsets: Array[Vector3] = [
		Vector3(-half_track, radius, front_z),
		Vector3(half_track, radius, front_z),
		Vector3(-half_track, radius, rear_z),
		Vector3(half_track, radius, rear_z),
	]
	for pos: Vector3 in offsets:
		var pivot := Node3D.new()
		pivot.position = pos
		root_node.add_child(pivot)

		var tire := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = width
		cyl.radial_segments = 14
		tire.mesh = cyl
		tire.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		tire.material_override = _mat_tire
		pivot.add_child(tire)

		var rim := MeshInstance3D.new()
		var rcyl := CylinderMesh.new()
		rcyl.top_radius = radius * 0.56
		rcyl.bottom_radius = radius * 0.56
		rcyl.height = width + 0.02
		rcyl.radial_segments = 10
		rim.mesh = rcyl
		rim.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		rim.material_override = _mat_rim
		pivot.add_child(rim)

		wheels.append(pivot)
	return wheels


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------------------
# Materials & Cleanup
# ---------------------------------------------------------------------------

func _ensure_materials() -> void:
	if _mat_white != null:
		return

	_mat_tire = _make_mat(Color(0.10, 0.10, 0.11), 0.90, 0.0)
	_mat_rim = _make_mat(Color(0.76, 0.78, 0.80), 0.32, 0.75)
	_mat_glass = _make_mat(Color(0.10, 0.14, 0.18), 0.12, 0.25)
	_mat_bumper = _make_mat(Color(0.16, 0.17, 0.18), 0.72, 0.15)
	_mat_chrome = _make_mat(Color(0.84, 0.86, 0.88), 0.20, 0.85)
	_mat_bed_liner = _make_mat(Color(0.13, 0.13, 0.14), 0.92, 0.0)

	_mat_headlight = StandardMaterial3D.new()
	_mat_headlight.albedo_color = Color(1.0, 0.96, 0.84)
	_mat_headlight.emission_enabled = true
	_mat_headlight.emission = Color(1.0, 0.95, 0.78)
	_mat_headlight.emission_energy_multiplier = 2.4
	_mat_headlight.roughness = 0.15

	_mat_taillight = StandardMaterial3D.new()
	_mat_taillight.albedo_color = Color(0.85, 0.08, 0.06)
	_mat_taillight.emission_enabled = true
	_mat_taillight.emission = Color(0.95, 0.10, 0.08)
	_mat_taillight.emission_energy_multiplier = 2.0
	_mat_taillight.roughness = 0.20

	_mat_taxi_sign = StandardMaterial3D.new()
	_mat_taxi_sign.albedo_color = Color(1.0, 0.84, 0.18)
	_mat_taxi_sign.emission_enabled = true
	_mat_taxi_sign.emission = Color(1.0, 0.82, 0.16)
	_mat_taxi_sign.emission_energy_multiplier = 1.6
	_mat_taxi_sign.roughness = 0.30

	_mat_white = _make_mat(Color(0.92, 0.93, 0.94), 0.36, 0.10)
	_mat_kombi_blue = _make_mat(Color(0.08, 0.32, 0.72), 0.36, 0.18)
	_mat_kombi_stripe_red = _make_mat(Color(0.78, 0.14, 0.14), 0.38, 0.15)
	_mat_kombi_stripe_gold = _make_mat(Color(0.90, 0.68, 0.12), 0.38, 0.15)
	_mat_zupco_green = _make_mat(Color(0.10, 0.44, 0.22), 0.40, 0.12)
	_mat_zupco_gold = _make_mat(Color(0.92, 0.72, 0.16), 0.36, 0.18)
	_mat_taxi_yellow = _make_mat(Color(0.94, 0.76, 0.10), 0.35, 0.12)

	_body_palette = [
		_make_mat(Color(0.74, 0.76, 0.79), 0.30, 0.45), # Silver metallic
		_make_mat(Color(0.90, 0.91, 0.92), 0.36, 0.10), # Fleet white
		_make_mat(Color(0.16, 0.24, 0.42), 0.30, 0.40), # Deep navy
		_make_mat(Color(0.24, 0.25, 0.27), 0.32, 0.38), # Charcoal grey
		_make_mat(Color(0.48, 0.12, 0.14), 0.30, 0.35), # Burgundy red
		_make_mat(Color(0.32, 0.36, 0.28), 0.38, 0.25), # Olive bronze
	]


static func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _clear_traffic() -> void:
	_moving_agents.clear()
	_parked_nodes.clear()
	for ch: Node in get_children():
		ch.queue_free()

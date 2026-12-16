class_name V5CBDPedestrians
extends Node3D
## =============================================================================
## No Way Home (V5) — Living Harare CBD Pedestrians (GTA 6 Full-Joint Walk)
## -----------------------------------------------------------------------------
## Spawns 24+ articulated Harare CBD pedestrians walking naturally along:
##   1. First Street Mall (pedestrianized granite/brick promenade)
##   2. Samora Machel Ave sidewalks (north & south) + zebra crosswalks
##   3. Jason Moyo Ave sidewalks (north & south) + zebra crosswalks
##   4. Africa Unity Square perimeter sidewalks & fountain park walkways
##
## Full-joint biomechanical walk cycle on every pedestrian (17 articulated joints):
##   - Pelvis: double-frequency vertical bob, lateral weight shift toward stance
##     leg, pelvic list/drop (roll), and yaw rotation.
##   - Spine & Chest: counter-rotation against pelvis, forward lean, breathing.
##   - Neck & Head: vestibular stabilization + ambient glances & crosswalk checks.
##   - Shoulders, Upper Arms, Forearms & Hands: clavicle roll/protraction,
##     out-of-phase arm swing, relaxed bent elbows (20-34 deg, zero stiff limbs
##     or T-pose), and phase-lagged wrist follow-through.
##   - Thighs, Shins & Feet: hip flexion/extension, swing knee flexion +
##     heel-strike shock absorption, ankle dorsi/plantarflexion.
##
## Road-lane avoidance:
##   - Pedestrians stay strictly on sidewalks, pedestrian malls, and park paths,
##     entering roadways ONLY inside designated zebra crosswalk corridors.
## =============================================================================

signal pedestrians_ready(count: int, zone_counts: Dictionary)

const MIN_PEDESTRIAN_COUNT: int = 24
const DEFAULT_PEDESTRIAN_COUNT: int = 28

const SIDEWALK_SURFACE_OFFSET_Y: float = 0.155
const CROSSWALK_SURFACE_OFFSET_Y: float = 0.068
const FIRST_ST_MALL_OFFSET_Y: float = 0.168

## Africa Unity Square geometry (matches V5CBDUrbanGround)
const AUS_CENTER: Vector2 = Vector2(31.79, 33.17)
const AUS_HALF_EXTENT: float = 50.0

## Major CBD vehicular road carriageways (centerline + half-width) to keep
## pedestrians strictly off asphalt lanes except inside zebra crosswalks.
## Matches V5CBDUrbanGround.CBD_STREETS.
const CBD_ROAD_LANES: Array[Dictionary] = [
	# East-West carriageways (min_x, max_x, z_center, half_w)
	{"name": "Samora Machel Ave", "axis": "x", "min": -900.0, "max": 900.0, "center": -285.0, "half_w": 9.0},
	{"name": "Kwame Nkrumah Ave", "axis": "x", "min": -900.0, "max": 900.0, "center": -185.0, "half_w": 6.5},
	{"name": "Nelson Mandela Ave", "axis": "x", "min": -900.0, "max": 900.0, "center": -55.0, "half_w": 6.5},
	{"name": "Jason Moyo Ave", "axis": "x", "min": -900.0, "max": 900.0, "center": 155.0, "half_w": 7.0},
	{"name": "Robert Mugabe Rd", "axis": "x", "min": -900.0, "max": 900.0, "center": 315.0, "half_w": 7.25},
	# North-South carriageways (min_z, max_z, x_center, half_w)
	{"name": "Julius Nyerere Way", "axis": "z", "min": -700.0, "max": 900.0, "center": -500.0, "half_w": 8.25},
	{"name": "Inez Terrace", "axis": "z", "min": -700.0, "max": 900.0, "center": -145.0, "half_w": 5.75},
	{"name": "Second St", "axis": "z", "min": -700.0, "max": 900.0, "center": -45.0, "half_w": 6.5},
	{"name": "Third St", "axis": "z", "min": -700.0, "max": 900.0, "center": 105.0, "half_w": 6.25},
	{"name": "Fourth St", "axis": "z", "min": -700.0, "max": 900.0, "center": 275.0, "half_w": 7.0},
]

## Designated zebra crosswalk corridors where pedestrians may legally cross lanes.
## Rect2(x_min, z_min, width_x, depth_z)
const CBD_CROSSWALKS: Array[Dictionary] = [
	# Samora Machel Ave zebra crosswalks (Z: -297 .. -273)
	{"id": "samora_julius_nyerere", "rect": Rect2(-490.0, -298.0, 12.0, 26.0)},
	{"id": "samora_first_st", "rect": Rect2(-334.0, -298.0, 14.0, 26.0)},
	{"id": "samora_inez_terrace", "rect": Rect2(-138.0, -298.0, 12.0, 26.0)},
	{"id": "samora_second_st", "rect": Rect2(-37.0, -298.0, 12.0, 26.0)},
	{"id": "samora_third_st", "rect": Rect2(113.0, -298.0, 12.0, 26.0)},
	# Jason Moyo Ave zebra crosswalks (Z: 145 .. 165)
	{"id": "jason_moyo_julius_nyerere", "rect": Rect2(-490.0, 144.0, 12.0, 22.0)},
	{"id": "jason_moyo_first_st", "rect": Rect2(-315.0, 144.0, 16.0, 22.0)},
	{"id": "jason_moyo_inez_terrace", "rect": Rect2(-138.0, 144.0, 12.0, 22.0)},
	{"id": "jason_moyo_second_st", "rect": Rect2(-37.0, 144.0, 12.0, 22.0)},
	{"id": "jason_moyo_third_st", "rect": Rect2(113.0, 144.0, 12.0, 22.0)},
	# Crosswalks bridging Nelson Mandela Ave & Second St / Inez Terrace along sidewalks
	{"id": "nelson_mandela_first_st", "rect": Rect2(-334.0, -64.0, 56.0, 18.0)},
	{"id": "kwame_nkrumah_first_st", "rect": Rect2(-334.0, -194.0, 56.0, 18.0)},
	{"id": "samora_north_second_st", "rect": Rect2(-54.0, -301.0, 18.0, 10.0)},
	{"id": "samora_south_second_st", "rect": Rect2(-54.0, -276.0, 18.0, 10.0)},
	{"id": "samora_north_inez", "rect": Rect2(-153.0, -301.0, 16.0, 10.0)},
	{"id": "samora_south_inez", "rect": Rect2(-153.0, -276.0, 16.0, 10.0)},
	{"id": "samora_north_third_st", "rect": Rect2(96.0, -301.0, 18.0, 10.0)},
	{"id": "samora_south_third_st", "rect": Rect2(96.0, -276.0, 18.0, 10.0)},
	{"id": "jason_moyo_north_second_st", "rect": Rect2(-54.0, 141.0, 18.0, 9.0)},
	{"id": "jason_moyo_south_second_st", "rect": Rect2(-54.0, 161.0, 18.0, 9.0)},
	{"id": "jason_moyo_north_inez", "rect": Rect2(-153.0, 141.0, 16.0, 9.0)},
	{"id": "jason_moyo_south_inez", "rect": Rect2(-153.0, 161.0, 16.0, 9.0)},
	{"id": "jason_moyo_north_third_st", "rect": Rect2(96.0, 141.0, 18.0, 9.0)},
	{"id": "jason_moyo_south_third_st", "rect": Rect2(96.0, 161.0, 18.0, 9.0)},
	{"id": "aus_second_st_cross", "rect": Rect2(-54.0, 26.0, 18.0, 14.0)},
	{"id": "aus_nelson_mandela_cross", "rect": Rect2(24.0, -64.0, 16.0, 18.0)},
]

## Curated Harare CBD wardrobe palettes (matte PBR, realistic African urban attire;
## zero bright grass-green ground-trigger hues).
const OUTFIT_PRESETS: Array[Dictionary] = [
	# 0: CBD Executive Suit (Charcoal + White Shirt)
	{"label": "CBD Executive", "skin": Color(0.28, 0.17, 0.11), "top": Color(0.18, 0.20, 0.24), "bottom": Color(0.15, 0.17, 0.21), "shoes": Color(0.12, 0.09, 0.07), "hair": Color(0.08, 0.07, 0.06), "accent": Color(0.76, 0.18, 0.18), "bag": "briefcase", "skirt": false},
	# 1: Chitenge Ochre/Terracotta Dress
	{"label": "First St Shopper", "skin": Color(0.32, 0.20, 0.13), "top": Color(0.76, 0.36, 0.16), "bottom": Color(0.68, 0.28, 0.14), "shoes": Color(0.22, 0.14, 0.10), "hair": Color(0.07, 0.06, 0.06), "accent": Color(0.88, 0.68, 0.18), "bag": "tote", "skirt": true},
	# 2: Bank Teller Navy Blazer & Cream Blouse
	{"label": "RBZ Commuter", "skin": Color(0.24, 0.14, 0.09), "top": Color(0.14, 0.22, 0.38), "bottom": Color(0.13, 0.18, 0.28), "shoes": Color(0.10, 0.09, 0.09), "hair": Color(0.09, 0.07, 0.06), "accent": Color(0.88, 0.85, 0.78), "bag": "shoulder", "skirt": true},
	# 3: Harare Streetwear (Burgundy Hoodie & Indigo Denim)
	{"label": "University Student", "skin": Color(0.36, 0.23, 0.15), "top": Color(0.54, 0.15, 0.19), "bottom": Color(0.16, 0.23, 0.36), "shoes": Color(0.84, 0.82, 0.78), "hair": Color(0.07, 0.06, 0.05), "accent": Color(0.20, 0.20, 0.22), "bag": "backpack", "skirt": false},
	# 4: Mustard Shirt & Khaki Chinos
	{"label": "Office Analyst", "skin": Color(0.29, 0.18, 0.12), "top": Color(0.74, 0.56, 0.19), "bottom": Color(0.52, 0.45, 0.34), "shoes": Color(0.25, 0.16, 0.10), "hair": Color(0.08, 0.07, 0.06), "accent": Color(0.30, 0.20, 0.12), "bag": "backpack", "skirt": false},
	# 5: Royal Blue Chitenge Wrap & Headscarf
	{"label": "Market Trader", "skin": Color(0.26, 0.15, 0.10), "top": Color(0.16, 0.32, 0.64), "bottom": Color(0.14, 0.26, 0.54), "shoes": Color(0.18, 0.14, 0.12), "hair": Color(0.76, 0.48, 0.16), "accent": Color(0.86, 0.66, 0.20), "bag": "tote", "skirt": true},
	# 6: Crisp Light-Blue Button-Down & Slate Slacks
	{"label": "Civil Servant", "skin": Color(0.34, 0.21, 0.14), "top": Color(0.46, 0.60, 0.74), "bottom": Color(0.24, 0.26, 0.30), "shoes": Color(0.14, 0.11, 0.09), "hair": Color(0.10, 0.09, 0.08), "accent": Color(0.18, 0.18, 0.20), "bag": "briefcase", "skirt": false},
	# 7: Terracotta Jacket & Charcoal Jeans
	{"label": "Creative Freelancer", "skin": Color(0.40, 0.26, 0.17), "top": Color(0.66, 0.30, 0.20), "bottom": Color(0.20, 0.20, 0.22), "shoes": Color(0.32, 0.20, 0.13), "hair": Color(0.08, 0.06, 0.05), "accent": Color(0.82, 0.76, 0.64), "bag": "backpack", "skirt": false},
	# 8: Plum Blouse & Charcoal Pencil Skirt
	{"label": "Joina City Shopper", "skin": Color(0.30, 0.18, 0.11), "top": Color(0.46, 0.18, 0.38), "bottom": Color(0.19, 0.19, 0.22), "shoes": Color(0.14, 0.10, 0.09), "hair": Color(0.07, 0.06, 0.06), "accent": Color(0.82, 0.66, 0.28), "bag": "shoulder", "skirt": true},
	# 9: Cream Polo & Dark Brown Trousers
	{"label": "Park Stroller", "skin": Color(0.27, 0.16, 0.10), "top": Color(0.82, 0.78, 0.68), "bottom": Color(0.28, 0.20, 0.14), "shoes": Color(0.20, 0.14, 0.10), "hair": Color(0.11, 0.10, 0.09), "accent": Color(0.42, 0.26, 0.16), "bag": "none", "skirt": false},
	# 10: Security / Patrol Navy Shirt & Dark Trousers
	{"label": "CBD Security", "skin": Color(0.25, 0.15, 0.10), "top": Color(0.12, 0.19, 0.34), "bottom": Color(0.10, 0.13, 0.20), "shoes": Color(0.09, 0.09, 0.10), "hair": Color(0.08, 0.07, 0.06), "accent": Color(0.84, 0.72, 0.24), "bag": "none", "skirt": false},
	# 11: Warm Coral Top & Denim Skirt
	{"label": "Cafe Visitor", "skin": Color(0.44, 0.29, 0.20), "top": Color(0.80, 0.38, 0.30), "bottom": Color(0.20, 0.28, 0.42), "shoes": Color(0.76, 0.72, 0.66), "hair": Color(0.10, 0.07, 0.06), "accent": Color(0.86, 0.76, 0.56), "bag": "shoulder", "skirt": true},
]


## Per-pedestrian runtime agent with 17 articulated joint pivots.
class PedestrianAgent extends RefCounted:
	var id: int = 0
	var zone_id: String = ""
	var label: String = ""
	var root: Node3D = null

	# 17 articulated biomechanical joint pivots
	var pelvis: Node3D = null
	var spine: Node3D = null
	var chest: Node3D = null
	var neck: Node3D = null
	var head: Node3D = null
	var shoulder_l: Node3D = null
	var upper_arm_l: Node3D = null
	var forearm_l: Node3D = null
	var hand_l: Node3D = null
	var shoulder_r: Node3D = null
	var upper_arm_r: Node3D = null
	var forearm_r: Node3D = null
	var hand_r: Node3D = null
	var thigh_l: Node3D = null
	var shin_l: Node3D = null
	var foot_l: Node3D = null
	var thigh_r: Node3D = null
	var shin_r: Node3D = null
	var foot_r: Node3D = null

	var pelvis_base_y: float = 0.94
	var height_scale: float = 1.0
	var waypoints: PackedVector2Array = PackedVector2Array()
	var waypoint_index: int = 0
	var direction_sign: int = 1
	var loop_route: bool = true

	var walk_speed: float = 1.35
	var current_speed: float = 1.35
	var stride_phase: float = 0.0
	var idle_time: float = 0.0
	var pause_timer: float = 0.0
	var crosswalk_look_phase: float = 0.0
	var is_crossing_road: bool = false
	var yaw: float = 0.0
	var turn_rate: float = 0.0
	var pos_xz: Vector2 = Vector2.ZERO
	var sway_seed: float = 0.0


@export var auto_spawn_on_ready: bool = true
@export var pedestrian_count: int = DEFAULT_PEDESTRIAN_COUNT
@export var social_avoidance_radius: float = 1.15
@export var player_avoidance_radius: float = 1.65
@export var enable_crosswalk_pauses: bool = true

var _ground_height_fn: Callable = Callable()
var _agents: Array[PedestrianAgent] = []
var _zone_counts: Dictionary = {}
var _routes: Array[Dictionary] = []
var _mat_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20260808
	_build_cbd_sidewalk_routes()
	if auto_spawn_on_ready:
		spawn_pedestrians(pedestrian_count)


## Mounts/rebuilds the Harare CBD pedestrian crowd with an optional ground-height callback.
func setup(ground_height_fn: Callable = Callable(), count: int = DEFAULT_PEDESTRIAN_COUNT) -> Dictionary:
	_ground_height_fn = ground_height_fn
	if _routes.is_empty():
		_build_cbd_sidewalk_routes()
	return spawn_pedestrians(count)


func set_ground_height_provider(ground_height_fn: Callable) -> void:
	_ground_height_fn = ground_height_fn
	for ag: PedestrianAgent in _agents:
		if is_instance_valid(ag.root):
			ag.root.position.y = _sample_pedestrian_y(ag.pos_xz, ag.zone_id)


func spawn_pedestrians(count: int = DEFAULT_PEDESTRIAN_COUNT) -> Dictionary:
	_clear_pedestrians()
	if _routes.is_empty():
		_build_cbd_sidewalk_routes()

	var target_count: int = maxi(count, MIN_PEDESTRIAN_COUNT)
	_zone_counts = {
		"first_street_mall": 0,
		"samora_machel_ave": 0,
		"jason_moyo_ave": 0,
		"africa_unity_square": 0,
	}

	for i: int in range(target_count):
		var route: Dictionary = _routes[i % _routes.size()]
		var ag: PedestrianAgent = _create_pedestrian_agent(i, route)
		_agents.append(ag)
		var zid: String = ag.zone_id
		_zone_counts[zid] = int(_zone_counts.get(zid, 0)) + 1

	pedestrians_ready.emit(_agents.size(), _zone_counts.duplicate())
	return {
		"pedestrian_count": _agents.size(),
		"zone_counts": _zone_counts.duplicate(),
		"route_count": _routes.size(),
		"crosswalk_count": CBD_CROSSWALKS.size(),
	}


func get_pedestrian_count() -> int:
	return _agents.size()


func get_zone_counts() -> Dictionary:
	return _zone_counts.duplicate()


func get_crosswalk_zones() -> Array[Dictionary]:
	return CBD_CROSSWALKS.duplicate(true)


func get_pedestrian_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for ag: PedestrianAgent in _agents:
		if is_instance_valid(ag.root):
			out.append(ag.root)
	return out


## Returns true when xz lies inside a designated zebra crosswalk corridor.
static func is_point_in_crosswalk(xz: Vector2) -> bool:
	for cw: Dictionary in CBD_CROSSWALKS:
		var rect: Rect2 = cw["rect"] as Rect2
		if rect.has_point(xz):
			return true
	return false


## Returns true when xz lies inside a vehicular road lane OUTSIDE any zebra crosswalk.
static func is_point_on_road_lane(xz: Vector2) -> bool:
	if is_point_in_crosswalk(xz):
		return false
	for lane: Dictionary in CBD_ROAD_LANES:
		var axis: String = str(lane["axis"])
		var c: float = float(lane["center"])
		var hw: float = float(lane["half_w"])
		var lo: float = float(lane["min"])
		var hi: float = float(lane["max"])
		if axis == "x":
			if xz.x >= lo and xz.x <= hi and absf(xz.y - c) < hw:
				return true
		else:
			if xz.y >= lo and xz.y <= hi and absf(xz.x - c) < hw:
				return true
	return false


## QA helper: verifies every active pedestrian is currently off vehicular road lanes
## (or strictly inside a designated zebra crosswalk).
func verify_all_pedestrians_off_road_lanes() -> Dictionary:
	var offenders: Array[Dictionary] = []
	for ag: PedestrianAgent in _agents:
		if is_point_on_road_lane(ag.pos_xz):
			offenders.append({
				"id": ag.id,
				"zone": ag.zone_id,
				"pos": ag.pos_xz,
			})
	return {
		"passed": offenders.is_empty(),
		"checked": _agents.size(),
		"offenders": offenders,
	}


## QA helper: returns current joint Euler angles and pelvis bob for a pedestrian.
func get_pedestrian_joint_state(index: int) -> Dictionary:
	if index < 0 or index >= _agents.size():
		return {}
	var ag: PedestrianAgent = _agents[index]
	return {
		"id": ag.id,
		"zone": ag.zone_id,
		"pos_xz": ag.pos_xz,
		"speed": ag.current_speed,
		"stride_phase": ag.stride_phase,
		"pelvis_pos": ag.pelvis.position if is_instance_valid(ag.pelvis) else Vector3.ZERO,
		"pelvis_rot": ag.pelvis.rotation if is_instance_valid(ag.pelvis) else Vector3.ZERO,
		"chest_rot": ag.chest.rotation if is_instance_valid(ag.chest) else Vector3.ZERO,
		"upper_arm_l_rot": ag.upper_arm_l.rotation if is_instance_valid(ag.upper_arm_l) else Vector3.ZERO,
		"forearm_l_rot": ag.forearm_l.rotation if is_instance_valid(ag.forearm_l) else Vector3.ZERO,
		"forearm_r_rot": ag.forearm_r.rotation if is_instance_valid(ag.forearm_r) else Vector3.ZERO,
		"thigh_l_rot": ag.thigh_l.rotation if is_instance_valid(ag.thigh_l) else Vector3.ZERO,
		"shin_l_rot": ag.shin_l.rotation if is_instance_valid(ag.shin_l) else Vector3.ZERO,
		"foot_l_rot": ag.foot_l.rotation if is_instance_valid(ag.foot_l) else Vector3.ZERO,
	}


func _physics_process(delta: float) -> void:
	if _agents.is_empty():
		return
	var player_xz := Vector2(1e9, 1e9)
	var tree: SceneTree = get_tree()
	if tree != null:
		var players: Array[Node] = tree.get_nodes_in_group("players")
		if not players.is_empty() and players[0] is Node3D:
			var p3: Vector3 = (players[0] as Node3D).global_position
			player_xz = Vector2(p3.x, p3.z)

	for i: int in range(_agents.size()):
		var ag: PedestrianAgent = _agents[i]
		if not is_instance_valid(ag.root):
			continue
		_step_pedestrian(ag, i, delta, player_xz)


## Advances all pedestrians by a fixed step (also callable from headless QA scripts).
func step_simulation(delta: float) -> void:
	var far_player := Vector2(1e9, 1e9)
	for i: int in range(_agents.size()):
		var ag: PedestrianAgent = _agents[i]
		if is_instance_valid(ag.root):
			_step_pedestrian(ag, i, delta, far_player)


# =============================================================================
# HARARE CBD SIDEWALK, MALL, SQUARE & ZEBRA CROSSWALK ROUTES
# =============================================================================

func _build_cbd_sidewalk_routes() -> void:
	_routes.clear()

	# 1. FIRST STREET MALL (pedestrianized granite/brick mall: X in [-328..-286])
	# Multiple parallel strolling lanes so pedestrians weave naturally in both directions.
	_routes.append({
		"zone": "first_street_mall",
		"loop": false,
		"waypoints": PackedVector2Array([
			Vector2(-322.0, -142.0),
			Vector2(-318.0, -70.0),
			Vector2(-315.0, -55.0),
			Vector2(-312.0, 15.0),
			Vector2(-308.0, 95.0),
			Vector2(-305.0, 145.0),
			Vector2(-305.0, 165.0),
			Vector2(-302.0, 218.0),
		]),
	})
	_routes.append({
		"zone": "first_street_mall",
		"loop": false,
		"waypoints": PackedVector2Array([
			Vector2(-292.0, 215.0),
			Vector2(-296.0, 165.0),
			Vector2(-302.0, 145.0),
			Vector2(-298.0, 75.0),
			Vector2(-296.0, -10.0),
			Vector2(-302.0, -55.0),
			Vector2(-300.0, -140.0),
			Vector2(-304.0, -185.0),
			Vector2(-308.0, -245.0),
		]),
	})
	_routes.append({
		"zone": "first_street_mall",
		"loop": true,
		"waypoints": PackedVector2Array([
			Vector2(-316.0, -38.0),
			Vector2(-294.0, -38.0),
			Vector2(-294.0, 118.0),
			Vector2(-316.0, 118.0),
		]),
	})
	_routes.append({
		"zone": "first_street_mall",
		"loop": false,
		"waypoints": PackedVector2Array([
			Vector2(-326.0, -250.0),
			Vector2(-324.0, -185.0),
			Vector2(-320.0, -110.0),
			Vector2(-318.0, -55.0),
			Vector2(-314.0, 40.0),
			Vector2(-310.0, 132.0),
		]),
	})

	# 2. SAMORA MACHEL AVE SIDEWALKS (North sidewalk Z = -296.8, South sidewalk Z = -273.2)
	# Crosses Samora Machel Ave ONLY via First St (-327), Second St (-31), and Third St (+119) zebra crosswalks!
	_routes.append({
		"zone": "samora_machel_ave",
		"loop": true,
		"waypoints": PackedVector2Array([
			Vector2(-460.0, -296.8),
			Vector2(-327.0, -296.8),
			Vector2(-145.0, -296.8),
			Vector2(-31.0, -296.8),
			# Zebra crosswalk south across Samora Machel Ave at Second St
			Vector2(-31.0, -273.2),
			Vector2(-145.0, -273.2),
			Vector2(-327.0, -273.2),
			Vector2(-460.0, -273.2),
			# Zebra crosswalk north across Samora Machel Ave at Julius Nyerere
			Vector2(-484.0, -273.2),
			Vector2(-484.0, -296.8),
		]),
	})
	_routes.append({
		"zone": "samora_machel_ave",
		"loop": true,
		"waypoints": PackedVector2Array([
			Vector2(-327.0, -273.2),
			Vector2(-132.0, -273.2),
			Vector2(-31.0, -273.2),
			Vector2(119.0, -273.2),
			# Zebra crosswalk north across Samora Machel Ave at Third St
			Vector2(119.0, -296.8),
			Vector2(-31.0, -296.8),
			Vector2(-132.0, -296.8),
			Vector2(-327.0, -296.8),
		]),
	})
	_routes.append({
		"zone": "samora_machel_ave",
		"loop": false,
		"waypoints": PackedVector2Array([
			Vector2(-385.0, -296.8),
			Vector2(-327.0, -296.8),
			Vector2(-240.0, -296.8),
			Vector2(-132.0, -296.8),
			Vector2(-31.0, -296.8),
			Vector2(55.0, -296.8),
		]),
	})

	# 3. JASON MOYO AVE SIDEWALKS (North sidewalk Z = 145.2, South sidewalk Z = 164.8)
	# Crosses Jason Moyo Ave ONLY via Julius Nyerere (-484), First St (-307), Second St (-31), Third St (+119) zebra crosswalks!
	_routes.append({
		"zone": "jason_moyo_ave",
		"loop": true,
		"waypoints": PackedVector2Array([
			Vector2(-484.0, 145.2),
			Vector2(-307.0, 145.2),
			Vector2(-132.0, 145.2),
			Vector2(-31.0, 145.2),
			# Zebra crosswalk south across Jason Moyo Ave at Second St
			Vector2(-31.0, 164.8),
			Vector2(-132.0, 164.8),
			Vector2(-307.0, 164.8),
			Vector2(-484.0, 164.8),
		]),
	})
	_routes.append({
		"zone": "jason_moyo_ave",
		"loop": true,
		"waypoints": PackedVector2Array([
			Vector2(-307.0, 164.8),
			Vector2(-132.0, 164.8),
			Vector2(-31.0, 164.8),
			Vector2(119.0, 164.8),
			# Zebra crosswalk north across Jason Moyo Ave at Third St
			Vector2(119.0, 145.2),
			Vector2(-31.0, 145.2),
			Vector2(-132.0, 145.2),
			Vector2(-307.0, 145.2),
		]),
	})
	_routes.append({
		"zone": "jason_moyo_ave",
		"loop": false,
		"waypoints": PackedVector2Array([
			Vector2(-484.0, 164.8),
			Vector2(-395.0, 164.8),
			Vector2(-307.0, 164.8),
			Vector2(-210.0, 164.8),
			Vector2(-132.0, 164.8),
		]),
	})

	# 4. AFRICA UNITY SQUARE SIDEWALKS & FOUNTAIN WALKWAYS
	# Center (31.79, 33.17), half-extent 50m -> perimeter X in [-18..82], Z in [-17..83]
	_routes.append({
		"zone": "africa_unity_square",
		"loop": true,
		"waypoints": PackedVector2Array([
			Vector2(-16.0, -15.0),
			Vector2(32.0, -15.0),
			Vector2(80.0, -15.0),
			Vector2(80.0, 33.0),
			Vector2(80.0, 81.0),
			Vector2(32.0, 81.0),
			Vector2(-16.0, 81.0),
			Vector2(-16.0, 33.0),
		]),
	})
	_routes.append({
		"zone": "africa_unity_square",
		"loop": true,
		"waypoints": PackedVector2Array([
			Vector2(32.0, 9.0),
			Vector2(50.0, 16.0),
			Vector2(56.0, 33.0),
			Vector2(50.0, 51.0),
			Vector2(32.0, 57.0),
			Vector2(14.0, 51.0),
			Vector2(8.0, 33.0),
			Vector2(14.0, 16.0),
		]),
	})
	_routes.append({
		"zone": "africa_unity_square",
		"loop": false,
		"waypoints": PackedVector2Array([
			Vector2(-15.0, 33.0),
			Vector2(8.0, 33.0),
			Vector2(14.0, 16.0),
			Vector2(32.0, 9.0),
			Vector2(32.0, -15.0),
			Vector2(32.0, -45.0),
			Vector2(32.0, -68.0),
		]),
	})


# =============================================================================
# PEDESTRIAN RIG CONSTRUCTION (17 ARTICULATED JOINTS, ZERO T-POSE)
# =============================================================================

func _create_pedestrian_agent(idx: int, route: Dictionary) -> PedestrianAgent:
	var ag := PedestrianAgent.new()
	ag.id = idx
	ag.zone_id = str(route["zone"])
	ag.waypoints = route["waypoints"] as PackedVector2Array
	ag.loop_route = bool(route.get("loop", true))

	var preset: Dictionary = OUTFIT_PRESETS[idx % OUTFIT_PRESETS.size()]
	ag.label = str(preset["label"])
	ag.height_scale = _rng.randf_range(0.92, 1.07)
	ag.walk_speed = _rng.randf_range(1.18, 1.56)
	ag.current_speed = ag.walk_speed
	ag.stride_phase = _rng.randf_range(0.0, TAU)
	ag.idle_time = _rng.randf_range(0.0, 12.0)
	ag.sway_seed = _rng.randf_range(0.0, TAU)
	ag.direction_sign = 1 if (idx % 2 == 0) else -1

	# Distribute starting positions evenly along route segments
	var seg_count: int = ag.waypoints.size() if ag.loop_route else maxi(1, ag.waypoints.size() - 1)
	var start_seg: int = posmod(idx * 3 + _rng.randi_range(0, seg_count - 1), seg_count)
	var next_seg: int = (start_seg + 1) % ag.waypoints.size() if ag.loop_route else mini(start_seg + 1, ag.waypoints.size() - 1)
	var frac: float = _rng.randf_range(0.10, 0.85)
	var start_xz: Vector2 = ag.waypoints[start_seg].lerp(ag.waypoints[next_seg], frac)
	if is_point_on_road_lane(start_xz):
		start_xz = ag.waypoints[start_seg]
	ag.pos_xz = start_xz
	ag.waypoint_index = next_seg if ag.direction_sign > 0 else start_seg

	var dir2: Vector2 = ag.waypoints[ag.waypoint_index] - ag.pos_xz
	if dir2.length_squared() > 0.001:
		ag.yaw = atan2(dir2.x, dir2.y)

	_build_articulated_pedestrian_rig(ag, preset)
	ag.root.position = Vector3(ag.pos_xz.x, _sample_pedestrian_y(ag.pos_xz, ag.zone_id), ag.pos_xz.y)
	ag.root.rotation.y = ag.yaw
	add_child(ag.root)

	# Apply initial mid-stride biomechanical pose immediately (never T-pose on frame 0!)
	_apply_full_joint_biomechanics(ag, 0.016, false)
	return ag


func _build_articulated_pedestrian_rig(ag: PedestrianAgent, preset: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "CBDPedestrian_%02d_%s" % [ag.id, ag.zone_id]
	root.scale = Vector3.ONE * ag.height_scale
	ag.root = root

	var mat_skin: StandardMaterial3D = _get_cached_mat("skin_%d" % ag.id, preset["skin"] as Color, 0.72, 0.02)
	var mat_top: StandardMaterial3D = _get_cached_mat("top_%d" % ag.id, preset["top"] as Color, 0.84, 0.03)
	var mat_bottom: StandardMaterial3D = _get_cached_mat("bot_%d" % ag.id, preset["bottom"] as Color, 0.86, 0.02)
	var mat_shoes: StandardMaterial3D = _get_cached_mat("shoe_%d" % ag.id, preset["shoes"] as Color, 0.76, 0.06)
	var mat_hair: StandardMaterial3D = _get_cached_mat("hair_%d" % ag.id, preset["hair"] as Color, 0.88, 0.02)
	var mat_accent: StandardMaterial3D = _get_cached_mat("acc_%d" % ag.id, preset["accent"] as Color, 0.74, 0.08)

	var is_skirt: bool = bool(preset.get("skirt", false))
	var bag_kind: String = str(preset.get("bag", "none"))

	# 1. PELVIS (hips root at y = 0.94m)
	ag.pelvis = Node3D.new()
	ag.pelvis.name = "Pelvis"
	ag.pelvis.position = Vector3(0.0, ag.pelvis_base_y, 0.0)
	root.add_child(ag.pelvis)
	_add_capsule(ag.pelvis, "HipsMesh", 0.145, 0.24, Vector3(0.0, 0.02, 0.0), mat_bottom, Vector3(0.0, 0.0, PI * 0.5))
	if is_skirt:
		_add_cylinder(ag.pelvis, "SkirtMesh", 0.145, 0.20, 0.44, Vector3(0.0, -0.18, 0.0), mat_bottom)

	# 2. SPINE -> CHEST
	ag.spine = Node3D.new()
	ag.spine.name = "Spine"
	ag.spine.position = Vector3(0.0, 0.10, 0.0)
	ag.pelvis.add_child(ag.spine)
	_add_capsule(ag.spine, "LowerTorso", 0.135, 0.28, Vector3(0.0, 0.12, 0.0), mat_top)

	ag.chest = Node3D.new()
	ag.chest.name = "Chest"
	ag.chest.position = Vector3(0.0, 0.24, 0.0)
	ag.spine.add_child(ag.chest)
	_add_capsule(ag.chest, "UpperTorso", 0.155, 0.34, Vector3(0.0, 0.12, 0.0), mat_top)
	# Collar / tie / chitenge trim accent
	_add_box(ag.chest, "CollarAccent", Vector3(0.14, 0.07, 0.16), Vector3(0.0, 0.25, 0.02), mat_accent)

	if bag_kind == "backpack":
		_add_box(ag.chest, "Backpack", Vector3(0.24, 0.34, 0.14), Vector3(0.0, 0.10, -0.18), mat_accent)
	elif bag_kind == "shoulder":
		_add_box(ag.chest, "ShoulderStrap", Vector3(0.04, 0.30, 0.18), Vector3(0.14, 0.12, 0.0), mat_accent)

	# 3. NECK -> HEAD
	ag.neck = Node3D.new()
	ag.neck.name = "Neck"
	ag.neck.position = Vector3(0.0, 0.29, 0.0)
	ag.chest.add_child(ag.neck)
	_add_cylinder(ag.neck, "NeckMesh", 0.052, 0.058, 0.10, Vector3(0.0, 0.04, 0.0), mat_skin)

	ag.head = Node3D.new()
	ag.head.name = "Head"
	ag.head.position = Vector3(0.0, 0.09, 0.0)
	ag.neck.add_child(ag.head)
	_add_sphere(ag.head, "Cranium", 0.108, Vector3(0.0, 0.10, 0.0), mat_skin)
	_add_sphere(ag.head, "HairCap", 0.114, Vector3(0.0, 0.125, -0.015), mat_hair)

	# 4. SHOULDERS -> UPPER ARMS -> FOREARMS -> HANDS (Left & Right)
	ag.shoulder_l = Node3D.new()
	ag.shoulder_l.name = "ShoulderL"
	ag.shoulder_l.position = Vector3(0.16, 0.23, 0.0)
	ag.chest.add_child(ag.shoulder_l)

	ag.upper_arm_l = Node3D.new()
	ag.upper_arm_l.name = "UpperArmL"
	ag.upper_arm_l.position = Vector3(0.055, -0.01, 0.0)
	ag.shoulder_l.add_child(ag.upper_arm_l)
	_add_capsule(ag.upper_arm_l, "UpperArmLMesh", 0.046, 0.28, Vector3(0.0, -0.14, 0.0), mat_top)

	ag.forearm_l = Node3D.new()
	ag.forearm_l.name = "ForearmL"
	ag.forearm_l.position = Vector3(0.0, -0.28, 0.0)
	ag.upper_arm_l.add_child(ag.forearm_l)
	_add_capsule(ag.forearm_l, "ForearmLMesh", 0.038, 0.25, Vector3(0.0, -0.125, 0.0), mat_skin)

	ag.hand_l = Node3D.new()
	ag.hand_l.name = "HandL"
	ag.hand_l.position = Vector3(0.0, -0.25, 0.0)
	ag.forearm_l.add_child(ag.hand_l)
	_add_box(ag.hand_l, "HandLMesh", Vector3(0.045, 0.09, 0.065), Vector3(0.0, -0.04, 0.01), mat_skin)
	if bag_kind == "tote":
		_add_box(ag.hand_l, "ToteBag", Vector3(0.10, 0.26, 0.24), Vector3(0.03, -0.18, 0.0), mat_accent)

	ag.shoulder_r = Node3D.new()
	ag.shoulder_r.name = "ShoulderR"
	ag.shoulder_r.position = Vector3(-0.16, 0.23, 0.0)
	ag.chest.add_child(ag.shoulder_r)

	ag.upper_arm_r = Node3D.new()
	ag.upper_arm_r.name = "UpperArmR"
	ag.upper_arm_r.position = Vector3(-0.055, -0.01, 0.0)
	ag.shoulder_r.add_child(ag.upper_arm_r)
	_add_capsule(ag.upper_arm_r, "UpperArmRMesh", 0.046, 0.28, Vector3(0.0, -0.14, 0.0), mat_top)

	ag.forearm_r = Node3D.new()
	ag.forearm_r.name = "ForearmR"
	ag.forearm_r.position = Vector3(0.0, -0.28, 0.0)
	ag.upper_arm_r.add_child(ag.forearm_r)
	_add_capsule(ag.forearm_r, "ForearmRMesh", 0.038, 0.25, Vector3(0.0, -0.125, 0.0), mat_skin)

	ag.hand_r = Node3D.new()
	ag.hand_r.name = "HandR"
	ag.hand_r.position = Vector3(0.0, -0.25, 0.0)
	ag.forearm_r.add_child(ag.hand_r)
	_add_box(ag.hand_r, "HandRMesh", Vector3(0.045, 0.09, 0.065), Vector3(0.0, -0.04, 0.01), mat_skin)
	if bag_kind == "briefcase":
		_add_box(ag.hand_r, "Briefcase", Vector3(0.09, 0.26, 0.34), Vector3(-0.04, -0.17, 0.0), mat_shoes)

	# 5. THIGHS -> SHINS -> FEET (Left & Right)
	var leg_mat: StandardMaterial3D = mat_skin if is_skirt else mat_bottom

	ag.thigh_l = Node3D.new()
	ag.thigh_l.name = "ThighL"
	ag.thigh_l.position = Vector3(0.095, -0.04, 0.0)
	ag.pelvis.add_child(ag.thigh_l)
	_add_capsule(ag.thigh_l, "ThighLMesh", 0.064, 0.42, Vector3(0.0, -0.21, 0.0), leg_mat)

	ag.shin_l = Node3D.new()
	ag.shin_l.name = "ShinL"
	ag.shin_l.position = Vector3(0.0, -0.43, 0.0)
	ag.thigh_l.add_child(ag.shin_l)
	_add_capsule(ag.shin_l, "ShinLMesh", 0.050, 0.41, Vector3(0.0, -0.205, 0.0), leg_mat)

	ag.foot_l = Node3D.new()
	ag.foot_l.name = "FootL"
	ag.foot_l.position = Vector3(0.0, -0.42, 0.0)
	ag.shin_l.add_child(ag.foot_l)
	_add_box(ag.foot_l, "ShoeL", Vector3(0.088, 0.065, 0.22), Vector3(0.0, -0.025, 0.055), mat_shoes)

	ag.thigh_r = Node3D.new()
	ag.thigh_r.name = "ThighR"
	ag.thigh_r.position = Vector3(-0.095, -0.04, 0.0)
	ag.pelvis.add_child(ag.thigh_r)
	_add_capsule(ag.thigh_r, "ThighRMesh", 0.064, 0.42, Vector3(0.0, -0.21, 0.0), leg_mat)

	ag.shin_r = Node3D.new()
	ag.shin_r.name = "ShinR"
	ag.shin_r.position = Vector3(0.0, -0.43, 0.0)
	ag.thigh_r.add_child(ag.shin_r)
	_add_capsule(ag.shin_r, "ShinRMesh", 0.050, 0.41, Vector3(0.0, -0.205, 0.0), leg_mat)

	ag.foot_r = Node3D.new()
	ag.foot_r.name = "FootR"
	ag.foot_r.position = Vector3(0.0, -0.42, 0.0)
	ag.shin_r.add_child(ag.foot_r)
	_add_box(ag.foot_r, "ShoeR", Vector3(0.088, 0.065, 0.22), Vector3(0.0, -0.025, 0.055), mat_shoes)


# =============================================================================
# LOCOMOTION, SIDEWALK/CROSSWALK NAVIGATION & FULL-JOINT BIOMECHANICS
# =============================================================================

func _step_pedestrian(ag: PedestrianAgent, self_idx: int, delta: float, player_xz: Vector2) -> void:
	ag.idle_time += delta
	if ag.waypoints.size() < 2:
		_apply_full_joint_biomechanics(ag, delta, true)
		return

	# Brief traffic look pause before stepping onto a zebra crosswalk
	if ag.pause_timer > 0.0:
		ag.pause_timer = maxf(0.0, ag.pause_timer - delta)
		ag.current_speed = move_toward(ag.current_speed, 0.0, 5.5 * delta)
		ag.crosswalk_look_phase += delta * 5.2
		_apply_full_joint_biomechanics(ag, delta, true)
		return

	var target_xz: Vector2 = ag.waypoints[ag.waypoint_index]
	var to_target: Vector2 = target_xz - ag.pos_xz
	var dist: float = to_target.length()

	if dist < 0.75:
		_advance_waypoint(ag)
		target_xz = ag.waypoints[ag.waypoint_index]
		to_target = target_xz - ag.pos_xz
		dist = to_target.length()

	var move_dir: Vector2 = to_target / maxf(dist, 0.001)

	# Social avoidance against nearby pedestrians & player (never pushing onto road lanes)
	var avoid := Vector2.ZERO
	var p_delta: Vector2 = ag.pos_xz - player_xz
	var p_dist: float = p_delta.length()
	if p_dist > 0.01 and p_dist < player_avoidance_radius:
		avoid += (p_delta / p_dist) * ((player_avoidance_radius - p_dist) / player_avoidance_radius) * 0.9

	for j: int in range(_agents.size()):
		if j == self_idx:
			continue
		var other: PedestrianAgent = _agents[j]
		var o_delta: Vector2 = ag.pos_xz - other.pos_xz
		var o_dist_sq: float = o_delta.length_squared()
		if o_dist_sq > 0.0004 and o_dist_sq < social_avoidance_radius * social_avoidance_radius:
			var o_dist: float = sqrt(o_dist_sq)
			avoid += (o_delta / o_dist) * ((social_avoidance_radius - o_dist) / social_avoidance_radius) * 0.55

	var steered_dir: Vector2 = (move_dir + avoid * 0.65).normalized()
	var in_cw: bool = is_point_in_crosswalk(ag.pos_xz)
	ag.is_crossing_road = in_cw
	var desired_speed: float = ag.walk_speed * (1.22 if in_cw else 1.0)
	ag.current_speed = move_toward(ag.current_speed, desired_speed, 4.0 * delta)

	var candidate_xz: Vector2 = ag.pos_xz + steered_dir * ag.current_speed * delta
	# Hard guarantee: never allow lateral avoidance to push pedestrian into a road lane!
	if is_point_on_road_lane(candidate_xz):
		var direct_xz: Vector2 = ag.pos_xz + move_dir * ag.current_speed * delta
		if not is_point_on_road_lane(direct_xz):
			candidate_xz = direct_xz
			steered_dir = move_dir
		else:
			candidate_xz = ag.pos_xz
			ag.current_speed = 0.0

	ag.pos_xz = candidate_xz
	var desired_yaw: float = atan2(steered_dir.x, steered_dir.y)
	var prev_yaw: float = ag.yaw
	ag.yaw = lerp_angle(ag.yaw, desired_yaw, clampf(7.5 * delta, 0.0, 1.0))
	ag.turn_rate = angle_difference(prev_yaw, ag.yaw) / maxf(delta, 0.001)

	var ground_y: float = _sample_pedestrian_y(ag.pos_xz, ag.zone_id)
	ag.root.position = Vector3(ag.pos_xz.x, ground_y, ag.pos_xz.y)
	ag.root.rotation.y = ag.yaw

	# Advance biomechanical stride phase proportional to ground speed
	var stride_rate: float = clampf(ag.current_speed / 1.35, 0.35, 1.45) * 5.65
	ag.stride_phase = fmod(ag.stride_phase + delta * stride_rate, TAU)
	_apply_full_joint_biomechanics(ag, delta, ag.current_speed < 0.12)


func _advance_waypoint(ag: PedestrianAgent) -> void:
	var n: int = ag.waypoints.size()
	var prev_idx: int = ag.waypoint_index
	if ag.loop_route:
		ag.waypoint_index = posmod(ag.waypoint_index + ag.direction_sign, n)
	else:
		var nxt: int = ag.waypoint_index + ag.direction_sign
		if nxt >= n or nxt < 0:
			ag.direction_sign = -ag.direction_sign
			nxt = clampi(ag.waypoint_index + ag.direction_sign, 0, n - 1)
		ag.waypoint_index = nxt

	# Check if the upcoming segment crosses a zebra crosswalk -> brief curb look-check
	if enable_crosswalk_pauses:
		var mid_xz: Vector2 = ag.waypoints[prev_idx].lerp(ag.waypoints[ag.waypoint_index], 0.5)
		if is_point_in_crosswalk(mid_xz) and not is_point_in_crosswalk(ag.pos_xz):
			ag.pause_timer = _rng.randf_range(0.32, 0.72)
			ag.crosswalk_look_phase = 0.0


## Full-joint GTA 6-style biomechanical walk & idle articulation across all 17 pivots.
func _apply_full_joint_biomechanics(ag: PedestrianAgent, delta: float, is_paused: bool) -> void:
	var blend: float = clampf(delta * 14.0, 0.0, 1.0)
	if is_paused:
		var breath: float = sin(ag.idle_time * 1.85 + ag.sway_seed)
		var shift: float = sin(ag.idle_time * 0.65 + ag.sway_seed)
		var look_yaw: float = sin(ag.crosswalk_look_phase) * 0.42 if ag.pause_timer > 0.0 else sin(ag.idle_time * 0.5 + ag.sway_seed) * 0.12

		ag.pelvis.position = ag.pelvis.position.lerp(Vector3(shift * 0.014, ag.pelvis_base_y + breath * 0.003, 0.0), blend)
		ag.pelvis.rotation = ag.pelvis.rotation.lerp(Vector3(0.01 * breath, shift * 0.03, shift * 0.028), blend)
		ag.spine.rotation = ag.spine.rotation.lerp(Vector3(-0.01 + breath * 0.012, -shift * 0.015, -shift * 0.016), blend)
		ag.chest.rotation = ag.chest.rotation.lerp(Vector3(breath * 0.015, -shift * 0.012, -shift * 0.010), blend)
		ag.neck.rotation = ag.neck.rotation.lerp(Vector3(-breath * 0.01, look_yaw * 0.45, 0.0), blend)
		ag.head.rotation = ag.head.rotation.lerp(Vector3(0.02 * breath, look_yaw * 0.55, 0.0), blend)

		# Relaxed arms with bent elbows (~20 deg) — NEVER stiff straight arms or T-pose!
		ag.shoulder_l.rotation = ag.shoulder_l.rotation.lerp(Vector3(0.0, 0.0, -0.02 * breath), blend)
		ag.shoulder_r.rotation = ag.shoulder_r.rotation.lerp(Vector3(0.0, 0.0, 0.02 * breath), blend)
		ag.upper_arm_l.rotation = ag.upper_arm_l.rotation.lerp(Vector3(0.04 * breath, 0.0, -0.06), blend)
		ag.upper_arm_r.rotation = ag.upper_arm_r.rotation.lerp(Vector3(-0.04 * breath, 0.0, 0.06), blend)
		ag.forearm_l.rotation = ag.forearm_l.rotation.lerp(Vector3(-0.36 - 0.03 * breath, 0.0, 0.0), blend)
		ag.forearm_r.rotation = ag.forearm_r.rotation.lerp(Vector3(-0.34 + 0.03 * breath, 0.0, 0.0), blend)
		ag.hand_l.rotation = ag.hand_l.rotation.lerp(Vector3(0.04 * breath, 0.0, -0.05), blend)
		ag.hand_r.rotation = ag.hand_r.rotation.lerp(Vector3(-0.04 * breath, 0.0, 0.05), blend)

		ag.thigh_l.rotation = ag.thigh_l.rotation.lerp(Vector3(0.02, 0.0, 0.02), blend)
		ag.thigh_r.rotation = ag.thigh_r.rotation.lerp(Vector3(-0.02, 0.0, -0.02), blend)
		ag.shin_l.rotation = ag.shin_l.rotation.lerp(Vector3(0.06, 0.0, 0.0), blend)
		ag.shin_r.rotation = ag.shin_r.rotation.lerp(Vector3(0.06, 0.0, 0.0), blend)
		ag.foot_l.rotation = ag.foot_l.rotation.lerp(Vector3.ZERO, blend)
		ag.foot_r.rotation = ag.foot_r.rotation.lerp(Vector3.ZERO, blend)
		return

	# Active full-joint biomechanical walk cycle
	var spd_r: float = clampf(ag.current_speed / 1.35, 0.40, 1.35)
	var ph: float = ag.stride_phase
	var s: float = sin(ph)           # +1 = Left leg forward / Right stance
	var c: float = cos(ph)           # +1 = Left heel strike
	var dbl: float = -cos(ph * 2.0)  # Double-frequency vertical bob
	var turn_bank: float = clampf(-ag.turn_rate * 0.04, -0.12, 0.12)
	var look_turn: float = clampf(ag.turn_rate * 0.10, -0.28, 0.28)
	var ambient_glance: float = sin(ag.idle_time * 0.55 + ag.sway_seed) * 0.08

	# 1. Pelvis: double-frequency vertical bob + lateral weight shift + pelvic drop + yaw
	var target_pelvis_pos := Vector3(-s * 0.034 * spd_r, ag.pelvis_base_y + dbl * 0.026 * spd_r, 0.0)
	var target_pelvis_rot := Vector3(0.038 * spd_r + 0.018 * dbl, -s * 0.145 * spd_r, -s * 0.085 * spd_r + turn_bank * 0.35)
	ag.pelvis.position = ag.pelvis.position.lerp(target_pelvis_pos, blend)
	ag.pelvis.rotation = ag.pelvis.rotation.lerp(target_pelvis_rot, blend)

	# 2. Spine & Chest: expressive counter-twist against pelvis + speed-proportional forward lean
	var lean: float = 0.072 * spd_r
	ag.spine.rotation = ag.spine.rotation.lerp(Vector3(lean * 0.45, s * 0.075 * spd_r, s * 0.034 * spd_r), blend)
	ag.chest.rotation = ag.chest.rotation.lerp(Vector3(lean * 0.55, s * 0.105 * spd_r, s * 0.030 * spd_r + turn_bank * 0.30), blend)

	# 3. Neck & Head: vestibular stabilization + look-into-turn
	ag.neck.rotation = ag.neck.rotation.lerp(Vector3(-lean * 0.45, -s * 0.052 * spd_r + look_turn * 0.4 + ambient_glance * 0.4, -s * 0.022 * spd_r), blend)
	ag.head.rotation = ag.head.rotation.lerp(Vector3(-lean * 0.30 - dbl * 0.018, -s * 0.042 * spd_r + look_turn * 0.5 + ambient_glance * 0.6, -turn_bank * 0.4), blend)

	# 4. Shoulders: clavicle roll & counter-yaw protraction
	ag.shoulder_l.rotation = ag.shoulder_l.rotation.lerp(Vector3(0.0, s * 0.11 * spd_r, -0.055 * s * spd_r), blend)
	ag.shoulder_r.rotation = ag.shoulder_r.rotation.lerp(Vector3(0.0, s * 0.11 * spd_r, -0.055 * s * spd_r), blend)

	# 5. Arms: fluid GTA 6 out-of-phase shoulder swing + relaxed bent elbows (20-38 deg) + wrist follow-through
	ag.upper_arm_l.rotation = ag.upper_arm_l.rotation.lerp(Vector3(s * 0.50 * spd_r - 0.04, -s * 0.08 * spd_r, -0.09 - 0.03 * absf(s)), blend)
	ag.upper_arm_r.rotation = ag.upper_arm_r.rotation.lerp(Vector3(-s * 0.50 * spd_r - 0.04, -s * 0.08 * spd_r, 0.09 + 0.03 * absf(s)), blend)

	var elb_l: float = -0.36 - maxf(0.0, -s) * 0.30 * spd_r - maxf(0.0, s) * 0.04
	var elb_r: float = -0.36 - maxf(0.0, s) * 0.30 * spd_r - maxf(0.0, -s) * 0.04
	ag.forearm_l.rotation = ag.forearm_l.rotation.lerp(Vector3(elb_l, 0.0, 0.0), blend)
	ag.forearm_r.rotation = ag.forearm_r.rotation.lerp(Vector3(elb_r, 0.0, 0.0), blend)

	var s_lag: float = sin(ph - 0.55)
	ag.hand_l.rotation = ag.hand_l.rotation.lerp(Vector3(s_lag * 0.20 * spd_r, 0.0, -0.08), blend)
	ag.hand_r.rotation = ag.hand_r.rotation.lerp(Vector3(-s_lag * 0.20 * spd_r, 0.0, 0.08), blend)

	# 6. Legs & Feet: hip stride, swing knee flexion + heel-strike shock absorption, ankle articulation
	ag.thigh_l.rotation = ag.thigh_l.rotation.lerp(Vector3(-s * 0.50 * spd_r, 0.0, 0.02 * s), blend)
	ag.thigh_r.rotation = ag.thigh_r.rotation.lerp(Vector3(s * 0.50 * spd_r, 0.0, 0.02 * s), blend)

	var l_swing_knee: float = maxf(0.0, c) * 0.76 * spd_r
	var l_strike_absorb: float = maxf(0.0, sin(ph - 0.35)) * 0.19 * spd_r
	var r_swing_knee: float = maxf(0.0, -c) * 0.76 * spd_r
	var r_strike_absorb: float = maxf(0.0, -sin(ph - 0.35)) * 0.19 * spd_r
	ag.shin_l.rotation = ag.shin_l.rotation.lerp(Vector3(0.08 + l_swing_knee + l_strike_absorb, 0.0, 0.0), blend)
	ag.shin_r.rotation = ag.shin_r.rotation.lerp(Vector3(0.08 + r_swing_knee + r_strike_absorb, 0.0, 0.0), blend)

	ag.foot_l.rotation = ag.foot_l.rotation.lerp(Vector3(-s * 0.25 * spd_r - c * 0.14 * spd_r, 0.0, 0.0), blend)
	ag.foot_r.rotation = ag.foot_r.rotation.lerp(Vector3(s * 0.25 * spd_r + c * 0.14 * spd_r, 0.0, 0.0), blend)


# =============================================================================
# GROUNDING & MESH PRIMITIVE HELPERS
# =============================================================================

func _sample_pedestrian_y(xz: Vector2, zone_id: String) -> float:
	var base_y: float = 0.0
	if _ground_height_fn.is_valid():
		base_y = float(_ground_height_fn.call(xz.x, xz.y))
	else:
		var p: Node = get_parent()
		if p != null and p.has_method("get_ground_height"):
			base_y = float(p.call("get_ground_height", xz.x, xz.y))
	if is_point_in_crosswalk(xz):
		return base_y + CROSSWALK_SURFACE_OFFSET_Y
	if zone_id == "first_street_mall":
		return base_y + FIRST_ST_MALL_OFFSET_Y
	return base_y + SIDEWALK_SURFACE_OFFSET_Y


func _clear_pedestrians() -> void:
	for ag: PedestrianAgent in _agents:
		if is_instance_valid(ag.root):
			ag.root.queue_free()
	_agents.clear()
	_zone_counts.clear()


func _get_cached_mat(key: String, albedo: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = clampf(roughness, 0.68, 0.94)
	mat.metallic = clampf(metallic, 0.0, 0.12)
	_mat_cache[key] = mat
	return mat


func _add_capsule(parent: Node3D, part_name: String, radius: float, height: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 4
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)


func _add_cylinder(parent: Node3D, part_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = 10
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func _add_box(parent: Node3D, part_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func _add_sphere(parent: Node3D, part_name: String, radius: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)

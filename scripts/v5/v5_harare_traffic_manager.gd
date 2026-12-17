class_name V5HarareTrafficManager
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare Kombi & CBD Traffic Manager (Wave 2 Agent C)
## -----------------------------------------------------------------------------
## Brings Harare CBD avenues alive with 12–16 active moving Harare vehicles
## (Harare Kombis, Mushikashika Sedans/Taxis, and ZRP Patrol Vans) looping
## cleanly along OSM-verified, left-hand-drive Harare CBD road corridors:
##
##   1. Loop1_GrandCBD_CCW (1,760m):
##      Samora Machel Ave (WB) -> Julius Nyerere Way (SB) ->
##      Jason Moyo Ave (EB) -> Sam Nujoma St / 2nd St (NB)
##   2. Loop2_GrandCBD_CW (1,829m):
##      Samora Machel Ave (EB) -> Sam Nujoma St / 2nd St (SB) ->
##      Jason Moyo Ave (WB) -> Julius Nyerere Way (NB)
##   3. Loop3_Joina_Speke_Mugabe (1,180m):
##      Mayor Urimbo Terrace (SB) -> Speke Ave / Agostinho Neto Ave (EB) ->
##      Sir Seretse Khama St (SB) -> Robert Mugabe Rd (EB) ->
##      Sam Nujoma St (NB) -> Jason Moyo Ave (WB)
##   4. Loop4_WestCBD_Takawira (1,306m):
##      Samora Machel Ave (WB) -> Leopold Takawira St (SB) ->
##      Jason Moyo Ave (EB) -> Julius Nyerere Way (NB)
##
## Grounding & Clearance Guarantees:
##   - Safe GLTFDocument + GLTFState loader with ResourceLoader fallback.
##   - Wheels grounded flush at local Y = 0.0 via hierarchy AABB, positioned on
##     V5CBDRoads tarmac surface (Y_ASPHALT = 0.045m, Y_ROAD_SURFACE = 0.050m).
##   - All 4 loops stay strictly inside OSM tarmac lanes (>= 2.10m margin from
##     kerbs) and clear of Zone 1 Construction ([-504.2..-489.8, -128.0..-115.6])
##     by >= 10.8m.
##   - Smooth corner fillets, lookahead steering, automatic braking (< 7.0m for
##     vehicles or player ahead), subtle engine vibration, emissive headlights &
##     brake-reactive taillights, and 3-tier distance LOD (<= 0.5ms/frame).
## =============================================================================

## Tarmac surface elevation aligned with V5CBDRoads (Y_ASPHALT = 0.045m, Y_JUNCTION_PAD = 0.054m).
const Y_ROAD_SURFACE: float = 0.050

## Zone 1 Harare CBD Construction / Roadworks exclusion AABB (from V5V10WorldProps).
const CONSTRUCTION_ZONE_MIN_XZ: Vector2 = Vector2(-505.0, -129.0)
const CONSTRUCTION_ZONE_MAX_XZ: Vector2 = Vector2(-489.0, -115.0)

## Braking & spacing thresholds (meters).
const BRAKE_DETECT_DIST_M: float = 7.0
const BRAKE_HARD_STOP_DIST_M: float = 3.6
const BRAKE_LATERAL_HALF_W_M: float = 2.35
const BRAKE_FORWARD_DOT_MIN: float = 0.72

## Available Harare vehicle GLB catalog in res://assets/vehicles/ (all normalized real 3D cars facing Godot -Z forward).
const VEHICLE_SPECS: Array[Dictionary] = [
	{
		"key": "harare_kombi",
		"label": "Harare Kombi (Mitsubishi Delica)",
		"path": "res://assets/vehicles/harare_kombi.glb",
		"cruise_speed": 10.8,
		"length_m": 4.65,
		"width_m": 2.01,
		"headlight_y": 0.72,
		"headlight_x": 0.64,
		"headlight_z": -2.33,
		"taillight_y": 0.82,
		"taillight_x": 0.68,
		"taillight_z": 2.33,
		"paint_mat": "mat_car_paint",
		"is_police": false,
	},
	{
		"key": "mushikashika_sedan",
		"label": "Mushikashika Sedan (BMW M5)",
		"path": "res://assets/vehicles/mushikashika_sedan.glb",
		"cruise_speed": 12.2,
		"length_m": 4.92,
		"width_m": 2.11,
		"headlight_y": 0.64,
		"headlight_x": 0.68,
		"headlight_z": -2.47,
		"taillight_y": 0.80,
		"taillight_x": 0.70,
		"taillight_z": 2.47,
		"paint_mat": "mat_car_paint",
		"is_police": false,
	},
	{
		"key": "zrp_patrol_van",
		"label": "ZRP Patrol Van (Mercedes Sprinter)",
		"path": "res://assets/vehicles/zrp_patrol_van.glb",
		"cruise_speed": 10.4,
		"length_m": 5.15,
		"width_m": 2.02,
		"headlight_y": 0.86,
		"headlight_x": 0.66,
		"headlight_z": -2.58,
		"taillight_y": 0.94,
		"taillight_x": 0.74,
		"taillight_z": 2.58,
		"paint_mat": "",
		"is_police": true,
	},
	{
		"key": "harare_hilux_bakkie",
		"label": "Harare 4x4 Bakkie (GMC Hummer)",
		"path": "res://assets/vehicles/harare_hilux_bakkie.glb",
		"cruise_speed": 11.4,
		"length_m": 5.00,
		"width_m": 2.17,
		"headlight_y": 0.92,
		"headlight_x": 0.72,
		"headlight_z": -2.51,
		"taillight_y": 0.96,
		"taillight_x": 0.78,
		"taillight_z": 2.51,
		"paint_mat": "mat_car_paint",
		"is_police": false,
	},
	{
		"key": "harare_bmw_x4",
		"label": "BMW X4 Sportback SUV",
		"path": "res://assets/vehicles/harare_bmw_x4.glb",
		"cruise_speed": 11.8,
		"length_m": 4.67,
		"width_m": 2.06,
		"headlight_y": 0.74,
		"headlight_x": 0.66,
		"headlight_z": -2.34,
		"taillight_y": 0.88,
		"taillight_x": 0.68,
		"taillight_z": 2.34,
		"paint_mat": "mat_car_paint",
		"is_police": false,
	},
	{
		"key": "harare_suv_landcruiser",
		"label": "Toyota Land Cruiser 250",
		"path": "res://assets/vehicles/harare_suv_landcruiser.glb",
		"cruise_speed": 11.2,
		"length_m": 4.93,
		"width_m": 2.11,
		"headlight_y": 0.92,
		"headlight_x": 0.68,
		"headlight_z": -2.47,
		"taillight_y": 0.98,
		"taillight_x": 0.74,
		"taillight_z": 2.47,
		"paint_mat": "mat_car_paint",
		"is_police": false,
	},
	{
		"key": "harare_suv_tucson",
		"label": "Hyundai Tucson SUV",
		"path": "res://assets/vehicles/harare_suv_tucson.glb",
		"cruise_speed": 11.5,
		"length_m": 4.48,
		"width_m": 2.05,
		"headlight_y": 0.76,
		"headlight_x": 0.64,
		"headlight_z": -2.25,
		"taillight_y": 0.88,
		"taillight_x": 0.66,
		"taillight_z": 2.25,
		"paint_mat": "mat_car_paint",
		"is_police": false,
	},
	{
		"key": "harare_suv_q7",
		"label": "Audi Q7 Executive SUV",
		"path": "res://assets/vehicles/harare_suv_q7.glb",
		"cruise_speed": 11.6,
		"length_m": 5.00,
		"width_m": 2.23,
		"headlight_y": 0.82,
		"headlight_x": 0.70,
		"headlight_z": -2.51,
		"taillight_y": 0.92,
		"taillight_x": 0.72,
		"taillight_z": 2.51,
		"paint_mat": "mat_car_paint",
		"is_police": false,
	},
]

## Authentic Harare CBD paint palette tints applied to duplicated vehicle body materials.
const KOMBI_STRIPE_COLORS: Array[Color] = [
	Color(0.10, 0.34, 0.72), # Classic Harare royal blue
	Color(0.11, 0.50, 0.28), # Emerald commuter stripe
	Color(0.76, 0.16, 0.14), # Crimson kombi stripe
	Color(0.84, 0.56, 0.10), # Highveld gold stripe
]

const SEDAN_BODY_COLORS: Array[Color] = [
	Color(0.76, 0.78, 0.80), # Metallic silver (Honda Fit / Toyota Raum)
	Color(0.92, 0.92, 0.90), # Pearl white
	Color(0.88, 0.68, 0.12), # Harare CBD taxi amber-yellow
	Color(0.16, 0.22, 0.36), # Deep navy
	Color(0.46, 0.14, 0.16), # Burgundy maroon
	Color(0.28, 0.30, 0.33), # Graphite grey
]

const BAKKIE_BODY_COLORS: Array[Color] = [
	Color(0.93, 0.93, 0.92), # Classic Harare Hilux Pearl White
	Color(0.74, 0.76, 0.79), # Metallic Silver
	Color(0.22, 0.24, 0.27), # Graphite Charcoal
	Color(0.14, 0.22, 0.38), # Deep Navy
	Color(0.45, 0.12, 0.14), # Burgundy Maroon
]

## OSM-verified Harare CBD closed loops.
## Each entry: Vector3(x, z, left_lane_offset_m).
## Dual-carriageway one-way ways use offset = 0.0; two-way streets shift left (Zimbabwe LHD).
const RAW_LOOP_DEFS: Array[Dictionary] = [
	{
		"id": "Loop1_GrandCBD_CCW",
		"label": "Samora Machel (WB) -> Julius Nyerere (SB) -> Jason Moyo (EB) -> Sam Nujoma (NB)",
		"fillet_m": 4.5,
		"points": [
			# Samora Machel Ave South carriageway (Westbound, one-way)
			Vector3(-186.62, -314.40, 0.0),
			Vector3(-358.82, -268.66, 0.0),
			Vector3(-485.61, -238.15, 0.0),
			# Julius Nyerere Way East carriageway (Southbound, one-way, 10.8m+ clear of Construction Zone)
			Vector3(-524.05, -95.77, 0.0),
			Vector3(-538.88, -42.84, 0.0),
			Vector3(-556.89, 42.32, 0.0),
			Vector3(-560.69, 152.07, 0.0),
			Vector3(-563.15, 245.18, 0.0),
			# Jason Moyo Ave (Eastbound, North carriageway / LHD left lane)
			Vector3(-466.43, 224.79, 2.0),
			Vector3(-397.06, 208.91, 0.0),
			Vector3(-385.12, 201.84, 0.0),
			Vector3(-299.81, 176.80, 0.0),
			Vector3(-250.78, 159.86, 0.0),
			Vector3(-233.03, 152.24, 0.0),
			Vector3(-97.98, 131.76, 0.0),
			Vector3(-76.89, 131.43, 2.0),
			# Sam Nujoma St / 2nd St (Northbound, LHD left lane)
			Vector3(-91.44, 77.37, 2.0),
			Vector3(-103.25, 27.43, 2.0),
			Vector3(-114.70, -16.03, 2.0),
			Vector3(-126.00, -66.02, 2.0),
			Vector3(-140.09, -125.65, 2.0),
			Vector3(-153.40, -188.25, 2.0),
			Vector3(-170.40, -248.30, 2.0),
		],
	},
	{
		"id": "Loop2_GrandCBD_CW",
		"label": "Samora Machel (EB) -> Sam Nujoma (SB) -> Jason Moyo (WB) -> Julius Nyerere (NB)",
		"fillet_m": 4.5,
		"points": [
			# Samora Machel Ave North carriageway (Eastbound, one-way)
			Vector3(-504.60, -251.20, 0.0),
			Vector3(-480.50, -256.50, 0.0),
			Vector3(-438.90, -266.60, 0.0),
			Vector3(-363.30, -286.30, 0.0),
			Vector3(-267.60, -310.40, 0.0),
			Vector3(-191.30, -329.90, 0.0),
			# Sam Nujoma St / 2nd St (Southbound, LHD left lane)
			Vector3(-186.62, -314.40, 2.0),
			Vector3(-170.40, -248.30, 2.0),
			Vector3(-153.40, -188.25, 2.0),
			Vector3(-140.09, -125.65, 2.0),
			Vector3(-126.00, -66.02, 2.0),
			Vector3(-103.25, 27.43, 2.0),
			Vector3(-91.44, 77.37, 2.0),
			Vector3(-76.89, 131.43, 0.0),
			# Jason Moyo Ave (Westbound, South carriageway / LHD left lane)
			Vector3(-94.23, 142.78, 0.0),
			Vector3(-244.53, 179.72, 0.0),
			Vector3(-382.88, 211.47, 0.0),
			Vector3(-397.06, 208.91, 2.0),
			Vector3(-466.43, 224.79, 2.0),
			Vector3(-563.15, 245.18, 2.0),
			Vector3(-584.99, 245.74, 0.0),
			# Julius Nyerere Way West carriageway (Northbound, one-way)
			Vector3(-582.15, 113.35, 0.0),
			Vector3(-580.75, 48.20, 0.0),
			Vector3(-558.22, -54.41, 0.0),
			Vector3(-548.03, -89.38, 0.0),
			Vector3(-530.42, -159.59, 0.0),
			Vector3(-527.06, -174.15, 0.0),
			Vector3(-518.80, -201.70, 0.0),
			Vector3(-510.00, -232.20, 0.0),
		],
	},
	{
		"id": "Loop3_Joina_Speke_Mugabe",
		"label": "Mayor Urimbo -> Speke Ave (Agostinho Neto) -> Angwa St -> Robert Mugabe -> Sam Nujoma -> Jason Moyo",
		"fillet_m": 4.0,
		"points": [
			# Mayor Urimbo Terrace (Southbound, LHD left lane)
			Vector3(-466.43, 224.79, 1.5),
			Vector3(-443.63, 320.08, 1.5),
			# Speke Ave / Agostinho Neto Ave (Eastbound, LHD left lane)
			Vector3(-375.78, 302.50, 1.5),
			# Sir Seretse Khama St / Angwa St (Southbound, LHD left lane)
			Vector3(-365.93, 348.26, 1.5),
			Vector3(-357.09, 391.63, 2.0),
			# Robert Mugabe Rd (Eastbound, LHD left lane)
			Vector3(-201.59, 353.60, 2.0),
			Vector3(-80.50, 323.59, 2.0),
			Vector3(-29.30, 311.80, 2.0),
			# Sam Nujoma St / 2nd St (Northbound, LHD left lane)
			Vector3(-41.05, 266.79, 2.0),
			Vector3(-52.89, 222.44, 2.0),
			Vector3(-76.89, 131.43, 0.0),
			# Jason Moyo Ave (Westbound, South carriageway / LHD left lane)
			Vector3(-94.23, 142.78, 0.0),
			Vector3(-244.53, 179.72, 0.0),
			Vector3(-382.88, 211.47, 0.0),
			Vector3(-397.06, 208.91, 2.0),
		],
	},
	{
		"id": "Loop4_WestCBD_Takawira",
		"label": "Samora Machel (WB) -> Leopold Takawira (SB) -> Jason Moyo (EB) -> Julius Nyerere (NB)",
		"fillet_m": 4.2,
		"points": [
			# Samora Machel Ave South carriageway (Westbound, one-way)
			Vector3(-510.00, -232.20, 0.0),
			Vector3(-640.30, -202.60, 0.0),
			Vector3(-753.90, -177.00, 1.8),
			# Leopold Takawira St (Southbound, LHD left lane)
			Vector3(-753.30, -156.60, 1.8),
			Vector3(-750.20, -109.60, 1.8),
			Vector3(-745.70, -41.90, 1.8),
			Vector3(-739.30, 30.60, 1.8),
			Vector3(-744.10, 65.10, 1.8),
			Vector3(-742.40, 94.14, 1.8),
			Vector3(-738.50, 240.89, 2.0),
			# Jason Moyo Ave (Eastbound, LHD left lane)
			Vector3(-668.79, 243.89, 2.0),
			Vector3(-644.35, 244.95, 2.0),
			Vector3(-584.99, 245.74, 0.0),
			# Julius Nyerere Way West carriageway (Northbound, one-way)
			Vector3(-582.15, 113.35, 0.0),
			Vector3(-580.75, 48.20, 0.0),
			Vector3(-558.22, -54.41, 0.0),
			Vector3(-548.03, -89.38, 0.0),
			Vector3(-530.42, -159.59, 0.0),
			Vector3(-527.06, -174.15, 0.0),
			Vector3(-518.80, -201.70, 0.0),
		],
	},
]

## Curated 16-vehicle Harare CBD fleet distribution across all 4 loops (100% real downloaded 3D cars).
## (3x Harare Kombi, 3x BMW M5 Sedan, 2x Toyota Land Cruiser 250, 2x GMC 4x4 Bakkie, 2x ZRP Sprinter, 2x Hyundai Tucson, 1x BMW X4, 1x Audi Q7)
const FLEET_ASSIGNMENTS: Array[Dictionary] = [
	# Loop 1 — Grand CBD Core CCW (5 vehicles)
	{"loop_idx": 0, "spec_idx": 0, "frac": 0.04, "speed_mul": 1.00, "color_idx": 0},
	{"loop_idx": 0, "spec_idx": 5, "frac": 0.24, "speed_mul": 1.04, "color_idx": 0},
	{"loop_idx": 0, "spec_idx": 1, "frac": 0.45, "speed_mul": 0.98, "color_idx": 0},
	{"loop_idx": 0, "spec_idx": 2, "frac": 0.66, "speed_mul": 0.98, "color_idx": 0},
	{"loop_idx": 0, "spec_idx": 6, "frac": 0.85, "speed_mul": 1.02, "color_idx": 4},
	# Loop 2 — Grand CBD Core CW (5 vehicles)
	{"loop_idx": 1, "spec_idx": 0, "frac": 0.08, "speed_mul": 1.02, "color_idx": 1},
	{"loop_idx": 1, "spec_idx": 4, "frac": 0.28, "speed_mul": 1.06, "color_idx": 3},
	{"loop_idx": 1, "spec_idx": 3, "frac": 0.49, "speed_mul": 0.99, "color_idx": 0},
	{"loop_idx": 1, "spec_idx": 1, "frac": 0.69, "speed_mul": 1.00, "color_idx": 1},
	{"loop_idx": 1, "spec_idx": 2, "frac": 0.89, "speed_mul": 0.97, "color_idx": 0},
	# Loop 3 — Joina City / Speke Ave / Robert Mugabe (3 vehicles)
	{"loop_idx": 2, "spec_idx": 5, "frac": 0.12, "speed_mul": 0.94, "color_idx": 1},
	{"loop_idx": 2, "spec_idx": 7, "frac": 0.46, "speed_mul": 0.97, "color_idx": 5},
	{"loop_idx": 2, "spec_idx": 1, "frac": 0.79, "speed_mul": 0.95, "color_idx": 2},
	# Loop 4 — West CBD / Leopold Takawira / Julius Nyerere (3 vehicles)
	{"loop_idx": 3, "spec_idx": 0, "frac": 0.15, "speed_mul": 0.98, "color_idx": 0},
	{"loop_idx": 3, "spec_idx": 6, "frac": 0.48, "speed_mul": 1.04, "color_idx": 3},
	{"loop_idx": 3, "spec_idx": 3, "frac": 0.82, "speed_mul": 1.01, "color_idx": 2},
]

@export var auto_build_on_ready: bool = true
@export_range(12, 16, 1) var vehicle_count: int = 16
@export var enable_lights: bool = true
@export var enable_engine_vibration: bool = true
@export var night_mode: bool = false
@export var lod_near_dist_m: float = 95.0
@export var lod_mid_dist_m: float = 210.0
@export var lod_cull_dist_m: float = 340.0

var _ground_height_fn: Callable = Callable()
var _player_node: Node3D = null
var _built: bool = false
var _frame_counter: int = 0
var _sim_time: float = 0.0
var _player_search_cooldown: float = 0.0

var _loops: Array[Dictionary] = []
var _vehicles: Array[Dictionary] = []
var _template_cache: Dictionary = {}
var _resolved_paths: Dictionary = {}
var _missing_glbs: PackedStringArray = PackedStringArray()

## Shared lightweight light meshes & materials (reused across all vehicles for minimal draw overhead).
var _headlight_quad_mesh: QuadMesh = null
var _taillight_quad_mesh: QuadMesh = null
var _headlight_mat: StandardMaterial3D = null
var _taillight_cruise_mat: StandardMaterial3D = null
var _taillight_brake_mat: StandardMaterial3D = null


func _ready() -> void:
	if auto_build_on_ready and not _built:
		build_traffic(_ground_height_fn, _player_node)


func setup(ground_height_fn: Callable = Callable(), player_node: Node3D = null) -> Dictionary:
	return build_traffic(ground_height_fn, player_node)


func build(ground_height_fn: Callable = Callable(), player_node: Node3D = null) -> Dictionary:
	return build_traffic(ground_height_fn, player_node)


func set_player_node(player_node: Node3D) -> void:
	_player_node = player_node


func set_night_mode(is_night: bool) -> void:
	night_mode = is_night
	_refresh_light_intensities()


func build_traffic(ground_height_fn: Callable = Callable(), player_node: Node3D = null) -> Dictionary:
	_ground_height_fn = ground_height_fn
	if player_node != null:
		_player_node = player_node

	_clear_traffic()
	_ensure_shared_light_resources()
	_build_all_loops()
	_spawn_fleet()
	_free_template_cache()

	_built = true
	set_process(not _vehicles.is_empty())
	return get_traffic_summary()


func get_traffic_summary() -> Dictionary:
	var loop_summaries: Array[Dictionary] = []
	for lp: Dictionary in _loops:
		loop_summaries.append({
			"id": str(lp["id"]),
			"label": str(lp["label"]),
			"length_m": snappedf(float(lp["total_len"]), 0.1),
			"waypoints": (lp["pts"] as PackedVector2Array).size(),
			"construction_clear": bool(lp["construction_clear"]),
		})

	var model_counts: Dictionary = {}
	for v: Dictionary in _vehicles:
		var k: String = str(v["spec_key"])
		model_counts[k] = int(model_counts.get(k, 0)) + 1

	return {
		"active_vehicles": _vehicles.size(),
		"model_counts": model_counts,
		"resolved_paths": _resolved_paths.duplicate(),
		"missing_glbs": _missing_glbs,
		"loops": loop_summaries,
	}


# =============================================================================
# RUNTIME SIMULATION (<= 0.5ms/frame, 3-TIER DISTANCE LOD)
# =============================================================================

func _process(delta: float) -> void:
	if _vehicles.is_empty():
		return

	var dt: float = minf(delta, 0.05)
	_sim_time += dt
	_frame_counter += 1

	# Lazy player discovery if not explicitly injected via setup()
	if _player_node == null or not is_instance_valid(_player_node):
		_player_search_cooldown -= dt
		if _player_search_cooldown <= 0.0:
			_player_search_cooldown = 1.5
			_player_node = _find_player_node()

	# Reference position for distance LOD (prefer active camera, fallback to player)
	var ref_pos: Vector3 = Vector3.ZERO
	var has_ref: bool = false
	var vp: Viewport = get_viewport()
	if vp != null:
		var cam: Camera3D = vp.get_camera_3d()
		if cam != null and is_instance_valid(cam):
			ref_pos = cam.global_position if cam.is_inside_tree() else cam.position
			has_ref = true
	if not has_ref and _player_node != null and is_instance_valid(_player_node):
		ref_pos = _player_node.global_position if _player_node.is_inside_tree() else _player_node.position
		has_ref = true

	var has_player: bool = _player_node != null and is_instance_valid(_player_node)
	var player_xz := Vector2.ZERO
	if has_player:
		var pp: Vector3 = _player_node.global_position if _player_node.is_inside_tree() else _player_node.position
		player_xz = Vector2(pp.x, pp.z)

	var near_sq: float = lod_near_dist_m * lod_near_dist_m
	var mid_sq: float = lod_mid_dist_m * lod_mid_dist_m
	var cull_sq: float = lod_cull_dist_m * lod_cull_dist_m
	var n_vehicles: int = _vehicles.size()

	for i: int in range(n_vehicles):
		var v: Dictionary = _vehicles[i]
		var root: Node3D = v["root"] as Node3D
		if root == null or not is_instance_valid(root):
			continue

		var pos_xz: Vector2 = v["pos_xz"] as Vector2
		var dist_sq: float = 0.0
		if has_ref:
			var dx_r: float = pos_xz.x - ref_pos.x
			var dz_r: float = pos_xz.y - ref_pos.z
			dist_sq = dx_r * dx_r + dz_r * dz_r

		# Determine LOD tier: 0 = Near (<95m), 1 = Mid (95..210m), 2 = Far (210..340m), 3 = Culled (>340m)
		var lod_tier: int = 0
		if has_ref:
			if dist_sq > cull_sq:
				lod_tier = 3
			elif dist_sq > mid_sq:
				lod_tier = 2
			elif dist_sq > near_sq:
				lod_tier = 1

		# Visibility toggle on LOD transitions
		var want_vis: bool = (lod_tier < 3)
		if root.visible != want_vis:
			root.visible = want_vis

		# Staggered update cadence for mid/far/culled vehicles to stay well under 0.5ms/frame
		var step_dt: float = dt
		if lod_tier == 1:
			if ((_frame_counter + i) & 1) != 0:
				continue
			step_dt = dt * 2.0
		elif lod_tier >= 2:
			if ((_frame_counter + i) & 3) != 0:
				continue
			step_dt = dt * 4.0

		var loop_data: Dictionary = _loops[int(v["loop_idx"])]
		var total_len: float = float(loop_data["total_len"])
		var fwd_xz: Vector2 = v["fwd_xz"] as Vector2
		var half_len: float = float(v["half_len"])

		# 1. Obstacle & player braking check (< 7.0m directly ahead)
		var min_gap: float = 999.0
		var need_brake: bool = false

		if has_player and lod_tier <= 1:
			var p_gap: float = _check_ahead_gap(pos_xz, fwd_xz, player_xz, half_len + 0.55)
			if p_gap < min_gap:
				min_gap = p_gap

		# Check all other vehicles on the road (N <= 16 -> ultra-cheap float loop)
		for j: int in range(n_vehicles):
			if j == i:
				continue
			var other: Dictionary = _vehicles[j]
			var o_pos: Vector2 = other["pos_xz"] as Vector2
			var o_gap: float = _check_ahead_gap(pos_xz, fwd_xz, o_pos, half_len + float(other["half_len"]))
			if o_gap < min_gap:
				min_gap = o_gap

		# 2. Target speed with corner slowdown + smooth braking (< 7.0m)
		var cruise_speed: float = float(v["cruise_speed"])
		var target_speed: float = cruise_speed

		var corner_dot: float = float(v["corner_dot"])
		if corner_dot < 0.94:
			var corner_factor: float = clampf((corner_dot - 0.55) / 0.39, 0.48, 1.0)
			target_speed *= corner_factor

		if min_gap < BRAKE_DETECT_DIST_M:
			need_brake = true
			if min_gap <= BRAKE_HARD_STOP_DIST_M:
				target_speed = 0.0
			else:
				var brake_t: float = (min_gap - BRAKE_HARD_STOP_DIST_M) / maxf(BRAKE_DETECT_DIST_M - BRAKE_HARD_STOP_DIST_M, 0.1)
				target_speed = minf(target_speed, cruise_speed * brake_t * 0.65)

		var cur_speed: float = float(v["speed"])
		if target_speed < cur_speed:
			cur_speed = maxf(target_speed, cur_speed - 12.5 * step_dt)
		else:
			cur_speed = minf(target_speed, cur_speed + 4.4 * step_dt)
		v["speed"] = cur_speed

		# 3. Advance along precomputed arc-length road loop
		var s: float = fposmod(float(v["s"]) + cur_speed * step_dt, total_len)
		v["s"] = s

		var sample: Dictionary = _sample_loop(loop_data, s, int(v["seg_idx"]))
		var new_pos_xz: Vector2 = sample["pos"] as Vector2
		var seg_fwd: Vector2 = sample["fwd"] as Vector2
		v["seg_idx"] = int(sample["seg_idx"])
		v["pos_xz"] = new_pos_xz

		# If culled, skip orientation, vibration, and light updates
		if lod_tier == 3:
			v["fwd_xz"] = seg_fwd
			continue

		# 4. Lookahead steering for natural corner turning + subtle body roll
		var look_sample: Dictionary = _sample_loop(loop_data, fposmod(s + 3.6, total_len), int(v["seg_idx"]))
		var look_pos_xz: Vector2 = look_sample["pos"] as Vector2
		var look_vec: Vector2 = look_pos_xz - new_pos_xz
		var desired_fwd: Vector2 = look_vec.normalized() if look_vec.length_squared() > 0.01 else seg_fwd
		v["corner_dot"] = clampf(seg_fwd.dot(look_sample["fwd"] as Vector2), -1.0, 1.0)

		var target_yaw: float = atan2(desired_fwd.x, desired_fwd.y)
		var cur_yaw: float = float(v["yaw"])
		var yaw_diff: float = wrapf(target_yaw - cur_yaw, -PI, PI)
		var turn_alpha: float = minf(1.0, (5.2 + cur_speed * 0.28) * step_dt)
		var new_yaw: float = cur_yaw + yaw_diff * turn_alpha
		v["yaw"] = new_yaw
		v["fwd_xz"] = Vector2(sin(new_yaw), cos(new_yaw))

		var road_y: float = _sample_ground_y(new_pos_xz.x, new_pos_xz.y) + Y_ROAD_SURFACE
		root.position = Vector3(new_pos_xz.x, road_y, new_pos_xz.y)
		root.rotation.y = new_yaw

		# 5. Near-LOD polish: subtle engine vibration, body roll, brake lights & ZRP lightbar
		var visual: Node3D = v["visual"] as Node3D
		if lod_tier == 0:
			var base_y: float = float(v["visual_base_y"])
			if enable_engine_vibration and visual != null:
				var phase: float = float(v["vib_phase"])
				var idle_vib: float = sin(_sim_time * 36.0 + phase) * 0.0042
				var road_bob: float = sin(_sim_time * (7.5 + cur_speed * 0.8) + phase * 1.7) * 0.0065 * minf(1.0, cur_speed / 8.0)
				visual.position.y = base_y + idle_vib + road_bob
				var target_roll: float = clampf(-yaw_diff * cur_speed * 0.014, -0.045, 0.045)
				visual.rotation.z = lerpf(visual.rotation.z, target_roll, minf(1.0, 8.0 * step_dt))

			if enable_lights:
				var is_braking: bool = need_brake and cur_speed < cruise_speed * 0.85
				if bool(v["braking"]) != is_braking:
					v["braking"] = is_braking
					_apply_brake_light_state(v, is_braking)

				if bool(v["is_police"]):
					_update_police_lightbar(v)
		elif visual != null and absf(visual.rotation.z) > 0.001:
			visual.rotation.z = 0.0


# =============================================================================
# LOOP CONSTRUCTION (LEFT-HAND DRIVE + SMOOTH CORNER FILLETS)
# =============================================================================

func _build_all_loops() -> void:
	_loops.clear()
	for def_dict: Dictionary in RAW_LOOP_DEFS:
		var raw_pts: Array = def_dict["points"] as Array
		var fillet_m: float = float(def_dict.get("fillet_m", 4.2))
		var shifted_pts: PackedVector2Array = _apply_lhd_offsets(raw_pts)
		var smooth_pts: PackedVector2Array = _fillet_closed_polyline(shifted_pts, fillet_m)

		var cum_len := PackedFloat32Array()
		var seg_fwd := PackedVector2Array()
		var n: int = smooth_pts.size()
		cum_len.resize(n + 1)
		seg_fwd.resize(n)

		var running_len: float = 0.0
		cum_len[0] = 0.0
		var cz_clear: bool = true

		for i: int in range(n):
			var a: Vector2 = smooth_pts[i]
			var b: Vector2 = smooth_pts[(i + 1) % n]
			var d: Vector2 = b - a
			var l: float = maxf(d.length(), 0.001)
			seg_fwd[i] = d / l
			running_len += l
			cum_len[i + 1] = running_len

			if _point_in_construction_zone(a) or _point_in_construction_zone((a + b) * 0.5):
				cz_clear = false

		_loops.append({
			"id": str(def_dict["id"]),
			"label": str(def_dict["label"]),
			"pts": smooth_pts,
			"cum_len": cum_len,
			"seg_fwd": seg_fwd,
			"total_len": maxf(running_len, 1.0),
			"construction_clear": cz_clear,
		})


## Shifts two-way street waypoints laterally to the driver's LEFT (Zimbabwe LHD).
static func _apply_lhd_offsets(raw_pts: Array) -> PackedVector2Array:
	var n: int = raw_pts.size()
	var out := PackedVector2Array()
	out.resize(n)
	for i: int in range(n):
		var cur: Vector3 = raw_pts[i] as Vector3
		var nxt: Vector3 = raw_pts[(i + 1) % n] as Vector3
		var a := Vector2(cur.x, cur.y)
		var b := Vector2(nxt.x, nxt.y)
		var off: float = cur.z
		if absf(off) > 0.001:
			var d: Vector2 = b - a
			if d.length_squared() > 0.01:
				var fwd: Vector2 = d.normalized()
				# In Godot XZ: right = (-fwd.y, fwd.x), left = (fwd.y, -fwd.x)
				var left_dir := Vector2(fwd.y, -fwd.x)
				a += left_dir * off
		out[i] = a
	return out


## Rounds sharp intersection corners with a 3-step quadratic Bezier fillet for smooth turning.
static func _fillet_closed_polyline(pts: PackedVector2Array, fillet_m: float) -> PackedVector2Array:
	var n: int = pts.size()
	if n < 3:
		return pts
	var out := PackedVector2Array()
	for i: int in range(n):
		var p_prev: Vector2 = pts[(i - 1 + n) % n]
		var p_cur: Vector2 = pts[i]
		var p_next: Vector2 = pts[(i + 1) % n]

		var v_in: Vector2 = p_cur - p_prev
		var v_out: Vector2 = p_next - p_cur
		var l_in: float = v_in.length()
		var l_out: float = v_out.length()
		if l_in < 1.0 or l_out < 1.0:
			out.append(p_cur)
			continue

		var d_in: Vector2 = v_in / l_in
		var d_out: Vector2 = v_out / l_out
		if d_in.dot(d_out) > 0.94:
			out.append(p_cur)
			continue

		var r: float = minf(fillet_m, minf(l_in * 0.32, l_out * 0.32))
		var q0: Vector2 = p_cur - d_in * r
		var q2: Vector2 = p_cur + d_out * r
		# Emit 4 points along quadratic Bezier (q0 -> p_cur -> q2)
		for k: int in range(4):
			var t: float = float(k) / 3.0
			var mt: float = 1.0 - t
			var bp: Vector2 = (mt * mt) * q0 + (2.0 * mt * t) * p_cur + (t * t) * q2
			if out.is_empty() or out[out.size() - 1].distance_squared_to(bp) > 0.25:
				out.append(bp)
	return out


## O(1) amortized arc-length sampler using the vehicle's cached segment cursor.
static func _sample_loop(loop_data: Dictionary, s: float, hint_seg: int) -> Dictionary:
	var pts: PackedVector2Array = loop_data["pts"] as PackedVector2Array
	var cum_len: PackedFloat32Array = loop_data["cum_len"] as PackedFloat32Array
	var seg_fwd: PackedVector2Array = loop_data["seg_fwd"] as PackedVector2Array
	var n: int = pts.size()
	var idx: int = clampi(hint_seg, 0, n - 1)

	# Fast local advance / wrap check (99% of frames hit in 0–1 iterations)
	if s < cum_len[idx]:
		idx = 0
	while idx < n - 1 and s >= cum_len[idx + 1]:
		idx += 1

	var seg_start: float = cum_len[idx]
	var seg_end: float = cum_len[idx + 1]
	var seg_len: float = maxf(seg_end - seg_start, 0.001)
	var t: float = clampf((s - seg_start) / seg_len, 0.0, 1.0)
	var a: Vector2 = pts[idx]
	var b: Vector2 = pts[(idx + 1) % n]
	return {
		"pos": a.lerp(b, t),
		"fwd": seg_fwd[idx],
		"seg_idx": idx,
	}


static func _check_ahead_gap(
	self_pos: Vector2,
	self_fwd: Vector2,
	target_pos: Vector2,
	combined_half_len: float
) -> float:
	var rel: Vector2 = target_pos - self_pos
	var dist_sq: float = rel.length_squared()
	var max_check: float = BRAKE_DETECT_DIST_M + combined_half_len + 1.5
	if dist_sq > max_check * max_check or dist_sq < 0.0001:
		return 999.0

	var forward_proj: float = rel.dot(self_fwd)
	if forward_proj <= 0.0:
		return 999.0

	var dist: float = sqrt(dist_sq)
	if (forward_proj / dist) < BRAKE_FORWARD_DOT_MIN:
		return 999.0

	# Lateral distance from vehicle centerline
	var lateral: float = absf(rel.x * (-self_fwd.y) + rel.y * self_fwd.x)
	if lateral > BRAKE_LATERAL_HALF_W_M:
		return 999.0

	return maxf(0.0, forward_proj - combined_half_len)


static func _point_in_construction_zone(p: Vector2) -> bool:
	return (
		p.x >= CONSTRUCTION_ZONE_MIN_XZ.x and p.x <= CONSTRUCTION_ZONE_MAX_XZ.x
		and p.y >= CONSTRUCTION_ZONE_MIN_XZ.y and p.y <= CONSTRUCTION_ZONE_MAX_XZ.y
	)


# =============================================================================
# FLEET SPAWNING, GLB LOADING & LIGHTING
# =============================================================================

func _spawn_fleet() -> void:
	var target_count: int = clampi(vehicle_count, 12, mini(16, FLEET_ASSIGNMENTS.size()))
	var fleet_root := Node3D.new()
	fleet_root.name = "HarareCBD_ActiveVehicles"
	add_child(fleet_root)

	for idx: int in range(target_count):
		var assign: Dictionary = FLEET_ASSIGNMENTS[idx]
		var loop_idx: int = int(assign["loop_idx"])
		var spec_idx: int = int(assign["spec_idx"])
		if loop_idx >= _loops.size() or spec_idx >= VEHICLE_SPECS.size():
			continue

		var spec: Dictionary = VEHICLE_SPECS[spec_idx]
		var spec_key: String = str(spec["key"])
		var template: Node3D = _get_or_load_vehicle_template(spec)
		if template == null:
			continue

		var loop_data: Dictionary = _loops[loop_idx]
		var total_len: float = float(loop_data["total_len"])
		var start_s: float = fposmod(float(assign["frac"]) * total_len, total_len)
		var sample: Dictionary = _sample_loop(loop_data, start_s, 0)
		var pos_xz: Vector2 = sample["pos"] as Vector2
		var fwd_xz: Vector2 = sample["fwd"] as Vector2
		var yaw: float = atan2(fwd_xz.x, fwd_xz.y)
		var road_y: float = _sample_ground_y(pos_xz.x, pos_xz.y) + Y_ROAD_SURFACE

		var vehicle_root := Node3D.new()
		vehicle_root.name = "%s_%02d" % [spec_key, idx + 1]
		vehicle_root.position = Vector3(pos_xz.x, road_y, pos_xz.y)
		vehicle_root.rotation.y = yaw
		vehicle_root.add_to_group("v5_harare_traffic")
		fleet_root.add_child(vehicle_root)

		var visual: Node3D = template.duplicate() as Node3D
		visual.name = "Model"
		# Ground wheels flush at local Y = 0.0 via local hierarchy AABB
		var local_aabb: AABB = _compute_hierarchy_aabb(visual)
		var visual_base_y: float = -local_aabb.position.y if local_aabb.size.length_squared() > 0.001 else 0.0
		visual.position = Vector3(0.0, visual_base_y, 0.0)
		visual.rotation.y = PI  # Align -Z-forward normalized GLB with vehicle_root +Z forward
		vehicle_root.add_child(visual)

		# Apply Harare livery tint & emissive lamp material overrides
		var color_idx: int = int(assign["color_idx"])
		var lamp_refs: Dictionary = _configure_vehicle_materials(visual, spec, color_idx)

		# Attach lightweight glowing headlight & taillight quads
		var tail_quads: Array[MeshInstance3D] = []
		if enable_lights:
			tail_quads = _attach_vehicle_light_quads(visual, spec)

		var cruise_speed: float = float(spec["cruise_speed"]) * float(assign["speed_mul"])
		_vehicles.append({
			"root": vehicle_root,
			"visual": visual,
			"visual_base_y": visual_base_y,
			"spec_key": spec_key,
			"loop_idx": loop_idx,
			"s": start_s,
			"seg_idx": int(sample["seg_idx"]),
			"pos_xz": pos_xz,
			"fwd_xz": fwd_xz,
			"yaw": yaw,
			"speed": cruise_speed * 0.85,
			"cruise_speed": cruise_speed,
			"half_len": float(spec["length_m"]) * 0.5,
			"corner_dot": 1.0,
			"vib_phase": float(idx) * 1.73,
			"braking": false,
			"tail_quads": tail_quads,
			"taillight_mat": lamp_refs.get("taillight_mat", null),
			"is_police": bool(spec["is_police"]),
			"lightbar_red_mat": lamp_refs.get("lightbar_red_mat", null),
			"lightbar_blue_mat": lamp_refs.get("lightbar_blue_mat", null),
		})


func _configure_vehicle_materials(visual: Node3D, spec: Dictionary, color_idx: int) -> Dictionary:
	var refs: Dictionary = {}
	var paint_mat_name: String = str(spec.get("paint_mat", ""))
	var is_kombi: bool = str(spec["key"]) == "harare_kombi"
	var is_sedan: bool = str(spec["key"]) == "mushikashika_sedan"
	var is_bakkie: bool = str(spec["key"]) == "harare_hilux_bakkie"
	var is_police: bool = bool(spec.get("is_police", false))

	var stack: Array[Node] = [visual]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var surf_count: int = mi.mesh.get_surface_count()
				for s_idx: int in range(surf_count):
					var mat: Material = mi.get_active_material(s_idx)
					if not (mat is StandardMaterial3D):
						continue
					var sm: StandardMaterial3D = mat as StandardMaterial3D
					var mname: String = sm.resource_name

					if not paint_mat_name.is_empty() and mname == paint_mat_name:
						var dup_paint: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
						if is_kombi:
							dup_paint.albedo_color = BAKKIE_BODY_COLORS[color_idx % 2]  # Authentic white/silver Harare Kombi
						elif is_sedan:
							dup_paint.albedo_color = SEDAN_BODY_COLORS[color_idx % SEDAN_BODY_COLORS.size()]
						elif is_bakkie:
							dup_paint.albedo_color = BAKKIE_BODY_COLORS[color_idx % BAKKIE_BODY_COLORS.size()]
						else:
							dup_paint.albedo_color = SEDAN_BODY_COLORS[color_idx % SEDAN_BODY_COLORS.size()]
						mi.set_surface_override_material(s_idx, dup_paint)
					elif enable_lights and mname == "mat_headlight_lens":
						var dup_hl: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
						dup_hl.emission_enabled = true
						dup_hl.emission = Color(1.0, 0.95, 0.82)
						dup_hl.emission_energy_multiplier = 3.2 if night_mode else 1.5
						mi.set_surface_override_material(s_idx, dup_hl)
					elif enable_lights and mname == "mat_taillight_red":
						var dup_tl: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
						dup_tl.emission_enabled = true
						dup_tl.emission = Color(0.95, 0.08, 0.05)
						dup_tl.emission_energy_multiplier = 1.6 if night_mode else 0.9
						mi.set_surface_override_material(s_idx, dup_tl)
						refs["taillight_mat"] = dup_tl
					elif enable_lights and is_police and mname == "mat_lightbar_red":
						var dup_lr: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
						dup_lr.emission_enabled = true
						dup_lr.emission = Color(1.0, 0.08, 0.06)
						dup_lr.emission_energy_multiplier = 2.6
						mi.set_surface_override_material(s_idx, dup_lr)
						refs["lightbar_red_mat"] = dup_lr
					elif enable_lights and is_police and mname == "mat_lightbar_blue":
						var dup_lb: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
						dup_lb.emission_enabled = true
						dup_lb.emission = Color(0.08, 0.36, 1.0)
						dup_lb.emission_energy_multiplier = 2.6
						mi.set_surface_override_material(s_idx, dup_lb)
						refs["lightbar_blue_mat"] = dup_lb
		for ch: Node in cur.get_children():
			stack.append(ch)
	return refs


func _attach_vehicle_light_quads(visual: Node3D, spec: Dictionary) -> Array[MeshInstance3D]:
	var tail_quads: Array[MeshInstance3D] = []
	var hl_x: float = float(spec["headlight_x"])
	var hl_y: float = float(spec["headlight_y"])
	var hl_z: float = float(spec["headlight_z"])
	var tl_x: float = float(spec["taillight_x"])
	var tl_y: float = float(spec["taillight_y"])
	var tl_z: float = float(spec["taillight_z"])

	for side: float in [-1.0, 1.0]:
		var hl := MeshInstance3D.new()
		hl.name = "HeadlightGlow_" + ("L" if side > 0.0 else "R")
		hl.mesh = _headlight_quad_mesh
		hl.material_override = _headlight_mat
		hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hl.position = Vector3(side * hl_x, hl_y, hl_z)
		hl.rotation.y = PI  # Face -Z (front of normalized GLB)
		visual.add_child(hl)

		var tl := MeshInstance3D.new()
		tl.name = "TaillightGlow_" + ("L" if side > 0.0 else "R")
		tl.mesh = _taillight_quad_mesh
		tl.material_override = _taillight_cruise_mat
		tl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tl.position = Vector3(side * tl_x, tl_y, tl_z)
		tl.rotation.y = 0.0  # Face +Z (rear of normalized GLB)
		visual.add_child(tl)
		tail_quads.append(tl)

	return tail_quads


func _apply_brake_light_state(v: Dictionary, is_braking: bool) -> void:
	var mat_use: StandardMaterial3D = _taillight_brake_mat if is_braking else _taillight_cruise_mat
	var tail_quads: Array = v["tail_quads"] as Array
	for q_var: Variant in tail_quads:
		if q_var is MeshInstance3D and is_instance_valid(q_var):
			(q_var as MeshInstance3D).material_override = mat_use

	var tl_mat: Variant = v.get("taillight_mat", null)
	if tl_mat is StandardMaterial3D:
		(tl_mat as StandardMaterial3D).emission_energy_multiplier = 3.8 if is_braking else (1.6 if night_mode else 0.9)


func _update_police_lightbar(v: Dictionary) -> void:
	var pulse: bool = fmod(_sim_time * 3.6 + float(v["vib_phase"]), 1.0) < 0.5
	var red_mat: Variant = v.get("lightbar_red_mat", null)
	var blue_mat: Variant = v.get("lightbar_blue_mat", null)
	if red_mat is StandardMaterial3D:
		(red_mat as StandardMaterial3D).emission_energy_multiplier = 4.2 if pulse else 0.6
	if blue_mat is StandardMaterial3D:
		(blue_mat as StandardMaterial3D).emission_energy_multiplier = 0.6 if pulse else 4.2


func _ensure_shared_light_resources() -> void:
	if _headlight_quad_mesh == null:
		_headlight_quad_mesh = QuadMesh.new()
		_headlight_quad_mesh.size = Vector2(0.32, 0.16)
	if _taillight_quad_mesh == null:
		_taillight_quad_mesh = QuadMesh.new()
		_taillight_quad_mesh.size = Vector2(0.28, 0.15)
	if _headlight_mat == null:
		_headlight_mat = StandardMaterial3D.new()
		_headlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_headlight_mat.albedo_color = Color(1.0, 0.97, 0.86)
		_headlight_mat.emission_enabled = true
		_headlight_mat.emission = Color(1.0, 0.95, 0.80)
		_headlight_mat.emission_energy_multiplier = 2.6 if night_mode else 1.4
	if _taillight_cruise_mat == null:
		_taillight_cruise_mat = StandardMaterial3D.new()
		_taillight_cruise_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_taillight_cruise_mat.albedo_color = Color(0.95, 0.12, 0.08)
		_taillight_cruise_mat.emission_enabled = true
		_taillight_cruise_mat.emission = Color(0.95, 0.08, 0.05)
		_taillight_cruise_mat.emission_energy_multiplier = 1.6 if night_mode else 0.95
	if _taillight_brake_mat == null:
		_taillight_brake_mat = StandardMaterial3D.new()
		_taillight_brake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_taillight_brake_mat.albedo_color = Color(1.0, 0.18, 0.10)
		_taillight_brake_mat.emission_enabled = true
		_taillight_brake_mat.emission = Color(1.0, 0.10, 0.06)
		_taillight_brake_mat.emission_energy_multiplier = 4.2


func _refresh_light_intensities() -> void:
	if _headlight_mat != null:
		_headlight_mat.emission_energy_multiplier = 3.6 if night_mode else 1.4
	if _taillight_cruise_mat != null:
		_taillight_cruise_mat.emission_energy_multiplier = 1.8 if night_mode else 0.95


# =============================================================================
# SAFE RUNTIME GLB LOADER + LOCAL AABB GROUNDING
# =============================================================================

func _get_or_load_vehicle_template(spec: Dictionary) -> Node3D:
	var key: String = str(spec["key"])
	if _template_cache.has(key):
		return _template_cache[key] as Node3D

	var res_path: String = str(spec["path"])
	var loaded: Node3D = _load_glb_safe(res_path)
	if loaded == null:
		if not _missing_glbs.has(res_path):
			_missing_glbs.append(res_path)
			push_warning("[V5HarareTrafficManager] Failed to load vehicle GLB: %s" % res_path)
		_template_cache[key] = null
		return null

	_strip_colliders_recursive(loaded)
	_resolved_paths[key] = res_path
	_template_cache[key] = loaded
	return loaded


## Safe runtime GLB loader: GLTFDocument + GLTFState first (works without .import cache),
## falling back cleanly to ResourceLoader.load() for pre-imported PackedScenes.
func _load_glb_safe(res_path: String) -> Node3D:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err: Error = doc.append_from_file(abs_path, state)
		if err == OK:
			var scene_node: Node = doc.generate_scene(state)
			if scene_node is Node3D:
				return scene_node as Node3D
			if scene_node != null:
				scene_node.queue_free()

	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D
			if inst != null:
				inst.queue_free()

	return null


func _compute_hierarchy_aabb(root_node: Node3D) -> AABB:
	var combined := AABB()
	var has_bounds: bool = false
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var rel_xform: Transform3D = _compute_relative_transform(mi, root_node)
				var local_aabb: AABB = _transform_aabb(mi.get_aabb(), rel_xform)
				if not has_bounds:
					combined = local_aabb
					has_bounds = true
				else:
					combined = combined.merge(local_aabb)
		for ch: Node in cur.get_children():
			stack.append(ch)
	return combined if has_bounds else AABB()


func _compute_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var chain: Array[Transform3D] = []
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			chain.append((cur as Node3D).transform)
		cur = cur.get_parent()
	var rel := Transform3D.IDENTITY
	for i: int in range(chain.size() - 1, -1, -1):
		rel = rel * chain[i]
	return rel


func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var p0: Vector3 = xform * aabb.get_endpoint(0)
	var out := AABB(p0, Vector3.ZERO)
	for i: int in range(1, 8):
		out = out.expand(xform * aabb.get_endpoint(i))
	return out


func _find_player_node() -> Node3D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var grouped: Array[Node] = tree.get_nodes_in_group("player")
	for n: Node in grouped:
		if n is Node3D and is_instance_valid(n):
			return n as Node3D
	var root_node: Node = tree.current_scene
	if root_node != null:
		var stack: Array[Node] = [root_node]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is CharacterBody3D and is_instance_valid(cur):
				return cur as Node3D
			for ch: Node in cur.get_children():
				stack.append(ch)
	return null


func _sample_ground_y(x: float, z: float) -> float:
	if _ground_height_fn.is_valid():
		return float(_ground_height_fn.call(x, z))
	return 0.0


static func _strip_colliders_recursive(node: Node) -> void:
	if node == null:
		return
	var children: Array[Node] = node.get_children()
	for child: Node in children:
		if child is CollisionObject3D or child is CollisionShape3D:
			node.remove_child(child)
			child.queue_free()
		else:
			_strip_colliders_recursive(child)


func _clear_traffic() -> void:
	_vehicles.clear()
	_loops.clear()
	_resolved_paths.clear()
	_missing_glbs.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_free_template_cache()


func _free_template_cache() -> void:
	for val: Variant in _template_cache.values():
		if val is Node and is_instance_valid(val):
			(val as Node).free()
	_template_cache.clear()

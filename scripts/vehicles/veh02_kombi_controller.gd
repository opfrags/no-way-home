extends ZimVehicleController
class_name Veh02KombiController
## =============================================================================
## No Way Home — VEH-02 Toyota HiAce / Quantum Kombi Controller
## -----------------------------------------------------------------------------
## Extends ZimVehicleController with Harare commuter omnibus features:
##   1. 3 authentic Harare route liveries:
##        - "mbare_cbd"               (Mbare - CBD, Crimson & Gold)
##        - "chitungwiza_copacabana"  (Chitungwiza - Copacabana, Cobalt & Cyan)
##        - "highfield_market_square" (Highfield - Market Square, Emerald & Gold)
##   2. Articulated left-side sliding passenger door (`SlidingDoor_Left`) with
##      two-stage pop-out + rearward slide animation for hwindi boarding calls.
##   3. Crowd-boarding Area3D trigger (`CrowdBoardingArea`) tracking nearby
##      commuters, auto-opening the sliding door when stopped at a rank, and
##      emitting boarding/alighting signals for Harare NPC AI & mission logic.
## =============================================================================

signal livery_changed(route_id: String, route_name: String)
signal sliding_door_state_changed(is_open: bool)
signal commuter_entered_boarding_zone(body: Node3D, waiting_count: int)
signal commuter_exited_boarding_zone(body: Node3D, waiting_count: int)
signal passenger_boarded(passenger: Node3D, boarded_count: int, capacity: int)
signal hwindi_shouted(route_id: String, chant: String)

const MANIFEST_PATH: String = "res://data/vehicles/veh02_hiace_kombi.json"

const ROUTE_LIVERIES: Dictionary = {
	"mbare_cbd": {
		"route_name": "Mbare - CBD",
		"corridor": "Mbare Musika <-> Simon Mazorodze Rd <-> Charge Office / CBD",
		"hwindi_chant": "Mbare! Mbare Musika! Pinda tiende!",
		"primary_color": Color(0.769, 0.118, 0.157, 1.0),
		"accent_color": Color(0.910, 0.682, 0.110, 1.0),
		"stripe_texture": "res://assets/textures/veh02_kombi/liveries/livery_mbare_cbd_stripe.png",
		"board_texture": "res://assets/textures/veh02_kombi/liveries/livery_mbare_cbd_board.png",
	},
	"chitungwiza_copacabana": {
		"route_name": "Chitungwiza - Copacabana",
		"corridor": "Makoni / Chikwanha <-> Seke Rd <-> Copacabana Rank",
		"hwindi_chant": "Chitown! Makoni! Seke Road! Copacabana!",
		"primary_color": Color(0.086, 0.325, 0.651, 1.0),
		"accent_color": Color(0.173, 0.659, 0.878, 1.0),
		"stripe_texture": "res://assets/textures/veh02_kombi/liveries/livery_chitungwiza_copacabana_stripe.png",
		"board_texture": "res://assets/textures/veh02_kombi/liveries/livery_chitungwiza_copacabana_board.png",
	},
	"highfield_market_square": {
		"route_name": "Highfield - Market Square",
		"corridor": "Machipisa (Highfield) <-> Lytton Rd <-> Market Square",
		"hwindi_chant": "Highfield! Machipisa! Market Square one dollar two!",
		"primary_color": Color(0.078, 0.478, 0.259, 1.0),
		"accent_color": Color(0.918, 0.722, 0.141, 1.0),
		"stripe_texture": "res://assets/textures/veh02_kombi/liveries/livery_highfield_market_square_stripe.png",
		"board_texture": "res://assets/textures/veh02_kombi/liveries/livery_highfield_market_square_board.png",
	},
}

const ROUTE_ORDER: Array[String] = [
	"mbare_cbd",
	"chitungwiza_copacabana",
	"highfield_market_square",
]

@export var vehicle_display_name: String = "Toyota HiAce / Quantum Kombi"
@export_enum("mbare_cbd", "chitungwiza_copacabana", "highfield_market_square")
var active_route_id: String = "mbare_cbd"

@export var visual_root_path: NodePath = NodePath("VisualModel")
@export var crowd_boarding_area_path: NodePath = NodePath("CrowdBoardingArea")
@export var passenger_capacity: int = 15
@export var door_open_speed: float = 2.2
@export var door_pop_out_x: float = -0.11
@export var door_slide_rear_z: float = 0.95
@export var auto_open_for_crowd: bool = true
@export var max_boarding_speed_mps: float = 1.2

var visual_root: Node3D = null
var sliding_door_node: Node3D = null
var crowd_boarding_area: Area3D = null

var _door_closed_pos: Vector3 = Vector3.ZERO
var _door_progress: float = 0.0       # 0.0 = closed, 1.0 = fully slid open
var _door_target_open: bool = false
var _waiting_commuters: Array[Node3D] = []
var _boarded_passengers: Array[Node3D] = []
var _manifest_data: Dictionary = {}


func _ready() -> void:
	super._ready()
	_load_manifest()
	visual_root = get_node_or_null(visual_root_path) as Node3D
	crowd_boarding_area = get_node_or_null(crowd_boarding_area_path) as Area3D
	_bind_sliding_door()
	_bind_crowd_boarding_area()
	set_route_livery(active_route_id)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_update_sliding_door(delta)


func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var text := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_manifest_data = parsed


func _bind_sliding_door() -> void:
	if visual_root == null:
		return
	sliding_door_node = visual_root.find_child("SlidingDoor_Left", true, false) as Node3D
	if sliding_door_node != null:
		_door_closed_pos = sliding_door_node.position


func _bind_crowd_boarding_area() -> void:
	if crowd_boarding_area == null:
		return
	if not crowd_boarding_area.body_entered.is_connected(_on_boarding_body_entered):
		crowd_boarding_area.body_entered.connect(_on_boarding_body_entered)
	if not crowd_boarding_area.body_exited.is_connected(_on_boarding_body_exited):
		crowd_boarding_area.body_exited.connect(_on_boarding_body_exited)


# -----------------------------------------------------------------------------
# Harare Route Livery Switcher (3 Routes)
# -----------------------------------------------------------------------------
func get_available_routes() -> Array[String]:
	return ROUTE_ORDER.duplicate()


func get_route_info(route_id: String = "") -> Dictionary:
	var key := route_id if route_id != "" else active_route_id
	return ROUTE_LIVERIES.get(key, ROUTE_LIVERIES["mbare_cbd"]) as Dictionary


func cycle_route_livery() -> String:
	var idx := ROUTE_ORDER.find(active_route_id)
	var next_id: String = ROUTE_ORDER[(idx + 1) % ROUTE_ORDER.size()]
	set_route_livery(next_id)
	return next_id


func set_route_livery(route_id: String) -> bool:
	if not ROUTE_LIVERIES.has(route_id):
		push_warning("Veh02KombiController: Unknown route livery '%s'" % route_id)
		return false

	active_route_id = route_id
	var info: Dictionary = ROUTE_LIVERIES[route_id]
	_apply_livery_materials(info)
	livery_changed.emit(route_id, str(info.get("route_name", route_id)))
	return true


func _apply_livery_materials(info: Dictionary) -> void:
	if visual_root == null:
		return
	var stripe_tex := _load_texture_safe(str(info.get("stripe_texture", "")))
	var board_tex := _load_texture_safe(str(info.get("board_texture", "")))
	var primary_col: Color = info.get("primary_color", Color.WHITE)

	var meshes := _collect_mesh_instances(visual_root)
	for mi in meshes:
		if mi.mesh == null:
			continue
		for surf_idx in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(surf_idx)
			if mat == null:
				continue
			var mat_name := mat.resource_name
			var is_stripe := mat_name.contains("Livery_Stripe") or mi.name.contains("LiveryStripe")
			var is_board := mat_name.contains("Route_Board") or mi.name.contains("RouteBoard")
			if not is_stripe and not is_board:
				continue
			var std_mat := mat.duplicate() as StandardMaterial3D
			if std_mat == null:
				std_mat = StandardMaterial3D.new()
			if is_stripe:
				if stripe_tex != null:
					std_mat.albedo_texture = stripe_tex
					std_mat.albedo_color = Color.WHITE
				else:
					std_mat.albedo_color = primary_col
			elif is_board:
				if board_tex != null:
					std_mat.albedo_texture = board_tex
					std_mat.albedo_color = Color.WHITE
			mi.set_surface_override_material(surf_idx, std_mat)


func _load_texture_safe(res_path: String) -> Texture2D:
	if res_path == "" or not ResourceLoader.exists(res_path):
		return null
	return ResourceLoader.load(res_path) as Texture2D


func _collect_mesh_instances(node: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		result.append(node as MeshInstance3D)
	for child in node.get_children():
		result.append_array(_collect_mesh_instances(child))
	return result


# -----------------------------------------------------------------------------
# Articulated Sliding Door (Hwindi Animation)
# -----------------------------------------------------------------------------
func set_sliding_door_open(open: bool) -> void:
	if _door_target_open == open:
		return
	_door_target_open = open
	sliding_door_state_changed.emit(open)
	if open:
		var info := get_route_info()
		hwindi_shouted.emit(active_route_id, str(info.get("hwindi_chant", "")))


func toggle_sliding_door() -> bool:
	set_sliding_door_open(not _door_target_open)
	return _door_target_open


func is_sliding_door_open() -> bool:
	return _door_target_open


func get_sliding_door_progress() -> float:
	return _door_progress


func _update_sliding_door(delta: float) -> void:
	var target := 1.0 if _door_target_open else 0.0
	if not is_equal_approx(_door_progress, target):
		_door_progress = move_toward(_door_progress, target, door_open_speed * delta)
	_apply_door_transform(_door_progress)


func _apply_door_transform(progress: float) -> void:
	if sliding_door_node == null:
		return
	# Stage 1 (0.0 -> 0.25): pop door outward (-X) to clear body flange
	# Stage 2 (0.25 -> 1.0): slide door rearward (+Z in Godot -Z-forward space) along guide rail
	var pop_t := clampf(progress / 0.25, 0.0, 1.0)
	var slide_t := clampf((progress - 0.25) / 0.75, 0.0, 1.0)
	var smooth_pop := pop_t * pop_t * (3.0 - 2.0 * pop_t)
	var smooth_slide := slide_t * slide_t * (3.0 - 2.0 * slide_t)
	var offset := Vector3(door_pop_out_x * smooth_pop, 0.0, door_slide_rear_z * smooth_slide)
	sliding_door_node.position = _door_closed_pos + offset


# -----------------------------------------------------------------------------
# Crowd-Boarding Area3D Trigger
# -----------------------------------------------------------------------------
func _on_boarding_body_entered(body: Node3D) -> void:
	if body == null or body == self:
		return
	if not _waiting_commuters.has(body):
		_waiting_commuters.append(body)
	commuter_entered_boarding_zone.emit(body, _waiting_commuters.size())
	if auto_open_for_crowd and linear_velocity.length() <= max_boarding_speed_mps:
		set_sliding_door_open(true)


func _on_boarding_body_exited(body: Node3D) -> void:
	if body == null:
		return
	_waiting_commuters.erase(body)
	commuter_exited_boarding_zone.emit(body, _waiting_commuters.size())
	if auto_open_for_crowd and _waiting_commuters.is_empty():
		set_sliding_door_open(false)


func board_passenger(passenger: Node3D) -> bool:
	if passenger == null or _boarded_passengers.size() >= passenger_capacity:
		return false
	if not _boarded_passengers.has(passenger):
		_boarded_passengers.append(passenger)
	_waiting_commuters.erase(passenger)
	passenger_boarded.emit(passenger, _boarded_passengers.size(), passenger_capacity)
	return true


func get_waiting_commuter_count() -> int:
	return _waiting_commuters.size()


func get_boarded_passenger_count() -> int:
	return _boarded_passengers.size()


func get_manifest_data() -> Dictionary:
	return _manifest_data

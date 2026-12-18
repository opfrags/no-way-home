# LOC-13: Mazowe Rd ZINARA Tollgate Boom Barrier Controller
# Manages northbound & southbound motorized boom barriers, toll fee clearance,
# ZESA blackout fail-open / manual-override behavior, and M20 checkpoint lockdown.
extends Node3D
class_name MazoweTollgateBoomController

signal boom_state_changed(lane_id: String, raised: bool)
signal toll_lockdown_changed(locked: bool)
signal zesa_power_changed(powered: bool)

@export var southbound_boom_path: NodePath = NodePath("SouthboundBoomPivot")
@export var northbound_boom_path: NodePath = NodePath("NorthboundBoomPivot")
@export var southbound_collider_path: NodePath = NodePath("SouthboundBoomCollider")
@export var northbound_collider_path: NodePath = NodePath("NorthboundBoomCollider")
@export var beacon_light_paths: Array[NodePath] = []
@export var raised_angle_deg: float = 82.0
@export var closed_angle_deg: float = 0.0
@export var light_vehicle_toll_usd: float = 3.0
@export var fail_open_on_blackout: bool = true

var zesa_powered: bool = true
var lockdown_active: bool = false
var lane_raised: Dictionary = {
	"southbound": false,
	"northbound": false,
}


func _ready() -> void:
	add_to_group(&"loc13_tollgate_controller")
	add_to_group(&"zesa_grid_listener")
	_apply_boom_transforms()
	_apply_beacon_lights()


func set_zesa_state(powered: bool) -> void:
	zesa_powered = powered
	if not powered and fail_open_on_blackout and not lockdown_active:
		set_lane_raised("southbound", true)
		set_lane_raised("northbound", true)
	elif powered and not lockdown_active:
		set_lane_raised("southbound", false)
		set_lane_raised("northbound", false)
	_apply_beacon_lights()
	zesa_power_changed.emit(powered)


func set_lockdown(locked: bool) -> void:
	lockdown_active = locked
	if locked:
		set_lane_raised("southbound", false)
		set_lane_raised("northbound", false)
	_apply_beacon_lights()
	toll_lockdown_changed.emit(locked)


func set_lane_raised(lane_id: String, raised: bool) -> bool:
	if not lane_raised.has(lane_id):
		return false
	if lockdown_active and raised:
		return false
	lane_raised[lane_id] = raised
	_apply_boom_transforms()
	boom_state_changed.emit(lane_id, raised)
	return true


func pay_toll_and_raise(lane_id: String, tendered_usd: float) -> bool:
	if lockdown_active:
		return false
	if tendered_usd < light_vehicle_toll_usd:
		return false
	return set_lane_raised(lane_id, true)


func is_lane_raised(lane_id: String) -> bool:
	return bool(lane_raised.get(lane_id, false))


func get_boom_angle_deg(lane_id: String) -> float:
	return raised_angle_deg if is_lane_raised(lane_id) else closed_angle_deg


func _apply_boom_transforms() -> void:
	_update_single_lane("southbound", southbound_boom_path, southbound_collider_path)
	_update_single_lane("northbound", northbound_boom_path, northbound_collider_path)


func _update_single_lane(lane_id: String, pivot_path: NodePath, collider_path: NodePath) -> void:
	var raised := is_lane_raised(lane_id)
	var pivot := get_node_or_null(pivot_path)
	if pivot is Node3D:
		var deg := raised_angle_deg if raised else closed_angle_deg
		(pivot as Node3D).rotation_degrees.z = deg
	var col_node := get_node_or_null(collider_path)
	if col_node is CollisionShape3D:
		(col_node as CollisionShape3D).disabled = raised


func _apply_beacon_lights() -> void:
	for p in beacon_light_paths:
		var n := get_node_or_null(p)
		if n is Light3D:
			var l := n as Light3D
			l.visible = zesa_powered or lockdown_active
			l.light_color = Color(1.0, 0.16, 0.12, 1.0) if lockdown_active else Color(1.0, 0.65, 0.12, 1.0)

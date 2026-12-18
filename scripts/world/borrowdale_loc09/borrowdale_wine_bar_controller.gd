# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Task:    LOC-09 | Borrowdale Wine Bar & Terrace Walkable Interior Controller
# Missions: M06 (Architect's Test), M17 (Counter Ledger), M23 (Cutout Handoff)
# Supports: Solo + 2-player co-op seamless walk-in / walk-out + ZESA inverter fallback
# ==============================================================================
class_name BorrowdaleWineBarController
extends Node3D

signal occupant_entered(actor: Node3D, occupant_count: int)
signal occupant_exited(actor: Node3D, occupant_count: int)
signal socket_focus_changed(socket_id: String, prompt_text: String, actor: Node3D)
signal wine_bar_interaction_triggered(socket_id: String, mission_id: String, actor: Node3D)
signal power_mode_changed(is_blackout: bool, fallback_mode: String)

const PLAYER_COLLISION_LAYER: int = 2
const SUPPORTED_MISSIONS: Array[String] = ["M06", "M17", "M23"]

@export var interior_bounds_area_path: NodePath = NodePath("InteriorWalkableVolume")
@export var vip_booth_socket_path: NodePath = NodePath("InteractionSockets/VipBoothMeetSocket")
@export var bar_counter_socket_path: NodePath = NodePath("InteractionSockets/BarCounterLedgerSocket")
@export var terrace_overwatch_socket_path: NodePath = NodePath("InteractionSockets/TerraceOverwatchSocket")
@export var rear_service_exit_socket_path: NodePath = NodePath("InteractionSockets/RearServiceExitSocket")
@export var main_pendant_light_path: NodePath = NodePath("Lighting/MainPendantLight")
@export var bottle_wall_light_path: NodePath = NodePath("Lighting/BottleWallBacklight")
@export var inverter_emergency_light_path: NodePath = NodePath("Lighting/InverterEmergencyLamp")

var is_zesa_blackout: bool = false
var inverter_fallback_active: bool = true

var _occupants: Array[Node3D] = []
var _active_sockets_by_actor: Dictionary = {}
var _socket_prompts: Dictionary = {}
var _socket_missions: Dictionary = {}
var _main_light: OmniLight3D = null
var _bottle_light: OmniLight3D = null
var _inverter_light: OmniLight3D = null


func _ready() -> void:
	add_to_group(&"loc09_mounted")
	add_to_group(&"pbr_landmark")
	add_to_group(&"zesa_listener")
	_main_light = get_node_or_null(main_pendant_light_path) as OmniLight3D
	_bottle_light = get_node_or_null(bottle_wall_light_path) as OmniLight3D
	_inverter_light = get_node_or_null(inverter_emergency_light_path) as OmniLight3D

	var bounds_area: Area3D = get_node_or_null(interior_bounds_area_path) as Area3D
	if bounds_area != null:
		bounds_area.body_entered.connect(_on_interior_body_entered)
		bounds_area.body_exited.connect(_on_interior_body_exited)

	_register_socket("vip_booth_meet", vip_booth_socket_path, "Meet Contact at VIP Booth", "M06")
	_register_socket("bar_counter_ledger", bar_counter_socket_path, "Exchange Counter Ledger", "M17")
	_register_socket("terrace_overwatch", terrace_overwatch_socket_path, "Take Terrace Overwatch", "M17")
	_register_socket("rear_service_exit", rear_service_exit_socket_path, "Slip Out Rear Service Exit", "M23")
	_apply_lighting_state()


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func set_zesa_blackout(is_blackout: bool) -> void:
	is_zesa_blackout = is_blackout
	_apply_lighting_state()
	var mode: String = "mains" if not is_blackout else ("inverter_battery" if inverter_fallback_active else "dark")
	power_mode_changed.emit(is_blackout, mode)


func get_occupants() -> Array[Node3D]:
	var alive: Array[Node3D] = []
	for occ: Node3D in _occupants:
		if is_instance_valid(occ):
			alive.append(occ)
	_occupants = alive
	return _occupants


func get_occupant_count() -> int:
	return get_occupants().size()


func is_actor_inside(actor: Node3D) -> bool:
	return _occupants.has(actor)


func register_walk_in(actor: Node3D) -> void:
	if actor == null or _occupants.has(actor):
		return
	_occupants.append(actor)
	occupant_entered.emit(actor, _occupants.size())


func register_walk_out(actor: Node3D) -> void:
	if actor == null or not _occupants.has(actor):
		return
	_occupants.erase(actor)
	occupant_exited.emit(actor, _occupants.size())


func interact_with_socket(socket_id: String, actor: Node3D) -> bool:
	if not _socket_prompts.has(socket_id):
		return false
	var mission_id: String = str(_socket_missions.get(socket_id, "M06"))
	wine_bar_interaction_triggered.emit(socket_id, mission_id, actor)
	return true


func get_active_socket_for_actor(actor: Node3D) -> String:
	if actor == null:
		return ""
	return str(_active_sockets_by_actor.get(actor.get_instance_id(), ""))


func _register_socket(socket_id: String, path: NodePath, prompt: String, mission_id: String) -> void:
	var area: Area3D = get_node_or_null(path) as Area3D
	if area == null:
		return
	_socket_prompts[socket_id] = prompt
	_socket_missions[socket_id] = mission_id
	area.body_entered.connect(_on_socket_body_entered.bind(socket_id))
	area.body_exited.connect(_on_socket_body_exited.bind(socket_id))


func _is_player_body(body: Node3D) -> bool:
	if body == null:
		return false
	var phys: CollisionObject3D = body as CollisionObject3D
	if phys != null and phys.get_collision_layer_value(PLAYER_COLLISION_LAYER):
		return true
	return body.is_in_group(&"player") or body.is_in_group(&"coop_player")


func _on_interior_body_entered(body: Node3D) -> void:
	if _is_player_body(body):
		register_walk_in(body)


func _on_interior_body_exited(body: Node3D) -> void:
	if _is_player_body(body):
		register_walk_out(body)


func _on_socket_body_entered(body: Node3D, socket_id: String) -> void:
	if not _is_player_body(body):
		return
	_active_sockets_by_actor[body.get_instance_id()] = socket_id
	socket_focus_changed.emit(socket_id, str(_socket_prompts.get(socket_id, "")), body)


func _on_socket_body_exited(body: Node3D, socket_id: String) -> void:
	if not _is_player_body(body):
		return
	var aid: int = body.get_instance_id()
	if str(_active_sockets_by_actor.get(aid, "")) == socket_id:
		_active_sockets_by_actor.erase(aid)
		socket_focus_changed.emit("", "", body)


func _apply_lighting_state() -> void:
	if _main_light != null:
		_main_light.visible = not is_zesa_blackout
	if _bottle_light != null:
		_bottle_light.visible = not is_zesa_blackout
	if _inverter_light != null:
		_inverter_light.visible = is_zesa_blackout and inverter_fallback_active
		_inverter_light.light_energy = 1.25 if (is_zesa_blackout and inverter_fallback_active) else 0.0

# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Task:    LOC-09 | Board Fortress Mansion & Executive Boardroom Controller
# Missions: M32 (The Boardroom of Dust), E02 (Canonical Ending 2 Override)
# Features:
#   - Walkable double-height foyer + Executive Boardroom (solo + 2-player co-op)
#   - Boardroom confrontation & War-Room tactical terminal sockets (M32 / E02)
#   - East Backup Diesel Genset sabotage socket (triggers 90s extended blackout)
#   - Empty vehicle extraction anchors for VEH-06 / VEH-07 (ZERO static cars)
# ==============================================================================
class_name BoardFortressController
extends Node3D

signal occupant_entered(actor: Node3D, occupant_count: int)
signal occupant_exited(actor: Node3D, occupant_count: int)
signal boardroom_socket_triggered(socket_id: String, mission_id: String, actor: Node3D)
signal genset_diesel_sabotaged(actor: Node3D, genset_id: String)
signal tactical_monitors_state_changed(powered: bool)

const PLAYER_COLLISION_LAYER: int = 2
const FORTRESS_GENSET_ID: String = "borrowdale_fortress_genset"

@export var interior_walkable_area_path: NodePath = NodePath("InteriorWalkableVolume")
@export var boardroom_table_socket_path: NodePath = NodePath("InteractionSockets/BoardroomTableSocket")
@export var warroom_terminal_socket_path: NodePath = NodePath("InteractionSockets/WarRoomTerminalSocket")
@export var genset_sabotage_socket_path: NodePath = NodePath("InteractionSockets/GensetSabotageSocket")
@export var foyer_light_path: NodePath = NodePath("Lighting/FoyerArchitecturalLight")
@export var boardroom_light_path: NodePath = NodePath("Lighting/BoardroomCeilingLight")
@export var tactical_wall_light_path: NodePath = NodePath("Lighting/TacticalWallGlow")
@export var emergency_red_light_path: NodePath = NodePath("Lighting/EmergencyFailoverLight")
@export var veh06_portico_anchor_path: NodePath = NodePath("VehicleAnchors/VEH06_FortressPorticoAnchor")
@export var veh07_service_anchor_path: NodePath = NodePath("VehicleAnchors/VEH07_FortressServiceAnchor")

var is_zesa_blackout: bool = false
var diesel_sabotaged: bool = false
var terminal_override_complete: bool = false

var _occupants: Array[Node3D] = []
var _foyer_light: OmniLight3D = null
var _boardroom_light: OmniLight3D = null
var _tactical_light: OmniLight3D = null
var _emergency_light: OmniLight3D = null


func _ready() -> void:
	add_to_group(&"loc09_mounted")
	add_to_group(&"pbr_landmark")
	add_to_group(&"zesa_listener")
	add_to_group(&"borrowdale_board_fortress")

	_foyer_light = get_node_or_null(foyer_light_path) as OmniLight3D
	_boardroom_light = get_node_or_null(boardroom_light_path) as OmniLight3D
	_tactical_light = get_node_or_null(tactical_wall_light_path) as OmniLight3D
	_emergency_light = get_node_or_null(emergency_red_light_path) as OmniLight3D

	var walk_area: Area3D = get_node_or_null(interior_walkable_area_path) as Area3D
	if walk_area != null:
		walk_area.body_entered.connect(_on_interior_body_entered)
		walk_area.body_exited.connect(_on_interior_body_exited)

	_apply_power_state()


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func set_zesa_blackout(is_blackout: bool) -> void:
	is_zesa_blackout = is_blackout
	_apply_power_state()
	tactical_monitors_state_changed.emit(not is_blackout)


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


func get_occupant_count() -> int:
	var alive: Array[Node3D] = []
	for occ: Node3D in _occupants:
		if is_instance_valid(occ):
			alive.append(occ)
	_occupants = alive
	return _occupants.size()


func is_actor_inside(actor: Node3D) -> bool:
	return _occupants.has(actor)


func trigger_boardroom_socket(socket_id: String, actor: Node3D) -> bool:
	match socket_id:
		"boardroom_table":
			boardroom_socket_triggered.emit(socket_id, "M32", actor)
			return true
		"warroom_terminal":
			terminal_override_complete = true
			boardroom_socket_triggered.emit(socket_id, "E02", actor)
			return true
		"genset_sabotage":
			diesel_sabotaged = true
			genset_diesel_sabotaged.emit(actor, FORTRESS_GENSET_ID)
			boardroom_socket_triggered.emit(socket_id, "M32", actor)
			_notify_zesa_diesel_sabotage()
			return true
	return false


func get_vehicle_anchor(vehicle_id: String) -> Marker3D:
	if vehicle_id == "VEH-06":
		return get_node_or_null(veh06_portico_anchor_path) as Marker3D
	if vehicle_id == "VEH-07":
		return get_node_or_null(veh07_service_anchor_path) as Marker3D
	return null


func _notify_zesa_diesel_sabotage() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var bridge: Node = tree.get_first_node_in_group(&"borrowdale_zesa_bridge")
	if bridge != null and bridge.has_method("sabotage_fortress_diesel"):
		bridge.call("sabotage_fortress_diesel", true)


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


func _apply_power_state() -> void:
	if _foyer_light != null:
		_foyer_light.visible = not is_zesa_blackout
	if _boardroom_light != null:
		_boardroom_light.visible = not is_zesa_blackout
	if _tactical_light != null:
		_tactical_light.visible = not is_zesa_blackout
	if _emergency_light != null:
		_emergency_light.visible = is_zesa_blackout
		_emergency_light.light_energy = 1.15 if is_zesa_blackout else 0.0

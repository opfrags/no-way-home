# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Agent:   LOC02-A05 | Task: LOC-02 (Flat 3B Safehouse Interior Controller)
# Date:    2026-12-18
# Parent:  ZoneRoot_Avenues
# ==============================================================================
class_name Flat3BSafehouseController
extends Node3D

signal socket_focus_changed(socket_id: String, prompt_text: String)
signal rest_time_skip_requested(hours: int, actor: Node3D)
signal outfit_swapped(outfit_id: String, actor: Node3D)
signal mission_board_inspected(mission_ids: PackedStringArray, actor: Node3D)
signal contraband_stash_opened(actor: Node3D)
signal balcony_overlook_triggered(destination: Transform3D, actor: Node3D)
signal fire_escape_egress_triggered(destination: Transform3D, actor: Node3D)
signal power_mode_changed(is_blackout: bool, fallback_mode: String)

const PLAYER_COLLISION_LAYER: int = 2
const SUPPORTED_MISSIONS: PackedStringArray = PackedStringArray(["M01", "M02", "M11", "M14", "M22", "M27"])

@export var bed_rest_socket_path: NodePath = NodePath("")
@export var wardrobe_outfit_socket_path: NodePath = NodePath("")
@export var mission_corkboard_socket_path: NodePath = NodePath("")
@export var contraband_stash_socket_path: NodePath = NodePath("")
@export var balcony_overlook_socket_path: NodePath = NodePath("")
@export var fire_escape_window_socket_path: NodePath = NodePath("")
@export var main_ceiling_light_path: NodePath = NodePath("")
@export var inverter_lamp_path: NodePath = NodePath("")
@export var candle_light_path: NodePath = NodePath("")
@export var balcony_spawn_path: NodePath = NodePath("")
@export var fire_escape_spawn_path: NodePath = NodePath("")

@export var rest_skip_hours: int = 6
@export var outfit_catalog: PackedStringArray = PackedStringArray(["street_jacket", "avenues_casual", "runner_hoodie", "stealth_dark"])

var active_socket_id: String = ""
var current_outfit_index: int = 0
var is_zesa_blackout: bool = false
var use_inverter_fallback: bool = true

var _main_light: OmniLight3D = null
var _inverter_lamp: OmniLight3D = null
var _candle_light: OmniLight3D = null
var _balcony_spawn: Marker3D = null
var _fire_escape_spawn: Marker3D = null
var _active_actor: Node3D = null
var _socket_prompts: Dictionary = {}

func _ready() -> void:
	_main_light = get_node_or_null(main_ceiling_light_path) as OmniLight3D
	_inverter_lamp = get_node_or_null(inverter_lamp_path) as OmniLight3D
	_candle_light = get_node_or_null(candle_light_path) as OmniLight3D
	_balcony_spawn = get_node_or_null(balcony_spawn_path) as Marker3D
	_fire_escape_spawn = get_node_or_null(fire_escape_spawn_path) as Marker3D

	_register_socket("bed_rest", bed_rest_socket_path, "Rest & Skip Time")
	_register_socket("wardrobe_outfit", wardrobe_outfit_socket_path, "Swap Outfit")
	_register_socket("mission_corkboard", mission_corkboard_socket_path, "Inspect Mission Board")
	_register_socket("contraband_stash", contraband_stash_socket_path, "Open Contraband Stash")
	_register_socket("balcony_overlook", balcony_overlook_socket_path, "Step Out to Balcony")
	_register_socket("fire_escape_window", fire_escape_window_socket_path, "Exit via Fire Escape")
	_apply_lighting_state()

func _register_socket(socket_id: String, path: NodePath, prompt: String) -> void:
	var area: Area3D = get_node_or_null(path) as Area3D
	if area == null:
		return
	_socket_prompts[socket_id] = prompt
	area.body_entered.connect(_on_socket_body_entered.bind(socket_id))
	area.body_exited.connect(_on_socket_body_exited.bind(socket_id))

func _is_player_body(body: Node3D) -> bool:
	var phys: CollisionObject3D = body as CollisionObject3D
	if phys != null and phys.get_collision_layer_value(PLAYER_COLLISION_LAYER):
		return true
	return body.is_in_group("player")

func _on_socket_body_entered(body: Node3D, socket_id: String) -> void:
	if not _is_player_body(body):
		return
	active_socket_id = socket_id
	_active_actor = body
	var prompt: String = String(_socket_prompts.get(socket_id, ""))
	socket_focus_changed.emit(socket_id, prompt)

func _on_socket_body_exited(body: Node3D, socket_id: String) -> void:
	if not _is_player_body(body) or active_socket_id != socket_id:
		return
	active_socket_id = ""
	_active_actor = null
	socket_focus_changed.emit("", "")

func trigger_active_interaction(actor: Node3D = null) -> bool:
	if active_socket_id.is_empty():
		return false
	var target_actor: Node3D = actor if actor != null else _active_actor
	return interact_with_socket(active_socket_id, target_actor)

func interact_with_socket(socket_id: String, actor: Node3D) -> bool:
	match socket_id:
		"bed_rest":
			rest_time_skip_requested.emit(rest_skip_hours, actor)
			return true
		"wardrobe_outfit":
			if outfit_catalog.size() > 0:
				current_outfit_index = (current_outfit_index + 1) % outfit_catalog.size()
				outfit_swapped.emit(outfit_catalog[current_outfit_index], actor)
			return true
		"mission_corkboard":
			mission_board_inspected.emit(SUPPORTED_MISSIONS, actor)
			return true
		"contraband_stash":
			contraband_stash_opened.emit(actor)
			return true
		"balcony_overlook":
			var dest: Transform3D = _balcony_spawn.global_transform if _balcony_spawn != null else global_transform
			balcony_overlook_triggered.emit(dest, actor)
			return true
		"fire_escape_window":
			var egress: Transform3D = _fire_escape_spawn.global_transform if _fire_escape_spawn != null else global_transform
			fire_escape_egress_triggered.emit(egress, actor)
			return true
		_:
			return false

func set_zesa_blackout(blackout_active: bool) -> void:
	is_zesa_blackout = blackout_active
	_apply_lighting_state()

func toggle_blackout_fallback() -> String:
	use_inverter_fallback = not use_inverter_fallback
	_apply_lighting_state()
	return "inverter" if use_inverter_fallback else "candle"

func _apply_lighting_state() -> void:
	if _main_light != null:
		_main_light.visible = not is_zesa_blackout
	if _inverter_lamp != null:
		_inverter_lamp.visible = is_zesa_blackout and use_inverter_fallback
	if _candle_light != null:
		_candle_light.visible = is_zesa_blackout and (not use_inverter_fallback)
	var mode: String = "mains" if not is_zesa_blackout else ("inverter" if use_inverter_fallback else "candle")
	power_mode_changed.emit(is_zesa_blackout, mode)

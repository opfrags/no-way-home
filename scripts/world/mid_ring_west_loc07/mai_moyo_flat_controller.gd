# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Strict-Typed GDScript, Zero Warnings)
# Task:    LOC-07 — Mai Moyo's Garden Flat Interior Controller (Avondale West)
# File:    res://scripts/world/mid_ring_west_loc07/mai_moyo_flat_controller.gd
# Parent:  ZoneRoot_MidRingWest
# ==============================================================================
class_name MaiMoyoFlatController
extends Node3D

signal socket_focus_changed(socket_id: String, prompt_text: String)
signal tea_table_briefing_triggered(mission_ids: PackedStringArray, actor: Node3D)
signal guest_bed_rest_requested(hours: int, actor: Node3D)
signal stash_drawer_opened(actor: Node3D)
signal radio_scanner_toggled(is_active: bool, channel_name: String)
signal verandah_gate_egress_triggered(destination: Transform3D, actor: Node3D)
signal back_garden_escape_triggered(destination: Transform3D, actor: Node3D)
signal power_mode_changed(is_blackout: bool, fallback_mode: String)

const PLAYER_COLLISION_LAYER: int = 2
const SUPPORTED_MISSIONS: PackedStringArray = PackedStringArray(["M02", "M17", "M25"])
const RADIO_CHANNELS: PackedStringArray = PackedStringArray([
	"ZiFM_Stereo_Harare",
	"ZRP_Traffic_Band_West",
	"SecondSt_Dealer_Ch4",
])

@export var tea_table_socket_path: NodePath = NodePath("")
@export var guest_bed_socket_path: NodePath = NodePath("")
@export var stash_drawer_socket_path: NodePath = NodePath("")
@export var radio_scanner_socket_path: NodePath = NodePath("")
@export var verandah_gate_socket_path: NodePath = NodePath("")
@export var back_garden_escape_socket_path: NodePath = NodePath("")
@export var main_ceiling_light_path: NodePath = NodePath("")
@export var solar_inverter_lamp_path: NodePath = NodePath("")
@export var paraffin_candle_light_path: NodePath = NodePath("")
@export var verandah_exit_spawn_path: NodePath = NodePath("")
@export var back_garden_exit_spawn_path: NodePath = NodePath("")

@export var rest_skip_hours: int = 6

var active_socket_id: String = ""
var is_zesa_blackout: bool = false
var use_solar_inverter_fallback: bool = true
var is_radio_active: bool = false
var current_radio_index: int = 0

var _main_light: OmniLight3D = null
var _solar_inverter_lamp: OmniLight3D = null
var _paraffin_candle_light: OmniLight3D = null
var _verandah_exit_spawn: Marker3D = null
var _back_garden_exit_spawn: Marker3D = null
var _active_actor: Node3D = null
var _socket_prompts: Dictionary = {}


func _ready() -> void:
	if not is_in_group("zesa_listener"):
		add_to_group("zesa_listener")
	_main_light = get_node_or_null(main_ceiling_light_path) as OmniLight3D
	_solar_inverter_lamp = get_node_or_null(solar_inverter_lamp_path) as OmniLight3D
	_paraffin_candle_light = get_node_or_null(paraffin_candle_light_path) as OmniLight3D
	_verandah_exit_spawn = get_node_or_null(verandah_exit_spawn_path) as Marker3D
	_back_garden_exit_spawn = get_node_or_null(back_garden_exit_spawn_path) as Marker3D

	_register_socket("tea_table_briefing", tea_table_socket_path, "Sit with Mai Moyo (Tanganda Tea & Briefing)")
	_register_socket("guest_bed_rest", guest_bed_socket_path, "Rest & Lay Low (Cool Shadow Heat)")
	_register_socket("stash_drawer", stash_drawer_socket_path, "Check Heirloom Sideboard Stash")
	_register_socket("radio_scanner", radio_scanner_socket_path, "Tune Shortwave / Harare Radio")
	_register_socket("verandah_gate", verandah_gate_socket_path, "Step Out to Avondale West Verandah")
	_register_socket("back_garden_escape", back_garden_escape_socket_path, "Slip Out Back Durawall Gate")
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
		"tea_table_briefing":
			tea_table_briefing_triggered.emit(SUPPORTED_MISSIONS, actor)
			return true
		"guest_bed_rest":
			guest_bed_rest_requested.emit(rest_skip_hours, actor)
			return true
		"stash_drawer":
			stash_drawer_opened.emit(actor)
			return true
		"radio_scanner":
			is_radio_active = not is_radio_active
			if is_radio_active and RADIO_CHANNELS.size() > 0:
				current_radio_index = (current_radio_index + 1) % RADIO_CHANNELS.size()
			var channel: String = RADIO_CHANNELS[current_radio_index] if RADIO_CHANNELS.size() > 0 else ""
			radio_scanner_toggled.emit(is_radio_active, channel)
			return true
		"verandah_gate":
			var dest: Transform3D = _verandah_exit_spawn.global_transform if _verandah_exit_spawn != null else global_transform
			verandah_gate_egress_triggered.emit(dest, actor)
			return true
		"back_garden_escape":
			var egress: Transform3D = _back_garden_exit_spawn.global_transform if _back_garden_exit_spawn != null else global_transform
			back_garden_escape_triggered.emit(egress, actor)
			return true
		_:
			return false


func on_zesa_blackout(blackout_active: bool) -> void:
	set_zesa_blackout(blackout_active)


func set_zesa_blackout(blackout_active: bool) -> void:
	is_zesa_blackout = blackout_active
	_apply_lighting_state()


func toggle_blackout_fallback() -> String:
	use_solar_inverter_fallback = not use_solar_inverter_fallback
	_apply_lighting_state()
	return "solar_inverter" if use_solar_inverter_fallback else "paraffin_candle"


func _apply_lighting_state() -> void:
	if _main_light != null:
		_main_light.visible = not is_zesa_blackout
	if _solar_inverter_lamp != null:
		_solar_inverter_lamp.visible = is_zesa_blackout and use_solar_inverter_fallback
	if _paraffin_candle_light != null:
		_paraffin_candle_light.visible = is_zesa_blackout and (not use_solar_inverter_fallback)
	var mode: String = "mains" if not is_zesa_blackout else ("solar_inverter" if use_solar_inverter_fallback else "paraffin_candle")
	power_mode_changed.emit(is_zesa_blackout, mode)

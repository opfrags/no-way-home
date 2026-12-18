# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Zone:    LOC-10 (ZoneRoot_MountPleasant — Mount Pleasant Megachurch Complex)
# File:    res://scripts/world/mount_pleasant_loc10/megachurch_av_vault_controller.gd
# Role:    Walkable Elevated AV & Broadcast Booth + Backstage Tithe/Bullion Vault
#          controller supporting M08, S03_01, S03_02, and 2-player co-op actions.
# ==============================================================================
class_name MegachurchAvVaultController
extends Node3D

signal av_signal_tap_installed(actor_id: String, mission_id: String)
signal av_mixer_bugged(actor_id: String)
signal vault_security_state_changed(unlocked: bool, bypass_mode: String, actor_id: String)
signal bullion_ledger_captured(actor_id: String, mission_id: String)
signal socket_actor_entered(socket_id: String, actor_name: String)

@export var av_signal_tap_socket_path: NodePath = NodePath("")
@export var av_mixer_console_socket_path: NodePath = NodePath("")
@export var vault_keypad_socket_path: NodePath = NodePath("")
@export var bullion_table_socket_path: NodePath = NodePath("")
@export var av_booth_light_path: NodePath = NodePath("")
@export var vault_main_light_path: NodePath = NodePath("")
@export var vault_emergency_red_light_path: NodePath = NodePath("")

var signal_tap_installed: bool = false
var mixer_bugged: bool = false
var vault_unlocked: bool = false
var bullion_ledger_captured_flag: bool = false
var zesa_blackout_active: bool = false

var _av_light: Light3D = null
var _vault_main_light: Light3D = null
var _vault_emergency_red: Light3D = null
var _occupants_by_socket: Dictionary = {}


func _ready() -> void:
	add_to_group(&"loc10_av_vault_controller")
	add_to_group(&"zesa_listener")
	_cache_nodes()
	_bind_socket("av_signal_tap", av_signal_tap_socket_path)
	_bind_socket("av_mixer_console", av_mixer_console_socket_path)
	_bind_socket("vault_keypad", vault_keypad_socket_path)
	_bind_socket("bullion_counting_table", bullion_table_socket_path)
	_apply_lighting()


func set_zesa_blackout(is_blackout: bool) -> void:
	zesa_blackout_active = is_blackout
	_apply_lighting()


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func install_av_signal_tap(actor_id: String = "tendai", mission_id: String = "M08") -> bool:
	if signal_tap_installed:
		return true
	signal_tap_installed = true
	av_signal_tap_installed.emit(actor_id, mission_id)
	return true


func plant_mixer_audio_bug(actor_id: String = "tendai") -> bool:
	if mixer_bugged:
		return true
	mixer_bugged = true
	av_mixer_bugged.emit(actor_id)
	return true


func unlock_vault_keypad(actor_id: String = "tendai", use_zesa_blind_spot: bool = false) -> bool:
	vault_unlocked = true
	var mode: String = "zesa_12s_blind_spot_bypass" if (use_zesa_blind_spot or zesa_blackout_active) else "pin_clone_override"
	vault_security_state_changed.emit(true, mode, actor_id)
	return true


func capture_bullion_ledger(actor_id: String = "aria", mission_id: String = "M08") -> bool:
	if not vault_unlocked:
		return false
	bullion_ledger_captured_flag = true
	bullion_ledger_captured.emit(actor_id, mission_id)
	return true


func get_socket_occupants(socket_id: String) -> PackedStringArray:
	var arr: Variant = _occupants_by_socket.get(socket_id, PackedStringArray())
	if arr is PackedStringArray:
		return arr as PackedStringArray
	return PackedStringArray()


func is_emergency_red_lamp_lit() -> bool:
	return _vault_emergency_red != null and _vault_emergency_red.visible


func _cache_nodes() -> void:
	_av_light = get_node_or_null(av_booth_light_path) as Light3D
	_vault_main_light = get_node_or_null(vault_main_light_path) as Light3D
	_vault_emergency_red = get_node_or_null(vault_emergency_red_light_path) as Light3D


func _bind_socket(socket_id: String, path: NodePath) -> void:
	_occupants_by_socket[socket_id] = PackedStringArray()
	if path.is_empty():
		return
	var area: Area3D = get_node_or_null(path) as Area3D
	if area == null:
		return
	if not area.body_entered.is_connected(_on_socket_body_entered.bind(socket_id)):
		area.body_entered.connect(_on_socket_body_entered.bind(socket_id))
	if not area.body_exited.is_connected(_on_socket_body_exited.bind(socket_id)):
		area.body_exited.connect(_on_socket_body_exited.bind(socket_id))


func _on_socket_body_entered(body: Node3D, socket_id: String) -> void:
	if body == null:
		return
	var list: PackedStringArray = get_socket_occupants(socket_id)
	var bname: String = String(body.name)
	if not list.has(bname):
		list.append(bname)
		_occupants_by_socket[socket_id] = list
	socket_actor_entered.emit(socket_id, bname)


func _on_socket_body_exited(body: Node3D, socket_id: String) -> void:
	if body == null:
		return
	var list: PackedStringArray = get_socket_occupants(socket_id)
	var bname: String = String(body.name)
	var idx: int = list.find(bname)
	if idx >= 0:
		list.remove_at(idx)
		_occupants_by_socket[socket_id] = list


func _apply_lighting() -> void:
	if _av_light != null:
		_av_light.visible = not zesa_blackout_active
	if _vault_main_light != null:
		_vault_main_light.visible = not zesa_blackout_active
	if _vault_emergency_red != null:
		_vault_emergency_red.visible = zesa_blackout_active

# File: scripts/world/avenues_loc02/avenues_ambience_audio_rig.gd
# Project: No Way Home (Godot 4.3 Forward+, warnings-as-errors)
# Task: LOC02-A10 | ZoneRoot_Avenues Residential/Nightlife Ambience & Crowd Rig
# HarareGeo: 1 unit = 1 m, +X east, -Z north, +Y up | Date: 2026-12-18

class_name AvenuesAmbienceAudioRig
extends Node3D

enum AcousticState {
	DAY_RESIDENTIAL,
	EVENING_STREETLIFE,
	ZESA_BLACKOUT,
}

const SILENCE_DB: float = -80.0
const EVENING_START_HOUR: float = 17.5
const MORNING_START_HOUR: float = 5.5

@export var jacaranda_player_path: NodePath = NodePath("")
@export var chitepo_traffic_player_path: NodePath = NodePath("")
@export var kings_cutz_player_path: NodePath = NodePath("")
@export var diesel_inverter_player_path: NodePath = NodePath("")
@export var greenwood_park_player_path: NodePath = NodePath("")
@export var patrol_root_path: NodePath = NodePath("")
@export var config_json_path: String = "res://data/zones/loc02_avenues_ambience_locomotion.json"
@export var crossfade_db_per_sec: float = 14.0
@export var hour_of_day: float = 14.0
@export var zesa_blackout_active: bool = false

var _players: Dictionary = {}
var _target_db: Dictionary = {}
var _profiles: Dictionary = {}
var _patrol_markers: Dictionary = {}
var _active_state: AcousticState = AcousticState.DAY_RESIDENTIAL


func _ready() -> void:
	_bind_players()
	_cache_patrol_markers()
	_load_acoustic_profiles(config_json_path)
	set_environment_state(hour_of_day, zesa_blackout_active)
	_snap_volumes_to_targets()


func _process(delta: float) -> void:
	var step: float = crossfade_db_per_sec * delta
	for key_var: Variant in _players.keys():
		if not (key_var is String):
			continue
		var anchor_id: String = key_var
		var player_var: Variant = _players.get(anchor_id, null)
		if not (player_var is AudioStreamPlayer3D):
			continue
		var player: AudioStreamPlayer3D = player_var
		var target: float = _get_float(_target_db, anchor_id, SILENCE_DB)
		player.volume_db = move_toward(player.volume_db, target, step)
		if player.stream != null and not player.playing and target > SILENCE_DB + 0.5:
			player.play()
		elif player.playing and player.volume_db <= SILENCE_DB + 0.5 and target <= SILENCE_DB + 0.5:
			player.stop()


func set_environment_state(new_hour: float, is_blackout: bool) -> void:
	hour_of_day = fposmod(new_hour, 24.0)
	zesa_blackout_active = is_blackout
	_active_state = _evaluate_acoustic_state()
	_recompute_targets()


func get_active_state() -> AcousticState:
	return _active_state


func get_patrol_world_position(marker_name: String) -> Vector3:
	var marker_var: Variant = _patrol_markers.get(marker_name, null)
	if marker_var is Marker3D:
		var marker: Marker3D = marker_var
		return marker.global_position
	return global_position


func _bind_players() -> void:
	_register_player("jacaranda_wind_birds", jacaranda_player_path)
	_register_player("herbert_chitepo_traffic", chitepo_traffic_player_path)
	_register_player("kings_cutz_radio", kings_cutz_player_path)
	_register_player("diesel_inverter_blackout", diesel_inverter_player_path)
	_register_player("greenwood_park", greenwood_park_player_path)


func _register_player(anchor_id: String, path: NodePath) -> void:
	if path.is_empty():
		return
	var node: Node = get_node_or_null(path)
	if node is AudioStreamPlayer3D:
		_players[anchor_id] = node
		_target_db[anchor_id] = SILENCE_DB


func _cache_patrol_markers() -> void:
	if patrol_root_path.is_empty():
		return
	var root_node: Node = get_node_or_null(patrol_root_path)
	if root_node == null:
		return
	for child: Node in root_node.get_children():
		if child is Marker3D:
			_patrol_markers[String(child.name)] = child


func _load_acoustic_profiles(path: String) -> void:
	_profiles = _default_profiles()
	if not FileAccess.file_exists(path):
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var raw_text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	var err: Error = parser.parse(raw_text)
	if err != OK:
		return
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return
	var root_dict: Dictionary = parsed
	var loaded_profiles: Dictionary = _get_dict(root_dict, "acoustic_profiles")
	if not loaded_profiles.is_empty():
		_profiles = loaded_profiles


func _evaluate_acoustic_state() -> AcousticState:
	if zesa_blackout_active:
		return AcousticState.ZESA_BLACKOUT
	if hour_of_day >= EVENING_START_HOUR or hour_of_day < MORNING_START_HOUR:
		return AcousticState.EVENING_STREETLIFE
	return AcousticState.DAY_RESIDENTIAL


func _recompute_targets() -> void:
	var profile_key: String = _state_to_profile_key(_active_state)
	var profile: Dictionary = _get_dict(_profiles, profile_key)
	for key_var: Variant in _players.keys():
		if not (key_var is String):
			continue
		var anchor_id: String = key_var
		_target_db[anchor_id] = _get_float(profile, anchor_id, SILENCE_DB)


func _snap_volumes_to_targets() -> void:
	for key_var: Variant in _players.keys():
		if not (key_var is String):
			continue
		var anchor_id: String = key_var
		var player_var: Variant = _players.get(anchor_id, null)
		if player_var is AudioStreamPlayer3D:
			var player: AudioStreamPlayer3D = player_var
			player.volume_db = _get_float(_target_db, anchor_id, SILENCE_DB)


func _state_to_profile_key(state: AcousticState) -> String:
	match state:
		AcousticState.EVENING_STREETLIFE:
			return "evening_streetlife"
		AcousticState.ZESA_BLACKOUT:
			return "zesa_blackout"
		_:
			return "day_residential"


func _default_profiles() -> Dictionary:
	return {
		"day_residential": {
			"jacaranda_wind_birds": -6.0,
			"herbert_chitepo_traffic": -8.0,
			"kings_cutz_radio": -11.0,
			"diesel_inverter_blackout": SILENCE_DB,
			"greenwood_park": -5.0,
		},
		"evening_streetlife": {
			"jacaranda_wind_birds": -16.0,
			"herbert_chitepo_traffic": -10.5,
			"kings_cutz_radio": -4.0,
			"diesel_inverter_blackout": -32.0,
			"greenwood_park": -14.0,
		},
		"zesa_blackout": {
			"jacaranda_wind_birds": -18.0,
			"herbert_chitepo_traffic": -15.0,
			"kings_cutz_radio": -22.0,
			"diesel_inverter_blackout": -3.5,
			"greenwood_park": -15.0,
		},
	}


func _get_dict(src: Dictionary, key: String) -> Dictionary:
	var val: Variant = src.get(key, {})
	if val is Dictionary:
		return val
	return {}


func _get_float(src: Dictionary, key: String, fallback: float) -> float:
	var val: Variant = src.get(key, fallback)
	if val is float:
		return val
	if val is int:
		return float(val)
	return fallback

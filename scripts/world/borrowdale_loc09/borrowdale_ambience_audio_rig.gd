# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Task:    LOC-09 | Borrowdale Ambience Audio & Crowd Patrol Rig
# Spatial AudioStreamPlayer3D anchors for Sam Levy's Courtyard fountain,
# The Cellar Wine Bar lounge jazz, Borrowdale Brooke gatehouse radio,
# golf-fairway birds, and Board Fortress diesel genset blackout hum.
# ==============================================================================
class_name BorrowdaleAmbienceAudioRig
extends Node3D

enum AcousticState {
	DAY_VILLAGE_ESTATE,
	EVENING_TERRACE,
	ZESA_BLACKOUT,
}

const SILENCE_DB: float = -80.0
const EVENING_START_HOUR: float = 17.5
const MORNING_START_HOUR: float = 5.5

@export var fountain_player_path: NodePath = NodePath("")
@export var wine_bar_player_path: NodePath = NodePath("")
@export var gatehouse_radio_player_path: NodePath = NodePath("")
@export var golf_birds_player_path: NodePath = NodePath("")
@export var fortress_genset_player_path: NodePath = NodePath("")
@export var patrol_root_path: NodePath = NodePath("")
@export var config_json_path: String = "res://data/zones/loc09_borrowdale_ambience_locomotion.json"
@export var crossfade_db_per_sec: float = 14.0
@export var hour_of_day: float = 16.5
@export var zesa_blackout_active: bool = false

var _players: Dictionary = {}
var _target_db: Dictionary = {}
var _profiles: Dictionary = {}
var _patrol_markers: Dictionary = {}
var _active_state: AcousticState = AcousticState.DAY_VILLAGE_ESTATE


func _ready() -> void:
	add_to_group(&"zesa_listener")
	_bind_players()
	_cache_patrol_markers()
	_load_acoustic_profiles(config_json_path)
	set_environment_state(hour_of_day, zesa_blackout_active)
	_snap_volumes_to_targets()


func _process(delta: float) -> void:
	var step: float = crossfade_db_per_sec * delta
	for key_var: Variant in _players.keys():
		var anchor_id: String = str(key_var)
		var player: AudioStreamPlayer3D = _players.get(anchor_id) as AudioStreamPlayer3D
		if player == null:
			continue
		var target: float = float(_target_db.get(anchor_id, SILENCE_DB))
		player.volume_db = move_toward(player.volume_db, target, step)
		if player.stream != null and not player.playing and target > SILENCE_DB + 0.5:
			player.play()
		elif player.playing and player.volume_db <= SILENCE_DB + 0.5 and target <= SILENCE_DB + 0.5:
			player.stop()


func on_zesa_blackout(is_blackout: bool) -> void:
	set_environment_state(hour_of_day, is_blackout)


func set_environment_state(new_hour: float, is_blackout: bool) -> void:
	hour_of_day = fposmod(new_hour, 24.0)
	zesa_blackout_active = is_blackout
	_active_state = _evaluate_acoustic_state()
	_recompute_targets()


func get_active_state() -> AcousticState:
	return _active_state


func get_registered_player_count() -> int:
	return _players.size()


func get_patrol_world_position(marker_name: String) -> Vector3:
	var marker: Marker3D = _patrol_markers.get(marker_name) as Marker3D
	if marker != null:
		return marker.global_position
	return global_position


func _bind_players() -> void:
	_register_player("village_fountain_courtyard", fountain_player_path)
	_register_player("wine_bar_lounge_jazz", wine_bar_player_path)
	_register_player("brooke_gatehouse_radio", gatehouse_radio_player_path)
	_register_player("golf_fairway_birds", golf_birds_player_path)
	_register_player("fortress_genset_hum", fortress_genset_player_path)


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
	var raw_text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		var root_dict: Dictionary = parsed as Dictionary
		var profs: Variant = root_dict.get("acoustic_profiles", {})
		if profs is Dictionary:
			_profiles = profs as Dictionary


func _evaluate_acoustic_state() -> AcousticState:
	if zesa_blackout_active:
		return AcousticState.ZESA_BLACKOUT
	if hour_of_day >= EVENING_START_HOUR or hour_of_day < MORNING_START_HOUR:
		return AcousticState.EVENING_TERRACE
	return AcousticState.DAY_VILLAGE_ESTATE


func _state_key(st: AcousticState) -> String:
	match st:
		AcousticState.EVENING_TERRACE:
			return "EVENING_TERRACE"
		AcousticState.ZESA_BLACKOUT:
			return "ZESA_BLACKOUT"
		_:
			return "DAY_VILLAGE_ESTATE"


func _recompute_targets() -> void:
	var key: String = _state_key(_active_state)
	var profile: Dictionary = _profiles.get(key, {}) as Dictionary
	for anchor_var: Variant in _players.keys():
		var anchor_id: String = str(anchor_var)
		_target_db[anchor_id] = float(profile.get(anchor_id, SILENCE_DB))


func _snap_volumes_to_targets() -> void:
	for anchor_var: Variant in _players.keys():
		var anchor_id: String = str(anchor_var)
		var player: AudioStreamPlayer3D = _players.get(anchor_id) as AudioStreamPlayer3D
		if player != null:
			player.volume_db = float(_target_db.get(anchor_id, SILENCE_DB))


func _default_profiles() -> Dictionary:
	return {
		"DAY_VILLAGE_ESTATE": {
			"village_fountain_courtyard": -10.5,
			"wine_bar_lounge_jazz": -16.0,
			"brooke_gatehouse_radio": -14.0,
			"golf_fairway_birds": -9.0,
			"fortress_genset_hum": -80.0,
		},
		"EVENING_TERRACE": {
			"village_fountain_courtyard": -12.0,
			"wine_bar_lounge_jazz": -7.5,
			"brooke_gatehouse_radio": -11.5,
			"golf_fairway_birds": -18.0,
			"fortress_genset_hum": -80.0,
		},
		"ZESA_BLACKOUT": {
			"village_fountain_courtyard": -20.0,
			"wine_bar_lounge_jazz": -24.0,
			"brooke_gatehouse_radio": -9.0,
			"golf_fairway_birds": -15.0,
			"fortress_genset_hum": -6.0,
		},
	}

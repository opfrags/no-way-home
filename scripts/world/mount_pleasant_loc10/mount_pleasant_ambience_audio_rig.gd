# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Zone:    LOC-10 (ZoneRoot_MountPleasant — Mount Pleasant Megachurch Complex)
# File:    res://scripts/world/mount_pleasant_loc10/mount_pleasant_ambience_audio_rig.gd
# Role:    Spatial ambience & crowd patrol rig for Mount Pleasant Megachurch.
#          Crossfades 5 spatial AudioStreamPlayer3D zones across Day Courtyard,
#          94 dB Worship Service, and ZESA Blackout (350 kVA genset roar).
# ==============================================================================
class_name MountPleasantAmbienceAudioRig
extends Node3D

enum AcousticState {
	DAY_COURTYARD,
	WORSHIP_SERVICE_94DB,
	ZESA_BLACKOUT,
}

const SILENCE_DB: float = -80.0
const DEFAULT_CONFIG_PATH: String = "res://data/zones/loc10_mount_pleasant_ambience_locomotion.json"

@export var jacaranda_forecourt_player_path: NodePath = NodePath("")
@export var auditorium_choir_player_path: NodePath = NodePath("")
@export var av_booth_racks_player_path: NodePath = NodePath("")
@export var vault_hvac_player_path: NodePath = NodePath("")
@export var service_yard_genset_player_path: NodePath = NodePath("")
@export var patrol_root_path: NodePath = NodePath("")
@export var config_json_path: String = DEFAULT_CONFIG_PATH
@export var crossfade_db_per_sec: float = 16.0
@export var worship_service_active: bool = true
@export var zesa_blackout_active: bool = false

var _players: Dictionary = {}
var _target_db: Dictionary = {}
var _profiles: Dictionary = {}
var _patrol_markers: Dictionary = {}
var _active_state: AcousticState = AcousticState.WORSHIP_SERVICE_94DB


func _ready() -> void:
	add_to_group(&"loc10_ambience_rig")
	add_to_group(&"zesa_listener")
	_bind_players()
	_cache_patrol_markers()
	_load_acoustic_profiles(config_json_path)
	set_environment_state(worship_service_active, zesa_blackout_active)
	_snap_volumes_to_targets()


func _process(delta: float) -> void:
	var step: float = crossfade_db_per_sec * delta
	for key_var: Variant in _players.keys():
		if not (key_var is String):
			continue
		var anchor_id: String = key_var as String
		var player: AudioStreamPlayer3D = _players.get(anchor_id, null) as AudioStreamPlayer3D
		if player == null:
			continue
		var target: float = float(_target_db.get(anchor_id, SILENCE_DB))
		player.volume_db = move_toward(player.volume_db, target, step)
		if player.stream != null and not player.playing and target > SILENCE_DB + 0.5:
			player.play()
		elif player.playing and player.volume_db <= SILENCE_DB + 0.5 and target <= SILENCE_DB + 0.5:
			player.stop()


func set_environment_state(is_worship_active: bool, is_blackout: bool) -> void:
	worship_service_active = is_worship_active
	zesa_blackout_active = is_blackout
	_active_state = _evaluate_acoustic_state()
	_recompute_targets()


func set_zesa_blackout(is_blackout: bool) -> void:
	set_environment_state(worship_service_active, is_blackout)


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blackout(is_blackout)


func get_active_state() -> AcousticState:
	return _active_state


func get_target_db(anchor_id: String) -> float:
	return float(_target_db.get(anchor_id, SILENCE_DB))


func get_patrol_world_position(marker_name: String) -> Vector3:
	var marker: Marker3D = _patrol_markers.get(marker_name, null) as Marker3D
	if marker != null:
		return marker.global_position
	return global_position


func get_patrol_marker_count() -> int:
	return _patrol_markers.size()


func _bind_players() -> void:
	_register_player("jacaranda_forecourt", jacaranda_forecourt_player_path)
	_register_player("auditorium_choir_bass", auditorium_choir_player_path)
	_register_player("av_booth_racks", av_booth_racks_player_path)
	_register_player("vault_hvac_hum", vault_hvac_player_path)
	_register_player("service_yard_genset", service_yard_genset_player_path)


func _register_player(anchor_id: String, path: NodePath) -> void:
	if path.is_empty():
		return
	var node: Node = get_node_or_null(path)
	if node is AudioStreamPlayer3D:
		_players[anchor_id] = node
		_target_db[anchor_id] = SILENCE_DB


func _cache_patrol_markers() -> void:
	_patrol_markers.clear()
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
	if not (parsed is Dictionary):
		return
	var root_dict: Dictionary = parsed as Dictionary
	var loaded: Variant = root_dict.get("acoustic_profiles", {})
	if loaded is Dictionary and not (loaded as Dictionary).is_empty():
		_profiles = loaded as Dictionary


func _evaluate_acoustic_state() -> AcousticState:
	if zesa_blackout_active:
		return AcousticState.ZESA_BLACKOUT
	if worship_service_active:
		return AcousticState.WORSHIP_SERVICE_94DB
	return AcousticState.DAY_COURTYARD


func _recompute_targets() -> void:
	var profile_key: String = "day_courtyard"
	if _active_state == AcousticState.ZESA_BLACKOUT:
		profile_key = "zesa_blackout"
	elif _active_state == AcousticState.WORSHIP_SERVICE_94DB:
		profile_key = "worship_service_94db"
	var profile: Dictionary = _profiles.get(profile_key, {}) as Dictionary
	for key_var: Variant in _players.keys():
		var anchor_id: String = str(key_var)
		_target_db[anchor_id] = float(profile.get(anchor_id, SILENCE_DB))


func _snap_volumes_to_targets() -> void:
	for key_var: Variant in _players.keys():
		var anchor_id: String = str(key_var)
		var player: AudioStreamPlayer3D = _players.get(anchor_id, null) as AudioStreamPlayer3D
		if player != null:
			player.volume_db = float(_target_db.get(anchor_id, SILENCE_DB))


func _default_profiles() -> Dictionary:
	return {
		"day_courtyard": {
			"jacaranda_forecourt": -7.5,
			"auditorium_choir_bass": -26.0,
			"av_booth_racks": -16.0,
			"vault_hvac_hum": -18.0,
			"service_yard_genset": -80.0,
		},
		"worship_service_94db": {
			"jacaranda_forecourt": -14.0,
			"auditorium_choir_bass": -1.0,
			"av_booth_racks": -10.0,
			"vault_hvac_hum": -15.0,
			"service_yard_genset": -48.0,
		},
		"zesa_blackout": {
			"jacaranda_forecourt": -18.0,
			"auditorium_choir_bass": -34.0,
			"av_booth_racks": -28.0,
			"vault_hvac_hum": -42.0,
			"service_yard_genset": -2.5,
		},
	}

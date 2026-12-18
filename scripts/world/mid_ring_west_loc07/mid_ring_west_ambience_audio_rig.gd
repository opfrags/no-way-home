# ==============================================================================
# LOC-07: Mid-Ring West Ambience & Crowd Audio Rig
# Manages 5 spatial AudioStreamPlayer3D anchors across Avondale, Mai Moyo's
# garden flat, Second St Ext dealerships, Westgate Fountain Court, and ZESA
# blackout diesel/inverter beds, plus 4 pedestrian patrol curves.
# ==============================================================================
class_name MidRingWestAmbienceAudioRig
extends Node3D

enum AcousticState {
	DAY_SUBURBAN,
	EVENING_COMMERCE,
	ZESA_BLACKOUT,
}

const SILENCE_DB: float = -80.0
const EVENING_START_HOUR: float = 17.5
const MORNING_START_HOUR: float = 5.5

@export var avondale_market_player_path: NodePath = NodePath("AudioZones/AvondaleMarketJacarandaAudio")
@export var mai_moyo_garden_player_path: NodePath = NodePath("AudioZones/MaiMoyoGardenBirdsAudio")
@export var second_st_traffic_player_path: NodePath = NodePath("AudioZones/SecondStDealershipAudio")
@export var westgate_fountain_player_path: NodePath = NodePath("AudioZones/WestgateFountainCourtAudio")
@export var zesa_blackout_hum_player_path: NodePath = NodePath("AudioZones/ZesaDieselInverterAudio")
@export var patrol_root_path: NodePath = NodePath("PatrolRoutes")
@export_file("*.json") var config_json_path: String = "res://data/zones/loc07_mid_ring_west_ambience_locomotion.json"
@export var crossfade_db_per_sec: float = 14.0
@export var hour_of_day: float = 14.0
@export var zesa_blackout_active: bool = false

var _players: Dictionary = {}
var _target_db: Dictionary = {}
var _profiles: Dictionary = {}
var _patrol_markers: Dictionary = {}
var _active_state: AcousticState = AcousticState.DAY_SUBURBAN


func _ready() -> void:
	add_to_group(&"zesa_listener")
	_register_player("avondale_market_jacaranda", avondale_market_player_path)
	_register_player("mai_moyo_garden_birds", mai_moyo_garden_player_path)
	_register_player("second_st_dealership_traffic", second_st_traffic_player_path)
	_register_player("westgate_fountain_court", westgate_fountain_player_path)
	_register_player("zesa_diesel_inverter_hum", zesa_blackout_hum_player_path)
	_cache_patrol_markers()
	_load_acoustic_profiles(config_json_path)
	set_environment_state(hour_of_day, zesa_blackout_active)
	_snap_volumes_to_targets()


func _process(delta: float) -> void:
	var step: float = crossfade_db_per_sec * delta
	for key_var: Variant in _players.keys():
		var anchor_id: String = str(key_var)
		var player: AudioStreamPlayer3D = _players.get(anchor_id, null) as AudioStreamPlayer3D
		if player == null:
			continue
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


func on_zesa_blackout(is_blackout: bool) -> void:
	set_environment_state(hour_of_day, is_blackout)


func get_active_state() -> AcousticState:
	return _active_state


func get_player_count() -> int:
	return _players.size()


func get_patrol_world_position(marker_name: String) -> Vector3:
	var marker: Marker3D = _patrol_markers.get(marker_name, null) as Marker3D
	if marker != null:
		return marker.global_position
	return global_position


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
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		var loaded: Variant = (parsed as Dictionary).get("acoustic_profiles", {})
		if loaded is Dictionary and not (loaded as Dictionary).is_empty():
			_profiles = loaded as Dictionary


func _evaluate_acoustic_state() -> AcousticState:
	if zesa_blackout_active:
		return AcousticState.ZESA_BLACKOUT
	if hour_of_day >= EVENING_START_HOUR or hour_of_day < MORNING_START_HOUR:
		return AcousticState.EVENING_COMMERCE
	return AcousticState.DAY_SUBURBAN


func _recompute_targets() -> void:
	var key: String = "day_suburban"
	if _active_state == AcousticState.EVENING_COMMERCE:
		key = "evening_commerce"
	elif _active_state == AcousticState.ZESA_BLACKOUT:
		key = "zesa_blackout"
	var prof: Dictionary = _profiles.get(key, {}) as Dictionary
	for k: Variant in _players.keys():
		var anchor_id: String = str(k)
		_target_db[anchor_id] = _get_float(prof, anchor_id, SILENCE_DB)


func _snap_volumes_to_targets() -> void:
	for k: Variant in _players.keys():
		var anchor_id: String = str(k)
		var player: AudioStreamPlayer3D = _players.get(anchor_id, null) as AudioStreamPlayer3D
		if player != null:
			player.volume_db = _get_float(_target_db, anchor_id, SILENCE_DB)


func _default_profiles() -> Dictionary:
	return {
		"day_suburban": {
			"avondale_market_jacaranda": -5.5,
			"mai_moyo_garden_birds": -7.0,
			"second_st_dealership_traffic": -6.5,
			"westgate_fountain_court": -5.0,
			"zesa_diesel_inverter_hum": SILENCE_DB,
		},
		"evening_commerce": {
			"avondale_market_jacaranda": -9.5,
			"mai_moyo_garden_birds": -15.0,
			"second_st_dealership_traffic": -8.0,
			"westgate_fountain_court": -7.5,
			"zesa_diesel_inverter_hum": -28.0,
		},
		"zesa_blackout": {
			"avondale_market_jacaranda": -18.0,
			"mai_moyo_garden_birds": -14.0,
			"second_st_dealership_traffic": -13.0,
			"westgate_fountain_court": -11.0,
			"zesa_diesel_inverter_hum": -3.0,
		},
	}


func _get_float(src: Dictionary, key: String, fallback: float) -> float:
	var val: Variant = src.get(key, fallback)
	if val is float:
		return val
	if val is int:
		return float(val)
	return fallback

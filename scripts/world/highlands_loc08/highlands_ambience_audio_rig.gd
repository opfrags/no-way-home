# ==============================================================================
# No Way Home — LOC-08: Highlands Ambience & Night-Market Crowd Audio Rig
# ------------------------------------------------------------------------------
# Zone: ZoneRoot_Highlands | HarareGeo: +X east, -Z north, +Y up
# Profiles: DAY_UPTOWN, NIGHT_MARKET, ZESA_BLACKOUT, SABOTAGED_VAULT_ALERT
# ==============================================================================
class_name HighlandsAmbienceAudioRig
extends Node3D

enum AcousticState {
	DAY_UPTOWN,
	NIGHT_MARKET,
	ZESA_BLACKOUT,
	SABOTAGED_VAULT_ALERT,
}

const SILENCE_DB: float = -80.0
const NIGHT_MARKET_START_HOUR: float = 17.5
const MORNING_START_HOUR: float = 5.5

@export var garden_birds_player_path: NodePath = NodePath("AudioAnchors/HighlandsGardenBirds")
@export var enterprise_traffic_player_path: NodePath = NodePath("AudioAnchors/EnterpriseRdTraffic")
@export var queen_of_hearts_player_path: NodePath = NodePath("AudioAnchors/QueenOfHeartsNightMarket")
@export var genset_hum_player_path: NodePath = NodePath("AudioAnchors/Mansion60kVAGensetHum")
@export var vault_klaxon_player_path: NodePath = NodePath("AudioAnchors/VaultEmergencyKlaxon")
@export var patrol_root_path: NodePath = NodePath("PatrolAndCrowdAnchors")
@export var config_json_path: String = "res://data/zones/loc08_highlands_ambience_locomotion.json"
@export var crossfade_db_per_sec: float = 14.0
@export var hour_of_day: float = 20.0
@export var zesa_blackout_active: bool = false
@export var sabotaged_vault_alert_active: bool = false

var _players: Dictionary = {}
var _target_db: Dictionary = {}
var _profiles: Dictionary = {}
var _patrol_markers: Dictionary = {}
var _active_state: AcousticState = AcousticState.NIGHT_MARKET


func _ready() -> void:
	add_to_group(&"zesa_listener")
	_bind_players()
	_cache_patrol_markers()
	_load_acoustic_profiles(config_json_path)
	set_environment_state(hour_of_day, zesa_blackout_active, sabotaged_vault_alert_active)
	_snap_volumes_to_targets()


func _process(delta: float) -> void:
	var step: float = crossfade_db_per_sec * delta
	for key_var: Variant in _players.keys():
		if not (key_var is String):
			continue
		var anchor_id: String = key_var as String
		var player_var: Variant = _players.get(anchor_id, null)
		if not (player_var is AudioStreamPlayer3D):
			continue
		var player: AudioStreamPlayer3D = player_var as AudioStreamPlayer3D
		var target: float = _get_float(_target_db, anchor_id, SILENCE_DB)
		player.volume_db = move_toward(player.volume_db, target, step)
		if player.stream != null and not player.playing and target > SILENCE_DB + 0.5:
			player.play()
		elif player.playing and player.volume_db <= SILENCE_DB + 0.5 and target <= SILENCE_DB + 0.5:
			player.stop()


func set_environment_state(new_hour: float, is_blackout: bool, is_vault_sabotaged: bool = false) -> void:
	hour_of_day = fposmod(new_hour, 24.0)
	zesa_blackout_active = is_blackout
	sabotaged_vault_alert_active = is_vault_sabotaged
	_active_state = _evaluate_acoustic_state()
	_recompute_targets()


func on_zesa_blackout(is_blackout: bool) -> void:
	set_environment_state(hour_of_day, is_blackout, sabotaged_vault_alert_active)


func get_active_state() -> AcousticState:
	return _active_state


func get_target_db(anchor_id: String) -> float:
	return _get_float(_target_db, anchor_id, SILENCE_DB)


func get_patrol_world_position(marker_name: String) -> Vector3:
	var marker_var: Variant = _patrol_markers.get(marker_name, null)
	if marker_var is Marker3D:
		return (marker_var as Marker3D).global_position
	return global_position


func _bind_players() -> void:
	_register_player("highlands_garden_birds", garden_birds_player_path)
	_register_player("enterprise_rd_traffic", enterprise_traffic_player_path)
	_register_player("queen_of_hearts_night_market", queen_of_hearts_player_path)
	_register_player("mansion_60kva_genset_hum", genset_hum_player_path)
	_register_player("vault_emergency_klaxon", vault_klaxon_player_path)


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
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return
	var loaded: Dictionary = _get_dict(parsed as Dictionary, "acoustic_profiles")
	if not loaded.is_empty():
		_profiles = loaded


func _evaluate_acoustic_state() -> AcousticState:
	if sabotaged_vault_alert_active:
		return AcousticState.SABOTAGED_VAULT_ALERT
	if zesa_blackout_active:
		return AcousticState.ZESA_BLACKOUT
	if hour_of_day >= NIGHT_MARKET_START_HOUR or hour_of_day < MORNING_START_HOUR:
		return AcousticState.NIGHT_MARKET
	return AcousticState.DAY_UPTOWN


func _recompute_targets() -> void:
	var profile_key: String = _state_to_profile_key(_active_state)
	var profile: Dictionary = _get_dict(_profiles, profile_key)
	for key_var: Variant in _players.keys():
		if key_var is String:
			var anchor_id: String = key_var as String
			_target_db[anchor_id] = _get_float(profile, anchor_id, SILENCE_DB)


func _snap_volumes_to_targets() -> void:
	for key_var: Variant in _players.keys():
		if key_var is String:
			var anchor_id: String = key_var as String
			var p: Variant = _players.get(anchor_id, null)
			if p is AudioStreamPlayer3D:
				(p as AudioStreamPlayer3D).volume_db = _get_float(_target_db, anchor_id, SILENCE_DB)


func _state_to_profile_key(state: AcousticState) -> String:
	match state:
		AcousticState.NIGHT_MARKET:
			return "night_market"
		AcousticState.ZESA_BLACKOUT:
			return "zesa_blackout"
		AcousticState.SABOTAGED_VAULT_ALERT:
			return "sabotaged_vault_alert"
		_:
			return "day_uptown"


func _default_profiles() -> Dictionary:
	return {
		"day_uptown": {
			"highlands_garden_birds": -5.0,
			"enterprise_rd_traffic": -10.5,
			"queen_of_hearts_night_market": -22.0,
			"mansion_60kva_genset_hum": SILENCE_DB,
			"vault_emergency_klaxon": SILENCE_DB,
		},
		"night_market": {
			"highlands_garden_birds": -20.0,
			"enterprise_rd_traffic": -13.0,
			"queen_of_hearts_night_market": -3.5,
			"mansion_60kva_genset_hum": -28.0,
			"vault_emergency_klaxon": SILENCE_DB,
		},
		"zesa_blackout": {
			"highlands_garden_birds": -18.0,
			"enterprise_rd_traffic": -14.5,
			"queen_of_hearts_night_market": -11.0,
			"mansion_60kva_genset_hum": -3.0,
			"vault_emergency_klaxon": -8.5,
		},
		"sabotaged_vault_alert": {
			"highlands_garden_birds": -24.0,
			"enterprise_rd_traffic": -18.0,
			"queen_of_hearts_night_market": -16.0,
			"mansion_60kva_genset_hum": SILENCE_DB,
			"vault_emergency_klaxon": -2.5,
		},
	}


func _get_dict(src: Dictionary, key: String) -> Dictionary:
	var val: Variant = src.get(key, {})
	if val is Dictionary:
		return val as Dictionary
	return {}


func _get_float(src: Dictionary, key: String, fallback: float) -> float:
	var val: Variant = src.get(key, fallback)
	if val is float:
		return val as float
	if val is int:
		return float(val as int)
	return fallback

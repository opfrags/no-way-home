# ==============================================================================
# Project: No Way Home (Harare Open-World) — Godot 4.3
# File: scripts/world/cbd_loc01/cbd_ambience_audio_rig.gd
# Task: LOC-01 | Sub-Agent: LOC01-A10 | Date: 2026-12-17
# Scope: Spatial acoustic zone mixer for Harare CBD (9 sub-precincts) with
#        time-of-day density curves and ZESA blackout -> 12s tension -> genset audio.
# ==============================================================================
class_name CbdAmbienceAudioRig
extends Node3D

signal acoustic_zone_changed(previous_zone_id: String, current_zone_id: String)
signal zesa_audio_state_changed(previous_state: int, new_state: int)
signal genset_block_ignited(zone_id: String, target_db: float)
signal street_bark_triggered(zone_id: String, cue_id: String, cue_text: String, volume_db: float)

enum ZesaAudioState {
	GRID_NORMAL = 0,
	BLACKOUT_DROP = 1,
	EERIE_TENSION_WINDOW = 2,
	GENSET_STAGGERED_START = 3,
	GENSET_STEADY_STATE = 4,
	GRID_RESTORING = 5,
}

const DEFAULT_ZONE_ID: String = "first_street_mall"
const ZESA_TENSION_DURATION_SEC: float = 12.0
const SILENT_DB: float = -80.0

@export var acoustic_zones_root_path: NodePath = NodePath("AcousticZones")
@export var data_json_path: String = "res://data/zones/loc01_cbd_ambience_locomotion.json"
@export_range(0.0, 23.99, 0.05) var time_of_day_hours: float = 12.5

var _zone_configs: Dictionary = {}
var _bark_cues: Dictionary = {}
var _current_zone_id: String = DEFAULT_ZONE_ID
var _zesa_state: int = ZesaAudioState.GRID_NORMAL
var _zesa_elapsed: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_load_data()


func _process(delta: float) -> void:
	_zesa_elapsed += delta
	if _zesa_state == ZesaAudioState.BLACKOUT_DROP and _zesa_elapsed >= 0.35:
		_set_zesa_state(ZesaAudioState.EERIE_TENSION_WINDOW)
	elif _zesa_state == ZesaAudioState.EERIE_TENSION_WINDOW and _zesa_elapsed >= ZESA_TENSION_DURATION_SEC:
		_set_zesa_state(ZesaAudioState.GENSET_STAGGERED_START)
		genset_block_ignited.emit(_current_zone_id, -10.0)
	elif _zesa_state == ZesaAudioState.GENSET_STAGGERED_START and _zesa_elapsed >= 9.0:
		_set_zesa_state(ZesaAudioState.GENSET_STEADY_STATE)


func trigger_zesa_blackout() -> void:
	_set_zesa_state(ZesaAudioState.BLACKOUT_DROP)


func restore_zesa_power() -> void:
	_set_zesa_state(ZesaAudioState.GRID_NORMAL)


func is_zesa_blackout_active() -> bool:
	return _zesa_state != ZesaAudioState.GRID_NORMAL


func sample_time_of_day_factors(hours: float) -> Dictionary:
	var is_rush: bool = (hours >= 7.0 and hours <= 9.5) or (hours >= 16.5 and hours <= 19.0)
	var is_night: bool = hours < 6.0 or hours >= 20.5
	return {
		"pedestrian_multiplier": 1.35 if is_rush else (0.35 if is_night else 1.0),
		"traffic_multiplier": 1.45 if is_rush else (0.40 if is_night else 1.0),
		"rank_multiplier": 1.60 if is_rush else (0.25 if is_night else 1.0),
		"ambience_db_offset": 2.5 if is_rush else (-6.0 if is_night else 0.0),
	}


func _set_zesa_state(next_state: int) -> void:
	if next_state == _zesa_state:
		return
	var prev: int = _zesa_state
	_zesa_state = next_state
	_zesa_elapsed = 0.0
	zesa_audio_state_changed.emit(prev, next_state)


func _load_data() -> void:
	if not FileAccess.file_exists(data_json_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_json_path))
	if parsed is Dictionary:
		var root: Dictionary = parsed as Dictionary
		_zone_configs = root.get("acoustic_zones", {}) as Dictionary
		_bark_cues = root.get("street_bark_cues", {}) as Dictionary

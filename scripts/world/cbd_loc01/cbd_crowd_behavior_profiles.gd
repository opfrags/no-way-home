# ==============================================================================
# Project: No Way Home (Harare Open-World) — Godot 4.3
# File: scripts/world/cbd_loc01/cbd_crowd_behavior_profiles.gd
# Task: LOC-01 | Sub-Agent: LOC01-A10 | Date: 2026-12-17
# Scope: Zimbabwean human movement/gesture profiles & stealth crowd-blend rules.
# ==============================================================================
class_name CbdCrowdBehaviorProfiles
extends Node3D

signal crowd_blend_state_changed(is_blended: bool, zone_id: String, detection_multiplier: float)
signal hwindi_bark_scheduled(zone_id: String, cue_id: String, cue_text: String, next_delay_sec: float)

@export var ambience_rig_path: NodePath = NodePath("../CbdAmbienceAudioRig")
@export var data_json_path: String = "res://data/zones/loc01_cbd_ambience_locomotion.json"

var _zone_profiles: Dictionary = {}
var _archetype_profiles: Dictionary = {}
var _bark_cues: Dictionary = {}
var _last_blend_active: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if FileAccess.file_exists(data_json_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_json_path))
		if parsed is Dictionary:
			var d: Dictionary = parsed as Dictionary
			_zone_profiles = d.get("acoustic_zones", {}) as Dictionary
			_archetype_profiles = d.get("npc_locomotion_profiles", {}) as Dictionary
			_bark_cues = d.get("street_bark_cues", {}) as Dictionary


func evaluate_stealth_crowd_blend(zone_id: String, nearby_npc_count: int, player_speed_mps: float, player_posture: String) -> Dictionary:
	var rig: CbdAmbienceAudioRig = get_node_or_null(ambience_rig_path) as CbdAmbienceAudioRig
	var zesa_dark: bool = rig != null and rig.is_zesa_blackout_active()
	var min_npcs: int = 3 if zesa_dark else 4
	var is_blended: bool = nearby_npc_count >= min_npcs and player_speed_mps <= 1.65 and (player_posture == "walk" or player_posture == "idle" or player_posture == "lean")
	var detect_mult: float = 0.30 if (is_blended and zesa_dark) else (0.45 if is_blended else 1.0)
	if is_blended != _last_blend_active:
		_last_blend_active = is_blended
		crowd_blend_state_changed.emit(is_blended, zone_id, detect_mult)
	return {"is_blended": is_blended, "zone_id": zone_id, "detection_multiplier": detect_mult}

# LOC-03: Mbare Acoustic & ZESA Blackout Ambience Rig
extends Node3D
class_name MbareAmbienceAudioRig

@export var config_path: String = "res://data/zones/loc03_mbare_ambience_locomotion.json"

var acoustic_zones: Dictionary = {}
var zesa_powered: bool = true

func _ready() -> void:
	_load_config()

func _load_config() -> void:
	if not FileAccess.file_exists(config_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(config_path))
	if typeof(parsed) == TYPE_DICTIONARY:
		for entry in parsed.get("acoustic_zones", []):
			acoustic_zones[entry.get("id", "")] = entry

func set_zesa_state(powered: bool) -> void:
	zesa_powered = powered

func get_effective_noise_floor_db(zone_id: String) -> float:
	if not acoustic_zones.has(zone_id):
		return 60.0
	var entry: Dictionary = acoustic_zones[zone_id]
	var base_db: float = float(entry.get("noise_floor_db", 60.0))
	if not zesa_powered:
		base_db += float(entry.get("zesa_blackout_delta_db", -5.0))
	return base_db

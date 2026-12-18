class_name HarareLocationCharacterRotator
extends Node
## Dynamically rotates 10 unique named Harare characters per district (140 total across LOC-01..LOC-14)
## whenever the player enters or revisits a location — zero robotic clones.

signal location_cast_rotated(loc_id: String, visit_index: int, active_characters: Array[Dictionary])

const DATA_PATH: String = "res://data/characters/harare_14_districts_rotating_140_characters.json"

var _roster: Dictionary = {}
var _visit_counts: Dictionary = {}
var _active_cast: Dictionary = {}


func _ready() -> void:
	add_to_group("harare_character_rotator")
	load_roster()


func load_roster(path: String = DATA_PATH) -> bool:
	if not FileAccess.file_exists(path):
		push_error("Character roster missing: " + path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	_roster = parsed as Dictionary
	return true


func on_enter_location(loc_id: String, active_slots: int = 6) -> Array[Dictionary]:
	var locations: Dictionary = _roster.get("locations", {})
	if not locations.has(loc_id):
		return []
	var loc: Dictionary = locations[loc_id] as Dictionary
	var pool: Array = loc.get("characters", [])
	if pool.is_empty():
		return []
	var visit: int = int(_visit_counts.get(loc_id, 0))
	_visit_counts[loc_id] = visit + 1
	var count: int = clampi(active_slots, 1, pool.size())
	var offset: int = (visit * 3) % pool.size()
	var selected: Array[Dictionary] = []
	for i: int in range(count):
		var c: Dictionary = (pool[(offset + i) % pool.size()] as Dictionary).duplicate(true)
		c["phase_offset_s"] = float(i) * 0.43
		selected.append(c)
	_active_cast[loc_id] = selected
	location_cast_rotated.emit(loc_id, visit + 1, selected)
	return selected

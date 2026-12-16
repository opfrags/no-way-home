extends Node
class_name SaveLoadManager
## =============================================================================
## No Way Home — SaveLoadManager (SYS-07)
## JSON save/load persistence manager writing to user://no_way_home_save.json.
## Stores active character, crew position/district, completed missions,
## wallet balance (cash + safehouse stash), and per-character inventories.
## =============================================================================

signal game_saved(path: String, timestamp_unix: int)
signal game_loaded(path: String, save_data: Dictionary)
signal save_failed(path: String, reason: String)

const SAVE_PATH := "user://no_way_home_save.json"
const SAVE_VERSION := 1

func has_save(save_path: String = SAVE_PATH) -> bool:
	return FileAccess.file_exists(save_path)

func delete_save(save_path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path)) == OK

func build_save_payload(
	active_character: String,
	crew_position: Vector3,
	district: String,
	completed_missions: PackedStringArray,
	economy: HarareEconomyManager,
	inventories: Dictionary
) -> Dictionary:
	var serialized_inventories: Dictionary = {}
	for char_id in inventories.keys():
		var inv = inventories[char_id]
		if inv != null and inv.has_method("to_save_dict"):
			serialized_inventories[str(char_id)] = inv.to_save_dict()
		elif typeof(inv) == TYPE_DICTIONARY:
			serialized_inventories[str(char_id)] = inv.duplicate(true)

	var wallet_data: Dictionary = {"currency": "USD", "cash_usd": 0, "safehouse_stash_usd": 0}
	if economy != null:
		wallet_data = economy.to_save_dict()

	return {
		"version": SAVE_VERSION,
		"game": "No Way Home",
		"city": "Harare, Zimbabwe",
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"active_character": active_character,
		"crew_position": {
			"x": crew_position.x,
			"y": crew_position.y,
			"z": crew_position.z
		},
		"district": district,
		"completed_missions": Array(completed_missions),
		"wallet": wallet_data,
		"inventory": serialized_inventories
	}

func save_from_nodes(
	active_character: String,
	crew_position: Vector3,
	district: String,
	mission_manager: MissionManager,
	economy: HarareEconomyManager,
	inventories: Dictionary,
	save_path: String = SAVE_PATH
) -> bool:
	var completed := PackedStringArray()
	if mission_manager != null:
		completed = mission_manager.completed_missions
	var payload := build_save_payload(
		active_character,
		crew_position,
		district,
		completed,
		economy,
		inventories
	)
	return save_game(payload, save_path)

func save_game(payload: Dictionary, save_path: String = SAVE_PATH) -> bool:
	var json_text := JSON.stringify(payload, "\t")
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		var err_msg := "Failed to open save file for writing: %s" % save_path
		save_failed.emit(save_path, err_msg)
		return false
	file.store_string(json_text)
	file.close()
	var ts := int(payload.get("saved_at_unix", int(Time.get_unix_time_from_system())))
	game_saved.emit(save_path, ts)
	return true

func load_game(save_path: String = SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(save_path):
		save_failed.emit(save_path, "Save file does not exist")
		return {}
	var raw := FileAccess.get_file_as_string(save_path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		save_failed.emit(save_path, "Save file JSON is invalid or corrupted")
		return {}
	game_loaded.emit(save_path, parsed)
	return parsed

func apply_loaded_data(
	data: Dictionary,
	mission_manager: MissionManager = null,
	economy: HarareEconomyManager = null,
	inventories: Dictionary = {}
) -> Dictionary:
	if data.is_empty():
		return {}

	if mission_manager != null and data.has("completed_missions"):
		mission_manager.completed_missions = PackedStringArray()
		for mid in data["completed_missions"]:
			mission_manager.completed_missions.append(str(mid))

	if economy != null and typeof(data.get("wallet")) == TYPE_DICTIONARY:
		economy.from_save_dict(data["wallet"])

	var inv_block = data.get("inventory", {})
	if typeof(inv_block) == TYPE_DICTIONARY:
		for char_id in inventories.keys():
			var inv = inventories[char_id]
			if inv != null and inv.has_method("from_save_dict") and inv_block.has(str(char_id)):
				inv.from_save_dict(inv_block[str(char_id)])

	var pos_dict = data.get("crew_position", {})
	var restored_pos := Vector3.ZERO
	if typeof(pos_dict) == TYPE_DICTIONARY:
		restored_pos = Vector3(
			float(pos_dict.get("x", 0.0)),
			float(pos_dict.get("y", 0.0)),
			float(pos_dict.get("z", 0.0))
		)

	return {
		"active_character": str(data.get("active_character", "munashe")),
		"crew_position": restored_pos,
		"district": str(data.get("district", "central_harare"))
	}

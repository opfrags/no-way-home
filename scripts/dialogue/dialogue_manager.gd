extends Node
class_name DialogueManager
## =============================================================================
## No Way Home — DialogueManager (SYS-10)
## Branching dialogue runner, Munashe/Tariro/Gary banter controller, timed
## radio/phone line queue, and Shona/English subtitle signal dispatcher.
## =============================================================================

enum SubtitleMode {
	BILINGUAL,
	ENGLISH_ONLY,
	SHONA_GLOSS_ONLY,
}

signal dialogue_started(conversation_id: String, mission_id: String)
signal subtitle_shown(speaker: String, text: String, shona_gloss: String, channel: String, duration: float)
signal subtitle_cleared()
signal choices_presented(conversation_id: String, node_id: String, choices: Array)
signal choice_selected(conversation_id: String, node_id: String, choice_index: int, next_node_id: String)
signal radio_line_started(speaker: String, text: String, channel: String)
signal banter_triggered(speakers: PackedStringArray, conversation_id: String)
signal dialogue_ended(conversation_id: String, mission_id: String)

const DEFAULT_DIALOGUE_PATH := "res://data/dialogue/act1_dialogue.json"
const MIN_LINE_DURATION := 2.4
const MAX_LINE_DURATION := 8.5
const SECONDS_PER_WORD := 0.34

@export var subtitle_mode: SubtitleMode = SubtitleMode.BILINGUAL
@export var banter_cooldown_sec: float = 12.0
@export var auto_load_default_catalog: bool = false

var speakers_catalog: Dictionary = {}
var conversations: Dictionary = {}
var dialogue_flags: Dictionary = {}
var played_banter_ids: PackedStringArray = PackedStringArray()

var _active_conversation_id: String = ""
var _active_mission_id: String = ""
var _active_nodes: Dictionary = {}
var _current_node: Dictionary = {}
var _awaiting_choice: bool = false
var _line_timer: float = 0.0
var _line_auto_advance: bool = false
var _banter_cooldown_timer: float = 0.0

var _timed_queue: Array[Dictionary] = []
var _playing_timed_line: bool = false


func _ready() -> void:
	if auto_load_default_catalog:
		load_dialogue_file(DEFAULT_DIALOGUE_PATH)


func _process(delta: float) -> void:
	if _banter_cooldown_timer > 0.0:
		_banter_cooldown_timer = maxf(0.0, _banter_cooldown_timer - delta)

	if _line_timer > 0.0:
		_line_timer -= delta
		if _line_timer <= 0.0:
			_line_timer = 0.0
			if _playing_timed_line:
				_finish_timed_line()
			elif _line_auto_advance and not _awaiting_choice:
				_advance_from_current_node()


func load_dialogue_file(json_path: String = DEFAULT_DIALOGUE_PATH) -> int:
	if not FileAccess.file_exists(json_path):
		push_warning("DialogueManager: Dialogue file not found at %s" % json_path)
		return 0
	var raw := FileAccess.get_file_as_string(json_path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DialogueManager: Failed to parse JSON at %s" % json_path)
		return 0

	var root: Dictionary = parsed
	if root.has("speakers") and typeof(root["speakers"]) == TYPE_DICTIONARY:
		for key in root["speakers"].keys():
			speakers_catalog[str(key)] = root["speakers"][key]

	var loaded_count := 0
	if root.has("conversations") and typeof(root["conversations"]) == TYPE_ARRAY:
		for entry in root["conversations"]:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var conv_id := str(entry.get("id", ""))
			if conv_id == "":
				continue
			conversations[conv_id] = entry
			loaded_count += 1
	return loaded_count


func start_conversation(conversation_id: String, start_node_id: String = "") -> bool:
	if not conversations.has(conversation_id):
		push_warning("DialogueManager: Unknown conversation_id '%s'" % conversation_id)
		return false

	if is_active():
		stop_conversation()

	var conv: Dictionary = conversations[conversation_id]
	var nodes_list: Array = conv.get("nodes", [])
	if nodes_list.is_empty():
		return false

	_active_nodes.clear()
	for node_entry in nodes_list:
		if typeof(node_entry) == TYPE_DICTIONARY and node_entry.has("id"):
			_active_nodes[str(node_entry["id"])] = node_entry

	var entry_id := start_node_id if start_node_id != "" else str(conv.get("start_node", nodes_list[0].get("id", "")))
	if not _active_nodes.has(entry_id):
		push_warning("DialogueManager: Missing start_node '%s' in '%s'" % [entry_id, conversation_id])
		return false

	_active_conversation_id = conversation_id
	_active_mission_id = str(conv.get("mission_id", ""))
	_playing_timed_line = false
	_awaiting_choice = false

	dialogue_started.emit(_active_conversation_id, _active_mission_id)

	if str(conv.get("category", "")) == "banter":
		var spk_list := PackedStringArray()
		for s in conv.get("participants", []):
			spk_list.append(str(s))
		if not played_banter_ids.has(conversation_id):
			played_banter_ids.append(conversation_id)
		_banter_cooldown_timer = banter_cooldown_sec
		banter_triggered.emit(spk_list, conversation_id)

	_enter_node(entry_id)
	return true


func start_mission_stage_dialogue(mission_id: String, stage_index: int) -> bool:
	for conv_id in conversations.keys():
		var conv: Dictionary = conversations[conv_id]
		if str(conv.get("mission_id", "")) == mission_id and int(conv.get("stage_index", -1)) == stage_index:
			if str(conv.get("category", "")) != "banter":
				return start_conversation(str(conv_id))
	return false


func trigger_banter(conversation_id: String, force: bool = false) -> bool:
	if not conversations.has(conversation_id):
		return false
	if not force:
		if is_active() or _playing_timed_line or _banter_cooldown_timer > 0.0:
			return false
	return start_conversation(conversation_id)


func play_timed_line(
	speaker: String,
	text: String,
	channel: String = "radio",
	duration: float = 0.0,
	shona_gloss: String = "",
	interrupt: bool = false
) -> void:
	var resolved_duration := duration if duration > 0.0 else _estimate_duration(text)
	var payload := {
		"speaker": speaker,
		"text": text,
		"shona_gloss": shona_gloss,
		"channel": channel,
		"duration": resolved_duration,
	}

	if interrupt:
		if is_active():
			stop_conversation()
		_timed_queue.push_front(payload)
		_start_next_timed_line()
		return

	if is_active() or _playing_timed_line:
		_timed_queue.append(payload)
	else:
		_timed_queue.append(payload)
		_start_next_timed_line()


func select_choice(choice_index: int) -> bool:
	if not is_active() or not _awaiting_choice:
		return false
	var choices: Array = _current_node.get("choices", [])
	if choice_index < 0 or choice_index >= choices.size():
		return false

	var chosen: Dictionary = choices[choice_index]
	var flag_name := str(chosen.get("set_flag", ""))
	if flag_name != "":
		dialogue_flags[flag_name] = true

	var next_id := str(chosen.get("next", ""))
	var current_id := str(_current_node.get("id", ""))
	_awaiting_choice = false
	_line_timer = 0.0

	choice_selected.emit(_active_conversation_id, current_id, choice_index, next_id)

	if next_id == "" or not _active_nodes.has(next_id):
		_finish_conversation()
	else:
		_enter_node(next_id)
	return true


func advance_line() -> void:
	if _playing_timed_line:
		_finish_timed_line()
		return
	if not is_active() or _awaiting_choice:
		return
	_advance_from_current_node()


func stop_conversation() -> void:
	var ended_id := _active_conversation_id
	var ended_mission := _active_mission_id
	_active_conversation_id = ""
	_active_mission_id = ""
	_active_nodes.clear()
	_current_node = {}
	_awaiting_choice = false
	_line_timer = 0.0
	_line_auto_advance = false
	_playing_timed_line = false
	subtitle_cleared.emit()
	if ended_id != "":
		dialogue_ended.emit(ended_id, ended_mission)


func get_conversations_for_mission(mission_id: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for conv in conversations.values():
		if typeof(conv) == TYPE_DICTIONARY and str(conv.get("mission_id", "")) == mission_id:
			results.append(conv)
	return results


func get_speaker_display_name(speaker_id: String) -> String:
	if speakers_catalog.has(speaker_id):
		var meta: Dictionary = speakers_catalog[speaker_id]
		return str(meta.get("display_name", speaker_id.capitalize()))
	return speaker_id.capitalize()


func is_active() -> bool:
	return _active_conversation_id != ""


func has_pending_choices() -> bool:
	return _awaiting_choice


func set_flag(flag_name: String, value: Variant = true) -> void:
	dialogue_flags[flag_name] = value


func has_flag(flag_name: String) -> bool:
	return bool(dialogue_flags.get(flag_name, false))


func _enter_node(node_id: String) -> void:
	if not _active_nodes.has(node_id):
		_finish_conversation()
		return

	_current_node = _active_nodes[node_id]
	var flag_name := str(_current_node.get("set_flag", ""))
	if flag_name != "":
		dialogue_flags[flag_name] = true

	var speaker_id := str(_current_node.get("speaker", "unknown"))
	var speaker_name := get_speaker_display_name(speaker_id)
	var raw_text := str(_current_node.get("text", ""))
	var raw_gloss := str(_current_node.get("shona_gloss", ""))
	var channel := str(_current_node.get("channel", "in_person"))
	var duration := float(_current_node.get("duration", 0.0))
	if duration <= 0.0:
		duration = _estimate_duration(raw_text)

	var formatted := _format_subtitle_payload(raw_text, raw_gloss)
	if channel == "radio" or channel == "phone":
		radio_line_started.emit(speaker_name, formatted["text"], channel)

	subtitle_shown.emit(speaker_name, formatted["text"], formatted["gloss"], channel, duration)

	var choices: Array = _current_node.get("choices", [])
	if not choices.is_empty():
		_awaiting_choice = true
		_line_auto_advance = false
		_line_timer = 0.0
		choices_presented.emit(_active_conversation_id, node_id, choices)
	else:
		_awaiting_choice = false
		_line_auto_advance = bool(_current_node.get("auto_advance", true))
		_line_timer = duration if _line_auto_advance else 0.0


func _advance_from_current_node() -> void:
	var next_id := str(_current_node.get("next", ""))
	if next_id == "" or not _active_nodes.has(next_id):
		_finish_conversation()
	else:
		_enter_node(next_id)


func _finish_conversation() -> void:
	var ended_id := _active_conversation_id
	var ended_mission := _active_mission_id
	_active_conversation_id = ""
	_active_mission_id = ""
	_active_nodes.clear()
	_current_node = {}
	_awaiting_choice = false
	_line_timer = 0.0
	_line_auto_advance = false
	subtitle_cleared.emit()
	if ended_id != "":
		dialogue_ended.emit(ended_id, ended_mission)
	if not _timed_queue.is_empty():
		_start_next_timed_line()


func _start_next_timed_line() -> void:
	if _timed_queue.is_empty():
		return
	var item: Dictionary = _timed_queue.pop_front()
	_playing_timed_line = true
	var speaker_name := get_speaker_display_name(str(item.get("speaker", "unknown")))
	var channel := str(item.get("channel", "radio"))
	var duration := float(item.get("duration", 3.5))
	var formatted := _format_subtitle_payload(str(item.get("text", "")), str(item.get("shona_gloss", "")))
	if channel == "radio" or channel == "phone":
		radio_line_started.emit(speaker_name, formatted["text"], channel)
	subtitle_shown.emit(speaker_name, formatted["text"], formatted["gloss"], channel, duration)
	_line_timer = duration


func _finish_timed_line() -> void:
	_playing_timed_line = false
	_line_timer = 0.0
	subtitle_cleared.emit()
	if not _timed_queue.is_empty():
		_start_next_timed_line()


func _format_subtitle_payload(text: String, shona_gloss: String) -> Dictionary:
	match subtitle_mode:
		SubtitleMode.ENGLISH_ONLY:
			return {"text": text, "gloss": ""}
		SubtitleMode.SHONA_GLOSS_ONLY:
			return {"text": shona_gloss if shona_gloss != "" else text, "gloss": ""}
		_:
			return {"text": text, "gloss": shona_gloss}


func _estimate_duration(text: String) -> float:
	var words := text.strip_edges().split(" ", false).size()
	return clampf(1.8 + float(words) * SECONDS_PER_WORD, MIN_LINE_DURATION, MAX_LINE_DURATION)

extends Node
class_name CarRadioSystem
## =============================================================================
## No Way Home — CarRadioSystem (SYS-06)
## In-vehicle Harare radio tuner bound to HarareVehicle with station switching,
## per-station track queues, and mission-reactive breaking news bulletins from
## MissionManager.mission_completed.
## =============================================================================

signal radio_power_changed(is_on: bool)
signal station_changed(station_id: String, station_name: String, frequency: String)
signal track_changed(station_id: String, artist: String, title: String)
signal breaking_news_started(mission_id: String, headline: String, body: String)
signal breaking_news_finished(mission_id: String)

const DEFAULT_STATIONS_PATH: String = "res://data/audio/harare_radio_stations.json"
const NORMAL_MUSIC_DB: float = -4.0
const DUCKED_MUSIC_DB: float = -18.0
const NEWS_BULLETIN_DB: float = -2.0
const MUTE_DB: float = -80.0

@export var stations_json_path: String = DEFAULT_STATIONS_PATH
@export var vehicle_path: NodePath
@export var mission_manager_path: NodePath
@export var auto_power_on_enter: bool = true
@export var duck_fade_speed: float = 18.0

@export_group("Audio Players")
@export var radio_music_player_path: NodePath = NodePath("RadioBuses/RadioMusicPlayer")
@export var news_bulletin_player_path: NodePath = NodePath("RadioBuses/NewsBulletinPlayer")
@export var radio_static_player_path: NodePath = NodePath("RadioBuses/RadioStaticPlayer")

var stations: Array = []
var current_station_index: int = -1
var is_powered_on: bool = false
var active_vehicle: HarareVehicle = null

var _mission_manager: MissionManager = null
var _music_player: AudioStreamPlayer = null
var _news_player: AudioStreamPlayer = null
var _static_player: AudioStreamPlayer = null

## Maps station_id -> Array[Dictionary] track queue
var _station_queues: Dictionary = {}
## Maps station_id -> current track Dictionary
var _current_tracks: Dictionary = {}
## Maps mission_id -> Dictionary bulletin entry
var _mission_bulletins: Dictionary = {}
## Pending breaking-news bulletins queued for broadcast
var _pending_bulletins: Array = []
var _active_bulletin: Dictionary = {}

var _simulated_track_timer: float = 0.0
var _simulated_bulletin_timer: float = 0.0
var _target_music_db: float = MUTE_DB

func _ready() -> void:
	_resolve_players()
	load_stations(stations_json_path)

	if not vehicle_path.is_empty():
		var veh := get_node_or_null(vehicle_path) as HarareVehicle
		if veh != null:
			bind_vehicle(veh)

	if not mission_manager_path.is_empty():
		var mm := get_node_or_null(mission_manager_path) as MissionManager
		if mm != null:
			bind_mission_manager(mm)

func _process(delta: float) -> void:
	_handle_radio_inputs()

	if _music_player != null and is_instance_valid(_music_player):
		_music_player.volume_db = move_toward(_music_player.volume_db, _target_music_db, duck_fade_speed * delta)

	if not is_powered_on:
		return

	if not _active_bulletin.is_empty():
		if _news_player == null or _news_player.stream == null:
			_simulated_bulletin_timer -= delta
			if _simulated_bulletin_timer <= 0.0:
				_finish_active_bulletin()
		return

	if not _pending_bulletins.is_empty():
		_start_next_bulletin()
		return

	if _music_player == null or _music_player.stream == null:
		_simulated_track_timer -= delta
		if _simulated_track_timer <= 0.0:
			_advance_current_station_track()

func load_stations(json_path: String = DEFAULT_STATIONS_PATH) -> int:
	stations.clear()
	_station_queues.clear()
	_current_tracks.clear()
	_mission_bulletins.clear()

	if not FileAccess.file_exists(json_path):
		return 0

	var raw := FileAccess.get_file_as_string(json_path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("stations"):
		return 0

	var loaded_stations: Array = parsed.get("stations", [])
	for entry in loaded_stations:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		stations.append(entry)
		var sid := str(entry.get("id", ""))
		_rebuild_station_queue(entry)
		var bulletins: Dictionary = entry.get("mission_bulletins", {})
		for mid in bulletins.keys():
			var b: Dictionary = bulletins[mid].duplicate(true)
			b["mission_id"] = str(mid)
			b["station_id"] = sid
			b["station_name"] = str(entry.get("name", "Capital News FM"))
			_mission_bulletins[str(mid)] = b

	if stations.size() > 0 and current_station_index < 0:
		current_station_index = 0
	return stations.size()

func bind_vehicle(vehicle: HarareVehicle) -> void:
	unbind_vehicle()
	active_vehicle = vehicle
	if active_vehicle == null:
		return
	if not active_vehicle.occupant_entered.is_connected(_on_vehicle_occupant_entered):
		active_vehicle.occupant_entered.connect(_on_vehicle_occupant_entered)
	if not active_vehicle.occupant_exited.is_connected(_on_vehicle_occupant_exited):
		active_vehicle.occupant_exited.connect(_on_vehicle_occupant_exited)

	if auto_power_on_enter and (active_vehicle.driver != null or active_vehicle.passenger != null):
		set_power(true)

func unbind_vehicle() -> void:
	if active_vehicle != null and is_instance_valid(active_vehicle):
		if active_vehicle.occupant_entered.is_connected(_on_vehicle_occupant_entered):
			active_vehicle.occupant_entered.disconnect(_on_vehicle_occupant_entered)
		if active_vehicle.occupant_exited.is_connected(_on_vehicle_occupant_exited):
			active_vehicle.occupant_exited.disconnect(_on_vehicle_occupant_exited)
	active_vehicle = null
	set_power(false)

func bind_mission_manager(manager: MissionManager) -> void:
	if _mission_manager != null and _mission_manager.mission_completed.is_connected(_on_mission_completed):
		_mission_manager.mission_completed.disconnect(_on_mission_completed)
	_mission_manager = manager
	if _mission_manager != null and not _mission_manager.mission_completed.is_connected(_on_mission_completed):
		_mission_manager.mission_completed.connect(_on_mission_completed)

func set_power(enabled: bool) -> void:
	if enabled == is_powered_on:
		return
	is_powered_on = enabled
	radio_power_changed.emit(is_powered_on)
	if is_powered_on:
		if current_station_index < 0 and stations.size() > 0:
			current_station_index = 0
		_target_music_db = NORMAL_MUSIC_DB if _active_bulletin.is_empty() else DUCKED_MUSIC_DB
		if current_station_index >= 0 and current_station_index < stations.size():
			_play_station(current_station_index, false)
		if not _pending_bulletins.is_empty() and _active_bulletin.is_empty():
			_start_next_bulletin()
	else:
		_target_music_db = MUTE_DB
		if _music_player != null and _music_player.playing:
			_music_player.stop()
		if _news_player != null and _news_player.playing:
			_news_player.stop()
		if _static_player != null and _static_player.playing:
			_static_player.stop()

func toggle_power() -> void:
	set_power(not is_powered_on)

func next_station() -> void:
	if stations.is_empty():
		return
	var next_idx := (current_station_index + 1) % stations.size()
	tune_station(next_idx)

func previous_station() -> void:
	if stations.is_empty():
		return
	var prev_idx := (current_station_index - 1 + stations.size()) % stations.size()
	tune_station(prev_idx)

func tune_station(index: int) -> void:
	if index < 0 or index >= stations.size():
		return
	current_station_index = index
	if not is_powered_on:
		set_power(true)
		return
	_play_station(current_station_index, true)

func tune_station_by_id(station_id: String) -> bool:
	for i in range(stations.size()):
		if str(stations[i].get("id", "")) == station_id:
			tune_station(i)
			return true
	return false

func skip_track() -> void:
	if not is_powered_on or current_station_index < 0 or current_station_index >= stations.size():
		return
	_advance_current_station_track()

func trigger_mission_bulletin(mission_id: String) -> bool:
	if not _mission_bulletins.has(mission_id):
		return false
	var bulletin: Dictionary = _mission_bulletins[mission_id].duplicate(true)
	_pending_bulletins.append(bulletin)
	if is_powered_on and _active_bulletin.is_empty():
		_start_next_bulletin()
	return true

func get_current_station() -> Dictionary:
	if current_station_index < 0 or current_station_index >= stations.size():
		return {}
	return stations[current_station_index]

func get_current_track() -> Dictionary:
	var station := get_current_station()
	if station.is_empty():
		return {}
	return _current_tracks.get(str(station.get("id", "")), {})

func _resolve_players() -> void:
	_music_player = get_node_or_null(radio_music_player_path) as AudioStreamPlayer
	_news_player = get_node_or_null(news_bulletin_player_path) as AudioStreamPlayer
	_static_player = get_node_or_null(radio_static_player_path) as AudioStreamPlayer

	if _music_player != null and not _music_player.finished.is_connected(_on_music_player_finished):
		_music_player.finished.connect(_on_music_player_finished)
	if _news_player != null and not _news_player.finished.is_connected(_on_news_player_finished):
		_news_player.finished.connect(_on_news_player_finished)

func _handle_radio_inputs() -> void:
	if active_vehicle == null or active_vehicle.driver == null:
		return
	if InputMap.has_action("radio_next") and Input.is_action_just_pressed("radio_next"):
		next_station()
	elif InputMap.has_action("radio_prev") and Input.is_action_just_pressed("radio_prev"):
		previous_station()
	elif InputMap.has_action("radio_toggle") and Input.is_action_just_pressed("radio_toggle"):
		toggle_power()

func _play_station(index: int, play_static_burst: bool) -> void:
	var station: Dictionary = stations[index]
	var sid := str(station.get("id", ""))
	var sname := str(station.get("name", "Harare FM"))
	var freq := str(station.get("frequency", "98.0 FM"))

	if play_static_burst and _static_player != null and _static_player.stream != null:
		_static_player.play()

	station_changed.emit(sid, sname, freq)

	if not _current_tracks.has(sid) or _current_tracks[sid].is_empty():
		_advance_station_queue(station)
	else:
		_play_track(sid, _current_tracks[sid])

func _advance_current_station_track() -> void:
	var station := get_current_station()
	if station.is_empty():
		return
	_advance_station_queue(station)

func _advance_station_queue(station: Dictionary) -> void:
	var sid := str(station.get("id", ""))
	var queue: Array = _station_queues.get(sid, [])
	if queue.is_empty():
		_rebuild_station_queue(station)
		queue = _station_queues.get(sid, [])
	if queue.is_empty():
		return
	var next_track: Dictionary = queue.pop_front()
	_station_queues[sid] = queue
	_current_tracks[sid] = next_track
	_play_track(sid, next_track)

func _rebuild_station_queue(station: Dictionary) -> void:
	var sid := str(station.get("id", ""))
	var tracks: Array = station.get("tracks", []).duplicate(true)
	if tracks.size() > 1:
		tracks.shuffle()
	_station_queues[sid] = tracks

func _play_track(station_id: String, track: Dictionary) -> void:
	var artist := str(track.get("artist", "Harare Studio"))
	var title := str(track.get("title", "Untitled"))
	var stream_path := str(track.get("stream_path", ""))
	_simulated_track_timer = maxf(10.0, float(track.get("duration_sec", 180.0)))

	if _music_player != null:
		if not stream_path.is_empty() and ResourceLoader.exists(stream_path):
			var res := load(stream_path) as AudioStream
			_music_player.stream = res
			if res != null and is_powered_on:
				_music_player.play()
		else:
			_music_player.stream = null
			if _music_player.playing:
				_music_player.stop()

	track_changed.emit(station_id, artist, title)

func _start_next_bulletin() -> void:
	if _pending_bulletins.is_empty():
		return
	_active_bulletin = _pending_bulletins.pop_front()
	_target_music_db = DUCKED_MUSIC_DB
	var mid := str(_active_bulletin.get("mission_id", ""))
	var headline := str(_active_bulletin.get("headline", "Harare Breaking News"))
	var body := str(_active_bulletin.get("body", ""))
	var stream_path := str(_active_bulletin.get("stream_path", ""))
	_simulated_bulletin_timer = maxf(4.0, float(_active_bulletin.get("duration_sec", 12.0)))

	if _news_player != null:
		_news_player.volume_db = NEWS_BULLETIN_DB
		if not stream_path.is_empty() and ResourceLoader.exists(stream_path):
			var res := load(stream_path) as AudioStream
			_news_player.stream = res
			if res != null and is_powered_on:
				_news_player.play()
		else:
			_news_player.stream = null

	breaking_news_started.emit(mid, headline, body)

func _finish_active_bulletin() -> void:
	if _active_bulletin.is_empty():
		return
	var mid := str(_active_bulletin.get("mission_id", ""))
	_active_bulletin = {}
	breaking_news_finished.emit(mid)
	if not _pending_bulletins.is_empty() and is_powered_on:
		_start_next_bulletin()
	else:
		_target_music_db = NORMAL_MUSIC_DB if is_powered_on else MUTE_DB

func _on_vehicle_occupant_entered(_actor: Node, _seat: String) -> void:
	if auto_power_on_enter:
		set_power(true)

func _on_vehicle_occupant_exited(_actor: Node, _seat: String) -> void:
	if active_vehicle == null:
		set_power(false)
		return
	if active_vehicle.driver == null and active_vehicle.passenger == null:
		set_power(false)

func _on_mission_completed(mission_id: String) -> void:
	trigger_mission_bulletin(mission_id)

func _on_music_player_finished() -> void:
	if is_powered_on:
		_advance_current_station_track()

func _on_news_player_finished() -> void:
	_finish_active_bulletin()

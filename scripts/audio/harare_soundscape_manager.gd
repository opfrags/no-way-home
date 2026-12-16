extends Node
class_name HarareSoundscapeManager
## =============================================================================
## No Way Home — HarareSoundscapeManager (SYS-06)
## Layered Harare ambient audio controller managing district soundscapes
## (CBD traffic/kombi hooters, Mbare Musika bustle, Borrowdale birds/wind,
## nighttime crickets) and ZRP siren intensity from ZRPHeatManager.
## =============================================================================

signal district_soundscape_changed(district_id: String)
signal siren_intensity_changed(intensity: float)

const MUTE_DB: float = -80.0
const MAX_AMBIENT_DB: float = -6.0
const MAX_SIREN_DB: float = -4.0

## Ambient layer mix weights per Harare district:
## [cbd_traffic, mbare_market, borrowdale_suburb, night_crickets_base]
const DISTRICT_PROFILES: Dictionary = {
	"central_harare": {
		"cbd_traffic": 1.0,
		"mbare_market": 0.12,
		"borrowdale_suburb": 0.05,
		"night_crickets": 0.25,
	},
	"mbare": {
		"cbd_traffic": 0.45,
		"mbare_market": 1.0,
		"borrowdale_suburb": 0.0,
		"night_crickets": 0.35,
	},
	"borrowdale": {
		"cbd_traffic": 0.08,
		"mbare_market": 0.0,
		"borrowdale_suburb": 1.0,
		"night_crickets": 1.0,
	},
	"ridgeway": {
		"cbd_traffic": 0.12,
		"mbare_market": 0.0,
		"borrowdale_suburb": 0.9,
		"night_crickets": 0.95,
	},
	"avondale": {
		"cbd_traffic": 0.45,
		"mbare_market": 0.1,
		"borrowdale_suburb": 0.55,
		"night_crickets": 0.65,
	},
	"westgate": {
		"cbd_traffic": 0.35,
		"mbare_market": 0.05,
		"borrowdale_suburb": 0.65,
		"night_crickets": 0.8,
	},
	"waterfalls_airport_road": {
		"cbd_traffic": 0.65,
		"mbare_market": 0.15,
		"borrowdale_suburb": 0.25,
		"night_crickets": 0.75,
	},
	"highfield": {
		"cbd_traffic": 0.4,
		"mbare_market": 0.7,
		"borrowdale_suburb": 0.05,
		"night_crickets": 0.55,
	},
}

@export var default_district_id: String = "central_harare"
@export var crossfade_speed: float = 0.85
@export var siren_fade_speed: float = 1.6
@export var day_night_cycle_path: NodePath
@export var heat_manager_path: NodePath

@export_group("Audio Players")
@export var cbd_traffic_player_path: NodePath = NodePath("AmbientBuses/CBDTrafficPlayer")
@export var mbare_market_player_path: NodePath = NodePath("AmbientBuses/MbareMarketPlayer")
@export var borrowdale_suburb_player_path: NodePath = NodePath("AmbientBuses/BorrowdaleSuburbPlayer")
@export var night_crickets_player_path: NodePath = NodePath("AmbientBuses/NightCricketsPlayer")
@export var zrp_siren_player_path: NodePath = NodePath("AmbientBuses/ZRPSirenPlayer")

var current_district_id: String = "central_harare"
var current_hour: float = 10.0
var current_heat_level: int = 0
var siren_intensity: float = 0.0

var _day_night_cycle: Node = null
var _heat_manager: ZRPHeatManager = null
var _players: Dictionary = {}
var _current_gains: Dictionary = {
	"cbd_traffic": 0.0,
	"mbare_market": 0.0,
	"borrowdale_suburb": 0.0,
	"night_crickets": 0.0,
	"zrp_sirens": 0.0,
}

func _ready() -> void:
	current_district_id = default_district_id
	_resolve_players()
	if not day_night_cycle_path.is_empty():
		var cycle_node := get_node_or_null(day_night_cycle_path)
		if cycle_node != null:
			bind_day_night_cycle(cycle_node)
	if not heat_manager_path.is_empty():
		var heat_node := get_node_or_null(heat_manager_path) as ZRPHeatManager
		if heat_node != null:
			bind_heat_manager(heat_node)
	_apply_all_gains()

func _process(delta: float) -> void:
	_poll_day_night_cycle()
	var targets := _compute_target_gains()

	for channel in ["cbd_traffic", "mbare_market", "borrowdale_suburb", "night_crickets"]:
		var prev_gain: float = float(_current_gains.get(channel, 0.0))
		var target_gain: float = float(targets.get(channel, 0.0))
		_current_gains[channel] = move_toward(prev_gain, target_gain, crossfade_speed * delta)

	var prev_siren: float = float(_current_gains.get("zrp_sirens", 0.0))
	var target_siren: float = float(targets.get("zrp_sirens", 0.0))
	var next_siren := move_toward(prev_siren, target_siren, siren_fade_speed * delta)
	_current_gains["zrp_sirens"] = next_siren

	if not is_equal_approx(next_siren, siren_intensity):
		siren_intensity = next_siren
		siren_intensity_changed.emit(siren_intensity)

	_apply_all_gains()

func bind_day_night_cycle(cycle_node: Node) -> void:
	_day_night_cycle = cycle_node
	if _day_night_cycle == null:
		return
	if _day_night_cycle.has_signal("time_of_day_changed"):
		var cb := Callable(self, "_on_time_of_day_changed")
		if not _day_night_cycle.is_connected("time_of_day_changed", cb):
			_day_night_cycle.connect("time_of_day_changed", cb)
	_poll_day_night_cycle()

func bind_heat_manager(manager: ZRPHeatManager) -> void:
	if _heat_manager != null and _heat_manager.heat_level_changed.is_connected(_on_heat_level_changed):
		_heat_manager.heat_level_changed.disconnect(_on_heat_level_changed)
	_heat_manager = manager
	if _heat_manager == null:
		current_heat_level = 0
		return
	current_heat_level = clampi(_heat_manager.heat_level, 0, 5)
	if not _heat_manager.heat_level_changed.is_connected(_on_heat_level_changed):
		_heat_manager.heat_level_changed.connect(_on_heat_level_changed)

func set_district(district_id: String) -> void:
	var normalized := district_id.strip_edges().to_lower()
	if normalized.is_empty():
		normalized = default_district_id
	if normalized != current_district_id:
		current_district_id = normalized
		district_soundscape_changed.emit(current_district_id)

func set_time_of_day(hour: float) -> void:
	current_hour = fposmod(hour, 24.0)

func set_heat_level(level: int) -> void:
	current_heat_level = clampi(level, 0, 5)

func get_channel_gain(channel: String) -> float:
	return float(_current_gains.get(channel, 0.0))

func _resolve_players() -> void:
	_players = {
		"cbd_traffic": get_node_or_null(cbd_traffic_player_path) as AudioStreamPlayer,
		"mbare_market": get_node_or_null(mbare_market_player_path) as AudioStreamPlayer,
		"borrowdale_suburb": get_node_or_null(borrowdale_suburb_player_path) as AudioStreamPlayer,
		"night_crickets": get_node_or_null(night_crickets_player_path) as AudioStreamPlayer,
		"zrp_sirens": get_node_or_null(zrp_siren_player_path) as AudioStreamPlayer,
	}

func _poll_day_night_cycle() -> void:
	if _day_night_cycle == null or not is_instance_valid(_day_night_cycle):
		return
	if _day_night_cycle.has_method("get_time_of_day"):
		set_time_of_day(float(_day_night_cycle.call("get_time_of_day")))
	elif _day_night_cycle.has_method("get_hour"):
		set_time_of_day(float(_day_night_cycle.call("get_hour")))
	else:
		var tod = _day_night_cycle.get("time_of_day")
		if typeof(tod) in [TYPE_FLOAT, TYPE_INT]:
			set_time_of_day(float(tod))
			return
		var hr = _day_night_cycle.get("current_hour")
		if typeof(hr) in [TYPE_FLOAT, TYPE_INT]:
			set_time_of_day(float(hr))

func _compute_target_gains() -> Dictionary:
	var profile: Dictionary = DISTRICT_PROFILES.get(
		current_district_id,
		DISTRICT_PROFILES["central_harare"]
	)
	var night_factor := _compute_night_factor(current_hour)
	var day_factor := 1.0 - night_factor

	# CBD traffic dips late at night but stays audible; Mbare bustle peaks in daylight.
	var cbd_time_scale := lerpf(0.32, 1.0, day_factor)
	var mbare_time_scale := lerpf(0.18, 1.0, day_factor)
	# Borrowdale birds peak at dawn/day; soft wind lingers at night.
	var suburb_time_scale := lerpf(0.28, 1.0, day_factor)
	# Crickets rise smoothly after dusk and fade after dawn.
	var cricket_gain := float(profile.get("night_crickets", 0.4)) * night_factor

	# ZRP siren intensity scales cleanly with 0-5 star heat level.
	var siren_target := 0.0
	if current_heat_level > 0:
		siren_target = clampf(0.22 + (float(current_heat_level - 1) * 0.195), 0.0, 1.0)

	return {
		"cbd_traffic": float(profile.get("cbd_traffic", 0.5)) * cbd_time_scale,
		"mbare_market": float(profile.get("mbare_market", 0.0)) * mbare_time_scale,
		"borrowdale_suburb": float(profile.get("borrowdale_suburb", 0.0)) * suburb_time_scale,
		"night_crickets": cricket_gain,
		"zrp_sirens": siren_target,
	}

func _compute_night_factor(hour: float) -> float:
	# Full night: 20:00 -> 05:00 (1.0). Dawn fade: 05:00 -> 07:00. Dusk fade: 18:00 -> 20:00.
	if hour >= 20.0 or hour < 5.0:
		return 1.0
	if hour >= 5.0 and hour < 7.0:
		return clampf(1.0 - ((hour - 5.0) / 2.0), 0.0, 1.0)
	if hour >= 18.0 and hour < 20.0:
		return clampf((hour - 18.0) / 2.0, 0.0, 1.0)
	return 0.0

func _apply_all_gains() -> void:
	for channel in _players.keys():
		var player: AudioStreamPlayer = _players[channel]
		if player == null or not is_instance_valid(player):
			continue
		var gain: float = clampf(float(_current_gains.get(channel, 0.0)), 0.0, 1.0)
		var max_db := MAX_SIREN_DB if channel == "zrp_sirens" else MAX_AMBIENT_DB
		if gain <= 0.005:
			player.volume_db = MUTE_DB
			if player.playing:
				player.stop()
		else:
			player.volume_db = clampf(linear_to_db(gain) + max_db, MUTE_DB, max_db)
			if channel == "zrp_sirens":
				player.pitch_scale = lerpf(0.95, 1.12, gain)
			if player.stream != null and not player.playing:
				player.play()

func _on_time_of_day_changed(hour: float) -> void:
	set_time_of_day(hour)

func _on_heat_level_changed(new_level: int) -> void:
	set_heat_level(new_level)

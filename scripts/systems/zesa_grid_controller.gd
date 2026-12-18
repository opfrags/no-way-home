class_name ZesaGridController
extends Node
## =============================================================================
## No Way Home — SYS-02: ZESA Load-Shedding & Diesel Sabotage Controller
## -----------------------------------------------------------------------------
## Dynamic Harare power cuts for the V5 CBD (and any district that registers):
##
##   - Each district runs a daily ZESA load-shedding schedule of windows
##     ([start_hour, end_hour] in 24h Harare time). When a window opens the grid
##     feeder drops and the district's standby generator tries to take over.
##   - Generator switchover blind spot: EXACTLY 12.0 s during which the site has
##     no power at all — CCTV, alarms, electronic locks and lights are dead.
##     This is the only window in which electronic security is blind.
##   - If the generator's diesel was contaminated (sabotage), the switchover
##     fails at the end of the 12 s blind spot and the district stays dark for
##     an EXTENDED 90.0 s blackout before utility bypass restores power.
##   - Sabotage API for missions: trigger_zesa_blackout(), sabotage_diesel(),
##     refuel_genset(), sabotage_feeder().
##
## Power consumers subscribe by group:
##   - group "harare_streetlights": any node with set_grid_powered(enabled: bool)
##   - any node with set_district_power(district_id: String, powered: bool)
##     (e.g. HarareDayNightCycle)
## =============================================================================

signal district_power_changed(district_id: String, powered: bool, source: String)
signal blackout_started(district_id: String, duration_s: float, reason: String)
signal blackout_ended(district_id: String, reason: String)
signal switchover_started(district_id: String, genset_id: String, blind_spot_s: float)
signal generator_online(district_id: String, genset_id: String)
signal generator_failed(district_id: String, genset_id: String, reason: String)
signal blind_spot_changed(district_id: String, active: bool)
signal sabotage_triggered(district_id: String, kind: String)

## Seconds between grid loss and generator pickup where nothing is powered.
const GENERATOR_SWITCHOVER_BLIND_SPOT_S: float = 12.0
## Total blackout length when the generator fails because of contaminated diesel.
const EXTENDED_BLACKOUT_S: float = 90.0

const POWER_NONE: String = "none"
const POWER_GRID: String = "grid"
const POWER_GENERATOR: String = "generator"
const POWER_BYPASS: String = "bypass"

## Real seconds per in-game hour (default 1 s = 1 min of game time).
@export var seconds_per_game_hour: float = 60.0
@export var auto_tick: bool = true
@export var start_time_hours: float = 8.0
## Demo/debug keys: Z trips the feeder for every registered district (45 s),
## X sabotages feeder + diesel (12 s blind spot then 90 s extended blackout).
@export var debug_keys: bool = false
@export var debug_district: String = "cbd_core"

var time_hours: float = 8.0
var _districts: Dictionary = {}   # district_id -> state Dictionary
var _gensets: Dictionary = {}     # genset_id -> {district_id, capacity_kva, diesel_contaminated}


func _ready() -> void:
	add_to_group("zesa_grid_controller")
	time_hours = fposmod(start_time_hours, 24.0)


func _process(delta: float) -> void:
	if auto_tick:
		advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not debug_keys:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_Z and _districts.has(debug_district):
		trigger_zesa_blackout(debug_district, 45.0, "debug_key")
	elif key.physical_keycode == KEY_X and _districts.has(debug_district):
		sabotage_feeder(debug_district, 45.0)


# -----------------------------------------------------------------------------
# Setup
# -----------------------------------------------------------------------------

## Registers a district. schedule = [[start_hour, end_hour], ...] (24h clock).
## genset = {"id": "cbd_genset_1", "capacity_kva": 600.0, "diesel_contaminated": false} or {} for none.
func register_district(district_id: String, schedule: Array = [], genset: Dictionary = {}) -> void:
	var state: Dictionary = {
		"schedule": [],
		"window_active": false,
		"window_end_h": 0.0,
		"power_source": POWER_GRID,
		"blind_spot_active": false,
		"blind_spot_remaining": 0.0,
		"switchover_pending": false,
		"genset_id": "",
		"extended_blackout": false,
		"extended_remaining": 0.0,
		"blackout_reason": "",
		"blackout_duration": 0.0,
		"blackout_elapsed": 0.0,
		"manual_blackout_remaining": 0.0,
	}
	for w: Variant in schedule:
		if w is Array and (w as Array).size() >= 2:
			(state["schedule"] as Array).append([float(w[0]), float(w[1])])
	if not genset.is_empty():
		var gid: String = str(genset.get("id", district_id + "_genset"))
		state["genset_id"] = gid
		_gensets[gid] = {
			"district_id": district_id,
			"capacity_kva": float(genset.get("capacity_kva", 500.0)),
			"diesel_contaminated": bool(genset.get("diesel_contaminated", false)),
		}
	_districts[district_id] = state


func has_district(district_id: String) -> bool:
	return _districts.has(district_id)


func get_registered_districts() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for district_id: String in _districts.keys():
		out.append(district_id)
	return out


## SYS-03 Tier 4 hook: trips the feeder for every registered district at once.
func trigger_citywide_blackout(duration_s: float = 120.0, reason: String = "citywide") -> void:
	for district_id: String in _districts.keys():
		trigger_zesa_blackout(district_id, duration_s, reason)


# -----------------------------------------------------------------------------
# Clock
# -----------------------------------------------------------------------------

## Advances the in-game clock and all timers by delta REAL seconds.
func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	var game_hours: float = delta / maxf(seconds_per_game_hour, 0.001)
	var prev_h: float = time_hours
	time_hours = fposmod(time_hours + game_hours, 24.0)
	for district_id: String in _districts.keys():
		_step_district(district_id, delta, prev_h, game_hours)


func set_time_hours(hours: float) -> void:
	time_hours = fposmod(hours, 24.0)


# -----------------------------------------------------------------------------
# Queries
# -----------------------------------------------------------------------------

func is_powered(district_id: String) -> bool:
	if not _districts.has(district_id):
		return true
	return str((_districts[district_id] as Dictionary)["power_source"]) != POWER_NONE


func is_blind_spot_active(district_id: String) -> bool:
	if not _districts.has(district_id):
		return false
	return bool((_districts[district_id] as Dictionary)["blind_spot_active"])


func get_power_source(district_id: String) -> String:
	if not _districts.has(district_id):
		return POWER_GRID
	return str((_districts[district_id] as Dictionary)["power_source"])


func get_blackout_remaining(district_id: String) -> float:
	if not _districts.has(district_id):
		return 0.0
	var st: Dictionary = _districts[district_id]
	if bool(st["extended_blackout"]):
		return float(st["extended_remaining"])
	return float(st["manual_blackout_remaining"])


func get_blind_spot_remaining(district_id: String) -> float:
	if not _districts.has(district_id):
		return 0.0
	return float((_districts[district_id] as Dictionary)["blind_spot_remaining"])


func get_genset_id(district_id: String) -> String:
	if not _districts.has(district_id):
		return ""
	return str((_districts[district_id] as Dictionary)["genset_id"])


func is_diesel_contaminated(genset_id: String) -> bool:
	return not _gensets.is_empty() and _gensets.has(genset_id) and bool((_gensets[genset_id] as Dictionary)["diesel_contaminated"])


## True when electronic security (CCTV, alarms, electronic locks) is dead:
## the feeder is down and either the 12 s switchover blind spot is running or
## there is no power at all.
func is_electronic_security_blind(district_id: String) -> bool:
	if not _districts.has(district_id):
		return false
	var st: Dictionary = _districts[district_id]
	return str(st["power_source"]) == POWER_NONE


func get_state_snapshot(district_id: String) -> Dictionary:
	if not _districts.has(district_id):
		return {}
	var st: Dictionary = _districts[district_id]
	var out: Dictionary = st.duplicate(true)
	out["district_id"] = district_id
	out["time_hours"] = time_hours
	out["powered"] = is_powered(district_id)
	out["diesel_contaminated"] = is_diesel_contaminated(str(st["genset_id"]))
	return out


# -----------------------------------------------------------------------------
# Sabotage / mission API
# -----------------------------------------------------------------------------

## Trips the district feeder immediately for duration_s REAL seconds.
## The generator (if any) still needs its 12 s blind-spot switchover.
func trigger_zesa_blackout(district_id: String, duration_s: float = 60.0, reason: String = "manual") -> void:
	if not _districts.has(district_id):
		return
	var st: Dictionary = _districts[district_id]
	st["manual_blackout_remaining"] = maxf(duration_s, 0.0)
	_begin_blackout(district_id, duration_s, reason)


## Marks a generator's diesel as contaminated (or clean again). Takes effect on
## the next switchover attempt.
func sabotage_diesel(genset_id: String, contaminated: bool = true) -> void:
	if not _gensets.has(genset_id):
		return
	(_gensets[genset_id] as Dictionary)["diesel_contaminated"] = contaminated
	var district_id: String = str((_gensets[genset_id] as Dictionary)["district_id"])
	sabotage_triggered.emit(district_id, "diesel" if contaminated else "refuel")


func refuel_genset(genset_id: String) -> void:
	sabotage_diesel(genset_id, false)


## Cuts the feeder and destroys the backup by contaminating the generator's
## diesel in one mission call. Produces a 12 s blind spot followed by the
## 90 s extended blackout.
func sabotage_feeder(district_id: String, duration_s: float = 45.0) -> void:
	if not _districts.has(district_id):
		return
	var st: Dictionary = _districts[district_id]
	var gid: String = str(st["genset_id"])
	if gid != "":
		sabotage_diesel(gid, true)
	trigger_zesa_blackout(district_id, duration_s, "sabotage")


# -----------------------------------------------------------------------------
# Internal state machine
# -----------------------------------------------------------------------------

func _step_district(district_id: String, delta: float, prev_h: float, game_hours: float) -> void:
	var st: Dictionary = _districts[district_id]
	var genset_id: String = str(st["genset_id"])

	# --- Timers for an active blackout -------------------------------------
	if str(st["power_source"]) == POWER_NONE:
		st["blackout_elapsed"] = float(st["blackout_elapsed"]) + delta
		if float(st["manual_blackout_remaining"]) > 0.0:
			st["manual_blackout_remaining"] = maxf(float(st["manual_blackout_remaining"]) - delta, 0.0)

		# 12 s generator switchover blind spot
		if bool(st["switchover_pending"]):
			st["blind_spot_remaining"] = maxf(float(st["blind_spot_remaining"]) - delta, 0.0)
			if float(st["blind_spot_remaining"]) <= 0.0:
				_finish_switchover(district_id)

		# 90 s extended blackout after a failed genset / utility bypass
		if bool(st["extended_blackout"]):
			st["extended_remaining"] = maxf(float(st["extended_remaining"]) - delta, 0.0)
			if float(st["extended_remaining"]) <= 0.0:
				_end_blackout(district_id, "extended_blackout_end", POWER_BYPASS)

		# Manual/sabotage blackout with no backup at all
		if not bool(st["switchover_pending"]) and not bool(st["extended_blackout"]) \
				and float(st["manual_blackout_remaining"]) <= 0.0 and str(st["power_source"]) == POWER_NONE:
			_end_blackout(district_id, "duration_elapsed", POWER_GRID)
	else:
		if float(st["manual_blackout_remaining"]) > 0.0:
			st["manual_blackout_remaining"] = maxf(float(st["manual_blackout_remaining"]) - delta, 0.0)
		st["blackout_elapsed"] = 0.0

	# --- Daily schedule windows ---------------------------------------------
	var in_window: bool = _is_in_schedule_window(st, time_hours)
	if in_window and not bool(st["window_active"]):
		st["window_active"] = true
		st["window_end_h"] = _current_window_end_h(st, time_hours)
		_begin_blackout(district_id, _hours_until(time_hours, float(st["window_end_h"])) * seconds_per_game_hour, "load_shedding")
	elif not in_window and bool(st["window_active"]):
		st["window_active"] = false
		if str(st["power_source"]) != POWER_GRID:
			_end_blackout(district_id, "load_shedding_end", POWER_GRID)
	elif bool(st["window_active"]) and str(st["power_source"]) != POWER_NONE:
		# Scheduled window still open: the grid feeder is still shed, so a
		# generator that was running keeps running. Nothing to do.
		pass


func _begin_blackout(district_id: String, duration_s: float, reason: String) -> void:
	var st: Dictionary = _districts[district_id]
	if str(st["power_source"]) == POWER_NONE and (bool(st["switchover_pending"]) or bool(st["extended_blackout"])):
		# Already dark and counting down (switchover or extended blackout in
		# progress): a scheduled window or second trip must not restart the
		# 12 s blind spot / re-arm the 90 s countdown. Just refresh bookkeeping.
		st["blackout_duration"] = maxf(float(st["blackout_duration"]), duration_s)
		st["manual_blackout_remaining"] = maxf(float(st["manual_blackout_remaining"]), minf(duration_s, float(st["manual_blackout_remaining"]) + duration_s))
		return
	_set_power(district_id, false, POWER_NONE)
	st["manual_blackout_remaining"] = maxf(float(st["manual_blackout_remaining"]), duration_s)
	st["blackout_reason"] = reason
	st["blackout_duration"] = duration_s
	st["blackout_elapsed"] = 0.0
	st["extended_blackout"] = false
	st["extended_remaining"] = 0.0
	blackout_started.emit(district_id, duration_s, reason)

	var genset_id: String = str(st["genset_id"])
	if genset_id != "" and _gensets.has(genset_id):
		st["switchover_pending"] = true
		st["blind_spot_active"] = true
		st["blind_spot_remaining"] = GENERATOR_SWITCHOVER_BLIND_SPOT_S
		blind_spot_changed.emit(district_id, true)
		switchover_started.emit(district_id, genset_id, GENERATOR_SWITCHOVER_BLIND_SPOT_S)
	else:
		# No backup: dark for the duration, then utility restores.
		st["switchover_pending"] = false
		st["blind_spot_active"] = true
		blind_spot_changed.emit(district_id, true)


func _finish_switchover(district_id: String) -> void:
	var st: Dictionary = _districts[district_id]
	var genset_id: String = str(st["genset_id"])
	st["switchover_pending"] = false
	if _gensets.has(genset_id) and not bool((_gensets[genset_id] as Dictionary)["diesel_contaminated"]):
		# Generator takes the load. Electronic security is blind only while
		# the change-over relay is open (the next few seconds of spin-up are
		# modelled as instant here).
		st["blind_spot_active"] = false
		blind_spot_changed.emit(district_id, false)
		st["extended_blackout"] = false
		_set_power(district_id, true, POWER_GENERATOR)
		generator_online.emit(district_id, genset_id)
	else:
		# Contaminated diesel: genesis fails -> extended 90 s blackout.
		generator_failed.emit(district_id, genset_id, "contaminated_diesel")
		st["extended_blackout"] = true
		st["extended_remaining"] = EXTENDED_BLACKOUT_S
		st["blackout_reason"] = "diesel_contaminated"


func _end_blackout(district_id: String, reason: String, source: String) -> void:
	var st: Dictionary = _districts[district_id]
	if bool(st["switchover_pending"]):
		st["switchover_pending"] = false
	st["extended_blackout"] = false
	st["extended_remaining"] = 0.0
	st["manual_blackout_remaining"] = 0.0
	if bool(st["blind_spot_active"]):
		st["blind_spot_active"] = false
		blind_spot_changed.emit(district_id, false)
	_set_power(district_id, true, source)
	blackout_ended.emit(district_id, reason)


func _set_power(district_id: String, powered: bool, source: String) -> void:
	var st: Dictionary = _districts[district_id]
	if str(st["power_source"]) == source:
		return
	st["power_source"] = source
	district_power_changed.emit(district_id, powered, source)
	_apply_power_to_consumers(district_id, powered)


func _apply_power_to_consumers(district_id: String, powered: bool) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group("harare_streetlights"):
		if node.has_method("set_grid_powered"):
			node.call("set_grid_powered", powered)
	for node: Node in tree.get_nodes_in_group("harare_day_night_cycle"):
		if node.has_method("set_district_power"):
			node.call("set_district_power", district_id, powered)
	for node: Node in tree.get_nodes_in_group("zesa_power_consumer"):
		if node.has_method("set_district_power"):
			node.call("set_district_power", district_id, powered)
	# Bridge to the live V13 LOC-01 ZesaCbdGridController (visual/lighting layer).
	for node: Node in tree.get_nodes_in_group("zesa_grid_controllers"):
		if node == self:
			continue
		if powered:
			if node.has_method("restore_zesa_grid"):
				node.call("restore_zesa_grid")
		elif node.has_method("trigger_zesa_load_shed"):
			node.call("trigger_zesa_load_shed", 0.0)


# -----------------------------------------------------------------------------
# Schedule helpers
# -----------------------------------------------------------------------------

func _is_in_schedule_window(st: Dictionary, h: float) -> bool:
	for w: Variant in (st["schedule"] as Array):
		var s: float = float((w as Array)[0])
		var e: float = float((w as Array)[1])
		if s <= e:
			if h >= s and h < e:
				return true
		else:
			# Window wraps midnight, e.g. [22.0, 2.0]
			if h >= s or h < e:
				return true
	return false


func _current_window_end_h(st: Dictionary, h: float) -> float:
	for w: Variant in (st["schedule"] as Array):
		var s: float = float((w as Array)[0])
		var e: float = float((w as Array)[1])
		if s <= e:
			if h >= s and h < e:
				return e
		else:
			if h >= s or h < e:
				return e
	return h


func _hours_until(from_h: float, to_h: float) -> float:
	return fposmod(to_h - from_h, 24.0)

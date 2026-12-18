class_name Wpn05BenchTechController
extends Node3D

## WPN-05: Tendai's Bench-Tech & Non-Lethal Toolkit Controller
## Strict-typed Godot 4.3 Forward+ controller for tool wheel selection,
## battery/charge states, RFID/induction clone timers, capacitor taser cooldown,
## hood-mounted EMP coil pulse radius, and M12/LOC-08 90s diesel sabotage hook.

enum ToolId {
	MICRO_SOLDERING_IRON = 0,
	TITANIUM_SPUDGER = 1,
	CAPACITOR_TASER = 2,
	RFID_SKIMMER = 3,
	INDUCTION_CLONER = 4,
	HOOD_EMP_COIL = 5,
	DIESEL_SABOTAGE_KIT = 6,
}

enum ChargeState {
	DEPLETED = 0,
	LOW = 1,
	READY = 2,
	CHARGING = 3,
	COOLDOWN = 4,
}

const DATA_PATH: String = "res://data/weapons/wpn05_bench_tech.json"
const TOOL_COUNT: int = 7
const LOW_BATTERY_THRESHOLD_PCT: float = 20.0
const M12_TARGET_SOCKET: String = "Socket_M12_GeneratorFuelValve"
const M12_REQUIRED_STATE: String = "GENSET_60KVA_ONLINE"
const M12_RESULT_STATE: String = "SABOTAGED_POWER_CUT_90S"
const M12_BLACKOUT_DURATION_S: float = 90.0

signal tool_selected(tool_id: int, tool_key: String)
signal battery_changed(tool_id: int, battery_pct: float, charge_state: int)
signal rfid_clone_started(target_badge_id: String, duration_s: float)
signal rfid_clone_progress(target_badge_id: String, progress_01: float)
signal rfid_clone_completed(target_badge_id: String)
signal rfid_clone_cancelled(target_badge_id: String)
signal induction_clone_completed(transponder_id: String, frequency_khz: int)
signal taser_discharged(target_id: String, stun_duration_s: float)
signal taser_cooldown_finished()
signal emp_coil_deployed(mount_position: Vector3, target_label: String)
signal emp_pulse_detonated(origin: Vector3, radius_m: float, affected_ids: Array[String])
signal diesel_sabotage_started(socket_id: String, duration_s: float)
signal diesel_sabotage_completed(socket_id: String, next_state: String, blackout_duration_s: float)
signal generator_blackout_tick(remaining_s: float)
signal generator_blackout_ended(socket_id: String)

@export var auto_load_json: bool = true
@export var data_json_path: String = DATA_PATH

var _active_tool: ToolId = ToolId.MICRO_SOLDERING_IRON
var _tool_specs: Dictionary = {}
var _battery_pct: Dictionary = {}
var _cooldown_remaining_s: Dictionary = {}
var _is_charging: Dictionary = {}

# RFID Skimmer clone timer state
var _rfid_cloning: bool = false
var _rfid_target_badge: String = ""
var _rfid_elapsed_s: float = 0.0
var _rfid_duration_s: float = 3.2
var _cloned_badges: Array[String] = []

# Induction Cloner transponder timer state
var _induction_cloning: bool = false
var _induction_target_id: String = ""
var _induction_freq_khz: int = 125
var _induction_elapsed_s: float = 0.0
var _induction_duration_s: float = 4.0
var _cloned_transponders: Array[String] = []

# Hood-Mounted EMP Coil state
var _emp_deployed: bool = false
var _emp_mount_position: Vector3 = Vector3.ZERO
var _emp_mount_label: String = ""

# Diesel Sabotage Kit (M12 / LOC-08 90s generator blackout) state
var _sabotage_in_progress: bool = false
var _sabotage_socket_id: String = ""
var _sabotage_elapsed_s: float = 0.0
var _sabotage_duration_s: float = 4.5
var _blackout_active: bool = false
var _blackout_remaining_s: float = 0.0


func _init() -> void:
	_init_default_specs()


func _ready() -> void:
	if auto_load_json:
		load_toolkit_data(data_json_path)


func _physics_process(delta: float) -> void:
	step_simulation(delta)


func _init_default_specs() -> void:
	_tool_specs = {
		ToolId.MICRO_SOLDERING_IRON: {
			"id": "micro_soldering_iron",
			"display_name": "Micro-Soldering Iron (USB-C)",
			"uses_battery": true,
			"usb_c_rechargeable": true,
			"max_battery_pct": 100.0,
			"drain_per_use_pct": 8.0,
			"recharge_rate_pct_per_s": 14.0,
			"cooldown_s": 1.2,
			"range_m": 0.6,
		},
		ToolId.TITANIUM_SPUDGER: {
			"id": "titanium_spudger",
			"display_name": "Titanium Spudger",
			"uses_battery": false,
			"usb_c_rechargeable": false,
			"max_battery_pct": 100.0,
			"drain_per_use_pct": 0.0,
			"recharge_rate_pct_per_s": 0.0,
			"cooldown_s": 0.4,
			"range_m": 0.8,
		},
		ToolId.CAPACITOR_TASER: {
			"id": "capacitor_taser",
			"display_name": "Improvised Capacitor Taser",
			"uses_battery": true,
			"usb_c_rechargeable": true,
			"max_battery_pct": 100.0,
			"drain_per_use_pct": 25.0,
			"recharge_rate_pct_per_s": 10.0,
			"cooldown_s": 4.5,
			"stun_duration_s": 6.0,
			"range_m": 1.6,
		},
		ToolId.RFID_SKIMMER: {
			"id": "rfid_skimmer",
			"display_name": "RFID Skimmer",
			"uses_battery": true,
			"usb_c_rechargeable": true,
			"max_battery_pct": 100.0,
			"drain_per_use_pct": 12.0,
			"recharge_rate_pct_per_s": 12.0,
			"cooldown_s": 1.5,
			"clone_duration_s": 3.2,
			"range_m": 1.2,
		},
		ToolId.INDUCTION_CLONER: {
			"id": "induction_cloner",
			"display_name": "Induction Cloner",
			"uses_battery": true,
			"usb_c_rechargeable": true,
			"max_battery_pct": 100.0,
			"drain_per_use_pct": 16.0,
			"recharge_rate_pct_per_s": 11.0,
			"cooldown_s": 2.0,
			"clone_duration_s": 4.0,
			"range_m": 0.9,
		},
		ToolId.HOOD_EMP_COIL: {
			"id": "hood_emp_coil",
			"display_name": "Hood-Mounted EMP Coil",
			"uses_battery": true,
			"usb_c_rechargeable": true,
			"max_battery_pct": 100.0,
			"drain_per_use_pct": 50.0,
			"recharge_rate_pct_per_s": 6.0,
			"cooldown_s": 12.0,
			"emp_pulse_radius_m": 6.5,
			"disable_duration_s": 18.0,
			"range_m": 1.5,
		},
		ToolId.DIESEL_SABOTAGE_KIT: {
			"id": "diesel_sabotage_kit",
			"display_name": "Diesel Sabotage Kit",
			"uses_battery": false,
			"usb_c_rechargeable": false,
			"max_battery_pct": 100.0,
			"drain_per_use_pct": 0.0,
			"recharge_rate_pct_per_s": 0.0,
			"cooldown_s": 2.0,
			"inject_duration_s": 4.5,
			"blackout_duration_s": M12_BLACKOUT_DURATION_S,
			"range_m": 1.4,
		},
	}
	for idx: int in range(TOOL_COUNT):
		var tid: ToolId = idx as ToolId
		_battery_pct[tid] = 100.0
		_cooldown_remaining_s[tid] = 0.0
		_is_charging[tid] = false


func load_toolkit_data(json_path: String = DATA_PATH) -> bool:
	if not FileAccess.file_exists(json_path):
		return false
	var raw: String = FileAccess.get_file_as_string(json_path)
	if raw.is_empty():
		return false
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var root_dict: Dictionary = parsed as Dictionary
	var tools_variant: Variant = root_dict.get("tools", [])
	if typeof(tools_variant) != TYPE_ARRAY:
		return false
	var tools_arr: Array = tools_variant as Array
	for item_var: Variant in tools_arr:
		if typeof(item_var) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = item_var as Dictionary
		var wheel_idx: int = int(entry.get("wheel_index", -1))
		if wheel_idx >= 0 and wheel_idx < TOOL_COUNT:
			var tid: ToolId = wheel_idx as ToolId
			_tool_specs[tid] = entry.duplicate(true)
			_battery_pct[tid] = float(entry.get("max_battery_pct", 100.0))
			_cooldown_remaining_s[tid] = 0.0
			_is_charging[tid] = false
	return true


# ---------------------------------------------------------------------------
# Tool Wheel Selection
# ---------------------------------------------------------------------------

func select_tool(tool_id: ToolId) -> bool:
	var idx: int = int(tool_id)
	if idx < 0 or idx >= TOOL_COUNT:
		return false
	if _active_tool == tool_id:
		return true
	if _rfid_cloning and tool_id != ToolId.RFID_SKIMMER:
		cancel_rfid_clone()
	_active_tool = tool_id
	var spec: Dictionary = get_tool_spec(tool_id)
	tool_selected.emit(idx, str(spec.get("id", "")))
	return true


func cycle_tool(step: int) -> ToolId:
	var next_idx: int = posmod(int(_active_tool) + step, TOOL_COUNT)
	var next_tool: ToolId = next_idx as ToolId
	select_tool(next_tool)
	return _active_tool


func get_active_tool_id() -> ToolId:
	return _active_tool


func get_tool_spec(tool_id: ToolId) -> Dictionary:
	if _tool_specs.has(tool_id):
		return (_tool_specs[tool_id] as Dictionary).duplicate(true)
	return {}


# ---------------------------------------------------------------------------
# Battery & Charge State Management
# ---------------------------------------------------------------------------

func get_battery_pct(tool_id: ToolId) -> float:
	return float(_battery_pct.get(tool_id, 0.0))


func get_cooldown_remaining_s(tool_id: ToolId) -> float:
	return float(_cooldown_remaining_s.get(tool_id, 0.0))


func get_charge_state(tool_id: ToolId) -> ChargeState:
	if float(_cooldown_remaining_s.get(tool_id, 0.0)) > 0.0:
		return ChargeState.COOLDOWN
	if bool(_is_charging.get(tool_id, false)):
		return ChargeState.CHARGING
	var spec: Dictionary = _tool_specs.get(tool_id, {}) as Dictionary
	if not bool(spec.get("uses_battery", false)):
		return ChargeState.READY
	var pct: float = get_battery_pct(tool_id)
	if pct <= 0.001:
		return ChargeState.DEPLETED
	if pct <= LOW_BATTERY_THRESHOLD_PCT:
		return ChargeState.LOW
	return ChargeState.READY


func _consume_battery(tool_id: ToolId, amount_pct: float) -> bool:
	var spec: Dictionary = _tool_specs.get(tool_id, {}) as Dictionary
	if not bool(spec.get("uses_battery", false)):
		return true
	var current: float = get_battery_pct(tool_id)
	if current + 0.0001 < amount_pct:
		return false
	var updated: float = maxf(0.0, current - amount_pct)
	_battery_pct[tool_id] = updated
	_is_charging[tool_id] = false
	battery_changed.emit(int(tool_id), updated, int(get_charge_state(tool_id)))
	return true


func recharge_tool(tool_id: ToolId, delta_s: float) -> float:
	var spec: Dictionary = _tool_specs.get(tool_id, {}) as Dictionary
	if not bool(spec.get("usb_c_rechargeable", false)):
		return get_battery_pct(tool_id)
	var max_pct: float = float(spec.get("max_battery_pct", 100.0))
	var rate: float = float(spec.get("recharge_rate_pct_per_s", 10.0))
	var current: float = get_battery_pct(tool_id)
	var updated: float = minf(max_pct, current + rate * maxf(0.0, delta_s))
	_battery_pct[tool_id] = updated
	_is_charging[tool_id] = updated < max_pct
	battery_changed.emit(int(tool_id), updated, int(get_charge_state(tool_id)))
	return updated


func recharge_all_usb_c(delta_s: float) -> void:
	for idx: int in range(TOOL_COUNT):
		var tid: ToolId = idx as ToolId
		var spec: Dictionary = _tool_specs.get(tid, {}) as Dictionary
		if bool(spec.get("usb_c_rechargeable", false)):
			recharge_tool(tid, delta_s)


# ---------------------------------------------------------------------------
# RFID Skimmer & Induction Cloner Timers
# ---------------------------------------------------------------------------

func start_rfid_clone(target_badge_id: String, security_tier: int = 1) -> bool:
	if target_badge_id.is_empty():
		return false
	if _rfid_cloning:
		return false
	if get_cooldown_remaining_s(ToolId.RFID_SKIMMER) > 0.0:
		return false
	var spec: Dictionary = _tool_specs[ToolId.RFID_SKIMMER] as Dictionary
	var drain: float = float(spec.get("drain_per_use_pct", 12.0))
	if not _consume_battery(ToolId.RFID_SKIMMER, drain):
		return false
	select_tool(ToolId.RFID_SKIMMER)
	var base_duration: float = float(spec.get("clone_duration_s", 3.2))
	var tier_mult: float = 1.0 + 0.35 * float(maxi(0, security_tier - 1))
	_rfid_duration_s = base_duration * tier_mult
	_rfid_elapsed_s = 0.0
	_rfid_target_badge = target_badge_id
	_rfid_cloning = true
	rfid_clone_started.emit(target_badge_id, _rfid_duration_s)
	return true


func cancel_rfid_clone() -> void:
	if not _rfid_cloning:
		return
	var cancelled_badge: String = _rfid_target_badge
	_rfid_cloning = false
	_rfid_target_badge = ""
	_rfid_elapsed_s = 0.0
	rfid_clone_cancelled.emit(cancelled_badge)


func is_rfid_cloning() -> bool:
	return _rfid_cloning


func get_rfid_clone_progress() -> float:
	if not _rfid_cloning or _rfid_duration_s <= 0.0:
		return 0.0
	return clampf(_rfid_elapsed_s / _rfid_duration_s, 0.0, 1.0)


func has_cloned_badge(badge_id: String) -> bool:
	return _cloned_badges.has(badge_id)


func start_induction_clone(transponder_id: String, frequency_khz: int = 125) -> bool:
	if transponder_id.is_empty() or _induction_cloning:
		return false
	if get_cooldown_remaining_s(ToolId.INDUCTION_CLONER) > 0.0:
		return false
	var spec: Dictionary = _tool_specs[ToolId.INDUCTION_CLONER] as Dictionary
	var drain: float = float(spec.get("drain_per_use_pct", 16.0))
	if not _consume_battery(ToolId.INDUCTION_CLONER, drain):
		return false
	select_tool(ToolId.INDUCTION_CLONER)
	_induction_duration_s = float(spec.get("clone_duration_s", 4.0))
	_induction_elapsed_s = 0.0
	_induction_target_id = transponder_id
	_induction_freq_khz = frequency_khz
	_induction_cloning = true
	return true


func has_cloned_transponder(transponder_id: String) -> bool:
	return _cloned_transponders.has(transponder_id)


# ---------------------------------------------------------------------------
# Improvised Capacitor Taser (Non-Lethal Close-Range Stun + Cooldown)
# ---------------------------------------------------------------------------

func fire_capacitor_taser(target_id: String, distance_m: float) -> Dictionary:
	var spec: Dictionary = _tool_specs[ToolId.CAPACITOR_TASER] as Dictionary
	var max_range: float = float(spec.get("range_m", 1.6))
	var cd_rem: float = get_cooldown_remaining_s(ToolId.CAPACITOR_TASER)
	if cd_rem > 0.0:
		return {"ok": false, "reason": "cooldown", "cooldown_remaining_s": cd_rem}
	if distance_m > max_range:
		return {"ok": false, "reason": "out_of_range", "max_range_m": max_range}
	var drain: float = float(spec.get("drain_per_use_pct", 25.0))
	if not _consume_battery(ToolId.CAPACITOR_TASER, drain):
		return {"ok": false, "reason": "low_battery", "battery_pct": get_battery_pct(ToolId.CAPACITOR_TASER)}

	select_tool(ToolId.CAPACITOR_TASER)
	var cd_total: float = float(spec.get("cooldown_s", 4.5))
	var stun_s: float = float(spec.get("stun_duration_s", 6.0))
	_cooldown_remaining_s[ToolId.CAPACITOR_TASER] = cd_total
	taser_discharged.emit(target_id, stun_s)
	return {
		"ok": true,
		"non_lethal": true,
		"target_id": target_id,
		"stun_duration_s": stun_s,
		"cooldown_s": cd_total,
	}


# ---------------------------------------------------------------------------
# Hood-Mounted EMP Coil (Pulse Radius Electronics Shorting)
# ---------------------------------------------------------------------------

func get_emp_pulse_radius_m() -> float:
	var spec: Dictionary = _tool_specs[ToolId.HOOD_EMP_COIL] as Dictionary
	return float(spec.get("emp_pulse_radius_m", 6.5))


func deploy_emp_coil(mount_position: Vector3, target_label: String) -> bool:
	if target_label.is_empty():
		return false
	if get_cooldown_remaining_s(ToolId.HOOD_EMP_COIL) > 0.0:
		return false
	select_tool(ToolId.HOOD_EMP_COIL)
	_emp_deployed = true
	_emp_mount_position = mount_position
	_emp_mount_label = target_label
	emp_coil_deployed.emit(mount_position, target_label)
	return true


func trigger_emp_pulse(targets: Array[Dictionary]) -> Array[String]:
	var affected: Array[String] = []
	if not _emp_deployed:
		return affected
	if get_cooldown_remaining_s(ToolId.HOOD_EMP_COIL) > 0.0:
		return affected
	var spec: Dictionary = _tool_specs[ToolId.HOOD_EMP_COIL] as Dictionary
	var drain: float = float(spec.get("drain_per_use_pct", 50.0))
	if not _consume_battery(ToolId.HOOD_EMP_COIL, drain):
		return affected

	var radius_m: float = get_emp_pulse_radius_m()
	for target_entry: Dictionary in targets:
		var tid: String = str(target_entry.get("id", ""))
		var pos_var: Variant = target_entry.get("position", Vector3.ZERO)
		if tid.is_empty() or typeof(pos_var) != TYPE_VECTOR3:
			continue
		var tpos: Vector3 = pos_var as Vector3
		if tpos.distance_to(_emp_mount_position) <= radius_m:
			affected.append(tid)

	_emp_deployed = false
	_cooldown_remaining_s[ToolId.HOOD_EMP_COIL] = float(spec.get("cooldown_s", 12.0))
	emp_pulse_detonated.emit(_emp_mount_position, radius_m, affected)
	return affected


# ---------------------------------------------------------------------------
# Diesel Sabotage Kit (M12 / LOC-08 90s Generator Blackout Hook)
# ---------------------------------------------------------------------------

func begin_diesel_sabotage(socket_id: String, current_grid_states: Array[String]) -> bool:
	if _sabotage_in_progress or _blackout_active:
		return false
	if socket_id != M12_TARGET_SOCKET:
		return false
	if not current_grid_states.has(M12_REQUIRED_STATE):
		return false
	select_tool(ToolId.DIESEL_SABOTAGE_KIT)
	var spec: Dictionary = _tool_specs[ToolId.DIESEL_SABOTAGE_KIT] as Dictionary
	_sabotage_duration_s = float(spec.get("inject_duration_s", 4.5))
	_sabotage_elapsed_s = 0.0
	_sabotage_socket_id = socket_id
	_sabotage_in_progress = true
	diesel_sabotage_started.emit(socket_id, _sabotage_duration_s)
	return true


func is_generator_blackout_active() -> bool:
	return _blackout_active


func get_blackout_remaining_s() -> float:
	return _blackout_remaining_s


# ---------------------------------------------------------------------------
# Deterministic Simulation Tick (called by _physics_process and unit tests)
# ---------------------------------------------------------------------------

func step_simulation(delta: float) -> void:
	if delta <= 0.0:
		return

	# Tick cooldowns
	for idx: int in range(TOOL_COUNT):
		var tid: ToolId = idx as ToolId
		var rem: float = float(_cooldown_remaining_s.get(tid, 0.0))
		if rem > 0.0:
			var next_rem: float = maxf(0.0, rem - delta)
			_cooldown_remaining_s[tid] = next_rem
			if next_rem <= 0.0 and tid == ToolId.CAPACITOR_TASER:
				taser_cooldown_finished.emit()

	# Tick RFID Skimmer clone timer
	if _rfid_cloning:
		_rfid_elapsed_s += delta
		var progress: float = get_rfid_clone_progress()
		rfid_clone_progress.emit(_rfid_target_badge, progress)
		if _rfid_elapsed_s >= _rfid_duration_s:
			var done_badge: String = _rfid_target_badge
			if not _cloned_badges.has(done_badge):
				_cloned_badges.append(done_badge)
			_rfid_cloning = false
			_rfid_target_badge = ""
			_rfid_elapsed_s = 0.0
			var rfid_spec: Dictionary = _tool_specs[ToolId.RFID_SKIMMER] as Dictionary
			_cooldown_remaining_s[ToolId.RFID_SKIMMER] = float(rfid_spec.get("cooldown_s", 1.5))
			rfid_clone_completed.emit(done_badge)

	# Tick Induction Cloner timer
	if _induction_cloning:
		_induction_elapsed_s += delta
		if _induction_elapsed_s >= _induction_duration_s:
			var done_tp: String = _induction_target_id
			var done_freq: int = _induction_freq_khz
			if not _cloned_transponders.has(done_tp):
				_cloned_transponders.append(done_tp)
			_induction_cloning = false
			_induction_target_id = ""
			_induction_elapsed_s = 0.0
			var ind_spec: Dictionary = _tool_specs[ToolId.INDUCTION_CLONER] as Dictionary
			_cooldown_remaining_s[ToolId.INDUCTION_CLONER] = float(ind_spec.get("cooldown_s", 2.0))
			induction_clone_completed.emit(done_tp, done_freq)

	# Tick M12/LOC-08 Diesel Sabotage injection + fuel valve wrench sequence
	if _sabotage_in_progress:
		_sabotage_elapsed_s += delta
		if _sabotage_elapsed_s >= _sabotage_duration_s:
			_sabotage_in_progress = false
			_sabotage_elapsed_s = 0.0
			var sab_spec: Dictionary = _tool_specs[ToolId.DIESEL_SABOTAGE_KIT] as Dictionary
			var blackout_s: float = float(sab_spec.get("blackout_duration_s", M12_BLACKOUT_DURATION_S))
			_blackout_active = true
			_blackout_remaining_s = blackout_s
			diesel_sabotage_completed.emit(_sabotage_socket_id, M12_RESULT_STATE, blackout_s)

	# Tick active 90-second generator blackout timer
	if _blackout_active:
		_blackout_remaining_s = maxf(0.0, _blackout_remaining_s - delta)
		generator_blackout_tick.emit(_blackout_remaining_s)
		if _blackout_remaining_s <= 0.0:
			_blackout_active = false
			generator_blackout_ended.emit(_sabotage_socket_id)

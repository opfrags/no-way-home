extends Node
class_name Act3FinaleController
## =============================================================================
## No Way Home — Act3FinaleController (P3-02)
## Coordinates the Act 3 Harare Finale & RBZ/RGM Airport climax:
## - Multi-character heist phase transitions (Munashe, Tariro, Gary)
## - Timed RGM Airport Road escape with approach modifiers & warning thresholds
## - Ending branch evaluation and resolution (Clean Exile, Truth Broadcast,
##   Syndicate Crown, Captured on Tarmac)
## =============================================================================

enum HeistPhase {
	INACTIVE,
	STAGING,
	GRID_SABOTAGE,
	INFILTRATION,
	VAULT_BREACH,
	LEDGER_EXTRACTION,
	CBD_EXTRACTION,
	AIRPORT_ESCAPE,
	ENDING_DECISION,
	COMPLETED,
	FAILED,
}

enum CrewStatus {
	READY,
	ACTIVE,
	DOWNED,
	EXTRACTED,
}

enum EndingBranch {
	NONE,
	CLEAN_EXILE,
	TRUTH_BROADCAST,
	SYNDICATE_CROWN,
	CAPTURED_ON_TARMAC,
}

const DEFAULT_MISSIONS_JSON_PATH := "res://data/missions/act3_harare_missions.json"
const CREW_IDS: PackedStringArray = PackedStringArray(["munashe", "tariro", "gary"])

const PHASE_NAMES: Dictionary = {
	HeistPhase.INACTIVE: "INACTIVE",
	HeistPhase.STAGING: "STAGING",
	HeistPhase.GRID_SABOTAGE: "GRID_SABOTAGE",
	HeistPhase.INFILTRATION: "INFILTRATION",
	HeistPhase.VAULT_BREACH: "VAULT_BREACH",
	HeistPhase.LEDGER_EXTRACTION: "LEDGER_EXTRACTION",
	HeistPhase.CBD_EXTRACTION: "CBD_EXTRACTION",
	HeistPhase.AIRPORT_ESCAPE: "AIRPORT_ESCAPE",
	HeistPhase.ENDING_DECISION: "ENDING_DECISION",
	HeistPhase.COMPLETED: "COMPLETED",
	HeistPhase.FAILED: "FAILED",
}

const PHASE_DEFAULT_LEAD: Dictionary = {
	HeistPhase.STAGING: "munashe",
	HeistPhase.GRID_SABOTAGE: "tariro",
	HeistPhase.INFILTRATION: "munashe",
	HeistPhase.VAULT_BREACH: "tariro",
	HeistPhase.LEDGER_EXTRACTION: "munashe",
	HeistPhase.CBD_EXTRACTION: "gary",
	HeistPhase.AIRPORT_ESCAPE: "gary",
	HeistPhase.ENDING_DECISION: "tariro",
}

const PHASE_HEAT_FLOOR: Dictionary = {
	HeistPhase.STAGING: 0,
	HeistPhase.GRID_SABOTAGE: 1,
	HeistPhase.INFILTRATION: 1,
	HeistPhase.VAULT_BREACH: 2,
	HeistPhase.LEDGER_EXTRACTION: 3,
	HeistPhase.CBD_EXTRACTION: 4,
	HeistPhase.AIRPORT_ESCAPE: 5,
	HeistPhase.ENDING_DECISION: 5,
}

const ENDING_NAMES: Dictionary = {
	EndingBranch.NONE: "NONE",
	EndingBranch.CLEAN_EXILE: "CLEAN_EXILE",
	EndingBranch.TRUTH_BROADCAST: "TRUTH_BROADCAST",
	EndingBranch.SYNDICATE_CROWN: "SYNDICATE_CROWN",
	EndingBranch.CAPTURED_ON_TARMAC: "CAPTURED_ON_TARMAC",
}

const APPROACH_TIME_BONUS: Dictionary = {
	"STEALTH": 45.0,
	"DISGUISE": 20.0,
	"LOUD": 0.0,
}

signal finale_started(approach: String, crew_roles: Dictionary)
signal phase_changed(previous_phase: HeistPhase, new_phase: HeistPhase, phase_name: String, lead_character: String)
signal crew_lead_switched(character_id: String, phase_name: String)
signal crew_member_status_changed(character_id: String, status: CrewStatus)
signal alarm_triggered(reason: String, heat_level: int)
signal ledger_secured(carrier_id: String)
signal escape_timer_started(total_seconds: float)
signal escape_timer_updated(remaining_seconds: float, total_seconds: float, formatted: String)
signal escape_timer_warning(threshold_seconds: int)
signal escape_timer_expired()
signal ending_choices_ready(available_endings: PackedStringArray)
signal ending_resolved(ending_id: String, summary: Dictionary)
signal finale_failed(reason: String)

@export var missions_json_path: String = DEFAULT_MISSIONS_JSON_PATH
@export var auto_load_on_ready: bool = true
@export var base_escape_seconds: float = 240.0
@export var base_heist_payout_usd: int = 250000
@export var stealth_bonus_usd: int = 50000
@export var warning_thresholds_seconds: PackedInt32Array = PackedInt32Array([60, 30, 10])

var current_phase: HeistPhase = HeistPhase.INACTIVE
var active_approach: String = "STEALTH"
var active_lead_character: String = "munashe"
var crew_roles: Dictionary = {
	"munashe": "Infiltrator",
	"tariro": "Hacker",
	"gary": "Driver",
}
var crew_status: Dictionary = {
	"munashe": CrewStatus.READY,
	"tariro": CrewStatus.READY,
	"gary": CrewStatus.READY,
}

var alarm_raised: bool = false
var ledger_extracted: bool = false
var ledger_carrier_id: String = ""
var roadblock_cleared: bool = false

var escape_timer_active: bool = false
var escape_timer_paused: bool = false
var escape_time_total: float = 240.0
var escape_time_remaining: float = 0.0
var _emitted_warnings: Dictionary = {}

var resolved_ending: EndingBranch = EndingBranch.NONE
var missions_data: Dictionary = {}
var ending_definitions: Dictionary = {}

## Optional references to sibling managers (duck-typed for standalone safety).
var _mission_manager: Node = null
var _character_switcher: Node = null
var _crew_profile_manager: Node = null
var _zrp_heat_manager: Node = null
var _faction_manager: Node = null


func _ready() -> void:
	if auto_load_on_ready:
		load_act3_data(missions_json_path)


func _process(delta: float) -> void:
	if not escape_timer_active or escape_timer_paused:
		return
	if current_phase != HeistPhase.AIRPORT_ESCAPE and current_phase != HeistPhase.ENDING_DECISION:
		return

	escape_time_remaining = maxf(0.0, escape_time_remaining - delta)
	escape_timer_updated.emit(escape_time_remaining, escape_time_total, get_formatted_escape_time())

	for threshold in warning_thresholds_seconds:
		if escape_time_remaining <= float(threshold) and not _emitted_warnings.has(threshold):
			_emitted_warnings[threshold] = true
			escape_timer_warning.emit(threshold)

	if escape_time_remaining <= 0.0:
		escape_timer_active = false
		escape_timer_expired.emit()
		_handle_escape_timeout()


func load_act3_data(json_path: String = "") -> bool:
	var target_path := json_path if not json_path.is_empty() else missions_json_path
	if not FileAccess.file_exists(target_path):
		push_warning("Act3FinaleController: Act 3 mission JSON not found at %s" % target_path)
		return false

	var raw := FileAccess.get_file_as_string(target_path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Act3FinaleController: Failed to parse %s" % target_path)
		return false

	missions_data = parsed
	ending_definitions = parsed.get("ending_branches", {})
	for mission in parsed.get("missions", []):
		if typeof(mission) == TYPE_DICTIONARY and mission.has("escape_timer_seconds"):
			base_escape_seconds = float(mission.get("escape_timer_seconds", base_escape_seconds))
	return true


func bind_systems(
	mission_manager: Node = null,
	character_switcher: Node = null,
	crew_profile_manager: Node = null,
	zrp_heat_manager: Node = null,
	faction_manager: Node = null
) -> void:
	_mission_manager = mission_manager
	_character_switcher = character_switcher
	_crew_profile_manager = crew_profile_manager
	_zrp_heat_manager = zrp_heat_manager
	_faction_manager = faction_manager

	if _mission_manager != null and _mission_manager.has_signal("stage_advanced"):
		var cb := Callable(self, "_on_mission_stage_advanced")
		if not _mission_manager.is_connected("stage_advanced", cb):
			_mission_manager.connect("stage_advanced", cb)


# -----------------------------------------------------------------------------
# Finale Lifecycle & Multi-Character Phase Transitions
# -----------------------------------------------------------------------------

func start_finale(plan_summary: Dictionary = {}) -> void:
	active_approach = str(plan_summary.get("approach", "STEALTH")).strip_edges().to_upper()
	if not APPROACH_TIME_BONUS.has(active_approach):
		active_approach = "STEALTH"

	var raw_roles: Dictionary = plan_summary.get("roles", {})
	for cid in CREW_IDS:
		var title_name := cid.capitalize()
		if raw_roles.has(cid):
			crew_roles[cid] = str(raw_roles[cid])
		elif raw_roles.has(title_name):
			crew_roles[cid] = str(raw_roles[title_name])
		crew_status[cid] = CrewStatus.READY

	alarm_raised = (active_approach == "LOUD")
	ledger_extracted = false
	ledger_carrier_id = ""
	roadblock_cleared = false
	escape_timer_active = false
	escape_timer_paused = false
	escape_time_remaining = 0.0
	_emitted_warnings.clear()
	resolved_ending = EndingBranch.NONE

	finale_started.emit(active_approach, crew_roles.duplicate())
	transition_to_phase(HeistPhase.STAGING)


func transition_to_phase(next_phase: HeistPhase, override_lead: String = "") -> bool:
	if next_phase == current_phase:
		return false

	var prev_phase := current_phase
	current_phase = next_phase

	var lead := override_lead.strip_edges().to_lower()
	if lead.is_empty():
		lead = str(PHASE_DEFAULT_LEAD.get(next_phase, active_lead_character))
	if not CREW_IDS.has(lead) or crew_status.get(lead, CrewStatus.READY) == CrewStatus.DOWNED:
		lead = _find_first_alive_crew_member()

	if not lead.is_empty():
		switch_crew_lead(lead)

	_apply_phase_heat_floor(next_phase)

	if next_phase == HeistPhase.AIRPORT_ESCAPE and not escape_timer_active:
		start_escape_timer()
	elif next_phase == HeistPhase.ENDING_DECISION:
		ending_choices_ready.emit(get_available_endings())

	phase_changed.emit(prev_phase, next_phase, get_phase_name(next_phase), active_lead_character)
	return true


func advance_to_next_phase() -> bool:
	match current_phase:
		HeistPhase.INACTIVE:
			return transition_to_phase(HeistPhase.STAGING)
		HeistPhase.STAGING:
			return transition_to_phase(HeistPhase.GRID_SABOTAGE)
		HeistPhase.GRID_SABOTAGE:
			return transition_to_phase(HeistPhase.INFILTRATION)
		HeistPhase.INFILTRATION:
			return transition_to_phase(HeistPhase.VAULT_BREACH)
		HeistPhase.VAULT_BREACH:
			return transition_to_phase(HeistPhase.LEDGER_EXTRACTION)
		HeistPhase.LEDGER_EXTRACTION:
			return transition_to_phase(HeistPhase.CBD_EXTRACTION)
		HeistPhase.CBD_EXTRACTION:
			return transition_to_phase(HeistPhase.AIRPORT_ESCAPE)
		HeistPhase.AIRPORT_ESCAPE:
			return transition_to_phase(HeistPhase.ENDING_DECISION)
		_:
			return false


func switch_crew_lead(character_id: String) -> bool:
	var cid := character_id.strip_edges().to_lower()
	if not CREW_IDS.has(cid):
		return false
	if crew_status.get(cid, CrewStatus.READY) == CrewStatus.DOWNED:
		return false

	for member in CREW_IDS:
		if crew_status.get(member, CrewStatus.READY) == CrewStatus.ACTIVE:
			crew_status[member] = CrewStatus.READY

	active_lead_character = cid
	crew_status[cid] = CrewStatus.ACTIVE

	if _crew_profile_manager != null and _crew_profile_manager.has_method("set_active_character"):
		_crew_profile_manager.call("set_active_character", cid)
	if _character_switcher != null and _character_switcher.has_method("get_active_character"):
		var current_switched := str(_character_switcher.call("get_active_character"))
		if current_switched != cid and _character_switcher.has_method("switch_next"):
			for _i in range(CREW_IDS.size()):
				if str(_character_switcher.call("get_active_character")) == cid:
					break
				_character_switcher.call("switch_next")

	crew_lead_switched.emit(cid, get_phase_name(current_phase))
	return true


func set_crew_member_status(character_id: String, status: CrewStatus) -> bool:
	var cid := character_id.strip_edges().to_lower()
	if not CREW_IDS.has(cid):
		return false
	crew_status[cid] = status
	crew_member_status_changed.emit(cid, status)

	if status == CrewStatus.DOWNED:
		if cid == active_lead_character:
			var fallback := _find_first_alive_crew_member()
			if fallback.is_empty():
				fail_finale("all_crew_downed")
				return true
			switch_crew_lead(fallback)
		elif _find_first_alive_crew_member().is_empty():
			fail_finale("all_crew_downed")
	return true


func mark_ledger_secured(carrier_id: String = "") -> void:
	ledger_extracted = true
	ledger_carrier_id = carrier_id.strip_edges().to_lower() if not carrier_id.is_empty() else active_lead_character
	ledger_secured.emit(ledger_carrier_id)


func trigger_alarm(reason: String = "security_breach", heat_boost: int = 2) -> void:
	alarm_raised = true
	var new_heat := 3
	if _zrp_heat_manager != null:
		if _zrp_heat_manager.has_method("report_offense"):
			_zrp_heat_manager.call("report_offense", maxi(1, heat_boost))
		if "heat_level" in _zrp_heat_manager:
			new_heat = int(_zrp_heat_manager.get("heat_level"))
	alarm_triggered.emit(reason, new_heat)


# -----------------------------------------------------------------------------
# RGM Airport Road Escape Timer
# -----------------------------------------------------------------------------

func start_escape_timer(custom_seconds: float = -1.0) -> void:
	var bonus := float(APPROACH_TIME_BONUS.get(active_approach, 0.0))
	if alarm_raised and active_approach != "LOUD":
		bonus *= 0.5
	escape_time_total = custom_seconds if custom_seconds > 0.0 else (base_escape_seconds + bonus)
	escape_time_remaining = escape_time_total
	escape_timer_active = true
	escape_timer_paused = false
	_emitted_warnings.clear()
	escape_timer_started.emit(escape_time_total)
	escape_timer_updated.emit(escape_time_remaining, escape_time_total, get_formatted_escape_time())


func add_escape_time(seconds: float) -> void:
	if not escape_timer_active or seconds <= 0.0:
		return
	escape_time_remaining += seconds
	escape_time_total = maxf(escape_time_total, escape_time_remaining)
	escape_timer_updated.emit(escape_time_remaining, escape_time_total, get_formatted_escape_time())


func mark_roadblock_cleared(bonus_seconds: float = 20.0) -> void:
	if roadblock_cleared:
		return
	roadblock_cleared = true
	add_escape_time(bonus_seconds)


func set_escape_timer_paused(paused: bool) -> void:
	escape_timer_paused = paused


func get_formatted_escape_time() -> String:
	var clamped := int(ceilf(maxf(0.0, escape_time_remaining)))
	var mins := clamped / 60
	var secs := clamped % 60
	return "%02d:%02d" % [mins, secs]


func _handle_escape_timeout() -> void:
	resolve_ending(EndingBranch.CAPTURED_ON_TARMAC)


# -----------------------------------------------------------------------------
# Ending Branch Evaluation & Resolution
# -----------------------------------------------------------------------------

func get_available_endings() -> PackedStringArray:
	var choices := PackedStringArray()
	if escape_time_remaining <= 0.0 or _find_first_alive_crew_member().is_empty():
		choices.append(get_ending_name(EndingBranch.CAPTURED_ON_TARMAC))
		return choices

	if ledger_extracted and are_all_crew_alive():
		choices.append(get_ending_name(EndingBranch.CLEAN_EXILE))

	if ledger_extracted and crew_status.get("tariro", CrewStatus.READY) != CrewStatus.DOWNED:
		choices.append(get_ending_name(EndingBranch.TRUTH_BROADCAST))

	if ledger_extracted and _meets_syndicate_requirement():
		choices.append(get_ending_name(EndingBranch.SYNDICATE_CROWN))

	if choices.is_empty():
		choices.append(get_ending_name(EndingBranch.CLEAN_EXILE if ledger_extracted else EndingBranch.CAPTURED_ON_TARMAC))
	return choices


func resolve_ending_by_name(ending_id: String) -> Dictionary:
	var normalized := ending_id.strip_edges().to_upper()
	for branch_key in ENDING_NAMES.keys():
		if str(ENDING_NAMES[branch_key]) == normalized:
			return resolve_ending(branch_key)
	return {}


func resolve_ending(branch: EndingBranch) -> Dictionary:
	if branch == EndingBranch.NONE:
		return {}

	escape_timer_active = false
	resolved_ending = branch
	var ending_id := get_ending_name(branch)
	var def: Dictionary = ending_definitions.get(ending_id, {})

	var mult := float(def.get("payout_multiplier", 1.0))
	var payout := int(round(float(base_heist_payout_usd) * mult))
	if not alarm_raised and branch != EndingBranch.CAPTURED_ON_TARMAC:
		payout += stealth_bonus_usd

	var faction_deltas: Dictionary = def.get("faction_deltas", {})
	if _faction_manager != null and _faction_manager.has_method("adjust_reputation"):
		for faction_id in faction_deltas.keys():
			_faction_manager.call("adjust_reputation", str(faction_id), int(faction_deltas[faction_id]))

	var prev_phase := current_phase
	current_phase = HeistPhase.FAILED if branch == EndingBranch.CAPTURED_ON_TARMAC else HeistPhase.COMPLETED
	if current_phase == HeistPhase.COMPLETED:
		for cid in CREW_IDS:
			if crew_status.get(cid, CrewStatus.READY) != CrewStatus.DOWNED:
				crew_status[cid] = CrewStatus.EXTRACTED

	var summary := {
		"ending_id": ending_id,
		"title": str(def.get("title", ending_id)),
		"description": str(def.get("description", "")),
		"approach": active_approach,
		"alarm_raised": alarm_raised,
		"ledger_extracted": ledger_extracted,
		"escape_time_remaining": escape_time_remaining,
		"escape_time_formatted": get_formatted_escape_time(),
		"payout_usd": payout,
		"all_crew_survived": are_all_crew_alive(),
		"faction_deltas": faction_deltas.duplicate(),
	}

	phase_changed.emit(prev_phase, current_phase, get_phase_name(current_phase), active_lead_character)
	ending_resolved.emit(ending_id, summary)
	if branch == EndingBranch.CAPTURED_ON_TARMAC:
		finale_failed.emit("captured_on_tarmac")
	return summary


func fail_finale(reason: String = "mission_failed") -> void:
	escape_timer_active = false
	resolved_ending = EndingBranch.CAPTURED_ON_TARMAC
	var prev_phase := current_phase
	current_phase = HeistPhase.FAILED
	phase_changed.emit(prev_phase, current_phase, get_phase_name(current_phase), active_lead_character)
	finale_failed.emit(reason)


# -----------------------------------------------------------------------------
# Helpers & Save / Load
# -----------------------------------------------------------------------------

func are_all_crew_alive() -> bool:
	for cid in CREW_IDS:
		if crew_status.get(cid, CrewStatus.READY) == CrewStatus.DOWNED:
			return false
	return true


func get_phase_name(phase: HeistPhase = current_phase) -> String:
	return str(PHASE_NAMES.get(phase, "INACTIVE"))


func get_ending_name(branch: EndingBranch = resolved_ending) -> String:
	return str(ENDING_NAMES.get(branch, "NONE"))


func _find_first_alive_crew_member() -> String:
	for cid in CREW_IDS:
		if crew_status.get(cid, CrewStatus.READY) != CrewStatus.DOWNED:
			return cid
	return ""


func _meets_syndicate_requirement() -> bool:
	if _faction_manager == null:
		return true
	if "standings" in _faction_manager:
		var standings: Dictionary = _faction_manager.get("standings")
		var mbare := int(standings.get("mbare_syndicate", 0))
		var fixers := int(standings.get("cbd_fixers", 0))
		return mbare >= 20 or fixers >= 20
	return true


func _apply_phase_heat_floor(phase: HeistPhase) -> void:
	if _zrp_heat_manager == null or not _zrp_heat_manager.has_method("set_heat_level"):
		return
	var floor_level := int(PHASE_HEAT_FLOOR.get(phase, 0))
	if alarm_raised and floor_level > 0:
		floor_level = mini(5, floor_level + 1)
	var current_heat := int(_zrp_heat_manager.get("heat_level")) if "heat_level" in _zrp_heat_manager else 0
	if floor_level > current_heat:
		_zrp_heat_manager.call("set_heat_level", floor_level)


func _on_mission_stage_advanced(mission_id: String, stage_index: int, _objective: String, _waypoint: Vector3) -> void:
	for mission in missions_data.get("missions", []):
		if typeof(mission) != TYPE_DICTIONARY or str(mission.get("id", "")) != mission_id:
			continue
		var stages: Array = mission.get("stages", [])
		if stage_index < 0 or stage_index >= stages.size():
			return
		var st: Dictionary = stages[stage_index]
		var phase_str := str(st.get("heist_phase", "")).to_upper()
		var lead_str := str(st.get("lead_character", "")).to_lower()
		for phase_key in PHASE_NAMES.keys():
			if str(PHASE_NAMES[phase_key]) == phase_str:
				transition_to_phase(phase_key, lead_str)
				break
		if bool(st.get("starts_escape_timer", false)) and not escape_timer_active:
			start_escape_timer()
		return


func to_save_dict() -> Dictionary:
	return {
		"current_phase": get_phase_name(current_phase),
		"active_approach": active_approach,
		"active_lead_character": active_lead_character,
		"crew_roles": crew_roles.duplicate(),
		"crew_status": crew_status.duplicate(),
		"alarm_raised": alarm_raised,
		"ledger_extracted": ledger_extracted,
		"ledger_carrier_id": ledger_carrier_id,
		"roadblock_cleared": roadblock_cleared,
		"escape_timer_active": escape_timer_active,
		"escape_time_total": escape_time_total,
		"escape_time_remaining": escape_time_remaining,
		"resolved_ending": get_ending_name(resolved_ending),
	}


func load_save_dict(data: Dictionary) -> void:
	active_approach = str(data.get("active_approach", active_approach))
	active_lead_character = str(data.get("active_lead_character", active_lead_character))
	if data.has("crew_roles") and typeof(data["crew_roles"]) == TYPE_DICTIONARY:
		crew_roles = data["crew_roles"].duplicate()
	if data.has("crew_status") and typeof(data["crew_status"]) == TYPE_DICTIONARY:
		crew_status = data["crew_status"].duplicate()
	alarm_raised = bool(data.get("alarm_raised", false))
	ledger_extracted = bool(data.get("ledger_extracted", false))
	ledger_carrier_id = str(data.get("ledger_carrier_id", ""))
	roadblock_cleared = bool(data.get("roadblock_cleared", false))
	escape_timer_active = bool(data.get("escape_timer_active", false))
	escape_time_total = float(data.get("escape_time_total", base_escape_seconds))
	escape_time_remaining = float(data.get("escape_time_remaining", 0.0))

	var saved_phase := str(data.get("current_phase", "INACTIVE")).to_upper()
	for phase_key in PHASE_NAMES.keys():
		if str(PHASE_NAMES[phase_key]) == saved_phase:
			current_phase = phase_key
			break

	var saved_ending := str(data.get("resolved_ending", "NONE")).to_upper()
	for branch_key in ENDING_NAMES.keys():
		if str(ENDING_NAMES[branch_key]) == saved_ending:
			resolved_ending = branch_key
			break

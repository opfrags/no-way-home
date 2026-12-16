extends Node
class_name SideActivityManager
## =============================================================================
## No Way Home — SideActivityManager (SYS-17)
## Manages repeatable Harare open-world side jobs & street encounters
## (kombi rush-hour runs, Mbare fence drops, Borrowdale vehicle boosts, etc.)
## with USD payouts, repeatable cooldowns, and district-weighted ZRP heat risk.
## =============================================================================

signal catalog_loaded(count: int)
signal activity_started(activity_id: String, title: String, district: String, pickup_waypoint: Vector3, dropoff_waypoint: Vector3)
signal activity_stage_changed(activity_id: String, stage: String, waypoint: Vector3)
signal activity_completed(activity_id: String, payout_usd: int, heat_triggered: bool, heat_stars: int)
signal activity_failed(activity_id: String, reason: String)
signal payout_awarded(amount_usd: int, total_usd: int, activity_id: String)
signal district_heat_triggered(district: String, severity: int, activity_id: String)
signal street_encounter_spawned(activity_id: String, district: String, world_pos: Vector3)

const DEFAULT_CATALOG_PATH := "res://data/activities/harare_side_jobs.json"
const STAGE_PICKUP := "pickup"
const STAGE_DROPOFF := "dropoff"
const HEAT_EXPOSURE_STEP := 0.08
const HEAT_EXPOSURE_MAX := 0.35
const HEAT_EXPOSURE_DECAY_PER_SEC := 0.002

@export var catalog_path: String = DEFAULT_CATALOG_PATH
@export var auto_load_on_ready: bool = true
@export var zrp_heat_manager_path: NodePath
@export var rush_hour_payout_multiplier: float = 1.25

var activities_catalog: Array[Dictionary] = []
var district_heat_modifiers: Dictionary = {}
var active_activity: Dictionary = {}
var active_stage: String = ""
var active_time_remaining: float = 0.0
var is_rush_hour: bool = false
var total_usd_earned: int = 0
var completion_counts: Dictionary = {}
var cooldowns: Dictionary = {}
var district_heat_exposure: Dictionary = {}

var _heat_manager: ZRPHeatManager = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if not zrp_heat_manager_path.is_empty():
		var node := get_node_or_null(zrp_heat_manager_path)
		if node is ZRPHeatManager:
			_heat_manager = node as ZRPHeatManager
	if auto_load_on_ready and activities_catalog.is_empty():
		load_catalog(catalog_path)


func _process(delta: float) -> void:
	_tick_cooldowns(delta)
	_tick_district_heat_exposure(delta)
	if not active_activity.is_empty() and active_time_remaining > 0.0:
		active_time_remaining = maxf(0.0, active_time_remaining - delta)
		if active_time_remaining <= 0.0:
			fail_active_activity("time_expired")


func set_heat_manager(manager: ZRPHeatManager) -> void:
	_heat_manager = manager


func set_rush_hour(enabled: bool) -> void:
	is_rush_hour = enabled


func load_catalog(json_path: String = "") -> int:
	var target_path := json_path if json_path != "" else catalog_path
	if not FileAccess.file_exists(target_path):
		return 0
	var raw := FileAccess.get_file_as_string(target_path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("activities"):
		return 0

	activities_catalog.clear()
	district_heat_modifiers = parsed.get("district_heat_modifiers", {}).duplicate(true)
	var raw_activities: Array = parsed.get("activities", [])
	for entry in raw_activities:
		if typeof(entry) == TYPE_DICTIONARY:
			activities_catalog.append(entry)

	catalog_loaded.emit(activities_catalog.size())
	return activities_catalog.size()


func get_activity_by_id(activity_id: String) -> Dictionary:
	for entry in activities_catalog:
		if str(entry.get("id", "")) == activity_id:
			return entry
	return {}


func is_on_cooldown(activity_id: String) -> bool:
	return float(cooldowns.get(activity_id, 0.0)) > 0.0


func get_cooldown_remaining(activity_id: String) -> float:
	return maxf(0.0, float(cooldowns.get(activity_id, 0.0)))


func get_available_activities(district_filter: String = "") -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var normalized_district := district_filter.strip_edges().to_lower()
	for entry in activities_catalog:
		var aid := str(entry.get("id", ""))
		if aid == "" or is_on_cooldown(aid):
			continue
		if not bool(entry.get("repeatable", true)) and int(completion_counts.get(aid, 0)) > 0:
			continue
		if normalized_district != "" and str(entry.get("district", "")).to_lower() != normalized_district:
			continue
		results.append(entry)
	return results


func start_activity(activity_id: String) -> bool:
	if not active_activity.is_empty():
		return false
	if is_on_cooldown(activity_id):
		return false
	var entry := get_activity_by_id(activity_id)
	if entry.is_empty():
		return false
	if not bool(entry.get("repeatable", true)) and int(completion_counts.get(activity_id, 0)) > 0:
		return false

	active_activity = entry
	active_stage = STAGE_PICKUP
	active_time_remaining = float(entry.get("time_limit_seconds", 180.0))

	var pickup_wp := _point_to_world(entry.get("pickup", {}))
	var dropoff_wp := _point_to_world(entry.get("dropoff", {}))
	var district := str(entry.get("district", ""))

	activity_started.emit(activity_id, str(entry.get("title", "")), district, pickup_wp, dropoff_wp)
	activity_stage_changed.emit(activity_id, active_stage, pickup_wp)
	return true


func advance_stage() -> bool:
	if active_activity.is_empty():
		return false
	var aid := str(active_activity.get("id", ""))
	if active_stage == STAGE_PICKUP:
		active_stage = STAGE_DROPOFF
		var dropoff_wp := _point_to_world(active_activity.get("dropoff", {}))
		activity_stage_changed.emit(aid, active_stage, dropoff_wp)
		return true
	if active_stage == STAGE_DROPOFF:
		complete_active_activity(active_time_remaining > 30.0)
		return true
	return false


func complete_active_activity(bonus_achieved: bool = false) -> Dictionary:
	if active_activity.is_empty():
		return {}

	var entry := active_activity
	var aid := str(entry.get("id", ""))
	var district := str(entry.get("district", ""))
	var category := str(entry.get("category", ""))

	var base_usd := int(entry.get("payout_usd", 0))
	var bonus_usd := int(entry.get("bonus_payout_usd", 0)) if bonus_achieved else 0
	var raw_payout := float(base_usd + bonus_usd)
	if is_rush_hour and category == "kombi_run":
		raw_payout *= rush_hour_payout_multiplier
	var final_payout_usd := int(round(raw_payout))

	total_usd_earned += final_payout_usd
	completion_counts[aid] = int(completion_counts.get(aid, 0)) + 1

	var cd := float(entry.get("cooldown_seconds", 90.0))
	if cd > 0.0:
		cooldowns[aid] = cd

	var effective_risk := calculate_effective_heat_risk(entry)
	var heat_triggered := _rng.randf() < effective_risk
	var heat_stars := int(entry.get("heat_stars", 1)) if heat_triggered else 0

	var prev_exposure := float(district_heat_exposure.get(district, 0.0))
	district_heat_exposure[district] = minf(HEAT_EXPOSURE_MAX, prev_exposure + HEAT_EXPOSURE_STEP)

	active_activity = {}
	active_stage = ""
	active_time_remaining = 0.0

	payout_awarded.emit(final_payout_usd, total_usd_earned, aid)
	if heat_triggered and heat_stars > 0:
		if _heat_manager != null:
			_heat_manager.report_offense(heat_stars)
		district_heat_triggered.emit(district, heat_stars, aid)

	activity_completed.emit(aid, final_payout_usd, heat_triggered, heat_stars)
	return {
		"activity_id": aid,
		"district": district,
		"payout_usd": final_payout_usd,
		"total_usd_earned": total_usd_earned,
		"heat_triggered": heat_triggered,
		"heat_stars": heat_stars,
		"effective_heat_risk": effective_risk,
	}


func fail_active_activity(reason: String = "abandoned") -> void:
	if active_activity.is_empty():
		return
	var aid := str(active_activity.get("id", ""))
	var cd := float(active_activity.get("cooldown_seconds", 90.0)) * 0.5
	if cd > 0.0:
		cooldowns[aid] = cd
	active_activity = {}
	active_stage = ""
	active_time_remaining = 0.0
	activity_failed.emit(aid, reason)


func calculate_effective_heat_risk(activity: Dictionary) -> float:
	var base_risk := float(activity.get("heat_risk", 0.25))
	var district := str(activity.get("district", "")).to_lower()
	var district_mult := float(district_heat_modifiers.get(district, 1.0))
	var exposure := float(district_heat_exposure.get(district, 0.0))
	return clampf(base_risk * district_mult + exposure, 0.0, 0.95)


func roll_street_encounter(district: String) -> Dictionary:
	var pool := get_available_activities(district)
	if pool.is_empty():
		return {}
	var chosen: Dictionary = pool[_rng.randi_range(0, pool.size() - 1)]
	var aid := str(chosen.get("id", ""))
	var wp := _point_to_world(chosen.get("pickup", {}))
	street_encounter_spawned.emit(aid, str(chosen.get("district", district)), wp)
	return chosen


func _point_to_world(point: Dictionary) -> Vector3:
	var lat := float(point.get("lat", -17.8292))
	var lon := float(point.get("lon", 31.0522))
	return HarareGeo.to_world(lat, lon)


func _tick_cooldowns(delta: float) -> void:
	if cooldowns.is_empty():
		return
	var expired: Array[String] = []
	for aid in cooldowns.keys():
		var remaining := float(cooldowns[aid]) - delta
		if remaining <= 0.0:
			expired.append(str(aid))
		else:
			cooldowns[aid] = remaining
	for aid in expired:
		cooldowns.erase(aid)


func _tick_district_heat_exposure(delta: float) -> void:
	if district_heat_exposure.is_empty():
		return
	var cleared: Array[String] = []
	for district in district_heat_exposure.keys():
		var next_val := float(district_heat_exposure[district]) - HEAT_EXPOSURE_DECAY_PER_SEC * delta
		if next_val <= 0.0:
			cleared.append(str(district))
		else:
			district_heat_exposure[district] = next_val
	for district in cleared:
		district_heat_exposure.erase(district)

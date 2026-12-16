class_name HarareDynamicEvents
extends Node
## =============================================================================
## No Way Home — HarareDynamicEvents (P3-05)
## Proximity-based open-world encounter director for Harare, Zimbabwe.
## Triggers dynamic street events (kombi breakdown, ZRP checkpoint shakedown,
## Mbare informant tip, armored cash-van sighting, etc.) filtered by district,
## cooldowns, heat level, and player proximity, with USD & reputation rewards.
## =============================================================================

signal catalog_loaded(count: int)
signal event_triggered(event_id: String, event_data: Dictionary, world_position: Vector3, district: String)
signal event_zone_entered(event_id: String, world_position: Vector3)
signal event_completed(event_id: String, usd_awarded: int, reputation_deltas: Dictionary, heat_stars: int)
signal event_failed(event_id: String, reason: String)
signal event_expired(event_id: String, reason: String)
signal rewards_granted(event_id: String, usd_awarded: int, reputation_deltas: Dictionary)

const DEFAULT_EVENTS_DATA_PATH := "res://data/events/harare_random_events.json"
const HARARE_ORIGIN_LAT := -17.8292
const HARARE_ORIGIN_LON := 31.0522
const METERS_PER_DEG_LAT := 111320.0
const METERS_PER_DEG_LON := 105975.0 # cos(-17.83 deg) * 111320

@export var events_data_path: String = DEFAULT_EVENTS_DATA_PATH
@export var auto_load_on_ready: bool = true
@export var player_path: NodePath
@export var economy_manager_path: NodePath
@export var reputation_manager_path: NodePath
@export var heat_manager_path: NodePath

@export var check_interval_seconds: float = 2.0
@export var global_cooldown_seconds: float = 45.0
@export var max_active_events: int = 1
@export var min_dynamic_spawn_distance_m: float = 40.0
@export var max_dynamic_spawn_distance_m: float = 95.0
@export var allow_synthetic_proximity_spawn: bool = true

var event_definitions: Array[Dictionary] = []
var district_aliases: Dictionary = {}
var active_events: Dictionary = {} # event_id -> ActiveEvent Dictionary
var event_cooldowns: Dictionary = {} # event_id -> remaining seconds
var completion_counts: Dictionary = {} # event_id -> int
var global_cooldown_remaining: float = 0.0
var current_district: String = "cbd"
var current_time_of_day: String = "day" # "day" or "night"

var _player: Node3D = null
var _economy_manager: Node = null
var _reputation_manager: Node = null
var _heat_manager: Node = null
var _check_accumulator: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_resolve_node_references()
	if auto_load_on_ready and event_definitions.is_empty():
		load_event_definitions(events_data_path)


func _process(delta: float) -> void:
	_tick_cooldowns(delta)
	_tick_active_events(delta)

	if _player == null or not is_instance_valid(_player):
		return

	_check_accumulator += delta
	if _check_accumulator >= check_interval_seconds:
		_check_accumulator = 0.0
		evaluate_proximity(_player.global_position, current_district, current_time_of_day)


func _resolve_node_references() -> void:
	if not player_path.is_empty():
		var p := get_node_or_null(player_path)
		if p is Node3D:
			_player = p as Node3D
	if not economy_manager_path.is_empty():
		_economy_manager = get_node_or_null(economy_manager_path)
	if not reputation_manager_path.is_empty():
		_reputation_manager = get_node_or_null(reputation_manager_path)
	if not heat_manager_path.is_empty():
		_heat_manager = get_node_or_null(heat_manager_path)


func set_player(player_node: Node3D) -> void:
	_player = player_node


func set_managers(economy: Node = null, reputation: Node = null, heat: Node = null) -> void:
	if economy != null:
		_economy_manager = economy
	if reputation != null:
		_reputation_manager = reputation
	if heat != null:
		_heat_manager = heat


func set_current_district(district: String) -> void:
	current_district = normalize_district(district)


func set_time_of_day(time_of_day: String) -> void:
	var normalized := time_of_day.strip_edges().to_lower()
	if normalized == "day" or normalized == "night":
		current_time_of_day = normalized


func normalize_district(district: String) -> String:
	var key := district.strip_edges().to_lower()
	if district_aliases.has(key):
		return str(district_aliases[key])
	return key


func load_event_definitions(json_path: String = "") -> int:
	var target_path := json_path if json_path != "" else events_data_path
	if not FileAccess.file_exists(target_path):
		push_warning("HarareDynamicEvents: Data file not found at %s" % target_path)
		return 0

	var raw := FileAccess.get_file_as_string(target_path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("events"):
		push_warning("HarareDynamicEvents: Invalid JSON structure in %s" % target_path)
		return 0

	event_definitions.clear()
	district_aliases = parsed.get("district_aliases", {}).duplicate(true)

	var raw_events: Array = parsed.get("events", [])
	for entry in raw_events:
		if typeof(entry) == TYPE_DICTIONARY and entry.has("id"):
			event_definitions.append(entry)

	catalog_loaded.emit(event_definitions.size())
	return event_definitions.size()


func get_event_definition(event_id: String) -> Dictionary:
	for entry in event_definitions:
		if str(entry.get("id", "")) == event_id:
			return entry
	return {}


func is_event_on_cooldown(event_id: String) -> bool:
	return float(event_cooldowns.get(event_id, 0.0)) > 0.0


func get_event_cooldown_remaining(event_id: String) -> float:
	return maxf(0.0, float(event_cooldowns.get(event_id, 0.0)))


func get_eligible_events(district: String, time_of_day: String = "any", heat_level: int = -1) -> Array[Dictionary]:
	var norm_district := normalize_district(district)
	var norm_time := time_of_day.strip_edges().to_lower()
	var effective_heat := heat_level if heat_level >= 0 else _get_current_heat_level()

	var eligible: Array[Dictionary] = []
	for entry in event_definitions:
		var eid := str(entry.get("id", ""))
		if eid == "" or active_events.has(eid) or is_event_on_cooldown(eid):
			continue
		if not _matches_district(entry, norm_district):
			continue
		var min_heat := int(entry.get("min_heat_level", 0))
		var max_heat := int(entry.get("max_heat_level", 5))
		if effective_heat < min_heat or effective_heat > max_heat:
			continue
		var req_time := str(entry.get("time_of_day", "any")).to_lower()
		if norm_time != "any" and req_time != "any" and req_time != norm_time:
			continue
		eligible.append(entry)
	return eligible


func evaluate_proximity(player_pos: Vector3, district: String = "", time_of_day: String = "") -> Dictionary:
	if active_events.size() >= max_active_events or global_cooldown_remaining > 0.0:
		return {}

	var norm_district := normalize_district(district if district != "" else current_district)
	var norm_time := time_of_day if time_of_day != "" else current_time_of_day
	var eligible := get_eligible_events(norm_district, norm_time)
	if eligible.is_empty():
		return {}

	# Priority 1: Trigger an event whose Harare anchor point is within trigger_radius_m.
	var proximity_candidates: Array[Dictionary] = []
	for entry in eligible:
		var trigger_radius := float(entry.get("trigger_radius_m", 70.0))
		var anchor_match := _find_nearest_anchor_in_range(entry, player_pos, norm_district, trigger_radius)
		if not anchor_match.is_empty():
			proximity_candidates.append({
				"definition": entry,
				"position": anchor_match["position"],
				"anchor_label": anchor_match["label"],
				"district": anchor_match["district"],
			})

	if not proximity_candidates.is_empty():
		var chosen_candidate := _pick_weighted_candidate(proximity_candidates)
		return _activate_event(
			chosen_candidate["definition"],
			chosen_candidate["position"],
			chosen_candidate["district"],
			chosen_candidate["anchor_label"]
		)

	# Priority 2: Open-world dynamic encounter spawn near the player along the street.
	if allow_synthetic_proximity_spawn:
		var chosen_def := _pick_weighted_definition(eligible)
		if not chosen_def.is_empty():
			var spawn_pos := _compute_dynamic_spawn_position(player_pos)
			return _activate_event(chosen_def, spawn_pos, norm_district, "Dynamic Street Encounter")

	return {}


func force_trigger_event(event_id: String, spawn_pos: Vector3, district: String = "") -> Dictionary:
	var definition := get_event_definition(event_id)
	if definition.is_empty() or active_events.has(event_id):
		return {}
	var norm_district := normalize_district(district if district != "" else current_district)
	return _activate_event(definition, spawn_pos, norm_district, "Forced Trigger")


func complete_event(event_id: String, bonus_achieved: bool = false, force_heat_check: bool = false) -> Dictionary:
	if not active_events.has(event_id):
		return {}

	var instance: Dictionary = active_events[event_id]
	var definition: Dictionary = instance["definition"]
	active_events.erase(event_id)

	var rewards: Dictionary = definition.get("rewards", {})
	var base_usd := int(rewards.get("usd", 0))
	var bonus_usd := int(rewards.get("bonus_usd", 0)) if bonus_achieved else 0
	var total_usd := maxi(0, base_usd + bonus_usd)

	var rep_deltas: Dictionary = {}
	var raw_rep: Dictionary = rewards.get("reputation", {})
	for faction_id in raw_rep.keys():
		rep_deltas[str(faction_id)] = int(raw_rep[faction_id])

	if total_usd > 0 and _economy_manager != null and _economy_manager.has_method("add_cash"):
		_economy_manager.call("add_cash", total_usd, "dynamic_event:%s" % event_id)

	if not rep_deltas.is_empty() and _reputation_manager != null and _reputation_manager.has_method("adjust_reputation"):
		for faction_id in rep_deltas.keys():
			_reputation_manager.call("adjust_reputation", str(faction_id), int(rep_deltas[faction_id]))

	var heat_stars := 0
	var heat_risk := float(definition.get("heat_risk", 0.0))
	if force_heat_check or (heat_risk > 0.0 and _rng.randf() < heat_risk):
		heat_stars = int(definition.get("heat_stars", 0))
		if heat_stars > 0 and _heat_manager != null and _heat_manager.has_method("report_offense"):
			_heat_manager.call("report_offense", heat_stars)

	completion_counts[event_id] = int(completion_counts.get(event_id, 0)) + 1
	_apply_cooldowns(event_id, float(definition.get("cooldown_seconds", 180.0)))

	rewards_granted.emit(event_id, total_usd, rep_deltas)
	event_completed.emit(event_id, total_usd, rep_deltas, heat_stars)

	return {
		"event_id": event_id,
		"district": instance.get("district", current_district),
		"usd_awarded": total_usd,
		"reputation_deltas": rep_deltas,
		"heat_stars": heat_stars,
	}


func fail_event(event_id: String, reason: String = "failed") -> bool:
	if not active_events.has(event_id):
		return false
	var instance: Dictionary = active_events[event_id]
	var definition: Dictionary = instance["definition"]
	active_events.erase(event_id)
	_apply_cooldowns(event_id, float(definition.get("cooldown_seconds", 180.0)) * 0.5)
	event_failed.emit(event_id, reason)
	return true


func get_active_events() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for eid in active_events.keys():
		list.append(active_events[eid])
	return list


func to_save_dict() -> Dictionary:
	return {
		"global_cooldown_remaining": global_cooldown_remaining,
		"event_cooldowns": event_cooldowns.duplicate(true),
		"completion_counts": completion_counts.duplicate(true),
		"current_district": current_district,
	}


func from_save_dict(data: Dictionary) -> void:
	global_cooldown_remaining = maxf(0.0, float(data.get("global_cooldown_remaining", 0.0)))
	event_cooldowns = data.get("event_cooldowns", {}).duplicate(true)
	completion_counts = data.get("completion_counts", {}).duplicate(true)
	if data.has("current_district"):
		current_district = normalize_district(str(data["current_district"]))


func _activate_event(definition: Dictionary, world_pos: Vector3, district: String, anchor_label: String) -> Dictionary:
	var eid := str(definition.get("id", ""))
	var instance := {
		"id": eid,
		"title": str(definition.get("title", eid)),
		"event_type": str(definition.get("event_type", "")),
		"district": district,
		"anchor_label": anchor_label,
		"world_position": world_pos,
		"time_remaining": float(definition.get("duration_seconds", 150.0)),
		"interaction_radius_m": float(definition.get("interaction_radius_m", 20.0)),
		"despawn_radius_m": float(definition.get("despawn_radius_m", 220.0)),
		"player_entered": false,
		"definition": definition,
	}
	active_events[eid] = instance
	event_triggered.emit(eid, definition, world_pos, district)
	return instance


func _tick_active_events(delta: float) -> void:
	if active_events.is_empty():
		return

	var expired_ids: Array[Dictionary] = []
	var has_player := _player != null and is_instance_valid(_player)
	var player_pos := _player.global_position if has_player else Vector3.ZERO

	for eid in active_events.keys():
		var instance: Dictionary = active_events[eid]
		instance["time_remaining"] = float(instance["time_remaining"]) - delta

		if has_player:
			var dist := player_pos.distance_to(instance["world_position"])
			if not bool(instance["player_entered"]) and dist <= float(instance["interaction_radius_m"]):
				instance["player_entered"] = true
				event_zone_entered.emit(str(eid), instance["world_position"])
			elif dist > float(instance["despawn_radius_m"]):
				expired_ids.append({"id": str(eid), "reason": "out_of_range"})
				continue

		if float(instance["time_remaining"]) <= 0.0:
			expired_ids.append({"id": str(eid), "reason": "time_expired"})

	for item in expired_ids:
		var eid := str(item["id"])
		if active_events.has(eid):
			var definition: Dictionary = active_events[eid]["definition"]
			active_events.erase(eid)
			_apply_cooldowns(eid, float(definition.get("cooldown_seconds", 180.0)) * 0.5)
			event_expired.emit(eid, str(item["reason"]))


func _tick_cooldowns(delta: float) -> void:
	if global_cooldown_remaining > 0.0:
		global_cooldown_remaining = maxf(0.0, global_cooldown_remaining - delta)
	if event_cooldowns.is_empty():
		return
	var finished: Array[String] = []
	for eid in event_cooldowns.keys():
		var rem := float(event_cooldowns[eid]) - delta
		if rem <= 0.0:
			finished.append(str(eid))
		else:
			event_cooldowns[eid] = rem
	for eid in finished:
		event_cooldowns.erase(eid)


func _apply_cooldowns(event_id: String, per_event_seconds: float) -> void:
	if per_event_seconds > 0.0:
		event_cooldowns[event_id] = per_event_seconds
	if global_cooldown_seconds > 0.0:
		global_cooldown_remaining = maxf(global_cooldown_remaining, global_cooldown_seconds)


func _matches_district(definition: Dictionary, norm_district: String) -> bool:
	var allowed: Array = definition.get("districts", [])
	if allowed.is_empty() or norm_district == "":
		return true
	for d in allowed:
		if normalize_district(str(d)) == norm_district:
			return true
	return false


func _find_nearest_anchor_in_range(definition: Dictionary, player_pos: Vector3, norm_district: String, max_radius: float) -> Dictionary:
	var anchors: Array = definition.get("anchor_points", [])
	var best: Dictionary = {}
	var best_dist := max_radius

	for anchor in anchors:
		if typeof(anchor) != TYPE_DICTIONARY:
			continue
		var anchor_district := normalize_district(str(anchor.get("district", norm_district)))
		if norm_district != "" and anchor_district != norm_district:
			continue
		var pos := latlon_to_world(float(anchor.get("lat", HARARE_ORIGIN_LAT)), float(anchor.get("lon", HARARE_ORIGIN_LON)))
		var dist := player_pos.distance_to(pos)
		if dist <= best_dist:
			best_dist = dist
			best = {
				"position": pos,
				"label": str(anchor.get("label", "Harare Street")),
				"district": anchor_district,
			}
	return best


func _pick_weighted_candidate(candidates: Array[Dictionary]) -> Dictionary:
	var total_weight := 0.0
	for item in candidates:
		total_weight += maxf(0.01, float(item["definition"].get("weight", 1.0)))
	var roll := _rng.randf_range(0.0, total_weight)
	var acc := 0.0
	for item in candidates:
		acc += maxf(0.01, float(item["definition"].get("weight", 1.0)))
		if roll <= acc:
			return item
	return candidates[candidates.size() - 1]


func _pick_weighted_definition(definitions: Array[Dictionary]) -> Dictionary:
	var total_weight := 0.0
	for entry in definitions:
		total_weight += maxf(0.01, float(entry.get("weight", 1.0)))
	var roll := _rng.randf_range(0.0, total_weight)
	var acc := 0.0
	for entry in definitions:
		acc += maxf(0.01, float(entry.get("weight", 1.0)))
		if roll <= acc:
			return entry
	return definitions[definitions.size() - 1]


func _compute_dynamic_spawn_position(player_pos: Vector3) -> Vector3:
	var angle := _rng.randf_range(0.0, TAU)
	var dist := _rng.randf_range(min_dynamic_spawn_distance_m, max_dynamic_spawn_distance_m)
	return player_pos + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)


func _get_current_heat_level() -> int:
	if _heat_manager != null and "heat_level" in _heat_manager:
		return int(_heat_manager.get("heat_level"))
	return 0


static func latlon_to_world(lat: float, lon: float) -> Vector3:
	var x := (lon - HARARE_ORIGIN_LON) * METERS_PER_DEG_LON
	var z := -(lat - HARARE_ORIGIN_LAT) * METERS_PER_DEG_LAT
	return Vector3(x, 0.0, z)

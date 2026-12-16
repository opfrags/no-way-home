class_name ProgressionManager extends Node
## P3-09: Player Progression, Perks & Lifetime Harare Stats Tracker (Godot 4.3).
## Tracks crew XP, levels, skill ranks (stealth, driving, gunplay, negotiation),
## unlockable perks from data/progression/skill_tree.json, and lifetime Harare stats.

signal xp_gained(character_id: String, amount: int, total_xp: int, source: String)
signal level_up(character_id: String, new_level: int, skill_points_available: int)
signal skill_rank_changed(character_id: String, skill_name: String, new_rank: int)
signal perk_unlocked(character_id: String, perk_id: String, perk_data: Dictionary)
signal stat_updated(stat_key: String, new_value: Variant)

const DEFAULT_SKILL_TREE_PATH: String = "res://data/progression/skill_tree.json"
const CREW_IDS: PackedStringArray = ["munashe", "tariro", "gary"]
const SKILL_CATEGORIES: PackedStringArray = ["stealth", "driving", "gunplay", "negotiation"]
const MAX_SKILL_RANK: int = 10
const DEFAULT_SKILL_XP_PER_RANK: int = 150

@export var skill_tree_path: String = DEFAULT_SKILL_TREE_PATH
@export var auto_load_on_ready: bool = true

var xp_curve: Dictionary = {
	"base_xp_per_level": 250,
	"level_scaling_factor": 1.35,
	"max_level": 20,
	"skill_points_per_level": 1,
}

## Maps perk_id -> perk definition Dictionary loaded from skill_tree.json.
var perk_catalog: Dictionary = {}

## Per-character progression state keyed by character_id ("munashe", "tariro", "gary").
var crew_progression: Dictionary = {}

## Lifetime Harare stats across the entire save profile.
var lifetime_stats: Dictionary = {
	"missions_cleared": 0,
	"heat_evaded": 0,
	"cash_earned": 0,
	"total_xp_earned": 0,
	"max_heat_level_evaded": 0,
	"perks_unlocked_count": 0,
	"completed_mission_ids": [],
}


func _ready() -> void:
	_init_default_crew_state()
	if auto_load_on_ready:
		load_skill_tree(skill_tree_path)


func _init_default_crew_state() -> void:
	crew_progression.clear()
	for char_id in CREW_IDS:
		var skills_dict: Dictionary = {}
		var skill_xp_dict: Dictionary = {}
		for skill_name in SKILL_CATEGORIES:
			skills_dict[skill_name] = 1
			skill_xp_dict[skill_name] = 0
		crew_progression[char_id] = {
			"xp": 0,
			"level": 1,
			"skill_points": 1,
			"skills": skills_dict,
			"skill_xp": skill_xp_dict,
			"unlocked_perks": [],
		}


## Loads perk definitions and XP curve settings from JSON.
func load_skill_tree(path: String = "") -> bool:
	var target_path: String = path if not path.is_empty() else skill_tree_path
	if not FileAccess.file_exists(target_path):
		push_warning("ProgressionManager: Skill tree file not found at '%s'." % target_path)
		return false

	var file := FileAccess.open(target_path, FileAccess.READ)
	if file == null:
		push_error("ProgressionManager: Failed to open '%s'." % target_path)
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ProgressionManager: Invalid JSON root in '%s'." % target_path)
		return false

	var data: Dictionary = parsed
	if data.has("xp_curve") and typeof(data["xp_curve"]) == TYPE_DICTIONARY:
		for key in data["xp_curve"].keys():
			xp_curve[key] = data["xp_curve"][key]

	perk_catalog.clear()
	var perks_list: Array = data.get("perks", [])
	for entry in perks_list:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var perk_id: String = str(entry.get("id", ""))
		if perk_id.is_empty():
			continue
		perk_catalog[perk_id] = entry.duplicate(true)

	return not perk_catalog.is_empty()


# ---------------------------------------------------------------------------
# XP & Leveling
# ---------------------------------------------------------------------------

## Returns the XP required to advance from `level` to `level + 1`.
func get_xp_for_next_level(level: int) -> int:
	var base_xp: float = float(xp_curve.get("base_xp_per_level", 250))
	var scale: float = float(xp_curve.get("level_scaling_factor", 1.35))
	var clamped_level: int = maxi(level, 1)
	return int(round(base_xp * pow(scale, float(clamped_level - 1))))


## Adds XP to a specific crew member, processing any level-ups automatically.
func add_xp(character_id: String, amount: int, source: String = "") -> int:
	if amount <= 0:
		return get_character_xp(character_id)
	var state: Dictionary = _ensure_character_state(character_id)
	state["xp"] = int(state["xp"]) + amount
	lifetime_stats["total_xp_earned"] = int(lifetime_stats.get("total_xp_earned", 0)) + amount
	stat_updated.emit("total_xp_earned", lifetime_stats["total_xp_earned"])

	xp_gained.emit(character_id, amount, int(state["xp"]), source)
	_process_level_ups(character_id, state)
	return int(state["xp"])


## Grants XP equally to all three Harare crew members (e.g., on heist completion).
func add_crew_xp(amount: int, source: String = "") -> void:
	if amount <= 0:
		return
	for char_id in CREW_IDS:
		add_xp(char_id, amount, source)


func _process_level_ups(character_id: String, state: Dictionary) -> void:
	var max_level: int = int(xp_curve.get("max_level", 20))
	var sp_per_level: int = int(xp_curve.get("skill_points_per_level", 1))
	var current_level: int = int(state["level"])

	while current_level < max_level:
		var threshold: int = _get_cumulative_xp_for_level(current_level + 1)
		if int(state["xp"]) < threshold:
			break
		current_level += 1
		state["level"] = current_level
		state["skill_points"] = int(state["skill_points"]) + sp_per_level
		level_up.emit(character_id, current_level, int(state["skill_points"]))


func _get_cumulative_xp_for_level(target_level: int) -> int:
	var total: int = 0
	for lvl in range(1, target_level):
		total += get_xp_for_next_level(lvl)
	return total


func get_character_xp(character_id: String) -> int:
	return int(_ensure_character_state(character_id).get("xp", 0))


func get_character_level(character_id: String) -> int:
	return int(_ensure_character_state(character_id).get("level", 1))


func get_skill_points(character_id: String) -> int:
	return int(_ensure_character_state(character_id).get("skill_points", 0))


# ---------------------------------------------------------------------------
# Crew Skills (stealth, driving, gunplay, negotiation)
# ---------------------------------------------------------------------------

## Adds practice XP to one of the four core skills and advances its rank when crossed.
func add_skill_xp(character_id: String, skill_name: String, amount: int) -> int:
	if amount <= 0 or not SKILL_CATEGORIES.has(skill_name):
		return get_skill_rank(character_id, skill_name)

	var state: Dictionary = _ensure_character_state(character_id)
	var skills_dict: Dictionary = state["skills"]
	var skill_xp_dict: Dictionary = state["skill_xp"]

	var current_rank: int = int(skills_dict.get(skill_name, 1))
	var new_xp: int = int(skill_xp_dict.get(skill_name, 0)) + amount
	skill_xp_dict[skill_name] = new_xp

	while current_rank < MAX_SKILL_RANK:
		var needed: int = current_rank * DEFAULT_SKILL_XP_PER_RANK
		if new_xp < needed:
			break
		new_xp -= needed
		current_rank += 1
		skills_dict[skill_name] = current_rank
		skill_xp_dict[skill_name] = new_xp
		skill_rank_changed.emit(character_id, skill_name, current_rank)

	return current_rank


## Directly increases a skill rank (e.g., from training or mission reward).
func set_skill_rank(character_id: String, skill_name: String, rank: int) -> int:
	if not SKILL_CATEGORIES.has(skill_name):
		return 0
	var state: Dictionary = _ensure_character_state(character_id)
	var clamped: int = clampi(rank, 1, MAX_SKILL_RANK)
	var prev: int = int(state["skills"].get(skill_name, 1))
	state["skills"][skill_name] = clamped
	if clamped != prev:
		skill_rank_changed.emit(character_id, skill_name, clamped)
	return clamped


func get_skill_rank(character_id: String, skill_name: String) -> int:
	if not SKILL_CATEGORIES.has(skill_name):
		return 0
	var state: Dictionary = _ensure_character_state(character_id)
	return int(state["skills"].get(skill_name, 1))


func get_all_skill_ranks(character_id: String) -> Dictionary:
	return _ensure_character_state(character_id)["skills"].duplicate(true)


# ---------------------------------------------------------------------------
# Skill Tree Perks
# ---------------------------------------------------------------------------

## Returns all perks defined for a specific crew member.
func get_character_perk_tree(character_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for perk_id in perk_catalog.keys():
		var perk: Dictionary = perk_catalog[perk_id]
		if str(perk.get("character_id", "")) == character_id:
			result.append(perk.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var tier_a: int = int(a.get("tier", 1))
		var tier_b: int = int(b.get("tier", 1))
		if tier_a == tier_b:
			return str(a.get("id", "")) < str(b.get("id", ""))
		return tier_a < tier_b
	)
	return result


func is_perk_unlocked(character_id: String, perk_id: String) -> bool:
	var unlocked: Array = _ensure_character_state(character_id).get("unlocked_perks", [])
	return unlocked.has(perk_id)


func get_unlocked_perks(character_id: String) -> Array[String]:
	var out: Array[String] = []
	for pid in _ensure_character_state(character_id).get("unlocked_perks", []):
		out.append(str(pid))
	return out


## Validates whether a crew member can unlock a perk and returns { "ok": bool, "reason": String }.
func can_unlock_perk(character_id: String, perk_id: String) -> Dictionary:
	if not perk_catalog.has(perk_id):
		return {"ok": false, "reason": "unknown_perk"}

	var perk: Dictionary = perk_catalog[perk_id]
	if str(perk.get("character_id", "")) != character_id:
		return {"ok": false, "reason": "wrong_character"}

	var state: Dictionary = _ensure_character_state(character_id)
	if state["unlocked_perks"].has(perk_id):
		return {"ok": false, "reason": "already_unlocked"}

	var req_level: int = int(perk.get("required_level", 1))
	if int(state["level"]) < req_level:
		return {"ok": false, "reason": "level_too_low"}

	var category: String = str(perk.get("category", ""))
	var req_rank: int = int(perk.get("required_skill_rank", 1))
	if SKILL_CATEGORIES.has(category) and get_skill_rank(character_id, category) < req_rank:
		return {"ok": false, "reason": "skill_rank_too_low"}

	var cost: int = int(perk.get("skill_point_cost", 1))
	if int(state["skill_points"]) < cost:
		return {"ok": false, "reason": "insufficient_skill_points"}

	var prereqs: Array = perk.get("prerequisites", [])
	for prereq_id in prereqs:
		if not state["unlocked_perks"].has(str(prereq_id)):
			return {"ok": false, "reason": "missing_prerequisite"}

	return {"ok": true, "reason": ""}


## Unlocks a perk for `character_id` if all requirements are met.
func unlock_perk(character_id: String, perk_id: String) -> bool:
	var check: Dictionary = can_unlock_perk(character_id, perk_id)
	if not bool(check.get("ok", false)):
		return false

	var perk: Dictionary = perk_catalog[perk_id]
	var state: Dictionary = _ensure_character_state(character_id)
	var cost: int = int(perk.get("skill_point_cost", 1))

	state["skill_points"] = maxi(0, int(state["skill_points"]) - cost)
	state["unlocked_perks"].append(perk_id)

	lifetime_stats["perks_unlocked_count"] = int(lifetime_stats.get("perks_unlocked_count", 0)) + 1
	stat_updated.emit("perks_unlocked_count", lifetime_stats["perks_unlocked_count"])
	perk_unlocked.emit(character_id, perk_id, perk.duplicate(true))
	return true


## Combines modifiers from all unlocked perks for `character_id`.
## Multiplier keys (ending in "_multiplier") combine multiplicatively; flat/additive keys sum.
func get_character_modifiers(character_id: String) -> Dictionary:
	var combined: Dictionary = {}
	for perk_id in get_unlocked_perks(character_id):
		if not perk_catalog.has(perk_id):
			continue
		var mods: Dictionary = perk_catalog[perk_id].get("modifiers", {})
		for key in mods.keys():
			var mod_key: String = str(key)
			var val: float = float(mods[key])
			if mod_key.ends_with("_multiplier"):
				combined[mod_key] = float(combined.get(mod_key, 1.0)) * val
			else:
				combined[mod_key] = float(combined.get(mod_key, 0.0)) + val
	return combined


func get_modifier_value(character_id: String, modifier_key: String, default_value: float = 1.0) -> float:
	var mods: Dictionary = get_character_modifiers(character_id)
	return float(mods.get(modifier_key, default_value))


# ---------------------------------------------------------------------------
# Lifetime Harare Stats
# ---------------------------------------------------------------------------

## Records a cleared Harare mission and optionally awards crew XP and cash.
func record_mission_cleared(mission_id: String = "", xp_reward: int = 0, cash_reward: int = 0) -> int:
	lifetime_stats["missions_cleared"] = int(lifetime_stats.get("missions_cleared", 0)) + 1
	if not mission_id.is_empty():
		var completed: Array = lifetime_stats.get("completed_mission_ids", [])
		if not completed.has(mission_id):
			completed.append(mission_id)
			lifetime_stats["completed_mission_ids"] = completed
	stat_updated.emit("missions_cleared", lifetime_stats["missions_cleared"])

	if xp_reward > 0:
		add_crew_xp(xp_reward, "mission:" + mission_id)
	if cash_reward > 0:
		record_cash_earned(cash_reward, "mission:" + mission_id)
	return int(lifetime_stats["missions_cleared"])


## Records a successful ZRP heat evasion and tracks peak heat level escaped.
func record_heat_evaded(heat_level: int = 1, xp_reward: int = 0, character_id: String = "") -> int:
	lifetime_stats["heat_evaded"] = int(lifetime_stats.get("heat_evaded", 0)) + 1
	stat_updated.emit("heat_evaded", lifetime_stats["heat_evaded"])

	var clamped_heat: int = maxi(heat_level, 1)
	if clamped_heat > int(lifetime_stats.get("max_heat_level_evaded", 0)):
		lifetime_stats["max_heat_level_evaded"] = clamped_heat
		stat_updated.emit("max_heat_level_evaded", clamped_heat)

	if xp_reward > 0:
		if not character_id.is_empty():
			add_xp(character_id, xp_reward, "heat_evaded")
		else:
			add_crew_xp(xp_reward, "heat_evaded")
	return int(lifetime_stats["heat_evaded"])


## Records lifetime Harare cash earned (positive amounts only).
func record_cash_earned(amount: int, _source: String = "") -> int:
	if amount <= 0:
		return int(lifetime_stats.get("cash_earned", 0))
	lifetime_stats["cash_earned"] = int(lifetime_stats.get("cash_earned", 0)) + amount
	stat_updated.emit("cash_earned", lifetime_stats["cash_earned"])
	return int(lifetime_stats["cash_earned"])


func increment_stat(stat_key: String, delta: int = 1) -> int:
	var updated: int = int(lifetime_stats.get(stat_key, 0)) + delta
	lifetime_stats[stat_key] = updated
	stat_updated.emit(stat_key, updated)
	return updated


func get_stat(stat_key: String, default_value: Variant = 0) -> Variant:
	return lifetime_stats.get(stat_key, default_value)


func get_lifetime_stats() -> Dictionary:
	return lifetime_stats.duplicate(true)


# ---------------------------------------------------------------------------
# Serialization & Reset
# ---------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"schema_version": "1.0.0",
		"crew_progression": crew_progression.duplicate(true),
		"lifetime_stats": lifetime_stats.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	_init_default_crew_state()
	if data.has("crew_progression") and typeof(data["crew_progression"]) == TYPE_DICTIONARY:
		var saved_crew: Dictionary = data["crew_progression"]
		for char_id in saved_crew.keys():
			if typeof(saved_crew[char_id]) != TYPE_DICTIONARY:
				continue
			var target: Dictionary = _ensure_character_state(str(char_id))
			var src: Dictionary = saved_crew[char_id]
			target["xp"] = int(src.get("xp", 0))
			target["level"] = maxi(1, int(src.get("level", 1)))
			target["skill_points"] = maxi(0, int(src.get("skill_points", 0)))
			if src.has("skills") and typeof(src["skills"]) == TYPE_DICTIONARY:
				for skill_name in SKILL_CATEGORIES:
					target["skills"][skill_name] = clampi(int(src["skills"].get(skill_name, 1)), 1, MAX_SKILL_RANK)
			if src.has("skill_xp") and typeof(src["skill_xp"]) == TYPE_DICTIONARY:
				for skill_name in SKILL_CATEGORIES:
					target["skill_xp"][skill_name] = maxi(0, int(src["skill_xp"].get(skill_name, 0)))
			if src.has("unlocked_perks") and typeof(src["unlocked_perks"]) == TYPE_ARRAY:
				target["unlocked_perks"] = src["unlocked_perks"].duplicate()

	if data.has("lifetime_stats") and typeof(data["lifetime_stats"]) == TYPE_DICTIONARY:
		var saved_stats: Dictionary = data["lifetime_stats"]
		for key in saved_stats.keys():
			lifetime_stats[key] = saved_stats[key]


func reset_progression() -> void:
	_init_default_crew_state()
	lifetime_stats = {
		"missions_cleared": 0,
		"heat_evaded": 0,
		"cash_earned": 0,
		"total_xp_earned": 0,
		"max_heat_level_evaded": 0,
		"perks_unlocked_count": 0,
		"completed_mission_ids": [],
	}


func _ensure_character_state(character_id: String) -> Dictionary:
	if not crew_progression.has(character_id):
		var skills_dict: Dictionary = {}
		var skill_xp_dict: Dictionary = {}
		for skill_name in SKILL_CATEGORIES:
			skills_dict[skill_name] = 1
			skill_xp_dict[skill_name] = 0
		crew_progression[character_id] = {
			"xp": 0,
			"level": 1,
			"skill_points": 1,
			"skills": skills_dict,
			"skill_xp": skill_xp_dict,
			"unlocked_perks": [],
		}
	return crew_progression[character_id]

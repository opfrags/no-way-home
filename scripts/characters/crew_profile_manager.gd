extends Node
class_name CrewProfileManager
## =============================================================================
## No Way Home — CrewProfileManager (SYS-14)
## Manages Munashe, Tariro, and Gary profiles, distinct perks (driving,
## hacking/lockpicking, negotiation/muscle), stamina/sprint modifiers,
## and active Harare outfit/disguise state.
## =============================================================================

signal profiles_loaded(character_ids: PackedStringArray)
signal active_character_synced(character_id: String)
signal stamina_changed(character_id: String, current: float, maximum: float, is_exhausted: bool)
signal outfit_changed(character_id: String, outfit_id: String, is_disguise: bool)
signal disguise_compromised(character_id: String, outfit_id: String, reason: String)
signal disguise_restored(character_id: String, outfit_id: String)

const DEFAULT_JSON_PATH := "res://data/characters/crew_profiles.json"

@export var profiles_json_path: String = DEFAULT_JSON_PATH
@export var auto_load_on_ready: bool = true
@export_range(0.05, 0.75, 0.05) var exhaustion_recovery_threshold: float = 0.25

var profiles: Dictionary = {}
var outfits_catalog: Dictionary = {}
var active_character_id: String = "munashe"

## Per-character runtime state dictionaries keyed by character_id.
var stamina_state: Dictionary = {}
var outfit_state: Dictionary = {}


func _ready() -> void:
	if auto_load_on_ready:
		load_profiles(profiles_json_path)


func load_profiles(json_path: String = "") -> int:
	var target_path := json_path if not json_path.is_empty() else profiles_json_path
	if not FileAccess.file_exists(target_path):
		push_warning("CrewProfileManager: JSON file not found at %s" % target_path)
		return 0

	var raw := FileAccess.get_file_as_string(target_path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("CrewProfileManager: Failed to parse %s as Dictionary." % target_path)
		return 0

	var loaded_profiles: Dictionary = parsed.get("profiles", {})
	var loaded_outfits: Dictionary = parsed.get("outfits", {})
	if loaded_profiles.is_empty():
		return 0

	profiles = loaded_profiles.duplicate(true)
	outfits_catalog = loaded_outfits.duplicate(true)
	stamina_state.clear()
	outfit_state.clear()

	var ids := PackedStringArray()
	for cid in profiles.keys():
		var char_id := str(cid)
		ids.append(char_id)
		_init_character_runtime_state(char_id)

	if not profiles.has(active_character_id) and ids.size() > 0:
		active_character_id = ids[0]

	profiles_loaded.emit(ids)
	return ids.size()


func _init_character_runtime_state(character_id: String) -> void:
	var profile: Dictionary = profiles.get(character_id, {})
	var max_stam := get_effective_max_stamina(character_id)
	stamina_state[character_id] = {
		"current": max_stam,
		"max": max_stam,
		"is_sprinting": false,
		"is_exhausted": false,
	}

	var default_outfit := str(profile.get("default_outfit_id", "street_casual_cbd"))
	var unlocked_raw: Array = profile.get("unlocked_outfits", [default_outfit])
	var unlocked: PackedStringArray = PackedStringArray()
	for oid in unlocked_raw:
		var s := str(oid)
		if not unlocked.has(s):
			unlocked.append(s)
	if not unlocked.has(default_outfit):
		unlocked.append(default_outfit)

	outfit_state[character_id] = {
		"outfit_id": default_outfit,
		"unlocked": unlocked,
		"is_compromised": false,
		"suspicion": 0.0,
	}


func bind_character_switcher(switcher: Node) -> void:
	if switcher == null:
		return
	if switcher.has_signal("active_character_changed"):
		var cb := Callable(self, "set_active_character")
		if not switcher.is_connected("active_character_changed", cb):
			switcher.connect("active_character_changed", cb)
	if switcher.has_method("get_active_character"):
		var current_id := str(switcher.call("get_active_character"))
		if profiles.has(current_id):
			set_active_character(current_id)


func set_active_character(character_id: String) -> bool:
	if not profiles.has(character_id):
		return false
	active_character_id = character_id
	active_character_synced.emit(character_id)
	return true


func _resolve_id(character_id: String) -> String:
	return active_character_id if character_id.is_empty() else character_id


func get_profile(character_id: String = "") -> Dictionary:
	var cid := _resolve_id(character_id)
	return profiles.get(cid, {})


func get_skill_value(character_id: String, skill_name: String) -> int:
	var profile := get_profile(character_id)
	var skills: Dictionary = profile.get("skills", {})
	return int(skills.get(skill_name, 0))


func get_perks(character_id: String = "") -> Array:
	var profile := get_profile(character_id)
	return profile.get("perks", [])


func has_perk(character_id: String, perk_id: String) -> bool:
	for perk in get_perks(character_id):
		if typeof(perk) == TYPE_DICTIONARY and str(perk.get("id", "")) == perk_id:
			return true
	return false


## Aggregates a modifier key across all perks on a character.
## Keys ending in "_multiplier" combine multiplicatively; all other numeric keys combine additively.
func get_perk_modifier(character_id: String, modifier_key: String, default_value: float = 1.0) -> float:
	var is_mult := modifier_key.ends_with("_multiplier")
	var acc := 1.0 if is_mult else 0.0
	var found := false
	for perk in get_perks(character_id):
		if typeof(perk) != TYPE_DICTIONARY:
			continue
		var mods: Dictionary = perk.get("modifiers", {})
		if mods.has(modifier_key):
			found = true
			var val := float(mods[modifier_key])
			if is_mult:
				acc *= val
			else:
				acc += val
	return acc if found else default_value


# -----------------------------------------------------------------------------
# Role & Domain Modifier Helpers (Driving / Hacking-Lockpicking / Negotiation-Muscle)
# -----------------------------------------------------------------------------

func get_driving_modifiers(character_id: String = "") -> Dictionary:
	var cid := _resolve_id(character_id)
	return {
		"driving_skill": get_skill_value(cid, "driving"),
		"engine_force_multiplier": get_perk_modifier(cid, "engine_force_multiplier", 1.0),
		"top_speed_multiplier": get_perk_modifier(cid, "top_speed_multiplier", 1.0),
		"steer_response_multiplier": get_perk_modifier(cid, "steer_response_multiplier", 1.0),
		"vehicle_damage_reduction": get_perk_modifier(cid, "vehicle_damage_reduction", 0.0),
		"offroad_grip_bonus": get_perk_modifier(cid, "offroad_grip_bonus", 0.0),
		"zrp_evasion_cooldown_multiplier": get_perk_modifier(cid, "zrp_evasion_cooldown_multiplier", 1.0),
	}


func get_hacking_lockpicking_modifiers(character_id: String = "") -> Dictionary:
	var cid := _resolve_id(character_id)
	return {
		"hacking_skill": get_skill_value(cid, "hacking"),
		"lockpicking_skill": get_skill_value(cid, "lockpicking"),
		"hack_speed_multiplier": get_perk_modifier(cid, "hack_speed_multiplier", 1.0),
		"alarm_delay_seconds": get_perk_modifier(cid, "alarm_delay_seconds", 0.0),
		"keycard_bypass_chance": get_perk_modifier(cid, "keycard_bypass_chance", 0.0),
		"lockpick_speed_multiplier": get_perk_modifier(cid, "lockpick_speed_multiplier", 1.0),
		"lockpick_noise_multiplier": get_perk_modifier(cid, "lockpick_noise_multiplier", 1.0),
		"locked_doorway_breach_bonus": get_perk_modifier(cid, "locked_doorway_breach_bonus", 0.0),
	}


func get_negotiation_muscle_modifiers(character_id: String = "") -> Dictionary:
	var cid := _resolve_id(character_id)
	var base_stats: Dictionary = get_profile(cid).get("base_stats", {})
	var base_carry := float(base_stats.get("carry_capacity_kg", 30.0))
	return {
		"negotiation_skill": get_skill_value(cid, "negotiation"),
		"muscle_skill": get_skill_value(cid, "muscle"),
		"bribe_cost_multiplier": get_perk_modifier(cid, "bribe_cost_multiplier", 1.0),
		"vendor_discount_multiplier": get_perk_modifier(cid, "vendor_discount_multiplier", 1.0),
		"dialogue_persuasion_bonus": get_perk_modifier(cid, "dialogue_persuasion_bonus", 0.0),
		"melee_damage_multiplier": get_perk_modifier(cid, "melee_damage_multiplier", 1.0),
		"breach_force_multiplier": get_perk_modifier(cid, "breach_force_multiplier", 1.0),
		"carry_capacity_kg": base_carry + get_perk_modifier(cid, "carry_capacity_bonus_kg", 0.0),
		"revive_speed_multiplier": get_perk_modifier(cid, "revive_speed_multiplier", 1.0),
		"damage_resistance": get_perk_modifier(cid, "damage_resistance", 0.0),
	}


# -----------------------------------------------------------------------------
# Stamina & Sprint Modifier System
# -----------------------------------------------------------------------------

func get_effective_max_stamina(character_id: String = "") -> float:
	var cid := _resolve_id(character_id)
	var base_stats: Dictionary = get_profile(cid).get("base_stats", {})
	var base_max := float(base_stats.get("max_stamina", 100.0))
	return base_max + get_perk_modifier(cid, "max_stamina_bonus", 0.0)


func get_sprint_speed_multiplier(character_id: String = "") -> float:
	var cid := _resolve_id(character_id)
	if not can_sprint(cid):
		return 1.0
	var base_stats: Dictionary = get_profile(cid).get("base_stats", {})
	var base_sprint := float(base_stats.get("sprint_speed_multiplier", 1.35))
	var outfit_mult := float(get_active_outfit(cid).get("sprint_speed_multiplier", 1.0))
	return base_sprint * outfit_mult


func get_sprint_drain_per_sec(character_id: String = "") -> float:
	var cid := _resolve_id(character_id)
	var base_stats: Dictionary = get_profile(cid).get("base_stats", {})
	var base_drain := float(base_stats.get("sprint_drain_per_sec", 15.0))
	var perk_mult := get_perk_modifier(cid, "sprint_drain_multiplier", 1.0)
	var outfit_mult := float(get_active_outfit(cid).get("stamina_drain_multiplier", 1.0))
	return base_drain * perk_mult * outfit_mult


func get_stamina_regen_per_sec(character_id: String = "") -> float:
	var cid := _resolve_id(character_id)
	var base_stats: Dictionary = get_profile(cid).get("base_stats", {})
	var base_regen := float(base_stats.get("stamina_regen_per_sec", 16.0))
	return base_regen * get_perk_modifier(cid, "stamina_regen_multiplier", 1.0)


func can_sprint(character_id: String = "") -> bool:
	var cid := _resolve_id(character_id)
	if not stamina_state.has(cid):
		return false
	var st: Dictionary = stamina_state[cid]
	return (not bool(st["is_exhausted"])) and float(st["current"]) > 0.0


func get_stamina_ratio(character_id: String = "") -> float:
	var cid := _resolve_id(character_id)
	if not stamina_state.has(cid):
		return 1.0
	var st: Dictionary = stamina_state[cid]
	var max_s := maxf(1.0, float(st["max"]))
	return clampf(float(st["current"]) / max_s, 0.0, 1.0)


func update_stamina(character_id: String, delta: float, wants_sprint: bool) -> float:
	var cid := _resolve_id(character_id)
	if not stamina_state.has(cid) or delta <= 0.0:
		return 0.0

	var st: Dictionary = stamina_state[cid]
	var max_s := get_effective_max_stamina(cid)
	st["max"] = max_s

	var current := float(st["current"])
	var exhausted := bool(st["is_exhausted"])
	var sprinting := wants_sprint and (not exhausted) and current > 0.0

	if sprinting:
		current = maxf(0.0, current - get_sprint_drain_per_sec(cid) * delta)
		if current <= 0.0:
			exhausted = true
			sprinting = false
	else:
		current = minf(max_s, current + get_stamina_regen_per_sec(cid) * delta)
		if exhausted and current >= max_s * exhaustion_recovery_threshold:
			exhausted = false

	var changed := (not is_equal_approx(current, float(st["current"]))) or (exhausted != bool(st["is_exhausted"]))
	st["current"] = current
	st["is_sprinting"] = sprinting
	st["is_exhausted"] = exhausted
	stamina_state[cid] = st

	if changed:
		stamina_changed.emit(cid, current, max_s, exhausted)
	return current


func restore_stamina(character_id: String, amount: float) -> float:
	var cid := _resolve_id(character_id)
	if not stamina_state.has(cid) or amount <= 0.0:
		return 0.0
	var st: Dictionary = stamina_state[cid]
	var max_s := get_effective_max_stamina(cid)
	var current := minf(max_s, float(st["current"]) + amount)
	var exhausted := bool(st["is_exhausted"]) and current < max_s * exhaustion_recovery_threshold
	st["current"] = current
	st["max"] = max_s
	st["is_exhausted"] = exhausted
	stamina_state[cid] = st
	stamina_changed.emit(cid, current, max_s, exhausted)
	return current


# -----------------------------------------------------------------------------
# Harare Outfit & Disguise State System
# -----------------------------------------------------------------------------

func get_active_outfit_id(character_id: String = "") -> String:
	var cid := _resolve_id(character_id)
	var st: Dictionary = outfit_state.get(cid, {})
	return str(st.get("outfit_id", "street_casual_cbd"))


func get_active_outfit(character_id: String = "") -> Dictionary:
	var oid := get_active_outfit_id(character_id)
	return outfits_catalog.get(oid, {})


func unlock_outfit(character_id: String, outfit_id: String) -> bool:
	var cid := _resolve_id(character_id)
	if not outfit_state.has(cid) or not outfits_catalog.has(outfit_id):
		return false
	var outfit: Dictionary = outfits_catalog[outfit_id]
	var allowed: Array = outfit.get("allowed_characters", [])
	if not allowed.is_empty() and not allowed.has(cid):
		return false
	var st: Dictionary = outfit_state[cid]
	var unlocked: PackedStringArray = st["unlocked"]
	if not unlocked.has(outfit_id):
		unlocked.append(outfit_id)
		st["unlocked"] = unlocked
		outfit_state[cid] = st
	return true


func equip_outfit(character_id: String, outfit_id: String, force_unlock: bool = false) -> bool:
	var cid := _resolve_id(character_id)
	if not outfit_state.has(cid) or not outfits_catalog.has(outfit_id):
		return false
	var outfit: Dictionary = outfits_catalog[outfit_id]
	var allowed: Array = outfit.get("allowed_characters", [])
	if not allowed.is_empty() and not allowed.has(cid):
		return false

	var st: Dictionary = outfit_state[cid]
	var unlocked: PackedStringArray = st["unlocked"]
	if not unlocked.has(outfit_id):
		if force_unlock:
			unlocked.append(outfit_id)
			st["unlocked"] = unlocked
		else:
			return false

	st["outfit_id"] = outfit_id
	st["is_compromised"] = false
	st["suspicion"] = 0.0
	outfit_state[cid] = st
	outfit_changed.emit(cid, outfit_id, bool(outfit.get("is_disguise", false)))
	return true


func is_disguised(character_id: String = "") -> bool:
	var cid := _resolve_id(character_id)
	if not outfit_state.has(cid):
		return false
	var st: Dictionary = outfit_state[cid]
	if bool(st.get("is_compromised", false)):
		return false
	return bool(get_active_outfit(cid).get("is_disguise", false))


func has_zone_access(character_id: String, zone_id: String) -> bool:
	var cid := _resolve_id(character_id)
	if not is_disguised(cid):
		return false
	var zones: Array = get_active_outfit(cid).get("restricted_zones", [])
	return zones.has(zone_id)


func get_detection_radius_multiplier(character_id: String = "") -> float:
	var cid := _resolve_id(character_id)
	if not is_disguised(cid):
		return 1.0
	return float(get_active_outfit(cid).get("detection_radius_multiplier", 1.0))


func get_heat_cooldown_multiplier(character_id: String = "") -> float:
	var cid := _resolve_id(character_id)
	var perk_mult := get_perk_modifier(cid, "zrp_evasion_cooldown_multiplier", 1.0)
	var outfit_mult := 1.0
	if is_disguised(cid):
		outfit_mult = float(get_active_outfit(cid).get("heat_cooldown_multiplier", 1.0))
	return perk_mult * outfit_mult


func add_disguise_suspicion(character_id: String, amount: float, reason: String = "suspicious_action") -> float:
	var cid := _resolve_id(character_id)
	if not is_disguised(cid) or amount <= 0.0:
		return 0.0
	var st: Dictionary = outfit_state[cid]
	var rate_mult := get_perk_modifier(cid, "disguise_suspicion_rate_multiplier", 1.0)
	var next_suspicion := clampf(float(st["suspicion"]) + (amount * rate_mult), 0.0, 100.0)
	st["suspicion"] = next_suspicion
	outfit_state[cid] = st
	if next_suspicion >= 100.0:
		compromise_disguise(cid, reason)
	return next_suspicion


## Marks the character's current disguise as blown and returns the ZRP heat penalty stars.
func compromise_disguise(character_id: String, reason: String = "spotted") -> int:
	var cid := _resolve_id(character_id)
	if not outfit_state.has(cid):
		return 0
	var outfit := get_active_outfit(cid)
	if not bool(outfit.get("is_disguise", false)):
		return 0
	var st: Dictionary = outfit_state[cid]
	if bool(st.get("is_compromised", false)):
		return 0
	st["is_compromised"] = true
	st["suspicion"] = 100.0
	outfit_state[cid] = st
	disguise_compromised.emit(cid, str(st["outfit_id"]), reason)
	return int(outfit.get("compromised_heat_penalty", 1))


func clear_disguise_compromise(character_id: String) -> void:
	var cid := _resolve_id(character_id)
	if not outfit_state.has(cid):
		return
	var st: Dictionary = outfit_state[cid]
	if bool(st.get("is_compromised", false)) or float(st.get("suspicion", 0.0)) > 0.0:
		st["is_compromised"] = false
		st["suspicion"] = 0.0
		outfit_state[cid] = st
		disguise_restored.emit(cid, str(st["outfit_id"]))


# -----------------------------------------------------------------------------
# Save / Load State Serialization
# -----------------------------------------------------------------------------

func to_save_dict() -> Dictionary:
	var saved_outfits: Dictionary = {}
	for cid in outfit_state.keys():
		var st: Dictionary = outfit_state[cid]
		saved_outfits[cid] = {
			"outfit_id": st["outfit_id"],
			"unlocked": Array(st["unlocked"]),
			"is_compromised": st["is_compromised"],
			"suspicion": st["suspicion"],
		}
	return {
		"active_character_id": active_character_id,
		"stamina_state": stamina_state.duplicate(true),
		"outfit_state": saved_outfits,
	}


func load_save_dict(data: Dictionary) -> void:
	if data.has("active_character_id") and profiles.has(str(data["active_character_id"])):
		active_character_id = str(data["active_character_id"])
	var saved_stam: Dictionary = data.get("stamina_state", {})
	for cid in saved_stam.keys():
		if stamina_state.has(cid):
			stamina_state[cid] = saved_stam[cid].duplicate(true)
	var saved_outfits: Dictionary = data.get("outfit_state", {})
	for cid in saved_outfits.keys():
		if outfit_state.has(cid):
			var entry: Dictionary = saved_outfits[cid]
			var unlocked := PackedStringArray()
			for oid in entry.get("unlocked", []):
				unlocked.append(str(oid))
			outfit_state[cid] = {
				"outfit_id": str(entry.get("outfit_id", "street_casual_cbd")),
				"unlocked": unlocked,
				"is_compromised": bool(entry.get("is_compromised", false)),
				"suspicion": float(entry.get("suspicion", 0.0)),
			}

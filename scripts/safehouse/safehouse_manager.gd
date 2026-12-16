class_name SafehouseManager
extends Node
## =============================================================================
## No Way Home — SafehouseManager (P3-06)
## Manages unlocked Harare safehouses (Ridgeway, Avondale, Borrowdale),
## weapon locker upgrades, rest/advance time-of-day, and fast-travel between
## unlocked safehouses.
## =============================================================================

enum TimeOfDayPhase {
	DAWN,
	MORNING,
	AFTERNOON,
	DUSK,
	NIGHT,
}

signal safehouse_unlocked(safehouse_id: String, cost_usd: int)
signal active_safehouse_changed(new_safehouse_id: String, previous_safehouse_id: String)
signal weapon_locker_upgraded(new_tier: int, tier_name: String, cost_usd: int)
signal weapon_locker_updated(stored_weapons: Array[String], capacity: int)
signal time_advanced(previous_hour: float, new_hour: float, current_day: int, phase_name: String)
signal player_rested(safehouse_id: String, hours_rested: float, new_hour: float, current_day: int)
signal fast_travel_started(from_safehouse_id: String, to_safehouse_id: String, travel_hours: float)
signal fast_travel_completed(from_safehouse_id: String, to_safehouse_id: String, destination_position: Vector3)
signal safehouse_action_failed(action: String, reason: String)

const MAX_WEAPON_LOCKER_TIER: int = 3

const SAFEHOUSE_CATALOG: Dictionary = {
	"ridgeway": {
		"id": "ridgeway",
		"display_name": "Ridgeway Safehouse",
		"district": "Ridgeway",
		"description": "Modest brick cottage tucked off Enterprise Road. Starting crew hideout.",
		"unlock_cost_usd": 0,
		"unlocked_by_default": true,
		"scene_path": "res://scenes/safehouse/ridgeway_safehouse.tscn",
		"world_position": Vector3(120.0, 0.0, -85.0),
		"rest_heat_reduction": 2,
		"stash_bonus_usd": 0,
	},
	"avondale": {
		"id": "avondale",
		"display_name": "Avondale Flat",
		"district": "Avondale",
		"description": "Upper-floor apartment near Avondale Shopping Centre with quick arterial access.",
		"unlock_cost_usd": 1200,
		"unlocked_by_default": false,
		"scene_path": "res://scenes/safehouse/avondale_safehouse.tscn",
		"world_position": Vector3(-240.0, 0.0, 190.0),
		"rest_heat_reduction": 3,
		"stash_bonus_usd": 5000,
	},
	"borrowdale": {
		"id": "borrowdale",
		"display_name": "Borrowdale Compound",
		"district": "Borrowdale",
		"description": "Walled northern-suburb villa with dual-bay garage and reinforced armory room.",
		"unlock_cost_usd": 3500,
		"unlocked_by_default": false,
		"scene_path": "res://scenes/safehouse/borrowdale_safehouse.tscn",
		"world_position": Vector3(640.0, 0.0, 520.0),
		"rest_heat_reduction": 5,
		"stash_bonus_usd": 25000,
	},
}

const WEAPON_LOCKER_TIERS: Array[Dictionary] = [
	{
		"tier": 0,
		"name": "Basic Footlocker",
		"upgrade_cost_usd": 0,
		"weapon_slots": 4,
		"ammo_reserve_multiplier": 1.0,
		"armor_refill_enabled": false,
		"mod_bench_unlocked": false,
	},
	{
		"tier": 1,
		"name": "Reinforced Steel Rack",
		"upgrade_cost_usd": 650,
		"weapon_slots": 8,
		"ammo_reserve_multiplier": 1.25,
		"armor_refill_enabled": true,
		"mod_bench_unlocked": false,
	},
	{
		"tier": 2,
		"name": "Tactical Crew Armory",
		"upgrade_cost_usd": 1800,
		"weapon_slots": 14,
		"ammo_reserve_multiplier": 1.5,
		"armor_refill_enabled": true,
		"mod_bench_unlocked": true,
	},
	{
		"tier": 3,
		"name": "Highveld Black-Market Vault",
		"upgrade_cost_usd": 4200,
		"weapon_slots": 24,
		"ammo_reserve_multiplier": 2.0,
		"armor_refill_enabled": true,
		"mod_bench_unlocked": true,
	},
]

const PHASE_START_HOURS: Dictionary = {
	TimeOfDayPhase.DAWN: 6.0,
	TimeOfDayPhase.MORNING: 9.0,
	TimeOfDayPhase.AFTERNOON: 13.0,
	TimeOfDayPhase.DUSK: 18.0,
	TimeOfDayPhase.NIGHT: 21.0,
}

@export_group("Safehouse State")
@export var active_safehouse_id: String = "ridgeway"
@export var max_fast_travel_heat_level: int = 1
@export var fast_travel_speed_units_per_hour: float = 1200.0
@export var min_fast_travel_hours: float = 0.25
@export var max_fast_travel_hours: float = 1.5

@export_group("Time of Day")
@export_range(0.0, 23.99, 0.25) var current_hour: float = 8.0
@export var current_day: int = 1
@export var default_rest_hours: float = 6.0

@export_group("Scene & System Hooks")
@export var economy_manager: Node = null
@export var zrp_heat_manager: Node = null
@export var weather_manager: Node = null
@export var time_controller: Node = null
@export var default_spawn_marker_path: NodePath = NodePath("")
@export var fast_travel_arrival_marker_path: NodePath = NodePath("")
@export var fallback_usd_balance: int = 2000

var unlocked_safehouses: Dictionary = {}
var weapon_locker_tier: int = 0
var stored_weapons: Array[String] = []


func _ready() -> void:
	_initialize_defaults()
	_resolve_scene_hooks()


func _initialize_defaults() -> void:
	if unlocked_safehouses.is_empty():
		for safehouse_id in SAFEHOUSE_CATALOG.keys():
			var cfg: Dictionary = SAFEHOUSE_CATALOG[safehouse_id]
			unlocked_safehouses[safehouse_id] = bool(cfg.get("unlocked_by_default", false))
	if not is_safehouse_unlocked(active_safehouse_id):
		active_safehouse_id = "ridgeway"
		unlocked_safehouses["ridgeway"] = true


func _resolve_scene_hooks() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	if economy_manager == null:
		economy_manager = tree.root.find_child("HarareEconomyManager", true, false)
	if zrp_heat_manager == null:
		zrp_heat_manager = tree.root.find_child("ZRPHeatManager", true, false)
	if weather_manager == null:
		weather_manager = tree.root.find_child("HarareWeatherManager", true, false)


# =============================================================================
# Safehouse Registry & Unlocking
# =============================================================================

func get_safehouse_info(safehouse_id: String) -> Dictionary:
	var key := safehouse_id.strip_edges().to_lower()
	if not SAFEHOUSE_CATALOG.has(key):
		return {}
	var info: Dictionary = SAFEHOUSE_CATALOG[key].duplicate(true)
	info["unlocked"] = is_safehouse_unlocked(key)
	info["is_active"] = (key == active_safehouse_id)
	return info


func get_all_safehouses() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key in SAFEHOUSE_CATALOG.keys():
		result.append(get_safehouse_info(key))
	return result


func get_unlocked_safehouse_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in SAFEHOUSE_CATALOG.keys():
		if is_safehouse_unlocked(key):
			ids.append(key)
	return ids


func is_safehouse_unlocked(safehouse_id: String) -> bool:
	var key := safehouse_id.strip_edges().to_lower()
	return bool(unlocked_safehouses.get(key, false))


func unlock_safehouse(safehouse_id: String, bypass_cost: bool = false) -> bool:
	var key := safehouse_id.strip_edges().to_lower()
	if not SAFEHOUSE_CATALOG.has(key):
		safehouse_action_failed.emit("unlock_safehouse", "Unknown safehouse: %s" % safehouse_id)
		return false

	if is_safehouse_unlocked(key):
		safehouse_action_failed.emit("unlock_safehouse", "Safehouse already unlocked: %s" % key)
		return false

	var cost_usd: int = 0 if bypass_cost else int(SAFEHOUSE_CATALOG[key].get("unlock_cost_usd", 0))
	if cost_usd > 0 and not _charge_usd(cost_usd, "unlock_safehouse_%s" % key):
		safehouse_action_failed.emit("unlock_safehouse", "Insufficient USD (requires $%d)." % cost_usd)
		return false

	unlocked_safehouses[key] = true
	safehouse_unlocked.emit(key, cost_usd)
	return true


func set_active_safehouse(safehouse_id: String) -> bool:
	var key := safehouse_id.strip_edges().to_lower()
	if not is_safehouse_unlocked(key):
		safehouse_action_failed.emit("set_active_safehouse", "Safehouse is locked or invalid: %s" % safehouse_id)
		return false
	var previous := active_safehouse_id
	active_safehouse_id = key
	if previous != key:
		active_safehouse_changed.emit(key, previous)
	return true


# =============================================================================
# Weapon Locker Upgrades & Storage
# =============================================================================

func get_weapon_locker_info() -> Dictionary:
	var clamped_tier := clampi(weapon_locker_tier, 0, MAX_WEAPON_LOCKER_TIER)
	var tier_cfg: Dictionary = WEAPON_LOCKER_TIERS[clamped_tier].duplicate(true)
	tier_cfg["stored_count"] = stored_weapons.size()
	tier_cfg["stored_weapons"] = stored_weapons.duplicate()
	tier_cfg["can_upgrade"] = clamped_tier < MAX_WEAPON_LOCKER_TIER
	tier_cfg["next_upgrade_cost_usd"] = get_next_weapon_locker_upgrade_cost()
	return tier_cfg


func get_next_weapon_locker_upgrade_cost() -> int:
	if weapon_locker_tier >= MAX_WEAPON_LOCKER_TIER:
		return -1
	return int(WEAPON_LOCKER_TIERS[weapon_locker_tier + 1].get("upgrade_cost_usd", 0))


func get_weapon_locker_capacity() -> int:
	var clamped_tier := clampi(weapon_locker_tier, 0, MAX_WEAPON_LOCKER_TIER)
	return int(WEAPON_LOCKER_TIERS[clamped_tier].get("weapon_slots", 4))


func upgrade_weapon_locker(bypass_cost: bool = false) -> bool:
	if weapon_locker_tier >= MAX_WEAPON_LOCKER_TIER:
		safehouse_action_failed.emit("upgrade_weapon_locker", "Weapon locker is already at max tier.")
		return false

	var next_tier := weapon_locker_tier + 1
	var next_cfg: Dictionary = WEAPON_LOCKER_TIERS[next_tier]
	var cost_usd: int = 0 if bypass_cost else int(next_cfg.get("upgrade_cost_usd", 0))

	if cost_usd > 0 and not _charge_usd(cost_usd, "weapon_locker_tier_%d" % next_tier):
		safehouse_action_failed.emit("upgrade_weapon_locker", "Insufficient USD (requires $%d)." % cost_usd)
		return false

	weapon_locker_tier = next_tier
	weapon_locker_upgraded.emit(weapon_locker_tier, str(next_cfg.get("name", "")), cost_usd)
	weapon_locker_updated.emit(stored_weapons.duplicate(), get_weapon_locker_capacity())
	return true


func store_weapon(weapon_id: String) -> bool:
	var clean_id := weapon_id.strip_edges()
	if clean_id.is_empty():
		safehouse_action_failed.emit("store_weapon", "Weapon ID cannot be empty.")
		return false
	if stored_weapons.size() >= get_weapon_locker_capacity():
		safehouse_action_failed.emit("store_weapon", "Weapon locker is full (upgrade locker for more slots).")
		return false
	stored_weapons.append(clean_id)
	weapon_locker_updated.emit(stored_weapons.duplicate(), get_weapon_locker_capacity())
	return true


func retrieve_weapon(weapon_id: String) -> bool:
	var idx := stored_weapons.find(weapon_id.strip_edges())
	if idx == -1:
		safehouse_action_failed.emit("retrieve_weapon", "Weapon not found in locker: %s" % weapon_id)
		return false
	stored_weapons.remove_at(idx)
	weapon_locker_updated.emit(stored_weapons.duplicate(), get_weapon_locker_capacity())
	return true


# =============================================================================
# Rest & Time-of-Day Advancement
# =============================================================================

func get_time_of_day_phase(hour: float = -1.0) -> TimeOfDayPhase:
	var h := fposmod(current_hour if hour < 0.0 else hour, 24.0)
	if h >= 5.0 and h < 8.0:
		return TimeOfDayPhase.DAWN
	if h >= 8.0 and h < 12.0:
		return TimeOfDayPhase.MORNING
	if h >= 12.0 and h < 17.5:
		return TimeOfDayPhase.AFTERNOON
	if h >= 17.5 and h < 20.0:
		return TimeOfDayPhase.DUSK
	return TimeOfDayPhase.NIGHT


func get_time_of_day_phase_name(hour: float = -1.0) -> String:
	match get_time_of_day_phase(hour):
		TimeOfDayPhase.DAWN:
			return "Dawn"
		TimeOfDayPhase.MORNING:
			return "Morning"
		TimeOfDayPhase.AFTERNOON:
			return "Afternoon"
		TimeOfDayPhase.DUSK:
			return "Dusk"
		_:
			return "Night"


func get_formatted_clock() -> String:
	var total_minutes := int(round(fposmod(current_hour, 24.0) * 60.0)) % (24 * 60)
	var hh := total_minutes / 60
	var mm := total_minutes % 60
	return "%02d:%02d" % [hh, mm]


func advance_time_of_day(hours: float) -> Dictionary:
	var clamped_hours := maxf(0.0, hours)
	var previous_hour := current_hour
	var total_hours := current_hour + clamped_hours
	var days_passed := int(floor(total_hours / 24.0))
	current_day += days_passed
	current_hour = fposmod(total_hours, 24.0)

	var phase_name := get_time_of_day_phase_name()
	_sync_external_time_systems()
	time_advanced.emit(previous_hour, current_hour, current_day, phase_name)

	return {
		"previous_hour": previous_hour,
		"new_hour": current_hour,
		"current_day": current_day,
		"days_passed": days_passed,
		"phase": phase_name,
		"clock": get_formatted_clock(),
	}


func rest_and_advance_time(hours: float = -1.0, crew_nodes: Array = []) -> Dictionary:
	var rest_hours := default_rest_hours if hours <= 0.0 else clampf(hours, 1.0, 24.0)
	var time_result := advance_time_of_day(rest_hours)

	var healed_count := _restore_crew_health(crew_nodes)
	var heat_reduced := _cool_down_zrp_heat(active_safehouse_id)

	player_rested.emit(active_safehouse_id, rest_hours, current_hour, current_day)
	time_result["safehouse_id"] = active_safehouse_id
	time_result["hours_rested"] = rest_hours
	time_result["healed_count"] = healed_count
	time_result["heat_reduced"] = heat_reduced
	return time_result


func rest_until_phase(target_phase: TimeOfDayPhase, crew_nodes: Array = []) -> Dictionary:
	var target_hour: float = float(PHASE_START_HOURS.get(target_phase, 6.0))
	var delta_hours := fposmod(target_hour - current_hour, 24.0)
	if delta_hours < 1.0:
		delta_hours += 24.0
	return rest_and_advance_time(delta_hours, crew_nodes)


# =============================================================================
# Fast-Travel Between Unlocked Safehouses
# =============================================================================

func can_fast_travel(target_safehouse_id: String) -> Dictionary:
	var key := target_safehouse_id.strip_edges().to_lower()
	if not SAFEHOUSE_CATALOG.has(key):
		return {"allowed": false, "reason": "Unknown safehouse destination: %s" % target_safehouse_id}
	if not is_safehouse_unlocked(key):
		return {"allowed": false, "reason": "Safehouse is still locked: %s" % SAFEHOUSE_CATALOG[key]["display_name"]}
	if key == active_safehouse_id:
		return {"allowed": false, "reason": "Already at %s." % SAFEHOUSE_CATALOG[key]["display_name"]}

	var current_heat := _get_current_zrp_heat()
	if current_heat > max_fast_travel_heat_level:
		return {
			"allowed": false,
			"reason": "ZRP heat too high (%d/%d) to fast-travel." % [current_heat, max_fast_travel_heat_level],
		}

	return {"allowed": true, "reason": ""}


func estimate_fast_travel_hours(from_id: String, to_id: String) -> float:
	var from_key := from_id.strip_edges().to_lower()
	var to_key := to_id.strip_edges().to_lower()
	if not SAFEHOUSE_CATALOG.has(from_key) or not SAFEHOUSE_CATALOG.has(to_key):
		return min_fast_travel_hours
	var pos_a: Vector3 = SAFEHOUSE_CATALOG[from_key]["world_position"]
	var pos_b: Vector3 = SAFEHOUSE_CATALOG[to_key]["world_position"]
	var distance := pos_a.distance_to(pos_b)
	var hours := distance / maxf(1.0, fast_travel_speed_units_per_hour)
	return clampf(hours, min_fast_travel_hours, max_fast_travel_hours)


func fast_travel_to(target_safehouse_id: String, traveler: Node3D = null, load_target_scene: bool = false) -> bool:
	var check := can_fast_travel(target_safehouse_id)
	if not bool(check.get("allowed", false)):
		safehouse_action_failed.emit("fast_travel", str(check.get("reason", "Fast-travel blocked.")))
		return false

	var from_id := active_safehouse_id
	var to_id := target_safehouse_id.strip_edges().to_lower()
	var travel_hours := estimate_fast_travel_hours(from_id, to_id)

	fast_travel_started.emit(from_id, to_id, travel_hours)
	advance_time_of_day(travel_hours)

	active_safehouse_id = to_id
	active_safehouse_changed.emit(to_id, from_id)

	var destination_pos: Vector3 = SAFEHOUSE_CATALOG[to_id]["world_position"]
	var arrival_marker := _get_arrival_marker()
	if arrival_marker != null and not load_target_scene:
		destination_pos = arrival_marker.global_position

	if is_instance_valid(traveler):
		traveler.global_position = destination_pos

	fast_travel_completed.emit(from_id, to_id, destination_pos)

	if load_target_scene:
		var target_scene_path: String = str(SAFEHOUSE_CATALOG[to_id].get("scene_path", ""))
		if not target_scene_path.is_empty() and ResourceLoader.exists(target_scene_path) and get_tree() != null:
			get_tree().change_scene_to_file(target_scene_path)

	return true


func get_spawn_position(use_fast_travel_marker: bool = false) -> Vector3:
	if use_fast_travel_marker:
		var ft_marker := _get_arrival_marker()
		if ft_marker != null:
			return ft_marker.global_position
	var default_marker := _get_default_spawn_marker()
	if default_marker != null:
		return default_marker.global_position
	var info := get_safehouse_info(active_safehouse_id)
	return info.get("world_position", Vector3.ZERO)


# =============================================================================
# Save / Load Serialization
# =============================================================================

func serialize_state() -> Dictionary:
	return {
		"active_safehouse_id": active_safehouse_id,
		"unlocked_safehouses": unlocked_safehouses.duplicate(true),
		"weapon_locker_tier": weapon_locker_tier,
		"stored_weapons": stored_weapons.duplicate(),
		"current_hour": current_hour,
		"current_day": current_day,
		"fallback_usd_balance": fallback_usd_balance,
	}


func deserialize_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	if data.has("unlocked_safehouses") and typeof(data["unlocked_safehouses"]) == TYPE_DICTIONARY:
		for key in SAFEHOUSE_CATALOG.keys():
			unlocked_safehouses[key] = bool(data["unlocked_safehouses"].get(key, SAFEHOUSE_CATALOG[key]["unlocked_by_default"]))
	unlocked_safehouses["ridgeway"] = true

	var loaded_active := str(data.get("active_safehouse_id", "ridgeway")).to_lower()
	active_safehouse_id = loaded_active if is_safehouse_unlocked(loaded_active) else "ridgeway"

	weapon_locker_tier = clampi(int(data.get("weapon_locker_tier", 0)), 0, MAX_WEAPON_LOCKER_TIER)
	stored_weapons.clear()
	if data.has("stored_weapons") and typeof(data["stored_weapons"]) == TYPE_ARRAY:
		var cap := get_weapon_locker_capacity()
		for item in data["stored_weapons"]:
			if stored_weapons.size() >= cap:
				break
			stored_weapons.append(str(item))

	current_hour = fposmod(float(data.get("current_hour", 8.0)), 24.0)
	current_day = maxi(1, int(data.get("current_day", 1)))
	if data.has("fallback_usd_balance"):
		fallback_usd_balance = maxi(0, int(data["fallback_usd_balance"]))


# =============================================================================
# Internal Helpers
# =============================================================================

func _charge_usd(amount_usd: int, reason: String) -> bool:
	if amount_usd <= 0:
		return true
	if is_instance_valid(economy_manager):
		if economy_manager.has_method("purchase_item"):
			return bool(economy_manager.call("purchase_item", reason, null, 1, amount_usd))
		if "cash_usd" in economy_manager:
			var current_cash := int(economy_manager.get("cash_usd"))
			if current_cash < amount_usd:
				return false
			economy_manager.set("cash_usd", current_cash - amount_usd)
			return true

	if fallback_usd_balance < amount_usd:
		return false
	fallback_usd_balance -= amount_usd
	return true


func _get_current_zrp_heat() -> int:
	if is_instance_valid(zrp_heat_manager):
		if zrp_heat_manager.has_method("get_heat_level"):
			return int(zrp_heat_manager.call("get_heat_level"))
		if "heat_level" in zrp_heat_manager:
			return int(zrp_heat_manager.get("heat_level"))
	return 0


func _cool_down_zrp_heat(safehouse_id: String) -> int:
	if not is_instance_valid(zrp_heat_manager):
		return 0
	var current_heat := _get_current_zrp_heat()
	if current_heat <= 0:
		return 0
	var reduction := int(SAFEHOUSE_CATALOG.get(safehouse_id, {}).get("rest_heat_reduction", 2))
	var next_heat := maxi(0, current_heat - reduction)
	if zrp_heat_manager.has_method("set_heat_level"):
		zrp_heat_manager.call("set_heat_level", next_heat)
	elif "heat_level" in zrp_heat_manager:
		zrp_heat_manager.set("heat_level", next_heat)
	return current_heat - next_heat


func _restore_crew_health(crew_nodes: Array) -> int:
	var healed := 0
	var refill_armor := bool(WEAPON_LOCKER_TIERS[clampi(weapon_locker_tier, 0, MAX_WEAPON_LOCKER_TIER)].get("armor_refill_enabled", false))
	for node in crew_nodes:
		if not is_instance_valid(node):
			continue
		var health_comp: Node = node if node.has_method("heal") or "health" in node else node.find_child("HealthComponent", true, false)
		if health_comp == null:
			continue
		if "is_downed" in health_comp:
			health_comp.set("is_downed", false)
		if "health" in health_comp and "max_health" in health_comp:
			health_comp.set("health", health_comp.get("max_health"))
		if refill_armor and "armor" in health_comp and "max_armor" in health_comp:
			health_comp.set("armor", health_comp.get("max_armor"))
		healed += 1
	return healed


func _sync_external_time_systems() -> void:
	if is_instance_valid(time_controller):
		if time_controller.has_method("set_time_of_day"):
			time_controller.call("set_time_of_day", current_hour, current_day)
		elif "current_hour" in time_controller:
			time_controller.set("current_hour", current_hour)
	if is_instance_valid(weather_manager) and weather_manager.has_method("on_time_of_day_changed"):
		weather_manager.call("on_time_of_day_changed", current_hour, current_day)


func _get_default_spawn_marker() -> Marker3D:
	if not default_spawn_marker_path.is_empty():
		var node := get_node_or_null(default_spawn_marker_path)
		if node is Marker3D:
			return node as Marker3D
	return null


func _get_arrival_marker() -> Marker3D:
	if not fast_travel_arrival_marker_path.is_empty():
		var node := get_node_or_null(fast_travel_arrival_marker_path)
		if node is Marker3D:
			return node as Marker3D
	return _get_default_spawn_marker()

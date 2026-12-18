class_name PersistentBodyLootManager
extends Node
## =============================================================================
## No Way Home — WPN-06: GTA 6-Style Persistent Lootable Bodies & Concealment
## -----------------------------------------------------------------------------
## Downed/dead NPC bodies remain persistent in Harare (no instant despawn) and
## support:
##   1. Scarcity-bound physical looting: individual loose bullets (9x19mm,
##      9x18mm, 7.62x25mm, 12ga — armed enforcers/handlers only), physical USD
##      bills ($1/$5/$10/$20/$50/$100), burner phones, keys, and keycards.
##   2. Body-drag (Collar Drag, 45% walk speed) & Over-Shoulder Fireman Carry
##      (60% walk speed, blocks weapon draw), plus lethal-only blood trails.
##   3. Concealment in dark shadow zones (< 15 lux) and Harare vehicle trunks
##      (Honda Fit/Mark X/Altezza/Gusheshe: 1, LC300/Peugeot 504: 2,
##       HiAce Kombi/Hilux GD-6: 3) to prevent patrol discovery and SYS-03
##      Tier 2 Silent ZRP Box-In escalation.
## =============================================================================

enum BodyState {
	UNCONSCIOUS = 0,
	DECEASED = 1,
}

enum ConcealmentState {
	EXPOSED = 0,
	DRAGGED = 1,
	CARRIED = 2,
	HIDDEN_SHADOW = 3,
	STOWED_TRUNK = 4,
}

enum CarryMode {
	NONE = 0,
	COLLAR_DRAG = 1,
	FIREMAN_CARRY = 2,
}

signal body_registered(body_id: String, npc_archetype: String, position: Vector3, lethal: bool)
signal body_search_started(body_id: String, actor_id: String, duration_s: float)
signal body_looted(body_id: String, actor_id: String, loot_bundle: Dictionary)
signal body_carry_started(body_id: String, actor_id: String, carry_mode: int, speed_mult: float)
signal body_dropped(body_id: String, actor_id: String, position: Vector3, concealment_state: int)
signal body_stowed_in_trunk(body_id: String, vehicle_id: String, trunk_count: int, trunk_capacity: int)
signal body_removed_from_trunk(body_id: String, vehicle_id: String, position: Vector3)
signal body_discovered(body_id: String, discoverer_role: String, position: Vector3, heat_added: float)
signal blood_trail_created(body_id: String, position: Vector3)
signal body_expired(body_id: String, reason: String)

const DEFAULT_CONFIG_PATH: String = "res://data/systems/wpn06_loot_and_brass_config.json"
const VALID_CALIBERS: Array[String] = ["9x19mm", "9x18mm", "7.62x25mm", "12ga"]
const USD_DENOMINATIONS: Array[int] = [100, 50, 20, 10, 5, 1]

const CONCEALMENT_NAMES: Dictionary = {
	ConcealmentState.EXPOSED: "EXPOSED",
	ConcealmentState.DRAGGED: "DRAGGED",
	ConcealmentState.CARRIED: "CARRIED",
	ConcealmentState.HIDDEN_SHADOW: "HIDDEN_SHADOW",
	ConcealmentState.STOWED_TRUNK: "STOWED_TRUNK",
}

@export var auto_tick: bool = true
@export var config_path: String = DEFAULT_CONFIG_PATH
@export var chunk_persistence_window_s: float = 900.0
@export var search_duration_s: float = 2.2
@export var collar_drag_grab_s: float = 0.6
@export var fireman_carry_grab_s: float = 1.4
@export var collar_drag_speed_mult: float = 0.45
@export var fireman_carry_speed_mult: float = 0.60
@export var shadow_hide_max_lux: float = 15.0
@export var blood_trail_step_m: float = 1.5
@export var blood_trail_detection_radius_m: float = 6.0
@export var patrol_discovery_radius_m: float = 14.0
@export var discovery_heat_civilian: float = 18.0
@export var discovery_heat_patrol: float = 42.0
@export var trunk_inspection_heat: float = 45.0

var active_player_block: String = "cbd_core"
var _config_loaded: bool = false
var _archetype_tables: Dictionary = {}
var _vehicle_boot_capacities: Dictionary = {
	"honda_fit": 1,
	"toyota_mark_x": 1,
	"toyota_altezza": 1,
	"bmw_e30_gusheshe": 1,
	"toyota_lc300": 2,
	"peugeot_504": 2,
	"toyota_hiace_kombi": 3,
	"toyota_hilux_gd6": 3,
}
var _bodies: Dictionary = {}            # body_id -> Dictionary
var _body_nodes: Dictionary = {}        # body_id -> Node3D (optional visual scene)
var _actor_carrying: Dictionary = {}    # actor_id -> body_id
var _vehicle_trunks: Dictionary = {}    # vehicle_id -> {model, capacity, body_ids}
var _shadow_heat_director: Node = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("persistent_body_loot_manager")
	_rng.randomize()
	_init_default_archetype_tables()
	if not config_path.is_empty():
		load_config(config_path)


func _process(delta: float) -> void:
	if auto_tick:
		advance(delta)


func set_shadow_heat_director(director: Node) -> void:
	_shadow_heat_director = director


func set_player_block(block_id: String) -> void:
	active_player_block = block_id


func load_config(path: String = DEFAULT_CONFIG_PATH) -> bool:
	_init_default_archetype_tables()
	if not FileAccess.file_exists(path):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed as Dictionary

	if data.has("archetype_loot_tables") and typeof(data["archetype_loot_tables"]) == TYPE_DICTIONARY:
		_archetype_tables = (data["archetype_loot_tables"] as Dictionary).duplicate(true)

	if data.has("vehicle_boot_capacities") and typeof(data["vehicle_boot_capacities"]) == TYPE_DICTIONARY:
		_vehicle_boot_capacities = (data["vehicle_boot_capacities"] as Dictionary).duplicate(true)

	if data.has("body_persistence") and typeof(data["body_persistence"]) == TYPE_DICTIONARY:
		var bp: Dictionary = data["body_persistence"] as Dictionary
		chunk_persistence_window_s = float(bp.get("chunk_persistence_window_s", chunk_persistence_window_s))
		search_duration_s = float(bp.get("search_duration_s", search_duration_s))
		collar_drag_grab_s = float(bp.get("collar_drag_grab_s", collar_drag_grab_s))
		fireman_carry_grab_s = float(bp.get("fireman_carry_grab_s", fireman_carry_grab_s))
		collar_drag_speed_mult = float(bp.get("collar_drag_speed_mult", collar_drag_speed_mult))
		fireman_carry_speed_mult = float(bp.get("fireman_carry_speed_mult", fireman_carry_speed_mult))
		shadow_hide_max_lux = float(bp.get("shadow_hide_max_lux", shadow_hide_max_lux))
		blood_trail_step_m = float(bp.get("blood_trail_step_m", blood_trail_step_m))
		blood_trail_detection_radius_m = float(bp.get("blood_trail_detection_radius_m", blood_trail_detection_radius_m))
		patrol_discovery_radius_m = float(bp.get("patrol_discovery_radius_m", patrol_discovery_radius_m))
		discovery_heat_civilian = float(bp.get("discovery_heat_civilian", discovery_heat_civilian))
		discovery_heat_patrol = float(bp.get("discovery_heat_patrol", discovery_heat_patrol))
		trunk_inspection_heat = float(bp.get("trunk_inspection_heat", trunk_inspection_heat))

	_config_loaded = true
	return true


func is_config_loaded() -> bool:
	return _config_loaded


# -----------------------------------------------------------------------------
# Body Registration & Loot Generation
# -----------------------------------------------------------------------------

func register_body(
	body_id: String,
	npc_archetype: String,
	position: Vector3,
	lethal: bool,
	options: Dictionary = {}
) -> Dictionary:
	if body_id.is_empty():
		return {}

	var rng_seed: int = int(options.get("seed", -1))
	var loot_bundle: Dictionary = {}
	if options.has("loot") and typeof(options["loot"]) == TYPE_DICTIONARY:
		loot_bundle = _sanitize_loot_bundle(options["loot"] as Dictionary)
	else:
		loot_bundle = generate_loot_for_archetype(npc_archetype, rng_seed)

	var block_id: String = str(options.get("block_id", active_player_block))
	var in_mission_perimeter: bool = bool(options.get("in_mission_perimeter", false))
	var blood_points: Array[Vector3] = []
	if lethal:
		blood_points.append(position)

	var record: Dictionary = {
		"body_id": body_id,
		"archetype": npc_archetype,
		"position": position,
		"lethal": lethal,
		"state": BodyState.DECEASED if lethal else BodyState.UNCONSCIOUS,
		"concealment": ConcealmentState.EXPOSED,
		"carry_mode": CarryMode.NONE,
		"carried_by": "",
		"stowed_vehicle_id": "",
		"block_id": block_id,
		"in_mission_perimeter": in_mission_perimeter,
		"time_away_s": 0.0,
		"discovered": false,
		"looted": false,
		"search_in_progress": false,
		"search_actor_id": "",
		"search_progress_s": 0.0,
		"loot": loot_bundle,
		"blood_trail_points": blood_points,
	}
	_bodies[body_id] = record

	if options.has("body_node") and options["body_node"] is Node3D:
		var visual_node: Node3D = options["body_node"] as Node3D
		_body_nodes[body_id] = visual_node
		_sync_body_node_visual(body_id)

	body_registered.emit(body_id, npc_archetype, position, lethal)
	return record.duplicate(true)


func attach_body_node(body_id: String, body_node: Node3D) -> bool:
	if not _bodies.has(body_id) or body_node == null:
		return false
	_body_nodes[body_id] = body_node
	_sync_body_node_visual(body_id)
	return true


func decompose_usd_into_bills(total_usd: int) -> Dictionary:
	var bills: Dictionary = {}
	var remaining: int = maxi(total_usd, 0)
	for denom: int in USD_DENOMINATIONS:
		if remaining >= denom:
			var count: int = int(remaining / denom)
			bills[str(denom)] = count
			remaining -= count * denom
	return bills


func generate_loot_for_archetype(npc_archetype: String, rng_seed: int = -1) -> Dictionary:
	if _archetype_tables.is_empty():
		_init_default_archetype_tables()

	var local_rng: RandomNumberGenerator = _rng
	if rng_seed >= 0:
		local_rng = RandomNumberGenerator.new()
		local_rng.seed = rng_seed

	var table: Dictionary = _archetype_tables.get(
		npc_archetype,
		_archetype_tables.get("civilian_pedestrian", {})
	) as Dictionary

	var bullets: Dictionary = {}
	var armed: bool = bool(table.get("armed", false))
	var allowed_raw: Array = table.get("allowed_calibers", []) as Array
	if armed and not allowed_raw.is_empty():
		var cal_idx: int = local_rng.randi_range(0, allowed_raw.size() - 1)
		var caliber: String = str(allowed_raw[cal_idx])
		if VALID_CALIBERS.has(caliber):
			var b_min: int = maxi(int(table.get("bullet_min", 1)), 0)
			var b_max: int = maxi(int(table.get("bullet_max", 3)), b_min)
			var count: int = local_rng.randi_range(b_min, b_max)
			if count > 0:
				bullets[caliber] = count

	var usd_min: int = maxi(int(table.get("usd_min", 2)), 0)
	var usd_max: int = maxi(int(table.get("usd_max", 15)), usd_min)
	var usd_total: int = local_rng.randi_range(usd_min, usd_max)
	var usd_bills: Dictionary = decompose_usd_into_bills(usd_total)

	var burner_phones: Array[Dictionary] = []
	var phone_chance: float = float(table.get("burner_phone_chance", 0.0))
	if local_rng.randf() <= phone_chance:
		var phone_serial: int = local_rng.randi_range(1000, 9999)
		burner_phones.append({
			"phone_id": "burner_%s_%d" % [npc_archetype, phone_serial],
			"owner_role": npc_archetype,
			"intel_tag": "harare_whatsapp_voice_note",
			"decoy_ready": true,
		})

	var keys: Array[String] = []
	var key_pool: Array = table.get("key_pool", []) as Array
	if not key_pool.is_empty() and local_rng.randf() <= float(table.get("key_chance", 0.0)):
		var key_idx: int = local_rng.randi_range(0, key_pool.size() - 1)
		keys.append(str(key_pool[key_idx]))

	var keycards: Array[String] = []
	var card_pool: Array = table.get("keycard_pool", []) as Array
	if not card_pool.is_empty() and local_rng.randf() <= float(table.get("keycard_chance", 0.0)):
		var card_idx: int = local_rng.randi_range(0, card_pool.size() - 1)
		keycards.append(str(card_pool[card_idx]))

	return {
		"bullets": bullets,
		"usd_total": usd_total,
		"usd_bills": usd_bills,
		"burner_phones": burner_phones,
		"keys": keys,
		"keycards": keycards,
	}


# -----------------------------------------------------------------------------
# Inspecting & Looting Downed Bodies
# -----------------------------------------------------------------------------

func begin_search(body_id: String, actor_id: String = "player_1") -> bool:
	if not _bodies.has(body_id):
		return false
	var rec: Dictionary = _bodies[body_id] as Dictionary
	if bool(rec["looted"]):
		return false
	var concealment: int = int(rec["concealment"])
	if concealment == ConcealmentState.STOWED_TRUNK or concealment == ConcealmentState.CARRIED or concealment == ConcealmentState.DRAGGED:
		return false
	rec["search_in_progress"] = true
	rec["search_actor_id"] = actor_id
	rec["search_progress_s"] = 0.0
	body_search_started.emit(body_id, actor_id, search_duration_s)
	return true


func advance_search(body_id: String, delta: float, inventory: Node = null) -> Dictionary:
	if not _bodies.has(body_id) or delta <= 0.0:
		return {"completed": false, "loot": {}}
	var rec: Dictionary = _bodies[body_id] as Dictionary
	if not bool(rec["search_in_progress"]) or bool(rec["looted"]):
		return {"completed": false, "loot": {}}
	var progress: float = float(rec["search_progress_s"]) + delta
	rec["search_progress_s"] = progress
	if progress >= search_duration_s:
		var actor_id: String = str(rec["search_actor_id"])
		var loot_bundle: Dictionary = loot_body(body_id, actor_id, inventory)
		return {"completed": true, "loot": loot_bundle}
	return {"completed": false, "progress": progress / maxf(search_duration_s, 0.01), "loot": {}}


func loot_body(body_id: String, actor_id: String = "player_1", inventory: Node = null) -> Dictionary:
	if not _bodies.has(body_id):
		return {}
	var rec: Dictionary = _bodies[body_id] as Dictionary
	if bool(rec["looted"]):
		return {}

	var extracted: Dictionary = (rec["loot"] as Dictionary).duplicate(true)
	rec["looted"] = true
	rec["search_in_progress"] = false
	rec["search_actor_id"] = ""
	rec["search_progress_s"] = search_duration_s
	rec["loot"] = {
		"bullets": {},
		"usd_total": 0,
		"usd_bills": {},
		"burner_phones": [],
		"keys": [],
		"keycards": [],
	}

	if is_instance_valid(inventory):
		_apply_loot_to_inventory(inventory, extracted)

	_sync_body_node_visual(body_id)
	body_looted.emit(body_id, actor_id, extracted)
	return extracted


# -----------------------------------------------------------------------------
# Drag / Carry / Shadow Hide / Vehicle Trunk Hide
# -----------------------------------------------------------------------------

func start_carry(body_id: String, actor_id: String = "player_1", mode: int = CarryMode.COLLAR_DRAG) -> Dictionary:
	if not _bodies.has(body_id):
		return {"ok": false, "reason": "body_not_found"}
	if _actor_carrying.has(actor_id):
		return {"ok": false, "reason": "actor_already_carrying"}
	var rec: Dictionary = _bodies[body_id] as Dictionary
	var current_state: int = int(rec["concealment"])
	if current_state == ConcealmentState.STOWED_TRUNK:
		return {"ok": false, "reason": "body_in_trunk"}
	if current_state == ConcealmentState.CARRIED or current_state == ConcealmentState.DRAGGED:
		return {"ok": false, "reason": "already_carried"}

	var is_fireman: bool = (mode == CarryMode.FIREMAN_CARRY)
	var speed_mult: float = fireman_carry_speed_mult if is_fireman else collar_drag_speed_mult
	var grab_time_s: float = fireman_carry_grab_s if is_fireman else collar_drag_grab_s
	var blocks_weapon_draw: bool = is_fireman

	rec["concealment"] = ConcealmentState.CARRIED if is_fireman else ConcealmentState.DRAGGED
	rec["carry_mode"] = mode
	rec["carried_by"] = actor_id
	rec["search_in_progress"] = false
	_actor_carrying[actor_id] = body_id
	_sync_body_node_visual(body_id)

	body_carry_started.emit(body_id, actor_id, mode, speed_mult)
	return {
		"ok": true,
		"body_id": body_id,
		"carry_mode": mode,
		"grab_duration_s": grab_time_s,
		"speed_mult": speed_mult,
		"blocks_weapon_draw": blocks_weapon_draw,
	}


func update_carried_body_position(actor_id: String, new_position: Vector3) -> bool:
	if not _actor_carrying.has(actor_id):
		return false
	var body_id: String = str(_actor_carrying[actor_id])
	if not _bodies.has(body_id):
		return false
	var rec: Dictionary = _bodies[body_id] as Dictionary
	rec["position"] = new_position
	rec["block_id"] = active_player_block
	rec["time_away_s"] = 0.0

	if bool(rec["lethal"]):
		var trail: Array[Vector3] = rec["blood_trail_points"] as Array[Vector3]
		var should_stamp: bool = trail.is_empty()
		if not should_stamp:
			var last_pt: Vector3 = trail[trail.size() - 1]
			should_stamp = last_pt.distance_to(new_position) >= blood_trail_step_m
		if should_stamp:
			trail.append(new_position)
			blood_trail_created.emit(body_id, new_position)

	_sync_body_node_visual(body_id)
	return true


func drop_body(
	actor_id: String,
	drop_position: Vector3,
	ambient_lux: float = 100.0,
	in_hide_zone: bool = false
) -> Dictionary:
	if not _actor_carrying.has(actor_id):
		return {"ok": false, "reason": "not_carrying"}
	var body_id: String = str(_actor_carrying[actor_id])
	_actor_carrying.erase(actor_id)
	if not _bodies.has(body_id):
		return {"ok": false, "reason": "body_not_found"}

	var rec: Dictionary = _bodies[body_id] as Dictionary
	rec["position"] = drop_position
	rec["carried_by"] = ""
	rec["carry_mode"] = CarryMode.NONE
	var concealed: bool = in_hide_zone or ambient_lux < shadow_hide_max_lux
	var new_concealment: int = ConcealmentState.HIDDEN_SHADOW if concealed else ConcealmentState.EXPOSED
	rec["concealment"] = new_concealment
	_sync_body_node_visual(body_id)

	body_dropped.emit(body_id, actor_id, drop_position, new_concealment)
	return {
		"ok": true,
		"body_id": body_id,
		"concealed": concealed,
		"concealment": new_concealment,
	}


func register_vehicle_trunk(vehicle_id: String, vehicle_model: String, custom_capacity: int = -1) -> bool:
	if vehicle_id.is_empty():
		return false
	var capacity: int = custom_capacity
	if capacity <= 0:
		capacity = int(_vehicle_boot_capacities.get(vehicle_model, 1))
	var empty_ids: Array[String] = []
	_vehicle_trunks[vehicle_id] = {
		"vehicle_id": vehicle_id,
		"model": vehicle_model,
		"capacity": capacity,
		"body_ids": empty_ids,
	}
	return true


func stow_carried_body_in_trunk(actor_id: String, vehicle_id: String) -> Dictionary:
	if not _actor_carrying.has(actor_id):
		return {"ok": false, "reason": "not_carrying"}
	var body_id: String = str(_actor_carrying[actor_id])
	var result: Dictionary = stow_body_in_trunk(body_id, vehicle_id)
	if bool(result.get("ok", false)):
		_actor_carrying.erase(actor_id)
	return result


func stow_body_in_trunk(body_id: String, vehicle_id: String) -> Dictionary:
	if not _bodies.has(body_id):
		return {"ok": false, "reason": "body_not_found"}
	if not _vehicle_trunks.has(vehicle_id):
		return {"ok": false, "reason": "vehicle_not_registered"}

	var trunk: Dictionary = _vehicle_trunks[vehicle_id] as Dictionary
	var body_ids: Array[String] = trunk["body_ids"] as Array[String]
	var capacity: int = int(trunk["capacity"])
	if body_ids.size() >= capacity:
		return {"ok": false, "reason": "trunk_full", "capacity": capacity}

	var rec: Dictionary = _bodies[body_id] as Dictionary
	var carrier: String = str(rec["carried_by"])
	if not carrier.is_empty() and str(_actor_carrying.get(carrier, "")) == body_id:
		_actor_carrying.erase(carrier)

	rec["concealment"] = ConcealmentState.STOWED_TRUNK
	rec["carry_mode"] = CarryMode.NONE
	rec["carried_by"] = ""
	rec["stowed_vehicle_id"] = vehicle_id
	rec["time_away_s"] = 0.0
	body_ids.append(body_id)
	_sync_body_node_visual(body_id)

	body_stowed_in_trunk.emit(body_id, vehicle_id, body_ids.size(), capacity)
	return {
		"ok": true,
		"body_id": body_id,
		"vehicle_id": vehicle_id,
		"trunk_count": body_ids.size(),
		"trunk_capacity": capacity,
	}


func remove_body_from_trunk(body_id: String, vehicle_id: String, drop_position: Vector3) -> bool:
	if not _bodies.has(body_id) or not _vehicle_trunks.has(vehicle_id):
		return false
	var trunk: Dictionary = _vehicle_trunks[vehicle_id] as Dictionary
	var body_ids: Array[String] = trunk["body_ids"] as Array[String]
	var idx: int = body_ids.find(body_id)
	if idx == -1:
		return false
	body_ids.remove_at(idx)

	var rec: Dictionary = _bodies[body_id] as Dictionary
	rec["concealment"] = ConcealmentState.EXPOSED
	rec["stowed_vehicle_id"] = ""
	rec["position"] = drop_position
	_sync_body_node_visual(body_id)

	body_removed_from_trunk.emit(body_id, vehicle_id, drop_position)
	return true


func inspect_vehicle_trunk(
	vehicle_id: String,
	inspector_role: String = "zrp_roadblock",
	inspection_position: Vector3 = Vector3.ZERO
) -> Dictionary:
	if not _vehicle_trunks.has(vehicle_id):
		return {"bodies_found": [], "heat_added": 0.0}
	var trunk: Dictionary = _vehicle_trunks[vehicle_id] as Dictionary
	var body_ids: Array[String] = trunk["body_ids"] as Array[String]
	var found: Array[String] = []
	var total_heat: float = 0.0

	for body_id: String in body_ids:
		if not _bodies.has(body_id):
			continue
		var rec: Dictionary = _bodies[body_id] as Dictionary
		rec["discovered"] = true
		found.append(body_id)
		var heat_delta: float = trunk_inspection_heat
		total_heat += heat_delta
		_report_discovery_to_shadow_heat(body_id, inspector_role, inspection_position, heat_delta)
		body_discovered.emit(body_id, inspector_role, inspection_position, heat_delta)

	return {"bodies_found": found, "heat_added": total_heat}


# -----------------------------------------------------------------------------
# Patrol Discovery & Persistence Simulation
# -----------------------------------------------------------------------------

func check_patrol_discovery(
	patrol_position: Vector3,
	discoverer_role: String = "zrp_patrol",
	has_flashlight: bool = false
) -> Array[String]:
	var newly_discovered: Array[String] = []
	var is_civilian: bool = (discoverer_role == "civilian" or discoverer_role == "pedestrian")
	var heat_delta: float = discovery_heat_civilian if is_civilian else discovery_heat_patrol

	for k: Variant in _bodies.keys():
		var body_id: String = str(k)
		var rec: Dictionary = _bodies[body_id] as Dictionary
		if bool(rec["discovered"]):
			continue
		var concealment: int = int(rec["concealment"])
		if concealment == ConcealmentState.STOWED_TRUNK:
			continue

		var body_pos: Vector3 = rec["position"] as Vector3
		var detected: bool = false

		if concealment == ConcealmentState.EXPOSED or concealment == ConcealmentState.DRAGGED or concealment == ConcealmentState.CARRIED:
			if patrol_position.distance_to(body_pos) <= patrol_discovery_radius_m:
				detected = true
		elif concealment == ConcealmentState.HIDDEN_SHADOW and has_flashlight and bool(rec["lethal"]):
			# Sweepers with flashlights can spot lethal blood smears leading to a hidden body.
			var trail: Array[Vector3] = rec["blood_trail_points"] as Array[Vector3]
			for pt: Vector3 in trail:
				if patrol_position.distance_to(pt) <= blood_trail_detection_radius_m:
					detected = true
					break

		if detected:
			rec["discovered"] = true
			newly_discovered.append(body_id)
			_report_discovery_to_shadow_heat(body_id, discoverer_role, body_pos, heat_delta)
			body_discovered.emit(body_id, discoverer_role, body_pos, heat_delta)

	return newly_discovered


func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	var expired_ids: Array[String] = []
	for k: Variant in _bodies.keys():
		var body_id: String = str(k)
		var rec: Dictionary = _bodies[body_id] as Dictionary
		var concealment: int = int(rec["concealment"])
		var in_active_block: bool = (str(rec["block_id"]) == active_player_block)
		var protected: bool = (
			in_active_block
			or bool(rec["in_mission_perimeter"])
			or concealment == ConcealmentState.STOWED_TRUNK
			or concealment == ConcealmentState.CARRIED
			or concealment == ConcealmentState.DRAGGED
		)
		if protected:
			rec["time_away_s"] = 0.0
		else:
			var away: float = float(rec["time_away_s"]) + delta
			rec["time_away_s"] = away
			if away >= chunk_persistence_window_s:
				expired_ids.append(body_id)

	for body_id: String in expired_ids:
		_bodies.erase(body_id)
		if _body_nodes.has(body_id):
			var node: Node = _body_nodes[body_id] as Node
			_body_nodes.erase(body_id)
			if is_instance_valid(node):
				node.queue_free()
		body_expired.emit(body_id, "chunk_persistence_window_elapsed")


# -----------------------------------------------------------------------------
# Queries & Snapshots
# -----------------------------------------------------------------------------

func get_body(body_id: String) -> Dictionary:
	if not _bodies.has(body_id):
		return {}
	return (_bodies[body_id] as Dictionary).duplicate(true)


func has_body(body_id: String) -> bool:
	return _bodies.has(body_id)


func get_active_body_count() -> int:
	return _bodies.size()


func get_trunk_bodies(vehicle_id: String) -> Array[String]:
	if not _vehicle_trunks.has(vehicle_id):
		return []
	var trunk: Dictionary = _vehicle_trunks[vehicle_id] as Dictionary
	var ids: Array[String] = trunk["body_ids"] as Array[String]
	return ids.duplicate()


func get_state_snapshot() -> Dictionary:
	var exposed_count: int = 0
	var hidden_count: int = 0
	var trunk_count: int = 0
	var looted_count: int = 0
	for k: Variant in _bodies.keys():
		var rec: Dictionary = _bodies[str(k)] as Dictionary
		var c: int = int(rec["concealment"])
		if c == ConcealmentState.EXPOSED:
			exposed_count += 1
		elif c == ConcealmentState.HIDDEN_SHADOW:
			hidden_count += 1
		elif c == ConcealmentState.STOWED_TRUNK:
			trunk_count += 1
		if bool(rec["looted"]):
			looted_count += 1
	return {
		"active_bodies": _bodies.size(),
		"exposed_bodies": exposed_count,
		"hidden_shadow_bodies": hidden_count,
		"stowed_trunk_bodies": trunk_count,
		"looted_bodies": looted_count,
		"active_player_block": active_player_block,
		"config_loaded": _config_loaded,
	}


# -----------------------------------------------------------------------------
# Internal Helpers
# -----------------------------------------------------------------------------

func _resolve_shadow_heat_director() -> Node:
	if is_instance_valid(_shadow_heat_director):
		return _shadow_heat_director
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var nodes: Array[Node] = tree.get_nodes_in_group("shadow_heat_director")
	if not nodes.is_empty():
		_shadow_heat_director = nodes[0]
		return _shadow_heat_director
	return null


func _report_discovery_to_shadow_heat(
	body_id: String,
	discoverer_role: String,
	position: Vector3,
	heat_delta: float
) -> void:
	var director: Node = _resolve_shadow_heat_director()
	if director == null:
		return
	if "last_known_position" in director:
		director.set("last_known_position", position)
	if director.has_method("add_heat"):
		director.call("add_heat", heat_delta, "body_discovered_%s_%s" % [discoverer_role, body_id])


func _apply_loot_to_inventory(inventory: Node, loot_bundle: Dictionary) -> void:
	var keys: Array = loot_bundle.get("keys", []) as Array
	for key_val: Variant in keys:
		if inventory.has_method("add_key"):
			inventory.call("add_key", str(key_val))

	var keycards: Array = loot_bundle.get("keycards", []) as Array
	for card_val: Variant in keycards:
		if inventory.has_method("add_key"):
			inventory.call("add_key", str(card_val))

	var bullets: Dictionary = loot_bundle.get("bullets", {}) as Dictionary
	if "ammo" in inventory:
		var inv_ammo: Variant = inventory.get("ammo")
		if typeof(inv_ammo) == TYPE_DICTIONARY:
			var ammo_dict: Dictionary = inv_ammo as Dictionary
			for cal_key: Variant in bullets.keys():
				var cal_str: String = str(cal_key)
				ammo_dict[cal_str] = int(ammo_dict.get(cal_str, 0)) + int(bullets[cal_key])


func _sync_body_node_visual(body_id: String) -> void:
	if not _body_nodes.has(body_id) or not _bodies.has(body_id):
		return
	var node: Node3D = _body_nodes[body_id] as Node3D
	if not is_instance_valid(node):
		return
	var rec: Dictionary = _bodies[body_id] as Dictionary
	var concealment: int = int(rec["concealment"])
	node.position = rec["position"] as Vector3
	node.visible = (concealment != ConcealmentState.STOWED_TRUNK)
	node.set_meta("wpn06_body_id", body_id)
	node.set_meta("npc_archetype", str(rec["archetype"]))
	node.set_meta("lethal", bool(rec["lethal"]))
	node.set_meta("concealment_state", str(CONCEALMENT_NAMES.get(concealment, "EXPOSED")))
	node.set_meta("looted", bool(rec["looted"]))


func _sanitize_loot_bundle(raw: Dictionary) -> Dictionary:
	var clean_bullets: Dictionary = {}
	if raw.has("bullets") and typeof(raw["bullets"]) == TYPE_DICTIONARY:
		var raw_bullets: Dictionary = raw["bullets"] as Dictionary
		for cal_key: Variant in raw_bullets.keys():
			var cal_str: String = str(cal_key)
			var qty: int = int(raw_bullets[cal_key])
			if VALID_CALIBERS.has(cal_str) and qty > 0:
				clean_bullets[cal_str] = qty

	var usd_total: int = maxi(int(raw.get("usd_total", 0)), 0)
	var usd_bills: Dictionary = {}
	if raw.has("usd_bills") and typeof(raw["usd_bills"]) == TYPE_DICTIONARY and not (raw["usd_bills"] as Dictionary).is_empty():
		var raw_bills: Dictionary = raw["usd_bills"] as Dictionary
		var recomputed_total: int = 0
		for denom_key: Variant in raw_bills.keys():
			var denom_int: int = int(str(denom_key))
			var count: int = int(raw_bills[denom_key])
			if USD_DENOMINATIONS.has(denom_int) and count > 0:
				usd_bills[str(denom_int)] = count
				recomputed_total += denom_int * count
		usd_total = recomputed_total
	elif usd_total > 0:
		usd_bills = decompose_usd_into_bills(usd_total)

	var phones: Array[Dictionary] = []
	if raw.has("burner_phones") and typeof(raw["burner_phones"]) == TYPE_ARRAY:
		for item: Variant in (raw["burner_phones"] as Array):
			if typeof(item) == TYPE_DICTIONARY:
				phones.append((item as Dictionary).duplicate(true))

	var keys: Array[String] = []
	if raw.has("keys") and typeof(raw["keys"]) == TYPE_ARRAY:
		for item: Variant in (raw["keys"] as Array):
			keys.append(str(item))

	var keycards: Array[String] = []
	if raw.has("keycards") and typeof(raw["keycards"]) == TYPE_ARRAY:
		for item: Variant in (raw["keycards"] as Array):
			keycards.append(str(item))

	return {
		"bullets": clean_bullets,
		"usd_total": usd_total,
		"usd_bills": usd_bills,
		"burner_phones": phones,
		"keys": keys,
		"keycards": keycards,
	}


func _init_default_archetype_tables() -> void:
	_archetype_tables = {
		"civilian_pedestrian": {
			"armed": false,
			"allowed_calibers": [],
			"bullet_min": 0,
			"bullet_max": 0,
			"usd_min": 2,
			"usd_max": 15,
			"burner_phone_chance": 0.05,
			"key_chance": 0.08,
			"keycard_chance": 0.0,
			"key_pool": ["car_key_honda_fit"],
			"keycard_pool": [],
		},
		"syndicate_enforcer": {
			"armed": true,
			"allowed_calibers": ["9x19mm", "9x18mm", "12ga"],
			"bullet_min": 1,
			"bullet_max": 3,
			"usd_min": 35,
			"usd_max": 90,
			"burner_phone_chance": 0.70,
			"key_chance": 0.35,
			"keycard_chance": 0.35,
			"key_pool": ["car_key_hilux_gd6"],
			"keycard_pool": ["rfid_joina_service_lift"],
		},
		"syndicate_lieutenant": {
			"armed": true,
			"allowed_calibers": ["9x19mm", "7.62x25mm"],
			"bullet_min": 2,
			"bullet_max": 3,
			"usd_min": 80,
			"usd_max": 250,
			"burner_phone_chance": 0.95,
			"key_chance": 0.60,
			"keycard_chance": 0.75,
			"key_pool": ["car_key_lc300"],
			"keycard_pool": ["rfid_joina_penthouse"],
		},
	}

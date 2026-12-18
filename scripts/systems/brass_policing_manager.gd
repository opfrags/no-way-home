class_name BrassPolicingManager
extends Node
## =============================================================================
## No Way Home — WPN-06: Physical Brass Policing & Forensic Trail System
## -----------------------------------------------------------------------------
## Fired brass casings (9x19mm, 9x18mm, 7.62x25mm, 12ga) persist on the ground
## in Harare with district-scaled forensic risk timers. The player can kneel and
## police (collect) spent brass (~2.0s per casing) to eliminate the forensic
## trail before a ZRP / Syndicate sweep discovers it and escalates SYS-03 Shadow
## Heat (plus raises the persistent district forensic heat floor in CBD,
## Avenues, and Borrowdale per Bible 04 §1.3).
## =============================================================================

enum CasingState {
	ACTIVE = 0,
	POLICED = 1,
	SWEPT_BY_FORENSICS = 2,
}

signal casing_ejected(casing_id: String, caliber: String, position: Vector3, district_id: String, forensic_timer_s: float)
signal policing_started(casing_id: String, actor_id: String, duration_s: float)
signal policing_cancelled(casing_id: String, actor_id: String, reason: String)
signal casing_policed(casing_id: String, caliber: String, actor_id: String, remaining_in_district: int)
signal forensic_sweep_triggered(casing_id: String, caliber: String, district_id: String, heat_added: float, heat_floor_delta: float)
signal district_forensic_floor_changed(district_id: String, new_floor: float)

const DEFAULT_CONFIG_PATH: String = "res://data/systems/wpn06_loot_and_brass_config.json"
const VALID_CALIBERS: Array[String] = ["9x19mm", "9x18mm", "7.62x25mm", "12ga"]

@export var auto_tick: bool = true
@export var config_path: String = DEFAULT_CONFIG_PATH
@export var pickup_duration_s: float = 2.0
@export var pickup_radius_m: float = 1.8
@export var forensic_risk_timer_s: float = 180.0
@export var max_active_casings: int = 256

var _config_loaded: bool = false
var _next_casing_seq: int = 1
var _casings: Dictionary = {}                   # casing_id -> Dictionary
var _actor_policing: Dictionary = {}            # actor_id -> casing_id
var _policed_counts: Dictionary = {}            # caliber -> int
var _district_forensic_floors: Dictionary = {}  # district_id -> float
var _caliber_meta: Dictionary = {}
var _high_forensic_districts: Array[String] = ["cbd_core", "avenues", "borrowdale"]
var _district_sweep_multipliers: Dictionary = {
	"cbd_core": 0.75,
	"avenues": 0.85,
	"borrowdale": 0.80,
	"avondale": 0.90,
	"graniteside": 1.35,
	"mbare": 1.20,
	"chitungwiza": 1.30,
	"domboshava": 1.75,
}
var _shadow_heat_director: Node = null


func _ready() -> void:
	add_to_group("brass_policing_manager")
	_init_default_caliber_meta()
	if not config_path.is_empty():
		load_config(config_path)


func _process(delta: float) -> void:
	if auto_tick:
		advance(delta)


func set_shadow_heat_director(director: Node) -> void:
	_shadow_heat_director = director


func load_config(path: String = DEFAULT_CONFIG_PATH) -> bool:
	_init_default_caliber_meta()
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

	if data.has("calibers") and typeof(data["calibers"]) == TYPE_DICTIONARY:
		_caliber_meta = (data["calibers"] as Dictionary).duplicate(true)

	if data.has("brass_policing") and typeof(data["brass_policing"]) == TYPE_DICTIONARY:
		var bp: Dictionary = data["brass_policing"] as Dictionary
		pickup_duration_s = float(bp.get("pickup_duration_s", pickup_duration_s))
		pickup_radius_m = float(bp.get("pickup_radius_m", pickup_radius_m))
		forensic_risk_timer_s = float(bp.get("forensic_risk_timer_s", forensic_risk_timer_s))
		max_active_casings = int(bp.get("max_active_casings", max_active_casings))
		if bp.has("high_forensic_districts") and typeof(bp["high_forensic_districts"]) == TYPE_ARRAY:
			_high_forensic_districts.clear()
			for d: Variant in (bp["high_forensic_districts"] as Array):
				_high_forensic_districts.append(str(d))
		if bp.has("district_sweep_multipliers") and typeof(bp["district_sweep_multipliers"]) == TYPE_DICTIONARY:
			_district_sweep_multipliers = (bp["district_sweep_multipliers"] as Dictionary).duplicate(true)

	_config_loaded = true
	return true


func is_config_loaded() -> bool:
	return _config_loaded


# -----------------------------------------------------------------------------
# Casing Ejection
# -----------------------------------------------------------------------------

func eject_casing(
	caliber: String,
	position: Vector3,
	district_id: String = "cbd_core",
	weapon_id: String = ""
) -> Dictionary:
	if not VALID_CALIBERS.has(caliber):
		return {}
	if _caliber_meta.is_empty():
		_init_default_caliber_meta()

	_enforce_casing_cap()

	var casing_id: String = "brass_%04d" % _next_casing_seq
	_next_casing_seq += 1

	var dist_mult: float = float(_district_sweep_multipliers.get(district_id, 1.0))
	var timer_s: float = maxf(forensic_risk_timer_s * dist_mult, 10.0)

	var record: Dictionary = {
		"casing_id": casing_id,
		"caliber": caliber,
		"weapon_id": weapon_id,
		"position": position,
		"district_id": district_id,
		"state": CasingState.ACTIVE,
		"forensic_timer_s": timer_s,
		"forensic_timer_max_s": timer_s,
		"policing_actor_id": "",
		"policing_progress_s": 0.0,
	}
	_casings[casing_id] = record
	casing_ejected.emit(casing_id, caliber, position, district_id, timer_s)
	return record.duplicate(true)


# -----------------------------------------------------------------------------
# Kneel & Police (Collect) Brass
# -----------------------------------------------------------------------------

func begin_policing_nearest(
	actor_id: String,
	actor_position: Vector3,
	is_kneeling: bool
) -> Dictionary:
	if not is_kneeling:
		return {"ok": false, "reason": "must_kneel"}
	if _actor_policing.has(actor_id):
		return {"ok": false, "reason": "already_policing"}

	var nearest_id: String = find_nearest_active_casing(actor_position, pickup_radius_m)
	if nearest_id.is_empty():
		return {"ok": false, "reason": "no_casing_in_range"}

	var rec: Dictionary = _casings[nearest_id] as Dictionary
	rec["policing_actor_id"] = actor_id
	rec["policing_progress_s"] = 0.0
	_actor_policing[actor_id] = nearest_id
	policing_started.emit(nearest_id, actor_id, pickup_duration_s)
	return {
		"ok": true,
		"casing_id": nearest_id,
		"caliber": str(rec["caliber"]),
		"duration_s": pickup_duration_s,
	}


func advance_policing(actor_id: String, delta: float, is_kneeling: bool = true) -> Dictionary:
	if not _actor_policing.has(actor_id):
		return {"completed": false, "cancelled": false}
	var casing_id: String = str(_actor_policing[actor_id])
	if not _casings.has(casing_id):
		_actor_policing.erase(actor_id)
		return {"completed": false, "cancelled": true}

	if not is_kneeling:
		cancel_policing(actor_id, "stood_up")
		return {"completed": false, "cancelled": true, "reason": "stood_up"}

	if delta <= 0.0:
		return {"completed": false, "cancelled": false}

	var rec: Dictionary = _casings[casing_id] as Dictionary
	if int(rec["state"]) != CasingState.ACTIVE:
		_actor_policing.erase(actor_id)
		return {"completed": false, "cancelled": true}

	var progress: float = float(rec["policing_progress_s"]) + delta
	rec["policing_progress_s"] = progress
	if progress >= pickup_duration_s:
		var ok: bool = _complete_policing(casing_id, actor_id)
		return {
			"completed": ok,
			"cancelled": false,
			"casing_id": casing_id,
			"caliber": str(rec["caliber"]),
		}

	return {
		"completed": false,
		"cancelled": false,
		"casing_id": casing_id,
		"progress": progress / maxf(pickup_duration_s, 0.01),
	}


func cancel_policing(actor_id: String, reason: String = "cancelled") -> void:
	if not _actor_policing.has(actor_id):
		return
	var casing_id: String = str(_actor_policing[actor_id])
	_actor_policing.erase(actor_id)
	if _casings.has(casing_id):
		var rec: Dictionary = _casings[casing_id] as Dictionary
		rec["policing_actor_id"] = ""
		rec["policing_progress_s"] = 0.0
	policing_cancelled.emit(casing_id, actor_id, reason)


func police_casing_instant(casing_id: String, actor_id: String = "player_1") -> bool:
	if not _casings.has(casing_id):
		return false
	var rec: Dictionary = _casings[casing_id] as Dictionary
	if int(rec["state"]) != CasingState.ACTIVE:
		return false
	return _complete_policing(casing_id, actor_id)


func find_nearest_active_casing(origin: Vector3, max_radius_m: float = -1.0) -> String:
	var radius: float = pickup_radius_m if max_radius_m < 0.0 else max_radius_m
	var best_id: String = ""
	var best_dist: float = radius + 0.0001
	for k: Variant in _casings.keys():
		var casing_id: String = str(k)
		var rec: Dictionary = _casings[casing_id] as Dictionary
		if int(rec["state"]) != CasingState.ACTIVE:
			continue
		if not str(rec["policing_actor_id"]).is_empty():
			continue
		var pos: Vector3 = rec["position"] as Vector3
		var dist: float = origin.distance_to(pos)
		if dist <= radius and dist < best_dist:
			best_dist = dist
			best_id = casing_id
	return best_id


# -----------------------------------------------------------------------------
# Forensic Risk Timers & ZRP / Syndicate Sweep
# -----------------------------------------------------------------------------

func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	var expired_ids: Array[String] = []
	for k: Variant in _casings.keys():
		var casing_id: String = str(k)
		var rec: Dictionary = _casings[casing_id] as Dictionary
		if int(rec["state"]) != CasingState.ACTIVE:
			continue
		# Pause forensic timer while player is actively kneeling & collecting it.
		if not str(rec["policing_actor_id"]).is_empty():
			continue
		var remaining: float = float(rec["forensic_timer_s"]) - delta
		rec["forensic_timer_s"] = maxf(remaining, 0.0)
		if remaining <= 0.0:
			expired_ids.append(casing_id)

	for casing_id: String in expired_ids:
		_apply_forensic_sweep_to_casing(casing_id, "forensic_timer_expired")


func trigger_forensic_sweep(
	district_id: String,
	sweep_position: Vector3,
	radius_m: float = 25.0
) -> Array[String]:
	var swept_ids: Array[String] = []
	for k: Variant in _casings.keys():
		var casing_id: String = str(k)
		var rec: Dictionary = _casings[casing_id] as Dictionary
		if int(rec["state"]) != CasingState.ACTIVE:
			continue
		if not district_id.is_empty() and str(rec["district_id"]) != district_id:
			continue
		var pos: Vector3 = rec["position"] as Vector3
		if sweep_position.distance_to(pos) <= radius_m:
			swept_ids.append(casing_id)

	for casing_id: String in swept_ids:
		_apply_forensic_sweep_to_casing(casing_id, "zrp_syndicate_sweep")
	return swept_ids


# -----------------------------------------------------------------------------
# Queries & Snapshots
# -----------------------------------------------------------------------------

func get_casing(casing_id: String) -> Dictionary:
	if not _casings.has(casing_id):
		return {}
	return (_casings[casing_id] as Dictionary).duplicate(true)


func get_active_casings(district_id: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for k: Variant in _casings.keys():
		var rec: Dictionary = _casings[str(k)] as Dictionary
		if int(rec["state"]) != CasingState.ACTIVE:
			continue
		if not district_id.is_empty() and str(rec["district_id"]) != district_id:
			continue
		result.append(rec.duplicate(true))
	return result


func get_active_casing_count(district_id: String = "") -> int:
	return get_active_casings(district_id).size()


func get_district_forensic_floor(district_id: String) -> float:
	return float(_district_forensic_floors.get(district_id, 0.0))


func get_policed_brass_counts() -> Dictionary:
	return _policed_counts.duplicate(true)


func get_state_snapshot() -> Dictionary:
	var active_total: int = 0
	var swept_total: int = 0
	var policed_total: int = 0
	for k: Variant in _casings.keys():
		var rec: Dictionary = _casings[str(k)] as Dictionary
		var st: int = int(rec["state"])
		if st == CasingState.ACTIVE:
			active_total += 1
		elif st == CasingState.POLICED:
			policed_total += 1
		elif st == CasingState.SWEPT_BY_FORENSICS:
			swept_total += 1
	return {
		"active_casings": active_total,
		"policed_casings": policed_total,
		"swept_casings": swept_total,
		"policed_by_caliber": _policed_counts.duplicate(true),
		"district_forensic_floors": _district_forensic_floors.duplicate(true),
		"config_loaded": _config_loaded,
	}


# -----------------------------------------------------------------------------
# Internal Helpers
# -----------------------------------------------------------------------------

func _complete_policing(casing_id: String, actor_id: String) -> bool:
	if not _casings.has(casing_id):
		return false
	var rec: Dictionary = _casings[casing_id] as Dictionary
	if int(rec["state"]) != CasingState.ACTIVE:
		return false

	rec["state"] = CasingState.POLICED
	rec["policing_actor_id"] = ""
	rec["policing_progress_s"] = pickup_duration_s
	if str(_actor_policing.get(actor_id, "")) == casing_id:
		_actor_policing.erase(actor_id)

	var caliber: String = str(rec["caliber"])
	var district_id: String = str(rec["district_id"])
	_policed_counts[caliber] = int(_policed_counts.get(caliber, 0)) + 1

	var remaining: int = get_active_casing_count(district_id)
	casing_policed.emit(casing_id, caliber, actor_id, remaining)
	return true


func _apply_forensic_sweep_to_casing(casing_id: String, reason: String) -> void:
	if not _casings.has(casing_id):
		return
	var rec: Dictionary = _casings[casing_id] as Dictionary
	if int(rec["state"]) != CasingState.ACTIVE:
		return

	var actor_id: String = str(rec["policing_actor_id"])
	if not actor_id.is_empty():
		cancel_policing(actor_id, "swept_before_collected")

	rec["state"] = CasingState.SWEPT_BY_FORENSICS
	var caliber: String = str(rec["caliber"])
	var district_id: String = str(rec["district_id"])
	var pos: Vector3 = rec["position"] as Vector3

	var meta: Dictionary = _caliber_meta.get(caliber, {}) as Dictionary
	var heat_added: float = float(meta.get("forensic_sweep_heat", 12.0))
	var floor_delta: float = 0.0
	if _high_forensic_districts.has(district_id):
		floor_delta = float(meta.get("forensic_heat_floor_delta", 1.0))
		var new_floor: float = float(_district_forensic_floors.get(district_id, 0.0)) + floor_delta
		_district_forensic_floors[district_id] = new_floor
		district_forensic_floor_changed.emit(district_id, new_floor)

	var director: Node = _resolve_shadow_heat_director()
	if director != null:
		if "last_known_position" in director:
			director.set("last_known_position", pos)
		if director.has_method("add_heat"):
			director.call("add_heat", heat_added, "%s_%s" % [reason, caliber])

	forensic_sweep_triggered.emit(casing_id, caliber, district_id, heat_added, floor_delta)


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


func _enforce_casing_cap() -> void:
	if _casings.size() < max_active_casings:
		return
	var oldest_inactive: String = ""
	for k: Variant in _casings.keys():
		var cid: String = str(k)
		var rec: Dictionary = _casings[cid] as Dictionary
		if int(rec["state"]) != CasingState.ACTIVE:
			oldest_inactive = cid
			break
	if not oldest_inactive.is_empty():
		_casings.erase(oldest_inactive)


func _init_default_caliber_meta() -> void:
	_caliber_meta = {
		"9x19mm": {"forensic_heat_floor_delta": 1.0, "forensic_sweep_heat": 12.0},
		"9x18mm": {"forensic_heat_floor_delta": 1.0, "forensic_sweep_heat": 10.0},
		"7.62x25mm": {"forensic_heat_floor_delta": 1.5, "forensic_sweep_heat": 16.0},
		"12ga": {"forensic_heat_floor_delta": 2.0, "forensic_sweep_heat": 20.0},
	}

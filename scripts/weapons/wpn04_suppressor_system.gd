class_name WPN04SuppressorSystem
extends Node3D
## Bheki's Finite Suppressors runtime system (Graniteside Foundry, Harare, Zimbabwe).
## Manages finite shot durability (Mk. I: 4 shots / blowout on shot 5; Mk. II: 10 shots / blowout on shot 11),
## progressive dB attenuation curves, baffle-failure blowout state, and CZ-75 attachment compatibility
## (explicitly rejecting Tokarev TT-33).

enum SuppressorState {
	INTACT,
	WORN,
	CRITICAL,
	BLOWN_OUT,
}

signal shot_fired(shot_index: int, remaining_shots: int, attenuation_db: float, effective_db: float, state: SuppressorState)
signal baffle_blowout(suppressor_id: String, attached_weapon_id: String, shot_index: int)
signal attachment_accepted(suppressor_id: String, weapon_id: String)
signal attachment_rejected(suppressor_id: String, weapon_id: String, reason: String)

const DATA_PATH: String = "res://data/weapons/wpn04_suppressors.json"
const MK1_ID: String = "wpn04_mk1_oil_filter"
const MK2_ID: String = "wpn04_mk2_monocore"

@export_enum("wpn04_mk1_oil_filter", "wpn04_mk2_monocore") var suppressor_id: String = MK1_ID
@export var data_file_path: String = DATA_PATH

var display_name: String = ""
var max_shots: int = 4
var shots_fired: int = 0
var remaining_shots: int = 4
var base_unpressed_db: float = 159.0
var attenuation_curve_db: Array[float] = []
var blown_out_attenuation_db: float = 2.0
var ai_hearing_radius_unpressed_m: float = 65.0
var blowout_dispersion_multiplier: float = 1.65
var blowout_muzzle_flash_multiplier: float = 1.35
var current_state: SuppressorState = SuppressorState.INTACT
var attached_weapon_id: String = ""

var _compatible_weapons: Array[String] = []
var _incompatible_weapons: Dictionary = {}
var _config_loaded: bool = false


func _ready() -> void:
	load_configuration(suppressor_id, data_file_path)
	_sync_mesh_visibility()


func load_configuration(target_id: String = "", override_path: String = "") -> bool:
	if not target_id.is_empty():
		suppressor_id = target_id
	if not override_path.is_empty():
		data_file_path = override_path

	var parsed: Dictionary = _read_json_dict(data_file_path)
	if parsed.is_empty():
		_apply_fallback_defaults(suppressor_id)
		_config_loaded = true
		_sync_mesh_visibility()
		return false

	_compatible_weapons.clear()
	var raw_compat: Variant = parsed.get("compatible_weapons", [])
	if raw_compat is Array:
		for item: Variant in raw_compat:
			_compatible_weapons.append(_normalize_weapon_id(String(item)))

	_incompatible_weapons.clear()
	var raw_incompat: Variant = parsed.get("incompatible_weapons", {})
	if raw_incompat is Dictionary:
		for key: Variant in raw_incompat.keys():
			_incompatible_weapons[_normalize_weapon_id(String(key))] = String(raw_incompat[key])

	var suppressors_dict: Variant = parsed.get("suppressors", {})
	if not (suppressors_dict is Dictionary) or not suppressors_dict.has(suppressor_id):
		_apply_fallback_defaults(suppressor_id)
		_config_loaded = true
		_sync_mesh_visibility()
		return false

	var spec: Dictionary = suppressors_dict[suppressor_id]
	display_name = String(spec.get("display_name", suppressor_id))
	max_shots = int(spec.get("max_shots", 4))
	base_unpressed_db = float(spec.get("base_unpressed_db", 159.0))
	blown_out_attenuation_db = float(spec.get("blown_out_attenuation_db", 2.0))
	ai_hearing_radius_unpressed_m = float(spec.get("ai_hearing_radius_unpressed_m", 65.0))
	blowout_dispersion_multiplier = float(spec.get("blowout_dispersion_multiplier", 1.5))
	blowout_muzzle_flash_multiplier = float(spec.get("blowout_muzzle_flash_multiplier", 1.25))

	attenuation_curve_db.clear()
	var raw_curve: Variant = spec.get("attenuation_curve_db", [])
	if raw_curve is Array:
		for db_val: Variant in raw_curve:
			attenuation_curve_db.append(float(db_val))

	reset_durability()
	_config_loaded = true
	_sync_mesh_visibility()
	return true


func reset_durability() -> void:
	shots_fired = 0
	remaining_shots = max_shots
	current_state = SuppressorState.INTACT


func is_blown_out() -> bool:
	return current_state == SuppressorState.BLOWN_OUT


func get_wear_ratio() -> float:
	if max_shots <= 0:
		return 1.0
	return clampf(float(shots_fired) / float(max_shots), 0.0, 1.0)


func can_attach_to_weapon(weapon_id: String) -> bool:
	if not _config_loaded:
		load_configuration(suppressor_id, data_file_path)
	var norm_id: String = _normalize_weapon_id(weapon_id)
	if _incompatible_weapons.has(norm_id):
		return false
	return _compatible_weapons.has(norm_id)


func get_attachment_rejection_reason(weapon_id: String) -> String:
	if not _config_loaded:
		load_configuration(suppressor_id, data_file_path)
	var norm_id: String = _normalize_weapon_id(weapon_id)
	if _incompatible_weapons.has(norm_id):
		return String(_incompatible_weapons[norm_id])
	if _compatible_weapons.has(norm_id):
		return ""
	return "Weapon '%s' lacks Bheki's CZ-75 threaded barrel collar (M13.5x1 LH)." % weapon_id


func attach_to_weapon(weapon_id: String) -> Dictionary:
	if not can_attach_to_weapon(weapon_id):
		var reason: String = get_attachment_rejection_reason(weapon_id)
		attachment_rejected.emit(suppressor_id, weapon_id, reason)
		return {
			"attached": false,
			"weapon_id": weapon_id,
			"suppressor_id": suppressor_id,
			"reason": reason,
		}

	attached_weapon_id = _normalize_weapon_id(weapon_id)
	attachment_accepted.emit(suppressor_id, attached_weapon_id)
	return {
		"attached": true,
		"weapon_id": attached_weapon_id,
		"suppressor_id": suppressor_id,
		"reason": "",
	}


func detach_from_weapon() -> void:
	attached_weapon_id = ""


func get_next_shot_attenuation_db() -> float:
	if not _config_loaded:
		load_configuration(suppressor_id, data_file_path)
	if current_state == SuppressorState.BLOWN_OUT:
		return blown_out_attenuation_db
	var next_index: int = shots_fired
	if next_index >= max_shots:
		return blown_out_attenuation_db
	if next_index < attenuation_curve_db.size():
		return attenuation_curve_db[next_index]
	if not attenuation_curve_db.is_empty():
		return attenuation_curve_db[attenuation_curve_db.size() - 1]
	return blown_out_attenuation_db


func register_shot() -> Dictionary:
	if not _config_loaded:
		load_configuration(suppressor_id, data_file_path)

	var was_blown_out: bool = (current_state == SuppressorState.BLOWN_OUT)
	shots_fired += 1
	var shot_index: int = shots_fired

	var triggered_blowout: bool = false
	var attenuation_db: float = blown_out_attenuation_db

	if was_blown_out:
		remaining_shots = 0
		current_state = SuppressorState.BLOWN_OUT
		attenuation_db = blown_out_attenuation_db
	elif shot_index > max_shots:
		# Shot 5 on Mk. I (4-shot durability) or Shot 11 on Mk. II (10-shot durability)
		remaining_shots = 0
		current_state = SuppressorState.BLOWN_OUT
		attenuation_db = blown_out_attenuation_db
		triggered_blowout = true
	else:
		remaining_shots = max_shots - shot_index
		var curve_idx: int = shot_index - 1
		if curve_idx >= 0 and curve_idx < attenuation_curve_db.size():
			attenuation_db = attenuation_curve_db[curve_idx]
		else:
			attenuation_db = blown_out_attenuation_db
		current_state = _compute_non_blown_state(remaining_shots, max_shots)

	var effective_db: float = maxf(0.0, base_unpressed_db - attenuation_db)
	var hearing_radius_m: float = _compute_ai_hearing_radius_m(attenuation_db)
	var dispersion_mult: float = blowout_dispersion_multiplier if current_state == SuppressorState.BLOWN_OUT else 1.0
	var flash_mult: float = blowout_muzzle_flash_multiplier if current_state == SuppressorState.BLOWN_OUT else 0.18

	if triggered_blowout:
		baffle_blowout.emit(suppressor_id, attached_weapon_id, shot_index)

	shot_fired.emit(shot_index, remaining_shots, attenuation_db, effective_db, current_state)

	return {
		"suppressor_id": suppressor_id,
		"shot_index": shot_index,
		"remaining_shots": remaining_shots,
		"attenuation_db": attenuation_db,
		"effective_db": effective_db,
		"ai_hearing_radius_m": hearing_radius_m,
		"state": current_state,
		"triggered_blowout": triggered_blowout,
		"is_blown_out": current_state == SuppressorState.BLOWN_OUT,
		"dispersion_multiplier": dispersion_mult,
		"muzzle_flash_multiplier": flash_mult,
	}


func _sync_mesh_visibility() -> void:
	var mk1_node: Node = find_child("WPN04_Suppressor_Mk1", true, false)
	var mk2_node: Node = find_child("WPN04_Suppressor_Mk2", true, false)
	if mk1_node is Node3D:
		(mk1_node as Node3D).visible = (suppressor_id == MK1_ID)
	if mk2_node is Node3D:
		(mk2_node as Node3D).visible = (suppressor_id == MK2_ID)


func _compute_non_blown_state(rem: int, total: int) -> SuppressorState:
	if total <= 0:
		return SuppressorState.BLOWN_OUT
	if rem <= 1:
		return SuppressorState.CRITICAL
	var ratio: float = float(rem) / float(total)
	if ratio <= 0.5:
		return SuppressorState.WORN
	return SuppressorState.INTACT


func _compute_ai_hearing_radius_m(attenuation_db: float) -> float:
	var factor: float = pow(0.5, attenuation_db / 12.0)
	return clampf(ai_hearing_radius_unpressed_m * factor, 6.0, ai_hearing_radius_unpressed_m)


func _normalize_weapon_id(raw_id: String) -> String:
	return raw_id.strip_edges().to_lower()


func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}


func _apply_fallback_defaults(target_id: String) -> void:
	_compatible_weapons = ["cz75", "cz_75", "cz-75", "wpn_cz75", "cz75_b", "cz75_pre_b"]
	var tt_reason: String = "Tokarev TT-33 uses a non-threaded barrel with a tight slide bushing; Bheki's M13.5x1 LH / 1/2x28 collar cannot mount without fouling slide lockup."
	_incompatible_weapons = {
		"tt33": tt_reason,
		"tt_33": tt_reason,
		"tt-33": tt_reason,
		"wpn_tt33": tt_reason,
		"tokarev_tt33": tt_reason,
	}
	base_unpressed_db = 159.0
	ai_hearing_radius_unpressed_m = 65.0

	if target_id == MK2_ID:
		display_name = "Mk. II Machined Monocore Suppressor"
		max_shots = 10
		attenuation_curve_db = [34.5, 33.8, 33.0, 32.0, 30.8, 29.5, 28.0, 26.5, 24.8, 22.5]
		blown_out_attenuation_db = 3.5
		blowout_dispersion_multiplier = 1.30
		blowout_muzzle_flash_multiplier = 1.15
	else:
		suppressor_id = MK1_ID
		display_name = "Mk. I Oil-Filter Suppressor"
		max_shots = 4
		attenuation_curve_db = [32.0, 29.0, 24.5, 19.0]
		blown_out_attenuation_db = 2.0
		blowout_dispersion_multiplier = 1.65
		blowout_muzzle_flash_multiplier = 1.35

	reset_durability()

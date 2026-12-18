class_name Wpn03ScavengedController
extends Node3D

## WPN-03 Scarce Scavenged Drops Controller (Godot 4.3 Forward+, Strict-Typed GDScript)
## Setting: 100% Harare, Zimbabwe — Zero Gun Shops.
## Handles:
##   1) Syndicate Makarov PM: 9x18mm, 8-rd mag, stovepipe/FTE jam probability & Tap-Rack clearing.
##   2) Sawed-Off Double-Barrel Shotgun: 2-shell break-action hinge, 4-shell max scarce reserve (S05_04).

enum WeaponType {
	MAKAROV_PM,
	SAWED_OFF_DB,
}

enum JamState {
	NONE,
	STOVEPIPE_FTE,
	TAP_SEATED,
}

signal shot_fired(weapon_id: String, ammo_in_weapon: int, reserve_ammo: int, pellets: int)
signal dry_fire_clicked(weapon_id: String, reason: String)
signal weapon_jammed(weapon_id: String, jam_code: String, jam_probability: float)
signal tap_rack_step_completed(weapon_id: String, step_name: String)
signal jam_cleared(weapon_id: String)
signal break_action_toggled(weapon_id: String, is_open: bool, angle_deg: float)
signal reload_completed(weapon_id: String, loaded_count: int, reserve_ammo: int)

const ZERO_GUN_SHOPS_ENFORCED: bool = true
const DATA_JSON_PATH: String = "res://data/weapons/wpn03_scavenged_drops.json"

# Makarov PM constants
const MAKAROV_MAG_CAPACITY: int = 8
const MAKAROV_MAX_RESERVE: int = 16
const MAKAROV_BASE_JAM_PROB: float = 0.085
const MAKAROV_FOULING_PER_SHOT: float = 0.012
const MAKAROV_CONDITION_WEIGHT: float = 0.14
const MAKAROV_MIN_JAM_PROB: float = 0.03
const MAKAROV_MAX_JAM_PROB: float = 0.45
const MAKAROV_SLIDE_JAM_OFFSET_M: float = -0.022

# Sawed-Off Double-Barrel Shotgun constants (S05_04 scarce cap)
const DB_CHAMBER_CAPACITY: int = 2
const DB_MAX_SCARCE_RESERVE: int = 4
const DB_PELLETS_PER_SHELL: int = 8
const DB_HINGE_OPEN_DEG: float = -42.0

@export var weapon_type: WeaponType = WeaponType.MAKAROV_PM
@export_range(0.1, 1.0, 0.01) var condition: float = 0.62
@export var slide_pivot_path: NodePath = NodePath("Model/WPN03_Makarov_PM/Makarov_Slide_Pivot")
@export var stovepipe_casing_path: NodePath = NodePath("Model/WPN03_Makarov_PM/Makarov_Slide_Pivot/Makarov_Stovepipe_Casing")
@export var db_hinge_pivot_path: NodePath = NodePath("Model/WPN03_SawedOff_DB/DB_BarrelAssembly_Pivot")

var weapon_id: String = "wpn03_makarov_pm"
var ammo_in_weapon: int = MAKAROV_MAG_CAPACITY
var reserve_ammo: int = 8
var fouling: float = 0.0
var jam_state: JamState = JamState.NONE
var is_break_open: bool = false
var is_reloading: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _slide_base_pos: Vector3 = Vector3.ZERO
var _slide_pos_cached: bool = false


func _ready() -> void:
	_rng.randomize()
	configure_weapon(weapon_type)


func configure_weapon(target_type: WeaponType, initial_reserve: int = -1) -> void:
	weapon_type = target_type
	jam_state = JamState.NONE
	is_break_open = false
	is_reloading = false
	fouling = 0.0

	if weapon_type == WeaponType.MAKAROV_PM:
		weapon_id = "wpn03_makarov_pm"
		ammo_in_weapon = MAKAROV_MAG_CAPACITY
		reserve_ammo = clampi(initial_reserve if initial_reserve >= 0 else 8, 0, MAKAROV_MAX_RESERVE)
	else:
		weapon_id = "wpn03_sawed_off_db"
		ammo_in_weapon = DB_CHAMBER_CAPACITY
		# S05_04 hard scarcity cap: never exceed 4 reserve shells
		var default_res: int = 2
		reserve_ammo = clampi(initial_reserve if initial_reserve >= 0 else default_res, 0, DB_MAX_SCARCE_RESERVE)

	_sync_visual_nodes()


func set_deterministic_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func get_max_capacity() -> int:
	return MAKAROV_MAG_CAPACITY if weapon_type == WeaponType.MAKAROV_PM else DB_CHAMBER_CAPACITY


func get_max_reserve() -> int:
	return MAKAROV_MAX_RESERVE if weapon_type == WeaponType.MAKAROV_PM else DB_MAX_SCARCE_RESERVE


func add_scavenged_ammo(amount: int, source_tag: String = "scavenged_drop") -> int:
	if amount <= 0:
		return 0
	# Enforce zero gun shops rule in code as well as data
	if source_tag.to_lower().contains("shop") or source_tag.to_lower().contains("vendor"):
		push_warning("WPN-03 policy violation blocked: zero gun shops in Harare (%s)." % source_tag)
		return 0
	var before: int = reserve_ammo
	reserve_ammo = clampi(reserve_ammo + amount, 0, get_max_reserve())
	return reserve_ammo - before


func calculate_makarov_jam_probability() -> float:
	if weapon_type != WeaponType.MAKAROV_PM:
		return 0.0
	var wear_penalty: float = (1.0 - clampf(condition, 0.1, 1.0)) * MAKAROV_CONDITION_WEIGHT
	var raw_prob: float = MAKAROV_BASE_JAM_PROB + fouling + wear_penalty
	return clampf(raw_prob, MAKAROV_MIN_JAM_PROB, MAKAROV_MAX_JAM_PROB)


func can_fire() -> bool:
	if is_reloading or is_break_open:
		return false
	if jam_state != JamState.NONE:
		return false
	return ammo_in_weapon > 0


func attempt_fire(forced_roll: float = -1.0) -> bool:
	if is_reloading:
		dry_fire_clicked.emit(weapon_id, "reloading")
		return false
	if is_break_open:
		dry_fire_clicked.emit(weapon_id, "breech_open")
		return false
	if jam_state != JamState.NONE:
		dry_fire_clicked.emit(weapon_id, "jammed_stovepipe_fte")
		return false
	if ammo_in_weapon <= 0:
		dry_fire_clicked.emit(weapon_id, "empty")
		return false

	if weapon_type == WeaponType.MAKAROV_PM:
		return _fire_makarov(forced_roll)
	return _fire_sawed_off(1)


func attempt_fire_both_barrels() -> bool:
	if weapon_type != WeaponType.SAWED_OFF_DB:
		return attempt_fire()
	if not can_fire():
		dry_fire_clicked.emit(weapon_id, "unavailable")
		return false
	var shells_to_fire: int = mini(ammo_in_weapon, DB_CHAMBER_CAPACITY)
	return _fire_sawed_off(shells_to_fire)


func _fire_makarov(forced_roll: float) -> bool:
	ammo_in_weapon -= 1
	var jam_prob: float = calculate_makarov_jam_probability()
	var roll: float = forced_roll if forced_roll >= 0.0 else _rng.randf()

	# Shot fires, then extraction cycle can stovepipe/FTE on ejection
	fouling = minf(fouling + MAKAROV_FOULING_PER_SHOT, 0.30)
	shot_fired.emit(weapon_id, ammo_in_weapon, reserve_ammo, 1)

	if roll < jam_prob:
		jam_state = JamState.STOVEPIPE_FTE
		_sync_visual_nodes()
		weapon_jammed.emit(weapon_id, "stovepipe_fte", jam_prob)
	return true


func _fire_sawed_off(shells_fired: int) -> bool:
	var actual_shells: int = clampi(shells_fired, 1, ammo_in_weapon)
	ammo_in_weapon -= actual_shells
	shot_fired.emit(weapon_id, ammo_in_weapon, reserve_ammo, actual_shells * DB_PELLETS_PER_SHELL)
	return true


## Step-by-step realistic Tap-Rack clearing for Makarov PM stovepipe/FTE jam:
##   1st call: TAP magazine floorplate firmly -> JamState.TAP_SEATED
##   2nd call: RACK slide rearward to eject stovepiped brass -> JamState.NONE
func perform_tap_rack_step() -> bool:
	if weapon_type != WeaponType.MAKAROV_PM:
		return false
	if jam_state == JamState.STOVEPIPE_FTE:
		jam_state = JamState.TAP_SEATED
		tap_rack_step_completed.emit(weapon_id, "tap_magazine")
		return true
	if jam_state == JamState.TAP_SEATED:
		jam_state = JamState.NONE
		# Racking clears loose carbon/debris around the extractor
		fouling = maxf(fouling - 0.025, 0.0)
		_sync_visual_nodes()
		tap_rack_step_completed.emit(weapon_id, "rack_slide")
		jam_cleared.emit(weapon_id)
		return true
	return false


func reload_weapon() -> int:
	if weapon_type == WeaponType.MAKAROV_PM:
		return _reload_makarov()
	return reload_sawed_off_break_action()


func _reload_makarov() -> int:
	if jam_state != JamState.NONE:
		return 0
	var needed: int = MAKAROV_MAG_CAPACITY - ammo_in_weapon
	if needed <= 0 or reserve_ammo <= 0:
		return 0
	var loaded: int = mini(needed, reserve_ammo)
	ammo_in_weapon += loaded
	reserve_ammo -= loaded
	reload_completed.emit(weapon_id, loaded, reserve_ammo)
	return loaded


## Break-action 2-shell reload respecting the 4-shell scarce reserve from S05_04.
func open_break_action() -> bool:
	if weapon_type != WeaponType.SAWED_OFF_DB or is_break_open:
		return false
	is_break_open = true
	_sync_visual_nodes()
	break_action_toggled.emit(weapon_id, true, DB_HINGE_OPEN_DEG)
	return true


func close_break_action() -> bool:
	if weapon_type != WeaponType.SAWED_OFF_DB or not is_break_open:
		return false
	is_break_open = false
	_sync_visual_nodes()
	break_action_toggled.emit(weapon_id, false, 0.0)
	return true


func reload_sawed_off_break_action() -> int:
	if weapon_type != WeaponType.SAWED_OFF_DB:
		return 0
	var needed: int = DB_CHAMBER_CAPACITY - ammo_in_weapon
	if needed <= 0 or reserve_ammo <= 0:
		return 0
	is_reloading = true
	if not is_break_open:
		open_break_action()
	var shells_loaded: int = mini(needed, reserve_ammo)
	ammo_in_weapon += shells_loaded
	reserve_ammo -= shells_loaded
	close_break_action()
	is_reloading = false
	reload_completed.emit(weapon_id, shells_loaded, reserve_ammo)
	return shells_loaded


func _sync_visual_nodes() -> void:
	if weapon_type == WeaponType.MAKAROV_PM:
		var slide: Node3D = get_node_or_null(slide_pivot_path) as Node3D
		if slide != null:
			if not _slide_pos_cached:
				_slide_base_pos = slide.position
				_slide_pos_cached = true
			var offset: float = MAKAROV_SLIDE_JAM_OFFSET_M if jam_state != JamState.NONE else 0.0
			slide.position = _slide_base_pos + Vector3(0.0, 0.0, offset)
		var stovepipe: Node3D = get_node_or_null(stovepipe_casing_path) as Node3D
		if stovepipe != null:
			stovepipe.visible = (jam_state != JamState.NONE)
	else:
		var hinge: Node3D = get_node_or_null(db_hinge_pivot_path) as Node3D
		if hinge != null:
			hinge.rotation_degrees.x = DB_HINGE_OPEN_DEG if is_break_open else 0.0

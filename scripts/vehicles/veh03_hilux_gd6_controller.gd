# VEH-03: Syndicate White Toyota Hilux 2.8 GD-6 Twin-Cab Controller
# Extends HarareVehicle (SYS-01) with:
#   - Interactable left-rear fuel flap sabotage hook (open/close/contaminate -> pursuit stall)
#   - Tier 1-3 Shadow Heat AI (SYS-03) pursuit & surveillance state machine:
#       Tier 0 (CLEAR)           : Parked / passive idle
#       Tier 1 (STATIC_SPOTTERS) : Stationary tinted-glass surveillance, spots off
#       Tier 2 (SILENT_ZRP_BOXIN): Silent cordon box-in around last known position (no sirens)
#       Tier 3 (VIPERS_SWEEP)    : Viper's tactical RF-trace pursuit (yields to air_gap_mode)
extends HarareVehicle
class_name Veh03HiluxGd6Controller

enum PursuitMode {
	IDLE = 0,
	TIER1_SURVEILLANCE = 1,
	TIER2_SILENT_BOXIN = 2,
	TIER3_VIPERS_SWEEP = 3,
	DISABLED_SABOTAGED = 4,
}

signal fuel_flap_toggled(is_open: bool)
signal fuel_flap_sabotaged(contaminant: String, actor_id: String)
signal engine_stalled_by_sabotage()
signal shadow_heat_mode_changed(tier: int, mode_name: String)
signal bullbar_spots_changed(active: bool)

const DEFAULT_DATA_PATH: String = "res://data/vehicles/veh03_hilux_gd6.json"
const MODE_NAMES: Dictionary = {
	PursuitMode.IDLE: "IDLE",
	PursuitMode.TIER1_SURVEILLANCE: "TIER1_SURVEILLANCE",
	PursuitMode.TIER2_SILENT_BOXIN: "TIER2_SILENT_BOXIN",
	PursuitMode.TIER3_VIPERS_SWEEP: "TIER3_VIPERS_SWEEP",
	PursuitMode.DISABLED_SABOTAGED: "DISABLED_SABOTAGED",
}

@export var vehicle_id: String = "veh03_hilux_gd6"
@export var data_path: String = DEFAULT_DATA_PATH
@export var fuel_flap_anchor_path: NodePath = NodePath("FuelFlapAnchor")
@export var fuel_flap_area_path: NodePath = NodePath("FuelFlapInteractArea")
@export var bullbar_spot_paths: Array[NodePath] = [
	NodePath("BullbarSpotLeft"),
	NodePath("BullbarSpotRight"),
]
@export var sabotage_stall_delay_s: float = 8.0
@export var tier2_boxin_speed_kmh: float = 78.0
@export var tier3_sweep_speed_kmh: float = 148.0

var vehicle_data: Dictionary = {}
var fuel_flap_open: bool = false
var fuel_sabotaged: bool = false
var fuel_contaminant: String = ""
var sabotage_elapsed_s: float = 0.0
var engine_stalled: bool = false

var shadow_heat_tier: int = 0
var pursuit_mode: int = PursuitMode.IDLE
var rf_trace_locked: bool = false
var target_air_gap_active: bool = false
var pursuit_target_position: Vector3 = Vector3.ZERO
var bullbar_spots_active: bool = false


func _ready() -> void:
	add_to_group(&"veh03_hilux_gd6")
	add_to_group(&"syndicate_vehicles")
	add_to_group(&"shadow_heat_pursuit_unit")
	vehicle_display_name = "Syndicate Toyota Hilux 2.8 GD-6 Twin-Cab"
	max_engine_force = 4200.0
	max_brake_force = 135.0
	top_speed_kmh = 175.0
	load_vehicle_data()
	_set_bullbar_spots(false)
	_connect_shadow_heat_director()


func load_vehicle_data() -> Dictionary:
	vehicle_data = {}
	if data_path.is_empty() or not FileAccess.file_exists(data_path):
		return vehicle_data
	var raw: String = FileAccess.get_file_as_string(data_path)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		vehicle_data = parsed as Dictionary
	return vehicle_data


func _connect_shadow_heat_director() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group(&"shadow_heat_director"):
		if node.has_signal("tier_changed"):
			if not node.is_connected("tier_changed", Callable(self, "_on_shadow_heat_tier_changed")):
				node.connect("tier_changed", Callable(self, "_on_shadow_heat_tier_changed"))
		if node.has_signal("air_gap_required"):
			if not node.is_connected("air_gap_required", Callable(self, "_on_air_gap_signal")):
				node.connect("air_gap_required", Callable(self, "_on_air_gap_signal"))


func _on_shadow_heat_tier_changed(_prev_tier: int, new_tier: int, _reason: String) -> void:
	apply_shadow_heat_tier(new_tier)


func _on_air_gap_signal(active: bool) -> void:
	# When air_gap_required is active, RF trace is hunting until player enables air-gap
	rf_trace_locked = active and not target_air_gap_active


func set_player_air_gap_mode(air_gap_enabled: bool) -> void:
	target_air_gap_active = air_gap_enabled
	if air_gap_enabled:
		rf_trace_locked = false
	elif shadow_heat_tier >= 3 and not engine_stalled:
		rf_trace_locked = true


func apply_shadow_heat_tier(tier: int, target_pos: Vector3 = Vector3.ZERO) -> void:
	shadow_heat_tier = clampi(tier, 0, 4)
	if target_pos != Vector3.ZERO:
		pursuit_target_position = target_pos

	if engine_stalled:
		pursuit_mode = PursuitMode.DISABLED_SABOTAGED
		rf_trace_locked = false
		_set_bullbar_spots(false)
		shadow_heat_mode_changed.emit(shadow_heat_tier, get_pursuit_mode_name())
		return

	match shadow_heat_tier:
		0:
			pursuit_mode = PursuitMode.IDLE
			rf_trace_locked = false
			_set_bullbar_spots(false)
		1:
			pursuit_mode = PursuitMode.TIER1_SURVEILLANCE
			rf_trace_locked = false
			_set_bullbar_spots(false)
		2:
			pursuit_mode = PursuitMode.TIER2_SILENT_BOXIN
			rf_trace_locked = false
			_set_bullbar_spots(false) # Silent cordon — no sirens or high-beam telegraphing
		_:
			pursuit_mode = PursuitMode.TIER3_VIPERS_SWEEP
			rf_trace_locked = not target_air_gap_active
			_set_bullbar_spots(true)

	shadow_heat_mode_changed.emit(shadow_heat_tier, get_pursuit_mode_name())


func get_pursuit_mode_name() -> String:
	return str(MODE_NAMES.get(pursuit_mode, "IDLE"))


func get_active_speed_cap_kmh() -> float:
	if engine_stalled:
		return 0.0
	match pursuit_mode:
		PursuitMode.TIER2_SILENT_BOXIN:
			return tier2_boxin_speed_kmh
		PursuitMode.TIER3_VIPERS_SWEEP:
			return tier3_sweep_speed_kmh
		_:
			return top_speed_kmh


func _set_bullbar_spots(active: bool) -> void:
	bullbar_spots_active = active
	for p in bullbar_spot_paths:
		var l := get_node_or_null(p)
		if l is Light3D:
			(l as Light3D).visible = active
	bullbar_spots_changed.emit(active)


# ------------------------------------------------------------------------------
# Interactable Left-Rear Fuel Flap Sabotage API
# ------------------------------------------------------------------------------
func open_fuel_flap() -> bool:
	if not fuel_flap_open:
		fuel_flap_open = true
		fuel_flap_toggled.emit(true)
	return fuel_flap_open


func close_fuel_flap() -> bool:
	if fuel_flap_open:
		fuel_flap_open = false
		fuel_flap_toggled.emit(false)
	return not fuel_flap_open


func sabotage_fuel_tank(actor_id: String = "player", contaminant: String = "water_sugar_slurry") -> bool:
	if not fuel_flap_open:
		open_fuel_flap()
	if fuel_sabotaged:
		return false
	fuel_sabotaged = true
	fuel_contaminant = contaminant
	sabotage_elapsed_s = 0.0
	fuel_flap_sabotaged.emit(contaminant, actor_id)
	return true


func advance_sabotage_timer(delta: float) -> void:
	if not fuel_sabotaged or engine_stalled:
		return
	if pursuit_mode in [PursuitMode.TIER2_SILENT_BOXIN, PursuitMode.TIER3_VIPERS_SWEEP] or driver != null:
		sabotage_elapsed_s += maxf(0.0, delta)
		if sabotage_elapsed_s >= sabotage_stall_delay_s:
			engine_stalled = true
			pursuit_mode = PursuitMode.DISABLED_SABOTAGED
			rf_trace_locked = false
			engine_force = 0.0
			brake = max_brake_force
			_set_bullbar_spots(false)
			engine_stalled_by_sabotage.emit()
			shadow_heat_mode_changed.emit(shadow_heat_tier, get_pursuit_mode_name())


func _physics_process(delta: float) -> void:
	advance_sabotage_timer(delta)
	if engine_stalled:
		engine_force = 0.0
		brake = max_brake_force
		steering = move_toward(steering, 0.0, delta * 3.0)
		return
	super._physics_process(delta)

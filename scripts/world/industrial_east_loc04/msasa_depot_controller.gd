# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Strict-Typed, Zero Warnings)
# Task:    LOC-04 (Msasa Fuel Depot Controller — Bulk Tanks, Bay 2 Gantry, Valves)
# File:    res://scripts/world/industrial_east_loc04/msasa_depot_controller.gd
# Parent:  ZoneRoot_IndustrialEast (Msasa Industrial Corridor)
# ==============================================================================
class_name MsasaDepotController
extends Node3D

enum ValveState {
	CLOSED = 0,
	OPEN = 1,
	PRESSURIZED = 2,
	VENTING_SABOTAGED = 3,
	LOCKED_OUT = 4,
}

signal socket_focus_changed(socket_id: String, prompt_text: String)
signal valve_state_changed(valve_id: String, previous_state: int, new_state: int, actor: Node3D)
signal bay2_gantry_flow_changed(is_flowing: bool, flow_rate_lpm: float)
signal tank_pressure_changed(tank_id: String, pressure_bar: float)
signal fuel_hazard_triggered(hazard_type: String, source_valve_id: String)
signal depot_zesa_state_changed(is_blackout: bool, security_blind: bool)
signal security_gate_toggled(is_open: bool, actor: Node3D)

const PLAYER_COLLISION_LAYER_MASK: int = 2
const VALVE_MAIN_INTAKE: String = "valve_main_intake_v1"
const VALVE_TANK01_FEED: String = "valve_tank01_feed_v2"
const VALVE_BAY2_GANTRY: String = "valve_bay2_gantry_v3"
const VALVE_BUND_DRAIN: String = "valve_bund_drain_v4"
const BAY2_NOMINAL_FLOW_LPM: float = 1450.0
const NOMINAL_MANIFOLD_BAR: float = 4.2
const ATS_BLIND_SPOT_SEC: float = 12.0
const CONTAMINATED_BLACKOUT_SEC: float = 90.0

@export var valve_main_intake_path: NodePath = NodePath("FuelValves/Valve_MainIntake_V1")
@export var valve_tank01_feed_path: NodePath = NodePath("FuelValves/Valve_Tank01Feed_V2")
@export var valve_bay2_gantry_path: NodePath = NodePath("FuelValves/Valve_Bay2Gantry_V3")
@export var valve_bund_drain_path: NodePath = NodePath("FuelValves/Valve_BundDrain_V4")
@export var bay2_pump_socket_path: NodePath = NodePath("Bay2LoadingGantry/Bay2PumpControlSocket")
@export var security_gate_socket_path: NodePath = NodePath("PerimeterSecurity/DepotSecurityGateSocket")

@export var yard_floodlights_path: NodePath = NodePath("Lighting/YardFloodlights")
@export var gantry_worklights_path: NodePath = NodePath("Lighting/Bay2GantryWorklights")
@export var hazard_beacons_path: NodePath = NodePath("Lighting/HazardBeacons")
@export var security_boom_path: NodePath = NodePath("PerimeterSecurity/GateBoomArm")

@export var initial_zesa_blackout: bool = false

var active_socket_id: String = ""
var is_zesa_blackout: bool = false
var is_bay2_pump_enabled: bool = false
var is_bay2_flowing: bool = false
var is_security_gate_open: bool = false
var is_diesel_sabotaged: bool = false

var _valve_states: Dictionary = {
	VALVE_MAIN_INTAKE: ValveState.OPEN,
	VALVE_TANK01_FEED: ValveState.CLOSED,
	VALVE_BAY2_GANTRY: ValveState.CLOSED,
	VALVE_BUND_DRAIN: ValveState.CLOSED,
}

var _tank_pressures_bar: Dictionary = {
	"Tank_01_Diesel_North": 2.4,
	"Tank_02_Petrol_North": 2.6,
	"Tank_03_Diesel_South": 2.2,
	"Tank_04_JetA1_Reserve": 1.9,
}

var _socket_prompts: Dictionary = {}
var _yard_floodlights: Node3D = null
var _gantry_worklights: Node3D = null
var _hazard_beacons: Node3D = null
var _security_boom: Node3D = null
var _blind_spot_timer_sec: float = 0.0
var _hazard_active: bool = false


func _ready() -> void:
	if not is_in_group(&"loc04_precinct"):
		add_to_group(&"loc04_precinct")
	if not is_in_group(&"zesa_listener"):
		add_to_group(&"zesa_listener")

	_yard_floodlights = get_node_or_null(yard_floodlights_path) as Node3D
	_gantry_worklights = get_node_or_null(gantry_worklights_path) as Node3D
	_hazard_beacons = get_node_or_null(hazard_beacons_path) as Node3D
	_security_boom = get_node_or_null(security_boom_path) as Node3D

	_register_trigger(VALVE_MAIN_INTAKE, valve_main_intake_path, "Cycle Main Intake Valve (V1)")
	_register_trigger(VALVE_TANK01_FEED, valve_tank01_feed_path, "Cycle Tank 01 Diesel Feed Valve (V2)")
	_register_trigger(VALVE_BAY2_GANTRY, valve_bay2_gantry_path, "Cycle Bay 2 Gantry Manifold Valve (V3)")
	_register_trigger(VALVE_BUND_DRAIN, valve_bund_drain_path, "Cycle Containment Bund Drain Valve (V4)")
	_register_trigger("bay2_pump_control", bay2_pump_socket_path, "Toggle Bay 2 Gantry Transfer Pump")
	_register_trigger("security_gate", security_gate_socket_path, "Operate Depot Perimeter Boom Gate")

	set_zesa_blackout(initial_zesa_blackout)
	_recompute_manifold_flow()
	_apply_gate_boom_transform()
	_apply_hazard_visuals()


func _process(delta: float) -> void:
	if _blind_spot_timer_sec > 0.0:
		_blind_spot_timer_sec = maxf(0.0, _blind_spot_timer_sec - delta)
		if _blind_spot_timer_sec == 0.0:
			depot_zesa_state_changed.emit(is_zesa_blackout, false)


func set_zesa_blackout(blackout: bool) -> void:
	is_zesa_blackout = blackout
	if is_zesa_blackout:
		_blind_spot_timer_sec = CONTAMINATED_BLACKOUT_SEC if is_diesel_sabotaged else ATS_BLIND_SPOT_SEC
	else:
		_blind_spot_timer_sec = 0.0

	if _yard_floodlights != null:
		_yard_floodlights.visible = not is_zesa_blackout
	if _gantry_worklights != null:
		_gantry_worklights.visible = not is_zesa_blackout

	_recompute_manifold_flow()
	depot_zesa_state_changed.emit(is_zesa_blackout, _blind_spot_timer_sec > 0.0)


func on_zesa_blackout(blackout: bool) -> void:
	set_zesa_blackout(blackout)


func get_valve_state(valve_id: String) -> int:
	return int(_valve_states.get(valve_id, ValveState.CLOSED))


func get_valve_state_name(valve_id: String) -> String:
	var state_val: int = get_valve_state(valve_id)
	match state_val:
		ValveState.CLOSED:
			return "CLOSED"
		ValveState.OPEN:
			return "OPEN"
		ValveState.PRESSURIZED:
			return "PRESSURIZED"
		ValveState.VENTING_SABOTAGED:
			return "VENTING_SABOTAGED"
		ValveState.LOCKED_OUT:
			return "LOCKED_OUT"
		_:
			return "UNKNOWN"


func set_valve_state(valve_id: String, new_state: int, actor: Node3D = null) -> bool:
	if not _valve_states.has(valve_id):
		return false
	var prev_state: int = int(_valve_states.get(valve_id, ValveState.CLOSED))
	if prev_state == ValveState.LOCKED_OUT and new_state != ValveState.CLOSED:
		return false
	if prev_state == new_state:
		return false

	_valve_states[valve_id] = new_state
	valve_state_changed.emit(valve_id, prev_state, new_state, actor)

	if new_state == ValveState.VENTING_SABOTAGED:
		_hazard_active = true
		if valve_id == VALVE_TANK01_FEED:
			is_diesel_sabotaged = true
		var hazard_kind: String = "bund_fuel_spill" if valve_id == VALVE_BUND_DRAIN else "vapor_pressure_vent"
		fuel_hazard_triggered.emit(hazard_kind, valve_id)

	_recompute_manifold_flow()
	_apply_hazard_visuals()
	return true


func sabotage_valve(valve_id: String, actor: Node3D = null) -> bool:
	return set_valve_state(valve_id, ValveState.VENTING_SABOTAGED, actor)


func interact_active_socket(actor: Node3D) -> bool:
	if active_socket_id.is_empty():
		return false
	return interact_socket(active_socket_id, actor)


func interact_socket(socket_id: String, actor: Node3D) -> bool:
	if _valve_states.has(socket_id):
		return _cycle_valve(socket_id, actor)
	match socket_id:
		"bay2_pump_control":
			if is_zesa_blackout:
				return false
			is_bay2_pump_enabled = not is_bay2_pump_enabled
			_recompute_manifold_flow()
			return true
		"security_gate":
			is_security_gate_open = not is_security_gate_open
			_apply_gate_boom_transform()
			security_gate_toggled.emit(is_security_gate_open, actor)
			return true
		_:
			return false


func get_tank_pressure_bar(tank_id: String) -> float:
	return float(_tank_pressures_bar.get(tank_id, 0.0))


func is_bay2_ready_for_tanker() -> bool:
	return is_bay2_flowing and not _hazard_active


func _cycle_valve(valve_id: String, actor: Node3D) -> bool:
	var current: int = get_valve_state(valve_id)
	var next_state: int = ValveState.OPEN
	if current == ValveState.CLOSED:
		next_state = ValveState.OPEN
	elif current == ValveState.OPEN:
		next_state = ValveState.PRESSURIZED
	elif current == ValveState.PRESSURIZED:
		next_state = ValveState.CLOSED
	elif current == ValveState.VENTING_SABOTAGED:
		next_state = ValveState.CLOSED
	else:
		return false
	return set_valve_state(valve_id, next_state, actor)


func _recompute_manifold_flow() -> void:
	var intake_open: bool = get_valve_state(VALVE_MAIN_INTAKE) in [ValveState.OPEN, ValveState.PRESSURIZED]
	var tank01_open: bool = get_valve_state(VALVE_TANK01_FEED) in [ValveState.OPEN, ValveState.PRESSURIZED]
	var gantry_open: bool = get_valve_state(VALVE_BAY2_GANTRY) in [ValveState.OPEN, ValveState.PRESSURIZED]
	var bund_venting: bool = get_valve_state(VALVE_BUND_DRAIN) == ValveState.VENTING_SABOTAGED

	var next_flowing: bool = (not is_zesa_blackout) and is_bay2_pump_enabled and intake_open and tank01_open and gantry_open and (not bund_venting)
	var next_rate: float = BAY2_NOMINAL_FLOW_LPM if next_flowing else 0.0

	var target_tank01_bar: float = NOMINAL_MANIFOLD_BAR if (intake_open and tank01_open) else 2.4
	if get_valve_state(VALVE_TANK01_FEED) == ValveState.VENTING_SABOTAGED:
		target_tank01_bar = 0.6
	var old_bar: float = float(_tank_pressures_bar.get("Tank_01_Diesel_North", 2.4))
	if not is_equal_approx(old_bar, target_tank01_bar):
		_tank_pressures_bar["Tank_01_Diesel_North"] = target_tank01_bar
		tank_pressure_changed.emit("Tank_01_Diesel_North", target_tank01_bar)

	if next_flowing != is_bay2_flowing:
		is_bay2_flowing = next_flowing
		bay2_gantry_flow_changed.emit(is_bay2_flowing, next_rate)


func _register_trigger(socket_id: String, path: NodePath, prompt: String) -> void:
	var area: Area3D = get_node_or_null(path) as Area3D
	if area == null:
		return
	_socket_prompts[socket_id] = prompt
	area.body_entered.connect(_on_trigger_body_entered.bind(socket_id))
	area.body_exited.connect(_on_trigger_body_exited.bind(socket_id))


func _is_player_body(body: Node3D) -> bool:
	if body.is_in_group(&"player"):
		return true
	var physics_body: CollisionObject3D = body as CollisionObject3D
	if physics_body != null:
		return (physics_body.collision_layer & PLAYER_COLLISION_LAYER_MASK) != 0
	return false


func _on_trigger_body_entered(body: Node3D, socket_id: String) -> void:
	if not _is_player_body(body):
		return
	active_socket_id = socket_id
	var prompt_text: String = str(_socket_prompts.get(socket_id, ""))
	socket_focus_changed.emit(socket_id, prompt_text)


func _on_trigger_body_exited(body: Node3D, socket_id: String) -> void:
	if not _is_player_body(body):
		return
	if active_socket_id == socket_id:
		active_socket_id = ""
		socket_focus_changed.emit("", "")


func _apply_gate_boom_transform() -> void:
	if _security_boom == null:
		return
	var rot: Vector3 = _security_boom.rotation_degrees
	rot.z = 78.0 if is_security_gate_open else 0.0
	_security_boom.rotation_degrees = rot


func _apply_hazard_visuals() -> void:
	var any_venting: bool = false
	for key: Variant in _valve_states.keys():
		if int(_valve_states.get(key, ValveState.CLOSED)) == ValveState.VENTING_SABOTAGED:
			any_venting = true
			break
	_hazard_active = any_venting
	if _hazard_beacons != null:
		_hazard_beacons.visible = _hazard_active or is_zesa_blackout

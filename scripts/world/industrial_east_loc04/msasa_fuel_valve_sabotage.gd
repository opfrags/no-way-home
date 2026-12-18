# LOC-04: Msasa Fuel Depot Bay 2 — Interactive Sabotagable Fuel Valve
# Handles M12 / S05 valve sabotage transitions, manifold pressure drop, and hazard alarm signal.
extends Node3D
class_name MsasaFuelValveSabotage

enum ValveState {
	SEALED,
	TAMPERING,
	SABOTAGED,
	VENTED,
}

signal valve_state_changed(valve_id: String, new_state: int)
signal pressure_changed(valve_id: String, pressure_bar: float)
signal hazard_alarm_triggered(valve_id: String, bay_id: String, pressure_bar: float)

@export var valve_id: String = "bay2_valve_01"
@export var bay_id: String = "bay_2"
@export var nominal_pressure_bar: float = 6.4
@export var sabotaged_pressure_bar: float = 1.8
@export var alarm_pressure_threshold_bar: float = 2.5
@export var sabotage_duration_s: float = 3.0
@export var hazard_light_path: NodePath = NodePath("HazardBeaconLight")
@export var hiss_audio_path: NodePath = NodePath("PressureHissAudio")

var state: ValveState = ValveState.SEALED
var current_pressure_bar: float = 6.4
var tamper_progress_s: float = 0.0
var hazard_alarm_active: bool = false


func _ready() -> void:
	add_to_group(&"msasa_fuel_valve")
	add_to_group(&"loc04_interactable")
	add_to_group(&"m12_sabotage_target")
	current_pressure_bar = nominal_pressure_bar
	_sync_visuals()


func begin_sabotage() -> bool:
	if state != ValveState.SEALED:
		return false
	tamper_progress_s = 0.0
	_set_state(ValveState.TAMPERING)
	return true


func advance_sabotage(delta: float) -> bool:
	if delta <= 0.0 or state != ValveState.TAMPERING:
		return false
	tamper_progress_s = minf(tamper_progress_s + delta, sabotage_duration_s)
	var ratio: float = clampf(tamper_progress_s / maxf(0.01, sabotage_duration_s), 0.0, 1.0)
	_set_pressure(lerpf(nominal_pressure_bar, sabotaged_pressure_bar, ratio))
	if tamper_progress_s >= sabotage_duration_s:
		return complete_sabotage()
	return false


func complete_sabotage() -> bool:
	if state == ValveState.SABOTAGED or state == ValveState.VENTED:
		return false
	tamper_progress_s = sabotage_duration_s
	_set_pressure(sabotaged_pressure_bar)
	_set_state(ValveState.SABOTAGED)
	_trigger_hazard_alarm()
	return true


func vent_line() -> bool:
	if state != ValveState.SABOTAGED:
		return false
	_set_pressure(0.0)
	_set_state(ValveState.VENTED)
	_trigger_hazard_alarm()
	return true


func reset_valve() -> void:
	tamper_progress_s = 0.0
	hazard_alarm_active = false
	_set_pressure(nominal_pressure_bar)
	_set_state(ValveState.SEALED)
	_sync_visuals()


func is_sabotaged() -> bool:
	return state == ValveState.SABOTAGED or state == ValveState.VENTED


func get_pressure_ratio() -> float:
	if nominal_pressure_bar <= 0.0:
		return 0.0
	return clampf(current_pressure_bar / nominal_pressure_bar, 0.0, 1.0)


func _set_state(new_state: ValveState) -> void:
	if state == new_state:
		return
	state = new_state
	valve_state_changed.emit(valve_id, int(new_state))
	_sync_visuals()


func _set_pressure(new_pressure: float) -> void:
	var clamped: float = maxf(0.0, new_pressure)
	if is_equal_approx(current_pressure_bar, clamped):
		return
	current_pressure_bar = clamped
	pressure_changed.emit(valve_id, current_pressure_bar)
	if current_pressure_bar <= alarm_pressure_threshold_bar and not hazard_alarm_active and state != ValveState.SEALED:
		_trigger_hazard_alarm()


func _trigger_hazard_alarm() -> void:
	if hazard_alarm_active:
		return
	hazard_alarm_active = true
	_sync_visuals()
	hazard_alarm_triggered.emit(valve_id, bay_id, current_pressure_bar)


func _sync_visuals() -> void:
	var light := get_node_or_null(hazard_light_path)
	if light is OmniLight3D:
		(light as OmniLight3D).visible = hazard_alarm_active
	var audio := get_node_or_null(hiss_audio_path)
	if audio is AudioStreamPlayer3D:
		var player := audio as AudioStreamPlayer3D
		if hazard_alarm_active and player.stream != null and not player.playing:
			player.play()
		elif not hazard_alarm_active and player.playing:
			player.stop()

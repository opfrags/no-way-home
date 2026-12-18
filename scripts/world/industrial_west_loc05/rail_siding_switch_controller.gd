# LOC-05: NRZ Goods Rail Siding Switch Controller
# Tracks siding switch state (MAIN_LINE / SIDING_SPUR), updates lever orientation & signal lamp, and emits state signal.
extends Node3D
class_name RailSidingSwitchController

enum SidingSwitchState {
	MAIN_LINE,
	SIDING_SPUR,
}

signal siding_switch_state_changed(
	new_state: SidingSwitchState,
	previous_state: SidingSwitchState,
	actor_id: String
)

@export var switch_id: String = "nrz_lytton_siding_switch_01"
@export var initial_state: SidingSwitchState = SidingSwitchState.MAIN_LINE
@export var lever_pivot_path: NodePath = NodePath("SwitchLeverPivot")
@export var signal_lamp_path: NodePath = NodePath("SwitchSignalLamp")
@export var main_line_angle_deg: float = -22.0
@export var siding_spur_angle_deg: float = 22.0
@export var locked: bool = false

var current_state: SidingSwitchState = SidingSwitchState.MAIN_LINE
var last_actor_id: String = ""


func _ready() -> void:
	add_to_group(&"loc05_rail_switches")
	add_to_group(&"nrz_rail_infrastructure")
	current_state = initial_state
	_apply_switch_visuals()


func set_switch_state(target_state: SidingSwitchState, actor_id: String = "player") -> bool:
	if locked or current_state == target_state:
		return false
	var prev_state: SidingSwitchState = current_state
	current_state = target_state
	last_actor_id = actor_id
	_apply_switch_visuals()
	siding_switch_state_changed.emit(current_state, prev_state, actor_id)
	return true


func toggle_switch(actor_id: String = "player") -> SidingSwitchState:
	var target: SidingSwitchState = (
		SidingSwitchState.SIDING_SPUR
		if current_state == SidingSwitchState.MAIN_LINE
		else SidingSwitchState.MAIN_LINE
	)
	set_switch_state(target, actor_id)
	return current_state


func get_state_name() -> String:
	return "MAIN_LINE" if current_state == SidingSwitchState.MAIN_LINE else "SIDING_SPUR"


func is_routed_to_siding() -> bool:
	return current_state == SidingSwitchState.SIDING_SPUR


func _apply_switch_visuals() -> void:
	var pivot := get_node_or_null(lever_pivot_path) as Node3D
	if pivot != null:
		var angle_deg: float = (
			main_line_angle_deg
			if current_state == SidingSwitchState.MAIN_LINE
			else siding_spur_angle_deg
		)
		pivot.rotation_degrees.z = angle_deg

	var lamp := get_node_or_null(signal_lamp_path) as Light3D
	if lamp != null:
		if current_state == SidingSwitchState.MAIN_LINE:
			lamp.light_color = Color(0.25, 0.95, 0.35, 1.0)
		else:
			lamp.light_color = Color(1.0, 0.68, 0.15, 1.0)

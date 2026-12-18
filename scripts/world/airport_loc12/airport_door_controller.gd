class_name AirportDoorController
extends Node3D
## Controls motorized customs bay roller shutters and private charter hangar sliding steel doors
## in LOC-12 (Airport District), with ZESA / backup-generator power gating and manual override.

enum DoorState {
	CLOSED,
	OPENING,
	OPEN,
	CLOSING,
	LOCKED_OUT,
}

signal door_state_changed(door_id: String, new_state: int, state_name: String)
signal security_breach_triggered(door_id: String, reason: String)

@export var door_id: String = "door_unnamed"
@export var door_type: String = "sliding_hangar"  # "sliding_hangar" | "customs_shutter" | "boom_gate"
@export var requires_power: bool = true
@export var travel_duration_sec: float = 4.5
@export var initial_open_ratio: float = 0.0
@export var start_locked: bool = false
@export var blocker_collider_path: NodePath = NodePath("")

var current_state: int = DoorState.CLOSED
var open_ratio: float = 0.0
var is_powered: bool = true
var is_manually_overridden: bool = false

var _target_ratio: float = 0.0
var _blocker_collider: CollisionShape3D = null


func _ready() -> void:
	add_to_group(&"loc12_door_controller")
	open_ratio = clampf(initial_open_ratio, 0.0, 1.0)
	_target_ratio = open_ratio
	if not blocker_collider_path.is_empty():
		_blocker_collider = get_node_or_null(blocker_collider_path) as CollisionShape3D

	if start_locked:
		current_state = DoorState.LOCKED_OUT
	elif open_ratio >= 0.95:
		current_state = DoorState.OPEN
	else:
		current_state = DoorState.CLOSED
	_sync_collider()


func _process(delta: float) -> void:
	if current_state != DoorState.OPENING and current_state != DoorState.CLOSING:
		return
	if requires_power and not is_powered and not is_manually_overridden:
		return

	var step := delta / maxf(travel_duration_sec, 0.1)
	if current_state == DoorState.OPENING:
		open_ratio = minf(1.0, open_ratio + step)
		if open_ratio >= 0.999:
			open_ratio = 1.0
			_set_state(DoorState.OPEN)
	elif current_state == DoorState.CLOSING:
		open_ratio = maxf(0.0, open_ratio - step)
		if open_ratio <= 0.001:
			open_ratio = 0.0
			_set_state(DoorState.CLOSED)
	_sync_collider()


func set_power_available(powered: bool) -> void:
	is_powered = powered


func request_open(bypass_lock: bool = false) -> bool:
	if current_state == DoorState.LOCKED_OUT and not bypass_lock:
		return false
	if requires_power and not is_powered and not is_manually_overridden:
		return false
	_target_ratio = 1.0
	if open_ratio >= 0.999:
		_set_state(DoorState.OPEN)
	else:
		_set_state(DoorState.OPENING)
	return true


func request_close() -> bool:
	if requires_power and not is_powered and not is_manually_overridden:
		return false
	_target_ratio = 0.0
	if open_ratio <= 0.001:
		_set_state(DoorState.CLOSED)
	else:
		_set_state(DoorState.CLOSING)
	return true


func set_locked(locked: bool) -> void:
	if locked:
		_set_state(DoorState.LOCKED_OUT)
	else:
		_set_state(DoorState.OPEN if open_ratio >= 0.95 else DoorState.CLOSED)


func trigger_manual_override(is_breach: bool = false) -> bool:
	is_manually_overridden = true
	if current_state == DoorState.LOCKED_OUT:
		current_state = DoorState.CLOSED
	var ok := request_open(true)
	if is_breach:
		security_breach_triggered.emit(door_id, "manual_override_breach")
	return ok


func get_state_name() -> String:
	match current_state:
		DoorState.CLOSED:
			return "CLOSED"
		DoorState.OPENING:
			return "OPENING"
		DoorState.OPEN:
			return "OPEN"
		DoorState.CLOSING:
			return "CLOSING"
		DoorState.LOCKED_OUT:
			return "LOCKED_OUT"
	return "UNKNOWN"


func _set_state(new_state: int) -> void:
	if current_state == new_state:
		return
	current_state = new_state
	_sync_collider()
	door_state_changed.emit(door_id, current_state, get_state_name())


func _sync_collider() -> void:
	if is_instance_valid(_blocker_collider):
		_blocker_collider.disabled = (open_ratio >= 0.65)

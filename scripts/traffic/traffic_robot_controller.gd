extends Node3D
class_name TrafficRobotController
## =============================================================================
## No Way Home — TrafficRobotController (SYS-16)
## Harare intersection traffic-light ("robot") state machine supporting standard
## GREEN / AMBER / RED cycles plus occasional ZESA power-outage flashing amber
## mode for authentic Harare arterial traffic flow.
## =============================================================================

enum RobotState {
	GREEN,
	AMBER,
	RED,
	ZESA_FLASH_AMBER,
}

signal state_changed(new_state: RobotState)
signal zesa_outage_changed(is_outage: bool)
signal flash_pulse_changed(amber_lit: bool)

const COLOR_RED := Color(0.95, 0.12, 0.12, 1.0)
const COLOR_AMBER := Color(1.0, 0.68, 0.05, 1.0)
const COLOR_GREEN := Color(0.10, 0.88, 0.28, 1.0)
const COLOR_OFF := Color(0.08, 0.08, 0.08, 1.0)

@export var intersection_name: String = "Samora Machel & Julius Nyerere"
@export var auto_cycle: bool = true
@export var initial_state: RobotState = RobotState.GREEN

@export_group("Phase Timings (Seconds)")
@export var green_duration: float = 18.0
@export var amber_duration: float = 3.5
@export var red_duration: float = 18.0

@export_group("ZESA Power Outage")
@export var enable_zesa_outages: bool = true
@export var zesa_outage_check_interval: float = 45.0
@export_range(0.0, 1.0, 0.01) var zesa_outage_chance: float = 0.12
@export var zesa_outage_min_duration: float = 20.0
@export var zesa_outage_max_duration: float = 65.0
@export var zesa_flash_interval: float = 0.65

@export_group("Optional Signal Nodes")
@export var red_lamp: MeshInstance3D
@export var amber_lamp: MeshInstance3D
@export var green_lamp: MeshInstance3D
@export var signal_light: OmniLight3D

var current_state: RobotState = RobotState.GREEN
var phase_timer: float = 0.0
var zesa_outage_active: bool = false
var zesa_outage_timer: float = 0.0
var zesa_check_timer: float = 0.0
var flash_timer: float = 0.0
var flash_amber_lit: bool = false
var _pre_outage_state: RobotState = RobotState.GREEN
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	zesa_check_timer = zesa_outage_check_interval
	set_state(initial_state)


func _process(delta: float) -> void:
	if not auto_cycle:
		return

	if zesa_outage_active:
		_process_zesa_outage(delta)
		return

	if enable_zesa_outages:
		zesa_check_timer -= delta
		if zesa_check_timer <= 0.0:
			zesa_check_timer = zesa_outage_check_interval
			if _rng.randf() < zesa_outage_chance:
				trigger_zesa_outage()
				return

	phase_timer -= delta
	if phase_timer <= 0.0:
		advance_phase()


func advance_phase() -> void:
	match current_state:
		RobotState.GREEN:
			set_state(RobotState.AMBER)
		RobotState.AMBER:
			set_state(RobotState.RED)
		RobotState.RED:
			set_state(RobotState.GREEN)
		RobotState.ZESA_FLASH_AMBER:
			restore_zesa_power()


func set_state(new_state: RobotState) -> void:
	var changed := (current_state != new_state)
	current_state = new_state

	match current_state:
		RobotState.GREEN:
			zesa_outage_active = false
			phase_timer = maxf(0.1, green_duration)
		RobotState.AMBER:
			zesa_outage_active = false
			phase_timer = maxf(0.1, amber_duration)
		RobotState.RED:
			zesa_outage_active = false
			phase_timer = maxf(0.1, red_duration)
		RobotState.ZESA_FLASH_AMBER:
			zesa_outage_active = true
			flash_timer = zesa_flash_interval
			flash_amber_lit = true

	_update_visuals()
	if changed:
		state_changed.emit(current_state)


func trigger_zesa_outage(duration: float = -1.0) -> void:
	if not zesa_outage_active:
		_pre_outage_state = current_state if current_state != RobotState.ZESA_FLASH_AMBER else RobotState.RED
	zesa_outage_active = true
	zesa_outage_timer = duration if duration > 0.0 else _rng.randf_range(zesa_outage_min_duration, zesa_outage_max_duration)
	set_state(RobotState.ZESA_FLASH_AMBER)
	zesa_outage_changed.emit(true)


func restore_zesa_power() -> void:
	if not zesa_outage_active and current_state != RobotState.ZESA_FLASH_AMBER:
		return
	zesa_outage_active = false
	zesa_outage_timer = 0.0
	zesa_check_timer = zesa_outage_check_interval
	set_state(_pre_outage_state)
	zesa_outage_changed.emit(false)


func get_state() -> RobotState:
	return current_state


func get_state_name() -> String:
	match current_state:
		RobotState.GREEN:
			return "GREEN"
		RobotState.AMBER:
			return "AMBER"
		RobotState.RED:
			return "RED"
		RobotState.ZESA_FLASH_AMBER:
			return "ZESA_FLASH_AMBER"
	return "UNKNOWN"


func is_zesa_outage() -> bool:
	return zesa_outage_active or current_state == RobotState.ZESA_FLASH_AMBER


func can_proceed(axis: String = "ns") -> bool:
	## Primary axis ("ns") proceeds on GREEN; cross axis ("ew") proceeds when primary is RED.
	## During a ZESA flashing-amber outage, traffic treats the intersection as a 4-way stop.
	var normalized := axis.to_lower()
	match current_state:
		RobotState.GREEN:
			return normalized == "ns"
		RobotState.RED:
			return normalized == "ew"
		RobotState.AMBER:
			return false
		RobotState.ZESA_FLASH_AMBER:
			return true
	return false


func _process_zesa_outage(delta: float) -> void:
	flash_timer -= delta
	if flash_timer <= 0.0:
		flash_timer = maxf(0.1, zesa_flash_interval)
		flash_amber_lit = not flash_amber_lit
		_update_visuals()
		flash_pulse_changed.emit(flash_amber_lit)

	if zesa_outage_timer > 0.0:
		zesa_outage_timer -= delta
		if zesa_outage_timer <= 0.0:
			restore_zesa_power()


func _update_visuals() -> void:
	var red_on := (current_state == RobotState.RED)
	var amber_on := (current_state == RobotState.AMBER) or (current_state == RobotState.ZESA_FLASH_AMBER and flash_amber_lit)
	var green_on := (current_state == RobotState.GREEN)

	_apply_lamp_color(red_lamp, COLOR_RED if red_on else COLOR_OFF, red_on)
	_apply_lamp_color(amber_lamp, COLOR_AMBER if amber_on else COLOR_OFF, amber_on)
	_apply_lamp_color(green_lamp, COLOR_GREEN if green_on else COLOR_OFF, green_on)

	if signal_light != null:
		if red_on:
			signal_light.visible = true
			signal_light.light_color = COLOR_RED
		elif amber_on:
			signal_light.visible = true
			signal_light.light_color = COLOR_AMBER
		elif green_on:
			signal_light.visible = true
			signal_light.light_color = COLOR_GREEN
		else:
			signal_light.visible = false


func _apply_lamp_color(lamp: MeshInstance3D, color: Color, lit: bool) -> void:
	if lamp == null:
		return
	var mat := lamp.get_active_material(0) as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		lamp.set_surface_override_material(0, mat)
	mat.albedo_color = color
	mat.emission_enabled = lit
	if lit:
		mat.emission = color
		mat.emission_energy_multiplier = 2.4

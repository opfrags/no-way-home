# LOC-11: KuGusha Christmas Lights Festive Corridor Controller (S07_03 / NITE-03)
# Manages overhead festive string lights, roadside stall tungsten lights, and
# ZESA blackout -> backup generator switchover timing for NITE-03 roof-relay & dead-drop windows.
extends Node3D
class_name KuGushaFestiveLightsController

signal power_mode_changed(mode: String, zesa_powered: bool, generator_active: bool)
signal generator_switchover_completed(generator_active: bool)

@export var festive_light_paths: Array[NodePath] = []
@export var stall_light_paths: Array[NodePath] = []
@export var generator_switchover_delay_sec: float = 2.0
@export var festive_base_energy: float = 2.2
@export var generator_energy_scale: float = 0.85
@export var twinkle_amplitude: float = 0.32
@export var twinkle_speed_hz: float = 3.6
@export var powered_glare_factor: float = 1.0
@export var blackout_glare_factor: float = 0.12
@export var generator_glare_factor: float = 0.78

var zesa_powered: bool = true
var generator_active: bool = false
var _switchover_timer: float = 0.0
var _waiting_for_generator: bool = false
var _elapsed: float = 0.0
var _festive_lights: Array[Light3D] = []
var _stall_lights: Array[Light3D] = []


func _ready() -> void:
	add_to_group(&"loc11_kugusha_lights_controller")
	add_to_group(&"zesa_grid_listener")
	_cache_lights()
	_apply_lighting_state()


func _cache_lights() -> void:
	_festive_lights.clear()
	for p in festive_light_paths:
		var node := get_node_or_null(p)
		if node is Light3D:
			_festive_lights.append(node as Light3D)
	_stall_lights.clear()
	for p in stall_light_paths:
		var node := get_node_or_null(p)
		if node is Light3D:
			_stall_lights.append(node as Light3D)


func set_zesa_state(powered: bool) -> void:
	zesa_powered = powered
	if powered:
		_waiting_for_generator = false
		_switchover_timer = 0.0
		generator_active = false
	else:
		# Dramatic ZESA blackout dip before roadside stall & corridor generators kick in
		generator_active = false
		_waiting_for_generator = true
		_switchover_timer = maxf(0.0, generator_switchover_delay_sec)
		if _switchover_timer <= 0.0:
			_engage_generator_backup()
			return
	_apply_lighting_state()
	power_mode_changed.emit(get_power_mode(), zesa_powered, generator_active)


func trigger_generator_switchover_now() -> void:
	if zesa_powered:
		return
	_engage_generator_backup()


func _engage_generator_backup() -> void:
	_waiting_for_generator = false
	_switchover_timer = 0.0
	generator_active = true
	_apply_lighting_state()
	generator_switchover_completed.emit(true)
	power_mode_changed.emit(get_power_mode(), zesa_powered, generator_active)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _waiting_for_generator and not zesa_powered:
		_switchover_timer -= delta
		if _switchover_timer <= 0.0:
			_engage_generator_backup()
			return
	_update_twinkle()


func _apply_lighting_state() -> void:
	var lights_on: bool = zesa_powered or generator_active
	var scale: float = 1.0 if zesa_powered else (generator_energy_scale if generator_active else 0.0)
	for l in _festive_lights:
		if is_instance_valid(l):
			l.visible = lights_on
			l.light_energy = festive_base_energy * scale
	for s in _stall_lights:
		if is_instance_valid(s):
			s.visible = lights_on
			s.light_energy = 1.8 * scale


func _update_twinkle() -> void:
	var lights_on: bool = zesa_powered or generator_active
	if not lights_on:
		return
	var scale: float = 1.0 if zesa_powered else generator_energy_scale
	for i in range(_festive_lights.size()):
		var l := _festive_lights[i]
		if is_instance_valid(l):
			var phase := _elapsed * twinkle_speed_hz + float(i) * 1.15
			var pulse := sin(phase) * twinkle_amplitude
			l.light_energy = maxf(0.25, (festive_base_energy + pulse) * scale)


func get_power_mode() -> String:
	if zesa_powered:
		return "zesa_grid"
	if generator_active:
		return "backup_generator"
	return "blackout_dip"


func is_stealth_switchover_window_active() -> bool:
	return (not zesa_powered) and (not generator_active)


func get_effective_glare_factor() -> float:
	if zesa_powered:
		return powered_glare_factor
	if generator_active:
		return generator_glare_factor
	return blackout_glare_factor


func get_festive_light_count() -> int:
	return _festive_lights.size()


func get_stall_light_count() -> int:
	return _stall_lights.size()

# LOC-06: KwaMereki Open-Air Gochi-Gochi Braai & Crowd Ambience Controller
# Drives warm charcoal braai-drum ember flicker (remains lit during ZESA load-shedding)
# and reports acoustic noise floor for M07 (Gochi-Gochi Wiretap) and S02_01/S02_04.
extends Node3D
class_name KwaMerekiBraaiAmbience

signal zesa_ambience_changed(powered: bool, noise_floor_db: float)

@export var ember_light_paths: Array[NodePath] = []
@export_range(0.2, 6.0, 0.1) var base_ember_energy: float = 1.6
@export_range(0.0, 2.0, 0.05) var flicker_amplitude: float = 0.45
@export_range(0.5, 20.0, 0.5) var flicker_speed_hz: float = 6.5
@export var powered_noise_floor_db: float = 72.0
@export var blackout_noise_floor_db: float = 69.0

var zesa_powered: bool = true
var _clock: float = 0.0
var _ember_lights: Array[Light3D] = []


func _ready() -> void:
	add_to_group(&"loc06_braai_ambience")
	add_to_group(&"zesa_grid_listener")
	_cache_ember_lights()
	_apply_ember_flicker(0.0)


func _physics_process(delta: float) -> void:
	_clock += delta
	_apply_ember_flicker(_clock)


func set_zesa_state(powered: bool) -> void:
	zesa_powered = powered
	zesa_ambience_changed.emit(zesa_powered, get_effective_noise_floor_db())


func on_zesa_grid_state_changed(powered: bool) -> void:
	set_zesa_state(powered)


func get_effective_noise_floor_db() -> float:
	return powered_noise_floor_db if zesa_powered else blackout_noise_floor_db


func is_wiretap_noise_cover_active(threshold_db: float = 65.0) -> bool:
	return get_effective_noise_floor_db() >= threshold_db


func get_ember_light_count() -> int:
	return _ember_lights.size()


func _cache_ember_lights() -> void:
	_ember_lights.clear()
	for p: NodePath in ember_light_paths:
		var n := get_node_or_null(p)
		if n is Light3D:
			_ember_lights.append(n as Light3D)
	if _ember_lights.is_empty():
		for child in get_children():
			if child is Light3D:
				_ember_lights.append(child as Light3D)


func _apply_ember_flicker(t: float) -> void:
	for i in range(_ember_lights.size()):
		var light := _ember_lights[i]
		if light == null or not is_instance_valid(light):
			continue
		var phase: float = t * flicker_speed_hz + float(i) * 1.37
		var wave: float = sin(phase) * 0.65 + sin(phase * 2.3) * 0.35
		light.visible = true
		light.light_energy = maxf(0.35, base_ember_energy + wave * flicker_amplitude)

# LOC-14: Ama2K Fest Stage Lighting & Donnybrook Burnout Pit Event Controller
# Drives stage DMX wash pulsing / backstage diesel generator fallback (S07_04)
# and Donnybrook floodlight mast / burnout tire-smoke & rev-roar acoustic stealth cover (S07_02).
extends Node3D
class_name Ama2kBurnoutEventController

signal venue_power_changed(venue_mode: String, zesa_powered: bool, genset_active: bool, noise_floor_db: float)
signal burnout_intensity_changed(intensity: float, acoustic_cover_active: bool)

@export_enum("donnybrook_burnouts", "ama2k_stage") var venue_mode: String = "ama2k_stage"
@export var rig_light_paths: Array[NodePath] = []
@export var genset_backup_enabled: bool = true
@export var powered_noise_floor_db: float = 88.0
@export var genset_noise_floor_db: float = 84.0
@export var blackout_noise_floor_db: float = 56.0
@export var stealth_cover_threshold_db: float = 74.0
@export var pulse_speed_hz: float = 2.4

var zesa_powered: bool = true
var genset_running: bool = false
var burnout_smoke_intensity: float = 0.0
var _rig_lights: Array[Light3D] = []
var _base_energies: Array[float] = []
var _phase: float = 0.0


func _ready() -> void:
	add_to_group(&"loc14_event_controller")
	if venue_mode == "ama2k_stage":
		add_to_group(&"loc14_ama2k_stage_controller")
	else:
		add_to_group(&"loc14_donnybrook_pit_controller")
	_cache_rig_lights()
	set_zesa_state(zesa_powered)


func _cache_rig_lights() -> void:
	_rig_lights.clear()
	_base_energies.clear()
	for p in rig_light_paths:
		var n := get_node_or_null(p)
		if n is Light3D:
			var l := n as Light3D
			_rig_lights.append(l)
			_base_energies.append(l.light_energy)


func _physics_process(delta: float) -> void:
	_phase += delta * pulse_speed_hz * TAU
	var rig_lit := is_rig_powered()
	for i in range(_rig_lights.size()):
		var l := _rig_lights[i]
		if not is_instance_valid(l):
			continue
		l.visible = rig_lit
		if not rig_lit:
			continue
		var base_e := _base_energies[i]
		if venue_mode == "ama2k_stage":
			var wave := 0.78 + 0.28 * sin(_phase + float(i) * 1.4)
			var genset_scale := 0.85 if (genset_running and not zesa_powered) else 1.0
			l.light_energy = base_e * wave * genset_scale
		else:
			var flicker := 0.96 + 0.05 * sin(_phase * 0.5 + float(i))
			var genset_scale := 0.82 if (genset_running and not zesa_powered) else 1.0
			l.light_energy = base_e * flicker * genset_scale


func set_zesa_state(powered: bool) -> void:
	zesa_powered = powered
	genset_running = (not powered) and genset_backup_enabled
	var rig_lit := is_rig_powered()
	for l in _rig_lights:
		if is_instance_valid(l):
			l.visible = rig_lit
	venue_power_changed.emit(venue_mode, zesa_powered, genset_running, get_effective_noise_floor_db())


func set_genset_backup_enabled(enabled: bool) -> void:
	genset_backup_enabled = enabled
	set_zesa_state(zesa_powered)


func set_burnout_intensity(intensity: float) -> void:
	burnout_smoke_intensity = clampf(intensity, 0.0, 1.0)
	burnout_intensity_changed.emit(burnout_smoke_intensity, is_stealth_acoustic_cover_active())


func is_rig_powered() -> bool:
	return zesa_powered or genset_running


func get_rig_light_count() -> int:
	return _rig_lights.size()


func get_effective_noise_floor_db() -> float:
	var base_db := powered_noise_floor_db if zesa_powered else (genset_noise_floor_db if genset_running else blackout_noise_floor_db)
	if venue_mode == "donnybrook_burnouts":
		base_db += burnout_smoke_intensity * 12.0
	return base_db


func is_stealth_acoustic_cover_active() -> bool:
	return get_effective_noise_floor_db() >= stealth_cover_threshold_db

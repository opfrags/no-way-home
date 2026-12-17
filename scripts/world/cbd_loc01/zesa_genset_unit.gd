# ==============================================================================
# File: scripts/world/cbd_loc01/zesa_genset_unit.gd
# Project: No Way Home (Harare Open-World, Godot 4.3)
# Task: LOC-01 — Interactable & Sabotagable CBD Diesel Generator Unit
# Author: Sub-Agent LOC01-A08 | Branch: agent/gemini/LOC-01 | Date: 2026-12-17
# ==============================================================================
class_name ZesaGensetUnit
extends Node3D

enum GensetState {
	STANDBY,
	ATS_COUNTDOWN,
	RUNNING,
	SABOTAGED_FUEL_CUT,
	SABOTAGED_BREAKER_TRIPPED,
}

enum SabotageMethod {
	CUT_FUEL_LINE,
	TRIP_ATS_BREAKER,
}

signal unit_ats_started(genset_id: String, delay_seconds: float)
signal unit_online(genset_id: String)
signal unit_offline(genset_id: String)
signal unit_sabotaged(genset_id: String, method: SabotageMethod)
signal unit_repaired(genset_id: String)
signal acoustic_mask_changed(genset_id: String, active: bool, radius_m: float)
signal bench_vision_highlight_changed(genset_id: String, active: bool)

const BEACON_COLOR_STANDBY: Color = Color(0.18, 0.85, 0.35, 1.0)
const BEACON_COLOR_COUNTDOWN: Color = Color(1.0, 0.62, 0.10, 1.0)
const BEACON_COLOR_RUNNING: Color = Color(1.0, 0.78, 0.25, 1.0)
const BEACON_COLOR_SABOTAGED: Color = Color(0.95, 0.16, 0.14, 1.0)

@export var genset_id: String = "cbd_genset_01"
@export var landmark_id: String = "joina_city"
@export var landmark_display_name: String = "Joina City Service Bay"
@export_range(20, 1500, 10) var kva_rating: int = 250
@export_range(1.0, 60.0, 0.5) var ats_switchover_seconds: float = 12.0
@export_range(0.0, 5.0, 0.1) var fuel_starve_sputter_seconds: float = 1.5
@export_range(5.0, 80.0, 1.0) var acoustic_mask_radius_m: float = 28.0
@export_range(-40.0, 6.0, 0.5) var diesel_hum_db: float = -6.0
@export var emergency_circuit_color: Color = Color(1.0, 0.72, 0.34, 1.0)
@export_range(0.1, 10.0, 0.1) var emergency_light_energy: float = 2.6

@export var fuel_valve_path: NodePath = NodePath("FuelValvePoint")
@export var ats_relay_path: NodePath = NodePath("AtsRelayBox")
@export var exhaust_smoke_path: NodePath = NodePath("ExhaustSmoke")
@export var diesel_audio_path: NodePath = NodePath("DieselHumAudio")
@export var ats_clunk_audio_path: NodePath = NodePath("AtsRelayAudio")
@export var status_beacon_light_path: NodePath = NodePath("StatusBeaconLight")
@export var emergency_circuit_light_path: NodePath = NodePath("EmergencyCircuitLight")
@export var highlight_mesh_paths: Array[NodePath] = []

var _state: GensetState = GensetState.STANDBY
var _ats_remaining: float = 0.0
var _sputter_remaining: float = 0.0
var _is_sputtering: bool = false
var _beacon_pulse_clock: float = 0.0
var _bench_vision_material: StandardMaterial3D = null
var _last_saboteur_id: String = ""


func _ready() -> void:
	add_to_group(&"zesa_genset_units")
	add_to_group(&"zesa_acoustic_masks")
	add_to_group(&"bench_vision_ats")
	_apply_visual_and_audio_state()


func _physics_process(delta: float) -> void:
	if _state == GensetState.ATS_COUNTDOWN:
		_ats_remaining = maxf(0.0, _ats_remaining - delta)
		_beacon_pulse_clock += delta
		var beacon: OmniLight3D = get_node_or_null(status_beacon_light_path) as OmniLight3D
		if beacon != null:
			beacon.light_energy = 0.8 + 0.8 * absf(sin(_beacon_pulse_clock * 6.0))
	elif _is_sputtering:
		_sputter_remaining = maxf(0.0, _sputter_remaining - delta)
		if _sputter_remaining == 0.0:
			_is_sputtering = false
			_apply_visual_and_audio_state()
			acoustic_mask_changed.emit(genset_id, false, 0.0)
			unit_offline.emit(genset_id)


func begin_ats_countdown(delay_seconds: float = -1.0) -> void:
	if is_sabotaged():
		return
	_ats_remaining = maxf(0.0, ats_switchover_seconds if delay_seconds < 0.0 else delay_seconds)
	_beacon_pulse_clock = 0.0
	_state = GensetState.ATS_COUNTDOWN
	_apply_visual_and_audio_state()
	unit_ats_started.emit(genset_id, _ats_remaining)


func attempt_ats_transfer() -> bool:
	if is_sabotaged():
		return false
	if _state == GensetState.RUNNING:
		return true
	_ats_remaining = 0.0
	_is_sputtering = false
	_state = GensetState.RUNNING
	_apply_visual_and_audio_state()
	acoustic_mask_changed.emit(genset_id, true, acoustic_mask_radius_m)
	unit_online.emit(genset_id)
	return true


func notify_grid_restored() -> void:
	if is_sabotaged():
		return
	var was_running: bool = _state == GensetState.RUNNING
	_state = GensetState.STANDBY
	_apply_visual_and_audio_state()
	if was_running:
		acoustic_mask_changed.emit(genset_id, false, 0.0)
		unit_offline.emit(genset_id)


func cut_fuel_line(actor_id: String = "tendai") -> bool:
	if is_sabotaged():
		return false
	_last_saboteur_id = actor_id
	var was_running: bool = _state == GensetState.RUNNING
	_state = GensetState.SABOTAGED_FUEL_CUT
	if was_running and fuel_starve_sputter_seconds > 0.0:
		_is_sputtering = true
		_sputter_remaining = fuel_starve_sputter_seconds
	else:
		_apply_visual_and_audio_state()
		if was_running:
			acoustic_mask_changed.emit(genset_id, false, 0.0)
			unit_offline.emit(genset_id)
	unit_sabotaged.emit(genset_id, SabotageMethod.CUT_FUEL_LINE)
	return true


func trip_ats_breaker(actor_id: String = "tendai") -> bool:
	if is_sabotaged():
		return false
	_last_saboteur_id = actor_id
	var was_running: bool = _state == GensetState.RUNNING
	_is_sputtering = false
	_state = GensetState.SABOTAGED_BREAKER_TRIPPED
	_apply_visual_and_audio_state()
	unit_sabotaged.emit(genset_id, SabotageMethod.TRIP_ATS_BREAKER)
	if was_running:
		acoustic_mask_changed.emit(genset_id, false, 0.0)
		unit_offline.emit(genset_id)
	return true


func is_running() -> bool:
	return _state == GensetState.RUNNING


func is_sabotaged() -> bool:
	return _state == GensetState.SABOTAGED_FUEL_CUT or _state == GensetState.SABOTAGED_BREAKER_TRIPPED


func set_bench_vision_active(enabled: bool, tint: Color = Color(0.15, 0.92, 1.0, 1.0)) -> void:
	if enabled and _bench_vision_material == null:
		_bench_vision_material = StandardMaterial3D.new()
		_bench_vision_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bench_vision_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bench_vision_material.no_depth_test = true
	if enabled and _bench_vision_material != null:
		var c: Color = BEACON_COLOR_SABOTAGED if is_sabotaged() else tint
		_bench_vision_material.albedo_color = Color(c.r, c.g, c.b, 0.34)
	var overlay: Material = _bench_vision_material if enabled else null
	for p: NodePath in highlight_mesh_paths:
		var mi: MeshInstance3D = get_node_or_null(p) as MeshInstance3D
		if mi != null:
			mi.material_overlay = overlay
	bench_vision_highlight_changed.emit(genset_id, enabled)


func _apply_visual_and_audio_state() -> void:
	var running_now: bool = _state == GensetState.RUNNING
	var smoke: GPUParticles3D = get_node_or_null(exhaust_smoke_path) as GPUParticles3D
	if smoke != null:
		smoke.emitting = running_now
	var diesel_audio: AudioStreamPlayer3D = get_node_or_null(diesel_audio_path) as AudioStreamPlayer3D
	if diesel_audio != null:
		if running_now and diesel_audio.stream != null and not diesel_audio.playing:
			diesel_audio.volume_db = diesel_hum_db
			diesel_audio.play()
		elif not running_now and diesel_audio.playing:
			diesel_audio.stop()
	var em_light: OmniLight3D = get_node_or_null(emergency_circuit_light_path) as OmniLight3D
	if em_light != null:
		em_light.visible = running_now
		em_light.light_color = emergency_circuit_color
		em_light.light_energy = emergency_light_energy
	var beacon: OmniLight3D = get_node_or_null(status_beacon_light_path) as OmniLight3D
	if beacon != null:
		match _state:
			GensetState.STANDBY:
				beacon.light_color = BEACON_COLOR_STANDBY
				beacon.light_energy = 0.65
			GensetState.ATS_COUNTDOWN:
				beacon.light_color = BEACON_COLOR_COUNTDOWN
				beacon.light_energy = 1.4
			GensetState.RUNNING:
				beacon.light_color = BEACON_COLOR_RUNNING
				beacon.light_energy = 1.15
			_:
				beacon.light_color = BEACON_COLOR_SABOTAGED
				beacon.light_energy = 1.3

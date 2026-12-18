# LOC-03: Magaba / Siyaso Makeshift Alternator Genset (12s ZESA Switchover)
# Engages 12 seconds after a ZESA blackout to power Siyaso workshop emergency lighting and acoustic masking.
extends Node3D
class_name MbareAlternatorGenset

enum SwitchoverState {
	STANDBY,
	SWITCHING_OVER,
	ONLINE,
}

signal switchover_started(genset_id: String, delay_seconds: float)
signal genset_online(genset_id: String)
signal genset_offline(genset_id: String)

@export var genset_id: String = "mbare_siyaso_alternator"
@export_range(1.0, 60.0, 0.5) var ats_switchover_seconds: float = 12.0
@export var acoustic_mask_radius_m: float = 24.0
@export var work_light_path: NodePath = NodePath("GensetWorkLight")
@export var audio_path: NodePath = NodePath("DieselHumAudio")

var state: SwitchoverState = SwitchoverState.STANDBY
var switchover_remaining: float = 0.0


func _ready() -> void:
	add_to_group(&"mbare_zesa_genset")
	add_to_group(&"zesa_genset_units")
	add_to_group(&"zesa_grid_listener")
	_apply_state()


func _physics_process(delta: float) -> void:
	if state == SwitchoverState.SWITCHING_OVER:
		switchover_remaining = maxf(0.0, switchover_remaining - delta)
		if switchover_remaining <= 0.0:
			complete_switchover()


func on_zesa_grid_state_changed(powered: bool) -> void:
	if powered:
		notify_grid_restored()
	else:
		begin_switchover()


func begin_switchover(delay_seconds: float = -1.0) -> void:
	if state == SwitchoverState.ONLINE:
		return
	switchover_remaining = ats_switchover_seconds if delay_seconds < 0.0 else maxf(0.0, delay_seconds)
	state = SwitchoverState.SWITCHING_OVER
	_apply_state()
	switchover_started.emit(genset_id, switchover_remaining)
	if switchover_remaining <= 0.0:
		complete_switchover()


func complete_switchover() -> void:
	if state == SwitchoverState.ONLINE:
		return
	switchover_remaining = 0.0
	state = SwitchoverState.ONLINE
	_apply_state()
	genset_online.emit(genset_id)


func notify_grid_restored() -> void:
	var was_online: bool = state == SwitchoverState.ONLINE
	switchover_remaining = 0.0
	state = SwitchoverState.STANDBY
	_apply_state()
	if was_online:
		genset_offline.emit(genset_id)


func is_running() -> bool:
	return state == SwitchoverState.ONLINE


func _apply_state() -> void:
	var running: bool = state == SwitchoverState.ONLINE
	var light := get_node_or_null(work_light_path) as Light3D
	if light != null:
		light.visible = running
	var audio := get_node_or_null(audio_path) as AudioStreamPlayer3D
	if audio != null:
		if running and audio.stream != null and not audio.playing:
			audio.play()
		elif not running and audio.playing:
			audio.stop()

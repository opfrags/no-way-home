# LOC-05: Workington ZESA 132kV Substation Switchgear Controller
# Bridges to the `zesa_grid_controllers` group; supports HV feeder trip, arc flash light burst,
# and M12 (Diesel & Dust) / M13 (The Blackout Protocol) cascading district blackout.
extends Node3D
class_name WorkingtonSubstationSwitchgear

enum FeederState {
	ENERGIZED,
	TRIPPED,
	BLACKOUT_CASCADE,
}

signal feeder_tripped(feeder_id: String, reason: String)
signal feeder_restored(feeder_id: String)
signal arc_flash_triggered(intensity: float, duration_seconds: float)
signal blackout_cascade_triggered(mission_id: String, target_districts: PackedStringArray, duration_seconds: float)

const GROUP_ZESA_CONTROLLERS: StringName = &"zesa_grid_controllers"
const GROUP_ZESA_GRID_MASTER: StringName = &"zesa_grid_controller"
const GROUP_SWITCHGEAR: StringName = &"loc05_substation_switchgear"
const GROUP_ZESA_LISTENER: StringName = &"zesa_grid_listener"

@export var substation_id: String = "workington_zesa_substation"
@export var primary_feeder_id: String = "feeder_workington_132kv"
@export var cascade_target_districts: PackedStringArray = PackedStringArray([
	"industrial_west", "cbd", "highlands"
])
@export var arc_flash_light_path: NodePath = NodePath("ArcFlashLight")
@export var breaker_status_light_path: NodePath = NodePath("BreakerPanelStatusLight")
@export_range(1.0, 32.0, 0.5) var arc_flash_peak_energy: float = 16.0
@export_range(0.1, 10.0, 0.1) var arc_flash_duration_seconds: float = 1.6
@export_range(5.0, 300.0, 1.0) var default_cascade_duration_seconds: float = 90.0

var feeder_state: FeederState = FeederState.ENERGIZED
var arc_flash_remaining: float = 0.0
var _arc_flash_total_duration: float = 1.6
var _arc_flash_active_peak: float = 16.0
var _arc_flicker_clock: float = 0.0
var cascade_active: bool = false
var last_cascade_mission_id: String = ""
var last_trip_reason: String = ""
var tripped_bays: PackedStringArray = PackedStringArray()


func _ready() -> void:
	add_to_group(GROUP_ZESA_CONTROLLERS)
	add_to_group(GROUP_SWITCHGEAR)
	add_to_group(GROUP_ZESA_LISTENER)
	_apply_visual_state()


func _physics_process(delta: float) -> void:
	if arc_flash_remaining > 0.0:
		arc_flash_remaining = maxf(0.0, arc_flash_remaining - delta)
		_arc_flicker_clock += delta
		_update_arc_flash_light()


func trigger_arc_flash(duration_seconds: float = -1.0, peak_energy: float = -1.0) -> void:
	var dur: float = arc_flash_duration_seconds if duration_seconds <= 0.0 else duration_seconds
	var peak: float = arc_flash_peak_energy if peak_energy <= 0.0 else peak_energy
	_arc_flash_total_duration = maxf(0.05, dur)
	_arc_flash_active_peak = maxf(0.5, peak)
	arc_flash_remaining = _arc_flash_total_duration
	_arc_flicker_clock = 0.0
	_update_arc_flash_light()
	arc_flash_triggered.emit(_arc_flash_active_peak, _arc_flash_total_duration)


func trip_feeder(
	feeder_id: String = "",
	reason: String = "manual_sabotage",
	propagate_to_grid: bool = true
) -> bool:
	var resolved_feeder: String = primary_feeder_id if feeder_id.is_empty() else feeder_id
	if feeder_state == FeederState.TRIPPED and last_trip_reason == reason:
		return false
	feeder_state = FeederState.TRIPPED
	last_trip_reason = reason
	if not tripped_bays.has(resolved_feeder):
		tripped_bays.append(resolved_feeder)
	trigger_arc_flash()
	_apply_visual_state()
	feeder_tripped.emit(resolved_feeder, reason)
	if propagate_to_grid:
		_notify_zone_and_grid(false, default_cascade_duration_seconds, reason, false)
	return true


func trigger_blackout_cascade(
	mission_id: String = "M13",
	duration_seconds: float = -1.0
) -> Dictionary:
	var dur: float = default_cascade_duration_seconds if duration_seconds <= 0.0 else duration_seconds
	var reason: String = "%s_workington_cascade" % mission_id
	feeder_state = FeederState.BLACKOUT_CASCADE
	cascade_active = true
	last_cascade_mission_id = mission_id
	last_trip_reason = reason
	if not tripped_bays.has(primary_feeder_id):
		tripped_bays.append(primary_feeder_id)
	trigger_arc_flash(arc_flash_duration_seconds * 1.25, arc_flash_peak_energy * 1.25)
	_apply_visual_state()
	feeder_tripped.emit(primary_feeder_id, reason)
	var notified_nodes: int = _notify_zone_and_grid(false, dur, reason, true)
	blackout_cascade_triggered.emit(mission_id, cascade_target_districts, dur)
	return {
		"substation_id": substation_id,
		"feeder_id": primary_feeder_id,
		"mission_id": mission_id,
		"duration_seconds": dur,
		"target_districts": cascade_target_districts,
		"notified_nodes": notified_nodes,
	}


func restore_feeder(propagate_to_grid: bool = true) -> void:
	var was_energized: bool = feeder_state == FeederState.ENERGIZED
	feeder_state = FeederState.ENERGIZED
	cascade_active = false
	arc_flash_remaining = 0.0
	tripped_bays.clear()
	_update_arc_flash_light()
	_apply_visual_state()
	if not was_energized:
		feeder_restored.emit(primary_feeder_id)
	if propagate_to_grid:
		_notify_zone_and_grid(true, 0.0, "substation_restored", true)


# --- `zesa_grid_controllers` & `zesa_grid_listener` bridge methods ---

func trigger_zesa_load_shed(duration_seconds: float = 0.0) -> void:
	if feeder_state == FeederState.ENERGIZED:
		feeder_state = FeederState.TRIPPED
		last_trip_reason = "zesa_load_shed" if duration_seconds <= 0.0 else "zesa_load_shed_%.0fs" % duration_seconds
		trigger_arc_flash(arc_flash_duration_seconds * 0.6, arc_flash_peak_energy * 0.75)
		_apply_visual_state()
		feeder_tripped.emit(primary_feeder_id, last_trip_reason)


func restore_zesa_grid() -> void:
	restore_feeder(false)


func on_zesa_grid_state_changed(powered: bool) -> void:
	if powered:
		restore_feeder(false)
	elif feeder_state == FeederState.ENERGIZED:
		feeder_state = FeederState.TRIPPED
		last_trip_reason = "external_grid_blackout"
		_apply_visual_state()


func is_energized() -> bool:
	return feeder_state == FeederState.ENERGIZED


func is_arc_flash_active() -> bool:
	return arc_flash_remaining > 0.0


func is_cascade_active() -> bool:
	return cascade_active and feeder_state == FeederState.BLACKOUT_CASCADE


func _notify_zone_and_grid(
	powered: bool,
	duration_seconds: float,
	reason: String,
	broadcast_to_peers: bool
) -> int:
	var tree := get_tree()
	if tree == null:
		return 0
	var count := 0

	for zone in tree.get_nodes_in_group(&"loc05_zone_root"):
		if zone != self and zone.has_method("on_zesa_grid_state_changed"):
			zone.call("on_zesa_grid_state_changed", powered)
			count += 1

	if not broadcast_to_peers:
		return count

	for master in tree.get_nodes_in_group(GROUP_ZESA_GRID_MASTER):
		if master == self:
			continue
		if not powered:
			if master.has_method("trigger_zesa_blackout"):
				for district_id: String in cascade_target_districts:
					master.call("trigger_zesa_blackout", district_id, duration_seconds, reason)
				count += 1
			elif master.has_method("sabotage_feeder"):
				for district_id: String in cascade_target_districts:
					master.call("sabotage_feeder", district_id, duration_seconds)
				count += 1

	for ctrl in tree.get_nodes_in_group(GROUP_ZESA_CONTROLLERS):
		if ctrl == self:
			continue
		if powered:
			if ctrl.has_method("restore_zesa_grid"):
				ctrl.call("restore_zesa_grid")
				count += 1
		else:
			if ctrl.has_method("trigger_zesa_load_shed"):
				ctrl.call("trigger_zesa_load_shed", duration_seconds)
				count += 1

	return count


func _update_arc_flash_light() -> void:
	var arc_light := get_node_or_null(arc_flash_light_path) as Light3D
	if arc_light == null:
		return
	if arc_flash_remaining <= 0.0:
		arc_light.visible = false
		arc_light.light_energy = 0.0
		return
	var norm_remaining: float = clampf(arc_flash_remaining / _arc_flash_total_duration, 0.0, 1.0)
	var pulse: float = 0.65 + 0.35 * absf(sin(_arc_flicker_clock * 46.0))
	arc_light.visible = true
	arc_light.light_energy = _arc_flash_active_peak * norm_remaining * pulse


func _apply_visual_state() -> void:
	var status_light := get_node_or_null(breaker_status_light_path) as Light3D
	if status_light == null:
		return
	match feeder_state:
		FeederState.ENERGIZED:
			status_light.visible = true
			status_light.light_color = Color(0.2, 1.0, 0.35, 1.0)
			status_light.light_energy = 1.6
		FeederState.TRIPPED:
			status_light.visible = true
			status_light.light_color = Color(1.0, 0.45, 0.12, 1.0)
			status_light.light_energy = 2.2
		FeederState.BLACKOUT_CASCADE:
			status_light.visible = true
			status_light.light_color = Color(1.0, 0.12, 0.12, 1.0)
			status_light.light_energy = 2.8

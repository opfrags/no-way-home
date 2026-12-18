# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Strict-Typed, Zero Warnings)
# Task:    LOC-04 (Bheki's Foundry & Lathe Shop Interior Controller)
# File:    res://scripts/world/industrial_east_loc04/bhekis_foundry_controller.gd
# Parent:  ZoneRoot_IndustrialEast (Graniteside Industrial Yards)
# ==============================================================================
class_name BhekisFoundryController
extends Node3D

signal socket_focus_changed(socket_id: String, prompt_text: String)
signal lathe_job_started(job_id: String, actor: Node3D)
signal lathe_job_completed(job_id: String)
signal furnace_state_changed(is_molten: bool, temperature_c: float)
signal welding_arc_toggled(is_active: bool, actor: Node3D)
signal bheki_briefing_requested(mission_id: String, actor: Node3D)
signal roller_shutter_toggled(is_open: bool, actor: Node3D)
signal rear_alley_egress_triggered(destination: Transform3D, actor: Node3D)
signal overhead_crane_moved(position_ratio: float, actor: Node3D)
signal zesa_power_state_changed(is_blackout: bool)

const PLAYER_COLLISION_LAYER_MASK: int = 2
const SUPPORTED_MISSIONS: PackedStringArray = PackedStringArray([
	"M03", "M04", "M10", "M12", "M24", "M29",
	"S05_01", "S05_02", "S05_03", "S05_04",
])
const LATHE_JOB_CATALOG: PackedStringArray = PackedStringArray([
	"s05_01_axle_sleeve",
	"s05_02_kombi_flywheel",
	"s05_03_valve_coupler",
	"s05_04_heavy_lock_shackle",
	"m10_custom_valve_key",
])

@export var center_lathe_socket_path: NodePath = NodePath("Sockets/CenterLatheSocket")
@export var induction_furnace_socket_path: NodePath = NodePath("Sockets/InductionFurnaceSocket")
@export var welding_bench_socket_path: NodePath = NodePath("Sockets/WeldingBenchSocket")
@export var bheki_desk_socket_path: NodePath = NodePath("Sockets/BhekiForemanDeskSocket")
@export var roller_shutter_socket_path: NodePath = NodePath("Sockets/RollerShutterEntrySocket")
@export var rear_alley_socket_path: NodePath = NodePath("Sockets/RearAlleyExitSocket")
@export var overhead_crane_socket_path: NodePath = NodePath("Sockets/OverheadCraneSwitchSocket")

@export var main_highbay_lights_path: NodePath = NodePath("Lighting/MainHighBayLights")
@export var emergency_inverter_lights_path: NodePath = NodePath("Lighting/EmergencyInverterLights")
@export var furnace_glow_light_path: NodePath = NodePath("Lighting/FurnaceGlowLight")
@export var welding_arc_light_path: NodePath = NodePath("Lighting/WeldingArcLight")
@export var roller_shutter_mesh_path: NodePath = NodePath("Architecture/RollerShutterDoor")
@export var crane_hoist_node_path: NodePath = NodePath("Equipment/OverheadCraneHoist")
@export var rear_alley_spawn_path: NodePath = NodePath("Spawns/RearAlleySpawn")

@export var active_mission_id: String = "M03"
@export var initial_zesa_blackout: bool = false
@export var lathe_cycle_duration_sec: float = 4.5

var active_socket_id: String = ""
var is_zesa_blackout: bool = false
var is_furnace_molten: bool = true
var furnace_temperature_c: float = 1180.0
var is_welding_active: bool = false
var is_roller_shutter_open: bool = true
var crane_position_ratio: float = 0.25

var _main_lights: Node3D = null
var _emergency_lights: Node3D = null
var _furnace_light: OmniLight3D = null
var _welding_light: OmniLight3D = null
var _roller_shutter_node: Node3D = null
var _crane_hoist_node: Node3D = null
var _rear_alley_spawn: Marker3D = null

var _active_actor: Node3D = null
var _socket_prompts: Dictionary = {}
var _lathe_job_active: bool = false
var _lathe_job_id: String = ""
var _lathe_timer_sec: float = 0.0
var _lathe_catalog_index: int = 0
var _arc_flicker_accum: float = 0.0


func _ready() -> void:
	if not is_in_group(&"loc04_interior"):
		add_to_group(&"loc04_interior")
	if not is_in_group(&"zesa_listener"):
		add_to_group(&"zesa_listener")

	_main_lights = get_node_or_null(main_highbay_lights_path) as Node3D
	_emergency_lights = get_node_or_null(emergency_inverter_lights_path) as Node3D
	_furnace_light = get_node_or_null(furnace_glow_light_path) as OmniLight3D
	_welding_light = get_node_or_null(welding_arc_light_path) as OmniLight3D
	_roller_shutter_node = get_node_or_null(roller_shutter_mesh_path) as Node3D
	_crane_hoist_node = get_node_or_null(crane_hoist_node_path) as Node3D
	_rear_alley_spawn = get_node_or_null(rear_alley_spawn_path) as Marker3D

	_register_socket("center_lathe", center_lathe_socket_path, "Operate Center Lathe")
	_register_socket("induction_furnace", induction_furnace_socket_path, "Toggle Induction Furnace")
	_register_socket("welding_bench", welding_bench_socket_path, "Use MIG Welding Bench")
	_register_socket("bheki_desk", bheki_desk_socket_path, "Talk to Bheki / Check Ledger")
	_register_socket("roller_shutter", roller_shutter_socket_path, "Toggle Yard Roller Shutter")
	_register_socket("rear_alley_exit", rear_alley_socket_path, "Slip Out Rear Alley")
	_register_socket("overhead_crane", overhead_crane_socket_path, "Reposition Overhead Hoist")

	set_zesa_blackout(initial_zesa_blackout)
	_apply_roller_shutter_transform()
	_apply_crane_transform()
	_apply_furnace_visuals()


func _process(delta: float) -> void:
	if _lathe_job_active:
		if is_zesa_blackout:
			_lathe_job_active = false
		else:
			_lathe_timer_sec -= delta
			if _lathe_timer_sec <= 0.0:
				_lathe_job_active = false
				var finished_id: String = _lathe_job_id
				_lathe_job_id = ""
				lathe_job_completed.emit(finished_id)

	if is_welding_active and not is_zesa_blackout and _welding_light != null:
		_arc_flicker_accum += delta * 28.0
		var pulse: float = 0.5 + 0.5 * sin(_arc_flicker_accum) * cos(_arc_flicker_accum * 1.73)
		_welding_light.visible = pulse > 0.32
		_welding_light.light_energy = 2.5 + pulse * 5.5
	elif _welding_light != null and _welding_light.visible:
		_welding_light.visible = false

	if _furnace_light != null:
		var target_temp: float = 1180.0 if (is_furnace_molten and not is_zesa_blackout) else (760.0 if is_furnace_molten else 220.0)
		furnace_temperature_c = move_toward(furnace_temperature_c, target_temp, delta * 18.0)
		var heat_ratio: float = clampf((furnace_temperature_c - 200.0) / 1000.0, 0.0, 1.0)
		_furnace_light.light_energy = 0.4 + heat_ratio * 3.8


func set_zesa_blackout(blackout: bool) -> void:
	is_zesa_blackout = blackout
	if _main_lights != null:
		_main_lights.visible = not is_zesa_blackout
	if _emergency_lights != null:
		_emergency_lights.visible = is_zesa_blackout
	if is_zesa_blackout and is_welding_active:
		is_welding_active = false
		welding_arc_toggled.emit(false, _active_actor)
	zesa_power_state_changed.emit(is_zesa_blackout)


func on_zesa_blackout(blackout: bool) -> void:
	set_zesa_blackout(blackout)


func interact_active_socket(actor: Node3D) -> bool:
	if active_socket_id.is_empty():
		return false
	return interact_socket(active_socket_id, actor)


func interact_socket(socket_id: String, actor: Node3D) -> bool:
	match socket_id:
		"center_lathe":
			if is_zesa_blackout or _lathe_job_active:
				return false
			var job_id: String = LATHE_JOB_CATALOG[_lathe_catalog_index % LATHE_JOB_CATALOG.size()]
			_lathe_catalog_index = (_lathe_catalog_index + 1) % LATHE_JOB_CATALOG.size()
			_lathe_job_active = true
			_lathe_job_id = job_id
			_lathe_timer_sec = maxf(0.5, lathe_cycle_duration_sec)
			lathe_job_started.emit(job_id, actor)
			return true
		"induction_furnace":
			is_furnace_molten = not is_furnace_molten
			_apply_furnace_visuals()
			furnace_state_changed.emit(is_furnace_molten, furnace_temperature_c)
			return true
		"welding_bench":
			if is_zesa_blackout and not is_welding_active:
				return false
			is_welding_active = not is_welding_active
			welding_arc_toggled.emit(is_welding_active, actor)
			return true
		"bheki_desk":
			var mission_key: String = active_mission_id if SUPPORTED_MISSIONS.has(active_mission_id) else "M03"
			bheki_briefing_requested.emit(mission_key, actor)
			return true
		"roller_shutter":
			is_roller_shutter_open = not is_roller_shutter_open
			_apply_roller_shutter_transform()
			roller_shutter_toggled.emit(is_roller_shutter_open, actor)
			return true
		"rear_alley_exit":
			var dest: Transform3D = _rear_alley_spawn.global_transform if _rear_alley_spawn != null else global_transform
			rear_alley_egress_triggered.emit(dest, actor)
			return true
		"overhead_crane":
			if is_zesa_blackout:
				return false
			crane_position_ratio = 0.85 if crane_position_ratio < 0.5 else 0.15
			_apply_crane_transform()
			overhead_crane_moved.emit(crane_position_ratio, actor)
			return true
		_:
			return false


func is_lathe_busy() -> bool:
	return _lathe_job_active


func _register_socket(socket_id: String, path: NodePath, prompt: String) -> void:
	var area: Area3D = get_node_or_null(path) as Area3D
	if area == null:
		return
	_socket_prompts[socket_id] = prompt
	area.body_entered.connect(_on_socket_body_entered.bind(socket_id))
	area.body_exited.connect(_on_socket_body_exited.bind(socket_id))


func _is_player_body(body: Node3D) -> bool:
	if body.is_in_group(&"player"):
		return true
	var physics_body: CollisionObject3D = body as CollisionObject3D
	if physics_body != null:
		return (physics_body.collision_layer & PLAYER_COLLISION_LAYER_MASK) != 0
	return false


func _on_socket_body_entered(body: Node3D, socket_id: String) -> void:
	if not _is_player_body(body):
		return
	active_socket_id = socket_id
	_active_actor = body
	var prompt_text: String = str(_socket_prompts.get(socket_id, ""))
	socket_focus_changed.emit(socket_id, prompt_text)


func _on_socket_body_exited(body: Node3D, socket_id: String) -> void:
	if not _is_player_body(body):
		return
	if active_socket_id == socket_id:
		active_socket_id = ""
		_active_actor = null
		socket_focus_changed.emit("", "")


func _apply_roller_shutter_transform() -> void:
	if _roller_shutter_node == null:
		return
	var pos: Vector3 = _roller_shutter_node.position
	pos.y = 4.15 if is_roller_shutter_open else 2.0
	_roller_shutter_node.position = pos


func _apply_crane_transform() -> void:
	if _crane_hoist_node == null:
		return
	var pos: Vector3 = _crane_hoist_node.position
	pos.x = lerpf(-5.5, 5.5, crane_position_ratio)
	_crane_hoist_node.position = pos


func _apply_furnace_visuals() -> void:
	if _furnace_light == null:
		return
	_furnace_light.visible = true
	_furnace_light.light_color = Color(1.0, 0.42, 0.12) if is_furnace_molten else Color(0.65, 0.22, 0.08)

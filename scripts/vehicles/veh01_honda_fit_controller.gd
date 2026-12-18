extends ZimVehicleController
class_name Veh01HondaFitController
## =============================================================================
## No Way Home — VEH-01 Hero Honda Fit (GE6) Controller
## -----------------------------------------------------------------------------
## Extends ZimVehicleController with hero-specific systems for Munashe's RHD
## Harare Honda Fit GE6:
##   1. Hood-Mounted EMP Coil Toggle & Discharge Pulse (toggles visual glow +
##      disables nearby syndicate/ZRP electronics & security cameras).
##   2. Hinged Rear Hatch & Concealed Trunk Weapon/Disguise Stash Compartment
##      (open/close animation + inventory store/withdraw/equip hooks).
##   3. Seamless Enter/Exit Seat Hooks (RHD Driver + Front Passenger, safe exit
##      markers clear of wheel raycasts, compatible with both VehicleSeat and
##      HarareVehicle occupant APIs).
##   4. Data-driven loading from res://data/vehicles/veh01_honda_fit.json.
## =============================================================================

signal emp_toggled(is_armed: bool)
signal emp_pulse_fired(origin: Vector3, radius_m: float, affected_count: int)
signal trunk_state_changed(is_open: bool)
signal stash_updated(contents: Array)
signal occupant_entered(actor: Node, seat_id: String)
signal occupant_exited(actor: Node, seat_id: String, exit_pos: Vector3)

const DEFAULT_DATA_PATH := "res://data/vehicles/veh01_honda_fit.json"

@export var data_path: String = DEFAULT_DATA_PATH
@export var model_glb_path: String = "res://assets/models/vehicles/veh01_honda_fit_pbr.glb"
@export var vehicle_display_name: String = "Hero Honda Fit (GE6)"
@export var registration_plate: String = "AEI 3475"
@export var top_speed_kmh: float = 148.0

## EMP Coil Assembly parameters
@export var emp_pulse_radius_m: float = 18.0
@export var emp_disable_duration_s: float = 12.0
@export var emp_cooldown_s: float = 25.0
@export var emp_armed: bool = false
@export var emp_visual_light_path: NodePath = NodePath("EMPCoilLight")

## Trunk Stash parameters
@export var trunk_capacity: int = 6
@export var trunk_open_angle_deg: float = 72.0
@export var trunk_lid_open_angle_deg: float = 65.0
@export var visual_root_path: NodePath = NodePath("VisualMesh")
@export var driver_exit_marker_path: NodePath = NodePath("DriverExitMarker")
@export var passenger_exit_marker_path: NodePath = NodePath("PassengerExitMarker")
@export var trunk_marker_path: NodePath = NodePath("TrunkMarker")

var config_data: Dictionary = {}
var emp_cooldown_remaining: float = 0.0
var is_trunk_open: bool = false
var _trunk_open_blend: float = 0.0

## Occupant tracking (seamless RHD Driver + Front Passenger enter/exit)
var driver_actor: Node3D = null
var passenger_actor: Node3D = null

## Trunk weapon & disguise stash inventory
var trunk_stash: Array[Dictionary] = []

## Cached sub-nodes from the packed GLB & scene
var _visual_root: Node3D = null
var _hatch_pivot: Node3D = null
var _stash_lid_pivot: Node3D = null
var _emp_light: OmniLight3D = null
var _hood_emp_coil: Node3D = null
var _emp_glow_meshes: Array[MeshInstance3D] = []
var _driver_exit_marker: Marker3D = null
var _passenger_exit_marker: Marker3D = null
var _trunk_marker: Marker3D = null


func _ready() -> void:
	super._ready()
	_load_vehicle_data()
	_bind_scene_nodes()
	_apply_emp_visual_state()


func _load_vehicle_data() -> void:
	if data_path == "" or not FileAccess.file_exists(data_path):
		return
	var f := FileAccess.open(data_path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	config_data = parsed

	vehicle_display_name = str(config_data.get("display_name", vehicle_display_name))
	registration_plate = str(config_data.get("registration_plate", registration_plate))

	var phys: Dictionary = config_data.get("physics", {})
	if not phys.is_empty():
		mass = float(phys.get("mass_kg", mass))
		engine_power = float(phys.get("engine_power", engine_power))
		brake_power = float(phys.get("brake_power", brake_power))
		max_steer = float(phys.get("max_steer_rad", max_steer))
		steer_speed = float(phys.get("steer_speed", steer_speed))
		top_speed_kmh = float(phys.get("top_speed_kmh", top_speed_kmh))
		normal_rear_friction = float(phys.get("normal_rear_friction", normal_rear_friction))
		handbrake_friction = float(phys.get("handbrake_friction", handbrake_friction))

	var emp_cfg: Dictionary = config_data.get("emp_coil", {})
	if not emp_cfg.is_empty():
		emp_pulse_radius_m = float(emp_cfg.get("pulse_radius_m", emp_pulse_radius_m))
		emp_disable_duration_s = float(emp_cfg.get("disable_duration_s", emp_disable_duration_s))
		emp_cooldown_s = float(emp_cfg.get("cooldown_s", emp_cooldown_s))
		emp_armed = bool(emp_cfg.get("enabled_by_default", emp_armed))

	var stash_cfg: Dictionary = config_data.get("trunk_stash", {})
	if not stash_cfg.is_empty():
		trunk_capacity = int(stash_cfg.get("capacity_slots", trunk_capacity))
		trunk_open_angle_deg = float(stash_cfg.get("hatch_open_angle_deg", trunk_open_angle_deg))
		trunk_lid_open_angle_deg = float(stash_cfg.get("lid_open_angle_deg", trunk_lid_open_angle_deg))
		if trunk_stash.is_empty():
			var defaults: Array = stash_cfg.get("default_contents", [])
			for entry in defaults:
				if typeof(entry) == TYPE_DICTIONARY:
					trunk_stash.append(entry.duplicate(true))


func _bind_scene_nodes() -> void:
	_visual_root = get_node_or_null(visual_root_path) as Node3D
	_emp_light = get_node_or_null(emp_visual_light_path) as OmniLight3D
	_driver_exit_marker = get_node_or_null(driver_exit_marker_path) as Marker3D
	_passenger_exit_marker = get_node_or_null(passenger_exit_marker_path) as Marker3D
	_trunk_marker = get_node_or_null(trunk_marker_path) as Marker3D

	if _visual_root != null and _visual_root.get_child_count() == 0 and model_glb_path != "":
		_mount_glb_visual(_visual_root, model_glb_path)

	if _visual_root != null:
		_hatch_pivot = _visual_root.find_child("RearHatchPivot", true, false) as Node3D
		_stash_lid_pivot = _visual_root.find_child("TrunkStashLidPivot", true, false) as Node3D
		_hood_emp_coil = _visual_root.find_child("HoodEMPCoil", true, false) as Node3D
		_emp_glow_meshes.clear()
		for node_name in ["EMPCoilCore", "EMPCoilGlowRing_L", "EMPCoilGlowRing_R", "EMP_CrownGlowRing"]:
			var found := _visual_root.find_child(node_name, true, false)
			if found is MeshInstance3D:
				_emp_glow_meshes.append(found)


func _physics_process(delta: float) -> void:
	if emp_cooldown_remaining > 0.0:
		emp_cooldown_remaining = maxf(0.0, emp_cooldown_remaining - delta)

	# Smoothly animate rear hatch & concealed stash lid
	var target_blend := 1.0 if is_trunk_open else 0.0
	if not is_equal_approx(_trunk_open_blend, target_blend):
		_trunk_open_blend = move_toward(_trunk_open_blend, target_blend, delta * 3.2)
		_apply_trunk_animation()

	super._physics_process(delta)

	# Enforce realistic GE6 top speed cap
	var speed_kmh := linear_velocity.length() * 3.6
	if speed_kmh >= top_speed_kmh:
		engine_force = 0.0


# =============================================================================
# 1. Hood-Mounted EMP Coil Toggle & Discharge API
# =============================================================================
func toggle_emp_coil() -> bool:
	emp_armed = not emp_armed
	_apply_emp_visual_state()
	emp_toggled.emit(emp_armed)
	return emp_armed


func set_emp_armed(armed: bool) -> void:
	if emp_armed == armed:
		return
	emp_armed = armed
	_apply_emp_visual_state()
	emp_toggled.emit(emp_armed)


func can_fire_emp() -> bool:
	return emp_armed and emp_cooldown_remaining <= 0.0


func trigger_emp_pulse() -> Dictionary:
	if not emp_armed:
		return {"fired": false, "reason": "emp_not_armed", "affected": 0}
	if emp_cooldown_remaining > 0.0:
		return {"fired": false, "reason": "cooldown", "cooldown_remaining": emp_cooldown_remaining, "affected": 0}

	emp_cooldown_remaining = emp_cooldown_s
	var affected_count := 0
	var tree := get_tree()
	if tree != null:
		var groups: Array = config_data.get("emp_coil", {}).get(
			"affected_groups",
			["syndicate_vehicles", "zrp_vehicles", "zesa_security_cameras", "electronic_locks"]
		)
		var seen: Dictionary = {}
		for grp in groups:
			for node in tree.get_nodes_in_group(str(grp)):
				if node == self or seen.has(node):
					continue
				if node is Node3D:
					var dist := global_position.distance_to((node as Node3D).global_position)
					if dist <= emp_pulse_radius_m:
						seen[node] = true
						if node.has_method("on_emp_disabled"):
							node.call("on_emp_disabled", emp_disable_duration_s, global_position)
						affected_count += 1

	emp_pulse_fired.emit(global_position, emp_pulse_radius_m, affected_count)
	return {
		"fired": true,
		"origin": global_position,
		"radius_m": emp_pulse_radius_m,
		"disable_duration_s": emp_disable_duration_s,
		"affected": affected_count,
	}


func _apply_emp_visual_state() -> void:
	if _emp_light != null:
		_emp_light.visible = emp_armed
		_emp_light.light_energy = 2.4 if emp_armed else 0.0
	for mi in _emp_glow_meshes:
		if mi == null:
			continue
		mi.visible = true
		var mat := mi.get_active_material(0)
		if mat is BaseMaterial3D:
			var dup := mat.duplicate() as BaseMaterial3D
			dup.emission_enabled = emp_armed
			dup.emission_energy_multiplier = 3.5 if emp_armed else 0.0
			mi.set_surface_override_material(0, dup)


# =============================================================================
# 2. Trunk Weapon & Disguise Stash Compartment API
# =============================================================================
func toggle_trunk() -> bool:
	set_trunk_open(not is_trunk_open)
	return is_trunk_open


func set_trunk_open(open_state: bool, instant: bool = false) -> void:
	if is_trunk_open == open_state and not instant:
		return
	is_trunk_open = open_state
	if instant:
		_trunk_open_blend = 1.0 if is_trunk_open else 0.0
		_apply_trunk_animation()
	trunk_state_changed.emit(is_trunk_open)


func _apply_trunk_animation() -> void:
	if _hatch_pivot != null:
		_hatch_pivot.rotation_degrees.x = trunk_open_angle_deg * _trunk_open_blend
	if _stash_lid_pivot != null:
		_stash_lid_pivot.rotation_degrees.x = -trunk_lid_open_angle_deg * _trunk_open_blend


func get_stash_items(category_filter: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in trunk_stash:
		if category_filter == "" or str(item.get("category", "")) == category_filter:
			result.append(item.duplicate(true))
	return result


func store_stash_item(item_id: String, category: String, display_name: String, quantity: int = 1) -> bool:
	if item_id == "" or quantity <= 0:
		return false
	for item in trunk_stash:
		if str(item.get("item_id", "")) == item_id:
			item["quantity"] = int(item.get("quantity", 0)) + quantity
			stash_updated.emit(get_stash_items())
			return true
	if trunk_stash.size() >= trunk_capacity:
		return false
	trunk_stash.append({
		"item_id": item_id,
		"category": category,
		"display_name": display_name,
		"quantity": quantity,
	})
	stash_updated.emit(get_stash_items())
	return true


func withdraw_stash_item(item_id: String, quantity: int = 1) -> Dictionary:
	if item_id == "" or quantity <= 0:
		return {}
	for i in range(trunk_stash.size()):
		var item: Dictionary = trunk_stash[i]
		if str(item.get("item_id", "")) == item_id:
			var avail := int(item.get("quantity", 0))
			var taken := mini(avail, quantity)
			var out := item.duplicate(true)
			out["quantity"] = taken
			if avail - taken <= 0:
				trunk_stash.remove_at(i)
			else:
				item["quantity"] = avail - taken
			stash_updated.emit(get_stash_items())
			return out
	return {}


# =============================================================================
# 3. Seamless Enter/Exit Seat Hooks (RHD Driver + Front Passenger)
# =============================================================================
func enter_vehicle(actor: Node3D, preferred_seat: String = "driver", driver_prefix: String = "p1_") -> String:
	if actor == null:
		return ""
	# Prevent duplicate seating
	if actor == driver_actor or actor == passenger_actor:
		return "driver" if actor == driver_actor else "passenger_front"

	if preferred_seat == "driver" and driver_actor == null:
		driver_actor = actor
		is_occupied = true
		active_driver_prefix = driver_prefix
		# Auto-close trunk when driving away
		if is_trunk_open:
			set_trunk_open(false)
		occupant_entered.emit(actor, "driver")
		return "driver"

	if passenger_actor == null:
		passenger_actor = actor
		occupant_entered.emit(actor, "passenger_front")
		return "passenger_front"

	if driver_actor == null:
		driver_actor = actor
		is_occupied = true
		active_driver_prefix = driver_prefix
		occupant_entered.emit(actor, "driver")
		return "driver"

	return ""


func exit_vehicle(actor: Node3D) -> Vector3:
	var seat_id := ""
	var exit_pos := global_position + global_transform.basis * Vector3(1.55, 0.12, 0.08)

	if actor == driver_actor:
		driver_actor = null
		is_occupied = false
		seat_id = "driver"
		if _driver_exit_marker != null:
			exit_pos = _driver_exit_marker.global_position
	elif actor == passenger_actor:
		passenger_actor = null
		seat_id = "passenger_front"
		if _passenger_exit_marker != null:
			exit_pos = _passenger_exit_marker.global_position
		else:
			exit_pos = global_position + global_transform.basis * Vector3(-1.55, 0.12, 0.08)

	if seat_id != "":
		occupant_exited.emit(actor, seat_id, exit_pos)
	return exit_pos


func get_seat_hook_summary() -> Dictionary:
	return {
		"driver_occupied": driver_actor != null,
		"passenger_occupied": passenger_actor != null,
		"is_occupied": is_occupied,
		"driver_exit_pos": _driver_exit_marker.position if _driver_exit_marker else Vector3(1.55, 0.12, 0.08),
		"passenger_exit_pos": _passenger_exit_marker.position if _passenger_exit_marker else Vector3(-1.55, 0.12, 0.08),
		"trunk_marker_pos": _trunk_marker.position if _trunk_marker else Vector3(0.0, 0.65, 2.35),
	}


func _mount_glb_visual(parent_node: Node3D, glb_res_path: String) -> void:
	if ResourceLoader.exists(glb_res_path):
		var packed := ResourceLoader.load(glb_res_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			if inst != null:
				parent_node.add_child(inst)
				return
	var abs_path := ProjectSettings.globalize_path(glb_res_path)
	if FileAccess.file_exists(glb_res_path) or FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(abs_path, state)
		if err == OK:
			var generated := doc.generate_scene(state)
			if generated != null:
				parent_node.add_child(generated)

extends Node3D
class_name ZRPRoadblockController
## =============================================================================
## No Way Home — ZRPRoadblockController (SYS-16)
## Spawns and activates ZRP spike-strip and barrier checkpoints along Samora
## Machel Avenue, Enterprise Road, and Robert Gabriel Mugabe Airport Road
## whenever ZRPHeatManager.heat_level >= 3.
## =============================================================================

signal roadblocks_activated(active_count: int)
signal roadblocks_deactivated()
signal vehicle_hit_spike_strip(vehicle: Node3D, checkpoint_id: String)

const ROADBLOCK_CHECKPOINTS := [
	{
		"id": "SamoraMachelRoadblock",
		"road": "Samora Machel Avenue",
		"lat": -17.8266,
		"lon": 31.0490,
		"yaw_deg": 90.0,
	},
	{
		"id": "EnterpriseRoadblock",
		"road": "Enterprise Road",
		"lat": -17.8045,
		"lon": 31.0760,
		"yaw_deg": 35.0,
	},
	{
		"id": "AirportRoadblock",
		"road": "Airport Road",
		"lat": -17.9120,
		"lon": 31.0928,
		"yaw_deg": 15.0,
	},
]

const COLOR_BARRIER := Color(0.92, 0.58, 0.08, 1.0)
const COLOR_SPIKE_STRIP := Color(0.18, 0.18, 0.20, 1.0)
const COLOR_ZRP_BLUE := Color(0.10, 0.35, 1.0, 1.0)
const COLOR_ZRP_RED := Color(1.0, 0.12, 0.12, 1.0)

@export var heat_manager_path: NodePath
@export var activation_heat_level: int = 3
@export var patrol_van_scene_path: String = "res://scenes/vehicles/zrp_patrol_van.tscn"
@export var spike_strip_slowdown_factor: float = 0.25
@export var spike_strip_punctured_top_speed_kmh: float = 32.0
@export var beacon_flash_interval: float = 0.35

var heat_manager: ZRPHeatManager = null
var is_active: bool = false
var checkpoints: Dictionary = {}
var _beacon_lights: Array[OmniLight3D] = []
var _beacon_timer: float = 0.0
var _beacon_toggle: bool = false


func _ready() -> void:
	_resolve_and_bind_heat_manager()


func _process(delta: float) -> void:
	if not is_active or _beacon_lights.is_empty():
		return
	_beacon_timer -= delta
	if _beacon_timer <= 0.0:
		_beacon_timer = maxf(0.1, beacon_flash_interval)
		_beacon_toggle = not _beacon_toggle
		var color := COLOR_ZRP_BLUE if _beacon_toggle else COLOR_ZRP_RED
		for light in _beacon_lights:
			if is_instance_valid(light):
				light.light_color = color


func bind_heat_manager(manager: ZRPHeatManager) -> void:
	if heat_manager != null and heat_manager.heat_level_changed.is_connected(on_heat_level_changed):
		heat_manager.heat_level_changed.disconnect(on_heat_level_changed)
	heat_manager = manager
	if heat_manager != null:
		if not heat_manager.heat_level_changed.is_connected(on_heat_level_changed):
			heat_manager.heat_level_changed.connect(on_heat_level_changed)
		on_heat_level_changed(heat_manager.heat_level)


func on_heat_level_changed(new_level: int) -> void:
	if new_level >= activation_heat_level:
		activate_roadblocks()
	else:
		deactivate_roadblocks()


func activate_roadblocks() -> int:
	if checkpoints.is_empty():
		spawn_checkpoints()

	var count := 0
	for checkpoint_id in checkpoints.keys():
		var root := checkpoints[checkpoint_id] as Node3D
		if root == null:
			continue
		_set_checkpoint_enabled(root, true)
		count += 1

	var was_active := is_active
	is_active = count > 0
	if is_active and not was_active:
		roadblocks_activated.emit(count)
	return count


func deactivate_roadblocks() -> void:
	var was_active := is_active
	for checkpoint_id in checkpoints.keys():
		var root := checkpoints[checkpoint_id] as Node3D
		if root != null:
			_set_checkpoint_enabled(root, false)
	is_active = false
	if was_active:
		roadblocks_deactivated.emit()


func spawn_checkpoints() -> int:
	var created := 0
	for spec in ROADBLOCK_CHECKPOINTS:
		var checkpoint_id: String = spec["id"]
		if checkpoints.has(checkpoint_id):
			continue
		var checkpoint_root := _build_checkpoint_node(spec)
		add_child(checkpoint_root)
		_set_checkpoint_enabled(checkpoint_root, false)
		checkpoints[checkpoint_id] = checkpoint_root
		created += 1
	return created


func get_active_checkpoint_ids() -> Array[String]:
	var result: Array[String] = []
	if not is_active:
		return result
	for checkpoint_id in checkpoints.keys():
		result.append(str(checkpoint_id))
	return result


func _resolve_and_bind_heat_manager() -> void:
	var resolved: ZRPHeatManager = null
	if not heat_manager_path.is_empty():
		resolved = get_node_or_null(heat_manager_path) as ZRPHeatManager
	if resolved == null and get_parent() != null:
		resolved = get_parent().get_node_or_null("ZRPHeatManager") as ZRPHeatManager
	if resolved == null:
		resolved = get_node_or_null("/root/ZRPHeatManager") as ZRPHeatManager
	if resolved == null:
		var tagged := get_tree().get_first_node_in_group("zrp_heat_manager")
		if tagged is ZRPHeatManager:
			resolved = tagged
	if resolved != null:
		bind_heat_manager(resolved)


func _build_checkpoint_node(spec: Dictionary) -> Node3D:
	var checkpoint_id: String = spec["id"]
	var root := Node3D.new()
	root.name = checkpoint_id
	root.position = HarareGeo.to_world(float(spec["lat"]), float(spec["lon"]))
	root.rotation_degrees = Vector3(0.0, float(spec["yaw_deg"]), 0.0)
	root.set_meta("road_name", spec["road"])

	# Left and right ZRP roadblock barriers flanking the spike-strip lane.
	root.add_child(_create_barrier("BarrierLeft", Vector3(-3.2, 0.55, 0.0)))
	root.add_child(_create_barrier("BarrierRight", Vector3(3.2, 0.55, 0.0)))

	# Central spike strip across the open gap.
	var spike_area := _create_spike_strip(checkpoint_id)
	root.add_child(spike_area)

	# Flashing ZRP checkpoint beacon light.
	var beacon := OmniLight3D.new()
	beacon.name = "ZRPBeaconLight"
	beacon.position = Vector3(-3.2, 1.6, 0.0)
	beacon.light_color = COLOR_ZRP_BLUE
	beacon.light_energy = 2.8
	beacon.omni_range = 14.0
	root.add_child(beacon)
	_beacon_lights.append(beacon)

	# Optional ZRP patrol van parked on the shoulder when scene asset is present.
	if ResourceLoader.exists(patrol_van_scene_path):
		var packed := load(patrol_van_scene_path) as PackedScene
		if packed != null:
			var van := packed.instantiate() as Node3D
			van.name = "ZRPCheckpointVan"
			van.position = Vector3(4.8, 0.35, -2.5)
			van.rotation_degrees = Vector3(0.0, -25.0, 0.0)
			root.add_child(van)

	return root


func _create_barrier(node_name: String, local_pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = local_pos

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.8, 1.1, 0.65)
	shape.shape = box
	body.add_child(shape)

	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = box.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOR_BARRIER
	box_mesh.material = mat
	mesh_inst.mesh = box_mesh
	body.add_child(mesh_inst)

	return body


func _create_spike_strip(checkpoint_id: String) -> Area3D:
	var area := Area3D.new()
	area.name = "SpikeStripArea"
	area.position = Vector3(0.0, 0.08, 0.0)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.6, 0.25, 0.85)
	shape.shape = box
	area.add_child(shape)

	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(3.6, 0.12, 0.55)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOR_SPIKE_STRIP
	mat.metallic = 0.75
	mat.roughness = 0.35
	box_mesh.material = mat
	mesh_inst.mesh = box_mesh
	area.add_child(mesh_inst)

	area.body_entered.connect(_on_spike_strip_body_entered.bind(checkpoint_id))
	return area


func _set_checkpoint_enabled(root: Node3D, enabled: bool) -> void:
	root.visible = enabled
	for child in root.get_children():
		if child is Area3D:
			(child as Area3D).monitoring = enabled
			(child as Area3D).monitorable = enabled
		elif child is StaticBody3D:
			for sub in child.get_children():
				if sub is CollisionShape3D:
					(sub as CollisionShape3D).disabled = not enabled
		elif child is OmniLight3D:
			(child as OmniLight3D).visible = enabled


func _on_spike_strip_body_entered(body: Node3D, checkpoint_id: String) -> void:
	if not is_active or body == null:
		return
	if not (body is VehicleBody3D):
		return

	var vehicle := body as VehicleBody3D
	vehicle.linear_velocity *= clampf(spike_strip_slowdown_factor, 0.05, 0.9)
	vehicle.brake = maxf(vehicle.brake, 110.0)
	if vehicle is HarareVehicle:
		var hv := vehicle as HarareVehicle
		hv.top_speed_kmh = minf(hv.top_speed_kmh, spike_strip_punctured_top_speed_kmh)

	vehicle_hit_spike_strip.emit(vehicle, checkpoint_id)

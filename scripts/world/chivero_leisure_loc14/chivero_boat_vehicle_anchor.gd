# LOC-14: Lake Chivero Jetty — Clean VEH-07 Anchor for Lake Chivero Boat (M16 Waterline)
# Strictly zero low-poly/primitive boat placeholders; mounts verified VEH-07 scene or PBR GLB when delivered.
extends Marker3D
class_name ChiveroBoatVehicleAnchor

signal vehicle_mounted(vehicle_id: String, vehicle_node: Node3D)
signal vehicle_cleared(vehicle_id: String)

@export var vehicle_id: String = "veh07_lake_chivero_boat"
@export var vehicle_display_name: String = "Lake Chivero Boat (M16)"
@export var expected_vehicle_scene_path: String = "res://scenes/vehicles/veh07_lake_chivero_boat.tscn"
@export var expected_vehicle_glb_path: String = "res://assets/models/vehicles/veh07_lake_chivero_boat_pbr.glb"
@export var allow_low_poly_placeholder: bool = false
@export var auto_mount_on_ready: bool = true

var mounted_vehicle: Node3D = null


func _ready() -> void:
	add_to_group(&"loc14_vehicle_anchor")
	add_to_group(&"veh07_lake_chivero_boat_anchor")
	# Enforce zero low-poly/primitive boat policy
	allow_low_poly_placeholder = false
	if auto_mount_on_ready:
		try_mount_vehicle()


func try_mount_vehicle() -> Node3D:
	if is_vehicle_mounted():
		return mounted_vehicle

	var inst: Node = null
	if not expected_vehicle_scene_path.is_empty() and ResourceLoader.exists(expected_vehicle_scene_path, "PackedScene"):
		var packed := ResourceLoader.load(expected_vehicle_scene_path) as PackedScene
		if packed != null:
			inst = packed.instantiate()
	elif not expected_vehicle_glb_path.is_empty() and ResourceLoader.exists(expected_vehicle_glb_path, "PackedScene"):
		var glb_scene := ResourceLoader.load(expected_vehicle_glb_path) as PackedScene
		if glb_scene != null:
			inst = glb_scene.instantiate()
	elif not expected_vehicle_glb_path.is_empty() and FileAccess.file_exists(expected_vehicle_glb_path):
		var gltf_doc := GLTFDocument.new()
		var gltf_state := GLTFState.new()
		var abs_path := ProjectSettings.globalize_path(expected_vehicle_glb_path)
		if gltf_doc.append_from_file(abs_path, gltf_state) == OK:
			inst = gltf_doc.generate_scene(gltf_state)

	if inst == null:
		return null
	if not (inst is Node3D):
		inst.queue_free()
		return null

	mount_external_vehicle(inst as Node3D)
	return mounted_vehicle


func mount_external_vehicle(vehicle_node: Node3D) -> bool:
	if vehicle_node == null:
		return false
	if is_vehicle_mounted():
		clear_vehicle()
	mounted_vehicle = vehicle_node
	mounted_vehicle.add_to_group(&"veh07_lake_chivero_boat")
	mounted_vehicle.add_to_group(&"loc14_mounted")
	if mounted_vehicle.get_parent() != self:
		add_child(mounted_vehicle)
	mounted_vehicle.transform = Transform3D.IDENTITY
	vehicle_mounted.emit(vehicle_id, mounted_vehicle)
	return true


func clear_vehicle() -> void:
	if mounted_vehicle != null and is_instance_valid(mounted_vehicle):
		mounted_vehicle.queue_free()
	mounted_vehicle = null
	vehicle_cleared.emit(vehicle_id)


func is_vehicle_mounted() -> bool:
	return mounted_vehicle != null and is_instance_valid(mounted_vehicle)


func get_anchor_metadata() -> Dictionary:
	return {
		"vehicle_id": vehicle_id,
		"display_name": vehicle_display_name,
		"expected_scene_path": expected_vehicle_scene_path,
		"expected_glb_path": expected_vehicle_glb_path,
		"allow_low_poly_placeholder": allow_low_poly_placeholder,
		"mounted": is_vehicle_mounted(),
	}

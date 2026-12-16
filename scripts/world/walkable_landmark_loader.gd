class_name WalkableLandmarkLoader
extends Node3D

## Dynamically loads rebuilt Harare .glb landmarks, generates walkable trimesh
## collisions across all doorways/hallways/staircases/rooms, populates warm
## interior OmniLight3D zones, and emits interior enter/exit signals.

signal player_entered_interior(landmark_id: String)
signal player_exited_interior(landmark_id: String)
signal landmark_loaded(landmark_id: String, root_node: Node3D)

const DEFAULT_BLENDER_ROOT: String = "res://assets/blender/"

@export var auto_load_landmark_id: String = ""
@export var auto_load_res_path: String = ""
@export var player_group: StringName = &"player"
@export_flags_3d_physics var walkable_collision_layer: int = 1
@export_flags_3d_physics var walkable_collision_mask: int = 1
@export_flags_3d_physics var trigger_collision_mask: int = 1

@export_group("Interior Lighting")
@export var spawn_interior_lights: bool = true
@export var interior_light_color: Color = Color(1.0, 0.84, 0.62, 1.0)
@export var interior_light_energy: float = 2.2
@export var interior_light_range_scale: float = 0.65
@export var interior_light_shadows: bool = false
@export var max_interior_lights_per_landmark: int = 8
@export var floor_height_meters: float = 4.2

@export_group("Interior Trigger")
@export var interior_trigger_inset_meters: float = 1.25
@export var min_interior_trigger_size: Vector3 = Vector3(2.5, 2.5, 2.5)

var _loaded_landmarks: Dictionary = {}
var _interior_occupancy: Dictionary = {}


func _ready() -> void:
	if not auto_load_landmark_id.is_empty():
		load_landmark(auto_load_landmark_id, Transform3D.IDENTITY, auto_load_res_path)
	elif not auto_load_res_path.is_empty():
		load_landmark_from_path(auto_load_res_path)


func load_landmark(
	landmark_id: String,
	world_transform: Transform3D = Transform3D.IDENTITY,
	custom_res_path: String = ""
) -> Node3D:
	var res_path: String = custom_res_path
	if res_path.is_empty() and HarareAssetManifest.has_asset(landmark_id):
		res_path = HarareAssetManifest.get_res_path(landmark_id)
	if res_path.is_empty():
		push_error("WalkableLandmarkLoader: Unknown landmark_id '%s' and no custom_res_path provided." % landmark_id)
		return null
	return load_landmark_from_path(res_path, landmark_id, world_transform)


func load_landmark_from_path(
	res_path: String,
	landmark_id: String = "",
	world_transform: Transform3D = Transform3D.IDENTITY
) -> Node3D:
	if not res_path.begins_with(DEFAULT_BLENDER_ROOT):
		push_warning("WalkableLandmarkLoader: Path '%s' is outside '%s'." % [res_path, DEFAULT_BLENDER_ROOT])

	var resolved_id: String = landmark_id
	if resolved_id.is_empty():
		resolved_id = res_path.get_file().get_basename()

	if _loaded_landmarks.has(resolved_id):
		unload_landmark(resolved_id)

	var instance: Node3D = _instantiate_glb(res_path)
	if instance == null:
		push_error("WalkableLandmarkLoader: Failed to instantiate GLB at '%s'." % res_path)
		return null

	var container := Node3D.new()
	container.name = "Landmark_%s" % resolved_id
	container.transform = world_transform
	container.set_meta("landmark_id", resolved_id)
	container.set_meta("source_path", res_path)
	add_child(container)

	instance.name = "Model"
	container.add_child(instance)

	var meshes: Array[MeshInstance3D] = []
	_apply_walkable_trimesh_recursive(instance, meshes)

	var local_aabb: AABB = _compute_local_aabb(container, meshes)
	if local_aabb.size.length_squared() < 0.01 and HarareAssetManifest.has_asset(resolved_id):
		var manifest_bounds: Vector3 = HarareAssetManifest.get_bounds(resolved_id)
		local_aabb = AABB(Vector3(-manifest_bounds.x * 0.5, 0.0, -manifest_bounds.z * 0.5), manifest_bounds)

	if spawn_interior_lights:
		_spawn_interior_light_zones(container, local_aabb)

	_create_interior_trigger_zone(container, resolved_id, local_aabb)

	_loaded_landmarks[resolved_id] = container
	_interior_occupancy[resolved_id] = 0
	landmark_loaded.emit(resolved_id, container)
	return container


func unload_landmark(landmark_id: String) -> bool:
	if not _loaded_landmarks.has(landmark_id):
		return false
	var container: Node3D = _loaded_landmarks[landmark_id]
	if _interior_occupancy.get(landmark_id, 0) > 0:
		_interior_occupancy[landmark_id] = 0
		player_exited_interior.emit(landmark_id)
	_loaded_landmarks.erase(landmark_id)
	_interior_occupancy.erase(landmark_id)
	if is_instance_valid(container):
		container.queue_free()
	return true


func get_loaded_landmark(landmark_id: String) -> Node3D:
	return _loaded_landmarks.get(landmark_id, null) as Node3D


func get_loaded_landmark_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for key in _loaded_landmarks.keys():
		ids.append(String(key))
	return ids


func is_player_inside(landmark_id: String) -> bool:
	return int(_interior_occupancy.get(landmark_id, 0)) > 0


func _instantiate_glb(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var packed: Resource = ResourceLoader.load(res_path)
		if packed is PackedScene:
			var scene_root: Node = (packed as PackedScene).instantiate()
			if scene_root is Node3D:
				return scene_root as Node3D
			var wrapper := Node3D.new()
			wrapper.add_child(scene_root)
			return wrapper

	# Runtime GLTFDocument fallback for unimported .glb files on disk.
	var global_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(global_path):
		var gltf_doc := GLTFDocument.new()
		var gltf_state := GLTFState.new()
		var err: Error = gltf_doc.append_from_file(global_path, gltf_state)
		if err == OK:
			var generated: Node = gltf_doc.generate_scene(gltf_state)
			if generated is Node3D:
				return generated as Node3D
			if generated != null:
				var fallback_wrapper := Node3D.new()
				fallback_wrapper.add_child(generated)
				return fallback_wrapper
	return null


func _apply_walkable_trimesh_recursive(node: Node, out_meshes: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mesh_inst := node as MeshInstance3D
		if mesh_inst.mesh != null:
			out_meshes.append(mesh_inst)
			if not _has_static_body_child(mesh_inst):
				mesh_inst.create_trimesh_collision()
			_configure_trimesh_bodies(mesh_inst)

	for child in node.get_children():
		_apply_walkable_trimesh_recursive(child, out_meshes)


func _has_static_body_child(mesh_inst: MeshInstance3D) -> bool:
	for child in mesh_inst.get_children():
		if child is StaticBody3D:
			return true
	return false


func _configure_trimesh_bodies(mesh_inst: MeshInstance3D) -> void:
	for child in mesh_inst.get_children():
		if child is StaticBody3D:
			var body := child as StaticBody3D
			body.collision_layer = walkable_collision_layer
			body.collision_mask = walkable_collision_mask


func _compute_local_aabb(container: Node3D, meshes: Array[MeshInstance3D]) -> AABB:
	var has_bounds: bool = false
	var merged := AABB()
	var container_inv: Transform3D = container.global_transform.affine_inverse()

	for mesh_inst in meshes:
		var local_mesh_aabb: AABB = mesh_inst.get_aabb()
		if local_mesh_aabb.size.length_squared() <= 0.0:
			continue
		var rel_xform: Transform3D = container_inv * mesh_inst.global_transform
		var transformed: AABB = _transform_aabb(local_mesh_aabb, rel_xform)
		if not has_bounds:
			merged = transformed
			has_bounds = true
		else:
			merged = merged.merge(transformed)

	return merged


func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var p0: Vector3 = aabb.position
	var s: Vector3 = aabb.size
	var corners: Array[Vector3] = [
		Vector3(p0.x, p0.y, p0.z),
		Vector3(p0.x + s.x, p0.y, p0.z),
		Vector3(p0.x, p0.y + s.y, p0.z),
		Vector3(p0.x, p0.y, p0.z + s.z),
		Vector3(p0.x + s.x, p0.y + s.y, p0.z),
		Vector3(p0.x + s.x, p0.y, p0.z + s.z),
		Vector3(p0.x, p0.y + s.y, p0.z + s.z),
		Vector3(p0.x + s.x, p0.y + s.y, p0.z + s.z),
	]
	var min_v: Vector3 = xform * corners[0]
	var max_v: Vector3 = min_v
	for i in range(1, corners.size()):
		var pt: Vector3 = xform * corners[i]
		min_v = min_v.min(pt)
		max_v = max_v.max(pt)
	return AABB(min_v, max_v - min_v)


func _spawn_interior_light_zones(container: Node3D, bounds: AABB) -> void:
	if bounds.size.length_squared() < 0.01:
		return

	var light_rig := Node3D.new()
	light_rig.name = "InteriorLightZones"
	container.add_child(light_rig)

	var cols: int = clampi(int(round(bounds.size.x / 18.0)), 1, 2)
	var rows: int = clampi(int(round(bounds.size.z / 18.0)), 1, 2)
	var max_floors: int = maxi(1, int(floor(float(max_interior_lights_per_landmark) / float(cols * rows))))
	var floors: int = clampi(int(floor(bounds.size.y / floor_height_meters)), 1, max_floors)

	var zone_span: float = maxf(bounds.size.x / float(cols), bounds.size.z / float(rows))
	var omni_range: float = clampf(zone_span * interior_light_range_scale, 7.0, 28.0)

	var light_index: int = 0
	for f in range(floors):
		var y_offset: float = minf(
			bounds.position.y + (float(f) + 0.72) * floor_height_meters,
			bounds.end.y - 0.8
		)
		for ix in range(cols):
			var fx: float = (float(ix) + 0.5) / float(cols)
			var x_pos: float = lerpf(bounds.position.x, bounds.end.x, fx)
			for iz in range(rows):
				if light_index >= max_interior_lights_per_landmark:
					return
				var fz: float = (float(iz) + 0.5) / float(rows)
				var z_pos: float = lerpf(bounds.position.z, bounds.end.z, fz)

				var omni := OmniLight3D.new()
				omni.name = "InteriorOmni_%d" % light_index
				omni.position = Vector3(x_pos, y_offset, z_pos)
				omni.light_color = interior_light_color
				omni.light_energy = interior_light_energy
				omni.light_indirect_energy = 1.25
				omni.omni_range = omni_range
				omni.omni_attenuation = 1.6
				omni.shadow_enabled = interior_light_shadows
				light_rig.add_child(omni)
				light_index += 1


func _create_interior_trigger_zone(container: Node3D, landmark_id: String, bounds: AABB) -> void:
	var trigger_area := Area3D.new()
	trigger_area.name = "InteriorTriggerZone"
	trigger_area.collision_layer = 0
	trigger_area.collision_mask = trigger_collision_mask
	trigger_area.monitoring = true
	trigger_area.monitorable = false

	var inset: float = interior_trigger_inset_meters * 2.0
	var zone_size := Vector3(
		maxf(bounds.size.x - inset, min_interior_trigger_size.x),
		maxf(bounds.size.y - 0.5, min_interior_trigger_size.y),
		maxf(bounds.size.z - inset, min_interior_trigger_size.z)
	)
	var box_shape := BoxShape3D.new()
	box_shape.size = zone_size

	var collider := CollisionShape3D.new()
	collider.name = "InteriorBoundsShape"
	collider.shape = box_shape
	collider.position = bounds.get_center()

	trigger_area.add_child(collider)
	container.add_child(trigger_area)

	trigger_area.body_entered.connect(_on_interior_body_entered.bind(landmark_id))
	trigger_area.body_exited.connect(_on_interior_body_exited.bind(landmark_id))


func _is_player_body(body: Node) -> bool:
	if body == null:
		return false
	if not player_group.is_empty() and body.is_in_group(player_group):
		return true
	return body.name.to_lower().contains("player")


func _on_interior_body_entered(body: Node, landmark_id: String) -> void:
	if not _is_player_body(body):
		return
	var prev_count: int = int(_interior_occupancy.get(landmark_id, 0))
	_interior_occupancy[landmark_id] = prev_count + 1
	if prev_count == 0:
		player_entered_interior.emit(landmark_id)


func _on_interior_body_exited(body: Node, landmark_id: String) -> void:
	if not _is_player_body(body):
		return
	var prev_count: int = int(_interior_occupancy.get(landmark_id, 0))
	var next_count: int = maxi(0, prev_count - 1)
	_interior_occupancy[landmark_id] = next_count
	if prev_count > 0 and next_count == 0:
		player_exited_interior.emit(landmark_id)

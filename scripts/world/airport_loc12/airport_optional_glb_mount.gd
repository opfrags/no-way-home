class_name AirportOptionalGlbMount
extends Node3D
## Mounts a LOC-12 Blender PBR .glb asset into a precinct at runtime, supporting both
## Godot imported PackedScene resources and headless GLTFDocument fallback loading.

signal glb_mounted(instance: Node3D, glb_path: String)
signal glb_mount_failed(glb_path: String, reason: String)

@export var glb_path: String = ""
@export var auto_mount_on_ready: bool = true
@export var landmark_group: StringName = &"pbr_landmark"
@export var mounted_group: StringName = &"loc12_mounted"

var mounted_instance: Node3D = null


func _ready() -> void:
	add_to_group(landmark_group)
	if auto_mount_on_ready and not glb_path.is_empty():
		mount_glb(glb_path)


func mount_glb(path: String = "") -> Node3D:
	var target_path := path if not path.is_empty() else glb_path
	if target_path.is_empty():
		glb_mount_failed.emit("", "Empty GLB path")
		return null

	if is_instance_valid(mounted_instance):
		mounted_instance.queue_free()
		mounted_instance = null

	var instance: Node3D = _load_via_resource_loader(target_path)
	if instance == null:
		instance = _load_via_gltf_document(target_path)

	if instance == null:
		glb_mount_failed.emit(target_path, "Failed to load GLB via ResourceLoader and GLTFDocument")
		return null

	instance.name = "MountedPbrAsset"
	_tag_subtree(instance)
	add_child(instance)
	mounted_instance = instance
	glb_mounted.emit(instance, target_path)
	return instance


func _load_via_resource_loader(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var res := ResourceLoader.load(path)
	if res is PackedScene:
		var inst := (res as PackedScene).instantiate()
		if inst is Node3D:
			return inst as Node3D
	return null


func _load_via_gltf_document(path: String) -> Node3D:
	var abs_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path):
		return null
	var gltf_doc := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	var err := gltf_doc.append_from_file(abs_path, gltf_state)
	if err != OK:
		return null
	var generated := gltf_doc.generate_scene(gltf_state)
	if generated is Node3D:
		return generated as Node3D
	return null


func _tag_subtree(node: Node) -> void:
	node.add_to_group(landmark_group)
	node.add_to_group(mounted_group)
	for child in node.get_children():
		_tag_subtree(child)

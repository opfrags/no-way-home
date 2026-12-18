# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Task:    LOC-09 | Resilient GLB Asset Mount Helper (Borrowdale)
# Mounts a .glb via ResourceLoader when imported, or falls back to GLTFDocument
# directly in headless/unimported runs so scenes & GLBs always instantiate live.
# ==============================================================================
class_name BorrowdaleOptionalGlbMount
extends Node3D

@export var glb_path: String = ""
@export var auto_mount_on_ready: bool = true

var mounted_instance: Node3D = null


func _ready() -> void:
	if auto_mount_on_ready:
		mount_glb()


func mount_glb() -> Node3D:
	if mounted_instance != null and is_instance_valid(mounted_instance):
		return mounted_instance
	if glb_path.is_empty():
		return null

	var inst: Node = null
	if ResourceLoader.exists(glb_path, "PackedScene"):
		var res: Resource = ResourceLoader.load(glb_path)
		if res is PackedScene:
			inst = (res as PackedScene).instantiate()
	elif FileAccess.file_exists(glb_path):
		var gltf_doc: GLTFDocument = GLTFDocument.new()
		var gltf_state: GLTFState = GLTFState.new()
		var abs_path: String = ProjectSettings.globalize_path(glb_path)
		if gltf_doc.append_from_file(abs_path, gltf_state) == OK:
			inst = gltf_doc.generate_scene(gltf_state)

	if inst == null:
		return null
	if not (inst is Node3D):
		inst.queue_free()
		return null

	mounted_instance = inst as Node3D
	mounted_instance.add_to_group(&"loc09_mounted")
	mounted_instance.add_to_group(&"pbr_landmark")
	add_child(mounted_instance)
	return mounted_instance

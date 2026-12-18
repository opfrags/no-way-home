# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Zone:    LOC-10 (ZoneRoot_MountPleasant — Mount Pleasant Megachurch Complex)
# File:    res://scripts/world/mount_pleasant_loc10/mount_pleasant_filler_stripper.gd
# Role:    Strips legacy placeholder/blockout meshes inside the Mount Pleasant
#          AABB while protecting ZoneRoot_MountPleasant and PBR landmark subtrees.
# ==============================================================================
class_name MountPleasantFillerStripper
extends Node

signal filler_strip_completed(stripped_count: int)

const MOUNT_PLEASANT_BOUNDS: AABB = AABB(Vector3(-1250.0, -30.0, -5400.0), Vector3(1600.0, 200.0, 1600.0))
const PROTECTED_GROUPS: Array[String] = ["pbr_landmark", "loc10_mounted", "loc10_zone_root"]
const PRESERVED_SURFACE_GROUPS: Array[String] = ["road_surface", "terrain", "nav_surface"]
const FILLER_GROUPS: Array[String] = ["legacy_filler", "blockout_mesh", "placeholder_building"]
const FILLER_NAME_TOKENS: Array[String] = ["filler", "blockout", "placeholder", "greybox", "graybox", "church_proxy"]

@export var zone_root_path: NodePath = NodePath("..")
@export var scan_root_path: NodePath = NodePath("")
@export var strip_on_ready: bool = false


func _ready() -> void:
	if strip_on_ready:
		call_deferred("strip_legacy_fillers")


func strip_legacy_fillers() -> int:
	var scan_root: Node = _resolve_scan_root()
	if scan_root == null:
		filler_strip_completed.emit(0)
		return 0
	var zone_root: Node = get_node_or_null(zone_root_path)
	var targets: Array[Node3D] = []
	_collect_targets(scan_root, zone_root, targets)
	var stripped_count: int = 0
	for target: Node3D in targets:
		if not is_instance_valid(target):
			continue
		target.queue_free()
		stripped_count += 1
	filler_strip_completed.emit(stripped_count)
	return stripped_count


func _resolve_scan_root() -> Node:
	if not scan_root_path.is_empty():
		return get_node_or_null(scan_root_path)
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	if tree.current_scene != null:
		return tree.current_scene
	return tree.root


func _collect_targets(node: Node, zone_root: Node, out_targets: Array[Node3D]) -> void:
	if node == zone_root or _is_protected(node):
		return
	if node is Node3D:
		var n3d: Node3D = node as Node3D
		if _is_inside_mount_pleasant(n3d) and _is_legacy_filler(n3d):
			out_targets.append(n3d)
			return
	for child: Node in node.get_children():
		_collect_targets(child, zone_root, out_targets)


func _is_protected(node: Node) -> bool:
	for grp: String in PROTECTED_GROUPS:
		if node.is_in_group(grp):
			return true
	return false


func _is_preserved_surface(node: Node) -> bool:
	for grp: String in PRESERVED_SURFACE_GROUPS:
		if node.is_in_group(grp):
			return true
	return false


func _is_inside_mount_pleasant(node: Node3D) -> bool:
	var zone_root: Node3D = get_node_or_null(zone_root_path) as Node3D
	var local_bounds: AABB = AABB(Vector3(-120.0, -30.0, -120.0), Vector3(240.0, 200.0, 240.0))
	if MOUNT_PLEASANT_BOUNDS.has_point(node.global_position):
		return true
	if zone_root != null:
		var rel_pos: Vector3 = node.global_position - zone_root.global_position
		if local_bounds.has_point(rel_pos):
			return true
	return false


func _is_legacy_filler(node: Node3D) -> bool:
	if _is_preserved_surface(node):
		return false
	for grp: String in FILLER_GROUPS:
		if node.is_in_group(grp):
			return true
	var lower_name: String = String(node.name).to_lower()
	for token: String in FILLER_NAME_TOKENS:
		if lower_name.contains(token):
			return true
	if node is MeshInstance3D:
		return _is_untextured_blockout_mesh(node as MeshInstance3D)
	return false


func _is_untextured_blockout_mesh(mi: MeshInstance3D) -> bool:
	var mesh: Mesh = mi.mesh
	if mesh == null:
		return false
	if not ((mesh is BoxMesh) or (mesh is PlaneMesh) or (mesh is QuadMesh)):
		return false
	var mat: Material = mi.get_active_material(0)
	if mat == null:
		return true
	if mat is StandardMaterial3D:
		var std: StandardMaterial3D = mat as StandardMaterial3D
		return std.albedo_texture == null and std.normal_texture == null and std.roughness_texture == null
	return false

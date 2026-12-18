# ==============================================================================
# No Way Home — LOC-08: Highlands Legacy Filler Stripper
# ------------------------------------------------------------------------------
# Strips legacy untextured blockout/placeholder meshes inside Highlands bounds
# while protecting pbr_landmark, loc08_mounted, loc08_zone_root, and road/terrain.
# ==============================================================================
class_name HighlandsFillerStripper
extends Node

signal filler_strip_completed(stripped_count: int)

const HIGHLANDS_BOUNDS: AABB = AABB(Vector3(-180.0, -20.0, -180.0), Vector3(360.0, 120.0, 360.0))
const PROTECTED_GROUPS: Array[String] = ["pbr_landmark", "loc08_mounted", "loc08_zone_root"]
const PRESERVED_SURFACE_GROUPS: Array[String] = ["road_surface", "terrain", "nav_surface"]
const FILLER_GROUPS: Array[String] = ["legacy_filler", "blockout_mesh", "placeholder_flat"]
const FILLER_NAME_TOKENS: Array[String] = [
	"filler", "blockout", "placeholder", "flat_proxy", "greybox", "graybox",
]

@export var zone_root_path: NodePath = NodePath("..")
@export var scan_root_path: NodePath = NodePath("")
@export var strip_on_ready: bool = true
@export var strip_world_collision_bodies: bool = true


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
		if strip_world_collision_bodies:
			_queue_free_orphan_collision(target)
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
		if _is_inside_highlands(n3d) and _is_legacy_filler(n3d):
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


func _is_inside_highlands(node: Node3D) -> bool:
	if HIGHLANDS_BOUNDS.has_point(node.global_position):
		return true
	if node is VisualInstance3D:
		var vis: VisualInstance3D = node as VisualInstance3D
		var world_aabb: AABB = vis.global_transform * vis.get_aabb()
		return HIGHLANDS_BOUNDS.intersects(world_aabb)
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
	var is_primitive: bool = (mesh is BoxMesh) or (mesh is PlaneMesh) or (mesh is QuadMesh)
	if not is_primitive:
		return false
	var mat: Material = mi.get_active_material(0)
	if mat == null:
		return true
	if mat is StandardMaterial3D:
		var std: StandardMaterial3D = mat as StandardMaterial3D
		return std.albedo_texture == null and std.normal_texture == null and std.roughness_texture == null
	return false


func _queue_free_orphan_collision(target: Node3D) -> void:
	var parent_node: Node = target.get_parent()
	if parent_node is StaticBody3D and not _is_protected(parent_node):
		var body: StaticBody3D = parent_node as StaticBody3D
		if (body.collision_layer & 1) != 0:
			var remaining_visuals: int = 0
			for sibling: Node in body.get_children():
				if sibling != target and sibling is VisualInstance3D:
					remaining_visuals += 1
			if remaining_visuals == 0:
				body.queue_free()

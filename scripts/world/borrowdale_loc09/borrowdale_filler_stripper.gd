# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Task:    LOC-09 | Borrowdale Legacy Filler / Blockout Stripper
# Strips placeholder blockout geometry inside Borrowdale bounds while protecting
# pbr_landmark, loc09_mounted, and loc09_zone_root subtrees.
# ==============================================================================
class_name BorrowdaleFillerStripper
extends Node

signal filler_strip_completed(stripped_count: int)

const DEFAULT_BORROWDALE_BOUNDS: AABB = AABB(Vector3(-120.0, -25.0, -260.0), Vector3(380.0, 120.0, 340.0))
const PROTECTED_GROUPS: Array[String] = ["pbr_landmark", "loc09_mounted", "loc09_zone_root"]
const PRESERVED_SURFACE_GROUPS: Array[String] = ["road_surface", "terrain", "nav_surface"]
const FILLER_GROUPS: Array[String] = ["legacy_filler", "borrowdale_filler", "blockout_mesh", "placeholder_flat"]
const FILLER_NAME_TOKENS: Array[String] = [
	"filler", "blockout", "placeholder", "greybox", "graybox", "borrowdale_proxy"
]

@export var zone_root_path: NodePath = NodePath("..")
@export var scan_root_path: NodePath = NodePath("")
@export var borrowdale_bounds: AABB = DEFAULT_BORROWDALE_BOUNDS
@export var strip_on_ready: bool = true
@export var dry_run: bool = false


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
		if not dry_run:
			target.queue_free()
		stripped_count += 1
	filler_strip_completed.emit(stripped_count)
	return stripped_count


func _resolve_scan_root() -> Node:
	if not scan_root_path.is_empty():
		var explicit: Node = get_node_or_null(scan_root_path)
		if explicit != null:
			return explicit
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
		if _is_inside_bounds(n3d) and _is_legacy_filler(n3d):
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


func _is_inside_bounds(node: Node3D) -> bool:
	if borrowdale_bounds.has_point(node.global_position):
		return true
	if node is VisualInstance3D:
		var vis: VisualInstance3D = node as VisualInstance3D
		var world_aabb: AABB = vis.global_transform * vis.get_aabb()
		return borrowdale_bounds.intersects(world_aabb)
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
	return false

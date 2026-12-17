# ==============================================================================
# File: scripts/world/cbd_loc01/cbd_filler_stripper.gd
# Project: No Way Home — Harare Open-World (Godot 4.3 Forward+)
# Task: LOC-01 | Sub-Agent: LOC01-A02 | Date: 2026-12-17
# Purpose: @tool and runtime utility that locates and strips legacy low-poly
#          CBD placeholder/filler MeshInstance3D and CSGBox3D blocks within the
#          Harare CBD bounding box once PBR landmarks mount.
# ==============================================================================
@tool
class_name CbdFillerStripper
extends Node

signal fillers_stripped(stripped_count: int, scanned_count: int, is_dry_run: bool)

@export var scan_root_path: NodePath = NodePath("../..")
@export var protected_zone_root_path: NodePath = NodePath("..")
@export var cbd_bounds: AABB = AABB(Vector3(-1250.0, -25.0, -250.0), Vector3(1800.0, 275.0, 1300.0))
@export var target_name_prefixes: PackedStringArray = PackedStringArray([
	"CBD_Filler", "FillerBlock", "Placeholder_", "Blockout_", "LegacyCBD_", "Massing_", "Greybox_"
])
@export var target_groups: PackedStringArray = PackedStringArray([
	"cbd_filler", "legacy_placeholder", "blockout_mesh"
])
@export var protected_groups: PackedStringArray = PackedStringArray([
	"pbr_landmark", "loc01_mounted", "loc01_zone_root", "keep_in_cbd"
])
@export var strip_primitive_box_meshes: bool = true
@export var strip_associated_static_bodies: bool = true
@export var dry_run: bool = false
@export var verbose_logging: bool = true
@export var run_in_editor_now: bool = false:
	set(value):
		run_in_editor_now = false
		if value and Engine.is_editor_hint():
			var _report: Dictionary = strip_cbd_fillers()


func strip_fillers_in_radius(center_world: Vector3, radius_m: float) -> Dictionary:
	var half: Vector3 = Vector3(radius_m, 150.0, radius_m)
	return strip_cbd_fillers(AABB(center_world - half, half * 2.0))


func strip_cbd_fillers(override_bounds: AABB = AABB()) -> Dictionary:
	var active_bounds: AABB = override_bounds if override_bounds.size != Vector3.ZERO else cbd_bounds
	var scan_root: Node = get_node_or_null(scan_root_path)
	var protected_root: Node = get_node_or_null(protected_zone_root_path)
	if scan_root == null:
		return {"scanned": 0, "stripped": 0, "dry_run": dry_run}

	var candidates: Array[Node] = []
	var scanned: int = 0
	var stack: Array[Node] = [scan_root]
	while not stack.is_empty():
		var current: Node = stack.pop_back() as Node
		if current == null or current == protected_root:
			continue
		if _is_protected(current):
			continue
		scanned += 1
		if _is_filler_candidate(current, active_bounds):
			candidates.append(current)
			continue
		for child: Node in current.get_children():
			stack.append(child)

	var stripped_count: int = 0
	for node: Node in candidates:
		if not dry_run:
			node.queue_free()
		stripped_count += 1

	if verbose_logging:
		print("[CbdFillerStripper] Scanned=%d Stripped=%d DryRun=%s" % [scanned, stripped_count, str(dry_run)])
	fillers_stripped.emit(stripped_count, scanned, dry_run)
	return {"scanned": scanned, "stripped": stripped_count, "dry_run": dry_run}


func _is_protected(node: Node) -> bool:
	for grp: String in protected_groups:
		if node.is_in_group(StringName(grp)):
			return true
	return false


func _is_filler_candidate(node: Node, bounds: AABB) -> bool:
	if not (node is Node3D):
		return false
	var n3d: Node3D = node as Node3D
	if not bounds.has_point(n3d.global_position):
		return false
	for grp: String in target_groups:
		if node.is_in_group(StringName(grp)):
			return true
	var n_name: String = String(node.name)
	for prefix: String in target_name_prefixes:
		if n_name.begins_with(prefix):
			return true
	if node is CSGBox3D:
		return true
	if strip_primitive_box_meshes and node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh is BoxMesh:
			return true
	return false

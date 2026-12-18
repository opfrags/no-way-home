# LOC-13: Outer Granite PBR District — Legacy Filler & Placeholder Blockout Stripper
# Removes legacy greybox/placeholder rock spheres & blockouts inside Outer Granite bounds once ZoneRoot_OuterGranite mounts.
extends Node
class_name OuterGraniteFillerStripper

@export var scan_root_path: NodePath = NodePath("../..")
@export var protected_zone_root_path: NodePath = NodePath("..")
@export var outer_granite_bounds: AABB = AABB(Vector3(-900.0, -40.0, -900.0), Vector3(1800.0, 260.0, 1800.0))
@export var target_name_prefixes: PackedStringArray = PackedStringArray([
	"OuterGranite_Filler", "Kopje_Filler", "Epworth_Filler", "Domboshava_Filler",
	"Mabvuku_Filler", "Tollgate_Filler", "FillerBlock", "Placeholder_", "Blockout_",
	"LegacyGranite_", "Greybox_"
])
@export var target_groups: PackedStringArray = PackedStringArray([
	"outer_granite_filler", "legacy_placeholder", "blockout_mesh"
])
@export var protected_groups: PackedStringArray = PackedStringArray([
	"pbr_landmark", "loc13_mounted", "loc13_zone_root"
])
@export var dry_run: bool = false


func strip_legacy_fillers() -> int:
	var scan_root: Node = get_node_or_null(scan_root_path)
	var protected_root: Node = get_node_or_null(protected_zone_root_path)
	if scan_root == null:
		return 0
	var removed := 0
	var stack: Array[Node] = [scan_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node == protected_root or _is_protected(node):
			continue
		if _is_filler_candidate(node):
			if not dry_run:
				node.queue_free()
			removed += 1
			continue
		for child in node.get_children():
			stack.append(child)
	return removed


func _is_protected(node: Node) -> bool:
	for g in protected_groups:
		if node.is_in_group(g):
			return true
	return false


func _is_filler_candidate(node: Node) -> bool:
	for g in target_groups:
		if node.is_in_group(g):
			return true
	for prefix in target_name_prefixes:
		if node.name.begins_with(prefix):
			if node is Node3D and outer_granite_bounds.has_point((node as Node3D).global_position):
				return true
	return false

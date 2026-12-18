# LOC-06: West High Density PBR District — Legacy Filler & Placeholder Blockout Stripper
# Removes legacy greybox/placeholder buildings inside Warren Park D / Highfield bounds once ZoneRoot_WestHighDensity mounts.
extends Node
class_name WestHighDensityFillerStripper

@export var scan_root_path: NodePath = NodePath("../..")
@export var protected_zone_root_path: NodePath = NodePath("..")
@export var west_high_density_bounds: AABB = AABB(Vector3(-520.0, -20.0, -520.0), Vector3(1040.0, 180.0, 1040.0))
@export var target_name_prefixes: PackedStringArray = PackedStringArray([
	"WestHighDensity_Filler", "KwaMereki_Filler", "Highfield_Filler",
	"FillerBlock", "Placeholder_", "Blockout_", "LegacyHighfield_", "Greybox_"
])
@export var target_groups: PackedStringArray = PackedStringArray([
	"west_high_density_filler", "legacy_placeholder", "blockout_mesh"
])
@export var protected_groups: PackedStringArray = PackedStringArray([
	"pbr_landmark", "loc06_mounted", "loc06_zone_root"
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
			if node is Node3D and west_high_density_bounds.has_point((node as Node3D).global_position):
				return true
	return false

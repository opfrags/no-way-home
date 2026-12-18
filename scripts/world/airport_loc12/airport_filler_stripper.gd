class_name AirportFillerStripper
extends Node
## Removes legacy greybox / placeholder filler nodes inside LOC-12 (Airport District)
## precinct bounds while preserving mounted PBR landmarks and LOC-12 authored nodes.

@export var enabled: bool = true
@export var preserve_groups: PackedStringArray = PackedStringArray([
	"pbr_landmark",
	"loc12_mounted",
	"loc12_zone_root",
	"loc12_precinct",
	"loc12_mission_anchor",
	"loc12_vehicle_anchor",
])
@export var strip_name_tokens: PackedStringArray = PackedStringArray([
	"placeholder",
	"greybox",
	"graybox",
	"blockout",
	"filler",
	"temp_box",
	"proxy_mesh",
])

var stripped_count: int = 0


func strip_within_bounds(search_root: Node, bounds: AABB) -> int:
	stripped_count = 0
	if not enabled or search_root == null:
		return 0
	var candidates: Array[Node] = []
	_collect_candidates(search_root, bounds, candidates)
	for node in candidates:
		if is_instance_valid(node):
			node.queue_free()
			stripped_count += 1
	return stripped_count


func _collect_candidates(node: Node, bounds: AABB, out: Array[Node]) -> void:
	if _is_preserved(node):
		return
	if node is Node3D:
		var n3d := node as Node3D
		var lower_name := n3d.name.to_lower()
		if _matches_strip_token(lower_name):
			if bounds.size == Vector3.ZERO or bounds.has_point(n3d.global_position):
				out.append(n3d)
				return
	for child in node.get_children():
		_collect_candidates(child, bounds, out)


func _is_preserved(node: Node) -> bool:
	for grp in preserve_groups:
		if node.is_in_group(grp):
			return true
	return false


func _matches_strip_token(lower_name: String) -> bool:
	for tok in strip_name_tokens:
		if lower_name.contains(tok):
			return true
	return false

extends Node3D
## =============================================================================
## No Way Home — HararePropSpawner (MAP-13 Modular Prop Kit Placement Helper)
## -----------------------------------------------------------------------------
## Deterministic, strictly-typed helper node for scattering or chaining modular
## Harare street furniture, signage, walls, and flora props along world-space
## road polylines or closed lot boundaries.
##
## Required node hierarchy:
##   HararePropSpawner (Node3D, THIS SCRIPT)
##     [optional target container node referenced via `target_container_path`]
##
## Exported parameters:
##   target_container_path — NodePath to the parent Node3D that receives spawned
##                           props (resolved in _ready via get_node_or_null;
##                           defaults to `self` when empty or unresolved).
##   default_seed          — Deterministic RNG seed used when an options dict
##                           omits `"seed"`.
##   default_spacing_m     — Default metre interval along polylines.
##   default_setback_m     — Default lateral setback from road centreline (+right).
##   default_y_offset_m    — Default vertical datum offset (ground is y = 0).
##
## Extension notes for other agents:
##   - Call `place_along_polyline()` for streetlamps, jacarandas, palms, street
##     signs, or vendor stalls along OSM road polylines from `HarareGeo.path_to_world()`.
##   - Call `place_along_lot_boundary()` or `place_segment_chain()` to wrap
##     residential/commercial stands in `durawall_segment.tscn` (4.0 m) and
##     `sliding_gate.tscn` (4.5 m).
##   - All streetlights register in group `"harare_streetlights"` so a future
##     day/night or ZESA load-shedding controller can toggle their `OmniLight3D`
##     children without modifying prop scenes.
## =============================================================================

class_name HararePropSpawner

const PROP_BASE_DIR: String = "res://scenes/props/harare/"

const PROP_PATHS: Dictionary = {
	"jacaranda_tree": "res://scenes/props/harare/jacaranda_tree.tscn",
	"palm_tree": "res://scenes/props/harare/palm_tree.tscn",
	"durawall_segment": "res://scenes/props/harare/durawall_segment.tscn",
	"sliding_gate": "res://scenes/props/harare/sliding_gate.tscn",
	"streetlight_pole": "res://scenes/props/harare/streetlight_pole.tscn",
	"street_sign": "res://scenes/props/harare/street_sign.tscn",
	"kombi_shelter": "res://scenes/props/harare/kombi_shelter.tscn",
	"vendor_stall": "res://scenes/props/harare/vendor_stall.tscn",
	"zesa_transformer": "res://scenes/props/harare/zesa_transformer.tscn",
}

@export var target_container_path: NodePath = NodePath("")
@export var default_seed: int = 19800418
@export var default_spacing_m: float = 18.0
@export var default_setback_m: float = 5.5
@export var default_y_offset_m: float = 0.0

var _target_container: Node3D = null
var _spawned_nodes: Array[Node3D] = []


func _ready() -> void:
	_resolve_target_container()


func _resolve_target_container() -> Node3D:
	if target_container_path != NodePath(""):
		var resolved: Node = get_node_or_null(target_container_path)
		if resolved is Node3D:
			_target_container = resolved as Node3D
			return _target_container
	_target_container = self
	return _target_container


func get_target_container() -> Node3D:
	if _target_container == null or not is_instance_valid(_target_container):
		return _resolve_target_container()
	return _target_container


static func get_prop_scene_path(prop_key: String) -> String:
	if PROP_PATHS.has(prop_key):
		return String(PROP_PATHS[prop_key])
	return ""


static func load_prop_scene(prop_key: String) -> PackedScene:
	var path: String = get_prop_scene_path(prop_key)
	if path == "" or not ResourceLoader.exists(path):
		push_warning("HararePropSpawner: unknown or missing prop key '%s'" % prop_key)
		return null
	var res: Resource = ResourceLoader.load(path)
	if res is PackedScene:
		return res as PackedScene
	return null


func place_single(
	prop_scene: PackedScene,
	world_pos: Vector3,
	yaw_rad: float = 0.0,
	uniform_scale: float = 1.0,
	parent_override: Node3D = null
) -> Node3D:
	if prop_scene == null:
		return null
	var parent_node: Node3D = parent_override if parent_override != null else get_target_container()
	var instance: Node = prop_scene.instantiate()
	if not (instance is Node3D):
		instance.queue_free()
		push_warning("HararePropSpawner: prop scene root is not Node3D")
		return null
	var prop_node: Node3D = instance as Node3D
	parent_node.add_child(prop_node)
	prop_node.position = world_pos
	prop_node.rotation = Vector3(0.0, yaw_rad, 0.0)
	if not is_equal_approx(uniform_scale, 1.0):
		prop_node.scale = Vector3.ONE * uniform_scale
	_spawned_nodes.append(prop_node)
	return prop_node


func place_along_polyline(
	prop_scene: PackedScene,
	polyline: PackedVector3Array,
	options: Dictionary = {}
) -> Array[Node3D]:
	var placed: Array[Node3D] = []
	if prop_scene == null or polyline.size() < 2:
		return placed

	var seed_val: int = int(options.get("seed", default_seed))
	var spacing_m: float = maxf(0.5, float(options.get("spacing_m", default_spacing_m)))
	var spacing_jitter_m: float = maxf(0.0, float(options.get("spacing_jitter_m", 0.0)))
	var setback_m: float = float(options.get("setback_m", default_setback_m))
	var base_side: float = -1.0 if float(options.get("side", 1.0)) < 0.0 else 1.0
	var both_sides: bool = bool(options.get("both_sides", false))
	var alternate_sides: bool = bool(options.get("alternate_sides", false))
	var start_margin_m: float = maxf(0.0, float(options.get("start_margin_m", 4.0)))
	var end_margin_m: float = maxf(0.0, float(options.get("end_margin_m", 4.0)))
	var align_to_tangent: bool = bool(options.get("align_to_tangent", true))
	var face_road: bool = bool(options.get("face_road", false))
	var yaw_offset_rad: float = float(options.get("yaw_offset_rad", 0.0))
	var yaw_jitter_rad: float = maxf(0.0, float(options.get("yaw_jitter_rad", 0.0)))
	var scale_min: float = maxf(0.1, float(options.get("scale_min", 1.0)))
	var scale_max: float = maxf(scale_min, float(options.get("scale_max", scale_min)))
	var spawn_prob: float = clampf(float(options.get("spawn_probability", 1.0)), 0.0, 1.0)
	var y_offset_m: float = float(options.get("y_offset_m", default_y_offset_m))
	var parent_override: Node3D = null
	var parent_variant: Variant = options.get("parent", null)
	if parent_variant is Node3D:
		parent_override = parent_variant as Node3D

	var total_len: float = _polyline_length_xz(polyline)
	if total_len <= start_margin_m + end_margin_m:
		return placed

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	var dist: float = start_margin_m
	var max_dist: float = total_len - end_margin_m
	var step_index: int = 0

	while dist <= max_dist + 0.001:
		var jittered_dist: float = clampf(
			dist + rng.randf_range(-spacing_jitter_m, spacing_jitter_m),
			start_margin_m,
			max_dist
		)
		var sample: Dictionary = _sample_polyline(polyline, jittered_dist)
		var pos: Vector3 = sample["pos"] as Vector3
		var tangent: Vector3 = sample["tangent"] as Vector3
		var right_vec: Vector3 = Vector3(-tangent.z, 0.0, tangent.x).normalized()

		var sides: PackedFloat32Array = PackedFloat32Array()
		if both_sides:
			sides.append(1.0)
			sides.append(-1.0)
		elif alternate_sides:
			sides.append(base_side if (step_index % 2) == 0 else -base_side)
		else:
			sides.append(base_side)

		for side_sign: float in sides:
			if spawn_prob < 1.0 and rng.randf() > spawn_prob:
				continue
			var spawn_pos: Vector3 = pos + right_vec * (setback_m * side_sign)
			spawn_pos.y += y_offset_m

			var yaw: float = yaw_offset_rad
			if align_to_tangent:
				if face_road:
					var to_road: Vector3 = (-right_vec * side_sign).normalized()
					yaw = atan2(-to_road.x, -to_road.z) + yaw_offset_rad
				else:
					yaw = atan2(-tangent.x, -tangent.z) + yaw_offset_rad
			if yaw_jitter_rad > 0.0:
				yaw += rng.randf_range(-yaw_jitter_rad, yaw_jitter_rad)

			var uniform_scale: float = rng.randf_range(scale_min, scale_max)
			var node: Node3D = place_single(
				prop_scene,
				spawn_pos,
				yaw,
				uniform_scale,
				parent_override
			)
			if node != null:
				placed.append(node)

		dist += spacing_m
		step_index += 1

	return placed


func place_along_lot_boundary(
	prop_scene: PackedScene,
	boundary: PackedVector3Array,
	options: Dictionary = {}
) -> Array[Node3D]:
	if boundary.size() < 3:
		return []
	var closed: PackedVector3Array = _close_polyline(boundary)
	var merged_opts: Dictionary = options.duplicate()
	if not merged_opts.has("start_margin_m"):
		merged_opts["start_margin_m"] = 0.0
	if not merged_opts.has("end_margin_m"):
		merged_opts["end_margin_m"] = 0.0
	if not merged_opts.has("setback_m"):
		merged_opts["setback_m"] = 0.0
	return place_along_polyline(prop_scene, closed, merged_opts)


func place_segment_chain(
	segment_scene: PackedScene,
	polyline: PackedVector3Array,
	segment_length_m: float = 4.0,
	closed_loop: bool = false,
	lateral_offset_m: float = 0.0,
	y_offset_m: float = 0.0,
	parent_override: Node3D = null
) -> Array[Node3D]:
	var placed: Array[Node3D] = []
	if segment_scene == null or polyline.size() < 2 or segment_length_m <= 0.05:
		return placed

	var pts: PackedVector3Array = _close_polyline(polyline) if closed_loop else polyline
	for i: int in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var delta: Vector3 = b - a
		var horiz: Vector3 = Vector3(delta.x, 0.0, delta.z)
		var edge_len: float = horiz.length()
		if edge_len < segment_length_m * 0.5:
			continue

		var tangent: Vector3 = horiz / edge_len
		var right_vec: Vector3 = Vector3(-tangent.z, 0.0, tangent.x).normalized()
		var yaw: float = atan2(-tangent.z, tangent.x)
		var count: int = int(floor(edge_len / segment_length_m))
		var remainder_pad: float = (edge_len - float(count) * segment_length_m) * 0.5

		for s: int in range(count):
			var center_dist: float = remainder_pad + (float(s) + 0.5) * segment_length_m
			var t: float = center_dist / edge_len
			var pos: Vector3 = a.lerp(b, t) + right_vec * lateral_offset_m
			pos.y += y_offset_m
			var node: Node3D = place_single(segment_scene, pos, yaw, 1.0, parent_override)
			if node != null:
				placed.append(node)

	return placed


func clear_spawned() -> void:
	for node: Node3D in _spawned_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_spawned_nodes.clear()


func get_spawned_count() -> int:
	var count: int = 0
	for node: Node3D in _spawned_nodes:
		if is_instance_valid(node):
			count += 1
	return count


static func _close_polyline(pts: PackedVector3Array) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in pts:
		out.append(p)
	if out.size() >= 2 and out[0].distance_to(out[out.size() - 1]) > 0.01:
		out.append(out[0])
	return out


static func _polyline_length_xz(pts: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in range(pts.size() - 1):
		var dx: float = pts[i + 1].x - pts[i].x
		var dz: float = pts[i + 1].z - pts[i].z
		total += sqrt(dx * dx + dz * dz)
	return total


static func _sample_polyline(pts: PackedVector3Array, target_dist: float) -> Dictionary:
	var traversed: float = 0.0
	for i: int in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var dx: float = b.x - a.x
		var dz: float = b.z - a.z
		var seg_len: float = sqrt(dx * dx + dz * dz)
		if seg_len < 0.0001:
			continue
		if traversed + seg_len >= target_dist or i == pts.size() - 2:
			var t: float = clampf((target_dist - traversed) / seg_len, 0.0, 1.0)
			var pos: Vector3 = a.lerp(b, t)
			var tangent: Vector3 = Vector3(dx / seg_len, 0.0, dz / seg_len)
			return {"pos": pos, "tangent": tangent}
		traversed += seg_len
	return {"pos": pts[pts.size() - 1], "tangent": Vector3(0.0, 0.0, -1.0)}

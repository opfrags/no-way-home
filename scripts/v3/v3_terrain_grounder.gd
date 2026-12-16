extends Node3D
class_name V3TerrainGrounder
## =============================================================================
## No Way Home (V3) — V3TerrainGrounder
## -----------------------------------------------------------------------------
## Unified measured-terrain loader, terrain-conforming road draper, procedural
## PBR texturing pass, and ground-snapping service for Harare V3.
##
## Key V3 guarantees (fixing Game V2 issues):
##   1. Measured Terrain + Carved Fallback:
##      Loads res://preview/map78/fixtures, res://map_demo_terrain/, and
##      res://map_bluff_apron/ when present via ResourceLoader.exists() /
##      FileAccess.file_exists() (zero hard dependencies), and carves their
##      coverage rects out of a 40 km x 32 km textured Harare highveld ground
##      plane with StaticBody3D collision so players never fall through.
##   2. Terrain-Conforming Roads (No Floating Flat Planes):
##      Subdivides road ribbons every 8-12 m (default 10 m) and samples
##      get_ground_height(x, z) for EVERY left and right vertex, placing road
##      surfaces +0.06 m above terrain with cached matte asphalt PBR textures
##      and render_priority bias to prevent z-fighting.
##   3. Texture Everything + Performance Optimization:
##      apply_pbr_textures_recursive(root) assigns cached triplanar procedural
##      PBR materials (albedo + normal + roughness, roughness >= 0.72,
##      metallic = 0.0, zero bare grey/white surfaces) and applies sensible
##      visibility_range_end LOD culling for smooth 60 FPS laptop performance.
## ==============================================================================

signal terrain_ready(summary: Dictionary)

const TERRAIN_GROUP: StringName = &"v3_terrain_ground"
const SAFETY_FLOOR_GROUP: StringName = &"v3_safety_floor"

const RAYCAST_TOP_Y: float = 600.0
const RAYCAST_BOTTOM_Y: float = -250.0
const MAX_RAYCAST_STEPS: int = 12
const SAFETY_FLOOR_Y: float = -180.0

const DEFAULT_ROAD_SEGMENT_M: float = 10.0
const DEFAULT_ROAD_OFFSET_Y: float = 0.06
const DEFAULT_MARKING_OFFSET_Y: float = 0.075

const VISIBILITY_TERRAIN_M: float = 2200.0
const VISIBILITY_ROAD_M: float = 1600.0
const VISIBILITY_BUILDING_M: float = 1200.0
const VISIBILITY_PROP_M: float = 360.0

## Provider descriptors tried in order; missing paths are skipped cleanly.
const MEASURED_TERRAIN_SOURCES: Array[Dictionary] = [
	{
		"id": "map78_base",
		"script_paths": [
			"res://preview/map78/registered_terrain.gd",
			"res://map_demo_terrain/registered_terrain.gd",
			"res://map_bluff_apron/registered_terrain.gd",
		],
		"source_dir": "res://preview/map78/fixtures",
		"manifest": "assembly_terrain.json",
	},
	{
		"id": "map_demo_terrain",
		"script_paths": [
			"res://map_demo_terrain/registered_terrain.gd",
			"res://map_bluff_apron/registered_terrain.gd",
			"res://preview/map78/registered_terrain.gd",
		],
		"source_dir": "res://map_demo_terrain/fixtures",
		"manifest": "additions.json",
	},
	{
		"id": "map_bluff_apron",
		"script_paths": [
			"res://map_bluff_apron/registered_terrain.gd",
			"res://map_demo_terrain/registered_terrain.gd",
			"res://preview/map78/registered_terrain.gd",
		],
		"source_dir": "res://map_bluff_apron/fixtures",
		"manifest": "terrain.json",
	},
]

@export var auto_build_on_ready: bool = true
@export var terrain_collision_mask: int = 1
@export var fallback_ground_y: float = 0.0
@export var fallback_extent: Vector2 = Vector2(40000.0, 32000.0)
@export var fallback_center: Vector2 = Vector2(-6000.0, -5000.0)
@export var enable_safety_catch_floor: bool = true

var _measured_providers: Array[Node3D] = []
var _coverage_rects: Array[Rect2] = []
var _fallback_root: Node3D = null
var _measured_root: Node3D = null
var _safety_floor: StaticBody3D = null
var _material_cache: Dictionary = {}
var _is_built: bool = false
var _last_summary: Dictionary = {}


func _ready() -> void:
	if auto_build_on_ready and not _is_built:
		build_terrain()


## Builds all available measured terrain chunks and the textured Harare fallback
## ground plane. Safe to call explicitly before spawning districts or player.
func build_terrain() -> Dictionary:
	_clear_terrain()

	_measured_root = Node3D.new()
	_measured_root.name = "MeasuredTerrainChunks"
	add_child(_measured_root)

	_fallback_root = Node3D.new()
	_fallback_root.name = "HarareFallbackGround"
	add_child(_fallback_root)

	var loaded_sources: PackedStringArray = PackedStringArray()
	var total_measured_tiles: int = 0

	for src: Dictionary in MEASURED_TERRAIN_SOURCES:
		var provider: Node3D = _try_load_measured_provider(src)
		if provider == null:
			continue
		_measured_root.add_child(provider)
		_measured_providers.append(provider)
		_tag_terrain_bodies(provider)

		var rects: Array[Rect2] = _extract_coverage_rects(provider)
		_coverage_rects.append_array(rects)
		total_measured_tiles += rects.size()
		loaded_sources.append(str(src.get("id", "unknown")))

	# Ensure every measured terrain mesh receives cached matte Harare PBR terrain texture + LOD.
	apply_pbr_textures_recursive(_measured_root, "terrain")

	var fallback_tiles: int = _build_textured_fallback_ground()
	if enable_safety_catch_floor:
		_build_safety_catch_floor()

	_is_built = true
	_last_summary = {
		"loaded_sources": loaded_sources,
		"measured_providers": _measured_providers.size(),
		"measured_tiles": total_measured_tiles,
		"fallback_tiles": fallback_tiles,
		"fallback_ground_y": fallback_ground_y,
		"cached_materials": _material_cache.size(),
	}
	terrain_ready.emit(_last_summary)
	return _last_summary


func get_summary() -> Dictionary:
	return _last_summary.duplicate(true)


func get_coverage_rects() -> Array[Rect2]:
	return _coverage_rects.duplicate()


func has_measured_coverage(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for rect: Rect2 in _coverage_rects:
		if rect.has_point(p):
			return true
	return false


## Returns the walkable terrain height at global (x, z).
## Uses a vertical physics raycast against terrain/ground layers first, then
## falls back to analytical height sampling on loaded measured chunks, and
## finally returns `fallback_ground_y` (0.0) so callers always get a finite Y.
func get_ground_height(x: float, z: float, terrain_only: bool = true) -> float:
	if is_inside_tree():
		var world_3d: World3D = get_world_3d()
		if world_3d != null and world_3d.direct_space_state != null:
			var ray_y: float = _raycast_ground_y(world_3d.direct_space_state, x, z, terrain_only)
			if is_finite(ray_y):
				return ray_y

	var analytical_y: float = sample_measured_height(x, z)
	if is_finite(analytical_y):
		return analytical_y

	return fallback_ground_y


## Samples loaded measured terrain providers analytically without requiring
## a physics tick. Returns NAN outside measured chunk coverage.
func sample_measured_height(x: float, z: float) -> float:
	var world_xz := Vector2(x, z)
	for provider: Node3D in _measured_providers:
		if not is_instance_valid(provider):
			continue
		if provider.has_method("sample_height"):
			var h: Variant = provider.call("sample_height", world_xz)
			if typeof(h) == TYPE_FLOAT or typeof(h) == TYPE_INT:
				var hf: float = float(h)
				if is_finite(hf):
					return hf
	return NAN


## Computes a safe world-space spawn/teleport position on walkable ground.
func get_safe_spawn_position(x: float, z: float, clearance_y: float = 0.25) -> Vector3:
	var y: float = get_ground_height(x, z, true)
	return Vector3(x, y + clearance_y, z)


## Grounds a Node3D (building, landmark, prop, or district root) flush onto the
## terrain using its visual bounding box so nothing floats or sinks.
## Returns the resolved terrain height applied to the node.
func ground_node_to_terrain(
	node: Node3D,
	sink_offset: float = 0.0,
	sample_footprint: bool = true
) -> float:
	if not is_instance_valid(node):
		return fallback_ground_y

	var world_aabb: Dictionary = _compute_world_aabb(node)
	var has_bounds: bool = bool(world_aabb.get("valid", false))

	if not has_bounds:
		var pos: Vector3 = node.global_position
		var y: float = get_ground_height(pos.x, pos.z, true)
		node.global_position = Vector3(pos.x, y - sink_offset, pos.z)
		return y

	var box: AABB = world_aabb["aabb"] as AABB
	var center: Vector3 = box.get_center()
	var target_y: float = get_ground_height(center.x, center.z, true)

	if sample_footprint and (box.size.x > 2.0 or box.size.z > 2.0):
		var min_x: float = box.position.x
		var max_x: float = box.position.x + box.size.x
		var min_z: float = box.position.z
		var max_z: float = box.position.z + box.size.z
		var corners: Array[Vector2] = [
			Vector2(min_x, min_z),
			Vector2(max_x, min_z),
			Vector2(min_x, max_z),
			Vector2(max_x, max_z),
		]
		for c: Vector2 in corners:
			var cy: float = get_ground_height(c.x, c.y, true)
			if is_finite(cy):
				target_y = minf(target_y, cy)

	var current_bottom_y: float = box.position.y
	var delta_y: float = +target_y - sink_offset - current_bottom_y
	var new_pos: Vector3 = node.global_position
	new_pos.y += delta_y
	node.global_position = new_pos
	return target_y


## Grounds all direct Node3D children of `container` (skipping cameras, lights,
## and terrain nodes). Returns the number of grounded children.
func ground_children_to_terrain(
	container: Node3D,
	sink_offset: float = 0.0,
	sample_footprint: bool = true
) -> int:
	if not is_instance_valid(container):
		return 0
	var count: int = 0
	for child: Node in container.get_children():
		if not (child is Node3D):
			continue
		if child is Camera3D or child is Light3D or child is V3TerrainGrounder:
			continue
		if child.is_in_group(TERRAIN_GROUP):
			continue
		ground_node_to_terrain(child as Node3D, sink_offset, sample_footprint)
		count += 1
	return count


# =============================================================================
# TERRAIN-CONFORMING ROAD GENERATOR & DRAPER (V2 FIX #1)
# =============================================================================

## Builds a batched terrain-conforming road network from an array of road dicts:
##   [{"name": String, "width": float, "points": Array[Vector2]}, ...]
## Every ribbon is subdivided into segments every `segment_length_m` (clamped
## 8-12 m by default) and samples get_ground_height(x, z) for EVERY left and
## right vertex, placing the surface cleanly +0.06 m above terrain with matte
## asphalt PBR textures and lane markings.
func build_draped_road_network(
	roads: Array[Dictionary],
	segment_length_m: float = DEFAULT_ROAD_SEGMENT_M,
	surface_offset_y: float = DEFAULT_ROAD_OFFSET_Y,
	marking_offset_y: float = DEFAULT_MARKING_OFFSET_Y
) -> Dictionary:
	var step_m: float = clampf(segment_length_m, 8.0, 12.0)
	var asphalt_st := SurfaceTool.new()
	asphalt_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var marking_st := SurfaceTool.new()
	marking_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segment_count: int = 0
	for road: Dictionary in roads:
		var width: float = float(road.get("width", 12.0))
		var pts: Array = road.get("points", [])
		segment_count += _append_draped_road_to_surfaces(
			asphalt_st,
			marking_st,
			pts,
			width,
			step_m,
			surface_offset_y,
			marking_offset_y
		)

	var holder := Node3D.new()
	holder.name = "DrapedRoadNetwork"

	if segment_count > 0:
		asphalt_st.index()
		asphalt_st.generate_normals()
		var road_mesh := MeshInstance3D.new()
		road_mesh.name = "HarareDrapedAsphalt"
		road_mesh.mesh = asphalt_st.commit()
		road_mesh.material_override = get_cached_pbr_material("road_asphalt")
		road_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road_mesh.visibility_range_end = VISIBILITY_ROAD_M
		holder.add_child(road_mesh)

		marking_st.index()
		marking_st.generate_normals()
		var mark_mesh := MeshInstance3D.new()
		mark_mesh.name = "HarareDrapedMarkings"
		mark_mesh.mesh = marking_st.commit()
		mark_mesh.material_override = get_cached_pbr_material("road_marking")
		mark_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark_mesh.visibility_range_end = VISIBILITY_ROAD_M * 0.75
		holder.add_child(mark_mesh)

	return {"node": holder, "segments": segment_count}


## Drapes any existing flat road MeshInstance3D nodes under `root` onto the
## measured terrain height (sampling every vertex's world XZ -> ground_y + offset)
## and assigns cached matte asphalt PBR material. Returns the number of draped meshes.
func drape_existing_road_meshes(root: Node, height_offset: float = DEFAULT_ROAD_OFFSET_Y) -> int:
	if not is_instance_valid(root):
		return 0
	var draped: int = 0
	var stack: Array[Node] = [root]

	while not stack.is_empty():
		var current: Node = stack.pop_back()
		for child: Node in current.get_children():
			stack.append(child)

		if not (current is MeshInstance3D):
			continue
		var mi: MeshInstance3D = current as MeshInstance3D
		if mi.mesh == null or not _is_road_mesh_name(mi.name):
			continue
		if mi.get_meta("v3_road_draped", false):
			continue

		var new_mesh := ArrayMesh.new()
		var xf: Transform3D = mi.global_transform
		var inv_xf: Transform3D = xf.affine_inverse()
		var rebuilt_any: bool = false

		for surf_idx: int in range(mi.mesh.get_surface_count()):
			var arrays: Array = mi.mesh.surface_get_arrays(surf_idx)
			if arrays.is_empty():
				continue
			var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
			if not (verts is PackedVector3Array):
				continue
			var v_arr: PackedVector3Array = (verts as PackedVector3Array).duplicate()
			for i: int in range(v_arr.size()):
				var world_v: Vector3 = xf * v_arr[i]
				var gy: float = get_ground_height(world_v.x, world_v.z, true)
				world_v.y = gy + height_offset
				v_arr[i] = inv_xf * world_v
			arrays[Mesh.ARRAY_VERTEX] = v_arr
			new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			rebuilt_any = true

		if rebuilt_any:
			mi.mesh = new_mesh
			mi.material_override = get_cached_pbr_material("road_asphalt")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = VISIBILITY_ROAD_M
			mi.set_meta("v3_road_draped", true)
			draped += 1

	return draped


func _append_draped_road_to_surfaces(
	asphalt_st: SurfaceTool,
	marking_st: SurfaceTool,
	pts: Array,
	width: float,
	step_m: float,
	surface_offset_y: float,
	marking_offset_y: float
) -> int:
	var segs: int = 0
	var hw: float = width * 0.5
	var mw: float = 0.14

	for i: int in range(pts.size() - 1):
		var a2: Vector2 = pts[i] as Vector2
		var b2: Vector2 = pts[i + 1] as Vector2
		var total_len: float = a2.distance_to(b2)
		if total_len < 0.5:
			continue

		var steps: int = maxi(1, int(ceil(total_len / step_m)))
		var dir2: Vector2 = (b2 - a2).normalized()
		var right2 := Vector2(-dir2.y, dir2.x)

		# Pre-sample left, center, and right edge heights at every station so
		# cross-slopes conform smoothly with zero floating edges or seams.
		var left_pts: PackedVector3Array = PackedVector3Array()
		var right_pts: PackedVector3Array = PackedVector3Array()
		var mark_left: PackedVector3Array = PackedVector3Array()
		var mark_right: PackedVector3Array = PackedVector3Array()

		for s: int in range(steps + 1):
			var t: float = float(s) / float(steps)
			var c2: Vector2 = a2.lerp(b2, t)
			var l2: Vector2 = c2 - right2 * hw
			var r2: Vector2 = c2 + right2 * hw
			var ml2: Vector2 = c2 - right2 * mw
			var mr2: Vector2 = c2 + right2 * mw

			var ly: float = get_ground_height(l2.x, l2.y, true) + surface_offset_y
			var ry: float = get_ground_height(r2.x, r2.y, true) + surface_offset_y
			var cy: float = get_ground_height(c2.x, c2.y, true)
			var mly: float = maxf(cy, (ly + ry) * 0.5 - surface_offset_y) + marking_offset_y
			var mry: float = mly

			left_pts.append(Vector3(l2.x, ly, l2.y))
			right_pts.append(Vector3(r2.x, ry, r2.y))
			mark_left.append(Vector3(ml2.x, mly, ml2.y))
			mark_right.append(Vector3(mr2.x, mry, mr2.y))

		for s: int in range(steps):
			_add_ribbon_quad(
				asphalt_st,
				left_pts[s],
				right_pts[s],
				right_pts[s + 1],
				left_pts[s + 1]
			)
			# Dashed center line (every other segment) for authentic Harare roads.
			if s % 2 == 0:
				_add_ribbon_quad(
					marking_st,
					mark_left[s],
					mark_right[s],
					mark_right[s + 1],
					mark_left[s + 1]
				)
			segs += 1

	return segs


func _add_ribbon_quad(
	st: SurfaceTool,
	bl: Vector3,
	br: Vector3,
	tr: Vector3,
	tl: Vector3
) -> void:
	_add_upward_tri(st, bl, br, tr)
	_add_upward_tri(st, bl, tr, tl)


func _add_upward_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	if (b - a).cross(c - a).y > 0.0:
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(b)
		st.add_vertex(c)


# =============================================================================
# SHARED PBR TEXTURING & LOD OPTIMIZATION (V2 FIXES #2 & #3)
# =============================================================================

## Recursively walks `root` and ensures EVERY terrain chunk, ground surface,
## road, sidewalk, and untextured building/prop mesh receives a cached matte
## triplanar procedural PBR material (albedo + normal + roughness, roughness >= 0.72,
## metallic = 0.0 — zero bare grey/white surfaces and zero per-mesh material bloat),
## plus sensible visibility_range_end LOD culling for smooth 60 FPS performance.
func apply_pbr_textures_recursive(root: Node, force_category: String = "") -> int:
	if not is_instance_valid(root):
		return 0

	var updated: int = 0
	var stack: Array[Node] = [root]

	while not stack.is_empty():
		var current: Node = stack.pop_back()
		for child: Node in current.get_children():
			stack.append(child)

		if not (current is MeshInstance3D):
			continue

		var mi: MeshInstance3D = current as MeshInstance3D
		if mi.mesh == null:
			continue

		var cat: String = force_category if not force_category.is_empty() else _classify_mesh_category(mi)
		_apply_lod_culling(mi, cat)

		if _mesh_needs_pbr_texture(mi):
			mi.material_override = get_cached_pbr_material(_resolve_material_key(cat, mi.name))
			updated += 1
		else:
			_enforce_matte_limits_if_needed(mi)

	return updated


## Returns a cached, shared StandardMaterial3D with triplanar procedural PBR
## textures (albedo + normal + roughness, roughness >= 0.72, metallic = 0.0).
func get_cached_pbr_material(material_key: String) -> StandardMaterial3D:
	if _material_cache.has(material_key):
		return _material_cache[material_key] as StandardMaterial3D

	var mat: StandardMaterial3D
	match material_key:
		"terrain":
			mat = _build_triplanar_pbr_material(
				Color(0.46, 0.39, 0.28, 1.0),
				PackedColorArray([
					Color(0.35, 0.25, 0.17, 1.0), # Harare red-earth soil
					Color(0.45, 0.38, 0.24, 1.0), # Highveld ochre dust
					Color(0.33, 0.40, 0.22, 1.0), # Dry veldt savanna grass
					Color(0.50, 0.41, 0.28, 1.0), # Sun-baked earth
				]),
				0.92,
				0.014,
				0.030,
				1.1,
				0
			)
		"road_asphalt":
			mat = _build_triplanar_pbr_material(
				Color(0.18, 0.18, 0.19, 1.0),
				PackedColorArray([
					Color(0.12, 0.12, 0.13, 1.0),
					Color(0.17, 0.17, 0.18, 1.0),
					Color(0.22, 0.21, 0.21, 1.0),
					Color(0.15, 0.15, 0.16, 1.0),
				]),
				0.88,
				0.18,
				0.085,
				1.35,
				1
			)
		"road_marking":
			mat = _build_triplanar_pbr_material(
				Color(0.88, 0.80, 0.44, 1.0),
				PackedColorArray([
					Color(0.80, 0.72, 0.38, 1.0),
					Color(0.90, 0.83, 0.48, 1.0),
					Color(0.84, 0.76, 0.42, 1.0),
					Color(0.92, 0.86, 0.54, 1.0),
				]),
				0.82,
				0.25,
				0.09,
				0.4,
				2
			)
		"sidewalk":
			mat = _build_triplanar_pbr_material(
				Color(0.56, 0.52, 0.46, 1.0),
				PackedColorArray([
					Color(0.48, 0.45, 0.40, 1.0),
					Color(0.56, 0.52, 0.46, 1.0),
					Color(0.62, 0.58, 0.52, 1.0),
					Color(0.51, 0.48, 0.42, 1.0),
				]),
				0.86,
				0.12,
				0.06,
				0.9,
				0
			)
		"building_concrete":
			mat = _build_triplanar_pbr_material(
				Color(0.72, 0.67, 0.59, 1.0),
				PackedColorArray([
					Color(0.64, 0.60, 0.53, 1.0),
					Color(0.73, 0.68, 0.60, 1.0),
					Color(0.78, 0.73, 0.65, 1.0),
					Color(0.67, 0.62, 0.55, 1.0),
				]),
				0.84,
				0.10,
				0.055,
				0.8,
				0
			)
		"building_plaster":
			mat = _build_triplanar_pbr_material(
				Color(0.78, 0.70, 0.57, 1.0),
				PackedColorArray([
					Color(0.71, 0.62, 0.49, 1.0),
					Color(0.79, 0.71, 0.58, 1.0),
					Color(0.83, 0.75, 0.62, 1.0),
					Color(0.74, 0.65, 0.52, 1.0),
				]),
				0.80,
				0.09,
				0.045,
				0.65,
				0
			)
		"building_brick":
			mat = _build_triplanar_pbr_material(
				Color(0.62, 0.36, 0.26, 1.0),
				PackedColorArray([
					Color(0.52, 0.28, 0.20, 1.0),
					Color(0.64, 0.38, 0.27, 1.0),
					Color(0.69, 0.43, 0.31, 1.0),
					Color(0.56, 0.32, 0.23, 1.0),
				]),
				0.86,
				0.16,
				0.075,
				1.2,
				0
			)
		"building_roof":
			mat = _build_triplanar_pbr_material(
				Color(0.40, 0.35, 0.32, 1.0),
				PackedColorArray([
					Color(0.34, 0.30, 0.27, 1.0),
					Color(0.42, 0.37, 0.33, 1.0),
					Color(0.47, 0.40, 0.35, 1.0),
					Color(0.37, 0.32, 0.29, 1.0),
				]),
				0.82,
				0.14,
				0.065,
				0.85,
				0
			)
		_:
			mat = _build_triplanar_pbr_material(
				Color(0.68, 0.62, 0.52, 1.0),
				PackedColorArray([
					Color(0.58, 0.53, 0.45, 1.0),
					Color(0.68, 0.62, 0.52, 1.0),
					Color(0.74, 0.68, 0.58, 1.0),
					Color(0.62, 0.56, 0.48, 1.0),
				]),
				0.82,
				0.11,
				0.055,
				0.75,
				0
			)

	_material_cache[material_key] = mat
	return mat


func _build_triplanar_pbr_material(
	base_tint: Color,
	ramp_colors: PackedColorArray,
	roughness_val: float,
	triplanar_scale: float,
	noise_freq: float,
	bump_strength: float,
	render_prio: int
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = base_tint
	mat.roughness = clampf(roughness_val, 0.72, 1.0)
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.render_priority = render_prio

	if DisplayServer.get_name() != "headless":
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = noise_freq
		noise.fractal_octaves = 3

		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.70, 1.0])
		gradient.colors = ramp_colors

		var albedo_tex := NoiseTexture2D.new()
		albedo_tex.width = 256
		albedo_tex.height = 256
		albedo_tex.seamless = true
		albedo_tex.noise = noise
		albedo_tex.color_ramp = gradient

		var normal_tex := NoiseTexture2D.new()
		normal_tex.width = 256
		normal_tex.height = 256
		normal_tex.seamless = true
		normal_tex.as_normal_map = true
		normal_tex.bump_strength = bump_strength
		normal_tex.noise = noise

		var rough_grad := Gradient.new()
		rough_grad.offsets = PackedFloat32Array([0.0, 1.0])
		var low_r: float = clampf(roughness_val - 0.06, 0.72, 0.98)
		var high_r: float = clampf(roughness_val + 0.06, 0.76, 1.0)
		rough_grad.colors = PackedColorArray([
			Color(low_r, low_r, low_r, 1.0),
			Color(high_r, high_r, high_r, 1.0),
		])

		var rough_tex := NoiseTexture2D.new()
		rough_tex.width = 256
		rough_tex.height = 256
		rough_tex.seamless = true
		rough_tex.noise = noise
		rough_tex.color_ramp = rough_grad

		mat.albedo_color = Color.WHITE
		mat.albedo_texture = albedo_tex
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.roughness_texture = rough_tex
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)

	return mat


func _classify_mesh_category(mi: MeshInstance3D) -> String:
	var n: String = mi.name.to_lower()
	if n.contains("ground") or n.contains("terrain") or n.contains("soil") or n.contains("veldt"):
		return "terrain"
	if n.contains("marking") or n.contains("stripe") or n.contains("line"):
		return "road_marking"
	if _is_road_mesh_name(n):
		return "road_asphalt"
	if n.contains("sidewalk") or n.contains("pavement") or n.contains("curb") or n.contains("kerb") or n.contains("plaza"):
		return "sidewalk"
	if n.contains("roof"):
		return "building_roof"
	if n.contains("building") or n.contains("wall") or n.contains("facade") or n.contains("tower") or n.contains("mall") or n.contains("hall"):
		return "building"
	return "prop"


func _is_road_mesh_name(mesh_name: String) -> bool:
	var n: String = mesh_name.to_lower()
	return n.contains("road") or n.contains("asphalt") or n.contains("highway") or n.contains("corridor") or n.contains("street")


func _resolve_material_key(category: String, node_name: String) -> String:
	if category != "building":
		return category
	var variants: PackedStringArray = PackedStringArray([
		"building_concrete",
		"building_plaster",
		"building_brick",
	])
	var idx: int = absi(node_name.hash()) % variants.size()
	return variants[idx]


func _mesh_needs_pbr_texture(mi: MeshInstance3D) -> bool:
	var mat: Material = mi.material_override
	if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		mat = mi.get_surface_override_material(0)
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
	if mat == null:
		return true
	if mat is StandardMaterial3D:
		var sm: StandardMaterial3D = mat as StandardMaterial3D
		return sm.albedo_texture == null
	return false


func _enforce_matte_limits_if_needed(mi: MeshInstance3D) -> void:
	if mi.material_override is StandardMaterial3D:
		var sm: StandardMaterial3D = mi.material_override as StandardMaterial3D
		if sm.roughness < 0.72:
			sm.roughness = 0.72
		if sm.metallic > 0.0:
			sm.metallic = 0.0


func _apply_lod_culling(mi: MeshInstance3D, category: String) -> void:
	if mi.visibility_range_end > 0.0:
		return
	match category:
		"terrain":
			mi.visibility_range_end = VISIBILITY_TERRAIN_M
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"road_asphalt", "road_marking":
			mi.visibility_range_end = VISIBILITY_ROAD_M
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"sidewalk":
			mi.visibility_range_end = VISIBILITY_ROAD_M * 0.6
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"building", "building_roof":
			mi.visibility_range_end = VISIBILITY_BUILDING_M
		_:
			mi.visibility_range_end = VISIBILITY_PROP_M


# =============================================================================
# INTERNAL RAYCAST, PROVIDER LOADING, AND GEOMETRY HELPERS
# =============================================================================

func _raycast_ground_y(
	space: PhysicsDirectSpaceState3D,
	x: float,
	z: float,
	terrain_only: bool
) -> float:
	var from := Vector3(x, RAYCAST_TOP_Y, z)
	var to := Vector3(x, RAYCAST_BOTTOM_Y, z)
	var exclude: Array[RID] = []
	var safety_hit_y: float = NAN

	for _step: int in range(MAX_RAYCAST_STEPS):
		var query := PhysicsRayQueryParameters3D.create(from, to, terrain_collision_mask)
		query.exclude = exclude
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			break

		var collider: Object = hit.get("collider")
		var hit_pos: Vector3 = hit.get("position", Vector3.ZERO)

		if collider is Node:
			var col_node: Node = collider as Node
			if col_node.is_in_group(SAFETY_FLOOR_GROUP):
				safety_hit_y = hit_pos.y
				exclude.append(hit.get("rid"))
				continue
			if not terrain_only or _is_terrain_collider(col_node):
				return hit_pos.y
		elif not terrain_only:
			return hit_pos.y

		exclude.append(hit.get("rid"))

	if is_finite(safety_hit_y):
		return fallback_ground_y
	return NAN


func _is_terrain_collider(node: Node) -> bool:
	if node.is_in_group(TERRAIN_GROUP):
		return true
	if node.name == "GroundCollision" or node.name == "TerrainCollision":
		return true
	var parent: Node = node.get_parent()
	while parent != null:
		if parent == _measured_root or parent == _fallback_root:
			return true
		if parent.is_in_group(TERRAIN_GROUP):
			return true
		parent = parent.get_parent()
	return false


func _try_load_measured_provider(src: Dictionary) -> Node3D:
	var source_dir: String = str(src.get("source_dir", ""))
	var manifest: String = str(src.get("manifest", ""))
	if source_dir.is_empty() or manifest.is_empty():
		return null

	var manifest_path: String = source_dir.path_join(manifest)
	if not FileAccess.file_exists(manifest_path):
		return null

	var script_res: Script = null
	var script_paths: Array = src.get("script_paths", [])
	for sp_v: Variant in script_paths:
		var sp: String = str(sp_v)
		if ResourceLoader.exists(sp):
			var loaded: Resource = load(sp)
			if loaded is Script:
				script_res = loaded as Script
				break

	if script_res == null:
		return null

	var candidate: Variant = script_res.new()
	if not (candidate is Node3D):
		if candidate is Object and not (candidate is RefCounted):
			(candidate as Object).free()
		return null

	var provider: Node3D = candidate as Node3D
	provider.name = "Terrain_%s" % str(src.get("id", "chunk"))
	provider.set("source_dir", source_dir)
	provider.set("regular_manifest", manifest)
	provider.set("create_native_geometry", true)

	if provider.has_method("load_source"):
		var ok: Variant = provider.call("load_source")
		if not bool(ok):
			provider.free()
			return null

	return provider


func _extract_coverage_rects(provider: Node3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if provider.has_method("coverage_rects"):
		var raw: Variant = provider.call("coverage_rects")
		if raw is Array:
			for item: Variant in raw:
				if item is Rect2:
					out.append(item as Rect2)
	return out


func _tag_terrain_bodies(root: Node) -> void:
	if root is StaticBody3D:
		root.add_to_group(TERRAIN_GROUP)
	for child: Node in root.get_children():
		_tag_terrain_bodies(child)


func _build_textured_fallback_ground() -> int:
	var half_size: Vector2 = fallback_extent * 0.5
	var full_rect := Rect2(fallback_center - half_size, fallback_extent)
	var uncovered: Array[Rect2] = _subtract_rects(full_rect, _coverage_rects)
	var mat: StandardMaterial3D = get_cached_pbr_material("terrain")

	var count: int = 0
	for rect: Rect2 in uncovered:
		if rect.size.x < 0.25 or rect.size.y < 0.25:
			continue
		var tile := Node3D.new()
		tile.name = "HarareFallbackTile_%d" % count
		var cx: float = rect.position.x + rect.size.x * 0.5
		var cz: float = rect.position.y + rect.size.y * 0.5
		tile.position = Vector3(cx, fallback_ground_y, cz)
		_fallback_root.add_child(tile)

		if DisplayServer.get_name() != "headless":
			var mesh_inst := MeshInstance3D.new()
			mesh_inst.name = "GroundVisual"
			var box := BoxMesh.new()
			box.size = Vector3(rect.size.x, 0.4, rect.size.y)
			mesh_inst.mesh = box
			mesh_inst.position = Vector3(0.0, -0.2, 0.0)
			mesh_inst.material_override = mat
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.add_child(mesh_inst)

		var body := StaticBody3D.new()
		body.name = "GroundCollision"
		body.collision_layer = terrain_collision_mask
		body.collision_mask = 0
		body.add_to_group(TERRAIN_GROUP)
		tile.add_child(body)

		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(rect.size.x, 0.4, rect.size.y)
		col.shape = shape
		col.position = Vector3(0.0, -0.2, 0.0)
		body.add_child(col)
		count += 1

	return count


func _build_safety_catch_floor() -> void:
	_safety_floor = StaticBody3D.new()
	_safety_floor.name = "SafetyCatchFloor"
	_safety_floor.collision_layer = terrain_collision_mask
	_safety_floor.collision_mask = 0
	_safety_floor.add_to_group(SAFETY_FLOOR_GROUP)
	_safety_floor.position = Vector3(fallback_center.x, SAFETY_FLOOR_Y, fallback_center.y)
	add_child(_safety_floor)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(fallback_extent.x * 1.2, 2.0, fallback_extent.y * 1.2)
	col.shape = shape
	_safety_floor.add_child(col)


func _subtract_rects(base_rect: Rect2, masks: Array[Rect2]) -> Array[Rect2]:
	var remaining: Array[Rect2] = [base_rect]
	for mask: Rect2 in masks:
		var next: Array[Rect2] = []
		for part: Rect2 in remaining:
			var cut: Rect2 = part.intersection(mask)
			if not cut.has_area():
				next.append(part)
				continue
			var fragments: Array[Rect2] = [
				Rect2(part.position, Vector2(part.size.x, cut.position.y - part.position.y)),
				Rect2(Vector2(part.position.x, cut.end.y), Vector2(part.size.x, part.end.y - cut.end.y)),
				Rect2(Vector2(part.position.x, cut.position.y), Vector2(cut.position.x - part.position.x, cut.size.y)),
				Rect2(Vector2(cut.end.x, cut.position.y), Vector2(part.end.x - cut.end.x, cut.size.y)),
			]
			for frag: Rect2 in fragments:
				if frag.has_area():
					next.append(frag)
		remaining = next
	return remaining


func _compute_world_aabb(root: Node3D) -> Dictionary:
	var has_any: bool = false
	var combined := AABB()
	var stack: Array[Node] = [root]

	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is VisualInstance3D:
			var vis: VisualInstance3D = current as VisualInstance3D
			var local_aabb: AABB = vis.get_aabb()
			if local_aabb.size.length_squared() > 0.000001:
				var world_box: AABB = _transform_aabb(vis.global_transform, local_aabb)
				if not has_any:
					combined = world_box
					has_any = true
				else:
					combined = combined.merge(world_box)
		for child: Node in current.get_children():
			stack.append(child)

	return {"valid": has_any, "aabb": combined}


func _transform_aabb(xform: Transform3D, aabb: AABB) -> AABB:
	var p: Vector3 = aabb.position
	var s: Vector3 = aabb.size
	var corners: Array[Vector3] = [
		p,
		p + Vector3(s.x, 0.0, 0.0),
		p + Vector3(0.0, s.y, 0.0),
		p + Vector3(0.0, 0.0, s.z),
		p + Vector3(s.x, s.y, 0.0),
		p + Vector3(s.x, 0.0, s.z),
		p + Vector3(0.0, s.y, s.z),
		p + s,
	]
	var first: Vector3 = xform * corners[0]
	var out := AABB(first, Vector3.ZERO)
	for i: int in range(1, corners.size()):
		out = out.expand(xform * corners[i])
	return out


func _clear_terrain() -> void:
	_measured_providers.clear()
	_coverage_rects.clear()
	if is_instance_valid(_measured_root):
		_measured_root.queue_free()
	if is_instance_valid(_fallback_root):
		_fallback_root.queue_free()
	if is_instance_valid(_safety_floor):
		_safety_floor.queue_free()
	_measured_root = null
	_fallback_root = null
	_safety_floor = null
	_is_built = false

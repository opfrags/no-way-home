extends Node3D
class_name V4AllLandmarks
## No Way Home (Godot 4.3) — Subagent 6 (MAP-10 / MAP-28 / #41)
## Loads, audits, grounds, and optimizes ALL 48 Blender PBR .glb landmarks
## (plus private_content/Eastgate.glb & Mbare_V7.glb) across Harare.
## Enforces matte anti-glare PBR (roughness >= 0.65, metallic <= 0.15 on non-glass),
## walkable collisions, and distance LOD.

signal landmarks_loaded(report: Dictionary)
signal landmark_mounted(landmark_id: String, node: Node3D)

const MIN_NON_GLASS_ROUGHNESS: float = 0.66
const MAX_NON_GLASS_METALLIC: float = 0.14
const MAX_NON_GLASS_SPECULAR: float = 0.35
const MAX_TRIMESH_VERTICES: int = 120000
const MIN_COLLIDER_EXTENT_M: float = 0.85
const TINY_SHADOW_CUTOFF_M: float = 1.4

const GLASS_KEYWORDS: PackedStringArray = [
	"glass", "window", "glaz", "skylight", "transp", "mirror", "water"
]

const MANIFEST_CANDIDATES: PackedStringArray = [
	"res://v4_full_game/06_landmarks_and_interiors/all_48_landmarks_manifest.json",
	"res://data/v4/all_48_landmarks_manifest.json",
	"res://data/all_48_landmarks_manifest.json"
]

@export var auto_load_on_ready: bool = true
@export var manifest_path_override: String = ""
@export var include_private_content_frontage: bool = true
@export var global_lod_scale: float = 1.0

var _ground_height_callable: Callable = Callable()
var _landmarks_container: Node3D = null
var _private_container: Node3D = null
var _mounted_nodes: Dictionary = {}
var _landmark_records: Array[Dictionary] = []
var _enterable_anchors: Dictionary = {}
var _manifest_cache: Dictionary = {}

var _audit_stats: Dictionary = {
	"expected_landmarks": 48,
	"mounted_landmarks": 0,
	"private_content_mounted": 0,
	"fallback_colliders_created": 0,
	"trimesh_colliders_created": 0,
	"materials_audited": 0,
	"non_glass_clamped": 0,
	"glass_preserved": 0,
	"lod_meshes_configured": 0,
	"missing_assets": []
}


func _ready() -> void:
	_ensure_containers()
	if auto_load_on_ready:
		load_all_landmarks()


func set_ground_height_provider(callable_fn: Callable) -> void:
	_ground_height_callable = callable_fn


func load_all_landmarks(ground_fn: Callable = Callable()) -> Dictionary:
	if ground_fn.is_valid():
		_ground_height_callable = ground_fn
	_ensure_containers()
	_clear_children(_landmarks_container)
	_clear_children(_private_container)
	_mounted_nodes.clear()
	_landmark_records.clear()
	_enterable_anchors.clear()
	_reset_audit_stats()

	_manifest_cache = _load_manifest()
	var specs: Array = _manifest_cache.get("landmarks", [])
	_audit_stats["expected_landmarks"] = specs.size()

	for raw_spec in specs:
		if typeof(raw_spec) != TYPE_DICTIONARY:
			continue
		_mount_single_landmark(raw_spec as Dictionary, _landmarks_container, false)

	if include_private_content_frontage:
		var priv_list: Array = _manifest_cache.get("private_content_assets", [])
		for raw_priv in priv_list:
			if typeof(raw_priv) != TYPE_DICTIONARY:
				continue
			var priv: Dictionary = raw_priv as Dictionary
			# Eastgate.glb is already preferred_path for eastgate_centre; mount Mbare_V7 frontage separately.
			if str(priv.get("role", "")) == "mbare_musika_entrance_frontage":
				var frontage_spec := {
					"id": str(priv.get("id", "mbare_musika_frontage")),
					"name": "Mbare Musika Entrance Frontage (Mbare_V7)",
					"district": "Mbare",
					"category": "private_content_frontage",
					"glb_path": str(priv.get("res_path", "res://private_content/Mbare_V7.glb")),
					"preferred_path": str(priv.get("res_path", "res://private_content/Mbare_V7.glb")),
					"fallback_path": "",
					"world_position": priv.get("world_position", [-1451.84, 0.0, 3294.5]),
					"rotation_deg": priv.get("rotation_deg", [0.0, 0.0, 0.0]),
					"scale": [1.0, 1.0, 1.0],
					"enterable": false,
					"audit": priv.get("audit", {})
				}
				_mount_single_landmark(frontage_spec, _private_container, true)

	var report := get_audit_report()
	landmarks_loaded.emit(report)
	return report


func reground_all_landmarks() -> int:
	var grounded_count: int = 0
	for rec in _landmark_records:
		var lid: String = str(rec.get("id", ""))
		var holder: Node3D = _mounted_nodes.get(lid, null)
		if holder == null or not is_instance_valid(holder):
			continue
		var pos: Vector3 = holder.position
		var ground_y: float = sample_ground_height(pos.x, pos.z)
		holder.position.y = ground_y
		rec["grounded_y"] = ground_y
		if _enterable_anchors.has(lid):
			var anchor: Dictionary = _enterable_anchors[lid]
			var door_pos: Vector3 = anchor.get("door_world_pos", pos)
			door_pos.y = sample_ground_height(door_pos.x, door_pos.z)
			anchor["door_world_pos"] = door_pos
			_enterable_anchors[lid] = anchor
		grounded_count += 1
	return grounded_count


func get_landmark_records() -> Array[Dictionary]:
	return _landmark_records.duplicate(true)


func get_landmark_node(landmark_id: String) -> Node3D:
	return _mounted_nodes.get(landmark_id, null)


func get_enterable_anchor_positions() -> Dictionary:
	return _enterable_anchors.duplicate(true)


func get_audit_report() -> Dictionary:
	return _audit_stats.duplicate(true)


func sample_ground_height(x: float, z: float) -> float:
	if _ground_height_callable.is_valid():
		var val: Variant = _ground_height_callable.call(x, z)
		if typeof(val) == TYPE_FLOAT or typeof(val) == TYPE_INT:
			return float(val)

	# Auto-discover get_ground_height(x, z) on parent / ancestor world or TerrainGrounder.
	var cur: Node = get_parent()
	while cur != null:
		if cur.has_method("get_ground_height"):
			return float(cur.call("get_ground_height", x, z))
		var grounder: Node = cur.get_node_or_null("TerrainGrounder")
		if grounder != null and grounder.has_method("get_ground_height"):
			return float(grounder.call("get_ground_height", x, z))
		cur = cur.get_parent()

	# Physics raycast fallback if inside a scene tree with a PhysicsServer3D world.
	if is_inside_tree() and get_world_3d() != null:
		var space_state := get_world_3d().direct_space_state
		if space_state != null:
			var query := PhysicsRayQueryParameters3D.create(
				Vector3(x, 300.0, z),
				Vector3(x, -100.0, z)
			)
			query.collision_mask = 1
			var hit: Dictionary = space_state.intersect_ray(query)
			if not hit.is_empty():
				return float((hit["position"] as Vector3).y)

	return 0.0


func _mount_single_landmark(spec: Dictionary, parent_container: Node3D, is_private_extra: bool) -> void:
	var lid: String = str(spec.get("id", "landmark"))
	var display_name: String = str(spec.get("name", lid))
	var world_pos: Vector3 = _array_to_vec3(spec.get("world_position", [0.0, 0.0, 0.0]), Vector3.ZERO)
	var rot_deg: Vector3 = _array_to_vec3(spec.get("rotation_deg", [0.0, 0.0, 0.0]), Vector3.ZERO)
	var scale_vec: Vector3 = _array_to_vec3(spec.get("scale", [1.0, 1.0, 1.0]), Vector3.ONE)
	var audit_info: Dictionary = spec.get("audit", {})
	var lod_vis_range: float = float(audit_info.get("lod_visibility_range_m", 650.0)) * global_lod_scale

	var holder := Node3D.new()
	holder.name = _sanitize_node_name(lid)
	var ground_y: float = sample_ground_height(world_pos.x, world_pos.z)
	holder.position = Vector3(world_pos.x, ground_y, world_pos.z)
	holder.rotation_degrees = rot_deg
	holder.scale = scale_vec
	holder.set_meta("landmark_id", lid)
	holder.set_meta("landmark_name", display_name)
	holder.set_meta("district", str(spec.get("district", "Harare")))
	parent_container.add_child(holder)

	var resolved_path: String = _resolve_asset_path(spec)
	var model_root: Node3D = null
	var loaded_ok: bool = false

	if resolved_path != "":
		model_root = _instantiate_glb(resolved_path)

	if model_root != null:
		loaded_ok = true
		holder.add_child(model_root)
		# Compute local vertical bounds to ground flush (min_y -> 0.0)
		var local_min_y: float = _compute_local_min_y(model_root)
		if is_finite(local_min_y) and absf(local_min_y) < 100.0:
			model_root.position.y -= local_min_y
		elif audit_info.has("min_y_m"):
			model_root.position.y -= float(audit_info.get("min_y_m", 0.0))

		# Enforce matte anti-glare PBR audit & distance LOD on every mesh
		_audit_materials_and_lod(model_root, lod_vis_range)

		# Generate walkable collision on every structural mesh
		var created_cols: int = _build_walkable_collisions(model_root)
		if created_cols == 0:
			_add_fallback_box_collider(holder, audit_info)
	else:
		var missing: Array = _audit_stats["missing_assets"]
		missing.append(lid + " (" + str(spec.get("glb_path", "")) + ")")
		_add_fallback_box_collider(holder, audit_info)

	if is_private_extra:
		if loaded_ok:
			_audit_stats["private_content_mounted"] = int(_audit_stats["private_content_mounted"]) + 1
	else:
		if loaded_ok:
			_audit_stats["mounted_landmarks"] = int(_audit_stats["mounted_landmarks"]) + 1

	_mounted_nodes[lid] = holder

	# Register enterable doorway anchor in world space for V4EnterableInteriors
	if bool(spec.get("enterable", false)):
		var local_off: Vector3 = _array_to_vec3(spec.get("entrance_local_offset", [0.0, 0.0, 14.0]), Vector3(0.0, 0.0, 14.0))
		var rotated_off: Vector3 = local_off.rotated(Vector3.UP, deg_to_rad(rot_deg.y))
		var door_world := Vector3(
			world_pos.x + rotated_off.x,
			sample_ground_height(world_pos.x + rotated_off.x, world_pos.z + rotated_off.z),
			world_pos.z + rotated_off.z
		)
		var interior_id: String = str(spec.get("interior_id", lid))
		_enterable_anchors[interior_id] = {
			"landmark_id": lid,
			"interior_id": interior_id,
			"display_name": display_name,
			"district": str(spec.get("district", "Harare")),
			"building_world_pos": holder.position,
			"door_world_pos": door_world,
			"door_yaw_deg": rot_deg.y
		}

	_landmark_records.append({
		"id": lid,
		"name": display_name,
		"district": str(spec.get("district", "Harare")),
		"category": str(spec.get("category", "landmark")),
		"resolved_path": resolved_path,
		"loaded": loaded_ok,
		"world_position": holder.position,
		"grounded_y": ground_y,
		"rotation_deg": rot_deg,
		"enterable": bool(spec.get("enterable", false)),
		"interior_id": str(spec.get("interior_id", ""))
	})
	landmark_mounted.emit(lid, holder)


func _resolve_asset_path(spec: Dictionary) -> String:
	var candidates: Array[String] = [
		str(spec.get("preferred_path", "")),
		str(spec.get("glb_path", "")),
		str(spec.get("fallback_path", ""))
	]
	for p in candidates:
		if p != "" and _resource_or_file_exists(p):
			return p
	return ""


func _resource_or_file_exists(res_path: String) -> bool:
	if ResourceLoader.exists(res_path):
		return true
	return FileAccess.file_exists(res_path)


func _instantiate_glb(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D
			if inst != null:
				inst.queue_free()

	# Runtime GLTFDocument fallback if the .glb hasn't been pre-imported yet.
	if FileAccess.file_exists(res_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var err: Error = doc.append_from_file(abs_path, state)
		if err == OK:
			var scene_node: Node = doc.generate_scene(state)
			if scene_node is Node3D:
				return scene_node as Node3D
			if scene_node != null:
				scene_node.queue_free()
	return null


func _audit_materials_and_lod(root: Node, landmark_vis_range: float) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)

		if not (node is MeshInstance3D):
			continue
		var mi: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue

		# Distance LOD & shadow culling tuned per mesh extent
		var ext: float = _mesh_max_extent(mi)
		var mesh_vis_end: float = landmark_vis_range
		if ext < 2.0:
			mesh_vis_end = minf(landmark_vis_range, 160.0 * global_lod_scale)
		elif ext < 6.0:
			mesh_vis_end = minf(landmark_vis_range, 320.0 * global_lod_scale)
		elif ext < 18.0:
			mesh_vis_end = minf(landmark_vis_range, 580.0 * global_lod_scale)

		mi.visibility_range_begin = 0.0
		mi.visibility_range_end = mesh_vis_end
		mi.visibility_range_end_margin = clampf(mesh_vis_end * 0.08, 12.0, 60.0)
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mi.lod_bias = 0.85 if ext < 12.0 else 1.0
		if ext < TINY_SHADOW_CUTOFF_M:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_audit_stats["lod_meshes_configured"] = int(_audit_stats["lod_meshes_configured"]) + 1

		# Material PBR audit: matte anti-glare clamp on all non-glass surfaces
		var surface_count: int = mesh.get_surface_count()
		for s_idx in range(surface_count):
			var mat: Material = mi.get_surface_override_material(s_idx)
			if mat == null:
				mat = mesh.surface_get_material(s_idx)
			if mat == null:
				continue
			var surf_name: String = ""
			if mesh is ArrayMesh:
				surf_name = (mesh as ArrayMesh).surface_get_name(s_idx)
			var audited: Material = _audit_single_material(mat, mi.name, surf_name)
			if audited != null:
				mi.set_surface_override_material(s_idx, audited)


func _audit_single_material(mat: Material, mesh_name: String, surf_name: String) -> Material:
	_audit_stats["materials_audited"] = int(_audit_stats["materials_audited"]) + 1
	if not (mat is BaseMaterial3D):
		return mat

	var base_mat: BaseMaterial3D = mat as BaseMaterial3D
	var hint: String = (mesh_name + " " + surf_name + " " + base_mat.resource_name).to_lower()
	var is_glass: bool = _is_glass_material(hint, base_mat)

	if is_glass:
		_audit_stats["glass_preserved"] = int(_audit_stats["glass_preserved"]) + 1
		return base_mat

	var needs_clamp: bool = (
		base_mat.roughness < MIN_NON_GLASS_ROUGHNESS
		or base_mat.metallic > MAX_NON_GLASS_METALLIC
		or base_mat.metallic_specular > MAX_NON_GLASS_SPECULAR
	)
	if not needs_clamp:
		return base_mat

	var dup: BaseMaterial3D = base_mat.duplicate() as BaseMaterial3D
	dup.roughness = maxf(dup.roughness, MIN_NON_GLASS_ROUGHNESS)
	dup.metallic = minf(dup.metallic, MAX_NON_GLASS_METALLIC)
	dup.metallic_specular = minf(dup.metallic_specular, MAX_NON_GLASS_SPECULAR)
	# Ensure matte architectural surfaces don't turn glossy from clearcoat
	dup.clearcoat_enabled = false
	_audit_stats["non_glass_clamped"] = int(_audit_stats["non_glass_clamped"]) + 1
	return dup


func _is_glass_material(hint_lower: String, mat: BaseMaterial3D) -> bool:
	if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
		return true
	for kw in GLASS_KEYWORDS:
		if hint_lower.find(kw) != -1:
			return true
	return false


func _build_walkable_collisions(root: Node) -> int:
	var created: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)

		if not (node is MeshInstance3D):
			continue
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		if _has_existing_static_body(mi):
			created += 1
			continue

		var ext: float = _mesh_max_extent(mi)
		if ext < MIN_COLLIDER_EXTENT_M:
			continue

		var verts: int = _estimate_mesh_vertices(mi.mesh)
		if verts > 0 and verts <= MAX_TRIMESH_VERTICES:
			mi.create_trimesh_collision()
			for c in mi.get_children():
				if c is StaticBody3D:
					(c as StaticBody3D).collision_layer = 1
					(c as StaticBody3D).collision_mask = 1
			_audit_stats["trimesh_colliders_created"] = int(_audit_stats["trimesh_colliders_created"]) + 1
			created += 1
		else:
			_add_mesh_aabb_collider(mi)
			_audit_stats["fallback_colliders_created"] = int(_audit_stats["fallback_colliders_created"]) + 1
			created += 1
	return created


func _has_existing_static_body(mi: MeshInstance3D) -> bool:
	for c in mi.get_children():
		if c is StaticBody3D:
			return true
	return false


func _add_mesh_aabb_collider(mi: MeshInstance3D) -> void:
	var aabb: AABB = mi.get_aabb()
	if aabb.size.length_squared() < 0.01:
		return
	var body := StaticBody3D.new()
	body.name = "WalkableAABBCollider"
	body.collision_layer = 1
	body.collision_mask = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(
		maxf(aabb.size.x, 0.5),
		maxf(aabb.size.y, 0.5),
		maxf(aabb.size.z, 0.5)
	)
	col.shape = box
	col.position = aabb.position + aabb.size * 0.5
	body.add_child(col)
	mi.add_child(body)


func _add_fallback_box_collider(holder: Node3D, audit_info: Dictionary) -> void:
	var dims: Vector3 = _array_to_vec3(audit_info.get("bounds_xyz_m", [12.0, 8.0, 12.0]), Vector3(12.0, 8.0, 12.0))
	var body := StaticBody3D.new()
	body.name = "FallbackCollider"
	body.collision_layer = 1
	body.collision_mask = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(dims.x, 1.0), maxf(dims.y, 1.0), maxf(dims.z, 1.0))
	col.shape = box
	col.position = Vector3(0.0, box.size.y * 0.5, 0.0)
	body.add_child(col)
	holder.add_child(body)
	_audit_stats["fallback_colliders_created"] = int(_audit_stats["fallback_colliders_created"]) + 1


func _compute_local_min_y(root: Node3D) -> float:
	var min_y: float = INF
	var root_inv: Transform3D = root.global_transform.affine_inverse() if root.is_inside_tree() else Transform3D.IDENTITY
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if not (node is MeshInstance3D):
			continue
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		var aabb: AABB = mi.get_aabb()
		var xform: Transform3D = root_inv * mi.global_transform if mi.is_inside_tree() else mi.transform
		for i in range(8):
			var corner: Vector3 = xform * aabb.get_endpoint(i)
			if corner.y < min_y:
				min_y = corner.y
	return min_y


func _mesh_max_extent(mi: MeshInstance3D) -> float:
	var s: Vector3 = mi.get_aabb().size
	return maxf(s.x, maxf(s.y, s.z))


func _estimate_mesh_vertices(mesh: Mesh) -> int:
	var total: int = 0
	for i in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(i)
		if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total


func _load_manifest() -> Dictionary:
	var paths: Array[String] = []
	if manifest_path_override != "":
		paths.append(manifest_path_override)

	var script_res: Script = get_script() as Script
	if script_res != null and script_res.resource_path != "":
		paths.append(script_res.resource_path.get_base_dir() + "/all_48_landmarks_manifest.json")

	for p in MANIFEST_CANDIDATES:
		paths.append(p)

	for candidate in paths:
		if FileAccess.file_exists(candidate):
			var text: String = FileAccess.get_file_as_string(candidate)
			var parsed: Variant = JSON.parse_string(text)
			if typeof(parsed) == TYPE_DICTIONARY:
				return parsed as Dictionary

	push_warning("V4AllLandmarks: all_48_landmarks_manifest.json not found in candidate paths.")
	return {"landmarks": [], "private_content_assets": []}


func _ensure_containers() -> void:
	if _landmarks_container == null or not is_instance_valid(_landmarks_container):
		_landmarks_container = get_node_or_null("Landmarks48") as Node3D
		if _landmarks_container == null:
			_landmarks_container = Node3D.new()
			_landmarks_container.name = "Landmarks48"
			add_child(_landmarks_container)

	if _private_container == null or not is_instance_valid(_private_container):
		_private_container = get_node_or_null("PrivateContentFrontages") as Node3D
		if _private_container == null:
			_private_container = Node3D.new()
			_private_container.name = "PrivateContentFrontages"
			add_child(_private_container)


func _clear_children(parent_node: Node) -> void:
	for c in parent_node.get_children():
		c.queue_free()


func _reset_audit_stats() -> void:
	_audit_stats = {
		"expected_landmarks": 48,
		"mounted_landmarks": 0,
		"private_content_mounted": 0,
		"fallback_colliders_created": 0,
		"trimesh_colliders_created": 0,
		"materials_audited": 0,
		"non_glass_clamped": 0,
		"glass_preserved": 0,
		"lod_meshes_configured": 0,
		"missing_assets": []
	}


func _array_to_vec3(val: Variant, fallback: Vector3) -> Vector3:
	if val is Array and (val as Array).size() >= 3:
		var arr: Array = val as Array
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


func _sanitize_node_name(raw_id: String) -> String:
	var parts: PackedStringArray = raw_id.split("_", false)
	var out: String = ""
	for part in parts:
		if part.length() > 0:
			out += part.capitalize()
	return out if out != "" else "Landmark"

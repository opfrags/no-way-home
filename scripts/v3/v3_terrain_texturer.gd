class_name V3TerrainTexturer
extends Node3D
## =============================================================================
## No Way Home (V3) — Automatic Harare Highveld Triplanar PBR Terrain Texturer
##                    & Trimesh Collider Enforcer
## -----------------------------------------------------------------------------
## 1. Textures every V2/V3 terrain chunk (`GroundVisual`, `Ground`, `Terrain*`,
##    or any mesh under a `registered_terrain.gd` provider) with a glare-free
##    world-space triplanar PBR Harare highveld shader:
##      - Laterite red-earth soil, dry golden winter veldt & green vlei grass
##        blended by elevation, slope, and multi-octave world-space FBM noise
##      - Harare granite kopje rock outcrops on steep slopes & high ridges
##      - Strictly matte PBR response: ROUGHNESS >= 0.85, METALLIC = 0.0,
##        SPECULAR = 0.12 (zero wet/plastic glare under bright sun)
##      - Tangent-free view-space normal detail (works on meshes without UVs or
##        tangents, seamless across all 58 chunk borders)
## 2. Verifies every terrain chunk has an active StaticBody3D trimesh collider
##    (`ConcavePolygonShape3D`) on physics layer 1 (`world`) so roads,
##    buildings, vehicles, and players always snap accurately onto the ground.
## 3. Watches `SceneTree.node_added` when `watch_new_nodes` is enabled so
##    late-mounted terrain providers (TerrainProof 7-tile add-on, Bluff Apron
##    2-tile add-on) are textured and collider-verified automatically.
## =============================================================================

signal terrain_processed(stats: Dictionary)

@export var auto_apply_on_ready: bool = true
@export var watch_new_nodes: bool = true
@export var target_root_path: NodePath = NodePath("..")
@export_flags_3d_physics var terrain_collision_layer: int = 1

@export_group("Harare Highveld PBR Parameters")
@export_range(0.85, 0.99, 0.01) var min_roughness: float = 0.85
@export_range(0.85, 0.99, 0.01) var max_roughness: float = 0.97
@export_range(0.01, 0.25, 0.01) var specular_amount: float = 0.12
@export var triplanar_scale: float = 0.075
@export var macro_scale: float = 0.0085
@export var micro_detail_strength: float = 0.18
@export var rock_slope_start: float = 0.24
@export var rock_slope_end: float = 0.56
@export var soil_slope_start: float = 0.08
@export var soil_slope_end: float = 0.34
@export var green_vlei_max_y: float = 14.0
@export var granite_ridge_start_y: float = 28.0

@export_group("Harare Highveld Palette")
@export var red_earth_color: Color = Color(0.45, 0.24, 0.15, 1.0)
@export var dark_earth_color: Color = Color(0.26, 0.16, 0.11, 1.0)
@export var dry_veldt_color: Color = Color(0.47, 0.41, 0.24, 1.0)
@export var green_veldt_color: Color = Color(0.23, 0.33, 0.17, 1.0)
@export var granite_rock_color: Color = Color(0.38, 0.37, 0.34, 1.0)

const HARARE_HIGHVELD_SHADER_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 red_earth_color : source_color = vec3(0.45, 0.24, 0.15);
uniform vec3 dark_earth_color : source_color = vec3(0.26, 0.16, 0.11);
uniform vec3 dry_veldt_color : source_color = vec3(0.47, 0.41, 0.24);
uniform vec3 green_veldt_color : source_color = vec3(0.23, 0.33, 0.17);
uniform vec3 granite_rock_color : source_color = vec3(0.38, 0.37, 0.34);

uniform float triplanar_scale = 0.075;
uniform float macro_scale = 0.0085;
uniform float min_roughness = 0.85;
uniform float max_roughness = 0.97;
uniform float specular_amount = 0.12;
uniform float micro_detail_strength = 0.18;
uniform float rock_slope_start = 0.24;
uniform float rock_slope_end = 0.56;
uniform float soil_slope_start = 0.08;
uniform float soil_slope_end = 0.34;
uniform float green_vlei_max_y = 14.0;
uniform float granite_ridge_start_y = 28.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p = rot * p * 2.03 + vec2(17.1, 31.7);
		amp *= 0.5;
	}
	return v;
}

float triplanar_fbm(vec3 wp, vec3 tri_w, float scale) {
	float nx = fbm(wp.zy * scale);
	float ny = fbm(wp.xz * scale);
	float nz = fbm(wp.xy * scale);
	return nx * tri_w.x + ny * tri_w.y + nz * tri_w.z;
}

float triplanar_micro(vec3 wp, vec3 tri_w, float scale) {
	float nx = value_noise(wp.zy * scale);
	float ny = value_noise(wp.xz * scale);
	float nz = value_noise(wp.xy * scale);
	return nx * tri_w.x + ny * tri_w.y + nz * tri_w.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 tri_w = pow(abs(wn), vec3(4.0));
	tri_w /= max(tri_w.x + tri_w.y + tri_w.z, 0.0001);

	float macro_n = fbm(v_world_pos.xz * macro_scale);
	float mid_n = triplanar_fbm(v_world_pos, tri_w, triplanar_scale);
	float micro_n = triplanar_micro(v_world_pos, tri_w, triplanar_scale * 7.5);
	float strata_n = value_noise(vec2(v_world_pos.y * 0.65 + macro_n * 2.2, (v_world_pos.x + v_world_pos.z) * 0.03));

	// Slope factor: 0.0 = flat ground, 1.0 = vertical cliff
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);

	// Veldt grass blend: greener in low vleis & moist patches, golden-dry on higher highveld
	float vlei_factor = 1.0 - smoothstep(green_vlei_max_y - 18.0, green_vlei_max_y + 16.0, v_world_pos.y);
	float green_mask = clamp(mix(vlei_factor, macro_n, 0.55) + (mid_n - 0.5) * 0.25, 0.0, 1.0);
	vec3 veldt_grass = mix(dry_veldt_color, green_veldt_color, green_mask);

	// Red-earth soil blend: exposed in eroded patches and moderate slopes
	float soil_patch = smoothstep(0.46, 0.72, mid_n * 0.65 + (1.0 - macro_n) * 0.35);
	float soil_slope = smoothstep(soil_slope_start, soil_slope_end, slope);
	float soil_mask = clamp(max(soil_patch * 0.72, soil_slope), 0.0, 1.0);
	vec3 soil_col = mix(dark_earth_color, red_earth_color, clamp(mid_n * 0.8 + micro_n * 0.35, 0.0, 1.0));

	vec3 base_col = mix(veldt_grass, soil_col, soil_mask);

	// Harare granite kopje outcrops on steep slopes and rocky ridges
	float ridge_boost = smoothstep(granite_ridge_start_y, granite_ridge_start_y + 38.0, v_world_pos.y) * 0.22;
	float rock_mask = smoothstep(rock_slope_start, rock_slope_end, slope + ridge_boost + (mid_n - 0.5) * 0.12);
	vec3 rock_col = granite_rock_color * mix(0.76, 1.14, clamp(strata_n * 0.6 + micro_n * 0.4, 0.0, 1.0));
	// Warm red-earth dust tucked into rock crevices
	rock_col = mix(rock_col, red_earth_color * 0.85, (1.0 - strata_n) * 0.22);

	vec3 final_albedo = mix(base_col, rock_col, rock_mask);
	// Break up large surfaces with subtle high-frequency grain
	final_albedo *= mix(0.89, 1.11, micro_n);

	// Glare-free matte PBR output (roughness strictly >= min_roughness >= 0.85)
	float grass_rough = max_roughness;
	float soil_rough = mix(min_roughness + 0.04, max_roughness, mid_n);
	float rock_rough = mix(min_roughness, min_roughness + 0.07, strata_n);
	float r = mix(mix(grass_rough, soil_rough, soil_mask), rock_rough, rock_mask);
	r = clamp(r + (micro_n - 0.5) * 0.04, max(min_roughness, 0.85), 0.99);

	ALBEDO = clamp(final_albedo, vec3(0.02), vec3(0.92));
	ROUGHNESS = r;
	METALLIC = 0.0;
	SPECULAR = clamp(specular_amount, 0.0, 0.20);

	// Tangent-free world-space normal micro-perturbation for crisp highveld surface relief
	float eps = 0.35;
	float h_c = triplanar_fbm(v_world_pos, tri_w, triplanar_scale) * 1.0;
	float h_x = triplanar_fbm(v_world_pos + vec3(eps, 0.0, 0.0), tri_w, triplanar_scale * 2.4);
	float h_z = triplanar_fbm(v_world_pos + vec3(0.0, 0.0, eps), tri_w, triplanar_scale * 2.4);
	vec3 grad_w = vec3(h_c - h_x, 0.0, h_c - h_z) * (micro_detail_strength * mix(0.7, 1.45, rock_mask));
	vec3 perturbed_world_n = normalize(wn + grad_w);
	NORMAL = normalize(mat3(VIEW_MATRIX) * perturbed_world_n);
}
"""

var _terrain_material: ShaderMaterial = null
var _processed_ids: Dictionary = {}


func _ready() -> void:
	_ensure_material()
	if watch_new_nodes and not get_tree().node_added.is_connected(_on_tree_node_added):
		get_tree().node_added.connect(_on_tree_node_added)
	if auto_apply_on_ready:
		call_deferred("_deferred_apply")


func _exit_tree() -> void:
	if get_tree() and get_tree().node_added.is_connected(_on_tree_node_added):
		get_tree().node_added.disconnect(_on_tree_node_added)


func _deferred_apply() -> void:
	var root := get_node_or_null(target_root_path)
	if root == null:
		root = get_tree().current_scene
	if root != null:
		var stats := apply_to_scene(root)
		terrain_processed.emit(stats)


func _on_tree_node_added(node: Node) -> void:
	if node is MeshInstance3D:
		call_deferred("_try_process_mesh_deferred", node)


func _try_process_mesh_deferred(mesh_node: MeshInstance3D) -> void:
	if not is_instance_valid(mesh_node) or not mesh_node.is_inside_tree():
		return
	if _is_terrain_mesh(mesh_node):
		apply_to_mesh(mesh_node)


## Creates or refreshes the shared glare-free Harare highveld triplanar PBR ShaderMaterial.
func build_harare_highveld_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = HARARE_HIGHVELD_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_sync_material_uniforms(mat)
	return mat


func _ensure_material() -> ShaderMaterial:
	if _terrain_material == null:
		_terrain_material = build_harare_highveld_material()
	else:
		_sync_material_uniforms(_terrain_material)
	return _terrain_material


func _sync_material_uniforms(mat: ShaderMaterial) -> void:
	var clamped_min_rough := maxf(min_roughness, 0.85)
	var clamped_max_rough := maxf(max_roughness, clamped_min_rough)
	mat.set_shader_parameter("red_earth_color", red_earth_color)
	mat.set_shader_parameter("dark_earth_color", dark_earth_color)
	mat.set_shader_parameter("dry_veldt_color", dry_veldt_color)
	mat.set_shader_parameter("green_veldt_color", green_veldt_color)
	mat.set_shader_parameter("granite_rock_color", granite_rock_color)
	mat.set_shader_parameter("triplanar_scale", triplanar_scale)
	mat.set_shader_parameter("macro_scale", macro_scale)
	mat.set_shader_parameter("min_roughness", clamped_min_rough)
	mat.set_shader_parameter("max_roughness", clamped_max_rough)
	mat.set_shader_parameter("specular_amount", clampf(specular_amount, 0.0, 0.20))
	mat.set_shader_parameter("micro_detail_strength", micro_detail_strength)
	mat.set_shader_parameter("rock_slope_start", rock_slope_start)
	mat.set_shader_parameter("rock_slope_end", rock_slope_end)
	mat.set_shader_parameter("soil_slope_start", soil_slope_start)
	mat.set_shader_parameter("soil_slope_end", soil_slope_end)
	mat.set_shader_parameter("green_vlei_max_y", green_vlei_max_y)
	mat.set_shader_parameter("granite_ridge_start_y", granite_ridge_start_y)


## Recursively textures all terrain chunks and ground surfaces under `root`
## and guarantees every chunk has a valid StaticBody3D trimesh collider.
func apply_to_scene(root: Node) -> Dictionary:
	_ensure_material()
	var stats := {
		"textured_chunks": 0,
		"colliders_verified": 0,
		"colliders_created": 0,
		"skipped": 0,
	}
	if root == null:
		return stats
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for node in meshes:
		var mesh_node := node as MeshInstance3D
		if mesh_node == null or not _is_terrain_mesh(mesh_node):
			stats["skipped"] = int(stats["skipped"]) + 1
			continue
		var res := apply_to_mesh(mesh_node)
		if bool(res.get("textured", false)):
			stats["textured_chunks"] = int(stats["textured_chunks"]) + 1
		if bool(res.get("collider_created", false)):
			stats["colliders_created"] = int(stats["colliders_created"]) + 1
		elif bool(res.get("collider_verified", false)):
			stats["colliders_verified"] = int(stats["colliders_verified"]) + 1
	return stats


## Applies Harare highveld triplanar PBR material and verifies/builds the trimesh collider
## for a single terrain chunk MeshInstance3D.
func apply_to_mesh(mesh_node: MeshInstance3D) -> Dictionary:
	if mesh_node == null or mesh_node.mesh == null:
		return {"textured": false, "collider_verified": false, "collider_created": false}
	var mat := _ensure_material()
	mesh_node.material_override = mat
	var collider_status := ensure_chunk_collider(mesh_node)
	_processed_ids[mesh_node.get_instance_id()] = true
	return {
		"textured": true,
		"collider_verified": bool(collider_status.get("verified", false)),
		"collider_created": bool(collider_status.get("created", false)),
	}


## Ensures a terrain chunk has a valid StaticBody3D + ConcavePolygonShape3D trimesh collider
## on `terrain_collision_layer` (default layer 1 = "world") without duplicating existing colliders.
func ensure_chunk_collider(mesh_node: MeshInstance3D) -> Dictionary:
	if mesh_node == null or mesh_node.mesh == null:
		return {"verified": false, "created": false}

	# 1. Check existing collider attached directly to mesh_node OR as sibling (e.g., GroundCollision)
	var existing_body := _find_existing_terrain_body(mesh_node)
	if existing_body != null and _has_valid_trimesh_shape(existing_body):
		existing_body.collision_layer |= terrain_collision_layer
		return {"verified": true, "created": false, "body": existing_body}

	# 2. Build a new StaticBody3D trimesh collider directly under mesh_node (inherits exact transform)
	var trimesh: ConcavePolygonShape3D = mesh_node.mesh.create_trimesh_shape()
	if trimesh == null or trimesh.get_faces().is_empty():
		var faces := mesh_node.mesh.get_faces()
		if faces.is_empty():
			return {"verified": false, "created": false}
		trimesh = ConcavePolygonShape3D.new()
		trimesh.set_faces(faces)

	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	body.collision_layer = terrain_collision_layer
	body.collision_mask = 0
	mesh_node.add_child(body)

	var col_shape := CollisionShape3D.new()
	col_shape.name = "TrimeshCollisionShape"
	col_shape.shape = trimesh
	body.add_child(col_shape)

	return {"verified": true, "created": true, "body": body}


## Raycasts straight down against `terrain_collision_layer` to find the exact terrain height Y
## for snapping roads, buildings, vehicles, and players. Returns NAN if no ground hit.
func sample_world_ground_y(
	space_state: PhysicsDirectSpaceState3D,
	world_xz: Vector2,
	exclude: Array[RID] = [],
	ray_top_y: float = 400.0,
	ray_bottom_y: float = -200.0
) -> float:
	if space_state == null:
		return NAN
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(world_xz.x, ray_top_y, world_xz.y),
		Vector3(world_xz.x, ray_bottom_y, world_xz.y),
		terrain_collision_layer
	)
	query.exclude = exclude
	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		return NAN
	return float(hit["position"].y)


## Snaps any Node3D (building, road prop, vehicle, or player) cleanly onto the verified terrain
## collider at its current X/Z position, optionally aligning its up-axis to the terrain normal.
func snap_node_to_ground(node: Node3D, y_offset: float = 0.0, align_to_normal: bool = false) -> bool:
	if node == null or not node.is_inside_tree():
		return false
	var world := node.get_world_3d()
	if world == null:
		return false
	var pos := node.global_position
	var exclude: Array[RID] = []
	if node is CollisionObject3D:
		exclude.append((node as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(pos.x, pos.y + 250.0, pos.z),
		Vector3(pos.x, pos.y - 250.0, pos.z),
		terrain_collision_layer
	)
	query.exclude = exclude
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var hit_pos: Vector3 = hit["position"]
	node.global_position = Vector3(pos.x, hit_pos.y + y_offset, pos.z)
	if align_to_normal:
		var up: Vector3 = (hit["normal"] as Vector3).normalized()
		var forward := -node.global_transform.basis.z
		var right := forward.cross(up).normalized()
		if right.length_squared() > 0.001:
			var ortho_forward := up.cross(right).normalized()
			node.global_transform.basis = Basis(right, up, -ortho_forward).orthonormalized()
	return true


func _is_terrain_mesh(mesh_node: MeshInstance3D) -> bool:
	if mesh_node.is_in_group("terrain_chunks") or mesh_node.is_in_group("v3_terrain"):
		return true
	var lower_name := mesh_node.name.to_lower()
	if lower_name == "groundvisual" or lower_name == "ground" or lower_name == "groundmesh":
		return true
	if lower_name.begins_with("terrain") or lower_name.begins_with("ground_"):
		return true
	var parent := mesh_node.get_parent()
	if parent != null:
		if parent.get_node_or_null(NodePath("GroundCollision")) != null:
			return true
		var grand := parent.get_parent()
		if grand != null and grand.has_method("coverage_rects") and grand.has_method("sample_height"):
			return true
	return false


func _find_existing_terrain_body(mesh_node: MeshInstance3D) -> StaticBody3D:
	for child in mesh_node.get_children():
		if child is StaticBody3D:
			return child as StaticBody3D
	var parent := mesh_node.get_parent()
	if parent != null:
		var sibling := parent.get_node_or_null(NodePath("GroundCollision"))
		if sibling is StaticBody3D:
			return sibling as StaticBody3D
		if parent.get_child_count() <= 4:
			for sib in parent.get_children():
				if sib is StaticBody3D:
					return sib as StaticBody3D
	return null


func _has_valid_trimesh_shape(body: StaticBody3D) -> bool:
	for child in body.get_children():
		if child is CollisionShape3D:
			var cs := child as CollisionShape3D
			if cs.disabled or cs.shape == null:
				continue
			if cs.shape is ConcavePolygonShape3D:
				if not (cs.shape as ConcavePolygonShape3D).get_faces().is_empty():
					return true
			elif cs.shape is HeightMapShape3D:
				return true
			elif cs.shape is ConvexPolygonShape3D:
				return true
	return false

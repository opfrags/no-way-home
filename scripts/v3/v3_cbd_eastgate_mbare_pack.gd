## =============================================================================
## No Way Home (V3) — Central CBD, Eastgate & Mbare District Pack Loader
## -----------------------------------------------------------------------------
## Instantiates every Central CBD, Eastgate, Fourth Street, and Mbare hero
## landmark from `cbd_mbare_manifest.json` (preferring `res://private_content/`
## GLBs when present, with automatic fallback to public PBR GLBs in `assets/`),
## runs a V3 material audit pass (cached triplanar PBR textures for any
## untextured surface + zero-glare roughness >= 0.65 / metallic <= 0.15 clamping),
## optimizes draw/shadow/LOD performance, generates clean static trimesh
## collision (`create_trimesh_collision()`) on walkable/structural meshes,
## places warm corridor streetlights in group `"harare_streetlights"`, and
## exposes `get_landmarks() -> Array[Dictionary]` for the `Q` Teleport Map.
## =============================================================================
extends Node3D
class_name V3CbdEastgateMbarePack

signal pack_loaded(landmark_count: int, streetlight_count: int)

const MIN_NON_GLASS_ROUGHNESS: float = 0.65
const MAX_NON_GLASS_METALLIC: float = 0.15
const MAX_NON_GLASS_SPECULAR: float = 0.35
const TINY_PROP_EXTENT_M: float = 2.0
const SMALL_PROP_EXTENT_M: float = 6.0
const MEDIUM_STRUCT_EXTENT_M: float = 18.0
const MIN_COLLIDER_EXTENT_M: float = 1.25
const MAX_TRIMESH_VERTS: int = 120000

@export var manifest_path: String = ""
@export var prefer_private_content: bool = true
@export var generate_trimesh_collision: bool = true
@export var spawn_streetlights: bool = true
@export var default_visibility_range: float = 950.0
@export var small_prop_visibility_range: float = 240.0
@export var tiny_prop_visibility_range: float = 120.0
@export var streetlight_visibility_range: float = 260.0
@export var lights_start_active: bool = true

var _landmarks_container: Node3D
var _streetlights_container: Node3D
var _loaded_landmarks: Array[Dictionary] = []

## Cached shared PBR materials & textures (built once, reused across all landmarks).
var _pbr_material_cache: Dictionary = {}
var _audited_material_cache: Dictionary = {}
var _procedural_noise_cache: Dictionary = {}
var _pole_material: StandardMaterial3D
var _lamp_material_on: StandardMaterial3D
var _lamp_material_off: StandardMaterial3D


## Inner streetlight pole controller that responds to `HarareDayNightCycle`
## calls (`set_dusk_active` / `set_grid_powered`) via group `"harare_streetlights"`.
class HarareStreetlightPole extends Node3D:
	var lamp_mesh: MeshInstance3D
	var omni_light: OmniLight3D
	var mat_on: StandardMaterial3D
	var mat_off: StandardMaterial3D
	var _dusk_active: bool = true
	var _grid_powered: bool = true

	func _ready() -> void:
		add_to_group("harare_streetlights")
		_refresh_state()

	func set_dusk_active(active: bool) -> void:
		_dusk_active = active
		_refresh_state()

	func set_grid_powered(powered: bool) -> void:
		_grid_powered = powered
		_refresh_state()

	func _refresh_state() -> void:
		var lit: bool = _dusk_active and _grid_powered
		if omni_light != null:
			omni_light.visible = lit
		if lamp_mesh != null:
			lamp_mesh.material_override = mat_on if lit else mat_off


func _ready() -> void:
	_ensure_containers()
	_build_shared_materials()
	load_district_pack()


## Loads all landmarks and streetlights defined in the manifest.
## Safe to call manually if instantiated before entering the scene tree.
func load_district_pack() -> void:
	_ensure_containers()
	_build_shared_materials()
	_clear_children(_landmarks_container)
	_clear_children(_streetlights_container)
	_loaded_landmarks.clear()

	var manifest: Dictionary = _load_manifest()
	var landmark_specs: Array = manifest.get("landmarks", [])
	for entry_var: Variant in landmark_specs:
		if entry_var is Dictionary:
			_instantiate_landmark(entry_var as Dictionary)

	var light_count: int = 0
	if spawn_streetlights:
		var light_specs: Array = manifest.get("streetlights", [])
		light_count = _place_corridor_streetlights(light_specs)

	pack_loaded.emit(_loaded_landmarks.size(), light_count)


## Returns landmark metadata and verified safe pedestrian teleport coordinates
## for the `Q` Teleport Map UI.
func get_landmarks() -> Array[Dictionary]:
	if _loaded_landmarks.is_empty():
		var manifest: Dictionary = _load_manifest()
		var out: Array[Dictionary] = []
		for entry_var: Variant in manifest.get("landmarks", []):
			if not (entry_var is Dictionary):
				continue
			var spec: Dictionary = entry_var as Dictionary
			var resolved_path: String = _resolve_best_asset_path(spec)
			out.append(_build_landmark_record(spec, resolved_path, false))
		return out

	var copy: Array[Dictionary] = []
	for item: Dictionary in _loaded_landmarks:
		copy.append(item.duplicate(true))
	return copy


func _ensure_containers() -> void:
	if _landmarks_container == null or not is_instance_valid(_landmarks_container):
		_landmarks_container = get_node_or_null("Landmarks") as Node3D
		if _landmarks_container == null:
			_landmarks_container = Node3D.new()
			_landmarks_container.name = "Landmarks"
			add_child(_landmarks_container)

	if _streetlights_container == null or not is_instance_valid(_streetlights_container):
		_streetlights_container = get_node_or_null("Streetlights") as Node3D
		if _streetlights_container == null:
			_streetlights_container = Node3D.new()
			_streetlights_container.name = "Streetlights"
			add_child(_streetlights_container)


func _clear_children(parent: Node) -> void:
	if parent == null:
		return
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


## Pre-builds and caches shared triplanar PBR materials (concrete, plaster,
## brick, weathered asphalt, glass) and matte streetlight materials.
func _build_shared_materials() -> void:
	if _pole_material == null:
		_pole_material = StandardMaterial3D.new()
		_pole_material.albedo_color = Color(0.24, 0.26, 0.28)
		_pole_material.metallic = MAX_NON_GLASS_METALLIC
		_pole_material.roughness = 0.72
		_pole_material.metallic_specular = MAX_NON_GLASS_SPECULAR

	if _lamp_material_on == null:
		_lamp_material_on = StandardMaterial3D.new()
		_lamp_material_on.albedo_color = Color(1.0, 0.92, 0.72)
		_lamp_material_on.roughness = 0.70
		_lamp_material_on.metallic = 0.0
		_lamp_material_on.emission_enabled = true
		_lamp_material_on.emission = Color(1.0, 0.84, 0.52)
		_lamp_material_on.emission_energy_multiplier = 2.4

	if _lamp_material_off == null:
		_lamp_material_off = StandardMaterial3D.new()
		_lamp_material_off.albedo_color = Color(0.55, 0.56, 0.58)
		_lamp_material_off.roughness = 0.75
		_lamp_material_off.metallic = 0.0

	if not _pbr_material_cache.is_empty():
		return

	_pbr_material_cache["concrete"] = _make_triplanar_pbr_material(
		"concrete",
		Color(0.76, 0.74, 0.70),
		0.84,
		0.04,
		"res://assets/textures/harare_facades/cbd_office_albedo.png",
		"res://assets/textures/harare_facades/cbd_office_normal.png",
		Vector3(0.18, 0.18, 0.18),
		0.035
	)
	_pbr_material_cache["plaster"] = _make_triplanar_pbr_material(
		"plaster",
		Color(0.86, 0.80, 0.71),
		0.82,
		0.02,
		"res://assets/textures/harare_facades/residential_suburb_albedo.png",
		"res://assets/textures/harare_facades/residential_suburb_normal.png",
		Vector3(0.22, 0.22, 0.22),
		0.055
	)
	_pbr_material_cache["brick"] = _make_triplanar_pbr_material(
		"brick",
		Color(0.68, 0.39, 0.28),
		0.86,
		0.03,
		"res://assets/textures/harare_facades/cbd_retail_albedo.png",
		"res://assets/textures/harare_facades/cbd_retail_normal.png",
		Vector3(0.25, 0.25, 0.25),
		0.08
	)
	_pbr_material_cache["asphalt"] = _make_triplanar_pbr_material(
		"asphalt",
		Color(0.26, 0.27, 0.29),
		0.90,
		0.02,
		"res://assets/textures/harare_facades/industrial_msasa_albedo.png",
		"res://assets/textures/harare_facades/industrial_msasa_normal.png",
		Vector3(0.16, 0.16, 0.16),
		0.095
	)
	_pbr_material_cache["glass"] = _make_architectural_glass_material()


func _make_triplanar_pbr_material(
	key: String,
	tint: Color,
	roughness_val: float,
	metallic_val: float,
	albedo_path: String,
	normal_path: String,
	triplanar_scale: Vector3,
	noise_freq: float
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "V3Cached_" + key.capitalize()
	mat.albedo_color = tint
	mat.roughness = maxf(roughness_val, MIN_NON_GLASS_ROUGHNESS)
	mat.metallic = clampf(metallic_val, 0.0, MAX_NON_GLASS_METALLIC)
	mat.metallic_specular = MAX_NON_GLASS_SPECULAR
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = triplanar_scale

	var albedo_tex: Texture2D = _load_texture_cached(albedo_path)
	if albedo_tex != null:
		mat.albedo_texture = albedo_tex
	else:
		mat.albedo_texture = _get_procedural_noise_texture(key + "_albedo", noise_freq, false)

	var normal_tex: Texture2D = _load_texture_cached(normal_path)
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 0.65
	else:
		mat.normal_enabled = true
		mat.normal_texture = _get_procedural_noise_texture(key + "_normal", noise_freq, true)
		mat.normal_scale = 0.55

	return mat


func _make_architectural_glass_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "V3Cached_Glass"
	mat.albedo_color = Color(0.20, 0.34, 0.44, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.16
	mat.metallic = 0.25
	mat.metallic_specular = 0.55
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
	mat.albedo_texture = _get_procedural_noise_texture("glass_tint", 0.02, false)
	return mat


func _load_texture_cached(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var tex: Resource = load(res_path)
		if tex is Texture2D:
			return tex as Texture2D
	return null


func _get_procedural_noise_texture(key: String, freq: float, as_normal: bool) -> Texture2D:
	if _procedural_noise_cache.has(key):
		return _procedural_noise_cache[key] as Texture2D

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = 3

	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.as_normal_map = as_normal
	tex.noise = noise
	_procedural_noise_cache[key] = tex
	return tex


func _instantiate_landmark(spec: Dictionary) -> void:
	var landmark_id: String = str(spec.get("id", "landmark"))
	var holder := Node3D.new()
	holder.name = _to_node_name(landmark_id)
	holder.position = _array_to_vec3(spec.get("world_position", [0.0, 0.0, 0.0]), Vector3.ZERO)
	holder.rotation_degrees = _array_to_vec3(spec.get("rotation_deg", [0.0, 0.0, 0.0]), Vector3.ZERO)
	holder.scale = _array_to_vec3(spec.get("scale", [1.0, 1.0, 1.0]), Vector3.ONE)
	_landmarks_container.add_child(holder)

	var preferred_path: String = str(spec.get("preferred_path", ""))
	var fallback_path: String = str(spec.get("fallback_path", ""))
	var vis_range: float = float(spec.get("visibility_range_end", default_visibility_range))

	var resolved_path: String = ""
	var instance: Node3D = null

	if prefer_private_content and not preferred_path.is_empty():
		instance = _load_glb_or_scene(preferred_path)
		if instance != null:
			resolved_path = preferred_path

	if instance == null and not fallback_path.is_empty() and fallback_path != preferred_path:
		instance = _load_glb_or_scene(fallback_path)
		if instance != null:
			resolved_path = fallback_path
	elif instance == null and not preferred_path.is_empty():
		instance = _load_glb_or_scene(preferred_path)
		if instance != null:
			resolved_path = preferred_path

	var loaded_ok: bool = instance != null
	if instance != null:
		instance.name = "Model"
		holder.add_child(instance)
		_audit_materials_and_optimize(instance, vis_range)
		if generate_trimesh_collision:
			var colliders_built: int = _generate_trimesh_collisions(instance)
			if colliders_built == 0:
				_add_fallback_box_collider(holder, spec)
	else:
		push_warning("V3CbdEastgateMbarePack: Could not load landmark '%s' (preferred=%s, fallback=%s)." % [
			landmark_id, preferred_path, fallback_path
		])
		_add_fallback_box_collider(holder, spec)

	_loaded_landmarks.append(_build_landmark_record(spec, resolved_path, loaded_ok))


func _resolve_best_asset_path(spec: Dictionary) -> String:
	var preferred_path: String = str(spec.get("preferred_path", ""))
	var fallback_path: String = str(spec.get("fallback_path", ""))
	if prefer_private_content and not preferred_path.is_empty() and _asset_exists(preferred_path):
		return preferred_path
	if not fallback_path.is_empty() and _asset_exists(fallback_path):
		return fallback_path
	return preferred_path if not preferred_path.is_empty() else fallback_path


func _asset_exists(res_path: String) -> bool:
	if res_path.is_empty():
		return false
	if ResourceLoader.exists(res_path):
		return true
	if FileAccess.file_exists(res_path):
		return true
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	return FileAccess.file_exists(abs_path)


## Loads either an imported Godot resource (PackedScene / imported GLB) or a
## raw `.glb` file via `GLTFDocument` (required for `.gdignore`d `private_content/`).
func _load_glb_or_scene(res_path: String) -> Node3D:
	if res_path.is_empty():
		return null

	if ResourceLoader.exists(res_path):
		var packed: PackedScene = load(res_path) as PackedScene
		if packed != null:
			return packed.instantiate() as Node3D

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		if FileAccess.file_exists(res_path):
			abs_path = res_path
		else:
			return null

	if abs_path.to_lower().ends_with(".glb") or abs_path.to_lower().ends_with(".gltf"):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err: Error = doc.append_from_file(abs_path, state)
		if err == OK:
			var generated: Node = doc.generate_scene(state)
			if generated is Node3D:
				return generated as Node3D
			if generated != null:
				generated.queue_free()

	return null


## V3 Material Audit & Performance Pass:
## 1. Ensures every MeshInstance3D surface has a textured PBR material (no untextured grey/white).
## 2. Clamps roughness >= 0.65 and metallic <= 0.15 on all non-glass/chrome surfaces (zero glare).
## 3. Sets tiered visibility_range_end and disables shadow casting on tiny decorative meshes.
func _audit_materials_and_optimize(node: Node, landmark_vis_range: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var extent: float = _mesh_max_extent(mi)
			if extent < TINY_PROP_EXTENT_M:
				mi.visibility_range_end = tiny_prop_visibility_range
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif extent < SMALL_PROP_EXTENT_M:
				mi.visibility_range_end = small_prop_visibility_range
				if extent < 2.5:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif extent < MEDIUM_STRUCT_EXTENT_M:
				mi.visibility_range_end = minf(landmark_vis_range, 550.0)
			else:
				mi.visibility_range_end = landmark_vis_range

			var surf_count: int = mi.mesh.get_surface_count()
			if mi.material_override != null:
				mi.material_override = _audit_single_material(mi.material_override, mi.name, "")
			else:
				for surf_idx: int in range(surf_count):
					var surf_name: String = mi.mesh.surface_get_name(surf_idx)
					var active_mat: Material = mi.get_active_material(surf_idx)
					var audited: Material = _audit_single_material(active_mat, mi.name, surf_name)
					if audited != active_mat:
						mi.set_surface_override_material(surf_idx, audited)
	elif node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = landmark_vis_range

	for child: Node in node.get_children():
		_audit_materials_and_optimize(child, landmark_vis_range)


func _audit_single_material(mat: Material, mesh_name: String, surf_name: String) -> Material:
	var hint_text: String = (mesh_name + " " + surf_name + " " + (mat.resource_name if mat != null else "")).to_lower()
	var is_glass_or_chrome: bool = _is_glass_or_chrome_hint(hint_text, mat)

	# Case 1: Missing material -> assign cached triplanar PBR material immediately.
	if mat == null:
		return _pick_cached_triplanar_material(hint_text, is_glass_or_chrome)

	var cache_key: int = mat.get_instance_id()
	if _audited_material_cache.has(cache_key):
		return _audited_material_cache[cache_key] as Material

	if mat is BaseMaterial3D:
		var bmat := mat as BaseMaterial3D
		# Case 2: Dedicated glass or chrome -> preserve reflections/transparency, cache as-is.
		if is_glass_or_chrome:
			_audited_material_cache[cache_key] = bmat
			return bmat

		# Case 3: Untextured non-glass surface -> replace with cached triplanar PBR material
		# (or attach cached triplanar noise texture while preserving distinct albedo tint).
		if bmat.albedo_texture == null:
			var fallback_key: String = _classify_surface_pbr_key(hint_text)
			var base_cached: StandardMaterial3D = _pbr_material_cache.get(fallback_key, _pbr_material_cache["concrete"]) as StandardMaterial3D
			var col: Color = bmat.albedo_color
			var is_neutral_grey_white: bool = absf(col.r - col.g) < 0.06 and absf(col.g - col.b) < 0.06 and col.r > 0.35
			if is_neutral_grey_white:
				_audited_material_cache[cache_key] = base_cached
				return base_cached

			var tinted := bmat.duplicate() as BaseMaterial3D
			tinted.albedo_texture = base_cached.albedo_texture
			if tinted.normal_texture == null and base_cached.normal_texture != null:
				tinted.normal_enabled = true
				tinted.normal_texture = base_cached.normal_texture
				tinted.normal_scale = 0.55
			tinted.uv1_triplanar = true
			tinted.uv1_world_triplanar = true
			tinted.uv1_scale = base_cached.uv1_scale
			tinted.roughness = maxf(tinted.roughness, MIN_NON_GLASS_ROUGHNESS)
			tinted.metallic = minf(tinted.metallic, MAX_NON_GLASS_METALLIC)
			tinted.metallic_specular = minf(tinted.metallic_specular, MAX_NON_GLASS_SPECULAR)
			_audited_material_cache[cache_key] = tinted
			return tinted

		# Case 4: Textured non-glass material -> clamp roughness & metallic to eliminate glare.
		if bmat.roughness < MIN_NON_GLASS_ROUGHNESS or bmat.metallic > MAX_NON_GLASS_METALLIC or bmat.metallic_specular > MAX_NON_GLASS_SPECULAR:
			var clamped := bmat.duplicate() as BaseMaterial3D
			clamped.roughness = maxf(clamped.roughness, MIN_NON_GLASS_ROUGHNESS)
			clamped.metallic = minf(clamped.metallic, MAX_NON_GLASS_METALLIC)
			clamped.metallic_specular = minf(clamped.metallic_specular, MAX_NON_GLASS_SPECULAR)
			_audited_material_cache[cache_key] = clamped
			return clamped

		_audited_material_cache[cache_key] = bmat
		return bmat

	_audited_material_cache[cache_key] = mat
	return mat


func _is_glass_or_chrome_hint(hint_text: String, mat: Material) -> bool:
	for token: String in ["glass", "window", "glaz", "chrome", "mirror", "curtainwall", "skylight"]:
		if hint_text.contains(token):
			return true
	if mat is BaseMaterial3D:
		var bmat := mat as BaseMaterial3D
		if bmat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and bmat.albedo_color.a < 0.92:
			return true
	return false


func _classify_surface_pbr_key(hint_text: String) -> String:
	if hint_text.contains("asphalt") or hint_text.contains("tarmac") or hint_text.contains("road") or hint_text.contains("pave") or hint_text.contains("apron"):
		return "asphalt"
	if hint_text.contains("brick") or hint_text.contains("terracotta") or hint_text.contains("clay") or hint_text.contains("tile"):
		return "brick"
	if hint_text.contains("plaster") or hint_text.contains("stucco") or hint_text.contains("facade") or hint_text.contains("wall") or hint_text.contains("fascia"):
		return "plaster"
	return "concrete"


func _pick_cached_triplanar_material(hint_text: String, is_glass: bool) -> StandardMaterial3D:
	if is_glass:
		return _pbr_material_cache["glass"] as StandardMaterial3D
	var key: String = _classify_surface_pbr_key(hint_text)
	return _pbr_material_cache.get(key, _pbr_material_cache["concrete"]) as StandardMaterial3D


func _mesh_max_extent(mi: MeshInstance3D) -> float:
	if mi == null or mi.mesh == null:
		return 0.0
	var size: Vector3 = mi.get_aabb().size
	return maxf(size.x, maxf(size.y, size.z))


## Recursively creates clean, lightweight static trimesh collision on structural
## and walkable MeshInstance3D nodes (skipping tiny decorative props to preserve
## high FPS) so the player can walk on plazas/floors and collide with walls.
func _generate_trimesh_collisions(node: Node) -> int:
	var created: int = 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var extent: float = _mesh_max_extent(mi)
			if extent >= MIN_COLLIDER_EXTENT_M:
				var existing_bodies: int = 0
				for child: Node in mi.get_children():
					if child is StaticBody3D:
						existing_bodies += 1
				if existing_bodies == 0:
					var vert_count: int = _estimate_mesh_vertices(mi.mesh)
					if vert_count <= MAX_TRIMESH_VERTS:
						mi.create_trimesh_collision()
					else:
						_add_mesh_aabb_collider(mi)
				for child: Node in mi.get_children():
					if child is StaticBody3D:
						var body := child as StaticBody3D
						body.collision_layer = 1
						body.collision_mask = 0
						created += 1

	for child: Node in node.get_children():
		if child is StaticBody3D:
			continue
		created += _generate_trimesh_collisions(child)
	return created


func _estimate_mesh_vertices(mesh: Mesh) -> int:
	var total: int = 0
	if mesh is ArrayMesh:
		var am := mesh as ArrayMesh
		for i: int in range(am.get_surface_count()):
			total += am.surface_get_array_len(i)
	return total


func _add_mesh_aabb_collider(mi: MeshInstance3D) -> void:
	var aabb: AABB = mi.get_aabb()
	if aabb.size.length_squared() < 0.01:
		return
	var body := StaticBody3D.new()
	body.name = "LightweightBoxCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = aabb.size
	shape.shape = box
	shape.position = aabb.get_center()
	body.add_child(shape)
	mi.add_child(body)


func _add_fallback_box_collider(holder: Node3D, spec: Dictionary) -> void:
	var size_vec: Vector3 = _array_to_vec3(spec.get("fallback_collider_size", [24.0, 12.0, 24.0]), Vector3(24.0, 12.0, 24.0))
	var body := StaticBody3D.new()
	body.name = "FallbackCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size_vec
	shape.shape = box
	shape.position.y = size_vec.y * 0.5
	body.add_child(shape)
	holder.add_child(body)


func _place_corridor_streetlights(light_specs: Array) -> int:
	var shared_cyl := CylinderMesh.new()
	shared_cyl.top_radius = 0.08
	shared_cyl.bottom_radius = 0.14
	shared_cyl.height = 7.5
	shared_cyl.radial_segments = 8

	var shared_arm := BoxMesh.new()
	shared_arm.size = Vector3(1.1, 0.10, 0.10)

	var shared_head := BoxMesh.new()
	shared_head.size = Vector3(0.75, 0.18, 0.32)

	var count: int = 0
	for i: int in range(light_specs.size()):
		var entry_var: Variant = light_specs[i]
		if not (entry_var is Dictionary):
			continue
		var spec: Dictionary = entry_var as Dictionary
		var pos: Vector3 = _array_to_vec3(spec.get("world_position", [0.0, 0.0, 0.0]), Vector3.ZERO)
		var yaw_deg: float = float(spec.get("yaw_deg", 0.0))

		var pole_root := HarareStreetlightPole.new()
		pole_root.name = "Streetlight_%02d" % i
		pole_root.position = pos
		pole_root.rotation_degrees.y = yaw_deg
		pole_root.mat_on = _lamp_material_on
		pole_root.mat_off = _lamp_material_off
		pole_root._dusk_active = lights_start_active
		_streetlights_container.add_child(pole_root)

		var pole_mesh := MeshInstance3D.new()
		pole_mesh.name = "Pole"
		pole_mesh.mesh = shared_cyl
		pole_mesh.position.y = 3.75
		pole_mesh.material_override = _pole_material
		pole_mesh.visibility_range_end = streetlight_visibility_range
		pole_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pole_root.add_child(pole_mesh)

		var arm_mesh := MeshInstance3D.new()
		arm_mesh.name = "Arm"
		arm_mesh.mesh = shared_arm
		arm_mesh.position = Vector3(0.45, 7.45, 0.0)
		arm_mesh.material_override = _pole_material
		arm_mesh.visibility_range_end = streetlight_visibility_range
		arm_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pole_root.add_child(arm_mesh)

		var head_mesh := MeshInstance3D.new()
		head_mesh.name = "LampHead"
		head_mesh.mesh = shared_head
		head_mesh.position = Vector3(0.85, 7.36, 0.0)
		head_mesh.material_override = _lamp_material_on if lights_start_active else _lamp_material_off
		head_mesh.visibility_range_end = streetlight_visibility_range
		head_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pole_root.add_child(head_mesh)

		var light := OmniLight3D.new()
		light.name = "WarmLamp"
		light.position = Vector3(0.85, 7.10, 0.0)
		light.light_color = Color(1.0, 0.88, 0.66)
		light.light_energy = 2.2
		light.omni_range = 20.0
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		light.visible = lights_start_active
		pole_root.add_child(light)

		pole_root.lamp_mesh = head_mesh
		pole_root.omni_light = light
		count += 1

	return count


func _build_landmark_record(spec: Dictionary, resolved_path: String, loaded: bool) -> Dictionary:
	var world_pos: Vector3 = _array_to_vec3(spec.get("world_position", [0.0, 0.0, 0.0]), Vector3.ZERO)
	var spawn_pos: Vector3 = _array_to_vec3(spec.get("teleport_spawn", [world_pos.x, 1.0, world_pos.z + 25.0]), world_pos + Vector3(0.0, 1.0, 25.0))
	return {
		"id": str(spec.get("id", "")),
		"name": str(spec.get("name", "")),
		"district": str(spec.get("district", "")),
		"category": str(spec.get("category", "landmark")),
		"position": world_pos,
		"spawn_position": spawn_pos,
		"teleport_spawn": spawn_pos,
		"teleport_yaw_deg": float(spec.get("teleport_yaw_deg", 0.0)),
		"rotation_deg": _array_to_vec3(spec.get("rotation_deg", [0.0, 0.0, 0.0]), Vector3.ZERO),
		"lat": float(spec.get("lat", -17.8292)),
		"lon": float(spec.get("lon", 31.0522)),
		"asset_path": resolved_path,
		"preferred_path": str(spec.get("preferred_path", "")),
		"fallback_path": str(spec.get("fallback_path", "")),
		"loaded": loaded,
		"description": str(spec.get("description", "")),
	}


func _load_manifest() -> Dictionary:
	var candidate_paths: Array[String] = []
	if not manifest_path.is_empty():
		candidate_paths.append(manifest_path)

	var script_res: Resource = get_script()
	if script_res != null and not script_res.resource_path.is_empty():
		candidate_paths.append(script_res.resource_path.get_base_dir().path_join("cbd_mbare_manifest.json"))

	candidate_paths.append("res://data/v3/cbd_mbare_manifest.json")
	candidate_paths.append("res://v3_agents/07_cbd_eastgate_mbare/cbd_mbare_manifest.json")

	for path: String in candidate_paths:
		if FileAccess.file_exists(path):
			var raw: String = FileAccess.get_file_as_string(path)
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				return parsed as Dictionary

	return _get_embedded_manifest()


func _array_to_vec3(val: Variant, fallback: Vector3) -> Vector3:
	if val is Vector3:
		return val as Vector3
	if val is Array:
		var arr := val as Array
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


func _to_node_name(raw_id: String) -> String:
	var parts: PackedStringArray = raw_id.split("_", false)
	var out: String = ""
	for p: String in parts:
		out += p.capitalize()
	return out if not out.is_empty() else "Landmark"


func _get_embedded_manifest() -> Dictionary:
	return {
		"landmarks": [
			{
				"id": "rbz_tower",
				"name": "Reserve Bank of Zimbabwe (RBZ Tower)",
				"district": "Central CBD",
				"category": "landmark",
				"preferred_path": "res://assets/blender/central_harare/rbz_tower.glb",
				"fallback_path": "res://assets/blender/central_harare/rbz_tower.glb",
				"lat": -17.8266,
				"lon": 31.0488,
				"world_position": [-360.31, 0.0, -287.49],
				"scale": [1.0, 1.0, 1.0],
				"rotation_deg": [0.0, 0.0, 0.0],
				"teleport_spawn": [-360.31, 1.0, -242.0],
				"teleport_yaw_deg": 0.0,
				"fallback_collider_size": [76.0, 122.0, 62.7],
				"visibility_range_end": 1100.0,
				"description": "28-storey Reserve Bank of Zimbabwe tower on Samora Machel Ave."
			},
			{
				"id": "joina_city_tower",
				"name": "Joina City Tower",
				"district": "Central CBD",
				"category": "landmark",
				"preferred_path": "res://assets/blender/central_harare/joina_city_tower.glb",
				"fallback_path": "res://assets/blender/central_harare/joina_city_tower.glb",
				"lat": -17.8318,
				"lon": 31.0468,
				"world_position": [-572.26, 0.0, 287.49],
				"scale": [1.0, 1.0, 1.0],
				"rotation_deg": [0.0, 0.0, 0.0],
				"teleport_spawn": [-572.26, 1.0, 334.0],
				"teleport_yaw_deg": 0.0,
				"fallback_collider_size": [88.0, 112.0, 68.6],
				"visibility_range_end": 1100.0,
				"description": "Harare CBD commercial skyscraper and retail podium at Jason Moyo Ave & Julius Nyerere Way."
			},
			{
				"id": "first_street_mall",
				"name": "First Street Pedestrian Mall",
				"district": "Central CBD",
				"category": "plaza",
				"preferred_path": "res://assets/blender/central_harare/first_street_mall_canopy.glb",
				"fallback_path": "res://assets/blender/central_harare/first_street_mall_canopy.glb",
				"lat": -17.8292,
				"lon": 31.0493,
				"world_position": [-307.32, 0.0, 0.0],
				"scale": [1.0, 1.0, 1.0],
				"rotation_deg": [0.0, 90.0, 0.0],
				"teleport_spawn": [-307.32, 1.0, 16.5],
				"teleport_yaw_deg": 0.0,
				"fallback_collider_size": [51.0, 10.1, 21.8],
				"visibility_range_end": 950.0,
				"description": "Iconic pedestrianised CBD promenade and shaded market canopy along First Street."
			},
			{
				"id": "africa_unity_square",
				"name": "Africa Unity Square",
				"district": "Central CBD",
				"category": "plaza",
				"preferred_path": "res://assets/blender/central_harare/africa_unity_square_fountain.glb",
				"fallback_path": "res://assets/blender/central_harare/africa_unity_square_fountain.glb",
				"lat": -17.8295,
				"lon": 31.0525,
				"world_position": [31.79, 0.0, 33.17],
				"scale": [1.0, 1.0, 1.0],
				"rotation_deg": [0.0, 0.0, 0.0],
				"teleport_spawn": [31.79, 1.0, 56.5],
				"teleport_yaw_deg": 0.0,
				"fallback_collider_size": [35.0, 7.8, 35.0],
				"visibility_range_end": 950.0,
				"description": "Historic central Harare civic park and radial stone fountain beside Parliament."
			},
			{
				"id": "eastgate_centre",
				"name": "Eastgate Centre",
				"district": "Eastgate & Fourth Street",
				"category": "landmark",
				"preferred_path": "res://private_content/Eastgate.glb",
				"fallback_path": "res://assets/blender/central_harare/eastgate_biomimetic_centre.glb",
				"lat": -17.8316,
				"lon": 31.0537,
				"world_position": [158.96, 0.0, 265.38],
				"scale": [1.0, 1.0, 1.0],
				"rotation_deg": [0.0, 0.0, 0.0],
				"teleport_spawn": [158.96, 1.0, 306.5],
				"teleport_yaw_deg": 0.0,
				"fallback_collider_size": [83.6, 39.0, 62.0],
				"visibility_range_end": 1000.0,
				"description": "Mick Pearce's termite-mound biomimetic shopping mall and office atrium on Robert Mugabe Rd."
			},
			{
				"id": "fourth_street_rank",
				"name": "Fourth Street Kombi Rank",
				"district": "Eastgate & Fourth Street",
				"category": "transit",
				"preferred_path": "res://assets/blender/central_harare/fourth_street_kombi_rank.glb",
				"fallback_path": "res://assets/blender/central_harare/fourth_street_kombi_rank.glb",
				"lat": -17.8290,
				"lon": 31.0558,
				"world_position": [381.51, 0.0, -22.11],
				"scale": [1.0, 1.0, 1.0],
				"rotation_deg": [0.0, 0.0, 0.0],
				"teleport_spawn": [381.51, 1.0, 4.5],
				"teleport_yaw_deg": 0.0,
				"fallback_collider_size": [57.6, 14.5, 38.1],
				"visibility_range_end": 950.0,
				"description": "Major eastern CBD kombi and bus terminus serving Msasa, Mabvuku, and Highlands."
			},
			{
				"id": "mbare_musika",
				"name": "Mbare Musika",
				"district": "Mbare",
				"category": "market",
				"preferred_path": "res://private_content/Mbare_V7.glb",
				"fallback_path": "res://assets/blender/mbare/mbare_musika_market_shed.glb",
				"lat": -17.8588,
				"lon": 31.0385,
				"world_position": [-1451.84, 0.0, 3272.99],
				"scale": [1.0, 1.0, 1.0],
				"rotation_deg": [0.0, 0.0, 0.0],
				"teleport_spawn": [-1451.84, 1.0, 3299.0],
				"teleport_yaw_deg": 0.0,
				"fallback_collider_size": [52.0, 8.0, 36.0],
				"visibility_range_end": 950.0,
				"description": "Harare's bustling wholesale produce market and long-distance bus terminus in Mbare."
			},
			{
				"id": "rufaro_stadium",
				"name": "Rufaro Stadium",
				"district": "Mbare",
				"category": "stadium",
				"preferred_path": "res://assets/blender/mbare/rufaro_stadium_stand.glb",
				"fallback_path": "res://assets/blender/mbare/rufaro_stadium_stand.glb",
				"lat": -17.8615,
				"lon": 31.0410,
				"world_position": [-1186.91, 0.0, 3571.54],
				"scale": [1.0, 1.0, 1.0],
				"rotation_deg": [0.0, -12.0, 0.0],
				"teleport_spawn": [-1180.0, 1.0, 3604.0],
				"teleport_yaw_deg": -12.0,
				"fallback_collider_size": [68.0, 31.2, 42.0],
				"visibility_range_end": 1000.0,
				"description": "Historic Mbare football stadium and covered grandstand."
			}
		],
		"streetlights": [
			{"corridor": "Samora Machel Ave", "world_position": [-551.07, 0.0, -265.38], "yaw_deg": 0.0},
			{"corridor": "Samora Machel Ave", "world_position": [-360.31, 0.0, -265.38], "yaw_deg": 0.0},
			{"corridor": "Samora Machel Ave", "world_position": [-180.16, 0.0, -265.38], "yaw_deg": 0.0},
			{"corridor": "Samora Machel Ave", "world_position": [0.0, 0.0, -265.38], "yaw_deg": 0.0},
			{"corridor": "Samora Machel Ave", "world_position": [243.74, 0.0, -265.38], "yaw_deg": 0.0},
			{"corridor": "First Street", "world_position": [-307.32, 0.0, -154.80], "yaw_deg": 90.0},
			{"corridor": "First Street", "world_position": [-307.32, 0.0, 0.0], "yaw_deg": 90.0},
			{"corridor": "First Street", "world_position": [-307.32, 0.0, 154.80], "yaw_deg": 90.0},
			{"corridor": "First Street", "world_position": [-498.08, 0.0, 254.32], "yaw_deg": 0.0},
			{"corridor": "First Street", "world_position": [-127.17, 0.0, 254.32], "yaw_deg": 0.0},
			{"corridor": "Fourth Street & Eastgate", "world_position": [402.70, 0.0, -243.26], "yaw_deg": 90.0},
			{"corridor": "Fourth Street & Eastgate", "world_position": [243.74, 0.0, -22.11], "yaw_deg": 90.0},
			{"corridor": "Fourth Street & Eastgate", "world_position": [84.78, 0.0, 33.17], "yaw_deg": 0.0},
			{"corridor": "Fourth Street & Eastgate", "world_position": [31.79, 0.0, 221.15], "yaw_deg": 0.0},
			{"corridor": "Fourth Street & Eastgate", "world_position": [296.73, 0.0, 221.15], "yaw_deg": 0.0},
			{"corridor": "Mbare", "world_position": [-1504.83, 0.0, 2797.52], "yaw_deg": 90.0},
			{"corridor": "Mbare", "world_position": [-1451.84, 0.0, 3073.96], "yaw_deg": 90.0},
			{"corridor": "Mbare", "world_position": [-1398.85, 0.0, 3350.39], "yaw_deg": 90.0},
			{"corridor": "Mbare", "world_position": [-1292.88, 0.0, 3626.83], "yaw_deg": 90.0},
			{"corridor": "Mbare", "world_position": [-1186.91, 0.0, 3847.98], "yaw_deg": 90.0}
		]
	}

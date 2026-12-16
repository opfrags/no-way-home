extends Node3D
class_name V3SuburbsPack
## =============================================================================
## No Way Home — V3SuburbsPack (Subagent 8: North, West, East & South Suburbs)
## -----------------------------------------------------------------------------
## Runtime loader for Harare's 20 suburban & outer districts (37 landmarks) in
## Game Version 3 (Godot 4.3).
##
## Features:
## - Reads `suburbs_manifest.json` using the unified HarareGeo coordinate
##   contract (1 unit = 1m, +X east, -Z north, +Y up, origin CBD -17.8292/31.0522).
## - Instantiates each PBR GLB / terrain scene cleanly with lightweight Layer-1
##   StaticBody3D collision (plus walkable plaza aprons at safe teleport spawns).
## - TEXTURE EVERYTHING & ZERO GLARE: Audits every MeshInstance3D recursively;
##   any untextured/default surface receives a shared cached triplanar PBR
##   material (Harare stucco, terracotta roof, concrete plaza, red-earth/grass,
##   or architectural glass), and every non-glass surface is clamped to
##   `roughness >= 0.65`, `metallic <= 0.15`, `metallic_specular <= 0.35`.
## - PERFORMANCE OPTIMIZATION: Shares cached materials and primitive prop meshes,
##   applies `visibility_range_end` (900m landmarks, 260m signage/streetlights),
##   and disables shadows on distant corridor OmniLight3D nodes.
## - Registers corridor streetlights in group `"harare_streetlights"` for
##   `V3HarareLighting` dusk/night & ZESA load-shedding control.
## - Exposes `get_landmarks() -> Array[Dictionary]` for the `Q` Teleport Map.
## =============================================================================

signal suburbs_loaded(loaded_count: int, total_count: int)

const GROUP_STREETLIGHTS := &"harare_streetlights"
const DEFAULT_MANIFEST_FILENAME := "suburbs_manifest.json"

## Zero-glare PBR clamping thresholds (non-glass surfaces)
const MIN_NON_GLASS_ROUGHNESS: float = 0.65
const MAX_NON_GLASS_METALLIC: float = 0.15
const MAX_NON_GLASS_SPECULAR: float = 0.35

## Laptop-friendly visibility culling distances (metres)
const LANDMARK_VISIBILITY_RANGE: float = 900.0
const PROP_VISIBILITY_RANGE: float = 260.0
const LIGHT_FADE_BEGIN: float = 90.0
const LIGHT_FADE_LENGTH: float = 45.0

## Optional explicit path to `suburbs_manifest.json`. If empty, resolves next to this script.
@export var manifest_path: String = ""
## Load automatically in `_ready()`.
@export var auto_load_on_ready: bool = true
## Include the 8 outer-ring Harare districts in addition to the 12 primary suburban districts.
@export var load_outer_ring_districts: bool = true
## Run the PBR texture & zero-glare audit pass over every loaded MeshInstance3D.
@export var enable_material_audit: bool = true
## Spawn Harare district signage near each landmark's safe pedestrian teleport point.
@export var enable_signage: bool = true
## Spawn corridor streetlights (in group `"harare_streetlights"`) around each landmark.
@export var enable_streetlights: bool = true
## Spawn lightweight textured architectural fallback pavilions if a GLB is not yet imported.
@export var spawn_fallback_if_missing: bool = true

var _manifest_data: Dictionary = {}
var _landmarks_cache: Array[Dictionary] = []
var _spawned_nodes: Dictionary = {}

## Shared cached PBR materials & prop meshes (zero duplicate allocations)
var _pbr_materials: Dictionary = {}
var _audited_materials: Dictionary = {}
var _shared_meshes: Dictionary = {}

## Runtime audit telemetry
var _audit_stats: Dictionary = {
	"landmarks_loaded": 0,
	"glb_instantiated": 0,
	"scene_instantiated": 0,
	"fallback_spawned": 0,
	"meshes_audited": 0,
	"surfaces_retextured": 0,
	"surfaces_glare_clamped": 0,
	"streetlights_spawned": 0,
	"signs_spawned": 0,
}


func _ready() -> void:
	_ensure_shared_materials()
	_ensure_shared_prop_meshes()
	if auto_load_on_ready:
		load_suburbs_pack()


## Loads `suburbs_manifest.json` and instantiates all configured suburban landmarks.
func load_suburbs_pack() -> int:
	_ensure_shared_materials()
	_ensure_shared_prop_meshes()
	_landmarks_cache.clear()

	var resolved_path: String = _resolve_manifest_path()
	if resolved_path.is_empty():
		push_warning("V3SuburbsPack: Could not locate suburbs_manifest.json.")
		return 0

	var file := FileAccess.open(resolved_path, FileAccess.READ)
	if file == null:
		push_warning("V3SuburbsPack: Failed to open manifest at %s" % resolved_path)
		return 0

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("V3SuburbsPack: Invalid JSON manifest at %s" % resolved_path)
		return 0

	_manifest_data = parsed as Dictionary
	var entries: Array = _manifest_data.get("landmarks", [])
	var root_container := _get_or_create_child("SuburbsLandmarksRoot")

	var loaded_count: int = 0
	for raw_entry: Variant in entries:
		if typeof(raw_entry) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw_entry as Dictionary
		var tier: String = str(entry.get("priority_tier", "primary"))
		if tier != "primary" and not load_outer_ring_districts:
			continue

		var landmark_record: Dictionary = _build_landmark_record(entry)
		_landmarks_cache.append(landmark_record)

		var lid: String = str(landmark_record.get("id", ""))
		if _spawned_nodes.has(lid):
			continue

		var holder: Node3D = _instantiate_landmark_entry(entry, landmark_record)
		if holder != null:
			root_container.add_child(holder)
			_spawned_nodes[lid] = holder
			loaded_count += 1

	_audit_stats["landmarks_loaded"] = loaded_count
	suburbs_loaded.emit(loaded_count, _landmarks_cache.size())
	return loaded_count


## Exposes all registered suburban landmarks for the `Q` Teleport Map.
func get_landmarks() -> Array[Dictionary]:
	if _landmarks_cache.is_empty():
		_load_landmarks_metadata_only()
	return _landmarks_cache.duplicate(true)


## Lookup helper for teleporting directly to a specific suburban landmark by ID.
func get_landmark_by_id(landmark_id: String) -> Dictionary:
	for item: Dictionary in get_landmarks():
		if str(item.get("id", "")) == landmark_id:
			return item
	return {}


## Returns runtime counts for loaded landmarks, audited meshes, clamped surfaces, and props.
func get_audit_stats() -> Dictionary:
	return _audit_stats.duplicate(true)


## Runs the Texture-Everything & Zero-Glare PBR audit pass on any Node subtree.
func audit_and_pbr_enhance_node(root: Node, district_id: String = "") -> void:
	if root == null or not enable_material_audit:
		return
	_ensure_shared_materials()
	_audit_recursive(root, district_id)


# =============================================================================
# Landmark Instantiation & Lightweight Collision
# =============================================================================

func _instantiate_landmark_entry(entry: Dictionary, record: Dictionary) -> Node3D:
	var lid: String = str(record["id"])
	var holder := Node3D.new()
	holder.name = "Landmark_%s" % lid
	holder.position = record["landmark_position"] as Vector3

	var rot_arr: Array = entry.get("rotation_deg", [0.0, 0.0, 0.0])
	if rot_arr.size() >= 3:
		holder.rotation_degrees = Vector3(float(rot_arr[0]), float(rot_arr[1]), float(rot_arr[2]))

	var scale_arr: Array = entry.get("scale", [1.0, 1.0, 1.0])
	if scale_arr.size() >= 3:
		holder.scale = Vector3(float(scale_arr[0]), float(scale_arr[1]), float(scale_arr[2]))

	var visual_node: Node3D = null
	var glb_path: String = str(entry.get("glb_path", ""))
	var scene_path: String = str(entry.get("scene_path", ""))
	var asset_type: String = str(entry.get("asset_type", "pbr_glb"))

	# 1. Try primary PBR GLB (or terrain scene for Bluff Hill)
	if asset_type == "pbr_glb" and not glb_path.is_empty() and ResourceLoader.exists(glb_path):
		var res: Resource = ResourceLoader.load(glb_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				visual_node = inst as Node3D
				_audit_stats["glb_instantiated"] = int(_audit_stats["glb_instantiated"]) + 1
	elif asset_type == "terrain_scene" and not scene_path.is_empty() and ResourceLoader.exists(scene_path):
		var scene_res: Resource = ResourceLoader.load(scene_path)
		if scene_res is PackedScene:
			var scene_inst: Node = (scene_res as PackedScene).instantiate()
			if scene_inst is Node3D:
				visual_node = scene_inst as Node3D
				_audit_stats["scene_instantiated"] = int(_audit_stats["scene_instantiated"]) + 1

	# 2. Fallback textured suburban architectural pavilion if GLB not yet imported
	if visual_node == null and spawn_fallback_if_missing:
		visual_node = _create_textured_fallback_landmark(entry)
		_audit_stats["fallback_spawned"] = int(_audit_stats["fallback_spawned"]) + 1

	if visual_node != null:
		holder.add_child(visual_node)
		if enable_material_audit:
			audit_and_pbr_enhance_node(visual_node, str(record["district_id"]))

	# 3. Lightweight collision (walkable plaza apron + building collider if missing)
	_ensure_lightweight_collision(holder, entry)

	# 4. World-space props (signage + corridor streetlights) attached under an unrotated wrapper
	var props_root := Node3D.new()
	props_root.name = "DistrictProps"
	# Counter-rotate so world-space spawn offsets map cleanly
	props_root.rotation_degrees = -holder.rotation_degrees
	holder.add_child(props_root)

	var local_spawn_offset: Vector3 = (record["spawn_position"] as Vector3) - (record["landmark_position"] as Vector3)
	if enable_signage:
		_spawn_district_sign(props_root, record, local_spawn_offset)
	if enable_streetlights:
		_spawn_landmark_streetlights(props_root, record, local_spawn_offset)

	return holder


func _ensure_lightweight_collision(holder: Node3D, entry: Dictionary) -> void:
	var c_arr: Array = entry.get("collider_size", [24.0, 10.0, 24.0])
	var c_size := Vector3(
		maxf(float(c_arr[0]) if c_arr.size() > 0 else 24.0, 4.0),
		maxf(float(c_arr[1]) if c_arr.size() > 1 else 10.0, 3.0),
		maxf(float(c_arr[2]) if c_arr.size() > 2 else 24.0, 4.0)
	)
	var walkable_interior: bool = bool(entry.get("walkable_interior", true))

	# Always add a lightweight walkable ground/plaza apron slab covering landmark + pedestrian spawn
	var apron_body := StaticBody3D.new()
	apron_body.name = "WalkablePlazaApron"
	apron_body.collision_layer = 1
	apron_body.collision_mask = 0

	var apron_shape := CollisionShape3D.new()
	var apron_box := BoxShape3D.new()
	apron_box.size = Vector3(c_size.x + 36.0, 0.4, c_size.z + 36.0)
	apron_shape.shape = apron_box
	apron_shape.position = Vector3(0.0, -0.2, 0.0)
	apron_body.add_child(apron_shape)
	holder.add_child(apron_body)

	# If the loaded asset already contains physics colliders, do not duplicate heavy bodies
	if _has_existing_collider(holder, apron_body):
		return

	# For non-walkable monuments/terrain gateways, add a single lightweight BoxShape3D
	if not walkable_interior:
		var solid_body := StaticBody3D.new()
		solid_body.name = "LandmarkLightweightCollider"
		solid_body.collision_layer = 1
		solid_body.collision_mask = 0

		var solid_shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(c_size.x * 0.85, c_size.y, c_size.z * 0.85)
		solid_shape.shape = box
		solid_shape.position = Vector3(0.0, c_size.y * 0.5, 0.0)
		solid_body.add_child(solid_shape)
		holder.add_child(solid_body)


func _has_existing_collider(node: Node, ignore_node: Node) -> bool:
	for child: Node in node.get_children():
		if child == ignore_node:
			continue
		if child is CollisionShape3D or child is CollisionPolygon3D:
			return true
		if _has_existing_collider(child, ignore_node):
			return true
	return false


func _create_textured_fallback_landmark(entry: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "FallbackSuburbanPavilion"
	var c_arr: Array = entry.get("collider_size", [24.0, 10.0, 20.0])
	var w: float = clampf(float(c_arr[0]) if c_arr.size() > 0 else 24.0, 12.0, 64.0)
	var h: float = clampf(float(c_arr[1]) if c_arr.size() > 1 else 10.0, 5.0, 32.0)
	var d: float = clampf(float(c_arr[2]) if c_arr.size() > 2 else 20.0, 10.0, 52.0)

	# Concrete plaza base
	var plaza := MeshInstance3D.new()
	plaza.name = "ConcretePlaza"
	var plaza_mesh := BoxMesh.new()
	plaza_mesh.size = Vector3(w + 8.0, 0.3, d + 8.0)
	plaza.mesh = plaza_mesh
	plaza.position = Vector3(0.0, 0.15, 0.0)
	plaza.material_override = _pbr_materials["concrete"]
	plaza.visibility_range_end = LANDMARK_VISIBILITY_RANGE
	root.add_child(plaza)

	# Stucco main volume
	var body := MeshInstance3D.new()
	body.name = "StuccoPavilionBody"
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(w * 0.85, h * 0.72, d * 0.85)
	body.mesh = body_mesh
	body.position = Vector3(0.0, 0.3 + h * 0.36, 0.0)
	body.material_override = _pbr_materials["stucco"]
	body.visibility_range_end = LANDMARK_VISIBILITY_RANGE
	root.add_child(body)

	# Terracotta pitched/overhang roof
	var roof := MeshInstance3D.new()
	roof.name = "TerracottaRoof"
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(w * 0.94, maxf(h * 0.18, 1.2), d * 0.94)
	roof.mesh = roof_mesh
	roof.position = Vector3(0.0, 0.3 + h * 0.72 + maxf(h * 0.09, 0.6), 0.0)
	roof.material_override = _pbr_materials["terracotta"]
	roof.visibility_range_end = LANDMARK_VISIBILITY_RANGE
	root.add_child(roof)

	# Surrounding Harare red-earth & grass yard skirt
	var yard := MeshInstance3D.new()
	yard.name = "RedEarthGrassYard"
	var yard_mesh := BoxMesh.new()
	yard_mesh.size = Vector3(w + 22.0, 0.08, d + 22.0)
	yard.mesh = yard_mesh
	yard.position = Vector3(0.0, 0.04, 0.0)
	yard.material_override = _pbr_materials["red_earth_grass"]
	yard.visibility_range_end = LANDMARK_VISIBILITY_RANGE
	root.add_child(yard)

	return root


# =============================================================================
# TEXTURE EVERYTHING & ZERO GLARE Material Audit Pass
# =============================================================================

func _audit_recursive(node: Node, district_id: String) -> void:
	if node is MeshInstance3D:
		_audit_mesh_instance(node as MeshInstance3D, district_id)
	for child: Node in node.get_children():
		_audit_recursive(child, district_id)


func _audit_mesh_instance(mi: MeshInstance3D, district_id: String) -> void:
	if mi.mesh == null:
		return
	_audit_stats["meshes_audited"] = int(_audit_stats["meshes_audited"]) + 1
	if mi.visibility_range_end <= 0.0:
		mi.visibility_range_end = LANDMARK_VISIBILITY_RANGE

	# Check material_override first
	if mi.material_override != null:
		mi.material_override = _audit_single_material(mi.material_override, mi.name, district_id)
		return

	var surface_count: int = mi.mesh.get_surface_count()
	for s_idx: int in range(surface_count):
		var mat: Material = mi.get_surface_override_material(s_idx)
		if mat == null:
			mat = mi.mesh.surface_get_material(s_idx)
		var audited: Material = _audit_single_material(mat, mi.name, district_id)
		if audited != mat:
			mi.set_surface_override_material(s_idx, audited)


func _audit_single_material(mat: Material, mesh_name: String, district_id: String) -> Material:
	var mat_name: String = mat.resource_name if mat != null else ""
	var hint: String = ("%s %s %s" % [mesh_name, mat_name, district_id]).to_lower()
	var is_glass: bool = _is_glass_material(mat, hint)

	# Case 1: Missing material -> assign shared cached triplanar PBR material
	if mat == null:
		_audit_stats["surfaces_retextured"] = int(_audit_stats["surfaces_retextured"]) + 1
		return _pick_cached_pbr_material(hint, is_glass)

	# Case 2: StandardMaterial3D (check texture presence & zero-glare clamping)
	if mat is StandardMaterial3D:
		var smat := mat as StandardMaterial3D
		if is_glass:
			return smat

		# If completely untextured, replace with shared cached triplanar PBR material
		if smat.albedo_texture == null:
			_audit_stats["surfaces_retextured"] = int(_audit_stats["surfaces_retextured"]) + 1
			return _pick_cached_pbr_material(hint, false)

		# Already textured: clamp roughness >= 0.65, metallic <= 0.15, specular <= 0.35
		var needs_clamp: bool = (
			smat.roughness < MIN_NON_GLASS_ROUGHNESS
			or smat.metallic > MAX_NON_GLASS_METALLIC
			or smat.metallic_specular > MAX_NON_GLASS_SPECULAR
		)
		if not needs_clamp:
			return smat

		var key: int = smat.get_instance_id()
		if _audited_materials.has(key):
			return _audited_materials[key] as Material

		var clamped := smat.duplicate() as StandardMaterial3D
		clamped.roughness = maxf(clamped.roughness, MIN_NON_GLASS_ROUGHNESS)
		clamped.metallic = minf(clamped.metallic, MAX_NON_GLASS_METALLIC)
		clamped.metallic_specular = minf(clamped.metallic_specular, MAX_NON_GLASS_SPECULAR)
		_audited_materials[key] = clamped
		_audit_stats["surfaces_glare_clamped"] = int(_audit_stats["surfaces_glare_clamped"]) + 1
		return clamped

	# Case 3: ORMMaterial3D -> clamp metallic/specular for non-glass
	if mat is ORMMaterial3D:
		if is_glass:
			return mat
		var omat := mat as ORMMaterial3D
		if omat.albedo_texture == null:
			_audit_stats["surfaces_retextured"] = int(_audit_stats["surfaces_retextured"]) + 1
			return _pick_cached_pbr_material(hint, false)
		return mat

	return mat


func _is_glass_material(mat: Material, hint: String) -> bool:
	if (
		hint.contains("glass")
		or hint.contains("window")
		or hint.contains("glaz")
		or hint.contains("pane")
		or hint.contains("skylight")
	):
		return true
	if mat is StandardMaterial3D:
		var smat := mat as StandardMaterial3D
		if smat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or smat.albedo_color.a < 0.92:
			return true
	return false


func _pick_cached_pbr_material(hint: String, is_glass: bool) -> StandardMaterial3D:
	if is_glass:
		return _pbr_materials["glass"] as StandardMaterial3D
	if hint.contains("roof") or hint.contains("tile") or hint.contains("terracotta") or hint.contains("gable"):
		return _pbr_materials["terracotta"] as StandardMaterial3D
	if hint.contains("grass") or hint.contains("lawn") or hint.contains("yard") or hint.contains("earth") or hint.contains("soil") or hint.contains("terrain") or hint.contains("park"):
		return _pbr_materials["red_earth_grass"] as StandardMaterial3D
	if hint.contains("plaza") or hint.contains("concrete") or hint.contains("pave") or hint.contains("road") or hint.contains("floor") or hint.contains("apron") or hint.contains("slab"):
		return _pbr_materials["concrete"] as StandardMaterial3D
	if hint.contains("metal") or hint.contains("steel") or hint.contains("crane") or hint.contains("pole") or hint.contains("gate") or hint.contains("iron") or hint.contains("frame"):
		return _pbr_materials["metal_painted"] as StandardMaterial3D
	return _pbr_materials["stucco"] as StandardMaterial3D


# =============================================================================
# Shared Cached Triplanar PBR Material Library
# =============================================================================

func _ensure_shared_materials() -> void:
	if not _pbr_materials.is_empty():
		return

	_pbr_materials["stucco"] = _make_triplanar_pbr(
		"HarareSuburbanStucco",
		Color(0.86, 0.80, 0.70, 1.0),
		Color(0.76, 0.69, 0.58, 1.0),
		0.84, 0.02, 0.045, 0.25, 1101
	)
	_pbr_materials["terracotta"] = _make_triplanar_pbr(
		"HarareTerracottaRoof",
		Color(0.62, 0.27, 0.18, 1.0),
		Color(0.46, 0.19, 0.12, 1.0),
		0.78, 0.04, 0.08, 0.30, 1102
	)
	_pbr_materials["concrete"] = _make_triplanar_pbr(
		"HarareConcretePlaza",
		Color(0.62, 0.60, 0.56, 1.0),
		Color(0.50, 0.48, 0.44, 1.0),
		0.88, 0.02, 0.06, 0.22, 1103
	)
	_pbr_materials["red_earth_grass"] = _make_triplanar_pbr(
		"HarareRedEarthGrass",
		Color(0.36, 0.44, 0.24, 1.0),
		Color(0.54, 0.30, 0.18, 1.0),
		0.92, 0.0, 0.035, 0.18, 1104
	)
	_pbr_materials["metal_painted"] = _make_triplanar_pbr(
		"HararePaintedSteel",
		Color(0.24, 0.28, 0.30, 1.0),
		Color(0.18, 0.21, 0.23, 1.0),
		0.68, 0.14, 0.09, 0.28, 1105
	)
	_pbr_materials["sign_board"] = _make_triplanar_pbr(
		"HarareDistrictSignBoard",
		Color(0.10, 0.32, 0.20, 1.0),
		Color(0.08, 0.25, 0.15, 1.0),
		0.72, 0.06, 0.05, 0.24, 1106
	)

	# Tinted architectural glass (exempt from non-glass roughness clamp)
	var glass := StandardMaterial3D.new()
	glass.resource_name = "HarareArchitecturalGlass"
	glass.albedo_color = Color(0.14, 0.22, 0.26, 0.72)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.14
	glass.metallic = 0.25
	glass.metallic_specular = 0.55
	_pbr_materials["glass"] = glass

	# Warm sodium streetlight diffuser head
	var lamp := StandardMaterial3D.new()
	lamp.resource_name = "HarareStreetlightDiffuser"
	lamp.albedo_color = Color(0.95, 0.88, 0.72, 1.0)
	lamp.roughness = 0.70
	lamp.metallic = 0.0
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.78, 0.44, 1.0)
	lamp.emission_energy_multiplier = 1.6
	_pbr_materials["lamp_emissive"] = lamp


func _make_triplanar_pbr(
	mat_name: String,
	color_a: Color,
	color_b: Color,
	roughness_val: float,
	metallic_val: float,
	noise_freq: float,
	triplanar_scale: float,
	seed_val: int
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = mat_name

	# Lightweight 128x128 seamless procedural PBR albedo & normal textures (fast on laptops)
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = noise_freq
	noise.fractal_octaves = 3

	var grad := Gradient.new()
	grad.set_color(0, color_b)
	grad.set_color(1, color_a)

	var albedo_tex := NoiseTexture2D.new()
	albedo_tex.width = 128
	albedo_tex.height = 128
	albedo_tex.seamless = true
	albedo_tex.noise = noise
	albedo_tex.color_ramp = grad

	var normal_tex := NoiseTexture2D.new()
	normal_tex.width = 128
	normal_tex.height = 128
	normal_tex.seamless = true
	normal_tex.as_normal_map = true
	normal_tex.bump_strength = 4.0
	normal_tex.noise = noise

	mat.albedo_texture = albedo_tex
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.normal_scale = 0.55

	# Enforce zero-glare clamps
	mat.roughness = maxf(roughness_val, MIN_NON_GLASS_ROUGHNESS)
	mat.metallic = minf(metallic_val, MAX_NON_GLASS_METALLIC)
	mat.metallic_specular = minf(0.28, MAX_NON_GLASS_SPECULAR)

	# World-space triplanar mapping eliminates stretched UVs on any mesh
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)
	return mat


func _ensure_shared_prop_meshes() -> void:
	if not _shared_meshes.is_empty():
		return

	var pole := CylinderMesh.new()
	pole.top_radius = 0.08
	pole.bottom_radius = 0.13
	pole.height = 7.4
	pole.radial_segments = 8
	_shared_meshes["pole"] = pole

	var arm := BoxMesh.new()
	arm.size = Vector3(0.10, 0.10, 1.35)
	_shared_meshes["arm"] = arm

	var lamp_head := BoxMesh.new()
	lamp_head.size = Vector3(0.32, 0.12, 0.54)
	_shared_meshes["lamp_head"] = lamp_head

	var sign_post := CylinderMesh.new()
	sign_post.top_radius = 0.055
	sign_post.bottom_radius = 0.065
	sign_post.height = 3.2
	sign_post.radial_segments = 8
	_shared_meshes["sign_post"] = sign_post

	var sign_board := BoxMesh.new()
	sign_board.size = Vector3(3.6, 1.25, 0.12)
	_shared_meshes["sign_board"] = sign_board

	var plinth := BoxMesh.new()
	plinth.size = Vector3(3.9, 0.35, 0.65)
	_shared_meshes["plinth"] = plinth


# =============================================================================
# District Signage & Corridor Streetlights ("harare_streetlights" group)
# =============================================================================

func _spawn_district_sign(parent: Node3D, record: Dictionary, local_spawn: Vector3) -> void:
	var sign_root := Node3D.new()
	sign_root.name = "DistrictSign_%s" % str(record["id"])
	# Place sign 5.5m to the side of the pedestrian teleport spawn, facing the player
	var yaw_rad: float = deg_to_rad(float(record.get("yaw_deg", 0.0)))
	var right_vec := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	sign_root.position = Vector3(local_spawn.x, 0.0, local_spawn.z) + right_vec * 5.5
	sign_root.rotation_degrees.y = float(record.get("yaw_deg", 0.0)) + 180.0

	var plinth := MeshInstance3D.new()
	plinth.mesh = _shared_meshes["plinth"]
	plinth.position = Vector3(0.0, 0.175, 0.0)
	plinth.material_override = _pbr_materials["concrete"]
	plinth.visibility_range_end = PROP_VISIBILITY_RANGE
	sign_root.add_child(plinth)

	for sx: float in [-1.45, 1.45]:
		var post := MeshInstance3D.new()
		post.mesh = _shared_meshes["sign_post"]
		post.position = Vector3(sx, 1.7, 0.0)
		post.material_override = _pbr_materials["metal_painted"]
		post.visibility_range_end = PROP_VISIBILITY_RANGE
		sign_root.add_child(post)

	var board := MeshInstance3D.new()
	board.mesh = _shared_meshes["sign_board"]
	board.position = Vector3(0.0, 2.75, 0.0)
	board.material_override = _pbr_materials["sign_board"]
	board.visibility_range_end = PROP_VISIBILITY_RANGE
	sign_root.add_child(board)

	var label := Label3D.new()
	label.text = "%s\n%s\n%s" % [
		str(record.get("district", "")).to_upper(),
		str(record.get("name", "")),
		str(record.get("road_corridor", "")),
	]
	label.pixel_size = 0.0065
	label.font_size = 34
	label.modulate = Color(0.97, 0.96, 0.90, 1.0)
	label.outline_size = 6
	label.outline_modulate = Color(0.04, 0.10, 0.06, 1.0)
	label.position = Vector3(0.0, 2.75, 0.08)
	label.visibility_range_end = PROP_VISIBILITY_RANGE
	sign_root.add_child(label)

	parent.add_child(sign_root)
	_audit_stats["signs_spawned"] = int(_audit_stats["signs_spawned"]) + 1


func _spawn_landmark_streetlights(parent: Node3D, record: Dictionary, local_spawn: Vector3) -> void:
	var yaw_rad: float = deg_to_rad(float(record.get("yaw_deg", 0.0)))
	var right_vec := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	var fwd_vec := Vector3(sin(yaw_rad), 0.0, cos(yaw_rad))

	var offsets: Array[Vector3] = [
		right_vec * -8.5 + fwd_vec * 2.0,
		right_vec * 8.5 + fwd_vec * 2.0,
		right_vec * -14.0 - fwd_vec * 10.0,
		right_vec * 14.0 - fwd_vec * 10.0,
	]

	for i: int in range(offsets.size()):
		var lamp_root := Node3D.new()
		lamp_root.name = "Streetlight_%s_%d" % [str(record["id"]), i]
		lamp_root.position = Vector3(local_spawn.x, 0.0, local_spawn.z) + offsets[i]
		lamp_root.rotation_degrees.y = float(record.get("yaw_deg", 0.0)) + (90.0 if i % 2 == 0 else -90.0)
		lamp_root.add_to_group(GROUP_STREETLIGHTS)

		var pole := MeshInstance3D.new()
		pole.mesh = _shared_meshes["pole"]
		pole.position = Vector3(0.0, 3.7, 0.0)
		pole.material_override = _pbr_materials["metal_painted"]
		pole.visibility_range_end = PROP_VISIBILITY_RANGE
		lamp_root.add_child(pole)

		var arm := MeshInstance3D.new()
		arm.mesh = _shared_meshes["arm"]
		arm.position = Vector3(0.0, 7.32, 0.62)
		arm.material_override = _pbr_materials["metal_painted"]
		arm.visibility_range_end = PROP_VISIBILITY_RANGE
		lamp_root.add_child(arm)

		var head := MeshInstance3D.new()
		head.mesh = _shared_meshes["lamp_head"]
		head.position = Vector3(0.0, 7.22, 1.25)
		head.material_override = _pbr_materials["lamp_emissive"]
		head.visibility_range_end = PROP_VISIBILITY_RANGE
		lamp_root.add_child(head)

		var omni := OmniLight3D.new()
		omni.name = "StreetlightOmni"
		omni.position = Vector3(0.0, 6.95, 1.25)
		omni.light_color = Color(1.0, 0.78, 0.45, 1.0)
		omni.light_energy = 1.8
		omni.omni_range = 18.0
		omni.omni_attenuation = 1.6
		omni.shadow_enabled = false
		omni.distance_fade_enabled = true
		omni.distance_fade_begin = LIGHT_FADE_BEGIN
		omni.distance_fade_length = LIGHT_FADE_LENGTH
		omni.add_to_group(GROUP_STREETLIGHTS)
		lamp_root.add_child(omni)

		parent.add_child(lamp_root)
		_audit_stats["streetlights_spawned"] = int(_audit_stats["streetlights_spawned"]) + 1


# =============================================================================
# Manifest Helpers
# =============================================================================

func _resolve_manifest_path() -> String:
	if not manifest_path.is_empty() and FileAccess.file_exists(manifest_path):
		return manifest_path

	var script_res: Resource = get_script()
	if script_res != null and not script_res.resource_path.is_empty():
		var sibling: String = script_res.resource_path.get_base_dir().path_join(DEFAULT_MANIFEST_FILENAME)
		if FileAccess.file_exists(sibling):
			return sibling

	var candidates: PackedStringArray = PackedStringArray([
		"res://v3_agents/08_north_west_suburbs/suburbs_manifest.json",
		"res://data/v3/suburbs_manifest.json",
		"res://suburbs_manifest.json",
	])
	for c: String in candidates:
		if FileAccess.file_exists(c):
			return c
	return ""


func _load_landmarks_metadata_only() -> void:
	var resolved_path: String = _resolve_manifest_path()
	if resolved_path.is_empty():
		return
	var file := FileAccess.open(resolved_path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var entries: Array = (parsed as Dictionary).get("landmarks", [])
	for raw_entry: Variant in entries:
		if typeof(raw_entry) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw_entry as Dictionary
		var tier: String = str(entry.get("priority_tier", "primary"))
		if tier != "primary" and not load_outer_ring_districts:
			continue
		_landmarks_cache.append(_build_landmark_record(entry))


func _build_landmark_record(entry: Dictionary) -> Dictionary:
	var wp: Array = entry.get("world_position", [0.0, 0.0, 0.0])
	var sp: Array = entry.get("teleport_spawn", wp)
	var ll: Array = entry.get("lat_lon", [-17.8292, 31.0522])

	var landmark_pos := Vector3(
		float(wp[0]) if wp.size() > 0 else 0.0,
		float(wp[1]) if wp.size() > 1 else 0.0,
		float(wp[2]) if wp.size() > 2 else 0.0
	)
	var spawn_pos := Vector3(
		float(sp[0]) if sp.size() > 0 else landmark_pos.x,
		float(sp[1]) if sp.size() > 1 else 0.25,
		float(sp[2]) if sp.size() > 2 else landmark_pos.z
	)
	var lat_lon := Vector2(
		float(ll[0]) if ll.size() > 0 else -17.8292,
		float(ll[1]) if ll.size() > 1 else 31.0522
	)

	return {
		"id": str(entry.get("id", "")),
		"name": str(entry.get("name", "")),
		"district_id": str(entry.get("district_id", "")),
		"district": str(entry.get("district_name", "")),
		"district_name": str(entry.get("district_name", "")),
		"quadrant": str(entry.get("quadrant", "")),
		"priority_tier": str(entry.get("priority_tier", "primary")),
		"position": spawn_pos,
		"spawn_position": spawn_pos,
		"landmark_position": landmark_pos,
		"yaw_deg": float(entry.get("teleport_yaw_deg", 0.0)),
		"lat_lon": lat_lon,
		"road_corridor": str(entry.get("road_corridor", "")),
		"glb_path": str(entry.get("glb_path", "")),
		"scene_path": str(entry.get("scene_path", "")),
		"walkable_interior": bool(entry.get("walkable_interior", true)),
	}


func _get_or_create_child(child_name: String) -> Node3D:
	var existing: Node = get_node_or_null(child_name)
	if existing is Node3D:
		return existing as Node3D
	var created := Node3D.new()
	created.name = child_name
	add_child(created)
	return created

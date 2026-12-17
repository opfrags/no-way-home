class_name JoinaCityV2Loader
extends Node3D
## =============================================================================
## No Way Home (V5) — Joina City Deep-Realism V2 Modular Loader & Physics
## -----------------------------------------------------------------------------
## Loads all 10 modular Blender PBR GLBs from res://assets/blender/joina_city/
## (gracefully skipping any module not yet on disk) aligned at local origin
## (0, 0, 0) (Godot World Vector3(-519.20, 0.0, 289.00)), wires all 12 Godot 4.3
## shaders + automotive/carpet tuning, constructs EXACT walkable & drivable
## StaticBody3D collision across Basement B1 + Ground + L1 + L2 + Footbridge,
## and mounts a cinematic multi-zone interior lighting rig.
## =============================================================================

const WORLD_ORIGIN: Vector3 = Vector3(-519.20, 0.0, 289.00)

const GLB_DIR: String = "res://assets/blender/joina_city"
const SHADER_DIR: String = "res://assets/shaders/joina_city"
const SHADER_FILES: Dictionary = {
	"architectural_glass": "joina_architectural_glass.gdshader",
	"led_screen": "joina_led_screen.gdshader",
	"asphalt_wet_wear": "joina_asphalt_wet_wear.gdshader",
	"paver_stone": "joina_paver_stone.gdshader",
	"polycarbonate_canopy": "joina_polycarbonate_canopy.gdshader",
	"polished_tile": "joina_polished_tile.gdshader",
	"brushed_metal": "joina_brushed_metal.gdshader",
	"burgundy_stucco": "joina_burgundy_stucco.gdshader",
	"neon_cove": "joina_neon_cove.gdshader",
	"skylight_glass": "joina_skylight_glass.gdshader",
	"parking_concrete": "joina_parking_concrete.gdshader",
	"foliage_leaf": "joina_foliage_leaf.gdshader",
}
const GLB_MODULES: Array[Dictionary] = [
	{
		"id": "exterior_shell",
		"file": "joina_city_exterior_shell.glb",
		"paths": [
			"res://assets/joina_city/joina_city_exterior_shell.glb",
			"res://assets/blender/joina_city/joina_city_exterior_shell.glb",
		],
	},
	{"id": "ground_arcade", "file": "joina_city_ground_arcade.glb"},
	{"id": "atrium_verticals", "file": "joina_city_atrium_verticals.glb"},
	{"id": "ground_retail", "file": "joina_city_ground_retail.glb"},
	{"id": "floor1", "file": "joina_city_floor1.glb"},
	{"id": "foodcourt", "file": "joina_city_foodcourt.glb"},
	{"id": "ster_kinekor", "file": "joina_city_ster_kinekor.glb"},
	{"id": "floor2_skylight", "file": "joina_city_floor2_skylight.glb"},
	{"id": "basement_parking", "file": "joina_city_basement_parking.glb"},
	{"id": "footbridge", "file": "joina_city_footbridge.glb"},
	{"id": "block_roads", "file": "joina_city_block_roads.glb"},
	{"id": "neighbors_harare", "file": "joina_neighbors_harare.glb", "optional": true},
	{"id": "harare_street_life", "file": "joina_harare_street_life.glb", "optional": true},
	{"id": "front_precinct_hero", "file": "joina_city_front_precinct_hero.glb", "optional": true},
	{
		"id": "entrance_forecourt",
		"file": "joina_city_entrance_forecourt.glb",
		"paths": [
			"res://assets/joina_city/joina_city_entrance_forecourt.glb",
			"res://assets/blender/joina_city/joina_city_entrance_forecourt.glb",
		],
		"optional": true,
	},
]

const PODIUM_HALF_X: float = 34.0
const PODIUM_HALF_Z: float = 28.0
const ATRIUM_VOID_HALF_X: float = 12.0
const ATRIUM_VOID_HALF_Z: float = 9.0
const WALL_THICKNESS: float = 0.6
const SLAB_THICKNESS: float = 0.36
const BALUSTRADE_HEIGHT: float = 1.05
const BALUSTRADE_THICKNESS: float = 0.16

const LEVEL_BASEMENT_Y: float = -4.20
const LEVEL_GROUND_Y: float = 0.0
const LEVEL_1_Y: float = 4.6
const LEVEL_2_Y: float = 9.2
const LEVEL_ROOF_Y: float = 13.0

const RAMP_CENTER_X: float = 29.5
const RAMP_WIDTH: float = 7.2
const RAMP_HALF_W: float = 3.6
const RAMP_Z_START: float = 25.0
const RAMP_Z_END: float = 5.0
const RAMP_Y_START: float = -0.10

@export var auto_build_on_ready: bool = true
@export var enable_interior_lights: bool = true
@export var enable_reflection_probes: bool = true
@export var enable_occluders: bool = true
@export var exterior_only_mode: bool = false
@export var collision_layer_bits: int = 1
@export var collision_mask_bits: int = 1

var _modules_root: Node3D = null
var _collision_root: Node3D = null
var _lighting_root: Node3D = null
var _probes_root: Node3D = null
var _occluders_root: Node3D = null
var _palms_root: Node3D = null

const ATRIUM_PALM_PLANTER_POSITIONS: Array[Vector3] = [
	Vector3(-22.0, 0.0, -4.5),
	Vector3(-22.0, 0.0, 4.5),
	Vector3(-16.5, 0.0, -13.5),
	Vector3(-16.5, 0.0, 13.5),
	Vector3(-8.5, 0.0, -13.5),
	Vector3(-8.5, 0.0, 13.5),
	Vector3(8.5, 0.0, -13.5),
	Vector3(8.5, 0.0, 13.5),
	Vector3(16.5, 0.0, -13.5),
	Vector3(16.5, 0.0, 13.5),
	Vector3(22.0, 0.0, -4.5),
	Vector3(22.0, 0.0, 4.5),
]

var _loaded_modules: Dictionary = {}
var _missing_modules: PackedStringArray = PackedStringArray()
var _missing_optional_modules: PackedStringArray = PackedStringArray()
var _collision_bodies: int = 0
var _collision_shapes: int = 0
var _light_count: int = 0
var _reflection_probe_count: int = 0
var _occluder_count: int = 0
var _materials_tuned: int = 0
var _shaders_applied: int = 0
var _material_cache_hits: int = 0
var _shader_counts: Dictionary = {}
var _shader_cache: Dictionary = {}
var _shader_material_cache: Dictionary = {}
var _std_material_cache: Dictionary = {}
var _white_tex: ImageTexture = null
var _is_forward_plus: bool = true
var _built: bool = false


func _ready() -> void:
	if auto_build_on_ready and not _built:
		build_joina_city()


func build_joina_city() -> Dictionary:
	_built = true
	_ensure_containers()
	_clear_children(_modules_root)
	_clear_children(_collision_root)
	_clear_children(_lighting_root)
	_clear_children(_probes_root)
	_clear_children(_occluders_root)
	_clear_children(_palms_root)

	_loaded_modules.clear()
	_missing_modules.clear()
	_missing_optional_modules.clear()
	_collision_bodies = 0
	_collision_shapes = 0
	_light_count = 0
	_reflection_probe_count = 0
	_occluder_count = 0
	_materials_tuned = 0
	_shaders_applied = 0
	_material_cache_hits = 0
	_shader_counts.clear()
	_shader_material_cache.clear()
	_std_material_cache.clear()
	_is_forward_plus = _detect_forward_plus()
	_preload_shaders()

	if enable_occluders and is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.use_occlusion_culling = true

	# 1. Load & instance all modular GLBs at local (0, 0, 0), skipping missing files cleanly
	var interior_only_ids: PackedStringArray = PackedStringArray([
		"ground_arcade", "atrium_verticals", "ground_retail",
		"floor1", "foodcourt", "ster_kinekor", "floor2_skylight", "basement_parking",
	])
	for mod_def: Dictionary in GLB_MODULES:
		var mod_id: String = str(mod_def["id"])
		if exterior_only_mode and interior_only_ids.has(mod_id):
			continue
		var mod_file: String = str(mod_def["file"])
		var is_optional: bool = bool(mod_def.get("optional", false))
		var candidate_paths: Array = []
		if mod_def.has("paths") and mod_def["paths"] is Array:
			candidate_paths = mod_def["paths"] as Array
		else:
			candidate_paths = [GLB_DIR.path_join(mod_file)]
		var mod_path: String = str(candidate_paths[0])
		var inst: Node3D = null
		for cand: Variant in candidate_paths:
			var cp: String = str(cand)
			inst = _load_glb(cp)
			if inst != null:
				mod_path = cp
				break
		if inst == null:
			if is_optional:
				_missing_optional_modules.append(mod_path)
			else:
				_missing_modules.append(mod_path)
				push_warning("[JoinaCityV2Loader] Skipping module not yet on disk: " + mod_path)
			continue
		inst.name = "JoinaV2_" + mod_id
		inst.position = Vector3.ZERO
		inst.rotation = Vector3.ZERO
		inst.scale = Vector3.ONE
		_modules_root.add_child(inst)
		_tune_materials_recursive(inst, mod_id)
		_loaded_modules[mod_id] = inst

		# V8 / V12 optional module post-wiring (collision + occluders + PBR polish)
		if mod_id == "neighbors_harare":
			_wire_neighbors_harare_module(inst)
		elif mod_id == "harare_street_life":
			_wire_harare_street_life_module(inst)
		elif mod_id == "entrance_forecourt":
			_wire_entrance_forecourt_module(inst)

	# 2. Build exact walkable & drivable StaticBody3D physics collision
	_build_basement_parking_collision()
	_build_ground_and_gallery_slabs()
	_build_balustrades()
	_build_escalator_and_stair_ramps()
	_build_centenary_footbridge_collision()
	_build_perimeter_walls_with_doorways()
	_build_elevator_and_tower_core_collision()

	# 3. Build software occlusion culling proxies (BoxOccluder3D)
	if enable_occluders:
		_build_joina_occluders()

	# 4. Build interior ReflectionProbes to kill electric-blue skybox reflection leak
	if enable_reflection_probes:
		_build_interior_reflection_probes()

	# 5. Build cinematic interior OmniLight3D lighting rig
	if enable_interior_lights:
		_build_interior_lighting_rig()

	# 6. Replace blocky GLB indoor ficus blobs with layered multi-frond Areca palms in terracotta planters
	_build_upgraded_atrium_palms()

	return get_loader_summary()


func get_loader_summary() -> Dictionary:
	return {
		"modules_loaded": _loaded_modules.keys(),
		"modules_loaded_count": _loaded_modules.size(),
		"modules_expected_count": GLB_MODULES.size(),
		"modules_missing": _missing_modules,
		"modules_missing_optional": _missing_optional_modules,
		"shaders_preloaded": _shader_cache.size(),
		"shaders_expected": SHADER_FILES.size(),
		"materials_tuned": _materials_tuned,
		"shaders_applied": _shaders_applied,
		"shader_material_cache_size": _shader_material_cache.size(),
		"std_material_cache_size": _std_material_cache.size(),
		"total_unique_materials": _shader_material_cache.size() + _std_material_cache.size(),
		"material_cache_hits": _material_cache_hits,
		"shader_counts": _shader_counts,
		"collision_static_bodies": _collision_bodies,
		"collision_shapes": _collision_shapes,
		"occluders": _occluder_count,
		"reflection_probes": _reflection_probe_count,
		"interior_lights": _light_count,
	}


func get_collision_node_count() -> int:
	return _collision_shapes


func get_loaded_module(module_id: String) -> Node3D:
	return _loaded_modules.get(module_id, null) as Node3D


# =============================================================================
# GLB LOADING & GODOT MATERIAL TUNING
# =============================================================================

func _load_glb(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err: Error = doc.append_from_file(abs_path, state)
		if err == OK:
			var scene_node: Node = doc.generate_scene(state)
			if scene_node is Node3D:
				return scene_node as Node3D
	return null


func _tune_materials_recursive(root: Node, module_id: String) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var mesh_name: String = mi.name.to_lower()
			if module_id == "ground_retail" and mesh_name.begins_with("indoor_ficus_"):
				mi.visible = false
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				continue
			_apply_mesh_culling(mi, mesh_name, module_id)

			if mi.mesh != null:
				var surf_count: int = mi.mesh.get_surface_count()
				for s: int in range(surf_count):
					var base_mat: Material = mi.get_surface_override_material(s)
					if base_mat == null:
						base_mat = mi.mesh.surface_get_material(s)
					if base_mat is StandardMaterial3D:
						var src_sm: StandardMaterial3D = base_mat as StandardMaterial3D
						var cached_mat: Material = _get_or_create_cached_material(src_sm, mesh_name, module_id)
						mi.set_surface_override_material(s, cached_mat)
						if cached_mat is ShaderMaterial:
							_shaders_applied += 1
						_materials_tuned += 1

		for ch: Node in cur.get_children():
			stack.append(ch)


func _apply_mesh_culling(mi: MeshInstance3D, mesh_name: String, module_id: String) -> void:
	var is_glass_mesh: bool = (
		mesh_name.contains("glass")
		or mesh_name.contains("skylight")
		or mesh_name.contains("poly")
		or mesh_name.contains("canopy_poly")
	)
	var is_no_shadow_prop: bool = (
		is_glass_mesh
		or module_id == "basement_parking"
		or (module_id == "block_roads" and mesh_name.contains("markings"))
		or mesh_name.contains("sign")
		or mesh_name.contains("poster")
		or mesh_name.contains("menu")
		or mesh_name.contains("carpet")
		or mesh_name.contains("rug")
		or mesh_name.contains("downlight")
		or mesh_name.contains("decal")
		or mesh_name.contains("marking")
		or mesh_name.contains("litter")
		or mesh_name.contains("ads")
	)
	if is_no_shadow_prop:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var range_end: float = 0.0
	if module_id == "basement_parking":
		range_end = 90.0
	elif module_id == "harare_street_life":
		range_end = 110.0
	elif module_id == "block_roads":
		if (
			mesh_name.contains("furniture") or mesh_name.contains("bollard")
			or mesh_name.contains("bench") or mesh_name.contains("bin")
			or mesh_name.contains("shrub") or mesh_name.contains("tree")
			or mesh_name.contains("prop") or mesh_name.contains("sign")
			or mesh_name.contains("marking") or mesh_name.contains("clutter")
		):
			range_end = 130.0
	elif module_id in ["ground_retail", "foodcourt", "ster_kinekor", "floor1", "floor2_skylight"]:
		if (
			mesh_name.contains("table") or mesh_name.contains("chair")
			or mesh_name.contains("stool") or mesh_name.contains("kiosk")
			or mesh_name.contains("plant") or mesh_name.contains("pot")
			or mesh_name.contains("bin") or mesh_name.contains("litter")
			or mesh_name.contains("menu") or mesh_name.contains("poster")
			or mesh_name.contains("sign") or mesh_name.contains("clutter")
			or mesh_name.contains("prop") or mesh_name.contains("cart")
			or mesh_name.contains("popcorn") or mesh_name.contains("counter")
			or mesh_name.contains("furniture") or mesh_name.contains("seat")
			or mesh_name.contains("display") or mesh_name.contains("rack")
			or mesh_name.contains("shelf") or mesh_name.contains("shelves")
		):
			range_end = 110.0
		elif (
			mesh_name.contains("interior") or mesh_name.contains("storefront")
			or mesh_name.contains("booth") or mesh_name.contains("carpet")
			or mesh_name.contains("trim") or mesh_name.contains("molding")
		):
			range_end = 140.0

	_set_visibility_range(mi, range_end)


func _set_visibility_range(gi: GeometryInstance3D, range_end: float) -> void:
	gi.visibility_range_end = range_end
	if range_end <= 0.0:
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		return
	if _is_forward_plus:
		gi.visibility_range_end_margin = clampf(range_end * 0.12, 4.0, 12.0)
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	else:
		gi.visibility_range_end_margin = 5.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


func _tex_rid_id(tex: Texture2D) -> int:
	return tex.get_rid().get_id() if tex != null else 0


func _classify_shader_spec(src_sm: StandardMaterial3D, mesh_name: String, module_id: String) -> Dictionary:
	var mn: String = src_sm.resource_name.to_lower()
	var combined: String = mn + " " + mesh_name

	# Keep pure emissive fixtures, ceiling soffits, soil, carpets, mosaic columns & car paint on cached StandardMaterial3D
	if (
		combined.contains("beacon_red") or combined.contains("beaconred")
		or combined.contains("signal_red") or combined.contains("signal_green") or combined.contains("signal_amber")
		or combined.contains("downlight") or combined.contains("ledwarm") or combined.contains("led_warm")
		or combined.contains("emissive_warm") or combined.contains("cool_led") or combined.contains("emissive_cool")
		or combined.contains("medical_coolled") or combined.contains("streetlamp_lens")
		or combined.contains("garage_linear") or combined.contains("batten_light") or combined.contains("pendant_bulb")
		or combined.contains("ceiling") or combined.contains("soffit") or combined.contains("podiumsoffit")
		or combined.contains("plantersoil") or combined.contains("planter_soil")
		or combined.contains("carpet") or combined.contains("cinema_rug") or combined.contains("velvet") or combined.contains("plush")
		or combined.contains("sterkinekor_mosaiccol") or combined.contains("mosaiccol")
	):
		return {}

	if (
		(combined.contains("car") or combined.contains("kombi") or combined.contains("vehicle"))
		and not combined.contains("card")
		and not combined.contains("cart")
		and not combined.contains("glass")
		and not combined.contains("windshield")
		and not combined.contains("window")
	):
		return {}

	if combined.contains("glass_skylight") or combined.contains("skylighttint") or combined.contains("skylight_tint"):
		return {"shader": "skylight_glass", "variant": "base"}
	if combined.contains("canopy_poly") or combined.contains("canopypolycarb"):
		return {"shader": "polycarbonate_canopy", "variant": "base"}
	if (
		combined.contains("reflectiveglass") or combined.contains("reflective_glass")
		or combined.contains("drum_curtain") or combined.contains("drumcurtain")
		or combined.contains("curtainglass") or combined.contains("curtain_glass")
		or combined.contains("door_glass") or combined.contains("doorglass")
		or combined.contains("canopy_glass") or combined.contains("canopyglass")
		or combined.contains("sliding_glass") or combined.contains("entrance_glass")
		or combined.contains("lobby_glass") or combined.contains("tinted_glass") or combined.contains("shopfront_glass")
		or combined.contains("clear_glass") or combined.contains("glasstemperedclear")
		or combined.contains("glass_cleararch") or combined.contains("windshield")
		or combined.contains("car_glass") or combined.contains("vehicle_glass")
	):
		var is_ext: bool = (
			combined.contains("reflectiveglass") or combined.contains("reflective_glass")
			or combined.contains("drum_curtain") or combined.contains("drumcurtain")
			or combined.contains("curtainglass") or combined.contains("curtain_glass")
		)
		return {"shader": "architectural_glass", "variant": "ext" if is_ext else "int"}
	if (
		combined.contains("neon_pink") or combined.contains("neonpink") or combined.contains("neopink")
		or combined.contains("neon_blue") or combined.contains("neonblue")
		or combined.contains("cyan_led") or combined.contains("gym_cyanled")
	):
		var nv: String = "cyan"
		if combined.contains("pink") or combined.contains("neopink"):
			nv = "pink"
		elif combined.contains("blue"):
			nv = "blue"
		return {"shader": "neon_cove", "variant": nv}
	if (
		combined.contains("ledplaza") or combined.contains("led_plaza")
		or combined.contains("led3dcorner") or combined.contains("led_3d_corner")
		or combined.contains("ledcrown") or combined.contains("led_crown")
		or combined.contains("footbridge_billboard")
		or combined.contains("sign_pnp") or combined.contains("sign_edgars") or combined.contains("sign_pharmacy")
		or combined.contains("signage") or combined.contains("poster")
		or combined.contains("menu") or combined.contains("escalator_ads")
		or combined.contains("m_tenant_signage") or combined.contains("lightbox")
	):
		var lv: String = "default"
		if combined.contains("ledcrown") or combined.contains("led_crown"):
			lv = "crown"
		elif combined.contains("led3dcorner") or combined.contains("led_3d_corner"):
			lv = "corner"
		elif combined.contains("ledplaza") or combined.contains("led_plaza"):
			lv = "plaza"
		elif (
			combined.contains("foodcourtmenus") or combined.contains("foodcourt_menus")
			or combined.contains("cinema_posters") or combined.contains("footbridge_billboard")
		):
			lv = "poster"
		elif combined.contains("sign_pnp") or combined.contains("sign_edgars") or combined.contains("sign_pharmacy"):
			lv = "anchor_sign"
		return {"shader": "led_screen", "variant": lv}
	if (
		combined.contains("foliage") or combined.contains("leaf") or combined.contains("leaves")
		or combined.contains("tree_canopy") or combined.contains("ficus") or combined.contains("palm_frond")
		or combined.contains("shrub")
	):
		return {"shader": "foliage_leaf", "variant": "base"}
	if (
		combined.contains("parking_concretefloor") or combined.contains("parking_concrete")
		or combined.contains("garage_concrete") or combined.contains("basement_floor")
		or combined.contains("basement_concrete") or combined.contains("parking_ramp")
		or (module_id == "basement_parking" and combined.contains("concrete"))
	):
		return {"shader": "parking_concrete", "variant": "base"}
	if combined.contains("asphalt"):
		return {"shader": "asphalt_wet_wear", "variant": "base"}
	if combined.contains("pilasterburgundy") or combined.contains("pilaster_burgundy") or combined.contains("burgundy_stucco"):
		return {"shader": "burgundy_stucco", "variant": "base"}
	if (
		combined.contains("tile_cream") or combined.contains("tilecream")
		or combined.contains("floor_cream") or combined.contains("sterkinekor_whitetile")
		or combined.contains("cinema_tile") or combined.contains("granite_charcoal")
		or combined.contains("granitecharcoal") or combined.contains("granite_dark")
		or combined.contains("darkgranite") or combined.contains("sterkinekor_darkstrip")
		or combined.contains("medical_clinicaltile") or combined.contains("atrium_tile")
		or combined.contains("porcelain")
	):
		var tv: String = "dark" if (combined.contains("dark") or combined.contains("charcoal")) else (
			"cream" if (combined.contains("cream") or combined.contains("whitetile") or combined.contains("atrium_tile")) else "std"
		)
		return {"shader": "polished_tile", "variant": tv}
	if (
		combined.contains("brushed_stainless") or combined.contains("steelbrushed")
		or combined.contains("stainlesssteel") or combined.contains("stainless_steel")
		or combined.contains("anodizedsteel") or combined.contains("steeldarkanodized")
		or combined.contains("dark_steel") or combined.contains("escalatorstepmetal")
		or combined.contains("galvanized_steel") or combined.contains("canopy_steel")
		or combined.contains("canopysteel") or combined.contains("darkmullion")
		or combined.contains("dark_mullion") or combined.contains("emblemsilver")
		or combined.contains("emblem_silver") or combined.contains("robot_pole_grey")
		or combined.contains("footbridge_white_steel")
		or combined.contains("alucobond") or combined.contains("acm_panel")
	):
		var mv: String = "alucobond" if (combined.contains("alucobond") or combined.contains("acm_panel")) else (
			"dark" if (combined.contains("dark") or combined.contains("mullion") or combined.contains("anodized")) else "bright"
		)
		return {"shader": "brushed_metal", "variant": mv}
	if (
		combined.contains("speke_ave_pavers") or combined.contains("podiumstone")
		or combined.contains("podium_stone") or combined.contains("columnconcrete")
		or combined.contains("towerstonetrim") or combined.contains("plazapaving")
		or combined.contains("plaza_charcoal") or combined.contains("sidewalk_concrete")
		or combined.contains("curb_weathered_concrete") or combined.contains("footbridge_concrete")
		or combined.contains("bollard_concrete") or combined.contains("haloconcrete")
		or combined.contains("planter_stone")
	):
		var is_flat: bool = (
			combined.contains("paver") or combined.contains("sidewalk")
			or combined.contains("plazapaving") or combined.contains("plaza_charcoal")
		)
		var pv: String = "road_paver" if (module_id == "block_roads" and combined.contains("paver")) else ("flat" if is_flat else "wall")
		return {"shader": "paver_stone", "variant": pv}
	return {}


func _get_or_create_cached_material(src_sm: StandardMaterial3D, mesh_name: String, module_id: String) -> Material:
	var alb_id: int = _tex_rid_id(src_sm.albedo_texture)
	var norm_id: int = _tex_rid_id(src_sm.normal_texture) if src_sm.normal_enabled else 0
	var rough_id: int = _tex_rid_id(src_sm.roughness_texture)
	var uvs: Vector2 = _uv_scale_vec2(src_sm)
	var uvo: Vector2 = _uv_offset_vec2(src_sm)
	var col_hex: String = src_sm.albedo_color.to_html(true)

	var spec: Dictionary = _classify_shader_spec(src_sm, mesh_name, module_id)
	if not spec.is_empty():
		var sh_key: String = str(spec["shader"])
		var variant: String = str(spec["variant"])
		var key: String = "%s|%s|%d|%d|%d|%s|%.3f,%.3f|%.3f,%.3f" % [
			sh_key, variant, alb_id, norm_id, rough_id, col_hex,
			uvs.x, uvs.y, uvo.x, uvo.y
		]
		if _shader_material_cache.has(key):
			_material_cache_hits += 1
			_record_shader(sh_key)
			return _shader_material_cache[key] as ShaderMaterial

		var sh_mat: ShaderMaterial = _build_shader_material(src_sm, mesh_name, module_id)
		if sh_mat != null:
			_shader_material_cache[key] = sh_mat
			return sh_mat

	# Fallback StandardMaterial3D cache (deduplicates carpets, soffits, emissives, cars & untagged meshes)
	var sm_profile: String = _std_material_profile_key(src_sm, mesh_name)
	var std_key: String = "%s|%d|%d|%d|%s|%.2f|%.2f|%.3f,%.3f|%.3f,%.3f" % [
		sm_profile, alb_id, norm_id, rough_id, col_hex,
		src_sm.roughness, src_sm.metallic, uvs.x, uvs.y, uvo.x, uvo.y
	]
	if _std_material_cache.has(std_key):
		_material_cache_hits += 1
		return _std_material_cache[std_key] as StandardMaterial3D

	var dup_sm: StandardMaterial3D = src_sm.duplicate() as StandardMaterial3D
	_tune_single_material(dup_sm, mesh_name)
	_std_material_cache[std_key] = dup_sm
	return dup_sm


func _std_material_profile_key(src_sm: StandardMaterial3D, mesh_name: String) -> String:
	var combined: String = src_sm.resource_name.to_lower() + " " + mesh_name
	var flags: PackedStringArray = PackedStringArray()
	if (
		combined.contains("sign") or combined.contains("poster") or combined.contains("menu")
		or combined.contains("foliage") or combined.contains("leaf") or combined.contains("leaves")
		or combined.contains("wire_mesh") or combined.contains("glass") or combined.contains("skylight")
		or combined.contains("poly") or combined.contains("letter") or combined.contains("cap") or combined.contains("truss")
	):
		flags.append("ds")
	if combined.contains("mosaiccol"):
		flags.append("mos")
	if (
		(combined.contains("car") or combined.contains("kombi") or combined.contains("vehicle"))
		and not combined.contains("card") and not combined.contains("cart")
		and not combined.contains("glass") and not combined.contains("windshield")
		and not combined.contains("window") and not combined.contains("tire")
		and not combined.contains("tyre") and not combined.contains("wheel")
		and not combined.contains("rubber") and not combined.contains("headlight")
		and not combined.contains("taillight") and not combined.contains("plate")
	):
		flags.append("veh")
	if combined.contains("carpet") or combined.contains("cinema_rug") or combined.contains("velvet") or combined.contains("plush"):
		flags.append("carp")
	if combined.contains("ceiling") or combined.contains("soffit"):
		flags.append("ceil")
	if combined.contains("downlight") or combined.contains("ledwarm") or combined.contains("led_warm") or combined.contains("emissive_warm") or combined.contains("pendant_bulb"):
		flags.append("emw")
	elif combined.contains("cool_led") or combined.contains("emissive_cool") or combined.contains("medical_coolled") or combined.contains("garage_linear") or combined.contains("batten_light"):
		flags.append("emc")
	elif combined.contains("beacon_red") or combined.contains("beaconred"):
		flags.append("bcn")
	return ",".join(flags) if not flags.is_empty() else "std"


func _tune_single_material(sm: StandardMaterial3D, mesh_name: String) -> void:
	var mn: String = sm.resource_name.to_lower()
	var combined: String = mn + " " + mesh_name

	# Always render thin signage, railings, foliage, canopies, and glass double-sided
	if (
		combined.contains("sign")
		or combined.contains("poster")
		or combined.contains("menu")
		or combined.contains("foliage")
		or combined.contains("leaf")
		or combined.contains("leaves")
		or combined.contains("wire_mesh")
		or combined.contains("glass")
		or combined.contains("skylight")
		or combined.contains("poly")
		or combined.contains("letter")
		or combined.contains("cap")
		or combined.contains("truss")
	):
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Rich dark iridescent mosaic tile texture for Ster-Kinekor mosaic columns
	if combined.contains("sterkinekor_mosaiccol") or combined.contains("mosaiccol"):
		sm.roughness = 0.28
		sm.metallic = 0.14

	# Glossy clearcoat automotive finish for parked cars, kombis & vehicles (excluding tires/wheels/glass)
	var is_vehicle_body: bool = (
		(combined.contains("car") or combined.contains("kombi") or combined.contains("vehicle"))
		and not combined.contains("carpet")
		and not combined.contains("card")
		and not combined.contains("cart")
		and not combined.contains("glass")
		and not combined.contains("windshield")
		and not combined.contains("window")
		and not combined.contains("tire")
		and not combined.contains("tyre")
		and not combined.contains("wheel")
		and not combined.contains("rubber")
		and not combined.contains("headlight")
		and not combined.contains("taillight")
		and not combined.contains("plate")
	)
	if is_vehicle_body:
		sm.metallic = 0.65
		sm.roughness = 0.16
		sm.clearcoat_enabled = true
		sm.clearcoat = 0.94
		sm.clearcoat_roughness = 0.05

	# Plush high-roughness fabric for cinema/lounge carpets & rugs
	if (
		combined.contains("carpet")
		or combined.contains("cinema_rug")
		or combined.contains("velvet")
		or combined.contains("plush")
	):
		sm.roughness = 0.93
		sm.metallic = 0.0
		sm.metallic_specular = 0.16

	# Translucent glass & canopy polycarbonate
	if combined.contains("glass_skylight") or combined.contains("skylighttint"):
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_color = Color(0.76, 0.89, 0.98, 0.28)
		sm.roughness = 0.08
		sm.metallic = 0.10
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	elif combined.contains("clear_glass") or combined.contains("glasstemperedclear") or combined.contains("glass_cleararch"):
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_color = Color(0.82, 0.92, 0.97, 0.24)
		sm.roughness = 0.06
		sm.metallic = 0.12
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	elif combined.contains("canopy_poly") or combined.contains("canopypolycarb"):
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_color = Color(0.84, 0.90, 0.95, 0.52)
		sm.roughness = 0.18
	elif combined.contains("reflectiveglass") or combined.contains("reflective_glass"):
		sm.roughness = 0.08
		sm.metallic = 0.55
	elif combined.contains("drum_curtain") or combined.contains("drumcurtain"):
		sm.roughness = 0.12
		sm.metallic = 0.42

	# Lighten ceiling soffits to warm off-white instead of dark brown
	if (
		combined.contains("ceiling")
		or combined.contains("soffit")
		or combined.contains("podiumsoffit")
	):
		sm.albedo_color = Color(0.92, 0.90, 0.86)
		sm.roughness = 0.82
		sm.metallic = 0.0
		sm.emission_enabled = true
		sm.emission = Color(0.92, 0.89, 0.84)
		sm.emission_energy_multiplier = 0.14

	# Warm tint on cream porcelain atrium/gallery tiles to prevent ice-blue sky wash
	if (
		combined.contains("tile_cream")
		or combined.contains("tilecream")
		or combined.contains("floor_cream")
		or combined.contains("sterkinekor_whitetile")
		or combined.contains("cinema_tile")
	):
		sm.albedo_color = sm.albedo_color * Color(1.0, 0.96, 0.89)
		sm.roughness = clampf(sm.roughness, 0.12, 0.30)

	# Emissive boost: 2026 LED screens, Ster-Kinekor neon coves, interior downlights & signage
	if combined.contains("neon_pink") or combined.contains("neonpink") or combined.contains("neopink"):
		sm.albedo_color = Color(0.95, 0.10, 0.60)
		sm.emission_enabled = true
		sm.emission = Color(0.95, 0.10, 0.60)
		sm.emission_energy_multiplier = 2.4
	elif combined.contains("neon_blue") or combined.contains("neonblue"):
		sm.albedo_color = Color(0.10, 0.42, 1.0)
		sm.emission_enabled = true
		sm.emission = Color(0.10, 0.42, 1.0)
		sm.emission_energy_multiplier = 2.4
	elif combined.contains("cyan_led") or combined.contains("gym_cyanled"):
		sm.emission_enabled = true
		sm.emission = Color(0.16, 0.80, 0.98)
		sm.emission_energy_multiplier = 2.0
	elif combined.contains("ledplaza") or combined.contains("led_plaza"):
		sm.emission_enabled = true
		sm.emission_energy_multiplier = 1.15
		if sm.albedo_texture != null and sm.emission_texture == null:
			sm.emission_texture = sm.albedo_texture
	elif combined.contains("led3dcorner") or combined.contains("led_3d_corner"):
		sm.emission_enabled = true
		sm.emission_energy_multiplier = 1.25
		if sm.albedo_texture != null and sm.emission_texture == null:
			sm.emission_texture = sm.albedo_texture
	elif combined.contains("ledcrown") or combined.contains("led_crown"):
		sm.emission_enabled = true
		sm.emission_energy_multiplier = 1.4
		if sm.albedo_texture != null and sm.emission_texture == null:
			sm.emission_texture = sm.albedo_texture
	elif combined.contains("beacon_red") or combined.contains("beaconred"):
		sm.emission_enabled = true
		sm.emission = Color(1.0, 0.08, 0.06)
		sm.emission_energy_multiplier = 3.5
	elif (
		combined.contains("downlight")
		or combined.contains("ledwarm")
		or combined.contains("led_warm")
		or combined.contains("emissive_warm")
		or combined.contains("pendant_bulb")
	):
		sm.emission_enabled = true
		sm.emission = Color(1.0, 0.91, 0.78)
		sm.emission_energy_multiplier = 1.95
	elif (
		combined.contains("cool_led")
		or combined.contains("emissive_cool")
		or combined.contains("medical_coolled")
		or combined.contains("garage_linear")
		or combined.contains("batten_light")
	):
		sm.emission_enabled = true
		sm.emission = Color(0.88, 0.94, 1.0)
		sm.emission_energy_multiplier = 1.85
	elif (
		combined.contains("sign_pnp")
		or combined.contains("sign_edgars")
		or combined.contains("sign_pharmacy")
	):
		sm.emission_enabled = true
		sm.emission_energy_multiplier = 0.45
		if sm.albedo_texture != null and sm.emission_texture == null:
			sm.emission_texture = sm.albedo_texture
	elif (
		combined.contains("signage")
		or combined.contains("poster")
		or combined.contains("menu")
		or combined.contains("escalator_ads")
	):
		sm.emission_enabled = true
		sm.emission_energy_multiplier = 0.95
		if sm.albedo_texture != null and sm.emission_texture == null:
			sm.emission_texture = sm.albedo_texture


func _preload_shaders() -> void:
	if _white_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(1.0, 1.0, 1.0, 1.0))
		_white_tex = ImageTexture.create_from_image(img)
	for key: String in SHADER_FILES.keys():
		if _shader_cache.has(key):
			continue
		var spath: String = SHADER_DIR.path_join(str(SHADER_FILES[key]))
		if ResourceLoader.exists(spath):
			var sh: Resource = load(spath)
			if sh is Shader:
				_shader_cache[key] = sh
				continue
		push_warning("[JoinaCityV2Loader] Shader missing or invalid: " + spath)


func _record_shader(key: String) -> void:
	_shader_counts[key] = int(_shader_counts.get(key, 0)) + 1


func _uv_scale_vec2(sm: StandardMaterial3D) -> Vector2:
	return Vector2(sm.uv1_scale.x, sm.uv1_scale.y)


func _uv_offset_vec2(sm: StandardMaterial3D) -> Vector2:
	return Vector2(sm.uv1_offset.x, sm.uv1_offset.y)


func _tex_or_white(tex: Texture2D) -> Texture2D:
	return tex if tex != null else _white_tex


func _build_shader_material(sm: StandardMaterial3D, mesh_name: String, module_id: String) -> ShaderMaterial:
	var mn: String = sm.resource_name.to_lower()
	var combined: String = mn + " " + mesh_name

	# Keep pure emissive fixtures, ceiling soffits, soil, carpets, and automotive clearcoat on tuned StandardMaterial3D
	if (
		combined.contains("beacon_red") or combined.contains("beaconred")
		or combined.contains("signal_red") or combined.contains("signal_green") or combined.contains("signal_amber")
		or combined.contains("downlight") or combined.contains("ledwarm") or combined.contains("led_warm")
		or combined.contains("emissive_warm") or combined.contains("cool_led") or combined.contains("emissive_cool")
		or combined.contains("medical_coolled") or combined.contains("streetlamp_lens")
		or combined.contains("garage_linear") or combined.contains("batten_light") or combined.contains("pendant_bulb")
		or combined.contains("ceiling") or combined.contains("soffit") or combined.contains("podiumsoffit")
		or combined.contains("plantersoil") or combined.contains("planter_soil")
		or combined.contains("carpet") or combined.contains("cinema_rug") or combined.contains("velvet") or combined.contains("plush")
	):
		return null

	# Keep Ster-Kinekor mosaic columns on tuned iridescent StandardMaterial3D (never brushed_metal or polished_tile)
	if combined.contains("sterkinekor_mosaiccol") or combined.contains("mosaiccol"):
		return null

	# Keep car/kombi/vehicle painted bodies on glossy clearcoat StandardMaterial3D (glass still falls through to architectural_glass)
	if (
		(combined.contains("car") or combined.contains("kombi") or combined.contains("vehicle"))
		and not combined.contains("card")
		and not combined.contains("cart")
		and not combined.contains("glass")
		and not combined.contains("windshield")
		and not combined.contains("window")
	):
		return null

	# 1. Skylight Glazing
	if combined.contains("glass_skylight") or combined.contains("skylighttint") or combined.contains("skylight_tint"):
		var sh: Shader = _shader_cache.get("skylight_glass", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		mat.set_shader_parameter("albedo_tex_blend", 0.22 if sm.albedo_texture != null else 0.0)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		mat.set_shader_parameter("base_alpha", 0.24)
		_record_shader("skylight_glass")
		return mat

	# 2. Translucent Polycarbonate Canopies
	if combined.contains("canopy_poly") or combined.contains("canopypolycarb"):
		var sh: Shader = _shader_cache.get("polycarbonate_canopy", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		mat.set_shader_parameter("tex_blend", 0.35 if sm.albedo_texture != null else 0.0)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		mat.set_shader_parameter("canopy_alpha", 0.72)
		_record_shader("polycarbonate_canopy")
		return mat

	# 3. Architectural Glass (Curtain wall, drum, doors, balustrades, elevator glass, vehicle windows)
	if (
		combined.contains("reflectiveglass") or combined.contains("reflective_glass")
		or combined.contains("drum_curtain") or combined.contains("drumcurtain")
		or combined.contains("curtainglass") or combined.contains("curtain_glass")
		or combined.contains("door_glass") or combined.contains("doorglass")
		or combined.contains("canopy_glass") or combined.contains("canopyglass")
		or combined.contains("sliding_glass") or combined.contains("entrance_glass")
		or combined.contains("lobby_glass") or combined.contains("tinted_glass") or combined.contains("shopfront_glass")
		or combined.contains("clear_glass") or combined.contains("glasstemperedclear")
		or combined.contains("glass_cleararch") or combined.contains("windshield")
		or combined.contains("car_glass") or combined.contains("vehicle_glass")
	):
		var sh: Shader = _shader_cache.get("architectural_glass", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		if sm.normal_enabled and sm.normal_texture != null:
			mat.set_shader_parameter("normal_tex", sm.normal_texture)
			mat.set_shader_parameter("use_normal_map", true)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		var is_exterior_curtain: bool = (
			combined.contains("reflectiveglass") or combined.contains("reflective_glass")
			or combined.contains("drum_curtain") or combined.contains("drumcurtain")
			or combined.contains("curtainglass") or combined.contains("curtain_glass")
		)
		if is_exterior_curtain:
			mat.set_shader_parameter("glass_tint", Color(0.12, 0.35, 0.44, 1.0))
			mat.set_shader_parameter("tex_blend", 0.55 if sm.albedo_texture != null else 0.0)
			mat.set_shader_parameter("base_alpha", 0.88)
			mat.set_shader_parameter("fresnel_alpha_boost", 0.98)
			mat.set_shader_parameter("glass_metallic", 0.46)
			mat.set_shader_parameter("glass_roughness", 0.09)
			mat.set_shader_parameter("reflection_strength", 0.62)
		else:
			mat.set_shader_parameter("glass_tint", Color(0.80, 0.91, 0.96, 1.0))
			mat.set_shader_parameter("tex_blend", 0.12 if sm.albedo_texture != null else 0.0)
			mat.set_shader_parameter("base_alpha", 0.22)
			mat.set_shader_parameter("fresnel_alpha_boost", 0.48)
			mat.set_shader_parameter("glass_metallic", 0.10)
			mat.set_shader_parameter("glass_roughness", 0.07)
			mat.set_shader_parameter("reflection_strength", 0.38)
		_record_shader("architectural_glass")
		return mat

	# 4. Ster-Kinekor Neon Coves & Gym Cyan LED (Upgraded bloom-ready magenta & electric blue)
	if (
		combined.contains("neon_pink") or combined.contains("neonpink") or combined.contains("neopink")
		or combined.contains("neon_blue") or combined.contains("neonblue")
		or combined.contains("cyan_led") or combined.contains("gym_cyanled")
	):
		var sh: Shader = _shader_cache.get("neon_cove", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		mat.set_shader_parameter("albedo_tex_strength", 0.22 if sm.albedo_texture != null else 0.0)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		if combined.contains("pink") or combined.contains("neopink"):
			mat.set_shader_parameter("cove_color_primary", Color(0.96, 0.10, 0.60, 1.0))
			mat.set_shader_parameter("cove_color_secondary", Color(0.72, 0.06, 0.52, 1.0))
			mat.set_shader_parameter("color_mix", 0.0)
			mat.set_shader_parameter("use_gradient", 0.48)
			mat.set_shader_parameter("emission_energy", 2.55)
			mat.set_shader_parameter("core_hotness", 0.34)
		elif combined.contains("blue"):
			mat.set_shader_parameter("cove_color_primary", Color(0.10, 0.42, 1.0, 1.0))
			mat.set_shader_parameter("cove_color_secondary", Color(0.05, 0.22, 0.90, 1.0))
			mat.set_shader_parameter("color_mix", 0.0)
			mat.set_shader_parameter("use_gradient", 0.48)
			mat.set_shader_parameter("emission_energy", 2.55)
			mat.set_shader_parameter("core_hotness", 0.30)
		else:
			mat.set_shader_parameter("cove_color_primary", Color(0.14, 0.84, 0.98, 1.0))
			mat.set_shader_parameter("cove_color_secondary", Color(0.08, 0.58, 0.86, 1.0))
			mat.set_shader_parameter("color_mix", 0.0)
			mat.set_shader_parameter("use_gradient", 0.32)
			mat.set_shader_parameter("emission_energy", 2.10)
			mat.set_shader_parameter("core_hotness", 0.26)
		_record_shader("neon_cove")
		return mat

	# 5. LED Screens, Crown LED, Billboards, Backlit Posters, Menus & Signage
	if (
		combined.contains("ledplaza") or combined.contains("led_plaza")
		or combined.contains("led3dcorner") or combined.contains("led_3d_corner")
		or combined.contains("ledcrown") or combined.contains("led_crown")
		or combined.contains("footbridge_billboard")
		or combined.contains("sign_pnp") or combined.contains("sign_edgars") or combined.contains("sign_pharmacy")
		or combined.contains("signage") or combined.contains("poster")
		or combined.contains("menu") or combined.contains("escalator_ads")
		or combined.contains("m_tenant_signage") or combined.contains("lightbox")
	):
		var sh: Shader = _shader_cache.get("led_screen", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		mat.set_shader_parameter("albedo_color", sm.albedo_color)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		if combined.contains("ledcrown") or combined.contains("led_crown"):
			mat.set_shader_parameter("emission_strength", 1.35)
			mat.set_shader_parameter("pixel_mask_strength", 0.28)
			mat.set_shader_parameter("scan_intensity", 0.09)
		elif combined.contains("led3dcorner") or combined.contains("led_3d_corner"):
			mat.set_shader_parameter("emission_strength", 1.20)
			mat.set_shader_parameter("pixel_mask_strength", 0.26)
			mat.set_shader_parameter("scan_intensity", 0.08)
		elif combined.contains("ledplaza") or combined.contains("led_plaza"):
			mat.set_shader_parameter("emission_strength", 1.15)
			mat.set_shader_parameter("pixel_mask_strength", 0.26)
			mat.set_shader_parameter("scan_intensity", 0.07)
		elif (
			combined.contains("foodcourtmenus") or combined.contains("foodcourt_menus")
			or combined.contains("cinema_posters") or combined.contains("footbridge_billboard")
		):
			mat.set_shader_parameter("emission_strength", 1.15)
			mat.set_shader_parameter("pixel_mask_strength", 0.03)
			mat.set_shader_parameter("scan_intensity", 0.0)
			mat.set_shader_parameter("flicker_intensity", 0.0)
		elif combined.contains("sign_pnp") or combined.contains("sign_edgars") or combined.contains("sign_pharmacy"):
			mat.set_shader_parameter("emission_strength", 0.48)
			mat.set_shader_parameter("pixel_mask_strength", 0.02)
			mat.set_shader_parameter("scan_intensity", 0.004)
			mat.set_shader_parameter("flicker_intensity", 0.0)
		else:
			# Crisp backlit posters, food-court menus, and retail signage (low pixel mask, clean saturation)
			mat.set_shader_parameter("emission_strength", 1.28)
			mat.set_shader_parameter("pixel_mask_strength", 0.03)
			mat.set_shader_parameter("scan_intensity", 0.0)
			mat.set_shader_parameter("flicker_intensity", 0.0)
		_record_shader("led_screen")
		return mat

	# 6. Double-Sided Backlit Foliage & Indoor Atrium Trees
	if (
		combined.contains("foliage") or combined.contains("leaf") or combined.contains("leaves")
		or combined.contains("tree_canopy") or combined.contains("ficus") or combined.contains("palm_frond")
		or combined.contains("shrub")
	):
		var sh: Shader = _shader_cache.get("foliage_leaf", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		mat.set_shader_parameter("tex_blend", 0.85 if sm.albedo_texture != null else 0.0)
		mat.set_shader_parameter("albedo_color", sm.albedo_color)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		mat.set_shader_parameter("backlight_strength", 0.72)
		_record_shader("foliage_leaf")
		return mat

	# 7. Basement Parking B1 Troweled Garage Concrete
	if (
		combined.contains("parking_concretefloor") or combined.contains("parking_concrete")
		or combined.contains("garage_concrete") or combined.contains("basement_floor")
		or combined.contains("basement_concrete") or combined.contains("parking_ramp")
		or (module_id == "basement_parking" and combined.contains("concrete"))
	):
		var sh: Shader = _shader_cache.get("parking_concrete", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		if sm.normal_enabled and sm.normal_texture != null:
			mat.set_shader_parameter("normal_tex", sm.normal_texture)
			mat.set_shader_parameter("use_normal_map", true)
		mat.set_shader_parameter("albedo_color", sm.albedo_color)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		mat.set_shader_parameter("roughness_min", 0.38)
		mat.set_shader_parameter("roughness_max", 0.85)
		_record_shader("parking_concrete")
		return mat

	# 8. Weathered Harare CBD Asphalt
	if combined.contains("asphalt"):
		var sh: Shader = _shader_cache.get("asphalt_wet_wear", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		if sm.normal_enabled and sm.normal_texture != null:
			mat.set_shader_parameter("normal_tex", sm.normal_texture)
			mat.set_shader_parameter("use_normal_map", true)
		mat.set_shader_parameter("albedo_color", sm.albedo_color)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		_record_shader("asphalt_wet_wear")
		return mat

	# 9. Burgundy Stucco Pilasters
	if combined.contains("pilasterburgundy") or combined.contains("pilaster_burgundy") or combined.contains("burgundy_stucco"):
		var sh: Shader = _shader_cache.get("burgundy_stucco", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		mat.set_shader_parameter("albedo_tex_blend", 0.85 if sm.albedo_texture != null else 0.0)
		mat.set_shader_parameter("albedo_color", sm.albedo_color if sm.albedo_texture == null else Color(1.0, 1.0, 1.0, 1.0))
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		_record_shader("burgundy_stucco")
		return mat

	# 10. Polished Interior Floor Tiles & Granite (Upgraded Fresnel sheen + crisp grout bevel)
	if (
		combined.contains("tile_cream") or combined.contains("tilecream")
		or combined.contains("floor_cream") or combined.contains("sterkinekor_whitetile")
		or combined.contains("cinema_tile") or combined.contains("granite_charcoal")
		or combined.contains("granitecharcoal") or combined.contains("granite_dark")
		or combined.contains("darkgranite") or combined.contains("sterkinekor_darkstrip")
		or combined.contains("medical_clinicaltile") or combined.contains("atrium_tile")
		or combined.contains("porcelain")
	):
		var sh: Shader = _shader_cache.get("polished_tile", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		var tile_col: Color = sm.albedo_color
		var is_dark: bool = combined.contains("dark") or combined.contains("charcoal")
		if is_dark:
			tile_col = Color(
				minf(tile_col.r * 1.18 + 0.04, 1.0),
				minf(tile_col.g * 1.16 + 0.04, 1.0),
				minf(tile_col.b * 1.12 + 0.03, 1.0),
				1.0
			)
		elif combined.contains("cream") or combined.contains("whitetile") or combined.contains("atrium_tile"):
			tile_col = tile_col * Color(1.0, 0.97, 0.92, 1.0)
		mat.set_shader_parameter("albedo_color", tile_col)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		mat.set_shader_parameter("clearcoat_amount", 0.74 if is_dark else 0.84)
		mat.set_shader_parameter("fresnel_strength", 0.44 if is_dark else 0.48)
		mat.set_shader_parameter("specular", 0.68 if is_dark else 0.72)
		mat.set_shader_parameter("roughness_min", 0.07 if is_dark else 0.06)
		mat.set_shader_parameter("roughness_max", 0.20 if is_dark else 0.18)
		_record_shader("polished_tile")
		return mat

	# 11. Brushed Stainless Steel & Anodized Metal
	if (
		combined.contains("brushed_stainless") or combined.contains("steelbrushed")
		or combined.contains("stainlesssteel") or combined.contains("stainless_steel")
		or combined.contains("anodizedsteel") or combined.contains("steeldarkanodized")
		or combined.contains("dark_steel") or combined.contains("escalatorstepmetal")
		or combined.contains("galvanized_steel") or combined.contains("canopy_steel")
		or combined.contains("canopysteel") or combined.contains("darkmullion")
		or combined.contains("dark_mullion") or combined.contains("emblemsilver")
		or combined.contains("emblem_silver") or combined.contains("robot_pole_grey")
		or combined.contains("footbridge_white_steel")
		or combined.contains("alucobond") or combined.contains("acm_panel")
	):
		var sh: Shader = _shader_cache.get("brushed_metal", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		mat.set_shader_parameter("albedo_color", sm.albedo_color)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		if combined.contains("alucobond") or combined.contains("acm_panel"):
			mat.set_shader_parameter("metallic", 0.72)
			mat.set_shader_parameter("roughness_min", 0.22)
			mat.set_shader_parameter("roughness_max", 0.34)
		elif combined.contains("dark") or combined.contains("mullion") or combined.contains("anodized"):
			mat.set_shader_parameter("metallic", 0.85)
			mat.set_shader_parameter("roughness_min", 0.28)
			mat.set_shader_parameter("roughness_max", 0.44)
		else:
			mat.set_shader_parameter("metallic", 0.90)
			mat.set_shader_parameter("roughness_min", 0.20)
			mat.set_shader_parameter("roughness_max", 0.34)
		_record_shader("brushed_metal")
		return mat

	# 12. Precast Stone Cladding, Concrete Curbs & Speke Ave Interlocking Pavers
	if (
		combined.contains("speke_ave_pavers") or combined.contains("podiumstone")
		or combined.contains("podium_stone") or combined.contains("columnconcrete")
		or combined.contains("towerstonetrim") or combined.contains("plazapaving")
		or combined.contains("plaza_charcoal") or combined.contains("sidewalk_concrete")
		or combined.contains("curb_weathered_concrete") or combined.contains("footbridge_concrete")
		or combined.contains("bollard_concrete") or combined.contains("haloconcrete")
		or combined.contains("planter_stone")
	):
		var sh: Shader = _shader_cache.get("paver_stone", null) as Shader
		if sh == null:
			return null
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(sm.albedo_texture))
		if sm.normal_enabled and sm.normal_texture != null:
			mat.set_shader_parameter("normal_tex", sm.normal_texture)
			mat.set_shader_parameter("use_normal_map", true)
		mat.set_shader_parameter("albedo_color", sm.albedo_color)
		mat.set_shader_parameter("uv_scale", _uv_scale_vec2(sm))
		mat.set_shader_parameter("uv_offset", _uv_offset_vec2(sm))
		var is_flat_paving: bool = (
			combined.contains("paver") or combined.contains("sidewalk")
			or combined.contains("plazapaving") or combined.contains("plaza_charcoal")
		)
		mat.set_shader_parameter("ground_grime_strength", 0.0 if is_flat_paving else 0.42)
		if module_id == "block_roads" and combined.contains("paver"):
			mat.set_shader_parameter("weathering_strength", 0.14)
		_record_shader("paver_stone")
		return mat

	return null


# =============================================================================
# EXACT WALKABLE & DRIVABLE PHYSICS COLLISION (StaticBody3D)
# =============================================================================

func _build_basement_parking_collision() -> void:
	# Basement Parking B1 Floor Slab (Y = -4.20 top surface)
	_add_box_collider(
		"BasementB1_FloorSlab",
		Vector3(0.0, LEVEL_BASEMENT_Y - SLAB_THICKNESS * 0.5, 0.0),
		Vector3(PODIUM_HALF_X * 2.0, SLAB_THICKNESS, PODIUM_HALF_Z * 2.0)
	)

	# Perimeter Retaining Walls around Basement B1 (Y = -4.20 -> 0.0)
	var t: float = WALL_THICKNESS
	_add_wall_segment("BasementB1_RetainingWall_N", -PODIUM_HALF_X, PODIUM_HALF_X, LEVEL_BASEMENT_Y, LEVEL_GROUND_Y, -PODIUM_HALF_Z, t, true)
	_add_wall_segment("BasementB1_RetainingWall_S", -PODIUM_HALF_X, PODIUM_HALF_X, LEVEL_BASEMENT_Y, LEVEL_GROUND_Y, PODIUM_HALF_Z, t, true)
	_add_wall_segment("BasementB1_RetainingWall_W", -PODIUM_HALF_Z, PODIUM_HALF_Z, LEVEL_BASEMENT_Y, LEVEL_GROUND_Y, -PODIUM_HALF_X, t, false)
	_add_wall_segment("BasementB1_RetainingWall_E", -PODIUM_HALF_Z, PODIUM_HALF_Z, LEVEL_BASEMENT_Y, LEVEL_GROUND_Y, PODIUM_HALF_X, t, false)

	# Drivable/Walkable Vehicular Ramp Collider: X=29.5, Z: 25.0 -> 5.0, Y: -0.10 -> -4.20, width 7.2m
	_add_ramp_collider(
		"BasementB1_VehicleRamp",
		Vector3(RAMP_CENTER_X, RAMP_Y_START, RAMP_Z_START),
		Vector3(RAMP_CENTER_X, LEVEL_BASEMENT_Y, RAMP_Z_END),
		RAMP_WIDTH,
		SLAB_THICKNESS
	)

	# Ground-level safety parapet along the West edge of the vehicular ramp cutout
	_add_wall_segment(
		"Ground_RampGuardParapet_W",
		RAMP_Z_END,
		RAMP_Z_START,
		LEVEL_GROUND_Y,
		LEVEL_GROUND_Y + BALUSTRADE_HEIGHT,
		RAMP_CENTER_X - RAMP_HALF_W,
		0.24,
		false
	)

	# Basement B1 Elevator Lobby connection vestibule flanking shaft (X in [-16.0, -13.5], Z in [-2.6, 5.6])
	_add_box_collider(
		"BasementB1_ElevatorLobby_Pad",
		Vector3(-15.0, LEVEL_BASEMENT_Y - SLAB_THICKNESS * 0.5, 1.5),
		Vector3(5.2, SLAB_THICKNESS, 8.4)
	)
	_add_wall_segment("BasementB1_ElevatorLobby_WallN", -16.2, -13.4, LEVEL_BASEMENT_Y, LEVEL_GROUND_Y, -2.6, 0.32, true)
	_add_wall_segment("BasementB1_ElevatorLobby_WallS", -16.2, -13.4, LEVEL_BASEMENT_Y, LEVEL_GROUND_Y, 5.6, 0.32, true)


func _build_ground_and_gallery_slabs() -> void:
	# Ground Arcade Floor (Y = 0.0 top surface) split cleanly around the Basement B1 vehicular ramp cutout
	# Ramp cutout: X in [25.9, 33.1], Z in [5.0, 25.0]
	var ground_cy: float = LEVEL_GROUND_Y - SLAB_THICKNESS * 0.5
	var ramp_x_min: float = RAMP_CENTER_X - RAMP_HALF_W # 25.9
	var ramp_x_max: float = RAMP_CENTER_X + RAMP_HALF_W # 33.1

	# Main West Ground Slab: X [-34.0, 25.9], Z [-28.0, 28.0]
	var main_w: float = ramp_x_min - (-PODIUM_HALF_X)
	_add_box_collider(
		"GroundArcadeFloor_MainWest",
		Vector3(-PODIUM_HALF_X + main_w * 0.5, ground_cy, 0.0),
		Vector3(main_w, SLAB_THICKNESS, PODIUM_HALF_Z * 2.0)
	)
	# East-North Ground Slab (north of ramp): X [25.9, 34.0], Z [-28.0, 5.0]
	var east_w: float = PODIUM_HALF_X - ramp_x_min
	var north_d_g: float = RAMP_Z_END - (-PODIUM_HALF_Z)
	_add_box_collider(
		"GroundArcadeFloor_EastNorth",
		Vector3(ramp_x_min + east_w * 0.5, ground_cy, -PODIUM_HALF_Z + north_d_g * 0.5),
		Vector3(east_w, SLAB_THICKNESS, north_d_g)
	)
	# East-South Ground Apron (south of ramp): X [25.9, 34.0], Z [25.0, 28.0]
	var south_d_g: float = PODIUM_HALF_Z - RAMP_Z_START
	_add_box_collider(
		"GroundArcadeFloor_EastSouthApron",
		Vector3(ramp_x_min + east_w * 0.5, ground_cy, RAMP_Z_START + south_d_g * 0.5),
		Vector3(east_w, SLAB_THICKNESS, south_d_g)
	)
	# East-Rim Strip (east of ramp): X [33.1, 34.0], Z [5.0, 25.0]
	var rim_w: float = PODIUM_HALF_X - ramp_x_max
	if rim_w > 0.05:
		_add_box_collider(
			"GroundArcadeFloor_EastRim",
			Vector3(ramp_x_max + rim_w * 0.5, ground_cy, (RAMP_Z_END + RAMP_Z_START) * 0.5),
			Vector3(rim_w, SLAB_THICKNESS, RAMP_Z_START - RAMP_Z_END)
		)

	# 1st Floor (Y = 4.6) & 2nd Floor (Y = 9.2) gallery walkway rings
	# Central Atrium Void OPEN: X in [-12, +12], Z in [-9, +9]
	for floor_info: Array in [
		["L1", LEVEL_1_Y],
		["L2", LEVEL_2_Y],
	]:
		var prefix: String = str(floor_info[0])
		var fy: float = float(floor_info[1])
		var cy: float = fy - SLAB_THICKNESS * 0.5

		# North slab: X [-34, +34], Z [-28, -9]
		var north_d: float = PODIUM_HALF_Z - ATRIUM_VOID_HALF_Z
		_add_box_collider(
			prefix + "_GallerySlab_North",
			Vector3(0.0, cy, -ATRIUM_VOID_HALF_Z - north_d * 0.5),
			Vector3(PODIUM_HALF_X * 2.0, SLAB_THICKNESS, north_d)
		)
		# South slab: X [-34, +34], Z [+9, +28]
		_add_box_collider(
			prefix + "_GallerySlab_South",
			Vector3(0.0, cy, ATRIUM_VOID_HALF_Z + north_d * 0.5),
			Vector3(PODIUM_HALF_X * 2.0, SLAB_THICKNESS, north_d)
		)
		# West slab: X [-34, -12], Z [-9, +9]
		var side_w: float = PODIUM_HALF_X - ATRIUM_VOID_HALF_X
		_add_box_collider(
			prefix + "_GallerySlab_West",
			Vector3(-ATRIUM_VOID_HALF_X - side_w * 0.5, cy, 0.0),
			Vector3(side_w, SLAB_THICKNESS, ATRIUM_VOID_HALF_Z * 2.0)
		)
		# East slab: X [+12, +34], Z [-9, +9]
		_add_box_collider(
			prefix + "_GallerySlab_East",
			Vector3(ATRIUM_VOID_HALF_X + side_w * 0.5, cy, 0.0),
			Vector3(side_w, SLAB_THICKNESS, ATRIUM_VOID_HALF_Z * 2.0)
		)


func _build_balustrades() -> void:
	# 1.05m tall balustrade collision walls around the central atrium void on L1 & L2
	# Leave small entry openings where the grand staircase (east Z~[-0.5, 8.5]) & escalators connect
	for floor_info: Array in [
		["L1", LEVEL_1_Y],
		["L2", LEVEL_2_Y],
	]:
		var prefix: String = str(floor_info[0])
		var fy: float = float(floor_info[1])
		var by: float = fy + BALUSTRADE_HEIGHT * 0.5

		# North edge (Z = -9, split to leave escalator landing open around X in [-6.5, +4.5])
		_add_box_collider(prefix + "_Balustrade_N_W", Vector3(-9.25, by, -ATRIUM_VOID_HALF_Z), Vector3(5.5, BALUSTRADE_HEIGHT, BALUSTRADE_THICKNESS))
		_add_box_collider(prefix + "_Balustrade_N_E", Vector3(8.25, by, -ATRIUM_VOID_HALF_Z), Vector3(7.5, BALUSTRADE_HEIGHT, BALUSTRADE_THICKNESS))

		# South edge (Z = +9, split to leave escalator landing open around X in [-6.5, +4.5])
		_add_box_collider(prefix + "_Balustrade_S_W", Vector3(-9.25, by, ATRIUM_VOID_HALF_Z), Vector3(5.5, BALUSTRADE_HEIGHT, BALUSTRADE_THICKNESS))
		_add_box_collider(prefix + "_Balustrade_S_E", Vector3(8.25, by, ATRIUM_VOID_HALF_Z), Vector3(7.5, BALUSTRADE_HEIGHT, BALUSTRADE_THICKNESS))

		# West edge (X = -12, split around panoramic elevator shaft Z in [-2.6, +5.6])
		_add_box_collider(prefix + "_Balustrade_W_N", Vector3(-ATRIUM_VOID_HALF_X, by, -5.8), Vector3(BALUSTRADE_THICKNESS, BALUSTRADE_HEIGHT, 6.4))
		_add_box_collider(prefix + "_Balustrade_W_S", Vector3(-ATRIUM_VOID_HALF_X, by, 7.3), Vector3(BALUSTRADE_THICKNESS, BALUSTRADE_HEIGHT, 3.4))

		# East edge (X = +12, split around curved grand staircase landing Z in [-1.0, +8.5])
		_add_box_collider(prefix + "_Balustrade_E_N", Vector3(ATRIUM_VOID_HALF_X, by, -5.0), Vector3(BALUSTRADE_THICKNESS, BALUSTRADE_HEIGHT, 8.0))


func _build_escalator_and_stair_ramps() -> void:
	# Smooth angled ramp colliders matching GLB bounds:
	# Escalator Banks (G->L1): X in [-7.3, 5.1], Z in [-8.2, 11.9], Y: 0.0 -> 4.6
	_add_ramp_collider("Ramp_Esc_G_to_L1_West", Vector3(-4.2, LEVEL_GROUND_Y, 8.0), Vector3(-4.2, LEVEL_1_Y, -3.5), 2.2, 0.30)
	_add_ramp_collider("Ramp_Esc_G_to_L1_East", Vector3(2.0, LEVEL_GROUND_Y, -3.5), Vector3(2.0, LEVEL_1_Y, 8.0), 2.2, 0.30)

	# Escalator Banks (L1->L2): X in [-6.3, 4.3], Z in [-7.8, 11.0], Y: 4.6 -> 9.2
	_add_ramp_collider("Ramp_Esc_L1_to_L2_West", Vector3(-4.0, LEVEL_1_Y, -3.5), Vector3(-4.0, LEVEL_2_Y, 8.0), 2.2, 0.30)
	_add_ramp_collider("Ramp_Esc_L1_to_L2_East", Vector3(1.8, LEVEL_1_Y, 8.0), Vector3(1.8, LEVEL_2_Y, -3.5), 2.2, 0.30)

	# Curved Grand Staircase (G->L1): X in [10.1, 14.5], Z in [-0.7, 8.3], Y: 0.0 -> 4.6
	_add_ramp_collider("Ramp_Stair_G_to_L1_Lower", Vector3(12.3, LEVEL_GROUND_Y, 8.0), Vector3(12.3, 2.3, 3.8), 2.8, 0.30)
	_add_ramp_collider("Ramp_Stair_G_to_L1_Upper", Vector3(12.3, 2.3, 3.8), Vector3(12.3, LEVEL_1_Y, -0.5), 2.8, 0.30)

	# Grand Staircase (L1->L2): X in [8.8, 13.5], Z in [-2.5, 9.0], Y: 4.6 -> 9.2
	_add_ramp_collider("Ramp_Stair_L1_to_L2_Lower", Vector3(11.1, LEVEL_1_Y, 8.8), Vector3(11.1, 6.9, 3.2), 2.8, 0.30)
	_add_ramp_collider("Ramp_Stair_L1_to_L2_Upper", Vector3(11.1, 6.9, 3.2), Vector3(11.1, LEVEL_2_Y, -2.2), 2.8, 0.30)


func _build_centenary_footbridge_collision() -> void:
	# Centenary Footbridge Deck: X = -34..-66, Z = -3..+3, Y = 4.6m
	var deck_len: float = 32.0
	var deck_w: float = 6.0
	_add_box_collider(
		"CentenaryFootbridge_Deck",
		Vector3(-50.0, LEVEL_1_Y - SLAB_THICKNESS * 0.5, 0.0),
		Vector3(deck_len, SLAB_THICKNESS, deck_w)
	)
	# Guardrails along North & South edges of footbridge
	_add_box_collider("CentenaryFootbridge_Rail_N", Vector3(-50.0, LEVEL_1_Y + 0.65, -deck_w * 0.5), Vector3(deck_len, 1.3, 0.2))
	_add_box_collider("CentenaryFootbridge_Rail_S", Vector3(-50.0, LEVEL_1_Y + 0.65, deck_w * 0.5), Vector3(deck_len, 1.3, 0.2))

	# West landing platform (X = -67.7..-63.0, Z = -3..+3)
	_add_box_collider(
		"CentenaryFootbridge_WestLanding",
		Vector3(-65.35, LEVEL_1_Y - SLAB_THICKNESS * 0.5, 0.0),
		Vector3(4.7, SLAB_THICKNESS, deck_w)
	)

	# West descent ramp along Julius Nyerere Way (Z = 3.0 -> 34.0, Y = 4.6 -> 0.0)
	_add_ramp_collider(
		"CentenaryFootbridge_WestDescentRamp",
		Vector3(-65.5, LEVEL_1_Y, 3.0),
		Vector3(-65.5, LEVEL_GROUND_Y, 34.0),
		3.6,
		0.32
	)


func _build_perimeter_walls_with_doorways() -> void:
	# Full podium outer height: Y = 0.0 -> 13.0m
	var podium_h: float = LEVEL_ROOF_Y
	var half_x: float = PODIUM_HALF_X
	var half_z: float = PODIUM_HALF_Z
	var t: float = WALL_THICKNESS

	# NORTH WALL (Z = -28): Open doorway X in [-5, +5], Y in [0, 4.6]
	_add_wall_segment("Wall_N_West", -half_x, -5.0, 0.0, podium_h, -half_z, t, true)
	_add_wall_segment("Wall_N_East", 5.0, half_x, 0.0, podium_h, -half_z, t, true)
	_add_wall_segment("Wall_N_Header", -5.0, 5.0, 4.6, podium_h, -half_z, t, true)

	# SOUTH WALL (Z = +28):
	#   Open pedestrian doorway X in [-5, +5], Y in [0, 4.6]
	#   Open Basement B1 vehicular ramp portal X in [25.9, 33.1], Y in [0, 3.8]
	var ramp_x_min: float = RAMP_CENTER_X - RAMP_HALF_W
	var ramp_x_max: float = RAMP_CENTER_X + RAMP_HALF_W
	_add_wall_segment("Wall_S_West", -half_x, -5.0, 0.0, podium_h, half_z, t, true)
	_add_wall_segment("Wall_S_Header", -5.0, 5.0, 4.6, podium_h, half_z, t, true)
	_add_wall_segment("Wall_S_MidEast", 5.0, ramp_x_min, 0.0, podium_h, half_z, t, true)
	_add_wall_segment("Wall_S_RampHeader", ramp_x_min, ramp_x_max, 3.8, podium_h, half_z, t, true)
	_add_wall_segment("Wall_S_EastCorner", ramp_x_max, half_x, 0.0, podium_h, half_z, t, true)

	# WEST WALL (X = -34):
	#   Open Ground Doorway: Z in [-12, -4], Y in [0, 4.6]
	#   Open Footbridge Portal: Z in [-3.5, +3.5], Y in [4.6, 8.2]
	_add_wall_segment("Wall_W_North", -half_z, -12.0, 0.0, podium_h, -half_x, t, false)
	_add_wall_segment("Wall_W_DoorHeader", -12.0, -4.0, 4.6, podium_h, -half_x, t, false)
	_add_wall_segment("Wall_W_PillarMid", -4.0, -3.5, 0.0, podium_h, -half_x, t, false)
	_add_wall_segment("Wall_W_BridgeBelow", -3.5, 3.5, 0.0, 4.6, -half_x, t, false)
	_add_wall_segment("Wall_W_BridgeHeader", -3.5, 3.5, 8.2, podium_h, -half_x, t, false)
	_add_wall_segment("Wall_W_South", 3.5, half_z, 0.0, podium_h, -half_x, t, false)

	# EAST WALL (X = +34): Open doorway Z in [-14, -6], Y in [0, 4.6]
	_add_wall_segment("Wall_E_North", -half_z, -14.0, 0.0, podium_h, half_x, t, false)
	_add_wall_segment("Wall_E_DoorHeader", -14.0, -6.0, 4.6, podium_h, half_x, t, false)
	_add_wall_segment("Wall_E_South", -6.0, half_z, 0.0, podium_h, half_x, t, false)


func _build_elevator_and_tower_core_collision() -> void:
	# Panoramic glass elevator shaft solid enclosure extending from Basement B1 (-4.20) to Roof (13.0)
	var shaft_h: float = LEVEL_ROOF_Y - LEVEL_BASEMENT_Y
	var shaft_cy: float = (LEVEL_ROOF_Y + LEVEL_BASEMENT_Y) * 0.5
	_add_box_collider("ElevatorShaft_Collision", Vector3(-12.25, shaft_cy, 1.5), Vector3(2.4, shaft_h, 7.6))
	# Upper tower volume above podium skylight/roof (Y = 16.8 -> 92.0)
	_add_box_collider("UpperTowerVolume", Vector3(2.0, 54.4, 18.0), Vector3(28.0, 75.2, 18.0))


func _add_wall_segment(
	node_name: String,
	span_min: float,
	span_max: float,
	y_min: float,
	y_max: float,
	fixed_coord: float,
	thickness: float,
	along_x: bool
) -> void:
	var span_len: float = span_max - span_min
	var h: float = y_max - y_min
	if span_len <= 0.05 or h <= 0.05:
		return
	var span_mid: float = (span_min + span_max) * 0.5
	var y_mid: float = (y_min + y_max) * 0.5
	if along_x:
		_add_box_collider(node_name, Vector3(span_mid, y_mid, fixed_coord), Vector3(span_len, h, thickness))
	else:
		_add_box_collider(node_name, Vector3(fixed_coord, y_mid, span_mid), Vector3(thickness, h, span_len))


func _add_box_collider(node_name: String, center_pos: Vector3, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = collision_layer_bits
	body.collision_mask = collision_mask_bits
	body.position = center_pos

	var col := CollisionShape3D.new()
	col.name = "Shape"
	var box := BoxShape3D.new()
	box.size = box_size
	col.shape = box
	body.add_child(col)

	_collision_root.add_child(body)
	_collision_bodies += 1
	_collision_shapes += 1
	return body


func _add_ramp_collider(
	node_name: String,
	p_start: Vector3,
	p_end: Vector3,
	width: float,
	thickness: float
) -> StaticBody3D:
	var delta: Vector3 = p_end - p_start
	var length: float = delta.length()
	if length < 0.2:
		return null

	var mid: Vector3 = (p_start + p_end) * 0.5
	var fwd: Vector3 = delta.normalized()
	var right: Vector3 = fwd.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up: Vector3 = right.cross(fwd).normalized()

	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = collision_layer_bits
	body.collision_mask = collision_mask_bits
	# Offset downward along ramp normal so top surface meets p_start and p_end cleanly
	body.transform = Transform3D(Basis(right, up, -fwd), mid - up * (thickness * 0.5))

	var col := CollisionShape3D.new()
	col.name = "RampShape"
	var box := BoxShape3D.new()
	box.size = Vector3(width, thickness, length)
	col.shape = box
	body.add_child(col)

	_collision_root.add_child(body)
	_collision_bodies += 1
	_collision_shapes += 1
	return body


# =============================================================================
# CINEMATIC MULTI-ZONE INTERIOR LIGHTING RIG
# =============================================================================

func _build_interior_lighting_rig() -> void:
	var cool_garage := Color(0.86, 0.93, 1.0)
	var warm_3200k := Color(1.0, 0.91, 0.78)
	var warm_pendant := Color(1.0, 0.83, 0.60)
	var warm_fill := Color(1.0, 0.89, 0.74)
	var pink_neon := Color(0.95, 0.12, 0.60)
	var blue_neon := Color(0.12, 0.38, 1.0)
	var daylight_shaft := Color(1.0, 0.97, 0.90)
	var cool_medical := Color(0.92, 0.96, 1.0)

	# 1. Basement Parking B1 — 12 cool-white garage linear lights (Y = -1.1m)
	var b1_xs: Array[float] = [-22.0, -7.0, 8.0, 22.0]
	var b1_zs: Array[float] = [-18.0, 0.0, 18.0]
	var b1_idx: int = 0
	for bx: float in b1_xs:
		for bz: float in b1_zs:
			_add_omni("Light_B1_Linear_" + str(b1_idx), Vector3(bx, -1.1, bz), cool_garage, 3.4, 22.0, 1.05)
			b1_idx += 1

	# 2. Ground Arcade warm-white 3200K gallery downlights
	var ground_pts: Array[Vector3] = [
		Vector3(0.0, 3.6, -20.0),
		Vector3(-20.0, 3.6, -18.0),
		Vector3(16.0, 3.6, -21.0), # TM Pick n Pay storefront fill
		Vector3(-22.0, 3.6, 0.0),
		Vector3(22.0, 3.6, 0.0),
		Vector3(0.0, 3.6, 18.0),
		Vector3(-20.0, 3.6, 18.0),
		Vector3(20.0, 3.6, 18.0),
		Vector3(0.0, 4.0, 0.0),
	]
	for i: int in range(ground_pts.size()):
		_add_omni("Light_G_" + str(i), ground_pts[i], warm_3200k, 4.2, 24.0, 1.0)

	# 3. 1st Floor gallery warm-white 3200K downlights
	var f1_pts: Array[Vector3] = [
		Vector3(0.0, 8.2, -19.0),
		Vector3(-22.0, 8.2, -14.0),
		Vector3(22.0, 8.2, -14.0),
		Vector3(-22.0, 8.2, 2.0),
		Vector3(22.0, 8.2, 2.0),
		Vector3(0.0, 8.2, 18.5),
		Vector3(-14.0, 8.2, 19.5),
		Vector3(14.0, 8.2, 19.5),
	]
	for i: int in range(f1_pts.size()):
		_add_omni("Light_L1_" + str(i), f1_pts[i], warm_3200k, 4.2, 24.0, 1.0)

	# 4. 1st Floor Food Court rich warm pendant fills (2700K amber-gold hospitality glow)
	var foodcourt_pts: Array[Vector3] = [
		Vector3(-18.0, 7.3, 15.5),
		Vector3(-6.0, 7.3, 16.5),
		Vector3(6.0, 7.3, 16.5),
		Vector3(18.0, 7.3, 15.5),
	]
	for i: int in range(foodcourt_pts.size()):
		_add_omni("Light_L1_FoodCourt_Pendant_" + str(i), foodcourt_pts[i], warm_pendant, 3.6, 17.0, 1.1)

	# 5. 2nd Floor gallery warm-white 3200K downlights + Medical Wing
	var f2_pts: Array[Vector3] = [
		Vector3(-20.0, 12.2, 4.0),
		Vector3(-12.0, 12.2, 20.0),
		Vector3(6.0, 12.2, 20.0),
		Vector3(25.0, 12.2, -10.0), # Oxygen gym
	]
	for i: int in range(f2_pts.size()):
		_add_omni("Light_L2_" + str(i), f2_pts[i], warm_3200k, 3.8, 22.0, 1.0)
	_add_omni("Light_L2_Medical_0", Vector3(25.0, 12.2, 15.0), cool_medical, 3.2, 20.0, 1.0)

	# 6. 2nd Floor Ster-Kinekor Lobby — dramatic magenta-pink & electric-blue neon pools
	_add_omni("Light_Cinema_Pink_0", Vector3(-22.0, 11.7, -17.5), pink_neon, 3.8, 17.5, 1.05)
	_add_omni("Light_Cinema_Pink_1", Vector3(-4.0, 11.7, -17.5), pink_neon, 3.6, 17.5, 1.05)
	_add_omni("Light_Cinema_Pink_2", Vector3(-13.0, 11.5, -22.0), pink_neon, 3.4, 15.0, 1.1)
	_add_omni("Light_Cinema_Blue_0", Vector3(-13.0, 11.7, -18.5), blue_neon, 3.8, 17.5, 1.05)
	_add_omni("Light_Cinema_Blue_1", Vector3(6.5, 11.7, -17.5), blue_neon, 3.6, 16.5, 1.05)
	_add_omni("Light_Cinema_Blue_2", Vector3(-24.0, 11.5, -22.5), blue_neon, 3.2, 15.0, 1.1)
	_add_omni("Light_Cinema_Fill_0", Vector3(-14.0, 11.4, -14.0), warm_fill, 2.6, 19.0, 1.0)

	# 7. Warm daylight skylight shafts cascading down through the central atrium void
	_add_omni("Light_Atrium_Skylight_Center", Vector3(0.0, 14.5, 0.0), daylight_shaft, 5.2, 40.0, 0.88)
	_add_omni("Light_Atrium_Skylight_W", Vector3(-7.0, 14.2, 0.0), daylight_shaft, 3.0, 28.0, 0.95)
	_add_omni("Light_Atrium_Skylight_E", Vector3(7.0, 14.2, 0.0), daylight_shaft, 3.0, 28.0, 0.95)
	_add_omni("Light_Atrium_Shaft_Mid", Vector3(0.0, 9.6, 0.0), daylight_shaft, 3.4, 24.0, 1.0)
	_add_omni("Light_Atrium_Shaft_Low", Vector3(0.0, 5.2, 0.0), daylight_shaft, 2.8, 22.0, 1.0)

	# 8. Warm accent lights for NE Entrance Plaza & East Parking Ramp Portal
	_add_omni("Light_Accent_NE_Plaza", Vector3(28.0, 3.8, -23.0), warm_3200k, 4.0, 22.0, 1.0)
	_add_omni("Light_Accent_NW_Portal_Canopy", Vector3(-35.8, 3.45, -8.0), warm_3200k, 3.6, 18.0, 1.0)
	_add_omni("Light_Accent_East_Ramp_Portal", Vector3(32.0, -1.6, 17.0), warm_3200k, 3.8, 20.0, 1.0)

	# 9. Wave 6 Polish: Warm-neutral architectural concourse fill lights at eye/chest height (Y = 2.6-3.0m)
	# Soft ambient bounce (shadow_enabled = false) eliminating waist-height shadow bands on characters
	# and lifting storefront contrast around North Lobby, NW Econet entrance, Info Desk, Bata & Escalators.
	var concourse_neutral := Color(1.0, 0.96, 0.90)
	var concourse_fills: Array[Array] = [
		["Light_Fill_NorthLobby_Center", Vector3(0.0, 2.75, -25.8), 1.38, 20.0, 0.85],
		["Light_Fill_NorthLobby_West", Vector3(-6.5, 2.8, -22.5), 1.25, 20.0, 0.90],
		["Light_Fill_NorthLobby_East", Vector3(6.5, 2.8, -22.5), 1.25, 20.0, 0.90],
		["Light_Fill_InfoDesk_Bounce", Vector3(0.0, 2.9, -13.5), 1.35, 22.0, 0.88],
		["Light_Fill_Bata_Storefront", Vector3(11.0, 2.9, -14.5), 1.35, 22.0, 0.88],
		["Light_Fill_NW_Econet_Entry", Vector3(-26.0, 2.9, -10.0), 1.35, 22.0, 0.88],
		["Light_Fill_NW_Concourse", Vector3(-18.0, 2.8, -14.0), 1.25, 20.0, 0.90],
		["Light_Fill_West_Concourse", Vector3(-14.0, 2.8, -4.0), 1.20, 20.0, 0.90],
		["Light_Fill_Escalator_West", Vector3(-4.0, 3.0, -3.5), 1.25, 22.0, 0.90],
		["Light_Fill_Escalator_East", Vector3(4.0, 3.0, 3.5), 1.25, 22.0, 0.90],
		["Light_Fill_East_Concourse", Vector3(14.0, 2.8, -4.0), 1.20, 20.0, 0.90],
		["Light_Fill_South_Atrium", Vector3(0.0, 2.9, 12.0), 1.20, 22.0, 0.90],
	]
	for fill_def: Array in concourse_fills:
		_add_omni(
			str(fill_def[0]),
			fill_def[1] as Vector3,
			concourse_neutral,
			float(fill_def[2]),
			float(fill_def[3]),
			float(fill_def[4])
		)


func _add_omni(
	node_name: String,
	pos: Vector3,
	col: Color,
	energy: float,
	omni_range: float,
	attenuation: float
) -> void:
	var omni := OmniLight3D.new()
	omni.name = node_name
	omni.position = pos
	omni.light_color = col
	omni.light_energy = energy
	omni.omni_range = omni_range
	omni.omni_attenuation = attenuation
	omni.shadow_enabled = false
	_lighting_root.add_child(omni)
	_light_count += 1


# =============================================================================
# HELPERS
# =============================================================================

# =============================================================================
# V8 OPTIONAL MODULES, OCCLUSION CULLING & INTERIOR REFLECTION PROBES
# =============================================================================

func _wire_neighbors_harare_module(root: Node3D) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var local_aabb: AABB = mi.get_aabb()
				if local_aabb.size.x >= 2.0 and local_aabb.size.y >= 2.5 and local_aabb.size.z >= 2.0:
					var world_pos: Vector3 = _transform_point_to_loader(mi, local_aabb.get_center())
					var basis_scale: Vector3 = _approx_scale_to_loader(mi)
					var box_size: Vector3 = local_aabb.size * basis_scale
					_add_box_collider("NeighborCol_" + mi.name, world_pos, box_size)
					if enable_occluders:
						_add_box_occluder("NeighborOcc_" + mi.name, world_pos, box_size, 0.5)
		for ch: Node in cur.get_children():
			stack.append(ch)


func _wire_harare_street_life_module(root: Node3D) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			_set_visibility_range(mi, 110.0)
			var nm: String = mi.name.to_lower()
			if (
				mi.mesh != null and (
					nm.contains("bollard") or nm.contains("cart")
					or nm.contains("push") or nm.contains("stall")
					or nm.contains("kiosk") or nm.contains("vendor")
				)
			):
				var local_aabb: AABB = mi.get_aabb()
				if local_aabb.size.length() >= 0.4:
					var world_pos: Vector3 = _transform_point_to_loader(mi, local_aabb.get_center())
					var basis_scale: Vector3 = _approx_scale_to_loader(mi)
					var box_size: Vector3 = local_aabb.size * basis_scale
					_add_box_collider("StreetLifeCol_" + mi.name, world_pos, box_size)
		for ch: Node in cur.get_children():
			stack.append(ch)


func _wire_entrance_forecourt_module(root: Node3D) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var nm: String = mi.name.to_lower()
				# Leave recessed sliding door openings, lights, logos, foliage & glass canopies unobstructed
				var skip_col: bool = (
					nm.contains("door") or nm.contains("sliding") or nm.contains("glass")
					or nm.contains("light") or nm.contains("glow") or nm.contains("led")
					or nm.contains("letter") or nm.contains("logo") or nm.contains("sign")
					or nm.contains("leaf") or nm.contains("foliage") or nm.contains("canopy")
					or nm.contains("mat")
				)
				var add_col: bool = (
					not skip_col and (
						nm.contains("step") or nm.contains("stair") or nm.contains("plinth")
						or nm.contains("bollard") or nm.contains("column") or nm.contains("pillar")
						or nm.contains("planter") or nm.contains("curb") or nm.contains("wall")
						or nm.contains("drum") or nm.contains("alucobond") or nm.contains("apron")
						or nm.contains("ramp") or nm.contains("podium") or nm.contains("bench")
					)
				)
				if add_col:
					var local_aabb: AABB = mi.get_aabb()
					if local_aabb.size.length() >= 0.25:
						var world_pos: Vector3 = _transform_point_to_loader(mi, local_aabb.get_center())
						var basis_scale: Vector3 = _approx_scale_to_loader(mi)
						var box_size: Vector3 = local_aabb.size * basis_scale
						_add_box_collider("ForecourtCol_" + mi.name, world_pos, box_size)
		for ch: Node in cur.get_children():
			stack.append(ch)


func _build_joina_occluders() -> void:
	# 1. Upper Tower Shaft (inset 0.6m inside UpperTowerVolume: 28.0 x 75.2 x 18.0 at (2, 54.4, 18))
	_add_box_occluder("Occ_TowerShaft_Core", Vector3(2.0, 54.4, 18.0), Vector3(28.0, 75.2, 18.0), 0.6)

	# 2. Solid Podium Perimeter Wall Occluders (carefully leaving all doorways, footbridge & ramp portals OPEN!)
	# North wall (Z=-28): doorway X in [-5, +5], Y in [0, 4.6]
	_add_box_occluder("Occ_Podium_N_West", Vector3(-19.5, 6.5, -28.0), Vector3(28.0, 12.2, 0.5), 0.0)
	_add_box_occluder("Occ_Podium_N_East", Vector3(19.5, 6.5, -28.0), Vector3(28.0, 12.2, 0.5), 0.0)
	# South wall (Z=+28): doorway X in [-5, +5] and B1 ramp portal X in [25.9, 33.1]
	_add_box_occluder("Occ_Podium_S_West", Vector3(-19.5, 6.5, 28.0), Vector3(28.0, 12.2, 0.5), 0.0)
	_add_box_occluder("Occ_Podium_S_MidEast", Vector3(15.4, 6.5, 28.0), Vector3(19.8, 12.2, 0.5), 0.0)
	# West wall (X=-34): ground doorway Z in [-12, -4] & footbridge portal Z in [-3.5, +3.5]
	_add_box_occluder("Occ_Podium_W_North", Vector3(-34.0, 6.5, -20.0), Vector3(0.5, 12.2, 15.0), 0.0)
	_add_box_occluder("Occ_Podium_W_South", Vector3(-34.0, 6.5, 15.8), Vector3(0.5, 12.2, 23.4), 0.0)
	# East wall (X=+34): ground doorway Z in [-14, -6]
	_add_box_occluder("Occ_Podium_E_North", Vector3(34.0, 6.5, -21.0), Vector3(0.5, 12.2, 13.0), 0.0)
	_add_box_occluder("Occ_Podium_E_South", Vector3(34.0, 6.5, 11.0), Vector3(0.5, 12.2, 33.0), 0.0)

	# 3. Basement B1 Ceiling Slab Occluder (main west section, leaving B1 vehicular ramp cutout OPEN)
	_add_box_occluder("Occ_B1_Ceiling_MainWest", Vector3(-4.05, -0.22, 0.0), Vector3(59.0, 0.28, 54.8), 0.0)


func _add_box_occluder(node_name: String, center_pos: Vector3, raw_size: Vector3, inset: float) -> OccluderInstance3D:
	var shrunk: Vector3 = raw_size - Vector3(inset * 2.0, inset * 2.0, inset * 2.0)
	if shrunk.x < 0.25 or shrunk.y < 0.25 or shrunk.z < 0.25:
		return null
	var box := BoxOccluder3D.new()
	box.size = shrunk
	var occ := OccluderInstance3D.new()
	occ.name = node_name
	occ.occluder = box
	occ.position = center_pos
	_occluders_root.add_child(occ)
	_occluder_count += 1
	return occ


func _build_interior_reflection_probes() -> void:
	var ground_atrium_ambient := Color(0.76, 0.72, 0.66)
	var warm_interior_ambient := Color(0.62, 0.57, 0.50)
	var b1_ambient := Color(0.24, 0.25, 0.27)
	# Godot 4.3 ReflectionProbe.size is full dimensions = extents * 2.0
	# Keep Probe_Basement_B1 strictly below Y = -0.30m so dark garage ambient never bleeds onto Ground Atrium floor or character legs!
	_add_interior_probe("Probe_Basement_B1", Vector3(0.0, -2.25, 0.0), Vector3(34.0, 1.95, 28.0), b1_ambient, 0.90)
	_add_interior_probe("Probe_GroundAtrium", Vector3(0.0, 2.35, 0.0), Vector3(34.0, 2.40, 28.0), ground_atrium_ambient, 1.25)
	_add_interior_probe("Probe_Floor1_FoodCourt", Vector3(0.0, 7.0, 0.0), Vector3(33.0, 2.50, 27.0), warm_interior_ambient, 1.05)
	_add_interior_probe("Probe_Floor2_SterKinekor", Vector3(0.0, 11.2, 0.0), Vector3(33.0, 2.60, 27.0), warm_interior_ambient, 1.05)


func _add_interior_probe(
	node_name: String,
	pos: Vector3,
	extents: Vector3,
	ambient_col: Color,
	ambient_energy: float = 1.0
) -> ReflectionProbe:
	var probe := ReflectionProbe.new()
	probe.name = node_name
	probe.position = pos
	probe.size = extents * 2.0
	probe.interior = true
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = ambient_col
	probe.ambient_color_energy = ambient_energy
	probe.enable_shadows = false
	probe.intensity = 1.0
	_probes_root.add_child(probe)
	_reflection_probe_count += 1
	return probe


func _transform_point_to_loader(node: Node3D, local_pt: Vector3) -> Vector3:
	if is_inside_tree() and node.is_inside_tree():
		return to_local(node.to_global(local_pt))
	var pt: Vector3 = local_pt
	var cur: Node = node
	while cur != null and cur != self:
		if cur is Node3D:
			pt = (cur as Node3D).transform * pt
		cur = cur.get_parent()
	return pt


func _approx_scale_to_loader(node: Node3D) -> Vector3:
	var sc: Vector3 = Vector3.ONE
	var cur: Node = node
	while cur != null and cur != self:
		if cur is Node3D:
			var n3: Node3D = cur as Node3D
			sc *= n3.basis.get_scale()
		cur = cur.get_parent()
	return sc.abs()


func _detect_forward_plus() -> bool:
	if RenderingServer.has_method("get_current_rendering_method"):
		return str(RenderingServer.call("get_current_rendering_method")) == "forward_plus"
	var args: PackedStringArray = OS.get_cmdline_args()
	for i: int in range(args.size() - 1):
		if args[i] == "--rendering-method":
			return args[i + 1] == "forward_plus"
	return str(ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method")) == "forward_plus"


func _ensure_containers() -> void:
	_modules_root = _get_or_create_node3d("ModulesRoot")
	_collision_root = _get_or_create_node3d("CollisionRoot")
	_lighting_root = _get_or_create_node3d("InteriorLightingRoot")
	_probes_root = _get_or_create_node3d("ReflectionProbesRoot")
	_occluders_root = _get_or_create_node3d("OccludersRoot")
	_palms_root = _get_or_create_node3d("AtriumPalmsRoot")


func _get_or_create_node3d(node_name: String) -> Node3D:
	var existing: Node = get_node_or_null(node_name)
	if existing is Node3D:
		return existing as Node3D
	var n := Node3D.new()
	n.name = node_name
	add_child(n)
	return n


func _clear_children(parent_node: Node) -> void:
	if parent_node == null:
		return
	for ch: Node in parent_node.get_children():
		parent_node.remove_child(ch)
		ch.queue_free()


# =============================================================================
# WAVE 6 POLISH: LAYERED MULTI-FROND INDOOR ARECA PALMS IN TERRACOTTA PLANTERS
# =============================================================================

func _build_upgraded_atrium_palms() -> void:
	if _palms_root == null:
		return

	# Shared PBR materials for all 12 Ground Atrium palms (low draw overhead)
	var mat_terracotta := StandardMaterial3D.new()
	mat_terracotta.albedo_color = Color(0.68, 0.34, 0.22, 1.0)
	mat_terracotta.roughness = 0.66
	mat_terracotta.metallic = 0.02

	var mat_plinth := StandardMaterial3D.new()
	mat_plinth.albedo_color = Color(0.24, 0.22, 0.20, 1.0)
	mat_plinth.roughness = 0.72
	mat_plinth.metallic = 0.05

	var mat_soil := StandardMaterial3D.new()
	mat_soil.albedo_color = Color(0.18, 0.13, 0.09, 1.0)
	mat_soil.roughness = 0.94

	var mat_cane := StandardMaterial3D.new()
	mat_cane.albedo_color = Color(0.36, 0.34, 0.20, 1.0)
	mat_cane.roughness = 0.68

	var mat_frond_deep: Material = _make_palm_frond_material(Color(0.16, 0.39, 0.15, 1.0), 0.64)
	var mat_frond_mid: Material = _make_palm_frond_material(Color(0.25, 0.52, 0.20, 1.0), 0.78)

	# Build shared geometry once and instance across all 12 Ground Atrium planter sockets
	var pot_mesh: ArrayMesh = _build_terracotta_pot_mesh()
	var plinth_mesh := CylinderMesh.new()
	plinth_mesh.top_radius = 0.43
	plinth_mesh.bottom_radius = 0.45
	plinth_mesh.height = 0.07
	plinth_mesh.radial_segments = 20

	var soil_mesh := CylinderMesh.new()
	soil_mesh.top_radius = 0.50
	soil_mesh.bottom_radius = 0.48
	soil_mesh.height = 0.06
	soil_mesh.radial_segments = 16

	var cane_mesh: ArrayMesh = _build_areca_canes_mesh()
	var fronds_deep_mesh: ArrayMesh = _build_areca_fronds_mesh(false)
	var fronds_mid_mesh: ArrayMesh = _build_areca_fronds_mesh(true)

	for i: int in range(ATRIUM_PALM_PLANTER_POSITIONS.size()):
		var holder := Node3D.new()
		holder.name = "AtriumArecaPalm_" + str(i)
		holder.position = ATRIUM_PALM_PLANTER_POSITIONS[i]
		holder.rotation.y = float(i) * 1.17
		var sc: float = 0.94 + float(i % 3) * 0.05
		holder.scale = Vector3(sc, sc, sc)

		var mi_plinth := MeshInstance3D.new()
		mi_plinth.name = "Plinth"
		mi_plinth.mesh = plinth_mesh
		mi_plinth.position = Vector3(0.0, 0.035, 0.0)
		mi_plinth.material_override = mat_plinth
		_set_visibility_range(mi_plinth, 110.0)
		holder.add_child(mi_plinth)

		var mi_pot := MeshInstance3D.new()
		mi_pot.name = "TerracottaPot"
		mi_pot.mesh = pot_mesh
		mi_pot.material_override = mat_terracotta
		_set_visibility_range(mi_pot, 110.0)
		holder.add_child(mi_pot)

		var mi_soil := MeshInstance3D.new()
		mi_soil.name = "Soil"
		mi_soil.mesh = soil_mesh
		mi_soil.position = Vector3(0.0, 0.67, 0.0)
		mi_soil.material_override = mat_soil
		mi_soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_set_visibility_range(mi_soil, 95.0)
		holder.add_child(mi_soil)

		var mi_canes := MeshInstance3D.new()
		mi_canes.name = "PalmCanes"
		mi_canes.mesh = cane_mesh
		mi_canes.material_override = mat_cane
		_set_visibility_range(mi_canes, 110.0)
		holder.add_child(mi_canes)

		var mi_deep := MeshInstance3D.new()
		mi_deep.name = "FrondsLower"
		mi_deep.mesh = fronds_deep_mesh
		mi_deep.material_override = mat_frond_deep
		_set_visibility_range(mi_deep, 110.0)
		holder.add_child(mi_deep)

		var mi_mid := MeshInstance3D.new()
		mi_mid.name = "FrondsUpper"
		mi_mid.mesh = fronds_mid_mesh
		mi_mid.material_override = mat_frond_mid
		_set_visibility_range(mi_mid, 110.0)
		holder.add_child(mi_mid)

		_palms_root.add_child(holder)


func _make_palm_frond_material(albedo_col: Color, backlight_str: float) -> Material:
	var sh: Shader = _shader_cache.get("foliage_leaf", null) as Shader
	if sh != null:
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("albedo_tex", _tex_or_white(null))
		mat.set_shader_parameter("tex_blend", 0.0)
		mat.set_shader_parameter("albedo_color", albedo_col)
		mat.set_shader_parameter("alpha_scissor", 0.1)
		mat.set_shader_parameter("backlight_strength", backlight_str)
		mat.set_shader_parameter("roughness_base", 0.38)
		mat.set_shader_parameter("specular_amount", 0.42)
		mat.set_shader_parameter("sway_amplitude", 0.014)
		return mat
	var fallback := StandardMaterial3D.new()
	fallback.albedo_color = albedo_col
	fallback.roughness = 0.42
	fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
	return fallback


func _build_terracotta_pot_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Array] = [
		[0.06, 0.40],
		[0.24, 0.46],
		[0.48, 0.52],
		[0.64, 0.55],
		[0.66, 0.60],
		[0.74, 0.60],
		[0.76, 0.56],
		[0.70, 0.51],
	]
	var segs: int = 20
	for r_idx: int in range(rings.size() - 1):
		var y0: float = float(rings[r_idx][0])
		var rad0: float = float(rings[r_idx][1])
		var y1: float = float(rings[r_idx + 1][0])
		var rad1: float = float(rings[r_idx + 1][1])
		for s: int in range(segs):
			var a0: float = TAU * float(s) / float(segs)
			var a1: float = TAU * float(s + 1) / float(segs)
			var p00 := Vector3(cos(a0) * rad0, y0, sin(a0) * rad0)
			var p10 := Vector3(cos(a1) * rad0, y0, sin(a1) * rad0)
			var p01 := Vector3(cos(a0) * rad1, y1, sin(a0) * rad1)
			var p11 := Vector3(cos(a1) * rad1, y1, sin(a1) * rad1)
			st.set_uv(Vector2(float(s) / float(segs), y0))
			st.add_vertex(p00)
			st.set_uv(Vector2(float(s) / float(segs), y1))
			st.add_vertex(p01)
			st.set_uv(Vector2(float(s + 1) / float(segs), y1))
			st.add_vertex(p11)

			st.set_uv(Vector2(float(s) / float(segs), y0))
			st.add_vertex(p00)
			st.set_uv(Vector2(float(s + 1) / float(segs), y1))
			st.add_vertex(p11)
			st.set_uv(Vector2(float(s + 1) / float(segs), y0))
			st.add_vertex(p10)
	st.generate_normals()
	return st.commit()


func _build_areca_canes_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 5 slender gently-splayed palm canes rising out of the terracotta planter
	var cane_specs: Array[Array] = [
		[0.0, 0.0, 1.85, 0.055, 0.030, 0.06, 0.02],
		[0.14, 0.08, 1.58, 0.048, 0.026, 0.24, 0.14],
		[-0.15, 0.10, 1.48, 0.046, 0.025, -0.25, 0.16],
		[-0.08, -0.15, 1.38, 0.044, 0.024, -0.14, -0.26],
		[0.12, -0.13, 1.28, 0.042, 0.022, 0.20, -0.22],
	]
	var segs: int = 8
	var steps: int = 5
	for spec: Array in cane_specs:
		var bx: float = float(spec[0])
		var bz: float = float(spec[1])
		var h: float = float(spec[2])
		var r_bot: float = float(spec[3])
		var r_top: float = float(spec[4])
		var lean_x: float = float(spec[5])
		var lean_z: float = float(spec[6])
		for k: int in range(steps):
			var t0: float = float(k) / float(steps)
			var t1: float = float(k + 1) / float(steps)
			var c0 := Vector3(bx + lean_x * t0 * t0, 0.64 + h * t0, bz + lean_z * t0 * t0)
			var c1 := Vector3(bx + lean_x * t1 * t1, 0.64 + h * t1, bz + lean_z * t1 * t1)
			var rad0: float = lerpf(r_bot, r_top, t0)
			var rad1: float = lerpf(r_bot, r_top, t1)
			for s: int in range(segs):
				var a0: float = TAU * float(s) / float(segs)
				var a1: float = TAU * float(s + 1) / float(segs)
				var p00 := c0 + Vector3(cos(a0) * rad0, 0.0, sin(a0) * rad0)
				var p10 := c0 + Vector3(cos(a1) * rad0, 0.0, sin(a1) * rad0)
				var p01 := c1 + Vector3(cos(a0) * rad1, 0.0, sin(a0) * rad1)
				var p11 := c1 + Vector3(cos(a1) * rad1, 0.0, sin(a1) * rad1)
				st.set_uv(Vector2(float(s) / float(segs), t0))
				st.add_vertex(p00)
				st.set_uv(Vector2(float(s) / float(segs), t1))
				st.add_vertex(p01)
				st.set_uv(Vector2(float(s + 1) / float(segs), t1))
				st.add_vertex(p11)

				st.set_uv(Vector2(float(s) / float(segs), t0))
				st.add_vertex(p00)
				st.set_uv(Vector2(float(s + 1) / float(segs), t1))
				st.add_vertex(p11)
				st.set_uv(Vector2(float(s + 1) / float(segs), t0))
				st.add_vertex(p10)
	st.generate_normals()
	return st.commit()


func _build_areca_fronds_mesh(upper_tier: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Layered arching pinnate fronds: 14 lower/mid deep-emerald fronds + 12 upper sunlit fronds
	var frond_count: int = 12 if upper_tier else 14
	for f: int in range(frond_count):
		var az: float = TAU * float(f) / float(frond_count) + (0.26 if upper_tier else 0.0)
		var dir_xz := Vector3(cos(az), 0.0, sin(az))
		var side_xz := Vector3(-sin(az), 0.0, cos(az))
		var base_y: float = (2.15 + float(f % 3) * 0.18) if upper_tier else (1.58 + float(f % 4) * 0.16)
		var origin := Vector3(dir_xz.x * 0.16, base_y, dir_xz.z * 0.16)
		var frond_len: float = (1.18 + float(f % 3) * 0.12) if upper_tier else (1.36 + float(f % 3) * 0.14)
		var arch_rise: float = (0.78 + float(f % 2) * 0.14) if upper_tier else (0.48 + float(f % 3) * 0.10)
		var tip_droop: float = 0.56 if upper_tier else 0.78

		# 8 paired tapered V-angled leaflets along the arched rachis curve
		var leaflet_pairs: int = 8
		for p: int in range(leaflet_pairs):
			var u: float = (float(p) + 0.6) / float(leaflet_pairs)
			var u_next: float = minf(u + 0.10, 1.0)
			var p_spine: Vector3 = origin + dir_xz * (frond_len * u) + Vector3(0.0, arch_rise * sin(u * PI * 0.78) - tip_droop * u * u, 0.0)
			var p_spine_n: Vector3 = origin + dir_xz * (frond_len * u_next) + Vector3(0.0, arch_rise * sin(u_next * PI * 0.78) - tip_droop * u_next * u_next, 0.0)
			var fwd: Vector3 = (p_spine_n - p_spine).normalized()
			var envelope: float = sin(clampf(u, 0.08, 0.96) * PI)
			var leaf_len: float = (0.26 + 0.30 * envelope) * (0.92 if upper_tier else 1.05)
			var leaf_half_w: float = 0.036 + 0.022 * envelope

			for side_sign: float in [-1.0, 1.0]:
				var out_dir: Vector3 = (side_xz * side_sign * 0.86 + fwd * 0.44 + Vector3(0.0, 0.18 - u * 0.34, 0.0)).normalized()
				var tip: Vector3 = p_spine + out_dir * leaf_len
				var mid: Vector3 = p_spine + out_dir * (leaf_len * 0.45) + Vector3(0.0, 0.035, 0.0)
				var base_a: Vector3 = p_spine - fwd * leaf_half_w
				var base_b: Vector3 = p_spine + fwd * leaf_half_w
				var mid_a: Vector3 = mid - fwd * (leaf_half_w * 0.85)
				var mid_b: Vector3 = mid + fwd * (leaf_half_w * 0.85)

				st.set_uv(Vector2(0.0, 0.0))
				st.add_vertex(base_a)
				st.set_uv(Vector2(0.5, 0.0))
				st.add_vertex(mid_a)
				st.set_uv(Vector2(0.5, 1.0))
				st.add_vertex(mid_b)

				st.set_uv(Vector2(0.0, 0.0))
				st.add_vertex(base_a)
				st.set_uv(Vector2(0.5, 1.0))
				st.add_vertex(mid_b)
				st.set_uv(Vector2(0.0, 1.0))
				st.add_vertex(base_b)

				st.set_uv(Vector2(0.5, 0.0))
				st.add_vertex(mid_a)
				st.set_uv(Vector2(1.0, 0.5))
				st.add_vertex(tip)
				st.set_uv(Vector2(0.5, 1.0))
				st.add_vertex(mid_b)
	st.generate_normals()
	return st.commit()

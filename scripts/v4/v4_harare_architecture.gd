class_name V4HarareArchitecture
extends RefCounted
## =============================================================================
## No Way Home (V4) — V4HarareArchitecture (Zero-Blockout Harare Buildings)
## -----------------------------------------------------------------------------
## High-detail, laptop-optimized procedural Harare architectural generator that
## converts every OpenStreetMap (OSM) building footprint across all 33 Harare
## districts into authentic, textured, zero-blockout 3D Harare architecture:
##
##   1. cbd_highrise (Central Harare):
##      Granite/concrete podium, ground-floor shopfront canopy, recessed
##      curtain-glass & mullion window bands, projecting floor spandrel ledges,
##      3D rooftop parapet with coping, and mechanical/HVAC penthouse.
##   2. commercial_arcade (Avondale, Borrowdale, Highlands, Westgate, Kamfinsa):
##      2-3 story warm stucco/facebrick retail frontage, projecting colonnade
##      awnings with grounded pillars, recessed dark glass shopfronts, and
##      bold painted signage fascia.
##   3. suburban_villa (Ridgeway, Borrowdale Brooke, Chisipite, Glen Lorne,
##      Gunhill, Mount Pleasant, Greystone Park, Vainona):
##      Pitched hipped terracotta/slate roof with eaves overhang, cream/ochre
##      stucco walls, recessed windows with sills & lintels, columned front
##      veranda, and terrain-grounded low perimeter durawall with driveway gap.
##   4. high_density_home (Mbare, Highfield, Glen Norah, Budiriro, Glen View,
##      Kuwadzana, Mabvuku, Mufakose, Kambuzuma, Rugare, Sunningdale, Arcadia,
##      Chitungwiza):
##      Gabled/pitched corrugated IBR or weathered asbestos roof with overhang,
##      pastel/terracotta/ochre painted plastered walls, recessed doors/windows,
##      and raised concrete front stoop.
##   5. industrial_warehouse (Msasa, Workington, Southerton, Airport):
##      Curved barrel-vault or gabled corrugated steel roof, concrete dado wall
##      with ribbed steel upper siding, recessed roller-shutter loading bays
##      with concrete aprons, and high-wall/ridge clerestory louver vents.
##
## Performance & Grounding Guarantees:
##   - Shared cached PBR StandardMaterial3D library with procedural
##     NoiseTexture2D albedo + normal + roughness maps (matte roughness >= 0.68,
##     metallic <= 0.15 on non-glass/non-metal surfaces — zero sun glare).
##   - Per-district spatial chunk batching (SurfaceTool -> multi-surface
##     ArrayMesh) so thousands of buildings render in a handful of draw calls.
##   - Every building samples terrain_grounder.get_ground_height(x, z) across
##     its footprint and extrudes a solid foundation plinth -2.5m below the
##     lowest corner grade so zero buildings ever float on hills.
## =============================================================================

# --- HarareGeo Coordinate Contract (self-contained, matches HarareGeo) --------
const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0

# --- Architectural Archetypes -------------------------------------------------
const ARCH_CBD_HIGHRISE: String = "cbd_highrise"
const ARCH_COMMERCIAL_ARCADE: String = "commercial_arcade"
const ARCH_SUBURBAN_VILLA: String = "suburban_villa"
const ARCH_HIGH_DENSITY_HOME: String = "high_density_home"
const ARCH_INDUSTRIAL_WAREHOUSE: String = "industrial_warehouse"

# --- Geometry & Grounding Constants -------------------------------------------
const PLINTH_BELOW_GRADE_M: float = 2.5
const PLINTH_ABOVE_BASE_M: float = 0.45
const PLINTH_FLARE_M: float = 0.10
const DEFAULT_CHUNK_SIZE_M: float = 220.0
const DEFAULT_VISIBILITY_RANGE_M: float = 1400.0
const MIN_FOOTPRINT_AREA_M2: float = 5.0
const MAX_MITER_RATIO: float = 1.65
const NOISE_TEX_SIZE: int = 256

# --- District -> Default Archetype Mapping (all 33 Harare districts + aliases) -
const DISTRICT_ARCHETYPE_MAP: Dictionary = {
	# Central Harare CBD
	"central_harare": ARCH_CBD_HIGHRISE,
	"cbd": ARCH_CBD_HIGHRISE,
	"cbd_core": ARCH_CBD_HIGHRISE,
	"cbd_frontages": ARCH_CBD_HIGHRISE,
	"eastgate_fourth": ARCH_CBD_HIGHRISE,
	"harare_cbd": ARCH_CBD_HIGHRISE,
	"avenues": ARCH_CBD_HIGHRISE,
	"kopje": ARCH_CBD_HIGHRISE,
	# Commercial Arcade hubs
	"avondale": ARCH_COMMERCIAL_ARCADE,
	"borrowdale": ARCH_COMMERCIAL_ARCADE,
	"highlands": ARCH_COMMERCIAL_ARCADE,
	"highlands_park": ARCH_COMMERCIAL_ARCADE,
	"westgate": ARCH_COMMERCIAL_ARCADE,
	"kamfinsa": ARCH_COMMERCIAL_ARCADE,
	"eastlea": ARCH_COMMERCIAL_ARCADE,
	"eastlea_milton_park": ARCH_COMMERCIAL_ARCADE,
	"milton_park": ARCH_COMMERCIAL_ARCADE,
	"belvedere": ARCH_COMMERCIAL_ARCADE,
	"belvedere_warren_park": ARCH_COMMERCIAL_ARCADE,
	# Low-density leafy suburban villas
	"ridgeway": ARCH_SUBURBAN_VILLA,
	"borrowdale_brooke": ARCH_SUBURBAN_VILLA,
	"chisipite": ARCH_SUBURBAN_VILLA,
	"chisipite_glen_lorne": ARCH_SUBURBAN_VILLA,
	"glen_lorne": ARCH_SUBURBAN_VILLA,
	"gunhill": ARCH_SUBURBAN_VILLA,
	"mount_pleasant": ARCH_SUBURBAN_VILLA,
	"avondale_mount_pleasant": ARCH_SUBURBAN_VILLA,
	"greystone_park": ARCH_SUBURBAN_VILLA,
	"vainona": ARCH_SUBURBAN_VILLA,
	"vainona_pomona": ARCH_SUBURBAN_VILLA,
	"pomona": ARCH_SUBURBAN_VILLA,
	"greendale": ARCH_SUBURBAN_VILLA,
	"mabelreign": ARCH_SUBURBAN_VILLA,
	"marlborough": ARCH_SUBURBAN_VILLA,
	"mabelreign_marlborough": ARCH_SUBURBAN_VILLA,
	"hatfield": ARCH_SUBURBAN_VILLA,
	"hatfield_cranborne": ARCH_SUBURBAN_VILLA,
	"cranborne": ARCH_SUBURBAN_VILLA,
	"waterfalls": ARCH_SUBURBAN_VILLA,
	"belgravia": ARCH_SUBURBAN_VILLA,
	"alexandra_park": ARCH_SUBURBAN_VILLA,
	"groombridge": ARCH_SUBURBAN_VILLA,
	"mandara": ARCH_SUBURBAN_VILLA,
	"hogerty_hill": ARCH_SUBURBAN_VILLA,
	"rolf_valley": ARCH_SUBURBAN_VILLA,
	"emerald_hill": ARCH_SUBURBAN_VILLA,
	# High-density residential suburbs
	"mbare": ARCH_HIGH_DENSITY_HOME,
	"highfield": ARCH_HIGH_DENSITY_HOME,
	"glen_norah": ARCH_HIGH_DENSITY_HOME,
	"highfield_glen_norah": ARCH_HIGH_DENSITY_HOME,
	"budiriro": ARCH_HIGH_DENSITY_HOME,
	"glen_view": ARCH_HIGH_DENSITY_HOME,
	"budiriro_glen_view": ARCH_HIGH_DENSITY_HOME,
	"kuwadzana": ARCH_HIGH_DENSITY_HOME,
	"dzivarasekwa": ARCH_HIGH_DENSITY_HOME,
	"kuwadzana_dzivarasekwa": ARCH_HIGH_DENSITY_HOME,
	"mabvuku": ARCH_HIGH_DENSITY_HOME,
	"tafara": ARCH_HIGH_DENSITY_HOME,
	"epworth": ARCH_HIGH_DENSITY_HOME,
	"mabvuku_tafara_epworth": ARCH_HIGH_DENSITY_HOME,
	"mufakose": ARCH_HIGH_DENSITY_HOME,
	"kambuzuma": ARCH_HIGH_DENSITY_HOME,
	"rugare": ARCH_HIGH_DENSITY_HOME,
	"sunningdale": ARCH_HIGH_DENSITY_HOME,
	"arcadia": ARCH_HIGH_DENSITY_HOME,
	"chitungwiza": ARCH_HIGH_DENSITY_HOME,
	"warren_park": ARCH_HIGH_DENSITY_HOME,
	"hatcliffe": ARCH_HIGH_DENSITY_HOME,
	"hopley": ARCH_HIGH_DENSITY_HOME,
	# Industrial & logistics zones
	"msasa": ARCH_INDUSTRIAL_WAREHOUSE,
	"greendale_msasa": ARCH_INDUSTRIAL_WAREHOUSE,
	"workington": ARCH_INDUSTRIAL_WAREHOUSE,
	"southerton": ARCH_INDUSTRIAL_WAREHOUSE,
	"southerton_workington": ARCH_INDUSTRIAL_WAREHOUSE,
	"airport": ARCH_INDUSTRIAL_WAREHOUSE,
	"waterfalls_airport_road": ARCH_INDUSTRIAL_WAREHOUSE,
	"willowvale": ARCH_INDUSTRIAL_WAREHOUSE,
	"graniteside": ARCH_INDUSTRIAL_WAREHOUSE,
	"aspindale": ARCH_INDUSTRIAL_WAREHOUSE,
}

# Shared process-wide material cache so all 33 districts reuse GPU materials.
static var _shared_material_cache: Dictionary = {}


# =============================================================================
# PUBLIC API — COORDINATE HELPERS & ARCHETYPE SELECTION
# =============================================================================

static func m_per_deg_lon() -> float:
	return 111320.0 * cos(deg_to_rad(ORIGIN_LAT))


static func lat_lon_to_xz(lat: float, lon: float) -> Vector2:
	var x: float = (lon - ORIGIN_LON) * m_per_deg_lon()
	var z: float = -(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	return Vector2(x, z)


static func osm_pts_to_xz(pts: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for item: Variant in pts:
		if item is Array:
			var pair: Array = item as Array
			if pair.size() >= 2:
				out.append(lat_lon_to_xz(float(pair[0]), float(pair[1])))
		elif item is Vector2:
			out.append(item as Vector2)
	return out


## Selects one of the 5 authentic Harare architectural archetypes based on
## district identity, OSM building tags, height/levels, and footprint area.
static func select_archetype(
	district_id: String,
	building_data: Dictionary = {},
	footprint_area: float = 0.0
) -> String:
	var d_key: String = _normalize_key(district_id)
	var kind: String = str(building_data.get("kind", building_data.get("building", ""))).strip_edges().to_lower()
	var levels_int: int = int(str(building_data.get("levels", building_data.get("building:levels", "0"))))
	var amenity: String = str(building_data.get("amenity", "")).strip_edges().to_lower()
	var shop: String = str(building_data.get("shop", "")).strip_edges().to_lower()
	var bname: String = str(building_data.get("name", "")).strip_edges().to_lower()

	# 1. Strong explicit OSM industrial tags override district defaults.
	if kind in ["industrial", "warehouse", "factory", "manufacture", "hangar", "depot", "service", "garage", "storage_tank"] \
			or bname.contains("warehouse") or bname.contains("factory") or bname.contains("depot"):
		return ARCH_INDUSTRIAL_WAREHOUSE

	# 2. Tall explicit multi-storey offices/hotels/apartments -> CBD Highrise.
	if levels_int >= 4 or kind in ["office", "hotel", "bank", "government", "hospital", "university"] \
			or bname.contains("tower") or bname.contains("house") and d_key.contains("cbd"):
		if d_key.contains("cbd") or d_key == "central_harare" or d_key == "eastgate_fourth" or levels_int >= 4:
			return ARCH_CBD_HIGHRISE

	# 3. Retail / commercial frontages outside CBD core -> Commercial Arcade.
	if kind in ["retail", "commercial", "supermarket", "marketplace", "mall", "shop", "restaurant"] \
			or shop != "" or amenity in ["marketplace", "bank", "restaurant", "cafe", "pharmacy", "cinema"] \
			or bname.contains("shopping") or bname.contains("arcade") or bname.contains("mall") or bname.contains("centre"):
		if d_key.contains("cbd") or d_key == "central_harare" or d_key == "eastgate_fourth":
			return ARCH_CBD_HIGHRISE if (levels_int >= 4 or footprint_area >= 420.0) else ARCH_COMMERCIAL_ARCADE
		return ARCH_COMMERCIAL_ARCADE

	# 4. Explicit residential house tags respect high-density vs suburban district.
	if kind in ["house", "detached", "semidetached_house", "bungalow", "residential", "terrace", "shed", "hut"]:
		var base_arch: String = _district_default_archetype(d_key)
		if base_arch == ARCH_HIGH_DENSITY_HOME:
			return ARCH_HIGH_DENSITY_HOME
		if base_arch == ARCH_SUBURBAN_VILLA or base_arch == ARCH_COMMERCIAL_ARCADE:
			return ARCH_SUBURBAN_VILLA

	# 5. District-level default with smart area heuristics for mixed districts.
	var district_arch: String = _district_default_archetype(d_key)
	if district_arch == ARCH_CBD_HIGHRISE:
		if footprint_area > 0.0 and footprint_area < 95.0 and levels_int <= 2:
			return ARCH_COMMERCIAL_ARCADE
		return ARCH_CBD_HIGHRISE
	if district_arch == ARCH_INDUSTRIAL_WAREHOUSE:
		if footprint_area > 0.0 and footprint_area < 120.0 and d_key == "greendale_msasa":
			return ARCH_SUBURBAN_VILLA
		return ARCH_INDUSTRIAL_WAREHOUSE
	if district_arch == ARCH_COMMERCIAL_ARCADE:
		if footprint_area > 0.0 and footprint_area < 240.0 and kind in ["", "yes"]:
			return ARCH_SUBURBAN_VILLA
		return ARCH_COMMERCIAL_ARCADE

	return district_arch


static func _district_default_archetype(d_key: String) -> String:
	if DISTRICT_ARCHETYPE_MAP.has(d_key):
		return str(DISTRICT_ARCHETYPE_MAP[d_key])
	# Substring fallback for compound district names.
	for key: Variant in DISTRICT_ARCHETYPE_MAP.keys():
		var k_str: String = str(key)
		if d_key.contains(k_str):
			return str(DISTRICT_ARCHETYPE_MAP[k_str])
	return ARCH_SUBURBAN_VILLA


static func _normalize_key(raw: String) -> String:
	return raw.strip_edges().to_lower().replace(" ", "_").replace("-", "_").replace("/", "_")


## Computes authentic Harare building height (meters) for an archetype + OSM tags.
static func compute_building_height(archetype: String, building_data: Dictionary, area: float, b_seed: int) -> float:
	var levels_str: String = str(building_data.get("levels", building_data.get("building:levels", ""))).strip_edges()
	var levels: int = int(levels_str)
	var kind: String = str(building_data.get("kind", building_data.get("building", ""))).strip_edges().to_lower()
	var h_rand: float = _hash_float(b_seed, 11)

	match archetype:
		ARCH_CBD_HIGHRISE:
			if levels > 0:
				return clampf(float(levels) * 3.4 + 1.0, 14.0, 72.0)
			if area >= 900.0:
				return lerpf(24.0, 56.0, h_rand)
			if area >= 360.0:
				return lerpf(18.0, 38.0, h_rand)
			return lerpf(14.5, 25.0, h_rand)

		ARCH_COMMERCIAL_ARCADE:
			if levels > 0:
				return clampf(float(levels) * 3.4, 6.8, 13.6)
			return lerpf(7.0, 10.6, h_rand)

		ARCH_SUBURBAN_VILLA:
			if levels >= 2:
				return clampf(float(levels) * 3.1, 6.0, 7.2)
			if area >= 260.0 and h_rand > 0.55:
				return lerpf(5.8, 6.6, h_rand)
			return lerpf(3.4, 4.2, h_rand)

		ARCH_HIGH_DENSITY_HOME:
			if levels >= 2:
				return clampf(float(levels) * 2.9, 5.6, 6.4)
			if kind in ["shed", "kiosk", "garage"]:
				return 2.7
			return lerpf(3.0, 3.55, h_rand)

		ARCH_INDUSTRIAL_WAREHOUSE:
			if levels > 0:
				return clampf(float(levels) * 4.2, 5.8, 12.6)
			if area >= 650.0:
				return lerpf(7.5, 10.5, h_rand)
			return lerpf(5.6, 8.2, h_rand)

		_:
			return 6.0


# =============================================================================
# PUBLIC API — DISTRICT & CHUNK BUILDERS
# =============================================================================

## Loads an OSM JSON file (`res://...` or absolute path) and builds all Harare
## buildings as batched multi-surface ArrayMesh chunks grounded onto terrain.
func build_district_from_osm_file(
	parent: Node3D,
	osm_json_path: String,
	district_id: String,
	terrain_grounder: Variant = null,
	opts: Dictionary = {}
) -> Dictionary:
	var file_path: String = osm_json_path
	if not FileAccess.file_exists(file_path):
		file_path = ProjectSettings.globalize_path(osm_json_path)
	if not FileAccess.file_exists(file_path):
		push_warning("V4HarareArchitecture: OSM file not found: %s" % osm_json_path)
		return {"ok": false, "error": "file_not_found", "path": osm_json_path}

	var f: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "open_failed", "path": file_path}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {"ok": false, "error": "invalid_json", "path": file_path}

	var data: Dictionary = parsed as Dictionary
	var buildings: Array = data.get("buildings", [])
	var resolved_district: String = district_id if district_id != "" else str(data.get("zone", ""))
	return build_district_buildings(parent, buildings, resolved_district, terrain_grounder, opts)


## Builds every OSM building footprint in `buildings` into spatial chunks under
## `parent`. Returns stats, chunk_nodes, and building_index.
func build_district_buildings(
	parent: Node3D,
	buildings: Array,
	district_id: String,
	terrain_grounder: Variant = null,
	opts: Dictionary = {}
) -> Dictionary:
	var chunk_size: float = maxf(float(opts.get("chunk_size", DEFAULT_CHUNK_SIZE_M)), 60.0)
	var vis_range: float = float(opts.get("visibility_range_end", DEFAULT_VISIBILITY_RANGE_M))
	var add_collision: bool = bool(opts.get("add_collision", true))
	var cast_shadows: bool = bool(opts.get("cast_shadows", true))
	var world_offset: Vector3 = opts.get("world_offset", Vector3.ZERO) as Vector3
	var max_buildings: int = int(opts.get("max_buildings", 0))

	var chunks: Dictionary = {} # Vector2i -> { "surfaces": Dict[String, SurfaceTool], "col_faces": PackedVector3Array, "count": int }
	var archetype_counts: Dictionary = {
		ARCH_CBD_HIGHRISE: 0,
		ARCH_COMMERCIAL_ARCADE: 0,
		ARCH_SUBURBAN_VILLA: 0,
		ARCH_HIGH_DENSITY_HOME: 0,
		ARCH_INDUSTRIAL_WAREHOUSE: 0,
	}
	var building_index: Array[Dictionary] = []
	var built_count: int = 0

	for idx: int in buildings.size():
		if max_buildings > 0 and built_count >= max_buildings:
			break
		var item: Variant = buildings[idx]
		if not (item is Dictionary):
			continue
		var bd: Dictionary = item as Dictionary

		var poly_world: PackedVector2Array
		if bd.has("poly_xz") and bd["poly_xz"] is PackedVector2Array:
			poly_world = bd["poly_xz"] as PackedVector2Array
		else:
			poly_world = osm_pts_to_xz(bd.get("pts", []))

		poly_world = _clean_polygon(poly_world)
		if poly_world.size() < 3:
			continue

		if _signed_area_xz(poly_world) < 0.0:
			poly_world.reverse()
		var area: float = _signed_area_xz(poly_world)
		if area < MIN_FOOTPRINT_AREA_M2:
			continue

		var centroid: Vector2 = _centroid_xz(poly_world)
		var b_seed: int = _hash_building_seed(centroid, idx, district_id)
		var archetype: String = select_archetype(district_id, bd, area)
		var height: float = compute_building_height(archetype, bd, area, b_seed)

		# Ground accurately across the footprint using terrain_grounder.
		var g_stats: Vector3 = _sample_footprint_ground(poly_world, centroid, terrain_grounder)
		var min_ground_y: float = g_stats.x
		var max_ground_y: float = g_stats.y
		var center_ground_y: float = g_stats.z
		var base_y: float = lerpf(center_ground_y, max_ground_y, 0.35)
		var plinth_bottom_y: float = min_ground_y - PLINTH_BELOW_GRADE_M

		var chunk_key: Vector2i = Vector2i(
			int(floor(centroid.x / chunk_size)),
			int(floor(centroid.y / chunk_size))
		)
		if not chunks.has(chunk_key):
			chunks[chunk_key] = {
				"surfaces": {},
				"col_faces": PackedVector3Array(),
				"count": 0,
				"origin": Vector3(
					(float(chunk_key.x) + 0.5) * chunk_size,
					0.0,
					(float(chunk_key.y) + 0.5) * chunk_size
				),
			}

		var chunk_bag: Dictionary = chunks[chunk_key] as Dictionary
		var chunk_origin: Vector3 = chunk_bag["origin"] as Vector3
		var local_poly: PackedVector2Array = PackedVector2Array()
		local_poly.resize(poly_world.size())
		for i: int in poly_world.size():
			local_poly[i] = Vector2(
				poly_world[i].x - chunk_origin.x,
				poly_world[i].y - chunk_origin.z
			)

		build_single_building_into_chunk(
			chunk_bag["surfaces"] as Dictionary,
			chunk_bag["col_faces"] as PackedVector3Array,
			local_poly,
			archetype,
			height,
			base_y,
			plinth_bottom_y,
			b_seed,
			chunk_origin,
			terrain_grounder
		)

		chunk_bag["count"] = int(chunk_bag["count"]) + 1
		archetype_counts[archetype] = int(archetype_counts[archetype]) + 1
		built_count += 1

		building_index.append({
			"name": str(bd.get("name", "")),
			"kind": str(bd.get("kind", "")),
			"archetype": archetype,
			"height": height,
			"base_y": base_y,
			"plinth_bottom_y": plinth_bottom_y,
			"centroid": Vector3(centroid.x, base_y, centroid.y) - world_offset,
		})

	# Commit each spatial chunk into a single multi-surface ArrayMesh MeshInstance3D.
	var chunk_nodes: Array[Node3D] = []
	var total_surfaces: int = 0
	var district_tag: String = _normalize_key(district_id) if district_id != "" else "harare"

	for ck: Variant in chunks.keys():
		var k: Vector2i = ck as Vector2i
		var bag: Dictionary = chunks[k] as Dictionary
		var surfaces: Dictionary = bag["surfaces"] as Dictionary
		if surfaces.is_empty():
			continue

		var chunk_mesh: ArrayMesh = ArrayMesh.new()
		var surf_added: int = 0
		for mat_key_v: Variant in surfaces.keys():
			var mat_key: String = str(mat_key_v)
			var st: SurfaceTool = surfaces[mat_key] as SurfaceTool
			if st == null or not bool(st.get_meta(&"has_verts", false)):
				continue
			st.set_material(get_shared_material(mat_key))
			st.generate_tangents()
			st.index()
			chunk_mesh = st.commit(chunk_mesh)
			surf_added += 1

		if chunk_mesh == null or chunk_mesh.get_surface_count() == 0:
			continue
		total_surfaces += surf_added

		var chunk_origin: Vector3 = bag["origin"] as Vector3
		var chunk_node: Node3D = Node3D.new()
		chunk_node.name = "ArchChunk_%s_%d_%d" % [district_tag, k.x, k.y]
		chunk_node.position = chunk_origin - world_offset

		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "BuildingsMesh"
		mi.mesh = chunk_mesh
		mi.visibility_range_end = vis_range
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk_node.add_child(mi)

		if add_collision:
			var col_faces: PackedVector3Array = bag["col_faces"] as PackedVector3Array
			if col_faces.size() >= 3:
				var body: StaticBody3D = StaticBody3D.new()
				body.name = "BuildingCollision"
				body.collision_layer = 1
				body.collision_mask = 1
				var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
				shape.set_faces(col_faces)
				var col: CollisionShape3D = CollisionShape3D.new()
				col.name = "CollisionShape3D"
				col.shape = shape
				body.add_child(col)
				chunk_node.add_child(body)

		if parent != null:
			parent.add_child(chunk_node)
		chunk_nodes.append(chunk_node)

	return {
		"ok": true,
		"district": district_tag,
		"building_count": built_count,
		"chunk_count": chunk_nodes.size(),
		"surface_count": total_surfaces,
		"archetype_counts": archetype_counts,
		"chunk_nodes": chunk_nodes,
		"building_index": building_index,
		"material_cache_size": _shared_material_cache.size(),
	}


## Emits one complete, zero-blockout Harare building into `chunk_surfaces`
## (Dictionary[String, SurfaceTool]) and simplified hull triangles into
## `collision_faces`. `poly_local` must be cleaned and positive-area wound.
func build_single_building_into_chunk(
	chunk_surfaces: Dictionary,
	collision_faces: PackedVector3Array,
	poly_local: PackedVector2Array,
	archetype: String,
	height: float,
	base_y: float,
	plinth_bottom_y: float,
	b_seed: int,
	chunk_origin: Vector3 = Vector3.ZERO,
	terrain_grounder: Variant = null
) -> void:
	if poly_local.size() < 3 or height <= 0.5:
		return

	# 1. Grounded foundation plinth extending -2.5m below lowest corner grade.
	_emit_foundation_plinth(chunk_surfaces, poly_local, plinth_bottom_y, base_y + PLINTH_ABOVE_BASE_M)

	# 2. Simplified collision hull (outer prism from plinth to roofline).
	_emit_collision_hull(collision_faces, poly_local, plinth_bottom_y, base_y + height)

	# 3. Archetype-specific rich Harare architecture.
	match archetype:
		ARCH_CBD_HIGHRISE:
			_build_cbd_highrise(chunk_surfaces, poly_local, height, base_y, b_seed)
		ARCH_COMMERCIAL_ARCADE:
			_build_commercial_arcade(chunk_surfaces, poly_local, height, base_y, plinth_bottom_y, b_seed)
		ARCH_SUBURBAN_VILLA:
			_build_suburban_villa(chunk_surfaces, poly_local, height, base_y, plinth_bottom_y, b_seed, chunk_origin, terrain_grounder)
		ARCH_HIGH_DENSITY_HOME:
			_build_high_density_home(chunk_surfaces, poly_local, height, base_y, plinth_bottom_y, b_seed)
		ARCH_INDUSTRIAL_WAREHOUSE:
			_build_industrial_warehouse(chunk_surfaces, poly_local, height, base_y, plinth_bottom_y, b_seed)
		_:
			_build_suburban_villa(chunk_surfaces, poly_local, height, base_y, plinth_bottom_y, b_seed, chunk_origin, terrain_grounder)


# =============================================================================
# ARCHETYPE 1 — CBD HIGHRISE (Central Harare)
# Granite/concrete podium + recessed curtain-glass/mullion window bands +
# floor spandrel ledges + rooftop parapet & HVAC penthouse + shopfront canopy.
# =============================================================================

func _build_cbd_highrise(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	height: float,
	base_y: float,
	b_seed: int
) -> void:
	var n: int = pts.size()
	var top_y: float = base_y + height
	var podium_h: float = minf(4.2, height * 0.28)
	var podium_top_y: float = base_y + podium_h
	var tower_mat: String = "cbd_granite" if (b_seed % 3 != 0) else "cbd_concrete"
	var spandrel_mat: String = "cbd_spandrel"

	# A. Granite/concrete podium with recessed dark shopfront glass bays.
	var shop_y0: float = base_y + PLINTH_ABOVE_BASE_M
	var shop_y1: float = podium_top_y - 0.55
	for i: int in n:
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[(i + 1) % n]
		var seg_len: float = a2.distance_to(b2)
		if seg_len < 0.25:
			continue
		if seg_len >= 4.2 and shop_y1 > shop_y0 + 1.4:
			_emit_pier_and_recessed_glazing_edge(
				surfaces, a2, b2,
				base_y + PLINTH_ABOVE_BASE_M, podium_top_y,
				shop_y0 + 0.12, shop_y1,
				0.22, 4.4, 0.85,
				"cbd_granite", "glass_shopfront", "mullion_dark"
			)
		else:
			_emit_wall_segment(_get_st(surfaces, "cbd_granite"), a2, b2, base_y + PLINTH_ABOVE_BASE_M, podium_top_y, 4.0, 3.2)

	# B. Ground-floor shopfront canopy (projecting 1.55m cantilevered awning).
	var canopy_y0: float = podium_top_y - 0.45
	var canopy_y1: float = podium_top_y - 0.10
	_emit_projecting_band(_get_st(surfaces, "canopy_metal"), pts, canopy_y0, canopy_y1, 1.55, true, 3.0, 1.0)
	_emit_projecting_band(_get_st(surfaces, spandrel_mat), pts, podium_top_y - 0.10, podium_top_y + 0.28, 0.35, true, 4.0, 1.0)

	# C. Upper tower floors: spandrel ledges + recessed curtain-glass + mullions.
	var floor_h: float = 3.35
	var shaft_h: float = maxf(top_y - podium_top_y, floor_h)
	var floor_count: int = maxi(1, int(round(shaft_h / floor_h)))
	var actual_fh: float = shaft_h / float(floor_count)

	for f_idx: int in floor_count:
		var fy0: float = podium_top_y + float(f_idx) * actual_fh
		var fy1: float = fy0 + actual_fh
		var spandrel_h: float = actual_fh * 0.34
		var glass_y0: float = fy0 + spandrel_h * 0.55
		var glass_y1: float = fy1 - spandrel_h * 0.45

		# Projecting horizontal floor spandrel ledge between floors.
		if f_idx > 0:
			_emit_projecting_band(_get_st(surfaces, spandrel_mat), pts, fy0 - 0.14, fy0 + 0.14, 0.24, true, 4.0, 1.0)

		for i: int in n:
			var a2: Vector2 = pts[i]
			var b2: Vector2 = pts[(i + 1) % n]
			var seg_len: float = a2.distance_to(b2)
			if seg_len < 0.25:
				continue
			# Lower & upper spandrel wall strips.
			_emit_wall_segment(_get_st(surfaces, tower_mat), a2, b2, fy0, glass_y0, 4.0, 3.2)
			_emit_wall_segment(_get_st(surfaces, tower_mat), a2, b2, glass_y1, fy1, 4.0, 3.2)

			# Recessed curtain-glass band + vertical mullions on faces >= 2.8m.
			if seg_len >= 2.8:
				var edge_dir: Vector2 = (b2 - a2) / seg_len
				var outward2: Vector2 = Vector2(edge_dir.y, -edge_dir.x)
				var corner_pad: float = minf(0.45, seg_len * 0.12)
				var g_a: Vector2 = a2 + edge_dir * corner_pad
				var g_b: Vector2 = b2 - edge_dir * corner_pad
				var recess: float = 0.14

				# Corner piers
				_emit_wall_segment(_get_st(surfaces, tower_mat), a2, g_a, glass_y0, glass_y1, 4.0, 3.2)
				_emit_wall_segment(_get_st(surfaces, tower_mat), g_b, b2, glass_y0, glass_y1, 4.0, 3.2)
				# Recessed curtain glass
				var rg_a: Vector2 = g_a - outward2 * recess
				var rg_b: Vector2 = g_b - outward2 * recess
				_emit_wall_segment(_get_st(surfaces, "glass_curtain"), rg_a, rg_b, glass_y0, glass_y1, 2.6, 2.0)

				# Mullion vertical fins spaced every ~2.6m (capped for laptop perf)
				var bay_span: float = g_a.distance_to(g_b)
				var mullion_count: int = clampi(int(bay_span / 2.6), 1, 12)
				var st_mul: SurfaceTool = _get_st(surfaces, "mullion_dark")
				for m_i: int in mullion_count + 1:
					var t: float = float(m_i) / float(mullion_count)
					var mp: Vector2 = g_a.lerp(g_b, t)
					_emit_vertical_fin(st_mul, mp, outward2, edge_dir, glass_y0, glass_y1, 0.11, 0.16)
			else:
				_emit_wall_segment(_get_st(surfaces, tower_mat), a2, b2, glass_y0, glass_y1, 4.0, 3.2)

	# D. Rooftop crown cornice, 3D parapet wall with coping, and HVAC penthouse.
	_emit_projecting_band(_get_st(surfaces, spandrel_mat), pts, top_y - 0.30, top_y, 0.34, true, 4.0, 1.0)
	_emit_parapet_and_roof(surfaces, pts, top_y, 0.95, 0.34, spandrel_mat, "roof_flat_gravel")
	_emit_rooftop_hvac_penthouse(surfaces, pts, top_y - 0.20, height, b_seed)


# =============================================================================
# ARCHETYPE 2 — COMMERCIAL ARCADE (Avondale, Borrowdale, Highlands, Westgate, Kamfinsa)
# 2-3 story retail frontage, colonnade awnings + pillars, warm stucco/brick
# facade, recessed dark glass shopfronts, signage fascia.
# =============================================================================

func _build_commercial_arcade(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	height: float,
	base_y: float,
	plinth_bottom_y: float,
	b_seed: int
) -> void:
	var n: int = pts.size()
	var top_y: float = base_y + height
	var gf_h: float = minf(3.6, height * 0.48)
	var gf_top_y: float = base_y + gf_h

	var wall_palette: PackedStringArray = PackedStringArray(["stucco_ochre", "stucco_cream", "brick_warm", "stucco_sandstone"])
	var wall_mat: String = wall_palette[posmod(b_seed, wall_palette.size())]
	var fascia_palette: PackedStringArray = PackedStringArray(["sign_fascia_green", "sign_fascia_ochre", "sign_fascia_burgundy", "sign_fascia_navy"])
	var fascia_mat: String = fascia_palette[posmod(b_seed / 3, fascia_palette.size())]

	# Find the two longest edges to serve as primary retail colonnade frontages.
	var longest_idx: int = _find_longest_edge(pts)

	# A. Ground floor: recessed dark glass shopfronts between warm brick/stucco piers.
	var shop_y0: float = base_y + PLINTH_ABOVE_BASE_M
	var shop_y1: float = gf_top_y - 0.35
	for i: int in n:
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[(i + 1) % n]
		var seg_len: float = a2.distance_to(b2)
		if seg_len < 0.25:
			continue
		if seg_len >= 4.0 and shop_y1 > shop_y0 + 1.4:
			_emit_pier_and_recessed_glazing_edge(
				surfaces, a2, b2,
				shop_y0, gf_top_y,
				shop_y0 + 0.08, shop_y1,
				0.26, 4.2, 0.72,
				wall_mat, "glass_shopfront", "mullion_dark"
			)
		else:
			_emit_wall_segment(_get_st(surfaces, wall_mat), a2, b2, shop_y0, gf_top_y, 4.0, 3.2)

		# Colonnade awning + grounded pillars + signage fascia along major frontages.
		if (i == longest_idx or seg_len >= 9.0) and seg_len >= 4.8:
			_emit_colonnade_awning_edge(
				surfaces, a2, b2,
				base_y, plinth_bottom_y, gf_top_y,
				2.15, fascia_mat
			)

	# B. Upper retail/office stories with recessed windows + sills/lintels.
	if top_y > gf_top_y + 1.5:
		var upper_h: float = top_y - gf_top_y
		var upper_floors: int = maxi(1, int(round(upper_h / 3.2)))
		var ufh: float = upper_h / float(upper_floors)
		for uf: int in upper_floors:
			var uy0: float = gf_top_y + float(uf) * ufh
			var uy1: float = uy0 + ufh
			for i: int in n:
				var a2: Vector2 = pts[i]
				var b2: Vector2 = pts[(i + 1) % n]
				_emit_windowed_wall_edge(
					surfaces, a2, b2,
					uy0, uy1,
					wall_mat, "glass_window", "trim_cream",
					3.8, 1.5, 1.35, 0.14
				)

	# C. Cornice + parapet + flat roof deck.
	_emit_projecting_band(_get_st(surfaces, "trim_cream"), pts, top_y - 0.26, top_y, 0.30, true, 4.0, 1.0)
	_emit_parapet_and_roof(surfaces, pts, top_y, 0.72, 0.30, wall_mat, "roof_flat_gravel")


# =============================================================================
# ARCHETYPE 3 — SUBURBAN VILLA
# (Ridgeway, Borrowdale Brooke, Chisipite, Glen Lorne, Gunhill, Mount Pleasant,
#  Greystone Park, Vainona)
# Pitched hipped terracotta/slate roof with eaves overhang, cream/warm-ochre
# stucco walls, window frames/lintels, veranda columns, low perimeter durawall.
# =============================================================================

func _build_suburban_villa(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	height: float,
	base_y: float,
	plinth_bottom_y: float,
	b_seed: int,
	chunk_origin: Vector3,
	terrain_grounder: Variant
) -> void:
	var n: int = pts.size()
	var eaves_y: float = base_y + height
	var wall_palette: PackedStringArray = PackedStringArray(["stucco_cream", "stucco_ochre", "stucco_sandstone", "stucco_cream"])
	var wall_mat: String = wall_palette[posmod(b_seed, wall_palette.size())]
	var roof_mat: String = "roof_terracotta" if (b_seed % 3 != 0) else "roof_slate"

	# A. Stucco walls with recessed windows, sills & overhead lintels.
	var floors: int = 2 if height >= 5.5 else 1
	var fh: float = (eaves_y - (base_y + PLINTH_ABOVE_BASE_M)) / float(floors)
	for fl: int in floors:
		var fy0: float = base_y + PLINTH_ABOVE_BASE_M + float(fl) * fh
		var fy1: float = fy0 + fh
		for i: int in n:
			var a2: Vector2 = pts[i]
			var b2: Vector2 = pts[(i + 1) % n]
			_emit_windowed_wall_edge(
				surfaces, a2, b2,
				fy0, fy1,
				wall_mat, "glass_window", "trim_cream",
				4.2, 1.45, 1.25, 0.14
			)

	# B. Front columned veranda along longest edge.
	var longest_idx: int = _find_longest_edge(pts)
	var va: Vector2 = pts[longest_idx]
	var vb: Vector2 = pts[(longest_idx + 1) % n]
	if va.distance_to(vb) >= 5.0:
		_emit_villa_veranda(surfaces, va, vb, base_y, plinth_bottom_y, minf(eaves_y, base_y + 3.4), roof_mat)

	# C. Pitched hipped terracotta / slate roof with 0.55m eaves overhang.
	_emit_hipped_roof(surfaces, pts, eaves_y, 0.55, roof_mat, "trim_cream")

	# D. Authentic Harare low perimeter durawall (grounded to terrain, with driveway gate gap).
	var area: float = _signed_area_xz(pts)
	if area >= 45.0 and area <= 850.0:
		_emit_perimeter_durawall(surfaces, pts, longest_idx, base_y, chunk_origin, terrain_grounder)


# =============================================================================
# ARCHETYPE 4 — HIGH-DENSITY HOME
# (Mbare, Highfield, Glen Norah, Budiriro, Glen View, Kuwadzana, Mabvuku,
#  Mufakose, Kambuzuma, Rugare, Sunningdale, Arcadia, Chitungwiza)
# Gabled/pitched corrugated IBR/asbestos roof, pastel/terracotta/ochre painted
# plastered walls, recessed doors/windows, raised concrete front stoop.
# =============================================================================

func _build_high_density_home(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	height: float,
	base_y: float,
	plinth_bottom_y: float,
	b_seed: int
) -> void:
	var n: int = pts.size()
	var eaves_y: float = base_y + height
	var wall_palette: PackedStringArray = PackedStringArray([
		"stucco_terracotta",
		"stucco_ochre",
		"stucco_pastel_blue",
		"stucco_pastel_mint",
		"stucco_pastel_coral",
		"stucco_cream",
	])
	var wall_mat: String = wall_palette[posmod(b_seed, wall_palette.size())]
	var roof_palette: PackedStringArray = PackedStringArray(["roof_ibr_galv", "roof_asbestos", "roof_ibr_red"])
	var roof_mat: String = roof_palette[posmod(b_seed / 5, roof_palette.size())]

	var longest_idx: int = _find_longest_edge(pts)
	var wall_y0: float = base_y + PLINTH_ABOVE_BASE_M

	# A. Painted plastered walls with front recessed door + windows + stoop.
	for i: int in n:
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[(i + 1) % n]
		if i == longest_idx and a2.distance_to(b2) >= 3.4:
			_emit_front_door_and_stoop_edge(
				surfaces, a2, b2,
				base_y, plinth_bottom_y, wall_y0, eaves_y,
				wall_mat
			)
		else:
			_emit_windowed_wall_edge(
				surfaces, a2, b2,
				wall_y0, eaves_y,
				wall_mat, "glass_window", "trim_cream",
				3.8, 1.15, 1.05, 0.12
			)

	# B. Gabled corrugated IBR / asbestos roof (with gable triangles) or hipped fallback.
	_emit_gabled_or_pitched_roof(surfaces, pts, eaves_y, 0.36, roof_mat, wall_mat, "trim_cream", 0.30)


# =============================================================================
# ARCHETYPE 5 — INDUSTRIAL WAREHOUSE
# (Msasa, Workington, Southerton, Airport)
# Curved/gabled corrugated metal roof, ribbed steel siding, roller-shutter
# loading bays, clerestory vents.
# =============================================================================

func _build_industrial_warehouse(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	height: float,
	base_y: float,
	plinth_bottom_y: float,
	b_seed: int
) -> void:
	var n: int = pts.size()
	var eaves_y: float = base_y + height
	var dado_y: float = minf(base_y + 2.25, base_y + height * 0.35)
	var clerestory_h: float = clampf(height * 0.14, 0.70, 1.15)
	var clerestory_y0: float = eaves_y - clerestory_h - 0.18
	var clerestory_y1: float = eaves_y - 0.18
	var dado_mat: String = "plinth_concrete" if (b_seed % 2 == 0) else "brick_warm"
	var longest_idx: int = _find_longest_edge(pts)

	for i: int in n:
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[(i + 1) % n]
		var seg_len: float = a2.distance_to(b2)
		if seg_len < 0.25:
			continue

		if i == longest_idx and seg_len >= 6.5 and height >= 5.2:
			# Primary frontage with recessed roller-shutter loading bays + concrete dock apron.
			_emit_roller_shutter_frontage(
				surfaces, a2, b2,
				base_y, plinth_bottom_y, dado_y, clerestory_y0,
				dado_mat, "steel_ribbed"
			)
		else:
			# Concrete/brick lower dado + ribbed steel upper siding.
			_emit_wall_segment(_get_st(surfaces, dado_mat), a2, b2, base_y + PLINTH_ABOVE_BASE_M, dado_y, 4.0, 2.5)
			_emit_wall_segment(_get_st(surfaces, "steel_ribbed"), a2, b2, dado_y, clerestory_y0, 3.0, 3.0)

		# High-wall clerestory louver ventilation band.
		if seg_len >= 4.0 and clerestory_y1 > clerestory_y0 + 0.3:
			_emit_wall_segment(_get_st(surfaces, "clerestory_vent"), a2, b2, clerestory_y0, clerestory_y1, 2.5, 1.0)
			_emit_wall_segment(_get_st(surfaces, "mullion_dark"), a2, b2, clerestory_y1, eaves_y, 3.0, 1.0)
		else:
			_emit_wall_segment(_get_st(surfaces, "steel_ribbed"), a2, b2, clerestory_y0, eaves_y, 3.0, 3.0)

	# Curved barrel-vault (5-segment arch) or low-pitch gabled corrugated metal roof.
	var use_curved: bool = (b_seed % 2 == 0)
	_emit_warehouse_roof(surfaces, pts, eaves_y, use_curved)


# =============================================================================
# ARCHITECTURAL COMPONENT EMITTERS
# =============================================================================

func _emit_foundation_plinth(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	y_bottom: float,
	y_top: float
) -> void:
	var st: SurfaceTool = _get_st(surfaces, "plinth_concrete")
	var outer: PackedVector2Array = _offset_ring_miter(pts, PLINTH_FLARE_M)
	var n: int = pts.size()
	for i: int in n:
		var j: int = (i + 1) % n
		var o0: Vector2 = outer[i]
		var o1: Vector2 = outer[j]
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[j]
		_emit_wall_segment(st, o0, o1, y_bottom, y_top, 3.5, 2.5)
		# Top drip ledge connecting flared plinth to main wall.
		_quad_uv(st,
			Vector3(o0.x, y_top, o0.y),
			Vector3(o1.x, y_top, o1.y),
			Vector3(p1.x, y_top, p1.y),
			Vector3(p0.x, y_top, p0.y),
			Vector3.UP,
			Vector2(o0.x * 0.25, o0.y * 0.25),
			Vector2(o1.x * 0.25, o1.y * 0.25),
			Vector2(p1.x * 0.25, p1.y * 0.25),
			Vector2(p0.x * 0.25, p0.y * 0.25)
		)


func _emit_collision_hull(
	col_faces: PackedVector3Array,
	pts: PackedVector2Array,
	y0: float,
	y1: float
) -> void:
	var n: int = pts.size()
	for i: int in n:
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[(i + 1) % n]
		if a2.distance_to(b2) < 0.15:
			continue
		var a: Vector3 = Vector3(a2.x, y0, a2.y)
		var b: Vector3 = Vector3(b2.x, y0, b2.y)
		var c: Vector3 = Vector3(b2.x, y1, b2.y)
		var d: Vector3 = Vector3(a2.x, y1, a2.y)
		col_faces.append(a); col_faces.append(b); col_faces.append(c)
		col_faces.append(a); col_faces.append(c); col_faces.append(d)


func _emit_pier_and_recessed_glazing_edge(
	surfaces: Dictionary,
	a2: Vector2,
	b2: Vector2,
	y0: float,
	y1: float,
	glaze_y0: float,
	glaze_y1: float,
	recess_depth: float,
	bay_pitch: float,
	pier_width: float,
	pier_mat: String,
	glass_mat: String,
	frame_mat: String
) -> void:
	var seg_len: float = a2.distance_to(b2)
	var dir: Vector2 = (b2 - a2) / seg_len
	var outward2: Vector2 = Vector2(dir.y, -dir.x)
	var st_pier: SurfaceTool = _get_st(surfaces, pier_mat)
	var st_glass: SurfaceTool = _get_st(surfaces, glass_mat)
	var st_frame: SurfaceTool = _get_st(surfaces, frame_mat)

	# Upper lintel header & lower sill kickplate spanning full edge.
	if glaze_y0 > y0 + 0.02:
		_emit_wall_segment(st_pier, a2, b2, y0, glaze_y0, 4.0, 3.0)
	if y1 > glaze_y1 + 0.02:
		_emit_wall_segment(st_pier, a2, b2, glaze_y1, y1, 4.0, 3.0)

	var bays: int = clampi(int(floor((seg_len - pier_width) / bay_pitch)), 1, 10)
	var usable: float = seg_len - float(bays + 1) * pier_width
	if usable < 1.0:
		_emit_wall_segment(st_pier, a2, b2, glaze_y0, glaze_y1, 4.0, 3.0)
		return
	var glass_w: float = usable / float(bays)
	var cursor: float = 0.0

	for b_i: int in bays:
		var p_a: Vector2 = a2 + dir * cursor
		var p_b: Vector2 = a2 + dir * (cursor + pier_width)
		_emit_wall_segment(st_pier, p_a, p_b, glaze_y0, glaze_y1, 4.0, 3.0)
		cursor += pier_width

		var g_a: Vector2 = a2 + dir * cursor
		var g_b: Vector2 = a2 + dir * (cursor + glass_w)
		var rg_a: Vector2 = g_a - outward2 * recess_depth
		var rg_b: Vector2 = g_b - outward2 * recess_depth

		# Recessed glazing + left/right jamb reveals + top/bottom reveals.
		_emit_wall_segment(st_glass, rg_a, rg_b, glaze_y0, glaze_y1, 2.5, 2.5)
		_emit_wall_segment(st_frame, g_a, rg_a, glaze_y0, glaze_y1, 1.0, 2.5)
		_emit_wall_segment(st_frame, rg_b, g_b, glaze_y0, glaze_y1, 1.0, 2.5)
		cursor += glass_w

	# Closing right-hand pier.
	var end_a: Vector2 = a2 + dir * cursor
	_emit_wall_segment(st_pier, end_a, b2, glaze_y0, glaze_y1, 4.0, 3.0)


func _emit_colonnade_awning_edge(
	surfaces: Dictionary,
	a2: Vector2,
	b2: Vector2,
	base_y: float,
	plinth_bottom_y: float,
	gf_top_y: float,
	depth: float,
	fascia_mat: String
) -> void:
	var seg_len: float = a2.distance_to(b2)
	var dir: Vector2 = (b2 - a2) / seg_len
	var outward2: Vector2 = Vector2(dir.y, -dir.x)
	var out_vec: Vector3 = Vector3(outward2.x, 0.0, outward2.y)
	var oa: Vector2 = a2 + outward2 * depth
	var ob: Vector2 = b2 + outward2 * depth

	var awning_y0: float = gf_top_y - 0.35
	var awning_y1: float = gf_top_y + 0.40
	var roof_back_y: float = gf_top_y + 0.65

	# Sloped corrugated metal awning roof + underside soffit.
	var st_roof: SurfaceTool = _get_st(surfaces, "roof_ibr_galv")
	var slope_n: Vector3 = (Vector3(a2.x, roof_back_y, a2.y) - Vector3(oa.x, awning_y1, oa.y)).cross(Vector3(ob.x - oa.x, 0.0, ob.y - oa.y)).normalized()
	if slope_n.y < 0.0:
		slope_n = -slope_n
	_quad_uv(st_roof,
		Vector3(oa.x, awning_y1, oa.y),
		Vector3(ob.x, awning_y1, ob.y),
		Vector3(b2.x, roof_back_y, b2.y),
		Vector3(a2.x, roof_back_y, a2.y),
		slope_n,
		Vector2(0.0, 0.0), Vector2(seg_len / 2.5, 0.0),
		Vector2(seg_len / 2.5, depth / 2.5), Vector2(0.0, depth / 2.5)
	)
	var st_trim: SurfaceTool = _get_st(surfaces, "trim_cream")
	_quad_uv(st_trim,
		Vector3(b2.x, awning_y0, b2.y),
		Vector3(a2.x, awning_y0, a2.y),
		Vector3(oa.x, awning_y0, oa.y),
		Vector3(ob.x, awning_y0, ob.y),
		Vector3.DOWN,
		Vector2(0.0, 0.0), Vector2(seg_len / 2.5, 0.0),
		Vector2(seg_len / 2.5, depth / 2.5), Vector2(0.0, depth / 2.5)
	)

	# Bold painted retail signage fascia along the awning front.
	var st_fascia: SurfaceTool = _get_st(surfaces, fascia_mat)
	_quad_uv(st_fascia,
		Vector3(oa.x, awning_y0, oa.y),
		Vector3(ob.x, awning_y0, ob.y),
		Vector3(ob.x, awning_y1, ob.y),
		Vector3(oa.x, awning_y1, oa.y),
		out_vec,
		Vector2(0.0, 0.0), Vector2(seg_len / 3.0, 0.0),
		Vector2(seg_len / 3.0, 1.0), Vector2(0.0, 1.0)
	)

	# Grounded colonnade pillars spaced every ~4.0m.
	var col_count: int = clampi(int(round(seg_len / 4.0)) + 1, 2, 10)
	var st_col: SurfaceTool = _get_st(surfaces, "stucco_cream")
	var col_y0: float = minf(base_y - 0.5, plinth_bottom_y + 0.8)
	for c_i: int in col_count:
		var t: float = clampf(float(c_i) / float(maxi(col_count - 1, 1)), 0.04, 0.96)
		var cp: Vector2 = oa.lerp(ob, t) - outward2 * 0.22
		_emit_pillar(st_col, cp, dir, outward2, col_y0, awning_y0, 0.30)


func _emit_windowed_wall_edge(
	surfaces: Dictionary,
	a2: Vector2,
	b2: Vector2,
	y0: float,
	y1: float,
	wall_mat: String,
	glass_mat: String,
	trim_mat: String,
	bay_pitch: float,
	win_w: float,
	win_h: float,
	recess: float
) -> void:
	var seg_len: float = a2.distance_to(b2)
	var wall_h: float = y1 - y0
	if seg_len < 0.20:
		return
	var st_wall: SurfaceTool = _get_st(surfaces, wall_mat)
	if seg_len < win_w + 1.1 or wall_h < win_h + 0.7:
		_emit_wall_segment(st_wall, a2, b2, y0, y1, 4.0, 3.0)
		return

	var dir: Vector2 = (b2 - a2) / seg_len
	var outward2: Vector2 = Vector2(dir.y, -dir.x)
	var win_y0: float = y0 + (wall_h - win_h) * 0.44
	var win_y1: float = win_y0 + win_h

	# Full-width wall bands below and above the window row.
	_emit_wall_segment(st_wall, a2, b2, y0, win_y0, 4.0, 3.0)
	_emit_wall_segment(st_wall, a2, b2, win_y1, y1, 4.0, 3.0)

	var win_count: int = clampi(int(floor((seg_len - 0.8) / bay_pitch)), 1, 8)
	var slot_len: float = seg_len / float(win_count)
	var st_glass: SurfaceTool = _get_st(surfaces, glass_mat)
	var st_trim: SurfaceTool = _get_st(surfaces, trim_mat)

	var cursor: float = 0.0
	for w_i: int in win_count:
		var slot_start: float = float(w_i) * slot_len
		var w_start: float = slot_start + (slot_len - win_w) * 0.5
		var w_end: float = w_start + win_w

		# Left wall pier
		if w_start > cursor + 0.05:
			_emit_wall_segment(st_wall, a2 + dir * cursor, a2 + dir * w_start, win_y0, win_y1, 4.0, 3.0)

		var wa: Vector2 = a2 + dir * w_start
		var wb: Vector2 = a2 + dir * w_end
		var rwa: Vector2 = wa - outward2 * recess
		var rwb: Vector2 = wb - outward2 * recess

		# Recessed dark window glass + side reveals.
		_emit_wall_segment(st_glass, rwa, rwb, win_y0, win_y1, 1.5, 1.5)
		_emit_wall_segment(st_trim, wa, rwa, win_y0, win_y1, 1.0, 1.5)
		_emit_wall_segment(st_trim, rwb, wb, win_y0, win_y1, 1.0, 1.5)

		# Projecting window sill & overhead lintel bar.
		_emit_trim_bar(st_trim, wa - dir * 0.10, wb + dir * 0.10, outward2, win_y0 - 0.12, win_y0, 0.14)
		_emit_trim_bar(st_trim, wa - dir * 0.12, wb + dir * 0.12, outward2, win_y1, win_y1 + 0.14, 0.12)
		cursor = w_end

	if seg_len > cursor + 0.05:
		_emit_wall_segment(st_wall, a2 + dir * cursor, b2, win_y0, win_y1, 4.0, 3.0)


func _emit_villa_veranda(
	surfaces: Dictionary,
	a2: Vector2,
	b2: Vector2,
	base_y: float,
	plinth_bottom_y: float,
	roof_y: float,
	roof_mat: String
) -> void:
	var seg_len: float = a2.distance_to(b2)
	var dir: Vector2 = (b2 - a2) / seg_len
	var outward2: Vector2 = Vector2(dir.y, -dir.x)
	var v_span: float = minf(seg_len * 0.65, 9.0)
	var pad: float = (seg_len - v_span) * 0.5
	var va: Vector2 = a2 + dir * pad
	var vb: Vector2 = b2 - dir * pad
	var depth: float = 2.1
	var oa: Vector2 = va + outward2 * depth
	var ob: Vector2 = vb + outward2 * depth

	# Raised veranda deck grounded down to plinth_bottom_y.
	var deck_y: float = base_y + PLINTH_ABOVE_BASE_M
	var st_plinth: SurfaceTool = _get_st(surfaces, "plinth_concrete")
	_emit_wall_segment(st_plinth, oa, ob, plinth_bottom_y, deck_y, 3.5, 2.5)
	_emit_wall_segment(st_plinth, va, oa, plinth_bottom_y, deck_y, 3.5, 2.5)
	_emit_wall_segment(st_plinth, ob, vb, plinth_bottom_y, deck_y, 3.5, 2.5)
	_quad_uv(st_plinth,
		Vector3(oa.x, deck_y, oa.y),
		Vector3(ob.x, deck_y, ob.y),
		Vector3(vb.x, deck_y, vb.y),
		Vector3(va.x, deck_y, va.y),
		Vector3.UP,
		Vector2(0.0, 0.0), Vector2(v_span / 3.0, 0.0),
		Vector2(v_span / 3.0, depth / 3.0), Vector2(0.0, depth / 3.0)
	)

	# Veranda sloped roof canopy.
	var front_y: float = roof_y - 0.55
	var st_roof: SurfaceTool = _get_st(surfaces, roof_mat)
	var slope_n: Vector3 = (Vector3(va.x, roof_y, va.y) - Vector3(oa.x, front_y, oa.y)).cross(Vector3(ob.x - oa.x, 0.0, ob.y - oa.y)).normalized()
	if slope_n.y < 0.0:
		slope_n = -slope_n
	_quad_uv(st_roof,
		Vector3(oa.x, front_y, oa.y),
		Vector3(ob.x, front_y, ob.y),
		Vector3(vb.x, roof_y, vb.y),
		Vector3(va.x, roof_y, va.y),
		slope_n,
		Vector2(0.0, 0.0), Vector2(v_span / 2.5, 0.0),
		Vector2(v_span / 2.5, depth / 2.5), Vector2(0.0, depth / 2.5)
	)

	# Veranda columns.
	var cols: int = clampi(int(round(v_span / 2.8)) + 1, 2, 5)
	var st_trim: SurfaceTool = _get_st(surfaces, "trim_cream")
	for c_i: int in cols:
		var t: float = clampf(float(c_i) / float(maxi(cols - 1, 1)), 0.04, 0.96)
		var cp: Vector2 = oa.lerp(ob, t) - outward2 * 0.20
		_emit_pillar(st_trim, cp, dir, outward2, deck_y, front_y, 0.24)


func _emit_front_door_and_stoop_edge(
	surfaces: Dictionary,
	a2: Vector2,
	b2: Vector2,
	base_y: float,
	plinth_bottom_y: float,
	wall_y0: float,
	eaves_y: float,
	wall_mat: String
) -> void:
	var seg_len: float = a2.distance_to(b2)
	var dir: Vector2 = (b2 - a2) / seg_len
	var outward2: Vector2 = Vector2(dir.y, -dir.x)
	var door_w: float = 1.05
	var door_h: float = minf(2.15, (eaves_y - wall_y0) - 0.35)
	var mid: float = seg_len * 0.5
	var d_start: float = mid - door_w * 0.5
	var d_end: float = mid + door_w * 0.5

	var da: Vector2 = a2 + dir * d_start
	var db: Vector2 = a2 + dir * d_end
	var rda: Vector2 = da - outward2 * 0.16
	var rdb: Vector2 = db - outward2 * 0.16

	# Left & right wall segments (with windows if wide enough).
	_emit_windowed_wall_edge(surfaces, a2, da, wall_y0, eaves_y, wall_mat, "glass_window", "trim_cream", 3.2, 1.1, 1.0, 0.12)
	_emit_windowed_wall_edge(surfaces, db, b2, wall_y0, eaves_y, wall_mat, "glass_window", "trim_cream", 3.2, 1.1, 1.0, 0.12)

	# Wall header above door + recessed wooden door + frame reveals.
	var door_top_y: float = wall_y0 + door_h
	_emit_wall_segment(_get_st(surfaces, wall_mat), da, db, door_top_y, eaves_y, 4.0, 3.0)
	_emit_wall_segment(_get_st(surfaces, "door_wood"), rda, rdb, wall_y0, door_top_y, 1.1, 2.2)
	var st_trim: SurfaceTool = _get_st(surfaces, "trim_cream")
	_emit_wall_segment(st_trim, da, rda, wall_y0, door_top_y, 1.0, 2.2)
	_emit_wall_segment(st_trim, rdb, db, wall_y0, door_top_y, 1.0, 2.2)
	_emit_trim_bar(st_trim, da - dir * 0.12, db + dir * 0.12, outward2, door_top_y, door_top_y + 0.14, 0.12)

	# Raised concrete front stoop grounded down to plinth_bottom_y.
	var stoop_half: float = minf(1.25, seg_len * 0.32)
	var sa: Vector2 = a2 + dir * (mid - stoop_half)
	var sb: Vector2 = a2 + dir * (mid + stoop_half)
	var soa: Vector2 = sa + outward2 * 1.25
	var sob: Vector2 = sb + outward2 * 1.25
	var st_stoop: SurfaceTool = _get_st(surfaces, "plinth_concrete")
	_emit_wall_segment(st_stoop, soa, sob, plinth_bottom_y, wall_y0, 3.0, 2.0)
	_emit_wall_segment(st_stoop, sa, soa, plinth_bottom_y, wall_y0, 3.0, 2.0)
	_emit_wall_segment(st_stoop, sob, sb, plinth_bottom_y, wall_y0, 3.0, 2.0)
	_quad_uv(st_stoop,
		Vector3(soa.x, wall_y0, soa.y),
		Vector3(sob.x, wall_y0, sob.y),
		Vector3(sb.x, wall_y0, sb.y),
		Vector3(sa.x, wall_y0, sa.y),
		Vector3.UP,
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
	)


func _emit_roller_shutter_frontage(
	surfaces: Dictionary,
	a2: Vector2,
	b2: Vector2,
	base_y: float,
	plinth_bottom_y: float,
	dado_y: float,
	upper_y: float,
	dado_mat: String,
	siding_mat: String
) -> void:
	var seg_len: float = a2.distance_to(b2)
	var dir: Vector2 = (b2 - a2) / seg_len
	var outward2: Vector2 = Vector2(dir.y, -dir.x)
	var wall_y0: float = base_y + PLINTH_ABOVE_BASE_M
	var shutter_w: float = 3.6
	var shutter_h: float = minf(3.8, (upper_y - wall_y0) - 0.5)
	var shutter_y1: float = wall_y0 + shutter_h

	var bays: int = clampi(int(floor((seg_len - 2.0) / 6.8)), 1, 4)
	var slot_len: float = seg_len / float(bays)
	var st_dado: SurfaceTool = _get_st(surfaces, dado_mat)
	var st_side: SurfaceTool = _get_st(surfaces, siding_mat)
	var st_shut: SurfaceTool = _get_st(surfaces, "roller_shutter")
	var st_dark: SurfaceTool = _get_st(surfaces, "mullion_dark")
	var st_dock: SurfaceTool = _get_st(surfaces, "plinth_concrete")

	var cursor: float = 0.0
	for b_i: int in bays:
		var slot_start: float = float(b_i) * slot_len
		var s_start: float = slot_start + (slot_len - shutter_w) * 0.5
		var s_end: float = s_start + shutter_w

		if s_start > cursor + 0.05:
			var pa: Vector2 = a2 + dir * cursor
			var pb: Vector2 = a2 + dir * s_start
			_emit_wall_segment(st_dado, pa, pb, wall_y0, dado_y, 4.0, 2.5)
			_emit_wall_segment(st_side, pa, pb, dado_y, upper_y, 3.0, 3.0)

		var sa: Vector2 = a2 + dir * s_start
		var sb: Vector2 = a2 + dir * s_end
		var rsa: Vector2 = sa - outward2 * 0.24
		var rsb: Vector2 = sb - outward2 * 0.24

		# Recessed corrugated roller-shutter bay + steel header lintel.
		_emit_wall_segment(st_shut, rsa, rsb, wall_y0, shutter_y1, 2.0, 2.0)
		_emit_wall_segment(st_dark, sa, rsa, wall_y0, shutter_y1, 1.0, 2.0)
		_emit_wall_segment(st_dark, rsb, sb, wall_y0, shutter_y1, 1.0, 2.0)
		_emit_trim_bar(st_dark, sa - dir * 0.16, sb + dir * 0.16, outward2, shutter_y1, shutter_y1 + 0.24, 0.18)
		if upper_y > shutter_y1 + 0.24:
			_emit_wall_segment(st_side, sa, sb, shutter_y1 + 0.24, upper_y, 3.0, 3.0)

		# Grounded concrete loading dock apron in front of roller shutter.
		var da: Vector2 = sa - dir * 0.35
		var db: Vector2 = sb + dir * 0.35
		var doa: Vector2 = da + outward2 * 1.65
		var dob: Vector2 = db + outward2 * 1.65
		_emit_wall_segment(st_dock, doa, dob, plinth_bottom_y, wall_y0, 3.0, 2.0)
		_emit_wall_segment(st_dock, da, doa, plinth_bottom_y, wall_y0, 3.0, 2.0)
		_emit_wall_segment(st_dock, dob, db, plinth_bottom_y, wall_y0, 3.0, 2.0)
		_quad_uv(st_dock,
			Vector3(doa.x, wall_y0, doa.y), Vector3(dob.x, wall_y0, dob.y),
			Vector3(db.x, wall_y0, db.y), Vector3(da.x, wall_y0, da.y),
			Vector3.UP, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
		)
		cursor = s_end

	if seg_len > cursor + 0.05:
		var ea: Vector2 = a2 + dir * cursor
		_emit_wall_segment(st_dado, ea, b2, wall_y0, dado_y, 4.0, 2.5)
		_emit_wall_segment(st_side, ea, b2, dado_y, upper_y, 3.0, 3.0)


func _emit_perimeter_durawall(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	gate_edge_idx: int,
	fallback_y: float,
	chunk_origin: Vector3,
	terrain_grounder: Variant
) -> void:
	# Compute a clean convex hull / OBB perimeter offset 3.2m around the villa.
	var obb: Dictionary = _compute_obb(pts)
	var u: Vector2 = obb["u"] as Vector2
	var v: Vector2 = obb["v"] as Vector2
	var c: Vector2 = obb["center"] as Vector2
	var hu: float = float(obb["half_u"]) + 3.2
	var hv: float = float(obb["half_v"]) + 3.2

	var corners: PackedVector2Array = PackedVector2Array([
		c - u * hu - v * hv,
		c + u * hu - v * hv,
		c + u * hu + v * hv,
		c - u * hu + v * hv,
	])
	if _signed_area_xz(corners) < 0.0:
		corners.reverse()

	var st_wall: SurfaceTool = _get_st(surfaces, "durawall_concrete")
	var wall_h: float = 1.55
	var wall_t: float = 0.22
	var gate_side: int = posmod(gate_edge_idx, 4)

	for i: int in 4:
		var a2: Vector2 = corners[i]
		var b2: Vector2 = corners[(i + 1) % 4]
		var seg_len: float = a2.distance_to(b2)
		if seg_len < 1.5:
			continue
		var dir: Vector2 = (b2 - a2) / seg_len
		var outward2: Vector2 = Vector2(dir.y, -dir.x)

		# Leave a 3.8m driveway gate gap on the front side.
		var sub_segs: Array[Vector2] = []
		if i == gate_side and seg_len >= 6.5:
			var g0: float = seg_len * 0.5 - 1.9
			var g1: float = seg_len * 0.5 + 1.9
			sub_segs.append(Vector2(0.0, g0))
			sub_segs.append(Vector2(g1, seg_len))
		else:
			sub_segs.append(Vector2(0.0, seg_len))

		for span: Vector2 in sub_segs:
			var span_len: float = span.y - span.x
			var panels: int = maxi(1, int(ceil(span_len / 4.2)))
			for p_i: int in panels:
				var t0: float = span.x + span_len * (float(p_i) / float(panels))
				var t1: float = span.x + span_len * (float(p_i + 1) / float(panels))
				var pa: Vector2 = a2 + dir * t0
				var pb: Vector2 = a2 + dir * t1
				var mid: Vector2 = (pa + pb) * 0.5
				var gy: float = _sample_ground_y(mid.x + chunk_origin.x, mid.y + chunk_origin.z, terrain_grounder, fallback_y)
				_emit_box_wall_panel(st_wall, pa, pb, outward2, gy - 1.2, gy + wall_h, wall_t)
				# Vertical precast concrete pier post at panel start.
				_emit_pillar(st_wall, pa, dir, outward2, gy - 1.2, gy + wall_h + 0.14, wall_t + 0.12)


# =============================================================================
# ROOF EMITTERS (PARAPET + HVAC, HIPPED, GABLED, CURVED BARREL-VAULT)
# =============================================================================

func _emit_parapet_and_roof(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	top_y: float,
	parapet_h: float,
	parapet_t: float,
	parapet_mat: String,
	roof_mat: String
) -> void:
	var st_par: SurfaceTool = _get_st(surfaces, parapet_mat)
	var st_roof: SurfaceTool = _get_st(surfaces, roof_mat)
	var inner: PackedVector2Array = _offset_ring_miter(pts, -parapet_t)
	if not _is_valid_inner_ring(pts, inner):
		_emit_flat_cap(st_roof, pts, top_y, 4.0)
		return

	var deck_y: float = top_y - 0.22
	var par_top_y: float = top_y + parapet_h
	var n: int = pts.size()
	for i: int in n:
		var j: int = (i + 1) % n
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[j]
		var q0: Vector2 = inner[i]
		var q1: Vector2 = inner[j]
		_emit_wall_segment(st_par, p0, p1, top_y, par_top_y, 4.0, 2.0)
		_emit_wall_segment(st_par, q1, q0, deck_y, par_top_y, 4.0, 2.0)
		_quad_uv(st_par,
			Vector3(p0.x, par_top_y, p0.y),
			Vector3(p1.x, par_top_y, p1.y),
			Vector3(q1.x, par_top_y, q1.y),
			Vector3(q0.x, par_top_y, q0.y),
			Vector3.UP,
			Vector2(p0.x * 0.25, p0.y * 0.25), Vector2(p1.x * 0.25, p1.y * 0.25),
			Vector2(q1.x * 0.25, q1.y * 0.25), Vector2(q0.x * 0.25, q0.y * 0.25)
		)
	_emit_flat_cap(st_roof, inner, deck_y, 4.0)


func _emit_rooftop_hvac_penthouse(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	deck_y: float,
	building_h: float,
	b_seed: int
) -> void:
	var obb: Dictionary = _compute_obb(pts)
	var c: Vector2 = obb["center"] as Vector2
	var u: Vector2 = obb["u"] as Vector2
	var v: Vector2 = obb["v"] as Vector2
	var hu: float = float(obb["half_u"])
	var hv: float = float(obb["half_v"])
	if hu < 3.5 or hv < 3.5:
		return
	if not Geometry2D.is_point_in_polygon(c, pts):
		return

	# Mechanical elevator penthouse.
	var ph_u: float = clampf(hu * 0.34, 1.8, 5.2)
	var ph_v: float = clampf(hv * 0.34, 1.8, 4.6)
	var ph_h: float = clampf(building_h * 0.11, 2.4, 3.8)
	var ph_box: PackedVector2Array = _rect_pts(c, u, v, ph_u, ph_v)
	var all_inside: bool = true
	for vp: Vector2 in ph_box:
		if not Geometry2D.is_point_in_polygon(vp, pts):
			all_inside = false
			break
	if all_inside:
		var st_ph: SurfaceTool = _get_st(surfaces, "cbd_concrete")
		var st_roof: SurfaceTool = _get_st(surfaces, "roof_flat_gravel")
		for i: int in 4:
			_emit_wall_segment(st_ph, ph_box[i], ph_box[(i + 1) % 4], deck_y, deck_y + ph_h, 3.5, 2.5)
		_emit_flat_cap(st_roof, ph_box, deck_y + ph_h, 3.5)

	# 1-2 HVAC chiller units beside the penthouse.
	var chiller_c: Vector2 = c + u * (ph_u + 1.5)
	if Geometry2D.is_point_in_polygon(chiller_c, pts):
		var ch_box: PackedVector2Array = _rect_pts(chiller_c, u, v, 1.15, 0.95)
		var st_hvac: SurfaceTool = _get_st(surfaces, "hvac_metal")
		var ch_h: float = 1.45 + _hash_float(b_seed, 37) * 0.55
		for i: int in 4:
			_emit_wall_segment(st_hvac, ch_box[i], ch_box[(i + 1) % 4], deck_y, deck_y + ch_h, 1.8, 1.5)
		_emit_flat_cap(st_hvac, ch_box, deck_y + ch_h, 1.8)


func _emit_hipped_roof(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	eaves_y: float,
	overhang: float,
	roof_mat: String,
	fascia_mat: String
) -> void:
	var eaves_pts: PackedVector2Array = _offset_ring_miter(pts, overhang)
	var st_roof: SurfaceTool = _get_st(surfaces, roof_mat)
	var st_fascia: SurfaceTool = _get_st(surfaces, fascia_mat)

	# Eaves fascia + soffit band.
	_emit_projecting_band(st_fascia, pts, eaves_y - 0.16, eaves_y + 0.06, overhang, true, 3.0, 0.5)

	var obb: Dictionary = _compute_obb(eaves_pts)
	var c: Vector2 = obb["center"] as Vector2
	var u: Vector2 = obb["u"] as Vector2
	var hu: float = float(obb["half_u"])
	var hv: float = float(obb["half_v"])
	var span_min: float = minf(hu, hv)
	var ridge_h: float = clampf(span_min * 0.42, 1.15, 3.4)
	var ridge_y: float = eaves_y + ridge_h

	# Project each eaves vertex onto a clamped central ridge line along major axis u.
	var ridge_half: float = maxf(hu - hv * 0.85, 0.0)
	var r_a: Vector2 = c - u * ridge_half
	var r_b: Vector2 = c + u * ridge_half
	var n: int = eaves_pts.size()

	for i: int in n:
		var p0: Vector2 = eaves_pts[i]
		var p1: Vector2 = eaves_pts[(i + 1) % n]
		if p0.distance_to(p1) < 0.08:
			continue
		var q0: Vector2 = _closest_point_on_segment(p0, r_a, r_b)
		var q1: Vector2 = _closest_point_on_segment(p1, r_a, r_b)
		var v0: Vector3 = Vector3(p0.x, eaves_y + 0.06, p0.y)
		var v1: Vector3 = Vector3(p1.x, eaves_y + 0.06, p1.y)
		var v2: Vector3 = Vector3(q1.x, ridge_y, q1.y)
		var v3: Vector3 = Vector3(q0.x, ridge_y, q0.y)

		if q0.distance_to(q1) < 0.05:
			_tri_up(st_roof, v0, v1, v3, 2.6)
		else:
			_tri_up(st_roof, v0, v1, v2, 2.6)
			_tri_up(st_roof, v0, v2, v3, 2.6)


func _emit_gabled_or_pitched_roof(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	eaves_y: float,
	overhang: float,
	roof_mat: String,
	gable_wall_mat: String,
	fascia_mat: String,
	pitch_ratio: float
) -> void:
	var obb: Dictionary = _compute_obb(pts)
	var area: float = _signed_area_xz(pts)
	var obb_area: float = maxf(4.0 * float(obb["half_u"]) * float(obb["half_v"]), 1.0)

	# Use crisp gabled corrugated roof when footprint is rectangular-ish.
	if area / obb_area >= 0.72:
		var c: Vector2 = obb["center"] as Vector2
		var u: Vector2 = obb["u"] as Vector2
		var v: Vector2 = obb["v"] as Vector2
		var hu: float = float(obb["half_u"])
		var hv: float = float(obb["half_v"])
		var ridge_h: float = clampf(hv * pitch_ratio * 2.0, 0.85, 2.4)
		var ridge_y: float = eaves_y + ridge_h

		var st_roof: SurfaceTool = _get_st(surfaces, roof_mat)
		var st_gable: SurfaceTool = _get_st(surfaces, gable_wall_mat)

		# Overhanging eaves corners
		var hu_o: float = hu + overhang
		var hv_o: float = hv + overhang
		var e_fl: Vector3 = _v3(c - u * hu_o - v * hv_o, eaves_y)
		var e_fr: Vector3 = _v3(c + u * hu_o - v * hv_o, eaves_y)
		var e_br: Vector3 = _v3(c + u * hu_o + v * hv_o, eaves_y)
		var e_bl: Vector3 = _v3(c - u * hu_o + v * hv_o, eaves_y)
		var r_l: Vector3 = _v3(c - u * hu_o, ridge_y)
		var r_r: Vector3 = _v3(c + u * hu_o, ridge_y)

		# Two sloped corrugated roof planes (front slope + back slope)
		_quad_slope(st_roof, e_fl, e_fr, r_r, r_l, 2.2)
		_quad_slope(st_roof, e_br, e_bl, r_l, r_r, 2.2)

		# Two solid triangular gable end walls at -u and +u
		var w_fl: Vector3 = _v3(c - u * hu - v * hv, eaves_y)
		var w_bl: Vector3 = _v3(c - u * hu + v * hv, eaves_y)
		var w_rl: Vector3 = _v3(c - u * hu, ridge_y)
		_tri_oriented(st_gable, w_bl, w_fl, w_rl, Vector3(-u.x, 0.0, -u.y), 3.0)

		var w_fr: Vector3 = _v3(c + u * hu - v * hv, eaves_y)
		var w_br: Vector3 = _v3(c + u * hu + v * hv, eaves_y)
		var w_rr: Vector3 = _v3(c + u * hu, ridge_y)
		_tri_oriented(st_gable, w_fr, w_br, w_rr, Vector3(u.x, 0.0, u.y), 3.0)
	else:
		# Irregular/L-shaped high-density blocks cleanly use hipped corrugated roof.
		_emit_hipped_roof(surfaces, pts, eaves_y, overhang, roof_mat, fascia_mat)


func _emit_warehouse_roof(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	eaves_y: float,
	curved_barrel: bool
) -> void:
	var obb: Dictionary = _compute_obb(pts)
	var area: float = _signed_area_xz(pts)
	var obb_area: float = maxf(4.0 * float(obb["half_u"]) * float(obb["half_v"]), 1.0)
	if area / obb_area < 0.70:
		_emit_hipped_roof(surfaces, pts, eaves_y, 0.35, "roof_ibr_galv", "mullion_dark")
		return

	var c: Vector2 = obb["center"] as Vector2
	var u: Vector2 = obb["u"] as Vector2
	var v: Vector2 = obb["v"] as Vector2
	var hu: float = float(obb["half_u"])
	var hv: float = float(obb["half_v"])
	var arch_h: float = clampf(hv * 0.28, 1.2, 3.2)
	var overhang: float = 0.40
	var hu_o: float = hu + overhang
	var hv_o: float = hv + overhang

	var st_roof: SurfaceTool = _get_st(surfaces, "roof_ibr_galv")
	var st_end: SurfaceTool = _get_st(surfaces, "steel_ribbed")
	var segs: int = 6 if curved_barrel else 2

	# Build segmented curved barrel-vault (or 2-segment gabled) roof + sealed end walls.
	for s_i: int in segs:
		var t0: float = float(s_i) / float(segs)
		var t1: float = float(s_i + 1) / float(segs)
		var v0_off: float = lerpf(-hv_o, hv_o, t0)
		var v1_off: float = lerpf(-hv_o, hv_o, t1)
		var y0: float = eaves_y + (sin(t0 * PI) if curved_barrel else (1.0 - absf(t0 * 2.0 - 1.0))) * arch_h
		var y1: float = eaves_y + (sin(t1 * PI) if curved_barrel else (1.0 - absf(t1 * 2.0 - 1.0))) * arch_h

		var p00: Vector3 = _v3(c - u * hu_o + v * v0_off, y0)
		var p10: Vector3 = _v3(c + u * hu_o + v * v0_off, y0)
		var p11: Vector3 = _v3(c + u * hu_o + v * v1_off, y1)
		var p01: Vector3 = _v3(c - u * hu_o + v * v1_off, y1)
		_quad_slope(st_roof, p00, p10, p11, p01, 2.5)

		# Seal arch/gable ends at -u and +u.
		var wv0: float = clampf(v0_off, -hv, hv)
		var wv1: float = clampf(v1_off, -hv, hv)
		var wy0: float = eaves_y + (sin(t0 * PI) if curved_barrel else (1.0 - absf(t0 * 2.0 - 1.0))) * arch_h
		var wy1: float = eaves_y + (sin(t1 * PI) if curved_barrel else (1.0 - absf(t1 * 2.0 - 1.0))) * arch_h
		if absf(wv1 - wv0) > 0.05:
			var l_b0: Vector3 = _v3(c - u * hu + v * wv0, eaves_y)
			var l_b1: Vector3 = _v3(c - u * hu + v * wv1, eaves_y)
			var l_t1: Vector3 = _v3(c - u * hu + v * wv1, wy1)
			var l_t0: Vector3 = _v3(c - u * hu + v * wv0, wy0)
			_quad_oriented(st_end, l_b0, l_b1, l_t1, l_t0, Vector3(-u.x, 0.0, -u.y), 3.0)

			var r_b0: Vector3 = _v3(c + u * hu + v * wv0, eaves_y)
			var r_b1: Vector3 = _v3(c + u * hu + v * wv1, eaves_y)
			var r_t1: Vector3 = _v3(c + u * hu + v * wv1, wy1)
			var r_t0: Vector3 = _v3(c + u * hu + v * wv0, wy0)
			_quad_oriented(st_end, r_b1, r_b0, r_t0, r_t1, Vector3(u.x, 0.0, u.y), 3.0)

	# Elevated ridge clerestory vent monitor on medium/large warehouses.
	if hu >= 6.0 and hv >= 4.5:
		var mon_u: float = hu * 0.62
		var mon_v: float = minf(hv * 0.16, 1.35)
		var mon_y0: float = eaves_y + arch_h - 0.15
		var mon_y1: float = mon_y0 + 0.85
		var mon_pts: PackedVector2Array = _rect_pts(c, u, v, mon_u, mon_v)
		var st_vent: SurfaceTool = _get_st(surfaces, "clerestory_vent")
		for i: int in 4:
			_emit_wall_segment(st_vent, mon_pts[i], mon_pts[(i + 1) % 4], mon_y0, mon_y1, 2.0, 1.0)
		_emit_flat_cap(st_roof, mon_pts, mon_y1, 2.5)


# =============================================================================
# LOW-LEVEL GEOMETRY PRIMITIVES (GUARANTEED OUTWARD WINDING + METRIC UVs)
# =============================================================================

func _emit_wall_segment(
	st: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	y0: float,
	y1: float,
	tile_w: float,
	tile_h: float
) -> void:
	var seg_len: float = a2.distance_to(b2)
	if seg_len < 0.03 or y1 <= y0 + 0.01:
		return
	var outward: Vector3 = Vector3(b2.y - a2.y, 0.0, -(b2.x - a2.x)).normalized()
	var u1: float = seg_len / maxf(tile_w, 0.25)
	var v0: float = -y0 / maxf(tile_h, 0.25)
	var v1: float = -y1 / maxf(tile_h, 0.25)
	_quad_uv(st,
		Vector3(a2.x, y0, a2.y),
		Vector3(b2.x, y0, b2.y),
		Vector3(b2.x, y1, b2.y),
		Vector3(a2.x, y1, a2.y),
		outward,
		Vector2(0.0, v0), Vector2(u1, v0),
		Vector2(u1, v1), Vector2(0.0, v1)
	)


func _emit_projecting_band(
	st: SurfaceTool,
	pts: PackedVector2Array,
	y0: float,
	y1: float,
	overhang: float,
	include_soffit: bool,
	tile_w: float,
	tile_h: float
) -> void:
	var outer: PackedVector2Array = _offset_ring_miter(pts, overhang)
	var n: int = pts.size()
	for i: int in n:
		var j: int = (i + 1) % n
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[j]
		var o0: Vector2 = outer[i]
		var o1: Vector2 = outer[j]
		if o0.distance_to(o1) < 0.04:
			continue
		_emit_wall_segment(st, o0, o1, y0, y1, tile_w, tile_h)
		_quad_uv(st,
			Vector3(o0.x, y1, o0.y), Vector3(o1.x, y1, o1.y),
			Vector3(p1.x, y1, p1.y), Vector3(p0.x, y1, p0.y),
			Vector3.UP,
			Vector2(o0.x / tile_w, o0.y / tile_w), Vector2(o1.x / tile_w, o1.y / tile_w),
			Vector2(p1.x / tile_w, p1.y / tile_w), Vector2(p0.x / tile_w, p0.y / tile_w)
		)
		if include_soffit:
			_quad_uv(st,
				Vector3(p1.x, y0, p1.y), Vector3(p0.x, y0, p0.y),
				Vector3(o0.x, y0, o0.y), Vector3(o1.x, y0, o1.y),
				Vector3.DOWN,
				Vector2(p1.x / tile_w, p1.y / tile_w), Vector2(p0.x / tile_w, p0.y / tile_w),
				Vector2(o0.x / tile_w, o0.y / tile_w), Vector2(o1.x / tile_w, o1.y / tile_w)
			)


func _emit_vertical_fin(
	st: SurfaceTool,
	center: Vector2,
	outward2: Vector2,
	dir2: Vector2,
	y0: float,
	y1: float,
	width: float,
	depth: float
) -> void:
	var hw: float = width * 0.5
	var p0: Vector2 = center - dir2 * hw - outward2 * depth
	var p1: Vector2 = center + dir2 * hw - outward2 * depth
	var p2: Vector2 = center + dir2 * hw
	var p3: Vector2 = center - dir2 * hw
	_emit_wall_segment(st, p3, p2, y0, y1, 1.0, 2.0)
	_emit_wall_segment(st, p2, p1, y0, y1, 1.0, 2.0)
	_emit_wall_segment(st, p0, p3, y0, y1, 1.0, 2.0)


func _emit_trim_bar(
	st: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	outward2: Vector2,
	y0: float,
	y1: float,
	depth: float
) -> void:
	var oa: Vector2 = a2 + outward2 * depth
	var ob: Vector2 = b2 + outward2 * depth
	_emit_wall_segment(st, oa, ob, y0, y1, 2.0, 1.0)
	_emit_wall_segment(st, a2, oa, y0, y1, 1.0, 1.0)
	_emit_wall_segment(st, ob, b2, y0, y1, 1.0, 1.0)
	_quad_uv(st,
		Vector3(oa.x, y1, oa.y), Vector3(ob.x, y1, ob.y),
		Vector3(b2.x, y1, b2.y), Vector3(a2.x, y1, a2.y),
		Vector3.UP, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
	)
	_quad_uv(st,
		Vector3(b2.x, y0, b2.y), Vector3(a2.x, y0, a2.y),
		Vector3(oa.x, y0, oa.y), Vector3(ob.x, y0, ob.y),
		Vector3.DOWN, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
	)


func _emit_pillar(
	st: SurfaceTool,
	center: Vector2,
	dir2: Vector2,
	outward2: Vector2,
	y0: float,
	y1: float,
	size: float
) -> void:
	var h: float = size * 0.5
	var pts: PackedVector2Array = _rect_pts(center, dir2, outward2, h, h)
	for i: int in 4:
		_emit_wall_segment(st, pts[i], pts[(i + 1) % 4], y0, y1, 1.5, 2.5)


func _emit_box_wall_panel(
	st: SurfaceTool,
	a2: Vector2,
	b2: Vector2,
	outward2: Vector2,
	y0: float,
	y1: float,
	thickness: float
) -> void:
	var ht: float = thickness * 0.5
	var oa: Vector2 = a2 + outward2 * ht
	var ob: Vector2 = b2 + outward2 * ht
	var ia: Vector2 = a2 - outward2 * ht
	var ib: Vector2 = b2 - outward2 * ht
	_emit_wall_segment(st, oa, ob, y0, y1, 3.0, 2.0)
	_emit_wall_segment(st, ib, ia, y0, y1, 3.0, 2.0)
	_emit_wall_segment(st, ia, oa, y0, y1, 1.0, 2.0)
	_emit_wall_segment(st, ob, ib, y0, y1, 1.0, 2.0)
	_quad_uv(st,
		Vector3(oa.x, y1, oa.y), Vector3(ob.x, y1, ob.y),
		Vector3(ib.x, y1, ib.y), Vector3(ia.x, y1, ia.y),
		Vector3.UP, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
	)


func _emit_flat_cap(st: SurfaceTool, pts: PackedVector2Array, y: float, tile_w: float) -> void:
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	if tris.size() < 3:
		return
	for i: int in range(0, tris.size(), 3):
		var a2: Vector2 = pts[tris[i]]
		var b2: Vector2 = pts[tris[i + 1]]
		var c2: Vector2 = pts[tris[i + 2]]
		_tri_up(st, Vector3(a2.x, y, a2.y), Vector3(b2.x, y, b2.y), Vector3(c2.x, y, c2.y), tile_w)


func _quad_uv(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	n: Vector3,
	uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2
) -> void:
	st.set_meta(&"has_verts", true)
	st.set_normal(n)
	st.set_uv(uv_a); st.add_vertex(a)
	st.set_uv(uv_b); st.add_vertex(b)
	st.set_uv(uv_c); st.add_vertex(c)
	st.set_normal(n)
	st.set_uv(uv_a); st.add_vertex(a)
	st.set_uv(uv_c); st.add_vertex(c)
	st.set_uv(uv_d); st.add_vertex(d)


func _tri_up(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tile_w: float) -> void:
	var cross_n: Vector3 = (b - a).cross(c - a)
	if cross_n.length_squared() < 1e-6:
		return
	var inv_t: float = 1.0 / maxf(tile_w, 0.5)
	var v1: Vector3 = b
	var v2: Vector3 = c
	var n: Vector3 = cross_n.normalized()
	# Godot front face is clockwise when looking against the normal; ensure normal points +Y.
	if n.y < 0.0:
		n = -n
		v1 = c
		v2 = b
	st.set_meta(&"has_verts", true)
	st.set_normal(n)
	st.set_uv(Vector2(a.x * inv_t, a.z * inv_t)); st.add_vertex(a)
	st.set_uv(Vector2(v1.x * inv_t, v1.z * inv_t)); st.add_vertex(v1)
	st.set_uv(Vector2(v2.x * inv_t, v2.z * inv_t)); st.add_vertex(v2)


func _tri_oriented(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, desired_n: Vector3, tile_w: float) -> void:
	var cross_n: Vector3 = (b - a).cross(c - a)
	if cross_n.length_squared() < 1e-6:
		return
	var inv_t: float = 1.0 / maxf(tile_w, 0.5)
	var v1: Vector3 = b
	var v2: Vector3 = c
	var n: Vector3 = desired_n.normalized()
	if cross_n.dot(n) < 0.0:
		v1 = c
		v2 = b
	st.set_meta(&"has_verts", true)
	st.set_normal(n)
	st.set_uv(Vector2(a.x * inv_t, -a.y * inv_t)); st.add_vertex(a)
	st.set_uv(Vector2(v1.x * inv_t, -v1.y * inv_t)); st.add_vertex(v1)
	st.set_uv(Vector2(v2.x * inv_t, -v2.y * inv_t)); st.add_vertex(v2)


func _quad_slope(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tile_w: float) -> void:
	_tri_up(st, a, b, c, tile_w)
	_tri_up(st, a, c, d, tile_w)


func _quad_oriented(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, desired_n: Vector3, tile_w: float) -> void:
	_tri_oriented(st, a, b, c, desired_n, tile_w)
	_tri_oriented(st, a, c, d, desired_n, tile_w)


# =============================================================================
# SHARED CACHED PROCEDURAL PBR MATERIAL LIBRARY (NoiseTexture2D, ZERO GLARE)
# =============================================================================

func get_material(mat_key: String) -> StandardMaterial3D:
	return get_shared_material(mat_key)


static func get_material_cache_size() -> int:
	return _shared_material_cache.size()


static func clear_material_cache() -> void:
	_shared_material_cache.clear()


## Returns a cached StandardMaterial3D backed by procedural NoiseTexture2D
## albedo + normal + roughness maps. All non-glass/non-metal surfaces enforce
## roughness >= 0.68 and metallic <= 0.15 with low specular for zero glare.
static func get_shared_material(mat_key: String) -> StandardMaterial3D:
	if _shared_material_cache.has(mat_key):
		return _shared_material_cache[mat_key] as StandardMaterial3D

	var mat: StandardMaterial3D
	match mat_key:
		# --- Foundation & Concrete ---
		"plinth_concrete":
			mat = _make_pbr_mat(mat_key, Color(0.42, 0.40, 0.37), Color(0.32, 0.30, 0.28), 0.88, 0.0, 101, 0.06, 5.5, true, Vector3(0.35, 0.35, 0.35), FastNoiseLite.TYPE_CELLULAR)
		"durawall_concrete":
			mat = _make_pbr_mat(mat_key, Color(0.60, 0.57, 0.52), Color(0.49, 0.46, 0.42), 0.86, 0.0, 102, 0.05, 4.5, true, Vector3(0.40, 0.40, 0.40), FastNoiseLite.TYPE_SIMPLEX)

		# --- CBD Highrise Granite, Concrete, Spandrels, Canopy, Glass ---
		"cbd_granite":
			mat = _make_pbr_mat(mat_key, Color(0.48, 0.46, 0.44), Color(0.36, 0.34, 0.33), 0.76, 0.06, 201, 0.11, 5.0, true, Vector3(0.32, 0.32, 0.32), FastNoiseLite.TYPE_CELLULAR)
		"cbd_concrete":
			mat = _make_pbr_mat(mat_key, Color(0.67, 0.64, 0.59), Color(0.56, 0.53, 0.48), 0.84, 0.0, 202, 0.05, 4.0, true, Vector3(0.28, 0.28, 0.28), FastNoiseLite.TYPE_SIMPLEX)
		"cbd_spandrel":
			mat = _make_pbr_mat(mat_key, Color(0.75, 0.72, 0.67), Color(0.64, 0.61, 0.56), 0.80, 0.04, 203, 0.04, 3.5, true, Vector3(0.35, 0.35, 0.35), FastNoiseLite.TYPE_SIMPLEX)
		"canopy_metal":
			mat = _make_pbr_mat(mat_key, Color(0.24, 0.27, 0.29), Color(0.18, 0.20, 0.22), 0.62, 0.48, 204, 0.08, 3.0, false, Vector3.ONE, FastNoiseLite.TYPE_PERLIN)
		"mullion_dark":
			mat = _make_pbr_mat(mat_key, Color(0.17, 0.18, 0.20), Color(0.12, 0.13, 0.15), 0.58, 0.52, 205, 0.07, 2.5, false, Vector3.ONE, FastNoiseLite.TYPE_PERLIN)
		"hvac_metal":
			mat = _make_pbr_mat(mat_key, Color(0.50, 0.52, 0.53), Color(0.39, 0.41, 0.42), 0.64, 0.45, 206, 0.12, 5.5, false, Vector3.ONE, FastNoiseLite.TYPE_CELLULAR)

		# --- Architectural Glass (tinted, low-glare) ---
		"glass_curtain":
			mat = _make_glass_mat(mat_key, Color(0.10, 0.17, 0.21), Color(0.07, 0.12, 0.16), 0.22, 0.42, 301)
		"glass_shopfront":
			mat = _make_glass_mat(mat_key, Color(0.08, 0.11, 0.13), Color(0.05, 0.08, 0.10), 0.20, 0.38, 302)
		"glass_window":
			mat = _make_glass_mat(mat_key, Color(0.09, 0.13, 0.16), Color(0.06, 0.09, 0.12), 0.24, 0.35, 303)

		# --- Harare Stucco, Plaster & Warm Brick ---
		"stucco_cream":
			mat = _make_pbr_mat(mat_key, Color(0.84, 0.80, 0.71), Color(0.75, 0.70, 0.61), 0.85, 0.0, 401, 0.055, 3.8, true, Vector3(0.32, 0.32, 0.32), FastNoiseLite.TYPE_SIMPLEX)
		"stucco_ochre":
			mat = _make_pbr_mat(mat_key, Color(0.78, 0.64, 0.44), Color(0.68, 0.54, 0.35), 0.84, 0.0, 402, 0.055, 4.0, true, Vector3(0.32, 0.32, 0.32), FastNoiseLite.TYPE_SIMPLEX)
		"stucco_sandstone":
			mat = _make_pbr_mat(mat_key, Color(0.76, 0.69, 0.57), Color(0.66, 0.59, 0.48), 0.86, 0.0, 403, 0.06, 4.2, true, Vector3(0.32, 0.32, 0.32), FastNoiseLite.TYPE_SIMPLEX)
		"stucco_terracotta":
			mat = _make_pbr_mat(mat_key, Color(0.68, 0.41, 0.30), Color(0.57, 0.33, 0.23), 0.86, 0.0, 404, 0.06, 4.2, true, Vector3(0.34, 0.34, 0.34), FastNoiseLite.TYPE_SIMPLEX)
		"stucco_pastel_blue":
			mat = _make_pbr_mat(mat_key, Color(0.57, 0.67, 0.72), Color(0.48, 0.58, 0.63), 0.84, 0.0, 405, 0.055, 3.8, true, Vector3(0.34, 0.34, 0.34), FastNoiseLite.TYPE_SIMPLEX)
		"stucco_pastel_mint":
			mat = _make_pbr_mat(mat_key, Color(0.58, 0.69, 0.59), Color(0.49, 0.60, 0.50), 0.85, 0.0, 406, 0.055, 3.8, true, Vector3(0.34, 0.34, 0.34), FastNoiseLite.TYPE_SIMPLEX)
		"stucco_pastel_coral":
			mat = _make_pbr_mat(mat_key, Color(0.76, 0.56, 0.47), Color(0.66, 0.47, 0.39), 0.85, 0.0, 407, 0.055, 3.8, true, Vector3(0.34, 0.34, 0.34), FastNoiseLite.TYPE_SIMPLEX)
		"brick_warm":
			mat = _make_pbr_mat(mat_key, Color(0.58, 0.32, 0.22), Color(0.44, 0.23, 0.16), 0.88, 0.0, 408, 0.14, 6.5, true, Vector3(0.45, 0.45, 0.45), FastNoiseLite.TYPE_CELLULAR)
		"trim_cream":
			mat = _make_pbr_mat(mat_key, Color(0.86, 0.83, 0.77), Color(0.78, 0.75, 0.69), 0.80, 0.0, 409, 0.04, 2.5, true, Vector3(0.40, 0.40, 0.40), FastNoiseLite.TYPE_SIMPLEX)
		"door_wood":
			mat = _make_pbr_mat(mat_key, Color(0.38, 0.24, 0.15), Color(0.28, 0.17, 0.10), 0.78, 0.0, 410, 0.09, 4.5, false, Vector3.ONE, FastNoiseLite.TYPE_PERLIN)

		# --- Commercial Arcade Signage Fascias (matte painted, zero glare) ---
		"sign_fascia_green":
			mat = _make_pbr_mat(mat_key, Color(0.14, 0.36, 0.22), Color(0.11, 0.29, 0.18), 0.72, 0.05, 501, 0.04, 2.0, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)
		"sign_fascia_ochre":
			mat = _make_pbr_mat(mat_key, Color(0.74, 0.50, 0.15), Color(0.64, 0.42, 0.12), 0.72, 0.05, 502, 0.04, 2.0, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)
		"sign_fascia_burgundy":
			mat = _make_pbr_mat(mat_key, Color(0.46, 0.15, 0.16), Color(0.38, 0.11, 0.12), 0.72, 0.05, 503, 0.04, 2.0, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)
		"sign_fascia_navy":
			mat = _make_pbr_mat(mat_key, Color(0.15, 0.23, 0.36), Color(0.11, 0.18, 0.29), 0.72, 0.05, 504, 0.04, 2.0, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)

		# --- Roofs (Terracotta, Slate, Corrugated IBR, Asbestos, Flat Gravel) ---
		"roof_terracotta":
			mat = _make_pbr_mat(mat_key, Color(0.58, 0.27, 0.17), Color(0.45, 0.20, 0.12), 0.84, 0.0, 601, 0.14, 6.5, true, Vector3(0.55, 0.55, 0.55), FastNoiseLite.TYPE_CELLULAR)
		"roof_slate":
			mat = _make_pbr_mat(mat_key, Color(0.25, 0.27, 0.29), Color(0.19, 0.21, 0.23), 0.82, 0.05, 602, 0.13, 6.0, true, Vector3(0.50, 0.50, 0.50), FastNoiseLite.TYPE_CELLULAR)
		"roof_ibr_galv":
			mat = _make_pbr_mat(mat_key, Color(0.52, 0.54, 0.55), Color(0.40, 0.42, 0.44), 0.64, 0.50, 603, 0.16, 7.0, false, Vector3(1.0, 3.0, 1.0), FastNoiseLite.TYPE_PERLIN)
		"roof_ibr_red":
			mat = _make_pbr_mat(mat_key, Color(0.48, 0.20, 0.16), Color(0.38, 0.15, 0.12), 0.74, 0.12, 604, 0.15, 6.5, false, Vector3(1.0, 3.0, 1.0), FastNoiseLite.TYPE_PERLIN)
		"roof_asbestos":
			mat = _make_pbr_mat(mat_key, Color(0.52, 0.51, 0.47), Color(0.41, 0.40, 0.37), 0.90, 0.0, 605, 0.12, 6.0, true, Vector3(0.45, 0.45, 0.45), FastNoiseLite.TYPE_SIMPLEX)
		"roof_flat_gravel":
			mat = _make_pbr_mat(mat_key, Color(0.40, 0.39, 0.36), Color(0.30, 0.29, 0.27), 0.92, 0.0, 606, 0.16, 6.0, true, Vector3(0.40, 0.40, 0.40), FastNoiseLite.TYPE_CELLULAR)

		# --- Industrial Warehouse Siding, Shutters & Clerestory ---
		"steel_ribbed":
			mat = _make_pbr_mat(mat_key, Color(0.56, 0.58, 0.59), Color(0.44, 0.46, 0.48), 0.62, 0.48, 701, 0.16, 7.2, false, Vector3(2.8, 0.8, 1.0), FastNoiseLite.TYPE_PERLIN)
		"roller_shutter":
			mat = _make_pbr_mat(mat_key, Color(0.44, 0.45, 0.47), Color(0.32, 0.34, 0.36), 0.60, 0.54, 702, 0.18, 7.5, false, Vector3(0.6, 3.6, 1.0), FastNoiseLite.TYPE_PERLIN)
		"clerestory_vent":
			mat = _make_pbr_mat(mat_key, Color(0.62, 0.67, 0.68), Color(0.46, 0.51, 0.53), 0.70, 0.12, 703, 0.14, 5.5, false, Vector3(1.0, 2.5, 1.0), FastNoiseLite.TYPE_PERLIN)

		_:
			mat = _make_pbr_mat(mat_key, Color(0.76, 0.71, 0.63), Color(0.66, 0.61, 0.53), 0.84, 0.0, 999, 0.06, 4.0, true, Vector3(0.35, 0.35, 0.35), FastNoiseLite.TYPE_SIMPLEX)

	_shared_material_cache[mat_key] = mat
	return mat


static func _make_pbr_mat(
	mat_name: String,
	color_hi: Color,
	color_lo: Color,
	base_roughness: float,
	metallic_val: float,
	noise_seed: int,
	freq: float,
	bump_strength: float,
	use_triplanar: bool,
	uv_scale: Vector3,
	noise_type: int
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.resource_name = "V4Harare_%s" % mat_name

	# 1. Procedural NoiseTexture2D Albedo
	var albedo_noise: FastNoiseLite = FastNoiseLite.new()
	albedo_noise.noise_type = noise_type
	albedo_noise.seed = noise_seed
	albedo_noise.frequency = freq
	albedo_noise.fractal_octaves = 3

	var albedo_grad: Gradient = Gradient.new()
	albedo_grad.set_offset(0, 0.0)
	albedo_grad.set_color(0, color_lo)
	albedo_grad.set_offset(1, 1.0)
	albedo_grad.set_color(1, color_hi)

	var albedo_tex: NoiseTexture2D = NoiseTexture2D.new()
	albedo_tex.width = NOISE_TEX_SIZE
	albedo_tex.height = NOISE_TEX_SIZE
	albedo_tex.seamless = true
	albedo_tex.noise = albedo_noise
	albedo_tex.color_ramp = albedo_grad
	mat.albedo_texture = albedo_tex

	# 2. Procedural NoiseTexture2D Normal Map
	var normal_tex: NoiseTexture2D = NoiseTexture2D.new()
	normal_tex.width = NOISE_TEX_SIZE
	normal_tex.height = NOISE_TEX_SIZE
	normal_tex.seamless = true
	normal_tex.as_normal_map = true
	normal_tex.bump_strength = bump_strength
	normal_tex.noise = albedo_noise
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.normal_scale = 0.85

	# 3. Procedural NoiseTexture2D Roughness Map (strictly glare-free matte range)
	var r_lo: float = clampf(base_roughness - 0.05, 0.58 if metallic_val > 0.15 else 0.68, 0.96)
	var r_hi: float = clampf(base_roughness + 0.08, r_lo + 0.02, 0.98)
	var rough_grad: Gradient = Gradient.new()
	rough_grad.set_offset(0, 0.0)
	rough_grad.set_color(0, Color(r_lo, r_lo, r_lo, 1.0))
	rough_grad.set_offset(1, 1.0)
	rough_grad.set_color(1, Color(r_hi, r_hi, r_hi, 1.0))

	var rough_noise: FastNoiseLite = FastNoiseLite.new()
	rough_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	rough_noise.seed = noise_seed + 17
	rough_noise.frequency = freq * 0.85

	var rough_tex: NoiseTexture2D = NoiseTexture2D.new()
	rough_tex.width = NOISE_TEX_SIZE
	rough_tex.height = NOISE_TEX_SIZE
	rough_tex.seamless = true
	rough_tex.noise = rough_noise
	rough_tex.color_ramp = rough_grad

	mat.roughness = 1.0
	mat.roughness_texture = rough_tex
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.metallic = metallic_val
	mat.metallic_specular = 0.24 if metallic_val <= 0.15 else 0.36
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat = true

	if use_triplanar:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_triplanar_sharpness = 4.0
		mat.uv1_scale = uv_scale
	else:
		mat.uv1_triplanar = false
		mat.uv1_scale = uv_scale

	return mat


static func _make_glass_mat(
	mat_name: String,
	color_hi: Color,
	color_lo: Color,
	rough_val: float,
	metal_val: float,
	noise_seed: int
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.resource_name = "V4Harare_%s" % mat_name

	var fnl: FastNoiseLite = FastNoiseLite.new()
	fnl.noise_type = FastNoiseLite.TYPE_PERLIN
	fnl.seed = noise_seed
	fnl.frequency = 0.04

	var grad: Gradient = Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, color_lo)
	grad.set_offset(1, 1.0)
	grad.set_color(1, color_hi)

	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = fnl
	tex.color_ramp = grad

	mat.albedo_texture = tex
	mat.roughness = rough_val
	mat.metallic = metal_val
	mat.metallic_specular = 0.42
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return mat


# =============================================================================
# TERRAIN SAMPLING & POLYGON MATH HELPERS
# =============================================================================

static func _sample_footprint_ground(
	poly_world: PackedVector2Array,
	centroid: Vector2,
	terrain_grounder: Variant
) -> Vector3:
	var center_y: float = _sample_ground_y(centroid.x, centroid.y, terrain_grounder, 0.0)
	var min_y: float = center_y
	var max_y: float = center_y

	var n: int = poly_world.size()
	var step: int = maxi(1, int(ceil(float(n) / 8.0)))
	for i: int in range(0, n, step):
		var p: Vector2 = poly_world[i]
		var gy: float = _sample_ground_y(p.x, p.y, terrain_grounder, center_y)
		min_y = minf(min_y, gy)
		max_y = maxf(max_y, gy)

	return Vector3(min_y, max_y, center_y)


static func _sample_ground_y(x: float, z: float, terrain_grounder: Variant, fallback_y: float) -> float:
	if terrain_grounder == null:
		return fallback_y
	if terrain_grounder is Callable:
		var cb: Callable = terrain_grounder as Callable
		if cb.is_valid():
			return float(cb.call(x, z))
	elif terrain_grounder is Object:
		var obj: Object = terrain_grounder as Object
		if obj.has_method("get_ground_height"):
			return float(obj.call("get_ground_height", x, z))
	return fallback_y


static func _get_st(surfaces: Dictionary, mat_key: String) -> SurfaceTool:
	if surfaces.has(mat_key):
		return surfaces[mat_key] as SurfaceTool
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	surfaces[mat_key] = st
	return st


static func _clean_polygon(poly: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in poly:
		if out.is_empty() or out[out.size() - 1].distance_to(p) >= 0.12:
			out.append(p)
	while out.size() > 1 and out[0].distance_to(out[out.size() - 1]) < 0.12:
		out.resize(out.size() - 1)
	return out


static func _signed_area_xz(poly: PackedVector2Array) -> float:
	var total: float = 0.0
	var n: int = poly.size()
	for i: int in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		total += (a.x * b.y) - (b.x * a.y)
	return total * 0.5


static func _centroid_xz(poly: PackedVector2Array) -> Vector2:
	if poly.is_empty():
		return Vector2.ZERO
	var sum: Vector2 = Vector2.ZERO
	for p: Vector2 in poly:
		sum += p
	return sum / float(poly.size())


static func _find_longest_edge(pts: PackedVector2Array) -> int:
	var best_idx: int = 0
	var best_len: float = -1.0
	var n: int = pts.size()
	for i: int in n:
		var d: float = pts[i].distance_to(pts[(i + 1) % n])
		if d > best_len:
			best_len = d
			best_idx = i
	return best_idx


static func _compute_obb(pts: PackedVector2Array) -> Dictionary:
	var long_i: int = _find_longest_edge(pts)
	var a: Vector2 = pts[long_i]
	var b: Vector2 = pts[(long_i + 1) % pts.size()]
	var u: Vector2 = (b - a).normalized()
	if u.length_squared() < 0.01:
		u = Vector2.RIGHT
	var v: Vector2 = Vector2(-u.y, u.x)

	var min_u: float = INF
	var max_u: float = -INF
	var min_v: float = INF
	var max_v: float = -INF
	for p: Vector2 in pts:
		var pu: float = p.dot(u)
		var pv: float = p.dot(v)
		min_u = minf(min_u, pu)
		max_u = maxf(max_u, pu)
		min_v = minf(min_v, pv)
		max_v = maxf(max_v, pv)

	var mid_u: float = (min_u + max_u) * 0.5
	var mid_v: float = (min_v + max_v) * 0.5
	var half_u: float = maxf((max_u - min_u) * 0.5, 0.5)
	var half_v: float = maxf((max_v - min_v) * 0.5, 0.5)
	var center: Vector2 = u * mid_u + v * mid_v

	# Ensure u is always the longer axis.
	if half_v > half_u:
		var tmp_dir: Vector2 = u
		u = v
		v = Vector2(-u.y, u.x)
		var tmp_h: float = half_u
		half_u = half_v
		half_v = tmp_h
		var _unused: Vector2 = tmp_dir

	return {"center": center, "u": u, "v": v, "half_u": half_u, "half_v": half_v}


static func _rect_pts(c: Vector2, u: Vector2, v: Vector2, hu: float, hv: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array([
		c - u * hu - v * hv,
		c + u * hu - v * hv,
		c + u * hu + v * hv,
		c - u * hu + v * hv,
	])
	if _signed_area_xz(pts) < 0.0:
		pts.reverse()
	return pts


static func _offset_ring_miter(pts: PackedVector2Array, delta: float) -> PackedVector2Array:
	var n: int = pts.size()
	var result: PackedVector2Array = PackedVector2Array()
	result.resize(n)
	for i: int in n:
		var prev: Vector2 = pts[(i - 1 + n) % n]
		var curr: Vector2 = pts[i]
		var next: Vector2 = pts[(i + 1) % n]
		var e0: Vector2 = (curr - prev).normalized()
		var e1: Vector2 = (next - curr).normalized()
		var n0: Vector2 = Vector2(e0.y, -e0.x)
		var n1: Vector2 = Vector2(e1.y, -e1.x)
		var bis: Vector2 = n0 + n1
		var bis_len: float = bis.length()
		if bis_len < 0.001:
			result[i] = curr + n0 * delta
		else:
			bis /= bis_len
			var denom: float = maxf(bis.dot(n0), 1.0 / MAX_MITER_RATIO)
			var dist: float = clampf(delta / denom, -absf(delta) * MAX_MITER_RATIO, absf(delta) * MAX_MITER_RATIO)
			result[i] = curr + bis * dist
	return result


static func _is_valid_inner_ring(outer: PackedVector2Array, inner: PackedVector2Array) -> bool:
	if outer.size() != inner.size() or inner.size() < 3:
		return false
	if _signed_area_xz(inner) <= 1.2:
		return false
	var n: int = outer.size()
	for i: int in n:
		var j: int = (i + 1) % n
		if (outer[j] - outer[i]).dot(inner[j] - inner[i]) <= 0.0:
			return false
	return true


static func _closest_point_on_segment(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 1e-6:
		return a
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return a + ab * t


static func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _hash_building_seed(centroid: Vector2, idx: int, district_id: String) -> int:
	var h: int = int(round(centroid.x * 13.0)) * 73856093 ^ int(round(centroid.y * 17.0)) * 19349663 ^ (idx * 83492791)
	for ch_i: int in district_id.length():
		h = (h * 31 + district_id.unicode_at(ch_i)) & 0x7FFFFFFF
	return abs(h)


static func _hash_float(b_seed: int, salt: int) -> float:
	var x: int = ((b_seed ^ (salt * 2654435761)) * 2246822519) & 0x7FFFFFFF
	return float(x % 10000) / 10000.0

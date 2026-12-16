class_name V5CBDArchitecture
extends Node3D
## =============================================================================
## No Way Home (V5) — V5CBDArchitecture (Zero-Filler Real Harare CBD Architecture
## + Full Per-Building Solid Collisions + Enterable Ground-Floor Shopfront Alcoves)
## -----------------------------------------------------------------------------
## Renders EVERY non-hero real OSM building in Harare CBD (`cbd_core.json`,
## `cbd_frontages.json`, `eastgate_fourth.json`) with authentic multi-layered
## Harare commercial architecture and solid per-building physics collisions:
##
##   1. ZERO Overlap with Hero Replica `.glb` Landmarks:
##      - Excludes any OSM polygon matching by name OR whose centroid falls
##        within the footprint radius of ANY of the 15 hero `.glb` replicas:
##        RBZ Tower, Joina City, Eastgate, First Street Mall, Fourth Street Rank,
##        Africa Unity Square, Karigamombe Centre, Fidelity Life Tower,
##        Meikles Hotel, Old Mutual Centre, Parliament of Zimbabwe,
##        Anglican Cathedral, ZB Life Towers, Herald House, Harvest House.
##      - Deduplicates overlapping OSM polygons across district JSON files.
##   2. ZERO Filler Boxes — Real Harare Commercial Architecture:
##      - Named Harare commercial block profiles: Construction House,
##        Southampton Life Centre, Century Towers, Linquenda House, NSSA House,
##        Kopje Plaza, CABS Centre, plus 4 regional Harare CBD styles.
##      - Colonnaded ground-floor retail arcades with recessed glass shopfronts,
##        3D projecting signage boards, fascia bands, and sloped awnings.
##      - Concrete, sandstone, and terracotta upper-floor window mullions,
##        brise-soleil sun-breakers, balconies, stepped cornices, and rooftop
##        mechanical penthouses, HVAC chillers, & elevated steel water tanks.
##   3. SOLID COLLISIONS ON EVERY BUILDING:
##      - Dedicated `StaticBody3D` + `CollisionShape3D` per building using
##        extruded `ConvexPolygonShape3D` (convex footprints) or solid
##        perimeter `BoxShape3D` wall segments + roof/floor slabs matching
##        each building's real footprint and height.
##   4. Enterable Ground-Floor Shopfront Alcoves:
##      - Designated street-facing retail blocks feature deeply recessed,
##        physically walkable ground-floor shopfront alcoves with glazed
##        display returns, backlit vestibule ceilings, double entrance doors,
##        and U-shaped ground-floor collision wrappers so players can walk in.
## =============================================================================

# --- HarareGeo Coordinate Contract --------------------------------------------
const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0

# --- Geometry & Grounding Constants -------------------------------------------
const PLINTH_BELOW_GRADE_M: float = 2.5
const PLINTH_ABOVE_BASE_M: float = 0.42
const PLINTH_FLARE_M: float = 0.12
const DEFAULT_CHUNK_SIZE_M: float = 200.0
const DEFAULT_VISIBILITY_RANGE_M: float = 1400.0
const MIN_FOOTPRINT_AREA_M2: float = 6.0
const MAX_MITER_RATIO: float = 1.65
const NOISE_TEX_SIZE: int = 256
const WALL_COLLIDER_THICKNESS_M: float = 0.65
const ALCOVE_RECESSED_DEPTH_M: float = 2.15
const ALCOVE_OPENING_MIN_W_M: float = 3.0
const ALCOVE_OPENING_MAX_W_M: float = 4.2

# --- Named Real Harare Commercial Block Profiles ------------------------------
const PROFILE_CONSTRUCTION_HOUSE: String = "construction_house"
const PROFILE_SOUTHAMPTON_LIFE: String = "southampton_life_centre"
const PROFILE_CENTURY_TOWERS: String = "century_towers"
const PROFILE_LINQUENDA_HOUSE: String = "linquenda_house"
const PROFILE_NSSA_HOUSE: String = "nssa_house"
const PROFILE_KOPJE_PLAZA: String = "kopje_plaza"
const PROFILE_CABS_CENTRE: String = "cabs_centre"
const PROFILE_CBD_SANDSTONE: String = "cbd_sandstone_midrise"
const PROFILE_CBD_TERRACOTTA: String = "cbd_terracotta_block"
const PROFILE_CBD_MODERNIST: String = "cbd_modernist_concrete"
const PROFILE_CBD_GLASS_TOWER: String = "cbd_reflective_tower"

# --- Default Harare CBD OSM Datasets ------------------------------------------
const DEFAULT_CBD_OSM_FILES: Array[Array] = [
	["res://data/osm/cbd_core.json", "cbd_core"],
	["res://data/osm/cbd_frontages.json", "cbd_frontages"],
	["res://data/osm/eastgate_fourth.json", "eastgate_fourth"],
]

# --- Hero Replica .glb Landmark Name Keywords (Excluded from Procedural Mesh) -
const HERO_LANDMARK_KEYWORDS: PackedStringArray = [
	"reserve bank of zimbabwe",
	"rbz tower",
	"joina city",
	"eastgate",
	"first street mall",
	"fourth street rank",
	"fourth street kombi",
	"africa unity square",
	"karigamombe",
	"fidelity life",
	"meikles",
	"miekles",
	"hyatt regency",
	"old mutual",
	"parliament of zimbabwe",
	"anglican",
	"st mary and all saints",
	"zb life",
	"herald",
	"zimpapers",
	"harvest house",
]

# --- Hero Replica .glb Footprint Exclusion Zones (World XZ + Radius in m) -----
# Covers BOTH real OSM centroids and V5CBDShowcaseLoader placement coordinates
# so there is ZERO procedural overlap with any Hero Replica .glb Landmark.
const HERO_LANDMARK_EXCLUSIONS: Array[Dictionary] = [
	# 1. RBZ Tower (OSM + showcase)
	{"id": "rbz_tower_osm", "center": Vector2(-290.5, -339.3), "radius": 44.0},
	{"id": "rbz_tower_showcase", "center": Vector2(-42.39, -176.92), "radius": 38.0},
	# 2. Joina City (OSM + showcase)
	{"id": "joina_city_osm", "center": Vector2(-517.4, 267.2), "radius": 48.0},
	{"id": "joina_city_showcase", "center": Vector2(-466.28, 232.21), "radius": 42.0},
	# 3. Eastgate Centre / Mall / Market (OSM + showcase)
	{"id": "eastgate_mall_osm", "center": Vector2(54.6, 248.5), "radius": 85.0},
	{"id": "eastgate_market_osm", "center": Vector2(127.8, 313.5), "radius": 70.0},
	{"id": "eastgate_showcase", "center": Vector2(551.06, 287.49), "radius": 62.0},
	# 4. First Street Mall
	{"id": "first_street_mall", "center": Vector2(-275.53, 22.11), "radius": 36.0},
	# 5. Fourth Street Rank
	{"id": "fourth_street_rank", "center": Vector2(741.82, 221.15), "radius": 55.0},
	# 6. Africa Unity Square (park footprint + fountain)
	{"id": "africa_unity_square", "center": Vector2(-74.18, -22.11), "radius": 75.0},
	{"id": "africa_unity_square_origin", "center": Vector2(0.0, 0.0), "radius": 62.0},
	# 7. Karigamombe Centre
	{"id": "karigamombe_centre", "center": Vector2(-457.9, -201.1), "radius": 32.0},
	# 8. Fidelity Life Tower
	{"id": "fidelity_life_tower", "center": Vector2(-594.7, 10.8), "radius": 34.0},
	# 9. Meikles Hotel
	{"id": "meikles_hotel", "center": Vector2(58.2, 138.0), "radius": 46.0},
	# 10. Old Mutual Centre
	{"id": "old_mutual_centre", "center": Vector2(138.0, 21.3), "radius": 34.0},
	# 11. Parliament of Zimbabwe
	{"id": "parliament_of_zimbabwe", "center": Vector2(-18.0, -121.0), "radius": 40.0},
	{"id": "parliament_annex", "center": Vector2(-34.1, -196.5), "radius": 20.0},
	# 12. Anglican Cathedral
	{"id": "anglican_cathedral", "center": Vector2(-94.0, -114.0), "radius": 46.0},
	# 13. ZB Life Towers
	{"id": "zb_life_towers", "center": Vector2(-31.9, 177.6), "radius": 48.0},
	# 14. Herald House (keeps nearby CABS Centre at -132.1, 109.6 preserved)
	{"id": "herald_house_main", "center": Vector2(-144.8, 71.6), "radius": 34.0},
	{"id": "herald_house_annex", "center": Vector2(-110.1, 103.7), "radius": 20.0},
	# 15. Harvest House (Nelson Mandela Ave / Angwa St)
	{"id": "harvest_house", "center": Vector2(-498.1, 88.5), "radius": 32.0},
]

# Retail kinds eligible for enterable ground-floor shopfront alcoves
const RETAIL_ALCOVE_KINDS: PackedStringArray = [
	"retail",
	"commercial",
	"mall",
	"shop",
	"supermarket",
	"bank",
	"yes",
]

@export var auto_build_on_ready: bool = false
@export var cbd_osm_json_path: String = "res://data/osm/cbd_core.json"
@export var chunk_size_m: float = DEFAULT_CHUNK_SIZE_M
@export var visibility_range_m: float = DEFAULT_VISIBILITY_RANGE_M
@export var add_collision: bool = true
@export var cast_shadows: bool = true
@export var skip_hero_landmarks: bool = true
@export var deduplicate_across_districts: bool = true

static var _shared_material_cache: Dictionary = {}
var _built_chunks: Array[Node3D] = []
var _built_centroid_keys: Dictionary = {}
var _custom_hero_exclusions: Array[Dictionary] = []
var _last_report: Dictionary = {}


func _ready() -> void:
	if auto_build_on_ready and cbd_osm_json_path != "":
		build_district_from_osm_file(self, cbd_osm_json_path, "cbd_core", null, {
			"chunk_size": chunk_size_m,
			"visibility_range_end": visibility_range_m,
			"add_collision": add_collision,
			"cast_shadows": cast_shadows,
			"skip_hero_landmarks": skip_hero_landmarks,
		})


# =============================================================================
# PUBLIC API — COORDINATE HELPERS, HERO EXCLUSION & PROFILE CLASSIFICATION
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


func register_hero_exclusion(landmark_id: String, center_xz: Vector2, radius_m: float) -> void:
	_custom_hero_exclusions.append({
		"id": landmark_id,
		"center": center_xz,
		"radius": maxf(radius_m, 1.0),
	})


func clear_dedup_registry() -> void:
	_built_centroid_keys.clear()


func get_last_report() -> Dictionary:
	return _last_report


static func is_hero_landmark_name(bname: String) -> bool:
	var low: String = bname.strip_edges().to_lower()
	if low == "":
		return false
	for kw: String in HERO_LANDMARK_KEYWORDS:
		if low.contains(kw):
			return true
	return false


static func is_in_hero_landmark_exclusion(centroid_xz: Vector2, extra_exclusions: Array = []) -> Dictionary:
	for zone: Dictionary in HERO_LANDMARK_EXCLUSIONS:
		var zc: Vector2 = zone["center"] as Vector2
		var zr: float = float(zone["radius"])
		if centroid_xz.distance_squared_to(zc) <= zr * zr:
			return {"excluded": true, "reason": "footprint_radius", "landmark_id": str(zone["id"])}
	for ez_v: Variant in extra_exclusions:
		if not (ez_v is Dictionary):
			continue
		var ez: Dictionary = ez_v as Dictionary
		if not ez.has("center") or not ez.has("radius"):
			continue
		var zc: Vector2 = ez["center"] as Vector2
		var zr: float = float(ez["radius"])
		if centroid_xz.distance_squared_to(zc) <= zr * zr:
			return {"excluded": true, "reason": "custom_footprint_radius", "landmark_id": str(ez.get("id", "custom_hero"))}
	return {"excluded": false, "reason": "", "landmark_id": ""}


static func is_hero_landmark_building(bname: String, centroid_xz: Vector2, extra_exclusions: Array = []) -> bool:
	if is_hero_landmark_name(bname):
		return true
	var check: Dictionary = is_in_hero_landmark_exclusion(centroid_xz, extra_exclusions)
	return bool(check["excluded"])


## Classifies a non-hero OSM building into an authentic named Harare CBD
## commercial block profile or one of the 4 regional Harare CBD styles.
static func classify_cbd_profile(building_data: Dictionary, footprint_area: float, b_seed: int) -> String:
	var bname: String = str(building_data.get("name", "")).strip_edges().to_lower()
	var kind: String = str(building_data.get("kind", building_data.get("building", ""))).strip_edges().to_lower()
	var levels_int: int = int(str(building_data.get("levels", building_data.get("building:levels", "0"))))

	# Named real Harare CBD commercial blocks
	if bname.contains("construction house") or bname.contains("runhare") or bname.contains("megawatt"):
		return PROFILE_CONSTRUCTION_HOUSE
	if bname.contains("southampton") or bname.contains("electra house") or bname.contains("burroughs"):
		return PROFILE_SOUTHAMPTON_LIFE
	if bname.contains("century tower") or bname.contains("pegasus") or bname.contains("livingstone"):
		return PROFILE_CENTURY_TOWERS
	if bname.contains("linquenda") or bname.contains("finsure") or bname.contains("pax house") or bname.contains("cecil house"):
		return PROFILE_LINQUENDA_HOUSE
	if bname.contains("nssa") or bname.contains("social security") or bname.contains("mukwati") or bname.contains("kaguvi") or bname.contains("defence house"):
		return PROFILE_NSSA_HOUSE
	if bname.contains("kopje") or bname.contains("galaxy mall") or bname.contains("kwame mall") or bname.contains("manica house"):
		return PROFILE_KOPJE_PLAZA
	if bname.contains("cabs") or bname.contains("cbz") or bname.contains("stanbic") or bname.contains("standard chartered") or bname.contains("first capital") or bname.contains("nmb bank") or bname.contains("ecobank") or kind == "bank":
		return PROFILE_CABS_CENTRE

	# Tall modernist & corporate office blocks
	if levels_int >= 9 or (footprint_area >= 1200.0 and posmod(b_seed, 3) == 0):
		var tall_styles: PackedStringArray = PackedStringArray([
			PROFILE_CENTURY_TOWERS,
			PROFILE_SOUTHAMPTON_LIFE,
			PROFILE_NSSA_HOUSE,
			PROFILE_CBD_GLASS_TOWER,
		])
		return tall_styles[posmod(b_seed, tall_styles.size())]

	# Retail & mixed-use blocks
	if kind == "retail" or kind == "mall" or kind == "supermarket":
		var retail_styles: PackedStringArray = PackedStringArray([
			PROFILE_KOPJE_PLAZA,
			PROFILE_LINQUENDA_HOUSE,
			PROFILE_CBD_TERRACOTTA,
			PROFILE_CBD_SANDSTONE,
		])
		return retail_styles[posmod(b_seed, retail_styles.size())]

	# General Harare CBD commercial blocks (zero generic filler boxes)
	var styles: PackedStringArray = PackedStringArray([
		PROFILE_CONSTRUCTION_HOUSE,
		PROFILE_LINQUENDA_HOUSE,
		PROFILE_KOPJE_PLAZA,
		PROFILE_CBD_SANDSTONE,
		PROFILE_CBD_TERRACOTTA,
		PROFILE_CBD_MODERNIST,
		PROFILE_CBD_GLASS_TOWER if footprint_area >= 480.0 else PROFILE_CBD_SANDSTONE,
	])
	return styles[posmod(b_seed, styles.size())]


static func compute_cbd_height(profile: String, building_data: Dictionary, area: float, b_seed: int) -> float:
	var levels_str: String = str(building_data.get("levels", building_data.get("building:levels", ""))).strip_edges()
	var levels: int = int(levels_str)
	if levels > 0:
		return clampf(float(levels) * 3.45 + 1.2, 8.2, 74.0)

	var h_rand: float = _hash_float(b_seed, 19)
	match profile:
		PROFILE_CENTURY_TOWERS:
			return lerpf(38.0, 52.0, h_rand)
		PROFILE_SOUTHAMPTON_LIFE:
			return lerpf(36.0, 48.0, h_rand)
		PROFILE_NSSA_HOUSE:
			return lerpf(28.0, 40.0, h_rand)
		PROFILE_CABS_CENTRE:
			return lerpf(24.0, 36.0, h_rand)
		PROFILE_CONSTRUCTION_HOUSE:
			return lerpf(20.0, 32.0, h_rand)
		PROFILE_LINQUENDA_HOUSE:
			return lerpf(16.0, 26.0, h_rand)
		PROFILE_KOPJE_PLAZA:
			return lerpf(14.0, 22.0, h_rand)
		PROFILE_CBD_GLASS_TOWER:
			return lerpf(28.0, 46.0, h_rand) if area >= 700.0 else lerpf(20.0, 32.0, h_rand)
		_:
			if area >= 850.0:
				return lerpf(18.0, 30.0, h_rand)
			if area >= 320.0:
				return lerpf(13.5, 22.0, h_rand)
			return lerpf(9.5, 16.5, h_rand)


# =============================================================================
# PUBLIC API — OSM LOADERS & SPATIAL CHUNK BUILDERS
# =============================================================================

## Loads all 3 real Harare CBD OSM datasets (`cbd_core.json`, `cbd_frontages.json`,
## `eastgate_fourth.json`) with automatic cross-file deduplication.
func build_all_harare_cbd_districts(
	parent: Node3D = null,
	terrain_grounder: Variant = null,
	opts: Dictionary = {}
) -> Dictionary:
	var target_parent: Node3D = parent if parent != null else self
	var total_built: int = 0
	var total_colliders: int = 0
	var total_shapes: int = 0
	var total_excluded_heroes: int = 0
	var total_deduped: int = 0
	var total_alcoves: int = 0
	var total_chunks: int = 0
	var district_reports: Dictionary = {}

	for pair: Array in DEFAULT_CBD_OSM_FILES:
		var path: String = str(pair[0])
		var d_id: String = str(pair[1])
		var rep: Dictionary = build_district_from_osm_file(target_parent, path, d_id, terrain_grounder, opts)
		district_reports[d_id] = rep
		if bool(rep.get("ok", false)):
			total_built += int(rep.get("building_count", 0))
			total_colliders += int(rep.get("collider_body_count", 0))
			total_shapes += int(rep.get("collider_shape_count", 0))
			total_excluded_heroes += int(rep.get("excluded_hero_count", 0))
			total_deduped += int(rep.get("deduplicated_count", 0))
			total_alcoves += int(rep.get("enterable_alcove_count", 0))
			total_chunks += int(rep.get("chunk_count", 0))

	_last_report = {
		"ok": true,
		"district": "harare_cbd_all",
		"building_count": total_built,
		"collider_body_count": total_colliders,
		"collider_shape_count": total_shapes,
		"excluded_hero_count": total_excluded_heroes,
		"deduplicated_count": total_deduped,
		"enterable_alcove_count": total_alcoves,
		"chunk_count": total_chunks,
		"district_reports": district_reports,
		"material_cache_size": _shared_material_cache.size(),
	}
	return _last_report


func build_district_from_osm_file(
	parent: Node3D,
	osm_json_path: String,
	district_id: String = "cbd_core",
	terrain_grounder: Variant = null,
	opts: Dictionary = {}
) -> Dictionary:
	var file_path: String = osm_json_path
	if not FileAccess.file_exists(file_path):
		file_path = ProjectSettings.globalize_path(osm_json_path)
	if not FileAccess.file_exists(file_path):
		push_warning("V5CBDArchitecture: OSM file not found: %s" % osm_json_path)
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
	var resolved_district: String = district_id if district_id != "" else str(data.get("zone", "cbd_core"))
	var target_parent: Node3D = parent if parent != null else self
	return build_district_buildings(target_parent, buildings, resolved_district, terrain_grounder, opts)


func build_district_buildings(
	parent: Node3D,
	buildings: Array,
	district_id: String = "cbd_core",
	terrain_grounder: Variant = null,
	opts: Dictionary = {}
) -> Dictionary:
	var c_size: float = maxf(float(opts.get("chunk_size", chunk_size_m)), 60.0)
	var vis_range: float = float(opts.get("visibility_range_end", visibility_range_m))
	var use_col: bool = bool(opts.get("add_collision", add_collision))
	var use_shadows: bool = bool(opts.get("cast_shadows", cast_shadows))
	var world_offset: Vector3 = opts.get("world_offset", Vector3.ZERO) as Vector3
	var max_buildings: int = int(opts.get("max_buildings", 0))
	var skip_heroes: bool = bool(opts.get("skip_hero_landmarks", skip_hero_landmarks))
	var do_dedup: bool = bool(opts.get("deduplicate_across_districts", deduplicate_across_districts))
	var target_parent: Node3D = parent if parent != null else self

	var extra_exclusions: Array = []
	extra_exclusions.append_array(_custom_hero_exclusions)
	if opts.has("extra_hero_exclusions") and opts["extra_hero_exclusions"] is Array:
		extra_exclusions.append_array(opts["extra_hero_exclusions"] as Array)

	var chunks: Dictionary = {}
	var profile_counts: Dictionary = {}
	var building_index: Array[Dictionary] = []
	var enterable_alcoves: Array[Dictionary] = []
	var built_count: int = 0
	var excluded_hero_count: int = 0
	var deduplicated_count: int = 0
	var collider_body_count: int = 0
	var collider_shape_count: int = 0

	for idx: int in buildings.size():
		if max_buildings > 0 and built_count >= max_buildings:
			break
		var item: Variant = buildings[idx]
		if not (item is Dictionary):
			continue
		var bd: Dictionary = item as Dictionary
		var bname: String = str(bd.get("name", ""))
		var bkind: String = str(bd.get("kind", bd.get("building", ""))).strip_edges().to_lower()

		if skip_heroes and is_hero_landmark_name(bname):
			excluded_hero_count += 1
			continue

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

		# Strict Hero Replica .glb spatial footprint exclusion
		if skip_heroes:
			var ex_check: Dictionary = is_in_hero_landmark_exclusion(centroid, extra_exclusions)
			if bool(ex_check["excluded"]):
				excluded_hero_count += 1
				continue

		# Cross-district centroid deduplication (cbd_core / cbd_frontages / eastgate_fourth)
		if do_dedup:
			var dedup_key: String = "%d_%d" % [int(round(centroid.x * 2.0)), int(round(centroid.y * 2.0))]
			if _built_centroid_keys.has(dedup_key):
				deduplicated_count += 1
				continue
			_built_centroid_keys[dedup_key] = true

		var b_seed: int = _hash_building_seed(centroid, idx, district_id)
		var profile: String = classify_cbd_profile(bd, area, b_seed)
		var height: float = compute_cbd_height(profile, bd, area, b_seed)

		var g_stats: Vector3 = _sample_footprint_ground(poly_world, centroid, terrain_grounder)
		var min_ground_y: float = g_stats.x
		var max_ground_y: float = g_stats.y
		var center_ground_y: float = g_stats.z
		var base_y: float = lerpf(center_ground_y, max_ground_y, 0.35)
		var plinth_bottom_y: float = min_ground_y - PLINTH_BELOW_GRADE_M

		var chunk_key: Vector2i = Vector2i(
			int(floor(centroid.x / c_size)),
			int(floor(centroid.y / c_size))
		)
		if not chunks.has(chunk_key):
			chunks[chunk_key] = {
				"surfaces": {},
				"building_colliders": [],
				"count": 0,
				"origin": Vector3(
					(float(chunk_key.x) + 0.5) * c_size,
					0.0,
					(float(chunk_key.y) + 0.5) * c_size
				),
			}

		var bag: Dictionary = chunks[chunk_key] as Dictionary
		var chunk_origin: Vector3 = bag["origin"] as Vector3
		var local_poly: PackedVector2Array = PackedVector2Array()
		local_poly.resize(poly_world.size())
		for i: int in poly_world.size():
			local_poly[i] = Vector2(
				poly_world[i].x - chunk_origin.x,
				poly_world[i].y - chunk_origin.z
			)

		var allow_alcove: bool = _is_eligible_for_enterable_alcove(bd, bkind, profile, local_poly, b_seed)
		var build_meta: Dictionary = build_single_cbd_building(
			bag["surfaces"] as Dictionary,
			local_poly,
			profile,
			height,
			base_y,
			plinth_bottom_y,
			b_seed,
			allow_alcove
		)

		if use_col:
			var col_spec: Dictionary = {
				"idx": built_count,
				"name": bname,
				"profile": profile,
				"poly_local": local_poly,
				"plinth_bottom_y": plinth_bottom_y,
				"base_y": base_y,
				"podium_top_y": float(build_meta.get("podium_top_y", base_y + 4.2)),
				"top_y": base_y + height,
				"alcove": build_meta.get("alcove", {}),
			}
			(bag["building_colliders"] as Array).append(col_spec)

		var alcove_info: Dictionary = build_meta.get("alcove", {}) as Dictionary
		var has_alcove: bool = bool(alcove_info.get("enabled", false))
		if has_alcove:
			var local_entry: Vector2 = alcove_info["entry_center"] as Vector2
			var out_n: Vector2 = alcove_info["outward"] as Vector2
			enterable_alcoves.append({
				"building_name": bname if bname != "" else profile,
				"profile": profile,
				"world_pos": Vector3(local_entry.x + chunk_origin.x, base_y + 0.1, local_entry.y + chunk_origin.z) - world_offset,
				"outward_normal": Vector3(out_n.x, 0.0, out_n.y),
				"width": float(alcove_info["width"]),
				"depth": float(alcove_info["depth"]),
			})

		bag["count"] = int(bag["count"]) + 1
		profile_counts[profile] = int(profile_counts.get(profile, 0)) + 1
		built_count += 1

		building_index.append({
			"name": bname,
			"profile": profile,
			"height": height,
			"base_y": base_y,
			"plinth_bottom_y": plinth_bottom_y,
			"has_enterable_alcove": has_alcove,
			"centroid": Vector3(centroid.x, base_y, centroid.y) - world_offset,
		})

	var chunk_nodes: Array[Node3D] = []
	var total_surfaces: int = 0
	var district_tag: String = district_id.strip_edges().to_lower().replace(" ", "_")
	if district_tag == "":
		district_tag = "cbd_core"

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
		chunk_node.name = "V5CBDChunk_%s_%d_%d" % [district_tag, k.x, k.y]
		chunk_node.position = chunk_origin - world_offset

		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "CBDBuildingsMesh"
		mi.mesh = chunk_mesh
		mi.visibility_range_end = vis_range
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if use_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk_node.add_child(mi)

		# Per-building solid StaticBody3D + CollisionShape3D (convex or perimeter boxes)
		if use_col:
			var col_root := Node3D.new()
			col_root.name = "BuildingColliders"
			var col_specs: Array = bag["building_colliders"] as Array
			for cspec_v: Variant in col_specs:
				var cspec: Dictionary = cspec_v as Dictionary
				var body: StaticBody3D = _create_building_solid_collider(cspec)
				if body != null and body.get_child_count() > 0:
					col_root.add_child(body)
					collider_body_count += 1
					collider_shape_count += body.get_child_count()
			chunk_node.add_child(col_root)

		target_parent.add_child(chunk_node)
		chunk_nodes.append(chunk_node)
		_built_chunks.append(chunk_node)

	_last_report = {
		"ok": true,
		"district": district_tag,
		"building_count": built_count,
		"collider_body_count": collider_body_count,
		"collider_shape_count": collider_shape_count,
		"excluded_hero_count": excluded_hero_count,
		"deduplicated_count": deduplicated_count,
		"enterable_alcove_count": enterable_alcoves.size(),
		"enterable_alcoves": enterable_alcoves,
		"chunk_count": chunk_nodes.size(),
		"surface_count": total_surfaces,
		"profile_counts": profile_counts,
		"chunk_nodes": chunk_nodes,
		"building_index": building_index,
		"material_cache_size": _shared_material_cache.size(),
	}
	return _last_report


## Builds an individual standalone CBD commercial block replica as a
## self-contained Node3D with solid per-building collision.
func build_iconic_landmark_replica(
	profile: String,
	footprint_local: PackedVector2Array,
	height: float = 0.0,
	base_y: float = 0.0,
	b_seed: int = 101
) -> Node3D:
	var poly: PackedVector2Array = _clean_polygon(footprint_local)
	if poly.size() < 3:
		return Node3D.new()
	if _signed_area_xz(poly) < 0.0:
		poly.reverse()

	var area: float = _signed_area_xz(poly)
	var resolved_h: float = height if height > 1.0 else compute_cbd_height(profile, {}, area, b_seed)
	var surfaces: Dictionary = {}

	var build_meta: Dictionary = build_single_cbd_building(
		surfaces,
		poly,
		profile,
		resolved_h,
		base_y,
		base_y - PLINTH_BELOW_GRADE_M,
		b_seed,
		true
	)

	var mesh: ArrayMesh = ArrayMesh.new()
	for mat_key_v: Variant in surfaces.keys():
		var mat_key: String = str(mat_key_v)
		var st: SurfaceTool = surfaces[mat_key] as SurfaceTool
		if st == null or not bool(st.get_meta(&"has_verts", false)):
			continue
		st.set_material(get_shared_material(mat_key))
		st.generate_tangents()
		st.index()
		mesh = st.commit(mesh)

	var root := Node3D.new()
	root.name = "CBDReplica_%s" % profile
	var mi := MeshInstance3D.new()
	mi.name = "FacadeMesh"
	mi.mesh = mesh
	root.add_child(mi)

	var body: StaticBody3D = _create_building_solid_collider({
		"idx": b_seed,
		"name": profile,
		"profile": profile,
		"poly_local": poly,
		"plinth_bottom_y": base_y - PLINTH_BELOW_GRADE_M,
		"base_y": base_y,
		"podium_top_y": float(build_meta.get("podium_top_y", base_y + 4.2)),
		"top_y": base_y + resolved_h,
		"alcove": build_meta.get("alcove", {}),
	})
	if body != null:
		root.add_child(body)

	return root


# =============================================================================
# SOLID PER-BUILDING COLLISION BUILDER (CONVEX + PERIMETER BOX SHAPES)
# =============================================================================

func _create_building_solid_collider(cspec: Dictionary) -> StaticBody3D:
	var poly: PackedVector2Array = cspec["poly_local"] as PackedVector2Array
	if poly.size() < 3:
		return null

	var plinth_y: float = float(cspec["plinth_bottom_y"])
	var base_y: float = float(cspec["base_y"])
	var podium_top_y: float = float(cspec["podium_top_y"])
	var top_y: float = float(cspec["top_y"])
	var alcove: Dictionary = cspec.get("alcove", {}) as Dictionary
	var has_alcove: bool = bool(alcove.get("enabled", false))

	var body := StaticBody3D.new()
	var safe_tag: String = _sanitize_node_name(str(cspec.get("name", "")))
	if safe_tag == "":
		safe_tag = str(cspec.get("profile", "block"))
	body.name = "CBDBuildingCol_%d_%s" % [int(cspec.get("idx", 0)), safe_tag]
	body.collision_layer = 1
	body.collision_mask = 1
	body.add_to_group(&"cbd_building_colliders")
	body.add_to_group(&"world_solid")

	var is_convex: bool = _is_polygon_convex(poly)

	if not has_alcove:
		# Non-alcove building: extruded ConvexPolygonShape3D for convex footprints,
		# or solid perimeter BoxShape3D walls + roof slab for concave footprints.
		if is_convex and poly.size() <= 16:
			_add_convex_prism_collider(body, poly, plinth_y, top_y, "HullConvex")
		else:
			_add_perimeter_box_colliders(body, poly, plinth_y, top_y, -1, {})
			_add_roof_slab_collider(body, poly, top_y - 0.35, top_y, "RoofSlab")
	else:
		# Enterable ground-floor shopfront alcove building:
		# 1. Ground floor uses perimeter boxes with an open U-shaped vestibule pocket
		#    so players can physically walk into the recessed shopfront alcove.
		var alcove_edge: int = int(alcove["edge_idx"])
		_add_perimeter_box_colliders(body, poly, plinth_y, podium_top_y, alcove_edge, alcove)
		_add_alcove_floor_collider(body, alcove, plinth_y, base_y + 0.08)

		# 2. Upper floors above podium_top_y form a solid hull + ceiling over the alcove.
		if top_y > podium_top_y + 0.2:
			if is_convex and poly.size() <= 16:
				_add_convex_prism_collider(body, poly, podium_top_y, top_y, "UpperHullConvex")
			else:
				_add_perimeter_box_colliders(body, poly, podium_top_y, top_y, -1, {})
				_add_roof_slab_collider(body, poly, podium_top_y, podium_top_y + 0.4, "AlcoveCeilingSlab")
				_add_roof_slab_collider(body, poly, top_y - 0.35, top_y, "RoofSlab")

	return body


func _add_convex_prism_collider(
	body: StaticBody3D,
	poly: PackedVector2Array,
	y0: float,
	y1: float,
	col_name: String
) -> void:
	if y1 <= y0 + 0.05 or poly.size() < 3:
		return
	var pts3: PackedVector3Array = PackedVector3Array()
	pts3.resize(poly.size() * 2)
	for i: int in poly.size():
		var p: Vector2 = poly[i]
		pts3[i] = Vector3(p.x, y0, p.y)
		pts3[poly.size() + i] = Vector3(p.x, y1, p.y)
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts3
	var col := CollisionShape3D.new()
	col.name = col_name
	col.shape = shape
	body.add_child(col)


func _add_perimeter_box_colliders(
	body: StaticBody3D,
	poly: PackedVector2Array,
	y0: float,
	y1: float,
	alcove_edge_idx: int,
	alcove: Dictionary
) -> void:
	var h: float = y1 - y0
	if h <= 0.05:
		return
	var n: int = poly.size()
	for i: int in n:
		var a2: Vector2 = poly[i]
		var b2: Vector2 = poly[(i + 1) % n]
		var seg_len: float = a2.distance_to(b2)
		if seg_len < 0.25:
			continue

		if i == alcove_edge_idx and bool(alcove.get("enabled", false)):
			var open_a: Vector2 = alcove["open_a"] as Vector2
			var open_b: Vector2 = alcove["open_b"] as Vector2
			var rec_a: Vector2 = alcove["rec_a"] as Vector2
			var rec_b: Vector2 = alcove["rec_b"] as Vector2
			var outward2: Vector2 = alcove["outward"] as Vector2
			var dir2: Vector2 = (b2 - a2) / seg_len

			# Left & right solid flanking walls on either side of the alcove opening
			_add_wall_box_collider(body, a2, open_a, outward2, y0, y1, WALL_COLLIDER_THICKNESS_M, "Wall_%d_L" % i)
			_add_wall_box_collider(body, open_b, b2, outward2, y0, y1, WALL_COLLIDER_THICKNESS_M, "Wall_%d_R" % i)
			# Recessed solid back wall behind the double glass shopfront doors
			_add_wall_box_collider(body, rec_a, rec_b, outward2, y0, y1, 0.45, "AlcoveBack_%d" % i)
			# Solid left & right alcove side return walls (inset outward into the flanking bays)
			_add_wall_box_collider(body, open_a, rec_a, dir2, y0, y1, 0.35, "AlcoveSideL_%d" % i)
			_add_wall_box_collider(body, rec_b, open_b, -dir2, y0, y1, 0.35, "AlcoveSideR_%d" % i)
		else:
			var dir: Vector2 = (b2 - a2) / seg_len
			var outward2: Vector2 = Vector2(dir.y, -dir.x)
			_add_wall_box_collider(body, a2, b2, outward2, y0, y1, WALL_COLLIDER_THICKNESS_M, "Wall_%d" % i)


func _add_wall_box_collider(
	body: StaticBody3D,
	a2: Vector2,
	b2: Vector2,
	outward2: Vector2,
	y0: float,
	y1: float,
	thickness: float,
	col_name: String
) -> void:
	var seg_len: float = a2.distance_to(b2)
	var h: float = y1 - y0
	if seg_len < 0.15 or h < 0.10:
		return
	var dir: Vector2 = (b2 - a2) / seg_len
	var x_axis: Vector3 = Vector3(dir.x, 0.0, dir.y).normalized()
	var y_axis: Vector3 = Vector3.UP
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	var mid2: Vector2 = (a2 + b2) * 0.5 - outward2 * (thickness * 0.5)

	var shape := BoxShape3D.new()
	shape.size = Vector3(seg_len, h, thickness)
	var col := CollisionShape3D.new()
	col.name = col_name
	col.shape = shape
	col.transform = Transform3D(Basis(x_axis, y_axis, z_axis), Vector3(mid2.x, (y0 + y1) * 0.5, mid2.y))
	body.add_child(col)


func _add_alcove_floor_collider(
	body: StaticBody3D,
	alcove: Dictionary,
	y0: float,
	y1: float
) -> void:
	var h: float = y1 - y0
	if h < 0.05:
		return
	var open_a: Vector2 = alcove["open_a"] as Vector2
	var open_b: Vector2 = alcove["open_b"] as Vector2
	var rec_a: Vector2 = alcove["rec_a"] as Vector2
	var rec_b: Vector2 = alcove["rec_b"] as Vector2
	var w: float = open_a.distance_to(open_b)
	var d: float = open_a.distance_to(rec_a)
	if w < 0.5 or d < 0.5:
		return
	var dir: Vector2 = (open_b - open_a) / w
	var x_axis: Vector3 = Vector3(dir.x, 0.0, dir.y).normalized()
	var y_axis: Vector3 = Vector3.UP
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	var center2: Vector2 = (open_a + open_b + rec_a + rec_b) * 0.25

	var shape := BoxShape3D.new()
	shape.size = Vector3(w + 0.2, h, d + 0.2)
	var col := CollisionShape3D.new()
	col.name = "AlcoveFloor"
	col.shape = shape
	col.transform = Transform3D(Basis(x_axis, y_axis, z_axis), Vector3(center2.x, (y0 + y1) * 0.5, center2.y))
	body.add_child(col)


func _add_roof_slab_collider(
	body: StaticBody3D,
	poly: PackedVector2Array,
	y0: float,
	y1: float,
	col_name: String
) -> void:
	var h: float = y1 - y0
	if h < 0.05:
		return
	var obb: Dictionary = _compute_obb(poly)
	var c: Vector2 = obb["center"] as Vector2
	var u: Vector2 = obb["u"] as Vector2
	var hu: float = float(obb["half_u"])
	var hv: float = float(obb["half_v"])
	var x_axis: Vector3 = Vector3(u.x, 0.0, u.y).normalized()
	var y_axis: Vector3 = Vector3.UP
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()

	var shape := BoxShape3D.new()
	shape.size = Vector3(hu * 2.0, h, hv * 2.0)
	var col := CollisionShape3D.new()
	col.name = col_name
	col.shape = shape
	col.transform = Transform3D(Basis(x_axis, y_axis, z_axis), Vector3(c.x, (y0 + y1) * 0.5, c.y))
	body.add_child(col)


# =============================================================================
# CORE SINGLE-BUILDING CBD FACADE ARCHITECT
# =============================================================================

func build_single_cbd_building(
	chunk_surfaces: Dictionary,
	poly_local: PackedVector2Array,
	profile: String,
	height: float,
	base_y: float,
	plinth_bottom_y: float,
	b_seed: int,
	allow_enterable_alcove: bool = false
) -> Dictionary:
	if poly_local.size() < 3 or height <= 1.0:
		return {"podium_top_y": base_y + 4.0, "alcove": {"enabled": false}}

	# 1. Profile-specific material & architectural articulation spec.
	var spec: Dictionary = _get_profile_spec(profile, b_seed)
	var podium_h: float = minf(float(spec["podium_h"]), height * 0.42)
	var podium_top_y: float = base_y + podium_h
	var top_y: float = base_y + height

	# 2. Plan enterable ground-floor shopfront alcove on designated street-facing retail blocks.
	var alcove: Dictionary = {"enabled": false}
	if allow_enterable_alcove and podium_h >= 3.4:
		alcove = _plan_enterable_shopfront_alcove(poly_local, base_y, podium_top_y)

	# 3. Grounded granite/concrete foundation plinth extending -2.5m below grade
	#    (split cleanly around any enterable ground-floor alcove opening).
	_emit_foundation_plinth(chunk_surfaces, poly_local, plinth_bottom_y, base_y + PLINTH_ABOVE_BASE_M, alcove)

	# 4. Colonnaded ground-floor shopfronts (recessed glass, enterable alcoves,
	#    projecting 3D signage boards, fascia bands, awnings, grounded pillars).
	_emit_colonnaded_ground_floor(
		chunk_surfaces,
		poly_local,
		base_y,
		plinth_bottom_y,
		podium_top_y,
		spec,
		b_seed,
		alcove
	)

	# 5. Articulated upper stories (recessed bays, mullions, sun-breakers, balconies).
	if top_y > podium_top_y + 1.2:
		_emit_articulated_upper_stories(
			chunk_surfaces,
			poly_local,
			podium_top_y,
			top_y,
			spec,
			b_seed
		)

	# 6. Stepped parapet cornice + 3D coping + flat roof deck + HVAC & water tanks.
	_emit_cbd_crown_and_rooftop(
		chunk_surfaces,
		poly_local,
		top_y,
		height,
		spec,
		b_seed
	)

	return {"podium_top_y": podium_top_y, "alcove": alcove}


func _is_eligible_for_enterable_alcove(
	building_data: Dictionary,
	bkind: String,
	profile: String,
	poly_local: PackedVector2Array,
	b_seed: int
) -> bool:
	var obb: Dictionary = _compute_obb(poly_local)
	if float(obb["half_v"]) < 3.8 or float(obb["half_u"]) < 4.5:
		return false
	var longest_idx: int = _find_longest_edge(poly_local)
	var longest_len: float = poly_local[longest_idx].distance_to(poly_local[(longest_idx + 1) % poly_local.size()])
	if longest_len < 7.5:
		return false

	var bname: String = str(building_data.get("name", "")).strip_edges().to_lower()
	if bname.contains("supermarket") or bname.contains("mall") or bname.contains("shop") or bname.contains("bank") or bname.contains("plaza") or bname.contains("centre") or bname.contains("house"):
		return true
	if profile in [PROFILE_KOPJE_PLAZA, PROFILE_CABS_CENTRE, PROFILE_CONSTRUCTION_HOUSE, PROFILE_LINQUENDA_HOUSE]:
		return true
	if bkind in RETAIL_ALCOVE_KINDS:
		return posmod(b_seed, 3) == 0
	return false


func _plan_enterable_shopfront_alcove(
	pts: PackedVector2Array,
	base_y: float,
	podium_top_y: float
) -> Dictionary:
	var n: int = pts.size()
	var edge_idx: int = _find_longest_edge(pts)
	var a2: Vector2 = pts[edge_idx]
	var b2: Vector2 = pts[(edge_idx + 1) % n]
	var seg_len: float = a2.distance_to(b2)
	if seg_len < 7.5:
		return {"enabled": false}

	var dir: Vector2 = (b2 - a2) / seg_len
	var outward2: Vector2 = Vector2(dir.y, -dir.x)
	var alcove_w: float = clampf(seg_len * 0.28, ALCOVE_OPENING_MIN_W_M, ALCOVE_OPENING_MAX_W_M)
	var alcove_d: float = ALCOVE_RECESSED_DEPTH_M

	var mid: Vector2 = (a2 + b2) * 0.5
	var open_a: Vector2 = mid - dir * (alcove_w * 0.5)
	var open_b: Vector2 = mid + dir * (alcove_w * 0.5)
	var rec_a: Vector2 = open_a - outward2 * alcove_d
	var rec_b: Vector2 = open_b - outward2 * alcove_d

	# Verify recessed alcove back corners sit cleanly inside the building footprint
	var inset_check_a: Vector2 = rec_a - outward2 * 0.55
	var inset_check_b: Vector2 = rec_b - outward2 * 0.55
	if not Geometry2D.is_point_in_polygon(inset_check_a, pts) or not Geometry2D.is_point_in_polygon(inset_check_b, pts):
		return {"enabled": false}

	return {
		"enabled": true,
		"edge_idx": edge_idx,
		"open_a": open_a,
		"open_b": open_b,
		"rec_a": rec_a,
		"rec_b": rec_b,
		"outward": outward2,
		"dir": dir,
		"width": alcove_w,
		"depth": alcove_d,
		"floor_y": base_y + 0.08,
		"ceiling_y": minf(base_y + 3.15, podium_top_y - 0.35),
		"entry_center": (open_a + open_b + rec_a + rec_b) * 0.25,
	}


func _get_profile_spec(profile: String, b_seed: int) -> Dictionary:
	var sign_palette: PackedStringArray = PackedStringArray([
		"sign_band_green",
		"sign_band_ochre",
		"sign_band_burgundy",
		"sign_band_navy",
	])
	var awning_palette: PackedStringArray = PackedStringArray([
		"awning_charcoal",
		"awning_terracotta",
		"awning_forest",
		"awning_slate",
	])
	var sign_mat: String = sign_palette[posmod(b_seed, sign_palette.size())]
	var awning_mat: String = awning_palette[posmod(b_seed / 3, awning_palette.size())]

	match profile:
		PROFILE_CONSTRUCTION_HOUSE:
			return {
				"podium_h": 4.4,
				"podium_mat": "cbd_concrete",
				"wall_mat": "sandstone_buff",
				"spandrel_mat": "cbd_concrete",
				"mullion_mat": "cbd_concrete",
				"glass_mat": "glass_window_warm",
				"sunbreaker_mat": "cbd_spandrel",
				"cornice_mat": "cbd_concrete",
				"awning_mat": "awning_slate",
				"sign_mat": "sign_band_navy",
				"colonnade_depth": 2.25,
				"has_balconies": false,
				"has_sunbreakers": true,
				"vertical_fins": true,
				"floor_h": 3.30,
				"recess_depth": 0.26,
				"bay_pitch": 3.0,
				"has_water_tank": true,
			}
		PROFILE_SOUTHAMPTON_LIFE:
			return {
				"podium_h": 4.7,
				"podium_mat": "cbd_granite",
				"wall_mat": "cbd_spandrel",
				"spandrel_mat": "cbd_granite",
				"mullion_mat": "mullion_bronze",
				"glass_mat": "glass_curtain_bronze",
				"sunbreaker_mat": "mullion_bronze",
				"cornice_mat": "cbd_granite",
				"awning_mat": "awning_charcoal",
				"sign_mat": "sign_band_ochre",
				"colonnade_depth": 2.20,
				"has_balconies": false,
				"has_sunbreakers": true,
				"vertical_fins": true,
				"floor_h": 3.45,
				"recess_depth": 0.22,
				"bay_pitch": 2.7,
				"has_water_tank": true,
			}
		PROFILE_CENTURY_TOWERS:
			return {
				"podium_h": 4.8,
				"podium_mat": "cbd_granite",
				"wall_mat": "cbd_concrete",
				"spandrel_mat": "cbd_spandrel",
				"mullion_mat": "mullion_dark",
				"glass_mat": "glass_curtain_blue",
				"sunbreaker_mat": "cbd_spandrel",
				"cornice_mat": "cbd_granite",
				"awning_mat": "awning_charcoal",
				"sign_mat": "sign_band_navy",
				"colonnade_depth": 2.30,
				"has_balconies": false,
				"has_sunbreakers": true,
				"vertical_fins": true,
				"floor_h": 3.40,
				"recess_depth": 0.24,
				"bay_pitch": 2.6,
				"has_water_tank": true,
			}
		PROFILE_LINQUENDA_HOUSE:
			return {
				"podium_h": 4.2,
				"podium_mat": "sandstone_warm",
				"wall_mat": "stucco_cream_warm",
				"spandrel_mat": "sandstone_warm",
				"mullion_mat": "trim_sandstone",
				"glass_mat": "glass_window",
				"sunbreaker_mat": "trim_sandstone",
				"cornice_mat": "sandstone_warm",
				"awning_mat": "awning_forest",
				"sign_mat": "sign_band_green",
				"colonnade_depth": 2.15,
				"has_balconies": true,
				"has_sunbreakers": true,
				"vertical_fins": false,
				"floor_h": 3.25,
				"recess_depth": 0.24,
				"bay_pitch": 3.2,
				"has_water_tank": true,
			}
		PROFILE_NSSA_HOUSE:
			return {
				"podium_h": 4.6,
				"podium_mat": "cbd_granite",
				"wall_mat": "sandstone_warm",
				"spandrel_mat": "cbd_granite",
				"mullion_mat": "mullion_bronze",
				"glass_mat": "glass_curtain_bronze",
				"sunbreaker_mat": "sandstone_buff",
				"cornice_mat": "cbd_granite",
				"awning_mat": "awning_slate",
				"sign_mat": "sign_band_green",
				"colonnade_depth": 2.35,
				"has_balconies": false,
				"has_sunbreakers": true,
				"vertical_fins": true,
				"floor_h": 3.40,
				"recess_depth": 0.26,
				"bay_pitch": 2.9,
				"has_water_tank": true,
			}
		PROFILE_KOPJE_PLAZA:
			return {
				"podium_h": 4.2,
				"podium_mat": "sandstone_buff",
				"wall_mat": "terracotta_brick",
				"spandrel_mat": "trim_sandstone",
				"mullion_mat": "mullion_dark",
				"glass_mat": "glass_window_warm",
				"sunbreaker_mat": "trim_sandstone",
				"cornice_mat": "sandstone_warm",
				"awning_mat": "awning_terracotta",
				"sign_mat": "sign_band_burgundy",
				"colonnade_depth": 2.10,
				"has_balconies": true,
				"has_sunbreakers": true,
				"vertical_fins": false,
				"floor_h": 3.25,
				"recess_depth": 0.22,
				"bay_pitch": 3.3,
				"has_water_tank": true,
			}
		PROFILE_CABS_CENTRE:
			return {
				"podium_h": 4.6,
				"podium_mat": "cbd_granite",
				"wall_mat": "sandstone_buff",
				"spandrel_mat": "cbd_granite",
				"mullion_mat": "mullion_dark",
				"glass_mat": "glass_curtain_blue",
				"sunbreaker_mat": "cbd_spandrel",
				"cornice_mat": "cbd_granite",
				"awning_mat": "awning_forest",
				"sign_mat": "sign_band_green",
				"colonnade_depth": 2.25,
				"has_balconies": false,
				"has_sunbreakers": true,
				"vertical_fins": true,
				"floor_h": 3.35,
				"recess_depth": 0.24,
				"bay_pitch": 2.75,
				"has_water_tank": true,
			}
		PROFILE_CBD_TERRACOTTA:
			return {
				"podium_h": 4.0,
				"podium_mat": "sandstone_warm",
				"wall_mat": "terracotta_brick",
				"spandrel_mat": "trim_sandstone",
				"mullion_mat": "mullion_dark",
				"glass_mat": "glass_window",
				"sunbreaker_mat": "trim_sandstone",
				"cornice_mat": "trim_sandstone",
				"awning_mat": awning_mat,
				"sign_mat": sign_mat,
				"colonnade_depth": 2.0,
				"has_balconies": (posmod(b_seed, 3) == 0),
				"has_sunbreakers": true,
				"vertical_fins": false,
				"floor_h": 3.25,
				"recess_depth": 0.22,
				"bay_pitch": 3.3,
				"has_water_tank": true,
			}
		PROFILE_CBD_MODERNIST:
			return {
				"podium_h": 4.2,
				"podium_mat": "cbd_concrete",
				"wall_mat": "cbd_concrete",
				"spandrel_mat": "cbd_spandrel",
				"mullion_mat": "cbd_concrete",
				"glass_mat": "glass_window_warm",
				"sunbreaker_mat": "cbd_spandrel",
				"cornice_mat": "cbd_concrete",
				"awning_mat": awning_mat,
				"sign_mat": sign_mat,
				"colonnade_depth": 2.1,
				"has_balconies": (posmod(b_seed, 2) == 0),
				"has_sunbreakers": true,
				"vertical_fins": true,
				"floor_h": 3.30,
				"recess_depth": 0.24,
				"bay_pitch": 3.0,
				"has_water_tank": true,
			}
		PROFILE_CBD_GLASS_TOWER:
			return {
				"podium_h": 4.5,
				"podium_mat": "cbd_granite",
				"wall_mat": "cbd_spandrel",
				"spandrel_mat": "cbd_granite",
				"mullion_mat": "mullion_dark",
				"glass_mat": "glass_curtain_blue" if (posmod(b_seed, 2) == 0) else "glass_curtain_bronze",
				"sunbreaker_mat": "mullion_dark",
				"cornice_mat": "cbd_granite",
				"awning_mat": "awning_charcoal",
				"sign_mat": sign_mat,
				"colonnade_depth": 2.2,
				"has_balconies": false,
				"has_sunbreakers": true,
				"vertical_fins": true,
				"floor_h": 3.40,
				"recess_depth": 0.20,
				"bay_pitch": 2.6,
				"has_water_tank": true,
			}
		_:
			# PROFILE_CBD_SANDSTONE
			return {
				"podium_h": 4.1,
				"podium_mat": "sandstone_buff",
				"wall_mat": "sandstone_warm",
				"spandrel_mat": "trim_sandstone",
				"mullion_mat": "mullion_dark",
				"glass_mat": "glass_window",
				"sunbreaker_mat": "trim_sandstone",
				"cornice_mat": "sandstone_buff",
				"awning_mat": awning_mat,
				"sign_mat": sign_mat,
				"colonnade_depth": 2.05,
				"has_balconies": false,
				"has_sunbreakers": true,
				"vertical_fins": false,
				"floor_h": 3.25,
				"recess_depth": 0.22,
				"bay_pitch": 3.2,
				"has_water_tank": true,
			}


# =============================================================================
# 1. COLONNADED GROUND-FLOOR SHOPFRONTS + ENTERABLE RETAIL ALCOVES
# =============================================================================

func _emit_colonnaded_ground_floor(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	base_y: float,
	plinth_bottom_y: float,
	podium_top_y: float,
	spec: Dictionary,
	b_seed: int,
	alcove: Dictionary
) -> void:
	var n: int = pts.size()
	var podium_mat: String = str(spec["podium_mat"])
	var sign_mat: String = str(spec["sign_mat"])
	var awning_mat: String = str(spec["awning_mat"])
	var col_depth: float = float(spec["colonnade_depth"])
	var longest_idx: int = _find_longest_edge(pts)
	var has_alcove: bool = bool(alcove.get("enabled", false))
	var alcove_edge: int = int(alcove.get("edge_idx", -1))

	var gf_y0: float = base_y + PLINTH_ABOVE_BASE_M
	var shop_y0: float = gf_y0 + 0.35
	var shop_y1: float = podium_top_y - 0.72

	for i: int in n:
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[(i + 1) % n]
		var seg_len: float = a2.distance_to(b2)
		if seg_len < 0.25:
			continue

		if has_alcove and i == alcove_edge:
			# Street-facing retail block with physically enterable shopfront alcove
			var open_a: Vector2 = alcove["open_a"] as Vector2
			var open_b: Vector2 = alcove["open_b"] as Vector2
			var ceiling_y: float = float(alcove["ceiling_y"])

			# Left and right shopfront wings flanking the enterable alcove
			if a2.distance_to(open_a) >= 2.2 and shop_y1 > shop_y0 + 1.2:
				_emit_shopfront_edge_with_doorway(
					surfaces, a2, open_a, gf_y0, podium_top_y, shop_y0, shop_y1,
					0.30, 3.8, 0.65, podium_mat, "glass_shopfront", "mullion_dark", sign_mat, false
				)
			else:
				_emit_wall_segment(_get_st(surfaces, podium_mat), a2, open_a, gf_y0, podium_top_y, 3.8, 3.0)

			if open_b.distance_to(b2) >= 2.2 and shop_y1 > shop_y0 + 1.2:
				_emit_shopfront_edge_with_doorway(
					surfaces, open_b, b2, gf_y0, podium_top_y, shop_y0, shop_y1,
					0.30, 3.8, 0.65, podium_mat, "glass_shopfront", "mullion_dark", sign_mat, false
				)
			else:
				_emit_wall_segment(_get_st(surfaces, podium_mat), open_b, b2, gf_y0, podium_top_y, 3.8, 3.0)

			# Lintel fascia + bold shop signage header directly above the alcove portal
			_emit_wall_segment(_get_st(surfaces, sign_mat), open_a, open_b, ceiling_y, podium_top_y - 0.12, 3.0, 1.0)
			_emit_wall_segment(_get_st(surfaces, podium_mat), open_a, open_b, podium_top_y - 0.12, podium_top_y, 3.0, 1.0)

			# Enterable alcove interior (walkable floor, glazed side display returns,
			# double entrance doors at back wall, backlit soffit ceiling)
			_emit_enterable_alcove_geometry(surfaces, alcove, podium_mat, "glass_shopfront", "mullion_dark")

			# Colonnade canopy, grounded pillars, and projecting 3D retail signage board
			_emit_colonnade_canopy_and_pillars(
				surfaces, a2, b2, base_y, plinth_bottom_y, podium_top_y,
				col_depth, podium_mat, awning_mat, sign_mat, b_seed + i
			)
		elif seg_len >= 2.4 and shop_y1 > shop_y0 + 1.2:
			var is_primary: bool = (i == longest_idx or seg_len >= 8.5)
			_emit_shopfront_edge_with_doorway(
				surfaces, a2, b2,
				gf_y0, podium_top_y,
				shop_y0, shop_y1,
				0.30, 3.8, 0.65,
				podium_mat, "glass_shopfront", "mullion_dark", sign_mat,
				is_primary
			)
			# Projecting colonnade awning + grounded pillars + 3D signage boards on street edges
			if is_primary and seg_len >= 4.5:
				_emit_colonnade_canopy_and_pillars(
					surfaces, a2, b2,
					base_y, plinth_bottom_y, podium_top_y,
					col_depth, podium_mat, awning_mat, sign_mat, b_seed + i
				)
			elif seg_len >= 3.2:
				# Secondary street edge projecting wall-mounted shop awning + signage board
				var dir: Vector2 = (b2 - a2) / seg_len
				var outward2: Vector2 = Vector2(dir.y, -dir.x)
				_emit_trim_bar(_get_st(surfaces, awning_mat), a2 + dir * 0.4, b2 - dir * 0.4, outward2, podium_top_y - 0.48, podium_top_y - 0.20, 0.95)
				_emit_projecting_signboard(surfaces, a2.lerp(b2, 0.5), outward2, dir, podium_top_y - 0.16, podium_top_y + 0.42, minf(seg_len * 0.45, 3.0), sign_mat)
		else:
			# Even narrow side strips get articulated pilasters + signage trim (zero plain filler)
			_emit_wall_segment(_get_st(surfaces, podium_mat), a2, b2, gf_y0, podium_top_y, 3.8, 3.0)
			if seg_len >= 1.2:
				var dir_s: Vector2 = (b2 - a2) / seg_len
				var out_s: Vector2 = Vector2(dir_s.y, -dir_s.x)
				_emit_trim_bar(_get_st(surfaces, sign_mat), a2, b2, out_s, podium_top_y - 0.65, podium_top_y - 0.25, 0.12)

	# Podium belt course separating ground-floor retail from upper office shaft.
	_emit_projecting_band(_get_st(surfaces, str(spec["spandrel_mat"])), pts, podium_top_y - 0.14, podium_top_y + 0.22, 0.28, true, 4.0, 0.8)


func _emit_enterable_alcove_geometry(
	surfaces: Dictionary,
	alcove: Dictionary,
	wall_mat: String,
	glass_mat: String,
	frame_mat: String
) -> void:
	var open_a: Vector2 = alcove["open_a"] as Vector2
	var open_b: Vector2 = alcove["open_b"] as Vector2
	var rec_a: Vector2 = alcove["rec_a"] as Vector2
	var rec_b: Vector2 = alcove["rec_b"] as Vector2
	var floor_y: float = float(alcove["floor_y"])
	var ceil_y: float = float(alcove["ceiling_y"])
	var door_top_y: float = minf(floor_y + 2.38, ceil_y - 0.28)
	var kick_y: float = floor_y + 0.42

	var st_floor: SurfaceTool = _get_st(surfaces, "sandstone_buff")
	var st_wall: SurfaceTool = _get_st(surfaces, wall_mat)
	var st_glass: SurfaceTool = _get_st(surfaces, glass_mat)
	var st_frame: SurfaceTool = _get_st(surfaces, frame_mat)
	var st_light: SurfaceTool = _get_st(surfaces, "alcove_light_warm")

	# 1. Walkable granite/terrazzo vestibule floor
	_quad_uv(st_floor,
		Vector3(open_a.x, floor_y, open_a.y), Vector3(open_b.x, floor_y, open_b.y),
		Vector3(rec_b.x, floor_y, rec_b.y), Vector3(rec_a.x, floor_y, rec_a.y),
		Vector3.UP,
		Vector2(0.0, 0.0), Vector2(2.0, 0.0), Vector2(2.0, 1.5), Vector2(0.0, 1.5)
	)
	# Threshold step riser at entrance edge
	_emit_wall_segment(st_floor, open_a, open_b, floor_y - 0.35, floor_y, 2.0, 0.5)

	# 2. Vestibule soffit ceiling + warm backlit ceiling panel
	_quad_uv(st_wall,
		Vector3(open_b.x, ceil_y, open_b.y), Vector3(open_a.x, ceil_y, open_a.y),
		Vector3(rec_a.x, ceil_y, rec_a.y), Vector3(rec_b.x, ceil_y, rec_b.y),
		Vector3.DOWN,
		Vector2(0.0, 0.0), Vector2(2.0, 0.0), Vector2(2.0, 1.5), Vector2(0.0, 1.5)
	)
	var la: Vector2 = open_a.lerp(rec_b, 0.22)
	var lb: Vector2 = open_b.lerp(rec_a, 0.22)
	var lc: Vector2 = open_b.lerp(rec_b, 0.78)
	var ld: Vector2 = open_a.lerp(rec_a, 0.78)
	var ly: float = ceil_y - 0.04
	_quad_uv(st_light,
		Vector3(lb.x, ly, lb.y), Vector3(la.x, ly, la.y),
		Vector3(ld.x, ly, ld.y), Vector3(lc.x, ly, lc.y),
		Vector3.DOWN,
		Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.UP
	)

	# 3. Left & right glazed display-window return walls inside the alcove
	# Left side (facing inward toward +dir): from open_a to rec_a
	_emit_wall_segment(st_wall, open_a, rec_a, floor_y, kick_y, 2.0, 1.0)
	_emit_wall_segment(st_glass, open_a, rec_a, kick_y, ceil_y - 0.18, 2.0, 2.0)
	_emit_wall_segment(st_frame, open_a, rec_a, ceil_y - 0.18, ceil_y, 2.0, 0.5)
	# Right side (facing inward toward -dir): from rec_b to open_b
	_emit_wall_segment(st_wall, rec_b, open_b, floor_y, kick_y, 2.0, 1.0)
	_emit_wall_segment(st_glass, rec_b, open_b, kick_y, ceil_y - 0.18, 2.0, 2.0)
	_emit_wall_segment(st_frame, rec_b, open_b, ceil_y - 0.18, ceil_y, 2.0, 0.5)

	# 4. Back wall: recessed commercial double glass doors + warm interior glow + transom
	_emit_wall_segment(st_frame, rec_a, rec_b, floor_y, door_top_y, 2.0, 2.4)
	_emit_wall_segment(st_glass, rec_a.lerp(rec_b, 0.10), rec_a.lerp(rec_b, 0.47), floor_y + 0.16, door_top_y - 0.14, 1.5, 2.0)
	_emit_wall_segment(st_glass, rec_a.lerp(rec_b, 0.53), rec_a.lerp(rec_b, 0.90), floor_y + 0.16, door_top_y - 0.14, 1.5, 2.0)
	if ceil_y > door_top_y + 0.08:
		_emit_wall_segment(st_light, rec_a, rec_b, door_top_y + 0.05, ceil_y - 0.05, 2.0, 1.0)


func _emit_shopfront_edge_with_doorway(
	surfaces: Dictionary,
	a2: Vector2,
	b2: Vector2,
	gf_y0: float,
	podium_top_y: float,
	shop_y0: float,
	shop_y1: float,
	recess: float,
	bay_pitch: float,
	pier_w: float,
	pier_mat: String,
	glass_mat: String,
	frame_mat: String,
	sign_mat: String,
	include_doorway: bool
) -> void:
	var seg_len: float = a2.distance_to(b2)
	var dir: Vector2 = (b2 - a2) / seg_len
	var outward2: Vector2 = Vector2(dir.y, -dir.x)

	var st_pier: SurfaceTool = _get_st(surfaces, pier_mat)
	var st_glass: SurfaceTool = _get_st(surfaces, glass_mat)
	var st_frame: SurfaceTool = _get_st(surfaces, frame_mat)
	var st_sign: SurfaceTool = _get_st(surfaces, sign_mat)

	# Lower granite/concrete kickplate + upper lintel & signage band.
	_emit_wall_segment(st_pier, a2, b2, gf_y0, shop_y0, 4.0, 2.0)
	var sign_y0: float = shop_y1 + 0.12
	var sign_y1: float = podium_top_y - 0.14
	if sign_y1 > sign_y0 + 0.18:
		_emit_wall_segment(st_pier, a2, b2, shop_y1, sign_y0, 4.0, 1.0)
		_emit_wall_segment(st_sign, a2, b2, sign_y0, sign_y1, 4.0, 1.0)
		_emit_wall_segment(st_pier, a2, b2, sign_y1, podium_top_y, 4.0, 1.0)
	else:
		_emit_wall_segment(st_pier, a2, b2, shop_y1, podium_top_y, 4.0, 1.5)

	var eff_pier_w: float = minf(pier_w, seg_len * 0.18)
	var bays: int = clampi(int(floor((seg_len - eff_pier_w) / bay_pitch)), 1, 10)
	var usable: float = seg_len - float(bays + 1) * eff_pier_w
	if usable < 0.8:
		_emit_wall_segment(st_pier, a2, b2, shop_y0, shop_y1, 4.0, 3.0)
		return

	var bay_w: float = usable / float(bays)
	var door_bay_idx: int = bays / 2 if include_doorway else -1
	var cursor: float = 0.0

	for b_i: int in bays:
		var p_a: Vector2 = a2 + dir * cursor
		var p_b: Vector2 = a2 + dir * (cursor + eff_pier_w)
		_emit_wall_segment(st_pier, p_a, p_b, shop_y0, shop_y1, 3.0, 3.0)
		cursor += eff_pier_w

		var g_a: Vector2 = a2 + dir * cursor
		var g_b: Vector2 = a2 + dir * (cursor + bay_w)

		if b_i == door_bay_idx and bay_w >= 1.6:
			# Deeply recessed commercial double doorway + transom window.
			var door_recess: float = recess + 0.34
			var rg_a: Vector2 = g_a - outward2 * door_recess
			var rg_b: Vector2 = g_b - outward2 * door_recess
			var door_top_y: float = minf(gf_y0 + 2.35, shop_y1 - 0.25)

			_emit_wall_segment(st_frame, rg_a, rg_b, gf_y0, door_top_y, 1.5, 2.4)
			_emit_wall_segment(st_glass, rg_a.lerp(rg_b, 0.14), rg_a.lerp(rg_b, 0.48), gf_y0 + 0.14, door_top_y - 0.14, 1.5, 2.0)
			_emit_wall_segment(st_glass, rg_a.lerp(rg_b, 0.52), rg_a.lerp(rg_b, 0.86), gf_y0 + 0.14, door_top_y - 0.14, 1.5, 2.0)
			if shop_y1 > door_top_y + 0.10:
				_emit_wall_segment(st_glass, rg_a, rg_b, door_top_y + 0.06, shop_y1, 2.0, 1.0)
			_emit_wall_segment(st_pier, g_a, rg_a, gf_y0, shop_y1, 1.5, 3.0)
			_emit_wall_segment(st_pier, rg_b, g_b, gf_y0, shop_y1, 1.5, 3.0)
			_quad_uv(st_pier,
				Vector3(g_b.x, shop_y1, g_b.y), Vector3(g_a.x, shop_y1, g_a.y),
				Vector3(rg_a.x, shop_y1, rg_a.y), Vector3(rg_b.x, shop_y1, rg_b.y),
				Vector3.DOWN, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.UP
			)
		else:
			# Recessed shopfront window bay with central vertical mullion + transom bar.
			var rg_a: Vector2 = g_a - outward2 * recess
			var rg_b: Vector2 = g_b - outward2 * recess
			_emit_wall_segment(st_glass, rg_a, rg_b, shop_y0, shop_y1, 2.4, 2.4)
			_emit_wall_segment(st_frame, g_a, rg_a, shop_y0, shop_y1, 1.0, 2.4)
			_emit_wall_segment(st_frame, rg_b, g_b, shop_y0, shop_y1, 1.0, 2.4)
			if bay_w >= 1.9:
				var mid_rg: Vector2 = rg_a.lerp(rg_b, 0.5)
				_emit_vertical_fin(st_frame, mid_rg, outward2, dir, shop_y0, shop_y1, 0.08, 0.10)
			var transom_y: float = lerpf(shop_y0, shop_y1, 0.74)
			_emit_trim_bar(st_frame, rg_a, rg_b, outward2, transom_y - 0.04, transom_y + 0.04, 0.08)

		cursor += bay_w

	_emit_wall_segment(st_pier, a2 + dir * cursor, b2, shop_y0, shop_y1, 3.0, 3.0)


func _emit_colonnade_canopy_and_pillars(
	surfaces: Dictionary,
	a2: Vector2,
	b2: Vector2,
	base_y: float,
	plinth_bottom_y: float,
	podium_top_y: float,
	depth: float,
	pillar_mat: String,
	awning_mat: String,
	sign_mat: String,
	b_seed: int
) -> void:
	var seg_len: float = a2.distance_to(b2)
	var dir: Vector2 = (b2 - a2) / seg_len
	var outward2: Vector2 = Vector2(dir.y, -dir.x)
	var out_vec: Vector3 = Vector3(outward2.x, 0.0, outward2.y)
	var oa: Vector2 = a2 + outward2 * depth
	var ob: Vector2 = b2 + outward2 * depth

	var awning_y0: float = podium_top_y - 0.42
	var awning_y1: float = podium_top_y + 0.14
	var back_y: float = podium_top_y + 0.46

	# Sloped awning roof + soffit ceiling.
	var st_awn: SurfaceTool = _get_st(surfaces, awning_mat)
	var slope_n: Vector3 = (Vector3(a2.x, back_y, a2.y) - Vector3(oa.x, awning_y1, oa.y)).cross(Vector3(ob.x - oa.x, 0.0, ob.y - oa.y)).normalized()
	if slope_n.y < 0.0:
		slope_n = -slope_n
	_quad_uv(st_awn,
		Vector3(oa.x, awning_y1, oa.y), Vector3(ob.x, awning_y1, ob.y),
		Vector3(b2.x, back_y, b2.y), Vector3(a2.x, back_y, a2.y),
		slope_n,
		Vector2(0.0, 0.0), Vector2(seg_len / 2.5, 0.0),
		Vector2(seg_len / 2.5, depth / 2.5), Vector2(0.0, depth / 2.5)
	)
	var st_soffit: SurfaceTool = _get_st(surfaces, "trim_sandstone")
	_quad_uv(st_soffit,
		Vector3(b2.x, awning_y0, b2.y), Vector3(a2.x, awning_y0, a2.y),
		Vector3(oa.x, awning_y0, oa.y), Vector3(ob.x, awning_y0, ob.y),
		Vector3.DOWN,
		Vector2(0.0, 0.0), Vector2(seg_len / 2.5, 0.0),
		Vector2(seg_len / 2.5, depth / 2.5), Vector2(0.0, depth / 2.5)
	)

	# Front signage band along colonnade fascia.
	var st_sign: SurfaceTool = _get_st(surfaces, sign_mat)
	_quad_uv(st_sign,
		Vector3(oa.x, awning_y0, oa.y), Vector3(ob.x, awning_y0, ob.y),
		Vector3(ob.x, awning_y1, ob.y), Vector3(oa.x, awning_y1, oa.y),
		out_vec,
		Vector2(0.0, 0.0), Vector2(seg_len / 3.0, 0.0),
		Vector2(seg_len / 3.0, 1.0), Vector2(0.0, 1.0)
	)

	# Projecting 3D retail signage boards mounted above colonnade fascia
	var board_count: int = clampi(int(floor(seg_len / 8.5)), 1, 3)
	for sb_i: int in board_count:
		var t_b: float = (float(sb_i) + 0.5) / float(board_count)
		var board_c: Vector2 = oa.lerp(ob, t_b)
		var board_w: float = clampf(seg_len / float(board_count) * 0.42, 2.0, 4.2)
		var alt_sign: String = sign_mat if ((sb_i + b_seed) % 2 == 0) else "sign_band_ochre"
		_emit_projecting_signboard(surfaces, board_c, outward2, dir, awning_y1 + 0.02, awning_y1 + 0.72, board_w, alt_sign)

	# Grounded colonnade pillars with base plinth collars.
	var col_count: int = clampi(int(round(seg_len / 4.2)) + 1, 2, 10)
	var st_col: SurfaceTool = _get_st(surfaces, pillar_mat)
	var st_base: SurfaceTool = _get_st(surfaces, "plinth_concrete")
	var col_y0: float = minf(base_y - 0.5, plinth_bottom_y + 0.6)
	for c_i: int in col_count:
		var t: float = clampf(float(c_i) / float(maxi(col_count - 1, 1)), 0.04, 0.96)
		var cp: Vector2 = oa.lerp(ob, t) - outward2 * 0.24
		_emit_pillar(st_base, cp, dir, outward2, col_y0, base_y + 0.65, 0.44)
		_emit_pillar(st_col, cp, dir, outward2, base_y + 0.65, awning_y0, 0.34)


func _emit_projecting_signboard(
	surfaces: Dictionary,
	center_pos: Vector2,
	outward2: Vector2,
	dir2: Vector2,
	y0: float,
	y1: float,
	board_w: float,
	sign_mat: String
) -> void:
	var hw: float = board_w * 0.5
	var sa: Vector2 = center_pos - dir2 * hw
	var sb: Vector2 = center_pos + dir2 * hw
	_emit_box_wall_panel(_get_st(surfaces, "mullion_dark"), sa, sb, outward2, y0 - 0.06, y1 + 0.06, 0.24)
	_emit_trim_bar(_get_st(surfaces, sign_mat), sa + dir2 * 0.08, sb - dir2 * 0.08, outward2, y0, y1, 0.16)


# =============================================================================
# 2. ARTICULATED UPPER STORIES
# Recessed window bays, concrete/brick mullions, sun-breakers, balconies.
# =============================================================================

func _emit_articulated_upper_stories(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	podium_top_y: float,
	top_y: float,
	spec: Dictionary,
	b_seed: int
) -> void:
	var n: int = pts.size()
	var floor_h: float = float(spec["floor_h"])
	var shaft_h: float = top_y - podium_top_y
	var floor_count: int = maxi(1, int(round(shaft_h / floor_h)))
	var actual_fh: float = shaft_h / float(floor_count)

	var wall_mat: String = str(spec["wall_mat"])
	var spandrel_mat: String = str(spec["spandrel_mat"])
	var mullion_mat: String = str(spec["mullion_mat"])
	var glass_mat: String = str(spec["glass_mat"])
	var sunbreaker_mat: String = str(spec["sunbreaker_mat"])
	var has_balconies: bool = bool(spec["has_balconies"])
	var has_sunbreakers: bool = bool(spec["has_sunbreakers"])
	var vertical_fins: bool = bool(spec["vertical_fins"])
	var recess_depth: float = float(spec["recess_depth"])
	var bay_pitch: float = float(spec["bay_pitch"])

	var st_wall: SurfaceTool = _get_st(surfaces, wall_mat)
	var st_spandrel: SurfaceTool = _get_st(surfaces, spandrel_mat)
	var st_mul: SurfaceTool = _get_st(surfaces, mullion_mat)
	var st_glass: SurfaceTool = _get_st(surfaces, glass_mat)
	var st_sun: SurfaceTool = _get_st(surfaces, sunbreaker_mat)

	var longest_idx: int = _find_longest_edge(pts)

	for f_idx: int in floor_count:
		var fy0: float = podium_top_y + float(f_idx) * actual_fh
		var fy1: float = fy0 + actual_fh
		var spandrel_h: float = actual_fh * 0.32
		var glass_y0: float = fy0 + spandrel_h * 0.52
		var glass_y1: float = fy1 - spandrel_h * 0.48

		# Projecting horizontal spandrel ledge or sun-breaker band between stories.
		if f_idx > 0:
			var band_overhang: float = 0.28 if has_sunbreakers else 0.18
			_emit_projecting_band(st_spandrel, pts, fy0 - 0.12, fy0 + 0.12, band_overhang, true, 4.0, 0.8)

		for i: int in n:
			var a2: Vector2 = pts[i]
			var b2: Vector2 = pts[(i + 1) % n]
			var seg_len: float = a2.distance_to(b2)
			if seg_len < 0.25:
				continue

			# Lower & upper spandrel wall strips.
			_emit_wall_segment(st_wall, a2, b2, fy0, glass_y0, 4.0, 3.0)
			_emit_wall_segment(st_wall, a2, b2, glass_y1, fy1, 4.0, 3.0)

			if seg_len >= 2.0:
				var edge_dir: Vector2 = (b2 - a2) / seg_len
				var outward2: Vector2 = Vector2(edge_dir.y, -edge_dir.x)
				var corner_pad: float = minf(0.48, seg_len * 0.14)
				var g_a: Vector2 = a2 + edge_dir * corner_pad
				var g_b: Vector2 = b2 - edge_dir * corner_pad

				# Corner structural piers
				_emit_wall_segment(st_wall, a2, g_a, glass_y0, glass_y1, 4.0, 3.0)
				_emit_wall_segment(st_wall, g_b, b2, glass_y0, glass_y1, 4.0, 3.0)

				# Recessed window bay + side reveals
				var rg_a: Vector2 = g_a - outward2 * recess_depth
				var rg_b: Vector2 = g_b - outward2 * recess_depth
				_emit_wall_segment(st_glass, rg_a, rg_b, glass_y0, glass_y1, 2.6, 2.0)
				_emit_wall_segment(st_mul, g_a, rg_a, glass_y0, glass_y1, 1.0, 2.0)
				_emit_wall_segment(st_mul, rg_b, g_b, glass_y0, glass_y1, 1.0, 2.0)

				# Concrete/sandstone/terracotta mullions & structural vertical fins
				var bay_span: float = g_a.distance_to(g_b)
				var mul_count: int = clampi(int(bay_span / bay_pitch), 1, 12)
				var fin_depth: float = 0.34 if vertical_fins else 0.18
				var fin_width: float = 0.22 if vertical_fins else 0.13
				for m_i: int in mul_count + 1:
					var t: float = float(m_i) / float(mul_count)
					var mp: Vector2 = g_a.lerp(g_b, t)
					_emit_vertical_fin(st_mul, mp + outward2 * (fin_depth - recess_depth), outward2, edge_dir, glass_y0, glass_y1, fin_width, fin_depth)

				# Horizontal brise-soleil sun-breaker hood over each window row.
				if has_sunbreakers:
					_emit_trim_bar(st_sun, g_a, g_b, outward2, glass_y1 - 0.04, glass_y1 + 0.12, 0.36)

				# Projecting concrete balconies on mixed-use primary frontages.
				if has_balconies and (i == longest_idx or seg_len >= 10.0) and seg_len >= 6.5 and (f_idx + b_seed) % 2 == 0:
					_emit_facade_balconies(surfaces, g_a, g_b, outward2, edge_dir, fy0, mullion_mat, spandrel_mat)
			else:
				_emit_wall_segment(st_wall, a2, b2, glass_y0, glass_y1, 4.0, 3.0)


func _emit_facade_balconies(
	surfaces: Dictionary,
	g_a: Vector2,
	g_b: Vector2,
	outward2: Vector2,
	dir2: Vector2,
	fy0: float,
	rail_mat: String,
	slab_mat: String
) -> void:
	var span: float = g_a.distance_to(g_b)
	var b_count: int = clampi(int(floor(span / 6.2)), 1, 4)
	var slot_w: float = span / float(b_count)
	var bal_w: float = minf(3.2, slot_w * 0.64)
	var bal_d: float = 1.05

	var st_slab: SurfaceTool = _get_st(surfaces, slab_mat)
	var st_rail: SurfaceTool = _get_st(surfaces, rail_mat)

	for b_i: int in b_count:
		var center_d: float = (float(b_i) + 0.5) * slot_w
		var ba: Vector2 = g_a + dir2 * (center_d - bal_w * 0.5)
		var bb: Vector2 = g_a + dir2 * (center_d + bal_w * 0.5)
		_emit_trim_bar(st_slab, ba, bb, outward2, fy0 - 0.06, fy0 + 0.14, bal_d)
		var oa: Vector2 = ba + outward2 * (bal_d - 0.12)
		var ob: Vector2 = bb + outward2 * (bal_d - 0.12)
		_emit_box_wall_panel(st_rail, oa, ob, outward2, fy0 + 0.14, fy0 + 1.04, 0.12)
		_emit_box_wall_panel(st_rail, ba, oa, -dir2, fy0 + 0.14, fy0 + 1.04, 0.12)
		_emit_box_wall_panel(st_rail, ob, bb, dir2, fy0 + 0.14, fy0 + 1.04, 0.12)


# =============================================================================
# 3. PARAPET CORNICES & ROOFTOP HVAC / WATER-TANK DETAILS
# =============================================================================

func _emit_cbd_crown_and_rooftop(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	top_y: float,
	building_h: float,
	spec: Dictionary,
	b_seed: int
) -> void:
	var cornice_mat: String = str(spec["cornice_mat"])
	var spandrel_mat: String = str(spec["spandrel_mat"])

	# Stepped double-tier parapet cornice.
	_emit_projecting_band(_get_st(surfaces, spandrel_mat), pts, top_y - 0.42, top_y - 0.16, 0.22, true, 4.0, 0.8)
	_emit_projecting_band(_get_st(surfaces, cornice_mat), pts, top_y - 0.16, top_y + 0.10, 0.42, true, 4.0, 0.8)

	# 3D parapet wall + coping + recessed flat roof deck.
	_emit_parapet_and_roof(surfaces, pts, top_y + 0.10, 0.95, 0.36, cornice_mat, "roof_flat_gravel")

	# Rooftop mechanical penthouse, HVAC chillers, & elevated water tank.
	var deck_y: float = top_y - 0.12
	_emit_rooftop_mechanical_details(surfaces, pts, deck_y, building_h, bool(spec["has_water_tank"]), b_seed)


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
			Vector3(p0.x, par_top_y, p0.y), Vector3(p1.x, par_top_y, p1.y),
			Vector3(q1.x, par_top_y, q1.y), Vector3(q0.x, par_top_y, q0.y),
			Vector3.UP,
			Vector2(p0.x * 0.25, p0.y * 0.25), Vector2(p1.x * 0.25, p1.y * 0.25),
			Vector2(q1.x * 0.25, q1.y * 0.25), Vector2(q0.x * 0.25, q0.y * 0.25)
		)
	_emit_flat_cap(st_roof, inner, deck_y, 4.0)


func _emit_rooftop_mechanical_details(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	deck_y: float,
	building_h: float,
	include_water_tank: bool,
	b_seed: int
) -> void:
	var obb: Dictionary = _compute_obb(pts)
	var c: Vector2 = obb["center"] as Vector2
	var u: Vector2 = obb["u"] as Vector2
	var v: Vector2 = obb["v"] as Vector2
	var hu: float = float(obb["half_u"])
	var hv: float = float(obb["half_v"])
	if hu < 2.2 or hv < 2.2 or not Geometry2D.is_point_in_polygon(c, pts):
		return

	# A. Mechanical elevator penthouse with louver band.
	var ph_u: float = clampf(hu * 0.32, 1.4, 5.0)
	var ph_v: float = clampf(hv * 0.32, 1.4, 4.4)
	var ph_h: float = clampf(building_h * 0.09, 2.2, 3.8)
	var ph_box: PackedVector2Array = _rect_pts(c, u, v, ph_u, ph_v)
	var all_in: bool = true
	for vp: Vector2 in ph_box:
		if not Geometry2D.is_point_in_polygon(vp, pts):
			all_in = false
			break
	if all_in:
		var st_ph: SurfaceTool = _get_st(surfaces, "cbd_concrete")
		var st_louver: SurfaceTool = _get_st(surfaces, "mullion_dark")
		var st_roof: SurfaceTool = _get_st(surfaces, "roof_flat_gravel")
		for i: int in 4:
			_emit_wall_segment(st_ph, ph_box[i], ph_box[(i + 1) % 4], deck_y, deck_y + ph_h - 0.7, 3.5, 2.5)
			_emit_wall_segment(st_louver, ph_box[i], ph_box[(i + 1) % 4], deck_y + ph_h - 0.7, deck_y + ph_h - 0.15, 2.0, 1.0)
			_emit_wall_segment(st_ph, ph_box[i], ph_box[(i + 1) % 4], deck_y + ph_h - 0.15, deck_y + ph_h, 3.5, 1.0)
		_emit_flat_cap(st_roof, ph_box, deck_y + ph_h, 3.5)

	# B. 1-2 HVAC chiller units beside the penthouse.
	var st_hvac: SurfaceTool = _get_st(surfaces, "hvac_metal")
	var st_fan: SurfaceTool = _get_st(surfaces, "mullion_dark")
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var ch_c: Vector2 = c + u * (side * (ph_u + 1.45))
		if not Geometry2D.is_point_in_polygon(ch_c, pts):
			continue
		var ch_box: PackedVector2Array = _rect_pts(ch_c, u, v, 1.05, 0.85)
		var ch_h: float = 1.35 + _hash_float(b_seed, 37 + k) * 0.55
		for i: int in 4:
			_emit_wall_segment(st_hvac, ch_box[i], ch_box[(i + 1) % 4], deck_y, deck_y + ch_h, 1.8, 1.5)
		_emit_flat_cap(st_hvac, ch_box, deck_y + ch_h, 1.8)
		var fan_box: PackedVector2Array = _rect_pts(ch_c, u, v, 0.52, 0.52)
		_emit_flat_cap(st_fan, fan_box, deck_y + ch_h + 0.03, 1.0)

	# C. Elevated octagonal rooftop water tank on steel legs.
	if include_water_tank:
		var wt_c: Vector2 = c + v * (hv * 0.45)
		if Geometry2D.is_point_in_polygon(wt_c, pts):
			var leg_h: float = 1.1
			var tank_r: float = clampf(minf(hu, hv) * 0.14, 0.78, 1.45)
			var tank_h: float = 1.95
			var tank_y0: float = deck_y + leg_h
			var tank_y1: float = tank_y0 + tank_h

			var leg_off: float = tank_r * 0.62
			for lx: float in [-leg_off, leg_off]:
				for lz: float in [-leg_off, leg_off]:
					var lp: Vector2 = wt_c + u * lx + v * lz
					_emit_pillar(st_fan, lp, u, v, deck_y, tank_y0, 0.14)

			var oct_pts: PackedVector2Array = PackedVector2Array()
			for s_i: int in 8:
				var ang: float = float(s_i) * (TAU / 8.0)
				oct_pts.append(wt_c + (u * cos(ang) + v * sin(ang)) * tank_r)
			if _signed_area_xz(oct_pts) < 0.0:
				oct_pts.reverse()
			var st_tank: SurfaceTool = _get_st(surfaces, "water_tank_steel")
			for i: int in 8:
				_emit_wall_segment(st_tank, oct_pts[i], oct_pts[(i + 1) % 8], tank_y0, tank_y1, 2.0, 2.0)
			_emit_flat_cap(st_tank, oct_pts, tank_y1, 2.0)


# =============================================================================
# LOW-LEVEL GEOMETRY PRIMITIVES (OUTWARD WINDING + METRIC UVs)
# =============================================================================

func _emit_foundation_plinth(
	surfaces: Dictionary,
	pts: PackedVector2Array,
	y_bottom: float,
	y_top: float,
	alcove: Dictionary = {}
) -> void:
	var st: SurfaceTool = _get_st(surfaces, "plinth_concrete")
	var outer: PackedVector2Array = _offset_ring_miter(pts, PLINTH_FLARE_M)
	var has_alcove: bool = bool(alcove.get("enabled", false))
	var alcove_edge: int = int(alcove.get("edge_idx", -1))
	var n: int = pts.size()

	for i: int in n:
		var j: int = (i + 1) % n
		var o0: Vector2 = outer[i]
		var o1: Vector2 = outer[j]
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[j]

		if has_alcove and i == alcove_edge:
			# Split plinth cleanly around enterable shopfront alcove opening
			var open_a: Vector2 = alcove["open_a"] as Vector2
			var open_b: Vector2 = alcove["open_b"] as Vector2
			var outward2: Vector2 = alcove["outward"] as Vector2
			var oa: Vector2 = open_a + outward2 * PLINTH_FLARE_M
			var ob: Vector2 = open_b + outward2 * PLINTH_FLARE_M
			_emit_wall_segment(st, o0, oa, y_bottom, y_top, 3.5, 2.5)
			_emit_wall_segment(st, ob, o1, y_bottom, y_top, 3.5, 2.5)
			_quad_uv(st,
				Vector3(o0.x, y_top, o0.y), Vector3(oa.x, y_top, oa.y),
				Vector3(open_a.x, y_top, open_a.y), Vector3(p0.x, y_top, p0.y),
				Vector3.UP,
				Vector2(o0.x * 0.25, o0.y * 0.25), Vector2(oa.x * 0.25, oa.y * 0.25),
				Vector2(open_a.x * 0.25, open_a.y * 0.25), Vector2(p0.x * 0.25, p0.y * 0.25)
			)
			_quad_uv(st,
				Vector3(ob.x, y_top, ob.y), Vector3(o1.x, y_top, o1.y),
				Vector3(p1.x, y_top, p1.y), Vector3(open_b.x, y_top, open_b.y),
				Vector3.UP,
				Vector2(ob.x * 0.25, ob.y * 0.25), Vector2(o1.x * 0.25, o1.y * 0.25),
				Vector2(p1.x * 0.25, p1.y * 0.25), Vector2(open_b.x * 0.25, open_b.y * 0.25)
			)
		else:
			_emit_wall_segment(st, o0, o1, y_bottom, y_top, 3.5, 2.5)
			_quad_uv(st,
				Vector3(o0.x, y_top, o0.y), Vector3(o1.x, y_top, o1.y),
				Vector3(p1.x, y_top, p1.y), Vector3(p0.x, y_top, p0.y),
				Vector3.UP,
				Vector2(o0.x * 0.25, o0.y * 0.25), Vector2(o1.x * 0.25, o1.y * 0.25),
				Vector2(p1.x * 0.25, p1.y * 0.25), Vector2(p0.x * 0.25, p0.y * 0.25)
			)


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
	if n.y < 0.0:
		n = -n
		v1 = c
		v2 = b
	st.set_meta(&"has_verts", true)
	st.set_normal(n)
	st.set_uv(Vector2(a.x * inv_t, a.z * inv_t)); st.add_vertex(a)
	st.set_uv(Vector2(v1.x * inv_t, v1.z * inv_t)); st.add_vertex(v1)
	st.set_uv(Vector2(v2.x * inv_t, v2.z * inv_t)); st.add_vertex(v2)


# =============================================================================
# SHARED PROCEDURAL PBR MATERIAL LIBRARY (HARARE PALETTES, ZERO GLARE)
# =============================================================================

static func get_shared_material(mat_key: String) -> StandardMaterial3D:
	if _shared_material_cache.has(mat_key):
		return _shared_material_cache[mat_key] as StandardMaterial3D

	var mat: StandardMaterial3D
	match mat_key:
		# --- Plinth, Concrete & Granite ---
		"plinth_concrete":
			mat = _make_pbr_mat(mat_key, Color(0.41, 0.39, 0.36), Color(0.31, 0.29, 0.27), 0.88, 0.0, 101, 0.06, 5.5, true, Vector3(0.35, 0.35, 0.35), FastNoiseLite.TYPE_CELLULAR)
		"cbd_granite":
			mat = _make_pbr_mat(mat_key, Color(0.45, 0.43, 0.41), Color(0.34, 0.32, 0.31), 0.76, 0.06, 201, 0.11, 5.0, true, Vector3(0.32, 0.32, 0.32), FastNoiseLite.TYPE_CELLULAR)
		"cbd_concrete":
			mat = _make_pbr_mat(mat_key, Color(0.67, 0.64, 0.59), Color(0.56, 0.53, 0.48), 0.84, 0.0, 202, 0.05, 4.0, true, Vector3(0.28, 0.28, 0.28), FastNoiseLite.TYPE_SIMPLEX)
		"cbd_spandrel":
			mat = _make_pbr_mat(mat_key, Color(0.75, 0.72, 0.67), Color(0.64, 0.61, 0.56), 0.80, 0.04, 203, 0.04, 3.5, true, Vector3(0.35, 0.35, 0.35), FastNoiseLite.TYPE_SIMPLEX)

		# --- Harare Warm Sandstone & Terracotta ---
		"sandstone_warm":
			mat = _make_pbr_mat(mat_key, Color(0.78, 0.70, 0.57), Color(0.67, 0.59, 0.47), 0.85, 0.0, 301, 0.06, 4.4, true, Vector3(0.34, 0.34, 0.34), FastNoiseLite.TYPE_SIMPLEX)
		"sandstone_buff":
			mat = _make_pbr_mat(mat_key, Color(0.74, 0.68, 0.58), Color(0.63, 0.57, 0.48), 0.85, 0.0, 302, 0.055, 4.0, true, Vector3(0.32, 0.32, 0.32), FastNoiseLite.TYPE_SIMPLEX)
		"trim_sandstone":
			mat = _make_pbr_mat(mat_key, Color(0.84, 0.80, 0.72), Color(0.75, 0.70, 0.62), 0.82, 0.0, 303, 0.045, 3.0, true, Vector3(0.38, 0.38, 0.38), FastNoiseLite.TYPE_SIMPLEX)
		"stucco_cream_warm":
			mat = _make_pbr_mat(mat_key, Color(0.86, 0.81, 0.72), Color(0.77, 0.72, 0.63), 0.84, 0.0, 304, 0.05, 3.5, true, Vector3(0.32, 0.32, 0.32), FastNoiseLite.TYPE_SIMPLEX)
		"terracotta_brick":
			mat = _make_pbr_mat(mat_key, Color(0.60, 0.33, 0.23), Color(0.46, 0.24, 0.16), 0.88, 0.0, 305, 0.14, 6.2, true, Vector3(0.45, 0.45, 0.45), FastNoiseLite.TYPE_CELLULAR)
		"terracotta_plaster":
			mat = _make_pbr_mat(mat_key, Color(0.69, 0.43, 0.31), Color(0.58, 0.35, 0.24), 0.86, 0.0, 306, 0.06, 4.2, true, Vector3(0.34, 0.34, 0.34), FastNoiseLite.TYPE_SIMPLEX)

		# --- Mullions, Awnings & Signage Bands ---
		"mullion_dark":
			mat = _make_pbr_mat(mat_key, Color(0.16, 0.18, 0.20), Color(0.11, 0.12, 0.14), 0.58, 0.52, 401, 0.07, 2.5, false, Vector3.ONE, FastNoiseLite.TYPE_PERLIN)
		"mullion_bronze":
			mat = _make_pbr_mat(mat_key, Color(0.30, 0.24, 0.18), Color(0.22, 0.17, 0.12), 0.56, 0.55, 402, 0.07, 2.5, false, Vector3.ONE, FastNoiseLite.TYPE_PERLIN)
		"awning_charcoal":
			mat = _make_pbr_mat(mat_key, Color(0.21, 0.23, 0.25), Color(0.16, 0.18, 0.20), 0.72, 0.28, 403, 0.08, 3.0, false, Vector3.ONE, FastNoiseLite.TYPE_PERLIN)
		"awning_terracotta":
			mat = _make_pbr_mat(mat_key, Color(0.54, 0.25, 0.18), Color(0.44, 0.19, 0.14), 0.78, 0.04, 404, 0.06, 2.5, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)
		"awning_forest":
			mat = _make_pbr_mat(mat_key, Color(0.15, 0.30, 0.20), Color(0.11, 0.23, 0.15), 0.78, 0.04, 405, 0.06, 2.5, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)
		"awning_slate":
			mat = _make_pbr_mat(mat_key, Color(0.28, 0.32, 0.36), Color(0.22, 0.25, 0.29), 0.74, 0.15, 406, 0.06, 2.5, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)
		"awning_burgundy":
			mat = _make_pbr_mat(mat_key, Color(0.42, 0.14, 0.16), Color(0.34, 0.10, 0.12), 0.78, 0.04, 407, 0.06, 2.5, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)
		"sign_band_green":
			mat = _make_pbr_mat(mat_key, Color(0.14, 0.36, 0.22), Color(0.10, 0.28, 0.17), 0.72, 0.05, 501, 0.04, 2.0, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)
		"sign_band_ochre":
			mat = _make_pbr_mat(mat_key, Color(0.74, 0.51, 0.16), Color(0.64, 0.42, 0.12), 0.72, 0.05, 502, 0.04, 2.0, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)
		"sign_band_burgundy":
			mat = _make_pbr_mat(mat_key, Color(0.46, 0.15, 0.16), Color(0.37, 0.11, 0.12), 0.72, 0.05, 503, 0.04, 2.0, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)
		"sign_band_navy":
			mat = _make_pbr_mat(mat_key, Color(0.15, 0.23, 0.36), Color(0.11, 0.18, 0.29), 0.72, 0.05, 504, 0.04, 2.0, false, Vector3.ONE, FastNoiseLite.TYPE_SIMPLEX)

		# --- Reflective & Tinted Architectural Glass ---
		"glass_curtain_blue":
			mat = _make_glass_mat(mat_key, Color(0.11, 0.19, 0.24), Color(0.07, 0.13, 0.18), 0.18, 0.48, 601)
		"glass_curtain_bronze":
			mat = _make_glass_mat(mat_key, Color(0.17, 0.15, 0.12), Color(0.11, 0.09, 0.07), 0.20, 0.45, 602)
		"glass_shopfront":
			mat = _make_glass_mat(mat_key, Color(0.08, 0.11, 0.14), Color(0.05, 0.08, 0.10), 0.18, 0.40, 603)
		"glass_window":
			mat = _make_glass_mat(mat_key, Color(0.09, 0.13, 0.16), Color(0.06, 0.09, 0.12), 0.24, 0.35, 604)
		"glass_window_warm":
			mat = _make_glass_mat(mat_key, Color(0.13, 0.14, 0.13), Color(0.08, 0.09, 0.08), 0.24, 0.36, 605)

		# --- Enterable Alcove Warm Backlit Interior Strip ---
		"alcove_light_warm":
			mat = StandardMaterial3D.new()
			mat.resource_name = "V5CBD_alcove_light_warm"
			mat.albedo_color = Color(0.95, 0.88, 0.72)
			mat.roughness = 0.45
			mat.emission_enabled = true
			mat.emission = Color(0.96, 0.84, 0.62)
			mat.emission_energy_multiplier = 0.85

		# --- Rooftops, HVAC & Water Tanks ---
		"roof_flat_gravel":
			mat = _make_pbr_mat(mat_key, Color(0.40, 0.39, 0.36), Color(0.30, 0.29, 0.27), 0.92, 0.0, 701, 0.16, 6.0, true, Vector3(0.40, 0.40, 0.40), FastNoiseLite.TYPE_CELLULAR)
		"hvac_metal":
			mat = _make_pbr_mat(mat_key, Color(0.50, 0.52, 0.53), Color(0.39, 0.41, 0.42), 0.64, 0.45, 702, 0.12, 5.5, false, Vector3.ONE, FastNoiseLite.TYPE_CELLULAR)
		"water_tank_steel":
			mat = _make_pbr_mat(mat_key, Color(0.48, 0.52, 0.54), Color(0.36, 0.40, 0.42), 0.60, 0.48, 703, 0.10, 4.5, false, Vector3.ONE, FastNoiseLite.TYPE_PERLIN)

		_:
			mat = _make_pbr_mat(mat_key, Color(0.74, 0.69, 0.60), Color(0.64, 0.59, 0.50), 0.84, 0.0, 999, 0.06, 4.0, true, Vector3(0.35, 0.35, 0.35), FastNoiseLite.TYPE_SIMPLEX)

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
	mat.resource_name = "V5CBD_%s" % mat_name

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
	mat.resource_name = "V5CBD_%s" % mat_name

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
	mat.metallic_specular = 0.44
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


static func _is_polygon_convex(poly: PackedVector2Array) -> bool:
	var n: int = poly.size()
	if n < 3:
		return false
	var sign_dir: float = 0.0
	for i: int in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var c: Vector2 = poly[(i + 2) % n]
		var cross_z: float = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)
		if absf(cross_z) < 1e-4:
			continue
		if sign_dir == 0.0:
			sign_dir = signf(cross_z)
		elif signf(cross_z) != sign_dir:
			return false
	return true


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

	if half_v > half_u:
		u = v
		v = Vector2(-u.y, u.x)
		var tmp_h: float = half_u
		half_u = half_v
		half_v = tmp_h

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


static func _sanitize_node_name(raw: String) -> String:
	var out: String = ""
	for i: int in mini(raw.length(), 28):
		var c: int = raw.unicode_at(i)
		var is_alnum: bool = (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
		out += raw.substr(i, 1) if is_alnum else "_"
	return out.strip_edges()


static func _hash_building_seed(centroid: Vector2, idx: int, district_id: String) -> int:
	var h: int = int(round(centroid.x * 13.0)) * 73856093 ^ int(round(centroid.y * 17.0)) * 19349663 ^ (idx * 83492791)
	for ch_i: int in district_id.length():
		h = (h * 31 + district_id.unicode_at(ch_i)) & 0x7FFFFFFF
	return abs(h)


static func _hash_float(b_seed: int, salt: int) -> float:
	var x: int = ((b_seed ^ (salt * 2654435761)) * 2246822519) & 0x7FFFFFFF
	return float(x % 10000) / 10000.0

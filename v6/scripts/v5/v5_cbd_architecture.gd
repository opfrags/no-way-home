class_name V5CBDArchitecture
extends Node3D
## =============================================================================
## No Way Home (V5) — Authentic Harare Zimbabwean CBD Architecture Builder
## -----------------------------------------------------------------------------
## Builds ALL real OSM Harare CBD buildings across cbd_core.json,
## cbd_frontages.json, and eastgate_fourth.json as genuine, unmistakably
## Zimbabwean Harare CBD architecture (zero generic dark-grey office clones):
##   1. Harare 2–4 Storey Verandah Shopfronts (~35%):
##      Warm cream / buff / ochre / terracotta plaster or colonial red-brick
##      facades, bright crisp white cantilevered concrete street verandahs
##      (+1.60m overhang, road-clamped) with slim white support columns & bold
##      retail fascia signboard strips, recessed shopfronts, and pitched
##      corrugated-iron or crisp white-coped parapet roofs.
##   2. Harare Mid-Century Modernist Brise-Soleil Office Blocks (~30%):
##      Warm sand-beige / pale cream travertine precast concrete with deep
##      projecting horizontal concrete sun-hoods (+0.68m) & projecting vertical
##      brise-soleil fins (+0.50m), recessed bronze/teal tinted glass, covered
##      ground-floor arcades, and rooftop lift-motor rooms + cylindrical water
##      tanks.
##   3. Zimbabwe Heritage Colonial Brick & Sandstone Commercial Blocks (~20%):
##      Rich red-brown Zimbabwe face-brick with cream sandstone stringcourses,
##      tall recessed white-framed window bays, projecting white cornices, and
##      pitched terracotta-red roofs.
##   4. Contemporary Harare Reflective Glass & Cream-Granite Towers (~15%):
##      Warm cream / honey-tan Zimbabwe granite spandrel bands & structural
##      columns with sky-blue or warm bronze reflective curtain glass.
##   - Perimeter yard walls & sanitary lane masonry/palisade fences around
##     eligible low-rise rear courtyards (road-cleared).
##   - Strict exclusion of ALL 30 custom Blender Harare landmarks (18 existing
##     + 12 new real Harare buildings with +4.0m tight bounding boxes),
##     Africa Unity Square, and every OSM road carriageway.
## =============================================================================

# --- HarareGeo Coordinate Contract --------------------------------------------
const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0

# --- World & Geometry Constants -----------------------------------------------
const WORLD_CLIP_MIN_XZ: float = -1280.0
const WORLD_CLIP_MAX_XZ: float = 1280.0
const PLINTH_BELOW_GRADE_M: float = 0.50
const PLINTH_ABOVE_BASE_M: float = 0.45
const PLINTH_FLARE_M: float = 0.08
const GROUND_FLOOR_H_M: float = 4.20
const STOREY_H_M: float = 3.55
const VERANDAH_OVERHANG_M: float = 1.60
const ARCADE_OVERHANG_M: float = 1.10
const CANOPY_OVERHANG_M: float = 0.85
const BRISE_LEDGE_OVERHANG_M: float = 0.68
const BRISE_FIN_DEPTH_M: float = 0.50
const COLONIAL_STRINGCOURSE_M: float = 0.34
const LEDGE_OVERHANG_M: float = 0.30
const WINDOW_RECESS_M: float = 0.22
const SHOP_RECESS_M: float = 0.28
const PARAPET_H_M: float = 0.90
const PARAPET_THICK_M: float = 0.35
const DEFAULT_CHUNK_SIZE_M: float = 200.0
const DEFAULT_VISIBILITY_RANGE_M: float = 1400.0
const MIN_FOOTPRINT_AREA_M2: float = 8.0
const MAX_MITER_RATIO: float = 1.60
const NOISE_TEX_SIZE: int = 256
const WALL_COLLIDER_THICKNESS_M: float = 0.65
const COLLIDER_INSET_SCALE: float = 0.94
const ALCOVE_RECESSED_DEPTH_M: float = 2.15
const ALCOVE_OPENING_MIN_W_M: float = 3.0
const ALCOVE_OPENING_MAX_W_M: float = 4.2

# --- Authentic Harare CBD Typology Profiles -----------------------------------
const PROFILE_HARARE_VERANDAH: String = "harare_verandah_shopfront"
const PROFILE_HARARE_MODERNIST: String = "harare_modernist_brise_soleil"
const PROFILE_HARARE_COLONIAL_BRICK: String = "harare_colonial_brick_sandstone"
const PROFILE_HARARE_GRANITE_TOWER: String = "harare_cream_granite_tower"

# --- Legacy Profile Constants (Preserved for Cross-Script Compatibility) ------
const PROFILE_CONSTRUCTION_HOUSE: String = "construction_house"
const PROFILE_SOUTHAMPTON_LIFE: String = "southampton_life_centre"
const PROFILE_CENTURY_TOWERS: String = "century_towers"
const PROFILE_LINQUENDA_HOUSE: String = "linquenda_house"
const PROFILE_NSSA_HOUSE: String = "nssa_house"
const PROFILE_KOPJE_PLAZA: String = "kopje_plaza"
const PROFILE_CABS_CENTRE: String = "cabs_centre"
const PROFILE_CBD_SANDSTONE: String = "harare_verandah_shopfront"
const PROFILE_CBD_TERRACOTTA: String = "harare_verandah_shopfront"
const PROFILE_CBD_MODERNIST: String = "harare_modernist_brise_soleil"
const PROFILE_CBD_GLASS_TOWER: String = "harare_cream_granite_tower"
const PROFILE_CBD_BRICK_HERITAGE: String = "harare_colonial_brick_sandstone"

# --- Default Harare CBD OSM Datasets ------------------------------------------
const DEFAULT_CBD_OSM_FILES: Array[Array] = [
	["res://data/osm/cbd_core.json", "cbd_core"],
	["res://data/osm/cbd_frontages.json", "cbd_frontages"],
	["res://data/osm/eastgate_fourth.json", "eastgate_fourth"],
]

# --- CC0 1K PBR Facade Texture Paths ------------------------------------------
const TEX_SANDSTONE_DIR: String = "res://assets/textures/pbr/facades/sandstone"
const TEX_BRICK_DIR: String = "res://assets/textures/pbr/facades/brick_terracotta"
const TEX_CONCRETE_DIR: String = "res://assets/textures/pbr/facades/modern_concrete"
const TEX_ROOF_DIR: String = "res://assets/textures/pbr/facades/roof_concrete"

const HARARE_FACADE_TEX_OFFICE: String = "res://assets/textures/pbr/facades/modern_concrete"
const HARARE_FACADE_TEX_RETAIL: String = "res://assets/textures/pbr/facades/sandstone"
const HARARE_FACADE_TEX_INDUSTRIAL: String = "res://assets/textures/pbr/facades/brick_terracotta"
const HARARE_FACADE_TEX_RESIDENTIAL: String = "res://assets/textures/pbr/facades/sandstone"

# --- Road Half-Width Clearance Table (matches V5CBDRoads + canopy safety) -----
const ROAD_CLEARANCE_HALF_WIDTH: Dictionary = {
	"motorway": 8.0,
	"trunk": 7.4,
	"trunk_link": 5.4,
	"primary": 6.6,
	"secondary": 5.7,
	"secondary_link": 4.8,
	"tertiary": 5.0,
	"residential": 4.2,
	"unclassified": 3.9,
}

# --- All 34 Real GLB Harare CBD Landmarks (Excluded by Keyword) ---------------
const HERO_LANDMARK_KEYWORDS: PackedStringArray = [
	# Original 18 Landmarks
	"reserve bank of zimbabwe",
	"rbz tower",
	"joina city",
	"harare main post office",
	"main post office",
	"century mall",
	"eastgate",
	"first street mall",
	"fourth street rank",
	"fourth street terminus",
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
	"anglican cathedral",
	"cathedral of st mary",
	"st mary and all saints",
	"dominican",
	"convent",
	"st. dominic",
	"st dominic",
	"dominic's convent",
	"zb life",
	"herald",
	"zimpapers",
	"harvest house",
	# 12 New Custom Blender Real Harare Landmarks (Total = 30)
	"cabs centre",
	"construction house",
	"foodworld",
	"first capital bank",
	"southampton life",
	"southampton house",
	"angwa city",
	"batanai gardens",
	"munhumutapa",
	"kaguvi building",
	"zimre centre",
	"social security centre",
	"nssa house",
	"linquenda house",
	"regal star house",
	# 4 Wave-9 Joina City Precinct Hero Landmarks (Total = 34)
	"harare town house",
	"town house",
	"first mutual",
	"99 jason moyo",
	"jason moyo verandah",
	"julius nyerere commercial",
]

# --- All 34 Hero GLB Landmarks + Africa Unity Square Tight Exclusion Boxes ----
# Each box matches the exact world XZ footprint of its custom GLB + 4.0m margin
# (and Africa Unity Square park is strictly its 52m x 52m square around (31.79, 33.17),
# preserving neighboring real OSM buildings across adjacent streets).
const HERO_LANDMARK_EXCLUSIONS: Array[Dictionary] = [
	# Original 18 Landmarks + Africa Unity Square
	{"id": "rbz_tower", "center": Vector2(-290.46, -336.34), "half": Vector2(41.0, 34.0)},
	{"id": "joina_city_tower", "center": Vector2(-519.20, 289.00), "half": Vector2(39.7, 31.9)},
	{"id": "harare_main_post_office", "center": Vector2(-520.54, 192.65), "half": Vector2(22.4, 31.3)},
	{"id": "century_mall_harare", "center": Vector2(-610.45, -179.16), "half": Vector2(22.8, 19.9)},
	{"id": "eastgate_biomimetic_centre", "center": Vector2(54.60, 248.48), "half": Vector2(44.0, 33.0)},
	{"id": "first_street_mall_canopy", "center": Vector2(-307.32, 22.11), "half": Vector2(18.1, 29.5)},
	{"id": "fourth_street_kombi_rank", "center": Vector2(385.17, -20.06), "half": Vector2(32.8, 23.1)},
	{"id": "africa_unity_square_park", "center": Vector2(31.79, 33.17), "half": Vector2(26.0, 26.0)},
	{"id": "karigamombe_centre", "center": Vector2(-457.87, -199.13), "half": Vector2(29.0, 23.0)},
	{"id": "fidelity_life_tower", "center": Vector2(-594.69, 11.32), "half": Vector2(27.0, 22.0)},
	{"id": "meikles_hotel", "center": Vector2(58.40, 129.74), "half": Vector2(35.0, 28.0)},
	{"id": "old_mutual_centre", "center": Vector2(137.97, 21.26), "half": Vector2(31.0, 28.0)},
	{"id": "parliament_zimbabwe", "center": Vector2(-2.03, -127.74), "half": Vector2(35.0, 22.0)},
	{"id": "anglican_cathedral_harare", "center": Vector2(-99.65, -118.79), "half": Vector2(32.0, 28.0)},
	{"id": "dominican_convent_harare", "center": Vector2(-35.02, -184.08), "half": Vector2(36.0, 32.4)},
	{"id": "zb_life_towers", "center": Vector2(-31.85, 177.63), "half": Vector2(21.1, 19.1)},
	{"id": "herald_house", "center": Vector2(-144.84, 71.59), "half": Vector2(21.0, 17.0)},
	{"id": "harvest_house", "center": Vector2(-235.00, -55.00), "half": Vector2(21.0, 16.5)},
	# 12 New Custom Blender Real Harare Landmarks (OSM footprint half + 4.0m margin)
	{"id": "cabs_centre_harare", "center": Vector2(-132.11, 109.61), "half": Vector2(25.3, 20.9)},
	{"id": "construction_house_harare", "center": Vector2(-771.06, 258.15), "half": Vector2(20.7, 14.9)},
	{"id": "first_capital_foodworld_block", "center": Vector2(-423.68, 241.28), "half": Vector2(28.6, 17.2)},
	{"id": "southampton_life_centre", "center": Vector2(-107.33, 168.27), "half": Vector2(30.0, 22.0)},
	{"id": "angwa_city_harare", "center": Vector2(-506.13, -32.06), "half": Vector2(20.5, 19.6)},
	{"id": "batanai_gardens_harare", "center": Vector2(-216.11, 194.55), "half": Vector2(18.0, 21.1)},
	{"id": "munhumutapa_building", "center": Vector2(45.91, -421.01), "half": Vector2(27.0, 16.2)},
	{"id": "kaguvi_building", "center": Vector2(194.53, -614.77), "half": Vector2(47.8, 23.8)},
	{"id": "zimre_centre_harare", "center": Vector2(-720.45, -85.94), "half": Vector2(21.7, 30.9)},
	{"id": "nssa_house_harare", "center": Vector2(-277.91, -488.82), "half": Vector2(32.4, 35.9)},
	{"id": "linquenda_house_harare", "center": Vector2(-168.02, -25.30), "half": Vector2(24.0, 20.0)},
	{"id": "regal_star_house", "center": Vector2(-245.16, 85.19), "half": Vector2(15.6, 15.2)},
	# 4 Wave-9 Joina City Precinct Hero Landmarks (OSM footprint half + 4.0m margin)
	{"id": "harare_town_house", "center": Vector2(-532.50, 108.00), "half": Vector2(18.0, 18.0)},
	{"id": "first_mutual_99_jason_moyo", "center": Vector2(-385.71, 173.52), "half": Vector2(17.6, 22.8)},
	{"id": "jason_moyo_verandah_arcade", "center": Vector2(-615.50, 212.00), "half": Vector2(17.5, 19.0)},
	{"id": "julius_nyerere_commercial_block", "center": Vector2(-619.07, 380.74), "half": Vector2(21.5, 22.5)},
]

const RETAIL_ALCOVE_KINDS: PackedStringArray = [
	"retail",
	"commercial",
	"mall",
	"shop",
	"supermarket",
	"bank",
	"yes",
]

# --- Exported Configuration ---------------------------------------------------
@export var enable_procedural_filler_buildings: bool = true
@export var auto_build_on_ready: bool = false
@export var cbd_osm_json_path: String = "res://data/osm/cbd_core.json"
@export var chunk_size_m: float = DEFAULT_CHUNK_SIZE_M
@export var visibility_range_m: float = DEFAULT_VISIBILITY_RANGE_M
@export var add_collision: bool = true
@export var cast_shadows: bool = true
@export var skip_hero_landmarks: bool = true
@export var deduplicate_across_districts: bool = true

static var _shared_material_cache: Dictionary = {}
static var _shared_texture_cache: Dictionary = {}

var _built_chunks: Array[Node3D] = []
var _built_centroid_keys: Dictionary = {}
var _custom_hero_exclusions: Array[Dictionary] = []
var _road_grid: Dictionary = {}
var _roads_loaded_files: Dictionary = {}
var _total_buildings: int = 0
var _total_collider_bodies: int = 0
var _total_collider_shapes: int = 0
var _total_excluded_hero: int = 0
var _total_excluded_road: int = 0
var _total_deduped: int = 0
var _total_surfaces: int = 0
var _total_yard_walls: int = 0
var _profile_counts: Dictionary = {}
var _building_index: Array[Dictionary] = []
var _last_report: Dictionary = {
	"ok": true,
	"filler_buildings_disabled": false,
	"building_count": 0,
	"collider_body_count": 0,
	"collider_shape_count": 0,
	"chunk_count": 0,
}


func _ready() -> void:
	if auto_build_on_ready:
		build_architecture(self)


# =============================================================================
# PUBLIC API — COORDINATE HELPERS, HERO EXCLUSION & TYPOLOGY CLASSIFICATION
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
	# Do not widen an already-calibrated tight built-in landmark box with a legacy circular radius.
	var existing: Dictionary = is_in_hero_landmark_exclusion(center_xz)
	if bool(existing.get("excluded", false)):
		return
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


static func _point_in_zone(pt: Vector2, zone: Dictionary) -> bool:
	var zc: Vector2 = zone["center"] as Vector2
	if zone.has("half"):
		var zh: Vector2 = zone["half"] as Vector2
		return absf(pt.x - zc.x) <= zh.x and absf(pt.y - zc.y) <= zh.y
	if zone.has("radius"):
		var zr: float = float(zone["radius"])
		return pt.distance_squared_to(zc) <= zr * zr
	return false


static func _polygon_overlaps_box(poly_xz: PackedVector2Array, center: Vector2, half: Vector2) -> bool:
	var n: int = poly_xz.size()
	if n < 3:
		return false
	var bmin_x: float = center.x - half.x
	var bmax_x: float = center.x + half.x
	var bmin_z: float = center.y - half.y
	var bmax_z: float = center.y + half.y

	var pmin_x: float = poly_xz[0].x
	var pmax_x: float = pmin_x
	var pmin_z: float = poly_xz[0].y
	var pmax_z: float = pmin_z
	for pt: Vector2 in poly_xz:
		pmin_x = minf(pmin_x, pt.x)
		pmax_x = maxf(pmax_x, pt.x)
		pmin_z = minf(pmin_z, pt.y)
		pmax_z = maxf(pmax_z, pt.y)
	if pmax_x < bmin_x or pmin_x > bmax_x or pmax_z < bmin_z or pmin_z > bmax_z:
		return false

	var box_pts: Array[Vector2] = [
		center,
		Vector2(bmin_x, bmin_z),
		Vector2(bmax_x, bmin_z),
		Vector2(bmax_x, bmax_z),
		Vector2(bmin_x, bmax_z),
	]
	for bp: Vector2 in box_pts:
		if Geometry2D.is_point_in_polygon(bp, poly_xz):
			return true

	var b0 := Vector2(bmin_x, bmin_z)
	var b1 := Vector2(bmax_x, bmin_z)
	var b2 := Vector2(bmax_x, bmax_z)
	var b3 := Vector2(bmin_x, bmax_z)
	var box_edges: Array[Array] = [[b0, b1], [b1, b2], [b2, b3], [b3, b0]]
	for i: int in range(n):
		var pa: Vector2 = poly_xz[i]
		var pb: Vector2 = poly_xz[(i + 1) % n]
		for be: Array in box_edges:
			var hit: Variant = Geometry2D.segment_intersects_segment(pa, pb, be[0] as Vector2, be[1] as Vector2)
			if hit is Vector2:
				return true
	return false


static func is_in_hero_landmark_exclusion(centroid_xz: Vector2, extra_exclusions: Array = []) -> Dictionary:
	for zone: Dictionary in HERO_LANDMARK_EXCLUSIONS:
		if _point_in_zone(centroid_xz, zone):
			return {"excluded": true, "reason": "footprint_box", "landmark_id": str(zone["id"])}
	for ez_v: Variant in extra_exclusions:
		if not (ez_v is Dictionary):
			continue
		var ez: Dictionary = ez_v as Dictionary
		if not ez.has("center"):
			continue
		if _point_in_zone(centroid_xz, ez):
			return {"excluded": true, "reason": "custom_footprint", "landmark_id": str(ez.get("id", "custom_hero"))}
	return {"excluded": false, "reason": "", "landmark_id": ""}


static func is_polygon_in_hero_exclusion(poly_xz: PackedVector2Array, centroid_xz: Vector2, extra_exclusions: Array = []) -> Dictionary:
	var c_check: Dictionary = is_in_hero_landmark_exclusion(centroid_xz, extra_exclusions)
	if bool(c_check["excluded"]):
		return c_check
	for pt: Vector2 in poly_xz:
		var v_check: Dictionary = is_in_hero_landmark_exclusion(pt, extra_exclusions)
		if bool(v_check["excluded"]):
			return v_check
	for zone: Dictionary in HERO_LANDMARK_EXCLUSIONS:
		if zone.has("half"):
			if _polygon_overlaps_box(poly_xz, zone["center"] as Vector2, zone["half"] as Vector2):
				return {"excluded": true, "reason": "footprint_box_overlap", "landmark_id": str(zone["id"])}
	return {"excluded": false, "reason": "", "landmark_id": ""}


static func is_hero_landmark_building(bname: String, centroid_xz: Vector2, extra_exclusions: Array = []) -> bool:
	if is_hero_landmark_name(bname):
		return true
	var check: Dictionary = is_in_hero_landmark_exclusion(centroid_xz, extra_exclusions)
	return bool(check["excluded"])


## Classifies every real Harare CBD OSM building into the 4 authentic Zimbabwean
## Harare CBD typologies:
##   ~35% Harare 2–4 Storey Verandah Shopfronts
##   ~30% Harare Mid-Century Modernist Brise-Soleil Office Blocks
##   ~20% Zimbabwe Heritage Colonial Brick & Sandstone Commercial Blocks
##   ~15% Contemporary Harare Reflective Glass & Cream-Granite Towers
static func classify_cbd_profile(building_data: Dictionary, footprint_area: float, b_seed: int) -> String:
	var kind: String = str(building_data.get("kind", building_data.get("building", ""))).strip_edges().to_lower()
	var m: int = posmod(b_seed, 100)

	# Retail / shop / small footprints strongly lean toward Harare Verandah Shopfronts & Heritage Brick
	if kind == "retail" or kind == "shop" or kind == "supermarket" or footprint_area < 160.0:
		if m < 58:
			return PROFILE_HARARE_VERANDAH
		elif m < 82:
			return PROFILE_HARARE_COLONIAL_BRICK
		elif m < 95:
			return PROFILE_HARARE_MODERNIST
		return PROFILE_HARARE_GRANITE_TOWER

	# Larger office / bank / hotel / commercial footprints lean toward Brise-Soleil & Cream-Granite Towers
	if kind == "office" or kind == "bank" or kind == "hotel" or footprint_area >= 560.0:
		if m < 18:
			return PROFILE_HARARE_VERANDAH
		elif m < 58:
			return PROFILE_HARARE_MODERNIST
		elif m < 74:
			return PROFILE_HARARE_COLONIAL_BRICK
		return PROFILE_HARARE_GRANITE_TOWER

	# Balanced CBD core fabric: 35% Verandah / 30% Modernist Brise-Soleil / 20% Colonial Brick / 15% Granite Tower
	if m < 35:
		return PROFILE_HARARE_VERANDAH
	elif m < 65:
		return PROFILE_HARARE_MODERNIST
	elif m < 85:
		return PROFILE_HARARE_COLONIAL_BRICK
	return PROFILE_HARARE_GRANITE_TOWER


static func compute_cbd_height(profile: String, building_data: Dictionary, area: float, b_seed: int) -> float:
	var levels_str: String = str(building_data.get("levels", building_data.get("building:levels", ""))).strip_edges()
	var levels: int = int(levels_str)
	if levels > 0:
		var clamped_lvls: int = clampi(levels, 2, 14)
		return GROUND_FLOOR_H_M + float(clamped_lvls - 1) * STOREY_H_M

	var kind: String = str(building_data.get("kind", building_data.get("building", ""))).strip_edges().to_lower()
	var min_lvls: int = 2
	var max_lvls: int = 4

	match profile:
		PROFILE_HARARE_VERANDAH:
			min_lvls = 2
			max_lvls = 4
		PROFILE_HARARE_COLONIAL_BRICK:
			min_lvls = 2
			max_lvls = 5
		PROFILE_HARARE_MODERNIST, PROFILE_SOUTHAMPTON_LIFE, PROFILE_CONSTRUCTION_HOUSE:
			min_lvls = 4
			max_lvls = 8
		PROFILE_HARARE_GRANITE_TOWER, PROFILE_CABS_CENTRE, PROFILE_NSSA_HOUSE, PROFILE_CENTURY_TOWERS:
			min_lvls = 6
			max_lvls = 11
		_:
			if area >= 550.0 or kind == "office" or kind == "commercial":
				min_lvls = 3
				max_lvls = 7
			elif area <= 110.0:
				min_lvls = 2
				max_lvls = 3

	var span: int = maxi(1, max_lvls - min_lvls + 1)
	var chosen_lvls: int = min_lvls + posmod(b_seed * 7 + 3, span)
	return GROUND_FLOOR_H_M + float(chosen_lvls - 1) * STOREY_H_M


static func compute_zone_adjusted_height(profile: String, building_data: Dictionary, area: float, centroid_xz: Vector2, b_seed: int) -> float:
	var levels_str: String = str(building_data.get("levels", building_data.get("building:levels", ""))).strip_edges()
	if int(levels_str) > 0:
		return compute_cbd_height(profile, building_data, area, b_seed)
	var base_h: float = compute_cbd_height(profile, building_data, area, b_seed)
	# Verandah shopfronts stay authentic 2-4 storeys even in the core!
	if profile == PROFILE_HARARE_VERANDAH:
		return clampf(base_h, GROUND_FLOOR_H_M + STOREY_H_M, GROUND_FLOOR_H_M + 3.0 * STOREY_H_M)
	# Core CBD zone around Joina City / First St / Jason Moyo / Samora Machel gets taller 5-11 storey office blocks
	var dist_core: float = centroid_xz.distance_to(Vector2(-320.0, 50.0))
	var dist_joina: float = centroid_xz.distance_to(Vector2(-519.2, 289.0))
	var in_high_core: bool = dist_core <= 420.0 or dist_joina <= 260.0
	if in_high_core and area >= 240.0 and (profile == PROFILE_HARARE_MODERNIST or profile == PROFILE_HARARE_GRANITE_TOWER):
		var bonus_lvls: int = 1 + posmod(b_seed, 3)
		return clampf(base_h + float(bonus_lvls) * STOREY_H_M, GROUND_FLOOR_H_M + 2.0 * STOREY_H_M, GROUND_FLOOR_H_M + 11.0 * STOREY_H_M)
	if centroid_xz.y < -520.0:
		return clampf(base_h, GROUND_FLOOR_H_M + STOREY_H_M, GROUND_FLOOR_H_M + 4.0 * STOREY_H_M)
	return base_h


# =============================================================================
# PUBLIC API — ARCHITECTURE BUILDERS
# =============================================================================

func build_architecture(parent: Node3D = null, terrain_grounder: Variant = null, opts: Dictionary = {}) -> Dictionary:
	return build_all_harare_cbd_districts(parent, terrain_grounder, opts)


func build_cbd_architecture(parent: Node3D = null, terrain_grounder: Variant = null, opts: Dictionary = {}) -> Dictionary:
	return build_all_harare_cbd_districts(parent, terrain_grounder, opts)


func setup(parent: Node3D = null, terrain_grounder: Variant = null, opts: Dictionary = {}) -> Dictionary:
	return build_all_harare_cbd_districts(parent, terrain_grounder, opts)


func build(parent: Node3D = null, terrain_grounder: Variant = null, opts: Dictionary = {}) -> Dictionary:
	return build_all_harare_cbd_districts(parent, terrain_grounder, opts)


func build_all_harare_cbd_districts(
	parent: Node3D = null,
	terrain_grounder: Variant = null,
	opts: Dictionary = {}
) -> Dictionary:
	if not enable_procedural_filler_buildings:
		return _clear_all("harare_cbd_all")
	var target_parent: Node3D = parent if is_instance_valid(parent) else self
	_clear_all("harare_cbd_all")

	# Pre-index all OSM roads across all 3 CBD datasets before placing any building
	for entry: Array in DEFAULT_CBD_OSM_FILES:
		var p: String = str(entry[0])
		if FileAccess.file_exists(p):
			_index_roads_from_osm_file(p)

	for entry: Array in DEFAULT_CBD_OSM_FILES:
		var path: String = str(entry[0])
		var did: String = str(entry[1])
		if FileAccess.file_exists(path):
			build_district_from_osm_file(target_parent, path, did, terrain_grounder, opts)

	_last_report = _make_cumulative_report("harare_cbd_all")
	return _last_report


func build_district_from_osm_file(
	parent: Node3D,
	osm_json_path: String,
	district_id: String = "cbd_core",
	terrain_grounder: Variant = null,
	opts: Dictionary = {}
) -> Dictionary:
	if not enable_procedural_filler_buildings:
		return _make_cumulative_report(district_id)
	if not FileAccess.file_exists(osm_json_path):
		return _make_cumulative_report(district_id)

	var text: String = FileAccess.get_file_as_string(osm_json_path)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return _make_cumulative_report(district_id)

	var data: Dictionary = parsed as Dictionary
	if not _roads_loaded_files.has(osm_json_path):
		_index_roads_array(data.get("roads", []) as Array)
		_roads_loaded_files[osm_json_path] = true

	var buildings: Array = data.get("buildings", []) as Array
	return build_district_buildings(parent, buildings, district_id, terrain_grounder, opts)


func build_district_buildings(
	parent: Node3D,
	buildings: Array,
	district_id: String = "cbd_core",
	terrain_grounder: Variant = null,
	_opts: Dictionary = {}
) -> Dictionary:
	if not enable_procedural_filler_buildings:
		return _make_cumulative_report(district_id)

	var target_parent: Node3D = parent if is_instance_valid(parent) else self
	var csize: float = maxf(chunk_size_m, 50.0)

	var chunk_buckets: Dictionary = {}
	var district_built: int = 0

	for b_idx: int in range(buildings.size()):
		var b_v: Variant = buildings[b_idx]
		if not (b_v is Dictionary):
			continue
		var b: Dictionary = b_v as Dictionary
		var raw_pts: Array = b.get("pts", []) as Array
		if raw_pts.size() < 3:
			continue

		var poly_xz: PackedVector2Array = _clean_polygon_cw(osm_pts_to_xz(raw_pts))
		if poly_xz.size() < 3:
			continue

		var area: float = _polygon_area_abs(poly_xz)
		if area < MIN_FOOTPRINT_AREA_M2:
			continue

		var centroid: Vector2 = _polygon_centroid(poly_xz)
		if centroid.x < WORLD_CLIP_MIN_XZ or centroid.x > WORLD_CLIP_MAX_XZ or centroid.y < WORLD_CLIP_MIN_XZ or centroid.y > WORLD_CLIP_MAX_XZ:
			continue

		# Deduplicate across overlapping OSM files
		if deduplicate_across_districts:
			var dkey: String = "%d_%d" % [int(round(centroid.x / 3.0)), int(round(centroid.y / 3.0))]
			if _built_centroid_keys.has(dkey):
				_total_deduped += 1
				continue
			_built_centroid_keys[dkey] = true

		# Strict 30-Landmark & Africa Unity Square exclusion
		var bname: String = str(b.get("name", ""))
		if skip_hero_landmarks:
			if is_hero_landmark_name(bname):
				_total_excluded_hero += 1
				continue
			var hcheck: Dictionary = is_polygon_in_hero_exclusion(poly_xz, centroid, _custom_hero_exclusions)
			if bool(hcheck["excluded"]):
				_total_excluded_hero += 1
				continue

		# Strict OSM Road carriageway clearance check
		if _polygon_hits_road(poly_xz, centroid):
			_total_excluded_road += 1
			continue

		var b_seed: int = absi(int(round(centroid.x * 13.0)) * 73856093 ^ int(round(centroid.y * 17.0)) * 19349663)
		var profile: String = classify_cbd_profile(b, area, b_seed)
		var height: float = compute_zone_adjusted_height(profile, b, area, centroid, b_seed)
		var base_y: float = _sample_ground_y(terrain_grounder, centroid.x, centroid.y)

		# Compute road-safe overhang for verandah / arcade canopies
		var target_overhang: float = VERANDAH_OVERHANG_M if profile == PROFILE_HARARE_VERANDAH else ARCADE_OVERHANG_M
		var safe_overhang: float = _compute_road_safe_overhang(poly_xz, centroid, target_overhang)

		var cx_idx: int = int(floor(centroid.x / csize))
		var cz_idx: int = int(floor(centroid.y / csize))
		var chunk_key: String = "%s_%d_%d" % [district_id, cx_idx, cz_idx]
		if not chunk_buckets.has(chunk_key):
			var chunk_origin := Vector2((float(cx_idx) + 0.5) * csize, (float(cz_idx) + 0.5) * csize)
			chunk_buckets[chunk_key] = {
				"origin": chunk_origin,
				"surfaces": {},
				"colliders": [],
			}

		var bucket: Dictionary = chunk_buckets[chunk_key] as Dictionary
		var origin: Vector2 = bucket["origin"] as Vector2
		var poly_local: PackedVector2Array = PackedVector2Array()
		for pt: Vector2 in poly_xz:
			poly_local.append(pt - origin)

		build_single_cbd_building(
			bucket["surfaces"] as Dictionary,
			poly_local,
			profile,
			height,
			base_y,
			base_y - PLINTH_BELOW_GRADE_M,
			b_seed,
			false,
			safe_overhang
		)

		# Perimeter Yard Walls & Sanitary Lane Fences around low-rise courtyards
		if height <= GROUND_FLOOR_H_M + 3.1 * STOREY_H_M and area >= 36.0 and area <= 480.0 and posmod(b_seed, 3) != 0:
			if _emit_perimeter_yard_wall(bucket["surfaces"] as Dictionary, poly_local, origin, base_y, b_seed):
				_total_yard_walls += 1

		if add_collision:
			var obb: Dictionary = _compute_polygon_obb(poly_local)
			var obb_sz: Vector2 = (obb["size"] as Vector2) * COLLIDER_INSET_SCALE
			var obb_c_local: Vector2 = obb["center"] as Vector2
			var obb_yaw: float = float(obb["yaw"])
			var obb_rect_world: PackedVector2Array = _make_oriented_rect_cw(obb_c_local + origin, obb_sz, obb_yaw)
			if not _polygon_hits_road(obb_rect_world, obb_c_local + origin):
				(bucket["colliders"] as Array).append({
					"center_xz": obb_c_local,
					"size_xz": obb_sz,
					"yaw": obb_yaw,
					"base_y": base_y,
					"height": height,
				})
			else:
				# Concave/L-shaped building whose OBB overhangs a road: emit exact perimeter wall boxes instead
				var poly_in: PackedVector2Array = _offset_polygon_cw(poly_local, -WALL_COLLIDER_THICKNESS_M * 0.55)
				var pn: int = poly_in.size()
				for ei: int in range(pn):
					var ea: Vector2 = poly_in[ei]
					var eb: Vector2 = poly_in[(ei + 1) % pn]
					var evec: Vector2 = eb - ea
					var elen: float = evec.length()
					if elen < 1.2:
						continue
					var ec: Vector2 = (ea + eb) * 0.5
					var eyaw: float = -atan2(evec.y, evec.x)
					(bucket["colliders"] as Array).append({
						"center_xz": ec,
						"size_xz": Vector2(elen, WALL_COLLIDER_THICKNESS_M),
						"yaw": eyaw,
						"base_y": base_y,
						"height": height,
					})

		district_built += 1
		_total_buildings += 1
		_profile_counts[profile] = int(_profile_counts.get(profile, 0)) + 1
		_building_index.append({
			"centroid": centroid,
			"height": height,
			"profile": profile,
			"district": district_id,
		})

	# Commit each chunk into a single multi-surface MeshInstance3D + StaticBody3D
	for chunk_key: String in chunk_buckets.keys():
		var bucket: Dictionary = chunk_buckets[chunk_key] as Dictionary
		var surfaces: Dictionary = bucket["surfaces"] as Dictionary
		if surfaces.is_empty():
			continue

		var origin: Vector2 = bucket["origin"] as Vector2
		var chunk_node := Node3D.new()
		chunk_node.name = "CBDChunk_%s" % chunk_key
		chunk_node.position = Vector3(origin.x, 0.0, origin.y)

		var arr_mesh := ArrayMesh.new()
		for mat_key: String in surfaces.keys():
			var st: SurfaceTool = surfaces[mat_key] as SurfaceTool
			st.set_material(get_shared_material(mat_key))
			st.commit(arr_mesh)
			_total_surfaces += 1

		var mesh_inst := MeshInstance3D.new()
		mesh_inst.name = "BuildingsMesh"
		mesh_inst.mesh = arr_mesh
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_inst.visibility_range_end = visibility_range_m
		chunk_node.add_child(mesh_inst)

		var colliders: Array = bucket["colliders"] as Array
		if add_collision and not colliders.is_empty():
			var body := StaticBody3D.new()
			body.name = "BuildingsCollision"
			for col_v: Variant in colliders:
				var col: Dictionary = col_v as Dictionary
				var sz: Vector2 = col["size_xz"] as Vector2
				var ch: float = float(col["height"])
				if sz.x < 0.4 or sz.y < 0.4 or ch < 2.0:
					continue
				var cshape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(sz.x, ch, sz.y)
				cshape.shape = box
				var c_xz: Vector2 = col["center_xz"] as Vector2
				cshape.position = Vector3(c_xz.x, float(col["base_y"]) + ch * 0.5, c_xz.y)
				cshape.rotation.y = float(col["yaw"])
				body.add_child(cshape)
				_total_collider_shapes += 1
			chunk_node.add_child(body)
			_total_collider_bodies += 1

		target_parent.add_child(chunk_node)
		_built_chunks.append(chunk_node)

	_last_report = _make_cumulative_report(district_id)
	return _last_report


func build_iconic_landmark_replica(
	profile: String,
	footprint_local: PackedVector2Array,
	height: float = 24.0,
	base_y: float = 0.0,
	b_seed: int = 101
) -> Node3D:
	var root := Node3D.new()
	root.name = "CBDBlock_%s" % profile
	var poly_cw: PackedVector2Array = _clean_polygon_cw(footprint_local)
	if poly_cw.size() < 3:
		return root
	var surfaces: Dictionary = {}
	build_single_cbd_building(surfaces, poly_cw, profile, maxf(height, 10.0), base_y, base_y - PLINTH_BELOW_GRADE_M, b_seed, false)
	var arr_mesh := ArrayMesh.new()
	for mat_key: String in surfaces.keys():
		var st: SurfaceTool = surfaces[mat_key] as SurfaceTool
		st.set_material(get_shared_material(mat_key))
		st.commit(arr_mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = arr_mesh
	root.add_child(mi)
	return root


# =============================================================================
# AUTHENTIC HARARE CBD 4-TYPOLOGY BUILDING GEOMETRY GENERATOR
# =============================================================================

func build_single_cbd_building(
	chunk_surfaces: Dictionary,
	poly_local: PackedVector2Array,
	profile: String,
	height: float,
	base_y: float,
	plinth_bottom_y: float,
	b_seed: int,
	_allow_enterable_alcove: bool = false,
	safe_canopy_overhang: float = -1.0
) -> Dictionary:
	var n: int = poly_local.size()
	if n < 3:
		return {"podium_top_y": base_y, "alcove": {"enabled": false}}

	var typology: String = _normalize_typology(profile)
	var wall_mat_key: String = _pick_wall_material_key(typology, b_seed)
	var glass_mat_key: String = _pick_glass_material_key(typology, b_seed)
	var trim_mat_key: String = _pick_trim_material_key(typology)
	var plinth_mat_key: String = "mat_sandstone_plinth" if (typology == PROFILE_HARARE_COLONIAL_BRICK or typology == PROFILE_HARARE_VERANDAH) else "mat_plinth"

	var st_wall: SurfaceTool = _get_st(chunk_surfaces, wall_mat_key)
	var st_trim: SurfaceTool = _get_st(chunk_surfaces, trim_mat_key)
	var st_white: SurfaceTool = _get_st(chunk_surfaces, "mat_verandah_white")
	var st_plinth: SurfaceTool = _get_st(chunk_surfaces, plinth_mat_key)
	var st_roof: SurfaceTool = _get_st(chunk_surfaces, "mat_roof")
	var st_glass: SurfaceTool = _get_st(chunk_surfaces, glass_mat_key)
	var st_shop: SurfaceTool = _get_st(chunk_surfaces, "mat_shop_glass_warm")
	var st_alum: SurfaceTool = _get_st(chunk_surfaces, "mat_aluminum_mullion")
	var st_coping_bright: SurfaceTool = _get_st(chunk_surfaces, "mat_coping_bright")
	var st_mech: SurfaceTool = _get_st(chunk_surfaces, "mat_rooftop_mech")

	var default_overhang: float = VERANDAH_OVERHANG_M if typology == PROFILE_HARARE_VERANDAH else ARCADE_OVERHANG_M
	var canopy_overhang: float = safe_canopy_overhang if safe_canopy_overhang >= 0.0 else default_overhang
	var ledge_overhang: float = LEDGE_OVERHANG_M
	if typology == PROFILE_HARARE_MODERNIST:
		ledge_overhang = BRISE_LEDGE_OVERHANG_M
	elif typology == PROFILE_HARARE_COLONIAL_BRICK:
		ledge_overhang = COLONIAL_STRINGCOURSE_M

	var poly_plinth: PackedVector2Array = _offset_polygon_cw(poly_local, PLINTH_FLARE_M)
	var poly_canopy: PackedVector2Array = _offset_polygon_cw(poly_local, canopy_overhang)
	var poly_ledge: PackedVector2Array = _offset_polygon_cw(poly_local, ledge_overhang)
	var poly_shop_in: PackedVector2Array = _offset_polygon_cw(poly_local, -SHOP_RECESS_M)
	var poly_win_in: PackedVector2Array = _offset_polygon_cw(poly_local, -WINDOW_RECESS_M)
	var poly_parapet_in: PackedVector2Array = _offset_polygon_cw(poly_local, -PARAPET_THICK_M)

	var y_plinth_top: float = base_y + PLINTH_ABOVE_BASE_M
	var y_shop_top: float = base_y + 3.55
	var y_canopy_bot: float = base_y + 3.68
	var y_ground_top: float = base_y + GROUND_FLOOR_H_M
	var total_h: float = maxf(height, GROUND_FLOOR_H_M + STOREY_H_M)
	var y_roof: float = base_y + total_h
	var y_parapet_top: float = y_roof + PARAPET_H_M

	# 1. Grounded Plinth Base (-0.50m .. +0.45m)
	_emit_extruded_ring(st_plinth, poly_plinth, plinth_bottom_y, y_plinth_top, 0.25)
	_emit_annulus_cap(st_plinth, poly_plinth, poly_local, y_plinth_top, true, 0.25)

	# 2. Ground-Floor Harare Streetfront Arcade / Verandah (bright reflective shopfronts + aluminum mullions + concrete awnings)
	_emit_extruded_ring(st_shop, poly_shop_in, y_plinth_top, y_shop_top, 0.22)
	# Crisp anodized aluminum shopfront transom & sill bars framing the reflective glass
	var poly_shop_frame: PackedVector2Array = _offset_polygon_cw(poly_shop_in, 0.05)
	var y_shop_transom0: float = y_plinth_top + 2.25
	var y_shop_transom1: float = y_plinth_top + 2.38
	_emit_extruded_ring(st_alum, poly_shop_frame, y_plinth_top, y_plinth_top + 0.12, 0.30)
	_emit_extruded_ring(st_alum, poly_shop_frame, y_shop_transom0, y_shop_transom1, 0.30)
	_emit_extruded_ring(st_alum, poly_shop_frame, y_shop_top - 0.10, y_shop_top, 0.30)
	# Crisp light concrete shopfront lintel / awning brow above the glazing
	var poly_shop_awning: PackedVector2Array = _offset_polygon_cw(poly_local, 0.24)
	_emit_extruded_ring(st_coping_bright, poly_shop_awning, y_shop_top - 0.06, y_canopy_bot, 0.25)
	_emit_annulus_cap(st_coping_bright, poly_shop_awning, poly_shop_in, y_shop_top - 0.06, false, 0.25)
	_emit_annulus_cap(st_coping_bright, poly_shop_awning, poly_local, y_canopy_bot, true, 0.25)

	# Structural ground-floor masonry piers every ~4.2m + crisp aluminum shopfront sub-mullions
	for i: int in range(n):
		var p0: Vector2 = poly_local[i]
		var p1: Vector2 = poly_local[(i + 1) % n]
		var edge: Vector2 = p1 - p0
		var elen: float = edge.length()
		if elen < 1.2:
			continue
		var dir: Vector2 = edge / elen
		var out_n := Vector2(dir.y, -dir.x)
		var bays: int = maxi(1, int(round(elen / 4.2)))
		var step: float = elen / float(bays)
		var pier_w: float = minf(0.54, step * 0.24)
		var st_pier: SurfaceTool = st_trim if typology == PROFILE_HARARE_COLONIAL_BRICK else st_wall
		for k: int in range(bays + 1):
			var t_center: float = clampf(float(k) * step, pier_w * 0.5, elen - pier_w * 0.5)
			var c_pt: Vector2 = p0 + dir * t_center
			_emit_facade_pier(st_pier, c_pt, dir, out_n, pier_w, SHOP_RECESS_M + 0.04, y_plinth_top, y_canopy_bot)
		# Crisp slim light-colored aluminum vertical mullions dividing each shopfront bay
		var pin0: Vector2 = poly_shop_in[i]
		var pin1: Vector2 = poly_shop_in[(i + 1) % n]
		var in_edge: Vector2 = pin1 - pin0
		var in_len: float = in_edge.length()
		if in_len >= 1.8:
			var in_dir: Vector2 = in_edge / in_len
			var in_n := Vector2(in_dir.y, -in_dir.x)
			var sub_mullions: int = maxi(1, int(round(in_len / 1.8)))
			var sub_step: float = in_len / float(sub_mullions)
			for m: int in range(1, sub_mullions):
				var m_pt: Vector2 = pin0 + in_dir * (float(m) * sub_step)
				_emit_facade_pier_projected(st_alum, m_pt, in_dir, in_n, 0.08, 0.02, 0.06, y_plinth_top, y_shop_top)

	# Projecting Verandah / Canopy Slab
	if typology == PROFILE_HARARE_VERANDAH:
		# Iconic Harare crisp white cantilevered concrete verandah (+1.60m) + fascia signboard strip + slim support columns
		var y_fascia_bot: float = y_canopy_bot - 0.10
		var y_fascia_mid: float = y_canopy_bot + 0.14
		var y_fascia_top: float = y_ground_top + 0.22
		var st_sign: SurfaceTool = _get_st(chunk_surfaces, _pick_signboard_material_key(b_seed))
		# Crisp white underside & lower lip
		_emit_extruded_ring(st_white, poly_canopy, y_fascia_bot, y_fascia_mid, 0.25)
		_emit_annulus_cap(st_white, poly_canopy, poly_local, y_fascia_bot, false, 0.25)
		# Bold Zimbabwean retail fascia signboard band along outer verandah face
		_emit_extruded_ring(st_sign, poly_canopy, y_fascia_mid, y_fascia_top - 0.10, 0.22)
		# Crisp white top coping cap on verandah
		_emit_extruded_ring(st_white, poly_canopy, y_fascia_top - 0.10, y_fascia_top, 0.25)
		_emit_annulus_cap(st_white, poly_canopy, poly_local, y_fascia_top, true, 0.25)

		# Slim crisp white verandah support columns along outer verandah line (when overhang >= 0.90m)
		if canopy_overhang >= 0.90:
			var col_offset_dist: float = canopy_overhang - 0.24
			var poly_cols: PackedVector2Array = _offset_polygon_cw(poly_local, col_offset_dist)
			for i: int in range(n):
				var c0: Vector2 = poly_cols[i]
				var c1: Vector2 = poly_cols[(i + 1) % n]
				var cedge: Vector2 = c1 - c0
				var clen: float = cedge.length()
				if clen < 2.8:
					continue
				var cdir: Vector2 = cedge / clen
				var cn := Vector2(cdir.y, -cdir.x)
				var cbays: int = maxi(1, int(round(clen / 4.6)))
				var cstep: float = clen / float(cbays)
				for k: int in range(cbays + 1):
					var tc: float = clampf(float(k) * cstep, 0.35, clen - 0.35)
					var col_pt: Vector2 = c0 + cdir * tc
					_emit_vertical_column(st_white, col_pt, cdir, cn, 0.26, base_y - 0.15, y_fascia_bot)
	else:
		# Covered arcade concrete / sandstone canopy for Modernist, Colonial, and Granite Towers
		var st_canopy: SurfaceTool = st_white if typology == PROFILE_HARARE_COLONIAL_BRICK else st_trim
		_emit_extruded_ring(st_canopy, poly_canopy, y_canopy_bot, y_ground_top, 0.25)
		_emit_annulus_cap(st_canopy, poly_canopy, poly_local, y_ground_top, true, 0.25)
		_emit_annulus_cap(st_canopy, poly_canopy, poly_local, y_canopy_bot, false, 0.25)

	# 3. Upper-Floor Articulated Facades (4.20m .. H) — Distinct per Harare Typology!
	var upper_h: float = maxf(STOREY_H_M, total_h - GROUND_FLOOR_H_M)
	var num_upper: int = maxi(1, int(round(upper_h / STOREY_H_M)))
	var floor_step: float = upper_h / float(num_upper)

	for f_idx: int in range(num_upper):
		var fy0: float = y_ground_top + float(f_idx) * floor_step
		var fy1: float = fy0 + floor_step
		var spandrel_h: float = 0.88
		var header_h: float = 0.44
		if typology == PROFILE_HARARE_GRANITE_TOWER:
			spandrel_h = 0.78
			header_h = 0.32
		elif typology == PROFILE_HARARE_COLONIAL_BRICK:
			spandrel_h = 0.96
			header_h = 0.50
		elif typology == PROFILE_HARARE_VERANDAH:
			spandrel_h = 1.04
			header_h = 0.46

		var y_win_bot: float = fy0 + spandrel_h
		var y_win_top: float = fy1 - header_h
		var y_ledge_bot: float = fy1 - (0.30 if typology == PROFILE_HARARE_MODERNIST else 0.24)

		# Spandrel band + recessed window glazing + sill/header frames
		_emit_extruded_ring(st_wall, poly_local, fy0, y_win_bot, 0.18)
		_emit_extruded_ring(st_glass, poly_win_in, y_win_bot, y_win_top, 0.24)
		# High-contrast crisp window sill & header frames + slim aluminum perimeter trim
		var st_win_frame: SurfaceTool = st_white if (typology == PROFILE_HARARE_VERANDAH or typology == PROFILE_HARARE_COLONIAL_BRICK) else st_coping_bright
		_emit_annulus_cap(st_win_frame, poly_local, poly_win_in, y_win_bot, true, 0.25)
		_emit_annulus_cap(st_win_frame, poly_local, poly_win_in, y_win_top, false, 0.25)
		var poly_win_trim: PackedVector2Array = _offset_polygon_cw(poly_win_in, 0.04)
		_emit_extruded_ring(st_alum, poly_win_trim, y_win_bot, y_win_bot + 0.09, 0.30)
		_emit_extruded_ring(st_alum, poly_win_trim, y_win_top - 0.09, y_win_top, 0.30)
		_emit_extruded_ring(st_wall, poly_local, y_win_top, y_ledge_bot, 0.18)

		# Horizontal Projection: Deep Brise-Soleil Sun-Hoods / Sandstone Stringcourses / White Sills
		var st_ledge: SurfaceTool = st_trim
		if typology == PROFILE_HARARE_VERANDAH:
			st_ledge = st_white
		_emit_extruded_ring(st_ledge, poly_ledge, y_ledge_bot, fy1, 0.25)
		_emit_annulus_cap(st_ledge, poly_ledge, poly_local, fy1, true, 0.25)
		_emit_annulus_cap(st_ledge, poly_ledge, poly_local, y_ledge_bot, false, 0.25)

		# Vertical Facade Rhythm: Brise-Soleil Fins / Colonial White Window Frames / Granite Columns
		var bay_spacing: float = 3.6
		var mullion_w: float = 0.36
		var proj_out: float = 0.03
		var st_mullion: SurfaceTool = st_wall
		if typology == PROFILE_HARARE_MODERNIST:
			# Deep projecting vertical concrete brise-soleil fins creating iconic Harare egg-crate grid!
			bay_spacing = 3.0
			mullion_w = 0.22
			proj_out = BRISE_FIN_DEPTH_M
			st_mullion = st_trim
		elif typology == PROFILE_HARARE_COLONIAL_BRICK:
			# Tall narrow crisp white colonial window trim mullions
			bay_spacing = 2.6
			mullion_w = 0.20
			proj_out = 0.06
			st_mullion = st_white
		elif typology == PROFILE_HARARE_GRANITE_TOWER:
			# Sleek warm granite structural pilasters between reflective curtain bays
			bay_spacing = 3.4
			mullion_w = 0.30
			proj_out = 0.12
			st_mullion = st_wall
		else:
			bay_spacing = 3.2
			mullion_w = 0.24
			proj_out = 0.05
			st_mullion = st_white

		for i: int in range(n):
			var p0: Vector2 = poly_local[i]
			var p1: Vector2 = poly_local[(i + 1) % n]
			var edge: Vector2 = p1 - p0
			var elen: float = edge.length()
			if elen < 2.2:
				continue
			var dir: Vector2 = edge / elen
			var out_n := Vector2(dir.y, -dir.x)
			var bays: int = maxi(1, int(round(elen / bay_spacing)))
			var step: float = elen / float(bays)
			for k: int in range(bays + 1):
				var t_c: float = clampf(float(k) * step, mullion_w * 0.5, elen - mullion_w * 0.5)
				var c_pt: Vector2 = p0 + dir * t_c
				_emit_facade_pier_projected(
					st_mullion, c_pt, dir, out_n, mullion_w,
					WINDOW_RECESS_M + 0.04, proj_out, y_win_bot, y_win_top
				)
				# Crisp slim aluminum mid-bay vertical mullion for architectural window-frame contrast
				if k < bays and step >= 2.2:
					var mid_pt: Vector2 = p0 + dir * ((float(k) + 0.5) * step) - out_n * (WINDOW_RECESS_M - 0.02)
					_emit_facade_pier_projected(st_alum, mid_pt, dir, out_n, 0.07, 0.02, 0.05, y_win_bot, y_win_top)

	# 4. Typology-Specific Harare Rooflines
	var area: float = _polygon_area_abs(poly_local)
	var built_pitched_roof: bool = false

	if typology == PROFILE_HARARE_COLONIAL_BRICK:
		# Projecting crisp white decorative heritage cornice + pitched terracotta-red roof!
		var poly_cornice: PackedVector2Array = _offset_polygon_cw(poly_local, 0.46)
		_emit_extruded_ring(st_white, poly_cornice, y_roof, y_roof + 0.34, 0.25)
		_emit_annulus_cap(st_white, poly_cornice, poly_local, y_roof, false, 0.25)
		var st_terra_roof: SurfaceTool = _get_st(chunk_surfaces, "mat_terracotta_roof")
		var pitch_h: float = clampf(sqrt(area) * 0.14, 1.4, 3.2)
		built_pitched_roof = _emit_pitched_hip_roof(st_terra_roof, poly_cornice, y_roof + 0.34, pitch_h)
		if not built_pitched_roof:
			_emit_annulus_cap(st_white, poly_cornice, poly_parapet_in, y_roof + 0.34, true, 0.25)
			_emit_polygon_cap_up(st_terra_roof, poly_parapet_in, y_roof + 0.30, 0.18)
	elif typology == PROFILE_HARARE_VERANDAH and num_upper <= 2:
		# Low-rise 2–3 storey Harare shopfronts: pitched corrugated-iron roof behind crisp white eaves!
		var poly_eaves: PackedVector2Array = _offset_polygon_cw(poly_local, 0.34)
		_emit_extruded_ring(st_white, poly_eaves, y_roof, y_roof + 0.24, 0.25)
		_emit_annulus_cap(st_white, poly_eaves, poly_local, y_roof, false, 0.25)
		var st_iron_roof: SurfaceTool = _get_st(chunk_surfaces, "mat_corrugated_roof")
		var pitch_h: float = clampf(sqrt(area) * 0.11, 1.1, 2.5)
		built_pitched_roof = _emit_pitched_hip_roof(st_iron_roof, poly_eaves, y_roof + 0.24, pitch_h)
		if not built_pitched_roof:
			_emit_annulus_cap(st_white, poly_eaves, poly_parapet_in, y_roof + 0.24, true, 0.25)
			_emit_polygon_cap_up(st_iron_roof, poly_parapet_in, y_roof + 0.20, 0.18)

	if not built_pitched_roof and typology != PROFILE_HARARE_COLONIAL_BRICK and not (typology == PROFILE_HARARE_VERANDAH and num_upper <= 2):
		# Crisp raised parapet + stepped overhanging architectural coping ledge + recessed weathered roof slab
		var st_coping: SurfaceTool = st_white if typology == PROFILE_HARARE_VERANDAH else st_coping_bright
		var poly_coping_out: PackedVector2Array = _offset_polygon_cw(poly_local, maxf(ledge_overhang, 0.32))
		var poly_coping_neck: PackedVector2Array = _offset_polygon_cw(poly_local, 0.12)
		var y_coping_neck: float = y_parapet_top - 0.28
		var y_coping_lip: float = y_parapet_top - 0.18
		_emit_extruded_ring(st_wall, poly_local, y_roof, y_coping_neck, 0.20)
		# Stepped under-cornice band
		_emit_extruded_ring(st_trim, poly_coping_neck, y_coping_neck, y_coping_lip, 0.25)
		_emit_annulus_cap(st_trim, poly_coping_neck, poly_local, y_coping_neck, false, 0.25)
		# Crisp overhanging bright coping stone ledge with clean underside drip edge
		_emit_extruded_ring(st_coping, poly_coping_out, y_coping_lip, y_parapet_top + 0.04, 0.25)
		_emit_annulus_cap(st_coping, poly_coping_out, poly_coping_neck, y_coping_lip, false, 0.25)
		_emit_annulus_cap(st_coping, poly_coping_out, poly_parapet_in, y_parapet_top + 0.04, true, 0.25)
		_emit_extruded_ring_inward(st_wall, poly_parapet_in, y_roof, y_parapet_top + 0.04, 0.20)
		_emit_polygon_cap_up(st_roof, poly_parapet_in, y_roof, 0.14)

		# 5. Rooftop Lift-Motor Room + Cylindrical Rooftop Water Tank / HVAC (flat-roofed >= 3 storeys)
		if num_upper >= 2 and area >= 55.0:
			var obb: Dictionary = _compute_polygon_obb(poly_parapet_in)
			var o_center: Vector2 = obb["center"] as Vector2
			var o_size: Vector2 = obb["size"] as Vector2
			var o_yaw: float = float(obb["yaw"])
			var ph_w: float = clampf(o_size.x * 0.36, 2.4, 10.5)
			var ph_d: float = clampf(o_size.y * 0.34, 2.4, 9.0)
			var ph_h: float = 2.3 + float(posmod(b_seed, 3)) * 0.35
			var ph_poly: PackedVector2Array = _make_oriented_rect_cw(o_center, Vector2(ph_w, ph_d), o_yaw)
			if _all_points_inside_polygon(ph_poly, poly_parapet_in):
				_emit_extruded_ring(st_mech, ph_poly, y_roof, y_roof + ph_h, 0.25)
				var ph_cap: PackedVector2Array = _offset_polygon_cw(ph_poly, 0.12)
				_emit_extruded_ring(st_trim, ph_cap, y_roof + ph_h, y_roof + ph_h + 0.18, 0.25)
				_emit_polygon_cap_up(st_roof, ph_cap, y_roof + ph_h + 0.18, 0.20)

				var cos_y: float = cos(-o_yaw)
				var sin_y: float = sin(-o_yaw)
				var axis_x := Vector2(cos_y, sin_y)
				var unit_center: Vector2 = o_center + axis_x * (ph_w * 0.5 + 1.9)
				if typology == PROFILE_HARARE_MODERNIST:
					# Classic Harare cylindrical rooftop water tank on support legs!
					var tank_check: PackedVector2Array = _make_oriented_rect_cw(unit_center, Vector2(2.4, 2.4), o_yaw)
					if _all_points_inside_polygon(tank_check, poly_parapet_in):
						var st_tank: SurfaceTool = _get_st(chunk_surfaces, "mat_water_tank")
						_emit_water_tank_cylinder(st_tank, st_mech, unit_center, y_roof, 1.08, 0.75, 2.35)
				else:
					var hvac_poly: PackedVector2Array = _make_oriented_rect_cw(unit_center, Vector2(2.0, 1.8), o_yaw)
					if _all_points_inside_polygon(hvac_poly, poly_parapet_in):
						_emit_extruded_ring(st_mech, hvac_poly, y_roof, y_roof + 1.25, 0.30)
						_emit_polygon_cap_up(st_trim, hvac_poly, y_roof + 1.25, 0.30)

	return {
		"podium_top_y": y_ground_top,
		"alcove": {"enabled": false},
		"filler_buildings_disabled": false,
	}


# =============================================================================
# PERIMETER YARD WALLS & SANITARY LANE FENCES (LOW-RISE COURTYARDS)
# =============================================================================

func _emit_perimeter_yard_wall(
	chunk_surfaces: Dictionary,
	poly_local: PackedVector2Array,
	chunk_origin: Vector2,
	base_y: float,
	b_seed: int
) -> bool:
	var n: int = poly_local.size()
	if n < 3:
		return false
	var st_yard: SurfaceTool = _get_st(chunk_surfaces, "mat_yard_wall")
	var st_cap: SurfaceTool = _get_st(chunk_surfaces, "mat_verandah_white")
	var st_palisade: SurfaceTool = _get_st(chunk_surfaces, "mat_palisade_steel")
	var emitted_any: bool = false

	# Place realistic masonry + palisade perimeter yard walls along 1–2 rear/side edges
	# that have safe clearance from roads and all 30 hero landmarks.
	var max_edges: int = 2
	var count: int = 0
	for i: int in range(n):
		if count >= max_edges:
			break
		var edge_idx: int = (i + posmod(b_seed, n)) % n
		var p0: Vector2 = poly_local[edge_idx]
		var p1: Vector2 = poly_local[(edge_idx + 1) % n]
		var edge: Vector2 = p1 - p0
		var elen: float = edge.length()
		if elen < 5.0 or elen > 28.0:
			continue
		var dir: Vector2 = edge / elen
		var out_n := Vector2(dir.y, -dir.x)
		var wall_offset: float = 1.75
		var w0: Vector2 = p0 + dir * 0.4 + out_n * wall_offset
		var w1: Vector2 = p1 - dir * 0.4 + out_n * wall_offset
		var world_strip: PackedVector2Array = _clean_polygon_cw(PackedVector2Array([
			w0 + chunk_origin - out_n * 0.25,
			w1 + chunk_origin - out_n * 0.25,
			w1 + chunk_origin + out_n * 0.25,
			w0 + chunk_origin + out_n * 0.25,
		]))
		if world_strip.size() < 3:
			continue
		var w_centroid: Vector2 = _polygon_centroid(world_strip)
		if _polygon_hits_road(world_strip, w_centroid):
			continue
		var hchk: Dictionary = is_polygon_in_hero_exclusion(world_strip, w_centroid, _custom_hero_exclusions)
		if bool(hchk["excluded"]):
			continue

		# Build 1.35m masonry dwarf wall + 0.10m white coping + 0.45m dark palisade fence rail + pillars
		var wall_poly_local: PackedVector2Array = _clean_polygon_cw(PackedVector2Array([
			w0 - out_n * 0.14,
			w1 - out_n * 0.14,
			w1 + out_n * 0.14,
			w0 + out_n * 0.14,
		]))
		if wall_poly_local.size() < 3:
			continue
		_emit_extruded_ring(st_yard, wall_poly_local, base_y - 0.15, base_y + 1.35, 0.30)
		_emit_extruded_ring(st_cap, wall_poly_local, base_y + 1.35, base_y + 1.45, 0.30)
		_emit_polygon_cap_up(st_cap, wall_poly_local, base_y + 1.45, 0.30)

		# Palisade top rail & evenly spaced masonry pillars every ~3.8m
		var rail_poly: PackedVector2Array = _clean_polygon_cw(PackedVector2Array([
			w0 - out_n * 0.05,
			w1 - out_n * 0.05,
			w1 + out_n * 0.05,
			w0 + out_n * 0.05,
		]))
		if rail_poly.size() >= 3:
			_emit_extruded_ring(st_palisade, rail_poly, base_y + 1.72, base_y + 1.82, 0.40)
			_emit_polygon_cap_up(st_palisade, rail_poly, base_y + 1.82, 0.40)

		var seg_len: float = w0.distance_to(w1)
		var pbays: int = maxi(1, int(round(seg_len / 3.8)))
		for k: int in range(pbays + 1):
			var pt_c: Vector2 = w0.lerp(w1, float(k) / float(pbays))
			_emit_vertical_column(st_yard, pt_c, dir, out_n, 0.34, base_y - 0.15, base_y + 1.88)

		emitted_any = true
		count += 1

	return emitted_any


# =============================================================================
# SHARED CC0 PBR MATERIALS (AUTHENTIC SUNLIT HARARE CBD PALETTE — ZERO GREY CLONES)
# =============================================================================

static func get_shared_material(mat_key: String) -> StandardMaterial3D:
	if _shared_material_cache.has(mat_key):
		return _shared_material_cache[mat_key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.resource_name = "V5CBD_%s" % mat_key
	mat.cull_mode = BaseMaterial3D.CULL_BACK

	match mat_key:
		# Typology 1: Sunlit Harare Verandah Shopfront — warm off-white precast, cream sandstone & terracotta plaster
		"arch_verandah_cream":
			_apply_pbr_set(mat, TEX_CONCRETE_DIR, Color(0.95, 0.92, 0.85), 0.80, 0.0, 0.68, false)
		"arch_verandah_buff":
			_apply_pbr_set(mat, TEX_SANDSTONE_DIR, Color(1.00, 0.96, 0.86), 0.82, 0.0, 0.74, true)
		"arch_verandah_terracotta":
			_apply_pbr_set(mat, TEX_SANDSTONE_DIR, Color(0.98, 0.78, 0.64), 0.84, 0.0, 0.78, true)
		"mat_verandah_white":
			_apply_pbr_set(mat, TEX_CONCRETE_DIR, Color(0.97, 0.97, 0.95), 0.72, 0.0, 0.42, false)
		"mat_sign_teal":
			mat.albedo_color = Color(0.08, 0.46, 0.44)
			mat.roughness = 0.40
			mat.metallic = 0.12
		"mat_sign_amber":
			mat.albedo_color = Color(0.88, 0.60, 0.14)
			mat.roughness = 0.38
			mat.metallic = 0.10
		"mat_sign_crimson":
			mat.albedo_color = Color(0.74, 0.18, 0.16)
			mat.roughness = 0.40
			mat.metallic = 0.10
		"mat_sign_blue":
			mat.albedo_color = Color(0.14, 0.38, 0.66)
			mat.roughness = 0.38
			mat.metallic = 0.12

		# Typology 2: Harare Mid-Century Modernist — pale grey modernist concrete & warm off-white precast
		"arch_modernist_sand", "arch_modernist":
			_apply_pbr_set(mat, TEX_CONCRETE_DIR, Color(0.84, 0.86, 0.88), 0.76, 0.0, 0.70, false)
		"arch_modernist_cream":
			_apply_pbr_set(mat, TEX_CONCRETE_DIR, Color(0.94, 0.91, 0.85), 0.76, 0.0, 0.66, false)

		# Typology 3: Zimbabwe Heritage Sun-Baked Red/Terracotta Clay Brick & Cream Harare Sandstone
		"arch_colonial_brick", "arch_brick":
			_apply_pbr_set(mat, TEX_BRICK_DIR, Color(1.00, 0.80, 0.68), 0.84, 0.0, 1.05, true)
		"mat_sandstone_trim", "arch_sandstone":
			_apply_pbr_set(mat, TEX_SANDSTONE_DIR, Color(1.00, 0.97, 0.90), 0.80, 0.0, 0.74, true)
		"mat_sandstone_plinth":
			_apply_pbr_set(mat, TEX_SANDSTONE_DIR, Color(0.84, 0.79, 0.70), 0.82, 0.0, 0.80, true)
		"mat_terracotta_roof":
			_apply_pbr_set(mat, TEX_ROOF_DIR, Color(0.88, 0.44, 0.30), 0.84, 0.0, 0.88, true)
		"mat_corrugated_roof":
			_apply_pbr_set(mat, TEX_ROOF_DIR, Color(0.76, 0.78, 0.78), 0.58, 0.34, 0.84, false)

		# Typology 4: Contemporary Harare Cream Sandstone & Sunlit Off-White Precast Towers (ZERO muddy brown!)
		"arch_cream_granite", "arch_slate_curtain":
			_apply_pbr_set(mat, TEX_SANDSTONE_DIR, Color(0.98, 0.96, 0.90), 0.54, 0.08, 0.62, true)
		"arch_tan_granite", "arch_ochre":
			_apply_pbr_set(mat, TEX_SANDSTONE_DIR, Color(0.96, 0.90, 0.80), 0.52, 0.08, 0.64, true)

		# Authentic Harare Glazing Palettes (high-contrast sunlit sky reflections + warm shopfront interior glow)
		"mat_glass_skyblue":
			mat.albedo_color = Color(0.30, 0.58, 0.80)
			mat.metallic = 0.56
			mat.roughness = 0.07
			mat.metallic_specular = 0.78
		"mat_glass_bronze":
			mat.albedo_color = Color(0.46, 0.39, 0.30)
			mat.metallic = 0.52
			mat.roughness = 0.09
			mat.metallic_specular = 0.75
		"mat_glass_bronze_teal", "mat_window_glass":
			mat.albedo_color = Color(0.24, 0.42, 0.46)
			mat.metallic = 0.48
			mat.roughness = 0.10
			mat.metallic_specular = 0.72
		"mat_glass_heritage":
			mat.albedo_color = Color(0.26, 0.36, 0.42)
			mat.metallic = 0.40
			mat.roughness = 0.12
			mat.metallic_specular = 0.68
		"mat_shop_glass_warm", "mat_shop_glass":
			mat.albedo_color = Color(0.26, 0.34, 0.40)
			mat.metallic = 0.42
			mat.roughness = 0.08
			mat.metallic_specular = 0.78
			mat.emission_enabled = true
			mat.emission = Color(0.95, 0.84, 0.64)
			mat.emission_energy_multiplier = 0.22
		"mat_aluminum_mullion":
			mat.albedo_color = Color(0.84, 0.87, 0.90)
			mat.metallic = 0.65
			mat.roughness = 0.28
			mat.metallic_specular = 0.72

		# Trim, Parapet Coping, Plinth, Roofs, Rooftop Water Tanks & Yard Walls
		"mat_trim":
			_apply_pbr_set(mat, TEX_CONCRETE_DIR, Color(0.93, 0.91, 0.86), 0.74, 0.0, 0.56, false)
		"mat_coping_bright":
			_apply_pbr_set(mat, TEX_CONCRETE_DIR, Color(0.96, 0.95, 0.92), 0.70, 0.0, 0.48, false)
		"mat_plinth":
			_apply_pbr_set(mat, TEX_CONCRETE_DIR, Color(0.62, 0.61, 0.58), 0.74, 0.05, 0.72, false)
		"mat_roof":
			_apply_pbr_set(mat, TEX_ROOF_DIR, Color(0.86, 0.84, 0.80), 0.88, 0.0, 0.84, true)
		"mat_rooftop_mech":
			_apply_pbr_set(mat, TEX_CONCRETE_DIR, Color(0.85, 0.84, 0.81), 0.74, 0.08, 0.56, false)
		"mat_water_tank":
			mat.albedo_color = Color(0.76, 0.79, 0.80)
			mat.metallic = 0.42
			mat.roughness = 0.40
		"mat_yard_wall":
			_apply_pbr_set(mat, TEX_SANDSTONE_DIR, Color(0.90, 0.83, 0.71), 0.88, 0.0, 0.82)
		"mat_palisade_steel":
			mat.albedo_color = Color(0.18, 0.22, 0.20)
			mat.metallic = 0.45
			mat.roughness = 0.48
		_:
			_apply_pbr_set(mat, TEX_SANDSTONE_DIR, Color(0.93, 0.87, 0.76), 0.84, 0.0, 0.78)

	_shared_material_cache[mat_key] = mat
	return mat


static func _apply_pbr_set(
	mat: StandardMaterial3D,
	tex_dir: String,
	tint: Color,
	roughness_val: float,
	metallic_val: float,
	normal_scale_val: float,
	use_albedo_tex: bool = true
) -> void:
	mat.albedo_color = tint
	mat.roughness = roughness_val
	mat.metallic = metallic_val
	var alb: Texture2D = _load_tex("%s/albedo.jpg" % tex_dir) if use_albedo_tex else null
	var nor: Texture2D = _load_tex("%s/normal.jpg" % tex_dir)
	var rgh: Texture2D = _load_tex("%s/roughness.jpg" % tex_dir)
	if alb != null:
		mat.albedo_texture = alb
	if nor != null:
		mat.normal_enabled = true
		mat.normal_texture = nor
		mat.normal_scale = normal_scale_val
	if rgh != null:
		mat.roughness_texture = rgh
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED


static func _load_tex(res_path: String) -> Texture2D:
	if _shared_texture_cache.has(res_path):
		return _shared_texture_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null and FileAccess.file_exists(res_path):
		var img := Image.new()
		var err: Error = img.load(ProjectSettings.globalize_path(res_path))
		if err == OK:
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_shared_texture_cache[res_path] = tex
	return tex


static func _normalize_typology(profile: String) -> String:
	match profile:
		PROFILE_HARARE_VERANDAH, PROFILE_KOPJE_PLAZA:
			return PROFILE_HARARE_VERANDAH
		PROFILE_HARARE_MODERNIST, PROFILE_CONSTRUCTION_HOUSE, PROFILE_SOUTHAMPTON_LIFE:
			return PROFILE_HARARE_MODERNIST
		PROFILE_HARARE_COLONIAL_BRICK, PROFILE_LINQUENDA_HOUSE:
			return PROFILE_HARARE_COLONIAL_BRICK
		PROFILE_HARARE_GRANITE_TOWER, PROFILE_CENTURY_TOWERS, PROFILE_CABS_CENTRE, PROFILE_NSSA_HOUSE:
			return PROFILE_HARARE_GRANITE_TOWER
		_:
			return PROFILE_HARARE_VERANDAH


static func _pick_wall_material_key(typology: String, b_seed: int) -> String:
	match typology:
		PROFILE_HARARE_VERANDAH:
			var v: int = posmod(b_seed, 4)
			if v == 0:
				return "arch_verandah_cream"
			elif v == 1:
				return "arch_verandah_buff"
			elif v == 2:
				return "arch_verandah_terracotta"
			return "arch_colonial_brick"
		PROFILE_HARARE_MODERNIST:
			return "arch_modernist_sand" if posmod(b_seed, 2) == 0 else "arch_modernist_cream"
		PROFILE_HARARE_COLONIAL_BRICK:
			return "arch_colonial_brick"
		PROFILE_HARARE_GRANITE_TOWER:
			return "arch_cream_granite" if posmod(b_seed, 2) == 0 else "arch_tan_granite"
		_:
			return "arch_verandah_cream"


static func _pick_glass_material_key(typology: String, b_seed: int) -> String:
	match typology:
		PROFILE_HARARE_GRANITE_TOWER:
			return "mat_glass_skyblue" if posmod(b_seed, 2) == 0 else "mat_glass_bronze"
		PROFILE_HARARE_MODERNIST:
			return "mat_glass_bronze_teal"
		PROFILE_HARARE_COLONIAL_BRICK:
			return "mat_glass_heritage"
		_:
			return "mat_glass_bronze_teal"


static func _pick_trim_material_key(typology: String) -> String:
	match typology:
		PROFILE_HARARE_COLONIAL_BRICK:
			return "mat_sandstone_trim"
		PROFILE_HARARE_VERANDAH:
			return "mat_verandah_white"
		_:
			return "mat_trim"


static func _pick_signboard_material_key(b_seed: int) -> String:
	var s: int = posmod(b_seed * 5 + 1, 4)
	if s == 0:
		return "mat_sign_teal"
	elif s == 1:
		return "mat_sign_amber"
	elif s == 2:
		return "mat_sign_crimson"
	return "mat_sign_blue"


# =============================================================================
# LOW-LEVEL GEOMETRY EMITTERS (STRICT GODOT 4 CW FRONT-FACE WINDING)
# =============================================================================

static func _get_st(surfaces: Dictionary, mat_key: String) -> SurfaceTool:
	if surfaces.has(mat_key):
		return surfaces[mat_key] as SurfaceTool
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	surfaces[mat_key] = st
	return st


## Emits a single CW quad (looking from outside: bl -> tl -> tr, bl -> tr -> br)
static func _emit_quad_cw(
	st: SurfaceTool,
	bl: Vector3,
	br: Vector3,
	tr: Vector3,
	tl: Vector3,
	normal: Vector3,
	uv_bl: Vector2,
	uv_br: Vector2,
	uv_tr: Vector2,
	uv_tl: Vector2
) -> void:
	st.set_normal(normal)
	st.set_uv(uv_bl)
	st.add_vertex(bl)
	st.set_normal(normal)
	st.set_uv(uv_tl)
	st.add_vertex(tl)
	st.set_normal(normal)
	st.set_uv(uv_tr)
	st.add_vertex(tr)

	st.set_normal(normal)
	st.set_uv(uv_bl)
	st.add_vertex(bl)
	st.set_normal(normal)
	st.set_uv(uv_tr)
	st.add_vertex(tr)
	st.set_normal(normal)
	st.set_uv(uv_br)
	st.add_vertex(br)


## Extrudes a CW polygon ring with OUTWARD-facing walls.
static func _emit_extruded_ring(
	st: SurfaceTool,
	poly_cw: PackedVector2Array,
	y0: float,
	y1: float,
	uv_scale: float
) -> void:
	var n: int = poly_cw.size()
	if n < 3 or y1 <= y0:
		return
	var u_accum: float = 0.0
	for i: int in range(n):
		var p0: Vector2 = poly_cw[i]
		var p1: Vector2 = poly_cw[(i + 1) % n]
		var edge: Vector2 = p1 - p0
		var elen: float = edge.length()
		if elen < 0.02:
			continue
		var dir: Vector2 = edge / elen
		var out_n := Vector3(dir.y, 0.0, -dir.x)
		var bl := Vector3(p1.x, y0, p1.y)
		var br := Vector3(p0.x, y0, p0.y)
		var tr := Vector3(p0.x, y1, p0.y)
		var tl := Vector3(p1.x, y1, p1.y)
		var u0: float = u_accum * uv_scale
		var u1: float = (u_accum + elen) * uv_scale
		var v0: float = y0 * uv_scale
		var v1: float = y1 * uv_scale
		_emit_quad_cw(st, bl, br, tr, tl, out_n, Vector2(u1, v0), Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1))
		u_accum += elen


## Extrudes a CW polygon ring with INWARD-facing walls (e.g., inside of roof parapet).
static func _emit_extruded_ring_inward(
	st: SurfaceTool,
	poly_cw: PackedVector2Array,
	y0: float,
	y1: float,
	uv_scale: float
) -> void:
	var n: int = poly_cw.size()
	if n < 3 or y1 <= y0:
		return
	var u_accum: float = 0.0
	for i: int in range(n):
		var p0: Vector2 = poly_cw[i]
		var p1: Vector2 = poly_cw[(i + 1) % n]
		var edge: Vector2 = p1 - p0
		var elen: float = edge.length()
		if elen < 0.02:
			continue
		var dir: Vector2 = edge / elen
		var in_n := Vector3(-dir.y, 0.0, dir.x)
		var bl := Vector3(p0.x, y0, p0.y)
		var br := Vector3(p1.x, y0, p1.y)
		var tr := Vector3(p1.x, y1, p1.y)
		var tl := Vector3(p0.x, y1, p0.y)
		var u0: float = u_accum * uv_scale
		var u1: float = (u_accum + elen) * uv_scale
		var v0: float = y0 * uv_scale
		var v1: float = y1 * uv_scale
		_emit_quad_cw(st, bl, br, tr, tl, in_n, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
		u_accum += elen


## Emits a horizontal ring (annulus) between outer_cw and inner_cw at height y.
static func _emit_annulus_cap(
	st: SurfaceTool,
	outer_cw: PackedVector2Array,
	inner_cw: PackedVector2Array,
	y: float,
	facing_up: bool,
	uv_scale: float
) -> void:
	var n: int = outer_cw.size()
	if n < 3 or inner_cw.size() != n:
		return
	var normal := Vector3.UP if facing_up else Vector3.DOWN
	for i: int in range(n):
		var ni: int = (i + 1) % n
		var o0: Vector2 = outer_cw[i]
		var o1: Vector2 = outer_cw[ni]
		var i0: Vector2 = inner_cw[i]
		var i1: Vector2 = inner_cw[ni]
		var vo0 := Vector3(o0.x, y, o0.y)
		var vo1 := Vector3(o1.x, y, o1.y)
		var vi0 := Vector3(i0.x, y, i0.y)
		var vi1 := Vector3(i1.x, y, i1.y)
		if facing_up:
			_emit_tri_oriented(st, vo0, vo1, vi1, normal, uv_scale)
			_emit_tri_oriented(st, vo0, vi1, vi0, normal, uv_scale)
		else:
			_emit_tri_oriented(st, vo0, vi1, vo1, normal, uv_scale)
			_emit_tri_oriented(st, vo0, vi0, vi1, normal, uv_scale)


## Emits a triangulated upward-facing roof polygon cap with guaranteed +Y normal.
static func _emit_polygon_cap_up(
	st: SurfaceTool,
	poly_cw: PackedVector2Array,
	y: float,
	uv_scale: float
) -> void:
	if poly_cw.size() < 3:
		return
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(poly_cw)
	if indices.size() < 3:
		return
	var i: int = 0
	while i + 2 < indices.size():
		var p0: Vector2 = poly_cw[indices[i]]
		var p1: Vector2 = poly_cw[indices[i + 1]]
		var p2: Vector2 = poly_cw[indices[i + 2]]
		var v0 := Vector3(p0.x, y, p0.y)
		var v1 := Vector3(p1.x, y, p1.y)
		var v2 := Vector3(p2.x, y, p2.y)
		_emit_tri_oriented(st, v0, v1, v2, Vector3.UP, uv_scale)
		i += 3


## Emits a pitched hipped roof from eaves_cw up to an inset crown polygon.
## Returns false cleanly if polygon is too narrow/concave for an inset ridge.
static func _emit_pitched_hip_roof(
	st: SurfaceTool,
	eaves_cw: PackedVector2Array,
	y_eaves: float,
	pitch_h: float
) -> bool:
	var n: int = eaves_cw.size()
	if n < 3:
		return false
	var obb: Dictionary = _compute_polygon_obb(eaves_cw)
	var osz: Vector2 = obb["size"] as Vector2
	var min_dim: float = minf(osz.x, osz.y)
	var inset: float = clampf(min_dim * 0.28, 1.1, 4.2)
	var ridge_cw: PackedVector2Array = _offset_polygon_cw(eaves_cw, -inset)
	if ridge_cw.size() != n:
		return false
	if _polygon_area_abs(ridge_cw) < 2.0 or not _all_points_inside_polygon(ridge_cw, eaves_cw):
		return false

	var y_ridge: float = y_eaves + pitch_h
	for i: int in range(n):
		var ni: int = (i + 1) % n
		var e0: Vector2 = eaves_cw[i]
		var e1: Vector2 = eaves_cw[ni]
		var r0: Vector2 = ridge_cw[i]
		var r1: Vector2 = ridge_cw[ni]
		var ve0 := Vector3(e0.x, y_eaves, e0.y)
		var ve1 := Vector3(e1.x, y_eaves, e1.y)
		var vr0 := Vector3(r0.x, y_ridge, r0.y)
		var vr1 := Vector3(r1.x, y_ridge, r1.y)
		var slope_n: Vector3 = (vr0 - ve0).cross(ve1 - ve0)
		if slope_n.y < 0.0:
			slope_n = -slope_n
		if slope_n.length_squared() < 1e-6:
			slope_n = Vector3.UP
		else:
			slope_n = slope_n.normalized()
		_emit_tri_oriented(st, ve0, ve1, vr1, slope_n, 0.22)
		_emit_tri_oriented(st, ve0, vr1, vr0, slope_n, 0.22)

	_emit_polygon_cap_up(st, ridge_cw, y_ridge, 0.20)
	return true


## Emits a classic Harare cylindrical rooftop water tank on 4 structural legs.
static func _emit_water_tank_cylinder(
	st_tank: SurfaceTool,
	st_legs: SurfaceTool,
	center_xz: Vector2,
	y_roof: float,
	radius: float,
	leg_h: float,
	tank_h: float
) -> void:
	var sides: int = 8
	var ring: PackedVector2Array = PackedVector2Array()
	for s: int in range(sides):
		# CW winding in XZ (angle increasing clockwise in XZ where +X right, +Z down)
		var ang: float = float(s) * TAU / float(sides)
		ring.append(center_xz + Vector2(cos(ang) * radius, sin(ang) * radius))
	ring = _clean_polygon_cw(ring)
	if ring.size() < 3:
		return

	var y_tank_bot: float = y_roof + leg_h
	var y_tank_top: float = y_tank_bot + tank_h
	_emit_extruded_ring(st_tank, ring, y_tank_bot, y_tank_top, 0.35)
	_emit_polygon_cap_up(st_tank, ring, y_tank_top, 0.35)

	# 4 support legs under tank
	var leg_r: float = radius * 0.68
	for l_idx: int in range(4):
		var lang: float = float(l_idx) * PI * 0.5 + PI * 0.25
		var lpt: Vector2 = center_xz + Vector2(cos(lang) * leg_r, sin(lang) * leg_r)
		_emit_vertical_column(st_legs, lpt, Vector2.RIGHT, Vector2.UP, 0.18, y_roof, y_tank_bot)


## Emits a single triangle guaranteed to have Godot 4 CW front-face normal aligned with target_normal.
static func _emit_tri_oriented(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	target_normal: Vector3,
	uv_scale: float
) -> void:
	var geo_n: Vector3 = (c - a).cross(b - a)
	if geo_n.length_squared() < 1e-8:
		return
	var v0: Vector3 = a
	var v1: Vector3 = b
	var v2: Vector3 = c
	if geo_n.dot(target_normal) < 0.0:
		v1 = c
		v2 = b
	st.set_normal(target_normal)
	st.set_uv(Vector2(v0.x * uv_scale, v0.z * uv_scale))
	st.add_vertex(v0)
	st.set_normal(target_normal)
	st.set_uv(Vector2(v1.x * uv_scale, v1.z * uv_scale))
	st.add_vertex(v1)
	st.set_normal(target_normal)
	st.set_uv(Vector2(v2.x * uv_scale, v2.z * uv_scale))
	st.add_vertex(v2)


## Emits the 3 exterior faces of a vertical structural pier tucked into wall plane.
static func _emit_facade_pier(
	st: SurfaceTool,
	center_xz: Vector2,
	edge_dir: Vector2,
	out_n_2d: Vector2,
	width: float,
	depth: float,
	y0: float,
	y1: float
) -> void:
	_emit_facade_pier_projected(st, center_xz, edge_dir, out_n_2d, width, depth, 0.02, y0, y1)


## Emits a vertical structural pier or projecting brise-soleil fin (outward by proj_out, inward by depth).
static func _emit_facade_pier_projected(
	st: SurfaceTool,
	center_xz: Vector2,
	edge_dir: Vector2,
	out_n_2d: Vector2,
	width: float,
	depth: float,
	proj_out: float,
	y0: float,
	y1: float
) -> void:
	var hw: float = width * 0.5
	var f_r: Vector2 = center_xz - edge_dir * hw + out_n_2d * proj_out
	var f_l: Vector2 = center_xz + edge_dir * hw + out_n_2d * proj_out
	var b_r: Vector2 = center_xz - edge_dir * hw - out_n_2d * depth
	var b_l: Vector2 = center_xz + edge_dir * hw - out_n_2d * depth

	var n_front := Vector3(out_n_2d.x, 0.0, out_n_2d.y)
	var n_left := Vector3(edge_dir.x, 0.0, edge_dir.y)
	var n_right := Vector3(-edge_dir.x, 0.0, -edge_dir.y)
	var uv_s: float = 0.22
	var total_d: float = depth + proj_out

	_emit_quad_cw(
		st,
		Vector3(f_l.x, y0, f_l.y), Vector3(f_r.x, y0, f_r.y),
		Vector3(f_r.x, y1, f_r.y), Vector3(f_l.x, y1, f_l.y),
		n_front,
		Vector2(0.0, y0 * uv_s), Vector2(width * uv_s, y0 * uv_s),
		Vector2(width * uv_s, y1 * uv_s), Vector2(0.0, y1 * uv_s)
	)
	_emit_quad_cw(
		st,
		Vector3(b_l.x, y0, b_l.y), Vector3(f_l.x, y0, f_l.y),
		Vector3(f_l.x, y1, f_l.y), Vector3(b_l.x, y1, b_l.y),
		n_left,
		Vector2(0.0, y0 * uv_s), Vector2(total_d * uv_s, y0 * uv_s),
		Vector2(total_d * uv_s, y1 * uv_s), Vector2(0.0, y1 * uv_s)
	)
	_emit_quad_cw(
		st,
		Vector3(f_r.x, y0, f_r.y), Vector3(b_r.x, y0, b_r.y),
		Vector3(b_r.x, y1, b_r.y), Vector3(f_r.x, y1, f_r.y),
		n_right,
		Vector2(0.0, y0 * uv_s), Vector2(total_d * uv_s, y0 * uv_s),
		Vector2(total_d * uv_s, y1 * uv_s), Vector2(0.0, y1 * uv_s)
	)


## Emits a freestanding 4-sided square vertical column (verandah columns, water tank legs, yard pillars).
static func _emit_vertical_column(
	st: SurfaceTool,
	center_xz: Vector2,
	axis_x: Vector2,
	axis_z: Vector2,
	width: float,
	y0: float,
	y1: float
) -> void:
	var hw: float = width * 0.5
	var pts: PackedVector2Array = _clean_polygon_cw(PackedVector2Array([
		center_xz - axis_x * hw - axis_z * hw,
		center_xz + axis_x * hw - axis_z * hw,
		center_xz + axis_x * hw + axis_z * hw,
		center_xz - axis_x * hw + axis_z * hw,
	]))
	if pts.size() >= 3:
		_emit_extruded_ring(st, pts, y0, y1, 0.35)


# =============================================================================
# POLYGON & ROAD CLEARANCE GEOMETRY UTILITIES
# =============================================================================

static func _clean_polygon_cw(pts: PackedVector2Array) -> PackedVector2Array:
	var cleaned: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in pts:
		if cleaned.is_empty() or cleaned[cleaned.size() - 1].distance_to(pt) >= 0.25:
			cleaned.append(pt)
	while cleaned.size() >= 2 and cleaned[0].distance_to(cleaned[cleaned.size() - 1]) < 0.25:
		cleaned.resize(cleaned.size() - 1)
	if cleaned.size() < 3:
		return PackedVector2Array()

	var signed2: float = 0.0
	var n: int = cleaned.size()
	for i: int in range(n):
		var a: Vector2 = cleaned[i]
		var b: Vector2 = cleaned[(i + 1) % n]
		signed2 += (a.x * b.y - b.x * a.y)
	if signed2 < 0.0:
		var rev: PackedVector2Array = PackedVector2Array()
		for i: int in range(n - 1, -1, -1):
			rev.append(cleaned[i])
		cleaned = rev
	return cleaned


static func _polygon_area_abs(poly: PackedVector2Array) -> float:
	var s: float = 0.0
	var n: int = poly.size()
	for i: int in range(n):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		s += (a.x * b.y - b.x * a.y)
	return absf(s) * 0.5


static func _polygon_centroid(poly: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for p: Vector2 in poly:
		sum += p
	return sum / float(maxi(1, poly.size()))


static func _offset_polygon_cw(poly_cw: PackedVector2Array, dist: float) -> PackedVector2Array:
	var n: int = poly_cw.size()
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(n)
	for i: int in range(n):
		var prev: Vector2 = poly_cw[(i - 1 + n) % n]
		var curr: Vector2 = poly_cw[i]
		var next: Vector2 = poly_cw[(i + 1) % n]
		var e0: Vector2 = (curr - prev).normalized()
		var e1: Vector2 = (next - curr).normalized()
		var n0 := Vector2(e0.y, -e0.x)
		var n1 := Vector2(e1.y, -e1.x)
		var bis: Vector2 = n0 + n1
		var blen: float = bis.length()
		if blen < 0.001:
			out[i] = curr + n0 * dist
		else:
			bis /= blen
			var denom: float = maxf(bis.dot(n0), 1.0 / MAX_MITER_RATIO)
			out[i] = curr + bis * (dist / denom)
	return out


static func _compute_polygon_obb(poly: PackedVector2Array) -> Dictionary:
	var n: int = poly.size()
	if n < 3:
		return {"center": Vector2.ZERO, "size": Vector2(4.0, 4.0), "yaw": 0.0}
	var best_len: float = -1.0
	var best_dir := Vector2.RIGHT
	for i: int in range(n):
		var e: Vector2 = poly[(i + 1) % n] - poly[i]
		var el: float = e.length()
		if el > best_len:
			best_len = el
			best_dir = e / maxf(el, 0.001)
	var axis_x: Vector2 = best_dir
	var axis_z := Vector2(-axis_x.y, axis_x.x)

	var min_x: float = INF
	var max_x: float = -INF
	var min_z: float = INF
	var max_z: float = -INF
	for p: Vector2 in poly:
		var px: float = p.dot(axis_x)
		var pz: float = p.dot(axis_z)
		min_x = minf(min_x, px)
		max_x = maxf(max_x, px)
		min_z = minf(min_z, pz)
		max_z = maxf(max_z, pz)

	var cx: float = (min_x + max_x) * 0.5
	var cz: float = (min_z + max_z) * 0.5
	var center: Vector2 = axis_x * cx + axis_z * cz
	var size := Vector2(maxf(max_x - min_x, 1.5), maxf(max_z - min_z, 1.5))
	var yaw: float = -atan2(axis_x.y, axis_x.x)
	return {"center": center, "size": size, "yaw": yaw}


static func _make_oriented_rect_cw(center: Vector2, size: Vector2, yaw: float) -> PackedVector2Array:
	var cos_y: float = cos(-yaw)
	var sin_y: float = sin(-yaw)
	var ax := Vector2(cos_y, sin_y)
	var az := Vector2(-sin_y, cos_y)
	var hx: float = size.x * 0.5
	var hz: float = size.y * 0.5
	var pts: PackedVector2Array = PackedVector2Array([
		center - ax * hx - az * hz,
		center + ax * hx - az * hz,
		center + ax * hx + az * hz,
		center - ax * hx + az * hz,
	])
	return _clean_polygon_cw(pts)


static func _all_points_inside_polygon(test_pts: PackedVector2Array, poly: PackedVector2Array) -> bool:
	for p: Vector2 in test_pts:
		if not Geometry2D.is_point_in_polygon(p, poly):
			return false
	return true


# =============================================================================
# SPATIAL-GRID ROAD CARRIAGEWAY CLEARANCE INDEX
# =============================================================================

func _compute_road_safe_overhang(poly_xz: PackedVector2Array, centroid: Vector2, desired_overhang: float) -> float:
	if _road_grid.is_empty():
		return desired_overhang
	for cand: float in [desired_overhang, minf(desired_overhang, 1.10), 0.72, 0.38]:
		var test_poly: PackedVector2Array = _offset_polygon_cw(poly_xz, cand)
		if not _polygon_hits_road(test_poly, centroid):
			return cand
	return 0.25


func _index_roads_from_osm_file(osm_path: String) -> void:
	if _roads_loaded_files.has(osm_path):
		return
	var text: String = FileAccess.get_file_as_string(osm_path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_index_roads_array((parsed as Dictionary).get("roads", []) as Array)
		_roads_loaded_files[osm_path] = true


func _index_roads_array(roads: Array) -> void:
	var cell_size: float = 50.0
	for r_v: Variant in roads:
		if not (r_v is Dictionary):
			continue
		var r: Dictionary = r_v as Dictionary
		var kind: String = str(r.get("kind", "")).strip_edges().to_lower()
		if not ROAD_CLEARANCE_HALF_WIDTH.has(kind):
			continue
		var hw: float = float(ROAD_CLEARANCE_HALF_WIDTH[kind])
		var pts: PackedVector2Array = osm_pts_to_xz(r.get("pts", []) as Array)
		for i: int in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var seg := {"a": a, "b": b, "r2": hw * hw}
			var x0: int = int(floor((minf(a.x, b.x) - hw) / cell_size))
			var x1: int = int(floor((maxf(a.x, b.x) + hw) / cell_size))
			var z0: int = int(floor((minf(a.y, b.y) - hw) / cell_size))
			var z1: int = int(floor((maxf(a.y, b.y) + hw) / cell_size))
			for cx: int in range(x0, x1 + 1):
				for cz: int in range(z0, z1 + 1):
					var ck: String = "%d_%d" % [cx, cz]
					if not _road_grid.has(ck):
						_road_grid[ck] = []
					(_road_grid[ck] as Array).append(seg)


func _polygon_hits_road(poly_xz: PackedVector2Array, centroid: Vector2) -> bool:
	if _road_grid.is_empty():
		return false
	var cell_size: float = 50.0
	var test_pts: Array[Vector2] = [centroid]
	var n: int = poly_xz.size()
	for i: int in range(n):
		var p0: Vector2 = poly_xz[i]
		var p1: Vector2 = poly_xz[(i + 1) % n]
		test_pts.append(p0)
		var elen: float = p0.distance_to(p1)
		var steps: int = maxi(2, int(ceil(elen / 3.5)))
		for s: int in range(1, steps):
			test_pts.append(p0.lerp(p1, float(s) / float(steps)))

	for pt: Vector2 in test_pts:
		var ck: String = "%d_%d" % [int(floor(pt.x / cell_size)), int(floor(pt.y / cell_size))]
		if not _road_grid.has(ck):
			continue
		var segs: Array = _road_grid[ck] as Array
		for s_v: Variant in segs:
			var s: Dictionary = s_v as Dictionary
			var d2: float = _point_segment_dist_sq(pt, s["a"] as Vector2, s["b"] as Vector2)
			if d2 < float(s["r2"]):
				return true
	return false


static func _point_segment_dist_sq(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 1e-6:
		return p.distance_squared_to(a)
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	var q: Vector2 = a + ab * t
	return p.distance_squared_to(q)


static func _sample_ground_y(terrain_grounder: Variant, x: float, z: float) -> float:
	if terrain_grounder != null and is_instance_valid(terrain_grounder) and terrain_grounder.has_method("get_ground_height"):
		return float(terrain_grounder.call("get_ground_height", x, z, true))
	return 0.0


# =============================================================================
# INTERNAL CLEANUP & REPORTING
# =============================================================================

func _clear_all(district_tag: String) -> Dictionary:
	for ch: Node3D in _built_chunks:
		if is_instance_valid(ch):
			ch.queue_free()
	_built_chunks.clear()
	_built_centroid_keys.clear()
	_total_buildings = 0
	_total_collider_bodies = 0
	_total_collider_shapes = 0
	_total_excluded_hero = 0
	_total_excluded_road = 0
	_total_deduped = 0
	_total_surfaces = 0
	_total_yard_walls = 0
	_profile_counts.clear()
	_building_index.clear()
	_last_report = _make_cumulative_report(district_tag)
	return _last_report


func _make_cumulative_report(district_tag: String) -> Dictionary:
	return {
		"ok": true,
		"filler_buildings_disabled": not enable_procedural_filler_buildings,
		"district": district_tag,
		"building_count": _total_buildings,
		"collider_body_count": _total_collider_bodies,
		"collider_shape_count": _total_collider_shapes,
		"excluded_hero_count": _total_excluded_hero,
		"excluded_road_count": _total_excluded_road,
		"deduplicated_count": _total_deduped,
		"yard_wall_count": _total_yard_walls,
		"enterable_alcove_count": 0,
		"enterable_alcoves": [],
		"chunk_count": _built_chunks.size(),
		"surface_count": _total_surfaces,
		"profile_counts": _profile_counts.duplicate(),
		"chunk_nodes": _built_chunks.duplicate(),
		"building_index": _building_index.duplicate(),
		"material_cache_size": _shared_material_cache.size(),
	}

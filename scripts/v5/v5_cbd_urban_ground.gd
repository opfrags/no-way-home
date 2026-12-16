class_name V5CBDUrbanGround
extends Node3D
## =============================================================================
## No Way Home (V5) — Subagent 1: CBD Urban Ground, Layered Roads & Zero-Grass
## =============================================================================
## Replaces all green veldt/savanna grass across the Harare CBD urban grid
## (X: -900..+900, Z: -700..+900) with realistic CC0 Poly Haven PBR surfaces
## and strictly ordered vertical layering so dark asphalt roads ALWAYS render
## cleanly above the base urban slab and are NEVER buried by concrete plazas:
##
##   - Underlying terrain (CBD masked to dark sub-base):  gy + 0.000m
##   - Continuous urban concrete base fill (StaticBody):  gy + 0.000m
##   - Parking aprons (Fourth St, Eastgate, Civic, etc.): gy + 0.050m
##   - Dark weathered PBR asphalt CBD roadways:           gy + 0.080m
##   - Crisp white/yellow lane lines & zebra crosswalks:  gy + 0.100m
##   - Raised concrete sidewalks/plazas (NON-ROAD ONLY):  gy + 0.180m (10-12cm curbs)
##   - Africa Unity Square manicured park lawn ONLY:      gy + 0.190m
##   - First Street granite/brick pedestrian mall:        gy + 0.192m
##   - Tree-pit planter curbs & dark mulch soil (no grass): gy + 0.240m
## =============================================================================

signal cbd_ground_ready(summary: Dictionary)

## Authoritative Harare CBD urban grid bounds (meters from Samora Machel x Julius Nyerere origin).
const CBD_MIN_X: float = -900.0
const CBD_MAX_X: float = 900.0
const CBD_MIN_Z: float = -700.0
const CBD_MAX_Z: float = 900.0
const CBD_EDGE_BLEND_M: float = 24.0

## OSM projection constants (matching V5CBDRoads)
const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0
const OSM_CBD_JSON_PATHS: PackedStringArray = [
	"res://data/osm/cbd_core.json",
	"res://data/osm/eastgate_fourth.json",
]

## Real Poly Haven CC0 PBR texture paths
const PBR_DIR: String = "res://assets/textures/pbr_cc0/"
const TEX_ASPHALT_DIFF: String = PBR_DIR + "asphalt_diff.jpg"
const TEX_ASPHALT_NOR: String = PBR_DIR + "asphalt_nor_gl.jpg"
const TEX_ASPHALT_ROUGH: String = PBR_DIR + "asphalt_rough.jpg"
const TEX_SIDEWALK_DIFF: String = PBR_DIR + "sidewalk_diff.jpg"
const TEX_SIDEWALK_NOR: String = PBR_DIR + "sidewalk_nor_gl.jpg"
const TEX_SIDEWALK_ROUGH: String = PBR_DIR + "sidewalk_rough.jpg"
const TEX_BRICK_DIFF: String = PBR_DIR + "brick_diff.jpg"
const TEX_BRICK_NOR: String = PBR_DIR + "brick_nor_gl.jpg"
const TEX_BRICK_ROUGH: String = PBR_DIR + "brick_rough.jpg"

## Africa Unity Square (~100m x 100m centered on its fountain).
const AUS_CENTER: Vector2 = Vector2(31.79, 33.17)
const AUS_HALF_EXTENT: float = 50.0
const AUS_FOUNTAIN_RADIUS: float = 18.0
const AUS_WALKWAY_HALF_W: float = 2.6

## First Street Pedestrian Mall (centered around (-307.32, 0.0)).
const FIRST_ST_MIN_X: float = -335.0
const FIRST_ST_MAX_X: float = -279.0
const FIRST_ST_MIN_Z: float = -260.0
const FIRST_ST_MAX_Z: float = 260.0

## Key Hero Landmark Plaza footprints (stone-paver courtyard upgrades).
const RBZ_PLAZA_RECT: Rect2 = Rect2(-425.0, -350.0, 130.0, 125.0)
const JOINA_PLAZA_RECT: Rect2 = Rect2(-640.0, 225.0, 135.0, 125.0)
const EASTGATE_PLAZA_RECT: Rect2 = Rect2(95.0, 210.0, 130.0, 115.0)

## Clean non-overlapping vertical layering offsets (meters above terrain get_ground_height).
const Y_URBAN_BASE: float = 0.000
const Y_PARKING_APRON: float = 0.050
const Y_ROAD_ASPHALT: float = 0.080
const Y_ROAD_MARKING: float = 0.100
const Y_PLAZA_SIDEWALK: float = 0.180
const Y_AUS_LAWN: float = 0.190
const Y_FIRST_ST_MALL: float = 0.192
const Y_PLANTER_TOP: float = 0.240
const CURB_HEIGHT_M: float = 0.120
const SKIRT_DROP_M: float = 0.220

const GRID_SUBDIV_M: float = 20.0
const PLAZA_FINE_DIVS: int = 4
const ROAD_SUBDIV_M: float = 12.0
const ROAD_HASH_CELL_M: float = 24.0
const ROAD_CUTOUT_MARGIN_M: float = 0.40

const ROAD_WIDTH_BY_KIND: Dictionary = {
	"motorway": 14.0,
	"trunk": 13.0,
	"primary": 11.6,
	"secondary": 9.8,
	"tertiary": 8.6,
	"residential": 7.2,
	"unclassified": 6.8,
	"living_street": 5.8,
	"service": 4.6,
}

## Fallback major Harare CBD avenues & streets inside X: -900..+900, Z: -700..+900
## (used if OSM JSON files are unavailable).
const CBD_STREETS: Array[Dictionary] = [
	# East-West Avenues (North to South)
	{"name": "Samora Machel Ave", "a": Vector2(-900.0, -285.0), "b": Vector2(900.0, -285.0), "width": 18.0, "markings": true},
	{"name": "Kwame Nkrumah Ave", "a": Vector2(-900.0, -185.0), "b": Vector2(900.0, -185.0), "width": 13.0, "markings": true},
	{"name": "George Silundika Ave", "a": Vector2(-900.0, -115.0), "b": Vector2(900.0, -115.0), "width": 12.5, "markings": true},
	{"name": "Nelson Mandela Ave", "a": Vector2(-900.0, -55.0), "b": Vector2(900.0, -55.0), "width": 13.0, "markings": true},
	{"name": "Jason Moyo Ave", "a": Vector2(-900.0, 155.0), "b": Vector2(900.0, 155.0), "width": 14.0, "markings": true},
	{"name": "Robert Mugabe Rd", "a": Vector2(-900.0, 315.0), "b": Vector2(900.0, 315.0), "width": 14.5, "markings": true},
	{"name": "Kenneth Kaunda Ave", "a": Vector2(-900.0, 515.0), "b": Vector2(900.0, 515.0), "width": 13.0, "markings": true},
	{"name": "Charter Rd", "a": Vector2(-900.0, 720.0), "b": Vector2(900.0, 720.0), "width": 12.5, "markings": true},
	# North-South Streets (West to East)
	{"name": "Leopold Takawira St", "a": Vector2(-790.0, -700.0), "b": Vector2(-790.0, 900.0), "width": 13.5, "markings": true},
	{"name": "Harare St", "a": Vector2(-720.0, -700.0), "b": Vector2(-720.0, 900.0), "width": 12.0, "markings": true},
	{"name": "Julius Nyerere Way", "a": Vector2(-500.0, -700.0), "b": Vector2(-500.0, 900.0), "width": 16.5, "markings": true},
	{"name": "First St", "a": Vector2(-307.0, -700.0), "b": Vector2(-307.0, 900.0), "width": 12.0, "markings": true},
	{"name": "Inez Terrace", "a": Vector2(-145.0, -700.0), "b": Vector2(-145.0, 900.0), "width": 11.5, "markings": true},
	{"name": "Sam Nujoma St (Second St)", "a": Vector2(-45.0, -700.0), "b": Vector2(-45.0, 900.0), "width": 13.5, "markings": true},
	{"name": "Third St", "a": Vector2(105.0, -700.0), "b": Vector2(105.0, 900.0), "width": 12.5, "markings": true},
	{"name": "Fourth St (S.V. Muzenda)", "a": Vector2(275.0, -700.0), "b": Vector2(275.0, 900.0), "width": 14.0, "markings": true},
	{"name": "Fifth St", "a": Vector2(490.0, -700.0), "b": Vector2(490.0, 900.0), "width": 11.5, "markings": false},
	{"name": "Sixth St", "a": Vector2(710.0, -700.0), "b": Vector2(710.0, 900.0), "width": 11.5, "markings": false},
]

## Dedicated CBD parking aprons & transit/service courts.
const PARKING_APRONS: Array[Dictionary] = [
	{"name": "FourthStKombiApron", "rect": Rect2(315.0, -85.0, 145.0, 130.0)},
	{"name": "EastgateServiceApron", "rect": Rect2(120.0, 175.0, 110.0, 42.0)},
	{"name": "JuliusNyerereParking", "rect": Rect2(-640.0, -245.0, 110.0, 52.0)},
	{"name": "CivicCentreParking", "rect": Rect2(-250.0, -165.0, 88.0, 75.0)},
	{"name": "CharterRdParking", "rect": Rect2(-445.0, 555.0, 160.0, 95.0)},
]

## Terrain shader that preserves Harare Highveld outside CBD, removes ALL green
## grass inside CBD (X: -900..+900, Z: -700..+900), and keeps park grass ONLY
## inside Africa Unity Square (~100m x 100m around its fountain).
const CBD_ZERO_GRASS_TERRAIN_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 cbd_min_xz = vec3(-900.0, 0.0, -700.0);
uniform vec3 cbd_max_xz = vec3(900.0, 0.0, 900.0);
uniform float cbd_edge_blend = 24.0;
uniform vec2 aus_center_xz = vec2(31.79, 33.17);
uniform float aus_half_extent = 50.0;

uniform vec3 red_earth_color : source_color = vec3(0.45, 0.24, 0.15);
uniform vec3 dark_earth_color : source_color = vec3(0.26, 0.16, 0.11);
uniform vec3 dry_veldt_color : source_color = vec3(0.47, 0.41, 0.24);
uniform vec3 green_veldt_color : source_color = vec3(0.23, 0.33, 0.17);
uniform vec3 granite_rock_color : source_color = vec3(0.38, 0.37, 0.34);
uniform vec3 cbd_subbase_color : source_color = vec3(0.16, 0.165, 0.175);
uniform vec3 aus_park_grass_color : source_color = vec3(0.18, 0.39, 0.16);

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
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p = p * 2.03 + vec2(17.1, 31.7);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float macro_n = fbm(xz * 0.0085);
	float mid_n = fbm(xz * 0.08);
	float micro_n = value_noise(xz * 0.65);

	float slope = 1.0 - clamp(normalize(v_world_normal).y, 0.0, 1.0);
	float vlei_factor = 1.0 - smoothstep(-4.0, 30.0, v_world_pos.y);
	vec3 veldt = mix(dry_veldt_color, green_veldt_color, clamp(mix(vlei_factor, macro_n, 0.55), 0.0, 1.0));
	vec3 soil = mix(dark_earth_color, red_earth_color, clamp(mid_n * 0.8 + micro_n * 0.3, 0.0, 1.0));
	vec3 highveld_col = mix(veldt, soil, smoothstep(0.08, 0.34, slope) * 0.8 + smoothstep(0.48, 0.75, mid_n) * 0.5);
	highveld_col = mix(highveld_col, granite_rock_color, smoothstep(0.25, 0.58, slope));

	// CBD urban mask (1.0 inside CBD, 0.0 outside)
	float mx = smoothstep(cbd_min_xz.x, cbd_min_xz.x + cbd_edge_blend, xz.x)
		* (1.0 - smoothstep(cbd_max_xz.x - cbd_edge_blend, cbd_max_xz.x, xz.x));
	float mz = smoothstep(cbd_min_xz.z, cbd_min_xz.z + cbd_edge_blend, xz.y)
		* (1.0 - smoothstep(cbd_max_xz.z - cbd_edge_blend, cbd_max_xz.z, xz.y));
	float cbd_mask = clamp(mx * mz, 0.0, 1.0);

	// Africa Unity Square park grass exception (~100m x 100m)
	vec2 aus_d = abs(xz - aus_center_xz);
	float aus_mask = (1.0 - smoothstep(aus_half_extent - 2.0, aus_half_extent, aus_d.x))
		* (1.0 - smoothstep(aus_half_extent - 2.0, aus_half_extent, aus_d.y));

	vec3 urban_subbase = cbd_subbase_color * mix(0.88, 1.10, micro_n);
	vec3 aus_lawn = aus_park_grass_color * mix(0.88, 1.12, mid_n * 0.6 + micro_n * 0.4);
	vec3 cbd_col = mix(urban_subbase, aus_lawn, aus_mask);

	ALBEDO = mix(highveld_col, cbd_col, cbd_mask) * mix(0.92, 1.08, micro_n);
	ROUGHNESS = clamp(mix(0.92, 0.89, cbd_mask), 0.85, 0.98);
	METALLIC = 0.0;
	SPECULAR = 0.12;
}
"""

const PARK_LAWN_PBR_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 lawn_emerald : source_color = vec3(0.16, 0.40, 0.15);
uniform vec3 lawn_clover : source_color = vec3(0.23, 0.46, 0.18);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float mow_stripe = 0.5 + 0.5 * sin(wp.x * 0.9);
	float blade = vnoise(wp * 5.5);
	vec3 col = mix(lawn_emerald, lawn_clover, mow_stripe * 0.35 + blade * 0.45);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.10;
}
"""

@export var auto_build_on_ready: bool = false
@export var build_colliders: bool = true

var _ground_height_fn: Callable = Callable()
var _built: bool = false
var _last_summary: Dictionary = {}

## Active road segments for both roadway rendering and non-road plaza cutouts.
var _road_polylines: Array[Dictionary] = []
var _road_segments: Array[Dictionary] = []
var _road_spatial_hash: Dictionary = {}

var _mat_urban_base: StandardMaterial3D = null
var _mat_asphalt: StandardMaterial3D = null
var _mat_parking: StandardMaterial3D = null
var _mat_plaza_concrete: StandardMaterial3D = null
var _mat_stone_paver: StandardMaterial3D = null
var _mat_curb: StandardMaterial3D = null
var _mat_brick_mall: StandardMaterial3D = null
var _mat_aus_lawn: ShaderMaterial = null
var _mat_marking_white: StandardMaterial3D = null
var _mat_marking_yellow: StandardMaterial3D = null
var _mat_planter_soil: StandardMaterial3D = null

static var _tex_cache: Dictionary = {}


func _ready() -> void:
	if auto_build_on_ready and not _built:
		build_cbd_ground()


func set_ground_height_provider(fn: Callable) -> void:
	_ground_height_fn = fn


func get_ground_height(x: float, z: float) -> float:
	return _sample_ground_y(x, z)


func get_cbd_bounds() -> Rect2:
	return Rect2(CBD_MIN_X, CBD_MIN_Z, CBD_MAX_X - CBD_MIN_X, CBD_MAX_Z - CBD_MIN_Z)


func get_africa_unity_square_bounds() -> Rect2:
	return Rect2(
		AUS_CENTER.x - AUS_HALF_EXTENT,
		AUS_CENTER.y - AUS_HALF_EXTENT,
		AUS_HALF_EXTENT * 2.0,
		AUS_HALF_EXTENT * 2.0
	)


static func _m_per_deg_lon() -> float:
	return 111320.0 * cos(deg_to_rad(ORIGIN_LAT))


static func _latlon_to_world_xz(lat: float, lon: float) -> Vector2:
	return Vector2(
		(lon - ORIGIN_LON) * _m_per_deg_lon(),
		-(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	)


## Masks all green grass out of the CBD on underlying terrain meshes (while
## preserving manicured park grass inside Africa Unity Square).
static func apply_cbd_grass_mask_to_terrain(terrain_root: Node) -> int:
	if not is_instance_valid(terrain_root):
		return 0
	var shader := Shader.new()
	shader.code = CBD_ZERO_GRASS_TERRAIN_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("cbd_min_xz", Vector3(CBD_MIN_X, 0.0, CBD_MIN_Z))
	mat.set_shader_parameter("cbd_max_xz", Vector3(CBD_MAX_X, 0.0, CBD_MAX_Z))
	mat.set_shader_parameter("cbd_edge_blend", CBD_EDGE_BLEND_M)
	mat.set_shader_parameter("aus_center_xz", AUS_CENTER)
	mat.set_shader_parameter("aus_half_extent", AUS_HALF_EXTENT)

	var masked_count: int = 0
	var stack: Array[Node] = [terrain_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for child: Node in cur.get_children():
			stack.append(child)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null and not mi.is_in_group("v5_cbd_urban_surface"):
				mi.material_override = mat
				masked_count += 1
	return masked_count


## Builds the complete Harare CBD urban ground surface suite with strict vertical layering.
func build_cbd_ground(height_fn: Callable = Callable()) -> Dictionary:
	if height_fn.is_valid():
		_ground_height_fn = height_fn
	_clear_children()
	_ensure_materials()
	_load_active_road_corridors()

	var st_base := SurfaceTool.new()
	st_base.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_plaza := SurfaceTool.new()
	st_plaza.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_stone := SurfaceTool.new()
	st_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_curb := SurfaceTool.new()
	st_curb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_asphalt := SurfaceTool.new()
	st_asphalt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_parking := SurfaceTool.new()
	st_parking.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_brick := SurfaceTool.new()
	st_brick.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_lawn := SurfaceTool.new()
	st_lawn.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_white := SurfaceTool.new()
	st_white.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_yellow := SurfaceTool.new()
	st_yellow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_soil := SurfaceTool.new()
	st_soil.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Continuous base urban concrete fill at Y_URBAN_BASE (0.00m) + raised
	#    non-road block plazas & sidewalks at Y_PLAZA_SIDEWALK (0.18m) with curbs.
	var plaza_cells: int = _build_cbd_block_plazas(st_base, st_plaza, st_stone, st_curb)

	# 2. First Street granite/brick pedestrian mall (0.192m).
	var mall_cells: int = _build_first_street_mall(st_brick, st_curb)

	# 3. Parking aprons & painted parking bays (0.050m).
	var apron_count: int = _build_parking_aprons(st_parking, st_curb, st_white)

	# 4. Dark weathered PBR asphalt CBD roadways (0.080m) & lane/crosswalk markings (0.100m).
	var road_segs: int = _build_cbd_roadways(st_asphalt, st_curb, st_white, st_yellow)

	# 5. Africa Unity Square manicured park grass quadrants, stone walkways, & fountain apron.
	var aus_quads: int = _build_africa_unity_square(st_lawn, st_stone, st_curb)

	# 6. Small CBD tree-pit planters (concrete rim + dark soil mulch, ZERO grass).
	var planter_count: int = _build_tree_pit_planters(st_curb, st_soil)

	_commit_surface_mesh("CBDUrbanBaseFill", st_base, _mat_urban_base, build_colliders, false)
	_commit_surface_mesh("CBDBlockPlazas", st_plaza, _mat_plaza_concrete, build_colliders, true)
	_commit_surface_mesh("CBDStonePaverPlazas", st_stone, _mat_stone_paver, build_colliders, true)
	_commit_surface_mesh("CBDRaisedCurbs", st_curb, _mat_curb, build_colliders, true)
	_commit_surface_mesh("CBDAsphaltRoadways", st_asphalt, _mat_asphalt, build_colliders, false)
	_commit_surface_mesh("CBDParkingAprons", st_parking, _mat_parking, build_colliders, false)
	_commit_surface_mesh("FirstStreetBrickMall", st_brick, _mat_brick_mall, build_colliders, true)
	_commit_surface_mesh("AfricaUnitySquareParkGrass", st_lawn, _mat_aus_lawn, build_colliders, false)
	_commit_surface_mesh("CBDRoadMarkingsWhite", st_white, _mat_marking_white, false, false)
	_commit_surface_mesh("CBDRoadMarkingsYellow", st_yellow, _mat_marking_yellow, false, false)
	_commit_surface_mesh("CBDPlanterSoil", st_soil, _mat_planter_soil, false, false)

	_built = true
	_last_summary = {
		"cbd_bounds": {"min_x": CBD_MIN_X, "max_x": CBD_MAX_X, "min_z": CBD_MIN_Z, "max_z": CBD_MAX_Z},
		"africa_unity_square_bounds": get_africa_unity_square_bounds(),
		"plaza_cells": plaza_cells,
		"mall_cells": mall_cells,
		"parking_aprons": apron_count,
		"road_segments": road_segs,
		"road_corridors_indexed": _road_segments.size(),
		"aus_lawn_quadrants": aus_quads,
		"tree_pit_planters": planter_count,
	}
	cbd_ground_ready.emit(_last_summary)
	return _last_summary


# ---------------------------------------------------------------------------
# Road Corridor Indexing (OSM + Fallback) for Non-Overlapping Plaza Cutouts
# ---------------------------------------------------------------------------

func _load_active_road_corridors() -> void:
	_road_polylines.clear()
	_road_segments.clear()
	_road_spatial_hash.clear()

	var loaded_osm: bool = false
	for json_path: String in OSM_CBD_JSON_PATHS:
		if not FileAccess.file_exists(json_path):
			continue
		var txt: String = FileAccess.get_file_as_string(json_path)
		var parsed: Variant = JSON.parse_string(txt)
		if not (parsed is Dictionary):
			continue
		var raw_roads: Variant = (parsed as Dictionary).get("roads", [])
		if not (raw_roads is Array):
			continue
		for road_var: Variant in (raw_roads as Array):
			if not (road_var is Dictionary):
				continue
			var road: Dictionary = road_var as Dictionary
			var kind: String = str(road.get("kind", "residential")).to_lower()
			if kind == "pedestrian" or not ROAD_WIDTH_BY_KIND.has(kind):
				continue
			var raw_pts: Variant = road.get("pts", [])
			if not (raw_pts is Array) or (raw_pts as Array).size() < 2:
				continue
			var pts := PackedVector2Array()
			for pt_var: Variant in (raw_pts as Array):
				if pt_var is Array and (pt_var as Array).size() >= 2:
					var arr: Array = pt_var as Array
					var p2: Vector2 = _latlon_to_world_xz(float(arr[0]), float(arr[1]))
					if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(p2) > 0.25:
						pts.append(p2)
			if pts.size() < 2:
				continue

			var rname: String = str(road.get("name", ""))
			var lanes: int = _parse_lanes(road.get("lanes", 2), kind)
			var base_w: float = float(ROAD_WIDTH_BY_KIND.get(kind, 7.2))
			var width: float = maxf(base_w, float(lanes) * 3.25)
			var has_markings: bool = kind in ["motorway", "trunk", "primary", "secondary", "tertiary", "residential"]
			_road_polylines.append({
				"name": rname,
				"pts": pts,
				"width": width,
				"lanes": lanes,
				"markings": has_markings,
			})
			_index_polyline_segments(pts, width * 0.5)
			loaded_osm = true

	# Fallback to canonical CBD arterial grid if OSM JSON files were not present
	if not loaded_osm:
		for street: Dictionary in CBD_STREETS:
			var a: Vector2 = street["a"] as Vector2
			var b: Vector2 = street["b"] as Vector2
			var w: float = float(street["width"])
			var pts := PackedVector2Array([a, b])
			_road_polylines.append({
				"name": str(street["name"]),
				"pts": pts,
				"width": w,
				"lanes": 4 if w >= 14.0 else 2,
				"markings": bool(street.get("markings", true)),
			})
			_index_polyline_segments(pts, w * 0.5)


func _index_polyline_segments(pts: PackedVector2Array, half_w: float) -> void:
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if a.distance_squared_to(b) < 0.04:
			continue
		var seg_idx: int = _road_segments.size()
		_road_segments.append({
			"a": a,
			"b": b,
			"ab": b - a,
			"len_sq": maxf(a.distance_squared_to(b), 0.0001),
			"half_w": half_w,
		})
		var pad: float = half_w + 2.0
		var min_cx: int = int(floor((minf(a.x, b.x) - pad) / ROAD_HASH_CELL_M))
		var max_cx: int = int(floor((maxf(a.x, b.x) + pad) / ROAD_HASH_CELL_M))
		var min_cz: int = int(floor((minf(a.y, b.y) - pad) / ROAD_HASH_CELL_M))
		var max_cz: int = int(floor((maxf(a.y, b.y) + pad) / ROAD_HASH_CELL_M))
		for cx: int in range(min_cx, max_cx + 1):
			for cz: int in range(min_cz, max_cz + 1):
				var key := Vector2i(cx, cz)
				if not _road_spatial_hash.has(key):
					_road_spatial_hash[key] = PackedInt32Array()
				var bucket: PackedInt32Array = _road_spatial_hash[key]
				bucket.append(seg_idx)
				_road_spatial_hash[key] = bucket


func _is_point_on_road(x: float, z: float, extra_margin: float = 0.0) -> bool:
	var p := Vector2(x, z)
	var min_cx: int = int(floor((x - extra_margin) / ROAD_HASH_CELL_M))
	var max_cx: int = int(floor((x + extra_margin) / ROAD_HASH_CELL_M))
	var min_cz: int = int(floor((z - extra_margin) / ROAD_HASH_CELL_M))
	var max_cz: int = int(floor((z + extra_margin) / ROAD_HASH_CELL_M))

	for cx: int in range(min_cx, max_cx + 1):
		for cz: int in range(min_cz, max_cz + 1):
			var key := Vector2i(cx, cz)
			if not _road_spatial_hash.has(key):
				continue
			var bucket: PackedInt32Array = _road_spatial_hash[key]
			for seg_idx: int in bucket:
				var seg: Dictionary = _road_segments[seg_idx]
				var a: Vector2 = seg["a"] as Vector2
				var ab: Vector2 = seg["ab"] as Vector2
				var len_sq: float = float(seg["len_sq"])
				var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
				var proj: Vector2 = a + ab * t
				var r: float = float(seg["half_w"]) + extra_margin
				if p.distance_squared_to(proj) <= r * r:
					return true
	return false


static func _parse_lanes(raw: Variant, kind: String) -> int:
	if raw is int:
		return clampi(raw as int, 1, 6)
	if raw is float:
		return clampi(int(raw), 1, 6)
	var s: String = str(raw).strip_edges()
	if s.is_valid_int():
		return clampi(s.to_int(), 1, 6)
	if kind == "trunk" or kind == "primary":
		return 3
	return 2


var _sampling_ground: bool = false

func _sample_ground_y(x: float, z: float) -> float:
	if _ground_height_fn.is_valid():
		var val: Variant = _ground_height_fn.call(x, z, true)
		if typeof(val) == TYPE_FLOAT or typeof(val) == TYPE_INT:
			var fval: float = float(val)
			if is_finite(fval):
				return fval
	return 0.0


func _is_in_africa_unity_square(x: float, z: float) -> bool:
	return absf(x - AUS_CENTER.x) <= AUS_HALF_EXTENT and absf(z - AUS_CENTER.y) <= AUS_HALF_EXTENT


func _is_in_first_street_mall(x: float, z: float) -> bool:
	return x >= FIRST_ST_MIN_X and x <= FIRST_ST_MAX_X and z >= FIRST_ST_MIN_Z and z <= FIRST_ST_MAX_Z


func _is_in_hero_stone_plaza(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	return RBZ_PLAZA_RECT.has_point(p) or JOINA_PLAZA_RECT.has_point(p) or EASTGATE_PLAZA_RECT.has_point(p)


func _is_in_parking_apron(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for ap: Dictionary in PARKING_APRONS:
		if (ap["rect"] as Rect2).has_point(p):
			return true
	return false


func _is_valid_plaza_point(x: float, z: float) -> bool:
	if _is_in_africa_unity_square(x, z) or _is_in_first_street_mall(x, z) or _is_in_parking_apron(x, z):
		return false
	if _is_point_on_road(x, z, ROAD_CUTOUT_MARGIN_M):
		return false
	return true


func _build_cbd_block_plazas(
	st_base: SurfaceTool,
	st_plaza: SurfaceTool,
	st_stone: SurfaceTool,
	st_curb: SurfaceTool
) -> int:
	var cells: int = 0
	var x: float = CBD_MIN_X
	while x < CBD_MAX_X - 0.5:
		var nx: float = minf(x + GRID_SUBDIV_M, CBD_MAX_X)
		var z: float = CBD_MIN_Z
		while z < CBD_MAX_Z - 0.5:
			var nz: float = minf(z + GRID_SUBDIV_M, CBD_MAX_Z)
			var cx: float = (x + nx) * 0.5
			var cz: float = (z + nz) * 0.5

			# Continuous dark urban sub-base at Y_URBAN_BASE (0.00m) everywhere except AUS
			if not _is_in_africa_unity_square(cx, cz):
				_add_draped_quad(st_base, x, z, nx, nz, Y_URBAN_BASE)

			if not _is_in_africa_unity_square(cx, cz) and not _is_in_first_street_mall(cx, cz) and not _is_in_parking_apron(cx, cz):
				# If far from any road corridor, emit one coarse 20m block plaza quad
				if not _is_point_on_road(cx, cz, GRID_SUBDIV_M * 0.85):
					var target_st: SurfaceTool = st_stone if _is_in_hero_stone_plaza(cx, cz) else st_plaza
					_add_draped_quad(target_st, x, z, nx, nz, Y_PLAZA_SIDEWALK)
					cells += 1
				else:
					# Near a road: adaptively subdivide into 5m sub-cells so concrete plazas
					# ONLY populate non-road block interiors and NEVER cover dark asphalt roads!
					var sub_dx: float = (nx - x) / float(PLAZA_FINE_DIVS)
					var sub_dz: float = (nz - z) / float(PLAZA_FINE_DIVS)
					for ix: int in range(PLAZA_FINE_DIVS):
						var sx0: float = x + float(ix) * sub_dx
						var sx1: float = sx0 + sub_dx
						var scx: float = (sx0 + sx1) * 0.5
						for iz: int in range(PLAZA_FINE_DIVS):
							var sz0: float = z + float(iz) * sub_dz
							var sz1: float = sz0 + sub_dz
							var scz: float = (sz0 + sz1) * 0.5
							if not _is_valid_plaza_point(scx, scz):
								continue
							var sub_st: SurfaceTool = st_stone if _is_in_hero_stone_plaza(scx, scz) else st_plaza
							_add_draped_quad(sub_st, sx0, sz0, sx1, sz1, Y_PLAZA_SIDEWALK)
							cells += 1

							# Add 12cm vertical concrete curb walls along edges bordering a road
							var curb_bot: float = Y_ROAD_ASPHALT - 0.02
							if _is_point_on_road(scx - sub_dx, scz, ROAD_CUTOUT_MARGIN_M):
								_add_curb_wall(st_curb, Vector2(sx0, sz1), Vector2(sx0, sz0), Y_PLAZA_SIDEWALK, curb_bot)
							if _is_point_on_road(scx + sub_dx, scz, ROAD_CUTOUT_MARGIN_M):
								_add_curb_wall(st_curb, Vector2(sx1, sz0), Vector2(sx1, sz1), Y_PLAZA_SIDEWALK, curb_bot)
							if _is_point_on_road(scx, scz - sub_dz, ROAD_CUTOUT_MARGIN_M):
								_add_curb_wall(st_curb, Vector2(sx0, sz0), Vector2(sx1, sz0), Y_PLAZA_SIDEWALK, curb_bot)
							if _is_point_on_road(scx, scz + sub_dz, ROAD_CUTOUT_MARGIN_M):
								_add_curb_wall(st_curb, Vector2(sx1, sz1), Vector2(sx0, sz1), Y_PLAZA_SIDEWALK, curb_bot)

				# Outer CBD perimeter curb skirts
				if is_equal_approx(x, CBD_MIN_X):
					_add_curb_wall(st_curb, Vector2(x, nz), Vector2(x, z), Y_PLAZA_SIDEWALK, -SKIRT_DROP_M)
				if is_equal_approx(nx, CBD_MAX_X):
					_add_curb_wall(st_curb, Vector2(nx, z), Vector2(nx, nz), Y_PLAZA_SIDEWALK, -SKIRT_DROP_M)
				if is_equal_approx(z, CBD_MIN_Z):
					_add_curb_wall(st_curb, Vector2(x, z), Vector2(nx, z), Y_PLAZA_SIDEWALK, -SKIRT_DROP_M)
				if is_equal_approx(nz, CBD_MAX_Z):
					_add_curb_wall(st_curb, Vector2(nx, nz), Vector2(x, nz), Y_PLAZA_SIDEWALK, -SKIRT_DROP_M)
			z = nz
		x = nx
	return cells


func _build_first_street_mall(st_brick: SurfaceTool, st_curb: SurfaceTool) -> int:
	var cells: int = 0
	var step: float = 14.0
	var x: float = FIRST_ST_MIN_X
	while x < FIRST_ST_MAX_X - 0.1:
		var nx: float = minf(x + step, FIRST_ST_MAX_X)
		var z: float = FIRST_ST_MIN_Z
		while z < FIRST_ST_MAX_Z - 0.1:
			var nz: float = minf(z + step, FIRST_ST_MAX_Z)
			_add_draped_quad(st_brick, x, z, nx, nz, Y_FIRST_ST_MALL)
			cells += 1
			z = nz
		x = nx

	# Raised granite border curbs framing First Street Mall
	var z_cur: float = FIRST_ST_MIN_Z
	while z_cur < FIRST_ST_MAX_Z - 0.1:
		var z_next: float = minf(z_cur + step, FIRST_ST_MAX_Z)
		_add_curb_wall(st_curb, Vector2(FIRST_ST_MIN_X, z_next), Vector2(FIRST_ST_MIN_X, z_cur), Y_FIRST_ST_MALL, Y_ROAD_ASPHALT - 0.02)
		_add_curb_wall(st_curb, Vector2(FIRST_ST_MAX_X, z_cur), Vector2(FIRST_ST_MAX_X, z_next), Y_FIRST_ST_MALL, Y_ROAD_ASPHALT - 0.02)
		z_cur = z_next
	return cells


func _build_parking_aprons(st_parking: SurfaceTool, st_curb: SurfaceTool, st_white: SurfaceTool) -> int:
	var count: int = 0
	for ap: Dictionary in PARKING_APRONS:
		var r: Rect2 = ap["rect"] as Rect2
		var step: float = 16.0
		var x: float = r.position.x
		while x < r.end.x - 0.1:
			var nx: float = minf(x + step, r.end.x)
			var z: float = r.position.y
			while z < r.end.y - 0.1:
				var nz: float = minf(z + step, r.end.y)
				_add_draped_quad(st_parking, x, z, nx, nz, Y_PARKING_APRON)
				z = nz
			x = nx

		# Perimeter curb rim around parking apron
		_add_curb_wall(st_curb, Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Y_PLAZA_SIDEWALK, Y_PARKING_APRON)
		_add_curb_wall(st_curb, Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y), Y_PLAZA_SIDEWALK, Y_PARKING_APRON)

		# Painted white parking bay lines (2.7m stall width, 5.2m depth)
		var bay_x: float = r.position.x + 6.0
		while bay_x < r.end.x - 6.0:
			_add_draped_quad(st_white, bay_x - 0.06, r.position.y + 3.0, bay_x + 0.06, r.position.y + 8.2, Y_PARKING_APRON + 0.012)
			if r.size.y > 40.0:
				_add_draped_quad(st_white, bay_x - 0.06, r.end.y - 8.2, bay_x + 0.06, r.end.y - 3.0, Y_PARKING_APRON + 0.012)
			bay_x += 3.2
		count += 1
	return count


func _build_cbd_roadways(
	st_asphalt: SurfaceTool,
	st_curb: SurfaceTool,
	st_white: SurfaceTool,
	st_yellow: SurfaceTool
) -> int:
	var seg_count: int = 0
	for road: Dictionary in _road_polylines:
		var pts: PackedVector2Array = road["pts"] as PackedVector2Array
		var width: float = float(road["width"])
		var lanes: int = int(road.get("lanes", 2))
		var has_markings: bool = bool(road.get("markings", true))
		var hw: float = width * 0.5

		for pi: int in range(pts.size() - 1):
			var a: Vector2 = pts[pi]
			var b: Vector2 = pts[pi + 1]
			var total_len: float = a.distance_to(b)
			if total_len < 0.4:
				continue
			var steps: int = maxi(1, int(ceil(total_len / ROAD_SUBDIV_M)))
			var dir: Vector2 = (b - a) / total_len
			var right := Vector2(-dir.y, dir.x)

			for s: int in range(steps):
				var p0: Vector2 = a.lerp(b, float(s) / float(steps))
				var p1: Vector2 = a.lerp(b, float(s + 1) / float(steps))
				var mid: Vector2 = (p0 + p1) * 0.5
				if mid.x < CBD_MIN_X - 40.0 or mid.x > CBD_MAX_X + 40.0 or mid.y < CBD_MIN_Z - 40.0 or mid.y > CBD_MAX_Z + 40.0:
					continue
				if _is_in_africa_unity_square(mid.x, mid.y) or _is_in_first_street_mall(mid.x, mid.y):
					continue

				var l0: Vector2 = p0 - right * hw
				var r0: Vector2 = p0 + right * hw
				var r1: Vector2 = p1 + right * hw
				var l1: Vector2 = p1 - right * hw

				_add_draped_ribbon_quad(st_asphalt, l0, r0, r1, l1, Y_ROAD_ASPHALT)
				# Flanking 10cm curb risers at road edges
				_add_curb_wall(st_curb, l0, l1, Y_PLAZA_SIDEWALK, Y_ROAD_ASPHALT - 0.02)
				_add_curb_wall(st_curb, r1, r0, Y_PLAZA_SIDEWALK, Y_ROAD_ASPHALT - 0.02)

				if has_markings:
					if lanes >= 4:
						# Double yellow centerline
						_add_draped_ribbon_quad(st_yellow, p0 - right * 0.22, p0 - right * 0.08, p1 - right * 0.08, p1 - right * 0.22, Y_ROAD_MARKING)
						_add_draped_ribbon_quad(st_yellow, p0 + right * 0.08, p0 + right * 0.22, p1 + right * 0.22, p1 + right * 0.08, Y_ROAD_MARKING)
					elif s % 2 == 0:
						_add_draped_ribbon_quad(st_yellow, p0 - right * 0.12, p0 + right * 0.12, p1 + right * 0.12, p1 - right * 0.12, Y_ROAD_MARKING)

					# Crisp white edge lines
					_add_draped_ribbon_quad(st_white, l0 + right * 0.32, l0 + right * 0.48, l1 + right * 0.48, l1 + right * 0.32, Y_ROAD_MARKING)
					_add_draped_ribbon_quad(st_white, r0 - right * 0.48, r0 - right * 0.32, r1 - right * 0.32, r1 - right * 0.48, Y_ROAD_MARKING)
				seg_count += 1
	return seg_count


func _build_africa_unity_square(st_lawn: SurfaceTool, st_stone: SurfaceTool, st_curb: SurfaceTool) -> int:
	var min_x: float = AUS_CENTER.x - AUS_HALF_EXTENT
	var max_x: float = AUS_CENTER.x + AUS_HALF_EXTENT
	var min_z: float = AUS_CENTER.y - AUS_HALF_EXTENT
	var max_z: float = AUS_CENTER.y + AUS_HALF_EXTENT

	# Outer stone sidewalk ring & fountain central plaza
	_add_draped_quad(st_stone, min_x, min_z, max_x, max_z, Y_PLAZA_SIDEWALK)
	_add_curb_wall(st_curb, Vector2(min_x, min_z), Vector2(max_x, min_z), Y_PLAZA_SIDEWALK, -SKIRT_DROP_M)
	_add_curb_wall(st_curb, Vector2(max_x, max_z), Vector2(min_x, max_z), Y_PLAZA_SIDEWALK, -SKIRT_DROP_M)
	_add_curb_wall(st_curb, Vector2(min_x, max_z), Vector2(min_x, min_z), Y_PLAZA_SIDEWALK, -SKIRT_DROP_M)
	_add_curb_wall(st_curb, Vector2(max_x, min_z), Vector2(max_x, max_z), Y_PLAZA_SIDEWALK, -SKIRT_DROP_M)

	# Four manicured park lawn quadrants around the central fountain plaza & radial walkways
	var inner_gap: float = AUS_FOUNTAIN_RADIUS * 0.68
	var outer_margin: float = 5.0
	var quads: Array[Rect2] = [
		Rect2(min_x + outer_margin, min_z + outer_margin, AUS_HALF_EXTENT - outer_margin - inner_gap, AUS_HALF_EXTENT - outer_margin - inner_gap),
		Rect2(AUS_CENTER.x + inner_gap, min_z + outer_margin, AUS_HALF_EXTENT - outer_margin - inner_gap, AUS_HALF_EXTENT - outer_margin - inner_gap),
		Rect2(min_x + outer_margin, AUS_CENTER.y + inner_gap, AUS_HALF_EXTENT - outer_margin - inner_gap, AUS_HALF_EXTENT - outer_margin - inner_gap),
		Rect2(AUS_CENTER.x + inner_gap, AUS_CENTER.y + inner_gap, AUS_HALF_EXTENT - outer_margin - inner_gap, AUS_HALF_EXTENT - outer_margin - inner_gap),
	]

	for q: Rect2 in quads:
		_add_draped_quad(st_lawn, q.position.x, q.position.y, q.end.x, q.end.y, Y_AUS_LAWN)
		_add_curb_wall(st_curb, Vector2(q.position.x, q.position.y), Vector2(q.end.x, q.position.y), Y_AUS_LAWN + 0.04, Y_PLAZA_SIDEWALK)
		_add_curb_wall(st_curb, Vector2(q.end.x, q.end.y), Vector2(q.position.x, q.end.y), Y_AUS_LAWN + 0.04, Y_PLAZA_SIDEWALK)
		_add_curb_wall(st_curb, Vector2(q.position.x, q.end.y), Vector2(q.position.x, q.position.y), Y_AUS_LAWN + 0.04, Y_PLAZA_SIDEWALK)
		_add_curb_wall(st_curb, Vector2(q.end.x, q.position.y), Vector2(q.end.x, q.end.y), Y_AUS_LAWN + 0.04, Y_PLAZA_SIDEWALK)

	return quads.size()


func _build_tree_pit_planters(st_curb: SurfaceTool, st_soil: SurfaceTool) -> int:
	var planters: Array[Vector2] = []
	# Along First Street Pedestrian Mall (dark mulch soil only — zero grass outside AUS)
	var z: float = FIRST_ST_MIN_Z + 22.0
	while z <= FIRST_ST_MAX_Z - 22.0:
		planters.append(Vector2(FIRST_ST_MIN_X + 4.5, z))
		planters.append(Vector2(FIRST_ST_MAX_X - 4.5, z))
		z += 32.0

	var half_p: float = 0.9
	for c: Vector2 in planters:
		if _is_point_on_road(c.x, c.y, 1.5):
			continue
		_add_draped_quad(st_soil, c.x - half_p, c.y - half_p, c.x + half_p, c.y + half_p, Y_PLANTER_TOP)
		_add_curb_wall(st_curb, Vector2(c.x - half_p, c.y - half_p), Vector2(c.x + half_p, c.y - half_p), Y_PLANTER_TOP + 0.05, Y_PLAZA_SIDEWALK)
		_add_curb_wall(st_curb, Vector2(c.x + half_p, c.y + half_p), Vector2(c.x - half_p, c.y + half_p), Y_PLANTER_TOP + 0.05, Y_PLAZA_SIDEWALK)
		_add_curb_wall(st_curb, Vector2(c.x - half_p, c.y + half_p), Vector2(c.x - half_p, c.y - half_p), Y_PLANTER_TOP + 0.05, Y_PLAZA_SIDEWALK)
		_add_curb_wall(st_curb, Vector2(c.x + half_p, c.y - half_p), Vector2(c.x + half_p, c.y + half_p), Y_PLANTER_TOP + 0.05, Y_PLAZA_SIDEWALK)

	return planters.size()


func _add_draped_quad(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y_offset: float) -> void:
	var p00 := Vector3(x0, _sample_ground_y(x0, z0) + y_offset, z0)
	var p10 := Vector3(x1, _sample_ground_y(x1, z0) + y_offset, z0)
	var p11 := Vector3(x1, _sample_ground_y(x1, z1) + y_offset, z1)
	var p01 := Vector3(x0, _sample_ground_y(x0, z1) + y_offset, z1)
	# World-scale UVs: 1 UV tile = 5m x 5m
	_add_upward_tri(st, p00, p10, p11, Vector2(x0, z0) * 0.2, Vector2(x1, z0) * 0.2, Vector2(x1, z1) * 0.2)
	_add_upward_tri(st, p00, p11, p01, Vector2(x0, z0) * 0.2, Vector2(x1, z1) * 0.2, Vector2(x0, z1) * 0.2)


func _add_draped_ribbon_quad(
	st: SurfaceTool,
	l0: Vector2,
	r0: Vector2,
	r1: Vector2,
	l1: Vector2,
	y_offset: float
) -> void:
	var p00 := Vector3(l0.x, _sample_ground_y(l0.x, l0.y) + y_offset, l0.y)
	var p10 := Vector3(r0.x, _sample_ground_y(r0.x, r0.y) + y_offset, r0.y)
	var p11 := Vector3(r1.x, _sample_ground_y(r1.x, r1.y) + y_offset, r1.y)
	var p01 := Vector3(l1.x, _sample_ground_y(l1.x, l1.y) + y_offset, l1.y)
	# World-scale UVs: 1 UV tile = 5m x 5m
	_add_upward_tri(st, p00, p10, p11, l0 * 0.2, r0 * 0.2, r1 * 0.2)
	_add_upward_tri(st, p00, p11, p01, l0 * 0.2, r1 * 0.2, l1 * 0.2)


func _add_curb_wall(st: SurfaceTool, a: Vector2, b: Vector2, top_off: float, bot_off: float) -> void:
	var ya_top: float = _sample_ground_y(a.x, a.y) + top_off
	var yb_top: float = _sample_ground_y(b.x, b.y) + top_off
	var ya_bot: float = _sample_ground_y(a.x, a.y) + bot_off
	var yb_bot: float = _sample_ground_y(b.x, b.y) + bot_off

	var va_top := Vector3(a.x, ya_top, a.y)
	var vb_top := Vector3(b.x, yb_top, b.y)
	var vb_bot := Vector3(b.x, yb_bot, b.y)
	var va_bot := Vector3(a.x, ya_bot, a.y)

	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(va_top)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(vb_top)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(vb_bot)

	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(va_top)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(vb_bot)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(va_bot)


func _add_upward_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2
) -> void:
	if (b - a).cross(c - a).y > 0.0:
		st.set_uv(uva)
		st.add_vertex(a)
		st.set_uv(uvc)
		st.add_vertex(c)
		st.set_uv(uvb)
		st.add_vertex(b)
	else:
		st.set_uv(uva)
		st.add_vertex(a)
		st.set_uv(uvb)
		st.add_vertex(b)
		st.set_uv(uvc)
		st.add_vertex(c)


func _commit_surface_mesh(
	node_name: String,
	st: SurfaceTool,
	mat: Material,
	with_collider: bool,
	cast_shadows: bool
) -> MeshInstance3D:
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return null

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("v5_cbd_urban_surface")
	add_child(mi)

	if with_collider:
		var sb := StaticBody3D.new()
		sb.name = node_name + "Collider"
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		sb.add_child(cs)
		mi.add_child(sb)

	return mi


# ---------------------------------------------------------------------------
# Realistic Photographic Poly Haven CC0 PBR Materials
# ---------------------------------------------------------------------------

static func _load_pbr_texture(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			_tex_cache[res_path] = loaded
			return loaded as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			var tex := ImageTexture.create_from_image(img)
			_tex_cache[res_path] = tex
			return tex
	return null


func _ensure_materials() -> void:
	if _mat_asphalt != null:
		return

	var asphalt_diff: Texture2D = _load_pbr_texture(TEX_ASPHALT_DIFF)
	var asphalt_nor: Texture2D = _load_pbr_texture(TEX_ASPHALT_NOR)
	var asphalt_rough: Texture2D = _load_pbr_texture(TEX_ASPHALT_ROUGH)

	var sidewalk_diff: Texture2D = _load_pbr_texture(TEX_SIDEWALK_DIFF)
	var sidewalk_nor: Texture2D = _load_pbr_texture(TEX_SIDEWALK_NOR)
	var sidewalk_rough: Texture2D = _load_pbr_texture(TEX_SIDEWALK_ROUGH)

	var brick_diff: Texture2D = _load_pbr_texture(TEX_BRICK_DIFF)
	var brick_nor: Texture2D = _load_pbr_texture(TEX_BRICK_NOR)
	var brick_rough: Texture2D = _load_pbr_texture(TEX_BRICK_ROUGH)

	# Continuous dark urban sub-base at Y=0.00m
	_mat_urban_base = StandardMaterial3D.new()
	_mat_urban_base.albedo_color = Color(0.24, 0.245, 0.255)
	_mat_urban_base.roughness = 0.94
	_mat_urban_base.metallic = 0.0
	if asphalt_diff != null:
		_mat_urban_base.albedo_texture = asphalt_diff
		_mat_urban_base.uv1_scale = Vector3(0.5, 0.5, 0.5)

	# Dark weathered Harare tarmac asphalt (Poly Haven CC0 PBR)
	_mat_asphalt = StandardMaterial3D.new()
	_mat_asphalt.albedo_color = Color(0.54, 0.55, 0.58)
	_mat_asphalt.roughness = 0.92
	_mat_asphalt.metallic = 0.0
	_mat_asphalt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_asphalt.uv1_scale = Vector3(1.0, 1.0, 1.0)
	if asphalt_diff != null:
		_mat_asphalt.albedo_texture = asphalt_diff
	else:
		_mat_asphalt.albedo_color = Color(0.14, 0.145, 0.155)
	if asphalt_nor != null:
		_mat_asphalt.normal_enabled = true
		_mat_asphalt.normal_texture = asphalt_nor
		_mat_asphalt.normal_scale = 1.15
	if asphalt_rough != null:
		_mat_asphalt.roughness_texture = asphalt_rough
		_mat_asphalt.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	# Parking aprons (slightly darker weathered asphalt)
	_mat_parking = _mat_asphalt.duplicate() as StandardMaterial3D
	_mat_parking.albedo_color = Color(0.46, 0.47, 0.50)

	# Concrete sidewalk & block plazas (Poly Haven CC0 PBR pavers)
	_mat_plaza_concrete = StandardMaterial3D.new()
	_mat_plaza_concrete.albedo_color = Color(0.84, 0.82, 0.78)
	_mat_plaza_concrete.roughness = 0.90
	_mat_plaza_concrete.metallic = 0.0
	_mat_plaza_concrete.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_plaza_concrete.uv1_scale = Vector3(1.25, 1.25, 1.25)
	if sidewalk_diff != null:
		_mat_plaza_concrete.albedo_texture = sidewalk_diff
	else:
		_mat_plaza_concrete.albedo_color = Color(0.52, 0.50, 0.46)
	if sidewalk_nor != null:
		_mat_plaza_concrete.normal_enabled = true
		_mat_plaza_concrete.normal_texture = sidewalk_nor
		_mat_plaza_concrete.normal_scale = 0.95
	if sidewalk_rough != null:
		_mat_plaza_concrete.roughness_texture = sidewalk_rough
		_mat_plaza_concrete.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	# Hero landmark stone paver plazas (warmer granite paver tint)
	_mat_stone_paver = _mat_plaza_concrete.duplicate() as StandardMaterial3D
	_mat_stone_paver.albedo_color = Color(0.90, 0.85, 0.78)
	_mat_stone_paver.uv1_scale = Vector3(1.8, 1.8, 1.8)

	# First Street Pedestrian Mall (Poly Haven CC0 brick pavers)
	_mat_brick_mall = StandardMaterial3D.new()
	_mat_brick_mall.albedo_color = Color(0.88, 0.78, 0.72)
	_mat_brick_mall.roughness = 0.88
	_mat_brick_mall.metallic = 0.0
	_mat_brick_mall.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_brick_mall.uv1_scale = Vector3(1.8, 1.8, 1.8)
	if brick_diff != null:
		_mat_brick_mall.albedo_texture = brick_diff
	else:
		_mat_brick_mall.albedo_color = Color(0.54, 0.34, 0.26)
	if brick_nor != null:
		_mat_brick_mall.normal_enabled = true
		_mat_brick_mall.normal_texture = brick_nor
		_mat_brick_mall.normal_scale = 1.0
	if brick_rough != null:
		_mat_brick_mall.roughness_texture = brick_rough
		_mat_brick_mall.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	# Africa Unity Square park lawn (ONLY grass in CBD)
	var sh_lawn := Shader.new()
	sh_lawn.code = PARK_LAWN_PBR_SHADER
	_mat_aus_lawn = ShaderMaterial.new()
	_mat_aus_lawn.shader = sh_lawn

	# Concrete curbs
	_mat_curb = StandardMaterial3D.new()
	_mat_curb.albedo_color = Color(0.62, 0.60, 0.56)
	_mat_curb.roughness = 0.88
	_mat_curb.metallic = 0.0
	if sidewalk_diff != null:
		_mat_curb.albedo_texture = sidewalk_diff
	if sidewalk_nor != null:
		_mat_curb.normal_enabled = true
		_mat_curb.normal_texture = sidewalk_nor
		_mat_curb.normal_scale = 0.7

	# Crisp weathered white & yellow Harare road markings
	_mat_marking_white = StandardMaterial3D.new()
	_mat_marking_white.albedo_color = Color(0.90, 0.89, 0.85)
	_mat_marking_white.roughness = 0.76
	_mat_marking_white.metallic = 0.0

	_mat_marking_yellow = StandardMaterial3D.new()
	_mat_marking_yellow.albedo_color = Color(0.92, 0.72, 0.16)
	_mat_marking_yellow.roughness = 0.74
	_mat_marking_yellow.metallic = 0.0

	_mat_planter_soil = StandardMaterial3D.new()
	_mat_planter_soil.albedo_color = Color(0.24, 0.16, 0.11)
	_mat_planter_soil.roughness = 0.95
	_mat_planter_soil.metallic = 0.0


func _clear_children() -> void:
	for child: Node in get_children():
		child.queue_free()

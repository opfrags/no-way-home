class_name V5CBDUrbanGround
extends Node3D
## =============================================================================
## No Way Home (V5) — Wave-9 Harare CBD Urban Ground & Joina City Promenade
## =============================================================================
## Provides:
##   - 2600m x 2600m ground plane (X in [-1300, 1300], Z in [-1300, 1300]) at Y = 0.000m
##   - Single flat seamless BoxShape3D walkable collider (ZERO ConcavePolygonShape3D
##     trimeshes — eliminates all invisible-wall edge snagging!)
##   - Crisp Harare CBD 90cm x 90cm weathered cool-grey concrete paving slabs
##     (res://assets/textures/pbr/harare_sidewalk_slabs/) with recessed normal-mapped
##     mortar joints and tangent generation across the CBD core (ZERO muddy brown tint!)
##   - Upgraded Joina City Plaza & Julius Nyerere Way Central Median Promenade aprons
##     at Y = 0.012m (cleanly below Y_AUS_LAWN = 0.014m & Y_ASPHALT = 0.045m), clipped
##     strictly outside road carriageways
##   - Crisp grey-and-charcoal interlocking concrete paver aprons for Harare Main Post
##     Office frontage, First Street Mall, and Africa Unity Square perimeter
##   - Smoothly blended outer Highveld dry-grass/earth horizon ring
##   - Continuous natural Harare shaded park grass lawn at Y = 0.014m for
##     Africa Unity Square oriented to AUS_BLOCK_CORNERS
##   - ZERO duplicate roads or markings (drawn strictly by V5CBDRoads)
## =============================================================================

signal cbd_ground_ready(summary: Dictionary)

## Expanded 2600m x 2600m walkable ground bounds.
const CBD_MIN_X: float = -1300.0
const CBD_MAX_X: float = 1300.0
const CBD_MIN_Z: float = -1300.0
const CBD_MAX_Z: float = 1300.0
const CBD_EDGE_BLEND_M: float = 24.0

## Inner urban concrete sidewalk paving extent; outer ring uses Highveld dry-grass/earth blend.
const URBAN_PAVING_HALF_EXTENT: float = 960.0

## OSM projection constants (matching V5CBDRoads).
const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0

## Africa Unity Square fountain center + exact real city block polygon from cbd_core.json
## (bounded by Nelson Mandela Ave N, Patrice Lumumba / 3rd St E, Jason Moyo Ave S,
## Sam Nujoma / 2nd St W — inset ~3m from all 4 avenue kerbs for clean sidewalk framing).
const AUS_CENTER: Vector2 = Vector2(31.79, 33.17)
const AUS_HALF_EXTENT: float = 50.0
const AUS_BLOCK_CORNERS: Array[Vector2] = [
	Vector2(-114.97, -61.04), # NW: Nelson Mandela Ave x Sam Nujoma (2nd St)
	Vector2(29.24, -93.83),   # NE: Nelson Mandela Ave x Patrice Lumumba (3rd St)
	Vector2(71.06, 81.43),    # SE: Jason Moyo Ave x Patrice Lumumba (3rd St)
	Vector2(-70.01, 119.72),  # SW: Jason Moyo Ave x Sam Nujoma (2nd St)
]

## Key pedestrian plaza & promenade precincts (Joina City, Julius Nyerere Way median,
## Harare Main Post Office, First Street Mall, Africa Unity Square perimeter).
const JOINA_PLAZA_CENTER: Vector2 = Vector2(-519.20, 289.00)
const JOINA_PLAZA_HALF: Vector2 = Vector2(52.0, 44.0)

## Joina City block plaza apron — clipped strictly inside the kerbs of Jason Moyo Ave (N),
## Mayor Urimbo Terrace (E), Agostinho Neto Ave (S), and Julius Nyerere Way NB (W).
const JOINA_PLAZA_CORNERS: Array[Vector2] = [
	Vector2(-556.0, 250.2), # NW: inset from Jason Moyo Ave S kerb & Julius Nyerere Way NB E kerb
	Vector2(-471.5, 232.0), # NE: inset from Jason Moyo Ave S kerb & Mayor Urimbo Terrace W kerb
	Vector2(-450.0, 313.5), # SE: inset from Agostinho Neto Ave N kerb & Mayor Urimbo Terrace W kerb
	Vector2(-562.8, 340.5), # SW: inset from Agostinho Neto Ave N kerb & Julius Nyerere Way NB E kerb
]

## Julius Nyerere Way central median promenade (south block, directly outside Joina City,
## strictly between NB and SB carriageways and outside Jason Moyo & Agostinho Neto intersections).
const NYERERE_MEDIAN_SOUTH_CORNERS: Array[Vector2] = [
	Vector2(-578.4, 252.8), # NW
	Vector2(-570.2, 252.8), # NE
	Vector2(-577.2, 338.0), # SE
	Vector2(-584.5, 338.0), # SW
]

## Julius Nyerere Way central median promenade (north block, extending past Harare Main Post Office,
## strictly between NB and SB carriageways and outside Nelson Mandela & Jason Moyo intersections).
const NYERERE_MEDIAN_NORTH_CORNERS: Array[Vector2] = [
	Vector2(-574.5, 58.0),  # NW
	Vector2(-564.2, 58.0),  # NE
	Vector2(-570.0, 238.5), # SE
	Vector2(-578.2, 238.5), # SW
]

## Harare Main Post Office frontage plaza apron along Julius Nyerere Way NB east kerb.
const POST_OFFICE_PLAZA_CORNERS: Array[Vector2] = [
	Vector2(-552.5, 110.0), # NW
	Vector2(-510.0, 110.0), # NE
	Vector2(-510.0, 190.0), # SE
	Vector2(-554.5, 190.0), # SW
]

const FIRST_STREET_PLAZA_CENTER: Vector2 = Vector2(-307.32, 22.11)
const FIRST_STREET_PLAZA_HALF: Vector2 = Vector2(26.0, 68.0)
const AUS_PROMENADE_EXPAND_M: float = 9.0

## Clean vertical levels (all strictly below Y_ASPHALT = 0.045m).
const Y_URBAN_BASE: float = 0.000
const Y_PLAZA_APRON: float = 0.012
const Y_AUS_LAWN: float = 0.014

## Outer horizon skirt half-extent for smooth horizon fade (eliminates abrupt tabletop cutoff).
const HORIZON_SKIRT_HALF_EXTENT: float = 2600.0

## Realistic Harare concrete sidewalk slab UV tiling: 2.7m tile (3x3 slabs) -> crisp 90cm x 90cm slabs.
const CONCRETE_TILE_M: float = 2.7
const PLAZA_PAVER_TILE_M: float = 2.4
const EARTH_TILE_M: float = 8.0
const GRASS_TILE_M: float = 5.0

## Real CC0 1K PBR texture paths (Harare tiled concrete paving slabs + interlocking plaza pavers).
const TEX_SIDEWALK_ALBEDO: String = "res://assets/textures/pbr/harare_sidewalk_slabs/albedo.jpg"
const TEX_SIDEWALK_NORMAL: String = "res://assets/textures/pbr/harare_sidewalk_slabs/normal.jpg"
const TEX_SIDEWALK_ROUGH: String = "res://assets/textures/pbr/harare_sidewalk_slabs/roughness.jpg"

const TEX_PLAZA_ALBEDO: String = "res://assets/textures/pbr/harare_sidewalk_slabs/plaza_albedo.jpg"
const TEX_PLAZA_NORMAL: String = "res://assets/textures/pbr/harare_sidewalk_slabs/plaza_normal.jpg"
const TEX_PLAZA_ROUGH: String = "res://assets/textures/pbr/harare_sidewalk_slabs/plaza_roughness.jpg"

const TEX_EARTH_ALBEDO: String = "res://assets/textures/pbr/harare_earth/albedo.jpg"
const TEX_EARTH_NORMAL: String = "res://assets/textures/pbr/harare_earth/normal.jpg"
const TEX_EARTH_ROUGH: String = "res://assets/textures/pbr/harare_earth/roughness.jpg"

const TEX_GRASS_ALBEDO: String = "res://assets/textures/pbr/grass_highveld/albedo.jpg"
const TEX_GRASS_NORMAL: String = "res://assets/textures/pbr/grass_highveld/normal.jpg"
const TEX_GRASS_ROUGH: String = "res://assets/textures/pbr/grass_highveld/roughness.jpg"

## Terrain shader kept for V5HarareWorldTerrainHook compatibility (masks green
## savanna grass out of CBD while keeping Africa Unity Square park lawn).
const CBD_ZERO_GRASS_TERRAIN_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 cbd_min_xz = vec3(-1300.0, 0.0, -1300.0);
uniform vec3 cbd_max_xz = vec3(1300.0, 0.0, 1300.0);
uniform float cbd_edge_blend = 24.0;
uniform vec2 aus_center_xz = vec2(31.79, 33.17);
uniform float aus_half_extent = 50.0;

uniform vec3 red_earth_color : source_color = vec3(0.45, 0.24, 0.15);
uniform vec3 dark_earth_color : source_color = vec3(0.26, 0.16, 0.11);
uniform vec3 dry_veldt_color : source_color = vec3(0.47, 0.41, 0.24);
uniform vec3 green_veldt_color : source_color = vec3(0.23, 0.33, 0.17);
uniform vec3 granite_rock_color : source_color = vec3(0.38, 0.37, 0.34);
uniform vec3 cbd_subbase_color : source_color = vec3(0.41, 0.42, 0.43);
uniform vec3 aus_park_grass_color : source_color = vec3(0.302, 0.373, 0.204);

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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float micro_n = value_noise(xz * 0.65);

	float mx = smoothstep(cbd_min_xz.x, cbd_min_xz.x + cbd_edge_blend, xz.x)
		* (1.0 - smoothstep(cbd_max_xz.x - cbd_edge_blend, cbd_max_xz.x, xz.x));
	float mz = smoothstep(cbd_min_xz.z, cbd_min_xz.z + cbd_edge_blend, xz.y)
		* (1.0 - smoothstep(cbd_max_xz.z - cbd_edge_blend, cbd_max_xz.z, xz.y));
	float cbd_mask = clamp(mx * mz, 0.0, 1.0);

	vec2 aus_d = abs(xz - aus_center_xz);
	float aus_mask = (1.0 - smoothstep(aus_half_extent - 2.0, aus_half_extent, aus_d.x))
		* (1.0 - smoothstep(aus_half_extent - 2.0, aus_half_extent, aus_d.y));

	vec3 cbd_col = mix(cbd_subbase_color, aus_park_grass_color, aus_mask);
	vec3 outer_col = mix(red_earth_color, dry_veldt_color, micro_n * 0.4);
	ALBEDO = mix(outer_col, cbd_col, cbd_mask) * mix(0.94, 1.06, micro_n);
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	SPECULAR = 0.10;
}
"""

@export var auto_build_on_ready: bool = false
@export var build_colliders: bool = true

var _ground_height_fn: Callable = Callable()
var _built: bool = false
var _last_summary: Dictionary = {}

## Smooth outer horizon blend shader (blends seamlessly from weathered cool-grey CBD concrete at 960m
## through muted Highveld earth into soft horizon distance haze — no abrupt tabletop cutoff).
const OUTER_HORIZON_BLEND_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D earth_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform float inner_extent = 960.0;
uniform float blend_width = 160.0;
uniform float outer_extent = 2600.0;
uniform float concrete_tile_m = 2.7;
uniform vec3 concrete_tint : source_color = vec3(0.76, 0.78, 0.80);
uniform vec3 earth_tint : source_color = vec3(0.58, 0.55, 0.45);
uniform vec3 horizon_haze : source_color = vec3(0.68, 0.72, 0.76);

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
	vec2 xz = v_world_pos.xz;
	float edge_d = max(abs(xz.x), abs(xz.y)) - inner_extent;
	float n = vnoise(xz * 0.018) * 32.0 - 16.0;
	float earth_t = smoothstep(0.0, blend_width, edge_d + n);

	vec3 c_col = texture(concrete_albedo, xz / max(concrete_tile_m, 0.1)).rgb * concrete_tint;
	vec3 e_col = texture(earth_albedo, xz / 8.0).rgb * earth_tint;
	vec3 base_col = mix(c_col, e_col, earth_t);

	float rad_d = max(abs(xz.x), abs(xz.y));
	float horizon_t = smoothstep(inner_extent + 340.0, outer_extent - 120.0, rad_d);
	ALBEDO = mix(base_col, horizon_haze, horizon_t * 0.82);
	NORMAL_MAP = texture(earth_normal, xz / 8.0).rgb;
	NORMAL_MAP_DEPTH = mix(0.25, 0.50, earth_t) * (1.0 - horizon_t);
	ROUGHNESS = mix(0.86, 0.96, earth_t);
	METALLIC = 0.0;
	SPECULAR = 0.14;
}
"""

var _mat_sidewalk_base: StandardMaterial3D = null
var _mat_joina_promenade: StandardMaterial3D = null
var _mat_plaza_pavers: StandardMaterial3D = null
var _mat_outer_earth: Material = null
var _mat_aus_lawn: StandardMaterial3D = null

static var _tex_cache: Dictionary = {}


func _ready() -> void:
	if auto_build_on_ready and not _built:
		build_cbd_ground()


func set_ground_height_provider(fn: Callable) -> void:
	_ground_height_fn = fn


func get_ground_height(_x: float, _z: float) -> float:
	return Y_URBAN_BASE


func get_cbd_bounds() -> Rect2:
	return Rect2(CBD_MIN_X, CBD_MIN_Z, CBD_MAX_X - CBD_MIN_X, CBD_MAX_Z - CBD_MIN_Z)


func get_africa_unity_square_bounds() -> Rect2:
	var min_x: float = AUS_BLOCK_CORNERS[0].x
	var max_x: float = AUS_BLOCK_CORNERS[0].x
	var min_z: float = AUS_BLOCK_CORNERS[0].y
	var max_z: float = AUS_BLOCK_CORNERS[0].y
	for p: Vector2 in AUS_BLOCK_CORNERS:
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_z = minf(min_z, p.y)
		max_z = maxf(max_z, p.y)
	return Rect2(min_x, min_z, max_x - min_x, max_z - min_z)


static func _m_per_deg_lon() -> float:
	return 111320.0 * cos(deg_to_rad(ORIGIN_LAT))


static func _latlon_to_world_xz(lat: float, lon: float) -> Vector2:
	return Vector2(
		(lon - ORIGIN_LON) * _m_per_deg_lon(),
		-(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	)


## Masks green grass out of the CBD on underlying terrain meshes (preserving AUS lawn).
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


func build_cbd_ground(height_fn: Callable = Callable()) -> Dictionary:
	if height_fn.is_valid():
		_ground_height_fn = height_fn
	_clear_children()
	_ensure_materials()

	# 1. Single flat seamless BoxShape3D walkable collider (2600m x 2600m, top at Y = 0.000m).
	#    NO ConcavePolygonShape3D trimeshes anywhere!
	if build_colliders:
		_build_single_box_collider()

	# 2. Continuous CBD tiled cool-grey concrete paving slab sidewalk base at Y = 0.000m ([-960, 960]^2).
	var inner_min: float = -URBAN_PAVING_HALF_EXTENT
	var inner_max: float = URBAN_PAVING_HALF_EXTENT
	_create_flat_quad_mesh(
		"CBDConcreteSidewalkBase",
		inner_min, inner_min, inner_max, inner_max,
		Y_URBAN_BASE,
		CONCRETE_TILE_M,
		_mat_sidewalk_base
	)

	# 3. Joina City Plaza, Julius Nyerere Way Central Median Promenade, Harare Main Post Office,
	#    First Street Mall, and Africa Unity Square perimeter aprons at Y = 0.012m
	#    (cleanly below Y_AUS_LAWN = 0.014m & Y_ASPHALT = 0.045m, clipped strictly outside roads).
	_build_interlocking_plaza_aprons()

	# 4. Smoothly blended outer Highveld horizon ring framing [-2600, 2600]^2 around [-960, 960]^2 at Y = 0.000m.
	var outer_min: float = -HORIZON_SKIRT_HALF_EXTENT
	var outer_max: float = HORIZON_SKIRT_HALF_EXTENT
	var st_earth := SurfaceTool.new()
	st_earth.begin(Mesh.PRIMITIVE_TRIANGLES)
	# North strip
	_add_flat_quad(st_earth, outer_min, outer_min, outer_max, inner_min, Y_URBAN_BASE, EARTH_TILE_M)
	# South strip
	_add_flat_quad(st_earth, outer_min, inner_max, outer_max, outer_max, Y_URBAN_BASE, EARTH_TILE_M)
	# West strip
	_add_flat_quad(st_earth, outer_min, inner_min, inner_min, inner_max, Y_URBAN_BASE, EARTH_TILE_M)
	# East strip
	_add_flat_quad(st_earth, inner_max, inner_min, outer_max, inner_max, Y_URBAN_BASE, EARTH_TILE_M)
	st_earth.generate_normals()
	st_earth.generate_tangents()
	var mi_earth := MeshInstance3D.new()
	mi_earth.name = "HighveldOuterEarthVerges"
	mi_earth.mesh = st_earth.commit()
	mi_earth.material_override = _mat_outer_earth
	mi_earth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi_earth.add_to_group("v5_cbd_urban_surface")
	add_child(mi_earth)

	# 5. Africa Unity Square continuous natural shaded Harare green grass lawn filling its real
	#    city block between Nelson Mandela Ave, Patrice Lumumba (3rd St), Jason Moyo Ave, and
	#    Sam Nujoma (2nd St) at Y = 0.014m (< Y_ASPHALT = 0.045m).
	_create_oriented_quad_mesh(
		"AfricaUnitySquareParkGrass",
		AUS_BLOCK_CORNERS,
		Y_AUS_LAWN,
		GRASS_TILE_M,
		_mat_aus_lawn
	)

	_built = true
	_last_summary = {
		"cbd_bounds": {
			"min_x": CBD_MIN_X,
			"max_x": CBD_MAX_X,
			"min_z": CBD_MIN_Z,
			"max_z": CBD_MAX_Z,
		},
		"ground_size_m": Vector2(CBD_MAX_X - CBD_MIN_X, CBD_MAX_Z - CBD_MIN_Z),
		"collider_type": "BoxShape3D" if build_colliders else "none",
		"sidewalk_tile_m": CONCRETE_TILE_M,
		"plaza_aprons": 6,
		"plaza_apron_y": Y_PLAZA_APRON,
		"africa_unity_square_bounds": get_africa_unity_square_bounds(),
		"aus_lawn_y": Y_AUS_LAWN,
		"duplicate_roads_emitted": 0,
	}
	cbd_ground_ready.emit(_last_summary)
	return _last_summary


func _build_interlocking_plaza_aprons() -> void:
	# 1. Joina City pedestrian plaza apron (Jason Moyo Ave & Julius Nyerere Way precinct):
	#    weathered cool-grey 90cm x 90cm square concrete paving slabs, clipped strictly outside roads.
	_create_oriented_quad_mesh(
		"JoinaCityPaverPlazaApron",
		JOINA_PLAZA_CORNERS,
		Y_PLAZA_APRON,
		CONCRETE_TILE_M,
		_mat_joina_promenade
	)

	# 2. Julius Nyerere Way wide central median promenade directly outside Joina City (south block).
	_create_oriented_quad_mesh(
		"JuliusNyerereMedianSouthPromenade",
		NYERERE_MEDIAN_SOUTH_CORNERS,
		Y_PLAZA_APRON,
		CONCRETE_TILE_M,
		_mat_joina_promenade
	)

	# 3. Julius Nyerere Way central median promenade extending north past Harare Main Post Office.
	_create_oriented_quad_mesh(
		"JuliusNyerereMedianNorthPromenade",
		NYERERE_MEDIAN_NORTH_CORNERS,
		Y_PLAZA_APRON,
		CONCRETE_TILE_M,
		_mat_joina_promenade
	)

	# 4. Harare Main Post Office frontage interlocking cool-grey concrete paver apron.
	_create_oriented_quad_mesh(
		"HarareMainPostOfficePlazaApron",
		POST_OFFICE_PLAZA_CORNERS,
		Y_PLAZA_APRON,
		PLAZA_PAVER_TILE_M,
		_mat_plaza_pavers
	)

	# 5. First Street Mall pedestrianized cool-grey interlocking concrete paver promenade apron.
	_create_flat_quad_mesh(
		"FirstStreetMallPaverPlazaApron",
		FIRST_STREET_PLAZA_CENTER.x - FIRST_STREET_PLAZA_HALF.x,
		FIRST_STREET_PLAZA_CENTER.y - FIRST_STREET_PLAZA_HALF.y,
		FIRST_STREET_PLAZA_CENTER.x + FIRST_STREET_PLAZA_HALF.x,
		FIRST_STREET_PLAZA_CENTER.y + FIRST_STREET_PLAZA_HALF.y,
		Y_PLAZA_APRON,
		PLAZA_PAVER_TILE_M,
		_mat_plaza_pavers
	)

	# 6. Africa Unity Square perimeter interlocking concrete paver promenade framing all 4 sides.
	var aus_promenade_corners: Array[Vector2] = _expand_polygon_outward(
		AUS_BLOCK_CORNERS,
		AUS_PROMENADE_EXPAND_M
	)
	_create_oriented_quad_mesh(
		"AfricaUnitySquarePaverPromenade",
		aus_promenade_corners,
		Y_PLAZA_APRON,
		PLAZA_PAVER_TILE_M,
		_mat_plaza_pavers
	)


static func _expand_polygon_outward(corners: Array[Vector2], margin_m: float) -> Array[Vector2]:
	var expanded: Array[Vector2] = []
	if corners.is_empty():
		return expanded
	var centroid := Vector2.ZERO
	for p: Vector2 in corners:
		centroid += p
	centroid /= float(corners.size())
	for p: Vector2 in corners:
		var dir: Vector2 = p - centroid
		var len_d: float = dir.length()
		if len_d > 0.001:
			expanded.append(p + (dir / len_d) * margin_m)
		else:
			expanded.append(p)
	return expanded


func _build_single_box_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "CBDUrbanWalkableGroundCollider"
	body.add_to_group("v5_cbd_urban_surface")

	var col := CollisionShape3D.new()
	col.name = "WalkableGroundBoxShape"
	var box := BoxShape3D.new()
	box.size = Vector3(CBD_MAX_X - CBD_MIN_X, 1.0, CBD_MAX_Z - CBD_MIN_Z)
	col.shape = box
	# Top face sits cleanly at Y = 0.000m
	col.position = Vector3(
		(CBD_MIN_X + CBD_MAX_X) * 0.5,
		Y_URBAN_BASE - 0.5,
		(CBD_MIN_Z + CBD_MAX_Z) * 0.5
	)
	body.add_child(col)
	add_child(body)


func _create_oriented_quad_mesh(
	node_name: String,
	corners: Array[Vector2],
	y: float,
	tile_m: float,
	mat: Material
) -> void:
	if corners.size() < 4:
		return
	var inv_t: float = 1.0 / maxf(tile_m, 0.1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var p0 := Vector3(corners[0].x, y, corners[0].y)
	var p1 := Vector3(corners[1].x, y, corners[1].y)
	var p2 := Vector3(corners[2].x, y, corners[2].y)
	var p3 := Vector3(corners[3].x, y, corners[3].y)

	var uv0 := Vector2(corners[0].x * inv_t, corners[0].y * inv_t)
	var uv1 := Vector2(corners[1].x * inv_t, corners[1].y * inv_t)
	var uv2 := Vector2(corners[2].x * inv_t, corners[2].y * inv_t)
	var uv3 := Vector2(corners[3].x * inv_t, corners[3].y * inv_t)

	# Ensure upward-facing CW winding when viewed from +Y: (p2 - p0).cross(p1 - p0).y > 0
	var flip: bool = (p2 - p0).cross(p1 - p0).y < 0.0
	if not flip:
		st.set_normal(Vector3.UP); st.set_uv(uv0); st.add_vertex(p0)
		st.set_normal(Vector3.UP); st.set_uv(uv1); st.add_vertex(p1)
		st.set_normal(Vector3.UP); st.set_uv(uv2); st.add_vertex(p2)
		st.set_normal(Vector3.UP); st.set_uv(uv0); st.add_vertex(p0)
		st.set_normal(Vector3.UP); st.set_uv(uv2); st.add_vertex(p2)
		st.set_normal(Vector3.UP); st.set_uv(uv3); st.add_vertex(p3)
	else:
		st.set_normal(Vector3.UP); st.set_uv(uv0); st.add_vertex(p0)
		st.set_normal(Vector3.UP); st.set_uv(uv2); st.add_vertex(p2)
		st.set_normal(Vector3.UP); st.set_uv(uv1); st.add_vertex(p1)
		st.set_normal(Vector3.UP); st.set_uv(uv0); st.add_vertex(p0)
		st.set_normal(Vector3.UP); st.set_uv(uv3); st.add_vertex(p3)
		st.set_normal(Vector3.UP); st.set_uv(uv2); st.add_vertex(p2)

	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("v5_cbd_urban_surface")
	add_child(mi)


func _create_flat_quad_mesh(
	node_name: String,
	x0: float,
	z0: float,
	x1: float,
	z1: float,
	y: float,
	tile_m: float,
	mat: Material
) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_flat_quad(st, x0, z0, x1, z1, y, tile_m)
	st.generate_normals()
	st.generate_tangents()

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("v5_cbd_urban_surface")
	add_child(mi)


static func _add_flat_quad(
	st: SurfaceTool,
	x0: float,
	z0: float,
	x1: float,
	z1: float,
	y: float,
	tile_m: float
) -> void:
	var inv_t: float = 1.0 / maxf(tile_m, 0.1)
	var u0: float = x0 * inv_t
	var u1: float = x1 * inv_t
	var v0: float = z0 * inv_t
	var v1: float = z1 * inv_t

	var p0 := Vector3(x0, y, z0)
	var p1 := Vector3(x1, y, z0)
	var p2 := Vector3(x1, y, z1)
	var p3 := Vector3(x0, y, z1)

	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(u0, v0))
	st.add_vertex(p0)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(u1, v0))
	st.add_vertex(p1)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(u1, v1))
	st.add_vertex(p2)

	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(u0, v0))
	st.add_vertex(p0)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(u1, v1))
	st.add_vertex(p2)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(u0, v1))
	st.add_vertex(p3)


func _ensure_materials() -> void:
	if _mat_sidewalk_base == null:
		# Crisp Harare CBD 90cm x 90cm weathered cool-grey concrete paving slabs with recessed
		# mortar joints — stays authentic neutral grey even under warm golden-hour sunlight.
		_mat_sidewalk_base = _make_pbr_material(
			TEX_SIDEWALK_ALBEDO,
			TEX_SIDEWALK_NORMAL,
			TEX_SIDEWALK_ROUGH,
			Color(0.76, 0.78, 0.80),
			0.86,
			0.65,
			0.18
		)
	if _mat_joina_promenade == null:
		# Joina City Plaza & Julius Nyerere Way central median promenade: clean architectural
		# cool-grey 90cm x 90cm concrete paving slabs (zero brown dirt cast).
		_mat_joina_promenade = _make_pbr_material(
			TEX_SIDEWALK_ALBEDO,
			TEX_SIDEWALK_NORMAL,
			TEX_SIDEWALK_ROUGH,
			Color(0.79, 0.81, 0.84),
			0.85,
			0.65,
			0.19
		)
	if _mat_plaza_pavers == null:
		# Crisp grey-and-subtle-charcoal interlocking concrete pavers for Harare Main Post Office,
		# First Street Mall, and Africa Unity Square perimeter walkways (zero warm/brown cast).
		_mat_plaza_pavers = _make_pbr_material(
			TEX_PLAZA_ALBEDO,
			TEX_PLAZA_NORMAL,
			TEX_PLAZA_ROUGH,
			Color(0.74, 0.77, 0.80),
			0.85,
			0.65,
			0.19
		)
	if _mat_outer_earth == null:
		# Smoothly blended Highveld outer horizon ring (eliminates abrupt tabletop cutoff).
		var shader := Shader.new()
		shader.code = OUTER_HORIZON_BLEND_SHADER
		var smat := ShaderMaterial.new()
		smat.shader = shader
		smat.set_shader_parameter("inner_extent", URBAN_PAVING_HALF_EXTENT)
		smat.set_shader_parameter("blend_width", 160.0)
		smat.set_shader_parameter("outer_extent", HORIZON_SKIRT_HALF_EXTENT)
		smat.set_shader_parameter("concrete_tile_m", CONCRETE_TILE_M)
		smat.set_shader_parameter("concrete_tint", Color(0.76, 0.78, 0.80))
		smat.set_shader_parameter("earth_tint", Color(0.58, 0.55, 0.45))
		smat.set_shader_parameter("horizon_haze", Color(0.68, 0.72, 0.76))
		var t_ea: Texture2D = _load_texture(TEX_EARTH_ALBEDO)
		if t_ea != null:
			smat.set_shader_parameter("earth_albedo", t_ea)
		var t_en: Texture2D = _load_texture(TEX_EARTH_NORMAL)
		if t_en != null:
			smat.set_shader_parameter("earth_normal", t_en)
		var t_ca: Texture2D = _load_texture(TEX_SIDEWALK_ALBEDO)
		if t_ca != null:
			smat.set_shader_parameter("concrete_albedo", t_ca)
		_mat_outer_earth = smat
	if _mat_aus_lawn == null:
		# Realistic rich shaded Harare park grass for Africa Unity Square (not neon lime green).
		_mat_aus_lawn = _make_pbr_material(
			TEX_GRASS_ALBEDO,
			TEX_GRASS_NORMAL,
			TEX_GRASS_ROUGH,
			Color(0.68, 0.96, 0.85),
			0.90,
			0.45,
			0.16
		)


static func _make_pbr_material(
	albedo_path: String,
	normal_path: String,
	rough_path: String,
	tint: Color,
	roughness_val: float,
	normal_scale: float,
	specular_val: float = 0.20
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness_val
	mat.metallic = 0.0
	mat.metallic_specular = specular_val
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var tex_albedo: Texture2D = _load_texture(albedo_path)
	if tex_albedo != null:
		mat.albedo_texture = tex_albedo

	var tex_normal: Texture2D = _load_texture(normal_path)
	if tex_normal != null:
		mat.normal_enabled = true
		mat.normal_texture = tex_normal
		mat.normal_scale = normal_scale

	var tex_rough: Texture2D = _load_texture(rough_path)
	if tex_rough != null:
		mat.roughness_texture = tex_rough

	return mat


static func _load_texture(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			tex = res as Texture2D

	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.new()
			if img.load(abs_path) == OK and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)

	_tex_cache[res_path] = tex
	return tex


func _clear_children() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

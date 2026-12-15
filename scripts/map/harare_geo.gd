extends RefCounted
## =============================================================================
## No Way Home — HarareGeo (the ONE coordinate contract for the whole map)
## -----------------------------------------------------------------------------
## Every zone, road and building in this project is placed through this class,
## so Central Harare, Mbare, Westgate and Borrowdale line up at true distances
## with zero seams. Nothing else may invent its own origin.
##
## Contract (do not change without updating every zone + MAP_CONTRACT.md):
##   1 unit = 1 metre.  +X = east.  -Z = north.  +Y = up.  Ground plane y = 0.
##   World origin = Samora Machel Ave x Julius Nyerere Way, Harare CBD
##   (-17.8292, 31.0522). Harare sits ~1490 m above sea level; we do NOT bake
##   that altitude into Y — terrain height is relative to the CBD datum.
##
## No nodes: pure static helpers, safe to call from tools and tests.
##
## Extension notes for other agents:
##   Terrain height sampling belongs in terrain_builder.gd; ask it for Y and
##   keep using to_world() for X/Z so streaming cells stay aligned.
## =============================================================================

class_name HarareGeo

const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0
const DEFAULT_DATUM_ALTITUDE_M: float = 1490.0


## Metres per degree of longitude at Harare's latitude (~105.9 km).
static func m_per_deg_lon() -> float:
	return 111320.0 * cos(deg_to_rad(ORIGIN_LAT))


## Latitude/longitude -> world metres (y = 0; caller adds terrain height).
static func to_world(lat: float, lon: float) -> Vector3:
	var x: float = (lon - ORIGIN_LON) * m_per_deg_lon()
	var z: float = -(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	return Vector3(x, 0.0, z)


## OSM geometry arrays ([[lat, lon], ...]) -> world-space polyline.
static func path_to_world(pts: Array) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for p: Variant in pts:
		var pair: Array = p as Array
		if pair.size() < 2:
			continue
		out.append(to_world(float(pair[0]), float(pair[1])))
	return out


## Footprint polygon as Vector2 (x, z) for Geometry2D triangulation.
static func path_to_xz(pts: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var world: PackedVector3Array = path_to_world(pts)
	for v: Vector3 in world:
		out.append(Vector2(v.x, v.z))
	return out


static func centroid_xz(poly: PackedVector2Array) -> Vector2:
	if poly.is_empty():
		return Vector2.ZERO
	var sum: Vector2 = Vector2.ZERO
	for v: Vector2 in poly:
		sum += v
	return sum / float(poly.size())


## Signed area in the XZ plane; used to normalise OSM winding order.
static func signed_area_xz(poly: PackedVector2Array) -> float:
	var total: float = 0.0
	for i: int in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		total += (a.x * b.y) - (b.x * a.y)
	return total * 0.5

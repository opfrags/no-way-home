extends RefCounted
## =============================================================================
## No Way Home — BuildingMass (Harare footprints extruded into walkable masses)
## -----------------------------------------------------------------------------
## Extrudes an OSM building footprint into walls + roof, written into a shared
## SurfaceTool so hundreds of CBD buildings collapse into a handful of meshes.
## These are massing blockouts, deliberately plain: the finished frontages and
## the 11 architecture studies replace them street by street (Phase 1 tasks 2-4).
##
## Heights: OSM building:levels when present (3.2 m per storey, Harare's typical
## commercial floor-to-floor), otherwise a class-based default.
##
## Extension notes for other agents:
##   Enterable buildings do NOT get a solid mass on the doorway side — call
##   ZoneBuilder.attach_doorways() which carves the threshold and streams the
##   interior with InteriorZone. Keep the mass for the other three walls.
## =============================================================================

class_name BuildingMass

const FLOOR_HEIGHT: float = 3.2


static func height_for(kind: String, levels: String) -> float:
	if levels != "":
		var n: int = int(levels)
		if n > 0:
			return clampf(float(n) * FLOOR_HEIGHT, 3.0, 160.0)
	match kind:
		"commercial", "office", "retail", "hotel":
			return 12.0
		"apartments", "residential":
			return 9.0
		"industrial", "warehouse":
			return 7.0
		"church", "cathedral", "civic", "public", "government":
			return 10.0
		"house", "detached", "semidetached_house", "bungalow":
			return 4.5
		"roof", "shed", "garage", "kiosk":
			return 2.8
		_:
			return 6.0


## Walls + roof for one closed footprint (world-space XZ, y = 0 base).
static func add_building(st: SurfaceTool, poly: PackedVector2Array, height: float, base_y: float = 0.0) -> void:
	if poly.size() < 3 or height <= 0.0:
		return
	var pts: PackedVector2Array = poly
	# OSM ways are inconsistently wound; normalise so walls face outward.
	if HarareGeo.signed_area_xz(pts) < 0.0:
		pts.reverse()

	for i: int in pts.size():
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[(i + 1) % pts.size()]
		if a2.distance_to(b2) < 0.05:
			continue
		var a: Vector3 = Vector3(a2.x, base_y, a2.y)
		var b: Vector3 = Vector3(b2.x, base_y, b2.y)
		var c: Vector3 = Vector3(b2.x, base_y + height, b2.y)
		var d: Vector3 = Vector3(a2.x, base_y + height, a2.y)
		var outward: Vector3 = Vector3(b2.y - a2.y, 0.0, -(b2.x - a2.x)).normalized()
		_wall(st, a, b, c, d, outward)

	# Roof: proper ear-clipping so concave Harare courtyards do not fill in.
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	if tris.is_empty():
		return
	for i: int in range(0, tris.size() - 2, 3):
		var p0: Vector2 = pts[tris[i]]
		var p1: Vector2 = pts[tris[i + 1]]
		var p2: Vector2 = pts[tris[i + 2]]
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p0.x, p0.y)); st.add_vertex(Vector3(p0.x, base_y + height, p0.y))
		st.set_uv(Vector2(p2.x, p2.y)); st.add_vertex(Vector3(p2.x, base_y + height, p2.y))
		st.set_uv(Vector2(p1.x, p1.y)); st.add_vertex(Vector3(p1.x, base_y + height, p1.y))


static func _wall(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c)
	st.set_normal(n)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(d)

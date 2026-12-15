extends RefCounted
## =============================================================================
## No Way Home — RoadBuilder (Harare street geometry from OSM centrelines)
## -----------------------------------------------------------------------------
## Turns an OSM highway polyline into a flat asphalt ribbon with mitred joins,
## written straight into a SurfaceTool so a whole 200 m streaming cell becomes
## ONE draw call and ONE collision shape.
##
## Widths follow what Harare actually has: Samora Machel / Julius Nyerere are
## wide dual carriageways, residential roads in Ridgeway are narrow, and Mbare
## Musika's service lanes are barely a car wide.
##
## No nodes: static helpers. Callers own the SurfaceTool and the mesh.
##
## Extension notes for other agents:
##   Kerbs, cat-eyes, lane markings and drainage live in the road kit
##   (scripts/map/road_kit.gd) and are layered on top at slightly higher Y so
##   nothing z-fights: ground 0.0, asphalt 0.02, markings 0.04.
## =============================================================================

class_name RoadBuilder

const ASPHALT_Y: float = 0.02


## carriageway width in metres by OSM highway class (override with lanes tag).
static func width_for(kind: String, lanes: String) -> float:
	if lanes != "":
		var n: int = int(lanes)
		if n > 0:
			return clampf(float(n) * 3.4, 3.0, 30.0)
	match kind:
		"trunk", "primary", "trunk_link", "primary_link":
			return 13.0
		"secondary", "secondary_link":
			return 10.0
		"tertiary", "tertiary_link":
			return 8.0
		"residential", "unclassified", "living_street":
			return 6.5
		"service", "busway":
			return 4.5
		"pedestrian", "footway", "path", "steps", "cycleway":
			return 2.2
		_:
			return 6.0


## True when pedestrians and kombis share it (used later by traffic AI).
static func is_vehicular(kind: String) -> bool:
	return not ["footway", "path", "steps", "pedestrian", "cycleway"].has(kind)


## Append a mitred ribbon for one polyline to `st`. Points must be world-space
## (already offset into the zone's local frame by the caller).
static func add_road(st: SurfaceTool, pts: PackedVector3Array, width: float, y: float = ASPHALT_Y) -> void:
	if pts.size() < 2 or width <= 0.0:
		return
	var half: float = width * 0.5
	var left: PackedVector3Array = PackedVector3Array()
	var right: PackedVector3Array = PackedVector3Array()

	for i: int in pts.size():
		# Miter: average the incoming and outgoing segment normals so corners
		# do not leave wedge-shaped holes at every Harare intersection.
		var dir_prev: Vector3 = Vector3.ZERO
		var dir_next: Vector3 = Vector3.ZERO
		if i > 0:
			dir_prev = (pts[i] - pts[i - 1]).normalized()
		if i < pts.size() - 1:
			dir_next = (pts[i + 1] - pts[i]).normalized()
		var d: Vector3 = dir_prev + dir_next
		if d.length() < 0.001:
			d = dir_next if dir_next.length() > 0.001 else dir_prev
		if d.length() < 0.001:
			d = Vector3.FORWARD
		d = d.normalized()
		var n: Vector3 = Vector3(-d.z, 0.0, d.x)
		left.append(Vector3(pts[i].x + n.x * half, y, pts[i].z + n.z * half))
		right.append(Vector3(pts[i].x - n.x * half, y, pts[i].z - n.z * half))

	for i: int in pts.size() - 1:
		var a: Vector3 = left[i]
		var b: Vector3 = right[i]
		var c: Vector3 = right[i + 1]
		var d2: Vector3 = left[i + 1]
		if a.distance_to(d2) < 0.001:
			continue
		_quad(st, a, b, c, d2)


## Flat upward-facing quad, UVs scaled to metres for future tiling textures.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(a.x, a.z)); st.add_vertex(a)
	st.set_uv(Vector2(b.x, b.z)); st.add_vertex(b)
	st.set_uv(Vector2(c.x, c.z)); st.add_vertex(c)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(a.x, a.z)); st.add_vertex(a)
	st.set_uv(Vector2(c.x, c.z)); st.add_vertex(c)
	st.set_uv(Vector2(d.x, d.z)); st.add_vertex(d)

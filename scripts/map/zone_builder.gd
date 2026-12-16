extends RefCounted
## =============================================================================
## No Way Home — ZoneBuilder (OSM data -> streamed Harare blockout geometry)
## -----------------------------------------------------------------------------
## The shared engine every zone agent codes against. It reads one
## data/osm/<zone>.json file (real OpenStreetMap centrelines and footprints) and
## builds a zone out of merged 200 m streaming cells:
##
##   ZoneRoot (Node3D, zone_root.gd)          <- positioned by HarareGeo
##   └── Cell_x_z (Node3D)
##       ├── Ground (MeshInstance3D)          y = 0.00
##       ├── Roads  (MeshInstance3D)          y = 0.02
##       ├── Buildings (MeshInstance3D)       extruded footprints
##       └── Solid (StaticBody3D)             one concave shape per cell
##
## Why merged cells: Central Harare alone is ~1100 footprints and ~310 streets.
## One mesh per building would be >1000 draw calls; per-cell merging keeps a
## whole zone in the low hundreds and lets visibility_range cull distant cells.
##
## No scene files are generated: zones stay tiny .tscn files pointing at data,
## so ten agents can build ten zones without ever conflicting on a mesh file.
##
## Extension notes for other agents:
##   - Finished frontages replace masses cell by cell: keep the same cell size
##     so streaming stays seamless.
##   - Terrain height: pass opts.terrain_callable (Callable(Vector2) -> float)
##     once terrain_builder.gd lands; everything else stays unchanged.
## =============================================================================

class_name ZoneBuilder

const GROUND_Y: float = 0.0
const DEFAULT_CHUNK: float = 200.0
const DEFAULT_STREAM_DISTANCE: float = 900.0


## World-space centre of a zone's bbox; the ZoneRoot sits here.
static func zone_center_world(data: Dictionary) -> Vector3:
	var bbox: Array = data.get("bbox", [-17.83, -17.82, 31.04, 31.06])
	var lat: float = (float(bbox[0]) + float(bbox[1])) * 0.5
	var lon: float = (float(bbox[2]) + float(bbox[3])) * 0.5
	return HarareGeo.to_world(lat, lon)


## Build the whole zone underneath `root`. Returns stats + a building index
## that zone agents use to hang doorways, signage and mission props.
static func build_into(root: Node3D, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var chunk: float = float(opts.get("chunk_size", DEFAULT_CHUNK))
	var stream_distance: float = float(opts.get("stream_distance", DEFAULT_STREAM_DISTANCE))
	var center: Vector3 = zone_center_world(data)
	root.position = center

	var ground_mat: StandardMaterial3D = _mat(Color(0.36, 0.33, 0.26))
	var road_mat: StandardMaterial3D = _mat(Color(0.13, 0.13, 0.14))
	var build_mat: StandardMaterial3D = _mat(Color(0.62, 0.58, 0.50))

	var cells: Dictionary = {}
	var index: Array = []
	var road_points: Array = []
	var road_count: int = 0
	var build_count: int = 0

	# --- streets ------------------------------------------------------------
	for r: Variant in data.get("roads", []):
		var road: Dictionary = r as Dictionary
		var world_pts: PackedVector3Array = HarareGeo.path_to_world(road.get("pts", []))
		if world_pts.size() < 2:
			continue
		var width: float = RoadBuilder.width_for(str(road.get("kind", "")), str(road.get("lanes", "")))
		road_count += 1
		# Split per segment so a long avenue like Samora Machel crosses cells.
		for i: int in world_pts.size() - 1:
			var a: Vector3 = world_pts[i] - center
			var b: Vector3 = world_pts[i + 1] - center
			var mid: Vector3 = (a + b) * 0.5
			var st: SurfaceTool = _surface(cells, _key(mid, chunk), "road")
			var seg: PackedVector3Array = PackedVector3Array([a, b])
			RoadBuilder.add_road(st, seg, width)
			# Sample the carriageway every ~10 m: zone agents spawn players,
			# kombi ranks and props on real streets instead of inside masses.
			if RoadBuilder.is_vehicular(str(road.get("kind", ""))):
				var steps: int = maxi(1, int(a.distance_to(b) / 10.0))
				for s_i: int in steps + 1:
					road_points.append(a.lerp(b, float(s_i) / float(steps)))

	# --- buildings ----------------------------------------------------------
	for b: Variant in data.get("buildings", []):
		var bd: Dictionary = b as Dictionary
		var poly_world: PackedVector2Array = HarareGeo.path_to_xz(bd.get("pts", []))
		if poly_world.size() < 3:
			continue
		var poly: PackedVector2Array = PackedVector2Array()
		for v: Vector2 in poly_world:
			poly.append(Vector2(v.x - center.x, v.y - center.z))
		if absf(HarareGeo.signed_area_xz(poly)) < 4.0:
			continue        # ignore OSM slivers smaller than a doorway
		var height: float = BuildingMass.height_for(str(bd.get("kind", "")), str(bd.get("levels", "")))
		var cen: Vector2 = HarareGeo.centroid_xz(poly)
		var st2: SurfaceTool = _surface(cells, _key(Vector3(cen.x, 0.0, cen.y), chunk), "build")
		BuildingMass.add_building(st2, poly, height)
		build_count += 1
		index.append({
			"name": str(bd.get("name", "")),
			"kind": str(bd.get("kind", "")),
			"height": height,
			"centroid": Vector3(cen.x, 0.0, cen.y),
			"poly": poly,
		})

	# --- commit cells -------------------------------------------------------
	for key: Variant in cells.keys():
		var k: Vector2i = key as Vector2i
		var cell_node: Node3D = Node3D.new()
		cell_node.name = "Cell_%d_%d" % [k.x, k.y]
		root.add_child(cell_node)

		var faces: PackedVector3Array = PackedVector3Array()
		var origin: Vector3 = Vector3(float(k.x) * chunk, 0.0, float(k.y) * chunk)

		# Ground first so every cell is walkable even where OSM has no data.
		var gst: SurfaceTool = SurfaceTool.new()
		gst.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pad: float = 0.5
		RoadBuilder._quad(gst,
			Vector3(origin.x - pad, GROUND_Y, origin.z - pad),
			Vector3(origin.x + chunk + pad, GROUND_Y, origin.z - pad),
			Vector3(origin.x + chunk + pad, GROUND_Y, origin.z + chunk + pad),
			Vector3(origin.x - pad, GROUND_Y, origin.z + chunk + pad))
		gst.index()
		_add_mesh(cell_node, "Ground", gst.commit(), ground_mat, stream_distance)
		faces.append_array(gst.commit().get_faces())

		var bag: Dictionary = cells[k]
		for layer: String in ["road", "build"]:
			if not bag.has(layer):
				continue
			var st3: SurfaceTool = bag[layer] as SurfaceTool
			st3.index()
			var mesh: ArrayMesh = st3.commit()
			if mesh == null or mesh.get_surface_count() == 0:
				continue
			var label: String = "Roads" if layer == "road" else "Buildings"
			_add_mesh(cell_node, label, mesh, road_mat if layer == "road" else build_mat, stream_distance)
			faces.append_array(mesh.get_faces())

		var solid: StaticBody3D = StaticBody3D.new()
		solid.name = "Solid"
		solid.collision_layer = 1
		solid.collision_mask = 1
		var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var col: CollisionShape3D = CollisionShape3D.new()
		col.shape = shape
		solid.add_child(col)
		cell_node.add_child(solid)

	root.set_meta("building_index", index)
	root.set_meta("road_points", road_points)
	root.set_meta("chunk_size", chunk)
	var stats: Dictionary = {
		"roads": road_count, "buildings": build_count,
		"cells": cells.size(), "chunk_size": chunk,
	}
	root.set_meta("stats", stats)
	return stats


## Hang enterable thresholds on named buildings (Phase 1 task 5).
## Entry is a teleport through the mass, exactly like the tested phone shop, so
## no wall needs cutting; the interior room is centred on the footprint.
static func attach_doorways(root: Node3D, wanted: PackedStringArray, interior_scene: PackedScene) -> Array:
	var made: Array = []
	if wanted.is_empty() or interior_scene == null:
		return made
	var index: Array = root.get_meta("building_index", [])
	for entry: Variant in index:
		var bd: Dictionary = entry as Dictionary
		var bname: String = str(bd.get("name", ""))
		if bname == "":
			continue
		var matched: bool = false
		for w: String in wanted:
			if w != "" and bname.to_lower().contains(w.to_lower()):
				matched = true
				break
		if not matched:
			continue

		var poly: PackedVector2Array = bd.get("poly", PackedVector2Array())
		var cen: Vector3 = bd.get("centroid", Vector3.ZERO)
		# Longest edge = the most plausible street frontage for a shop door.
		var best_a: Vector2 = poly[0]
		var best_b: Vector2 = poly[1]
		var best_len: float = -1.0
		for i: int in poly.size():
			var a2: Vector2 = poly[i]
			var b2: Vector2 = poly[(i + 1) % poly.size()]
			var l: float = a2.distance_to(b2)
			if l > best_len:
				best_len = l
				best_a = a2
				best_b = b2
		var mid: Vector3 = Vector3((best_a.x + best_b.x) * 0.5, 0.0, (best_a.y + best_b.y) * 0.5)
		var outward: Vector3 = (mid - cen)
		outward.y = 0.0
		outward = outward.normalized() if outward.length() > 0.01 else Vector3.FORWARD

		var holder: Node3D = Node3D.new()
		holder.name = "Entry_%s" % bname.validate_node_name()
		root.add_child(holder)

		var zone: InteriorZone = InteriorZone.new()
		zone.name = "Zone"
		zone.interior_scene = interior_scene
		zone.position = cen
		holder.add_child(zone)

		var outside: Marker3D = Marker3D.new()
		outside.name = "Outside"
		outside.position = mid + outward * 2.0
		outside.position.y = 0.1
		holder.add_child(outside)

		var inside: Marker3D = Marker3D.new()
		inside.name = "Inside"
		inside.position = cen
		inside.position.y = 0.1
		holder.add_child(inside)

		_make_door(holder, "DoorOutside", mid + outward * 0.9, NodePath("../Inside"), NodePath("../Zone"))
		_make_door(holder, "DoorInside", cen + outward * 0.4, NodePath("../Outside"), NodePath(""))
		made.append(holder)
	return made


static func _make_door(parent: Node3D, door_name: String, pos: Vector3, dest: NodePath, zone_path: NodePath) -> Doorway:
	var door: Doorway = Doorway.new()
	door.name = door_name
	door.position = Vector3(pos.x, 1.1, pos.z)
	door.destination_path = dest
	door.interior_zone_path = zone_path
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(2.4, 2.4, 2.0)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "Collision"
	col.shape = shape
	door.add_child(col)
	parent.add_child(door)     # _ready() resolves the NodePaths above
	return door


## Choose the nearest mapped carriageway sample with clearance around the pawn.
## OSM road widths and footprints can overlap; the nearest sample may spawn
## against a wall. Preserve the geometry and choose another real road sample.
static func street_spawn(root: Node3D, near_local: Vector3 = Vector3.ZERO) -> Vector3:
	var pts: Array = root.get_meta("road_points", [])
	var buildings: Array = root.get_meta("building_index", [])
	var candidates: Array = pts.duplicate()
	candidates.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(near_local) < b.distance_squared_to(near_local))
	var best: Vector3 = near_local if candidates.is_empty() else candidates[0]
	for point: Vector3 in candidates:
		if _clears_footprints(Vector2(point.x, point.z), buildings, 3.0):
			best = point
			break
	best.y = 0.2
	return best


static func _clears_footprints(point: Vector2, buildings: Array, clearance: float) -> bool:
	var clearance_sq := clearance * clearance
	for entry: Dictionary in buildings:
		var poly: PackedVector2Array = entry["poly"]
		if Geometry2D.is_point_in_polygon(point, poly):
			return false
		for i in range(poly.size()):
			var closest := Geometry2D.get_closest_point_to_segment(point, poly[i], poly[(i + 1) % poly.size()])
			if point.distance_squared_to(closest) < clearance_sq:
				return false
	return true


static func _key(p: Vector3, chunk: float) -> Vector2i:
	return Vector2i(int(floor(p.x / chunk)), int(floor(p.z / chunk)))


static func _surface(cells: Dictionary, key: Vector2i, layer: String) -> SurfaceTool:
	if not cells.has(key):
		cells[key] = {}
	var bag: Dictionary = cells[key]
	if not bag.has(layer):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		bag[layer] = st
	return bag[layer] as SurfaceTool


static func _add_mesh(parent: Node3D, mesh_name: String, mesh: ArrayMesh, mat: StandardMaterial3D, stream_distance: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = stream_distance
	mi.visibility_range_end_margin = 80.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if mesh_name == "Buildings" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _mat(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	m.metallic = 0.0
	return m

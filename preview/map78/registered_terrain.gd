extends Node3D
## MAP-31 private terrain replacement. Add at world origin with an identity transform.
## Loads 3 pinned elevation payloads; disable overlapping legacy ground before adding
## to production, keeping other geometry unmodified until its vertical review.
## Consumers call sample_height(global X,Z); NAN means no measured coverage.
## Rebuild terrain via a new validated manifest, never by changing the datum or axes.

const SCALE_X := 0.9999764267418401
const SCALE_Z := 0.9993131495707185
const OFFSET_X := 84.7789498543764
const OFFSET_Z := -464.4108000000962
const GRID := 33
const STEP := 32.0
const RIDGE_ORIGIN := Vector2(5504, -3500)
const RIDGE_EXTENT := Vector2(496, 500)
const EPS := 0.001

@export_dir var source_dir := "res://data"
@export var create_native_geometry := true
## Opt-in Central atlas manifest inside source_dir; keep empty for 3 original tiles.
@export var regular_manifest := ""
## Empty selects all; names restrict emitted native geometry and fallback clipping.
@export var active_tile_names := PackedStringArray()
var _regular: Array[Dictionary] = []
var _ridge := PackedVector3Array()
var _buckets: Dictionary = {}
var _loaded := false

func _ready() -> void:
	if not load_source():
		push_error("MAP-31 source unavailable; terrain was not staged")
		return
	if create_native_geometry:
		for tile in _regular:
			if _active(tile.name):
				_attach(tile.name, _regular_faces(tile))
		if regular_manifest.is_empty() and _active("Ridgeway"):
			_attach("Ridgeway", _ridge)

func load_source() -> bool:
	if _loaded:
		return true
	var descriptors: Array = [["central", Vector2(-512, -512)], ["highlands_park", Vector2(4480, -3520)]]
	if not regular_manifest.is_empty():
		var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(source_dir.path_join(regular_manifest)))
		if not doc is Dictionary or doc.get("grid_step_m") != STEP or doc.get("datum_m") != 1481.5:
			return false
		descriptors = []
		var seen := {}
		for entry: Dictionary in doc.get("tiles",[]):
			var label := str(entry.get("name",""))
			if not label.is_valid_identifier() and not label.begins_with("cbd_"):
				return false
			if label.contains("/") or label.contains("..") or seen.has(label):
				return false
			seen[label] = true
			descriptors.append([label,Vector2(entry.x,entry.z),str(entry.get("sha256",""))])
		if descriptors.is_empty():
			return false
	var tiles: Array[Dictionary] = []
	for descriptor in descriptors:
		var path := source_dir.path_join(descriptor[0] + ".bin")
		if descriptor.size() >= 3 and FileAccess.get_sha256(path) != descriptor[2]:
			return false
		var values := FileAccess.get_file_as_bytes(path).to_float32_array()
		if values.size() != GRID * GRID:
			return false
		for v in values:
			if not is_finite(v):
				return false
		tiles.append({"name": descriptor[0], "origin": descriptor[1], "values": values})
	if not regular_manifest.is_empty():
		_regular = tiles
		_loaded = true
		return true
	var vertices := FileAccess.get_file_as_bytes(source_dir.path_join("ridgeway.bin")).to_float32_array()
	if vertices.is_empty() or vertices.size() % 9 != 0:
		return false
	var ridge := PackedVector3Array()
	for i in range(0, vertices.size(), 3):
		var p := Vector3(vertices[i], vertices[i+1], vertices[i+2])
		if not p.is_finite() or p.x < 0 or p.z < 0 or p.x > RIDGE_EXTENT.x or p.z > RIDGE_EXTENT.y:
			return false
		ridge.append(p)
	_regular = tiles
	_ridge = ridge
	for i in range(0, _ridge.size(), 3):
		var a := _ridge[i]
		var b := _ridge[i+1]
		var c := _ridge[i+2]
		for z in range(floori(minf(a.z, minf(b.z,c.z))/STEP), floori(maxf(a.z,maxf(b.z,c.z))/STEP)+1):
			for x in range(floori(minf(a.x, minf(b.x,c.x))/STEP), floori(maxf(a.x,maxf(b.x,c.x))/STEP)+1):
				var key := Vector2i(x,z)
				if not _buckets.has(key):
					_buckets[key] = []
				_buckets[key].append(i)
	_loaded = true
	return true

static func source_to_world_xz(p: Vector2) -> Vector2:
	return Vector2(p.x * SCALE_X + OFFSET_X, p.y * SCALE_Z + OFFSET_Z)

static func world_to_source_xz(p: Vector2) -> Vector2:
	return Vector2((p.x-OFFSET_X)/SCALE_X, (p.y-OFFSET_Z)/SCALE_Z)

func _active(label: String) -> bool:
	return active_tile_names.is_empty() or active_tile_names.has(label)

func coverage_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for tile in _regular:
		if _active(tile.name):
			out.append(_rect(tile.origin, Vector2.ONE * STEP * (GRID-1)))
	if regular_manifest.is_empty() and not _ridge.is_empty() and _active("Ridgeway"):
		out.append(_rect(RIDGE_ORIGIN, RIDGE_EXTENT))
	return out

func _rect(source_origin: Vector2, extent: Vector2) -> Rect2:
	var p := source_to_world_xz(source_origin)
	return Rect2(p, source_to_world_xz(source_origin + extent) - p)

## Split one fallback cell into disjoint rectangles outside all available source tiles.
## This intentionally does not add vertical skirts or invent the gap between districts.
func uncovered_rects(world_rect: Rect2) -> Array[Rect2]:
	var remaining: Array[Rect2] = [world_rect]
	for mask in coverage_rects():
		var next: Array[Rect2] = []
		for part in remaining:
			var cut := part.intersection(mask)
			if not cut.has_area():
				next.append(part)
				continue
			for fragment: Rect2 in [
				Rect2(part.position, Vector2(part.size.x, cut.position.y-part.position.y)),
				Rect2(Vector2(part.position.x, cut.end.y), Vector2(part.size.x, part.end.y-cut.end.y)),
				Rect2(Vector2(part.position.x, cut.position.y), Vector2(cut.position.x-part.position.x, cut.size.y)),
				Rect2(Vector2(cut.end.x, cut.position.y), Vector2(part.end.x-cut.end.x, cut.size.y))
			]:
				if fragment.has_area():
					next.append(fragment)
		remaining = next
	return remaining

func sample_height(world_xz: Vector2) -> float:
	var p := world_to_source_xz(world_xz)
	for tile in _regular:
		var delta: Vector2 = p - tile.origin
		var side := STEP * (GRID-1)
		if delta.x >= -EPS and delta.y >= -EPS and delta.x <= side+EPS and delta.y <= side+EPS:
			var q := delta.clamp(Vector2.ZERO, Vector2.ONE*side) / STEP
			var x := mini(int(q.x), GRID-2)
			var z := mini(int(q.y), GRID-2)
			var uv := q - Vector2(x,z)
			var h: PackedFloat32Array = tile.values
			var k := z*GRID+x
			var h0 := h[k]
			var h1 := h[k+1]
			var h2 := h[k+GRID]
			var h3 := h[k+GRID+1]
			# Exactly matches native triangle diagonal (not bilinear interpolation).
			if uv.x+uv.y <= 1:
				return h0+(h1-h0)*uv.x+(h2-h0)*uv.y
			return h3+(h2-h3)*(1-uv.x)+(h1-h3)*(1-uv.y)
	if not regular_manifest.is_empty():
		return NAN
	var d := p-RIDGE_ORIGIN
	if d.x < -EPS or d.y < -EPS or d.x > RIDGE_EXTENT.x+EPS or d.y > RIDGE_EXTENT.y+EPS:
		return NAN
	d = d.clamp(Vector2.ZERO, RIDGE_EXTENT)
	for index in _buckets.get(Vector2i(floori(d.x/STEP), floori(d.y/STEP)), []):
		var a := _ridge[index]
		var b := _ridge[index+1]
		var c := _ridge[index+2]
		var u := Vector2(b.x-a.x,b.z-a.z)
		var v := Vector2(c.x-a.x,c.z-a.z)
		var w := d-Vector2(a.x,a.z)
		var det := u.cross(v)
		if absf(det) < 0.000001:
			continue
		var r := w.cross(v)/det
		var s := u.cross(w)/det
		if r >= -0.00005 and s >= -0.00005 and r+s <= 1.00005:
			return a.y+r*(b.y-a.y)+s*(c.y-a.y)
	return NAN

func _regular_faces(tile: Dictionary) -> PackedVector3Array:
	var points := PackedVector3Array()
	for z in GRID:
		for x in GRID:
			points.append(Vector3(x*STEP, tile.values[z*GRID+x], z*STEP))
	var faces := PackedVector3Array()
	for z in GRID-1:
		for x in GRID-1:
			var i := z*GRID+x
			for k in [i, i+1, i+GRID, i+1, i+GRID+1, i+GRID]:
				var v := points[k]
				faces.append(v+Vector3(tile.origin.x,0,tile.origin.y))
	return faces

func _attach(label: String, faces: PackedVector3Array) -> void:
	var pivot := Vector2.ZERO if label == "Ridgeway" else Vector2(faces[0].x, faces[0].z)
	if label == "Ridgeway":
		pivot = RIDGE_ORIGIN
	var native_faces := PackedVector3Array()
	for i in range(0,faces.size(),3):
		var a := faces[i]
		var b := faces[i+1]
		var c := faces[i+2]
		# Godot front faces are clockwise: clockwise viewed from above.
		if (b-a).cross(c-a).y > 0:
			var swap := b
			b = c
			c = swap
		for p in [a,b,c]:
			var xy := Vector2(p.x,p.z) if label == "Ridgeway" else Vector2(p.x,p.z)-pivot
			native_faces.append(Vector3(xy.x*SCALE_X,p.y,xy.y*SCALE_Z))
	var tile := Node3D.new()
	tile.name = label
	add_child(tile)
	var pos := source_to_world_xz(pivot)
	tile.position = Vector3(pos.x,0,pos.y)
	if DisplayServer.get_name() != "headless":
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in native_faces:
			st.add_vertex(p)
		st.index()
		st.generate_normals()
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.29,0.32,0.23)
		st.set_material(material)
		var instance := MeshInstance3D.new()
		instance.name = "GroundVisual"
		instance.mesh = st.commit()
		instance.visibility_range_end = 1800.0
		tile.add_child(instance)
	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	tile.add_child(body)
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(native_faces)
	shape.shape = concave
	body.add_child(shape)

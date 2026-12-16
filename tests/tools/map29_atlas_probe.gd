extends SceneTree
## Test the full relief tile seed as independent native terrain chunks.
## Does not start the game, install public data, or replace the existing collision floor.
const SA := 0.01
const SEA_ZERO := 1481.5
var manifest: Dictionary
var data_dir: String

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	data_dir = OS.get_environment("NWH_RELIEF_SEED")
	var data = JSON.parse_string(FileAccess.get_file_as_string(data_dir.path_join("manifest.json")))
	if not data is Dictionary or data["schema"] != "nwh-relief-plan-1":
		quit(2)
		return
	manifest = data
	var picked: Dictionary = {}
	for zone in ["cbd_core","highlands_park","ridgeway","westgate","borrowdale","mbare"]:
		var best := ""
		for key in manifest["chunks"]:
			if manifest["chunks"][key]["district_extracts"].has(zone):
				best = key
				break
		assert(not best.is_empty())
		picked[best]=terrain(best)
	await physics_frame
	await physics_frame
	var max_residual := 0.0
	var tested := 0
	for key in picked:
		var origin: Vector3 = picked[key]
		var ray := PhysicsRayQueryParameters3D.create(origin+Vector3.UP*4.0, origin-Vector3.UP*4.0, 1)
		var r := root.world_3d.direct_space_state.intersect_ray(ray)
		assert(not r.is_empty())
		max_residual = maxf(max_residual,absf(r["position"].y-origin.y))
		tested+=1
	assert(max_residual<0.001)
	print("MAP29 native relief chunks ",tested," / planned ",manifest["chunks"].size()," exact adjacent source edges ",manifest["shared_edges_equal"]," max ray residual m ",max_residual)
	if OS.get_environment("NWH_CAPTURE_OUT") != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	quit(0)

func terrain(key: String) -> Vector3:
	var d: Dictionary = manifest["chunks"][key]
	var counts: Array = d["grid_samples"]
	var w: int = counts[0]
	var h: int = counts[1]
	var bounds: Array = d["corner_world_xz_m"]
	var bytes := FileAccess.get_file_as_bytes(data_dir.path_join(key+".u16le"))
	assert(bytes.size()==w*h*2 and FileAccess.get_sha256(data_dir.path_join(key+".u16le"))==d["sha256"])
	var sx: float = (float(bounds[1][0])-float(bounds[0][0])) / (w-1)
	var sz: float = (float(bounds[1][1])-float(bounds[0][1])) / (h-1)
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for j in range(h):
		for i in range(w):
			var y: float = float(manifest["height_decode"]["base_asl_m"])+bytes.decode_u16(2*(j*w+i))*SA-SEA_ZERO
			vertices.append(Vector3(float(bounds[0][0])+i*sx,y,float(bounds[0][1])+j*sz))
	for j in range(h-1):
		for i in range(w-1):
			var k := j*w+i
			indices.append_array(PackedInt32Array([k,k+1,k+w,k+1,k+w+1,k+w]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var collider := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	col.shape = shape
	collider.add_child(col)
	root.add_child(collider)
	# Interior grid vertex, away from edge on one isolated tile.
	return vertices[(h/2)*w+(w/2)]

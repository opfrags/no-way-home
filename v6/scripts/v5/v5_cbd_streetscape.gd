class_name V5CBDStreetscape
extends Node3D
## =============================================================================
## No Way Home (V5) — Wave-9 Real Harare CBD Grounded Streetscape Mount
## -----------------------------------------------------------------------------
## Clean, grounded streetscape at Y = 0.000m (ZERO carriageway obstructions,
## ZERO physics colliders, ZERO low-poly cones):
##   - Mounts high-detail Blender GLB assets strictly at Y = 0.000m from
##     res://data/streetscape/harare_streetscape_manifest.json:
##       * res://assets/blender/streetscape/harare_traffic_robot.glb              (69)
##       * res://assets/blender/streetscape/harare_cbd_streetlight.glb            (485)
##       * res://assets/blender/central_harare/harare_median_fence.glb            (JN Way & Samora Machel medians, >=16m from intersections)
##       * res://assets/blender/central_harare/harare_palm_planter.glb            (15.2m Washingtonia palms w/ alpha-cutout fronds, brick/timber plinth)
##       * res://assets/blender/central_harare/harare_median_bench_planter.glb    (JN Way central median 6m kerb lawn, leafy shrubs & curved bench)
##       * res://assets/blender/central_harare/harare_sidewalk_bollard_grate.glb  (Major CBD intersection kerb corners)
##     with all embedded colliders stripped.
##   - Flush cast-iron stormwater drainage grates at Y = 0.0345m along avenue kerbs
##     (single MultiMeshInstance3D, ZERO colliders).
## =============================================================================

const MANIFEST_PATH: String = "res://data/streetscape/harare_streetscape_manifest.json"
const TRAFFIC_ROBOT_GLB: String = "res://assets/blender/streetscape/harare_traffic_robot.glb"
const STREETLIGHT_GLB: String = "res://assets/blender/streetscape/harare_cbd_streetlight.glb"
const MEDIAN_FENCE_GLB: String = "res://assets/blender/central_harare/harare_median_fence.glb"
const PALM_PLANTER_GLB: String = "res://assets/blender/central_harare/harare_palm_planter.glb"
const MEDIAN_BENCH_PLANTER_GLB: String = "res://assets/blender/central_harare/harare_median_bench_planter.glb"
const BOLLARD_GRATE_GLB: String = "res://assets/blender/central_harare/harare_sidewalk_bollard_grate.glb"

const Y_GROUND: float = 0.0
const Y_DRAINAGE_GRATE: float = 0.0345

@export var auto_build_on_ready: bool = false
@export var enable_lamp_lights: bool = false
@export var streetscape_seed: int = 19800418

var _ground_height_fn: Callable = Callable()
var _built: bool = false
var _spawn_counts: Dictionary = {
	"traffic_robots": 0,
	"streetlights": 0,
	"median_fences": 0,
	"palm_planters": 0,
	"median_bench_planters": 0,
	"bollard_grates": 0,
	"drainage_grates": 0,
	"colliders": 0,
}

static var _grate_mat: StandardMaterial3D = null


func _ready() -> void:
	if auto_build_on_ready and not _built:
		build_streetscape(_ground_height_fn)


func setup(ground_height_fn: Callable = Callable(), _roads_data: Array = []) -> Dictionary:
	return build_streetscape(ground_height_fn, _roads_data)


func get_spawn_summary() -> Dictionary:
	var summary: Dictionary = _spawn_counts.duplicate(true)
	summary["total_props"] = (
		int(_spawn_counts["traffic_robots"])
		+ int(_spawn_counts["streetlights"])
		+ int(_spawn_counts["median_fences"])
		+ int(_spawn_counts["palm_planters"])
		+ int(_spawn_counts["median_bench_planters"])
		+ int(_spawn_counts["bollard_grates"])
		+ int(_spawn_counts["drainage_grates"])
	)
	return summary


func build_streetscape(ground_height_fn: Callable = Callable(), _roads_data: Array = []) -> Dictionary:
	_ground_height_fn = ground_height_fn
	_clear_children()
	_spawn_counts["traffic_robots"] = 0
	_spawn_counts["streetlights"] = 0
	_spawn_counts["median_fences"] = 0
	_spawn_counts["palm_planters"] = 0
	_spawn_counts["median_bench_planters"] = 0
	_spawn_counts["bollard_grates"] = 0
	_spawn_counts["drainage_grates"] = 0
	_spawn_counts["colliders"] = 0

	var manifest: Dictionary = _load_manifest()
	var robots_list: Array = manifest.get("traffic_robots", []) as Array
	var lights_list: Array = manifest.get("streetlights", []) as Array
	var fences_list: Array = manifest.get("median_fences", []) as Array
	var palms_list: Array = manifest.get("palm_planters", []) as Array
	var bench_planters_list: Array = manifest.get("median_bench_planters", []) as Array
	var bollards_list: Array = manifest.get("bollard_grates", []) as Array

	# 1. Mount high-detail grounded Harare Traffic Robots (Y = 0.000m, colliders stripped)
	_spawn_counts["traffic_robots"] = _mount_glb_group(
		"HarareTrafficRobots",
		TRAFFIC_ROBOT_GLB,
		robots_list,
		"TrafficRobot",
		"v5_traffic_robots"
	)

	# 2. Mount high-detail grounded Harare CBD Streetlights (Y = 0.000m, colliders stripped)
	_spawn_counts["streetlights"] = _mount_glb_group(
		"HarareCBDStreetlights",
		STREETLIGHT_GLB,
		lights_list,
		"CBDStreetlight",
		"harare_streetlights"
	)

	# 3. Mount grounded Harare CBD Median Palisade Fences (Julius Nyerere Way & Samora Machel Ave)
	_spawn_counts["median_fences"] = _mount_glb_group(
		"HarareMedianFences",
		MEDIAN_FENCE_GLB,
		fences_list,
		"HarareMedianFence",
		"harare_median_fences"
	)

	# 4. Mount grounded 15.2m Washingtonia Palm Planters (JN Way / Joina City / Post Office & Samora Machel / RBZ)
	_spawn_counts["palm_planters"] = _mount_glb_group(
		"HararePalmPlanters",
		PALM_PLANTER_GLB,
		palms_list,
		"HararePalmPlanter",
		"harare_palm_planters"
	)

	# 5. Mount grounded Julius Nyerere Way Median Grass Beds & Curved Park Benches
	_spawn_counts["median_bench_planters"] = _mount_glb_group(
		"HarareMedianBenchPlanters",
		MEDIAN_BENCH_PLANTER_GLB,
		bench_planters_list,
		"HarareMedianBenchPlanter",
		"harare_median_bench_planters"
	)

	# 6. Mount grounded Sidewalk Corner Bollards, Kerb Drains & Utility Boxes
	_spawn_counts["bollard_grates"] = _mount_glb_group(
		"HarareCornerBollardGrates",
		BOLLARD_GRATE_GLB,
		bollards_list,
		"HarareCornerBollardGrate",
		"harare_bollard_grates"
	)

	# 7. Flush stormwater drainage grates at Y = 0.0345m along kerbside opposite streetlights
	_build_stormwater_drainage_grates(lights_list)

	_built = true
	return get_spawn_summary()


func _mount_glb_group(
	container_name: String,
	glb_path: String,
	entries: Array,
	default_prefix: String,
	group_name: String
) -> int:
	var root := Node3D.new()
	root.name = container_name
	add_child(root)

	if entries.is_empty():
		return 0

	var template: Node3D = _load_glb_template(glb_path)
	if template == null:
		push_warning("V5CBDStreetscape: failed to load GLB template: %s" % glb_path)
		return 0

	_strip_colliders_recursive(template)
	var spawned: int = 0
	for idx: int in range(entries.size()):
		var entry_var: Variant = entries[idx]
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		var inst: Node3D = template.duplicate() as Node3D
		if inst == null:
			continue
		inst.name = str(entry.get("name", "%s_%d" % [default_prefix, idx]))
		inst.position = Vector3(float(entry.get("x", 0.0)), Y_GROUND, float(entry.get("z", 0.0)))
		inst.rotation_degrees = Vector3(0.0, float(entry.get("yaw_deg", 0.0)), 0.0)
		inst.add_to_group(group_name)
		root.add_child(inst)
		spawned += 1

	template.queue_free()
	return spawned


func _build_stormwater_drainage_grates(lights_list: Array) -> void:
	if lights_list.is_empty():
		return

	var transforms: Array[Transform3D] = []
	for idx: int in range(0, lights_list.size(), 2):
		var entry_var: Variant = lights_list[idx]
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		var lx: float = float(entry.get("x", 0.0))
		var lz: float = float(entry.get("z", 0.0))
		var yaw_rad: float = deg_to_rad(float(entry.get("yaw_deg", 0.0)))
		# Local +X points toward the road; shift 1.15m toward kerb gutter & 1.6m along street
		var toward_road := Vector2(cos(yaw_rad), -sin(yaw_rad))
		var along_road := Vector2(-toward_road.y, toward_road.x)
		var gx: float = lx + toward_road.x * 1.15 + along_road.x * 1.6
		var gz: float = lz + toward_road.y * 1.15 + along_road.y * 1.6
		var basis := Basis.from_euler(Vector3(0.0, yaw_rad, 0.0))
		transforms.append(Transform3D(basis, Vector3(gx, Y_DRAINAGE_GRATE, gz)))

	if transforms.is_empty():
		return

	var grate_mesh := BoxMesh.new()
	grate_mesh.size = Vector3(0.42, 0.008, 0.68)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grate_mesh
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "StormwaterDrainageGrates"
	mmi.multimesh = mm
	mmi.material_override = _get_grate_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_spawn_counts["drainage_grates"] = transforms.size()


static func _get_grate_material() -> StandardMaterial3D:
	if _grate_mat != null:
		return _grate_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.17, 0.18)
	mat.roughness = 0.62
	mat.metallic = 0.72
	_grate_mat = mat
	return mat


func _load_manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return {}
	var txt: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _load_glb_template(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D
			if inst != null:
				inst.queue_free()

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: Error = doc.append_from_file(abs_path, state)
	if err != OK:
		return null
	var scene_root: Node = doc.generate_scene(state)
	if scene_root is Node3D:
		return scene_root as Node3D
	if scene_root != null:
		scene_root.queue_free()
	return null


static func _strip_colliders_recursive(node: Node) -> void:
	if node == null:
		return
	var children: Array[Node] = node.get_children()
	for child: Node in children:
		if child is CollisionObject3D or child is CollisionShape3D:
			node.remove_child(child)
			child.queue_free()
		else:
			_strip_colliders_recursive(child)


func _clear_children() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

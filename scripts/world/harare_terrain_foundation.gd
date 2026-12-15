extends Node3D
## =============================================================================
## No Way Home — HarareTerrainFoundation (MAP-01: Unified Terrain & Road Grid)
## -----------------------------------------------------------------------------
## Provides the unified world-scale ground foundation, regional streaming
## trigger volumes, and arterial road corridor connectors across all Harare
## districts under the HarareGeo coordinate contract:
##   - 1 unit = 1 metre, +X = east, -Z = north, +Y = up, ground plane y = 0.
##   - World origin = Samora Machel Ave x Julius Nyerere Way (-17.8292, 31.0522).
##   - Global projected bounds from data/atlas/harare_district_atlas.json:
##       X in [-23533, +8124] (31.66 km E-W)
##       Z in [-17587, +4998] (22.58 km N-S)
##
## Required node hierarchy:
##   HarareTerrainFoundation (Node3D, THIS SCRIPT)
##     ├── GroundCollision (StaticBody3D, collision_layer = 1)
##     └── ZoneTriggers (Node3D)  # generated at runtime from atlas or defaults
##
## Exported parameters:
##   atlas_file         — res://data/atlas/harare_district_atlas.json
##   ground_extent_x    — total E-W ground collider/plane width in metres
##   ground_extent_z    — total N-S ground collider/plane depth in metres
##   build_on_ready     — build terrain plane, arterial connectors & triggers
##   build_connectors   — create arterial road ribbons bridging district gaps
##
## Extension notes for other agents:
##   - MAP-11 (Co-op Zone Streamer) can connect to `player_entered_district` and
##     `player_exited_district` signals to load/unload district ZoneRoot scenes
##     independently for Player 1 and Player 2.
##   - Replace `sample_height(x, z)` when real Harare DEM elevation data lands;
##     all zones continue calling HarareGeo.to_world() for X/Z alignment.
## =============================================================================

class_name HarareTerrainFoundation

signal player_entered_district(district_id: String, player: Node)
signal player_exited_district(district_id: String, player: Node)
signal foundation_built(summary: Dictionary)

@export_file("*.json") var atlas_file: String = "res://data/atlas/harare_district_atlas.json"
@export var ground_extent_x: float = 36000.0
@export var ground_extent_z: float = 28000.0
@export var ground_center_x: float = -7700.0
@export var ground_center_z: float = -6300.0
@export var build_on_ready: bool = true
@export var build_connectors: bool = true

const ARTERIAL_CORRIDORS: Array = [
	{
		"name": "SamoraMachel_East_Corridor",
		"width": 14.0,
		"points": [Vector3(0.0, 0.015, 0.0), Vector3(4167.0, 0.015, -3364.0), Vector3(5622.0, 0.015, -3358.0)],
	},
	{
		"name": "SimonMazorodze_Mbare_Corridor",
		"width": 14.0,
		"points": [Vector3(-52.0, 0.015, -116.0), Vector3(-1536.0, 0.015, 3489.0)],
	},
	{
		"name": "Nemakonde_Westgate_Corridor",
		"width": 14.0,
		"points": [Vector3(-52.0, 0.015, -116.0), Vector3(-8200.0, 0.015, -7104.0)],
	},
	{
		"name": "BorrowdaleRd_North_Corridor",
		"width": 12.0,
		"points": [Vector3(84.0, 0.015, -882.0), Vector3(3898.0, 0.015, -7657.0)],
	},
	{
		"name": "Highlands_Borrowdale_Link",
		"width": 10.0,
		"points": [Vector3(4167.0, 0.015, -3364.0), Vector3(3898.0, 0.015, -7657.0)],
	},
]

var _district_bounds: Dictionary = {}
var _active_occupants: Dictionary = {}


func _ready() -> void:
	if build_on_ready:
		build_foundation()


static func sample_height(_world_x: float, _world_z: float) -> float:
	return 0.0


func build_foundation() -> Dictionary:
	_clear_generated_children()
	_load_district_bounds()

	var ground_node: Node3D = _build_ground_slab()
	add_child(ground_node)

	var connector_count: int = 0
	if build_connectors:
		var connectors_root: Node3D = _build_arterial_connectors()
		add_child(connectors_root)
		connector_count = ARTERIAL_CORRIDORS.size()

	var triggers_root: Node3D = _build_district_triggers()
	add_child(triggers_root)

	var summary: Dictionary = {
		"districts": _district_bounds.size(),
		"connectors": connector_count,
		"ground_extent": Vector2(ground_extent_x, ground_extent_z),
	}
	foundation_built.emit(summary)
	return summary


func resolve_primary_district(world_pos: Vector3) -> String:
	var best_id: String = ""
	var best_dist_sq: float = INF
	for district_id: Variant in _district_bounds.keys():
		var key: String = str(district_id)
		var info: Dictionary = _district_bounds[key] as Dictionary
		var min_x: float = float(info.get("min_x", 0.0))
		var max_x: float = float(info.get("max_x", 0.0))
		var min_z: float = float(info.get("min_z", 0.0))
		var max_z: float = float(info.get("max_z", 0.0))
		if world_pos.x >= min_x and world_pos.x <= max_x and world_pos.z >= min_z and world_pos.z <= max_z:
			var cx: float = float(info.get("cx", 0.0))
			var cz: float = float(info.get("cz", 0.0))
			var dx: float = world_pos.x - cx
			var dz: float = world_pos.z - cz
			var dist_sq: float = dx * dx + dz * dz
			if dist_sq < best_dist_sq:
				best_dist_sq = dist_sq
				best_id = key
	return best_id


func get_district_occupants(district_id: String) -> Array:
	if not _active_occupants.has(district_id):
		return []
	return (_active_occupants[district_id] as Array).duplicate()


func _clear_generated_children() -> void:
	for child_name: String in ["GeneratedGround", "ArterialConnectors", "DistrictTriggers"]:
		var existing: Node = get_node_or_null(NodePath(child_name))
		if existing != null:
			existing.queue_free()


func _load_district_bounds() -> void:
	_district_bounds.clear()
	if atlas_file != "" and FileAccess.file_exists(atlas_file):
		var raw: String = FileAccess.get_file_as_string(atlas_file)
		var parsed: Variant = JSON.parse_string(raw)
		if typeof(parsed) == TYPE_DICTIONARY:
			var root_dict: Dictionary = parsed as Dictionary
			var districts: Variant = root_dict.get("districts", {})
			if typeof(districts) == TYPE_DICTIONARY:
				var dmap: Dictionary = districts as Dictionary
				for k: Variant in dmap.keys():
					var d_id: String = str(k)
					var entry: Dictionary = dmap[k] as Dictionary
					var bbox: Dictionary = entry.get("world_bbox", {}) as Dictionary
					var centroid: Dictionary = entry.get("centroid", {}) as Dictionary
					_district_bounds[d_id] = {
						"min_x": float(bbox.get("min_x", -500.0)),
						"max_x": float(bbox.get("max_x", 500.0)),
						"min_z": float(bbox.get("min_z", -500.0)),
						"max_z": float(bbox.get("max_z", 500.0)),
						"cx": float(centroid.get("x", 0.0)),
						"cz": float(centroid.get("z", 0.0)),
					}
	if _district_bounds.is_empty():
		_district_bounds["cbd_core"] = {
			"min_x": -1700.0, "max_x": 1650.0, "min_z": -1750.0, "max_z": 1550.0,
			"cx": -51.7, "cz": -115.9,
		}


func _build_ground_slab() -> Node3D:
	var holder: Node3D = Node3D.new()
	holder.name = "GeneratedGround"

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	mesh_inst.name = "HarareSoilPlane"
	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = Vector3(ground_extent_x, 0.2, ground_extent_z)
	mesh_inst.mesh = box_mesh
	mesh_inst.position = Vector3(ground_center_x, -0.1, ground_center_z)
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var soil_mat: StandardMaterial3D = StandardMaterial3D.new()
	soil_mat.albedo_color = Color(0.36, 0.27, 0.20, 1.0)
	soil_mat.roughness = 0.96
	mesh_inst.material_override = soil_mat
	holder.add_child(mesh_inst)

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "GroundCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(ground_extent_x, 0.2, ground_extent_z)
	col.shape = shape
	col.position = Vector3(ground_center_x, -0.1, ground_center_z)
	body.add_child(col)
	holder.add_child(body)
	return holder


func _build_arterial_connectors() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "ArterialConnectors"

	var asphalt_mat: StandardMaterial3D = StandardMaterial3D.new()
	asphalt_mat.albedo_color = Color(0.16, 0.16, 0.17, 1.0)
	asphalt_mat.roughness = 0.92

	var marking_mat: StandardMaterial3D = StandardMaterial3D.new()
	marking_mat.albedo_color = Color(0.88, 0.84, 0.65, 1.0)
	marking_mat.roughness = 0.85

	for corridor_v: Variant in ARTERIAL_CORRIDORS:
		var corridor: Dictionary = corridor_v as Dictionary
		var cname: String = str(corridor.get("name", "Corridor"))
		var width: float = float(corridor.get("width", 12.0))
		var pts: Array = corridor.get("points", []) as Array
		for i: int in range(pts.size() - 1):
			var a: Vector3 = pts[i] as Vector3
			var b: Vector3 = pts[i + 1] as Vector3
			var delta: Vector3 = b - a
			var length: float = delta.length()
			if length < 1.0:
				continue
			var mid: Vector3 = (a + b) * 0.5
			var yaw: float = atan2(delta.x, delta.z)

			var seg: MeshInstance3D = MeshInstance3D.new()
			seg.name = "%s_%d" % [cname, i]
			var seg_mesh: BoxMesh = BoxMesh.new()
			seg_mesh.size = Vector3(width, 0.03, length)
			seg.mesh = seg_mesh
			seg.material_override = asphalt_mat
			seg.position = mid
			seg.rotation = Vector3(0.0, yaw, 0.0)
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(seg)

			var stripe: MeshInstance3D = MeshInstance3D.new()
			stripe.name = "%s_%d_Line" % [cname, i]
			var stripe_mesh: BoxMesh = BoxMesh.new()
			stripe_mesh.size = Vector3(0.22, 0.01, length)
			stripe.mesh = stripe_mesh
			stripe.material_override = marking_mat
			stripe.position = Vector3(mid.x, 0.035, mid.z)
			stripe.rotation = Vector3(0.0, yaw, 0.0)
			stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(stripe)

	return root


func _build_district_triggers() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "DistrictTriggers"

	for district_id_v: Variant in _district_bounds.keys():
		var district_id: String = str(district_id_v)
		var info: Dictionary = _district_bounds[district_id] as Dictionary
		var min_x: float = float(info.get("min_x", 0.0))
		var max_x: float = float(info.get("max_x", 0.0))
		var min_z: float = float(info.get("min_z", 0.0))
		var max_z: float = float(info.get("max_z", 0.0))
		var size_x: float = maxf(max_x - min_x, 100.0)
		var size_z: float = maxf(max_z - min_z, 100.0)
		var cx: float = (min_x + max_x) * 0.5
		var cz: float = (min_z + max_z) * 0.5

		var area: Area3D = Area3D.new()
		area.name = "Trigger_%s" % district_id
		area.collision_layer = 0
		area.collision_mask = 2
		area.monitorable = false
		area.position = Vector3(cx, 25.0, cz)

		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(size_x, 60.0, size_z)
		col.shape = box
		area.add_child(col)

		area.body_entered.connect(_on_trigger_body_entered.bind(district_id))
		area.body_exited.connect(_on_trigger_body_exited.bind(district_id))
		root.add_child(area)

	return root


func _on_trigger_body_entered(body: Node3D, district_id: String) -> void:
	if not _active_occupants.has(district_id):
		_active_occupants[district_id] = []
	var list: Array = _active_occupants[district_id] as Array
	if not list.has(body):
		list.append(body)
		player_entered_district.emit(district_id, body)


func _on_trigger_body_exited(body: Node3D, district_id: String) -> void:
	if not _active_occupants.has(district_id):
		return
	var list: Array = _active_occupants[district_id] as Array
	if list.has(body):
		list.erase(body)
		player_exited_district.emit(district_id, body)

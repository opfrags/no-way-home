# LOC-06: ZoneRoot_WestHighDensity Master District Controller
# Mounts KwaMereki open-air gochi-gochi & Highfield (Machipisa) / Mdhara Chibwe's yard precincts,
# strips legacy fillers, mounts optional Blender PBR GLBs, wires ZESA blackout hooks & mission sockets.
extends Node3D
class_name WestHighDensityZoneController

signal zesa_state_changed(powered: bool)
signal precinct_glb_mounted(precinct_id: StringName, instance: Node3D)
signal mission_socket_registered(mission_id: String, marker: Marker3D)

const ZONE_ID: StringName = &"LOC-06"
const DEFAULT_MANIFEST_PATH: String = "res://data/zones/loc06_west_high_density_manifest.json"
const DEFAULT_MISSION_SOCKETS_PATH: String = "res://data/zones/loc06_west_high_density_mission_sockets.json"

const PRECINCT_SCENE_PATHS: Dictionary = {
	&"kwamereki_braai_yard": "res://scenes/world/zones/west_high_density_loc06/kwamereki_braai_yard.tscn",
	&"highfield_chibwe_yard": "res://scenes/world/zones/west_high_density_loc06/highfield_chibwe_yard.tscn",
}

const LEGACY_FILLER_PREFIXES: PackedStringArray = PackedStringArray([
	"WestHighDensity_Filler",
	"WarrenPark_Filler",
	"Highfield_Filler",
	"FillerBlock",
	"Placeholder_",
	"Blockout_",
	"Greybox_",
])

const LEGACY_FILLER_GROUPS: PackedStringArray = PackedStringArray([
	"west_high_density_filler",
	"loc06_filler",
	"legacy_placeholder",
	"blockout_mesh",
])

const PROTECTED_GROUPS: PackedStringArray = PackedStringArray([
	"pbr_landmark",
	"loc06_mounted",
	"loc06_zone_root",
])

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var ambience_controller_path: NodePath = NodePath("KwaMerekiAmbienceController")
@export var crowd_nav_path: NodePath = NodePath("CrowdBlendNavMesh")
@export var manifest_path: String = DEFAULT_MANIFEST_PATH
@export var mission_sockets_path: String = DEFAULT_MISSION_SOCKETS_PATH
@export var strip_fillers_on_ready: bool = true
@export var auto_mount_optional_glbs: bool = true
@export var initial_zesa_powered: bool = true
@export var zone_bounds: AABB = AABB(Vector3(-480.0, -25.0, -480.0), Vector3(960.0, 180.0, 960.0))

var zesa_powered: bool = true
var manifest_data: Dictionary = {}
var mission_socket_definitions: Dictionary = {}
var mounted_glbs: Dictionary = {}
var _indexed_mission_markers: Dictionary = {}


func _ready() -> void:
	add_to_group(&"loc06_zone_root")
	add_to_group(&"zesa_grid_listener")
	zesa_powered = initial_zesa_powered

	manifest_data = _load_json_dictionary(manifest_path)
	mission_socket_definitions = _load_json_dictionary(mission_sockets_path)

	if strip_fillers_on_ready:
		strip_legacy_fillers()

	if auto_mount_optional_glbs:
		mount_all_optional_glbs()

	_refresh_mission_socket_index()
	on_zesa_grid_state_changed(zesa_powered)


func on_zesa_grid_state_changed(powered: bool) -> void:
	zesa_powered = powered

	var ambience_node: Node = get_node_or_null(ambience_controller_path)
	if ambience_node != null and ambience_node.has_method(&"set_zesa_state"):
		ambience_node.call(&"set_zesa_state", powered)

	var tree: SceneTree = get_tree()
	if tree != null:
		for light_node: Node in tree.get_nodes_in_group(&"loc06_zesa_lights"):
			if light_node is Light3D and is_ancestor_of(light_node):
				(light_node as Light3D).visible = powered
		for backup_node: Node in tree.get_nodes_in_group(&"loc06_backup_lights"):
			if backup_node is Light3D and is_ancestor_of(backup_node):
				(backup_node as Light3D).visible = not powered

	zesa_state_changed.emit(powered)


func strip_legacy_fillers() -> int:
	var scan_root: Node = get_parent()
	if scan_root == null:
		return 0

	var removed_count: int = 0
	var stack: Array[Node] = [scan_root]
	while not stack.is_empty():
		var current: Node = stack.pop_back() as Node
		if current == null or current == self or is_ancestor_of(current):
			continue
		if _is_protected_node(current):
			continue
		if _is_legacy_filler_node(current):
			if current is Node3D:
				var node_3d: Node3D = current as Node3D
				if zone_bounds.has_point(node_3d.global_position):
					node_3d.queue_free()
					removed_count += 1
					continue
		for child: Node in current.get_children():
			stack.append(child)
	return removed_count


func mount_all_optional_glbs() -> int:
	var mounted_count: int = 0
	var precinct_root: Node = get_node_or_null(precinct_sockets_path)
	if precinct_root == null:
		return 0

	var stack: Array[Node] = [precinct_root]
	while not stack.is_empty():
		var current: Node = stack.pop_back() as Node
		if current == null:
			continue
		if current is Node3D and current.has_meta(&"glb_path"):
			var raw_path: Variant = current.get_meta(&"glb_path")
			if raw_path is String:
				var glb_path: String = raw_path as String
				if not glb_path.is_empty() and _mount_glb_into_socket(current as Node3D, glb_path) != null:
					mounted_count += 1
		for child: Node in current.get_children():
			stack.append(child)
	return mounted_count


func get_precinct_nodes() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var root_node: Node = get_node_or_null(precinct_sockets_path)
	if root_node == null:
		return result
	for child: Node in root_node.get_children():
		if child is Node3D:
			result.append(child as Node3D)
	return result


func find_mission_socket_marker(mission_id: String) -> Marker3D:
	if _indexed_mission_markers.has(mission_id):
		var cached: Variant = _indexed_mission_markers[mission_id]
		if cached is Marker3D and is_instance_valid(cached):
			return cached as Marker3D
	_refresh_mission_socket_index()
	if _indexed_mission_markers.has(mission_id):
		var refreshed: Variant = _indexed_mission_markers[mission_id]
		if refreshed is Marker3D and is_instance_valid(refreshed):
			return refreshed as Marker3D
	return null


func get_mission_socket_data(mission_id: String) -> Dictionary:
	var missions_variant: Variant = mission_socket_definitions.get("missions", {})
	if missions_variant is Dictionary:
		var missions_dict: Dictionary = missions_variant as Dictionary
		var entry: Variant = missions_dict.get(mission_id, {})
		if entry is Dictionary:
			return (entry as Dictionary).duplicate(true)
	return {}


func get_peugeot_504_bay_marker() -> Marker3D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group(&"peugeot_504_bay"):
		if node is Marker3D and is_ancestor_of(node):
			return node as Marker3D
	return null


func get_crowd_nav_region() -> NavigationRegion3D:
	var nav_node: Node = get_node_or_null(crowd_nav_path)
	if nav_node is NavigationRegion3D:
		return nav_node as NavigationRegion3D
	return null


func _refresh_mission_socket_index() -> void:
	_indexed_mission_markers.clear()
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(&"loc06_mission_socket"):
		if node is Marker3D and is_ancestor_of(node):
			var marker: Marker3D = node as Marker3D
			var mission_id: String = str(marker.get_meta(&"mission_id", ""))
			if not mission_id.is_empty():
				_indexed_mission_markers[mission_id] = marker
				mission_socket_registered.emit(mission_id, marker)


func _mount_glb_into_socket(socket: Node3D, glb_path: String) -> Node3D:
	if mounted_glbs.has(socket.get_path()):
		var existing: Variant = mounted_glbs[socket.get_path()]
		if existing is Node3D and is_instance_valid(existing):
			return existing as Node3D

	var instance: Node = null
	if ResourceLoader.exists(glb_path, "PackedScene"):
		var loaded_res: Resource = ResourceLoader.load(glb_path)
		if loaded_res is PackedScene:
			instance = (loaded_res as PackedScene).instantiate()
	elif FileAccess.file_exists(glb_path):
		var gltf_doc: GLTFDocument = GLTFDocument.new()
		var gltf_state: GLTFState = GLTFState.new()
		var abs_path: String = ProjectSettings.globalize_path(glb_path)
		if gltf_doc.append_from_file(abs_path, gltf_state) == OK:
			instance = gltf_doc.generate_scene(gltf_state)

	if instance == null:
		return null
	if not (instance is Node3D):
		instance.queue_free()
		return null

	var mounted_3d: Node3D = instance as Node3D
	mounted_3d.add_to_group(&"loc06_mounted")
	mounted_3d.add_to_group(&"pbr_landmark")
	socket.add_child(mounted_3d)
	mounted_glbs[socket.get_path()] = mounted_3d

	var precinct_id: StringName = StringName(str(socket.get_meta(&"precinct_id", socket.name)))
	precinct_glb_mounted.emit(precinct_id, mounted_3d)
	return mounted_3d


func _is_protected_node(node: Node) -> bool:
	for group_name: String in PROTECTED_GROUPS:
		if node.is_in_group(StringName(group_name)):
			return true
	return false


func _is_legacy_filler_node(node: Node) -> bool:
	for group_name: String in LEGACY_FILLER_GROUPS:
		if node.is_in_group(StringName(group_name)):
			return true
	var node_name: String = node.name
	for prefix: String in LEGACY_FILLER_PREFIXES:
		if node_name.begins_with(prefix):
			return true
	return false


func _load_json_dictionary(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var raw_text: String = FileAccess.get_file_as_string(path)
	if raw_text.is_empty():
		return {}
	var parser: JSON = JSON.new()
	if parser.parse(raw_text) != OK:
		return {}
	var parsed: Variant = parser.data
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

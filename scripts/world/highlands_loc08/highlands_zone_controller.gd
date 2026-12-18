# LOC-08: ZoneRoot_Highlands Master District Controller
# Coordinates Highlands Fortified Solar Mansion + Highlands Park & Queen of Hearts Market (1 Hurworth Rd),
# wires ZESA grid blackout hooks, optional PBR GLB asset mounting, and mission socket lookups (M06, M12, M13, M21, S07_01).
extends Node3D
class_name HighlandsZoneController

signal zesa_state_changed(powered: bool)
signal mansion_power_cut_triggered(duration_s: float, reason: String)
signal mission_sockets_loaded(socket_count: int)

const ZONE_ID: String = "LOC-08"
const DISTRICT_ID: String = "highlands_loc08"
const PRECINCT_SCENE_PATHS: Dictionary = {
	&"highlands_solar_mansion": "res://scenes/world/zones/highlands_loc08/highlands_solar_mansion.tscn",
	&"queen_of_hearts_market": "res://scenes/world/zones/highlands_loc08/queen_of_hearts_market.tscn",
}
const OPTIONAL_HERO_GLBS: Dictionary = {
	&"highlands_park_pavilion": "res://assets/blender/highlands_park/highlands_park_mall_pavilion.glb",
	&"highlands_enterprise_gate": "res://assets/blender/highlands_park/highlands_enterprise_gate.glb",
	&"solar_mansion_hero": "res://assets/blender/highlands_loc08/highlands_solar_mansion_pbr.glb",
	&"queen_of_hearts_hero": "res://assets/blender/highlands_loc08/queen_of_hearts_market_pbr.glb",
}

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var solar_mansion_path: NodePath = NodePath("PrecinctSockets/HighlandsSolarMansion")
@export var queen_of_hearts_path: NodePath = NodePath("PrecinctSockets/QueenOfHeartsMarket")
@export var manifest_json_path: String = "res://data/zones/loc08_highlands_manifest.json"
@export var mission_sockets_json_path: String = "res://data/zones/loc08_highlands_mission_sockets.json"
@export var initial_zesa_powered: bool = true
@export var mount_optional_glbs_on_ready: bool = true

var zesa_powered: bool = true
var manifest_data: Dictionary = {}
var mission_sockets_data: Dictionary = {}
var _mounted_glbs: Dictionary = {}


func _ready() -> void:
	add_to_group(&"loc08_zone_root")
	add_to_group(&"zesa_grid_listener")
	zesa_powered = initial_zesa_powered
	_load_zone_json_configs()
	_connect_mansion_controller()
	if mount_optional_glbs_on_ready:
		mount_available_hero_glbs()
	on_zesa_grid_state_changed(zesa_powered)


func on_zesa_grid_state_changed(powered: bool) -> void:
	zesa_powered = powered
	var mansion_ctrl: SolarMansionPowerController = get_mansion_power_controller()
	if mansion_ctrl != null:
		mansion_ctrl.on_zesa_grid_state_changed(powered)

	var tree: SceneTree = get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group(&"highlands_zesa_lights"):
			if node is Light3D:
				(node as Light3D).visible = powered
		for fairy_node: Node in tree.get_nodes_in_group(&"highlands_fairy_lights"):
			if fairy_node is OmniLight3D:
				var fairy_light: OmniLight3D = fairy_node as OmniLight3D
				# Queen of Hearts fairy-lit lounge stays warmly lit via inverter/battery backup during ZESA cuts.
				fairy_light.visible = true
				fairy_light.light_energy = 1.65 if powered else 1.15

	zesa_state_changed.emit(powered)


func get_mansion_power_controller() -> SolarMansionPowerController:
	var node: Node = get_node_or_null(solar_mansion_path)
	if node is SolarMansionPowerController:
		return node as SolarMansionPowerController
	return null


func trigger_mansion_blackout_protocol(duration_s: float = 90.0, reason: String = "m13_blackout_protocol") -> bool:
	var mansion_ctrl: SolarMansionPowerController = get_mansion_power_controller()
	if mansion_ctrl == null:
		return false
	mansion_ctrl.trigger_sabotaged_power_cut(duration_s, reason)
	return true


func get_precinct_nodes() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var root: Node = get_node_or_null(precinct_sockets_path)
	if root == null:
		return result
	for child: Node in root.get_children():
		if child is Node3D:
			result.append(child as Node3D)
	return result


func find_mission_socket_marker(mission_id: String) -> Marker3D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group(&"loc08_mission_socket"):
		if node is Marker3D and str(node.get_meta(&"mission_id", "")) == mission_id:
			return node as Marker3D
	return null


func find_all_mission_socket_markers(mission_id: String) -> Array[Marker3D]:
	var matches: Array[Marker3D] = []
	var tree: SceneTree = get_tree()
	if tree == null:
		return matches
	for node: Node in tree.get_nodes_in_group(&"loc08_mission_socket"):
		if node is Marker3D and str(node.get_meta(&"mission_id", "")) == mission_id:
			matches.append(node as Marker3D)
	return matches


func get_mission_socket_config(mission_id: String) -> Dictionary:
	var missions_variant: Variant = mission_sockets_data.get("missions", {})
	if missions_variant is Dictionary:
		var missions_dict: Dictionary = missions_variant as Dictionary
		var entry: Variant = missions_dict.get(mission_id, {})
		if entry is Dictionary:
			return entry as Dictionary
	return {}


func mount_available_hero_glbs() -> int:
	var mounted_count: int = 0
	var tree: SceneTree = get_tree()
	if tree == null:
		return 0
	for node: Node in tree.get_nodes_in_group(&"loc08_glb_mount"):
		if not (node is Node3D):
			continue
		var mount_point: Node3D = node as Node3D
		var glb_path: String = str(mount_point.get_meta(&"glb_path", ""))
		if glb_path.is_empty():
			continue
		if _mounted_glbs.has(mount_point.get_path()):
			continue
		var instance: Node3D = _load_optional_glb(glb_path)
		if instance != null:
			instance.add_to_group(&"pbr_landmark")
			instance.add_to_group(&"loc08_mounted")
			mount_point.add_child(instance)
			_mounted_glbs[mount_point.get_path()] = instance
			mounted_count += 1
	return mounted_count


func _connect_mansion_controller() -> void:
	var mansion_ctrl: SolarMansionPowerController = get_mansion_power_controller()
	if mansion_ctrl == null:
		return
	if not mansion_ctrl.power_cut_started.is_connected(_on_mansion_power_cut_started):
		mansion_ctrl.power_cut_started.connect(_on_mansion_power_cut_started)


func _on_mansion_power_cut_started(duration_s: float, reason: String) -> void:
	mansion_power_cut_triggered.emit(duration_s, reason)


func _load_zone_json_configs() -> void:
	manifest_data = _read_json_dict(manifest_json_path)
	mission_sockets_data = _read_json_dict(mission_sockets_json_path)
	var missions_variant: Variant = mission_sockets_data.get("missions", {})
	var socket_count: int = 0
	if missions_variant is Dictionary:
		socket_count = (missions_variant as Dictionary).size()
	mission_sockets_loaded.emit(socket_count)


func _read_json_dict(res_path: String) -> Dictionary:
	if res_path.is_empty() or not FileAccess.file_exists(res_path):
		return {}
	var file: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if file == null:
		return {}
	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _load_optional_glb(glb_path: String) -> Node3D:
	var inst: Node = null
	if ResourceLoader.exists(glb_path, "PackedScene"):
		var res: Resource = ResourceLoader.load(glb_path)
		if res is PackedScene:
			inst = (res as PackedScene).instantiate()
	elif FileAccess.file_exists(glb_path):
		var gltf_doc: GLTFDocument = GLTFDocument.new()
		var gltf_state: GLTFState = GLTFState.new()
		var abs_path: String = ProjectSettings.globalize_path(glb_path)
		if gltf_doc.append_from_file(abs_path, gltf_state) == OK:
			inst = gltf_doc.generate_scene(gltf_state)

	if inst == null:
		return null
	if not (inst is Node3D):
		inst.queue_free()
		return null
	return inst as Node3D

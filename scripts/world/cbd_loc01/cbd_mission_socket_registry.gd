extends Node3D
## =============================================================================
## No Way Home — CbdMissionSocketRegistry (LOC-01 / Sub-Agent LOC01-A09)
## Loads res://data/zones/loc01_cbd_mission_sockets.json for all 15 LOC-01
## Harare CBD missions (M01..M32, E01, E03, S06_01..S06_04).
## =============================================================================
class_name CbdMissionSocketRegistry

signal registry_loaded(mission_count: int, socket_count: int)
signal mission_layer_activated(mission_id: String, layer_node: Node3D, socket_count: int)
signal mission_layer_deactivated(mission_id: String)

const REQUIRED_LOC01_MISSIONS: PackedStringArray = PackedStringArray([
	"M01", "M05", "M11", "M19", "M22", "M25", "M28", "M30", "M32",
	"E01", "E03", "S06_01", "S06_02", "S06_03", "S06_04",
])

@export_file("*.json") var sockets_json_path: String = "res://data/zones/loc01_cbd_mission_sockets.json"
@export var zone_root_path: NodePath = NodePath("..")
@export var bench_vision_overlay_path: NodePath = NodePath("")
@export var load_on_ready: bool = true

var _is_loaded: bool = false
var _sockets_by_mission: Dictionary = {}
var _active_layers: Dictionary = {}


func _ready() -> void:
	if load_on_ready:
		load_registry()


func load_registry() -> bool:
	_sockets_by_mission.clear()
	_is_loaded = false
	if not FileAccess.file_exists(sockets_json_path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(sockets_json_path))
	if not (parsed is Dictionary):
		return false
	var missions_dict: Dictionary = (parsed as Dictionary).get("missions", {}) as Dictionary
	var total_sockets: int = 0
	for raw_key: Variant in missions_dict.keys():
		var mission_id: String = str(raw_key).strip_edges().to_upper()
		var entry: Dictionary = missions_dict[raw_key] as Dictionary
		var arr: Array[Dictionary] = []
		for item: Variant in entry.get("sockets", []):
			if item is Dictionary:
				arr.append((item as Dictionary).duplicate(true))
				total_sockets += 1
		_sockets_by_mission[mission_id] = arr
	_is_loaded = true
	registry_loaded.emit(_sockets_by_mission.size(), total_sockets)
	return true


func get_sockets_for_mission(mission_id: String) -> Array[Dictionary]:
	if not _is_loaded:
		load_registry()
	var key: String = mission_id.strip_edges().to_upper()
	var out: Array[Dictionary] = []
	if not _sockets_by_mission.has(key):
		return out
	for s: Dictionary in _sockets_by_mission[key] as Array[Dictionary]:
		out.append(s.duplicate(true))
	return out


func activate_mission_layer(mission_id: String) -> Node3D:
	if not _is_loaded:
		load_registry()
	var key: String = mission_id.strip_edges().to_upper()
	if _active_layers.has(key):
		return _active_layers[key] as Node3D
	var parent_root: Node = get_node_or_null(zone_root_path)
	if parent_root == null:
		parent_root = self
	var layer: Node3D = Node3D.new()
	layer.name = "MissionLayer_%s" % key
	parent_root.add_child(layer)
	var sockets: Array[Dictionary] = get_sockets_for_mission(key)
	var bv: CbdBenchVisionOverlay = get_node_or_null(bench_vision_overlay_path) as CbdBenchVisionOverlay
	for sock: Dictionary in sockets:
		var marker: Marker3D = Marker3D.new()
		marker.name = str(sock.get("socket_id", "Socket"))
		var pos_arr: Array = sock.get("local_pos", [0.0, 0.0, 0.0]) as Array
		if pos_arr.size() >= 3:
			marker.position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		marker.set_meta(&"mission_id", key)
		marker.set_meta(&"landmark_parent", str(sock.get("landmark_parent", "")))
		layer.add_child(marker)
		if bv != null:
			var tags: Array = sock.get("bench_vision_tags", []) as Array
			if not tags.is_empty():
				bv.register_target_node("%s_%s" % [key, marker.name], marker, CbdBenchVisionOverlay.parse_category_tag(str(tags[0])), marker.name, str(sock.get("landmark_parent", "")))
	_active_layers[key] = layer
	mission_layer_activated.emit(key, layer, sockets.size())
	return layer


func deactivate_mission_layer(mission_id: String) -> void:
	var key: String = mission_id.strip_edges().to_upper()
	if not _active_layers.has(key):
		return
	var layer: Node3D = _active_layers[key] as Node3D
	if layer != null and is_instance_valid(layer):
		layer.queue_free()
	_active_layers.erase(key)
	mission_layer_deactivated.emit(key)

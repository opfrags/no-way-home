class_name Veh08TrafficPackController
extends Node3D
## Strict-typed Godot 4.3 Forward+ controller for the VEH-08 Harare Civilian & Utility Traffic Pack.
## Manages vehicle metadata lookup, solo/lineup visibility, weighted Harare district spawning,
## and ZESA / City of Harare amber beacon pulsing.

@export_file("*.json") var data_json_path: String = "res://data/vehicles/veh08_civilian_utility_pack.json"
@export var pack_model_path: NodePath = NodePath("PackModel")
@export var beacons_enabled: bool = true
@export_range(0.5, 8.0, 0.1) var beacon_pulse_hz: float = 2.4

var _specs_by_id: Dictionary = {}
var _nodes_by_id: Dictionary = {}
var _beacon_materials: Array[StandardMaterial3D] = []
var _beacon_phase: float = 0.0
var _active_vehicle_id: String = ""


func _ready() -> void:
	load_pack_data()
	_index_vehicle_nodes()
	_cache_beacon_materials()


func _process(delta: float) -> void:
	if not beacons_enabled or _beacon_materials.is_empty():
		return
	_beacon_phase += delta * TAU * beacon_pulse_hz
	var pulse: float = 0.5 + 0.5 * sin(_beacon_phase)
	var energy: float = lerpf(0.8, 4.5, pulse)
	for mat: StandardMaterial3D in _beacon_materials:
		mat.emission_energy_multiplier = energy


func load_pack_data() -> bool:
	_specs_by_id.clear()
	if not FileAccess.file_exists(data_json_path):
		push_warning("Veh08TrafficPackController: Missing data JSON at %s" % data_json_path)
		return false

	var file: FileAccess = FileAccess.open(data_json_path, FileAccess.READ)
	if file == null:
		push_error("Veh08TrafficPackController: Failed to open %s" % data_json_path)
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Veh08TrafficPackController: Invalid JSON root in %s" % data_json_path)
		return false

	var root_dict: Dictionary = parsed as Dictionary
	var vehicles_raw: Variant = root_dict.get("vehicles", [])
	if typeof(vehicles_raw) != TYPE_ARRAY:
		return false

	var vehicles_list: Array = vehicles_raw as Array
	for item: Variant in vehicles_list:
		if typeof(item) == TYPE_DICTIONARY:
			var spec: Dictionary = item as Dictionary
			var vid: String = str(spec.get("id", ""))
			if not vid.is_empty():
				_specs_by_id[vid] = spec

	return not _specs_by_id.is_empty()


func _index_vehicle_nodes() -> void:
	_nodes_by_id.clear()
	var model_root: Node = get_node_or_null(pack_model_path)
	if model_root == null:
		return

	for vid_variant: Variant in _specs_by_id.keys():
		var vid: String = str(vid_variant)
		var spec: Dictionary = _specs_by_id[vid] as Dictionary
		var node_name: String = str(spec.get("node_name", ""))
		if node_name.is_empty():
			continue
		var found: Node = model_root.find_child(node_name, true, false)
		if found is Node3D:
			_nodes_by_id[vid] = found as Node3D


func _cache_beacon_materials() -> void:
	_beacon_materials.clear()
	var model_root: Node = get_node_or_null(pack_model_path)
	if model_root == null:
		return

	var stack: Array[Node] = [model_root]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		for child: Node in current.get_children():
			stack.append(child)
		if current is MeshInstance3D:
			var mi: MeshInstance3D = current as MeshInstance3D
			var mesh_name: String = mi.name.to_lower()
			if mesh_name.contains("beacon_amber") or mesh_name.contains("beacon_dome"):
				var mat: Material = mi.get_active_material(0)
				if mat is StandardMaterial3D:
					var unique_mat: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					unique_mat.emission_enabled = true
					mi.set_surface_override_material(0, unique_mat)
					_beacon_materials.append(unique_mat)


func get_vehicle_ids() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for vid_variant: Variant in _specs_by_id.keys():
		result.append(str(vid_variant))
	result.sort()
	return result


func get_vehicle_spec(vehicle_id: String) -> Dictionary:
	if _specs_by_id.has(vehicle_id):
		return (_specs_by_id[vehicle_id] as Dictionary).duplicate(true)
	return {}


func get_vehicle_node(vehicle_id: String) -> Node3D:
	if _nodes_by_id.has(vehicle_id):
		return _nodes_by_id[vehicle_id] as Node3D
	return null


func select_active_vehicle(vehicle_id: String) -> bool:
	if not _specs_by_id.has(vehicle_id):
		return false
	_active_vehicle_id = vehicle_id
	for vid_variant: Variant in _nodes_by_id.keys():
		var vid: String = str(vid_variant)
		var vnode: Node3D = _nodes_by_id[vid] as Node3D
		vnode.visible = (vid == vehicle_id)
	return true


func show_all_vehicles() -> void:
	_active_vehicle_id = ""
	for vid_variant: Variant in _nodes_by_id.keys():
		var vnode: Node3D = _nodes_by_id[str(vid_variant)] as Node3D
		vnode.visible = true


func set_beacons_enabled(enabled: bool) -> void:
	beacons_enabled = enabled
	if not enabled:
		for mat: StandardMaterial3D in _beacon_materials:
			mat.emission_energy_multiplier = 0.0


func pick_weighted_harare_vehicle(district: String, rng: RandomNumberGenerator) -> String:
	var candidates: Array[String] = []
	var weights: PackedFloat32Array = PackedFloat32Array()
	var total_weight: float = 0.0

	for vid_variant: Variant in _specs_by_id.keys():
		var vid: String = str(vid_variant)
		var spec: Dictionary = _specs_by_id[vid] as Dictionary
		var w: float = float(spec.get("spawn_weight", 0.1))
		var districts_raw: Variant = spec.get("districts", [])
		if not district.is_empty() and typeof(districts_raw) == TYPE_ARRAY:
			var dlist: Array = districts_raw as Array
			if not dlist.has(district):
				continue
		candidates.append(vid)
		weights.append(w)
		total_weight += w

	if candidates.is_empty() or total_weight <= 0.0:
		var all_ids: PackedStringArray = get_vehicle_ids()
		return all_ids[0] if not all_ids.is_empty() else ""

	var roll: float = rng.randf_range(0.0, total_weight)
	var acc: float = 0.0
	for i: int in range(candidates.size()):
		acc += weights[i]
		if roll <= acc:
			return candidates[i]
	return candidates[candidates.size() - 1]

## =============================================================================
## No Way Home — LOC-05: ZoneRoot_IndustrialWest Master District Controller
## -----------------------------------------------------------------------------
## District: Southerton / Workington Industrial West along Lytton Rd (Harare)
## Engine: Godot 4.3 Forward+ | Strict-Typed GDScript (Zero Warnings)
## Coordinates: Center (-17.8660, 31.0220), 1 unit = 1 metre (+X East, -Z North)
##
## Responsibilities:
##   - Coordinates the Workington ZESA Substation and Lytton Rd Rail Yards
##     sub-precincts under `ZoneRoot_IndustrialWest`.
##   - Bridges district power state with `zesa_grid_controllers` (and legacy
##     `zesa_grid_controller`) and propagates blackout/switchover states to
##     industrial yard floodlights, rail signals, and substation switchgear.
##   - Loads and validates `res://data/zones/loc05_industrial_west_manifest.json`
##     and `res://data/zones/loc05_industrial_west_mission_sockets.json`
##     covering missions M09, M12, M13, M24, and S05_02.
##   - Safely mounts optional Blender PBR `.glb` hero assets when present via
##     `ResourceLoader.exists()` without breaking scene load if omitted.
## =============================================================================
class_name IndustrialWestZoneController
extends Node3D

signal zesa_state_changed(powered: bool, power_source: String)
signal mission_sockets_loaded(socket_count: int)
signal substation_sabotage_reported(sabotage_kind: String, duration_s: float)

const ZONE_ID: String = "LOC-05"
const DISTRICT_ID: String = "industrial_west_workington"
const MANIFEST_JSON_PATH: String = "res://data/zones/loc05_industrial_west_manifest.json"
const MISSION_SOCKETS_JSON_PATH: String = "res://data/zones/loc05_industrial_west_mission_sockets.json"

const PRECINCT_SCENE_PATHS: Dictionary = {
	&"workington_zesa_substation": "res://scenes/world/zones/industrial_west_loc05/workington_zesa_substation.tscn",
	&"lytton_rd_rail_yards": "res://scenes/world/zones/industrial_west_loc05/lytton_rd_rail_yards.tscn",
}

const REQUIRED_MISSION_IDS: PackedStringArray = PackedStringArray([
	"M09",
	"M12",
	"M13",
	"M24",
	"S05_02",
])

const OPTIONAL_HERO_GLB_MOUNTS: Dictionary = {
	"SouthertonGrainSilosMount": "res://assets/blender/southerton_workington/southerton_grain_silos.glb",
	"WorkingtonFoundryHallMount": "res://assets/blender/southerton_workington/workington_foundry_hall.glb",
	"WorkingtonSubstationPbrMount": "res://assets/blender/industrial_west_loc05/workington_zesa_substation_pbr.glb",
	"LyttonRailYardsPbrMount": "res://assets/blender/industrial_west_loc05/lytton_rd_rail_yards_pbr.glb",
}

@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var substation_node_path: NodePath = NodePath("PrecinctSockets/WorkingtonZesaSubstation")
@export var rail_yards_node_path: NodePath = NodePath("PrecinctSockets/LyttonRdRailYards")
@export var hero_glb_mounts_path: NodePath = NodePath("HeroGlbMounts")
@export var nav_region_path: NodePath = NodePath("IndustrialWestNavMesh")
@export var initial_zesa_powered: bool = true
@export var mount_optional_glbs_on_ready: bool = true
@export var strip_legacy_fillers_on_ready: bool = true

var zesa_powered: bool = true
var current_power_source: String = "grid"
var _manifest_data: Dictionary = {}
var _mission_socket_data: Dictionary = {}
var _mission_markers: Dictionary = {}
var _substation_controller: WorkingtonSubstationController = null


func _ready() -> void:
	add_to_group(&"loc05_zone_root")
	add_to_group(&"zesa_grid_listener")
	add_to_group(&"zesa_power_consumer")

	zesa_powered = initial_zesa_powered
	current_power_source = "grid" if initial_zesa_powered else "none"

	_manifest_data = _load_json_dictionary(MANIFEST_JSON_PATH)
	_mission_socket_data = _load_json_dictionary(MISSION_SOCKETS_JSON_PATH)

	if strip_legacy_fillers_on_ready:
		strip_legacy_fillers()

	if mount_optional_glbs_on_ready:
		_mount_optional_hero_glbs()

	_bind_substation_controller()
	_index_mission_socket_markers()
	on_zesa_grid_state_changed(zesa_powered, current_power_source)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id != DISTRICT_ID and district_id != "southerton_workington":
		return
	var source: String = "grid" if powered else "none"
	if _substation_controller != null:
		source = _substation_controller.get_active_power_source()
	on_zesa_grid_state_changed(powered, source)


func on_zesa_grid_state_changed(powered: bool, power_source: String = "grid") -> void:
	zesa_powered = powered
	current_power_source = power_source

	var tree: SceneTree = get_tree()
	if tree != null:
		var yard_lights: Array[Node] = tree.get_nodes_in_group(&"loc05_zesa_lights")
		for node: Node in yard_lights:
			if node is Light3D:
				(node as Light3D).visible = powered
		var emergency_lights: Array[Node] = tree.get_nodes_in_group(&"loc05_emergency_lights")
		for em_node: Node in emergency_lights:
			if em_node is Light3D:
				(em_node as Light3D).visible = not powered
		var rail_signals: Array[Node] = tree.get_nodes_in_group(&"loc05_rail_signals")
		for sig_node: Node in rail_signals:
			if sig_node is Light3D:
				var sig_light: Light3D = sig_node as Light3D
				sig_light.light_energy = 2.4 if powered else 0.45

	zesa_state_changed.emit(powered, power_source)


func get_precinct_nodes() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var root: Node = get_node_or_null(precinct_sockets_path)
	if root == null:
		return result
	for child: Node in root.get_children():
		if child is Node3D:
			result.append(child as Node3D)
	return result


func get_substation_controller() -> WorkingtonSubstationController:
	return _substation_controller


func find_mission_socket_marker(mission_id: String) -> Marker3D:
	if _mission_markers.has(mission_id):
		var cached: Variant = _mission_markers[mission_id]
		if cached is Marker3D and is_instance_valid(cached):
			return cached as Marker3D
	_index_mission_socket_markers()
	if _mission_markers.has(mission_id):
		return _mission_markers[mission_id] as Marker3D
	return null


func get_registered_mission_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for key: Variant in _mission_markers.keys():
		out.append(str(key))
	out.sort()
	return out


func has_all_required_mission_sockets() -> bool:
	for mission_id: String in REQUIRED_MISSION_IDS:
		if find_mission_socket_marker(mission_id) == null:
			return false
	return true


func get_manifest_snapshot() -> Dictionary:
	return _manifest_data.duplicate(true)


func get_mission_sockets_snapshot() -> Dictionary:
	return _mission_socket_data.duplicate(true)


func strip_legacy_fillers() -> int:
	var removed_count: int = 0
	var parent_node: Node = get_parent()
	if parent_node == null:
		return 0
	var prefixes: PackedStringArray = PackedStringArray([
		"IndustrialWest_Filler",
		"Southerton_Filler",
		"Workington_Filler",
		"Placeholder_",
		"Blockout_",
		"Greybox_",
	])
	for sibling: Node in parent_node.get_children():
		if sibling == self:
			continue
		if sibling.is_in_group(&"pbr_landmark") or sibling.is_in_group(&"loc05_mounted") or sibling.is_in_group(&"loc05_zone_root"):
			continue
		var should_strip: bool = sibling.is_in_group(&"legacy_placeholder") or sibling.is_in_group(&"blockout_mesh")
		if not should_strip:
			for prefix: String in prefixes:
				if sibling.name.begins_with(prefix):
					should_strip = true
					break
		if should_strip:
			sibling.queue_free()
			removed_count += 1
	return removed_count


func _bind_substation_controller() -> void:
	var node: Node = get_node_or_null(substation_node_path)
	if node is WorkingtonSubstationController:
		_substation_controller = node as WorkingtonSubstationController
	elif node != null:
		for child: Node in node.get_children():
			if child is WorkingtonSubstationController:
				_substation_controller = child as WorkingtonSubstationController
				break

	if _substation_controller != null:
		if not _substation_controller.substation_power_changed.is_connected(_on_substation_power_changed):
			_substation_controller.substation_power_changed.connect(_on_substation_power_changed)
		if not _substation_controller.substation_sabotaged.is_connected(_on_substation_sabotaged):
			_substation_controller.substation_sabotaged.connect(_on_substation_sabotaged)


func _on_substation_power_changed(powered: bool, power_source: String) -> void:
	on_zesa_grid_state_changed(powered, power_source)


func _on_substation_sabotaged(sabotage_kind: String, duration_s: float) -> void:
	substation_sabotage_reported.emit(sabotage_kind, duration_s)


func _index_mission_socket_markers() -> void:
	_mission_markers.clear()
	var tree: SceneTree = get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group(&"loc05_mission_socket"):
			if node is Marker3D:
				var marker: Marker3D = node as Marker3D
				var mission_id: String = str(marker.get_meta(&"mission_id", ""))
				if not mission_id.is_empty():
					_mission_markers[mission_id] = marker
	mission_sockets_loaded.emit(_mission_markers.size())


func _mount_optional_hero_glbs() -> void:
	var mounts_root: Node = get_node_or_null(hero_glb_mounts_path)
	if mounts_root == null:
		return
	for mount_name_var: Variant in OPTIONAL_HERO_GLB_MOUNTS.keys():
		var mount_name: String = str(mount_name_var)
		var glb_path: String = str(OPTIONAL_HERO_GLB_MOUNTS[mount_name])
		var anchor: Node3D = mounts_root.get_node_or_null(mount_name) as Node3D
		if anchor == null or anchor.get_child_count() > 0:
			continue
		if not ResourceLoader.exists(glb_path):
			continue
		var loaded: Resource = ResourceLoader.load(glb_path)
		if loaded is PackedScene:
			var instance: Node = (loaded as PackedScene).instantiate()
			if instance != null:
				instance.add_to_group(&"pbr_landmark")
				instance.add_to_group(&"loc05_mounted")
				anchor.add_child(instance)


func _load_json_dictionary(resource_path: String) -> Dictionary:
	if not FileAccess.file_exists(resource_path):
		return {}
	var file: FileAccess = FileAccess.open(resource_path, FileAccess.READ)
	if file == null:
		return {}
	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

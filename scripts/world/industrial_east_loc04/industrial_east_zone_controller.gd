# LOC-04: ZoneRoot_IndustrialEast Master District Controller
# Mounts Graniteside yards, Bheki's Foundry & Lathe Shop interior, and Msasa Fuel Depot Bay 2,
# strips legacy fillers, wires ZESA industrial feeder hooks, manifest data, and valve hazard alarms.
extends Node3D
class_name IndustrialEastZoneController

signal zesa_state_changed(powered: bool)
signal depot_hazard_alarm_changed(active: bool, sabotaged_count: int)
signal bay2_sabotage_completed()

const PRECINCT_SCENE_PATHS: Dictionary = {
	&"graniteside_yards": "res://scenes/world/zones/industrial_east_loc04/graniteside_yards_precinct.tscn",
	&"bheki_foundry": "res://scenes/world/zones/industrial_east_loc04/bheki_foundry_interior.tscn",
	&"msasa_fuel_depot": "res://scenes/world/zones/industrial_east_loc04/msasa_fuel_depot_precinct.tscn",
}

@export var manifest_path: String = "res://data/zones/loc04_industrial_east_manifest.json"
@export var zesa_district_id: String = "industrial_east_feeder"
@export var precinct_sockets_path: NodePath = NodePath("PrecinctSockets")
@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var nav_region_path: NodePath = NodePath("IndustrialEastNavMesh")
@export var strip_fillers_on_ready: bool = true
@export var initial_zesa_powered: bool = true

var zesa_powered: bool = true
var depot_hazard_alarm_active: bool = false
var _manifest_cache: Dictionary = {}
var _connected_valves: Array[Node] = []


func _ready() -> void:
	add_to_group(&"loc04_zone_root")
	add_to_group(&"zesa_grid_listener")
	add_to_group(&"harare_streetlights")
	_load_manifest()
	_wire_msasa_valves()
	zesa_powered = initial_zesa_powered
	if strip_fillers_on_ready:
		var stripper := get_node_or_null(filler_stripper_path)
		if stripper and stripper.has_method("strip_legacy_fillers"):
			stripper.strip_legacy_fillers()
	on_zesa_grid_state_changed(zesa_powered)


# SYS-02 ZesaGridController compatibility hooks
func set_grid_powered(powered: bool) -> void:
	on_zesa_grid_state_changed(powered)


func set_district_power(district_id: String, powered: bool) -> void:
	if district_id == zesa_district_id or district_id.is_empty():
		on_zesa_grid_state_changed(powered)


func on_zesa_grid_state_changed(powered: bool) -> void:
	zesa_powered = powered
	var tree := get_tree()
	if tree != null:
		for light in tree.get_nodes_in_group(&"industrial_east_zesa_lights"):
			if light is Light3D:
				(light as Light3D).visible = powered
	var bench := get_bheki_bench()
	if bench != null and bench.has_method("set_zesa_powered"):
		bench.set_zesa_powered(powered)
	zesa_state_changed.emit(powered)


func get_manifest() -> Dictionary:
	if _manifest_cache.is_empty():
		_load_manifest()
	return _manifest_cache


func get_precinct_nodes() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var root := get_node_or_null(precinct_sockets_path)
	if root == null:
		return result
	for child in root.get_children():
		if child is Node3D:
			result.append(child as Node3D)
	return result


func find_mission_socket_marker(mission_id: String) -> Marker3D:
	var tree := get_tree()
	if tree == null:
		return null
	for node in tree.get_nodes_in_group(&"loc04_mission_socket"):
		if node is Marker3D and str(node.get_meta(&"mission_id", "")) == mission_id:
			return node as Marker3D
	return null


func get_all_mission_socket_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	var tree := get_tree()
	if tree == null:
		return ids
	for node in tree.get_nodes_in_group(&"loc04_mission_socket"):
		if node is Marker3D:
			var mid: String = str(node.get_meta(&"mission_id", ""))
			if not mid.is_empty() and not ids.has(mid):
				ids.append(mid)
	return ids


func get_veh05_bowser_anchor() -> Marker3D:
	var tree := get_tree()
	if tree == null:
		return null
	for node in tree.get_nodes_in_group(&"veh05_bowser_anchor"):
		if node is Marker3D:
			return node as Marker3D
	return null


func get_bheki_bench() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	for node in tree.get_nodes_in_group(&"bheki_foundry_bench"):
		if node is Node3D:
			return node as Node3D
	return null


func get_msasa_valves() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var tree := get_tree()
	if tree == null:
		return result
	for node in tree.get_nodes_in_group(&"msasa_fuel_valve"):
		if node is Node3D:
			result.append(node as Node3D)
	return result


func get_sabotaged_valve_count() -> int:
	var count := 0
	for valve in get_msasa_valves():
		if valve.has_method("is_sabotaged") and bool(valve.call("is_sabotaged")):
			count += 1
	return count


func get_effective_noise_floor_db(acoustic_zone_id: String) -> float:
	var manifest := get_manifest()
	var cues: Variant = manifest.get("audio_ambience_cues", {})
	if cues is Dictionary:
		var zones: Variant = (cues as Dictionary).get("acoustic_zones", [])
		if zones is Array:
			for entry in zones:
				if entry is Dictionary and str(entry.get("id", "")) == acoustic_zone_id:
					var base_db: float = float(entry.get("noise_floor_db", 60.0))
					var delta_db: float = float(entry.get("zesa_blackout_delta_db", 0.0))
					return base_db if zesa_powered else (base_db + delta_db)
	return 60.0


func _load_manifest() -> void:
	if manifest_path.is_empty() or not FileAccess.file_exists(manifest_path):
		return
	var f := FileAccess.open(manifest_path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_manifest_cache = parsed as Dictionary


func _wire_msasa_valves() -> void:
	for valve in get_msasa_valves():
		if _connected_valves.has(valve):
			continue
		if valve.has_signal(&"hazard_alarm_triggered"):
			valve.connect(&"hazard_alarm_triggered", Callable(self, "_on_valve_hazard_alarm"))
		if valve.has_signal(&"valve_state_changed"):
			valve.connect(&"valve_state_changed", Callable(self, "_on_valve_state_changed"))
		_connected_valves.append(valve)


func _on_valve_hazard_alarm(_valve_id: String, _bay_id: String, _pressure_bar: float) -> void:
	_evaluate_depot_alarm_state()


func _on_valve_state_changed(_valve_id: String, _new_state: int) -> void:
	_evaluate_depot_alarm_state()


func _evaluate_depot_alarm_state() -> void:
	var valves := get_msasa_valves()
	var sabotaged := get_sabotaged_valve_count()
	var any_alarm := false
	for v in valves:
		if bool(v.get("hazard_alarm_active")):
			any_alarm = true
			break
	var prev_alarm := depot_hazard_alarm_active
	depot_hazard_alarm_active = any_alarm
	if prev_alarm != depot_hazard_alarm_active or sabotaged > 0:
		depot_hazard_alarm_changed.emit(depot_hazard_alarm_active, sabotaged)
	if valves.size() > 0 and sabotaged == valves.size():
		bay2_sabotage_completed.emit()

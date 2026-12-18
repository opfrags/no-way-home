class_name AirportZoneController
extends Node3D
## Root controller for LOC-12 (Airport District — ZoneRoot_Airport).
## Coordinates Airport Rd Expressway, RGM International Airport Cargo Terminal, and
## Private Charter Hangar 04 precincts, including ZESA SYS-02 grid load-shedding,
## 250kVA standby backup generator failover (12s ATS blind spot), door controllers,
## mission sockets (M09, M10, M32, E04), and VEH-07 Customs Forklift anchor lookup.

signal zesa_grid_state_changed(grid_powered: bool, effective_power_online: bool)
signal backup_generator_state_changed(active: bool, sabotaged: bool)
signal ats_blind_spot_started(duration_sec: float)
signal precinct_entered(precinct_id: String)

const ZONE_ID: String = "LOC-12"
const DISTRICT_ID: String = "airport_district"
const DEFAULT_MANIFEST_PATH: String = "res://data/zones/loc12_airport_manifest.json"

@export var manifest_path: String = DEFAULT_MANIFEST_PATH
@export var strip_bounds_min: Vector3 = Vector3(-90.0, -5.0, -90.0)
@export var strip_bounds_max: Vector3 = Vector3(130.0, 45.0, 90.0)
@export var ats_transfer_delay_sec: float = 12.0
@export var sabotage_blackout_sec: float = 90.0

var manifest_data: Dictionary = {}
var is_grid_powered: bool = true
var is_backup_generator_active: bool = false
var is_backup_generator_sabotaged: bool = false
var ats_blind_spot_remaining: float = 0.0

var _lights_grid_only: Array[Light3D] = []
var _lights_essential_backup: Array[Light3D] = []
var _door_controllers: Dictionary = {}
var _mission_anchors: Dictionary = {}
var _vehicle_anchors: Dictionary = {}
var _acoustic_zones: Dictionary = {}


func _ready() -> void:
	add_to_group(&"loc12_zone_root")
	add_to_group(&"zesa_grid_listener")
	add_to_group(&"harare_streetlights")

	_load_manifest()
	_run_filler_stripper()
	_discover_precinct_nodes()
	_apply_power_state()


func _process(delta: float) -> void:
	if ats_blind_spot_remaining > 0.0:
		ats_blind_spot_remaining = maxf(0.0, ats_blind_spot_remaining - delta)
		if ats_blind_spot_remaining <= 0.0 and not is_grid_powered and not is_backup_generator_sabotaged:
			is_backup_generator_active = true
			backup_generator_state_changed.emit(true, false)
			_apply_power_state()


# ---------------------------------------------------------------------------
# ZESA SYS-02 Grid & Standby Backup Generator API
# ---------------------------------------------------------------------------
func set_grid_powered(powered: bool) -> void:
	is_grid_powered = powered
	if powered:
		is_backup_generator_active = false
		ats_blind_spot_remaining = 0.0
		backup_generator_state_changed.emit(false, is_backup_generator_sabotaged)
	else:
		if not is_backup_generator_sabotaged:
			is_backup_generator_active = false
			ats_blind_spot_remaining = ats_transfer_delay_sec
			ats_blind_spot_started.emit(ats_transfer_delay_sec)
		else:
			is_backup_generator_active = false
			ats_blind_spot_remaining = 0.0
	_apply_power_state()


func set_district_power(district_id: String, powered: bool) -> void:
	var lower := district_id.to_lower()
	if lower == DISTRICT_ID or lower == "airport" or lower == "loc-12" or lower == "all":
		set_grid_powered(powered)


func on_zesa_grid_state_changed(powered: bool) -> void:
	set_grid_powered(powered)


func set_backup_generator_active(active: bool) -> void:
	if is_backup_generator_sabotaged and active:
		return
	is_backup_generator_active = active
	if active:
		ats_blind_spot_remaining = 0.0
	backup_generator_state_changed.emit(is_backup_generator_active, is_backup_generator_sabotaged)
	_apply_power_state()


func sabotage_backup_generator() -> void:
	is_backup_generator_sabotaged = true
	is_backup_generator_active = false
	ats_blind_spot_remaining = 0.0
	backup_generator_state_changed.emit(false, true)
	_apply_power_state()


func restore_backup_generator() -> void:
	is_backup_generator_sabotaged = false
	if not is_grid_powered:
		is_backup_generator_active = true
	backup_generator_state_changed.emit(is_backup_generator_active, false)
	_apply_power_state()


func get_effective_power_online() -> bool:
	return is_grid_powered or (is_backup_generator_active and not is_backup_generator_sabotaged)


func _apply_power_state() -> void:
	var essential_online := get_effective_power_online()
	for light in _lights_grid_only:
		if is_instance_valid(light):
			light.visible = is_grid_powered
	for light in _lights_essential_backup:
		if is_instance_valid(light):
			light.visible = essential_online
	for door_id in _door_controllers.keys():
		var ctrl := _door_controllers[door_id] as AirportDoorController
		if is_instance_valid(ctrl):
			ctrl.set_power_available(essential_online)
	zesa_grid_state_changed.emit(is_grid_powered, essential_online)


# ---------------------------------------------------------------------------
# Mission, Vehicle & Door Lookup Helpers
# ---------------------------------------------------------------------------
func get_mission_anchor(anchor_name: String) -> Marker3D:
	return _mission_anchors.get(anchor_name, null) as Marker3D


func get_vehicle_anchor(vehicle_id: String) -> Marker3D:
	return _vehicle_anchors.get(vehicle_id, null) as Marker3D


func get_veh07_forklift_anchor() -> Marker3D:
	return get_vehicle_anchor("VEH-07")


func get_door_controller(door_id: String) -> AirportDoorController:
	return _door_controllers.get(door_id, null) as AirportDoorController


func get_acoustic_noise_floor_db(precinct_id: String) -> float:
	if _acoustic_zones.has(precinct_id):
		var entry: Dictionary = _acoustic_zones[precinct_id]
		return float(entry.get("noise_floor_db", -24.0))
	return -24.0


func notify_precinct_entered(precinct_id: String) -> void:
	precinct_entered.emit(precinct_id)


# ---------------------------------------------------------------------------
# Internal Setup & Discovery
# ---------------------------------------------------------------------------
func _load_manifest() -> void:
	var abs_path := ProjectSettings.globalize_path(manifest_path)
	if not FileAccess.file_exists(abs_path):
		return
	var text := FileAccess.get_file_as_string(abs_path)
	var parsed := JSON.parse_string(text)
	if parsed is Dictionary:
		manifest_data = parsed
		var cues: Dictionary = manifest_data.get("audio_ambience_cues", {})
		var zones: Dictionary = cues.get("acoustic_zones", {})
		_acoustic_zones = zones


func _run_filler_stripper() -> void:
	var stripper := get_node_or_null("FillerStripper") as AirportFillerStripper
	if stripper == null:
		return
	var bounds := AABB(strip_bounds_min, strip_bounds_max - strip_bounds_min)
	stripper.strip_within_bounds(self, bounds)


func _discover_precinct_nodes() -> void:
	_lights_grid_only.clear()
	_lights_essential_backup.clear()
	_door_controllers.clear()
	_mission_anchors.clear()
	_vehicle_anchors.clear()
	_walk_node(self)


func _walk_node(node: Node) -> void:
	if node is Light3D:
		var light := node as Light3D
		if light.is_in_group(&"zesa_essential_backup"):
			_lights_essential_backup.append(light)
		elif light.is_in_group(&"zesa_grid_light") or light.is_in_group(&"harare_streetlights"):
			_lights_grid_only.append(light)
	elif node is AirportDoorController:
		var dc := node as AirportDoorController
		_door_controllers[dc.door_id] = dc
	elif node is Marker3D:
		var mk := node as Marker3D
		if mk.is_in_group(&"loc12_mission_anchor"):
			_mission_anchors[mk.name] = mk
		if mk.is_in_group(&"loc12_vehicle_anchor"):
			var vid: String = str(mk.get_meta("vehicle_id", mk.name))
			_vehicle_anchors[vid] = mk
	for child in node.get_children():
		_walk_node(child)

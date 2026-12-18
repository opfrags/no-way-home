# LOC-06: KwaMereki Open-Air Gochi-Gochi & Highfield Acoustic / Braai Ember Ambience Controller
# Drives charcoal braai drum ember lighting, smoke intensity, evening rush noise floors,
# and M07 Gochi-Gochi Wiretap audio-cover state across ZESA grid power transitions.
extends Node3D
class_name KwamerekiAmbienceController

signal ambience_profile_updated(noise_floor_db: float, wiretap_cover_active: bool)

const DEFAULT_MANIFEST_PATH: String = "res://data/zones/loc06_west_high_density_manifest.json"
const DEFAULT_SUBZONE_ID: String = "kwamereki_braai_yard"

@export var manifest_path: String = DEFAULT_MANIFEST_PATH
@export var ember_light_group: StringName = &"kwamereki_braai_ember_light"
@export var smoke_emitter_group: StringName = &"kwamereki_braai_smoke"
@export var base_noise_floor_db: float = 68.0
@export var evening_rush_bonus_db: float = 8.5
@export var zesa_blackout_delta_db: float = -3.5
@export var wiretap_cover_threshold_db: float = 64.0
@export var ember_flicker_speed_hz: float = 6.5
@export var ember_energy_min: float = 1.6
@export var ember_energy_max: float = 2.9
@export_range(0.0, 24.0, 0.25) var current_hour_24: float = 19.5

var zesa_powered: bool = true
var acoustic_zones: Dictionary = {}
var _ember_lights: Array[OmniLight3D] = []
var _smoke_emitters: Array[GPUParticles3D] = []
var _flicker_time: float = 0.0
var _last_effective_db: float = 0.0
var _last_cover_active: bool = false


func _ready() -> void:
	add_to_group(&"loc06_ambience_controller")
	_load_acoustic_zones()
	refresh_fx_nodes()
	_emit_profile_update()


func _process(delta: float) -> void:
	if _ember_lights.is_empty():
		return
	_flicker_time += delta * ember_flicker_speed_hz
	var energy_mid: float = (ember_energy_min + ember_energy_max) * 0.5
	var energy_amp: float = (ember_energy_max - ember_energy_min) * 0.5
	var blackout_boost: float = 1.15 if not zesa_powered else 1.0

	for idx: int in range(_ember_lights.size()):
		var light_node: OmniLight3D = _ember_lights[idx]
		if not is_instance_valid(light_node):
			continue
		var phase: float = _flicker_time + float(idx) * 1.73
		var wave: float = 0.65 * sin(phase) + 0.35 * cos(phase * 2.17 + 0.4)
		light_node.light_energy = maxf(0.2, (energy_mid + energy_amp * wave) * blackout_boost)


func refresh_fx_nodes() -> void:
	_ember_lights.clear()
	_smoke_emitters.clear()
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var zone_root: Node = get_parent()
	for node: Node in tree.get_nodes_in_group(ember_light_group):
		if node is OmniLight3D and (zone_root == null or zone_root.is_ancestor_of(node)):
			_ember_lights.append(node as OmniLight3D)

	for node: Node in tree.get_nodes_in_group(smoke_emitter_group):
		if node is GPUParticles3D and (zone_root == null or zone_root.is_ancestor_of(node)):
			_smoke_emitters.append(node as GPUParticles3D)

	_apply_smoke_intensity()


func set_zesa_state(powered: bool) -> void:
	zesa_powered = powered
	_apply_smoke_intensity()
	_emit_profile_update()


func set_time_of_day_hour(hour_24: float) -> void:
	current_hour_24 = clampf(hour_24, 0.0, 24.0)
	_apply_smoke_intensity()
	_emit_profile_update()


func is_evening_braai_rush() -> bool:
	return current_hour_24 >= 16.5 and current_hour_24 <= 23.0


func get_effective_noise_floor_db(subzone_id: String = DEFAULT_SUBZONE_ID) -> float:
	var zone_base_db: float = base_noise_floor_db
	var zone_rush_db: float = evening_rush_bonus_db
	var zone_blackout_delta: float = zesa_blackout_delta_db

	if acoustic_zones.has(subzone_id):
		var raw_entry: Variant = acoustic_zones[subzone_id]
		if raw_entry is Dictionary:
			var entry: Dictionary = raw_entry as Dictionary
			zone_base_db = float(entry.get("noise_floor_db", zone_base_db))
			zone_rush_db = float(entry.get("evening_rush_bonus_db", zone_rush_db))
			zone_blackout_delta = float(entry.get("zesa_blackout_delta_db", zone_blackout_delta))

	var effective_db: float = zone_base_db
	if is_evening_braai_rush():
		effective_db += zone_rush_db
	if not zesa_powered:
		effective_db += zone_blackout_delta
	return effective_db


func is_wiretap_audio_cover_active(subzone_id: String = DEFAULT_SUBZONE_ID) -> bool:
	return get_effective_noise_floor_db(subzone_id) >= wiretap_cover_threshold_db


func _apply_smoke_intensity() -> void:
	var active_ratio: float = 1.0 if is_evening_braai_rush() else 0.55
	for emitter: GPUParticles3D in _smoke_emitters:
		if not is_instance_valid(emitter):
			continue
		emitter.emitting = true
		emitter.amount_ratio = active_ratio


func _emit_profile_update() -> void:
	_last_effective_db = get_effective_noise_floor_db(DEFAULT_SUBZONE_ID)
	_last_cover_active = _last_effective_db >= wiretap_cover_threshold_db
	ambience_profile_updated.emit(_last_effective_db, _last_cover_active)


func _load_acoustic_zones() -> void:
	acoustic_zones.clear()
	if manifest_path.is_empty() or not FileAccess.file_exists(manifest_path):
		return
	var raw_text: String = FileAccess.get_file_as_string(manifest_path)
	if raw_text.is_empty():
		return
	var parser: JSON = JSON.new()
	if parser.parse(raw_text) != OK:
		return
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return
	var root_dict: Dictionary = parsed as Dictionary
	var zones_variant: Variant = root_dict.get("acoustic_zones", [])
	if not (zones_variant is Array):
		return
	var zones_array: Array = zones_variant as Array
	for item: Variant in zones_array:
		if item is Dictionary:
			var entry: Dictionary = item as Dictionary
			var subzone_id: String = str(entry.get("id", ""))
			if not subzone_id.is_empty():
				acoustic_zones[subzone_id] = entry

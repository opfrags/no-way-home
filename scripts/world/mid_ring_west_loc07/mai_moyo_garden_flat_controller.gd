# ==============================================================================
# LOC-07: Mai Moyo's Garden Flat Walkable Interior Controller
# Manages solo & 2-player co-op doorway entry/exit occupancy, cozy Harare
# domestic interactive Area3D sockets, instant 0.0 s ZESA hybrid inverter
# backup lighting (`mains` / `inverter` / `candle`), and M02 / M25 story cues.
# ==============================================================================
class_name MaiMoyoGardenFlatController
extends Node3D

signal actor_entered_interior(actor: Node3D, occupant_count: int)
signal actor_exited_interior(actor: Node3D, occupant_count: int)
signal socket_focus_changed(socket_id: String, prompt_text: String, actor: Node3D)
signal tea_table_interaction(actor: Node3D)
signal kitchen_counter_interaction(actor: Node3D)
signal inverter_panel_inspected(soc: float, mode: String, actor: Node3D)
signal family_photos_inspected(actor: Node3D)
signal veranda_overlook_triggered(destination: Transform3D, actor: Node3D)
signal power_mode_changed(is_blackout: bool, fallback_mode: String)

const PLAYER_COLLISION_LAYER: int = 2
const SUPPORTED_MISSIONS: Array[String] = ["M02", "M25"]

@export var interior_bounds_area_path: NodePath = NodePath("InteractionSockets/InteriorOccupancyArea")
@export var lounge_tea_socket_path: NodePath = NodePath("InteractionSockets/LoungeTeaSocket")
@export var kitchen_counter_socket_path: NodePath = NodePath("InteractionSockets/KitchenCounterSocket")
@export var inverter_panel_socket_path: NodePath = NodePath("InteractionSockets/InverterPanelSocket")
@export var family_photos_socket_path: NodePath = NodePath("InteractionSockets/FamilyPhotosSocket")
@export var veranda_overlook_socket_path: NodePath = NodePath("InteractionSockets/VerandaOverlookSocket")
@export var main_lounge_light_path: NodePath = NodePath("Lighting/MainLoungeLight")
@export var main_kitchen_light_path: NodePath = NodePath("Lighting/MainKitchenLight")
@export var porch_light_path: NodePath = NodePath("Lighting/VerandaPorchLight")
@export var inverter_emergency_lamp_path: NodePath = NodePath("Lighting/InverterEmergencyLamp")
@export var candle_backup_light_path: NodePath = NodePath("Lighting/BlackoutCandleLight")
@export var veranda_spawn_path: NodePath = NodePath("Anchors/VerandaApproachAnchor")
@export var doorway_threshold_path: NodePath = NodePath("Anchors/DoorwayThresholdAnchor")

var active_socket_id: String = ""
var is_zesa_blackout: bool = false
var use_inverter_fallback: bool = true
var inverter_soc: float = 0.98

var _main_lounge_light: OmniLight3D = null
var _main_kitchen_light: OmniLight3D = null
var _porch_light: OmniLight3D = null
var _inverter_lamp: OmniLight3D = null
var _candle_light: OmniLight3D = null
var _veranda_spawn: Marker3D = null
var _doorway_marker: Marker3D = null
var _active_actor: Node3D = null
var _socket_prompts: Dictionary = {}
var _occupants: Array[Node3D] = []


func _ready() -> void:
	add_to_group(&"mai_moyo_interior")
	add_to_group(&"zesa_listener")
	_main_lounge_light = get_node_or_null(main_lounge_light_path) as OmniLight3D
	_main_kitchen_light = get_node_or_null(main_kitchen_light_path) as OmniLight3D
	_porch_light = get_node_or_null(porch_light_path) as OmniLight3D
	_inverter_lamp = get_node_or_null(inverter_emergency_lamp_path) as OmniLight3D
	_candle_light = get_node_or_null(candle_backup_light_path) as OmniLight3D
	_veranda_spawn = get_node_or_null(veranda_spawn_path) as Marker3D
	_doorway_marker = get_node_or_null(doorway_threshold_path) as Marker3D

	var occ_area: Area3D = get_node_or_null(interior_bounds_area_path) as Area3D
	if occ_area != null:
		occ_area.body_entered.connect(_on_interior_body_entered)
		occ_area.body_exited.connect(_on_interior_body_exited)

	_register_socket("lounge_tea", lounge_tea_socket_path, "Sit with Mai Moyo for Rooibos Tea")
	_register_socket("kitchen_counter", kitchen_counter_socket_path, "Check Mai Moyo's Kitchen Counter")
	_register_socket("inverter_panel", inverter_panel_socket_path, "Inspect 5kVA Solar Inverter")
	_register_socket("family_photos", family_photos_socket_path, "Look at Framed Avondale Photos")
	_register_socket("veranda_overlook", veranda_overlook_socket_path, "Watch Street from Veranda")
	_apply_lighting_state()


func _register_socket(socket_id: String, path: NodePath, prompt: String) -> void:
	var area: Area3D = get_node_or_null(path) as Area3D
	if area == null:
		return
	_socket_prompts[socket_id] = prompt
	area.body_entered.connect(_on_socket_body_entered.bind(socket_id))
	area.body_exited.connect(_on_socket_body_exited.bind(socket_id))


func _is_player_body(body: Node3D) -> bool:
	var phys: CollisionObject3D = body as CollisionObject3D
	if phys != null and phys.get_collision_layer_value(PLAYER_COLLISION_LAYER):
		return true
	return body.is_in_group("player") or body.is_in_group("coop_player")


func _on_interior_body_entered(body: Node3D) -> void:
	if not _is_player_body(body):
		return
	if not _occupants.has(body):
		_occupants.append(body)
		actor_entered_interior.emit(body, _occupants.size())


func _on_interior_body_exited(body: Node3D) -> void:
	if not _is_player_body(body):
		return
	if _occupants.has(body):
		_occupants.erase(body)
		actor_exited_interior.emit(body, _occupants.size())


func _on_socket_body_entered(body: Node3D, socket_id: String) -> void:
	if not _is_player_body(body):
		return
	active_socket_id = socket_id
	_active_actor = body
	var prompt: String = String(_socket_prompts.get(socket_id, ""))
	socket_focus_changed.emit(socket_id, prompt, body)


func _on_socket_body_exited(body: Node3D, socket_id: String) -> void:
	if not _is_player_body(body) or active_socket_id != socket_id:
		return
	active_socket_id = ""
	_active_actor = null
	socket_focus_changed.emit("", "", body)


func get_occupants() -> Array[Node3D]:
	var clean: Array[Node3D] = []
	for actor: Node3D in _occupants:
		if is_instance_valid(actor):
			clean.append(actor)
	_occupants = clean
	return _occupants.duplicate()


func is_actor_inside(actor: Node3D) -> bool:
	return _occupants.has(actor)


func get_doorway_world_position() -> Vector3:
	if _doorway_marker != null:
		return _doorway_marker.global_position
	return global_position + Vector3(0.0, 0.08, 3.4)


func trigger_active_interaction(actor: Node3D = null) -> bool:
	if active_socket_id.is_empty():
		return false
	var target: Node3D = actor if actor != null else _active_actor
	return interact_with_socket(active_socket_id, target)


func interact_with_socket(socket_id: String, actor: Node3D) -> bool:
	match socket_id:
		"lounge_tea":
			tea_table_interaction.emit(actor)
			return true
		"kitchen_counter":
			kitchen_counter_interaction.emit(actor)
			return true
		"inverter_panel":
			inverter_panel_inspected.emit(inverter_soc, get_power_mode(), actor)
			return true
		"family_photos":
			family_photos_inspected.emit(actor)
			return true
		"veranda_overlook":
			var dest: Transform3D = _veranda_spawn.global_transform if _veranda_spawn != null else global_transform
			veranda_overlook_triggered.emit(dest, actor)
			return true
		_:
			return false


func set_zesa_blackout(blackout_active: bool) -> void:
	is_zesa_blackout = blackout_active
	_apply_lighting_state()


func on_zesa_blackout(blackout_active: bool) -> void:
	set_zesa_blackout(blackout_active)


func toggle_blackout_fallback() -> String:
	use_inverter_fallback = not use_inverter_fallback
	_apply_lighting_state()
	return get_power_mode()


func get_power_mode() -> String:
	if not is_zesa_blackout:
		return "mains"
	return "inverter" if (use_inverter_fallback and inverter_soc > 0.0) else "candle"


func _apply_lighting_state() -> void:
	var mains_on: bool = not is_zesa_blackout
	var inv_on: bool = is_zesa_blackout and use_inverter_fallback and inverter_soc > 0.0
	var candle_on: bool = is_zesa_blackout and (not inv_on)

	if _main_lounge_light != null:
		_main_lounge_light.visible = mains_on
	if _main_kitchen_light != null:
		_main_kitchen_light.visible = mains_on
	if _porch_light != null:
		_porch_light.visible = mains_on
	if _inverter_lamp != null:
		_inverter_lamp.visible = inv_on
	if _candle_light != null:
		_candle_light.visible = candle_on

	power_mode_changed.emit(is_zesa_blackout, get_power_mode())

# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Agent:   LOC02-A06 | Task: LOC-02 (King's Cutz Barbershop Controller)
# Date:    2026-12-18
# Parent:  ZoneRoot_Avenues
# ==============================================================================
class_name KingsCutzController
extends Node3D

signal haircut_menu_requested(actor: Node3D, style_id: String)
signal street_intel_received(mission_id: String, rumor_text: String)
signal backroom_mission_triggered(mission_id: String, actor: Node3D)
signal shopfront_transition_requested(actor: Node3D, entering: bool)
signal zesa_power_state_changed(is_blackout: bool)

const PLAYER_COLLISION_LAYER_MASK: int = 2
const VALID_MISSIONS: Array[String] = ["M01", "M02", "M14"]
const HAIRCUT_PRESETS: Array[String] = ["chiskop", "high_fade", "brush_cut", "dread_twist"]
const AVENUES_RUMORS: Array[String] = [
	"M01|Avenues kombi crews spotted unmarked Hiluxes parked near Fife Ave after curfew.",
	"M02|Word from the 7th Street rank: a courier dropped a locked ledger behind Josiah Tongogara.",
	"M14|ZESA load-shedding hits Block B at 20:00—perfect cover to slip past the back-alley cameras."
]

@export var barber_chair_socket_path: NodePath = NodePath("Sockets/BarberChairSocket")
@export var radio_socket_path: NodePath = NodePath("Sockets/StreetIntelRadioSocket")
@export var backroom_socket_path: NodePath = NodePath("Sockets/BackroomMeetSocket")
@export var entry_socket_path: NodePath = NodePath("Sockets/ShopfrontEntrySocket")
@export var main_lights_path: NodePath = NodePath("Lighting/MainLights")
@export var emergency_leds_path: NodePath = NodePath("Lighting/EmergencyLEDs")
@export var active_mission_id: String = "M01"
@export var zesa_blackout_active: bool = false

var _barber_socket: Area3D = null
var _radio_socket: Area3D = null
var _backroom_socket: Area3D = null
var _entry_socket: Area3D = null
var _main_lights: Node3D = null
var _emergency_leds: Node3D = null
var _active_socket_name: String = ""
var _rumor_index: int = 0
var _haircut_index: int = 0


func _ready() -> void:
	_barber_socket = get_node_or_null(barber_chair_socket_path) as Area3D
	_radio_socket = get_node_or_null(radio_socket_path) as Area3D
	_backroom_socket = get_node_or_null(backroom_socket_path) as Area3D
	_entry_socket = get_node_or_null(entry_socket_path) as Area3D
	_main_lights = get_node_or_null(main_lights_path) as Node3D
	_emergency_leds = get_node_or_null(emergency_leds_path) as Node3D

	_bind_socket(_barber_socket, "barber")
	_bind_socket(_radio_socket, "radio")
	_bind_socket(_backroom_socket, "backroom")
	_bind_socket(_entry_socket, "entry")
	set_zesa_blackout(zesa_blackout_active)


func _bind_socket(socket: Area3D, key: String) -> void:
	if socket == null:
		return
	socket.body_entered.connect(_on_socket_body_entered.bind(key))
	socket.body_exited.connect(_on_socket_body_exited.bind(key))


func _is_player_body(body: Node3D) -> bool:
	if body.is_in_group(&"player"):
		return true
	var physics_body: CollisionObject3D = body as CollisionObject3D
	if physics_body != null:
		return (physics_body.collision_layer & PLAYER_COLLISION_LAYER_MASK) != 0
	return false


func _on_socket_body_entered(body: Node3D, key: String) -> void:
	if not _is_player_body(body):
		return
	_active_socket_name = key
	if key == "entry":
		shopfront_transition_requested.emit(body, true)


func _on_socket_body_exited(body: Node3D, key: String) -> void:
	if not _is_player_body(body):
		return
	if _active_socket_name == key:
		_active_socket_name = ""
	if key == "entry":
		shopfront_transition_requested.emit(body, false)


func interact_active_socket(actor: Node3D) -> bool:
	if actor == null or _active_socket_name.is_empty():
		return false
	match _active_socket_name:
		"barber":
			return trigger_haircut_appearance(actor)
		"radio":
			return broadcast_next_rumor()
		"backroom":
			return trigger_backroom_mission(actor)
		"entry":
			shopfront_transition_requested.emit(actor, false)
			return true
		_:
			return false


func trigger_haircut_appearance(actor: Node3D) -> bool:
	if actor == null or HAIRCUT_PRESETS.is_empty():
		return false
	var preset: String = HAIRCUT_PRESETS[_haircut_index]
	_haircut_index = (_haircut_index + 1) % HAIRCUT_PRESETS.size()
	haircut_menu_requested.emit(actor, preset)
	return true


func broadcast_next_rumor() -> bool:
	if AVENUES_RUMORS.is_empty():
		return false
	var raw_entry: String = AVENUES_RUMORS[_rumor_index]
	_rumor_index = (_rumor_index + 1) % AVENUES_RUMORS.size()
	var parts: PackedStringArray = raw_entry.split("|", false, 1)
	if parts.size() < 2:
		return false
	street_intel_received.emit(parts[0], parts[1])
	return true


func set_active_mission(mission_id: String) -> bool:
	if not VALID_MISSIONS.has(mission_id):
		return false
	active_mission_id = mission_id
	return true


func trigger_backroom_mission(actor: Node3D) -> bool:
	if actor == null or not VALID_MISSIONS.has(active_mission_id):
		return false
	backroom_mission_triggered.emit(active_mission_id, actor)
	return true


func set_zesa_blackout(is_blackout: bool) -> void:
	zesa_blackout_active = is_blackout
	if _main_lights != null:
		_main_lights.visible = not is_blackout
	if _emergency_leds != null:
		_emergency_leds.visible = is_blackout
	zesa_power_state_changed.emit(is_blackout)


func toggle_zesa_blackout() -> void:
	set_zesa_blackout(not zesa_blackout_active)

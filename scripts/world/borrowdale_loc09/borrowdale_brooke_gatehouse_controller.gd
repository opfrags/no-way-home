# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Task:    LOC-09 | Borrowdale Brooke Gatehouse Security & Boom-Arm Controller
# Missions: M23 (Credential Scan), M32 (Boom Breach / ZESA 12s ATS Window)
# Features:
#   - Security clearance levels (DENIED / VISITOR_ESCORT / RESIDENT_BIOMETRIC / BOARD_VIP)
#   - Smoothly animates GLB BoomArm_Inbound & BoomArm_Outbound pivots (0 deg -> 78 deg)
#   - Integrates with ZESA blackout blind spot (CCTV offline & manual/fail-open bypass)
#   - Exposes empty vehicle anchor markers for VEH-06 & VEH-07 (ZERO static cars)
# ==============================================================================
class_name BorrowdaleBrookeGatehouseController
extends Node3D

enum ClearanceLevel {
	DENIED,
	VISITOR_ESCORT,
	RESIDENT_BIOMETRIC,
	BOARD_VIP,
}

signal boom_state_changed(lane_id: String, is_open: bool, reason: String)
signal clearance_checked(actor_id: String, granted: bool, level: int)
signal cctv_security_state_changed(online: bool, blind_spot_active: bool)

const BOOM_CLOSED_DEG: float = 0.0
const BOOM_OPEN_DEG: float = 78.0

@export var gatehouse_geometry_path: NodePath = NodePath("GatehouseGeometry")
@export var inbound_boom_collider_path: NodePath = NodePath("SecurityCollision/InboundBoomCollider")
@export var outbound_boom_collider_path: NodePath = NodePath("SecurityCollision/OutboundBoomCollider")
@export var biometric_kiosk_area_path: NodePath = NodePath("InteractionSockets/BiometricKioskSocket")
@export var security_beacon_light_path: NodePath = NodePath("Lighting/GateSecurityBeacon")
@export var canopy_light_path: NodePath = NodePath("Lighting/GateCanopyLight")
@export var veh06_anchor_path: NodePath = NodePath("VehicleAnchors/VEH06_GateInboundAnchor")
@export var veh07_anchor_path: NodePath = NodePath("VehicleAnchors/VEH07_GateOutboundAnchor")
@export var boom_rotate_speed_deg: float = 120.0

var inbound_open: bool = false
var outbound_open: bool = false
var cctv_online: bool = true
var zesa_blind_spot_active: bool = false
var lockdown_active: bool = false

var _inbound_arm: Node3D = null
var _outbound_arm: Node3D = null
var _inbound_col: CollisionShape3D = null
var _outbound_col: CollisionShape3D = null
var _beacon_light: OmniLight3D = null
var _canopy_light: OmniLight3D = null
var _inbound_angle_deg: float = 0.0
var _outbound_angle_deg: float = 0.0
var _authorized_badges: Dictionary = {
	"board_vip_keycard": ClearanceLevel.BOARD_VIP,
	"brooke_resident_fob": ClearanceLevel.RESIDENT_BIOMETRIC,
	"cloned_aria_badge": ClearanceLevel.RESIDENT_BIOMETRIC,
	"visitor_pass": ClearanceLevel.VISITOR_ESCORT,
}


func _ready() -> void:
	add_to_group(&"loc09_mounted")
	add_to_group(&"pbr_landmark")
	add_to_group(&"zesa_listener")
	add_to_group(&"borrowdale_gatehouse")
	_resolve_nodes()
	_apply_boom_transforms()
	_apply_security_lighting()


func _process(delta: float) -> void:
	var target_in: float = BOOM_OPEN_DEG if inbound_open else BOOM_CLOSED_DEG
	var target_out: float = BOOM_OPEN_DEG if outbound_open else BOOM_CLOSED_DEG
	var step: float = boom_rotate_speed_deg * delta
	var changed: bool = false
	if not is_equal_approx(_inbound_angle_deg, target_in):
		_inbound_angle_deg = move_toward(_inbound_angle_deg, target_in, step)
		changed = true
	if not is_equal_approx(_outbound_angle_deg, target_out):
		_outbound_angle_deg = move_toward(_outbound_angle_deg, target_out, step)
		changed = true
	if changed:
		_apply_boom_transforms()


func request_clearance(actor_id: String, credential_token: String) -> bool:
	if lockdown_active and not zesa_blind_spot_active:
		clearance_checked.emit(actor_id, false, ClearanceLevel.DENIED)
		return false
	var level: int = int(_authorized_badges.get(credential_token, ClearanceLevel.DENIED))
	var granted: bool = level >= ClearanceLevel.VISITOR_ESCORT
	clearance_checked.emit(actor_id, granted, level)
	if granted:
		set_inbound_boom_open(true, "clearance_%s" % credential_token)
	return granted


func trigger_zesa_bypass(actor_id: String) -> bool:
	if not zesa_blind_spot_active:
		return false
	set_inbound_boom_open(true, "zesa_blindspot_bypass_%s" % actor_id)
	set_outbound_boom_open(true, "zesa_blindspot_bypass_%s" % actor_id)
	return true


func set_inbound_boom_open(open: bool, reason: String = "manual") -> void:
	if inbound_open == open:
		return
	inbound_open = open
	if _inbound_col != null:
		_inbound_col.disabled = open
	boom_state_changed.emit("inbound", open, reason)
	_apply_security_lighting()


func set_outbound_boom_open(open: bool, reason: String = "manual") -> void:
	if outbound_open == open:
		return
	outbound_open = open
	if _outbound_col != null:
		_outbound_col.disabled = open
	boom_state_changed.emit("outbound", open, reason)
	_apply_security_lighting()


func snap_booms_to_target() -> void:
	_inbound_angle_deg = BOOM_OPEN_DEG if inbound_open else BOOM_CLOSED_DEG
	_outbound_angle_deg = BOOM_OPEN_DEG if outbound_open else BOOM_CLOSED_DEG
	_apply_boom_transforms()


func set_zesa_blind_spot(active: bool) -> void:
	zesa_blind_spot_active = active
	cctv_online = not active
	cctv_security_state_changed.emit(cctv_online, zesa_blind_spot_active)
	_apply_security_lighting()


func on_zesa_blackout(is_blackout: bool) -> void:
	set_zesa_blind_spot(is_blackout)


func get_vehicle_anchor(vehicle_id: String) -> Marker3D:
	if vehicle_id == "VEH-06":
		return get_node_or_null(veh06_anchor_path) as Marker3D
	if vehicle_id == "VEH-07":
		return get_node_or_null(veh07_anchor_path) as Marker3D
	return null


func get_inbound_boom_angle_deg() -> float:
	return _inbound_angle_deg


func _resolve_nodes() -> void:
	_inbound_col = get_node_or_null(inbound_boom_collider_path) as CollisionShape3D
	_outbound_col = get_node_or_null(outbound_boom_collider_path) as CollisionShape3D
	_beacon_light = get_node_or_null(security_beacon_light_path) as OmniLight3D
	_canopy_light = get_node_or_null(canopy_light_path) as OmniLight3D

	var geom: Node = get_node_or_null(gatehouse_geometry_path)
	if geom != null:
		if geom.has_method("mount_glb"):
			geom.call("mount_glb")
		_inbound_arm = _find_node_recursive(geom, "BoomArm_Inbound") as Node3D
		_outbound_arm = _find_node_recursive(geom, "BoomArm_Outbound") as Node3D


func _find_node_recursive(root_node: Node, target_name: String) -> Node:
	if String(root_node.name) == target_name:
		return root_node
	for child: Node in root_node.get_children():
		var found: Node = _find_node_recursive(child, target_name)
		if found != null:
			return found
	return null


func _apply_boom_transforms() -> void:
	if _inbound_arm != null:
		_inbound_arm.rotation_degrees.z = _inbound_angle_deg
	if _outbound_arm != null:
		_outbound_arm.rotation_degrees.z = -_outbound_angle_deg


func _apply_security_lighting() -> void:
	if _canopy_light != null:
		_canopy_light.visible = not zesa_blind_spot_active
	if _beacon_light != null:
		_beacon_light.visible = not zesa_blind_spot_active
		_beacon_light.light_color = Color(0.22, 0.95, 0.45, 1.0) if inbound_open else Color(0.95, 0.25, 0.18, 1.0)

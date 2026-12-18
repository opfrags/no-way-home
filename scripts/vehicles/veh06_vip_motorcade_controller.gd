# VEH-06: VIP & Government Motorcade Pack Controller
# Extends HarareVehicle (SYS-01) with:
#   - 4-variant selector across the single packed PBR GLB:
#       * viper_lc300       -> Viper Matte-Black Toyota Land Cruiser 300 (M01)
#       * escort_fortuner   -> Toyota Fortuner Escort SUV
#       * maybach_papa_gold -> Mercedes-Maybach S-Class "Papa Gold" two-tone
#       * govt_exec_sedan   -> Government Motorcade Executive Sedan
#   - Mission M01 shortable rear-door child-lock relay on Viper LC300
#   - Discreet roof/grille blue-red motorcade strobe controller
#   - Escort formation state machine (parked / single_vip / tight_convoy / high_speed_escort)
extends HarareVehicle
class_name Veh06VipMotorcadeController

enum EscortFormation {
	PARKED = 0,
	SINGLE_VIP = 1,
	TIGHT_CONVOY = 2,
	HIGH_SPEED_ESCORT = 3,
}

signal variant_changed(variant_id: String, display_name: String)
signal child_lock_relay_shorted(actor_id: String, method: String)
signal child_lock_relay_reset()
signal rear_doors_state_changed(unlocked: bool)
signal motorcade_strobes_changed(active: bool)
signal escort_formation_changed(formation_id: String, target_speed_kmh: float, spacing_m: float)

const DEFAULT_DATA_PATH: String = "res://data/vehicles/veh06_vip_motorcade.json"
const VARIANT_ROOT_NODES: Dictionary = {
	"viper_lc300": "Viper_LandCruiser300",
	"escort_fortuner": "Escort_Fortuner",
	"maybach_papa_gold": "PapaGold_Maybach",
	"govt_exec_sedan": "Govt_Motorcade_Sedan",
}
const FORMATION_TO_ENUM: Dictionary = {
	"parked": EscortFormation.PARKED,
	"single_vip": EscortFormation.SINGLE_VIP,
	"tight_convoy": EscortFormation.TIGHT_CONVOY,
	"high_speed_escort": EscortFormation.HIGH_SPEED_ESCORT,
}

@export var vehicle_id: String = "veh06_vip_motorcade"
@export var data_path: String = DEFAULT_DATA_PATH
@export_enum("viper_lc300", "escort_fortuner", "maybach_papa_gold", "govt_exec_sedan")
var active_variant: String = "viper_lc300"

@export var visual_mesh_path: NodePath = NodePath("VisualMesh")
@export var child_lock_relay_anchor_path: NodePath = NodePath("ChildLockRelayAnchor")
@export var child_lock_relay_area_path: NodePath = NodePath("ChildLockRelayInteractArea")
@export var blue_strobe_paths: Array[NodePath] = [
	NodePath("GrilleStrobeBlue"),
	NodePath("RoofStrobeBlue"),
]
@export var red_strobe_paths: Array[NodePath] = [
	NodePath("GrilleStrobeRed"),
	NodePath("RoofStrobeRed"),
]
@export var strobe_flash_hz: float = 4.5

var vehicle_data: Dictionary = {}

# M01 Viper LC300 rear-door child-lock relay state
var child_lock_engaged: bool = true
var is_child_lock_relay_shorted: bool = false
var rear_doors_unlocked: bool = false
var relay_short_actor: String = ""
var relay_short_method: String = ""

# Motorcade strobes & escort formation state
var strobes_active: bool = false
var strobe_capable: bool = false
var _strobe_accum_s: float = 0.0
var _strobe_blue_phase: bool = true

var escort_formation_id: String = "parked"
var escort_formation_enum: int = EscortFormation.PARKED
var formation_spacing_m: float = 0.0
var formation_target_speed_kmh: float = 0.0


func _ready() -> void:
	add_to_group(&"veh06_vip_motorcade")
	add_to_group(&"vip_motorcade_vehicles")
	load_vehicle_data()
	select_variant(active_variant)
	set_escort_formation(escort_formation_id)
	_apply_strobe_lights(false, false)


func _process(delta: float) -> void:
	if not strobes_active:
		return
	var half_period: float = 0.5 / maxf(strobe_flash_hz, 0.5)
	_strobe_accum_s += delta
	if _strobe_accum_s >= half_period:
		_strobe_accum_s = fmod(_strobe_accum_s, half_period)
		_strobe_blue_phase = not _strobe_blue_phase
		_apply_strobe_lights(_strobe_blue_phase, not _strobe_blue_phase)


func load_vehicle_data() -> Dictionary:
	vehicle_data = {}
	if data_path.is_empty() or not FileAccess.file_exists(data_path):
		return vehicle_data
	var raw: String = FileAccess.get_file_as_string(data_path)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		vehicle_data = parsed as Dictionary
	return vehicle_data


func get_available_variants() -> Array[String]:
	var out: Array[String] = []
	for key in VARIANT_ROOT_NODES.keys():
		out.append(String(key))
	return out


func select_variant(variant_id: String) -> bool:
	if not VARIANT_ROOT_NODES.has(variant_id):
		return false
	active_variant = variant_id

	var variants_dict: Dictionary = vehicle_data.get("variants", {})
	var vcfg: Dictionary = variants_dict.get(variant_id, {})

	if not vcfg.is_empty():
		vehicle_display_name = String(vcfg.get("display_name", variant_id))
		var phys: Dictionary = vcfg.get("physics", {})
		if phys.has("mass_kg"):
			mass = float(phys["mass_kg"])
		if phys.has("engine_force_max"):
			max_engine_force = float(phys["engine_force_max"])
		if phys.has("brake_force_max"):
			max_brake_force = float(phys["brake_force_max"])
		if phys.has("max_speed_kmh"):
			top_speed_kmh = float(phys["max_speed_kmh"])
		if phys.has("steer_angle_deg"):
			max_steer_angle = deg_to_rad(float(phys["steer_angle_deg"]))
		strobe_capable = bool(vcfg.get("strobe_capable", false))
		set_meta(&"zim_plate_number", String(vcfg.get("license_plate", "")))
		set_meta(&"vehicle_role", String(vcfg.get("role", "")))
	else:
		vehicle_display_name = variant_id
		strobe_capable = (variant_id == "govt_exec_sedan" or variant_id == "escort_fortuner")

	if not strobe_capable and strobes_active:
		set_motorcade_strobes(false)

	_sync_visual_variant_nodes(variant_id)
	_sync_child_lock_interactable(variant_id == "viper_lc300")
	variant_changed.emit(active_variant, vehicle_display_name)
	return true


func _sync_visual_variant_nodes(variant_id: String) -> void:
	var visual_root := get_node_or_null(visual_mesh_path)
	if visual_root == null:
		return
	var target_node_name: String = String(VARIANT_ROOT_NODES.get(variant_id, ""))
	for key in VARIANT_ROOT_NODES.keys():
		var node_name: String = String(VARIANT_ROOT_NODES[key])
		var child := visual_root.find_child(node_name, true, false)
		if child is Node3D:
			var n3d := child as Node3D
			var is_active: bool = (node_name == target_node_name)
			n3d.visible = is_active
			if is_active:
				# Re-center the selected vehicle from its pack lineup offset to local X=0
				n3d.position.x = 0.0


func _sync_child_lock_interactable(enabled: bool) -> void:
	var anchor := get_node_or_null(child_lock_relay_anchor_path)
	if anchor is Node3D:
		(anchor as Node3D).visible = enabled
	var area := get_node_or_null(child_lock_relay_area_path)
	if area is Area3D:
		var a3d := area as Area3D
		a3d.monitoring = enabled
		a3d.monitorable = enabled


func has_m01_child_lock_relay() -> bool:
	return active_variant == "viper_lc300"


func short_child_lock_relay(actor_id: String = "player", method: String = "copper_bridge") -> bool:
	if not has_m01_child_lock_relay():
		return false
	if is_child_lock_relay_shorted:
		return false
	is_child_lock_relay_shorted = true
	child_lock_engaged = false
	rear_doors_unlocked = true
	relay_short_actor = actor_id
	relay_short_method = method
	child_lock_relay_shorted.emit(actor_id, method)
	rear_doors_state_changed.emit(true)
	return true


func reset_child_lock_relay() -> void:
	is_child_lock_relay_shorted = false
	child_lock_engaged = true
	rear_doors_unlocked = false
	relay_short_actor = ""
	relay_short_method = ""
	child_lock_relay_reset.emit()
	rear_doors_state_changed.emit(false)


func can_open_rear_doors_from_inside() -> bool:
	if not has_m01_child_lock_relay():
		return true
	return rear_doors_unlocked and not child_lock_engaged


func set_motorcade_strobes(active: bool) -> bool:
	if active and not strobe_capable:
		return false
	if strobes_active == active:
		return true
	strobes_active = active
	_strobe_accum_s = 0.0
	_strobe_blue_phase = true
	if strobes_active:
		_apply_strobe_lights(true, false)
	else:
		_apply_strobe_lights(false, false)
	motorcade_strobes_changed.emit(strobes_active)
	return true


func toggle_motorcade_strobes() -> bool:
	return set_motorcade_strobes(not strobes_active)


func _apply_strobe_lights(blue_on: bool, red_on: bool) -> void:
	for path in blue_strobe_paths:
		var node := get_node_or_null(path)
		if node is Light3D:
			(node as Light3D).visible = blue_on
	for path in red_strobe_paths:
		var node := get_node_or_null(path)
		if node is Light3D:
			(node as Light3D).visible = red_on


func set_escort_formation(formation_id: String) -> bool:
	if not FORMATION_TO_ENUM.has(formation_id):
		return false
	escort_formation_id = formation_id
	escort_formation_enum = int(FORMATION_TO_ENUM[formation_id])

	var formations: Dictionary = vehicle_data.get("escort_formations", {})
	var fcfg: Dictionary = formations.get(formation_id, {})
	formation_spacing_m = float(fcfg.get("spacing_m", 0.0))
	formation_target_speed_kmh = float(fcfg.get("target_speed_kmh", 0.0))
	var recommend_strobes: bool = bool(fcfg.get("strobes_recommended", false))

	if strobe_capable:
		set_motorcade_strobes(recommend_strobes)
	elif strobes_active:
		set_motorcade_strobes(false)

	escort_formation_changed.emit(escort_formation_id, formation_target_speed_kmh, formation_spacing_m)
	return true


func get_motorcade_state() -> Dictionary:
	return {
		"vehicle_id": vehicle_id,
		"active_variant": active_variant,
		"display_name": vehicle_display_name,
		"has_m01_child_lock_relay": has_m01_child_lock_relay(),
		"child_lock_engaged": child_lock_engaged,
		"is_child_lock_relay_shorted": is_child_lock_relay_shorted,
		"rear_doors_unlocked": rear_doors_unlocked,
		"strobe_capable": strobe_capable,
		"strobes_active": strobes_active,
		"escort_formation": escort_formation_id,
		"formation_spacing_m": formation_spacing_m,
		"formation_target_speed_kmh": formation_target_speed_kmh,
	}

extends Node
class_name HarareGarageManager
## =============================================================================
## No Way Home — HarareGarageManager (SYS-18)
## Garage, Respray & Plate Forgery system for Harare, Zimbabwe.
## Lets players repair HarareVehicle chassis/health, respray body paint,
## forge Zimbabwean license plates to clear ZRP heat (ZRPHeatManager.set_heat_level(0)),
## and upgrade engine & brake tuning for USD.
## =============================================================================

signal vehicle_repaired(vehicle: HarareVehicle, cost_usd: float)
signal vehicle_resprayed(vehicle: HarareVehicle, new_color: Color, cost_usd: float)
signal plate_forged(vehicle: HarareVehicle, new_plate: String, heat_cleared: bool, cost_usd: float)
signal tuning_upgraded(vehicle: HarareVehicle, upgrade_type: String, new_tier: int, cost_usd: float)
signal transaction_failed(service: String, reason: String, required_usd: float)

const MAX_UPGRADE_TIER: int = 3
const PLATE_LETTERS: String = "ABCDEFGHJKLMNPRSTUVWXYZ"

const PRESET_PAINT_COLORS: Dictionary = {
	"kombi_white": Color(0.94, 0.94, 0.92, 1.0),
	"mbare_gold": Color(0.85, 0.65, 0.13, 1.0),
	"avondale_burgundy": Color(0.45, 0.08, 0.14, 1.0),
	"kopje_matte_black": Color(0.11, 0.11, 0.12, 1.0),
	"chitungwiza_teal": Color(0.08, 0.44, 0.46, 1.0),
	"sunset_ochre": Color(0.80, 0.36, 0.12, 1.0),
	"highfield_silver": Color(0.68, 0.71, 0.74, 1.0),
}

const SKIP_RESPRAY_TOKENS: PackedStringArray = PackedStringArray([
	"wheel", "tire", "tyre", "glass", "window", "windshield",
	"light", "lamp", "plate", "interior", "seat", "chrome",
])

@export var zrp_heat_manager: ZRPHeatManager = null
@export var economy_manager: Node = null
@export var fallback_usd_balance: float = 1000.0

@export_group("Service Pricing (USD)")
@export var repair_cost_usd: float = 60.0
@export var respray_cost_usd: float = 120.0
@export var plate_forgery_cost_usd: float = 250.0
@export var engine_upgrade_base_cost_usd: float = 300.0
@export var brake_upgrade_base_cost_usd: float = 200.0
@export var upgrade_tier_cost_multiplier: float = 1.65

@export_group("Tuning Multipliers Per Tier")
@export var engine_force_bonus_per_tier: float = 0.18
@export var top_speed_bonus_per_tier: float = 0.10
@export var brake_force_bonus_per_tier: float = 0.22

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if zrp_heat_manager == null:
		zrp_heat_manager = _find_zrp_heat_manager()


## Repairs vehicle health/armor (if a HealthComponent is attached) and clears damage state.
func repair_vehicle(vehicle: HarareVehicle) -> bool:
	if not is_instance_valid(vehicle):
		transaction_failed.emit("repair", "No valid vehicle in garage bay.", repair_cost_usd)
		return false

	if not _charge_usd(repair_cost_usd, "repair"):
		return false

	var health_comp := _find_health_component(vehicle)
	if health_comp != null:
		health_comp.is_downed = false
		health_comp.health = health_comp.max_health
		health_comp.armor = health_comp.max_armor
		health_comp.health_changed.emit(health_comp.health, health_comp.max_health)

	vehicle.set_meta("damage_ratio", 0.0)
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	vehicle_repaired.emit(vehicle, repair_cost_usd)
	return true


## Resprays body panel meshes on the HarareVehicle using a Color value.
func respray_vehicle(vehicle: HarareVehicle, paint_color: Color) -> bool:
	if not is_instance_valid(vehicle):
		transaction_failed.emit("respray", "No valid vehicle in garage bay.", respray_cost_usd)
		return false

	if not _charge_usd(respray_cost_usd, "respray"):
		return false

	_apply_paint_to_vehicle(vehicle, paint_color)
	vehicle.set_meta("paint_color", paint_color)
	vehicle_resprayed.emit(vehicle, paint_color, respray_cost_usd)
	return true


## Convenience wrapper to respray by preset name from PRESET_PAINT_COLORS.
func respray_vehicle_preset(vehicle: HarareVehicle, preset_name: String) -> bool:
	var key := preset_name.to_lower()
	if not PRESET_PAINT_COLORS.has(key):
		transaction_failed.emit("respray", "Unknown paint preset: %s" % preset_name, respray_cost_usd)
		return false
	return respray_vehicle(vehicle, PRESET_PAINT_COLORS[key])


## Swaps the vehicle's license plate to a forged Zimbabwean plate (AAA 1234)
## and clears active ZRP heat via ZRPHeatManager.set_heat_level(0).
func forge_license_plate(vehicle: HarareVehicle, custom_plate: String = "") -> String:
	if not is_instance_valid(vehicle):
		transaction_failed.emit("plate_forgery", "No valid vehicle in garage bay.", plate_forgery_cost_usd)
		return ""

	if not _charge_usd(plate_forgery_cost_usd, "plate_forgery"):
		return ""

	var previous_plate := str(vehicle.get_meta("license_plate", ""))
	var new_plate := custom_plate.strip_edges().to_upper()
	if new_plate.is_empty():
		new_plate = generate_zimbabwe_plate(previous_plate)

	vehicle.set_meta("license_plate", new_plate)
	vehicle.set_meta("is_plate_forged", true)
	_update_plate_labels(vehicle, new_plate)

	var heat_cleared := _clear_zrp_heat()
	plate_forged.emit(vehicle, new_plate, heat_cleared, plate_forgery_cost_usd)
	return new_plate


## Upgrades engine force and top speed for the given HarareVehicle.
func upgrade_engine(vehicle: HarareVehicle) -> bool:
	if not is_instance_valid(vehicle):
		transaction_failed.emit("engine_upgrade", "No valid vehicle in garage bay.", engine_upgrade_base_cost_usd)
		return false

	_ensure_base_stats_cached(vehicle)
	var current_tier := get_engine_tier(vehicle)
	if current_tier >= MAX_UPGRADE_TIER:
		transaction_failed.emit("engine_upgrade", "Engine already at maximum tier (%d)." % MAX_UPGRADE_TIER, 0.0)
		return false

	var cost := get_engine_upgrade_cost(vehicle)
	if not _charge_usd(cost, "engine_upgrade"):
		return false

	var next_tier := current_tier + 1
	vehicle.set_meta("engine_tier", next_tier)

	var base_engine := float(vehicle.get_meta("base_engine_force", vehicle.max_engine_force))
	var base_top_speed := float(vehicle.get_meta("base_top_speed_kmh", vehicle.top_speed_kmh))
	vehicle.max_engine_force = base_engine * (1.0 + engine_force_bonus_per_tier * float(next_tier))
	vehicle.top_speed_kmh = base_top_speed * (1.0 + top_speed_bonus_per_tier * float(next_tier))

	tuning_upgraded.emit(vehicle, "engine", next_tier, cost)
	return true


## Upgrades braking power for the given HarareVehicle.
func upgrade_brakes(vehicle: HarareVehicle) -> bool:
	if not is_instance_valid(vehicle):
		transaction_failed.emit("brake_upgrade", "No valid vehicle in garage bay.", brake_upgrade_base_cost_usd)
		return false

	_ensure_base_stats_cached(vehicle)
	var current_tier := get_brake_tier(vehicle)
	if current_tier >= MAX_UPGRADE_TIER:
		transaction_failed.emit("brake_upgrade", "Brakes already at maximum tier (%d)." % MAX_UPGRADE_TIER, 0.0)
		return false

	var cost := get_brake_upgrade_cost(vehicle)
	if not _charge_usd(cost, "brake_upgrade"):
		return false

	var next_tier := current_tier + 1
	vehicle.set_meta("brake_tier", next_tier)

	var base_brake := float(vehicle.get_meta("base_brake_force", vehicle.max_brake_force))
	vehicle.max_brake_force = base_brake * (1.0 + brake_force_bonus_per_tier * float(next_tier))

	tuning_upgraded.emit(vehicle, "brakes", next_tier, cost)
	return true


func get_engine_tier(vehicle: HarareVehicle) -> int:
	if not is_instance_valid(vehicle):
		return 0
	return clampi(int(vehicle.get_meta("engine_tier", 0)), 0, MAX_UPGRADE_TIER)


func get_brake_tier(vehicle: HarareVehicle) -> int:
	if not is_instance_valid(vehicle):
		return 0
	return clampi(int(vehicle.get_meta("brake_tier", 0)), 0, MAX_UPGRADE_TIER)


func get_engine_upgrade_cost(vehicle: HarareVehicle) -> float:
	var tier := get_engine_tier(vehicle)
	if tier >= MAX_UPGRADE_TIER:
		return 0.0
	return snappedf(engine_upgrade_base_cost_usd * pow(upgrade_tier_cost_multiplier, float(tier)), 1.0)


func get_brake_upgrade_cost(vehicle: HarareVehicle) -> float:
	var tier := get_brake_tier(vehicle)
	if tier >= MAX_UPGRADE_TIER:
		return 0.0
	return snappedf(brake_upgrade_base_cost_usd * pow(upgrade_tier_cost_multiplier, float(tier)), 1.0)


func get_usd_balance() -> float:
	if is_instance_valid(economy_manager):
		if economy_manager.has_method("get_usd_balance"):
			return float(economy_manager.call("get_usd_balance"))
		if "usd_balance" in economy_manager:
			return float(economy_manager.get("usd_balance"))
	return fallback_usd_balance


func generate_zimbabwe_plate(avoid_plate: String = "") -> String:
	for _attempt in range(8):
		var prefix := ""
		for _i in range(3):
			prefix += PLATE_LETTERS[_rng.randi_range(0, PLATE_LETTERS.length() - 1)]
		var digits := "%04d" % _rng.randi_range(1000, 9999)
		var candidate := "%s %s" % [prefix, digits]
		if candidate != avoid_plate:
			return candidate
	return "AFZ 4092"


func _charge_usd(amount: float, service: String) -> bool:
	if amount <= 0.0:
		return true

	if is_instance_valid(economy_manager):
		if economy_manager.has_method("spend_usd"):
			var ok := bool(economy_manager.call("spend_usd", amount))
			if not ok:
				transaction_failed.emit(service, "Insufficient USD balance.", amount)
			return ok
		if "usd_balance" in economy_manager:
			var bal := float(economy_manager.get("usd_balance"))
			if bal < amount:
				transaction_failed.emit(service, "Insufficient USD balance.", amount)
				return false
			economy_manager.set("usd_balance", bal - amount)
			return true

	if fallback_usd_balance < amount:
		transaction_failed.emit(service, "Insufficient USD balance.", amount)
		return false

	fallback_usd_balance -= amount
	return true


func _clear_zrp_heat() -> bool:
	var heat_mgr := zrp_heat_manager
	if not is_instance_valid(heat_mgr):
		heat_mgr = _find_zrp_heat_manager()
		zrp_heat_manager = heat_mgr
	if not is_instance_valid(heat_mgr):
		return false

	heat_mgr.in_police_los = false
	heat_mgr.set_heat_level(0)
	return true


func _find_zrp_heat_manager() -> ZRPHeatManager:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return null
	var direct := tree.current_scene.get_node_or_null("ZRPHeatManager")
	if direct is ZRPHeatManager:
		return direct as ZRPHeatManager
	for node in tree.current_scene.find_children("*", "Node", true, false):
		if node is ZRPHeatManager:
			return node as ZRPHeatManager
	return null


func _find_health_component(vehicle: HarareVehicle) -> HealthComponent:
	for child in vehicle.get_children():
		if child is HealthComponent:
			return child as HealthComponent
	return null


func _ensure_base_stats_cached(vehicle: HarareVehicle) -> void:
	if not vehicle.has_meta("base_engine_force"):
		vehicle.set_meta("base_engine_force", vehicle.max_engine_force)
	if not vehicle.has_meta("base_top_speed_kmh"):
		vehicle.set_meta("base_top_speed_kmh", vehicle.top_speed_kmh)
	if not vehicle.has_meta("base_brake_force"):
		vehicle.set_meta("base_brake_force", vehicle.max_brake_force)


func _apply_paint_to_vehicle(vehicle: HarareVehicle, paint_color: Color) -> void:
	var meshes := vehicle.find_children("*", "MeshInstance3D", true, false)
	for node in meshes:
		var mesh_inst := node as MeshInstance3D
		if mesh_inst == null or mesh_inst.mesh == null:
			continue
		if _should_skip_respray(mesh_inst.name):
			continue

		var surface_count := mesh_inst.mesh.get_surface_count()
		for surface_idx in range(surface_count):
			var mat := mesh_inst.get_active_material(surface_idx)
			if mat != null and _should_skip_respray(mat.resource_name):
				continue
			var paint_mat: StandardMaterial3D
			if mat is StandardMaterial3D:
				paint_mat = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			else:
				paint_mat = StandardMaterial3D.new()
				paint_mat.roughness = 0.32
				paint_mat.metallic = 0.25
			paint_mat.albedo_color = paint_color
			mesh_inst.set_surface_override_material(surface_idx, paint_mat)


func _should_skip_respray(identifier: String) -> bool:
	var lower := identifier.to_lower()
	for token in SKIP_RESPRAY_TOKENS:
		if lower.contains(token):
			return true
	return false


func _update_plate_labels(vehicle: HarareVehicle, plate_text: String) -> void:
	var labels := vehicle.find_children("*Plate*", "Label3D", true, false)
	for node in labels:
		var lbl := node as Label3D
		if lbl != null:
			lbl.text = plate_text

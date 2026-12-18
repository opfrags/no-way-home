# LOC-08: Highlands Fortified Solar Mansion Power & Security State Controller
# Manages ZESA grid feed, rooftop solar inverter, 60kVA diesel generator house,
# 3m electric durawall, subterranean vault maglock, and the 90-second sabotaged power-cut timer.
extends Node3D
class_name SolarMansionPowerController

enum PowerState {
	GRID_NORMAL = 0,
	SOLAR_INVERTER_ONLINE = 1,
	GENSET_SWITCHOVER_BLIND_SPOT = 2,
	GENSET_60KVA_ONLINE = 3,
	SABOTAGED_POWER_CUT_90S = 4,
	RECOVERY_REBOOT = 5,
}

signal power_state_changed(new_state: int, previous_state: int)
signal power_cut_started(duration_s: float, reason: String)
signal power_cut_tick(remaining_s: float, total_s: float)
signal power_cut_expired()
signal durawall_energized_changed(energized: bool)
signal vault_maglock_changed(locked: bool)
signal genset_sabotaged(contaminated: bool)

const POWER_CUT_DURATION_S: float = 90.0
const GENSET_SWITCHOVER_BLIND_SPOT_S: float = 12.0
const RECOVERY_REBOOT_DURATION_S: float = 6.0
const GENSET_CAPACITY_KVA: float = 60.0
const DURAWALL_HEIGHT_M: float = 3.0

@export var district_id: String = "highlands_loc08"
@export var genset_id: String = "highlands_mansion_60kva"
@export var power_cut_duration_s: float = POWER_CUT_DURATION_S
@export var switchover_blind_spot_s: float = GENSET_SWITCHOVER_BLIND_SPOT_S
@export var initial_zesa_powered: bool = true
@export var solar_inverter_available: bool = true
@export var diesel_fuel_clean: bool = true
@export var durawall_hazard_path: NodePath = NodePath("ElectricDurawall/DurawallElectricHazard")
@export var vault_maglock_path: NodePath = NodePath("SubterraneanVault/VaultMaglockDoor")
@export var generator_hum_beacon_path: NodePath = NodePath("GeneratorHouse60kVA/GensetStatusLight")
@export var security_lights_root_path: NodePath = NodePath("SecurityLights")
@export var emergency_lights_root_path: NodePath = NodePath("EmergencyBackupLights")

var current_state: PowerState = PowerState.GRID_NORMAL
var zesa_grid_powered: bool = true
var power_cut_remaining_s: float = 0.0
var switchover_remaining_s: float = 0.0
var recovery_remaining_s: float = 0.0
var durawall_energized: bool = true
var vault_maglock_locked: bool = true
var electronic_security_blind: bool = false
var _last_tick_whole_s: int = -1


func _ready() -> void:
	add_to_group(&"loc08_mansion_power")
	add_to_group(&"zesa_grid_listener")
	zesa_grid_powered = initial_zesa_powered
	if zesa_grid_powered:
		_transition_state(PowerState.GRID_NORMAL)
	elif solar_inverter_available:
		_transition_state(PowerState.SOLAR_INVERTER_ONLINE)
	else:
		_transition_state(PowerState.GENSET_60KVA_ONLINE)


func _process(delta: float) -> void:
	advance_power_timers(delta)


func advance_power_timers(delta: float) -> void:
	if delta <= 0.0:
		return

	match current_state:
		PowerState.GENSET_SWITCHOVER_BLIND_SPOT:
			switchover_remaining_s = maxf(0.0, switchover_remaining_s - delta)
			if switchover_remaining_s <= 0.0:
				if diesel_fuel_clean:
					_transition_state(PowerState.GENSET_60KVA_ONLINE)
				else:
					trigger_sabotaged_power_cut(power_cut_duration_s, "contaminated_diesel_60kva")
		PowerState.SABOTAGED_POWER_CUT_90S:
			power_cut_remaining_s = maxf(0.0, power_cut_remaining_s - delta)
			var whole_s: int = int(ceil(power_cut_remaining_s))
			if whole_s != _last_tick_whole_s:
				_last_tick_whole_s = whole_s
				power_cut_tick.emit(power_cut_remaining_s, power_cut_duration_s)
			if power_cut_remaining_s <= 0.0:
				power_cut_expired.emit()
				recovery_remaining_s = RECOVERY_REBOOT_DURATION_S
				_transition_state(PowerState.RECOVERY_REBOOT)
		PowerState.RECOVERY_REBOOT:
			recovery_remaining_s = maxf(0.0, recovery_remaining_s - delta)
			if recovery_remaining_s <= 0.0:
				if zesa_grid_powered:
					_transition_state(PowerState.GRID_NORMAL)
				elif solar_inverter_available:
					_transition_state(PowerState.SOLAR_INVERTER_ONLINE)
				elif diesel_fuel_clean:
					_transition_state(PowerState.GENSET_60KVA_ONLINE)
				else:
					_transition_state(PowerState.GRID_NORMAL)
		_:
			pass


func on_zesa_grid_state_changed(powered: bool) -> void:
	zesa_grid_powered = powered
	if current_state == PowerState.SABOTAGED_POWER_CUT_90S:
		return

	if powered:
		_transition_state(PowerState.GRID_NORMAL)
		return

	if solar_inverter_available:
		_transition_state(PowerState.SOLAR_INVERTER_ONLINE)
	else:
		switchover_remaining_s = switchover_blind_spot_s
		_transition_state(PowerState.GENSET_SWITCHOVER_BLIND_SPOT)


func sabotage_diesel_feed(contaminated: bool = true) -> void:
	diesel_fuel_clean = not contaminated
	genset_sabotaged.emit(contaminated)
	if contaminated and current_state == PowerState.GENSET_60KVA_ONLINE:
		trigger_sabotaged_power_cut(power_cut_duration_s, "m12_diesel_sabotage")


func trip_solar_inverter(offline: bool = true) -> void:
	solar_inverter_available = not offline
	if offline and current_state == PowerState.SOLAR_INVERTER_ONLINE:
		if diesel_fuel_clean:
			switchover_remaining_s = switchover_blind_spot_s
			_transition_state(PowerState.GENSET_SWITCHOVER_BLIND_SPOT)
		else:
			trigger_sabotaged_power_cut(power_cut_duration_s, "m13_solar_and_genset_cut")


func trigger_sabotaged_power_cut(duration_s: float = -1.0, reason: String = "m13_blackout_protocol") -> void:
	var resolved_duration: float = power_cut_duration_s if duration_s <= 0.0 else duration_s
	power_cut_duration_s = resolved_duration
	power_cut_remaining_s = resolved_duration
	_last_tick_whole_s = int(ceil(power_cut_remaining_s))
	_transition_state(PowerState.SABOTAGED_POWER_CUT_90S)
	power_cut_started.emit(resolved_duration, reason)
	power_cut_tick.emit(power_cut_remaining_s, power_cut_duration_s)


func restore_grid_power() -> void:
	zesa_grid_powered = true
	solar_inverter_available = true
	diesel_fuel_clean = true
	power_cut_remaining_s = 0.0
	switchover_remaining_s = 0.0
	recovery_remaining_s = 0.0
	_transition_state(PowerState.GRID_NORMAL)


func is_power_cut_active() -> bool:
	return current_state == PowerState.SABOTAGED_POWER_CUT_90S


func is_security_blind() -> bool:
	return electronic_security_blind


func get_state_name() -> String:
	match current_state:
		PowerState.GRID_NORMAL:
			return "GRID_NORMAL"
		PowerState.SOLAR_INVERTER_ONLINE:
			return "SOLAR_INVERTER_ONLINE"
		PowerState.GENSET_SWITCHOVER_BLIND_SPOT:
			return "GENSET_SWITCHOVER_BLIND_SPOT"
		PowerState.GENSET_60KVA_ONLINE:
			return "GENSET_60KVA_ONLINE"
		PowerState.SABOTAGED_POWER_CUT_90S:
			return "SABOTAGED_POWER_CUT_90S"
		PowerState.RECOVERY_REBOOT:
			return "RECOVERY_REBOOT"
		_:
			return "UNKNOWN"


func get_state_snapshot() -> Dictionary:
	return {
		"district_id": district_id,
		"genset_id": genset_id,
		"genset_kva": GENSET_CAPACITY_KVA,
		"durawall_height_m": DURAWALL_HEIGHT_M,
		"state": get_state_name(),
		"zesa_grid_powered": zesa_grid_powered,
		"solar_inverter_available": solar_inverter_available,
		"diesel_fuel_clean": diesel_fuel_clean,
		"durawall_energized": durawall_energized,
		"vault_maglock_locked": vault_maglock_locked,
		"electronic_security_blind": electronic_security_blind,
		"power_cut_remaining_s": snappedf(power_cut_remaining_s, 0.01),
		"power_cut_duration_s": power_cut_duration_s,
	}


func _transition_state(next_state: PowerState) -> void:
	var prev_state: PowerState = current_state
	current_state = next_state

	var next_blind: bool = (
		next_state == PowerState.GENSET_SWITCHOVER_BLIND_SPOT
		or next_state == PowerState.SABOTAGED_POWER_CUT_90S
		or next_state == PowerState.RECOVERY_REBOOT
	)
	var next_durawall_live: bool = not next_blind
	var next_vault_locked: bool = next_state != PowerState.SABOTAGED_POWER_CUT_90S

	electronic_security_blind = next_blind
	_apply_durawall_state(next_durawall_live)
	_apply_vault_maglock_state(next_vault_locked)
	_apply_lighting_and_beacons(next_state)

	if prev_state != next_state:
		power_state_changed.emit(int(next_state), int(prev_state))


func _apply_durawall_state(energized: bool) -> void:
	var changed: bool = durawall_energized != energized
	durawall_energized = energized
	var hazard: Node = get_node_or_null(durawall_hazard_path)
	if hazard is Area3D:
		var hazard_area: Area3D = hazard as Area3D
		hazard_area.monitoring = energized
		hazard_area.monitorable = energized
		hazard_area.set_meta(&"energized", energized)
	if changed:
		durawall_energized_changed.emit(energized)


func _apply_vault_maglock_state(locked: bool) -> void:
	var changed: bool = vault_maglock_locked != locked
	vault_maglock_locked = locked
	var door_node: Node = get_node_or_null(vault_maglock_path)
	if door_node is StaticBody3D:
		var door_body: StaticBody3D = door_node as StaticBody3D
		door_body.set_meta(&"maglock_locked", locked)
		for child: Node in door_body.get_children():
			if child is CollisionShape3D:
				(child as CollisionShape3D).disabled = not locked
	if changed:
		vault_maglock_changed.emit(locked)


func _apply_lighting_and_beacons(state: PowerState) -> void:
	var main_lights_on: bool = (
		state == PowerState.GRID_NORMAL
		or state == PowerState.SOLAR_INVERTER_ONLINE
		or state == PowerState.GENSET_60KVA_ONLINE
	)
	var emergency_on: bool = (
		state == PowerState.SABOTAGED_POWER_CUT_90S
		or state == PowerState.GENSET_SWITCHOVER_BLIND_SPOT
		or state == PowerState.RECOVERY_REBOOT
	)

	var sec_root: Node = get_node_or_null(security_lights_root_path)
	if sec_root != null:
		for child: Node in sec_root.get_children():
			if child is Light3D:
				(child as Light3D).visible = main_lights_on

	var emerg_root: Node = get_node_or_null(emergency_lights_root_path)
	if emerg_root != null:
		for child: Node in emerg_root.get_children():
			if child is Light3D:
				(child as Light3D).visible = emergency_on

	var beacon: Node = get_node_or_null(generator_hum_beacon_path)
	if beacon is OmniLight3D:
		var status_light: OmniLight3D = beacon as OmniLight3D
		match state:
			PowerState.GENSET_60KVA_ONLINE:
				status_light.visible = true
				status_light.light_color = Color(0.25, 0.95, 0.35, 1.0)
				status_light.light_energy = 1.8
			PowerState.SABOTAGED_POWER_CUT_90S:
				status_light.visible = true
				status_light.light_color = Color(1.0, 0.16, 0.12, 1.0)
				status_light.light_energy = 2.4
			PowerState.GENSET_SWITCHOVER_BLIND_SPOT, PowerState.RECOVERY_REBOOT:
				status_light.visible = true
				status_light.light_color = Color(1.0, 0.68, 0.15, 1.0)
				status_light.light_energy = 1.5
			_:
				status_light.visible = true
				status_light.light_color = Color(0.22, 0.72, 1.0, 1.0)
				status_light.light_energy = 1.1

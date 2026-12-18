class_name ShadowHeatDirector
extends Node
## =============================================================================
## No Way Home — SYS-03: 4-Tier Shadow Heat AI Director (NO generic police chases)
## -----------------------------------------------------------------------------
## Harare's response to the player escalates through four discrete, telegraphed
## tiers — never a siren-blaring GTA-style pursuit:
##
##   Tier 1 — STATIC SPOTTERS .......... plainclothes lookouts on corners report
##                                        sightings; they never chase.
##   Tier 2 — SILENT ZRP BOX-IN ........ unmarked ZRP units close a cordon around
##                                        the last known position — no sirens, no
##                                        lights; escape is by leaving the ring.
##   Tier 3 — VIPER'S SWEEP ............ Viper's tactical hit squad is dispatched
##                                        and hunts by RF trace. Demands the
##                                        player's phone be in AIR-GAP MODE, which
##                                        kills the trace; otherwise the sweep
##                                        homes in.
##   Tier 4 — CITYWIDE BLACKOUT ........ ZESA load-shedding is forced citywide
##                                        through ZesaGridController (12 s genset
##                                        blind spot, 90 s extended when diesel is
##                                        contaminated) to flush the player out.
##
## Heat is 0..100. Tiers gate through thresholds and require the qualifier to be
## sustained for escalation_delay_s before stepping up (and deescalation_delay_s
## below the hysteresis band before stepping down), so tiers never flicker.
## =============================================================================

enum Tier {
	CLEAR = 0,
	STATIC_SPOTTERS = 1,
	SILENT_ZRP_BOXIN = 2,
	VIPERS_SWEEP = 3,
	CITYWIDE_BLACKOUT = 4,
}

signal heat_changed(heat: float, tier: int)
signal tier_changed(previous_tier: int, new_tier: int, reason: String)
signal spotter_sighting(spotter_id: String, distance_m: float)
signal boxin_requested(center: Vector3, radius_m: float)
signal sweep_dispatched(squad_id: String, target: Vector3)
signal citywide_blackout_requested(duration_s: float)
signal air_gap_required(active: bool)

## Minimum heat to QUALIFY for each tier (index = tier number).
const TIER_THRESHOLDS: Array[float] = [0.0, 15.0, 40.0, 65.0, 90.0]
const MAX_HEAT: float = 100.0
const HYSTERESIS: float = 6.0

const TIER_NAMES: Dictionary = {
	Tier.CLEAR: "CLEAR",
	Tier.STATIC_SPOTTERS: "STATIC_SPOTTERS",
	Tier.SILENT_ZRP_BOXIN: "SILENT_ZRP_BOXIN",
	Tier.VIPERS_SWEEP: "VIPERS_SWEEP",
	Tier.CITYWIDE_BLACKOUT: "CITYWIDE_BLACKOUT",
}

@export var auto_tick: bool = true
## Heat lost per second while the player is not observed.
@export var decay_per_second: float = 1.5
## Continuous seconds a higher tier must qualify before it is entered.
@export var escalation_delay_s: float = 2.5
## Continuous seconds below (threshold - HYSTERESIS) before stepping down one tier.
@export var deescalation_delay_s: float = 4.0
@export var spotter_range_m: float = 28.0
@export var spotter_heat_per_sighting: float = 6.0
@export var boxin_radius_m: float = 120.0
@export var citywide_blackout_duration_s: float = 120.0
## Debug keys: B adds +30 heat, Y clears heat.
@export var debug_keys: bool = false

var heat: float = 0.0
var tier: int = Tier.CLEAR
var player_seen: bool = false
var air_gap_mode: bool = false
var rf_trace_active: bool = false
var last_known_position: Vector3 = Vector3.ZERO
var _spotters: Dictionary = {}          # spotter_id -> Vector3
var _tier_qualify_timer: float = 0.0
var _tier_deescalate_timer: float = 0.0
var _sweep_active: bool = false
var _sweep_target: Vector3 = Vector3.ZERO
var _boxin_active: bool = false
var _boxin_center: Vector3 = Vector3.ZERO
var _citywide_blackout_active: bool = false


func _ready() -> void:
	add_to_group("shadow_heat_director")


func _process(delta: float) -> void:
	if auto_tick:
		advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not debug_keys:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_B:
		add_heat(30.0, "debug_key")
	elif key.physical_keycode == KEY_Y:
		clear_heat("debug_key")


# -----------------------------------------------------------------------------
# Inputs: heat, visibility, air-gap
# -----------------------------------------------------------------------------

## Adds (or subtracts) heat. Positive heat can only raise the tier after
## escalation_delay_s of sustained qualification.
func add_heat(amount: float, reason: String = "action") -> void:
	if amount == 0.0:
		return
	heat = clampf(heat + amount, 0.0, MAX_HEAT)
	heat_changed.emit(heat, tier)
	if amount > 0.0:
		_tier_deescalate_timer = 0.0
		_check_escalation(reason)


func set_player_seen(seen: bool, position: Vector3 = Vector3.INF) -> void:
	player_seen = seen
	if seen and position != Vector3.INF:
		last_known_position = position


func set_air_gap_mode(enabled: bool) -> void:
	if air_gap_mode == enabled:
		return
	air_gap_mode = enabled
	_update_rf_trace()


func clear_heat(reason: String = "cleared") -> void:
	heat = 0.0
	_tier_qualify_timer = 0.0
	heat_changed.emit(heat, tier)
	if tier != Tier.CLEAR:
		_set_tier(Tier.CLEAR, reason)


## The player makes noise that a lookout can hear (no line of sight needed).
func report_noise(position: Vector3, loudness: float, reason: String = "noise") -> void:
	last_known_position = position
	if tier >= Tier.STATIC_SPOTTERS:
		add_heat(loudness, reason)


## A Tier-1 spotter calls in a sighting; only counts when inside spotter range.
func report_spotter_sighting(spotter_id: String, player_position: Vector3) -> bool:
	if tier < Tier.STATIC_SPOTTERS or not _spotters.has(spotter_id):
		return false
	var spotter_pos: Vector3 = _spotters[spotter_id]
	var dist: float = spotter_pos.distance_to(player_position)
	spotter_sighting.emit(spotter_id, dist)
	if dist > spotter_range_m:
		return false
	last_known_position = player_position
	add_heat(spotter_heat_per_sighting, "spotter_sighting")
	return true


func register_spotter(spotter_id: String, position: Vector3) -> void:
	_spotters[spotter_id] = position


func get_active_spotters() -> Dictionary:
	if tier < Tier.STATIC_SPOTTERS:
		return {}
	return _spotters.duplicate()


func set_zesa_controller(controller: Node) -> void:
	_zesa_controller = controller


# -----------------------------------------------------------------------------
# Simulation
# -----------------------------------------------------------------------------

func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	# Passive decay only while the player is not observed.
	if not player_seen and heat > 0.0:
		heat = maxf(heat - decay_per_second * delta, 0.0)
		heat_changed.emit(heat, tier)

	# Tier 3 RF trace: Viper's sweep homes in unless Air-Gap Mode kills the trace.
	_update_rf_trace()

	# Escalation: qualify for a higher tier for escalation_delay_s.
	var wanted: int = _qualified_tier()
	if wanted > tier:
		_tier_qualify_timer += delta
		_tier_deescalate_timer = 0.0
		if _tier_qualify_timer >= escalation_delay_s:
			_tier_qualify_timer = 0.0
			_set_tier(tier + 1, "heat_escalation")
	else:
		_tier_qualify_timer = 0.0

	# De-escalation: stay below (current tier threshold - HYSTERESIS) for a while.
	if tier > Tier.CLEAR and heat < float(TIER_THRESHOLDS[tier]) - HYSTERESIS:
		_tier_deescalate_timer += delta
		if _tier_deescalate_timer >= deescalation_delay_s:
			_tier_deescalate_timer = 0.0
			_set_tier(tier - 1, "heat_decay")
	else:
		_tier_deescalate_timer = 0.0


func _qualified_tier() -> int:
	var t: int = 0
	for i: int in range(1, TIER_THRESHOLDS.size()):
		if heat >= float(TIER_THRESHOLDS[i]):
			t = i
	return t


func _check_escalation(reason: String) -> void:
	# Immediate check for callers that don't tick advance() (keeps signals honest).
	if _qualified_tier() > tier and escalation_delay_s <= 0.0:
		_set_tier(tier + 1, reason)


func _set_tier(new_tier: int, reason: String) -> void:
	new_tier = clampi(new_tier, Tier.CLEAR, Tier.CITYWIDE_BLACKOUT)
	if new_tier == tier:
		return
	var previous: int = tier
	tier = new_tier
	_on_tier_entered(tier, previous, reason)
	tier_changed.emit(previous, tier, reason)


func _on_tier_entered(new_tier: int, _previous: int, _reason: String) -> void:
	# Tier 2: silent ZRP box-in ring around the last known position.
	if new_tier == Tier.SILENT_ZRP_BOXIN:
		_boxin_active = true
		_boxin_center = last_known_position
		boxin_requested.emit(_boxin_center, boxin_radius_m)
	elif tier_was_above(new_tier, Tier.SILENT_ZRP_BOXIN):
		_boxin_active = false

	# Tier 3: Viper's sweep dispatched; air-gap requirement announced.
	if new_tier == Tier.VIPERS_SWEEP:
		_sweep_active = true
		_sweep_target = last_known_position
		air_gap_required.emit(true)
		sweep_dispatched.emit("viper_sweep_01", _sweep_target)
	elif tier_was_above(new_tier, Tier.VIPERS_SWEEP):
		_sweep_active = false
		air_gap_required.emit(false)

	# Tier 4: force a citywide blackout through ZesaGridController.
	if new_tier == Tier.CITYWIDE_BLACKOUT:
		_citywide_blackout_active = true
		_trigger_citywide_blackout()
	elif tier_was_above(new_tier, Tier.CITYWIDE_BLACKOUT):
		_citywide_blackout_active = false

	_update_rf_trace()


func tier_was_above(current: int, boundary: int) -> bool:
	return current < boundary


func _update_rf_trace() -> void:
	# RF trace only exists while Viper's sweep (tier 3) or blackout (tier 4) runs
	# and the player's phone is NOT in Air-Gap Mode.
	var should_trace: bool = tier >= Tier.VIPERS_SWEEP and not air_gap_mode
	if should_trace == rf_trace_active:
		return
	rf_trace_active = should_trace


func _trigger_citywide_blackout() -> void:
	citywide_blackout_requested.emit(citywide_blackout_duration_s)
	var targets: Array[Node] = []
	if is_instance_valid(_zesa_controller):
		targets.append(_zesa_controller)
	else:
		var tree: SceneTree = get_tree()
		if tree != null:
			targets.append_array(tree.get_nodes_in_group("zesa_grid_controller"))
			for n: Node in tree.get_nodes_in_group("zesa_grid_controllers"):
				targets.append(n)
	for z: Node in targets:
		if z.has_method("trigger_citywide_blackout"):
			z.call("trigger_citywide_blackout", citywide_blackout_duration_s, "shadow_heat_tier4")
		elif z.has_method("get_registered_districts") and z.has_method("trigger_zesa_blackout"):
			for district_id: String in z.call("get_registered_districts"):
				z.call("trigger_zesa_blackout", district_id, citywide_blackout_duration_s, "shadow_heat_tier4")
		elif z.has_method("trigger_zesa_load_shed"):
			z.call("trigger_zesa_load_shed", citywide_blackout_duration_s)


# -----------------------------------------------------------------------------
# Queries (for HUD, missions, QA)
# -----------------------------------------------------------------------------

var _zesa_controller: Node = null


func get_tier() -> int:
	return tier


func get_tier_name() -> String:
	return str(TIER_NAMES.get(tier, "CLEAR"))


func get_tier_display_name() -> String:
	match tier:
		Tier.CLEAR:
			return "Clear"
		Tier.STATIC_SPOTTERS:
			return "Tier 1 — Static Spotters"
		Tier.SILENT_ZRP_BOXIN:
			return "Tier 2 — Silent ZRP Box-In"
		Tier.VIPERS_SWEEP:
			return "Tier 3 — Viper's Sweep"
		Tier.CITYWIDE_BLACKOUT:
			return "Tier 4 — Citywide Blackout"
	return "Clear"


func get_tier_stars() -> int:
	return tier


func is_boxin_active() -> bool:
	return _boxin_active


func get_boxin_center() -> Vector3:
	return _boxin_center


func is_sweep_active() -> bool:
	return _sweep_active


func is_air_gap_required() -> bool:
	return tier >= Tier.VIPERS_SWEEP


func is_citywide_blackout_active() -> bool:
	return _citywide_blackout_active


func get_state_snapshot() -> Dictionary:
	return {
		"heat": heat,
		"tier": tier,
		"tier_name": get_tier_name(),
		"player_seen": player_seen,
		"air_gap_mode": air_gap_mode,
		"air_gap_required": is_air_gap_required(),
		"rf_trace_active": rf_trace_active,
		"boxin_active": _boxin_active,
		"boxin_center": _boxin_center,
		"sweep_active": _sweep_active,
		"citywide_blackout_active": _citywide_blackout_active,
		"spotter_count": _spotters.size(),
	}

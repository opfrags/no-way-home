extends Node
class_name StealthMeter
## =============================================================================
## No Way Home — StealthMeter (SYS-12)
## Tracks player crouch/sprint noise, cover, lighting exposure, and suspicion
## (0.0–1.0), feeding compromised alerts into ZRPHeatManager.
## =============================================================================

enum Stance {
	STANDING,
	CROUCHING,
	SPRINTING,
	IN_COVER,
}

enum AlertState {
	HIDDEN,
	CAUTIOUS,
	SUSPICIOUS,
	COMPROMISED,
}

signal suspicion_changed(new_suspicion: float, state: AlertState)
signal visibility_changed(new_visibility: float)
signal noise_changed(new_noise: float)
signal spotted(source: Node)
signal stealth_lost()
signal stealth_restored()

@export_group("Noise Profile")
@export var crouch_noise: float = 0.12
@export var walk_noise: float = 0.35
@export var sprint_noise: float = 0.85
@export var cover_noise_multiplier: float = 0.5
@export var noise_decay_per_sec: float = 0.65

@export_group("Visibility & Cover")
@export var base_light_exposure: float = 0.5
@export var crouch_visibility_multiplier: float = 0.65
@export var cover_visibility_multiplier: float = 0.25

@export_group("Suspicion & ZRP Heat")
@export var suspicion_decay_per_sec: float = 0.18
@export var passive_noise_suspicion_rate: float = 0.22
@export var cautious_threshold: float = 0.25
@export var suspicious_threshold: float = 0.60
@export var heat_offense_severity: int = 1
@export var heat_report_cooldown_sec: float = 12.0
@export var heat_manager_path: NodePath = NodePath("")

var stance: Stance = Stance.STANDING
var in_cover: bool = false
var movement_speed: float = 0.0
var light_exposure: float = 0.5
var noise_level: float = 0.0
var visibility: float = 0.5
var suspicion: float = 0.0
var alert_state: AlertState = AlertState.HIDDEN

var _transient_noise: float = 0.0
var _heat_report_timer: float = 0.0
var _active_observers: Array[Node] = []
var _heat_manager: ZRPHeatManager = null


func _ready() -> void:
	light_exposure = clampf(base_light_exposure, 0.0, 1.0)
	_heat_manager = _resolve_heat_manager()
	_recompute_metrics()


func _process(delta: float) -> void:
	if _heat_report_timer > 0.0:
		_heat_report_timer = maxf(0.0, _heat_report_timer - delta)

	_prune_observers()

	if _transient_noise > 0.0:
		_transient_noise = maxf(0.0, _transient_noise - noise_decay_per_sec * delta)

	_recompute_metrics()

	if _active_observers.is_empty():
		if suspicion > 0.0:
			_set_suspicion(suspicion - suspicion_decay_per_sec * delta)
	elif noise_level > 0.6:
		# Loud movement while observed accelerates suspicion buildup.
		_set_suspicion(suspicion + noise_level * passive_noise_suspicion_rate * delta)

	_sync_police_los()


func update_movement_state(
	speed: float,
	is_crouching: bool,
	is_sprinting: bool,
	cover_active: bool = false
) -> void:
	movement_speed = maxf(0.0, speed)
	in_cover = cover_active
	if cover_active:
		stance = Stance.IN_COVER
	elif is_sprinting and movement_speed > 0.1:
		stance = Stance.SPRINTING
	elif is_crouching:
		stance = Stance.CROUCHING
	else:
		stance = Stance.STANDING
	_recompute_metrics()


func set_in_cover(cover_active: bool) -> void:
	in_cover = cover_active
	if in_cover:
		stance = Stance.IN_COVER
	elif stance == Stance.IN_COVER:
		stance = Stance.CROUCHING
	_recompute_metrics()


func set_light_exposure(exposure: float) -> void:
	light_exposure = clampf(exposure, 0.0, 1.0)
	_recompute_metrics()


func emit_noise_impulse(intensity: float) -> void:
	_transient_noise = clampf(maxf(_transient_noise, intensity), 0.0, 1.0)
	_recompute_metrics()


func register_observer(source: Node) -> void:
	if source == null:
		return
	if not _active_observers.has(source):
		_active_observers.append(source)
	_sync_police_los()


func clear_observer(source: Node) -> void:
	if source == null:
		return
	_active_observers.erase(source)
	_sync_police_los()


func register_detection(amount: float, source: Node = null, scale_by_visibility: bool = true) -> void:
	if amount <= 0.0:
		return
	if source != null:
		register_observer(source)
	var factor := maxf(0.15, visibility) if scale_by_visibility else 1.0
	var prev_state := alert_state
	_set_suspicion(suspicion + amount * factor)
	if alert_state == AlertState.COMPROMISED and prev_state != AlertState.COMPROMISED:
		spotted.emit(source)
		_report_to_zrp(heat_offense_severity)


func force_compromised(source: Node = null, severity: int = -1) -> void:
	if source != null:
		register_observer(source)
	var prev_state := alert_state
	_set_suspicion(1.0)
	if prev_state != AlertState.COMPROMISED:
		spotted.emit(source)
	_report_to_zrp(severity if severity > 0 else heat_offense_severity)


func reset_stealth() -> void:
	_active_observers.clear()
	_transient_noise = 0.0
	_set_suspicion(0.0)
	_sync_police_los()


func get_effective_detection_factor() -> float:
	return clampf(visibility * 0.7 + noise_level * 0.3, 0.05, 1.0)


func set_heat_manager(manager: ZRPHeatManager) -> void:
	_heat_manager = manager


func _recompute_metrics() -> void:
	var motion_noise := 0.0
	if movement_speed > 0.05:
		match stance:
			Stance.SPRINTING:
				motion_noise = sprint_noise
			Stance.CROUCHING:
				motion_noise = crouch_noise
			Stance.IN_COVER:
				motion_noise = crouch_noise * cover_noise_multiplier
			_:
				motion_noise = walk_noise

	var new_noise := clampf(maxf(motion_noise, _transient_noise), 0.0, 1.0)
	if not is_equal_approx(new_noise, noise_level):
		noise_level = new_noise
		noise_changed.emit(noise_level)

	var vis_mult := 1.0
	if in_cover or stance == Stance.IN_COVER:
		vis_mult = cover_visibility_multiplier
	elif stance == Stance.CROUCHING:
		vis_mult = crouch_visibility_multiplier

	var new_vis := clampf(light_exposure * vis_mult, 0.0, 1.0)
	if not is_equal_approx(new_vis, visibility):
		visibility = new_vis
		visibility_changed.emit(visibility)


func _set_suspicion(value: float) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	var new_state := _evaluate_alert_state(clamped)
	var prev_state := alert_state

	if is_equal_approx(clamped, suspicion) and new_state == prev_state:
		return

	suspicion = clamped
	alert_state = new_state
	suspicion_changed.emit(suspicion, alert_state)

	if alert_state == AlertState.COMPROMISED and prev_state != AlertState.COMPROMISED:
		stealth_lost.emit()
	elif alert_state == AlertState.HIDDEN and prev_state != AlertState.HIDDEN:
		stealth_restored.emit()


func _evaluate_alert_state(value: float) -> AlertState:
	if value >= 1.0:
		return AlertState.COMPROMISED
	if value >= suspicious_threshold:
		return AlertState.SUSPICIOUS
	if value >= cautious_threshold:
		return AlertState.CAUTIOUS
	return AlertState.HIDDEN


func _report_to_zrp(severity: int) -> void:
	if _heat_report_timer > 0.0:
		return
	if _heat_manager == null or not is_instance_valid(_heat_manager):
		_heat_manager = _resolve_heat_manager()
	if _heat_manager != null:
		_heat_manager.report_offense(maxi(1, severity))
		_heat_report_timer = heat_report_cooldown_sec


func _sync_police_los() -> void:
	if _heat_manager == null or not is_instance_valid(_heat_manager):
		_heat_manager = _resolve_heat_manager()
	if _heat_manager != null:
		_heat_manager.in_police_los = (not _active_observers.is_empty()) and alert_state == AlertState.COMPROMISED


func _prune_observers() -> void:
	for i in range(_active_observers.size() - 1, -1, -1):
		if not is_instance_valid(_active_observers[i]):
			_active_observers.remove_at(i)


func _resolve_heat_manager() -> ZRPHeatManager:
	if not heat_manager_path.is_empty():
		var node := get_node_or_null(heat_manager_path)
		if node is ZRPHeatManager:
			return node as ZRPHeatManager

	var tree := get_tree()
	if tree == null:
		return null

	var by_group := tree.get_first_node_in_group(&"zrp_heat_manager")
	if by_group is ZRPHeatManager:
		return by_group as ZRPHeatManager

	var root := tree.root
	if root != null:
		var autoload := root.get_node_or_null("ZRPHeatManager")
		if autoload is ZRPHeatManager:
			return autoload as ZRPHeatManager
		return _find_heat_manager_recursive(root)
	return null


func _find_heat_manager_recursive(node: Node) -> ZRPHeatManager:
	if node is ZRPHeatManager:
		return node as ZRPHeatManager
	for child in node.get_children():
		var found := _find_heat_manager_recursive(child)
		if found != null:
			return found
	return null

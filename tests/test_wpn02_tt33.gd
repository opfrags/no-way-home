extends SceneTree

## WPN-02 Tokarev TT-33 Unit & Integration Verification Suite (Godot 4.3 strict-typed GDScript)
## Run headless: godot --headless --script res://tests/test_wpn02_tt33.gd

const CONTROLLER_SCRIPT: Script = preload("res://scripts/weapons/wpn02_tt33_controller.gd")

var _failures: Array[String] = []


func _init() -> void:
	_test_magazine_capacity_and_empty_lock()
	_test_half_cock_safety_toggle()
	_test_unsuppressable_and_164db_alert()
	_test_physical_brass_casing_drop_and_pool()
	_test_reload_cycle()

	if _failures.is_empty():
		print("PASS: test_wpn02_tt33.gd (all 5 test groups passed)")
		quit(0)
	else:
		for msg: String in _failures:
			push_error("FAIL: " + msg)
		quit(1)


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual != expected:
		_failures.append("%s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])


func _make_controller() -> Wpn02TT33Controller:
	var ctrl: Wpn02TT33Controller = CONTROLLER_SCRIPT.new() as Wpn02TT33Controller
	ctrl.fire_cooldown_s = 0.0
	root.add_child(ctrl)
	return ctrl


func _test_magazine_capacity_and_empty_lock() -> void:
	var ctrl: Wpn02TT33Controller = _make_controller()
	_assert_eq(ctrl.ammo_in_mag, 8, "TT-33 must initialize with 8-round single-stack magazine")

	var shots_fired: int = 0
	for _i: int in range(8):
		if ctrl.fire():
			shots_fired += 1
	_assert_eq(shots_fired, 8, "Should fire exactly 8 rounds before empty")
	_assert_eq(ctrl.ammo_in_mag, 0, "Magazine should be empty after 8 rounds")
	_assert_true(ctrl.is_slide_locked_back, "Slide must lock back when 8-rd mag is empty")
	_assert_true(not ctrl.fire(), "9th trigger pull must fail on empty magazine")
	ctrl.queue_free()


func _test_half_cock_safety_toggle() -> void:
	var ctrl: Wpn02TT33Controller = _make_controller()
	var safety_events: Array[bool] = []
	ctrl.half_cock_safety_changed.connect(func(engaged: bool) -> void:
		safety_events.append(engaged)
	)

	var engaged: bool = ctrl.toggle_half_cock_safety()
	_assert_true(engaged, "First toggle must engage half-cock safety")
	_assert_true(ctrl.is_safety_engaged(), "Safety state must report engaged")
	_assert_true(not ctrl.fire(), "Must not fire while half-cock safety is engaged")
	_assert_eq(ctrl.ammo_in_mag, 8, "Ammo must remain untouched while on half-cock safety")

	var disengaged: bool = ctrl.toggle_half_cock_safety()
	_assert_true(not disengaged, "Second toggle must disengage half-cock safety")
	_assert_true(ctrl.fire(), "Must fire cleanly once half-cock safety is disengaged")
	_assert_eq(safety_events.size(), 2, "half_cock_safety_changed signal must emit on both toggles")
	ctrl.queue_free()


func _test_unsuppressable_and_164db_alert() -> void:
	var ctrl: Wpn02TT33Controller = _make_controller()
	var rejected_reason: String = ""
	ctrl.attachment_rejected.connect(func(_id: String, reason: String) -> void:
		rejected_reason = reason
	)

	var attached: bool = ctrl.try_attach_suppressor("suppressor_762")
	_assert_true(not attached, "TT-33 must reject suppressor attachment")
	_assert_true(rejected_reason.length() > 0, "attachment_rejected must provide non-empty reason")

	var alert_db: float = 0.0
	var alert_radius: float = 0.0
	ctrl.acoustic_alert_emitted.connect(func(_origin: Vector3, radius_m: float, decibels: float) -> void:
		alert_radius = radius_m
		alert_db = decibels
	)

	_assert_true(ctrl.fire(), "Shot should fire for acoustic test")
	_assert_eq(alert_db, 164.0, "Acoustic alert must report 164.0 dB crack")
	_assert_eq(alert_radius, 145.0, "Acoustic alert radius must equal 145.0 m")
	ctrl.queue_free()


func _test_physical_brass_casing_drop_and_pool() -> void:
	var ctrl: Wpn02TT33Controller = _make_controller()
	var ejected_count: int = 0
	ctrl.casing_ejected.connect(func(casing: RigidBody3D) -> void:
		if casing != null:
			ejected_count += 1
	)

	for _i: int in range(3):
		ctrl.fire()
	_assert_eq(ejected_count, 3, "Each shot must eject a physical 7.62x25mm brass casing")
	_assert_eq(ctrl.get_active_casing_count(), 3, "Active casing pool must track 3 casings")
	ctrl.queue_free()


func _test_reload_cycle() -> void:
	var ctrl: Wpn02TT33Controller = _make_controller()
	ctrl.ammo_in_mag = 0
	ctrl.ammo_reserve = 16
	_assert_true(ctrl.start_reload(), "Empty reload must start when reserve > 0")
	_assert_true(ctrl.is_reloading, "Controller must enter reloading state")
	ctrl._process(ctrl.reload_time_empty_s + 0.1)
	_assert_true(not ctrl.is_reloading, "Reload must complete after reload_time_empty_s")
	_assert_eq(ctrl.ammo_in_mag, 8, "Reload must refill magazine to 8 rounds")
	_assert_eq(ctrl.ammo_reserve, 8, "Reserve must deduct 8 rounds")
	_assert_true(not ctrl.is_slide_locked_back, "Slide lock must release after reload")
	ctrl.queue_free()

extends SceneTree
## Headless strict-typed verification suite for WPN-01 Worn CZ-75.
## Run with: godot --headless --script res://tests/test_wpn01_cz75.gd

const ControllerScript: GDScript = preload("res://scripts/weapons/wpn01_cz75_controller.gd")

var _failures: int = 0


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		push_error("[FAIL] %s: expected=%s actual=%s" % [label, str(expected), str(actual)])
		_failures += 1
	else:
		print("[PASS] %s" % label)


func _assert_true(cond: bool, label: String) -> void:
	if not cond:
		push_error("[FAIL] %s" % label)
		_failures += 1
	else:
		print("[PASS] %s" % label)


func _init() -> void:
	var root_host: Node3D = Node3D.new()
	root.add_child(root_host)

	var wpn: Wpn01Cz75Controller = ControllerScript.new() as Wpn01Cz75Controller
	root_host.add_child(wpn)

	# 1. Verify M04 unlock, zero gun shops, 12+1 capacity
	_assert_eq(wpn.WEAPON_ID, "wpn01_cz75", "Weapon ID matches wpn01_cz75")
	_assert_eq(wpn.UNLOCK_MISSION_ID, "M04", "Unlocked in Mission M04")
	_assert_eq(wpn.GUN_SHOP_PURCHASABLE, false, "Zero gun shops policy enforced")
	_assert_eq(wpn.MAGAZINE_CAPACITY, 12, "12-round magazine capacity")
	_assert_eq(wpn.get_total_loaded_rounds(), 13, "12+1 initial loaded rounds")

	# 2. Witness-hole magazine check at full (12 rounds -> 6/6 holes filled)
	var full_check: Dictionary = wpn.begin_witness_hole_mag_check()
	_assert_eq(wpn.current_state, Wpn01Cz75Controller.ActionState.MAG_CHECK, "Entered MAG_CHECK state")
	_assert_eq(int(full_check["filled_holes"]), 6, "6/6 witness holes visible at 12 rounds")
	_assert_eq(String(full_check["band"]), "FULL", "Witness band FULL at 12 rounds")
	wpn.end_witness_hole_mag_check()
	_assert_eq(wpn.current_state, Wpn01Cz75Controller.ActionState.READY, "Returned to READY after mag check")

	# 3. Fire 13 rounds -> brass casing spawn + slide lock on empty
	for i: int in range(13):
		wpn._fire_timer = 0.0
		if wpn.current_state == Wpn01Cz75Controller.ActionState.FIRING:
			wpn.current_state = Wpn01Cz75Controller.ActionState.READY
		var fired: bool = wpn.fire(root_host)
		_assert_true(fired, "Shot #%d fired" % (i + 1))

	_assert_eq(wpn.get_total_loaded_rounds(), 0, "Empty after 13 shots")
	_assert_eq(wpn.current_state, Wpn01Cz75Controller.ActionState.SLIDE_LOCKED, "Slide locked open on empty")
	_assert_eq(wpn.active_casings.size(), 13, "13 physical 9x19mm brass casings spawned")

	# 4. Physical brass casing pickup system
	var first_casing: RigidBody3D = wpn.active_casings[0]
	var picked: bool = wpn.pickup_brass_casing(first_casing)
	_assert_true(picked, "Picked up physical 9mm brass casing")
	_assert_eq(wpn.collected_brass_casings, 1, "Collected brass casing count incremented")
	_assert_eq(wpn.active_casings.size(), 12, "Active world casing count decremented")

	# 5. Slide-lock reload (draws 12 from reserve -> chambers 1, 11 remain in mag)
	var loaded: int = wpn.reload()
	_assert_eq(loaded, 12, "Loaded 12 rounds from reserve")
	_assert_eq(wpn.chamber_loaded, true, "Chamber loaded after slide-lock reload")
	_assert_eq(wpn.mag_rounds, 11, "11 rounds remain in magazine after chambering 1")
	_assert_eq(wpn.current_state, Wpn01Cz75Controller.ActionState.READY, "Weapon READY after reload")

	# 6. Suppressor mount hook attach/detach
	_assert_eq(wpn.get_current_noise_radius_m(), 42.0, "Unsuppressed noise radius 42m")
	_assert_true(wpn.attach_suppressor("att_suppressor_9mm_improvised"), "Attached improvised 9mm suppressor")
	_assert_eq(wpn.get_current_noise_radius_m(), 11.5, "Suppressed noise radius 11.5m")
	_assert_eq(wpn.detach_suppressor(), "att_suppressor_9mm_improvised", "Detached suppressor cleanly")
	_assert_eq(wpn.get_current_noise_radius_m(), 42.0, "Noise radius restored after detach")

	if _failures > 0:
		push_error("WPN-01 tests FAILED (%d failures)." % _failures)
		quit(1)
	else:
		print("ALL WPN-01 CZ-75 TESTS PASSED.")
		quit(0)

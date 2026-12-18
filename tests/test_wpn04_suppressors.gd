extends SceneTree
## Headless unit test suite for WPN-04: Bheki's Finite Suppressors.
## Run with: godot --headless --script res://tests/test_wpn04_suppressors.gd

const SuppressorScript: GDScript = preload("res://scripts/weapons/wpn04_suppressor_system.gd")

var _failures: int = 0
var _passes: int = 0


func _init() -> void:
	_test_compatibility_cz75_vs_tt33()
	_test_mk1_oil_filter_4_shots_and_blowout_on_5()
	_test_mk2_monocore_10_shots_and_blowout_on_11()

	print("[WPN-04 TEST] Passed: %d | Failed: %d" % [_passes, _failures])
	quit(0 if _failures == 0 else 1)


func _assert_true(condition: bool, label: String) -> void:
	if condition:
		_passes += 1
	else:
		_failures += 1
		push_error("[FAIL] " + label)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		_passes += 1
	else:
		_failures += 1
		push_error("[FAIL] %s (actual=%s, expected=%s)" % [label, str(actual), str(expected)])


func _test_compatibility_cz75_vs_tt33() -> void:
	var sup: WPN04SuppressorSystem = SuppressorScript.new()
	sup.load_configuration(WPN04SuppressorSystem.MK1_ID)

	_assert_true(sup.can_attach_to_weapon("cz75"), "CZ-75 should be compatible")
	_assert_true(sup.can_attach_to_weapon("CZ-75"), "CZ-75 case-insensitive should be compatible")
	_assert_true(not sup.can_attach_to_weapon("tt33"), "TT-33 must be rejected")
	_assert_true(not sup.can_attach_to_weapon("TT-33"), "TT-33 case-insensitive must be rejected")
	_assert_true(not sup.can_attach_to_weapon("wpn_tt33"), "wpn_tt33 must be rejected")

	var rejected_res: Dictionary = sup.attach_to_weapon("tt33")
	_assert_eq(rejected_res["attached"], false, "attach_to_weapon('tt33') must return attached=false")
	_assert_true(String(rejected_res["reason"]).length() > 10, "TT-33 rejection must provide mechanical reason")

	var accepted_res: Dictionary = sup.attach_to_weapon("cz75")
	_assert_eq(accepted_res["attached"], true, "attach_to_weapon('cz75') must succeed")
	_assert_eq(sup.attached_weapon_id, "cz75", "attached_weapon_id should be normalized 'cz75'")
	sup.free()


func _test_mk1_oil_filter_4_shots_and_blowout_on_5() -> void:
	var sup: WPN04SuppressorSystem = SuppressorScript.new()
	sup.load_configuration(WPN04SuppressorSystem.MK1_ID)
	sup.attach_to_weapon("cz75")

	_assert_eq(sup.max_shots, 4, "Mk. I max_shots must be 4")
	_assert_eq(sup.remaining_shots, 4, "Mk. I initial remaining_shots must be 4")

	var prev_atten: float = 999.0
	for i: int in range(1, 5):
		var res: Dictionary = sup.register_shot()
		var atten: float = float(res["attenuation_db"])
		_assert_eq(int(res["remaining_shots"]), 4 - i, "Mk. I shot %d remaining_shots" % i)
		_assert_eq(bool(res["is_blown_out"]), false, "Mk. I shot %d must not be blown out" % i)
		_assert_true(atten >= 18.0, "Mk. I shot %d must have heavy acoustic drop (>= 18 dB)" % i)
		_assert_true(atten < prev_atten, "Mk. I attenuation must degrade progressively on shot %d" % i)
		prev_atten = atten

	# Shot 5 triggers degraded baffle blowout
	var blowout_res: Dictionary = sup.register_shot()
	_assert_eq(bool(blowout_res["triggered_blowout"]), true, "Mk. I shot 5 must trigger baffle blowout")
	_assert_eq(bool(blowout_res["is_blown_out"]), true, "Mk. I shot 5 must enter BLOWN_OUT state")
	_assert_eq(int(blowout_res["remaining_shots"]), 0, "Mk. I shot 5 remaining_shots must be 0")
	_assert_true(float(blowout_res["attenuation_db"]) <= 4.0, "Mk. I blowout must drop attenuation drastically")
	_assert_true(float(blowout_res["dispersion_multiplier"]) > 1.2, "Mk. I blowout must apply dispersion penalty")

	# Shot 6 stays blown out without re-triggering blowout event
	var post_res: Dictionary = sup.register_shot()
	_assert_eq(bool(post_res["triggered_blowout"]), false, "Mk. I shot 6 must not re-trigger blowout")
	_assert_eq(bool(post_res["is_blown_out"]), true, "Mk. I shot 6 remains BLOWN_OUT")
	sup.free()


func _test_mk2_monocore_10_shots_and_blowout_on_11() -> void:
	var sup: WPN04SuppressorSystem = SuppressorScript.new()
	sup.load_configuration(WPN04SuppressorSystem.MK2_ID)
	sup.attach_to_weapon("cz75")

	_assert_eq(sup.max_shots, 10, "Mk. II max_shots must be 10")
	_assert_eq(sup.remaining_shots, 10, "Mk. II initial remaining_shots must be 10")

	var prev_atten: float = 999.0
	for i: int in range(1, 11):
		var res: Dictionary = sup.register_shot()
		var atten: float = float(res["attenuation_db"])
		_assert_eq(int(res["remaining_shots"]), 10 - i, "Mk. II shot %d remaining_shots" % i)
		_assert_eq(bool(res["is_blown_out"]), false, "Mk. II shot %d must not be blown out" % i)
		_assert_true(atten >= 20.0, "Mk. II shot %d must maintain strong attenuation (>= 20 dB)" % i)
		_assert_true(atten < prev_atten, "Mk. II attenuation must degrade progressively on shot %d" % i)
		prev_atten = atten

	# Shot 11 triggers baffle failure blowout
	var blowout_res: Dictionary = sup.register_shot()
	_assert_eq(bool(blowout_res["triggered_blowout"]), true, "Mk. II shot 11 must trigger baffle blowout")
	_assert_eq(bool(blowout_res["is_blown_out"]), true, "Mk. II shot 11 must enter BLOWN_OUT state")
	_assert_eq(int(blowout_res["remaining_shots"]), 0, "Mk. II shot 11 remaining_shots must be 0")
	_assert_true(float(blowout_res["attenuation_db"]) <= 5.0, "Mk. II blowout must drop attenuation")
	sup.free()

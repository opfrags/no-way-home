extends SceneTree

## Headless verification test suite for WPN-03 (Scarce Scavenged Drops)
## Run: godot --headless --script res://tests/test_wpn03_scavenged_drops.gd

const CONTROLLER_SCRIPT: Script = preload("res://scripts/weapons/wpn03_scavenged_controller.gd")
const DATA_PATH: String = "res://data/weapons/wpn03_scavenged_drops.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_test_json_schema_and_zero_gun_shops()
	_test_makarov_pm_jam_and_tap_rack()
	_test_sawed_off_db_break_action_and_scarce_reserve()

	print("[WPN-03 TESTS] Passed: %d | Failed: %d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] %s" % label)


func _test_json_schema_and_zero_gun_shops() -> void:
	var file: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
	_assert_true(file != null, "wpn03_scavenged_drops.json opens cleanly")
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	_assert_true(parsed is Dictionary, "JSON parses as Dictionary")
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed as Dictionary
	var policy: Dictionary = data.get("policy", {}) as Dictionary
	_assert_true(policy.get("zero_gun_shops", false) == true, "Zero gun shops policy enforced in JSON")
	_assert_true(str(data.get("setting", "")) == "Harare, Zimbabwe", "Setting locked to Harare, Zimbabwe")

	var weapons: Dictionary = data.get("weapons", {}) as Dictionary
	var makarov: Dictionary = weapons.get("wpn03_makarov_pm", {}) as Dictionary
	var shotgun: Dictionary = weapons.get("wpn03_sawed_off_db", {}) as Dictionary
	_assert_true(int(makarov.get("magazine_capacity", 0)) == 8, "Makarov PM has 8-round mag")
	_assert_true(str(makarov.get("caliber", "")) == "9x18mm Makarov", "Makarov PM caliber is 9x18mm")
	_assert_true(int(shotgun.get("magazine_capacity", 0)) == 2, "Sawed-Off DB has 2-shell chamber")
	_assert_true(int(shotgun.get("max_reserve_ammo", 0)) == 4, "Sawed-Off DB has 4-shell max scarce reserve")
	_assert_true(str(shotgun.get("source_mission_id", "")) == "S05_04", "Sawed-Off DB sourced from S05_04")


func _test_makarov_pm_jam_and_tap_rack() -> void:
	var ctrl: Wpn03ScavengedController = CONTROLLER_SCRIPT.new() as Wpn03ScavengedController
	ctrl.configure_weapon(Wpn03ScavengedController.WeaponType.MAKAROV_PM, 8)
	ctrl.condition = 0.62

	_assert_true(ctrl.ammo_in_weapon == 8, "Makarov starts with 8 rounds chambered/mag")
	var initial_prob: float = ctrl.calculate_makarov_jam_probability()
	_assert_true(initial_prob >= 0.03 and initial_prob <= 0.45, "Makarov jam probability within valid bounds")

	# Clean shot (roll = 0.99 > jam_prob)
	var fired_clean: bool = ctrl.attempt_fire(0.99)
	_assert_true(fired_clean and ctrl.ammo_in_weapon == 7, "Makarov fires cleanly on high roll")
	_assert_true(ctrl.jam_state == Wpn03ScavengedController.JamState.NONE, "No jam on clean shot")
	_assert_true(ctrl.calculate_makarov_jam_probability() > initial_prob, "Fouling increases jam probability")

	# Trigger stovepipe/FTE jam (roll = 0.01 < jam_prob)
	var fired_jam: bool = ctrl.attempt_fire(0.01)
	_assert_true(fired_jam and ctrl.ammo_in_weapon == 6, "Shot fires and triggers extraction stovepipe/FTE")
	_assert_true(ctrl.jam_state == Wpn03ScavengedController.JamState.STOVEPIPE_FTE, "Jam state is STOVEPIPE_FTE")
	_assert_true(not ctrl.can_fire(), "Cannot fire while stovepiped")
	_assert_true(not ctrl.attempt_fire(0.99), "Attempt fire rejected while jammed")

	# Step 1: TAP magazine
	var tap_ok: bool = ctrl.perform_tap_rack_step()
	_assert_true(tap_ok and ctrl.jam_state == Wpn03ScavengedController.JamState.TAP_SEATED, "Tap step seats magazine")
	_assert_true(not ctrl.can_fire(), "Still cannot fire before racking slide")

	# Step 2: RACK slide
	var rack_ok: bool = ctrl.perform_tap_rack_step()
	_assert_true(rack_ok and ctrl.jam_state == Wpn03ScavengedController.JamState.NONE, "Rack step clears stovepipe")
	_assert_true(ctrl.can_fire(), "Weapon ready to fire after Tap-Rack")

	# Zero gun shops check
	var shop_added: int = ctrl.add_scavenged_ammo(8, "harare_gun_shop")
	_assert_true(shop_added == 0, "Shop ammo injection strictly rejected")
	ctrl.free()


func _test_sawed_off_db_break_action_and_scarce_reserve() -> void:
	var ctrl: Wpn03ScavengedController = CONTROLLER_SCRIPT.new() as Wpn03ScavengedController
	ctrl.configure_weapon(Wpn03ScavengedController.WeaponType.SAWED_OFF_DB, 4)

	_assert_true(ctrl.ammo_in_weapon == 2, "Sawed-Off DB starts with 2 shells chambered")
	_assert_true(ctrl.reserve_ammo == 4, "Sawed-Off DB starts with max 4 scarce reserve shells")

	# Enforce hard 4-shell reserve cap even if caller tries adding more
	var extra_added: int = ctrl.add_scavenged_ammo(10, "S05_04_cache")
	_assert_true(extra_added == 0 and ctrl.reserve_ammo == 4, "Reserve hard-capped at 4 shells from S05_04")

	# Break-action blocks firing while open
	_assert_true(ctrl.open_break_action() and ctrl.is_break_open, "Break-action hinge opens")
	_assert_true(not ctrl.can_fire(), "Cannot fire while break-action breech is open")
	_assert_true(ctrl.close_break_action() and not ctrl.is_break_open, "Break-action hinge closes")

	# Fire both barrels
	_assert_true(ctrl.attempt_fire_both_barrels(), "Dual-barrel discharge succeeds")
	_assert_true(ctrl.ammo_in_weapon == 0, "Both chambers empty after dual blast")

	# Reload 2 shells from 4-shell scarce reserve
	var loaded_first: int = ctrl.reload_sawed_off_break_action()
	_assert_true(loaded_first == 2 and ctrl.ammo_in_weapon == 2 and ctrl.reserve_ammo == 2, "Break-action loads 2 shells, 2 left in scarce reserve")

	# Fire 1 shell, reload 1 shell
	_assert_true(ctrl.attempt_fire(), "Single-barrel shot succeeds")
	_assert_true(ctrl.ammo_in_weapon == 1, "One shell remains in second barrel")
	var loaded_second: int = ctrl.reload_sawed_off_break_action()
	_assert_true(loaded_second == 1 and ctrl.ammo_in_weapon == 2 and ctrl.reserve_ammo == 1, "Partial break-action top-up loads 1 shell, 1 left in reserve")
	ctrl.free()

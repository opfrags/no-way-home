extends SceneTree
## Headless regression test for SYS-02 — ZesaGridController.
## Run: godot --headless --path . --script res://tests/test_zesa_grid.gd

const GridScript: Script = preload("res://scripts/systems/zesa_grid_controller.gd")

var _fail: int = 0


class Consumer extends Node:
	var grid_calls: Array = []
	var district_calls: Array = []

	func set_grid_powered(powered: bool) -> void:
		grid_calls.append(powered)

	func set_district_power(district_id: String, powered: bool) -> void:
		district_calls.append([district_id, powered])


func _check(ok: bool, label: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		_fail += 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var grid: Node = GridScript.new() as Node
	grid.name = "ZesaGridController"
	grid.set("auto_tick", false)
	grid.set("seconds_per_game_hour", 600.0)  # 1 real second = 10 game minutes
	root.add_child(grid)

	var streetlight: Consumer = Consumer.new()
	streetlight.name = "StreetlightConsumer"
	streetlight.add_to_group("harare_streetlights")
	root.add_child(streetlight)

	var day_night: Consumer = Consumer.new()
	day_night.name = "DayNightConsumer"
	day_night.add_to_group("harare_day_night_cycle")
	root.add_child(day_night)

	print("=== SYS-02 ZESA Grid Controller tests ===")

	# --- A: scheduled window with a healthy generator ---------------------
	grid.call("register_district", "t_sched", [[10.0, 18.0]], {"id": "genset_a", "capacity_kva": 600.0})
	grid.call("set_time_hours", 9.999)
	_check(grid.call("get_power_source", "t_sched") == "grid" and bool(grid.call("is_powered", "t_sched")), "A0 starts on grid power")

	_advance(grid, 1.0)  # crosses 10:00 -> feeder sheds (drop at ~0.6 s)
	_check(not bool(grid.call("is_powered", "t_sched")), "A1 feeder drops at 10:00 schedule start")
	_check(grid.call("is_blind_spot_active", "t_sched"), "A2 12 s generator switchover blind spot opens")
	_check(bool(grid.call("is_electronic_security_blind", "t_sched")), "A3 electronic security (CCTV/alarms/locks) is blind during switchover")

	_advance(grid, 11.0)
	_check(not bool(grid.call("is_powered", "t_sched")), "A4 still dark ~11.6 s into switchover")
	_check(grid.call("get_blind_spot_remaining", "t_sched") > 0.0, "A5 blind-spot countdown still positive just before 12 s")

	_advance(grid, 1.0)  # total ~12.6 s from feeder drop
	_check(grid.call("get_power_source", "t_sched") == "generator" and bool(grid.call("is_powered", "t_sched")), "A6 generator online right after the 12 s blind spot")
	_check(not bool(grid.call("is_blind_spot_active", "t_sched")), "A7 blind spot closed once generator takes load")
	_check(not bool(grid.call("is_electronic_security_blind", "t_sched")), "A8 electronic security restored on generator")

	# Run to 18:00 (window end) -> grid should come back.
	_advance_until_hour(grid, 18.05)
	_check(grid.call("get_power_source", "t_sched") == "grid" and bool(grid.call("is_powered", "t_sched")), "A9 grid restored at 18:00 schedule end")

	# --- B: contaminated diesel -> 90 s extended blackout -------------------
	grid.call("register_district", "t_diesel", [], {"id": "genset_b"})
	grid.call("sabotage_diesel", "genset_b", true)
	_check(bool(grid.call("is_diesel_contaminated", "genset_b")), "B0 genset diesel marked contaminated")
	grid.call("trigger_zesa_blackout", "t_diesel", 30.0)
	_check(grid.call("is_blind_spot_active", "t_diesel") and not bool(grid.call("is_powered", "t_diesel")), "B1 sabotage blackout opens the 12 s blind spot")

	_advance(grid, 11.9)
	_check(not bool(grid.call("is_powered", "t_diesel")) and grid.call("get_power_source", "t_diesel") == "none", "B2 still dark at 11.9 s")
	_advance(grid, 0.2)  # past 12 s -> genset fails
	_check(grid.call("get_power_source", "t_diesel") == "none", "B3 contaminated genset fails at the end of the blind spot")
	_check(bool(grid.call("is_electronic_security_blind", "t_diesel")), "B4 extended blackout keeps electronic security blind")
	var ext: float = float(grid.call("get_blackout_remaining", "t_diesel"))
	_check(ext > 89.0 and ext <= 90.0, "B5 extended 90 s blackout countdown armed (%.2f s left)" % ext)

	_advance(grid, 60.0)  # 72 s total since drop; manual 30 s elapsed long ago
	_check(not bool(grid.call("is_powered", "t_diesel")), "B6 still dark at ~72 s (past the 30 s manual window)")
	_advance(grid, 29.5)  # ~101.5 s total
	_check(not bool(grid.call("is_powered", "t_diesel")), "B7 still dark at ~101.5 s (9 s switchover + 90 s extended = 102 s)")
	_advance(grid, 1.0)   # ~102.5 s
	_check(bool(grid.call("is_powered", "t_diesel")) and grid.call("get_power_source", "t_diesel") == "bypass", "B8 utility bypass restores power after the 90 s extended blackout")
	_check(not bool(grid.call("is_blind_spot_active", "t_diesel")), "B9 blind spot cleared after bypass restore")

	# Refuel clears the contamination for the next cut.
	grid.call("refuel_genset", "genset_b")
	_check(not bool(grid.call("is_diesel_contaminated", "genset_b")), "B10 refuel_genset clears diesel contamination")

	# --- C: district with no backup generator -------------------------------
	grid.call("register_district", "t_nogen", [])
	grid.call("trigger_zesa_blackout", "t_nogen", 10.0)
	_check(not bool(grid.call("is_powered", "t_nogen")) and bool(grid.call("is_blind_spot_active", "t_nogen")), "C1 no-backup district goes dark immediately")
	_advance(grid, 10.2)
	_check(bool(grid.call("is_powered", "t_nogen")) and grid.call("get_power_source", "t_nogen") == "grid", "C2 no-backup district restored when the blackout duration elapses")
	_check(not bool(grid.call("is_blind_spot_active", "t_nogen")), "C3 blind spot cleared on restore")

	# --- D: schedule window that wraps midnight -----------------------------
	grid.call("register_district", "t_wrap", [[22.0, 2.0]])
	grid.call("set_time_hours", 21.999)
	_advance(grid, 1.0)  # cross 22:00
	_check(not bool(grid.call("is_powered", "t_wrap")), "D1 wrap-around schedule (22:00-02:00) sheds at 22:00")
	_advance_until_hour(grid, 2.1)
	_check(bool(grid.call("is_powered", "t_wrap")), "D2 wrap-around schedule restores after 02:00")

	# --- E: consumer hooks ---------------------------------------------------
	# streetlight / day-night consumers were notified by the earlier transitions.
	_check(streetlight.grid_calls.size() >= 2 and streetlight.grid_calls.has(false) and streetlight.grid_calls.has(true), "E1 harare_streetlights group set_grid_powered() called on outages/restores (%d calls)" % streetlight.grid_calls.size())
	var saw_cbd: bool = false
	var saw_off: bool = false
	for c: Variant in day_night.district_calls:
		if (c as Array)[0] == "t_sched":
			saw_cbd = true
			if not bool((c as Array)[1]):
				saw_off = true
	_check(saw_cbd and saw_off, "E2 HarareDayNightCycle-style consumer got set_district_power(district, powered)")

	# Registering the same district twice must not crash; unknown districts are safe.
	_check(bool(grid.call("is_powered", "does_not_exist")), "E3 unknown district reports grid power (no crash)")
	grid.call("trigger_zesa_blackout", "does_not_exist", 5.0)
	_check(grid.call("get_state_snapshot", "does_not_exist").is_empty(), "E4 unknown district snapshot is empty (no crash)")

	print("SYS02_ZESA_GRID_TEST_%s (%d failed)" % ["OK" if _fail == 0 else "FAIL", _fail])
	quit(0 if _fail == 0 else 1)


func _advance(grid: Node, seconds: float) -> void:
	var step: float = 0.05
	var left: float = seconds
	while left > 0.0:
		var d: float = minf(step, left)
		grid.call("advance", d)
		left -= d


func _advance_until_hour(grid: Node, target_h: float) -> void:
	# Wrap-aware: advance until the clock next reaches target_h (handles midnight rollover).
	var remaining_h: float = fposmod(target_h - float(grid.get("time_hours")), 24.0)
	var total_s: float = remaining_h * float(grid.get("seconds_per_game_hour"))
	_advance(grid, total_s)

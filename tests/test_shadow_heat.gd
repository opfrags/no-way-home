extends SceneTree
## Headless regression test for SYS-03 — ShadowHeatDirector (4-tier shadow heat).
## Run: godot --headless --path . --script res://tests/test_shadow_heat.gd

const DirectorScript: Script = preload("res://scripts/systems/shadow_heat_director.gd")
const ZesaScript: Script = preload("res://scripts/systems/zesa_grid_controller.gd")

var _fail: int = 0
var _events: Array = []


func _check(ok: bool, label: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		_fail += 1


func _on_tier_changed(prev: int, new_tier: int, reason: String) -> void:
	_events.append(["tier", prev, new_tier, reason])


func _on_boxin(center: Vector3, radius: float) -> void:
	_events.append(["boxin", center, radius])


func _on_sweep(squad: String, target: Vector3) -> void:
	_events.append(["sweep", squad])


func _on_blackout(duration: float) -> void:
	_events.append(["blackout", duration])


func _count(kind: String) -> int:
	var n: int = 0
	for e: Array in _events:
		if e[0] == kind:
			n += 1
	return n


func _advance(d: Node, seconds: float, step: float = 0.05) -> void:
	var left: float = seconds
	while left > 0.0:
		var s: float = minf(step, left)
		d.call("advance", s)
		left -= s


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var dir: Node = DirectorScript.new() as Node
	dir.name = "ShadowHeatDirector"
	dir.set("auto_tick", false)
	dir.set("debug_keys", true)
	dir.connect("tier_changed", Callable(self, "_on_tier_changed"))
	dir.connect("boxin_requested", Callable(self, "_on_boxin"))
	dir.connect("sweep_dispatched", Callable(self, "_on_sweep"))
	dir.connect("citywide_blackout_requested", Callable(self, "_on_blackout"))
	root.add_child(dir)

	var zesa: Node = ZesaScript.new() as Node
	zesa.name = "ZesaGridController"
	zesa.set("auto_tick", false)
	root.add_child(zesa)
	zesa.call("register_district", "cbd_core", [], {"id": "cbd_genset_01"})
	dir.call("register_spotter", "corner_1", Vector3(0, 0, 0))
	dir.call("register_spotter", "corner_2", Vector3(500, 0, 0))
	dir.call("set_zesa_controller", zesa)

	print("=== SYS-03 Shadow Heat Director tests ===")

	# --- clean start ---------------------------------------------------------
	_check(int(dir.call("get_tier")) == 0 and str(dir.call("get_tier_name")) == "CLEAR", "A0 starts CLEAR")
	_check(not bool(dir.call("is_boxin_active")) and not bool(dir.call("is_sweep_active")), "A1 no box-in, no sweep, no blackout at start")

	# --- Tier 1: static spotters ---------------------------------------------
	dir.call("add_heat", 20.0, "loud_break_in")
	_check(int(dir.call("get_tier")) == 0, "B1 tier does not jump instantly on heat (needs escalation_delay)")
	_advance(dir, 2.0)
	_check(int(dir.call("get_tier")) == 0, "B2 still CLEAR at 2.0 s (< 2.5 s escalation delay)")
	_advance(dir, 0.7)
	_check(int(dir.call("get_tier")) == 1 and str(dir.call("get_tier_name")) == "STATIC_SPOTTERS", "B3 Tier 1 STATIC_SPOTTERS after sustained 2.5 s")
	var sp: Dictionary = dir.call("get_active_spotters")
	_check(sp.size() == 2, "B4 Tier 1 activates the two static spotters")

	# spotter sighting inside and outside range
	var heat_before: float = float(dir.get("heat"))
	var hit_far: bool = bool(dir.call("report_spotter_sighting", "corner_2", Vector3(0, 0, 0)))
	_check(not hit_far and is_equal_approx(float(dir.get("heat")), heat_before), "B5 sighting outside spotter range adds no heat")
	var hit_near: bool = bool(dir.call("report_spotter_sighting", "corner_1", Vector3(3, 0, 4)))
	_check(hit_near and float(dir.get("heat")) > heat_before, "B6 sighting inside range adds spotter heat")

	# --- one tier at a time, never skipping -----------------------------------
	dir.call("set_player_seen", true, Vector3(5, 0, 5))
	dir.call("add_heat", 80.0, "mass_carnage")
	_check(float(dir.get("heat")) == 100.0, "C1 heat clamps at 100")
	_advance(dir, 2.6)
	_check(int(dir.call("get_tier")) == 2, "C2 Tier 2 SILENT_ZRP_BOXIN (one step only, does not skip to tier 4)")
	_check(_count("boxin") == 1 and bool(dir.call("is_boxin_active")), "C3 box-in ring requested once (no sirens, no chase)")
	var boxin_ev: Array = []
	for e: Array in _events:
		if e[0] == "boxin":
			boxin_ev = e
	_check(boxin_ev.size() == 3 and float(boxin_ev[2]) == 120.0, "C4 box-in radius = 120 m around last known position")

	_advance(dir, 2.6)
	_check(int(dir.call("get_tier")) == 3 and str(dir.call("get_tier_name")) == "VIPERS_SWEEP", "C5 Tier 3 VIPER'S SWEEP dispatched")
	_check(_count("sweep") == 1 and bool(dir.call("is_sweep_active")), "C6 sweep signal emitted with squad id")
	_check(bool(dir.call("is_air_gap_required")), "C7 Air-Gap Mode is required at Tier 3")
	_check(bool(dir.get("rf_trace_active")), "C8 RF trace is active while Air-Gap Mode is off")
	dir.call("set_air_gap_mode", true)
	_check(not bool(dir.get("rf_trace_active")), "C9 Air-Gap Mode kills the RF trace")
	dir.call("set_air_gap_mode", false)
	_check(bool(dir.get("rf_trace_active")), "C10 turning Air-Gap off re-enables the trace")

	# --- Tier 4: citywide blackout through ZesaGridController ----------------
	var power_before: bool = bool(zesa.call("is_powered", "cbd_core"))
	_check(power_before, "D0 CBD grid is powered before Tier 4")
	_advance(dir, 2.6)
	_check(int(dir.call("get_tier")) == 4 and str(dir.call("get_tier_name")) == "CITYWIDE_BLACKOUT", "D1 Tier 4 CITYWIDE BLACKOUT reached")
	_check(_count("blackout") == 1 and bool(dir.call("is_citywide_blackout_active")), "D2 citywide_blackout_requested emitted")
	_check(not bool(zesa.call("is_powered", "cbd_core")), "D3 ZesaGridController tripped the CBD feeder (power off)")
	_check(bool(zesa.call("is_blind_spot_active", "cbd_core")), "D4 12 s generator blind spot opens from the Tier 4 blackout")
	var snap: Dictionary = zesa.call("get_state_snapshot", "cbd_core")
	_check(str(snap.get("blackout_reason", "")) == "shadow_heat_tier4", "D5 blackout reason = shadow_heat_tier4")

	# --- decay and de-escalation ----------------------------------------------
	var h0: float = float(dir.get("heat"))
	_advance(dir, 2.0)
	_check(is_equal_approx(float(dir.get("heat")), h0), "E1 heat does not decay while the player is observed")
	dir.call("set_player_seen", false)
	_advance(dir, 1.0)
	_check(float(dir.get("heat")) < h0, "E2 heat decays while unseen")

	_advance(dir, 40.0)  # 1.5/s * 40 s = 60 -> heat 40 -> below 90-6 for 4 s, 65-6... steps down
	_check(int(dir.call("get_tier")) <= 2, "E3 tiers step down as heat decays (tier <= 2 after 40 s unseen)")
	_check(not bool(dir.call("is_sweep_active")) and not bool(dir.call("is_citywide_blackout_active")), "E4 sweep/blackout flags cleared on de-escalation")

	# --- clear resets to CLEAR -------------------------------------------------
	dir.call("clear_heat", "test_clear")
	_check(float(dir.get("heat")) == 0.0 and int(dir.call("get_tier")) == 0, "F1 clear_heat resets heat and tier to CLEAR")
	_check(str(dir.call("get_tier_display_name")) == "Clear", "F2 display name for CLEAR")

	# --- snapshot completeness -------------------------------------------------
	var s2: Dictionary = dir.call("get_state_snapshot")
	for k: String in ["heat", "tier", "tier_name", "player_seen", "air_gap_mode", "air_gap_required", "rf_trace_active", "boxin_active", "boxin_center", "sweep_active", "citywide_blackout_active", "spotter_count"]:
		if not s2.has(k):
			_check(false, "G1 snapshot key " + k)
			break
	_check(s2.has("spotter_count") and s2.size() >= 12, "G1 state snapshot exposes all HUD/mission fields")

	print("SYS03_SHADOW_HEAT_TEST_%s (%d failed)" % ["OK" if _fail == 0 else "FAIL", _fail])
	quit(0 if _fail == 0 else 1)

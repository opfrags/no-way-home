extends SceneTree
## Smoke test: SYS-03 ShadowHeatDirector is mounted by the LIVE V13 main scene
## (scenes/v5/v5_harare_cbd_test.tscn), escalates through all four tiers and
## its Tier 4 citywide blackout trips the mounted SYS-02 ZesaGridController.
## Run: godot --headless --path . --script res://tests/test_sys03_live_scene.gd

var _fail: int = 0


func _check(ok: bool, label: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		_fail += 1


func _initialize() -> void:
	call_deferred("_run")


func _advance(d: Node, seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		d.call("advance", 0.05)
		left -= 0.05


func _run() -> void:
	var ms: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	var packed: PackedScene = load(ms) as PackedScene
	_check(packed != null, "live V13 main scene loads (" + ms + ")")
	if packed == null:
		quit(1)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 30:
		await physics_frame

	var heat: Node = scene.find_child("ShadowHeatDirector", true, false)
	var zesa: Node = scene.find_child("ZesaGridController", true, false)
	_check(heat != null, "ShadowHeatDirector mounted by the live loader")
	_check(zesa != null, "ZesaGridController mounted by the live loader")
	if heat == null or zesa == null:
		print("SYS03_LIVE_SCENE_FAIL")
		quit(1)
		return
	_check(int(heat.call("get_tier")) == 0 and str(heat.call("get_tier_name")) == "CLEAR", "starts CLEAR")
	_check(bool(heat.get("debug_keys")), "debug keys B/Y enabled in live scene")
	_check(zesa.call("get_registered_districts").has("cbd_core"), "SYS-02 CBD district registered")
	_check((heat.get("_spotters") as Dictionary).size() == 4, "spotter roster seeded at four CBD corners (dormant while CLEAR)")

	heat.set("auto_tick", false)
	heat.call("set_player_seen", true, Vector3(-280, 0, -300))
	heat.call("add_heat", 100.0, "live_smoke")

	_advance(heat, 2.6)
	_check(int(heat.call("get_tier")) == 1, "Tier 1 STATIC_SPOTTERS entered")
	_check((heat.call("get_active_spotters") as Dictionary).size() == 4, "four static spotters active at Tier 1")
	_advance(heat, 2.6)
	_check(int(heat.call("get_tier")) == 2 and bool(heat.call("is_boxin_active")), "Tier 2 SILENT_ZRP_BOXIN entered (box-in active)")
	_advance(heat, 2.6)
	_check(int(heat.call("get_tier")) == 3 and bool(heat.call("is_sweep_active")), "Tier 3 VIPER'S SWEEP entered")
	_check(bool(heat.call("is_air_gap_required")) and bool(heat.get("rf_trace_active")), "Tier 3 requires Air-Gap Mode; RF trace active until air-gap on")
	heat.call("set_air_gap_mode", true)
	_check(not bool(heat.get("rf_trace_active")), "Air-Gap Mode stops RF trace")
	_check(bool(zesa.call("is_powered", "cbd_core")), "grid still up before Tier 4")
	_advance(heat, 2.6)
	_check(int(heat.call("get_tier")) == 4 and bool(heat.call("is_citywide_blackout_active")), "Tier 4 CITYWIDE BLACKOUT entered")
	_check(not bool(zesa.call("is_powered", "cbd_core")), "Tier 4 tripped the SYS-02 CBD feeder")
	_check(str((zesa.call("get_state_snapshot", "cbd_core") as Dictionary).get("blackout_reason", "")) == "shadow_heat_tier4", "blackout reason = shadow_heat_tier4")

	heat.call("set_player_seen", false)
	heat.call("clear_heat", "smoke_done")
	_check(int(heat.call("get_tier")) == 0, "clear_heat returns to CLEAR")

	print("SYS03_LIVE_SCENE_%s (%d failed)" % ["OK" if _fail == 0 else "FAIL", _fail])
	quit(0 if _fail == 0 else 1)

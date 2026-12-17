extends SceneTree
## Smoke test: SYS-02 ZesaGridController is mounted by the LIVE V13 main scene
## (scenes/v5/v5_harare_cbd_test.tscn) and its 12 s blind spot / 90 s extended
## blackout work there.
## Run: godot --headless --path . --script res://tests/test_sys02_live_scene.gd

var _fail: int = 0


func _check(ok: bool, label: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		_fail += 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var ms: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	print("main_scene=", ms)
	_check(ms.ends_with("scenes/v5/v5_harare_cbd_test.tscn"), "main_scene is the live V13 scene (v5_harare_cbd_test.tscn)")
	var packed: PackedScene = load(ms) as PackedScene
	_check(packed != null, "live main scene loads")
	if packed == null:
		quit(1)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 30:
		await physics_frame

	var zesa: Node = scene.find_child("ZesaGridController", true, false)
	_check(zesa != null, "ZesaGridController mounted by the live loader")
	if zesa == null:
		print("SYS02_LIVE_SCENE_FAIL")
		quit(1)
		return
	_check(str(zesa.call("get_power_source", "cbd_core")) == "grid", "cbd_core starts on grid")
	_check(bool(zesa.get("debug_keys")), "debug keys Z/X enabled in live scene")

	zesa.set("auto_tick", false)
	zesa.call("trigger_zesa_blackout", "cbd_core", 45.0)
	_check(not bool(zesa.call("is_powered", "cbd_core")), "feeder trip drops power")
	_check(bool(zesa.call("is_blind_spot_active", "cbd_core")), "12 s generator switchover blind spot opens")

	var t: float = 0.0
	while t < 11.7:
		zesa.call("advance", 0.05)
		t += 0.05
	_check(not bool(zesa.call("is_powered", "cbd_core")), "still dark at 11.7 s")
	while t < 12.2:
		zesa.call("advance", 0.05)
		t += 0.05
	_check(str(zesa.call("get_power_source", "cbd_core")) == "generator" and bool(zesa.call("is_powered", "cbd_core")), "generator online after exactly 12 s")
	_check(not bool(zesa.call("is_blind_spot_active", "cbd_core")), "blind spot closes on generator pickup")

	# diesel sabotage -> 90 s extended blackout
	zesa.call("sabotage_feeder", "cbd_core", 20.0)
	_check(not bool(zesa.call("is_powered", "cbd_core")), "sabotage_feeder cuts the feeder")
	t = 0.0
	while t < 12.2:
		zesa.call("advance", 0.05)
		t += 0.05
	_check(str(zesa.call("get_power_source", "cbd_core")) == "none", "contaminated genset fails at end of blind spot")
	_check(float(zesa.call("get_blackout_remaining", "cbd_core")) > 89.0, "90 s extended blackout armed")
	t = 0.0
	while t < 90.2:
		zesa.call("advance", 0.05)
		t += 0.05
	_check(bool(zesa.call("is_powered", "cbd_core")) and str(zesa.call("get_power_source", "cbd_core")) == "bypass", "utility bypass restores power after 90 s")

	print("SYS02_LIVE_SCENE_%s (%d failed)" % ["OK" if _fail == 0 else "FAIL", _fail])
	quit(0 if _fail == 0 else 1)

extends SceneTree
## Headless smoke test for the playable V5 entry scene (scenes/v5/v5_harare_cbd.tscn).
## Verifies: scene boots, player exists with camera + capsule, player falls to the
## ground instead of through it, W moves the player, the stray stand-in actor is
## hidden, and Mission 01 tracks the real player.

var _fail: int = 0

func _check(ok: bool, label: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		_fail += 1


func _initialize() -> void:
	call_deferred("_run")


func _press(keycode: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = down
	Input.parse_input_event(ev)


func _run() -> void:
	var main_scene: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	print("main_scene = ", main_scene)
	_check(main_scene.ends_with("v5_harare_cbd.tscn"), "project main scene is the V5 playable scene")

	var packed: PackedScene = load(main_scene) as PackedScene
	_check(packed != null, "main scene loads")
	if packed == null:
		quit(1)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 20:
		await physics_frame

	var showcase: Node = scene.get_node_or_null("V5CBDShowcase")
	_check(showcase != null, "showcase mounted")
	var player: CharacterBody3D = scene.get_node_or_null("Player") as CharacterBody3D
	_check(player != null, "player spawned")
	if showcase == null or player == null:
		quit(1)
		return

	var summary: Dictionary = showcase.call("get_showcase_summary")
	print("  landmarks loaded: ", summary.get("landmarks_loaded_count", -1), "/", summary.get("landmarks_expected_count", -1), " missing=", summary.get("landmarks_missing", []))
	_check(int(summary.get("landmarks_loaded_count", 0)) == int(summary.get("landmarks_expected_count", 0)), "all 15 CBD landmarks loaded")
	_check(str(summary.get("roads", "")) != "not_found", "roads mounted")
	_check(str(summary.get("traffic", "")) != "not_found", "traffic mounted")
	_check(str(summary.get("pedestrians", "")) != "not_found", "pedestrians mounted")
	_check(str(summary.get("enterables", "")) != "not_found", "enterables mounted")

	var stand_in: Node = showcase.call("get_animation_driver")
	_check(stand_in != null and (not (stand_in is Node3D) or not (stand_in as Node3D).visible), "stray stand-in character is hidden")

	var cam := root.get_viewport().get_camera_3d()
	_check(cam != null and player.is_ancestor_of(cam), "player camera active")
	_check(player.get_node_or_null("AnimationDriver") != null, "player animation driver attached")

	for i in 90:
		await physics_frame
	var p0: Vector3 = player.global_position
	print("  settled pos: ", p0, " on_floor=", player.is_on_floor())
	_check(p0.y > -0.5 and p0.y < 1.0, "player rests on the CBD ground (no fall-through)")
	_check(player.is_on_floor(), "player is on floor")

	_press(KEY_W, true)
	for i in 90:
		await physics_frame
	_press(KEY_W, false)
	var p1: Vector3 = player.global_position
	var moved: float = Vector2(p1.x - p0.x, p1.z - p0.z).length()
	print("  after W: ", p1, " moved=", moved)
	_check(moved > 1.0, "W walks the player (>1 m in 1.5 s)")

	var mission: Node = showcase.call("get_mission_01_node")
	_check(mission != null, "mission 01 present")
	if mission != null:
		_check(mission.get("player_node") == player, "mission 01 tracks the real player")
		print("  objective: ", mission.call("get_objective_text"), " dist=", mission.call("get_distance_to_objective"))

	print("V5_PLAYTEST_%s (%d failed)" % ["OK" if _fail == 0 else "FAIL", _fail])
	quit(0 if _fail == 0 else 1)

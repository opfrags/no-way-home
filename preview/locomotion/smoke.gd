extends SceneTree
const Bridge = preload("res://preview/locomotion/clip_bridge.gd")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var fixture := Node3D.new()
	root.add_child(fixture)
	var player := AnimationPlayer.new()
	fixture.add_child(player)
	var library := AnimationLibrary.new()
	for name in [&"Idle", &"Walk"]:
		var clip := Animation.new()
		var track: int = clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(track, NodePath("."))
		clip.position_track_insert_key(track, 0.0, Vector3.ZERO)
		clip.position_track_insert_key(track, 0.5, Vector3.UP * (0.015 if name == &"Idle" else 0.04))
		clip.position_track_insert_key(track, 1.0, Vector3.ZERO)
		clip.length = 1.0
		clip.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(name, clip)
	player.add_animation_library(&"", library)
	var bridge := Bridge.new()
	var checks: Array[bool] = []
	checks.append(not bridge.apply_ground_speed(0.0))
	checks.append(not bridge.configure(player, &"Idle", &"Missing", 1.1))
	checks.append(bridge.configure(player, &"Idle", &"Walk", 1.1))
	checks.append(bridge.apply_ground_speed(0.0) and player.current_animation == &"Idle")
	checks.append(bridge.apply_ground_speed(1.1) and player.current_animation == &"Walk" and is_equal_approx(player.speed_scale, 1.0))
	player.advance(0.2)
	player.seek(0.5, true, true)
	checks.append(absf(fixture.position.y - 0.04) < 0.001)
	var position_before: float = player.current_animation_position
	checks.append(bridge.apply_ground_speed(1.32) and is_equal_approx(player.speed_scale, 1.2) and is_equal_approx(player.current_animation_position, position_before))
	checks.append(not bridge.apply_ground_speed(NAN))
	checks.append(bridge.apply_ground_speed(0.0) and player.current_animation == &"Idle" and is_equal_approx(player.speed_scale, 1.0))
	checks.append(not bridge.configure(player, &"Walk", &"Walk", 1.1))
	var passed: int = checks.count(true)
	print("LOCOMOTION_BRIDGE ", passed, "/", checks.size(), " checks")
	quit(0 if passed == checks.size() else 1)

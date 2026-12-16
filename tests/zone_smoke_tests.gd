extends Node
## =============================================================================
## No Way Home — Zone smoke tests (the Phase 1 acceptance gate)
## -----------------------------------------------------------------------------
## Discovers every zone scene under scenes/zones/** and proves the district is
## really walkable: geometry builds, cells stream, a player spawns on tarmac,
## walks, and every declared enterable building can be entered and left in both
## solo and co-op style (teleport + interior streaming both ways).
##
## Run (headless, no GPU):
##   godot --headless --path . res://tests/zone_smoke_tests.tscn
## Exit code 0 = every zone passed, 1 = at least one failure.
##
## Zone agents: this file is shared infrastructure — do not edit it to make your
## zone pass; fix the zone.
## =============================================================================

var checks: int = 0
var failures: int = 0
var player_scene: PackedScene


func _ready() -> void:
	player_scene = load("res://scenes/player/player.tscn") as PackedScene
	var scenes: Array = []
	_collect("res://scenes/zones", scenes)
	scenes.sort()
	if scenes.is_empty():
		print("no zone scenes found yet")
		get_tree().quit(0)
		return
	for path: String in scenes:
		await _test_zone(path)
	print("\n%d checks, %d failures" % [checks, failures])
	print("ALL PASS" if failures == 0 else "FAILURES")
	get_tree().quit(0 if failures == 0 else 1)


func _collect(dir_path: String, out: Array) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if entry.begins_with("."):
			entry = dir.get_next()
			continue
		var full: String = dir_path + "/" + entry
		if dir.current_is_dir():
			_collect(full, out)
		elif entry.ends_with(".tscn") and not entry.contains("interior"):
			out.append(full)
		entry = dir.get_next()
	dir.list_dir_end()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL ", label)
	else:
		print("PASS ", label)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _test_zone(path: String) -> void:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		_check(false, path + " loads")
		return
	var zone: Node = packed.instantiate()
	add_child(zone)
	await _frames(3)
	if not (zone is ZoneRoot):
		# Frontage / prop scenes are not zones; just prove they instantiate.
		_check(zone != null, path + " instantiates")
		zone.queue_free()
		await _frames(2)
		return

	var zr: ZoneRoot = zone as ZoneRoot
	var tag: String = zr.zone_display_name if zr.zone_display_name != "" else path.get_file()
	var stats: Dictionary = zr.stats
	_check(int(stats.get("roads", 0)) + int(stats.get("buildings", 0)) > 0, tag + ": geometry built")
	_check(int(stats.get("cells", 0)) > 0, tag + ": streaming cells exist")
	_check(zr.data_file != "" and FileAccess.file_exists(zr.data_file), tag + ": OSM data present")

	var player: CharacterBody3D = player_scene.instantiate()
	add_child(player)
	var spawn: Vector3 = ZoneBuilder.street_spawn(zr, Vector3.ZERO)
	player.global_position = zr.global_position + spawn + Vector3(0.0, 1.0, 0.0)
	await _frames(60)
	_check(player.is_on_floor(), tag + ": player stands on the street")

	var before: Vector3 = player.global_position
	Input.action_press("p1_move_forward")
	await _frames(90)
	Input.action_release("p1_move_forward")
	await _frames(10)
	var moved: float = before.distance_to(player.global_position)
	_check(moved > 2.0, tag + ": player walks (%.1f m)" % moved)

	# Every declared enterable must work in both directions.
	for holder_v: Variant in zr.doorways:
		var holder: Node3D = holder_v as Node3D
		var door_out: Doorway = holder.get_node_or_null("DoorOutside") as Doorway
		var door_in: Doorway = holder.get_node_or_null("DoorInside") as Doorway
		var iz: InteriorZone = holder.get_node_or_null("Zone") as InteriorZone
		var label: String = tag + "/" + holder.name
		_check(door_out != null and door_out.destination != null, label + ": outward door wired")
		_check(door_in != null and door_in.destination != null, label + ": return door wired")
		if door_out == null or door_out.destination == null or iz == null:
			continue
		player.global_position = door_out.global_position
		await _frames(5)
		_check(door_out.can_interact(player), label + ": usable from the street")
		door_out.interact(player)
		await _frames(5)
		_check(iz.is_loaded(), label + ": interior streamed in")
		_check(player.global_position.distance_to(iz.global_position) < 12.0, label + ": player is inside")
		_check(iz.occupants.size() == 1, label + ": occupant counted")
		if door_in != null and door_in.destination != null:
			door_in.interact(player)
			await _frames(5)
			_check(not iz.is_loaded(), label + ": interior released on exit")

	_check(zr.doorways.size() >= zr.enterable_names.size() or zr.enterable_names.is_empty(),
		tag + ": enterables matched OSM names")

	player.queue_free()
	zone.queue_free()
	await _frames(5)

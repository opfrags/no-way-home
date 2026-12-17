extends Node3D
## =============================================================================
## No Way Home (V5) — Playable Harare CBD entry point (press F5).
## -----------------------------------------------------------------------------
## The V5 scripts shipped without any scene, so F5 kept launching the old Phase 1
## greybox. This root mounts the V5 CBD showcase (lighting, ground, roads,
## architecture, traffic, pedestrians, landmarks, enterables), spawns a
## V5PlayerController on the First Street sidewalk, and hands that player to
## Mission 01 so the objective beacons track the person actually playing.
## =============================================================================

const LOADER_SCRIPT: Script = preload("res://scripts/v5/v5_cbd_showcase_loader.gd")
const PLAYER_SCRIPT: Script = preload("res://scripts/v5/v5_player_controller.gd")
const ZESA_SCRIPT: Script = preload("res://scripts/systems/zesa_grid_controller.gd")

## SYS-02: CBD load-shedding windows (24h Harare time) + standby genset blind spot.
const CBD_GENSET_ID: String = "cbd_genset_1"
const CBD_ZESA_SCHEDULE: Array = [[22.0, 23.5]]

var showcase: Node3D = null
var player: CharacterBody3D = null


func _ready() -> void:
	# Loader builds the whole CBD synchronously in its own _ready().
	showcase = LOADER_SCRIPT.new() as Node3D
	showcase.name = "V5CBDShowcase"
	add_child(showcase)

	# The loader mounts two preview-only characters at the RBZ spawn: a
	# V5AnimationDriver stand-in and (when a character GLB exists) a raw static
	# "Freya" copy. In the playable scene the player owns its own animated rig,
	# so both would sit frozen/overlapping on the player — hide and stop them.
	for preview_name: String in ["V5AnimationDriver", "Freya"]:
		var preview: Node = showcase.find_child(preview_name, true, false)
		if preview != null and preview != player:
			if preview is Node3D:
				(preview as Node3D).visible = false
			preview.process_mode = Node.PROCESS_MODE_DISABLED

	player = PLAYER_SCRIPT.new() as CharacterBody3D
	player.name = "Player"
	add_child(player)
	# Sidewalk spawn must happen after the node is in the tree (uses global_position).
	player.call("snap_to_clear_sidewalk", 0.0, 0.0)

	# SYS-02: ZESA load-shedding / diesel sabotage controller for the CBD.
	# Press Z to trip the feeder (45 s) or X to sabotage feeder + diesel
	# (12 s generator blind spot, then 90 s extended blackout).
	var zesa: Node = ZESA_SCRIPT.new() as Node
	zesa.name = "ZesaGridController"
	zesa.set("debug_keys", true)
	zesa.set("debug_district", "cbd_core")
	zesa.set("start_time_hours", 21.5)
	add_child(zesa)
	zesa.call("register_district", "cbd_core", CBD_ZESA_SCHEDULE, {"id": CBD_GENSET_ID, "capacity_kva": 600.0})

	# Mission 01 was wired to the stand-in; re-point it at the real player and start.
	var mission: Node = showcase.call("get_mission_01_node")
	if is_instance_valid(mission):
		mission.set("player_node", player)
		if mission.has_method("start_mission"):
			mission.call("start_mission")

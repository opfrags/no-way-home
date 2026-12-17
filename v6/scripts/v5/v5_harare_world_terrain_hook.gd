class_name V5HarareWorldTerrainHook
extends RefCounted
## =============================================================================
## No Way Home (V5) — Terrain Hook for V4HarareWorld
## =============================================================================
## Call `V5HarareWorldTerrainHook.install_into_world(world)` at the end of
## `V4HarareWorld._setup_terrain()` (or after terrain_root is built) to:
##   1. Mask all green veldt/savanna grass out of Harare CBD (X:-900..+900,
##      Z:-700..+900) on every terrain mesh under `terrain_root`, preserving
##      park grass ONLY inside Africa Unity Square (~100m x 100m).
##   2. Instantiate and build V5CBDUrbanGround draped cleanly over
##      `world.get_ground_height(x, z, true)`.
## =============================================================================

const UrbanGroundScript = preload("v5_cbd_urban_ground.gd")


static func install_into_world(world: Node3D) -> Dictionary:
	if not is_instance_valid(world):
		return {"ok": false, "reason": "invalid_world"}

	var terrain_root: Node3D = world.get_node_or_null("TerrainRoot") as Node3D
	if terrain_root == null:
		terrain_root = world

	# 1. Strip green grass from CBD terrain meshes while keeping Africa Unity Square park lawn.
	var masked_meshes: int = UrbanGroundScript.apply_cbd_grass_mask_to_terrain(terrain_root)

	# 2. Mount V5CBDUrbanGround if not already present.
	var existing: Node = terrain_root.get_node_or_null("V5CBDUrbanGround")
	var cbd_ground: Node3D
	if existing is Node3D and existing.has_method("build_cbd_ground"):
		cbd_ground = existing as Node3D
	else:
		cbd_ground = UrbanGroundScript.new() as Node3D
		cbd_ground.name = "V5CBDUrbanGround"
		terrain_root.add_child(cbd_ground)

	var height_fn := Callable(world, "get_ground_height")
	var build_summary: Dictionary = cbd_ground.call("build_cbd_ground", height_fn) as Dictionary
	build_summary["masked_terrain_meshes"] = masked_meshes
	build_summary["ok"] = true
	return build_summary

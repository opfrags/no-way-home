extends Node3D
## =============================================================================
## No Way Home — InteriorZone (enterable-building streaming)
## -----------------------------------------------------------------------------
## The "Enterable Building Standard" from AGENTS.md needs interiors that exist
## only while someone is inside, so a full Harare CBD of shops does not have to
## be resident in memory at once. This node reference-counts occupants and
## instantiates / frees a PackedScene accordingly.
##
## Required node hierarchy:
##   Shop (Node3D, THIS SCRIPT)      # empty transform at the building's origin
##   Doorways elsewhere in the level point at this node via interior_zone.
##
## Exported parameters:
##   interior_scene — PackedScene with the room geometry, lights and collision
##
## Extension notes for other agents:
##   - For co-op splits (one player inside, one on the street) the count simply
##     stays >= 1; nothing here assumes a single occupant.
##   - To stream with ResourceLoader.load_threaded_request, replace _load()'s
##     instantiate() with the threaded poll path and keep the same signals.
## =============================================================================

class_name InteriorZone

signal occupants_changed(count: int)
signal interior_loaded(instance: Node3D)
signal interior_unloaded()

@export var interior_scene: PackedScene

var occupants: Array = []
var _instance: Node3D = null


func is_loaded() -> bool:
	return _instance != null


func get_instance() -> Node3D:
	return _instance


func add_occupant(player: Node) -> void:
	if occupants.has(player):
		return
	occupants.append(player)
	if "current_zone" in player:
		player.current_zone = self
	_load()
	occupants_changed.emit(occupants.size())


func remove_occupant(player: Node) -> void:
	if not occupants.has(player):
		return
	occupants.erase(player)
	if "current_zone" in player and player.current_zone == self:
		player.current_zone = null
	# Last one out frees the interior. Unload is immediate and deterministic so
	# headless tests can assert it; add a delay timer here if pops become visible.
	if occupants.is_empty():
		_unload()
	occupants_changed.emit(occupants.size())


func _load() -> void:
	if _instance != null or interior_scene == null:
		return
	_instance = interior_scene.instantiate() as Node3D
	add_child(_instance)
	interior_loaded.emit(_instance)


func _unload() -> void:
	if _instance == null:
		return
	_instance.queue_free()
	_instance = null
	interior_unloaded.emit()

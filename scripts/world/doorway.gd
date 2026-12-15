extends Interactable
## =============================================================================
## No Way Home — Doorway
## -----------------------------------------------------------------------------
## Two-way threshold between the Harare street grid and a building interior.
## Handles the teleport AND the interior streaming bookkeeping, in both solo
## and co-op (each player is counted separately, so Tariro can stay outside
## while Munashe negotiates in the shop).
##
## Required node hierarchy:
##   ShopDoor_Outside (Area3D, THIS SCRIPT)
##   ├── Collision (CollisionShape3D)   # the door frame volume
##   └── (destination points at a Marker3D placed just inside the room)
##   Place a second Doorway inside pointing back out — they are symmetric,
##   there is no "front" or "back" door type.
##
## Exported parameters (NodePaths, resolved in _ready):
##   destination_path   — Marker3D the player lands on (its yaw becomes facing)
##   interior_zone_path — InteriorZone to enter, or empty when stepping outside
##
## NOTE FOR OTHER AGENTS: these are NodePath exports on purpose. Godot 4.3 does
## not resolve node-typed @exports written into a hand-authored .tscn, so scenes
## built outside the editor must use NodePath + get_node_or_null(). Verified in
## tests/run_core_tests.gd.
##
## Extension notes for other agents:
##   Locked doors: override can_interact() and check mission/keys state.
##   Vehicles must NOT use this — cars stay on the street grid by design.
## =============================================================================

class_name Doorway

@export var destination_path: NodePath
@export var interior_zone_path: NodePath
@export var is_locked: bool = false

var destination: Marker3D = null
var interior_zone: InteriorZone = null


func _ready() -> void:
	destination = get_node_or_null(destination_path) as Marker3D
	interior_zone = get_node_or_null(interior_zone_path) as InteriorZone
	if destination == null:
		push_warning("Doorway '%s' has no destination marker — it cannot be used." % name)
	prompt = "Pinda (enter)" if interior_zone != null else "Buda (exit)"


func can_interact(player: Node) -> bool:
	if is_locked or destination == null:
		return false
	if "driving_vehicle" in player and player.driving_vehicle != null:
		return false        # no driving into Eastgate Market
	return true


func interact(player: Node) -> void:
	if not can_interact(player):
		return

	# Leaving the room this door belongs to? Drop our reference first so the
	# zone can free itself the moment the last player steps out.
	if "current_zone" in player and player.current_zone != null and player.current_zone != interior_zone:
		player.current_zone.remove_occupant(player)

	player.teleport_to(destination.global_position, destination.global_rotation.y)

	if interior_zone != null:
		interior_zone.add_occupant(player)

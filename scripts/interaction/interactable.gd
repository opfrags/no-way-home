extends Area3D
## =============================================================================
## No Way Home — Interactable (base class for every "press E" thing)
## -----------------------------------------------------------------------------
## Anything a player can use — car door, shop doorway, phone on a counter,
## kombi rank tout — subclasses this. The player only ever calls can_interact()
## and interact(), so new verbs never require touching PlayerController.
##
## Required node hierarchy:
##   Something (Area3D, THIS SCRIPT or a subclass)
##   └── Collision (CollisionShape3D)     # defines the usable radius
##   The Area3D must have monitoring ON and sit on a layer the player's
##   InteractionArea mask can see (default layer/mask 1 is fine for blockout).
##
## Exported parameters:
##   prompt — text the HUD shows, e.g. "Enter kombi", "Ndeupi aunoda?"
##
## Extension notes for other agents:
##   Override can_interact() for state gating (locked door, occupied car) and
##   interact() for the effect. Keep prompts in Shona/English per GAME_BRIEF.md.
## =============================================================================

class_name Interactable

@export var prompt: String = "Interact"


func can_interact(_player: Node) -> bool:
	return true


func interact(_player: Node) -> void:
	push_warning("Interactable.interact() not overridden on %s" % name)


func get_prompt(_player: Node) -> String:
	return prompt

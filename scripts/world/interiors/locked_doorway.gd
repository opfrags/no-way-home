extends Doorway
class_name LockedDoorway
## =============================================================================
## No Way Home — LockedDoorway (MAP-10)
## -----------------------------------------------------------------------------
## Extends `Doorway` with mission-key / lockpick / co-op breach gating while
## preserving full NodePath compatibility for hand-authored `.tscn` scenes.
## =============================================================================

signal unlock_attempted(actor: Node, unlocked: bool)

@export var is_locked: bool = true
@export var required_key_id: String = ""
@export var allow_coop_breach: bool = false

func can_interact(actor: Node) -> bool:
	if not is_locked:
		return super.can_interact(actor)
	if required_key_id != "" and actor != null and actor.has_method("has_key"):
		if actor.call("has_key", required_key_id):
			return true
	return allow_coop_breach

func unlock() -> void:
	is_locked = false

func lock() -> void:
	is_locked = true

func interact(actor: Node) -> void:
	if is_locked:
		if can_interact(actor):
			unlock()
			unlock_attempted.emit(actor, true)
		else:
			unlock_attempted.emit(actor, false)
			return
	super.interact(actor)

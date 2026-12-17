extends Node
## =============================================================================
## No Way Home — GameContext (autoload singleton "GameContext")
## -----------------------------------------------------------------------------
## Single source of truth for WHO is being controlled right now.
##
## Why it exists:
##   The campaign is playable solo (character switching between Munashe/Jeremy
##   and Tariro) AND in 2-player local co-op. Every controller in the game asks
##   this node "am I controlled?" instead of hard-coding input, so the same
##   PlayerController scene works in both modes without duplication.
##
## Node hierarchy: none required. Registered as an autoload in project.godot.
##
## Exported parameters (set on the autoload instance or from a boot scene):
##   mode : Mode.SOLO or Mode.LOCAL_COOP
##
## How another agent extends this:
##   - Register any controllable pawn with register_player(slot, node). The node
##     must implement set_controlled(bool) and expose global_position.
##   - Add new modes (e.g. ONLINE_COOP) to the enum and extend is_controlled().
##   - Listen to active_slot_changed to move UI, mission triggers or audio.
## =============================================================================

signal mode_changed(new_mode: int)
signal active_slot_changed(slot: int)
signal player_registered(slot: int, player: Node)
signal player_unregistered(slot: int)

enum Mode { SOLO, LOCAL_COOP }

## Solo = one pawn controlled at a time, Tab switches. Co-op = both pawns live.
var mode: int = Mode.SOLO

## Slot 0 = Player 1 (Munashe / Jeremy), slot 1 = Player 2 (Tariro).
var active_slot: int = 0

# slot(int) -> player node. Dictionary keeps registration order-independent.
var _players: Dictionary = {}


func _ready() -> void:
	# Must keep running while the tree is paused so switching still works from
	# a pause menu during co-op revive / negotiation scenes.
	process_mode = Node.PROCESS_MODE_ALWAYS


func register_player(slot: int, player: Node) -> void:
	_players[slot] = player
	player_registered.emit(slot, player)
	_refresh_control()


func unregister_player(slot: int) -> void:
	if not _players.has(slot):
		return
	_players.erase(slot)
	player_unregistered.emit(slot)
	# Never leave solo mode pointing at a slot that no longer exists.
	if active_slot == slot:
		var remaining := get_registered_slots()
		active_slot = remaining[0] if not remaining.is_empty() else 0
		active_slot_changed.emit(active_slot)
	_refresh_control()


func get_registered_slots() -> Array:
	var slots := _players.keys()
	slots.sort()
	return slots


func get_player(slot: int) -> Node:
	return _players.get(slot, null)


func get_active_player() -> Node:
	return _players.get(active_slot, null)


## True when this slot should read input this frame.
func is_controlled(slot: int) -> bool:
	if not _players.has(slot):
		return false
	if mode == Mode.LOCAL_COOP:
		return true          # both players drive their own pawn
	return slot == active_slot


func set_mode(new_mode: int) -> void:
	if mode == new_mode:
		return
	mode = new_mode
	mode_changed.emit(mode)
	_refresh_control()


## Solo-only character switch. Returns false in co-op (both are already live)
## or when the target slot has no pawn registered yet.
func switch_to_slot(slot: int) -> bool:
	if mode == Mode.LOCAL_COOP:
		return false
	if not _players.has(slot) or slot == active_slot:
		return false
	active_slot = slot
	active_slot_changed.emit(active_slot)
	_refresh_control()
	return true


## Cycles to the next registered pawn — what the Tab key calls.
func switch_to_next() -> bool:
	var slots := get_registered_slots()
	if slots.size() < 2:
		return false
	var idx := slots.find(active_slot)
	var next_slot: int = slots[(idx + 1) % slots.size()]
	return switch_to_slot(next_slot)


func _refresh_control() -> void:
	for slot in _players.keys():
		var player: Node = _players[slot]
		if is_instance_valid(player) and player.has_method("set_controlled"):
			player.set_controlled(is_controlled(slot))

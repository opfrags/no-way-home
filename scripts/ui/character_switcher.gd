extends Node
class_name CharacterSwitcher
## =============================================================================
## No Way Home — CharacterSwitcher (SYS-02)
## Handles instant solo switching between Munashe, Tariro, and Gary plus
## drop-in / drop-out 2-player local co-op mode.
## =============================================================================

signal active_character_changed(character_id: String)
signal coop_mode_changed(is_coop: bool, p1_id: String, p2_id: String)

const ROSTER := ["munashe", "tariro", "gary"]

var active_index: int = 0
var is_coop_active: bool = false
var p1_character: String = "munashe"
var p2_character: String = "tariro"

func get_active_character() -> String:
	return ROSTER[active_index]

func switch_next() -> String:
	if is_coop_active:
		return p1_character
	active_index = (active_index + 1) % ROSTER.size()
	p1_character = ROSTER[active_index]
	active_character_changed.emit(p1_character)
	return p1_character

func set_coop_enabled(enabled: bool, second_character: String = "tariro") -> void:
	is_coop_active = enabled
	p2_character = second_character if second_character != p1_character else ("gary" if p1_character == "tariro" else "tariro")
	coop_mode_changed.emit(is_coop_active, p1_character, p2_character)

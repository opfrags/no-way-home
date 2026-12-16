extends CanvasLayer
class_name PauseMenu
## SYS-22: Pause menu, Forward+ graphics presets, audio sliders & co-op settings.

signal quality_changed(preset: String)
signal split_orientation_changed(vertical_split: bool)

var is_paused: bool = false
var current_quality: String = "HIGH"
var vertical_split: bool = true

func toggle_pause() -> void:
	is_paused = not is_paused
	visible = is_paused
	if get_tree() != null:
		get_tree().paused = is_paused

func set_quality_preset(preset: String) -> void:
	current_quality = preset
	quality_changed.emit(preset)

func set_split_orientation(is_vertical: bool) -> void:
	vertical_split = is_vertical
	split_orientation_changed.emit(vertical_split)

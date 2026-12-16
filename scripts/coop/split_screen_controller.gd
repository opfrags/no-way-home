extends Control
class_name SplitScreenController
## SYS-20: Toggles between solo fullscreen and 2-player local co-op SubViewports.

@onready var p1_container: SubViewportContainer = $Layout/P1Container
@onready var p2_container: SubViewportContainer = $Layout/P2Container
@onready var layout: BoxContainer = $Layout

func set_coop_active(active: bool, vertical_split: bool = true) -> void:
	if layout != null:
		layout.vertical = not vertical_split
	if p2_container != null:
		p2_container.visible = active

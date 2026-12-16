extends Node
class_name ZRPHeatManager
## =============================================================================
## No Way Home — ZRPHeatManager (SYS-04)
## 0-5 star Harare ZRP police response & cooldown system.
## =============================================================================

signal heat_level_changed(new_level: int)

@export var cooldown_seconds_per_star: float = 35.0

var heat_level: int = 0
var cooldown_timer: float = 0.0
var in_police_los: bool = false

func _process(delta: float) -> void:
	if heat_level <= 0 or in_police_los:
		return
	cooldown_timer -= delta
	if cooldown_timer <= 0.0:
		set_heat_level(heat_level - 1)

func report_offense(severity: int = 1) -> void:
	set_heat_level(clampi(heat_level + maxi(1, severity), 0, 5))

func set_heat_level(level: int) -> void:
	var clamped := clampi(level, 0, 5)
	if clamped != heat_level:
		heat_level = clamped
		heat_level_changed.emit(heat_level)
	cooldown_timer = cooldown_seconds_per_star if heat_level > 0 else 0.0

extends Node
class_name HealthComponent
## =============================================================================
## No Way Home — HealthComponent (SYS-04)
## Reusable health, armor, downed-state (for 2-player co-op revive), and death.
## =============================================================================

signal health_changed(current: float, maximum: float)
signal downed(actor: Node)
signal revived(actor: Node)
signal died(actor: Node)

@export var max_health: float = 100.0
@export var max_armor: float = 50.0
@export var can_be_revived: bool = true

var health: float = 100.0
var armor: float = 0.0
var is_downed: bool = false

func _ready() -> void:
	health = max_health

func apply_damage(amount: float) -> void:
	if amount <= 0.0:
		return
	var remaining := amount
	if armor > 0.0:
		var absorbed := minf(armor, remaining * 0.65)
		armor -= absorbed
		remaining -= absorbed
	health = maxf(0.0, health - remaining)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		if can_be_revived and not is_downed:
			is_downed = true
			downed.emit(get_parent())
		else:
			died.emit(get_parent())

func revive(restore_fraction: float = 0.4) -> void:
	if not is_downed:
		return
	is_downed = false
	health = clampf(max_health * restore_fraction, 10.0, max_health)
	health_changed.emit(health, max_health)
	revived.emit(get_parent())

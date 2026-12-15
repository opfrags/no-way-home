extends Area3D
## =============================================================================
## No Way Home — VehiclePedestrianSensor
## -----------------------------------------------------------------------------
## Cars hurt people, but VehicleWheel3D raycasts must never see a pedestrian.
##
## Why this node exists (measured, not theoretical): Godot 4.3 wheel raycasts
## use the VehicleBody3D's own collision_mask with no separate wheel mask. With
## the player layer in that mask, a driver stepping out next to the car made a
## wheel ray hit their capsule and fired the kombi off at 70 m/s. So vehicles
## collide with world + vehicles only (mask 5), and pedestrians are detected
## here with an Area3D instead.
##
## Required node hierarchy:
##   Kombi (VehicleBody3D) └── PedestrianSensor (Area3D, THIS SCRIPT)
##                            └── Collision (CollisionShape3D around the body)
##   collision_mask must include the player layer (2).
##
## Exported parameters: min_impact_speed — below this it is a nudge, not a hit.
##
## Extension notes for other agents:
##   Hook pedestrian_struck into the combat/health system when it lands; apply
##   damage from `impact_speed` and play the reaction animation on the pawn.
##   Traffic AI reuses the same signal to brake for crowds in Mbare Musika.
## =============================================================================

class_name VehiclePedestrianSensor

signal pedestrian_struck(pedestrian: Node3D, impact_speed: float)

@export var min_impact_speed: float = 2.0

var _vehicle: VehicleBody3D = null


func _ready() -> void:
	_vehicle = get_parent() as VehicleBody3D
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _vehicle == null or not body.is_in_group("players"):
		return
	var impact_speed := _vehicle.linear_velocity.length()
	if impact_speed < min_impact_speed:
		return
	pedestrian_struck.emit(body, impact_speed)

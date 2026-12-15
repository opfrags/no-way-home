extends Interactable
## =============================================================================
## No Way Home — VehicleSeat
## -----------------------------------------------------------------------------
## The driver's door of any Zim vehicle (kombi, Fit, Hilux, Mark X...). Makes a
## parked car enterable and wires the seated player's input prefix into
## zim_vehicle_controller.gd, which is what makes local co-op driving work:
## P2 can drive a kombi while P1 walks beside it.
##
## Required node hierarchy (scenes/vehicles/test_kombi.tscn):
##   Kombi (VehicleBody3D, zim_vehicle_controller.gd)
##   ├── DriverSeat (Area3D, THIS SCRIPT) └── Collision (CollisionShape3D)
##   └── ExitMarker (Marker3D)   # where the driver lands, clear of the wheels
##
## Exported parameters:
##   vehicle_path     — leave empty to auto-detect the VehicleBody3D parent
##   exit_marker_path — safe standing spot; if empty the player drops at the seat
##
## NodePaths (not node-typed exports) because Godot 4.3 only resolves those in
## the editor; hand-authored scenes need get_node_or_null() at _ready().
##
## Extension notes for other agents:
##   Add passenger seats by instancing more VehicleSeat nodes and giving each
##   its own marker; set is_driver=false so they never touch engine_force.
## =============================================================================

class_name VehicleSeat

@export var vehicle_path: NodePath
@export var exit_marker_path: NodePath
@export var is_driver: bool = true

var vehicle: VehicleBody3D = null
var exit_marker: Marker3D = null


func _ready() -> void:
	prompt = "Pinda (enter)"
	vehicle = get_node_or_null(vehicle_path) as VehicleBody3D
	exit_marker = get_node_or_null(exit_marker_path) as Marker3D
	if vehicle == null:
		var parent := get_parent()
		while parent and not (parent is VehicleBody3D):
			parent = parent.get_parent()
		vehicle = parent as VehicleBody3D
	if exit_marker == null:
		push_warning("VehicleSeat '%s' has no exit marker; driver will drop at the seat." % name)


func can_interact(player: Node) -> bool:
	if vehicle == null or not is_driver:
		return false
	if "driving_vehicle" in player and player.driving_vehicle != null:
		return false
	# is_occupied is the same flag the driving physics reads, so a car can never
	# be "entered" twice and have two pawns fighting over engine_force.
	if "is_occupied" in vehicle and vehicle.is_occupied:
		return false
	return true


func interact(player: Node) -> void:
	if not can_interact(player):
		return
	player.enter_vehicle(vehicle, self, exit_marker)

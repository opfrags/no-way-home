# LOC-03: ZoneRoot_Mbare Master District Controller
extends Node3D
class_name MbareZoneController

@export var filler_stripper_path: NodePath = NodePath("FillerStripper")
@export var ambience_rig_path: NodePath = NodePath("AmbienceCrowdRig")
@export var mission_registry_path: NodePath = NodePath("MissionSocketRegistry")
@export var strip_fillers_on_ready: bool = true

var zesa_powered: bool = true

func _ready() -> void:
	add_to_group("loc03_zone_root")
	add_to_group("zesa_grid_listener")
	if strip_fillers_on_ready:
		var stripper := get_node_or_null(filler_stripper_path)
		if stripper and stripper.has_method("strip_legacy_fillers"):
			stripper.strip_legacy_fillers()

func on_zesa_grid_state_changed(powered: bool) -> void:
	zesa_powered = powered
	var rig := get_node_or_null(ambience_rig_path)
	if rig and rig.has_method("set_zesa_state"):
		rig.set_zesa_state(powered)
	for light in get_tree().get_nodes_in_group("mbare_zesa_lights"):
		if light is Light3D:
			(light as Light3D).visible = powered

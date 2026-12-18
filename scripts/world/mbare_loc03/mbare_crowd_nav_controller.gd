# LOC-03: Mbare Crowd-Blend NavMesh & Stealth Cover Controller
extends NavigationRegion3D
class_name MbareCrowdNavController

@export var blend_density_threshold: int = 3
@export var blend_radius_m: float = 2.4

signal crowd_blend_state_changed(is_blended: bool, nearby_vendors: int)

var _last_blended: bool = false

func evaluate_player_crowd_blend(player_pos: Vector3, npc_positions: PackedVector3Array) -> bool:
	var count := 0
	var r_sq := blend_radius_m * blend_radius_m
	for pos in npc_positions:
		if pos.distance_squared_to(player_pos) <= r_sq:
			count += 1
	var blended := count >= blend_density_threshold
	if blended != _last_blended:
		_last_blended = blended
		crowd_blend_state_changed.emit(blended, count)
	return blended

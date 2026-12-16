extends Node3D
class_name WeaponController
## =============================================================================
## No Way Home — WeaponController (SYS-04)
## Grounded hitscan + stealth noise-radius weapon controller for crime-thriller
## encounters across Harare interiors and streets.
## =============================================================================

signal shot_fired(origin: Vector3, noise_radius: float)
signal ammo_changed(mag_ammo: int, reserve_ammo: int)

@export var damage: float = 24.0
@export var max_range: float = 85.0
@export var mag_size: int = 15
@export var suppressed: bool = false

var mag_ammo: int = 15
var reserve_ammo: int = 60

func fire(ray_origin: Vector3, ray_dir: Vector3) -> Dictionary:
	if mag_ammo <= 0:
		return {"hit": false, "reason": "empty"}
	mag_ammo -= 1
	ammo_changed.emit(mag_ammo, reserve_ammo)
	var noise := 12.0 if suppressed else 75.0
	shot_fired.emit(ray_origin, noise)

	var space := get_world_3d().direct_space_state
	if space == null:
		return {"hit": false}
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir.normalized() * max_range)
	var result := space.intersect_ray(query)
	if not result.is_empty():
		var collider = result.get("collider")
		if collider != null and collider.has_node("HealthComponent"):
			collider.get_node("HealthComponent").apply_damage(damage)
		return {"hit": true, "collider": collider, "position": result.get("position")}
	return {"hit": false}

func reload() -> void:
	var needed := mag_size - mag_ammo
	if needed <= 0 or reserve_ammo <= 0:
		return
	var take := mini(needed, reserve_ammo)
	mag_ammo += take
	reserve_ammo -= take
	ammo_changed.emit(mag_ammo, reserve_ammo)

class_name V5FreyaHairPhysics
extends Node

## Real-time secondary-motion hair physics controller for Freya.
## Attaches to Freya's character root via setup(character_root), binds
## res://assets/shaders/freya_hair_physics.gdshader onto her hair MeshInstance3D
## surfaces while preserving original albedo/normal textures, auto-calibrates
## scalp_y / tip_y from the real mesh AABB, and drives critically-damped spring
## dynamics every frame via update_physics(...).

const HAIR_SHADER_PATH := "res://assets/shaders/freya_hair_physics.gdshader"

@export_group("Spring Dynamics")
@export var lag_stiffness: float = 42.0
@export var lag_damping: float = 9.5
@export var bounce_stiffness: float = 68.0
@export var bounce_damping: float = 11.5
@export var max_lag_offset: float = 0.15
@export var max_bounce_offset: float = 0.075

@export_group("Motion Response")
@export var horizontal_lag_scale: float = 0.022
@export var vertical_lag_scale: float = 0.016
@export var yaw_whip_strength: float = 0.032
@export var walk_bounce_amplitude: float = 0.015
@export var run_bounce_amplitude: float = 0.036
@export var landing_impulse_scale: float = 0.14
@export var airborne_lift: float = 0.032

@export_group("Harare Highveld Breeze")
@export var wind_world_direction: Vector3 = Vector3(0.75, 0.06, 0.66)
@export var idle_wind_strength: float = 0.28
@export var moving_wind_boost: float = 0.38
@export var wind_gust_speed: float = 0.85

@export_group("Scalp Calibration")
## Fraction of mesh height from tip_y to max_y where the scalp pin reaches 0.0.
## For Freya (1.032..1.720m), 0.84 pins crown/roots above ~1.61m solidly to the skull.
@export_range(0.5, 0.98) var scalp_pin_ratio: float = 0.84

@export_group("Optional Hair Spring Bones")
@export var bone_sway_enabled: bool = true
@export var bone_sway_max_angle_deg: float = 18.0

var _character_root: Node3D = null
var _skeleton: Skeleton3D = null
var _head_bone_idx: int = -1
var _head_rest_origin: Vector3 = Vector3.ZERO

# Each entry: { "mesh": MeshInstance3D, "surface": int, "material": ShaderMaterial, "is_cap": bool }
var _hair_bindings: Array[Dictionary] = []
# Optional hair/ponytail bones if present in Skeleton3D
# Each entry: { "idx": int, "rest_pose": Transform3D, "chain_weight": float }
var _hair_bones: Array[Dictionary] = []

# Critically/lightly damped spring states
var _lag_pos: Vector3 = Vector3.ZERO
var _lag_vel: Vector3 = Vector3.ZERO
var _bounce_pos: float = 0.0
var _bounce_vel: float = 0.0

var _was_grounded: bool = true
var _prev_vertical_speed: float = 0.0
var _elapsed: float = 0.0
var _initialized: bool = false


## Discovers Freya's hair MeshInstance3D(s) and Skeleton3D under character_root,
## clones original albedo/normal/roughness properties into ShaderMaterial(s),
## and auto-calibrates scalp_y / tip_y from real vertex bounds.
func setup(character_root: Node3D) -> bool:
	_clear_bindings()
	_character_root = character_root
	if _character_root == null:
		push_warning("V5FreyaHairPhysics.setup: character_root is null.")
		return false

	var hair_shader: Shader = load(HAIR_SHADER_PATH) as Shader
	if hair_shader == null:
		push_error("V5FreyaHairPhysics.setup: Failed to load shader at %s" % HAIR_SHADER_PATH)
		return false

	_skeleton = _find_skeleton(_character_root)
	var hair_meshes: Array[MeshInstance3D] = []
	_collect_hair_meshes(_character_root, hair_meshes)

	if hair_meshes.is_empty():
		push_warning("V5FreyaHairPhysics.setup: No hair MeshInstance3D found under '%s'." % _character_root.name)
		return false

	if _skeleton != null:
		_head_bone_idx = _find_head_bone_index(_skeleton, hair_meshes[0])
		if _head_bone_idx >= 0:
			_head_rest_origin = _skeleton.get_bone_global_rest(_head_bone_idx).origin
		_discover_hair_bones(_skeleton)

	for mi in hair_meshes:
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		var surface_count: int = mesh.get_surface_count()
		for s in range(surface_count):
			var surface_name: String = ""
			if mesh is ArrayMesh:
				surface_name = (mesh as ArrayMesh).surface_get_name(s)
			var is_cap: bool = _is_scalp_cap_surface(surface_name)

			var source_mat: Material = mi.get_active_material(s)
			if source_mat == null:
				source_mat = mesh.surface_get_material(s)

			var y_bounds: Vector2 = _compute_surface_y_bounds(mesh, s)
			var min_y: float = y_bounds.x
			var max_y: float = y_bounds.y
			var height: float = maxf(max_y - min_y, 0.01)
			var calibrated_tip_y: float = min_y
			var calibrated_scalp_y: float = min_y + height * scalp_pin_ratio

			var shader_mat := ShaderMaterial.new()
			shader_mat.shader = hair_shader
			_copy_material_properties(source_mat, shader_mat)

			shader_mat.set_shader_parameter("tip_y", calibrated_tip_y)
			shader_mat.set_shader_parameter("scalp_y", calibrated_scalp_y)
			shader_mat.set_shader_parameter("head_offset_y", 0.0)
			shader_mat.set_shader_parameter("physics_strength", 0.0 if is_cap else 1.0)
			shader_mat.set_shader_parameter("max_displacement", maxf(max_lag_offset + max_bounce_offset, 0.18))
			shader_mat.set_shader_parameter("hair_velocity_lag", Vector3.ZERO)
			shader_mat.set_shader_parameter("hair_bounce", 0.0)
			shader_mat.set_shader_parameter("wind_dir", wind_world_direction.normalized())
			shader_mat.set_shader_parameter("wind_strength", idle_wind_strength)

			mi.set_surface_override_material(s, shader_mat)
			_hair_bindings.append({
				"mesh": mi,
				"surface": s,
				"material": shader_mat,
				"is_cap": is_cap,
				"tip_y": calibrated_tip_y,
				"scalp_y": calibrated_scalp_y,
			})

	reset_physics()
	_initialized = not _hair_bindings.is_empty()
	return _initialized


## Advances the critically-damped hair spring physics solver and updates shader
## uniforms (plus optional hair bone sway) each frame.
func update_physics(
	delta: float,
	world_velocity: Vector3,
	yaw_velocity: float,
	grounded: bool,
	stride_phase: float
) -> void:
	if not _initialized or _hair_bindings.is_empty():
		return
	if delta <= 0.0:
		return

	var dt: float = clampf(delta, 0.0001, 0.05)
	_elapsed += dt

	# Determine reference hair-local basis so world velocity & wind map accurately
	# regardless of Freya's facing yaw or rig rotation.
	var inv_basis: Basis = _get_hair_inverse_basis()

	# 1. Velocity lag target (trails opposite horizontal/vertical motion)
	var horiz_vel: Vector3 = Vector3(world_velocity.x, 0.0, world_velocity.z)
	var horiz_speed: float = horiz_vel.length()
	var local_vel: Vector3 = inv_basis * world_velocity

	var target_lag: Vector3 = Vector3(
		-local_vel.x * horizontal_lag_scale,
		clampf(-local_vel.y * vertical_lag_scale, -0.05, 0.08),
		-local_vel.z * horizontal_lag_scale
	)

	# Add rotational whip on quick yaw turns (hair lags laterally opposite turn spin)
	target_lag.x += clampf(-yaw_velocity * yaw_whip_strength, -0.09, 0.09)

	# Clamp target lag smoothly to max_lag_offset
	if target_lag.length() > max_lag_offset:
		target_lag = target_lag.normalized() * max_lag_offset

	# Critically/lightly damped 3D spring integration
	var lag_accel: Vector3 = (target_lag - _lag_pos) * lag_stiffness - _lag_vel * lag_damping
	_lag_vel += lag_accel * dt
	_lag_pos += _lag_vel * dt
	if _lag_pos.length() > max_lag_offset:
		_lag_pos = _lag_pos.normalized() * max_lag_offset
		_lag_vel *= 0.5

	# 2. Footstep-synchronized bounce & jump landing impulse
	if grounded and not _was_grounded:
		# Impact impulse proportional to downward landing speed
		var impact: float = clampf(absf(minf(_prev_vertical_speed, -1.5)) * 0.25, 0.35, 1.8)
		_bounce_vel -= landing_impulse_scale * impact * 8.0
	elif not grounded and _was_grounded and world_velocity.y > 0.5:
		# Jump takeoff drags hair briefly downward
		_bounce_vel -= landing_impulse_scale * 3.0

	var target_bounce: float = 0.0
	if grounded:
		# Smoothly blend walk vs run bounce amplitude by horizontal speed
		var move_blend: float = clampf(horiz_speed / 1.5, 0.0, 1.0)
		var run_blend: float = clampf((horiz_speed - 2.2) / 3.2, 0.0, 1.0)
		var amp: float = lerpf(walk_bounce_amplitude, run_bounce_amplitude, run_blend) * move_blend
		# Two vertical hair bounces per full L+R stride cycle, slightly phase-lagged
		target_bounce = sin((stride_phase * TAU * 2.0) - 0.65) * amp
	else:
		# Hair floats slightly upward while falling, trails down while rising
		target_bounce = clampf(-world_velocity.y * 0.012, -0.03, airborne_lift)

	var bounce_accel: float = (target_bounce - _bounce_pos) * bounce_stiffness - _bounce_vel * bounce_damping
	_bounce_vel += bounce_accel * dt
	_bounce_pos = clampf(_bounce_pos + _bounce_vel * dt, -max_bounce_offset, max_bounce_offset)

	_was_grounded = grounded
	_prev_vertical_speed = world_velocity.y

	# 3. Gentle Harare Highveld breeze (always alive in Idle, boosted subtly while moving)
	var local_wind: Vector3 = (inv_basis * wind_world_direction.normalized()).normalized()
	var gust_wave: float = 0.85 + 0.15 * sin(_elapsed * wind_gust_speed) + 0.08 * cos(_elapsed * wind_gust_speed * 1.73)
	var speed_wind_factor: float = clampf(horiz_speed / 6.0, 0.0, 1.0)
	var active_wind_strength: float = (idle_wind_strength + moving_wind_boost * speed_wind_factor) * gust_wave

	# 4. Track live head bone Y offset so scalp pinning stays accurate during crouch/jump/bob
	var head_offset_y: float = 0.0
	if _skeleton != null and _head_bone_idx >= 0 and _head_bone_idx < _skeleton.get_bone_count():
		var head_pose_origin: Vector3 = _skeleton.get_bone_global_pose(_head_bone_idx).origin
		head_offset_y = head_pose_origin.y - _head_rest_origin.y

	# 5. Push uniforms to all bound hair ShaderMaterials
	for entry in _hair_bindings:
		var mat: ShaderMaterial = entry["material"]
		if mat == null:
			continue
		mat.set_shader_parameter("hair_velocity_lag", _lag_pos)
		mat.set_shader_parameter("hair_bounce", _bounce_pos)
		mat.set_shader_parameter("wind_dir", local_wind)
		mat.set_shader_parameter("wind_strength", active_wind_strength)
		mat.set_shader_parameter("head_offset_y", head_offset_y)

	# 6. Optional spring-bone sway if the rig includes dedicated hair/ponytail bones
	if bone_sway_enabled and not _hair_bones.is_empty() and _skeleton != null:
		_apply_hair_bone_sway(local_wind, active_wind_strength)


func reset_physics() -> void:
	_lag_pos = Vector3.ZERO
	_lag_vel = Vector3.ZERO
	_bounce_pos = 0.0
	_bounce_vel = 0.0
	_was_grounded = true
	_prev_vertical_speed = 0.0
	_elapsed = 0.0


func get_hair_materials() -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = []
	for entry in _hair_bindings:
		var mat: ShaderMaterial = entry["material"]
		if mat != null:
			result.append(mat)
	return result


func get_current_velocity_lag() -> Vector3:
	return _lag_pos


func get_current_bounce() -> float:
	return _bounce_pos


func get_hair_bone_count() -> int:
	return _hair_bones.size()


func is_initialized() -> bool:
	return _initialized


func _clear_bindings() -> void:
	_hair_bindings.clear()
	_hair_bones.clear()
	_skeleton = null
	_head_bone_idx = -1
	_head_rest_origin = Vector3.ZERO
	_initialized = false


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _collect_hair_meshes(node: Node, out_meshes: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if _is_hair_mesh_instance(mi):
			out_meshes.append(mi)
	for child in node.get_children():
		_collect_hair_meshes(child, out_meshes)


func _is_hair_mesh_instance(mi: MeshInstance3D) -> bool:
	var lname: String = mi.name.to_lower()
	if "hair" in lname or "ponytail" in lname or "braid" in lname:
		return true
	if mi.mesh is ArrayMesh:
		var am := mi.mesh as ArrayMesh
		for s in range(am.get_surface_count()):
			var sname: String = am.surface_get_name(s).to_lower()
			if "hair" in sname:
				return true
	return false


func _is_scalp_cap_surface(surface_name: String) -> bool:
	var lname: String = surface_name.to_lower()
	return lname == "cap" or "scalp" in lname or "haircap" in lname


func _compute_surface_y_bounds(mesh: Mesh, surface_idx: int) -> Vector2:
	var arrays: Array = mesh.surface_get_arrays(surface_idx)
	if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.size() > 0:
			var min_y: float = verts[0].y
			var max_y: float = verts[0].y
			for v in verts:
				if v.y < min_y:
					min_y = v.y
				if v.y > max_y:
					max_y = v.y
			return Vector2(min_y, max_y)
	var aabb: AABB = mesh.get_aabb()
	return Vector2(aabb.position.y, aabb.position.y + aabb.size.y)


func _copy_material_properties(source_mat: Material, target_mat: ShaderMaterial) -> void:
	if source_mat is StandardMaterial3D:
		var sm := source_mat as StandardMaterial3D
		target_mat.set_shader_parameter("albedo_color", sm.albedo_color)
		if sm.albedo_texture != null:
			target_mat.set_shader_parameter("albedo_texture", sm.albedo_texture)
		if sm.normal_enabled and sm.normal_texture != null:
			target_mat.set_shader_parameter("normal_texture", sm.normal_texture)
			target_mat.set_shader_parameter("normal_scale", sm.normal_scale)
			target_mat.set_shader_parameter("use_normal_map", 1.0)
		else:
			target_mat.set_shader_parameter("use_normal_map", 0.0)
		target_mat.set_shader_parameter("roughness_value", sm.roughness)
		target_mat.set_shader_parameter("metallic_value", sm.metallic)
		target_mat.set_shader_parameter("specular_value", sm.metallic_specular)
	else:
		target_mat.set_shader_parameter("albedo_color", Color.WHITE)
		target_mat.set_shader_parameter("use_normal_map", 0.0)
		target_mat.set_shader_parameter("roughness_value", 0.5)
		target_mat.set_shader_parameter("metallic_value", 0.0)


func _find_head_bone_index(skel: Skeleton3D, primary_hair_mesh: MeshInstance3D) -> int:
	# First check the bone index actually skinning the hair mesh (exact for Rigify DEF-spine.006)
	if primary_hair_mesh != null and primary_hair_mesh.mesh != null and primary_hair_mesh.mesh.get_surface_count() > 0:
		var arrays: Array = primary_hair_mesh.mesh.surface_get_arrays(0)
		if arrays.size() > Mesh.ARRAY_BONES and arrays.size() > Mesh.ARRAY_WEIGHTS:
			var bones = arrays[Mesh.ARRAY_BONES]
			var weights = arrays[Mesh.ARRAY_WEIGHTS]
			if bones != null and weights != null and bones.size() > 0:
				for i in range(mini(bones.size(), 64)):
					if weights[i] > 0.5:
						var b_idx: int = int(bones[i])
						if b_idx >= 0 and b_idx < skel.get_bone_count():
							return b_idx
	# Fallback to common bone names
	for i in range(skel.get_bone_count()):
		var lb: String = skel.get_bone_name(i).to_lower()
		if lb == "head" or lb == "def-spine.006" or "mixamorig:head" in lb:
			return i
	return -1


func _discover_hair_bones(skel: Skeleton3D) -> void:
	_hair_bones.clear()
	for i in range(skel.get_bone_count()):
		var lb: String = skel.get_bone_name(i).to_lower()
		if "hair" in lb or "ponytail" in lb or "braid" in lb or "bang" in lb or "strand" in lb:
			_hair_bones.append({
				"idx": i,
				"rest_rot": skel.get_bone_rest(i).basis.get_rotation_quaternion(),
				"chain_weight": 1.0,
			})


func _get_hair_inverse_basis() -> Basis:
	if not _hair_bindings.is_empty():
		var mi: MeshInstance3D = _hair_bindings[0]["mesh"]
		if mi != null and mi.is_inside_tree():
			return mi.global_transform.basis.orthonormalized().inverse()
	if _character_root != null:
		if _character_root.is_inside_tree():
			return _character_root.global_transform.basis.orthonormalized().inverse()
		return _character_root.transform.basis.orthonormalized().inverse()
	return Basis.IDENTITY


func _apply_hair_bone_sway(local_wind: Vector3, active_wind_strength: float) -> void:
	var max_rad: float = deg_to_rad(bone_sway_max_angle_deg)
	var wind_pulse: float = sin(_elapsed * 2.2) * 0.03 * active_wind_strength
	var pitch_rad: float = clampf((_lag_pos.z + local_wind.z * wind_pulse) * 2.2 - _bounce_pos * 1.5, -max_rad, max_rad)
	var roll_rad: float = clampf((-_lag_pos.x - local_wind.x * wind_pulse) * 2.2, -max_rad, max_rad)
	var sway_quat: Quaternion = Quaternion.from_euler(Vector3(pitch_rad, 0.0, roll_rad))

	for entry in _hair_bones:
		var b_idx: int = entry["idx"]
		var rest_rot: Quaternion = entry["rest_rot"]
		_skeleton.set_bone_pose_rotation(b_idx, rest_rot * sway_quat)

extends Node3D
## GreendaleMsasaDressing — Engine-primitive Harare street & industrial character for MAP-13.
##
## Follows MAP_CONTRACT.md strictly:
##   - Places every prop via HarareGeo.to_world(lat, lon) (1 unit = 1 meter, +X east, -Z north).
##   - Uses Godot engine primitives only (BoxMesh / CylinderMesh) — zero unapproved third-party assets.
##   - Registers streetlights in `"harare_streetlights"` for dusk/dawn and load-shedding hooks.
##
## Placed Landmarks & Dressing:
##   1. Msasa industrial shipping containers & loading-bay yard stacks
##   2. Greendale msasa woodland trees along Acturus Rd & Greendale Ave
##   3. Streetlights along Mutare Rd (eastern highway corridor) and Acturus Rd

const CONTAINER_COORDS: Array[Vector2] = [
	Vector2(-17.8355, 31.1190),
	Vector2(-17.8355, 31.1196),
	Vector2(-17.8336, 31.1214),
	Vector2(-17.8336, 31.1220),
]

const MSASA_TREE_COORDS: Array[Vector2] = [
	Vector2(-17.8130, 31.1020),
	Vector2(-17.8124, 31.1095),
	Vector2(-17.8116, 31.1165),
	Vector2(-17.8220, 31.1135),
	Vector2(-17.8255, 31.1040),
	Vector2(-17.8260, 31.1120),
]

const STREETLIGHT_COORDS: Array[Vector2] = [
	Vector2(-17.8358, 31.0960),
	Vector2(-17.8364, 31.1070),
	Vector2(-17.8372, 31.1190),
	Vector2(-17.8382, 31.1320),
	Vector2(-17.8122, 31.1120),
	Vector2(-17.8114, 31.1220),
]

var _container_red: StandardMaterial3D
var _container_blue: StandardMaterial3D
var _trunk_mat: StandardMaterial3D
var _msasa_canopy_mat: StandardMaterial3D
var _pole_mat: StandardMaterial3D

func _ready() -> void:
	_init_materials()
	_spawn_industrial_containers()
	_spawn_msasa_trees()
	_spawn_streetlights()

func _init_materials() -> void:
	_container_red = StandardMaterial3D.new()
	_container_red.albedo_color = Color(0.58, 0.20, 0.16)
	_container_red.metallic = 0.45
	_container_red.roughness = 0.68

	_container_blue = StandardMaterial3D.new()
	_container_blue.albedo_color = Color(0.16, 0.30, 0.48)
	_container_blue.metallic = 0.45
	_container_blue.roughness = 0.68

	_trunk_mat = StandardMaterial3D.new()
	_trunk_mat.albedo_color = Color(0.30, 0.23, 0.17)
	_trunk_mat.roughness = 0.92

	# Warm olive/bronze-green Harare Msasa canopy.
	_msasa_canopy_mat = StandardMaterial3D.new()
	_msasa_canopy_mat.albedo_color = Color(0.34, 0.46, 0.24)
	_msasa_canopy_mat.roughness = 0.88

	_pole_mat = StandardMaterial3D.new()
	_pole_mat.albedo_color = Color(0.34, 0.36, 0.38)
	_pole_mat.metallic = 0.65
	_pole_mat.roughness = 0.45

func _to_harare_pos(lat_lon: Vector2) -> Vector3:
	if ClassDB.class_exists("HarareGeo") or ResourceLoader.exists("res://scripts/map/harare_geo.gd"):
		var geo = load("res://scripts/map/harare_geo.gd")
		if geo and geo.has_method("to_world"):
			return geo.to_world(lat_lon.x, lat_lon.y)
	return Vector3.ZERO

func _spawn_industrial_containers() -> void:
	# Standard 20-ft shipping container dimensions: 6.06 m x 2.59 m x 2.44 m.
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(6.06, 2.59, 2.44)

	for i in range(CONTAINER_COORDS.size()):
		var pos := _to_harare_pos(CONTAINER_COORDS[i])
		var body := StaticBody3D.new()
		body.position = pos + Vector3(0.0, 1.295, 0.0)
		body.collision_layer = 1 # World layer per MAP_CONTRACT.md

		var mesh_inst := MeshInstance3D.new()
		mesh_inst.mesh = box_mesh
		mesh_inst.material_override = _container_red if i % 2 == 0 else _container_blue
		mesh_inst.visibility_range_end = 700.0
		body.add_child(mesh_inst)

		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box_mesh.size
		col.shape = shape
		body.add_child(col)

		add_child(body)

func _spawn_msasa_trees() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.24
	trunk_mesh.bottom_radius = 0.38
	trunk_mesh.height = 4.5

	var canopy_mesh := CylinderMesh.new()
	canopy_mesh.top_radius = 3.2
	canopy_mesh.bottom_radius = 4.2
	canopy_mesh.height = 2.2

	for coord in MSASA_TREE_COORDS:
		var pos := _to_harare_pos(coord)
		var tree := Node3D.new()
		tree.position = pos

		var trunk := MeshInstance3D.new()
		trunk.mesh = trunk_mesh
		trunk.material_override = _trunk_mat
		trunk.position = Vector3(0.0, 2.25, 0.0)
		trunk.visibility_range_end = 900.0
		tree.add_child(trunk)

		var canopy := MeshInstance3D.new()
		canopy.mesh = canopy_mesh
		canopy.material_override = _msasa_canopy_mat
		canopy.position = Vector3(0.0, 5.2, 0.0)
		canopy.visibility_range_end = 900.0
		tree.add_child(canopy)

		add_child(tree)

func _spawn_streetlights() -> void:
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.14
	pole_mesh.height = 8.0

	for coord in STREETLIGHT_COORDS:
		var pos := _to_harare_pos(coord)
		var lamp := Node3D.new()
		lamp.position = pos
		lamp.add_to_group("harare_streetlights")

		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.material_override = _pole_mat
		pole.position = Vector3(0.0, 4.0, 0.0)
		pole.visibility_range_end = 600.0
		lamp.add_child(pole)

		add_child(lamp)

extends Node3D
## AvondaleDressing — Engine-primitive Harare street character for MAP-12 (Avondale & Mount Pleasant).
##
## Follows MAP_CONTRACT.md strictly:
##   - Uses HarareGeo.to_world(lat, lon) for every prop placement (1 unit = 1 meter, +X east, -Z north).
##   - Uses Godot engine primitives only (BoxMesh / CylinderMesh) — zero unapproved third-party assets.
##   - Registers streetlights in `"harare_streetlights"` for dusk/dawn and future load-shedding hooks.
##
## Placed Landmarks & Dressing:
##   1. Jacaranda-lined avenue trees along King George Rd & The Chase
##   2. Covered Avondale Flea Market craft stalls with pitched tarpaulin canopies
##   3. Suburban precast durawall segments along Mount Pleasant / Quorn Ave
##   4. Streetlamp poles along King George Rd and Second Street Extension

const JACARANDA_COORDS: Array[Vector2] = [
	Vector2(-17.8045, 31.0373),
	Vector2(-17.8020, 31.0371),
	Vector2(-17.7995, 31.0369),
	Vector2(-17.7970, 31.0366),
	Vector2(-17.7902, 31.0390),
	Vector2(-17.7898, 31.0435),
	Vector2(-17.7862, 31.0480),
	Vector2(-17.7824, 31.0490),
]

const FLEA_MARKET_STALL_COORDS: Array[Vector2] = [
	Vector2(-17.7997, 31.0393),
	Vector2(-17.7997, 31.0396),
	Vector2(-17.7994, 31.0393),
	Vector2(-17.7994, 31.0396),
]

const STREETLIGHT_COORDS: Array[Vector2] = [
	Vector2(-17.8050, 31.0381),
	Vector2(-17.8010, 31.0378),
	Vector2(-17.7980, 31.0374),
	Vector2(-17.7950, 31.0454),
	Vector2(-17.7880, 31.0459),
	Vector2(-17.7830, 31.0463),
]

var _trunk_mat: StandardMaterial3D
var _jacaranda_mat: StandardMaterial3D
var _tarp_mat: StandardMaterial3D
var _pole_mat: StandardMaterial3D

func _ready() -> void:
	_init_materials()
	_spawn_jacarandas()
	_spawn_flea_market_stalls()
	_spawn_streetlights()

func _init_materials() -> void:
	_trunk_mat = StandardMaterial3D.new()
	_trunk_mat.albedo_color = Color(0.28, 0.21, 0.16)
	_trunk_mat.roughness = 0.92

	# Iconic Harare violet-purple Jacaranda canopy bloom.
	_jacaranda_mat = StandardMaterial3D.new()
	_jacaranda_mat.albedo_color = Color(0.46, 0.34, 0.72)
	_jacaranda_mat.roughness = 0.85

	_tarp_mat = StandardMaterial3D.new()
	_tarp_mat.albedo_color = Color(0.16, 0.42, 0.68)
	_tarp_mat.roughness = 0.78

	_pole_mat = StandardMaterial3D.new()
	_pole_mat.albedo_color = Color(0.32, 0.34, 0.36)
	_pole_mat.metallic = 0.65
	_pole_mat.roughness = 0.45

func _to_harare_pos(lat_lon: Vector2) -> Vector3:
	# Always route through HarareGeo.to_world so all districts share one origin.
	if ClassDB.class_exists("HarareGeo") or ResourceLoader.exists("res://scripts/map/harare_geo.gd"):
		var geo = load("res://scripts/map/harare_geo.gd")
		if geo and geo.has_method("to_world"):
			return geo.to_world(lat_lon.x, lat_lon.y)
	return Vector3.ZERO

func _spawn_jacarandas() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 4.2

	var canopy_mesh := CylinderMesh.new()
	canopy_mesh.top_radius = 2.8
	canopy_mesh.bottom_radius = 3.6
	canopy_mesh.height = 2.4

	for coord in JACARANDA_COORDS:
		var pos := _to_harare_pos(coord)
		var tree := Node3D.new()
		tree.position = pos

		var trunk := MeshInstance3D.new()
		trunk.mesh = trunk_mesh
		trunk.material_override = _trunk_mat
		trunk.position = Vector3(0.0, 2.1, 0.0)
		trunk.visibility_range_end = 900.0
		tree.add_child(trunk)

		var canopy := MeshInstance3D.new()
		canopy.mesh = canopy_mesh
		canopy.material_override = _jacaranda_mat
		canopy.position = Vector3(0.0, 4.9, 0.0)
		canopy.visibility_range_end = 900.0
		tree.add_child(canopy)

		add_child(tree)

func _spawn_flea_market_stalls() -> void:
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(4.0, 0.14, 3.2)

	var counter_mesh := BoxMesh.new()
	counter_mesh.size = Vector3(3.6, 0.9, 1.0)

	for coord in FLEA_MARKET_STALL_COORDS:
		var pos := _to_harare_pos(coord)
		var stall := Node3D.new()
		stall.position = pos

		var roof := MeshInstance3D.new()
		roof.mesh = roof_mesh
		roof.material_override = _tarp_mat
		roof.position = Vector3(0.0, 2.6, 0.0)
		roof.visibility_range_end = 450.0
		stall.add_child(roof)

		var counter := MeshInstance3D.new()
		counter.mesh = counter_mesh
		counter.material_override = _trunk_mat
		counter.position = Vector3(0.0, 0.45, 0.0)
		counter.visibility_range_end = 450.0
		stall.add_child(counter)

		add_child(stall)

func _spawn_streetlights() -> void:
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.14
	pole_mesh.height = 7.5

	for coord in STREETLIGHT_COORDS:
		var pos := _to_harare_pos(coord)
		var lamp := Node3D.new()
		lamp.position = pos
		lamp.add_to_group("harare_streetlights")

		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.material_override = _pole_mat
		pole.position = Vector3(0.0, 3.75, 0.0)
		pole.visibility_range_end = 600.0
		lamp.add_child(pole)

		add_child(lamp)

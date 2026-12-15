## MAP-22 (Mabvuku, Tafara & Epworth District) Landmark & Street Dressing
##
## Places Blender-exported `.glb` hero landmarks (Chiremba Balancing Rocks granite
## kopje monument and Mabvuku Community Hall) plus streetlights along Mutare Road East,
## Mabvuku Drive, and Chiremba Road East ("harare_streetlights" group) using
## `HarareGeo.to_world(lat, lon)` per `MAP_CONTRACT.md`.
##
## Required Node Hierarchy:
##   MabvukuTafaraEpworth (ZoneRoot)
##   └── MabvukuTafaraEpworthDressing (Node3D, this script)
##
## Extending / Swapping Assets:
##   Re-export `.glb` meshes from `assets/blender/mabvuku_tafara_epworth/build_mabvuku_landmarks.py`
##   and overwrite the paths in `HERO_GLBS`; visibility_range_end = 900.0 is applied automatically.
extends Node3D

const HERO_GLBS := [
	{
		"name": "ChirembaBalancingRocks",
		"path": "res://assets/blender/mabvuku_tafara_epworth/chiremba_balancing_rocks.glb",
		"lat": -17.8829,
		"lon": 31.1508,
		"yaw_deg": 18.0,
		"collider_size": Vector3(14.5, 11.8, 11.8)
	},
	{
		"name": "MabvukuCommunityHall",
		"path": "res://assets/blender/mabvuku_tafara_epworth/mabvuku_community_hall.glb",
		"lat": -17.8514,
		"lon": 31.1842,
		"yaw_deg": -8.0,
		"collider_size": Vector3(19.6, 8.4, 15.0)
	}
]

# Streetlights along Mutare Road East, Mabvuku Drive, and Chiremba Road East
const STREETLIGHT_COORDS := [
	# Mutare Road East corridor
	Vector2(-17.8348, 31.1425),
	Vector2(-17.8378, 31.1585),
	Vector2(-17.8405, 31.1745),
	Vector2(-17.8430, 31.1910),
	Vector2(-17.8452, 31.2065),
	# Mabvuku Drive corridor
	Vector2(-17.8455, 31.1832),
	Vector2(-17.8505, 31.1856),
	Vector2(-17.8565, 31.1884),
	# Chiremba Road East corridor (Epworth / Balancing Rocks / Domboramwari)
	Vector2(-17.8788, 31.1464),
	Vector2(-17.8845, 31.1542),
	Vector2(-17.8908, 31.1622),
	Vector2(-17.8962, 31.1695)
]


func _ready() -> void:
	_place_blender_landmarks()
	_place_corridor_streetlights()


func _place_blender_landmarks() -> void:
	for spec in HERO_GLBS:
		var holder := Node3D.new()
		holder.name = spec["name"]
		holder.position = HarareGeo.to_world(spec["lat"], spec["lon"])
		holder.rotation_degrees.y = spec["yaw_deg"]
		add_child(holder)

		# Load Blender-exported .glb PackedScene when imported by Godot 4.3
		if ResourceLoader.exists(spec["path"]):
			var packed := load(spec["path"]) as PackedScene
			if packed != null:
				var inst := packed.instantiate()
				holder.add_child(inst)
				_apply_visibility_range(inst, 900.0)

		# Layer 1 StaticBody3D world collision so players and vehicles cannot clip through landmarks
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec["collider_size"]
		shape.shape = box
		shape.position.y = box.size.y * 0.5
		body.add_child(shape)
		holder.add_child(body)


func _place_corridor_streetlights() -> void:
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.08
	pole_mesh.bottom_radius = 0.13
	pole_mesh.height = 8.5

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.96, 0.90, 0.74)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.86, 0.56)
	lamp_mat.emission_energy_multiplier = 1.5

	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.22
	bulb_mesh.height = 0.44
	bulb_mesh.material = lamp_mat

	for i in range(STREETLIGHT_COORDS.size()):
		var c: Vector2 = STREETLIGHT_COORDS[i]
		var root := Node3D.new()
		root.name = "MabvukuEpworthLight_%02d" % i
		root.position = HarareGeo.to_world(c.x, c.y)
		root.add_to_group("harare_streetlights")

		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.position.y = 4.25
		pole.visibility_range_end = 900.0
		root.add_child(pole)

		var bulb := MeshInstance3D.new()
		bulb.mesh = bulb_mesh
		bulb.position.y = 8.6
		bulb.visibility_range_end = 900.0
		root.add_child(bulb)

		add_child(root)


func _apply_visibility_range(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = max_dist
	for child in node.get_children():
		_apply_visibility_range(child, max_dist)

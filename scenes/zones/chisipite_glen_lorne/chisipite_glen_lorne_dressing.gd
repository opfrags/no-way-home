## MAP-20 (Chisipite & Glen Lorne District) Landmark & Street Dressing
##
## Places Blender-exported `.glb` hero landmarks (Chisipite Courtyard Pavilion and
## Glen Lorne Estate Gatehouse) plus `"harare_streetlights"` along Enterprise Road /
## ED Mnangagwa Way, Hindhead Avenue, and Glen Helen Way using
## `HarareGeo.to_world(lat, lon)` per `MAP_CONTRACT.md`.
##
## Required Node Hierarchy:
##   ChisipiteGlenLorne (ZoneRoot)
##   └── ChisipiteGlenLorneDressing (Node3D, this script)
##
## Extending / Swapping Assets:
##   Re-export `.glb` meshes from `assets/blender/chisipite_glen_lorne/build_chisipite_landmarks.py`
##   and overwrite the paths in `HERO_GLBS`; visibility_range_end = 900.0 and Layer 1
##   StaticBody3D collision are applied automatically.
extends Node3D

const HERO_GLBS := [
	{
		"name": "ChisipiteCourtyardPavilion",
		"path": "res://assets/blender/chisipite_glen_lorne/chisipite_courtyard_pavilion.glb",
		"lat": -17.7834,
		"lon": 31.1184,
		"yaw_deg": -28.0,
		"collider_size": Vector3(16.0, 6.9, 11.0)
	},
	{
		"name": "GlenLorneEstateGatehouse",
		"path": "res://assets/blender/chisipite_glen_lorne/glen_lorne_estate_gatehouse.glb",
		"lat": -17.7642,
		"lon": 31.1492,
		"yaw_deg": 42.0,
		"collider_size": Vector3(12.6, 6.7, 4.8)
	}
]

# Enterprise Road / ED Mnangagwa Way, Hindhead Avenue & Glen Helen Way streetlights
const STREETLIGHT_COORDS := [
	Vector2(-17.7980, 31.1028),
	Vector2(-17.7905, 31.1106),
	Vector2(-17.7832, 31.1180),
	Vector2(-17.7755, 31.1306),
	Vector2(-17.7675, 31.1440),
	Vector2(-17.7595, 31.1570),
	Vector2(-17.7865, 31.1204),
	Vector2(-17.7928, 31.1242),
	Vector2(-17.7615, 31.1524)
]


func _ready() -> void:
	_place_blender_landmarks()
	_place_district_streetlights()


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

		# Layer 1 StaticBody3D world collision so players/vehicles cannot clip through hero landmarks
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


func _place_district_streetlights() -> void:
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.08
	pole_mesh.bottom_radius = 0.13
	pole_mesh.height = 8.5

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.95, 0.88, 0.72)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.85, 0.55)
	lamp_mat.emission_energy_multiplier = 1.5

	for i in range(STREETLIGHT_COORDS.size()):
		var c: Vector2 = STREETLIGHT_COORDS[i]
		var root := Node3D.new()
		root.name = "ChisipiteGlenLorneLight_%02d" % i
		root.position = HarareGeo.to_world(c.x, c.y)
		root.add_to_group("harare_streetlights")

		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.position.y = 4.25
		pole.visibility_range_end = 900.0
		root.add_child(pole)

		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.0, 8.3, 0.0)
		lamp.light_color = Color(1.0, 0.86, 0.62)
		lamp.omni_range = 18.0
		lamp.light_energy = 1.2
		root.add_child(lamp)
		add_child(root)


func _apply_visibility_range(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = max_dist
	for child in node.get_children():
		_apply_visibility_range(child, max_dist)

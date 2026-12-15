## MAP-24 (Eastlea, Milton Park & Avenues District) Landmark & Street Dressing
##
## Places Blender-exported `.glb` hero landmarks (Harare Sports Club Pavilion and
## Parirenyatwa Group of Hospitals main drop-off canopy) plus streetlights along
## Samora Machel Avenue East, Josiah Tongogara Avenue, Mazowe Street, and
## Enterprise Road South ("harare_streetlights" group) using
## `HarareGeo.to_world(lat, lon)` per `MAP_CONTRACT.md`.
##
## Required Node Hierarchy:
##   EastleaMiltonPark (ZoneRoot)
##   └── EastleaMiltonParkDressing (Node3D, this script)
##
## Extending / Swapping Assets:
##   Re-export `.glb` meshes from `assets/blender/eastlea_milton_park/build_eastlea_landmarks.py`
##   and overwrite the paths in `HERO_GLBS`; visibility_range_end = 900.0 is applied automatically.
extends Node3D

const HERO_GLBS := [
	{
		"name": "HarareSportsClubPavilion",
		"path": "res://assets/blender/eastlea_milton_park/harare_sports_club_pavilion.glb",
		"lat": -17.8145,
		"lon": 31.0488,
		"yaw_deg": -12.0,
		"collider_size": Vector3(24.4, 10.3, 11.8)
	},
	{
		"name": "ParirenyatwaCanopy",
		"path": "res://assets/blender/eastlea_milton_park/parirenyatwa_canopy.glb",
		"lat": -17.8087,
		"lon": 31.0462,
		"yaw_deg": 90.0,
		"collider_size": Vector3(22.6, 6.4, 12.2)
	}
]

# Streetlights along Samora Machel Ave East, Josiah Tongogara Ave, Mazowe St, and Enterprise Rd South
const STREETLIGHT_COORDS := [
	# Samora Machel Avenue East corridor
	Vector2(-17.8292, 31.0365),
	Vector2(-17.8292, 31.0485),
	Vector2(-17.8286, 31.0615),
	Vector2(-17.8278, 31.0725),
	Vector2(-17.8270, 31.0825),
	# Josiah Tongogara Avenue corridor (Avenues / Sports Club)
	Vector2(-17.8176, 31.0370),
	Vector2(-17.8172, 31.0452),
	Vector2(-17.8168, 31.0535),
	# Mazowe Street medical corridor (Avenues Clinic -> Parirenyatwa)
	Vector2(-17.8210, 31.0449),
	Vector2(-17.8135, 31.0454),
	Vector2(-17.8085, 31.0456),
	# Enterprise Road South corridor (Eastlea)
	Vector2(-17.8238, 31.0672),
	Vector2(-17.8160, 31.0758)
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
		root.name = "EastleaMiltonParkLight_%02d" % i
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

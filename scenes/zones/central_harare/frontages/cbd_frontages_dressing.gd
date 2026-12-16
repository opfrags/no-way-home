## MAP-03 (CBD Frontages & First Street Mall) Landmark & Street Dressing
##
## Places Blender-exported `.glb` hero landmarks plus corridor streetlights
## ("harare_streetlights" group) using `HarareGeo.to_world(lat, lon)`.
## Re-export `.glb` meshes from `assets/blender/central_harare/build_cbd_frontages.py` to upgrade hero geometry.
extends Node3D

const HERO_GLBS := [
	{
		"name": "FirstStreetMallCanopy",
		"path": "res://assets/blender/central_harare/first_street_mall_canopy.glb",
		"lat": -17.8292,
		"lon": 31.0493,
		"yaw_deg": 90.0,
		"collider_size": Vector3(36.0, 7.0, 10.0)
	},
	{
		"name": "AfricaUnitySquareFountain",
		"path": "res://assets/blender/central_harare/africa_unity_square_fountain.glb",
		"lat": -17.8295,
		"lon": 31.0525,
		"yaw_deg": 0.0,
		"collider_size": Vector3(26.0, 6.0, 26.0)
	}
]

const STREETLIGHT_COORDS := [
	Vector2(-17.824, 31.0493),
	Vector2(-17.822, 31.052),
	Vector2(-17.82, 31.055),
	Vector2(-17.8255, 31.0535)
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

		if ResourceLoader.exists(spec["path"]):
			var packed := load(spec["path"]) as PackedScene
			if packed != null:
				var inst := packed.instantiate()
				holder.add_child(inst)
				_apply_visibility_range(inst, 950.0)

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
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.24, 0.26, 0.28)
	pole_mat.metallic = 0.65
	pole_mat.roughness = 0.45

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.92, 0.72)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.85, 0.55)
	lamp_mat.emission_energy_multiplier = 2.0

	for i in range(STREETLIGHT_COORDS.size()):
		var coord: Vector2 = STREETLIGHT_COORDS[i]
		var root := Node3D.new()
		root.name = "Streetlight_%02d" % i
		root.position = HarareGeo.to_world(coord.x, coord.y)
		add_child(root)

		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.13
		cyl.height = 7.5
		pole.mesh = cyl
		pole.position.y = 3.75
		pole.material_override = pole_mat
		pole.visibility_range_end = 260.0
		root.add_child(pole)

		var head := MeshInstance3D.new()
		var hbox := BoxMesh.new()
		hbox.size = Vector3(0.75, 0.18, 0.32)
		head.mesh = hbox
		head.position = Vector3(0.4, 7.5, 0.0)
		head.material_override = lamp_mat
		head.visibility_range_end = 260.0
		root.add_child(head)

		var light := OmniLight3D.new()
		light.position = Vector3(0.45, 7.25, 0.0)
		light.light_color = Color(1.0, 0.88, 0.66)
		light.light_energy = 2.2
		light.omni_range = 18.0
		light.add_to_group("harare_streetlights")
		root.add_child(light)

func _apply_visibility_range(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = max_dist
	for child in node.get_children():
		_apply_visibility_range(child, max_dist)

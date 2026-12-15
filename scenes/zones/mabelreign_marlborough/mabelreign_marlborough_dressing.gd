## MAP-16 (Mabelreign & Marlborough District) Landmark & Street Dressing
##
## Places Blender-exported `.glb` hero landmarks (Stortford Parade 1950s Shopping
## Arcade and Marlborough Municipal Water Tower) plus streetlights along Lomagundi
## Road and Sherwood Drive ("harare_streetlights" group) using
## `HarareGeo.to_world(lat, lon)` per `MAP_CONTRACT.md`.
##
## Required Node Hierarchy:
##   MabelreignMarlborough (ZoneRoot)
##   └── MabelreignMarlboroughDressing (Node3D, this script)
##
## Extending / Swapping Assets:
##   Re-export `.glb` meshes from `assets/blender/mabelreign_marlborough/build_mabelreign_landmarks.py`
##   and overwrite the paths in `HERO_GLBS`; visibility_range_end = 900.0 is applied automatically.
extends Node3D

const HERO_GLBS := [
	{
		"name": "StortfordParadeArcade",
		"path": "res://assets/blender/mabelreign_marlborough/stortford_parade_arcade.glb",
		"lat": -17.7893,
		"lon": 31.0063,
		"yaw_deg": 12.0,
		"collider_size": Vector3(28.4, 8.0, 12.2)
	},
	{
		"name": "MarlboroughWaterTower",
		"path": "res://assets/blender/mabelreign_marlborough/marlborough_water_tower.glb",
		"lat": -17.7672,
		"lon": 31.0128,
		"yaw_deg": 0.0,
		"collider_size": Vector3(12.4, 24.7, 12.4)
	}
]

# Streetlights along Lomagundi Road (northwest arterial) and Sherwood Drive (Mabelreign spine)
const STREETLIGHT_COORDS := [
	# Lomagundi Road corridor
	Vector2(-17.8015, 31.0265),
	Vector2(-17.7935, 31.0202),
	Vector2(-17.7860, 31.0145),
	Vector2(-17.7775, 31.0080),
	Vector2(-17.7685, 31.0014),
	Vector2(-17.7590, 30.9942),
	# Sherwood Drive corridor
	Vector2(-17.8005, 31.0024),
	Vector2(-17.7945, 31.0042),
	Vector2(-17.7892, 31.0060),
	Vector2(-17.7838, 31.0090)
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
		root.name = "MabelreignLight_%02d" % i
		root.position = HarareGeo.to_world(c.x, c.y)
		root.add_to_group("harare_streetlights")

		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.position.y = 4.25
		pole.visibility_range_end = 900.0
		root.add_child(pole)

		var bulb := MeshInstance3D.new()
		bulb.mesh = bulb_mesh
		bulb.position.y = 8.55
		bulb.visibility_range_end = 900.0
		root.add_child(bulb)

		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.0, 8.3, 0.0)
		lamp.light_color = Color(1.0, 0.87, 0.64)
		lamp.omni_range = 18.0
		lamp.light_energy = 1.2
		root.add_child(lamp)
		add_child(root)


func _apply_visibility_range(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = max_dist
	for child in node.get_children():
		_apply_visibility_range(child, max_dist)

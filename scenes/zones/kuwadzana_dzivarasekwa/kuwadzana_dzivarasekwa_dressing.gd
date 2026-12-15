## MAP-19 (Kuwadzana & Dzivarasekwa District) Landmark & Street Dressing
##
## Places Blender-exported `.glb` hero landmarks (Kuwadzana Terminus Canopy and
## Dzivarasekwa Clock Plaza) plus Bulawayo Road West & Dzivarasekwa Road
## streetlights ("harare_streetlights" group) using `HarareGeo.to_world(lat, lon)`
## strictly per `MAP_CONTRACT.md`.
##
## Required Node Hierarchy:
##   KuwadzanaDzivarasekwa (ZoneRoot)
##   └── KuwadzanaDzivarasekwaDressing (Node3D, this script)
##
## Extending / Swapping Assets:
##   Re-export `.glb` meshes from `assets/blender/kuwadzana_dzivarasekwa/build_kuwadzana_landmarks.py`
##   and overwrite the paths in `HERO_GLBS`; visibility_range_end = 900.0 is applied automatically.
extends Node3D

const HERO_GLBS := [
	{
		"name": "KuwadzanaTerminusCanopy",
		"path": "res://assets/blender/kuwadzana_dzivarasekwa/kuwadzana_terminus_canopy.glb",
		"lat": -17.8336,
		"lon": 30.9488,
		"yaw_deg": 6.0,
		"collider_size": Vector3(30.0, 7.2, 19.0)
	},
	{
		"name": "DzivarasekwaClockPlaza",
		"path": "res://assets/blender/kuwadzana_dzivarasekwa/dzivarasekwa_clock_plaza.glb",
		"lat": -17.8026,
		"lon": 30.9462,
		"yaw_deg": 0.0,
		"collider_size": Vector3(10.0, 15.0, 10.0)
	}
]

const STREETLIGHT_COORDS := [
	Vector2(-17.8308, 30.9780),
	Vector2(-17.8321, 30.9660),
	Vector2(-17.8332, 30.9540),
	Vector2(-17.8344, 30.9415),
	Vector2(-17.8358, 30.9285),
	Vector2(-17.8005, 30.9478),
	Vector2(-17.8110, 30.9462),
	Vector2(-17.8220, 30.9450)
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

		# Static Layer 1 world collision volume so players/vehicles cannot clip through hero landmarks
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
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.14
	pole_mesh.height = 9.0

	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.45, 0.18, 0.9)

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.95, 0.88, 0.72)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.85, 0.55)
	lamp_mat.emission_energy_multiplier = 1.6

	for i in range(STREETLIGHT_COORDS.size()):
		var c: Vector2 = STREETLIGHT_COORDS[i]
		var root := Node3D.new()
		root.name = "KuwadzanaDzivarasekwaLight_%02d" % i
		root.position = HarareGeo.to_world(c.x, c.y)
		root.add_to_group("harare_streetlights")

		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.position.y = 4.5
		pole.visibility_range_end = 900.0
		root.add_child(pole)

		var head := MeshInstance3D.new()
		head.mesh = lamp_mesh
		head.material_override = lamp_mat
		head.position = Vector3(0.0, 9.0, 0.35)
		head.visibility_range_end = 900.0
		root.add_child(head)

		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.0, 8.8, 0.35)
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

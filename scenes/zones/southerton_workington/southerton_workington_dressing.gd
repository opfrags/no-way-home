## MAP-23 (Southerton, Workington & Willowvale Industrial District) Landmark & Street Dressing
##
## Places Blender-exported `.glb` hero landmarks (Southerton Grain Silos complex and
## Workington Foundry Hall) plus industrial corridor streetlights along Lytton Road,
## Simon Mazorodze Road North, and Highfield Road ("harare_streetlights" group) using
## `HarareGeo.to_world(lat, lon)` per `MAP_CONTRACT.md`.
##
## Required Node Hierarchy:
##   SouthertonWorkington (ZoneRoot)
##   └── SouthertonWorkingtonDressing (Node3D, this script)
##
## Extending / Swapping Assets:
##   Re-export `.glb` meshes from `assets/blender/southerton_workington/build_southerton_landmarks.py`
##   and overwrite the paths in `HERO_GLBS`; visibility_range_end = 900.0 is applied automatically.
extends Node3D

const HERO_GLBS := [
	{
		"name": "SouthertonGrainSilos",
		"path": "res://assets/blender/southerton_workington/southerton_grain_silos.glb",
		"lat": -17.8511,
		"lon": 31.0215,
		"yaw_deg": 12.0,
		"collider_size": Vector3(18.0, 29.4, 22.8)
	},
	{
		"name": "WorkingtonFoundryHall",
		"path": "res://assets/blender/southerton_workington/workington_foundry_hall.glb",
		"lat": -17.8428,
		"lon": 31.0287,
		"yaw_deg": -6.0,
		"collider_size": Vector3(24.6, 22.0, 25.0)
	}
]

# Streetlights along Lytton Road, Simon Mazorodze Road North, and Highfield Road
const STREETLIGHT_COORDS := [
	# Lytton Road industrial corridor
	Vector2(-17.8485, 31.0080),
	Vector2(-17.8467, 31.0170),
	Vector2(-17.8449, 31.0260),
	Vector2(-17.8431, 31.0345),
	# Simon Mazorodze Road North arterial
	Vector2(-17.8440, 31.0415),
	Vector2(-17.8530, 31.0395),
	Vector2(-17.8620, 31.0375),
	Vector2(-17.8710, 31.0356),
	# Highfield Road / Southerton / Willowvale corridor
	Vector2(-17.8516, 31.0370),
	Vector2(-17.8580, 31.0300),
	Vector2(-17.8645, 31.0230),
	Vector2(-17.8712, 31.0160)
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
		root.name = "SouthertonWorkingtonLight_%02d" % i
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

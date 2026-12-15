## MAP-25 (Vainona, Pomona & Mount Hampden Corridor) Landmark & Street Dressing
##
## Places Blender-exported `.glb` hero landmarks (Pomona Farmers Market hall and
## Vainona Civic Rotunda pavilion) plus corridor streetlights ("harare_streetlights"
## group) along Borrowdale Road North, Alpes Road, Harare Drive North, and Pomona Road
## using `HarareGeo.to_world(lat, lon)` per `MAP_CONTRACT.md`.
##
## Required Node Hierarchy:
##   VainonaPomona (ZoneRoot)
##   └── VainonaPomonaDressing (Node3D, this script)
##
## Extending / Swapping Assets:
##   Re-export `.glb` meshes from `assets/blender/vainona_pomona/build_vainona_landmarks.py`
##   and overwrite the paths in `HERO_GLBS`; `visibility_range_end = 900.0` is applied automatically.
extends Node3D

const HERO_GLBS := [
	{
		"name": "PomonaFarmersMarket",
		"path": "res://assets/blender/vainona_pomona/pomona_farmers_market.glb",
		"lat": -17.7438,
		"lon": 31.0593,
		"yaw_deg": 14.0,
		"collider_size": Vector3(24.8, 8.2, 14.8)
	},
	{
		"name": "VainonaCivicRotunda",
		"path": "res://assets/blender/vainona_pomona/vainona_civic_rotunda.glb",
		"lat": -17.7610,
		"lon": 31.0748,
		"yaw_deg": 0.0,
		"collider_size": Vector3(14.4, 10.7, 14.4)
	}
]

# Corridor streetlights along Borrowdale Road North, Alpes Road, Harare Drive North, and Pomona Road
const STREETLIGHT_COORDS := [
	# Borrowdale Road North corridor
	Vector2(-17.7710, 31.0762),
	Vector2(-17.7625, 31.0785),
	Vector2(-17.7525, 31.0812),
	Vector2(-17.7435, 31.0834),
	Vector2(-17.7310, 31.0870),
	# Alpes Road & Mount Hampden corridor
	Vector2(-17.7555, 31.0690),
	Vector2(-17.7465, 31.0590),
	Vector2(-17.7370, 31.0490),
	Vector2(-17.7275, 31.0392),
	# Harare Drive North & Pomona Road
	Vector2(-17.7484, 31.0458),
	Vector2(-17.7454, 31.0718),
	Vector2(-17.7412, 31.0632)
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
		root.name = "VainonaPomonaLight_%02d" % i
		root.position = HarareGeo.to_world(c.x, c.y)
		root.add_to_group("harare_streetlights")
		add_child(root)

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


func _apply_visibility_range(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = max_dist
	for child in node.get_children():
		_apply_visibility_range(child, max_dist)

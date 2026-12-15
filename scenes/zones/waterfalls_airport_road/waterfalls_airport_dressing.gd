## MAP-14 (Waterfalls & RGM International Airport Road) Landmark & Street Dressing
##
## Places Blender-exported `.glb` hero landmarks (RGM Airport Control Tower and
## Joshua Mqabuko Nkomo Expressway Gateway Arch) plus Airport Road streetlights
## ("harare_streetlights" group) and Waterfalls peri-urban gum trees using
## `HarareGeo.to_world(lat, lon)` per `MAP_CONTRACT.md`.
##
## Required Node Hierarchy:
##   WaterfallsAirportRoad (ZoneRoot)
##   └── WaterfallsAirportDressing (Node3D, this script)
##
## Extending / Swapping Assets:
##   Re-export `.glb` meshes from `assets/blender/waterfalls_airport_road/build_waterfalls_landmarks.py`
##   and overwrite the paths in `HERO_GLBS`; visibility_range_end = 900.0 is applied automatically.
extends Node3D

const HERO_GLBS := [
	{
		"name": "RGMAirportControlTower",
		"path": "res://assets/blender/waterfalls_airport_road/rgm_airport_control_tower.glb",
		"lat": -17.9314,
		"lon": 31.1022,
		"yaw_deg": 18.0,
		"collider_size": Vector3(14.0, 34.0, 14.0)
	},
	{
		"name": "AirportRoadWelcomeArch",
		"path": "res://assets/blender/waterfalls_airport_road/airport_road_welcome_arch.glb",
		"lat": -17.9210,
		"lon": 31.0955,
		"yaw_deg": -28.0,
		"collider_size": Vector3(2.4, 9.0, 2.6)
	}
]

const STREETLIGHT_COORDS := [
	Vector2(-17.8830, 31.0738),
	Vector2(-17.8940, 31.0808),
	Vector2(-17.9055, 31.0875),
	Vector2(-17.9165, 31.0932),
	Vector2(-17.9268, 31.0975),
	Vector2(-17.8982, 31.0365)
]

func _ready() -> void:
	_place_blender_landmarks()
	_place_expressway_streetlights()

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

		# Static Layer 1 world collision volume so players/vehicles cannot clip through hero towers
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

func _place_expressway_streetlights() -> void:
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.14
	pole_mesh.height = 9.0

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.95, 0.88, 0.72)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.85, 0.55)
	lamp_mat.emission_energy_multiplier = 1.6

	for i in range(STREETLIGHT_COORDS.size()):
		var c: Vector2 = STREETLIGHT_COORDS[i]
		var root := Node3D.new()
		root.name = "AirportLight_%02d" % i
		root.position = HarareGeo.to_world(c.x, c.y)
		root.add_to_group("harare_streetlights")

		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.position.y = 4.5
		pole.visibility_range_end = 900.0
		root.add_child(pole)

		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.0, 8.8, 0.0)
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

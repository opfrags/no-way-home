## MAP-17 (Hatfield & Cranborne District) Landmark & Street Dressing
##
## Places Blender-exported `.glb` hero landmarks (Kilwinning Market Canopy and
## Cranborne Clock Monument) plus `"harare_streetlights"` along Chiremba Road
## and Kilwinning Road using `HarareGeo.to_world(lat, lon)` per `MAP_CONTRACT.md`.
##
## Required Node Hierarchy:
##   HatfieldCranborne (ZoneRoot)
##   └── HatfieldCranborneDressing (Node3D, this script)
##
## Extending / Swapping Assets:
##   Re-export `.glb` meshes from `assets/blender/hatfield_cranborne/build_hatfield_landmarks.py`
##   and overwrite the paths in `HERO_GLBS`; visibility_range_end = 900.0 and Layer 1
##   StaticBody3D collision are applied automatically.
extends Node3D

const HERO_GLBS := [
	{
		"name": "KilwinningMarketCanopy",
		"path": "res://assets/blender/hatfield_cranborne/kilwinning_market_canopy.glb",
		"lat": -17.8794,
		"lon": 31.0862,
		"yaw_deg": -8.0,
		"collider_size": Vector3(17.2, 5.6, 10.8)
	},
	{
		"name": "CranborneClockMonument",
		"path": "res://assets/blender/hatfield_cranborne/cranborne_clock_monument.glb",
		"lat": -17.8528,
		"lon": 31.0808,
		"yaw_deg": 24.0,
		"collider_size": Vector3(7.6, 15.0, 7.6)
	}
]

# Chiremba Road (Braeside -> Cranborne -> Queensdale) & Kilwinning Road streetlights
const STREETLIGHT_COORDS := [
	Vector2(-17.8428, 31.0715),
	Vector2(-17.8475, 31.0768),
	Vector2(-17.8522, 31.0828),
	Vector2(-17.8572, 31.0914),
	Vector2(-17.8615, 31.1002),
	Vector2(-17.8770, 31.0748),
	Vector2(-17.8780, 31.0808),
	Vector2(-17.8790, 31.0868),
	Vector2(-17.8802, 31.0935)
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
		root.name = "HatfieldCranborneLight_%02d" % i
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

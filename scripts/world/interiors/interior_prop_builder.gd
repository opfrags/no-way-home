extends Node
class_name InteriorPropBuilder
## =============================================================================
## No Way Home — InteriorPropBuilder (MAP-10)
## -----------------------------------------------------------------------------
## Connects to an `InteriorZone` and dresses loaded room instances with themed
## materials, lighting, props, and dual co-op spawn markers (Munashe + Tariro).
## =============================================================================

static func dress_interior(interior_root: Node3D, landmark_name: String) -> void:
	if interior_root == null:
		return
	var preset := HarareInteriorRegistry.get_preset(landmark_name)

	var floor_node := interior_root.get_node_or_null("Floor") as MeshInstance3D
	if floor_node != null:
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = preset["floor_color"]
		fmat.roughness = 0.85
		floor_node.material_override = fmat

	var lamp := interior_root.get_node_or_null("Lamp") as OmniLight3D
	if lamp != null:
		lamp.light_color = preset["light_color"]
		lamp.light_energy = float(preset["light_energy"])

	# Ensure co-op secondary spawn marker exists for local 2-player transitions
	if interior_root.get_node_or_null("CoopSpawnOffset") == null:
		var coop_marker := Marker3D.new()
		coop_marker.name = "CoopSpawnOffset"
		coop_marker.position = Vector3(1.2, 0.0, 2.8)
		interior_root.add_child(coop_marker)

	_add_archetype_props(interior_root, str(preset["prop_set"]))

static func _add_archetype_props(root: Node3D, prop_set: String) -> void:
	if root.get_node_or_null("ArchetypeProps") != null:
		return
	var container := Node3D.new()
	container.name = "ArchetypeProps"
	root.add_child(container)

	var prop_mat := StandardMaterial3D.new()
	prop_mat.roughness = 0.72
	match prop_set:
		"market_crates":
			prop_mat.albedo_color = Color(0.58, 0.40, 0.22)
			_spawn_prop_box(container, "CrateStackL", Vector3(-3.2, 0.55, -2.5), Vector3(1.2, 1.1, 1.2), prop_mat)
			_spawn_prop_box(container, "CrateStackR", Vector3(3.2, 0.45, -1.8), Vector3(1.4, 0.9, 1.0), prop_mat)
		"warehouse_racks":
			prop_mat.albedo_color = Color(0.28, 0.34, 0.40)
			_spawn_prop_box(container, "RackWest", Vector3(-3.8, 1.2, 0.0), Vector3(0.9, 2.4, 5.5), prop_mat)
			_spawn_prop_box(container, "RackEast", Vector3(3.8, 1.2, 0.0), Vector3(0.9, 2.4, 5.5), prop_mat)
		"safehouse_living":
			prop_mat.albedo_color = Color(0.42, 0.30, 0.24)
			_spawn_prop_box(container, "BriefingTable", Vector3(0.0, 0.42, 0.2), Vector3(2.2, 0.84, 1.1), prop_mat)
		"office_lobby":
			prop_mat.albedo_color = Color(0.24, 0.26, 0.30)
			_spawn_prop_box(container, "SecurityDesk", Vector3(-2.6, 0.55, 0.5), Vector3(1.8, 1.1, 0.9), prop_mat)
		_:
			prop_mat.albedo_color = Color(0.52, 0.48, 0.44)
			_spawn_prop_box(container, "DisplayShelfL", Vector3(-3.4, 0.95, 0.0), Vector3(0.7, 1.9, 4.2), prop_mat)
			_spawn_prop_box(container, "DisplayShelfR", Vector3(3.4, 0.95, 0.0), Vector3(0.7, 1.9, 4.2), prop_mat)

static func _spawn_prop_box(parent: Node3D, pname: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = pname
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)

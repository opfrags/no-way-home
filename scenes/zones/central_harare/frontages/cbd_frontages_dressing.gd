## MAP-46 (Central Harare / First Street Frontages) Landmark & Street Dressing
##
## Places verified pure-core Blender `.glb` hero landmarks (`first_street_mall_canopy.glb`
## and `africa_unity_square_fountain.glb`) aligned to Harare's real +14.1 deg CBD street grid
## via `HarareGeo.to_world(lat, lon)`, plus ACES-calibrated Harare CBD street-level architecture:
##   - First Street Mall interlocking terracotta/granite pedestrian paving & kerb drains
##   - Grounded east/west colonnade shopfront plinths, fluted pilasters, glazed displays & verandas
##   - Cast-iron pedestrian threshold bollards with reflective bands
##   - Masonry granite planter beds with multi-cluster organic foliage & forked-trunk trees
##   - Slatted teak pedestrian benches and multi-part warm-amber CBD streetlamps
##     registered in the `"harare_streetlights"` group
##   - Samora Machel Ave northern frontage seam bollards, planters, and corridor lamps
##
## Zero low-poly placeholders and zero static vehicles (vehicles remain Phase 2 SYS-02).
## Existing `cbd_frontages.tscn` enterable claims remain tracked under MAP-28 / issue #41.
extends Node3D

const CBD_GRID_YAW_DEG: float = 14.1

const FIRST_STREET_MALL_ORIGIN := Vector2(-17.82923, 31.04948)
const AFRICA_UNITY_ORIGIN := Vector2(-17.8295, 31.0525)

const HERO_GLBS := [
	{
		"name": "FirstStreetMallCanopy",
		"path": "res://assets/blender/central_harare/first_street_mall_canopy.glb",
		"lat": -17.82923,
		"lon": 31.04948,
		"yaw_deg": CBD_GRID_YAW_DEG,
		"colliders": [
			{"pos": Vector3(-9.6, 2.75, 0.0), "size": Vector3(2.4, 5.5, 51.0)},
			{"pos": Vector3(9.6, 2.75, 0.0), "size": Vector3(2.4, 5.5, 51.0)},
		],
	},
	{
		"name": "AfricaUnitySquareFountain",
		"path": "res://assets/blender/central_harare/africa_unity_square_fountain.glb",
		"lat": -17.8295,
		"lon": 31.0525,
		"yaw_deg": CBD_GRID_YAW_DEG,
		"colliders": [
			{"pos": Vector3(0.0, 2.6, 0.0), "size": Vector3(10.0, 5.2, 10.0)},
		],
	},
]

const CORRIDOR_STREETLIGHT_COORDS := [
	Vector2(-17.8240, 31.0493),
	Vector2(-17.8220, 31.0520),
	Vector2(-17.8200, 31.0550),
	Vector2(-17.8255, 31.0535),
	Vector2(-17.8260, 31.0493),
	Vector2(-17.8276, 31.0494),
]

const SAMORA_SEAM_PLANTER_COORDS := [
	Vector2(-17.8260, 31.0491),
	Vector2(-17.8260, 31.0498),
	Vector2(-17.8258, 31.0512),
	Vector2(-17.8256, 31.0528),
]

var _mats: Dictionary = {}


func _ready() -> void:
	# Keep dressing in true HarareGeo world space even after parent ZoneRoot moves to zone_center_world.
	top_level = true
	global_transform = Transform3D.IDENTITY
	_init_materials()
	_place_blender_landmarks()
	_build_first_street_mall_precinct()
	_build_africa_unity_perimeter()
	_build_samora_seam_frontages()
	_place_corridor_streetlights()


func _init_materials() -> void:
	# ACES-calibrated Harare CBD palette (no blown-out whites, no neon primaries)
	_mats["paver_terracotta"] = _make_mat(Color(0.31, 0.19, 0.15), 0.02, 0.88)
	_mats["paver_granite"] = _make_mat(Color(0.25, 0.24, 0.23), 0.05, 0.84)
	_mats["paver_band"] = _make_mat(Color(0.18, 0.17, 0.17), 0.08, 0.80)
	_mats["kerb_stone"] = _make_mat(Color(0.36, 0.34, 0.32), 0.04, 0.85)
	_mats["drain_iron"] = _make_mat(Color(0.18, 0.19, 0.20), 0.72, 0.42)

	_mats["plinth_terrazzo"] = _make_mat(Color(0.32, 0.30, 0.28), 0.08, 0.64)
	_mats["colonnade_stucco"] = _make_mat(Color(0.49, 0.45, 0.39), 0.02, 0.86)
	_mats["colonnade_trim"] = _make_mat(Color(0.40, 0.36, 0.31), 0.04, 0.80)
	_mats["veranda_roof"] = _make_mat(Color(0.22, 0.30, 0.27), 0.30, 0.50)
	_mats["bronze_mullion"] = _make_mat(Color(0.20, 0.17, 0.14), 0.75, 0.36)
	var glass_mat := _make_mat(Color(0.10, 0.14, 0.17, 0.52), 0.18, 0.12)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats["shop_glass"] = glass_mat
	_mats["shop_glow"] = _make_emissive_mat(Color(0.34, 0.28, 0.19), Color(1.0, 0.78, 0.44), 0.85, 0.55)

	_mats["fascia_ochre"] = _make_mat(Color(0.55, 0.41, 0.24), 0.08, 0.66)
	_mats["fascia_green"] = _make_mat(Color(0.19, 0.31, 0.24), 0.08, 0.64)
	_mats["fascia_burgundy"] = _make_mat(Color(0.39, 0.19, 0.18), 0.08, 0.66)

	_mats["cast_iron"] = _make_mat(Color(0.16, 0.17, 0.18), 0.72, 0.44)
	_mats["reflective_amber"] = _make_emissive_mat(Color(0.76, 0.56, 0.18), Color(0.92, 0.68, 0.20), 0.32, 0.30)
	_mats["lamp_diffuser"] = _make_emissive_mat(Color(0.96, 0.88, 0.68), Color(1.0, 0.84, 0.52), 2.2, 0.25)

	_mats["planter_stone"] = _make_mat(Color(0.44, 0.41, 0.37), 0.04, 0.84)
	_mats["soil_loam"] = _make_mat(Color(0.23, 0.16, 0.12), 0.0, 0.94)
	_mats["bark_dark"] = _make_mat(Color(0.24, 0.19, 0.15), 0.0, 0.90)
	_mats["foliage_olive"] = _make_mat(Color(0.14, 0.23, 0.12), 0.0, 0.88)
	_mats["foliage_sage"] = _make_mat(Color(0.19, 0.28, 0.15), 0.0, 0.86)
	_mats["foliage_jacaranda"] = _make_mat(Color(0.30, 0.24, 0.42), 0.0, 0.84)
	_mats["teak_wood"] = _make_mat(Color(0.38, 0.24, 0.15), 0.04, 0.68)
	_mats["brass_trim"] = _make_mat(Color(0.62, 0.50, 0.26), 0.78, 0.34)


func _make_mat(albedo: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	return m


func _make_emissive_mat(albedo: Color, emission: Color, energy: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m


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
		body.name = "HeroCollider"
		body.collision_layer = 1
		body.collision_mask = 0
		for c_spec in spec["colliders"]:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = c_spec["size"]
			shape.shape = box
			shape.position = c_spec["pos"]
			body.add_child(shape)
		holder.add_child(body)


func _build_first_street_mall_precinct() -> void:
	var mall := Node3D.new()
	mall.name = "FirstStreetMallPrecinct"
	mall.position = HarareGeo.to_world(FIRST_STREET_MALL_ORIGIN.x, FIRST_STREET_MALL_ORIGIN.y)
	mall.rotation_degrees.y = CBD_GRID_YAW_DEG
	add_child(mall)

	_build_mall_paving(mall)
	_build_colonnade_arcades(mall)
	_build_mall_street_furniture(mall)


func _build_mall_paving(parent: Node3D) -> void:
	var paving := Node3D.new()
	paving.name = "PedestrianMallPaving"
	parent.add_child(paving)

	# Main interlocking terracotta pedestrian promenade (124 m long x 18.4 m wide)
	_add_box(paving, "PromenadeBase", Vector3(0.0, 0.015, 0.0), Vector3(18.4, 0.03, 124.0), _mats["paver_terracotta"], 450.0)
	# Central granite spine runner
	_add_box(paving, "CentralSpine", Vector3(0.0, 0.022, 0.0), Vector3(5.6, 0.03, 124.0), _mats["paver_granite"], 450.0)

	# Transverse granite banding every 8 m to break up paving scale
	for i in range(-7, 8):
		var z_pos: float = float(i) * 8.0
		_add_box(paving, "PaverBand_%02d" % (i + 7), Vector3(0.0, 0.028, z_pos), Vector3(17.8, 0.024, 0.65), _mats["paver_band"], 340.0)

	# Raised granite kerb borders & cast-iron storm grates flanking promenade edges
	for side in [-1.0, 1.0]:
		var sx: float = side * 9.35
		_add_box(paving, "Kerb_%s" % ("E" if side > 0.0 else "W"), Vector3(sx, 0.06, 0.0), Vector3(0.38, 0.12, 124.0), _mats["kerb_stone"], 380.0)
		for g in range(-6, 7, 2):
			_add_box(paving, "DrainGrate_%s_%d" % ["E" if side > 0.0 else "W", g + 6], Vector3(side * 8.95, 0.032, float(g) * 8.0 + 4.0), Vector3(0.36, 0.02, 1.1), _mats["drain_iron"], 220.0)


func _build_colonnade_arcades(parent: Node3D) -> void:
	var arcades := Node3D.new()
	arcades.name = "FirstStreetColonnadeFrontages"
	parent.add_child(arcades)

	var fascia_mats := [_mats["fascia_ochre"], _mats["fascia_green"], _mats["fascia_burgundy"]]

	# Build grounded colonnade bays flanking both sides of First Street Mall
	# (north & south wings beyond the central 51 m hero canopy, plus aligned backing plinths)
	for side_idx in range(2):
		var side: float = -1.0 if side_idx == 0 else 1.0
		var side_tag: String = "West" if side < 0.0 else "East"
		var wing := Node3D.new()
		wing.name = "ArcadeWing_%s" % side_tag
		arcades.add_child(wing)

		# Continuous grounded terrazzo plinth & back-wall shopfront fascia along the promenade
		var plinth_x: float = side * 13.4
		var pilaster_x: float = side * 11.4
		var veranda_x: float = side * 12.1

		# North & South flanking colonnade wings (z = -56..-28 and z = +28..+56)
		for seg_idx in range(2):
			var z_start: float = -56.0 if seg_idx == 0 else 28.0
			var z_mid: float = z_start + 14.0
			var seg_len: float = 28.0

			# Grounded granite/terrazzo shopfront plinth
			_add_box(wing, "Plinth_%d" % seg_idx, Vector3(plinth_x, 0.24, z_mid), Vector3(3.4, 0.48, seg_len), _mats["plinth_terrazzo"], 450.0)
			# Upper masonry shopfront wall + recessed dark-bronze glazing bays
			_add_box(wing, "WallBacking_%d" % seg_idx, Vector3(side * 14.7, 3.1, z_mid), Vector3(0.9, 5.4, seg_len), _mats["colonnade_stucco"], 450.0)
			# Cantilevered Harare arcade veranda deck + cornice fascia
			_add_box(wing, "VerandaDeck_%d" % seg_idx, Vector3(veranda_x, 4.72, z_mid), Vector3(4.2, 0.34, seg_len + 0.4), _mats["veranda_roof"], 450.0)
			_add_box(wing, "VerandaCornice_%d" % seg_idx, Vector3(side * 10.15, 4.96, z_mid), Vector3(0.32, 0.30, seg_len + 0.5), _mats["colonnade_trim"], 400.0)
			# Parapet coping above arcade
			_add_box(wing, "ArcadeParapet_%d" % seg_idx, Vector3(side * 14.55, 6.05, z_mid), Vector3(1.15, 0.55, seg_len + 0.2), _mats["colonnade_trim"], 450.0)

			# Collision for shopfront back-wall (keeps pedestrian walkway under veranda clear)
			var col_body := StaticBody3D.new()
			col_body.collision_layer = 1
			col_body.collision_mask = 0
			var col_shape := CollisionShape3D.new()
			var col_box := BoxShape3D.new()
			col_box.size = Vector3(2.2, 6.2, seg_len)
			col_shape.shape = col_box
			col_shape.position = Vector3(side * 14.1, 3.1, z_mid)
			col_body.add_child(col_shape)
			wing.add_child(col_body)

			# Rhythmic 7 m arcade bays: fluted columns, bronze-framed display windows, fascia signs
			for bay in range(4):
				var bz: float = z_start + 3.5 + float(bay) * 7.0
				var fmat: StandardMaterial3D = fascia_mats[(bay + side_idx + seg_idx) % fascia_mats.size()]

				# Display window frame + warm interior backing glow
				_add_box(wing, "ShopWindow_%d_%d" % [seg_idx, bay], Vector3(side * 14.18, 1.85, bz), Vector3(0.18, 2.55, 5.4), _mats["shop_glass"], 320.0)
				_add_box(wing, "ShopGlow_%d_%d" % [seg_idx, bay], Vector3(side * 14.28, 1.85, bz), Vector3(0.08, 2.25, 5.0), _mats["shop_glow"], 280.0)
				# Mullion vertical dividers
				for m_off in [-2.6, -0.85, 0.85, 2.6]:
					_add_box(wing, "Mullion_%d_%d_%d" % [seg_idx, bay, int(m_off * 10.0)], Vector3(side * 14.08, 1.85, bz + m_off), Vector3(0.12, 2.65, 0.10), _mats["bronze_mullion"], 240.0)
				# Horizontal transom bar & painted fascia signboard
				_add_box(wing, "Transom_%d_%d" % [seg_idx, bay], Vector3(side * 14.08, 3.18, bz), Vector3(0.16, 0.14, 5.5), _mats["bronze_mullion"], 240.0)
				_add_box(wing, "FasciaSign_%d_%d" % [seg_idx, bay], Vector3(side * 10.02, 4.46, bz), Vector3(0.14, 0.52, 5.8), fmat, 320.0)

			# Colonnade pilasters with plinth bases and capitals (5 columns per 28 m wing)
			for col_i in range(5):
				var cz: float = z_start + float(col_i) * 7.0
				_add_box(wing, "ColBase_%d_%d" % [seg_idx, col_i], Vector3(pilaster_x, 0.42, cz), Vector3(0.76, 0.84, 0.76), _mats["plinth_terrazzo"], 320.0)
				_add_cyl(wing, "ColShaft_%d_%d" % [seg_idx, col_i], Vector3(pilaster_x, 2.65, cz), 0.25, 0.29, 3.65, _mats["colonnade_stucco"], 340.0)
				_add_box(wing, "ColCap_%d_%d" % [seg_idx, col_i], Vector3(pilaster_x, 4.50, cz), Vector3(0.72, 0.26, 0.72), _mats["colonnade_trim"], 320.0)


func _build_mall_street_furniture(parent: Node3D) -> void:
	var furn := Node3D.new()
	furn.name = "MallStreetFurniture"
	parent.add_child(furn)

	# 1. Threshold pedestrian bollards at north (Nelson Mandela Ave) & south (Jason Moyo Ave) entries
	for end_z in [-60.5, 60.5]:
		for bx in [-7.5, -5.0, -2.5, 0.0, 2.5, 5.0, 7.5]:
			_add_bollard(furn, Vector3(bx, 0.0, end_z))

	# Side-edge promenade bollards every 12 m
	for side in [-1.0, 1.0]:
		for bz in [-48.0, -36.0, 36.0, 48.0]:
			_add_bollard(furn, Vector3(side * 8.6, 0.0, bz))

	# 2. Masonry granite planter beds with organic foliage trees & flanking teak benches
	var planter_zs := [-46.0, -32.0, 32.0, 46.0]
	for i in range(planter_zs.size()):
		var pz: float = planter_zs[i]
		for side in [-1.0, 1.0]:
			var px: float = side * 6.2
			var bloom_jacaranda: bool = (i % 2 == 0)
			_add_planter_bed_with_tree(furn, Vector3(px, 0.0, pz), bloom_jacaranda, i * 2 + (0 if side < 0.0 else 1))
			# Teak bench facing the central granite spine
			_add_teak_bench(furn, Vector3(side * 6.2, 0.0, pz + (3.2 if pz < 0.0 else -3.2)), -side * 90.0)

	# 3. Civic wayfinding directory plinth near the north canopy approach
	_add_wayfinding_plinth(furn, Vector3(0.0, 0.0, -30.5))

	# 4. Paired Harare boulevard streetlamps along First Street Mall
	var lamp_zs := [-52.0, -38.0, -18.0, 18.0, 38.0, 52.0]
	for i in range(lamp_zs.size()):
		var lz: float = lamp_zs[i]
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		_add_streetlamp(furn, Vector3(side * 8.2, 0.0, lz), -side * 90.0, 6.8, "MallLamp_%02d" % i)
		# Opposite side twin at key promenade portals
		if absf(lz) > 40.0:
			_add_streetlamp(furn, Vector3(-side * 8.2, 0.0, lz), side * 90.0, 6.8, "MallLampPair_%02d" % i)


func _build_africa_unity_perimeter() -> void:
	var plaza := Node3D.new()
	plaza.name = "AfricaUnityPerimeterDressing"
	plaza.position = HarareGeo.to_world(AFRICA_UNITY_ORIGIN.x, AFRICA_UNITY_ORIGIN.y)
	plaza.rotation_degrees.y = CBD_GRID_YAW_DEG
	add_child(plaza)

	# 4 corner Harare streetlamps + corner bollards framing the 35 x 35 m fountain square
	var corners := [
		Vector3(-19.0, 0.0, -19.0),
		Vector3(19.0, 0.0, -19.0),
		Vector3(-19.0, 0.0, 19.0),
		Vector3(19.0, 0.0, 19.0),
	]
	for i in range(corners.size()):
		var c: Vector3 = corners[i]
		var yaw: float = rad_to_deg(atan2(-c.x, -c.z))
		_add_streetlamp(plaza, c, yaw, 7.0, "UnitySquareLamp_%02d" % i)
		_add_bollard(plaza, c + Vector3(-signf(c.x) * 2.2, 0.0, 0.0))
		_add_bollard(plaza, c + Vector3(0.0, 0.0, -signf(c.z) * 2.2))

	# 4 cardinal teak benches overlooking the central fountain
	_add_teak_bench(plaza, Vector3(0.0, 0.0, -18.5), 0.0)
	_add_teak_bench(plaza, Vector3(0.0, 0.0, 18.5), 180.0)
	_add_teak_bench(plaza, Vector3(-18.5, 0.0, 0.0), 90.0)
	_add_teak_bench(plaza, Vector3(18.5, 0.0, 0.0), -90.0)


func _build_samora_seam_frontages() -> void:
	var seam := Node3D.new()
	seam.name = "SamoraMachelSeamFrontages"
	add_child(seam)

	for i in range(SAMORA_SEAM_PLANTER_COORDS.size()):
		var coord: Vector2 = SAMORA_SEAM_PLANTER_COORDS[i]
		var node := Node3D.new()
		node.name = "SamoraPlanter_%02d" % i
		node.position = HarareGeo.to_world(coord.x, coord.y)
		node.rotation_degrees.y = CBD_GRID_YAW_DEG
		seam.add_child(node)
		_add_planter_bed_with_tree(node, Vector3.ZERO, i % 2 == 0, 20 + i)
		_add_bollard(node, Vector3(-2.4, 0.0, 0.0))
		_add_bollard(node, Vector3(2.4, 0.0, 0.0))


func _place_corridor_streetlights() -> void:
	for i in range(CORRIDOR_STREETLIGHT_COORDS.size()):
		var coord: Vector2 = CORRIDOR_STREETLIGHT_COORDS[i]
		var pos: Vector3 = HarareGeo.to_world(coord.x, coord.y)
		_add_streetlamp(self, pos, CBD_GRID_YAW_DEG, 7.6, "Streetlight_%02d" % i)


func _add_bollard(parent: Node3D, pos: Vector3) -> void:
	var b := Node3D.new()
	b.position = pos
	parent.add_child(b)
	_add_cyl(b, "Collar", Vector3(0.0, 0.06, 0.0), 0.15, 0.17, 0.12, _mats["kerb_stone"], 220.0)
	_add_cyl(b, "Post", Vector3(0.0, 0.46, 0.0), 0.095, 0.11, 0.78, _mats["cast_iron"], 220.0)
	_add_cyl(b, "ReflectBand", Vector3(0.0, 0.74, 0.0), 0.10, 0.10, 0.06, _mats["reflective_amber"], 200.0)
	_add_sphere(b, "Cap", Vector3(0.0, 0.85, 0.0), Vector3(0.095, 0.07, 0.095), _mats["cast_iron"], 200.0)


func _add_planter_bed_with_tree(parent: Node3D, pos: Vector3, jacaranda_bloom: bool, seed_idx: int) -> void:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)

	# Masonry stone planter wall + granite coping ledge + dark loam soil bed
	_add_box(p, "PlanterBody", Vector3(0.0, 0.26, 0.0), Vector3(2.4, 0.52, 3.2), _mats["planter_stone"], 280.0)
	_add_box(p, "PlanterCoping", Vector3(0.0, 0.54, 0.0), Vector3(2.58, 0.09, 3.38), _mats["kerb_stone"], 280.0)
	_add_box(p, "PlanterSoil", Vector3(0.0, 0.50, 0.0), Vector3(2.1, 0.06, 2.9), _mats["soil_loam"], 240.0)

	# Understory organic shrubs (overlapping soft ellipsoids)
	var shrub_offsets := [
		Vector3(-0.62, 0.68, -0.95),
		Vector3(0.58, 0.66, -0.82),
		Vector3(-0.55, 0.70, 0.88),
		Vector3(0.62, 0.65, 0.92),
		Vector3(0.0, 0.64, -1.05),
		Vector3(0.05, 0.66, 1.02),
	]
	for j in range(shrub_offsets.size()):
		var smat: StandardMaterial3D = _mats["foliage_olive"] if (j % 2 == 0) else _mats["foliage_sage"]
		_add_sphere(p, "Shrub_%d" % j, shrub_offsets[j], Vector3(0.42, 0.28, 0.44), smat, 240.0)

	# Forked organic trunk
	var lean_x: float = 0.08 if (seed_idx % 2 == 0) else -0.08
	var trunk := _add_cyl(p, "TrunkBase", Vector3(0.0, 1.75, 0.0), 0.14, 0.21, 2.6, _mats["bark_dark"], 320.0)
	trunk.rotation_degrees = Vector3(2.5, float(seed_idx * 37), lean_x * 22.0)

	var branch_specs := [
		{"pos": Vector3(-0.42, 3.25, -0.22), "rot": Vector3(-14.0, 0.0, 26.0), "len": 1.45, "r": 0.09},
		{"pos": Vector3(0.44, 3.30, 0.25), "rot": Vector3(16.0, 0.0, -24.0), "len": 1.40, "r": 0.09},
		{"pos": Vector3(0.08, 3.35, -0.42), "rot": Vector3(-22.0, 0.0, -8.0), "len": 1.35, "r": 0.08},
	]
	for b_i in range(branch_specs.size()):
		var bs: Dictionary = branch_specs[b_i]
		var br := _add_cyl(p, "Branch_%d" % b_i, bs["pos"], bs["r"] * 0.65, bs["r"], bs["len"], _mats["bark_dark"], 280.0)
		br.rotation_degrees = bs["rot"]

	# Multi-cluster organic canopy (18 varied leafy clusters — zero cones/pyramids)
	var canopy_clusters := [
		{"pos": Vector3(0.0, 4.35, 0.0), "scale": Vector3(1.05, 0.72, 1.00), "mat": "foliage_olive"},
		{"pos": Vector3(-1.15, 4.05, -0.50), "scale": Vector3(0.85, 0.62, 0.82), "mat": "foliage_sage"},
		{"pos": Vector3(1.18, 4.10, 0.46), "scale": Vector3(0.88, 0.64, 0.80), "mat": "foliage_olive"},
		{"pos": Vector3(-0.40, 4.12, 1.12), "scale": Vector3(0.82, 0.58, 0.78), "mat": "foliage_sage"},
		{"pos": Vector3(0.48, 4.08, -1.08), "scale": Vector3(0.84, 0.60, 0.80), "mat": "foliage_olive"},
		{"pos": Vector3(-0.85, 4.68, 0.52), "scale": Vector3(0.74, 0.54, 0.72), "mat": "foliage_jacaranda" if jacaranda_bloom else "foliage_sage"},
		{"pos": Vector3(0.82, 4.74, -0.40), "scale": Vector3(0.76, 0.56, 0.70), "mat": "foliage_jacaranda" if jacaranda_bloom else "foliage_olive"},
		{"pos": Vector3(0.08, 4.98, 0.14), "scale": Vector3(0.80, 0.52, 0.78), "mat": "foliage_jacaranda" if jacaranda_bloom else "foliage_sage"},
		{"pos": Vector3(-1.02, 3.78, 0.58), "scale": Vector3(0.68, 0.50, 0.70), "mat": "foliage_olive"},
		{"pos": Vector3(0.96, 3.82, -0.68), "scale": Vector3(0.70, 0.48, 0.68), "mat": "foliage_sage"},
		{"pos": Vector3(0.15, 4.62, -0.88), "scale": Vector3(0.68, 0.52, 0.66), "mat": "foliage_jacaranda" if jacaranda_bloom else "foliage_olive"},
		{"pos": Vector3(-1.55, 4.22, 0.10), "scale": Vector3(0.62, 0.46, 0.64), "mat": "foliage_olive"},
		{"pos": Vector3(1.52, 4.28, -0.12), "scale": Vector3(0.64, 0.48, 0.62), "mat": "foliage_sage"},
		{"pos": Vector3(-0.22, 4.78, 0.92), "scale": Vector3(0.66, 0.46, 0.64), "mat": "foliage_olive"},
		{"pos": Vector3(0.62, 4.42, 0.95), "scale": Vector3(0.64, 0.50, 0.62), "mat": "foliage_sage"},
		{"pos": Vector3(-0.68, 4.40, -0.95), "scale": Vector3(0.66, 0.48, 0.64), "mat": "foliage_olive"},
		{"pos": Vector3(-0.45, 5.12, -0.35), "scale": Vector3(0.58, 0.42, 0.56), "mat": "foliage_jacaranda" if jacaranda_bloom else "foliage_sage"},
		{"pos": Vector3(0.46, 5.08, 0.42), "scale": Vector3(0.60, 0.44, 0.58), "mat": "foliage_jacaranda" if jacaranda_bloom else "foliage_olive"},
	]
	for c_i in range(canopy_clusters.size()):
		var cl: Dictionary = canopy_clusters[c_i]
		_add_sphere(p, "Canopy_%02d" % c_i, cl["pos"], cl["scale"], _mats[cl["mat"]], 380.0)


func _add_teak_bench(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var bench := Node3D.new()
	bench.position = pos
	bench.rotation_degrees.y = yaw_deg
	parent.add_child(bench)

	# Cast-iron side frames & armrests
	for lx in [-0.78, 0.78]:
		_add_box(bench, "Leg_%d" % int(lx * 10.0), Vector3(lx, 0.24, 0.0), Vector3(0.08, 0.48, 0.56), _mats["cast_iron"], 220.0)
		_add_box(bench, "Arm_%d" % int(lx * 10.0), Vector3(lx, 0.56, -0.02), Vector3(0.07, 0.06, 0.50), _mats["cast_iron"], 220.0)
		_add_box(bench, "BackPost_%d" % int(lx * 10.0), Vector3(lx, 0.64, -0.24), Vector3(0.07, 0.42, 0.07), _mats["cast_iron"], 220.0)
	# Slatted Zimbabwean teak seat & backrest
	for sz in [-0.14, 0.02, 0.18]:
		_add_box(bench, "SeatSlat_%d" % int((sz + 1.0) * 100.0), Vector3(0.0, 0.46, sz), Vector3(1.80, 0.045, 0.12), _mats["teak_wood"], 220.0)
	for by in [0.64, 0.80]:
		_add_box(bench, "BackSlat_%d" % int(by * 100.0), Vector3(0.0, by, -0.22), Vector3(1.80, 0.11, 0.045), _mats["teak_wood"], 220.0)


func _add_wayfinding_plinth(parent: Node3D, pos: Vector3) -> void:
	var wf := Node3D.new()
	wf.name = "CivicWayfindingPlinth"
	wf.position = pos
	parent.add_child(wf)
	_add_box(wf, "Base", Vector3(0.0, 0.14, 0.0), Vector3(1.45, 0.28, 0.65), _mats["kerb_stone"], 240.0)
	_add_box(wf, "Monolith", Vector3(0.0, 1.32, 0.0), Vector3(1.15, 2.10, 0.28), _mats["plinth_terrazzo"], 260.0)
	_add_box(wf, "BrassHeader", Vector3(0.0, 2.26, 0.0), Vector3(1.18, 0.16, 0.31), _mats["brass_trim"], 240.0)
	_add_box(wf, "MapPanel", Vector3(0.0, 1.38, 0.0), Vector3(0.94, 1.24, 0.30), _mats["fascia_green"], 240.0)


func _add_streetlamp(parent: Node3D, pos: Vector3, yaw_deg: float, height: float, node_name: String) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	# Fluted cast-iron base plinth + tapered shaft + curved luminaire arm + warm-amber diffuser
	_add_cyl(root, "BasePlinth", Vector3(0.0, 0.45, 0.0), 0.16, 0.22, 0.90, _mats["cast_iron"], 260.0)
	_add_cyl(root, "Pole", Vector3(0.0, height * 0.5, 0.0), 0.075, 0.13, height, _mats["cast_iron"], 280.0)
	_add_box(root, "Arm", Vector3(0.0, height - 0.15, 0.55), Vector3(0.11, 0.11, 1.15), _mats["cast_iron"], 260.0)
	_add_box(root, "Hood", Vector3(0.0, height - 0.04, 1.05), Vector3(0.38, 0.14, 0.68), _mats["cast_iron"], 260.0)
	_add_box(root, "Diffuser", Vector3(0.0, height - 0.14, 1.05), Vector3(0.30, 0.08, 0.54), _mats["lamp_diffuser"], 260.0)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, height - 0.32, 1.05)
	light.light_color = Color(1.0, 0.85, 0.58)
	light.light_energy = 2.4
	light.omni_range = 20.0
	light.add_to_group("harare_streetlights")
	root.add_child(light)


func _add_box(parent: Node3D, n: String, pos: Vector3, size: Vector3, mat: Material, vis_dist: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.visibility_range_end = vis_dist
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, n: String, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material, vis_dist: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = 12
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.visibility_range_end = vis_dist
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, n: String, pos: Vector3, scale_vec: Vector3, mat: Material, vis_dist: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale_vec
	mi.material_override = mat
	mi.visibility_range_end = vis_dist
	parent.add_child(mi)
	return mi


func _apply_visibility_range(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = max_dist
	for child in node.get_children():
		_apply_visibility_range(child, max_dist)

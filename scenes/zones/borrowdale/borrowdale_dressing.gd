## MAP-44 (Borrowdale / Sam Levy's Village) Landmark, Courtyard & Arterial Dressing
##
## Places Blender-exported `.glb` hero landmarks (Sam Levy's Village Clock Tower
## and Borrowdale Park Racecourse Grandstand) with grounded architectural plinths,
## Sam Levy's Village courtyard & verge detailing, and Liberation Legacy Way
## (Borrowdale Road) arterial streetlights & street furniture using
## `HarareGeo.to_world(lat, lon)`.
##
## Standards:
## - ACES-calibrated Harare materials (albedo clamped for ACES Filmic tonemapping,
##   procedural FastNoiseLite micro-roughness/bump detail, no flat plastic surfaces).
## - All dusk/night lights registered in the `"harare_streetlights"` group for
##   `HarareDayNightCycle` control.
## - Zero static toy vehicles; zero faceted cylinder trees (organic multi-lobe
##   canopies with smooth shading only).
extends Node3D

const HERO_GLBS := [
	{
		"name": "SamLevysClockTower",
		"path": "res://assets/blender/borrowdale/sam_levys_clock_tower.glb",
		"lat": -17.76022,
		"lon": 31.08968,
		"yaw_deg": 180.0,
		# Matches verified GLB accessor bounds: X[-17.63, 17.75], Y[-0.3, 12.0], Z[-8.3, 20.72]
		"collider_size": Vector3(35.4, 12.3, 29.0),
		"collider_offset": Vector3(0.06, 6.15, 6.21),
		"plinth_size": Vector3(44.0, 0.22, 36.0),
		"plinth_offset": Vector3(0.06, 0.11, 6.21),
		"kind": "village"
	},
	{
		"name": "BorrowdaleRacecourseGrandstand",
		"path": "res://assets/blender/borrowdale/borrowdale_racecourse_grandstand.glb",
		"lat": -17.758,
		"lon": 31.0935,
		"yaw_deg": 15.0,
		# Matches verified GLB accessor bounds: X[-39.0, 39.0], Y[-0.2, 30.73], Z[-21.0, 25.5]
		"collider_size": Vector3(78.0, 30.9, 46.5),
		"collider_offset": Vector3(0.0, 15.45, 2.25),
		"plinth_size": Vector3(86.0, 0.20, 54.0),
		"plinth_offset": Vector3(0.0, 0.10, 2.25),
		"kind": "racecourse"
	}
]

# True OSM Liberation Legacy Way (Borrowdale Road) centerline nodes within Borrowdale bbox,
# paired with local road heading (degrees from -Z north, clockwise) and verge offset (+1 east / -1 west).
const ARTERIAL_STREETLIGHTS := [
	{"lat": -17.7652, "lon": 31.0872, "yaw": -8.0, "side": 1.0},
	{"lat": -17.7641, "lon": 31.0870, "yaw": -8.0, "side": -1.0},
	{"lat": -17.7630, "lon": 31.0869, "yaw": -7.0, "side": 1.0},
	{"lat": -17.7620, "lon": 31.0867, "yaw": -4.0, "side": -1.0},
	{"lat": -17.7611, "lon": 31.0866, "yaw": 5.0, "side": 1.0},
	{"lat": -17.7604, "lon": 31.0869, "yaw": 24.0, "side": -1.0},
	{"lat": -17.7596, "lon": 31.0874, "yaw": 29.0, "side": 1.0},
	{"lat": -17.7586, "lon": 31.0880, "yaw": 29.0, "side": -1.0},
	{"lat": -17.7577, "lon": 31.0885, "yaw": 29.0, "side": 1.0},
	{"lat": -17.7564, "lon": 31.0892, "yaw": 29.0, "side": -1.0},
	{"lat": -17.7554, "lon": 31.0898, "yaw": 31.0, "side": 1.0},
	{"lat": -17.7544, "lon": 31.0904, "yaw": 33.0, "side": -1.0},
	{"lat": -17.7534, "lon": 31.0911, "yaw": 34.0, "side": 1.0}
]

# Village entrance & Piers Road junction streetlights
const VILLAGE_APPROACH_LIGHTS := [
	{"lat": -17.7607, "lon": 31.0881, "yaw": 90.0},
	{"lat": -17.7601, "lon": 31.0886, "yaw": 0.0},
	{"lat": -17.7597, "lon": 31.0895, "yaw": 180.0},
	{"lat": -17.7575, "lon": 31.0896, "yaw": 100.0},
	{"lat": -17.7571, "lon": 31.0912, "yaw": 100.0}
]

# Key Borrowdale street-sign junctions
const STREET_SIGNS := [
	{"lat": -17.7606, "lon": 31.0870, "yaw": 24.0, "name": "Sign_LiberationLegacy_SLV"},
	{"lat": -17.7578, "lon": 31.0886, "yaw": 29.0, "name": "Sign_LiberationLegacy_Piers"},
	{"lat": -17.7618, "lon": 31.0865, "yaw": -6.0, "name": "Sign_EdinburghRd"}
]

# Dressed-stone & precast Borrowdale perimeter walls along Liberation Legacy Way & Village frontage
const ESTATE_WALL_SEGMENTS := [
	{"lat": -17.7634, "lon": 31.0872, "yaw": -8.0, "length": 34.0},
	{"lat": -17.7624, "lon": 31.0870, "yaw": -5.0, "length": 30.0},
	{"lat": -17.7591, "lon": 31.0874, "yaw": 29.0, "length": 32.0},
	{"lat": -17.7569, "lon": 31.0886, "yaw": 29.0, "length": 36.0}
]

var _mats: Dictionary = {}


func _ready() -> void:
	# Keep dressing anchored at world origin (0,0,0) because ZoneBuilder moves
	# the parent ZoneRoot to zone_center_world(data); prevents 2x HarareGeo offset.
	top_level = true
	position = Vector3.ZERO
	_build_shared_materials()
	_place_blender_landmarks()
	_build_sam_levys_courtyard()
	_build_racecourse_apron_details()
	_place_arterial_streetlights()
	_place_borrowdale_road_furniture()


# -----------------------------------------------------------------------------
# ACES-Calibrated Harare Materials
# -----------------------------------------------------------------------------
func _make_noise_bump(freq: float, seed_val: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = 2.8
	tex.noise = noise
	return tex


func _make_pbr_mat(
	albedo: Color,
	roughness: float,
	metallic: float = 0.0,
	bump_freq: float = 0.0,
	bump_seed: int = 1,
	uv_scale: Vector3 = Vector3(1.0, 1.0, 1.0)
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	m.metallic = metallic
	m.uv1_scale = uv_scale
	if bump_freq > 0.0:
		m.normal_enabled = true
		m.normal_scale = 0.35
		m.normal_texture = _make_noise_bump(bump_freq, bump_seed)
	return m


func _build_shared_materials() -> void:
	# Warm Harare sandstone / terracotta courtyard pavers (clamped for ACES Filmic)
	_mats["paver_sandstone"] = _make_pbr_mat(Color(0.36, 0.31, 0.25), 0.86, 0.0, 0.16, 11, Vector3(8.0, 8.0, 1.0))
	_mats["paver_terracotta"] = _make_pbr_mat(Color(0.37, 0.21, 0.15), 0.84, 0.0, 0.20, 17, Vector3(6.0, 6.0, 1.0))
	_mats["granite_kerb"] = _make_pbr_mat(Color(0.32, 0.33, 0.34), 0.78, 0.0, 0.22, 23)
	_mats["concrete_weathered"] = _make_pbr_mat(Color(0.38, 0.37, 0.35), 0.88, 0.0, 0.18, 29)
	_mats["durawall_stone"] = _make_pbr_mat(Color(0.58, 0.53, 0.45), 0.88, 0.0, 0.20, 31)
	_mats["highveld_soil"] = _make_pbr_mat(Color(0.42, 0.23, 0.14), 0.94, 0.0, 0.26, 37)
	_mats["turf_green"] = _make_pbr_mat(Color(0.20, 0.34, 0.16), 0.92, 0.0, 0.24, 41)

	# Architectural metals & timber
	_mats["galv_steel"] = _make_pbr_mat(Color(0.42, 0.44, 0.46), 0.38, 0.78)
	_mats["cast_iron"] = _make_pbr_mat(Color(0.14, 0.15, 0.16), 0.44, 0.72)
	_mats["teak_wood"] = _make_pbr_mat(Color(0.36, 0.22, 0.12), 0.68, 0.0, 0.12, 43)
	_mats["canvas_cream"] = _make_pbr_mat(Color(0.56, 0.51, 0.43), 0.88, 0.0)
	_mats["rail_white"] = _make_pbr_mat(Color(0.74, 0.73, 0.70), 0.62, 0.0)
	_mats["sign_blue"] = _make_pbr_mat(Color(0.08, 0.24, 0.48), 0.42, 0.12)
	_mats["sign_white"] = _make_pbr_mat(Color(0.76, 0.76, 0.75), 0.45, 0.05)

	# Organic foliage & bougainvillea (ACES-safe natural greens & accents)
	_mats["bark_brown"] = _make_pbr_mat(Color(0.24, 0.18, 0.13), 0.92, 0.0, 0.30, 53)
	_mats["foliage_deep"] = _make_pbr_mat(Color(0.14, 0.26, 0.12), 0.86, 0.0, 0.22, 59)
	_mats["foliage_mid"] = _make_pbr_mat(Color(0.21, 0.35, 0.16), 0.84, 0.0, 0.22, 61)
	_mats["bougainvillea"] = _make_pbr_mat(Color(0.42, 0.07, 0.19), 0.84, 0.0, 0.28, 67)

	# Emissive warm LED/lantern diffusers (balanced for ACES glow)
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(0.95, 0.88, 0.72)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.84, 0.56)
	lamp.emission_energy_multiplier = 2.2
	_mats["lamp_warm"] = lamp

	var bollard_lamp := StandardMaterial3D.new()
	bollard_lamp.albedo_color = Color(0.94, 0.86, 0.68)
	bollard_lamp.emission_enabled = true
	bollard_lamp.emission = Color(1.0, 0.80, 0.48)
	bollard_lamp.emission_energy_multiplier = 1.6
	_mats["bollard_warm"] = bollard_lamp


# -----------------------------------------------------------------------------
# Hero Landmarks + Grounded Plinth Bases
# -----------------------------------------------------------------------------
func _place_blender_landmarks() -> void:
	for spec in HERO_GLBS:
		var holder := Node3D.new()
		holder.name = spec["name"]
		holder.position = HarareGeo.to_world(spec["lat"], spec["lon"])
		holder.rotation_degrees.y = spec["yaw_deg"]
		add_child(holder)

		# Grounded architectural apron/plinth flush with y = 0
		var p_size: Vector3 = spec["plinth_size"]
		var p_off: Vector3 = spec["plinth_offset"]
		var plinth_mat: Material = _mats["paver_sandstone"] if spec["kind"] == "village" else _mats["concrete_weathered"]
		_add_box(holder, "GroundedPlinth", p_size, p_off, plinth_mat, 650.0)

		# Perimeter granite kerb framing the plinth
		var kerb_h := 0.24
		var kerb_w := 0.45
		_add_box(holder, "KerbN", Vector3(p_size.x + kerb_w, kerb_h, kerb_w), p_off + Vector3(0.0, 0.01, -p_size.z * 0.5), _mats["granite_kerb"], 420.0)
		_add_box(holder, "KerbS", Vector3(p_size.x + kerb_w, kerb_h, kerb_w), p_off + Vector3(0.0, 0.01, p_size.z * 0.5), _mats["granite_kerb"], 420.0)
		_add_box(holder, "KerbW", Vector3(kerb_w, kerb_h, p_size.z), p_off + Vector3(-p_size.x * 0.5, 0.01, 0.0), _mats["granite_kerb"], 420.0)
		_add_box(holder, "KerbE", Vector3(kerb_w, kerb_h, p_size.z), p_off + Vector3(p_size.x * 0.5, 0.01, 0.0), _mats["granite_kerb"], 420.0)

		if ResourceLoader.exists(spec["path"]):
			var packed := load(spec["path"]) as PackedScene
			if packed != null:
				var inst := packed.instantiate()
				# Lift 0.14 m so GLB base slab (-0.2/-0.3 m) seats cleanly into the plinth
				inst.position.y = 0.14
				holder.add_child(inst)
				_apply_visibility_range(inst, 950.0)

		# Accurate StaticBody3D collider aligned to verified GLB bounds
		var body := StaticBody3D.new()
		body.name = "HeroCollider"
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec["collider_size"]
		shape.shape = box
		shape.position = spec["collider_offset"]
		body.add_child(shape)
		holder.add_child(body)


# -----------------------------------------------------------------------------
# Sam Levy's Village Courtyard & Promenade Detailing
# -----------------------------------------------------------------------------
func _build_sam_levys_courtyard() -> void:
	var root := Node3D.new()
	root.name = "SamLevysCourtyard"
	root.position = HarareGeo.to_world(-17.76022, 31.08968)
	add_child(root)

	# Extended southern & northern courtyard promenades cleanly within open Village plaza
	_add_box(root, "SouthPromenade", Vector3(34.0, 0.08, 14.0), Vector3(4.0, 0.04, 30.5), _mats["paver_sandstone"], 500.0)
	_add_box(root, "TerracottaInlayCenter", Vector3(12.0, 0.09, 10.0), Vector3(4.0, 0.045, 30.5), _mats["paver_terracotta"], 420.0)
	_add_box(root, "NorthPromenade", Vector3(40.0, 0.08, 22.0), Vector3(0.0, 0.04, -35.0), _mats["paver_sandstone"], 500.0)
	_add_box(root, "NorthTerracottaInlay", Vector3(14.0, 0.09, 12.0), Vector3(0.0, 0.045, -35.0), _mats["paver_terracotta"], 420.0)

	# Raised masonry planters with organic bougainvillea & multi-lobe courtyard shrubs
	var planter_offsets := [
		Vector3(-13.0, 0.0, -27.5),
		Vector3(13.0, 0.0, -27.5),
		Vector3(-13.0, 0.0, -42.0),
		Vector3(13.0, 0.0, -42.0)
	]
	for i in range(planter_offsets.size()):
		_add_courtyard_planter(root, "Planter_%02d" % i, planter_offsets[i], i)

	# Organic shade trees flanking the outer courtyard corners (smooth multi-lobe crowns)
	var tree_offsets := [
		Vector3(-21.5, 0.0, -26.0),
		Vector3(21.5, 0.0, -26.0),
		Vector3(-21.5, 0.0, -44.0),
		Vector3(21.5, 0.0, -44.0),
		Vector3(24.5, 0.0, -8.0),
		Vector3(-24.5, 0.0, -8.0)
	]
	for i in range(tree_offsets.size()):
		_add_organic_courtyard_tree(root, "CourtyardTree_%02d" % i, tree_offsets[i], i)

	# Zimbabwean teak & cast-iron courtyard benches
	var bench_specs := [
		{"pos": Vector3(-8.5, 0.08, -29.0), "yaw": 90.0},
		{"pos": Vector3(8.5, 0.08, -29.0), "yaw": -90.0},
		{"pos": Vector3(-8.5, 0.08, -40.5), "yaw": 90.0},
		{"pos": Vector3(8.5, 0.08, -40.5), "yaw": -90.0}
	]
	for i in range(bench_specs.size()):
		_add_courtyard_bench(root, "Bench_%02d" % i, bench_specs[i]["pos"], bench_specs[i]["yaw"])

	# Cafe terrace shade pergolas on the eastern & western courtyard wings
	_add_cafe_pergola(root, "CafePergola_East", Vector3(14.0, 0.08, -34.5))
	_add_cafe_pergola(root, "CafePergola_West", Vector3(-14.0, 0.08, -34.5))

	# Village directory kiosk at the northern courtyard promenade entrance
	_add_directory_kiosk(root, "VillageDirectoryKiosk", Vector3(0.0, 0.08, -44.0))

	# Cast-iron heritage bollard lights + warm arcade architectural uplights
	var bollard_offsets := [
		Vector3(-9.8, 0.08, -25.5),
		Vector3(9.8, 0.08, -25.5),
		Vector3(-9.8, 0.08, -34.5),
		Vector3(9.8, 0.08, -34.5),
		Vector3(-9.8, 0.08, -43.5),
		Vector3(9.8, 0.08, -43.5)
	]
	for i in range(bollard_offsets.size()):
		_add_bollard_light(root, "Bollard_%02d" % i, bollard_offsets[i], i % 2 == 0)

	# Warm grazing uplights on Sam Levy's Clock Tower facades for low-light realism
	var uplight_positions := [
		Vector3(-8.5, 3.6, -23.0),
		Vector3(8.5, 3.6, -23.0),
		Vector3(0.0, 6.0, -23.5)
	]
	for idx in range(uplight_positions.size()):
		var uplight := OmniLight3D.new()
		uplight.name = "ClockTowerUplight_%d" % idx
		uplight.position = uplight_positions[idx]
		uplight.light_color = Color(1.0, 0.85, 0.62)
		uplight.light_energy = 2.6
		uplight.omni_range = 24.0
		uplight.add_to_group("harare_streetlights")
		root.add_child(uplight)


func _add_courtyard_planter(parent: Node3D, node_name: String, pos: Vector3, seed_idx: int) -> void:
	var p := Node3D.new()
	p.name = node_name
	p.position = pos
	parent.add_child(p)

	# Terracotta brick planter wall + sandstone coping + highveld red soil bed
	_add_box(p, "Wall", Vector3(4.2, 0.62, 2.2), Vector3(0.0, 0.31, 0.0), _mats["paver_terracotta"], 260.0)
	_add_box(p, "Coping", Vector3(4.42, 0.10, 2.42), Vector3(0.0, 0.65, 0.0), _mats["paver_sandstone"], 260.0)
	_add_box(p, "Soil", Vector3(3.8, 0.08, 1.8), Vector3(0.0, 0.60, 0.0), _mats["highveld_soil"], 220.0)

	# Trimmed manicured hedge base + clustered organic foliage & subtle bougainvillea blossoms
	_add_box(p, "HedgeBase", Vector3(3.45, 0.36, 1.35), Vector3(0.0, 0.78, 0.0), _mats["foliage_deep"], 220.0)
	var lobe_positions := [
		Vector3(-1.25, 0.98, -0.18),
		Vector3(-0.65, 1.05, 0.16),
		Vector3(0.0, 1.08, -0.08),
		Vector3(0.68, 1.03, 0.18),
		Vector3(1.25, 0.97, -0.12),
		Vector3(-0.32, 1.14, 0.22),
		Vector3(0.36, 1.12, -0.22)
	]
	for j in range(lobe_positions.size()):
		var r := 0.28 + float((seed_idx + j) % 3) * 0.05
		var mat: Material = _mats["foliage_deep"] if j % 2 == 0 else _mats["foliage_mid"]
		if j >= 5:
			mat = _mats["bougainvillea"]
			r = 0.21
		_add_organic_lobe(p, "Shrub_%d" % j, lobe_positions[j], Vector3(r * 1.25, r * 0.78, r * 1.1), mat, 220.0)


func _add_organic_courtyard_tree(parent: Node3D, node_name: String, pos: Vector3, seed_idx: int) -> void:
	var t := Node3D.new()
	t.name = node_name
	t.position = pos
	parent.add_child(t)

	# Tree pit granite surround + soil mulch
	_add_box(t, "PitSurround", Vector3(2.4, 0.12, 2.4), Vector3(0.0, 0.06, 0.0), _mats["granite_kerb"], 260.0)
	_add_box(t, "PitSoil", Vector3(2.0, 0.13, 2.0), Vector3(0.0, 0.065, 0.0), _mats["highveld_soil"], 220.0)

	# Smooth high-segment tapered trunk + 3 splayed primary boughs (no low-poly cylinder look)
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.radial_segments = 14
	tm.rings = 4
	tm.bottom_radius = 0.28
	tm.top_radius = 0.16
	tm.height = 3.4
	trunk.mesh = tm
	trunk.position.y = 1.7
	trunk.material_override = _mats["bark_brown"]
	trunk.visibility_range_end = 360.0
	t.add_child(trunk)

	var bough_dirs := [
		Vector3(0.65, 3.6, 0.35),
		Vector3(-0.62, 3.7, 0.30),
		Vector3(0.10, 3.8, -0.68)
	]
	for b_idx in range(bough_dirs.size()):
		var bough := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.radial_segments = 10
		bm.bottom_radius = 0.12
		bm.top_radius = 0.06
		bm.height = 1.65
		bough.mesh = bm
		var dir: Vector3 = bough_dirs[b_idx]
		bough.position = Vector3(dir.x * 0.55, 3.35, dir.z * 0.55)
		bough.rotation_degrees = Vector3(dir.z * 38.0, 0.0, -dir.x * 38.0)
		bough.material_override = _mats["bark_brown"]
		bough.visibility_range_end = 320.0
		t.add_child(bough)

	# Asymmetric multi-lobe organic canopy (7 overlapping smooth spheres)
	var crown_lobes := [
		{"off": Vector3(0.0, 5.2, 0.0), "scale": Vector3(2.3, 1.5, 2.2), "mat": "foliage_deep"},
		{"off": Vector3(1.35, 4.7, 0.65), "scale": Vector3(1.75, 1.25, 1.65), "mat": "foliage_mid"},
		{"off": Vector3(-1.30, 4.8, 0.55), "scale": Vector3(1.80, 1.28, 1.70), "mat": "foliage_deep"},
		{"off": Vector3(0.25, 4.9, -1.35), "scale": Vector3(1.70, 1.20, 1.75), "mat": "foliage_mid"},
		{"off": Vector3(-0.85, 5.6, -0.55), "scale": Vector3(1.45, 1.15, 1.40), "mat": "foliage_mid"},
		{"off": Vector3(0.95, 5.5, -0.40), "scale": Vector3(1.40, 1.10, 1.35), "mat": "foliage_deep"},
		{"off": Vector3(0.0, 6.0, 0.25), "scale": Vector3(1.35, 0.95, 1.30), "mat": "foliage_mid"}
	]
	var yaw_offset := float(seed_idx * 47 % 360)
	var canopy_root := Node3D.new()
	canopy_root.rotation_degrees.y = yaw_offset
	t.add_child(canopy_root)
	for j in range(crown_lobes.size()):
		var cl: Dictionary = crown_lobes[j]
		_add_organic_lobe(canopy_root, "Crown_%d" % j, cl["off"], cl["scale"], _mats[cl["mat"]], 460.0)


func _add_courtyard_bench(parent: Node3D, node_name: String, pos: Vector3, yaw_deg: float) -> void:
	var b := Node3D.new()
	b.name = node_name
	b.position = pos
	b.rotation_degrees.y = yaw_deg
	parent.add_child(b)

	# Cast-iron side frames
	_add_box(b, "LegL", Vector3(0.08, 0.44, 0.52), Vector3(-0.82, 0.22, 0.0), _mats["cast_iron"], 180.0)
	_add_box(b, "LegR", Vector3(0.08, 0.44, 0.52), Vector3(0.82, 0.22, 0.0), _mats["cast_iron"], 180.0)
	_add_box(b, "BackPostL", Vector3(0.06, 0.46, 0.06), Vector3(-0.82, 0.64, -0.22), _mats["cast_iron"], 180.0)
	_add_box(b, "BackPostR", Vector3(0.06, 0.46, 0.06), Vector3(0.82, 0.64, -0.22), _mats["cast_iron"], 180.0)
	# Slatted Zimbabwean teak seat & backrest
	_add_box(b, "SeatSlat1", Vector3(1.85, 0.05, 0.16), Vector3(0.0, 0.45, -0.14), _mats["teak_wood"], 180.0)
	_add_box(b, "SeatSlat2", Vector3(1.85, 0.05, 0.16), Vector3(0.0, 0.45, 0.05), _mats["teak_wood"], 180.0)
	_add_box(b, "SeatSlat3", Vector3(1.85, 0.05, 0.12), Vector3(0.0, 0.45, 0.21), _mats["teak_wood"], 180.0)
	_add_box(b, "BackSlat1", Vector3(1.85, 0.14, 0.05), Vector3(0.0, 0.66, -0.21), _mats["teak_wood"], 180.0)
	_add_box(b, "BackSlat2", Vector3(1.85, 0.14, 0.05), Vector3(0.0, 0.83, -0.22), _mats["teak_wood"], 180.0)


func _add_cafe_pergola(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = node_name
	g.position = pos
	parent.add_child(g)

	# 4 corner timber/iron posts + slatted beam pergola + cream shade canvas
	var corners := [Vector3(-2.6, 0.0, -2.1), Vector3(2.6, 0.0, -2.1), Vector3(-2.6, 0.0, 2.1), Vector3(2.6, 0.0, 2.1)]
	for i in range(corners.size()):
		var c: Vector3 = corners[i]
		_add_box(g, "PostPlinth_%d" % i, Vector3(0.32, 0.36, 0.32), c + Vector3(0.0, 0.18, 0.0), _mats["granite_kerb"], 240.0)
		_add_box(g, "Post_%d" % i, Vector3(0.14, 2.85, 0.14), c + Vector3(0.0, 1.52, 0.0), _mats["teak_wood"], 280.0)

	_add_box(g, "BeamN", Vector3(5.6, 0.18, 0.16), Vector3(0.0, 2.95, -2.1), _mats["teak_wood"], 280.0)
	_add_box(g, "BeamS", Vector3(5.6, 0.18, 0.16), Vector3(0.0, 2.95, 2.1), _mats["teak_wood"], 280.0)
	_add_box(g, "BeamW", Vector3(0.16, 0.18, 4.5), Vector3(-2.6, 2.95, 0.0), _mats["teak_wood"], 280.0)
	_add_box(g, "BeamE", Vector3(0.16, 0.18, 4.5), Vector3(2.6, 2.95, 0.0), _mats["teak_wood"], 280.0)
	_add_box(g, "ShadeCanvas", Vector3(5.1, 0.06, 4.0), Vector3(0.0, 3.06, 0.0), _mats["canvas_cream"], 300.0)

	# Two cafe tables under the pergola
	for tx in [-1.1, 1.1]:
		_add_box(g, "TablePed_%.1f" % tx, Vector3(0.12, 0.72, 0.12), Vector3(tx, 0.36, 0.0), _mats["cast_iron"], 180.0)
		_add_box(g, "TableTop_%.1f" % tx, Vector3(0.95, 0.05, 0.95), Vector3(tx, 0.74, 0.0), _mats["teak_wood"], 180.0)


func _add_directory_kiosk(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var k := Node3D.new()
	k.name = node_name
	k.position = pos
	parent.add_child(k)

	_add_box(k, "Base", Vector3(1.8, 0.55, 0.55), Vector3(0.0, 0.275, 0.0), _mats["paver_terracotta"], 240.0)
	_add_box(k, "Frame", Vector3(1.65, 1.55, 0.18), Vector3(0.0, 1.32, 0.0), _mats["cast_iron"], 240.0)
	_add_box(k, "BoardFace", Vector3(1.48, 1.32, 0.20), Vector3(0.0, 1.34, 0.0), _mats["sign_white"], 240.0)
	_add_box(k, "HeaderBar", Vector3(1.52, 0.24, 0.22), Vector3(0.0, 1.92, 0.0), _mats["sign_blue"], 240.0)
	_add_box(k, "CanopyCap", Vector3(2.0, 0.10, 0.72), Vector3(0.0, 2.15, 0.0), _mats["cast_iron"], 240.0)


func _add_bollard_light(parent: Node3D, node_name: String, pos: Vector3, emit_omni: bool) -> void:
	var bl := Node3D.new()
	bl.name = node_name
	bl.position = pos
	parent.add_child(bl)

	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.radial_segments = 12
	cyl.bottom_radius = 0.11
	cyl.top_radius = 0.085
	cyl.height = 0.78
	body.mesh = cyl
	body.position.y = 0.39
	body.material_override = _mats["cast_iron"]
	body.visibility_range_end = 180.0
	bl.add_child(body)

	var lens := MeshInstance3D.new()
	var lcyl := CylinderMesh.new()
	lcyl.radial_segments = 12
	lcyl.bottom_radius = 0.082
	lcyl.top_radius = 0.082
	lcyl.height = 0.18
	lens.mesh = lcyl
	lens.position.y = 0.87
	lens.material_override = _mats["bollard_warm"]
	lens.visibility_range_end = 180.0
	bl.add_child(lens)

	var cap := MeshInstance3D.new()
	var ccyl := CylinderMesh.new()
	ccyl.radial_segments = 12
	ccyl.bottom_radius = 0.11
	ccyl.top_radius = 0.04
	ccyl.height = 0.07
	cap.mesh = ccyl
	cap.position.y = 0.99
	cap.material_override = _mats["cast_iron"]
	cap.visibility_range_end = 180.0
	bl.add_child(cap)

	if emit_omni:
		var light := OmniLight3D.new()
		light.position.y = 0.95
		light.light_color = Color(1.0, 0.84, 0.56)
		light.light_energy = 1.15
		light.omni_range = 10.5
		light.add_to_group("harare_streetlights")
		bl.add_child(light)


# -----------------------------------------------------------------------------
# Borrowdale Park Racecourse Concourse & Track Rail Detailing
# -----------------------------------------------------------------------------
func _build_racecourse_apron_details() -> void:
	var root := Node3D.new()
	root.name = "BorrowdaleRacecourseApron"
	root.position = HarareGeo.to_world(-17.758, 31.0935)
	root.rotation_degrees.y = 15.0
	add_child(root)

	# Turf track verge apron in front of the grandstand concourse
	_add_box(root, "TrackTurfStrip", Vector3(104.0, 0.05, 18.0), Vector3(0.0, 0.025, 38.5), _mats["turf_green"], 650.0)

	# Iconic white-painted Borrowdale Park running rail along the front verge
	var rail_z := 29.8
	_add_box(root, "RunningRailTop", Vector3(96.0, 0.10, 0.08), Vector3(0.0, 1.12, rail_z), _mats["rail_white"], 480.0)
	_add_box(root, "RunningRailMid", Vector3(96.0, 0.08, 0.07), Vector3(0.0, 0.68, rail_z), _mats["rail_white"], 480.0)
	for i in range(-12, 13):
		var px := float(i) * 4.0
		_add_box(root, "RailPost_%d" % (i + 12), Vector3(0.09, 1.20, 0.09), Vector3(px, 0.60, rail_z), _mats["rail_white"], 400.0)

	# Concourse warm night lighting along grandstand facade
	for sx in [-24.0, 0.0, 24.0]:
		var fl := OmniLight3D.new()
		fl.position = Vector3(sx, 8.5, 24.0)
		fl.light_color = Color(1.0, 0.90, 0.74)
		fl.light_energy = 2.4
		fl.omni_range = 30.0
		fl.add_to_group("harare_streetlights")
		root.add_child(fl)


# -----------------------------------------------------------------------------
# Liberation Legacy Way (Borrowdale Rd) & Approach Arterial Streetlights
# -----------------------------------------------------------------------------
func _place_arterial_streetlights() -> void:
	var idx := 0
	for spec in ARTERIAL_STREETLIGHTS:
		var base_pos: Vector3 = HarareGeo.to_world(float(spec["lat"]), float(spec["lon"]))
		var yaw_deg: float = float(spec["yaw"])
		var side: float = float(spec["side"])
		var yaw_rad: float = deg_to_rad(yaw_deg)
		# Road right-hand perpendicular vector (+X rotated by yaw)
		var right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
		var verge_pos: Vector3 = base_pos + right * (side * 8.5)
		var arm_yaw: float = yaw_deg + (180.0 if side > 0.0 else 0.0)
		_spawn_arterial_lamp(verge_pos, arm_yaw, "ArterialLight_%02d" % idx)
		idx += 1

	for spec in VILLAGE_APPROACH_LIGHTS:
		var pos := HarareGeo.to_world(spec["lat"], spec["lon"])
		_spawn_arterial_lamp(pos, spec["yaw"], "ApproachLight_%02d" % idx)
		idx += 1


func _spawn_arterial_lamp(pos: Vector3, yaw_deg: float, node_name: String) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)

	# Chamfered concrete plinth base
	_add_box(root, "ConcreteBase", Vector3(0.46, 0.52, 0.46), Vector3(0.0, 0.26, 0.0), _mats["concrete_weathered"], 240.0)

	# Tapered galvanized steel arterial mast (8.6 m)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.radial_segments = 10
	cyl.top_radius = 0.075
	cyl.bottom_radius = 0.135
	cyl.height = 8.4
	pole.mesh = cyl
	pole.position.y = 4.65
	pole.material_override = _mats["galv_steel"]
	pole.visibility_range_end = 340.0
	root.add_child(pole)

	# Angled cantilever luminaire arm reaching over road verge (+X local)
	var arm := MeshInstance3D.new()
	var arm_box := BoxMesh.new()
	arm_box.size = Vector3(1.65, 0.09, 0.09)
	arm.mesh = arm_box
	arm.position = Vector3(0.80, 8.85, 0.0)
	arm.rotation_degrees.z = 8.0
	arm.material_override = _mats["galv_steel"]
	arm.visibility_range_end = 340.0
	root.add_child(arm)

	# Sleek cobra-head housing + warm LED diffuser
	_add_box(root, "CobraHousing", Vector3(0.76, 0.14, 0.34), Vector3(1.62, 8.98, 0.0), _mats["galv_steel"], 320.0)
	_add_box(root, "LedLens", Vector3(0.56, 0.05, 0.26), Vector3(1.62, 8.89, 0.0), _mats["lamp_warm"], 320.0)

	var light := OmniLight3D.new()
	light.position = Vector3(1.62, 8.55, 0.0)
	light.light_color = Color(1.0, 0.88, 0.66)
	light.light_energy = 2.4
	light.omni_range = 22.0
	light.add_to_group("harare_streetlights")
	root.add_child(light)


# -----------------------------------------------------------------------------
# Borrowdale Road Furniture: Estate Walls, Street Signs & Commuter Shelter
# -----------------------------------------------------------------------------
func _place_borrowdale_road_furniture() -> void:
	# Dressed-stone / precast Harare perimeter walls along Borrowdale Road verges
	for i in range(ESTATE_WALL_SEGMENTS.size()):
		var w: Dictionary = ESTATE_WALL_SEGMENTS[i]
		var wall_root := Node3D.new()
		wall_root.name = "EstateWall_%02d" % i
		wall_root.position = HarareGeo.to_world(w["lat"], w["lon"])
		wall_root.rotation_degrees.y = w["yaw"]
		add_child(wall_root)

		var len_m: float = w["length"]
		# Main wall panel + coping stone + periodic piers
		_add_box(wall_root, "Panel", Vector3(0.28, 2.10, len_m), Vector3(0.0, 1.05, 0.0), _mats["durawall_stone"], 380.0)
		_add_box(wall_root, "Coping", Vector3(0.38, 0.12, len_m + 0.2), Vector3(0.0, 2.16, 0.0), _mats["granite_kerb"], 360.0)
		var pier_count := int(len_m / 6.0)
		for p_idx in range(pier_count + 1):
			var pz := -len_m * 0.5 + float(p_idx) * (len_m / float(max(1, pier_count)))
			_add_box(wall_root, "Pier_%d" % p_idx, Vector3(0.46, 2.28, 0.46), Vector3(0.0, 1.14, pz), _mats["durawall_stone"], 360.0)

	# Blue-and-white Harare street-name signposts
	for s in STREET_SIGNS:
		var sr := Node3D.new()
		sr.name = s["name"]
		sr.position = HarareGeo.to_world(s["lat"], s["lon"])
		sr.rotation_degrees.y = s["yaw"]
		add_child(sr)
		_add_box(sr, "Post", Vector3(0.07, 2.6, 0.07), Vector3(0.0, 1.3, 0.0), _mats["galv_steel"], 220.0)
		_add_box(sr, "BladeN", Vector3(0.85, 0.20, 0.04), Vector3(0.35, 2.45, 0.0), _mats["sign_blue"], 220.0)
		_add_box(sr, "BladeE", Vector3(0.04, 0.20, 0.78), Vector3(0.0, 2.24, 0.32), _mats["sign_blue"], 220.0)

	# Covered commuter shelter on Liberation Legacy Way verge near Sam Levy's Village entrance
	var shelter := Node3D.new()
	shelter.name = "BorrowdaleRdCommuterShelter"
	shelter.position = HarareGeo.to_world(-17.7609, 31.0870)
	shelter.rotation_degrees.y = 14.0
	add_child(shelter)
	_add_box(shelter, "Pad", Vector3(2.2, 0.12, 5.2), Vector3(0.0, 0.06, 0.0), _mats["concrete_weathered"], 300.0)
	_add_box(shelter, "BackWall", Vector3(0.12, 2.35, 4.6), Vector3(0.85, 1.24, 0.0), _mats["galv_steel"], 300.0)
	_add_box(shelter, "Canopy", Vector3(2.15, 0.12, 5.0), Vector3(0.0, 2.48, 0.0), _mats["cast_iron"], 320.0)
	_add_box(shelter, "PostN", Vector3(0.10, 2.4, 0.10), Vector3(-0.75, 1.24, -2.1), _mats["galv_steel"], 280.0)
	_add_box(shelter, "PostS", Vector3(0.10, 2.4, 0.10), Vector3(-0.75, 1.24, 2.1), _mats["galv_steel"], 280.0)
	_add_box(shelter, "Bench", Vector3(0.45, 0.44, 3.6), Vector3(0.42, 0.34, 0.0), _mats["teak_wood"], 240.0)


# -----------------------------------------------------------------------------
# Geometry Helpers
# -----------------------------------------------------------------------------
func _add_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	vis_end: float
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.visibility_range_end = vis_end
	parent.add_child(mi)
	return mi


func _add_organic_lobe(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	scale_vec: Vector3,
	mat: Material,
	vis_end: float
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 10
	mi.mesh = sm
	mi.position = pos
	mi.scale = scale_vec
	mi.material_override = mat
	mi.visibility_range_end = vis_end
	parent.add_child(mi)
	return mi


func _apply_visibility_range(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = max_dist
	for child in node.get_children():
		_apply_visibility_range(child, max_dist)

extends Node3D
## =============================================================================
## MAP-52 (Avondale / Mount Pleasant / Alexandra Park) Landmark & Street Dressing
## -----------------------------------------------------------------------------
## ACES-calibrated Harare civic, retail, campus, and suburban street dressing:
##   1. Rebuilt pure-core Blender GLB hero landmarks on grounded travertine/granite
##      plinths with Layer-1 StaticBody3D colliders:
##      - Avondale Clock Pavilion (Avondale Shopping Centre forecourt)
##      - University of Zimbabwe Great Hall (Mount Pleasant campus ceremonial lawn)
##   2. Organic multi-tier Jacaranda avenues (tapered trunks + diverging boughs +
##      multi-cluster ellipsoid blossom/foliage canopies + curbed tree pits —
##      zero faceted cylinder trees) along King George Rd, Sam Nujoma St,
##      Churchill Ave, and Mount Pleasant Drive.
##   3. Grounded Avondale Craft Market timber-and-steel pergolas and Alexandra
##      Park / Belgravia curbed green verges with stone-pad benches.
##   4. Corridor streetlights registered in `"harare_streetlights"` for dusk/dawn
##      and load-shedding hooks, including seam-approach lighting toward CBD
##      fringe (south), Marlborough / MAP-61 (west), and Vainona / MAP-64 (north).
##
## Coordinate contract (MAP_CONTRACT.md):
##   - 1 unit = 1 metre, +X east, -Z north, +Y up, ground y = 0.0.
##   - Every prop is converted via HarareGeo.to_world(lat, lon) relative to the
##     ZoneRoot center (-17.7930, 31.0430) so global_position matches HarareGeo
##     world coordinates to the millimetre.
##   - Zero static toy vehicles; zero unapproved third-party assets.
## =============================================================================

const ZONE_CENTER_LAT: float = -17.7930
const ZONE_CENTER_LON: float = 31.0430

const HERO_GLBS: Array[Dictionary] = [
	{
		"name": "AvondaleClockPavilion",
		"path": "res://assets/blender/avondale_mount_pleasant/avondale_clock_pavilion.glb",
		"lat": -17.80209,
		"lon": 31.03754,
		"yaw_deg": 8.0,
		"plinth_size": Vector3(36.0, 0.24, 32.0),
		"collider_size": Vector3(32.4, 23.4, 28.4),
		"glb_y_offset": 0.20,
	},
	{
		"name": "UZGreatHall",
		"path": "res://assets/blender/avondale_mount_pleasant/uz_great_hall.glb",
		"lat": -17.78022,
		"lon": 31.05413,
		"yaw_deg": -6.0,
		"plinth_size": Vector3(55.0, 0.24, 59.0),
		"collider_size": Vector3(50.2, 20.7, 54.8),
		"glb_y_offset": 0.20,
	},
]

# Organic Jacaranda avenue coordinates aligned to real OSM verges:
# King George Rd, Avondale forecourt, Sam Nujoma St (2nd St Ext), Churchill Ave,
# Alexandra Park, and University of Zimbabwe campus approach.
const JACARANDA_SPECS: Array[Dictionary] = [
	# Avondale Shopping Centre & King George Rd corridor
	{"lat": -17.80232, "lon": 31.03733, "scale": 1.08, "yaw": 12.0},
	{"lat": -17.80182, "lon": 31.03730, "scale": 0.96, "yaw": 74.0},
	{"lat": -17.80185, "lon": 31.03782, "scale": 1.12, "yaw": 148.0},
	{"lat": -17.80238, "lon": 31.03782, "scale": 0.92, "yaw": 215.0},
	{"lat": -17.80420, "lon": 31.03890, "scale": 1.08, "yaw": 40.0},
	{"lat": -17.80050, "lon": 31.03810, "scale": 1.00, "yaw": 110.0},
	{"lat": -17.79780, "lon": 31.03740, "scale": 1.14, "yaw": 190.0},
	{"lat": -17.79460, "lon": 31.03660, "scale": 0.98, "yaw": 265.0},
	# Sam Nujoma Street (2nd St. Extension) spine
	{"lat": -17.80580, "lon": 31.04545, "scale": 1.10, "yaw": 25.0},
	{"lat": -17.80080, "lon": 31.04535, "scale": 1.04, "yaw": 92.0},
	{"lat": -17.79520, "lon": 31.04515, "scale": 1.15, "yaw": 168.0},
	{"lat": -17.79050, "lon": 31.04450, "scale": 0.95, "yaw": 240.0},
	# Churchill Avenue & Alexandra Park leafy boulevards
	{"lat": -17.79120, "lon": 31.04680, "scale": 1.12, "yaw": 55.0},
	{"lat": -17.79070, "lon": 31.05040, "scale": 1.06, "yaw": 132.0},
	{"lat": -17.79010, "lon": 31.05420, "scale": 1.02, "yaw": 208.0},
	{"lat": -17.79480, "lon": 31.05220, "scale": 1.18, "yaw": 295.0},
	{"lat": -17.79530, "lon": 31.05290, "scale": 0.97, "yaw": 18.0},
	# University of Zimbabwe Great Hall ceremonial lawn & Mount Pleasant Dr
	{"lat": -17.78058, "lon": 31.05374, "scale": 1.14, "yaw": 64.0},
	{"lat": -17.78058, "lon": 31.05452, "scale": 1.08, "yaw": 144.0},
	{"lat": -17.77985, "lon": 31.05375, "scale": 1.02, "yaw": 222.0},
	{"lat": -17.77985, "lon": 31.05450, "scale": 1.10, "yaw": 310.0},
	{"lat": -17.78240, "lon": 31.05330, "scale": 1.05, "yaw": 88.0},
]

# Grounded Avondale Flea Market timber-and-steel craft pergolas near the forecourt.
const MARKET_PERGOLA_COORDS: Array[Vector2] = [
	Vector2(-17.80172, 31.03754),
	Vector2(-17.80172, 31.03765),
	Vector2(-17.80248, 31.03754),
]

# Alexandra Park & UZ campus lawn curbed benches.
const BENCH_SPECS: Array[Dictionary] = [
	{"lat": -17.80226, "lon": 31.03754, "yaw": 0.0},
	{"lat": -17.80192, "lon": 31.03754, "yaw": 180.0},
	{"lat": -17.78052, "lon": 31.05413, "yaw": 0.0},
	{"lat": -17.79500, "lon": 31.05255, "yaw": 90.0},
]

# Corridor and seam-approach streetlights (registered in "harare_streetlights").
const STREETLIGHT_SPECS: Array[Dictionary] = [
	# Avondale Shopping Centre & King George Rd
	{"lat": -17.80228, "lon": 31.03736, "yaw": 0.0},
	{"lat": -17.80190, "lon": 31.03772, "yaw": 180.0},
	{"lat": -17.80540, "lon": 31.03940, "yaw": 20.0},
	{"lat": -17.79920, "lon": 31.03780, "yaw": 15.0},
	{"lat": -17.79350, "lon": 31.03630, "yaw": 15.0},
	# Sam Nujoma Street (2nd St. Extension) & South CBD Fringe Seam
	{"lat": -17.80750, "lon": 31.04565, "yaw": 0.0},
	{"lat": -17.80200, "lon": 31.04540, "yaw": 0.0},
	{"lat": -17.79450, "lon": 31.04510, "yaw": 0.0},
	{"lat": -17.78750, "lon": 31.04390, "yaw": 0.0},
	# Churchill Ave & Alexandra Park
	{"lat": -17.79100, "lon": 31.04780, "yaw": 90.0},
	{"lat": -17.79030, "lon": 31.05320, "yaw": 90.0},
	{"lat": -17.79490, "lon": 31.05260, "yaw": 45.0},
	# University of Zimbabwe Great Hall campus forecourt
	{"lat": -17.78062, "lon": 31.05372, "yaw": 0.0},
	{"lat": -17.78052, "lon": 31.05438, "yaw": 180.0},
	{"lat": -17.77992, "lon": 31.05413, "yaw": 90.0},
	# West seam approach (Marlborough / MAP-61 via Nemakonde Way)
	{"lat": -17.78155, "lon": 31.03080, "yaw": 90.0},
	# North seam approach (Vainona / MAP-64 via Quorn Ave)
	{"lat": -17.77850, "lon": 31.05015, "yaw": 0.0},
]

var _zone_center_world: Vector3 = Vector3.ZERO
var _mat_granite: StandardMaterial3D
var _mat_travertine: StandardMaterial3D
var _mat_bark: StandardMaterial3D
var _mat_jacaranda_deep: StandardMaterial3D
var _mat_jacaranda_bloom: StandardMaterial3D
var _mat_foliage_leaf: StandardMaterial3D
var _mat_blossom_carpet: StandardMaterial3D
var _mat_timber: StandardMaterial3D
var _mat_steel: StandardMaterial3D
var _mat_canvas: StandardMaterial3D
var _mat_lamp_emissive: StandardMaterial3D
var _mat_park_turf: StandardMaterial3D


func _ready() -> void:
	_zone_center_world = HarareGeo.to_world(ZONE_CENTER_LAT, ZONE_CENTER_LON)
	_init_aces_materials()
	_place_hero_landmarks()
	_place_jacaranda_avenues()
	_place_market_pergolas()
	_place_civic_benches_and_greens()
	_place_corridor_streetlights()


func _to_zone_local(lat: float, lon: float) -> Vector3:
	return HarareGeo.to_world(lat, lon) - _zone_center_world


func _init_aces_materials() -> void:
	# ACES-calibrated architectural stone, timber, foliage, and metal palettes.
	_mat_granite = StandardMaterial3D.new()
	_mat_granite.albedo_color = Color(0.32, 0.31, 0.29)
	_mat_granite.roughness = 0.86

	_mat_travertine = StandardMaterial3D.new()
	_mat_travertine.albedo_color = Color(0.44, 0.40, 0.34)
	_mat_travertine.roughness = 0.80

	_mat_bark = StandardMaterial3D.new()
	_mat_bark.albedo_color = Color(0.24, 0.19, 0.15)
	_mat_bark.roughness = 0.94

	# Multi-tone Harare Jacaranda bloom (calibrated for ACES, never neon).
	_mat_jacaranda_deep = StandardMaterial3D.new()
	_mat_jacaranda_deep.albedo_color = Color(0.30, 0.21, 0.48)
	_mat_jacaranda_deep.roughness = 0.88

	_mat_jacaranda_bloom = StandardMaterial3D.new()
	_mat_jacaranda_bloom.albedo_color = Color(0.45, 0.34, 0.64)
	_mat_jacaranda_bloom.roughness = 0.84

	_mat_foliage_leaf = StandardMaterial3D.new()
	_mat_foliage_leaf.albedo_color = Color(0.18, 0.27, 0.14)
	_mat_foliage_leaf.roughness = 0.86

	_mat_blossom_carpet = StandardMaterial3D.new()
	_mat_blossom_carpet.albedo_color = Color(0.38, 0.30, 0.52)
	_mat_blossom_carpet.roughness = 0.92

	_mat_timber = StandardMaterial3D.new()
	_mat_timber.albedo_color = Color(0.33, 0.22, 0.13)
	_mat_timber.roughness = 0.82

	_mat_steel = StandardMaterial3D.new()
	_mat_steel.albedo_color = Color(0.22, 0.24, 0.26)
	_mat_steel.metallic = 0.72
	_mat_steel.roughness = 0.42

	_mat_canvas = StandardMaterial3D.new()
	_mat_canvas.albedo_color = Color(0.54, 0.48, 0.39)
	_mat_canvas.roughness = 0.90

	_mat_lamp_emissive = StandardMaterial3D.new()
	_mat_lamp_emissive.albedo_color = Color(0.95, 0.86, 0.68)
	_mat_lamp_emissive.emission_enabled = true
	_mat_lamp_emissive.emission = Color(1.0, 0.82, 0.52)
	_mat_lamp_emissive.emission_energy_multiplier = 2.4

	_mat_park_turf = StandardMaterial3D.new()
	_mat_park_turf.albedo_color = Color(0.22, 0.31, 0.16)
	_mat_park_turf.roughness = 0.94


func _place_hero_landmarks() -> void:
	for spec: Dictionary in HERO_GLBS:
		var holder := Node3D.new()
		holder.name = str(spec["name"])
		holder.position = _to_zone_local(float(spec["lat"]), float(spec["lon"]))
		holder.rotation_degrees.y = float(spec["yaw_deg"])
		add_child(holder)

		# Grounded two-step civic plinth (granite curb + travertine terrace)
		var psize: Vector3 = spec["plinth_size"]
		var base_step := MeshInstance3D.new()
		base_step.name = "PlinthBase"
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(psize.x + 1.6, 0.12, psize.z + 1.6)
		base_step.mesh = bmesh
		base_step.material_override = _mat_granite
		base_step.position.y = 0.06
		base_step.visibility_range_end = 950.0
		holder.add_child(base_step)

		var upper_step := MeshInstance3D.new()
		upper_step.name = "PlinthTerrace"
		var umesh := BoxMesh.new()
		umesh.size = Vector3(psize.x, psize.y, psize.z)
		upper_step.mesh = umesh
		upper_step.material_override = _mat_travertine
		upper_step.position.y = psize.y * 0.5
		upper_step.visibility_range_end = 950.0
		holder.add_child(upper_step)

		# Pure-core Blender GLB hero landmark seated flush on plinth
		var glb_path: String = str(spec["path"])
		if ResourceLoader.exists(glb_path):
			var packed := load(glb_path) as PackedScene
			if packed != null:
				var inst := packed.instantiate()
				inst.name = "HeroMesh"
				if inst is Node3D:
					(inst as Node3D).position.y = float(spec["glb_y_offset"])
				holder.add_child(inst)
				_apply_visibility_range(inst, 950.0)

		# Layer-1 world collider
		var body := StaticBody3D.new()
		body.name = "Solid"
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec["collider_size"]
		col.shape = box
		col.position.y = box.size.y * 0.5 + 0.12
		body.add_child(col)
		holder.add_child(body)


func _place_jacaranda_avenues() -> void:
	# Shared smooth organic meshes (zero faceted cylinder canopies).
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.18
	trunk_mesh.bottom_radius = 0.30
	trunk_mesh.height = 3.6
	trunk_mesh.radial_segments = 12
	trunk_mesh.rings = 2

	var bough_mesh := CapsuleMesh.new()
	bough_mesh.radius = 0.12
	bough_mesh.height = 2.6
	bough_mesh.radial_segments = 10
	bough_mesh.rings = 4

	var cluster_mesh := SphereMesh.new()
	cluster_mesh.radius = 1.0
	cluster_mesh.height = 1.35
	cluster_mesh.radial_segments = 16
	cluster_mesh.rings = 10

	var pit_curb_mesh := BoxMesh.new()
	pit_curb_mesh.size = Vector3(2.2, 0.14, 2.2)

	var petal_ring_mesh := CylinderMesh.new()
	petal_ring_mesh.top_radius = 2.6
	petal_ring_mesh.bottom_radius = 2.6
	petal_ring_mesh.height = 0.02
	petal_ring_mesh.radial_segments = 16

	# Relative crown cluster offsets (x, y, z, scale_xz, scale_y, mat_idx: 0=deep, 1=bloom, 2=leaf)
	var clusters: Array = [
		[0.0, 5.2, 0.0, 2.4, 1.3, 1],
		[1.8, 4.7, 0.6, 1.8, 1.1, 0],
		[-1.7, 4.8, 0.9, 1.9, 1.1, 1],
		[0.7, 4.6, -1.8, 1.8, 1.0, 0],
		[-1.3, 4.5, -1.5, 1.7, 1.0, 1],
		[2.1, 4.2, -0.9, 1.4, 0.85, 2],
		[-0.3, 4.1, 1.9, 1.5, 0.9, 2],
		[0.5, 5.8, 0.4, 1.6, 0.95, 1],
	]

	for i: int in range(JACARANDA_SPECS.size()):
		var sp: Dictionary = JACARANDA_SPECS[i]
		var tree := Node3D.new()
		tree.name = "Jacaranda_%02d" % i
		tree.position = _to_zone_local(float(sp["lat"]), float(sp["lon"]))
		tree.rotation_degrees.y = float(sp["yaw"])
		var s: float = float(sp["scale"])
		tree.scale = Vector3(s, s, s)
		add_child(tree)

		# Grounded granite tree pit + subtle fallen blossom carpet
		var pit := MeshInstance3D.new()
		pit.mesh = pit_curb_mesh
		pit.material_override = _mat_granite
		pit.position.y = 0.07
		pit.visibility_range_end = 450.0
		tree.add_child(pit)


		# Tapered main trunk
		var trunk := MeshInstance3D.new()
		trunk.mesh = trunk_mesh
		trunk.material_override = _mat_bark
		trunk.position.y = 1.8
		trunk.visibility_range_end = 900.0
		tree.add_child(trunk)

		# Three diverging organic primary boughs
		for b_idx: int in range(3):
			var bough := MeshInstance3D.new()
			bough.mesh = bough_mesh
			bough.material_override = _mat_bark
			var ang: float = deg_to_rad(float(b_idx) * 120.0 + 20.0)
			bough.position = Vector3(cos(ang) * 0.65, 3.8, sin(ang) * 0.65)
			bough.rotation = Vector3(sin(ang) * 0.48, 0.0, -cos(ang) * 0.48)
			bough.visibility_range_end = 700.0
			tree.add_child(bough)

		# Multi-cluster organic blossom & fern-leaf canopy
		for c: Array in clusters:
			var crown := MeshInstance3D.new()
			crown.mesh = cluster_mesh
			var midx: int = int(c[5])
			crown.material_override = _mat_jacaranda_deep if midx == 0 else (_mat_jacaranda_bloom if midx == 1 else _mat_foliage_leaf)
			crown.position = Vector3(float(c[0]), float(c[1]), float(c[2]))
			crown.scale = Vector3(float(c[3]), float(c[4]), float(c[3]))
			crown.visibility_range_end = 900.0
			tree.add_child(crown)


func _place_market_pergolas() -> void:
	var pad_mesh := BoxMesh.new()
	pad_mesh.size = Vector3(4.6, 0.10, 3.6)

	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.14, 2.75, 0.14)

	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(4.4, 0.14, 3.4)

	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(4.7, 0.10, 3.7)

	var counter_mesh := BoxMesh.new()
	counter_mesh.size = Vector3(3.4, 0.88, 0.85)

	for i: int in range(MARKET_PERGOLA_COORDS.size()):
		var coord: Vector2 = MARKET_PERGOLA_COORDS[i]
		var stall := Node3D.new()
		stall.name = "AvondaleMarketPergola_%02d" % i
		stall.position = _to_zone_local(coord.x, coord.y)
		add_child(stall)

		var pad := MeshInstance3D.new()
		pad.mesh = pad_mesh
		pad.material_override = _mat_granite
		pad.position.y = 0.05
		pad.visibility_range_end = 450.0
		stall.add_child(pad)

		for px: float in [-1.95, 1.95]:
			for pz: float in [-1.45, 1.45]:
				var post := MeshInstance3D.new()
				post.mesh = post_mesh
				post.material_override = _mat_steel
				post.position = Vector3(px, 1.42, pz)
				post.visibility_range_end = 450.0
				stall.add_child(post)

		var beam := MeshInstance3D.new()
		beam.mesh = beam_mesh
		beam.material_override = _mat_timber
		beam.position.y = 2.78
		beam.visibility_range_end = 450.0
		stall.add_child(beam)

		var roof := MeshInstance3D.new()
		roof.mesh = roof_mesh
		roof.material_override = _mat_canvas
		roof.position.y = 2.94
		roof.rotation_degrees.z = 3.5
		roof.visibility_range_end = 450.0
		stall.add_child(roof)

		var counter := MeshInstance3D.new()
		counter.mesh = counter_mesh
		counter.material_override = _mat_timber
		counter.position = Vector3(0.0, 0.54, 0.0)
		counter.visibility_range_end = 450.0
		stall.add_child(counter)


func _place_civic_benches_and_greens() -> void:
	# Alexandra Park & UZ campus subtle grounded lawn verges
	var park_pads: Array[Dictionary] = [
		{"name": "AlexandraParkGreen", "lat": -17.79500, "lon": 31.05255, "size": Vector3(26.0, 0.03, 22.0)},
		{"name": "UZCeremonialVerge", "lat": -17.78062, "lon": 31.05413, "size": Vector3(44.0, 0.03, 14.0)},
	]
	for p: Dictionary in park_pads:
		var turf := MeshInstance3D.new()
		turf.name = str(p["name"])
		var tmesh := BoxMesh.new()
		tmesh.size = p["size"]
		turf.mesh = tmesh
		turf.material_override = _mat_park_turf
		turf.position = _to_zone_local(float(p["lat"]), float(p["lon"])) + Vector3(0.0, 0.015, 0.0)
		turf.visibility_range_end = 900.0
		add_child(turf)

	var pad_mesh := BoxMesh.new()
	pad_mesh.size = Vector3(2.4, 0.08, 1.1)
	var seat_mesh := BoxMesh.new()
	seat_mesh.size = Vector3(2.0, 0.08, 0.48)
	var back_mesh := BoxMesh.new()
	back_mesh.size = Vector3(2.0, 0.42, 0.07)
	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(0.10, 0.44, 0.46)

	for i: int in range(BENCH_SPECS.size()):
		var bs: Dictionary = BENCH_SPECS[i]
		var bench := Node3D.new()
		bench.name = "CivicBench_%02d" % i
		bench.position = _to_zone_local(float(bs["lat"]), float(bs["lon"]))
		bench.rotation_degrees.y = float(bs["yaw"])
		add_child(bench)

		var pad := MeshInstance3D.new()
		pad.mesh = pad_mesh
		pad.material_override = _mat_granite
		pad.position.y = 0.04
		pad.visibility_range_end = 300.0
		bench.add_child(pad)

		for lx: float in [-0.78, 0.78]:
			var leg := MeshInstance3D.new()
			leg.mesh = leg_mesh
			leg.material_override = _mat_steel
			leg.position = Vector3(lx, 0.30, 0.0)
			leg.visibility_range_end = 300.0
			bench.add_child(leg)

		var seat := MeshInstance3D.new()
		seat.mesh = seat_mesh
		seat.material_override = _mat_timber
		seat.position = Vector3(0.0, 0.52, 0.0)
		seat.visibility_range_end = 300.0
		bench.add_child(seat)

		var back := MeshInstance3D.new()
		back.mesh = back_mesh
		back.material_override = _mat_timber
		back.position = Vector3(0.0, 0.74, -0.22)
		back.rotation_degrees.x = -12.0
		back.visibility_range_end = 300.0
		bench.add_child(back)


func _place_corridor_streetlights() -> void:
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.20
	base_mesh.bottom_radius = 0.24
	base_mesh.height = 0.45
	base_mesh.radial_segments = 12

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.075
	pole_mesh.bottom_radius = 0.13
	pole_mesh.height = 7.6
	pole_mesh.radial_segments = 12

	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(1.1, 0.09, 0.09)

	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.68, 0.14, 0.28)

	for i: int in range(STREETLIGHT_SPECS.size()):
		var sp: Dictionary = STREETLIGHT_SPECS[i]
		var root := Node3D.new()
		root.name = "Streetlight_%02d" % i
		root.position = _to_zone_local(float(sp["lat"]), float(sp["lon"]))
		root.rotation_degrees.y = float(sp["yaw"])
		add_child(root)

		var base := MeshInstance3D.new()
		base.mesh = base_mesh
		base.material_override = _mat_granite
		base.position.y = 0.225
		base.visibility_range_end = 320.0
		root.add_child(base)

		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.material_override = _mat_steel
		pole.position.y = 4.0
		pole.visibility_range_end = 420.0
		root.add_child(pole)

		var arm := MeshInstance3D.new()
		arm.mesh = arm_mesh
		arm.material_override = _mat_steel
		arm.position = Vector3(0.48, 7.72, 0.0)
		arm.rotation_degrees.z = 8.0
		arm.visibility_range_end = 420.0
		root.add_child(arm)

		var head := MeshInstance3D.new()
		head.mesh = head_mesh
		head.material_override = _mat_lamp_emissive
		head.position = Vector3(0.95, 7.76, 0.0)
		head.visibility_range_end = 420.0
		root.add_child(head)

		var light := OmniLight3D.new()
		light.name = "LampLight"
		light.position = Vector3(0.95, 7.45, 0.0)
		light.light_color = Color(1.0, 0.86, 0.62)
		light.light_energy = 2.4
		light.omni_range = 20.0
		light.add_to_group("harare_streetlights")
		root.add_child(light)


func _apply_visibility_range(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = max_dist
	for child: Node in node.get_children():
		_apply_visibility_range(child, max_dist)

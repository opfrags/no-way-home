## MAP-47 / MAP-04 — Eastgate Centre & Fourth Street Rank Landmark & Street Dressing
##
## Places the merged pure-core Blender `.glb` hero landmarks
## (`eastgate_biomimetic_centre.glb` and `fourth_street_kombi_rank.glb`) aligned to
## the Harare CBD street grid (~14.5 deg counter-clockwise) via `HarareGeo.to_world()`,
## compensating for `ZoneRoot.position` (`ZoneBuilder.zone_center_world()`) so every
## landmark, apron, crossing, and streetlamp sits at its true HarareGeo world position.
##
## Street-level realism (ACES Filmic calibrated):
##   - Grounded foundation plinths, weathered asphalt aprons & Harare concrete sidewalks
##   - Granite curbs with weathered yellow/charcoal no-parking curb striping
##   - Thermoplastic zebra pedestrian crossings & stop bars (y = 0.042 m)
##   - Fourth Street Rank under-canopy bay lighting & Eastgate arcade uplighting
##   - Multi-part Harare CBD galvanized streetlamps ("harare_streetlights" group)
##   - Pedestrian channelizing bollards/guardrails & rank bay stanchions
##
## Hard constraints preserved:
##   - ZERO static low-poly / toy vehicles (vehicles belong to Phase 2 SYS-02).
##   - ZERO faceted cylinder / pyramid trees.
##   - Existing `MAP-28` / issue #41 entrance claims remain untouched in `.tscn`.
##   - World contract: 1 unit = 1 m, +X east, -Z north, +Y up, asphalt y = 0.02, markings y = 0.04.
extends Node3D

const CBD_GRID_YAW_DEG: float = 14.5
const MARKING_Y: float = 0.042
const APRON_ASPHALT_Y: float = 0.018
const SIDEWALK_HEIGHT: float = 0.14
const CURB_HEIGHT: float = 0.16

## Hero GLB placements calibrated to measured pure-core GLB AABBs:
##   eastgate_biomimetic_centre.glb : 83.60 x 38.92 x 62.00 m (local Y [-0.32, 38.60], Z [-29.0, 33.0])
##   fourth_street_kombi_rank.glb   : 57.61 x 14.50 x 38.06 m (local Y [-0.28, 14.22], Z [-19.08, 18.97])
const HERO_GLBS := [
	{
		"name": "EastgateBiomimeticCentre",
		"path": "res://assets/blender/central_harare/eastgate_biomimetic_centre.glb",
		"lat": -17.8316,
		"lon": 31.0537,
		"yaw_deg": CBD_GRID_YAW_DEG,
		"footprint": Vector2(83.6, 62.0),
		"center_offset": Vector3(0.0, 0.0, 2.0),
		"collider_mode": "solid_building",
		"collider_size": Vector3(83.6, 38.9, 62.0),
		"collider_offset": Vector3(0.0, 19.45, 2.0),
		"apron_pad": Vector2(104.0, 82.0),
		"sidewalk_margin": 4.2,
		"has_arcade_lights": true,
		"has_rank_lighting": false,
	},
	{
		"name": "FourthStreetKombiRank",
		"path": "res://assets/blender/central_harare/fourth_street_kombi_rank.glb",
		"lat": -17.8290,
		"lon": 31.0558,
		"yaw_deg": CBD_GRID_YAW_DEG,
		"footprint": Vector2(57.6, 38.1),
		"center_offset": Vector3(0.17, 0.0, -0.05),
		"collider_mode": "walkable_rank",
		"collider_size": Vector3(57.6, 14.5, 38.1),
		"collider_offset": Vector3(0.17, 7.25, -0.05),
		"apron_pad": Vector2(76.0, 56.0),
		"sidewalk_margin": 3.4,
		"has_arcade_lights": false,
		"has_rank_lighting": true,
	}
]

## Harare CBD corridor streetlamps along Robert Mugabe Rd / Eastgate frontage,
## Fourth Street (Simon Muzenda St), George Silundika Ave, Nelson Mandela Ave & Fifth St.
## Format: {lat, lon, yaw_deg, double_arm}
const STREETLAMP_SPECS := [
	# Eastgate Centre & Robert Mugabe Rd / Second–Third St frontage
	{"lat": -17.83122, "lon": 31.05320, "yaw_deg": 14.5, "double_arm": true},
	{"lat": -17.83126, "lon": 31.05370, "yaw_deg": 14.5, "double_arm": true},
	{"lat": -17.83138, "lon": 31.05425, "yaw_deg": 14.5, "double_arm": true},
	{"lat": -17.83195, "lon": 31.05325, "yaw_deg": 194.5, "double_arm": false},
	{"lat": -17.83205, "lon": 31.05415, "yaw_deg": 194.5, "double_arm": false},
	# Fourth Street / Simon Muzenda St & Kombi Rank perimeter
	{"lat": -17.82932, "lon": 31.05532, "yaw_deg": 104.5, "double_arm": true},
	{"lat": -17.82895, "lon": 31.05535, "yaw_deg": 104.5, "double_arm": true},
	{"lat": -17.82868, "lon": 31.05570, "yaw_deg": 194.5, "double_arm": false},
	{"lat": -17.82882, "lon": 31.05625, "yaw_deg": 284.5, "double_arm": false},
	{"lat": -17.82928, "lon": 31.05612, "yaw_deg": 14.5, "double_arm": false},
	# Fifth St / Roadport & George Silundika / Nelson Mandela corridor
	{"lat": -17.82995, "lon": 31.05655, "yaw_deg": 104.5, "double_arm": true},
	{"lat": -17.82835, "lon": 31.05515, "yaw_deg": 14.5, "double_arm": false},
	{"lat": -17.82765, "lon": 31.05555, "yaw_deg": 104.5, "double_arm": false},
	{"lat": -17.83045, "lon": 31.05475, "yaw_deg": 14.5, "double_arm": false},
]

## Pedestrian zebra crossings across key Eastgate & Fourth Street approaches.
## width = crossing span across carriageway (X), depth = stripe length (Z).
const CROSSING_SPECS := [
	# Eastgate north frontage (Robert Mugabe Rd approach)
	{"name": "Crossing_Eastgate_North", "lat": -17.83123, "lon": 31.05370, "yaw_deg": 14.5, "width": 11.0, "depth": 3.4},
	# Eastgate west arcade approach (Second/Third St connector)
	{"name": "Crossing_Eastgate_West", "lat": -17.83162, "lon": 31.05318, "yaw_deg": 104.5, "width": 9.5, "depth": 3.2},
	# Fourth Street Rank west entry (Simon Muzenda St)
	{"name": "Crossing_FourthSt_Rank_West", "lat": -17.82905, "lon": 31.05536, "yaw_deg": 104.5, "width": 10.5, "depth": 3.4},
	# Fourth Street Rank south apron (Nelson Mandela / kombi egress)
	{"name": "Crossing_FourthSt_Rank_South", "lat": -17.82928, "lon": 31.05582, "yaw_deg": 14.5, "width": 10.0, "depth": 3.2},
	# Roadport / Fifth Street pedestrian link
	{"name": "Crossing_Roadport_FifthSt", "lat": -17.83005, "lon": 31.05672, "yaw_deg": 104.5, "width": 9.5, "depth": 3.2},
]

# Shared ACES-calibrated PBR materials (instantiated once in _ready).
var _mat_asphalt: StandardMaterial3D
var _mat_sidewalk: StandardMaterial3D
var _mat_curb_granite: StandardMaterial3D
var _mat_curb_yellow: StandardMaterial3D
var _mat_curb_charcoal: StandardMaterial3D
var _mat_plinth_stone: StandardMaterial3D
var _mat_marking_white: StandardMaterial3D
var _mat_marking_yellow: StandardMaterial3D
var _mat_galv_steel: StandardMaterial3D
var _mat_dark_steel: StandardMaterial3D
var _mat_lamp_diffuser: StandardMaterial3D
var _mat_canopy_tube: StandardMaterial3D
var _mat_sign_blue: StandardMaterial3D


func _ready() -> void:
	var parent := get_parent()
	if parent != null and parent.has_signal("zone_built"):
		parent.connect("zone_built", _on_zone_built)
	_init_aces_materials()
	_place_blender_landmarks()
	_place_pedestrian_crossings()
	_place_corridor_streetlamps()
	call_deferred("_align_to_world_origin")


func _on_zone_built(_stats: Dictionary) -> void:
	_align_to_world_origin()


## Compensates for ZoneRoot.position (which ZoneBuilder sets to zone_center_world)
## so this dressing container stays anchored at world (0, 0, 0) and all HarareGeo
## placements align 1:1 with OSM roads and buildings.
func _align_to_world_origin() -> void:
	var parent := get_parent() as Node3D
	if parent != null:
		position = -parent.position


## Creates ACES-filmic calibrated Harare street materials:
## muted mid-value albedos, realistic roughness (0.78–0.90 on mineral surfaces),
## and controlled emissive values so highlights never clip white.
func _init_aces_materials() -> void:
	_mat_asphalt = _make_mat(Color(0.14, 0.145, 0.155), 0.02, 0.88)
	_mat_sidewalk = _make_mat(Color(0.36, 0.34, 0.31), 0.02, 0.89)
	_mat_curb_granite = _make_mat(Color(0.33, 0.32, 0.31), 0.04, 0.84)
	_mat_curb_yellow = _make_mat(Color(0.68, 0.51, 0.14), 0.04, 0.78)
	_mat_curb_charcoal = _make_mat(Color(0.18, 0.19, 0.20), 0.04, 0.82)
	_mat_plinth_stone = _make_mat(Color(0.30, 0.28, 0.26), 0.05, 0.85)
	_mat_marking_white = _make_mat(Color(0.74, 0.72, 0.68), 0.0, 0.79)
	_mat_marking_yellow = _make_mat(Color(0.72, 0.54, 0.16), 0.0, 0.76)
	_mat_galv_steel = _make_mat(Color(0.34, 0.36, 0.38), 0.68, 0.42)
	_mat_dark_steel = _make_mat(Color(0.16, 0.17, 0.19), 0.55, 0.48)
	_mat_sign_blue = _make_mat(Color(0.12, 0.28, 0.48), 0.15, 0.50)

	_mat_lamp_diffuser = _make_mat(Color(0.98, 0.88, 0.68), 0.0, 0.25)
	_mat_lamp_diffuser.emission_enabled = true
	_mat_lamp_diffuser.emission = Color(1.0, 0.82, 0.52)
	_mat_lamp_diffuser.emission_energy_multiplier = 2.6

	_mat_canopy_tube = _make_mat(Color(0.95, 0.92, 0.84), 0.0, 0.22)
	_mat_canopy_tube.emission_enabled = true
	_mat_canopy_tube.emission = Color(1.0, 0.90, 0.72)
	_mat_canopy_tube.emission_energy_multiplier = 3.0


func _make_mat(albedo: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	return m


func _place_blender_landmarks() -> void:
	for spec: Dictionary in HERO_GLBS:
		var holder := Node3D.new()
		holder.name = spec["name"]
		holder.position = HarareGeo.to_world(float(spec["lat"]), float(spec["lon"]))
		holder.rotation_degrees.y = float(spec["yaw_deg"])
		add_child(holder)

		if ResourceLoader.exists(spec["path"]):
			var packed := load(spec["path"]) as PackedScene
			if packed != null:
				var inst := packed.instantiate()
				holder.add_child(inst)
				_apply_visibility_range(inst, 950.0)

		_build_grounded_base_and_apron(holder, spec)
		_build_landmark_collision(holder, spec)

		if bool(spec.get("has_rank_lighting", false)):
			_build_rank_shelter_lighting(holder)
			_build_rank_bay_furniture(holder)
		if bool(spec.get("has_arcade_lights", false)):
			_build_eastgate_arcade_lighting(holder)
			_build_eastgate_bollards(holder)


## Grounded stone plinth, weathered asphalt service apron, raised concrete sidewalk,
## granite curb edging, and Harare yellow/charcoal no-parking curb striping.
func _build_grounded_base_and_apron(holder: Node3D, spec: Dictionary) -> void:
	var fp: Vector2 = spec["footprint"]
	var off: Vector3 = spec["center_offset"]
	var apron: Vector2 = spec["apron_pad"]
	var margin: float = float(spec["sidewalk_margin"])

	var base_root := Node3D.new()
	base_root.name = "GroundedBaseAndApron"
	holder.add_child(base_root)

	# 1. Grounded asphalt service apron (eliminates floating/void edges under landmarks)
	_add_box_mesh(
		base_root, "AsphaltApron",
		Vector3(apron.x, 0.04, apron.y),
		Vector3(off.x, APRON_ASPHALT_Y - 0.02, off.z),
		_mat_asphalt, 550.0
	)

	# 2. Sub-grade foundation plinth skirt (extends to y = -0.50 m so relief seams never expose a gap)
	_add_box_mesh(
		base_root, "FoundationPlinth",
		Vector3(fp.x + 0.8, 0.62, fp.y + 0.8),
		Vector3(off.x, -0.20, off.z),
		_mat_plinth_stone, 600.0
	)

	# 3. Raised Harare concrete sidewalk apron around the building perimeter
	var sw_w: float = fp.x + margin * 2.0
	var sw_d: float = fp.y + margin * 2.0
	_add_box_mesh(
		base_root, "ConcreteSidewalk",
		Vector3(sw_w, SIDEWALK_HEIGHT, sw_d),
		Vector3(off.x, SIDEWALK_HEIGHT * 0.5, off.z),
		_mat_sidewalk, 450.0
	)

	# 4. Granite perimeter curbs + alternating yellow/charcoal Harare no-parking curb blocks
	var half_w: float = sw_w * 0.5
	var half_d: float = sw_d * 0.5
	var curb_w: float = 0.24

	_add_box_mesh(
		base_root, "Curb_East",
		Vector3(curb_w, CURB_HEIGHT, sw_d + curb_w * 2.0),
		Vector3(off.x + half_w + curb_w * 0.5, CURB_HEIGHT * 0.5, off.z),
		_mat_curb_granite, 320.0
	)
	_add_box_mesh(
		base_root, "Curb_West",
		Vector3(curb_w, CURB_HEIGHT, sw_d + curb_w * 2.0),
		Vector3(off.x - half_w - curb_w * 0.5, CURB_HEIGHT * 0.5, off.z),
		_mat_curb_granite, 320.0
	)

	var seg_len: float = 2.4
	var seg_count: int = int(floor(sw_w / seg_len))
	var actual_seg: float = sw_w / float(max(seg_count, 1))
	for side_idx: int in [-1, 1]:
		var z_pos: float = off.z + float(side_idx) * (half_d + curb_w * 0.5)
		for i: int in range(seg_count):
			var x_pos: float = off.x - half_w + (float(i) + 0.5) * actual_seg
			var mat := _mat_curb_yellow if (i % 2 == 0) else _mat_curb_charcoal
			_add_box_mesh(
				base_root, "CurbSeg_%s_%02d" % ["S" if side_idx > 0 else "N", i],
				Vector3(actual_seg - 0.03, CURB_HEIGHT, curb_w),
				Vector3(x_pos, CURB_HEIGHT * 0.5, z_pos),
				mat, 260.0
			)

	# 5. Apron perimeter yellow edge line along frontage (y = 0.042 m)
	_add_box_mesh(
		base_root, "YellowEdgeLine_North",
		Vector3(sw_w + 4.0, 0.008, 0.16),
		Vector3(off.x, MARKING_Y, off.z - half_d - 1.4),
		_mat_marking_yellow, 240.0
	)
	_add_box_mesh(
		base_root, "YellowEdgeLine_South",
		Vector3(sw_w + 4.0, 0.008, 0.16),
		Vector3(off.x, MARKING_Y, off.z + half_d + 1.4),
		_mat_marking_yellow, 240.0
	)


## Accurate grounded colliders matched to measured GLB dimensions.
## Fourth Street Rank uses a walkable apron slab + solid dispatch booth & canopy roof
## so players can walk across the kombi loading bays without hitting an invisible box.
func _build_landmark_collision(holder: Node3D, spec: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.name = "LandmarkCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	holder.add_child(body)

	var mode: String = str(spec.get("collider_mode", "solid_building"))
	if mode == "walkable_rank":
		var floor_shape := CollisionShape3D.new()
		var floor_box := BoxShape3D.new()
		floor_box.size = Vector3(64.4, 0.28, 44.9)
		floor_shape.shape = floor_box
		floor_shape.position = Vector3(0.17, 0.0, -0.05)
		body.add_child(floor_shape)

		var roof_shape := CollisionShape3D.new()
		var roof_box := BoxShape3D.new()
		roof_box.size = Vector3(54.0, 1.4, 34.0)
		roof_shape.shape = roof_box
		roof_shape.position = Vector3(0.17, 6.2, -0.05)
		body.add_child(roof_shape)

		var booth_shape := CollisionShape3D.new()
		var booth_box := BoxShape3D.new()
		booth_box.size = Vector3(5.2, 3.6, 5.2)
		booth_shape.shape = booth_box
		booth_shape.position = Vector3(-20.0, 1.8, 0.0)
		body.add_child(booth_shape)
	else:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec["collider_size"]
		shape.shape = box
		shape.position = spec["collider_offset"]
		body.add_child(shape)


## Under-canopy bay lighting for Fourth Street Kombi Rank (3 x 3 warm-neutral fixtures).
func _build_rank_shelter_lighting(holder: Node3D) -> void:
	var light_root := Node3D.new()
	light_root.name = "RankShelterLighting"
	holder.add_child(light_root)

	var x_positions := [-18.0, 0.0, 18.0]
	var z_positions := [-10.0, 0.0, 10.0]
	var idx := 0
	for lx: float in x_positions:
		for lz: float in z_positions:
			var fixture := Node3D.new()
			fixture.name = "BayLight_%02d" % idx
			fixture.position = Vector3(lx, 5.35, lz)
			light_root.add_child(fixture)

			_add_box_mesh(
				fixture, "Housing",
				Vector3(2.4, 0.14, 0.34),
				Vector3(0.0, 0.06, 0.0),
				_mat_dark_steel, 240.0
			)
			_add_box_mesh(
				fixture, "Diffuser",
				Vector3(2.2, 0.06, 0.24),
				Vector3(0.0, -0.02, 0.0),
				_mat_canopy_tube, 240.0
			)

			var omni := OmniLight3D.new()
			omni.position = Vector3(0.0, -0.22, 0.0)
			omni.light_color = Color(1.0, 0.90, 0.74)
			omni.light_energy = 2.4
			omni.omni_range = 17.0
			omni.omni_attenuation = 1.6
			omni.add_to_group("harare_streetlights")
			fixture.add_child(omni)
			idx += 1


## Pedestrian guardrails, bay route stanchions & bay lane markings at Fourth Street Rank.
## Strictly zero static toy vehicles and zero faceted cylinder trees.
func _build_rank_bay_furniture(holder: Node3D) -> void:
	var furn := Node3D.new()
	furn.name = "RankBayFurniture"
	holder.add_child(furn)

	for side_z: float in [-21.5, 21.5]:
		for seg_x: float in [-24.0, -12.0, 0.0, 12.0, 24.0]:
			_add_guardrail_segment(furn, Vector3(seg_x, SIDEWALK_HEIGHT, side_z), 7.5, 0.0)

	var bay_xs := [-20.0, -10.0, 0.0, 10.0, 20.0]
	for i: int in range(bay_xs.size()):
		var bx: float = bay_xs[i]
		_add_box_mesh(
			furn, "BayLine_S_%02d" % i,
			Vector3(0.18, 0.008, 6.2),
			Vector3(bx, MARKING_Y, 24.5),
			_mat_marking_white, 220.0
		)
		_add_box_mesh(
			furn, "BayLine_N_%02d" % i,
			Vector3(0.18, 0.008, 6.2),
			Vector3(bx, MARKING_Y, -24.5),
			_mat_marking_white, 220.0
		)
		var post_pos := Vector3(bx + 4.8, SIDEWALK_HEIGHT, 19.6)
		_add_cylinder_mesh(
			furn, "BayPost_%02d" % i,
			0.045, 0.055, 2.7,
			post_pos + Vector3(0.0, 1.35, 0.0),
			_mat_galv_steel, 180.0
		)
		_add_box_mesh(
			furn, "BaySignBoard_%02d" % i,
			Vector3(0.75, 0.42, 0.06),
			post_pos + Vector3(0.0, 2.45, 0.0),
			_mat_sign_blue, 180.0
		)


## Warm architectural colonnade uplights along Eastgate Centre's north & south arcades.
func _build_eastgate_arcade_lighting(holder: Node3D) -> void:
	var arc_root := Node3D.new()
	arc_root.name = "EastgateArcadeLighting"
	holder.add_child(arc_root)

	var xs := [-32.0, -16.0, 0.0, 16.0, 32.0]
	var idx := 0
	for z_side: float in [-30.0, 34.0]:
		for lx: float in xs:
			var sconce := Node3D.new()
			sconce.name = "ArcadeLight_%02d" % idx
			sconce.position = Vector3(lx, 4.2, z_side)
			arc_root.add_child(sconce)

			_add_box_mesh(
				sconce, "Bracket",
				Vector3(0.32, 0.46, 0.24),
				Vector3.ZERO,
				_mat_dark_steel, 240.0
			)
			_add_box_mesh(
				sconce, "Lens",
				Vector3(0.24, 0.34, 0.06),
				Vector3(0.0, 0.0, 0.12 if z_side > 0.0 else -0.12),
				_mat_lamp_diffuser, 240.0
			)

			var light := OmniLight3D.new()
			light.position = Vector3(0.0, -0.15, 0.6 if z_side > 0.0 else -0.6)
			light.light_color = Color(1.0, 0.84, 0.58)
			light.light_energy = 2.2
			light.omni_range = 16.0
			light.omni_attenuation = 1.6
			light.add_to_group("harare_streetlights")
			sconce.add_child(light)
			idx += 1


## Cast-concrete / galvanized bollards along Eastgate's pedestrian drop-off apron.
func _build_eastgate_bollards(holder: Node3D) -> void:
	var bollard_root := Node3D.new()
	bollard_root.name = "EastgateBollards"
	holder.add_child(bollard_root)

	for z_side: float in [-32.2, 36.2]:
		for i: int in range(-9, 10):
			if abs(i) <= 1:
				continue
			var bx: float = float(i) * 4.2
			_add_cylinder_mesh(
				bollard_root, "Bollard_%s_%02d" % ["S" if z_side > 0.0 else "N", i + 10],
				0.11, 0.13, 0.88,
				Vector3(bx, SIDEWALK_HEIGHT + 0.44, z_side),
				_mat_dark_steel, 170.0
			)
			_add_cylinder_mesh(
				bollard_root, "BollardBand_%s_%02d" % ["S" if z_side > 0.0 else "N", i + 10],
				0.116, 0.116, 0.10,
				Vector3(bx, SIDEWALK_HEIGHT + 0.72, z_side),
				_mat_marking_yellow, 170.0
			)


func _add_guardrail_segment(parent: Node3D, origin: Vector3, length: float, yaw_deg: float) -> void:
	var seg := Node3D.new()
	seg.position = origin
	seg.rotation_degrees.y = yaw_deg
	parent.add_child(seg)

	var half_l: float = length * 0.5
	for px: float in [-half_l, 0.0, half_l]:
		_add_cylinder_mesh(seg, "Post", 0.032, 0.036, 1.05, Vector3(px, 0.525, 0.0), _mat_galv_steel, 170.0)
	_add_box_mesh(seg, "TopRail", Vector3(length, 0.055, 0.055), Vector3(0.0, 0.98, 0.0), _mat_galv_steel, 170.0)
	_add_box_mesh(seg, "MidRail", Vector3(length, 0.045, 0.045), Vector3(0.0, 0.52, 0.0), _mat_galv_steel, 170.0)


## Places weathered thermoplastic Harare zebra pedestrian crossings & stop bars.
func _place_pedestrian_crossings() -> void:
	var root := Node3D.new()
	root.name = "PedestrianCrossings"
	add_child(root)

	for spec: Dictionary in CROSSING_SPECS:
		var crossing := Node3D.new()
		crossing.name = spec["name"]
		crossing.position = HarareGeo.to_world(float(spec["lat"]), float(spec["lon"]))
		crossing.rotation_degrees.y = float(spec["yaw_deg"])
		root.add_child(crossing)

		var width: float = float(spec["width"])
		var depth: float = float(spec["depth"])
		var stripe_w: float = 0.52
		var pitch: float = 1.05
		var count: int = int(floor(width / pitch))
		var start_x: float = -0.5 * float(count - 1) * pitch

		for i: int in range(count):
			var sx: float = start_x + float(i) * pitch
			_add_box_mesh(
				crossing, "Stripe_%02d" % i,
				Vector3(stripe_w, 0.008, depth),
				Vector3(sx, MARKING_Y, 0.0),
				_mat_marking_white, 240.0
			)

		for side_z: float in [-(depth * 0.5 + 1.35), (depth * 0.5 + 1.35)]:
			_add_box_mesh(
				crossing, "StopBar_%s" % ("S" if side_z > 0.0 else "N"),
				Vector3(width * 0.96, 0.008, 0.36),
				Vector3(0.0, MARKING_Y, side_z),
				_mat_marking_white, 240.0
			)


## Places multi-part Harare CBD galvanized steel streetlamps (single & double-arm).
func _place_corridor_streetlamps() -> void:
	var lamps_root := Node3D.new()
	lamps_root.name = "HarareStreetlamps"
	add_child(lamps_root)

	for i: int in range(STREETLAMP_SPECS.size()):
		var spec: Dictionary = STREETLAMP_SPECS[i]
		var lamp := Node3D.new()
		lamp.name = "Streetlamp_%02d" % i
		lamp.position = HarareGeo.to_world(float(spec["lat"]), float(spec["lon"]))
		lamp.rotation_degrees.y = float(spec["yaw_deg"])
		lamps_root.add_child(lamp)

		_add_box_mesh(lamp, "Plinth", Vector3(0.44, 0.42, 0.44), Vector3(0.0, 0.16, 0.0), _mat_curb_granite, 260.0)
		_add_cylinder_mesh(lamp, "Collar", 0.13, 0.16, 1.15, Vector3(0.0, 0.92, 0.0), _mat_dark_steel, 260.0)
		_add_cylinder_mesh(lamp, "Pole", 0.075, 0.115, 6.7, Vector3(0.0, 4.80, 0.0), _mat_galv_steel, 280.0)

		var arm_dirs := [1.0, -1.0] if bool(spec["double_arm"]) else [1.0]
		for a_idx: int in range(arm_dirs.size()):
			var dir: float = arm_dirs[a_idx]
			_add_box_mesh(
				lamp, "Arm_%d" % a_idx,
				Vector3(1.55, 0.08, 0.08),
				Vector3(dir * 0.76, 8.08, 0.0),
				_mat_galv_steel, 280.0
			)
			_add_box_mesh(
				lamp, "Hood_%d" % a_idx,
				Vector3(0.76, 0.16, 0.34),
				Vector3(dir * 1.48, 8.04, 0.0),
				_mat_dark_steel, 280.0
			)
			_add_box_mesh(
				lamp, "Lens_%d" % a_idx,
				Vector3(0.62, 0.06, 0.24),
				Vector3(dir * 1.48, 7.94, 0.0),
				_mat_lamp_diffuser, 280.0
			)

		var light := OmniLight3D.new()
		light.position = Vector3(0.0 if arm_dirs.size() == 2 else 1.48, 7.65, 0.0)
		light.light_color = Color(1.0, 0.86, 0.62)
		light.light_energy = 2.8 if arm_dirs.size() == 2 else 2.4
		light.omni_range = 22.0
		light.omni_attenuation = 1.6
		light.add_to_group("harare_streetlights")
		lamp.add_child(light)


func _add_box_mesh(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, vis_end: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.visibility_range_end = vis_end
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _add_cylinder_mesh(parent: Node3D, node_name: String, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, vis_end: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = 12
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.visibility_range_end = vis_end
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _apply_visibility_range(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = max_dist
	for child: Node in node.get_children():
		_apply_visibility_range(child, max_dist)

## =============================================================================
## MAP-50 (Ridgeway) — Harare Residential Suburb Dressing & Hero Landmarks
## -----------------------------------------------------------------------------
## Dresses the Ridgeway residential corridor (Ridgeway South spine, Boscobel
## Drive East, Grosvenor Road, and Newton Spicer Drive junctions) on top of
## ZoneRoot's OSM road/building massing using HarareGeo.to_world(lat, lon).
##
## Required node hierarchy:
##   Ridgeway (ZoneRoot)
##     └── RidgewayDressing (Node3D, THIS SCRIPT)
##
## What this script builds (zero low-poly placeholders, zero static toy cars):
##   1. Pure-core Blender `.glb` hero compounds (`ridgeway_north_estate_villa.glb`
##      and `ridgeway_corner_veranda.glb`) placed on collision-free Ridgeway
##      South frontage plots with grounded plinths, perimeter durawalls,
##      sliding steel estate gates, and paved driveways joining the tarmac.
##   2. ACES-calibrated precast concrete durawall runs (segmented panels,
##      H-posts, beveled coping caps, and dark-steel electric-fence brackets)
##      lining Ridgeway South residential verges with recessed sliding-gate
##      estate entrances and compacted red-ochre / brick driveways.
##   3. Organic multi-branch Jacaranda and flat-topped Msasa verge trees plus
##      trimmed verge hedges and concrete stormwater kerbs on red-ochre soil.
##   4. Galvanised steel corridor streetlamps ("harare_streetlights" group)
##      aligned along the true Ridgeway South carriageway verge.
##
## Extension notes for other agents:
##   - Existing `enterable_names` in `ridgeway.tscn` remain owned by MAP-28 /
##     issue #41; do not alter entrance claims here.
##   - Adjust `HERO_GLBS` coordinates or `CORRIDOR_SEGMENTS` to refine compound
##     frontages; all coordinates are WGS-84 lat/lon projected via HarareGeo.
## =============================================================================
extends Node3D

const ZONE_CENTER_LAT: float = (-17.8044 + -17.7939) * 0.5
const ZONE_CENTER_LON: float = (31.1035 + 31.1090) * 0.5
const ROAD_HALF_WIDTH_TERTIARY: float = 4.0
const VERGE_SETBACK_M: float = 7.8
const LAMP_OFFSET_M: float = 4.75
const TREE_OFFSET_M: float = 5.65
const KERB_OFFSET_M: float = 4.15

## Pure-core Godot 4.3 verified hero landmarks placed on clear Ridgeway South plots
## (audited against data/osm/ridgeway.json: >=28 m from road, >=50 m from OSM buildings).
const HERO_GLBS := [
	{
		"name": "RidgewayNorthEstateVilla",
		"path": "res://assets/blender/ridgeway/ridgeway_north_estate_villa.glb",
		"lat": -17.798182,
		"lon": 31.106460,
		"yaw_deg": 119.7,
		"collider_size": Vector3(32.4, 10.6, 28.4),
		"plinth_size": Vector3(38.0, 0.42, 34.0),
		"compound_w": 42.0,
		"compound_d": 38.0,
		"gate_side": -1, # opens toward Ridgeway South on local -Z
		"driveway_len": 5.0,
		"driveway_kind": "paved",
	},
	{
		"name": "RidgewayCornerVeranda",
		"path": "res://assets/blender/ridgeway/ridgeway_corner_veranda.glb",
		"lat": -17.799749,
		"lon": 31.106780,
		"yaw_deg": -60.3,
		"collider_size": Vector3(29.1, 7.9, 22.4),
		"plinth_size": Vector3(34.0, 0.42, 27.0),
		"compound_w": 38.0,
		"compound_d": 32.0,
		"gate_side": -1, # opens toward Ridgeway South on local -Z
		"driveway_len": 8.0,
		"driveway_kind": "gravel",
	},
]

## True Ridgeway South spine waypoints (from data/osm/ridgeway.json RS[01]..RS[11])
## used to align verges, durawalls, gates, driveways, trees, and streetlamps.
const RIDGEWAY_SOUTH_SPINE := [
	Vector2(-17.794900, 31.104197), # RS[01] near ED Mnangagwa Rd / Halkhead Close
	Vector2(-17.795997, 31.104824), # RS[02]
	Vector2(-17.796847, 31.105310), # RS[03] Grosvenor Rd junction
	Vector2(-17.797850, 31.105960), # RS[05]
	Vector2(-17.798763, 31.106500), # RS[06] Estate Villa frontage
	Vector2(-17.799317, 31.106830), # RS[07]
	Vector2(-17.799934, 31.107190), # RS[08] Newton Spicer Dr / Corner Veranda
	Vector2(-17.800962, 31.107813), # RS[09] Summerfield Close
	Vector2(-17.802086, 31.108484), # RS[10] Queens Close
	Vector2(-17.802881, 31.108888), # RS[11] Uplands Close / Arcturus approach
]

## Secondary residential verge segments on Grosvenor Rd & Boscobel Dr East
## (within Ridgeway's declared bbox, connecting toward Highlands Park).
const CROSS_STREET_SEGMENTS := [
	# Boscobel Drive East (inner Ridgeway segment)
	[Vector2(-17.802500, 31.105900), Vector2(-17.801200, 31.105150)],
	# Grosvenor Road (westbound from Ridgeway South toward Highlands Park)
	[Vector2(-17.796847, 31.105310), Vector2(-17.797650, 31.104250)],
]

## Shared ACES-calibrated PBR materials (created once, reused across instances).
var _mat_durawall_panel: StandardMaterial3D
var _mat_durawall_post: StandardMaterial3D
var _mat_durawall_coping: StandardMaterial3D
var _mat_plaster_pier: StandardMaterial3D
var _mat_steel_gate: StandardMaterial3D
var _mat_steel_wire: StandardMaterial3D
var _mat_paved_drive: StandardMaterial3D
var _mat_gravel_drive: StandardMaterial3D
var _mat_plinth_granite: StandardMaterial3D
var _mat_verge_soil: StandardMaterial3D
var _mat_verge_grass: StandardMaterial3D
var _mat_kerb_concrete: StandardMaterial3D
var _mat_bark_jacaranda: StandardMaterial3D
var _mat_bark_msasa: StandardMaterial3D
var _mat_leaf_jacaranda_bloom: StandardMaterial3D
var _mat_leaf_jacaranda_sage: StandardMaterial3D
var _mat_leaf_msasa_green: StandardMaterial3D
var _mat_leaf_msasa_russet: StandardMaterial3D
var _mat_hedge_green: StandardMaterial3D
var _mat_lamp_pole: StandardMaterial3D
var _mat_lamp_hood: StandardMaterial3D
var _mat_lamp_glow: StandardMaterial3D
var _zone_center: Vector3 = Vector3.ZERO


func _ready() -> void:
	_zone_center = HarareGeo.to_world(ZONE_CENTER_LAT, ZONE_CENTER_LON)
	_init_materials()
	_place_blender_landmarks()
	_dress_ridgeway_south_corridor()
	_dress_cross_streets()


## Calibrated for ACES Filmic tonemapping (tonemap_mode = 3, exposure = 1.05):
## muted sun-bleached highveld albedos and high matte roughness to avoid plastic sheen.
func _init_materials() -> void:
	_mat_durawall_panel = _make_mat(Color(0.56, 0.53, 0.47), 0.0, 0.90)
	_mat_durawall_post = _make_mat(Color(0.48, 0.46, 0.42), 0.0, 0.92)
	_mat_durawall_coping = _make_mat(Color(0.42, 0.39, 0.35), 0.0, 0.88)
	_mat_plaster_pier = _make_mat(Color(0.68, 0.63, 0.54), 0.0, 0.84)
	_mat_steel_gate = _make_mat(Color(0.14, 0.16, 0.18), 0.72, 0.42)
	_mat_steel_wire = _make_mat(Color(0.32, 0.34, 0.36), 0.80, 0.35)
	_mat_paved_drive = _make_mat(Color(0.38, 0.34, 0.31), 0.0, 0.86)
	_mat_gravel_drive = _make_mat(Color(0.46, 0.33, 0.25), 0.0, 0.95)
	_mat_plinth_granite = _make_mat(Color(0.30, 0.29, 0.28), 0.05, 0.82)
	_mat_verge_soil = _make_mat(Color(0.42, 0.26, 0.17), 0.0, 0.96)
	_mat_verge_grass = _make_mat(Color(0.24, 0.31, 0.16), 0.0, 0.92)
	_mat_kerb_concrete = _make_mat(Color(0.52, 0.50, 0.46), 0.0, 0.90)
	_mat_bark_jacaranda = _make_mat(Color(0.24, 0.19, 0.15), 0.0, 0.94)
	_mat_bark_msasa = _make_mat(Color(0.29, 0.23, 0.18), 0.0, 0.94)
	_mat_leaf_jacaranda_bloom = _make_mat(Color(0.31, 0.25, 0.43), 0.0, 0.88)
	_mat_leaf_jacaranda_sage = _make_mat(Color(0.22, 0.30, 0.18), 0.0, 0.84)
	_mat_leaf_msasa_green = _make_mat(Color(0.20, 0.29, 0.14), 0.0, 0.84)
	_mat_leaf_msasa_russet = _make_mat(Color(0.36, 0.25, 0.15), 0.0, 0.88)
	_mat_hedge_green = _make_mat(Color(0.16, 0.26, 0.13), 0.0, 0.88)
	_mat_lamp_pole = _make_mat(Color(0.32, 0.34, 0.36), 0.68, 0.44)
	_mat_lamp_hood = _make_mat(Color(0.20, 0.22, 0.24), 0.55, 0.48)

	_mat_lamp_glow = StandardMaterial3D.new()
	_mat_lamp_glow.albedo_color = Color(0.95, 0.86, 0.66)
	_mat_lamp_glow.roughness = 0.25
	_mat_lamp_glow.emission_enabled = true
	_mat_lamp_glow.emission = Color(1.0, 0.82, 0.52)
	_mat_lamp_glow.emission_energy_multiplier = 2.4


func _make_mat(albedo: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	return m


## Places the two verified pure-core Ridgeway Blender `.glb` compounds on
## grounded granite plinths with full estate durawalls, sliding gates, and driveways.
func _place_blender_landmarks() -> void:
	for spec in HERO_GLBS:
		var holder := Node3D.new()
		holder.name = spec["name"]
		holder.position = _to_zone_local(spec["lat"], spec["lon"])
		holder.rotation_degrees.y = spec["yaw_deg"]
		add_child(holder)

		# Grounded architectural plinth (embeds 0.32 m into y=0 so zero floating edges).
		var psize: Vector3 = spec["plinth_size"]
		_add_box(holder, "GroundedPlinth", psize, Vector3(0.0, psize.y * 0.5 - 0.32, 0.0), _mat_plinth_granite, 420.0)
		var apron_size := Vector3(psize.x - 1.2, 0.06, psize.z - 1.2)
		var apron_mat := _mat_paved_drive if spec["driveway_kind"] == "paved" else _mat_gravel_drive
		_add_box(holder, "CourtyardApron", apron_size, Vector3(0.0, 0.05, 0.0), apron_mat, 380.0)

		# Instantiate pure-core Blender GLB hero asset.
		if ResourceLoader.exists(spec["path"]):
			var packed := load(spec["path"]) as PackedScene
			if packed != null:
				var inst := packed.instantiate()
				holder.add_child(inst)
				_apply_visibility_range(inst, 950.0)

		# Solid world collider (layer 1) matching actual GLB footprint.
		var body := StaticBody3D.new()
		body.name = "HeroCollider"
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec["collider_size"]
		shape.shape = box
		shape.position.y = box.size.y * 0.5
		body.add_child(shape)
		holder.add_child(body)

		# Estate perimeter durawall, sliding steel gate, driveway, and compound trees.
		_build_estate_compound(holder, spec)


func _build_estate_compound(parent: Node3D, spec: Dictionary) -> void:
	var cw: float = spec["compound_w"]
	var cd: float = spec["compound_d"]
	var hw: float = cw * 0.5
	var hd: float = cd * 0.5
	var gate_w: float = 5.6
	var side_len: float = (cw - gate_w) * 0.5

	# Front durawall (local -Z, facing Ridgeway South) split around recessed sliding gate.
	_build_durawall_run(parent, Vector3(-hw, 0.0, -hd), Vector3(-gate_w * 0.5, 0.0, -hd), true)
	_build_durawall_run(parent, Vector3(gate_w * 0.5, 0.0, -hd), Vector3(hw, 0.0, -hd), true)
	# Rear & side durawalls closing the compound.
	_build_durawall_run(parent, Vector3(-hw, 0.0, hd), Vector3(hw, 0.0, hd), false)
	_build_durawall_run(parent, Vector3(-hw, 0.0, -hd), Vector3(-hw, 0.0, hd), false)
	_build_durawall_run(parent, Vector3(hw, 0.0, -hd), Vector3(hw, 0.0, hd), false)

	# Sliding estate gate + plastered masonry gate piers + pier-cap lanterns.
	_build_sliding_gate_assembly(parent, Vector3(0.0, 0.0, -hd), 0.0, gate_w, true)

	# Driveway connecting compound apron through gate to Ridgeway South tarmac edge.
	var dlen: float = spec["driveway_len"]
	var dmat := _mat_paved_drive if spec["driveway_kind"] == "paved" else _mat_gravel_drive
	# Driveway spans from 2.2 m inside the gate to flush with Ridgeway South's kerb edge (never over tarmac).
	var total_len: float = dlen + 2.2
	var dcenter := Vector3(0.0, 0.009, -hd + 2.2 - total_len * 0.5)
	_add_box(parent, "EstateDriveway", Vector3(gate_w - 0.4, 0.018, total_len), dcenter, dmat, 320.0)
	# Kerb edging strips flanking the driveway outside the gate piers.
	var kerb_center_z: float = -hd - dlen * 0.5
	_add_box(parent, "DriveKerbL", Vector3(0.22, 0.09, dlen), Vector3(-(gate_w * 0.5 - 0.1), 0.045, kerb_center_z), _mat_kerb_concrete, 240.0)
	_add_box(parent, "DriveKerbR", Vector3(0.22, 0.09, dlen), Vector3(gate_w * 0.5 - 0.1, 0.045, kerb_center_z), _mat_kerb_concrete, 240.0)

	# Compound corner specimen trees (Jacaranda + Msasa) framing the frontage.
	_build_jacaranda_tree(parent, Vector3(-hw + 3.6, 0.0, -hd + 3.2), 1.05, 11)
	_build_msasa_tree(parent, Vector3(hw - 3.8, 0.0, -hd + 3.6), 1.0, 23)
	_build_msasa_tree(parent, Vector3(-hw + 3.5, 0.0, hd - 3.5), 0.95, 37)
	_build_jacaranda_tree(parent, Vector3(hw - 3.5, 0.0, hd - 3.5), 0.92, 41)

	# Trimmed verge hedge outside the front durawall.
	_add_box(parent, "FrontHedgeL", Vector3(side_len - 1.2, 0.72, 0.65), Vector3(-(gate_w * 0.5 + side_len * 0.5), 0.36, -hd - 0.62), _mat_hedge_green, 220.0)
	_add_box(parent, "FrontHedgeR", Vector3(side_len - 1.2, 0.72, 0.65), Vector3(gate_w * 0.5 + side_len * 0.5, 0.36, -hd - 0.62), _mat_hedge_green, 220.0)


## Dresses the main Ridgeway South spine with verges, stormwater kerbs,
## segmented precast durawalls, estate gates, driveways, trees, and streetlamps.
func _dress_ridgeway_south_corridor() -> void:
	var corridor := Node3D.new()
	corridor.name = "RidgewaySouthCorridor"
	add_child(corridor)

	var lamp_idx: int = 0
	var hero_positions: Array[Vector3] = []
	for spec in HERO_GLBS:
		hero_positions.append(_to_zone_local(spec["lat"], spec["lon"]))

	for seg_i in range(RIDGEWAY_SOUTH_SPINE.size() - 1):
		var p0: Vector3 = _to_zone_local(RIDGEWAY_SOUTH_SPINE[seg_i].x, RIDGEWAY_SOUTH_SPINE[seg_i].y)
		var p1: Vector3 = _to_zone_local(RIDGEWAY_SOUTH_SPINE[seg_i + 1].x, RIDGEWAY_SOUTH_SPINE[seg_i + 1].y)
		var diff: Vector3 = p1 - p0
		var seg_len: float = diff.length()
		if seg_len < 12.0:
			continue
		var dir: Vector3 = diff / seg_len
		var right: Vector3 = Vector3(-dir.z, 0.0, dir.x) # perpendicular in XZ
		var yaw: float = atan2(dir.x, dir.z)

		# Leave 8 m clearance at each junction vertex so cross-streets stay clean.
		var margin: float = minf(8.0, seg_len * 0.18)
		var usable_len: float = seg_len - margin * 2.0
		if usable_len < 10.0:
			continue

		for side in [-1.0, 1.0]:
			var side_tag := "W" if side > 0.0 else "E"
			var mid: Vector3 = (p0 + p1) * 0.5

			# Red-ochre highveld soil verge + grass shoulder + concrete stormwater kerb.
			var kerb_pos: Vector3 = mid + right * (side * KERB_OFFSET_M)
			_add_box_rot(corridor, "Kerb_%02d_%s" % [seg_i, side_tag], Vector3(0.24, 0.14, usable_len), kerb_pos + Vector3(0, 0.07, 0), yaw, _mat_kerb_concrete, 260.0)

			var verge_pos: Vector3 = mid + right * (side * (ROAD_HALF_WIDTH_TERTIARY + 1.9))
			_add_box_rot(corridor, "VergeSoil_%02d_%s" % [seg_i, side_tag], Vector3(3.6, 0.02, usable_len), verge_pos + Vector3(0, 0.008, 0), yaw, _mat_verge_soil, 320.0)
			_add_box_rot(corridor, "VergeGrass_%02d_%s" % [seg_i, side_tag], Vector3(2.4, 0.025, usable_len - 1.5), verge_pos + Vector3(0, 0.011, 0), yaw, _mat_verge_grass, 300.0)

			# Skip outer corridor durawall directly in front of a hero compound's own gate.
			var wall_mid: Vector3 = mid + right * (side * VERGE_SETBACK_M)
			var near_hero: bool = false
			for hp in hero_positions:
				if wall_mid.distance_to(hp) < 34.0:
					near_hero = true
					break

			if not near_hero:
				var w_start: Vector3 = p0 + dir * margin + right * (side * VERGE_SETBACK_M)
				var w_end: Vector3 = p1 - dir * margin + right * (side * VERGE_SETBACK_M)
				# Insert a recessed sliding estate gate + driveway midway along longer segments.
				if usable_len >= 34.0:
					var gate_half: float = 2.8
					var g_a: Vector3 = wall_mid - dir * gate_half
					var g_b: Vector3 = wall_mid + dir * gate_half
					_build_durawall_run(corridor, w_start, g_a, true)
					_build_durawall_run(corridor, g_b, w_end, true)
					var gate_yaw: float = yaw + (PI * 0.5 if side > 0.0 else -PI * 0.5)
					_build_sliding_gate_assembly(corridor, wall_mid, gate_yaw, gate_half * 2.0, false)
					# Driveway apron from gate to kerb edge.
					var drive_len: float = VERGE_SETBACK_M - ROAD_HALF_WIDTH_TERTIARY + 0.4
					var drive_center: Vector3 = mid + right * (side * (ROAD_HALF_WIDTH_TERTIARY + drive_len * 0.5 - 0.1))
					var dmat := _mat_paved_drive if ((seg_i + (1 if side > 0.0 else 0)) % 2 == 0) else _mat_gravel_drive
					_add_box_rot(corridor, "DriveApron_%02d_%s" % [seg_i, side_tag], Vector3(drive_len, 0.026, 4.8), drive_center + Vector3(0, 0.013, 0), yaw, dmat, 280.0)
				else:
					_build_durawall_run(corridor, w_start, w_end, true)

			# Organic Jacaranda & Msasa trees along the verge (every ~28 m, avoiding gate openings).
			var tree_count: int = maxi(1, int(floor(usable_len / 28.0)))
			for ti in range(tree_count):
				var frac: float = (float(ti) + 0.5) / float(tree_count)
				if absf(frac - 0.5) < 0.14 and usable_len >= 34.0:
					continue # keep driveway & gate sightline open
				var tpos: Vector3 = p0 + dir * (margin + usable_len * frac) + right * (side * TREE_OFFSET_M)
				var seed_val: int = seg_i * 31 + ti * 13 + (7 if side > 0.0 else 3)
				if (seg_i + ti + (1 if side > 0.0 else 0)) % 2 == 0:
					_build_jacaranda_tree(corridor, tpos, 0.88 + float(seed_val % 5) * 0.06, seed_val)
				else:
					_build_msasa_tree(corridor, tpos, 0.90 + float(seed_val % 4) * 0.06, seed_val)

		# Place calibrated streetlamps alternating sides every ~55 m along Ridgeway South.
		var lamp_steps: int = maxi(1, int(round(seg_len / 58.0)))
		for li in range(lamp_steps):
			var lfrac: float = (float(li) + 0.35) / float(lamp_steps)
			var lside: float = 1.0 if (lamp_idx % 2 == 0) else -1.0
			var lpos: Vector3 = p0 + dir * (seg_len * lfrac) + right * (lside * LAMP_OFFSET_M)
			var arm_yaw: float = yaw + (-PI * 0.5 if lside > 0.0 else PI * 0.5)
			_build_streetlamp(corridor, lamp_idx, lpos, arm_yaw)
			lamp_idx += 1


## Dresses key residential cross-streets inside Ridgeway (Boscobel Drive East,
## Grosvenor Road) with matching verge trees, kerbs, and boundary durawalls.
func _dress_cross_streets() -> void:
	var cross_root := Node3D.new()
	cross_root.name = "CrossStreetVerges"
	add_child(cross_root)

	var lamp_idx: int = 100
	for ci in range(CROSS_STREET_SEGMENTS.size()):
		var seg: Array = CROSS_STREET_SEGMENTS[ci]
		var p0: Vector3 = _to_zone_local(seg[0].x, seg[0].y)
		var p1: Vector3 = _to_zone_local(seg[1].x, seg[1].y)
		var diff: Vector3 = p1 - p0
		var seg_len: float = diff.length()
		var dir: Vector3 = diff / seg_len
		var right: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var yaw: float = atan2(dir.x, dir.z)
		var mid: Vector3 = (p0 + p1) * 0.5

		for side in [-1.0, 1.0]:
			var w0: Vector3 = p0 + dir * 10.0 + right * (side * 6.8)
			var w1: Vector3 = p1 - dir * 10.0 + right * (side * 6.8)
			_build_durawall_run(cross_root, w0, w1, false)
			for ti in range(3):
				var frac: float = (float(ti) + 0.5) / 3.0
				var tpos: Vector3 = p0 + dir * (12.0 + (seg_len - 24.0) * frac) + right * (side * 4.9)
				if (ci + ti) % 2 == 0:
					_build_jacaranda_tree(cross_root, tpos, 0.92, ci * 19 + ti * 7)
				else:
					_build_msasa_tree(cross_root, tpos, 0.95, ci * 23 + ti * 11)

		var lpos: Vector3 = mid + right * 4.0
		_build_streetlamp(cross_root, lamp_idx, lpos, yaw - PI * 0.5)
		lamp_idx += 1


## Precast concrete Harare durawall run: segmented panels, vertical H-posts,
## beveled top coping, grounded footing, and optional electric-fence brackets.
func _build_durawall_run(parent: Node3D, a: Vector3, b: Vector3, with_wire_top: bool) -> void:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 1.2:
		return
	var dir: Vector3 = diff / length
	var yaw: float = atan2(dir.x, dir.z)
	var mid: Vector3 = (a + b) * 0.5

	var run := Node3D.new()
	run.position = mid
	run.rotation.y = yaw
	parent.add_child(run)

	# Grounded concrete plinth footing + main precast wall body + coping cap.
	_add_box(run, "Footing", Vector3(0.28, 0.28, length), Vector3(0.0, 0.04, 0.0), _mat_durawall_post, 260.0)
	_add_box(run, "Panels", Vector3(0.16, 2.15, length), Vector3(0.0, 1.12, 0.0), _mat_durawall_panel, 360.0)
	_add_box(run, "Coping", Vector3(0.26, 0.10, length + 0.06), Vector3(0.0, 2.24, 0.0), _mat_durawall_coping, 260.0)

	# Vertical precast H-posts every 2.2 m.
	var bay_count: int = maxi(1, int(round(length / 2.2)))
	var bay_step: float = length / float(bay_count)
	for i in range(bay_count + 1):
		var z_off: float = -length * 0.5 + float(i) * bay_step
		_add_box(run, "Post_%02d" % i, Vector3(0.24, 2.30, 0.16), Vector3(0.0, 1.15, z_off), _mat_durawall_post, 240.0)
		if with_wire_top and (i % 2 == 0 or i == bay_count):
			_add_box(run, "Bracket_%02d" % i, Vector3(0.04, 0.42, 0.04), Vector3(0.0, 2.48, z_off), _mat_steel_wire, 160.0)

	# Subtle dual dark-steel electric-fence strands above coping.
	if with_wire_top:
		_add_box(run, "WireLow", Vector3(0.02, 0.02, length), Vector3(0.0, 2.44, 0.0), _mat_steel_wire, 140.0)
		_add_box(run, "WireHigh", Vector3(0.02, 0.02, length), Vector3(0.0, 2.62, 0.0), _mat_steel_wire, 140.0)

	# World-layer collision on durawall run.
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.28, 2.35, length)
	shape.shape = box
	shape.position.y = 1.175
	body.add_child(shape)
	run.add_child(body)


## Plastered masonry gate piers, stone caps, dark charcoal sliding steel gate
## with vertical palisade bars, ground track, intercom post, and optional pier lanterns.
func _build_sliding_gate_assembly(parent: Node3D, pos: Vector3, yaw: float, gate_w: float, with_lanterns: bool) -> void:
	var root := Node3D.new()
	root.name = "EstateGate"
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)

	var half_w: float = gate_w * 0.5
	for s in [-1.0, 1.0]:
		var px: float = s * (half_w + 0.32)
		_add_box(root, "PierBase", Vector3(0.76, 0.36, 0.76), Vector3(px, 0.08, 0.0), _mat_plinth_granite, 260.0)
		_add_box(root, "PierShaft", Vector3(0.64, 2.45, 0.64), Vector3(px, 1.32, 0.0), _mat_plaster_pier, 340.0)
		_add_box(root, "PierCap", Vector3(0.78, 0.14, 0.78), Vector3(px, 2.60, 0.0), _mat_durawall_coping, 260.0)
		if with_lanterns:
			_add_box(root, "LanternFrame", Vector3(0.22, 0.28, 0.22), Vector3(px, 2.80, 0.0), _mat_lamp_hood, 200.0)
			_add_box(root, "LanternGlass", Vector3(0.16, 0.18, 0.16), Vector3(px, 2.80, 0.0), _mat_lamp_glow, 200.0)
			var light := OmniLight3D.new()
			light.position = Vector3(px, 2.85, 0.0)
			light.light_color = Color(1.0, 0.84, 0.56)
			light.light_energy = 1.15
			light.omni_range = 10.0
			light.add_to_group("harare_streetlights")
			root.add_child(light)

	# Steel sliding track embedded in driveway threshold.
	_add_box(root, "GateTrack", Vector3(gate_w + 0.6, 0.04, 0.14), Vector3(0.0, 0.02, 0.0), _mat_steel_wire, 180.0)

	# Sliding steel gate leaf (slightly recessed, framed rails + vertical slats).
	_add_box(root, "GateRailTop", Vector3(gate_w - 0.1, 0.08, 0.08), Vector3(0.0, 2.05, 0.12), _mat_steel_gate, 280.0)
	_add_box(root, "GateRailMid", Vector3(gate_w - 0.1, 0.07, 0.07), Vector3(0.0, 1.08, 0.12), _mat_steel_gate, 260.0)
	_add_box(root, "GateRailBot", Vector3(gate_w - 0.1, 0.10, 0.08), Vector3(0.0, 0.16, 0.12), _mat_steel_gate, 260.0)
	_add_box(root, "GateKickPlate", Vector3(gate_w - 0.14, 0.56, 0.04), Vector3(0.0, 0.46, 0.12), _mat_steel_gate, 260.0)

	var bar_count: int = int(floor(gate_w / 0.36))
	for bi in range(bar_count + 1):
		var bx: float = -(gate_w - 0.24) * 0.5 + float(bi) * ((gate_w - 0.24) / float(bar_count))
		_add_box(root, "Bar_%02d" % bi, Vector3(0.035, 1.98, 0.035), Vector3(bx, 1.12, 0.12), _mat_steel_gate, 180.0)

	# Intercom / gate motor bollard beside the left pier.
	_add_box(root, "IntercomPost", Vector3(0.14, 1.28, 0.14), Vector3(-half_w - 0.92, 0.64, -0.42), _mat_steel_gate, 180.0)


## Organic Jacaranda tree: tapered trunk, 3 forked primary boughs, and 8 layered
## airy lavender-violet + muted sage foliage clusters (zero single-sphere cones).
func _build_jacaranda_tree(parent: Node3D, pos: Vector3, scale_f: float, seed_val: int) -> void:
	var tree := Node3D.new()
	tree.position = pos
	tree.rotation.y = float((seed_val * 53) % 360) * PI / 180.0
	tree.scale = Vector3.ONE * scale_f
	parent.add_child(tree)

	# Main tapered trunk + flared root collar.
	_add_cyl(tree, "Trunk", 0.20, 0.34, 3.2, Vector3(0.0, 1.50, 0.0), Vector3.ZERO, _mat_bark_jacaranda, 280.0)

	# Three spreading primary boughs.
	var boughs := [
		[Vector3(0.65, 3.5, 0.35), Vector3(0.28, 0.0, -0.42), 2.4],
		[Vector3(-0.72, 3.6, 0.25), Vector3(0.20, 0.0, 0.46), 2.5],
		[Vector3(0.10, 3.7, -0.70), Vector3(-0.44, 0.0, -0.10), 2.3],
	]
	for i in range(boughs.size()):
		var b: Array = boughs[i]
		_add_cyl(tree, "Bough_%d" % i, 0.09, 0.16, b[2], b[0], b[1], _mat_bark_jacaranda, 240.0)

	# Layered organic crown clusters (flattened ellipsoids of varying radii & tones).
	var clusters := [
		[Vector3(0.0, 5.8, 0.0), Vector3(2.9, 1.55, 2.7), true],
		[Vector3(1.9, 5.1, 0.9), Vector3(2.2, 1.25, 2.0), true],
		[Vector3(-1.8, 5.2, 0.7), Vector3(2.3, 1.30, 2.1), false],
		[Vector3(0.4, 5.0, -1.8), Vector3(2.2, 1.20, 2.2), true],
		[Vector3(-1.1, 4.6, -1.3), Vector3(1.8, 1.05, 1.8), false],
		[Vector3(1.4, 4.5, -1.1), Vector3(1.9, 1.05, 1.7), false],
		[Vector3(-0.3, 6.4, 0.6), Vector3(2.0, 1.15, 1.9), true],
		[Vector3(0.9, 5.7, 1.5), Vector3(1.7, 1.00, 1.6), true],
	]
	for ci in range(clusters.size()):
		var c: Array = clusters[ci]
		var mat := _mat_leaf_jacaranda_bloom if c[2] else _mat_leaf_jacaranda_sage
		_add_foliage_cluster(tree, "Crown_%d" % ci, c[0], c[1], mat, 340.0)


## Organic Msasa tree (Harare signature flat-topped umbrella highveld tree):
## forked grey-brown trunk + wide flat-topped olive-green & russet foliage tiers.
func _build_msasa_tree(parent: Node3D, pos: Vector3, scale_f: float, seed_val: int) -> void:
	var tree := Node3D.new()
	tree.position = pos
	tree.rotation.y = float((seed_val * 71) % 360) * PI / 180.0
	tree.scale = Vector3.ONE * scale_f
	parent.add_child(tree)

	_add_cyl(tree, "Trunk", 0.22, 0.36, 3.0, Vector3(0.0, 1.40, 0.0), Vector3(0.05, 0.0, -0.04), _mat_bark_msasa, 280.0)

	var boughs := [
		[Vector3(0.95, 3.3, 0.20), Vector3(0.12, 0.0, -0.62), 2.7],
		[Vector3(-0.90, 3.4, -0.25), Vector3(-0.18, 0.0, 0.58), 2.6],
		[Vector3(0.05, 3.3, 0.95), Vector3(0.56, 0.0, 0.06), 2.5],
		[Vector3(-0.15, 3.2, -0.92), Vector3(-0.56, 0.0, -0.08), 2.5],
	]
	for i in range(boughs.size()):
		var b: Array = boughs[i]
		_add_cyl(tree, "Bough_%d" % i, 0.09, 0.16, b[2], b[0], b[1], _mat_bark_msasa, 240.0)

	# Flat-topped umbrella canopy tiers.
	var clusters := [
		[Vector3(0.0, 5.2, 0.0), Vector3(3.6, 1.15, 3.4), false],
		[Vector3(2.3, 4.8, 0.5), Vector3(2.5, 0.95, 2.3), true],
		[Vector3(-2.2, 4.9, -0.4), Vector3(2.6, 0.95, 2.4), false],
		[Vector3(0.2, 4.8, 2.2), Vector3(2.4, 0.92, 2.2), false],
		[Vector3(-0.3, 4.7, -2.1), Vector3(2.3, 0.90, 2.2), true],
		[Vector3(1.5, 5.4, -1.4), Vector3(2.0, 0.82, 1.9), true],
		[Vector3(-1.4, 5.4, 1.4), Vector3(2.1, 0.85, 2.0), false],
	]
	for ci in range(clusters.size()):
		var c: Array = clusters[ci]
		var mat := _mat_leaf_msasa_russet if c[2] else _mat_leaf_msasa_green
		_add_foliage_cluster(tree, "Crown_%d" % ci, c[0], c[1], mat, 340.0)


## Galvanised Harare suburban streetlamp with concrete base plinth, outreach arm,
## luminaire hood, and warm 2900K OmniLight3D in the "harare_streetlights" group.
func _build_streetlamp(parent: Node3D, idx: int, pos: Vector3, arm_yaw: float) -> void:
	var root := Node3D.new()
	root.name = "Streetlight_%03d" % idx
	root.position = pos
	root.rotation.y = arm_yaw
	parent.add_child(root)

	_add_box(root, "BasePlinth", Vector3(0.42, 0.36, 0.42), Vector3(0.0, 0.08, 0.0), _mat_kerb_concrete, 220.0)
	_add_cyl(root, "Pole", 0.075, 0.135, 7.6, Vector3(0.0, 3.9, 0.0), Vector3.ZERO, _mat_lamp_pole, 280.0)
	_add_cyl(root, "OutreachArm", 0.045, 0.055, 1.45, Vector3(0.0, 7.72, 0.65), Vector3(1.38, 0.0, 0.0), _mat_lamp_pole, 260.0)
	_add_box(root, "LuminaireHood", Vector3(0.34, 0.12, 0.72), Vector3(0.0, 7.82, 1.32), _mat_lamp_hood, 260.0)
	_add_box(root, "LuminaireLens", Vector3(0.26, 0.06, 0.56), Vector3(0.0, 7.73, 1.32), _mat_lamp_glow, 260.0)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 7.45, 1.35)
	light.light_color = Color(1.0, 0.85, 0.58)
	light.light_energy = 3.2
	light.omni_range = 24.0
	light.omni_attenuation = 1.4
	light.add_to_group("harare_streetlights")
	root.add_child(light)


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, max_dist: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.visibility_range_end = max_dist
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


func _add_box_rot(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, yaw: float, mat: Material, max_dist: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = yaw
	mi.material_override = mat
	mi.visibility_range_end = max_dist
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


func _add_cyl(parent: Node3D, node_name: String, r_top: float, r_bot: float, h: float, pos: Vector3, rot: Vector3, mat: Material, max_dist: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 10
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.visibility_range_end = max_dist
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


var _foliage_mesh_cache: ArrayMesh = null


## Builds a shared organically-displaced foliage clump mesh (harmonic vertex
## perturbation + recomputed normals) so tree crowns read as leafy Harare
## canopies instead of smooth spheres.
func _get_organic_foliage_mesh() -> ArrayMesh:
	if _foliage_mesh_cache != null:
		return _foliage_mesh_cache
	var src_sphere := SphereMesh.new()
	src_sphere.radius = 1.0
	src_sphere.height = 2.0
	src_sphere.radial_segments = 14
	src_sphere.rings = 8
	var arrays: Array = src_sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in range(verts.size()):
		var v: Vector3 = verts[i]
		var n1: float = sin(v.x * 4.7 + v.y * 3.9) * cos(v.z * 4.3 - v.x * 2.1)
		var n2: float = sin(v.z * 7.1 + v.y * 6.3) * 0.5
		var disp: float = 1.0 + 0.22 * n1 + 0.12 * n2
		# Slightly flatten underside like real highveld shade crowns.
		if v.y < -0.15:
			v.y *= 0.78
		verts[i] = v * disp
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for idx in indices:
		st.add_vertex(verts[idx])
	st.generate_normals()
	_foliage_mesh_cache = st.commit()
	return _foliage_mesh_cache


func _add_foliage_cluster(parent: Node3D, node_name: String, pos: Vector3, radii: Vector3, mat: Material, max_dist: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _get_organic_foliage_mesh()
	mi.position = pos
	mi.scale = radii
	mi.rotation = Vector3(pos.x * 0.35, pos.z * 0.55, pos.y * 0.25)
	mi.material_override = mat
	mi.visibility_range_end = max_dist
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


func _apply_visibility_range(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = max_dist
	for child in node.get_children():
		_apply_visibility_range(child, max_dist)


## Converts WGS-84 lat/lon to ZoneRoot-local metres (matching ZoneBuilder.build_into
## which places ZoneRoot at zone_center_world so children sit at true HarareGeo coords).
func _to_zone_local(lat: float, lon: float) -> Vector3:
	return HarareGeo.to_world(lat, lon) - _zone_center

class_name V5HarareNightMarket
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare Night Market & Street Life Dressing (Wave 5 Agent 4)
## -----------------------------------------------------------------------------
## Authentic Harare First Street / Speke Ave / Joina City Plaza evening
## street-life atmosphere that comes alive at Golden Hour and Night ([T]):
##
##   1. Warm Overhead Festoon String-Light Canopies (8 catenary cable spans,
##      10 architectural support poles, 96 glowing golden Edison bulbs, and
##      12 warm amber OmniLight3D pools) spanning both the Joina Plaza Cafe
##      Terrace and the First Street Pedestrian Promenade.
##   2. 3 Authentic Harare Street-Food / Sadza-and-Braai & Craft Kiosks:
##      - Mai Tadiwa's Sadza & Braai (Joina City North Plaza West Terrace)
##      - Speke Ave Gango & Grill (Speke / Agostinho Neto Promenade, Joina South)
##      - First Street Shona Crafts & Curios (First Street Pedestrian Mall)
##      Each built with PBR painted timber cladding, corrugated IBR metal
##      canopy roofs with timber rafters, serving counters, warm glowing
##      interior lanterns, 2 wooden counter benches, chalkboard/painted menu
##      fascia boards, and (on food kiosks) charcoal drum braais with subtle
##      organic flickering ember glow.
##   3. Urban Hangout Furniture along Joina City Plaza, Speke Ave & First Street:
##      - 10 architectural mukwa-hardwood & charcoal cast-iron street benches
##      - 12 cast-concrete planters with layered Highveld greenery & flowering
##        bougainvillea / aloe accents.
##   4. Automatic V5DayNightCycle ([T]) harmonization:
##      Dynamically scales festoon bulb emission, warm overhead pools, kiosk
##      interior lights, and braai ember glow across Morning, Midday, Golden
##      Hour (17:15 default), and Joina City Night (21:00).
## =============================================================================

## Architectural festoon support poles (shared across catenary spans).
const FESTOON_POLES: Array[Dictionary] = [
	# Joina City North Plaza & Cafe Terrace (5 poles)
	{"id": "joina_nw", "pos": Vector3(-526.0, 0.0, 250.0), "height": 4.55},
	{"id": "joina_nc", "pos": Vector3(-513.0, 0.0, 251.2), "height": 4.65},
	{"id": "joina_ne", "pos": Vector3(-499.0, 0.0, 251.5), "height": 4.55},
	{"id": "joina_sw", "pos": Vector3(-524.0, 0.0, 257.5), "height": 4.50},
	{"id": "joina_se", "pos": Vector3(-499.5, 0.0, 258.0), "height": 4.50},
	# First Street Pedestrian Promenade (5 poles zigzagging N-to-S)
	{"id": "first_01", "pos": Vector3(-285.5, 0.0, 36.0), "height": 4.80},
	{"id": "first_02", "pos": Vector3(-273.0, 0.0, 42.0), "height": 4.80},
	{"id": "first_03", "pos": Vector3(-280.5, 0.0, 60.0), "height": 4.85},
	{"id": "first_04", "pos": Vector3(-266.5, 0.0, 74.0), "height": 4.85},
	{"id": "first_05", "pos": Vector3(-272.5, 0.0, 96.0), "height": 4.80},
]

## Warm overhead festoon string-light catenary spans.
const FESTOON_SPANS: Array[Dictionary] = [
	# Joina Plaza Cafe Terrace (4 spans)
	{
		"name": "Festoon_JoinaTerrace_West",
		"zone": "Joina City Plaza Cafe Terrace",
		"from_pole": "joina_nw",
		"to_pole": "joina_nc",
		"sag": 0.48,
		"bulbs": 11,
		"light_count": 1,
	},
	{
		"name": "Festoon_JoinaTerrace_CafeFront",
		"zone": "Joina City Plaza Cafe Terrace",
		"from_pole": "joina_nc",
		"to_pole": "joina_ne",
		"sag": 0.54,
		"bulbs": 13,
		"light_count": 2,
	},
	{
		"name": "Festoon_JoinaTerrace_CrossWest",
		"zone": "Joina City Plaza Cafe Terrace",
		"from_pole": "joina_nw",
		"to_pole": "joina_sw",
		"sag": 0.36,
		"bulbs": 7,
		"light_count": 1,
	},
	{
		"name": "Festoon_JoinaTerrace_CrossEast",
		"zone": "Joina City Plaza Cafe Terrace",
		"from_pole": "joina_ne",
		"to_pole": "joina_se",
		"sag": 0.34,
		"bulbs": 7,
		"light_count": 1,
	},
	# First Street Pedestrian Promenade (4 spans)
	{
		"name": "Festoon_FirstSt_Span01",
		"zone": "First Street Pedestrian Promenade",
		"from_pole": "first_01",
		"to_pole": "first_02",
		"sag": 0.52,
		"bulbs": 11,
		"light_count": 1,
	},
	{
		"name": "Festoon_FirstSt_Span02",
		"zone": "First Street Pedestrian Promenade",
		"from_pole": "first_02",
		"to_pole": "first_03",
		"sag": 0.64,
		"bulbs": 15,
		"light_count": 2,
	},
	{
		"name": "Festoon_FirstSt_Span03",
		"zone": "First Street Pedestrian Promenade",
		"from_pole": "first_03",
		"to_pole": "first_04",
		"sag": 0.64,
		"bulbs": 15,
		"light_count": 2,
	},
	{
		"name": "Festoon_FirstSt_Span04",
		"zone": "First Street Pedestrian Promenade",
		"from_pole": "first_04",
		"to_pole": "first_05",
		"sag": 0.72,
		"bulbs": 17,
		"light_count": 2,
	},
]

## 3 authentic Harare street-food / sadza-and-braai & craft kiosks.
## All coordinates verified against OSM building footprints, Joina City podium,
## and existing V5V10WorldProps / V5HarareSignage placements.
const HARARE_KIOSKS: Array[Dictionary] = [
	{
		"name": "Kiosk_JoinaPlaza_SadzaBraai",
		"zone": "Joina City North Plaza West Terrace",
		"title": "MAI TADIWA'S SADZA & BRAAI",
		"subtitle": "SADZA • BOEREWORS • T-BONE • MAZOE",
		"style": "braai_food",
		"pos": Vector3(-525.0, 0.0, 253.8),
		"yaw_deg": -16.0,
		"timber_mat": "timber_terracotta",
		"trim_mat": "timber_mukwa",
		"roof_mat": "corrugated_zinc",
		"accent_color": Color(0.95, 0.76, 0.28),
		"has_braai": true,
		"braai_side": 1.0,
	},
	{
		"name": "Kiosk_SpekeAve_GangoGrill",
		"zone": "Speke Ave (Agostinho Neto) Promenade",
		"title": "SPEKE AVE GANGO & GRILL",
		"subtitle": "GANGO • ROASTED MAIZE • NYAMA • MAHEU",
		"style": "braai_food",
		"pos": Vector3(-524.0, 0.0, 324.2),
		"yaw_deg": 170.0,
		"timber_mat": "timber_zim_green",
		"trim_mat": "timber_mukwa",
		"roof_mat": "corrugated_patina",
		"accent_color": Color(0.98, 0.80, 0.30),
		"has_braai": true,
		"braai_side": -1.0,
	},
	{
		"name": "Kiosk_FirstSt_ShonaCrafts",
		"zone": "First Street Pedestrian Promenade",
		"title": "FIRST STREET CRAFTS & CURIOS",
		"subtitle": "SHONA STONEWARE • TONGA BASKETS • ART",
		"style": "craft_curio",
		"pos": Vector3(-274.5, 0.0, 64.0),
		"yaw_deg": -76.0,
		"timber_mat": "timber_ochre",
		"trim_mat": "timber_indigo",
		"roof_mat": "corrugated_zinc",
		"accent_color": Color(0.96, 0.84, 0.56),
		"has_braai": false,
		"braai_side": 1.0,
	},
]

## Street benches along Joina City Plaza, Speke Ave Promenade & First Street Mall.
const PLAZA_BENCHES: Array[Dictionary] = [
	# Joina City North Plaza (6 benches)
	{"name": "Bench_JoinaNorth_W1", "zone": "Joina City North Plaza", "pos": Vector3(-541.5, 0.0, 251.2), "yaw_deg": 10.7},
	{"name": "Bench_JoinaNorth_W2", "zone": "Joina City North Plaza", "pos": Vector3(-534.5, 0.0, 250.4), "yaw_deg": 10.7},
	{"name": "Bench_JoinaNorth_CenterW", "zone": "Joina City North Plaza", "pos": Vector3(-521.5, 0.0, 249.6), "yaw_deg": 10.7},
	{"name": "Bench_JoinaNorth_CenterE", "zone": "Joina City North Plaza", "pos": Vector3(-512.0, 0.0, 249.8), "yaw_deg": 10.7},
	{"name": "Bench_JoinaNorth_CafeE1", "zone": "Joina City Plaza Cafe Terrace", "pos": Vector3(-498.5, 0.0, 254.2), "yaw_deg": -24.0},
	{"name": "Bench_JoinaNorth_CafeE2", "zone": "Joina City Plaza Cafe Terrace", "pos": Vector3(-493.5, 0.0, 255.8), "yaw_deg": -16.0},
	# Speke Ave Promenade (2 benches)
	{"name": "Bench_SpekeAve_W", "zone": "Speke Ave Promenade", "pos": Vector3(-534.0, 0.0, 324.8), "yaw_deg": 170.0},
	{"name": "Bench_SpekeAve_E", "zone": "Speke Ave Promenade", "pos": Vector3(-515.0, 0.0, 323.5), "yaw_deg": 170.0},
	# First Street Pedestrian Mall (2 benches)
	{"name": "Bench_FirstSt_N", "zone": "First Street Pedestrian Promenade", "pos": Vector3(-277.5, 0.0, 46.5), "yaw_deg": -76.0},
	{"name": "Bench_FirstSt_S", "zone": "First Street Pedestrian Promenade", "pos": Vector3(-270.0, 0.0, 82.0), "yaw_deg": -76.0},
]

## Cast-concrete planters with layered Zimbabwean Highveld greenery & blossoms.
const PLAZA_PLANTERS: Array[Dictionary] = [
	# Joina City North Plaza (8 planters)
	{"name": "Planter_JoinaNorth_01", "zone": "Joina City North Plaza", "pos": Vector3(-544.0, 0.0, 251.6), "yaw_deg": 10.7, "flora": "bougainvillea"},
	{"name": "Planter_JoinaNorth_02", "zone": "Joina City North Plaza", "pos": Vector3(-537.8, 0.0, 250.8), "yaw_deg": 10.7, "flora": "aloe"},
	{"name": "Planter_JoinaNorth_03", "zone": "Joina City North Plaza", "pos": Vector3(-531.0, 0.0, 250.1), "yaw_deg": 10.7, "flora": "jacaranda_shrub"},
	{"name": "Planter_JoinaNorth_04", "zone": "Joina City North Plaza", "pos": Vector3(-523.8, 0.0, 249.7), "yaw_deg": 10.7, "flora": "bougainvillea"},
	{"name": "Planter_JoinaNorth_05", "zone": "Joina City North Plaza", "pos": Vector3(-515.0, 0.0, 249.5), "yaw_deg": 10.7, "flora": "aloe"},
	{"name": "Planter_JoinaNorth_06", "zone": "Joina City Plaza Cafe Terrace", "pos": Vector3(-501.2, 0.0, 252.8), "yaw_deg": -18.0, "flora": "jacaranda_shrub"},
	{"name": "Planter_JoinaNorth_07", "zone": "Joina City Plaza Cafe Terrace", "pos": Vector3(-496.0, 0.0, 255.0), "yaw_deg": -20.0, "flora": "bougainvillea"},
	{"name": "Planter_JoinaNorth_08", "zone": "Joina City Plaza Cafe Terrace", "pos": Vector3(-490.8, 0.0, 256.4), "yaw_deg": -14.0, "flora": "aloe"},
	# Speke Ave Promenade (2 planters)
	{"name": "Planter_SpekeAve_01", "zone": "Speke Ave Promenade", "pos": Vector3(-530.2, 0.0, 324.5), "yaw_deg": 170.0, "flora": "bougainvillea"},
	{"name": "Planter_SpekeAve_02", "zone": "Speke Ave Promenade", "pos": Vector3(-518.5, 0.0, 323.8), "yaw_deg": 170.0, "flora": "aloe"},
	# First Street Pedestrian Mall (2 planters)
	{"name": "Planter_FirstSt_01", "zone": "First Street Pedestrian Promenade", "pos": Vector3(-276.4, 0.0, 56.5), "yaw_deg": -76.0, "flora": "jacaranda_shrub"},
	{"name": "Planter_FirstSt_02", "zone": "First Street Pedestrian Promenade", "pos": Vector3(-271.5, 0.0, 76.5), "yaw_deg": -76.0, "flora": "bougainvillea"},
]

const CABLE_SEGMENTS_PER_SPAN: int = 12
const BULB_RADIUS: float = 0.055
const GOLDEN_BULB_COLOR: Color = Color(1.0, 0.78, 0.36)
const INTERIOR_WARM_COLOR: Color = Color(1.0, 0.80, 0.46)
const EMBER_GLOW_COLOR: Color = Color(1.0, 0.30, 0.06)

@export var auto_build_on_ready: bool = true
@export var enable_dynamic_lights: bool = true
@export var collision_layer_bits: int = 1
@export var collision_mask_bits: int = 1
@export_range(0.0, 2.0, 0.05) var default_evening_intensity: float = 0.88

var _ground_height_fn: Callable = Callable()
var _built: bool = false
var _materials: Dictionary = {}
var _pole_anchors: Dictionary = {}
var _festoon_lights: Array[OmniLight3D] = []
var _kiosk_lights: Array[OmniLight3D] = []
var _ember_lights: Array[OmniLight3D] = []
var _ember_materials: Array[StandardMaterial3D] = []
var _placed_records: Array[Dictionary] = []

var _day_night_cycle: Node = null
var _day_night_scan_timer: float = 0.0
var _target_night_factor: float = 0.88
var _current_night_factor: float = 0.88
var _flicker_clock: float = 0.0

var _counts: Dictionary = {
	"festoon_poles": 0,
	"festoon_spans": 0,
	"festoon_bulbs": 0,
	"festoon_lights": 0,
	"kiosks": 0,
	"kiosk_counter_benches": 0,
	"braai_grills": 0,
	"kiosk_lights": 0,
	"street_benches": 0,
	"concrete_planters": 0,
	"colliders": 0,
}


func _ready() -> void:
	_target_night_factor = default_evening_intensity
	_current_night_factor = default_evening_intensity
	if auto_build_on_ready and not _built:
		build_night_market(_ground_height_fn)
	_try_bind_day_night_cycle()
	_apply_lighting_intensity(_current_night_factor)


func _process(delta: float) -> void:
	if not _built:
		return

	# Periodically look for V5DayNightCycle if it was added after us.
	if not is_instance_valid(_day_night_cycle):
		_day_night_scan_timer += delta
		if _day_night_scan_timer >= 1.0:
			_day_night_scan_timer = 0.0
			_try_bind_day_night_cycle()

	# Smoothly track Golden Hour / Night ([T]) lighting transitions.
	var diff: float = absf(_current_night_factor - _target_night_factor)
	if diff > 0.002:
		_current_night_factor = lerpf(_current_night_factor, _target_night_factor, clampf(delta * 3.5, 0.0, 1.0))
		_apply_lighting_intensity(_current_night_factor)

	# Gentle organic braai ember breathing / flicker.
	_flicker_clock += delta
	_update_braai_ember_flicker()


func setup(ground_height_fn: Callable = Callable()) -> Dictionary:
	return build_night_market(ground_height_fn)


func build(ground_height_fn: Callable = Callable()) -> Dictionary:
	return build_night_market(ground_height_fn)


func build_night_market(ground_height_fn: Callable = Callable()) -> Dictionary:
	_ground_height_fn = ground_height_fn
	_clear_children()
	_pole_anchors.clear()
	_festoon_lights.clear()
	_kiosk_lights.clear()
	_ember_lights.clear()
	_ember_materials.clear()
	_placed_records.clear()
	for k: String in _counts.keys():
		_counts[k] = 0

	_ensure_shared_materials()

	# 1. Overhead festoon poles & warm catenary string-light spans
	var festoon_root := Node3D.new()
	festoon_root.name = "HarareFestoonCanopies"
	add_child(festoon_root)
	_build_festoon_poles(festoon_root)
	_build_festoon_spans(festoon_root)

	# 2. 3 authentic Harare street-food / sadza-and-braai & craft kiosks
	var kiosks_root := Node3D.new()
	kiosks_root.name = "HarareNightMarketKiosks"
	add_child(kiosks_root)
	for kiosk_spec: Dictionary in HARARE_KIOSKS:
		_build_harare_kiosk(kiosks_root, kiosk_spec)

	# 3. Street benches along Joina City Plaza, Speke Ave & First Street
	var benches_root := Node3D.new()
	benches_root.name = "HararePlazaBenches"
	add_child(benches_root)
	for bench_spec: Dictionary in PLAZA_BENCHES:
		_build_street_bench(benches_root, bench_spec)

	# 4. Cast-concrete planters with Highveld greenery
	var planters_root := Node3D.new()
	planters_root.name = "HararePlazaPlanters"
	add_child(planters_root)
	for planter_spec: Dictionary in PLAZA_PLANTERS:
		_build_concrete_planter(planters_root, planter_spec)

	_built = true
	_try_bind_day_night_cycle()
	_apply_lighting_intensity(_current_night_factor)
	return get_night_market_summary()


func get_summary() -> Dictionary:
	return get_night_market_summary()


func get_night_market_summary() -> Dictionary:
	var total_props: int = (
		int(_counts["festoon_poles"])
		+ int(_counts["festoon_spans"])
		+ int(_counts["kiosks"])
		+ int(_counts["kiosk_counter_benches"])
		+ int(_counts["braai_grills"])
		+ int(_counts["street_benches"])
		+ int(_counts["concrete_planters"])
	)
	return {
		"total_props": total_props,
		"festoon_poles": int(_counts["festoon_poles"]),
		"festoon_spans": int(_counts["festoon_spans"]),
		"festoon_bulbs": int(_counts["festoon_bulbs"]),
		"festoon_lights": int(_counts["festoon_lights"]),
		"kiosks": int(_counts["kiosks"]),
		"kiosk_counter_benches": int(_counts["kiosk_counter_benches"]),
		"braai_grills": int(_counts["braai_grills"]),
		"kiosk_lights": int(_counts["kiosk_lights"]),
		"street_benches": int(_counts["street_benches"]),
		"concrete_planters": int(_counts["concrete_planters"]),
		"colliders": int(_counts["colliders"]),
		"night_intensity": _current_night_factor,
		"placements": _placed_records.duplicate(true),
	}


func set_time_of_day_preset(preset_id: String) -> void:
	match preset_id.to_lower():
		"morning":
			_target_night_factor = 0.22
		"midday":
			_target_night_factor = 0.14
		"golden_hour":
			_target_night_factor = 0.88
		"night":
			_target_night_factor = 1.40
		_:
			_target_night_factor = 0.88
	_apply_lighting_intensity(_target_night_factor)
	_current_night_factor = _target_night_factor


func set_night_intensity(factor: float) -> void:
	_target_night_factor = clampf(factor, 0.0, 2.0)
	_current_night_factor = _target_night_factor
	_apply_lighting_intensity(_current_night_factor)


# =============================================================================
# 1. OVERHEAD FESTOON STRING-LIGHT POLES & CATENARY SPANS
# =============================================================================

func _build_festoon_poles(parent_node: Node3D) -> void:
	var pole_mat: StandardMaterial3D = _materials["bronze_steel"] as StandardMaterial3D
	var concrete_mat: StandardMaterial3D = _materials["concrete_plinth"] as StandardMaterial3D
	var brass_mat: StandardMaterial3D = _materials["warm_brass"] as StandardMaterial3D

	for spec: Dictionary in FESTOON_POLES:
		var pole_id: String = str(spec["id"])
		var base_pos: Vector3 = spec["pos"] as Vector3
		var h: float = float(spec["height"])
		var gy: float = _sample_ground_y(base_pos.x, base_pos.z)
		var world_pos := Vector3(base_pos.x, gy, base_pos.z)

		var root := Node3D.new()
		root.name = "FestoonPole_" + pole_id
		root.position = world_pos
		root.add_to_group("v5_harare_night_market")
		root.add_to_group("v5_festoon_poles")
		parent_node.add_child(root)

		# Cast-concrete protective plinth collar
		var plinth := _make_cylinder(0.20, 0.24, 0.34, 10, concrete_mat)
		plinth.position = Vector3(0.0, 0.17, 0.0)
		root.add_child(plinth)

		# Tapered dark-bronze architectural steel shaft
		var shaft := _make_cylinder(0.055, 0.075, h - 0.30, 10, pole_mat)
		shaft.position = Vector3(0.0, 0.30 + (h - 0.30) * 0.5, 0.0)
		root.add_child(shaft)

		# Decorative brass collar ring & finial cap
		var ring := _make_cylinder(0.078, 0.078, 0.07, 10, brass_mat)
		ring.position = Vector3(0.0, h - 0.14, 0.0)
		root.add_child(ring)

		var finial := _make_sphere(0.075, 10, 6, brass_mat)
		finial.position = Vector3(0.0, h + 0.03, 0.0)
		root.add_child(finial)

		# Slender collider for pole base
		_add_box_collider(root, Vector3(0.0, 1.3, 0.0), Vector3(0.36, 2.6, 0.36))

		var anchor_world := Vector3(world_pos.x, world_pos.y + h - 0.14, world_pos.z)
		_pole_anchors[pole_id] = anchor_world
		_counts["festoon_poles"] = int(_counts["festoon_poles"]) + 1
		_placed_records.append({
			"type": "festoon_pole",
			"name": root.name,
			"pos": world_pos,
			"height": h,
		})


func _build_festoon_spans(parent_node: Node3D) -> void:
	var cable_mat: StandardMaterial3D = _materials["festoon_cable"] as StandardMaterial3D
	var socket_mat: StandardMaterial3D = _materials["bronze_steel"] as StandardMaterial3D
	var bulb_mat: StandardMaterial3D = _materials["festoon_bulb"] as StandardMaterial3D

	for spec: Dictionary in FESTOON_SPANS:
		var from_id: String = str(spec["from_pole"])
		var to_id: String = str(spec["to_pole"])
		if not _pole_anchors.has(from_id) or not _pole_anchors.has(to_id):
			continue

		var p0: Vector3 = _pole_anchors[from_id] as Vector3
		var p1: Vector3 = _pole_anchors[to_id] as Vector3
		var sag: float = float(spec["sag"])
		var bulb_count: int = int(spec["bulbs"])
		var light_count: int = int(spec["light_count"])
		var span_name: String = str(spec["name"])

		var span_root := Node3D.new()
		span_root.name = span_name
		span_root.add_to_group("v5_harare_night_market")
		span_root.add_to_group("v5_festoon_spans")
		parent_node.add_child(span_root)

		# 1. Catenary cable segments
		var prev_pt: Vector3 = _catenary_point(p0, p1, sag, 0.0)
		for seg_i: int in range(1, CABLE_SEGMENTS_PER_SPAN + 1):
			var t: float = float(seg_i) / float(CABLE_SEGMENTS_PER_SPAN)
			var next_pt: Vector3 = _catenary_point(p0, p1, sag, t)
			var seg_mesh := _make_segment_cylinder(prev_pt, next_pt, 0.014, cable_mat)
			span_root.add_child(seg_mesh)
			prev_pt = next_pt

		# 2. Hanging Edison bulbs along the catenary
		for b_i: int in range(bulb_count):
			var t_b: float = (float(b_i) + 0.5) / float(bulb_count)
			var cable_pt: Vector3 = _catenary_point(p0, p1, sag, t_b)

			var drop_cord := _make_cylinder(0.008, 0.008, 0.14, 6, cable_mat)
			drop_cord.position = cable_pt + Vector3(0.0, -0.07, 0.0)
			span_root.add_child(drop_cord)

			var socket := _make_cylinder(0.022, 0.026, 0.055, 8, socket_mat)
			socket.position = cable_pt + Vector3(0.0, -0.155, 0.0)
			span_root.add_child(socket)

			var bulb := _make_sphere(BULB_RADIUS, 8, 6, bulb_mat)
			bulb.position = cable_pt + Vector3(0.0, -0.215, 0.0)
			bulb.scale = Vector3(0.92, 1.25, 0.92)
			bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			span_root.add_child(bulb)

			_counts["festoon_bulbs"] = int(_counts["festoon_bulbs"]) + 1

		# 3. Warm overhead amber light pools (shadow-free for Compatibility safety)
		if enable_dynamic_lights:
			for l_i: int in range(light_count):
				var t_l: float = (float(l_i) + 0.5) / float(light_count)
				var lp: Vector3 = _catenary_point(p0, p1, sag, t_l) + Vector3(0.0, -0.45, 0.0)
				var omni := OmniLight3D.new()
				omni.name = "%s_WarmPool_%02d" % [span_name, l_i + 1]
				omni.position = lp
				omni.light_color = GOLDEN_BULB_COLOR
				omni.light_energy = 1.65
				omni.omni_range = 14.0
				omni.omni_attenuation = 1.35
				omni.shadow_enabled = false
				span_root.add_child(omni)
				_festoon_lights.append(omni)
				_counts["festoon_lights"] = int(_counts["festoon_lights"]) + 1

		_counts["festoon_spans"] = int(_counts["festoon_spans"]) + 1
		_placed_records.append({
			"type": "festoon_span",
			"name": span_name,
			"zone": str(spec["zone"]),
			"from": p0,
			"to": p1,
			"bulbs": bulb_count,
		})


static func _catenary_point(p0: Vector3, p1: Vector3, sag: float, t: float) -> Vector3:
	var linear: Vector3 = p0.lerp(p1, t)
	var sag_offset: float = 4.0 * sag * t * (1.0 - t)
	return Vector3(linear.x, linear.y - sag_offset, linear.z)


# =============================================================================
# 2. AUTHENTIC HARARE STREET-FOOD / SADZA-AND-BRAAI & CRAFT KIOSKS
# =============================================================================

func _build_harare_kiosk(parent_node: Node3D, spec: Dictionary) -> void:
	var kiosk_name: String = str(spec["name"])
	var base_pos: Vector3 = spec["pos"] as Vector3
	var yaw_deg: float = float(spec["yaw_deg"])
	var style: String = str(spec["style"])
	var has_braai: bool = bool(spec["has_braai"])
	var braai_side: float = float(spec["braai_side"])

	var gy: float = _sample_ground_y(base_pos.x, base_pos.z)
	var world_pos := Vector3(base_pos.x, gy, base_pos.z)

	var root := Node3D.new()
	root.name = kiosk_name
	root.position = world_pos
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.add_to_group("v5_harare_night_market")
	root.add_to_group("v5_harare_kiosks")
	parent_node.add_child(root)

	var timber_mat: StandardMaterial3D = _materials[str(spec["timber_mat"])] as StandardMaterial3D
	var trim_mat: StandardMaterial3D = _materials[str(spec["trim_mat"])] as StandardMaterial3D
	var roof_mat: StandardMaterial3D = _materials[str(spec["roof_mat"])] as StandardMaterial3D
	var counter_mat: StandardMaterial3D = _materials["timber_mukwa"] as StandardMaterial3D
	var dark_iron_mat: StandardMaterial3D = _materials["cast_iron"] as StandardMaterial3D
	var concrete_mat: StandardMaterial3D = _materials["concrete_plinth"] as StandardMaterial3D
	var chalkboard_mat: StandardMaterial3D = _materials["chalkboard"] as StandardMaterial3D
	var lantern_mat: StandardMaterial3D = _materials["kiosk_lantern"] as StandardMaterial3D

	# Kiosk footprint: Width 3.4m (X: -1.7..1.7), Depth 2.2m (Z: -1.1..1.1), Height 2.85m
	# Front serving counter faces +Z.
	var k_w: float = 3.4
	var k_d: float = 2.2
	var base_h: float = 0.10
	var counter_h: float = 1.02
	var eave_front_y: float = 2.75
	var eave_back_y: float = 2.42

	# 1. Grounded timber-framed concrete deck plinth
	var plinth := _make_box(Vector3(k_w + 0.16, base_h, k_d + 0.16), concrete_mat)
	plinth.position = Vector3(0.0, base_h * 0.5, 0.0)
	root.add_child(plinth)

	# 2. Lower painted timber enclosure (back, left, right, front knee-wall)
	var back_wall := _make_box(Vector3(k_w, eave_back_y - base_h, 0.12), timber_mat)
	back_wall.position = Vector3(0.0, base_h + (eave_back_y - base_h) * 0.5, -k_d * 0.5 + 0.06)
	root.add_child(back_wall)

	for sx: float in [-1.0, 1.0]:
		var side_lower := _make_box(Vector3(0.12, counter_h - base_h, k_d), timber_mat)
		side_lower.position = Vector3(sx * (k_w * 0.5 - 0.06), base_h + (counter_h - base_h) * 0.5, 0.0)
		root.add_child(side_lower)

		# Back half of side wall rises to roof for cozy sheltered interior
		var side_upper := _make_box(Vector3(0.12, eave_back_y - counter_h, k_d * 0.48), timber_mat)
		side_upper.position = Vector3(sx * (k_w * 0.5 - 0.06), counter_h + (eave_back_y - counter_h) * 0.5, -k_d * 0.26)
		root.add_child(side_upper)

	var front_knee := _make_box(Vector3(k_w - 0.16, counter_h - base_h, 0.12), timber_mat)
	front_knee.position = Vector3(0.0, base_h + (counter_h - base_h) * 0.5, k_d * 0.5 - 0.10)
	root.add_child(front_knee)

	# Vertical clapboard timber batten ribs across front knee-wall for authentic PBR depth
	for rib_i: int in range(-6, 7):
		var batten := _make_box(Vector3(0.045, counter_h - base_h - 0.08, 0.035), trim_mat)
		batten.position = Vector3(float(rib_i) * 0.25, base_h + (counter_h - base_h) * 0.5, k_d * 0.5 - 0.025)
		root.add_child(batten)

	# 3. Four structural corner timber posts
	for cx: float in [-k_w * 0.5 + 0.07, k_w * 0.5 - 0.07]:
		var front_post := _make_box(Vector3(0.11, eave_front_y - base_h, 0.11), trim_mat)
		front_post.position = Vector3(cx, base_h + (eave_front_y - base_h) * 0.5, k_d * 0.5 - 0.10)
		root.add_child(front_post)

		var back_post := _make_box(Vector3(0.11, eave_back_y - base_h, 0.11), trim_mat)
		back_post.position = Vector3(cx, base_h + (eave_back_y - base_h) * 0.5, -k_d * 0.5 + 0.07)
		root.add_child(back_post)

	# 4. Warm Mukwa hardwood serving counter (overhanging +Z for patrons)
	var counter_top := _make_box(Vector3(k_w + 0.12, 0.07, 0.62), counter_mat)
	counter_top.position = Vector3(0.0, counter_h + 0.035, k_d * 0.5 + 0.06)
	root.add_child(counter_top)

	# Interior back prep shelf
	var prep_shelf := _make_box(Vector3(k_w - 0.28, 0.06, 0.52), counter_mat)
	prep_shelf.position = Vector3(0.0, counter_h - 0.02, -k_d * 0.5 + 0.40)
	root.add_child(prep_shelf)

	# 5. Pitched Corrugated IBR Metal Canopy Roof with exposed timber rafters
	var roof_pivot := Node3D.new()
	roof_pivot.name = "CorrugatedCanopyRoof"
	roof_pivot.position = Vector3(0.0, (eave_front_y + eave_back_y) * 0.5 + 0.08, 0.12)
	roof_pivot.rotation_degrees = Vector3(8.5, 0.0, 0.0) # Slopes back toward -Z
	root.add_child(roof_pivot)

	var roof_w: float = k_w + 0.72
	var roof_d: float = k_d + 1.05
	var roof_deck := _make_box(Vector3(roof_w, 0.045, roof_d), roof_mat)
	roof_pivot.add_child(roof_deck)

	# Corrugated IBR sheet metal ribs running front-to-back
	var num_ribs: int = 15
	for r_i: int in range(num_ribs):
		var frac: float = float(r_i) / float(num_ribs - 1) - 0.5
		var rib := _make_box(Vector3(0.055, 0.035, roof_d + 0.02), roof_mat)
		rib.position = Vector3(frac * (roof_w - 0.16), 0.035, 0.0)
		roof_pivot.add_child(rib)

	# Exposed underside timber rafters
	for raf_i: int in range(-2, 3):
		var rafter := _make_box(Vector3(0.075, 0.09, roof_d - 0.16), trim_mat)
		rafter.position = Vector3(float(raf_i) * 0.82, -0.065, 0.0)
		roof_pivot.add_child(rafter)

	# 6. Painted Fascia Signboard with crisp Harare kiosk lettering
	var fascia := _make_box(Vector3(k_w + 0.20, 0.42, 0.07), chalkboard_mat)
	fascia.position = Vector3(0.0, eave_front_y - 0.12, k_d * 0.5 + 0.24)
	root.add_child(fascia)

	var fascia_trim_top := _make_box(Vector3(k_w + 0.24, 0.04, 0.09), trim_mat)
	fascia_trim_top.position = Vector3(0.0, eave_front_y + 0.09, k_d * 0.5 + 0.24)
	root.add_child(fascia_trim_top)

	var title_lbl := Label3D.new()
	title_lbl.text = str(spec["title"])
	title_lbl.font_size = 38
	title_lbl.pixel_size = 0.0042
	title_lbl.modulate = spec["accent_color"] as Color
	title_lbl.outline_modulate = Color(0.05, 0.04, 0.03)
	title_lbl.outline_size = 6
	title_lbl.position = Vector3(0.0, eave_front_y - 0.05, k_d * 0.5 + 0.285)
	root.add_child(title_lbl)

	var sub_lbl := Label3D.new()
	sub_lbl.text = str(spec["subtitle"])
	sub_lbl.font_size = 24
	sub_lbl.pixel_size = 0.0036
	sub_lbl.modulate = Color(0.96, 0.94, 0.88)
	sub_lbl.outline_modulate = Color(0.05, 0.04, 0.03)
	sub_lbl.outline_size = 4
	sub_lbl.position = Vector3(0.0, eave_front_y - 0.22, k_d * 0.5 + 0.285)
	root.add_child(sub_lbl)

	# 7. Warm glowing interior pendant lanterns (2 per kiosk) + interior OmniLight3D
	for lx: float in [-0.78, 0.78]:
		var cord := _make_cylinder(0.01, 0.01, 0.34, 6, dark_iron_mat)
		cord.position = Vector3(lx, eave_front_y - 0.34, 0.18)
		root.add_child(cord)

		var shade := _make_cylinder(0.06, 0.18, 0.14, 10, dark_iron_mat)
		shade.position = Vector3(lx, eave_front_y - 0.52, 0.18)
		root.add_child(shade)

		var globe := _make_sphere(0.095, 10, 6, lantern_mat)
		globe.position = Vector3(lx, eave_front_y - 0.62, 0.18)
		globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(globe)

	if enable_dynamic_lights:
		var interior_light := OmniLight3D.new()
		interior_light.name = kiosk_name + "_InteriorWarmLight"
		interior_light.position = Vector3(0.0, eave_front_y - 0.68, 0.32)
		interior_light.light_color = INTERIOR_WARM_COLOR
		interior_light.light_energy = 2.15
		interior_light.omni_range = 9.5
		interior_light.omni_attenuation = 1.45
		interior_light.shadow_enabled = false
		root.add_child(interior_light)
		_kiosk_lights.append(interior_light)
		_counts["kiosk_lights"] = int(_counts["kiosk_lights"]) + 1

	# 8. Kiosk-specific authentic counter dressing
	if style == "braai_food":
		_dress_food_kiosk_counter(root, counter_h + 0.07, k_d * 0.5 + 0.06)
	else:
		_dress_craft_kiosk_counter(root, counter_h + 0.07, k_d * 0.5 + 0.06)

	# 9. Charcoal Drum Braai Grill with glowing ember bed (on food kiosks)
	if has_braai:
		_build_braai_drum(root, kiosk_name, Vector3(braai_side * (k_w * 0.5 + 0.68), 0.0, 0.35))

	# 10. Two Wooden Counter Benches flanking the serving front
	for b_idx: int in range(2):
		var bx: float = -0.88 if b_idx == 0 else 0.88
		_build_kiosk_counter_bench(root, Vector3(bx, 0.0, k_d * 0.5 + 0.92))

	# Main kiosk StaticBody3D collider
	_add_box_collider(root, Vector3(0.0, 1.35, 0.0), Vector3(k_w + 0.12, 2.70, k_d + 0.24))

	_counts["kiosks"] = int(_counts["kiosks"]) + 1
	_placed_records.append({
		"type": "kiosk",
		"name": kiosk_name,
		"zone": str(spec["zone"]),
		"title": str(spec["title"]),
		"style": style,
		"pos": world_pos,
		"yaw_deg": yaw_deg,
		"has_braai": has_braai,
	})


func _dress_food_kiosk_counter(root: Node3D, top_y: float, counter_z: float) -> void:
	var steel_mat: StandardMaterial3D = _materials["stainless_steel"] as StandardMaterial3D
	var enamel_mat: StandardMaterial3D = _materials["enamel_red"] as StandardMaterial3D
	var brass_mat: StandardMaterial3D = _materials["warm_brass"] as StandardMaterial3D

	# Two gleaming stainless-steel sadza / stew warming pots on the counter
	for px: float in [-0.95, -0.42]:
		var pot := _make_cylinder(0.17, 0.15, 0.22, 12, steel_mat)
		pot.position = Vector3(px, top_y + 0.11, counter_z - 0.08)
		root.add_child(pot)

		var lid := _make_cylinder(0.18, 0.18, 0.03, 12, steel_mat)
		lid.position = Vector3(px, top_y + 0.23, counter_z - 0.08)
		root.add_child(lid)

		var knob := _make_sphere(0.025, 8, 6, brass_mat)
		knob.position = Vector3(px, top_y + 0.26, counter_z - 0.08)
		root.add_child(knob)

	# Stack of classic Zimbabwean enamel serving plates & Mazoe/chilli condiment tray
	var plate_stack := _make_cylinder(0.13, 0.11, 0.12, 12, enamel_mat)
	plate_stack.position = Vector3(0.32, top_y + 0.06, counter_z - 0.05)
	root.add_child(plate_stack)

	for b_i: int in range(3):
		var bottle := _make_cylinder(0.032, 0.038, 0.22, 8, brass_mat if b_i == 0 else enamel_mat)
		bottle.position = Vector3(0.78 + float(b_i) * 0.12, top_y + 0.11, counter_z - 0.06)
		root.add_child(bottle)


func _dress_craft_kiosk_counter(root: Node3D, top_y: float, counter_z: float) -> void:
	var stone_mat: StandardMaterial3D = _materials["shona_soapstone"] as StandardMaterial3D
	var basket_mat: StandardMaterial3D = _materials["woven_reed"] as StandardMaterial3D
	var terra_mat: StandardMaterial3D = _materials["timber_terracotta"] as StandardMaterial3D

	# Stylized Shona serpentine/soapstone sculptures on left counter
	for s_i: int in range(3):
		var h: float = 0.24 + float(s_i) * 0.08
		var sc := _make_cylinder(0.055, 0.085, h, 10, stone_mat)
		sc.position = Vector3(-1.05 + float(s_i) * 0.26, top_y + h * 0.5, counter_z - 0.06)
		root.add_child(sc)

		var head := _make_sphere(0.068, 10, 8, stone_mat)
		head.position = Vector3(-1.05 + float(s_i) * 0.26, top_y + h + 0.04, counter_z - 0.06)
		head.scale = Vector3(0.85, 1.25, 0.85)
		root.add_child(head)

	# Woven Tonga-style decorative reed baskets & painted calabash bowls
	for w_i: int in range(3):
		var rad: float = 0.17 - float(w_i) * 0.025
		var basket := _make_cylinder(rad, rad * 0.72, 0.16, 12, basket_mat)
		basket.position = Vector3(0.15 + float(w_i) * 0.34, top_y + 0.08, counter_z - 0.05)
		root.add_child(basket)

	var calabash := _make_sphere(0.13, 10, 8, terra_mat)
	calabash.position = Vector3(1.18, top_y + 0.12, counter_z - 0.04)
	calabash.scale = Vector3(1.0, 0.86, 1.0)
	root.add_child(calabash)


func _build_braai_drum(parent_node: Node3D, kiosk_name: String, local_pos: Vector3) -> void:
	var iron_mat: StandardMaterial3D = _materials["cast_iron"] as StandardMaterial3D
	var steel_mat: StandardMaterial3D = _materials["stainless_steel"] as StandardMaterial3D

	# Dedicated ember material per grill so each can breathe slightly out of phase
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(0.20, 0.05, 0.03)
	ember_mat.roughness = 0.92
	ember_mat.metallic = 0.0
	ember_mat.emission_enabled = true
	ember_mat.emission = EMBER_GLOW_COLOR
	ember_mat.emission_energy_multiplier = 2.6
	_ember_materials.append(ember_mat)

	var braai := Node3D.new()
	braai.name = kiosk_name + "_BraaiDrum"
	braai.position = local_pos
	parent_node.add_child(braai)

	# 4 splayed steel legs
	for lx: float in [-0.32, 0.32]:
		for lz: float in [-0.22, 0.22]:
			var leg := _make_cylinder(0.022, 0.026, 0.78, 6, iron_mat)
			leg.position = Vector3(lx, 0.39, lz)
			braai.add_child(leg)

	# Half-cut 200L oil-drum braai firebox
	var drum := _make_cylinder(0.28, 0.28, 0.82, 12, iron_mat)
	drum.position = Vector3(0.0, 0.78, 0.0)
	drum.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	drum.scale = Vector3(1.0, 1.0, 0.92)
	braai.add_child(drum)

	# Glowing hardwood charcoal ember bed
	var ember_bed := _make_box(Vector3(0.74, 0.07, 0.44), ember_mat)
	ember_bed.position = Vector3(0.0, 0.93, 0.0)
	braai.add_child(ember_bed)

	# Individual glowing coal lumps
	for c_i: int in range(8):
		var cx: float = -0.28 + float(c_i) * 0.08
		var cz: float = -0.10 if (c_i % 2 == 0) else 0.09
		var coal := _make_sphere(0.048, 6, 5, ember_mat)
		coal.position = Vector3(cx, 0.97, cz)
		coal.scale = Vector3(1.2, 0.65, 1.0)
		braai.add_child(coal)

	# Stainless steel grill grate bars above the embers
	for g_i: int in range(-3, 4):
		var bar := _make_box(Vector3(0.76, 0.014, 0.016), steel_mat)
		bar.position = Vector3(0.0, 1.03, float(g_i) * 0.068)
		braai.add_child(bar)

	# Subtle warm red-orange braai ember OmniLight3D
	if enable_dynamic_lights:
		var ember_light := OmniLight3D.new()
		ember_light.name = kiosk_name + "_BraaiEmberLight"
		ember_light.position = Vector3(0.0, 1.18, 0.0)
		ember_light.light_color = Color(1.0, 0.36, 0.10)
		ember_light.light_energy = 1.25
		ember_light.omni_range = 4.6
		ember_light.omni_attenuation = 1.8
		ember_light.shadow_enabled = false
		braai.add_child(ember_light)
		_ember_lights.append(ember_light)

	_add_box_collider(braai, Vector3(0.0, 0.52, 0.0), Vector3(0.86, 1.04, 0.60))
	_counts["braai_grills"] = int(_counts["braai_grills"]) + 1


func _build_kiosk_counter_bench(parent_node: Node3D, local_pos: Vector3) -> void:
	var wood_mat: StandardMaterial3D = _materials["timber_mukwa"] as StandardMaterial3D
	var iron_mat: StandardMaterial3D = _materials["cast_iron"] as StandardMaterial3D

	var bench := Node3D.new()
	bench.name = "KioskCounterBench"
	bench.position = local_pos
	parent_node.add_child(bench)

	# Timber plank seat (1.28m wide, 0.38m deep, seat height 0.46m)
	var seat := _make_box(Vector3(1.28, 0.055, 0.38), wood_mat)
	seat.position = Vector3(0.0, 0.44, 0.0)
	bench.add_child(seat)

	# Two dark-iron bench leg frames + cross stretcher
	for sx: float in [-0.50, 0.50]:
		var leg := _make_box(Vector3(0.06, 0.42, 0.34), iron_mat)
		leg.position = Vector3(sx, 0.21, 0.0)
		bench.add_child(leg)

	var stretcher := _make_box(Vector3(1.04, 0.04, 0.05), iron_mat)
	stretcher.position = Vector3(0.0, 0.16, 0.0)
	bench.add_child(stretcher)

	_add_box_collider(bench, Vector3(0.0, 0.24, 0.0), Vector3(1.30, 0.48, 0.42))
	_counts["kiosk_counter_benches"] = int(_counts["kiosk_counter_benches"]) + 1


# =============================================================================
# 3. URBAN STREET BENCHES (JOINA CITY PLAZA, SPEKE AVE & FIRST STREET)
# =============================================================================

func _build_street_bench(parent_node: Node3D, spec: Dictionary) -> void:
	var bench_name: String = str(spec["name"])
	var base_pos: Vector3 = spec["pos"] as Vector3
	var yaw_deg: float = float(spec["yaw_deg"])
	var gy: float = _sample_ground_y(base_pos.x, base_pos.z)
	var world_pos := Vector3(base_pos.x, gy, base_pos.z)

	var root := Node3D.new()
	root.name = bench_name
	root.position = world_pos
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.add_to_group("v5_harare_night_market")
	root.add_to_group("v5_plaza_benches")
	parent_node.add_child(root)

	var wood_mat: StandardMaterial3D = _materials["timber_mukwa"] as StandardMaterial3D
	var iron_mat: StandardMaterial3D = _materials["cast_iron"] as StandardMaterial3D

	var bench_w: float = 1.92
	# 3 cast-iron architectural leg frames + armrests
	for sx: float in [-0.82, 0.0, 0.82]:
		var leg_front := _make_box(Vector3(0.065, 0.44, 0.065), iron_mat)
		leg_front.position = Vector3(sx, 0.22, 0.22)
		root.add_child(leg_front)

		var leg_back := _make_box(Vector3(0.065, 0.84, 0.065), iron_mat)
		leg_back.position = Vector3(sx, 0.42, -0.22)
		leg_back.rotation_degrees = Vector3(-9.0, 0.0, 0.0)
		root.add_child(leg_back)

		var seat_bar := _make_box(Vector3(0.065, 0.055, 0.50), iron_mat)
		seat_bar.position = Vector3(sx, 0.42, 0.0)
		root.add_child(seat_bar)

		if absf(sx) > 0.5:
			var arm := _make_box(Vector3(0.06, 0.045, 0.48), iron_mat)
			arm.position = Vector3(sx, 0.62, 0.02)
			root.add_child(arm)

			var arm_post := _make_box(Vector3(0.05, 0.20, 0.05), iron_mat)
			arm_post.position = Vector3(sx, 0.52, 0.22)
			root.add_child(arm_post)

	# 4 slatted Mukwa hardwood seat planks
	for s_i: int in range(4):
		var sz: float = -0.15 + float(s_i) * 0.115
		var slat := _make_box(Vector3(bench_w, 0.038, 0.09), wood_mat)
		slat.position = Vector3(0.0, 0.465, sz)
		root.add_child(slat)

	# 3 slatted Mukwa hardwood backrest planks
	for b_i: int in range(3):
		var by: float = 0.58 + float(b_i) * 0.125
		var bz: float = -0.23 - float(b_i) * 0.022
		var back_slat := _make_box(Vector3(bench_w, 0.095, 0.035), wood_mat)
		back_slat.position = Vector3(0.0, by, bz)
		back_slat.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
		root.add_child(back_slat)

	_add_box_collider(root, Vector3(0.0, 0.44, 0.0), Vector3(bench_w + 0.08, 0.88, 0.62))
	_counts["street_benches"] = int(_counts["street_benches"]) + 1
	_placed_records.append({
		"type": "street_bench",
		"name": bench_name,
		"zone": str(spec["zone"]),
		"pos": world_pos,
		"yaw_deg": yaw_deg,
	})


# =============================================================================
# 4. CAST-CONCRETE PLANTERS WITH HIGHVELD GREENERY
# =============================================================================

func _build_concrete_planter(parent_node: Node3D, spec: Dictionary) -> void:
	var planter_name: String = str(spec["name"])
	var base_pos: Vector3 = spec["pos"] as Vector3
	var yaw_deg: float = float(spec["yaw_deg"])
	var flora_kind: String = str(spec["flora"])
	var gy: float = _sample_ground_y(base_pos.x, base_pos.z)
	var world_pos := Vector3(base_pos.x, gy, base_pos.z)

	var root := Node3D.new()
	root.name = planter_name
	root.position = world_pos
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.add_to_group("v5_harare_night_market")
	root.add_to_group("v5_plaza_planters")
	parent_node.add_child(root)

	var concrete_mat: StandardMaterial3D = _materials["concrete_planter"] as StandardMaterial3D
	var coping_mat: StandardMaterial3D = _materials["concrete_plinth"] as StandardMaterial3D
	var soil_mat: StandardMaterial3D = _materials["rich_soil"] as StandardMaterial3D
	var leaf_mat: StandardMaterial3D = _materials["foliage_deep"] as StandardMaterial3D
	var aloe_mat: StandardMaterial3D = _materials["foliage_aloe"] as StandardMaterial3D
	var bloom_mat: StandardMaterial3D = (
		_materials["bloom_bougainvillea"] as StandardMaterial3D
		if flora_kind == "bougainvillea"
		else _materials["bloom_jacaranda"] as StandardMaterial3D
	)

	# Architectural recessed-base cast-concrete planter box (1.48m x 0.84m x 0.66m)
	var toe_kick := _make_box(Vector3(1.34, 0.08, 0.72), coping_mat)
	toe_kick.position = Vector3(0.0, 0.04, 0.0)
	root.add_child(toe_kick)

	var body := _make_box(Vector3(1.48, 0.50, 0.84), concrete_mat)
	body.position = Vector3(0.0, 0.33, 0.0)
	root.add_child(body)

	var coping := _make_box(Vector3(1.56, 0.08, 0.92), coping_mat)
	coping.position = Vector3(0.0, 0.62, 0.0)
	root.add_child(coping)

	var soil := _make_box(Vector3(1.36, 0.05, 0.72), soil_mat)
	soil.position = Vector3(0.0, 0.645, 0.0)
	root.add_child(soil)

	# Layered Zimbabwean Highveld flora
	if flora_kind == "aloe":
		# Sculptural Highveld aloe / agave rosette fronds
		for cluster_x: float in [-0.36, 0.36]:
			for frond_i: int in range(8):
				var ang: float = float(frond_i) * (TAU / 8.0)
				var frond := _make_box(Vector3(0.08, 0.44, 0.03), aloe_mat)
				frond.position = Vector3(cluster_x + cos(ang) * 0.14, 0.84, sin(ang) * 0.14)
				frond.rotation_degrees = Vector3(sin(ang) * 32.0, -rad_to_deg(ang), -cos(ang) * 32.0)
				root.add_child(frond)
		var center_spike := _make_cylinder(0.015, 0.04, 0.56, 6, _materials["bloom_bougainvillea"] as StandardMaterial3D)
		center_spike.position = Vector3(0.0, 0.94, 0.0)
		root.add_child(center_spike)
	else:
		# Lush layered ornamental shrubs with vibrant Harare blossoms
		var mound_offsets: Array[Vector3] = [
			Vector3(-0.38, 0.86, 0.06),
			Vector3(0.0, 0.94, -0.04),
			Vector3(0.38, 0.86, 0.05),
		]
		for m_i: int in range(mound_offsets.size()):
			var mp: Vector3 = mound_offsets[m_i]
			var rad: float = 0.29 if m_i == 1 else 0.24
			var shrub := _make_sphere(rad, 10, 8, leaf_mat)
			shrub.position = mp
			shrub.scale = Vector3(1.15, 0.88, 1.05)
			root.add_child(shrub)

			# Blossom accents crowning the foliage
			for fl_i: int in range(3):
				var fang: float = float(fl_i) * (TAU / 3.0) + float(m_i) * 0.7
				var blossom := _make_sphere(0.075, 8, 6, bloom_mat)
				blossom.position = mp + Vector3(cos(fang) * rad * 0.65, rad * 0.58, sin(fang) * rad * 0.65)
				root.add_child(blossom)

	_add_box_collider(root, Vector3(0.0, 0.34, 0.0), Vector3(1.56, 0.68, 0.92))
	_counts["concrete_planters"] = int(_counts["concrete_planters"]) + 1
	_placed_records.append({
		"type": "concrete_planter",
		"name": planter_name,
		"zone": str(spec["zone"]),
		"flora": flora_kind,
		"pos": world_pos,
		"yaw_deg": yaw_deg,
	})


# =============================================================================
# DAY-NIGHT CYCLE ([T]) INTEGRATION & ORGANIC EMBER FLICKER
# =============================================================================

func _try_bind_day_night_cycle() -> void:
	if is_instance_valid(_day_night_cycle) or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	var found: Node = _find_day_night_node(tree.root)
	if found == null:
		return
	_day_night_cycle = found
	if found.has_signal("preset_changed"):
		if not found.is_connected("preset_changed", Callable(self, "_on_day_night_preset_changed")):
			found.connect("preset_changed", Callable(self, "_on_day_night_preset_changed"))
	if found.has_signal("time_of_day_updated"):
		if not found.is_connected("time_of_day_updated", Callable(self, "_on_time_of_day_updated")):
			found.connect("time_of_day_updated", Callable(self, "_on_time_of_day_updated"))

	# Sync immediately to the active preset
	if found.has_method("get_current_preset"):
		var preset_info: Variant = found.call("get_current_preset")
		if preset_info is Dictionary and (preset_info as Dictionary).has("id"):
			set_time_of_day_preset(str((preset_info as Dictionary)["id"]))


func _find_day_night_node(root: Node) -> Node:
	if root == null:
		return null
	if root.has_signal("preset_changed") and root.has_signal("time_of_day_updated"):
		return root
	for child: Node in root.get_children():
		var hit: Node = _find_day_night_node(child)
		if hit != null:
			return hit
	return null


func _on_day_night_preset_changed(preset_id: String, _preset_index: int, _display_label: String) -> void:
	match preset_id.to_lower():
		"morning":
			_target_night_factor = 0.22
		"midday":
			_target_night_factor = 0.14
		"golden_hour":
			_target_night_factor = 0.88
		"night":
			_target_night_factor = 1.40
		_:
			_target_night_factor = 0.88


func _on_time_of_day_updated(hour_24: float, _formatted_time: String, _preset_id: String) -> void:
	# Smooth curve across 24 hours: bright evening/night (17:00..05:30), soft daytime (07:30..16:00)
	if hour_24 >= 19.5 or hour_24 < 5.5:
		_target_night_factor = 1.40
	elif hour_24 >= 16.5 and hour_24 < 19.5:
		var t: float = (hour_24 - 16.5) / 3.0
		_target_night_factor = lerpf(0.25, 1.40, clampf(t, 0.0, 1.0))
	elif hour_24 >= 5.5 and hour_24 < 8.0:
		var t_dawn: float = (hour_24 - 5.5) / 2.5
		_target_night_factor = lerpf(1.30, 0.20, clampf(t_dawn, 0.0, 1.0))
	else:
		_target_night_factor = 0.16


func _apply_lighting_intensity(factor: float) -> void:
	if _materials.has("festoon_bulb"):
		var bulb_mat: StandardMaterial3D = _materials["festoon_bulb"] as StandardMaterial3D
		bulb_mat.emission_energy_multiplier = lerpf(0.45, 4.6, clampf(factor / 1.4, 0.0, 1.0))

	if _materials.has("kiosk_lantern"):
		var lantern_mat: StandardMaterial3D = _materials["kiosk_lantern"] as StandardMaterial3D
		lantern_mat.emission_energy_multiplier = lerpf(0.50, 3.8, clampf(factor / 1.4, 0.0, 1.0))

	for fl: OmniLight3D in _festoon_lights:
		if is_instance_valid(fl):
			fl.light_energy = 1.55 * factor

	for kl: OmniLight3D in _kiosk_lights:
		if is_instance_valid(kl):
			kl.light_energy = 2.05 * factor


func _update_braai_ember_flicker() -> void:
	var base_scale: float = clampf(0.45 + _current_night_factor * 0.72, 0.45, 1.65)
	for i: int in range(_ember_materials.size()):
		var mat: StandardMaterial3D = _ember_materials[i]
		if mat != null:
			var wave: float = 0.88 + 0.12 * sin(_flicker_clock * 3.1 + float(i) * 1.9) + 0.06 * sin(_flicker_clock * 7.4 + float(i) * 0.7)
			mat.emission_energy_multiplier = 2.4 * base_scale * wave

	for j: int in range(_ember_lights.size()):
		var el: OmniLight3D = _ember_lights[j]
		if is_instance_valid(el):
			var l_wave: float = 0.86 + 0.14 * sin(_flicker_clock * 3.1 + float(j) * 1.9) + 0.08 * sin(_flicker_clock * 6.8 + float(j) * 1.1)
			el.light_energy = 1.20 * base_scale * l_wave


# =============================================================================
# SHARED PBR MATERIALS & GEOMETRY HELPERS
# =============================================================================

func _ensure_shared_materials() -> void:
	if not _materials.is_empty():
		return

	_materials["bronze_steel"] = _make_pbr_mat(Color(0.14, 0.12, 0.11), 0.36, 0.72)
	_materials["cast_iron"] = _make_pbr_mat(Color(0.13, 0.14, 0.15), 0.44, 0.68)
	_materials["warm_brass"] = _make_pbr_mat(Color(0.76, 0.58, 0.24), 0.28, 0.82)
	_materials["stainless_steel"] = _make_pbr_mat(Color(0.76, 0.78, 0.80), 0.24, 0.86)
	_materials["festoon_cable"] = _make_pbr_mat(Color(0.08, 0.08, 0.09), 0.72, 0.08)

	_materials["concrete_plinth"] = _make_pbr_mat(Color(0.56, 0.54, 0.50), 0.84, 0.02)
	_materials["concrete_planter"] = _make_pbr_mat(Color(0.64, 0.61, 0.56), 0.88, 0.02)
	_materials["rich_soil"] = _make_pbr_mat(Color(0.19, 0.13, 0.09), 0.96, 0.0)

	# Authentic Harare painted timber & mukwa hardwood tones
	_materials["timber_mukwa"] = _make_pbr_mat(Color(0.36, 0.21, 0.12), 0.68, 0.04)
	_materials["timber_terracotta"] = _make_pbr_mat(Color(0.58, 0.22, 0.14), 0.74, 0.04)
	_materials["timber_zim_green"] = _make_pbr_mat(Color(0.10, 0.34, 0.20), 0.72, 0.05)
	_materials["timber_ochre"] = _make_pbr_mat(Color(0.68, 0.46, 0.16), 0.74, 0.04)
	_materials["timber_indigo"] = _make_pbr_mat(Color(0.14, 0.19, 0.32), 0.70, 0.06)

	# Corrugated IBR sheet-metal canopy materials
	_materials["corrugated_zinc"] = _make_pbr_mat(Color(0.52, 0.54, 0.56), 0.42, 0.66)
	_materials["corrugated_patina"] = _make_pbr_mat(Color(0.46, 0.34, 0.26), 0.58, 0.44)

	# Kiosk chalkboard & craft / food props
	_materials["chalkboard"] = _make_pbr_mat(Color(0.10, 0.12, 0.11), 0.88, 0.02)
	_materials["enamel_red"] = _make_pbr_mat(Color(0.72, 0.16, 0.14), 0.28, 0.18)
	_materials["shona_soapstone"] = _make_pbr_mat(Color(0.16, 0.19, 0.17), 0.34, 0.10)
	_materials["woven_reed"] = _make_pbr_mat(Color(0.72, 0.58, 0.36), 0.86, 0.0)

	# Highveld greenery & blossoms
	_materials["foliage_deep"] = _make_pbr_mat(Color(0.15, 0.34, 0.15), 0.78, 0.0)
	_materials["foliage_aloe"] = _make_pbr_mat(Color(0.24, 0.44, 0.26), 0.64, 0.02)
	_materials["bloom_bougainvillea"] = _make_pbr_mat(Color(0.78, 0.14, 0.40), 0.70, 0.0)
	_materials["bloom_jacaranda"] = _make_pbr_mat(Color(0.52, 0.34, 0.82), 0.72, 0.0)

	# Emissive warm golden festoon bulbs & kiosk interior lanterns
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.90, 0.62)
	bulb_mat.roughness = 0.18
	bulb_mat.metallic = 0.0
	bulb_mat.emission_enabled = true
	bulb_mat.emission = GOLDEN_BULB_COLOR
	bulb_mat.emission_energy_multiplier = 3.2
	_materials["festoon_bulb"] = bulb_mat

	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.albedo_color = Color(1.0, 0.92, 0.72)
	lantern_mat.roughness = 0.22
	lantern_mat.metallic = 0.0
	lantern_mat.emission_enabled = true
	lantern_mat.emission = INTERIOR_WARM_COLOR
	lantern_mat.emission_energy_multiplier = 2.6
	_materials["kiosk_lantern"] = lantern_mat


static func _make_pbr_mat(albedo: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = rough
	mat.metallic = metal
	return mat


static func _make_box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	return mi


static func _make_cylinder(top_r: float, bottom_r: float, height: float, radial_segs: int, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	cm.radial_segments = radial_segs
	mi.mesh = cm
	mi.material_override = mat
	return mi


static func _make_sphere(radius: float, radial_segs: int, rings: int, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = radial_segs
	sm.rings = rings
	mi.mesh = sm
	mi.material_override = mat
	return mi


static func _make_segment_cylinder(a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var delta: Vector3 = b - a
	var length: float = delta.length()
	var mi := _make_cylinder(radius, radius, maxf(length, 0.01), 6, mat)
	mi.position = (a + b) * 0.5
	if length > 0.001:
		var up_dir: Vector3 = delta / length
		var ref_axis: Vector3 = Vector3.FORWARD if absf(up_dir.dot(Vector3.UP)) > 0.95 else Vector3.UP
		var x_axis: Vector3 = ref_axis.cross(up_dir).normalized()
		var z_axis: Vector3 = x_axis.cross(up_dir).normalized()
		mi.basis = Basis(x_axis, up_dir, z_axis)
	return mi


func _add_box_collider(parent_node: Node3D, local_center: Vector3, box_size: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = collision_layer_bits
	sb.collision_mask = collision_mask_bits
	sb.position = local_center
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	cs.shape = shape
	sb.add_child(cs)
	parent_node.add_child(sb)
	_counts["colliders"] = int(_counts["colliders"]) + 1


func _sample_ground_y(x: float, z: float) -> float:
	if _ground_height_fn.is_valid():
		var sampled: Variant = _ground_height_fn.call(x, z)
		if sampled is float or sampled is int:
			return float(sampled)
	return 0.0


func _clear_children() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

class_name V5V10WorldProps
extends Node3D
## =============================================================================
## No Way Home (V5) — V10 Harare World Dressing & Curated Prop Placer (Agent 9)
## -----------------------------------------------------------------------------
## Integrates all V10 3D environment props cleanly into Harare CBD & Joina City
## across 4 collision-free, road-verified zones (ZERO overlaps with OSM roads,
## OSM buildings, or the 34 hero CBD landmarks):
##
##   1. Harare CBD Construction / Roadworks Zone
##      Center: (-497.0, 0.0, -122.0) — open CBD side-lot fronting Julius Nyerere
##      Way just south of Samora Machel Ave (3.4m+ clear of carriageway kerb).
##      20 GLBs: office trailer, mini excavator, generator trailer, roll-off
##      container, 2x steel beams, 3x cement pallets, porta-potty, 10x traffic
##      barrels + clean AABB StaticBody3D colliders on all large props.
##
##   2. Joina City Artisan Coffee Bar ("Harare Roast — Joina Plaza Cafe")
##      Center: (-505.5, 0.0, 255.0) — Joina City North Entrance Plaza Terrace
##      (6.0m north of Joina City North facade, 16.5m clear of Jason Moyo Ave).
##      3x pour_over_coffee_station.glb on a procedural PBR dark-walnut cafe
##      counter (Y = 0.92m) with brass trim, steel pergola, warm 2700K pendant
##      lights, and 3 cafe barstools.
##
##   3. TM Pick n Pay / Joina City Service Loading Bay
##      Center: (-482.2, 0.0, 290.0) — tucked along Joina City's East service
##      apron (3.0m outside East podium wall, 25.4m clear of Mayor Urimbo
##      Terrace, clear of East doorway and Basement B1 ramp).
##      3x pallet_rack_starter.glb warehouse bays + StaticBody3D colliders.
##
##   4. Harare Commuter Bicycles
##      10x roadster_bicycle.glb parked naturally with kickstand lean & U-loop
##      bike racks along Joina City Mall North Plaza, Speke / Agostinho Neto
##      Ave, First Street Pedestrian Mall, and Samora Machel Ave.
## =============================================================================

const PROP_DIR_CANDIDATES: PackedStringArray = [
	"res://assets/blender/props",
	"res://assets/blender/props/construction",
	"res://assets/props/v10",
	"res://assets/blender/v10",
	"res://assets/props",
	"res://assets/blender/central_harare",
	"res://assets/blender/joina_city",
	"res://assets/blender/streetscape",
	"res://assets/v10",
]

## Canonical V10 GLB names + fallback filenames if upstream names are present.
const PROP_GLB_ALIASES: Dictionary = {
	"site_office_trailer": ["site_office_trailer.glb", "site_office_trailer_lod0.glb"],
	"site_mini_excavator": ["site_mini_excavator.glb", "site_mini_excavator_lod0.glb"],
	"site_generator_trailer": ["site_generator_trailer.glb", "site_generator_trailer_lod0.glb"],
	"site_rolloff_container": ["site_rolloff_container.glb", "site_rolloff_container_lod0.glb"],
	"site_steel_beams": ["site_steel_beams.glb", "site_steel_beams_lod0.glb"],
	"site_cement_pallet": ["site_cement_pallet.glb", "site_cement_pallet_lod0.glb"],
	"site_porta_potty": ["site_porta_potty.glb", "site_porta_potty_lod0.glb"],
	"site_traffic_barrel": ["site_traffic_barrel.glb", "site_traffic_barrel_lod0.glb"],
	"pour_over_coffee_station": ["pour_over_coffee_station.glb", "PourOverStarter.glb"],
	"pallet_rack_starter": ["pallet_rack_starter.glb", "PalletRackStarter.glb"],
	"roadster_bicycle": ["roadster_bicycle.glb", "bicycle.glb"],
}

## Zone anchor coordinates (Godot world space, Y = 0.0 sidewalk plane).
const ZONE_1_CONSTRUCTION_CENTER: Vector3 = Vector3(-497.0, 0.0, -122.0)
const ZONE_2_COFFEE_BAR_CENTER: Vector3 = Vector3(-505.5, 0.0, 255.0)
const ZONE_3_LOADING_BAY_CENTER: Vector3 = Vector3(-482.2, 0.0, 290.0)
const CAFE_COUNTER_TOP_Y: float = 0.92

## Zone 1 — Harare CBD Construction / Roadworks Zone (20 GLB instances)
const ZONE_1_PROPS: Array[Dictionary] = [
	# Large equipment & structures (with StaticBody3D box colliders)
	{
		"name": "SiteOfficeTrailer_01",
		"key": "site_office_trailer",
		"pos": Vector3(-492.5, 0.0, -124.8),
		"yaw_deg": 0.0,
		"collider": true,
	},
	{
		"name": "SiteMiniExcavator_01",
		"key": "site_mini_excavator",
		"pos": Vector3(-499.8, 0.0, -121.5),
		"yaw_deg": -28.0,
		"collider": true,
	},
	{
		"name": "SiteGeneratorTrailer_01",
		"key": "site_generator_trailer",
		"pos": Vector3(-491.5, 0.0, -120.2),
		"yaw_deg": 90.0,
		"collider": true,
	},
	{
		"name": "SiteRolloffContainer_01",
		"key": "site_rolloff_container",
		"pos": Vector3(-499.5, 0.0, -126.2),
		"yaw_deg": 0.0,
		"collider": true,
	},
	{
		"name": "SiteSteelBeams_01",
		"key": "site_steel_beams",
		"pos": Vector3(-493.0, 0.0, -117.6),
		"yaw_deg": 2.0,
		"collider": true,
	},
	{
		"name": "SiteSteelBeams_02",
		"key": "site_steel_beams",
		"pos": Vector3(-499.6, 0.0, -117.4),
		"yaw_deg": -3.0,
		"collider": true,
	},
	{
		"name": "SiteCementPallet_01",
		"key": "site_cement_pallet",
		"pos": Vector3(-495.6, 0.0, -121.6),
		"yaw_deg": 5.0,
		"collider": true,
	},
	{
		"name": "SiteCementPallet_02",
		"key": "site_cement_pallet",
		"pos": Vector3(-495.6, 0.0, -123.1),
		"yaw_deg": -4.0,
		"collider": true,
	},
	{
		"name": "SiteCementPallet_03",
		"key": "site_cement_pallet",
		"pos": Vector3(-494.1, 0.0, -122.3),
		"yaw_deg": 88.0,
		"collider": true,
	},
	{
		"name": "SitePortaPotty_01",
		"key": "site_porta_potty",
		"pos": Vector3(-489.8, 0.0, -126.6),
		"yaw_deg": -90.0,
		"collider": true,
	},
	# Safety perimeter of 10x traffic barrels along Julius Nyerere Way frontage + N/S edges
	{"name": "SiteTrafficBarrel_W1", "key": "site_traffic_barrel", "pos": Vector3(-504.2, 0.0, -127.6), "yaw_deg": 0.0, "collider": false},
	{"name": "SiteTrafficBarrel_W2", "key": "site_traffic_barrel", "pos": Vector3(-504.2, 0.0, -124.8), "yaw_deg": 18.0, "collider": false},
	{"name": "SiteTrafficBarrel_W3", "key": "site_traffic_barrel", "pos": Vector3(-504.2, 0.0, -122.0), "yaw_deg": -12.0, "collider": false},
	{"name": "SiteTrafficBarrel_W4", "key": "site_traffic_barrel", "pos": Vector3(-504.2, 0.0, -119.2), "yaw_deg": 24.0, "collider": false},
	{"name": "SiteTrafficBarrel_W5", "key": "site_traffic_barrel", "pos": Vector3(-504.2, 0.0, -116.4), "yaw_deg": -8.0, "collider": false},
	{"name": "SiteTrafficBarrel_N1", "key": "site_traffic_barrel", "pos": Vector3(-501.0, 0.0, -128.0), "yaw_deg": 6.0, "collider": false},
	{"name": "SiteTrafficBarrel_N2", "key": "site_traffic_barrel", "pos": Vector3(-496.5, 0.0, -128.0), "yaw_deg": -15.0, "collider": false},
	{"name": "SiteTrafficBarrel_N3", "key": "site_traffic_barrel", "pos": Vector3(-491.5, 0.0, -128.0), "yaw_deg": 11.0, "collider": false},
	{"name": "SiteTrafficBarrel_S1", "key": "site_traffic_barrel", "pos": Vector3(-501.0, 0.0, -115.6), "yaw_deg": -5.0, "collider": false},
	{"name": "SiteTrafficBarrel_S2", "key": "site_traffic_barrel", "pos": Vector3(-495.0, 0.0, -115.6), "yaw_deg": 14.0, "collider": false},
]

## Zone 2 — Joina City Artisan Coffee Bar ("Harare Roast — Joina Plaza Cafe") (3 GLB instances)
const ZONE_2_COFFEE_STATIONS: Array[Dictionary] = [
	{
		"name": "HarareRoast_PourOver_01",
		"key": "pour_over_coffee_station",
		"pos": Vector3(-507.6, CAFE_COUNTER_TOP_Y, 255.0),
		"yaw_deg": 180.0,
	},
	{
		"name": "HarareRoast_PourOver_02",
		"key": "pour_over_coffee_station",
		"pos": Vector3(-505.5, CAFE_COUNTER_TOP_Y, 255.0),
		"yaw_deg": 180.0,
	},
	{
		"name": "HarareRoast_PourOver_03",
		"key": "pour_over_coffee_station",
		"pos": Vector3(-503.4, CAFE_COUNTER_TOP_Y, 255.0),
		"yaw_deg": 180.0,
	},
]

## Zone 3 — TM Pick n Pay / Joina City Service Loading Bay (3 GLB instances)
const ZONE_3_LOADING_RACKS: Array[Dictionary] = [
	{
		"name": "JoinaLoadingBay_PalletRack_01",
		"key": "pallet_rack_starter",
		"pos": Vector3(-482.2, 0.0, 287.25),
		"yaw_deg": 90.0,
		"collider": true,
	},
	{
		"name": "JoinaLoadingBay_PalletRack_02",
		"key": "pallet_rack_starter",
		"pos": Vector3(-482.2, 0.0, 290.00),
		"yaw_deg": 90.0,
		"collider": true,
	},
	{
		"name": "JoinaLoadingBay_PalletRack_03",
		"key": "pallet_rack_starter",
		"pos": Vector3(-482.2, 0.0, 292.75),
		"yaw_deg": 90.0,
		"collider": true,
	},
]

## Zone 4 — Harare Commuter Bicycles (10 GLB instances across 4 Harare CBD corridors)
const ZONE_4_BICYCLES: Array[Dictionary] = [
	# Outside Joina City Mall (North Plaza West side, clear of main doorway)
	{"name": "CommuterBike_JoinaPlaza_01", "street": "Joina City Mall North Plaza", "pos": Vector3(-531.0, 0.0, 256.8), "yaw_deg": 14.0, "lean_deg": 5.5},
	{"name": "CommuterBike_JoinaPlaza_02", "street": "Joina City Mall North Plaza", "pos": Vector3(-532.6, 0.0, 256.5), "yaw_deg": -6.0, "lean_deg": -6.0},
	{"name": "CommuterBike_JoinaPlaza_03", "street": "Joina City Mall North Plaza", "pos": Vector3(-534.3, 0.0, 256.9), "yaw_deg": 22.0, "lean_deg": 4.8},
	# Speke Ave (Agostinho Neto Ave) — South side of Joina City Mall
	{"name": "CommuterBike_SpekeAve_01", "street": "Speke Ave (Agostinho Neto Ave)", "pos": Vector3(-504.5, 0.0, 321.2), "yaw_deg": 102.0, "lean_deg": 6.2},
	{"name": "CommuterBike_SpekeAve_02", "street": "Speke Ave (Agostinho Neto Ave)", "pos": Vector3(-502.2, 0.0, 321.5), "yaw_deg": 88.0, "lean_deg": -5.0},
	# First Street Pedestrian Mall — storefront railing edge
	{"name": "CommuterBike_FirstSt_01", "street": "First Street Mall", "pos": Vector3(-287.5, 0.0, 10.0), "yaw_deg": 166.0, "lean_deg": 5.2},
	{"name": "CommuterBike_FirstSt_02", "street": "First Street Mall", "pos": Vector3(-276.0, 0.0, 52.0), "yaw_deg": 174.0, "lean_deg": -6.4},
	{"name": "CommuterBike_FirstSt_03", "street": "First Street Mall", "pos": Vector3(-275.0, 0.0, 72.0), "yaw_deg": 158.0, "lean_deg": 4.6},
	# Samora Machel Ave — wide sidewalk edge in CBD corridor
	{"name": "CommuterBike_SamoraMachel_01", "street": "Samora Machel Ave", "pos": Vector3(-403.5, 0.0, -285.4), "yaw_deg": 104.6, "lean_deg": 5.8},
	{"name": "CommuterBike_SamoraMachel_02", "street": "Samora Machel Ave", "pos": Vector3(-317.7, 0.0, -307.4), "yaw_deg": 98.0, "lean_deg": -5.5},
]

## Procedural U-loop sidewalk bike rack anchors matching the Zone 4 clusters
const BIKE_RACK_ANCHORS: Array[Dictionary] = [
	{"name": "BikeRack_JoinaPlaza", "pos": Vector3(-532.6, 0.0, 257.6), "yaw_deg": 0.0, "loops": 3},
	{"name": "BikeRack_SpekeAve", "pos": Vector3(-503.4, 0.0, 320.4), "yaw_deg": 0.0, "loops": 2},
	{"name": "BikeRack_FirstSt_N", "pos": Vector3(-288.2, 0.0, 10.0), "yaw_deg": 90.0, "loops": 2},
	{"name": "BikeRack_FirstSt_S", "pos": Vector3(-276.8, 0.0, 52.0), "yaw_deg": 90.0, "loops": 2},
	{"name": "BikeRack_SamoraMachel", "pos": Vector3(-403.5, 0.0, -284.6), "yaw_deg": 14.0, "loops": 2},
]

@export var auto_build_on_ready: bool = true
@export var enable_cafe_lights: bool = true
@export var collision_layer_bits: int = 1
@export var collision_mask_bits: int = 1

var _ground_height_fn: Callable = Callable()
var _built: bool = false
var _template_cache: Dictionary = {}
var _resolved_paths: Dictionary = {}
var _missing_glbs: PackedStringArray = PackedStringArray()
var _counts: Dictionary = {
	"zone_1_construction": 0,
	"zone_2_coffee_bar": 0,
	"zone_3_loading_bay": 0,
	"zone_4_bicycles": 0,
	"colliders": 0,
	"cafe_lights": 0,
	"bike_racks": 0,
}


func _ready() -> void:
	if auto_build_on_ready and not _built:
		build_world_props(_ground_height_fn)


func setup(ground_height_fn: Callable = Callable()) -> Dictionary:
	return build_world_props(ground_height_fn)


func build(ground_height_fn: Callable = Callable()) -> Dictionary:
	return build_world_props(ground_height_fn)


func build_world_props(ground_height_fn: Callable = Callable()) -> Dictionary:
	_ground_height_fn = ground_height_fn
	_clear_children()
	_free_template_cache()
	_resolved_paths.clear()
	_missing_glbs.clear()
	for k: String in _counts.keys():
		_counts[k] = 0

	# 1. Harare CBD Construction / Roadworks Zone
	_build_zone_1_construction()

	# 2. Joina City Artisan Coffee Bar ("Harare Roast — Joina Plaza Cafe")
	_build_zone_2_coffee_bar()

	# 3. TM Pick n Pay / Joina City Service Loading Bay
	_build_zone_3_loading_bay()

	# 4. Harare Commuter Bicycles + sidewalk U-loop bike racks
	_build_zone_4_commuter_bicycles()

	_free_template_cache()
	_built = true
	return get_props_summary()


func get_props_summary() -> Dictionary:
	var total_glbs: int = (
		int(_counts["zone_1_construction"])
		+ int(_counts["zone_2_coffee_bar"])
		+ int(_counts["zone_3_loading_bay"])
		+ int(_counts["zone_4_bicycles"])
	)
	return {
		"total_glb_instances": total_glbs,
		"zone_1_construction": int(_counts["zone_1_construction"]),
		"zone_2_coffee_bar": int(_counts["zone_2_coffee_bar"]),
		"zone_3_loading_bay": int(_counts["zone_3_loading_bay"]),
		"zone_4_bicycles": int(_counts["zone_4_bicycles"]),
		"colliders": int(_counts["colliders"]),
		"cafe_lights": int(_counts["cafe_lights"]),
		"bike_racks": int(_counts["bike_racks"]),
		"resolved_paths": _resolved_paths.duplicate(),
		"missing_glbs": _missing_glbs,
		"zone_centers": {
			"zone_1_construction": ZONE_1_CONSTRUCTION_CENTER,
			"zone_2_coffee_bar": ZONE_2_COFFEE_BAR_CENTER,
			"zone_3_loading_bay": ZONE_3_LOADING_BAY_CENTER,
		},
	}


# =============================================================================
# ZONE 1: HARARE CBD CONSTRUCTION / ROADWORKS ZONE
# =============================================================================

func _build_zone_1_construction() -> void:
	var zone_root := Node3D.new()
	zone_root.name = "Zone1_HarareCBD_Construction"
	add_child(zone_root)

	for spec: Dictionary in ZONE_1_PROPS:
		var prop_name: String = str(spec["name"])
		var prop_key: String = str(spec["key"])
		var pos: Vector3 = spec["pos"] as Vector3
		var yaw_deg: float = float(spec.get("yaw_deg", 0.0))
		var add_col: bool = bool(spec.get("collider", false))
		var gy: float = _sample_ground_y(pos.x, pos.z)

		var inst: Node3D = _place_grounded_glb(
			zone_root,
			prop_key,
			prop_name,
			Vector3(pos.x, gy, pos.z),
			Vector3(0.0, yaw_deg, 0.0),
			Vector3.ONE,
			add_col
		)
		if inst != null:
			inst.add_to_group("v10_world_props")
			inst.add_to_group("v10_construction_props")
			_counts["zone_1_construction"] = int(_counts["zone_1_construction"]) + 1


# =============================================================================
# ZONE 2: JOINA CITY ARTISAN COFFEE BAR ("HARARE ROAST — JOINA PLAZA CAFE")
# =============================================================================

func _build_zone_2_coffee_bar() -> void:
	var zone_root := Node3D.new()
	zone_root.name = "Zone2_HarareRoast_JoinaPlazaCafe"
	add_child(zone_root)

	var base_y: float = _sample_ground_y(ZONE_2_COFFEE_BAR_CENTER.x, ZONE_2_COFFEE_BAR_CENTER.z)
	var center := Vector3(ZONE_2_COFFEE_BAR_CENTER.x, base_y, ZONE_2_COFFEE_BAR_CENTER.z)

	# Build procedural PBR dark-walnut cafe counter, canopy pergola, warm pendant lights & barstools
	_build_artisan_cafe_furniture(zone_root, center)

	# Seat 3x pour_over_coffee_station.glb flush on the walnut counter top (Y = base_y + 0.92m)
	for spec: Dictionary in ZONE_2_COFFEE_STATIONS:
		var prop_name: String = str(spec["name"])
		var prop_key: String = str(spec["key"])
		var pos: Vector3 = spec["pos"] as Vector3
		var yaw_deg: float = float(spec.get("yaw_deg", 180.0))
		var target_y: float = base_y + CAFE_COUNTER_TOP_Y

		var inst: Node3D = _place_grounded_glb(
			zone_root,
			prop_key,
			prop_name,
			Vector3(pos.x, target_y, pos.z),
			Vector3(0.0, yaw_deg, 0.0),
			Vector3.ONE,
			false
		)
		if inst != null:
			inst.add_to_group("v10_world_props")
			inst.add_to_group("v10_coffee_bar_props")
			_counts["zone_2_coffee_bar"] = int(_counts["zone_2_coffee_bar"]) + 1


func _build_artisan_cafe_furniture(parent_node: Node3D, center: Vector3) -> void:
	var furniture := Node3D.new()
	furniture.name = "HarareRoast_CounterAndPergola"
	furniture.position = center
	parent_node.add_child(furniture)

	var walnut_mat := StandardMaterial3D.new()
	walnut_mat.albedo_color = Color(0.24, 0.14, 0.08)
	walnut_mat.roughness = 0.38
	walnut_mat.metallic = 0.04

	var slate_top_mat := StandardMaterial3D.new()
	slate_top_mat.albedo_color = Color(0.16, 0.14, 0.13)
	slate_top_mat.roughness = 0.28
	slate_top_mat.metallic = 0.12

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.76, 0.58, 0.28)
	brass_mat.roughness = 0.26
	brass_mat.metallic = 0.88

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.12, 0.13, 0.14)
	steel_mat.roughness = 0.42
	steel_mat.metallic = 0.78

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.92, 0.76)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.84, 0.56)
	bulb_mat.emission_energy_multiplier = 2.8

	# Main dark-walnut cafe bar body (7.0m wide x 0.86m tall x 1.08m deep)
	_add_box_mesh(furniture, "WalnutCounterBody", Vector3(0.0, 0.43, 0.0), Vector3(7.0, 0.86, 1.08), walnut_mat)
	# Brushed brass kickplate along bottom
	_add_box_mesh(furniture, "BrassKickplate", Vector3(0.0, 0.06, 0.0), Vector3(7.04, 0.12, 1.11), brass_mat)
	# Dark walnut / slate counter top slab flush at Y = 0.92m
	_add_box_mesh(furniture, "CounterTopSlab", Vector3(0.0, CAFE_COUNTER_TOP_Y - 0.03, 0.0), Vector3(7.24, 0.06, 1.24), slate_top_mat)
	# Brass front counter trim strip
	_add_box_mesh(furniture, "BrassCounterTrim", Vector3(0.0, CAFE_COUNTER_TOP_Y - 0.07, -0.56), Vector3(7.12, 0.03, 0.04), brass_mat)

	# StaticBody3D collider for the cafe counter so the player walks cleanly around it
	_add_box_collider(furniture, "CafeCounter_Collider", Vector3(0.0, CAFE_COUNTER_TOP_Y * 0.5, 0.0), Vector3(7.24, CAFE_COUNTER_TOP_Y, 1.24))

	# Sleek matte-black steel pergola posts + overhead pendant beam (2.95m tall)
	var beam_y: float = 2.95
	for sx: float in [-3.45, 3.45]:
		_add_box_mesh(furniture, "PergolaPost_" + str(int(sx)), Vector3(sx, beam_y * 0.5, 0.45), Vector3(0.10, beam_y, 0.10), steel_mat)
	_add_box_mesh(furniture, "PergolaTopBeam", Vector3(0.0, beam_y, 0.15), Vector3(7.10, 0.10, 0.72), steel_mat)
	_add_box_mesh(furniture, "PergolaWalnutSignFascia", Vector3(0.0, beam_y + 0.02, -0.24), Vector3(4.60, 0.28, 0.06), walnut_mat)
	_add_box_mesh(furniture, "PergolaBrassTrim", Vector3(0.0, beam_y - 0.12, -0.25), Vector3(4.64, 0.025, 0.07), brass_mat)

	# 3 warm brass pendant lights suspended over the 3 pour-over stations
	for idx: int in range(3):
		var px: float = -2.1 + float(idx) * 2.1
		_add_cylinder_mesh(furniture, "PendantCord_" + str(idx), Vector3(px, 2.55, 0.0), 0.012, 0.76, steel_mat)
		_add_cylinder_mesh(furniture, "PendantShade_" + str(idx), Vector3(px, 2.12, 0.0), 0.14, 0.16, brass_mat)
		_add_cylinder_mesh(furniture, "PendantBulb_" + str(idx), Vector3(px, 2.02, 0.0), 0.055, 0.08, bulb_mat)
		if enable_cafe_lights:
			var omni := OmniLight3D.new()
			omni.name = "HarareRoast_PendantLight_" + str(idx)
			omni.position = Vector3(px, 1.92, 0.0)
			omni.light_color = Color(1.0, 0.84, 0.58)
			omni.light_energy = 2.2
			omni.omni_range = 6.5
			omni.omni_attenuation = 1.2
			omni.shadow_enabled = false
			furniture.add_child(omni)
			_counts["cafe_lights"] = int(_counts["cafe_lights"]) + 1

	# 3 matching dark-walnut & black-steel barstools along the North customer side (Z = -0.95)
	for s_idx: int in range(3):
		var bx: float = -2.1 + float(s_idx) * 2.1
		_add_cylinder_mesh(furniture, "BarstoolBase_" + str(s_idx), Vector3(bx, 0.02, -0.95), 0.20, 0.04, steel_mat)
		_add_cylinder_mesh(furniture, "BarstoolStem_" + str(s_idx), Vector3(bx, 0.34, -0.95), 0.032, 0.62, steel_mat)
		_add_cylinder_mesh(furniture, "BarstoolSeat_" + str(s_idx), Vector3(bx, 0.66, -0.95), 0.19, 0.055, walnut_mat)


# =============================================================================
# ZONE 3: TM PICK N PAY / JOINA CITY SERVICE LOADING BAY
# =============================================================================

func _build_zone_3_loading_bay() -> void:
	var zone_root := Node3D.new()
	zone_root.name = "Zone3_JoinaCity_ServiceLoadingBay"
	add_child(zone_root)

	for spec: Dictionary in ZONE_3_LOADING_RACKS:
		var prop_name: String = str(spec["name"])
		var prop_key: String = str(spec["key"])
		var pos: Vector3 = spec["pos"] as Vector3
		var yaw_deg: float = float(spec.get("yaw_deg", 90.0))
		var add_col: bool = bool(spec.get("collider", true))
		var gy: float = _sample_ground_y(pos.x, pos.z)

		var inst: Node3D = _place_grounded_glb(
			zone_root,
			prop_key,
			prop_name,
			Vector3(pos.x, gy, pos.z),
			Vector3(0.0, yaw_deg, 0.0),
			Vector3.ONE,
			add_col
		)
		if inst != null:
			inst.add_to_group("v10_world_props")
			inst.add_to_group("v10_loading_bay_props")
			_counts["zone_3_loading_bay"] = int(_counts["zone_3_loading_bay"]) + 1


# =============================================================================
# ZONE 4: HARARE COMMUTER BICYCLES + SIDEWALK BIKE RACKS
# =============================================================================

func _build_zone_4_commuter_bicycles() -> void:
	var zone_root := Node3D.new()
	zone_root.name = "Zone4_HarareCommuterBicycles"
	add_child(zone_root)

	# Build subtle brushed-steel sidewalk U-loop bike racks at each parking cluster
	var rack_mat := StandardMaterial3D.new()
	rack_mat.albedo_color = Color(0.32, 0.34, 0.36)
	rack_mat.roughness = 0.34
	rack_mat.metallic = 0.84

	for rack_spec: Dictionary in BIKE_RACK_ANCHORS:
		var rpos: Vector3 = rack_spec["pos"] as Vector3
		var gy: float = _sample_ground_y(rpos.x, rpos.z)
		_build_sidewalk_bike_rack(
			zone_root,
			str(rack_spec["name"]),
			Vector3(rpos.x, gy, rpos.z),
			float(rack_spec.get("yaw_deg", 0.0)),
			int(rack_spec.get("loops", 2)),
			rack_mat
		)
		_counts["bike_racks"] = int(_counts["bike_racks"]) + 1

	# Place 10x roadster_bicycle.glb with realistic yaw & kickstand lean, wheels flush on sidewalk
	for spec: Dictionary in ZONE_4_BICYCLES:
		var prop_name: String = str(spec["name"])
		var pos: Vector3 = spec["pos"] as Vector3
		var yaw_deg: float = float(spec.get("yaw_deg", 0.0))
		var lean_deg: float = float(spec.get("lean_deg", 5.0))
		var gy: float = _sample_ground_y(pos.x, pos.z)

		var inst: Node3D = _place_grounded_glb(
			zone_root,
			"roadster_bicycle",
			prop_name,
			Vector3(pos.x, gy, pos.z),
			Vector3(0.0, yaw_deg, lean_deg),
			Vector3.ONE,
			false
		)
		if inst != null:
			inst.add_to_group("v10_world_props")
			inst.add_to_group("v10_commuter_bicycles")
			_counts["zone_4_bicycles"] = int(_counts["zone_4_bicycles"]) + 1


func _build_sidewalk_bike_rack(
	parent_node: Node3D,
	rack_name: String,
	world_pos: Vector3,
	yaw_deg: float,
	loop_count: int,
	mat: Material
) -> void:
	var rack := Node3D.new()
	rack.name = rack_name
	rack.position = world_pos
	rack.rotation_degrees.y = yaw_deg
	parent_node.add_child(rack)

	var spacing: float = 1.15
	var start_x: float = -0.5 * spacing * float(loop_count - 1)
	for i: int in range(loop_count):
		var lx: float = start_x + float(i) * spacing
		_add_cylinder_mesh(rack, "PostA_" + str(i), Vector3(lx, 0.38, -0.26), 0.022, 0.76, mat)
		_add_cylinder_mesh(rack, "PostB_" + str(i), Vector3(lx, 0.38, 0.26), 0.022, 0.76, mat)
		_add_box_mesh(rack, "TopBar_" + str(i), Vector3(lx, 0.75, 0.0), Vector3(0.044, 0.044, 0.56), mat)


# =============================================================================
# SAFE RUNTIME GLB LOADER + AUTO-AABB GROUNDING & COLLISION
# =============================================================================

func _place_grounded_glb(
	parent_node: Node3D,
	prop_key: String,
	inst_name: String,
	target_pos: Vector3,
	rot_deg: Vector3,
	inst_scale: Vector3,
	add_static_collider: bool
) -> Node3D:
	var template: Node3D = _get_or_load_template(prop_key)
	if template == null:
		return null

	var inst: Node3D = template.duplicate() as Node3D
	if inst == null:
		return null

	inst.name = inst_name
	inst.rotation_degrees = rot_deg
	inst.scale = inst_scale

	# Compute exact rotated/scaled AABB in parent space so min.y sits flush on target_pos.y
	var local_aabb: AABB = _compute_hierarchy_aabb(inst)
	var min_y_offset: float = 0.0
	if local_aabb.size.length_squared() > 0.0001:
		var rot_scale_xform := Transform3D(
			Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))).scaled(inst_scale),
			Vector3.ZERO
		)
		var oriented_aabb: AABB = _transform_aabb(local_aabb, rot_scale_xform)
		min_y_offset = -oriented_aabb.position.y

	inst.position = Vector3(target_pos.x, target_pos.y + min_y_offset, target_pos.z)
	parent_node.add_child(inst)

	if add_static_collider and local_aabb.size.length_squared() > 0.01:
		var col_size := Vector3(
			maxf(local_aabb.size.x * 0.94, 0.4),
			maxf(local_aabb.size.y, 0.5),
			maxf(local_aabb.size.z * 0.94, 0.4)
		)
		_add_box_collider(inst, inst_name + "_Collider", local_aabb.get_center(), col_size)

	return inst


func _get_or_load_template(prop_key: String) -> Node3D:
	if _template_cache.has(prop_key):
		return _template_cache[prop_key] as Node3D

	var resolved_path: String = _find_prop_glb_path(prop_key)
	if resolved_path.is_empty():
		var missing_tag: String = prop_key + ".glb"
		if not _missing_glbs.has(missing_tag):
			_missing_glbs.append(missing_tag)
			push_warning("[V5V10WorldProps] GLB asset not found for '%s'" % prop_key)
		_template_cache[prop_key] = null
		return null

	var loaded: Node3D = _load_glb_safe(resolved_path)
	if loaded == null:
		var fail_tag: String = prop_key + ":load_failed"
		if not _missing_glbs.has(fail_tag):
			_missing_glbs.append(fail_tag)
			push_warning("[V5V10WorldProps] Failed to load GLB: %s" % resolved_path)
		_template_cache[prop_key] = null
		return null

	_strip_colliders_recursive(loaded)
	_resolved_paths[prop_key] = resolved_path
	_template_cache[prop_key] = loaded
	return loaded


func _find_prop_glb_path(prop_key: String) -> String:
	var filenames: Array = PROP_GLB_ALIASES.get(prop_key, [prop_key + ".glb"]) as Array
	for dir_path: String in PROP_DIR_CANDIDATES:
		for fname_var: Variant in filenames:
			var candidate: String = dir_path.path_join(str(fname_var))
			var abs_candidate: String = ProjectSettings.globalize_path(candidate)
			if FileAccess.file_exists(abs_candidate) or ResourceLoader.exists(candidate):
				return candidate
	return ""


## Safe runtime GLB loader: GLTFDocument + GLTFState first (works without .import cache),
## falling back cleanly to ResourceLoader.load() for pre-imported PackedScenes.
func _load_glb_safe(res_path: String) -> Node3D:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err: Error = doc.append_from_file(abs_path, state)
		if err == OK:
			var scene_node: Node = doc.generate_scene(state)
			if scene_node is Node3D:
				return scene_node as Node3D
			if scene_node != null:
				scene_node.queue_free()

	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D
			if inst != null:
				inst.queue_free()

	return null


func _compute_hierarchy_aabb(root_node: Node3D) -> AABB:
	var combined := AABB()
	var has_bounds: bool = false
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var rel_xform: Transform3D = _compute_relative_transform(mi, root_node)
				var local_aabb: AABB = _transform_aabb(mi.get_aabb(), rel_xform)
				if not has_bounds:
					combined = local_aabb
					has_bounds = true
				else:
					combined = combined.merge(local_aabb)
		for ch: Node in cur.get_children():
			stack.append(ch)
	return combined if has_bounds else AABB()


func _compute_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var chain: Array[Transform3D] = []
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			chain.append((cur as Node3D).transform)
		cur = cur.get_parent()
	var rel := Transform3D.IDENTITY
	for i: int in range(chain.size() - 1, -1, -1):
		rel = rel * chain[i]
	return rel


func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var p0: Vector3 = xform * aabb.get_endpoint(0)
	var out := AABB(p0, Vector3.ZERO)
	for i: int in range(1, 8):
		out = out.expand(xform * aabb.get_endpoint(i))
	return out


func _add_box_collider(parent_node: Node3D, col_name: String, center_pos: Vector3, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = col_name
	body.collision_layer = collision_layer_bits
	body.collision_mask = collision_mask_bits
	body.position = center_pos

	var col := CollisionShape3D.new()
	col.name = "Shape"
	var box := BoxShape3D.new()
	box.size = box_size
	col.shape = box
	body.add_child(col)

	parent_node.add_child(body)
	_counts["colliders"] = int(_counts["colliders"]) + 1
	return body


func _add_box_mesh(parent_node: Node3D, mesh_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent_node.add_child(mi)
	return mi


func _add_cylinder_mesh(
	parent_node: Node3D,
	mesh_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent_node.add_child(mi)
	return mi


func _sample_ground_y(x: float, z: float) -> float:
	if _ground_height_fn.is_valid():
		return float(_ground_height_fn.call(x, z))
	return 0.0


static func _strip_colliders_recursive(node: Node) -> void:
	if node == null:
		return
	var children: Array[Node] = node.get_children()
	for child: Node in children:
		if child is CollisionObject3D or child is CollisionShape3D:
			node.remove_child(child)
			child.queue_free()
		else:
			_strip_colliders_recursive(child)


func _free_template_cache() -> void:
	for val: Variant in _template_cache.values():
		if val is Node and is_instance_valid(val):
			(val as Node).free()
	_template_cache.clear()


func _clear_children() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

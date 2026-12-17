class_name V5HarareSignage
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare Authentic CBD Signage & Architectural Wayfinding
## -----------------------------------------------------------------------------
## Programmatic 3D PBR signposts, zone boards, and CBD wayfinding monoliths
## grounded cleanly at Y = 0.0 (or sampled terrain/sidewalk height) across
## road-verified, building-free Harare CBD sidewalk locations:
##
##   1. Harare City Council Green-and-White Street-Name Blade Poles (8 poles,
##      16 aluminum street-name blades) aligned to exact OSM street azimuths:
##      SAMORA MACHEL AVE, JASON MOYO AVE, JULIUS NYERERE WAY, SPEKE AVE,
##      FIRST STREET MALL (plus crossing avenues NELSON MANDELA AVE,
##      KWAME NKRUMAH AVE, and gazetted AGOSTINHO NETO AVE).
##   2. Warm Dark-Walnut & Gold A-Frame Signboard at Joina City Coffee Terrace:
##      "HARARE ROAST • ARTISAN POUR-OVER COFFEE"
##   3. High-Visibility Yellow/Black Safety Site Board at Construction Zone:
##      "HARARE CBD UPGRADE — CAUTION: MEN AT WORK"
##   4. Institutional Architectural Service Bay Sign at TM Pick n Pay / Joina
##      City Loading Bay:
##      "JOINA CITY SERVICE & LOADING BAY"
##   5. Harare CBD Architectural Pedestrian Wayfinding Totems (2 monoliths):
##      Joina City North Plaza & First Street Pedestrian Mall.
## =============================================================================

## Classic green-and-white Harare City Council intersection street-name poles.
## Coordinates verified against data/osm/cbd_core.json (1.9m–2.3m sidewalk kerb
## clearance, zero carriageway or building overlap).
const STREET_SIGN_POLES: Array[Dictionary] = [
	{
		"name": "StreetPole_SamoraMachel_JuliusNyerere",
		"pos": Vector3(-498.0, 0.0, -244.0),
		"upper_text": "SAMORA MACHEL AVE",
		"upper_yaw_deg": 13.8,
		"lower_text": "JULIUS NYERERE WAY",
		"lower_yaw_deg": 71.2,
	},
	{
		"name": "StreetPole_SamoraMachel_FirstStreet",
		"pos": Vector3(-350.3, 0.0, -280.5),
		"upper_text": "SAMORA MACHEL AVE",
		"upper_yaw_deg": 13.8,
		"lower_text": "FIRST STREET MALL",
		"lower_yaw_deg": -75.9,
	},
	{
		"name": "StreetPole_JasonMoyo_JuliusNyerere",
		"pos": Vector3(-572.1, 0.0, 257.5),
		"upper_text": "JASON MOYO AVE",
		"upper_yaw_deg": 10.7,
		"lower_text": "JULIUS NYERERE WAY",
		"lower_yaw_deg": -76.0,
	},
	{
		"name": "StreetPole_JasonMoyo_FirstStreetMall",
		"pos": Vector3(-247.7, 0.0, 173.8),
		"upper_text": "JASON MOYO AVE",
		"upper_yaw_deg": 10.7,
		"lower_text": "FIRST STREET MALL",
		"lower_yaw_deg": -75.9,
	},
	{
		"name": "StreetPole_SpekeAve_JuliusNyerere",
		"pos": Vector3(-580.0, 0.0, 366.2),
		"upper_text": "SPEKE AVE",
		"upper_yaw_deg": 9.7,
		"lower_text": "JULIUS NYERERE WAY",
		"lower_yaw_deg": -76.0,
	},
	{
		"name": "StreetPole_SpekeAve_JoinaSouth",
		"pos": Vector3(-503.0, 0.0, 330.0),
		"upper_text": "SPEKE AVE",
		"upper_yaw_deg": 9.7,
		"lower_text": "AGOSTINHO NETO AVE",
		"lower_yaw_deg": 9.7,
	},
	{
		"name": "StreetPole_FirstStreetMall_NelsonMandela",
		"pos": Vector3(-295.7, 0.0, -25.3),
		"upper_text": "FIRST STREET MALL",
		"upper_yaw_deg": -75.9,
		"lower_text": "NELSON MANDELA AVE",
		"lower_yaw_deg": 13.0,
	},
	{
		"name": "StreetPole_JuliusNyerere_KwameNkrumah",
		"pos": Vector3(-536.0, 0.0, -98.6),
		"upper_text": "JULIUS NYERERE WAY",
		"upper_yaw_deg": -75.0,
		"lower_text": "KWAME NKRUMAH AVE",
		"lower_yaw_deg": 14.1,
	},
]

## Zone-specific hero signboards anchored cleanly beside V5V10WorldProps zones.
const COFFEE_AFRAME_POS: Vector3 = Vector3(-509.8, 0.0, 253.2)
const COFFEE_AFRAME_YAW_DEG: float = -22.0
const COFFEE_AFRAME_TITLE: String = "HARARE ROAST • ARTISAN POUR-OVER COFFEE"
const COFFEE_AFRAME_SUBTITLE: String = "JOINA PLAZA TERRACE • SINGLE-ORIGIN ZIMBABWE"

const CONSTRUCTION_BOARD_POS: Vector3 = Vector3(-504.6, 0.0, -128.6)
const CONSTRUCTION_BOARD_YAW_DEG: float = -65.0
const CONSTRUCTION_BOARD_TITLE: String = "HARARE CBD UPGRADE — CAUTION: MEN AT WORK"
const CONSTRUCTION_BOARD_SUBTITLE: String = "CITY OF HARARE • HARD HAT & HI-VIS ZONE"

const LOADING_BAY_SIGN_POS: Vector3 = Vector3(-482.2, 0.0, 284.6)
const LOADING_BAY_SIGN_YAW_DEG: float = 0.0
const LOADING_BAY_SIGN_TITLE: String = "JOINA CITY SERVICE & LOADING BAY"
const LOADING_BAY_SIGN_SUBTITLE: String = "TM PICK N PAY DELIVERIES • AUTHORIZED VEHICLES ONLY"

## Architectural CBD pedestrian wayfinding monoliths.
const WAYFINDING_TOTEMS: Array[Dictionary] = [
	{
		"name": "WayfindingTotem_JoinaCityPlaza",
		"pos": Vector3(-516.5, 0.0, 253.5),
		"yaw_deg": 10.7,
		"header": "HARARE CBD • JOINA PLAZA",
		"lines": [
			"● JOINA CITY MALL & COFFEE TERRACE",
			"← JULIUS NYERERE WAY (55m)",
			"→ FIRST STREET MALL (260m)",
			"↓ SPEKE AVE / LOADING BAY",
		],
	},
	{
		"name": "WayfindingTotem_FirstStreetMall",
		"pos": Vector3(-281.5, 0.0, 32.0),
		"yaw_deg": 14.1,
		"header": "FIRST STREET PEDESTRIAN MALL",
		"lines": [
			"↑ SAMORA MACHEL AVE (310m)",
			"↓ JASON MOYO AVE & JOINA CITY",
			"← JULIUS NYERERE WAY (280m)",
			"● HARARE CBD HERITAGE PRECINCT",
		],
	},
]

@export var auto_build_on_ready: bool = true
@export var collision_layer_bits: int = 1
@export var collision_mask_bits: int = 1

var _ground_height_fn: Callable = Callable()
var _built: bool = false
var _placed_records: Array[Dictionary] = []
var _materials: Dictionary = {}
var _counts: Dictionary = {
	"street_poles": 0,
	"street_blades": 0,
	"coffee_aframes": 0,
	"construction_boards": 0,
	"loading_bay_signs": 0,
	"wayfinding_totems": 0,
	"colliders": 0,
}


func _ready() -> void:
	if auto_build_on_ready and not _built:
		build_signage(_ground_height_fn)


func setup(ground_height_fn: Callable = Callable()) -> Dictionary:
	return build_signage(ground_height_fn)


func build(ground_height_fn: Callable = Callable()) -> Dictionary:
	return build_signage(ground_height_fn)


func build_signage(ground_height_fn: Callable = Callable()) -> Dictionary:
	_ground_height_fn = ground_height_fn
	_clear_children()
	_placed_records.clear()
	for k: String in _counts.keys():
		_counts[k] = 0

	_ensure_shared_materials()

	# 1. Classic green-and-white Harare City Council street-name blade poles
	var poles_root := Node3D.new()
	poles_root.name = "HarareStreetNamePoles"
	add_child(poles_root)
	for spec: Dictionary in STREET_SIGN_POLES:
		_build_street_name_pole(poles_root, spec)

	# 2. Warm dark-walnut & gold A-frame signboard at Joina City Coffee Terrace
	var zone_boards_root := Node3D.new()
	zone_boards_root.name = "HarareZoneSignboards"
	add_child(zone_boards_root)
	_build_coffee_terrace_aframe(zone_boards_root)

	# 3. Yellow/black safety site board at the Construction Zone
	_build_construction_safety_board(zone_boards_root)

	# 4. Clean service bay sign at TM Pick n Pay / Joina Loading Bay
	_build_loading_bay_sign(zone_boards_root)

	# 5. Architectural Harare CBD pedestrian wayfinding totems
	var totems_root := Node3D.new()
	totems_root.name = "HarareWayfindingTotems"
	add_child(totems_root)
	for totem_spec: Dictionary in WAYFINDING_TOTEMS:
		_build_wayfinding_totem(totems_root, totem_spec)

	_built = true
	return get_signage_summary()


func get_signage_summary() -> Dictionary:
	var total_signs: int = (
		int(_counts["street_poles"])
		+ int(_counts["coffee_aframes"])
		+ int(_counts["construction_boards"])
		+ int(_counts["loading_bay_signs"])
		+ int(_counts["wayfinding_totems"])
	)
	return {
		"total_signs": total_signs,
		"street_poles": int(_counts["street_poles"]),
		"street_blades": int(_counts["street_blades"]),
		"coffee_aframes": int(_counts["coffee_aframes"]),
		"construction_boards": int(_counts["construction_boards"]),
		"loading_bay_signs": int(_counts["loading_bay_signs"]),
		"wayfinding_totems": int(_counts["wayfinding_totems"]),
		"colliders": int(_counts["colliders"]),
		"signs": _placed_records.duplicate(true),
	}


# =============================================================================
# 1. CLASSIC GREEN-AND-WHITE HARARE CITY COUNCIL STREET-NAME BLADE POLES
# =============================================================================

func _build_street_name_pole(parent_node: Node3D, spec: Dictionary) -> void:
	var sign_name: String = str(spec["name"])
	var base_pos: Vector3 = spec["pos"] as Vector3
	var gy: float = _sample_ground_y(base_pos.x, base_pos.z)
	var world_pos := Vector3(base_pos.x, gy, base_pos.z)

	var root := Node3D.new()
	root.name = sign_name
	root.position = world_pos
	root.add_to_group("v5_harare_signage")
	root.add_to_group("v5_street_signs")
	parent_node.add_child(root)

	var steel_mat: StandardMaterial3D = _materials["galvanized_steel"] as StandardMaterial3D
	var collar_mat: StandardMaterial3D = _materials["concrete_footing"] as StandardMaterial3D
	var dark_steel_mat: StandardMaterial3D = _materials["dark_steel"] as StandardMaterial3D

	# Grounded concrete collar footing flush at Y = 0.0
	_add_cylinder_mesh(root, "ConcreteFooting", Vector3(0.0, 0.04, 0.0), 0.14, 0.08, collar_mat)
	# Flanged steel base collar
	_add_cylinder_mesh(root, "BaseFlange", Vector3(0.0, 0.10, 0.0), 0.085, 0.04, dark_steel_mat)
	# Galvanized steel upright pole (Y = 0.08 to 3.43m)
	_add_cylinder_mesh(root, "SteelPole", Vector3(0.0, 1.755, 0.0), 0.042, 3.35, steel_mat)
	# Top domed finial cap
	_add_cylinder_mesh(root, "PoleCap", Vector3(0.0, 3.445, 0.0), 0.052, 0.04, dark_steel_mat)

	# Upper & lower classic green-and-white Harare City Council aluminum blades
	var upper_text: String = str(spec["upper_text"])
	var upper_yaw: float = float(spec["upper_yaw_deg"])
	_add_street_blade(root, "UpperBlade", 3.16, upper_text, upper_yaw)

	var lower_text: String = str(spec["lower_text"])
	var lower_yaw: float = float(spec["lower_yaw_deg"])
	_add_street_blade(root, "LowerBlade", 2.84, lower_text, lower_yaw)

	# Slim StaticBody3D pole collider so players walk cleanly around the signpost
	_add_box_collider(root, sign_name + "_Collider", Vector3(0.0, 1.65, 0.0), Vector3(0.22, 3.30, 0.22))

	_counts["street_poles"] = int(_counts["street_poles"]) + 1
	_placed_records.append({
		"name": sign_name,
		"category": "street_pole",
		"pos": world_pos,
		"text": upper_text + " / " + lower_text,
	})


func _add_street_blade(
	pole_root: Node3D,
	blade_name: String,
	height_y: float,
	street_text: String,
	yaw_deg: float
) -> void:
	var blade_pivot := Node3D.new()
	blade_pivot.name = blade_name
	blade_pivot.position = Vector3(0.0, height_y, 0.0)
	blade_pivot.rotation_degrees.y = yaw_deg
	pole_root.add_child(blade_pivot)

	var green_mat: StandardMaterial3D = _materials["harare_green"] as StandardMaterial3D
	var white_trim_mat: StandardMaterial3D = _materials["enamel_white"] as StandardMaterial3D
	var clamp_mat: StandardMaterial3D = _materials["dark_steel"] as StandardMaterial3D

	var blade_len: float = clampf(0.56 + float(street_text.length()) * 0.058, 1.10, 1.82)
	var blade_h: float = 0.24
	var blade_d: float = 0.026

	# Cast aluminum pole clamp sleeve
	_add_cylinder_mesh(blade_pivot, "ClampCollar", Vector3.ZERO, 0.056, 0.09, clamp_mat)
	# Crisp white outer border housing
	_add_box_mesh(blade_pivot, "WhiteBorderFrame", Vector3.ZERO, Vector3(blade_len, blade_h, blade_d), white_trim_mat)
	# Classic Harare City Council emerald-green enameled face inset
	_add_box_mesh(
		blade_pivot,
		"GreenEnamelFace",
		Vector3.ZERO,
		Vector3(blade_len - 0.032, blade_h - 0.032, blade_d + 0.004),
		green_mat
	)

	# Crisp double-sided white municipal lettering (front +Z and back -Z)
	_add_crisp_label(
		blade_pivot,
		"LabelFront",
		street_text,
		Vector3(0.0, 0.0, blade_d * 0.5 + 0.005),
		Vector3.ZERO,
		46,
		0.0022,
		Color(0.98, 0.99, 0.97),
		Color(0.02, 0.14, 0.07),
		6
	)
	_add_crisp_label(
		blade_pivot,
		"LabelBack",
		street_text,
		Vector3(0.0, 0.0, -(blade_d * 0.5 + 0.005)),
		Vector3(0.0, 180.0, 0.0),
		46,
		0.0022,
		Color(0.98, 0.99, 0.97),
		Color(0.02, 0.14, 0.07),
		6
	)

	_counts["street_blades"] = int(_counts["street_blades"]) + 1


# =============================================================================
# 2. WARM DARK-WALNUT & GOLD A-FRAME SIGNBOARD (JOINA CITY COFFEE TERRACE)
# =============================================================================

func _build_coffee_terrace_aframe(parent_node: Node3D) -> void:
	var gy: float = _sample_ground_y(COFFEE_AFRAME_POS.x, COFFEE_AFRAME_POS.z)
	var world_pos := Vector3(COFFEE_AFRAME_POS.x, gy, COFFEE_AFRAME_POS.z)

	var root := Node3D.new()
	root.name = "Sign_CoffeeTerrace_AFrame"
	root.position = world_pos
	root.rotation_degrees.y = COFFEE_AFRAME_YAW_DEG
	root.add_to_group("v5_harare_signage")
	root.add_to_group("v5_zone_signs")
	parent_node.add_child(root)

	var walnut_mat: StandardMaterial3D = _materials["dark_walnut"] as StandardMaterial3D
	var gold_mat: StandardMaterial3D = _materials["brushed_gold"] as StandardMaterial3D
	var chalk_mat: StandardMaterial3D = _materials["espresso_board"] as StandardMaterial3D
	var rubber_mat: StandardMaterial3D = _materials["dark_steel"] as StandardMaterial3D

	var board_w: float = 0.78
	var board_h: float = 1.14
	var tilt_deg: float = 14.0
	var tilt_rad: float = deg_to_rad(tilt_deg)
	var half_span_z: float = sin(tilt_rad) * (board_h * 0.5)
	var center_y: float = cos(tilt_rad) * (board_h * 0.5) + 0.02

	# Four non-slip rubber feet seated flush at Y = 0.0
	for sx: float in [-board_w * 0.45, board_w * 0.45]:
		for sz: float in [-half_span_z * 1.92, half_span_z * 1.92]:
			_add_box_mesh(root, "RubberFoot_%d_%d" % [int(signf(sx)), int(signf(sz))], Vector3(sx, 0.015, sz), Vector3(0.055, 0.03, 0.055), rubber_mat)

	# Build front (+Z) and back (-Z) sloped dark-walnut & gold A-frame leaves
	for side_idx: int in range(2):
		var side_sign: float = 1.0 if side_idx == 0 else -1.0
		var leaf := Node3D.new()
		leaf.name = "AFrameLeaf_" + ("Front" if side_idx == 0 else "Back")
		leaf.position = Vector3(0.0, center_y, side_sign * half_span_z)
		leaf.rotation_degrees.x = -side_sign * tilt_deg
		root.add_child(leaf)

		# Dark-walnut hardwood frame backing
		_add_box_mesh(leaf, "WalnutFrame", Vector3.ZERO, Vector3(board_w, board_h, 0.036), walnut_mat)
		# Brushed gold inner molding border
		_add_box_mesh(leaf, "GoldTrimBorder", Vector3(0.0, 0.04, side_sign * 0.015), Vector3(board_w - 0.08, board_h - 0.18, 0.014), gold_mat)
		# Matte espresso-black menu panel inset
		_add_box_mesh(leaf, "EspressoPanel", Vector3(0.0, 0.04, side_sign * 0.021), Vector3(board_w - 0.11, board_h - 0.21, 0.010), chalk_mat)
		# Decorative gold divider bar
		_add_box_mesh(leaf, "GoldDivider", Vector3(0.0, 0.22, side_sign * 0.028), Vector3(board_w - 0.22, 0.012, 0.006), gold_mat)

		var text_rot_y: float = 0.0 if side_sign > 0.0 else 180.0
		var text_z: float = side_sign * 0.030

		# Main gold heading
		_add_crisp_label(
			leaf,
			"CoffeeTitle",
			"HARARE ROAST",
			Vector3(0.0, 0.34, text_z),
			Vector3(0.0, text_rot_y, 0.0),
			48,
			0.00175,
			Color(0.96, 0.79, 0.40),
			Color(0.06, 0.04, 0.03),
			6
		)
		# Exact requested full tagline (wrapped cleanly inside board width)
		_add_crisp_label(
			leaf,
			"CoffeeTagline",
			COFFEE_AFRAME_TITLE,
			Vector3(0.0, 0.05, text_z),
			Vector3(0.0, text_rot_y, 0.0),
			32,
			0.00155,
			Color(0.98, 0.94, 0.85),
			Color(0.05, 0.03, 0.02),
			4,
			380.0
		)
		# Subtle gold terrace sub-caption
		_add_crisp_label(
			leaf,
			"CoffeeSub",
			COFFEE_AFRAME_SUBTITLE,
			Vector3(0.0, -0.22, text_z),
			Vector3(0.0, text_rot_y, 0.0),
			22,
			0.0014,
			Color(0.86, 0.70, 0.36),
			Color(0.05, 0.03, 0.02),
			3,
			400.0
		)

	# Brushed brass top hinge bar + twin side locking stays
	var apex_y: float = cos(tilt_rad) * board_h + 0.02
	_add_cylinder_mesh(root, "BrassTopHinge", Vector3(0.0, apex_y, 0.0), 0.016, board_w * 0.82, gold_mat, Vector3(0.0, 0.0, 90.0))
	for sx_stay: float in [-board_w * 0.48, board_w * 0.48]:
		_add_box_mesh(root, "BrassStay_" + str(int(signf(sx_stay))), Vector3(sx_stay, 0.36, 0.0), Vector3(0.014, 0.014, half_span_z * 2.4), gold_mat)

	_add_box_collider(root, "CoffeeAFrame_Collider", Vector3(0.0, 0.58, 0.0), Vector3(board_w + 0.06, 1.16, half_span_z * 3.8))

	_counts["coffee_aframes"] = int(_counts["coffee_aframes"]) + 1
	_placed_records.append({
		"name": root.name,
		"category": "coffee_aframe",
		"pos": world_pos,
		"text": COFFEE_AFRAME_TITLE,
	})


# =============================================================================
# 3. YELLOW/BLACK SAFETY SITE BOARD (HARARE CBD CONSTRUCTION ZONE)
# =============================================================================

func _build_construction_safety_board(parent_node: Node3D) -> void:
	var gy: float = _sample_ground_y(CONSTRUCTION_BOARD_POS.x, CONSTRUCTION_BOARD_POS.z)
	var world_pos := Vector3(CONSTRUCTION_BOARD_POS.x, gy, CONSTRUCTION_BOARD_POS.z)

	var root := Node3D.new()
	root.name = "Sign_ConstructionZone_SafetyBoard"
	root.position = world_pos
	root.rotation_degrees.y = CONSTRUCTION_BOARD_YAW_DEG
	root.add_to_group("v5_harare_signage")
	root.add_to_group("v5_zone_signs")
	parent_node.add_child(root)

	var steel_mat: StandardMaterial3D = _materials["galvanized_steel"] as StandardMaterial3D
	var black_mat: StandardMaterial3D = _materials["safety_black"] as StandardMaterial3D
	var yellow_mat: StandardMaterial3D = _materials["safety_yellow"] as StandardMaterial3D
	var chevron_mat: StandardMaterial3D = _materials["hazard_chevron"] as StandardMaterial3D
	var concrete_mat: StandardMaterial3D = _materials["concrete_footing"] as StandardMaterial3D

	var board_w: float = 1.96
	var board_h: float = 1.06
	var board_y: float = 1.62
	var post_x: float = 0.74

	# Heavy concrete ballast footings flush at Y = 0.0 + twin galvanized upright posts
	for sx: float in [-post_x, post_x]:
		var tag: String = "L" if sx < 0.0 else "R"
		_add_box_mesh(root, "BallastBlock_" + tag, Vector3(sx, 0.09, 0.0), Vector3(0.36, 0.18, 0.36), concrete_mat)
		_add_cylinder_mesh(root, "SteelPost_" + tag, Vector3(sx, 1.15, 0.0), 0.040, 2.18, steel_mat)
		_add_cylinder_mesh(root, "PostCap_" + tag, Vector3(sx, 2.25, 0.0), 0.048, 0.03, black_mat)

	# Matte-black channel frame
	_add_box_mesh(root, "BlackSteelFrame", Vector3(0.0, board_y, 0.0), Vector3(board_w + 0.08, board_h + 0.08, 0.055), black_mat)
	# High-visibility safety yellow composite panel
	_add_box_mesh(root, "YellowBoardFace", Vector3(0.0, board_y, 0.0), Vector3(board_w, board_h, 0.064), yellow_mat)
	# Baked procedural yellow/black diagonal hazard chevron strips along top & bottom
	_add_box_mesh(root, "HazardStripTop", Vector3(0.0, board_y + board_h * 0.5 - 0.075, 0.0), Vector3(board_w - 0.02, 0.13, 0.070), chevron_mat)
	_add_box_mesh(root, "HazardStripBottom", Vector3(0.0, board_y - board_h * 0.5 + 0.075, 0.0), Vector3(board_w - 0.02, 0.13, 0.070), chevron_mat)

	# Crisp double-sided safety lettering
	for side_idx: int in range(2):
		var side_sign: float = 1.0 if side_idx == 0 else -1.0
		var rot_y: float = 0.0 if side_sign > 0.0 else 180.0
		var face_z: float = side_sign * 0.038

		_add_crisp_label(
			root,
			"SafetyTitle_" + str(side_idx),
			CONSTRUCTION_BOARD_TITLE,
			Vector3(0.0, board_y + 0.08, face_z),
			Vector3(0.0, rot_y, 0.0),
			44,
			0.0020,
			Color(0.06, 0.06, 0.06),
			Color(0.98, 0.84, 0.12),
			4,
			860.0
		)
		_add_crisp_label(
			root,
			"SafetySub_" + str(side_idx),
			CONSTRUCTION_BOARD_SUBTITLE,
			Vector3(0.0, board_y - 0.24, face_z),
			Vector3(0.0, rot_y, 0.0),
			28,
			0.0018,
			Color(0.10, 0.10, 0.10),
			Color(0.98, 0.84, 0.12),
			3,
			860.0
		)

	_add_box_collider(root, "ConstructionBoard_Collider", Vector3(0.0, 1.12, 0.0), Vector3(board_w + 0.12, 2.24, 0.42))

	_counts["construction_boards"] = int(_counts["construction_boards"]) + 1
	_placed_records.append({
		"name": root.name,
		"category": "construction_board",
		"pos": world_pos,
		"text": CONSTRUCTION_BOARD_TITLE,
	})


# =============================================================================
# 4. CLEAN SERVICE BAY SIGN (TM PICK N PAY / JOINA CITY LOADING BAY)
# =============================================================================

func _build_loading_bay_sign(parent_node: Node3D) -> void:
	var gy: float = _sample_ground_y(LOADING_BAY_SIGN_POS.x, LOADING_BAY_SIGN_POS.z)
	var world_pos := Vector3(LOADING_BAY_SIGN_POS.x, gy, LOADING_BAY_SIGN_POS.z)

	var root := Node3D.new()
	root.name = "Sign_JoinaCity_LoadingBay"
	root.position = world_pos
	root.rotation_degrees.y = LOADING_BAY_SIGN_YAW_DEG
	root.add_to_group("v5_harare_signage")
	root.add_to_group("v5_zone_signs")
	parent_node.add_child(root)

	var steel_mat: StandardMaterial3D = _materials["galvanized_steel"] as StandardMaterial3D
	var dark_steel_mat: StandardMaterial3D = _materials["dark_steel"] as StandardMaterial3D
	var white_mat: StandardMaterial3D = _materials["enamel_white"] as StandardMaterial3D
	var navy_mat: StandardMaterial3D = _materials["joina_navy"] as StandardMaterial3D
	var accent_mat: StandardMaterial3D = _materials["harare_green"] as StandardMaterial3D

	var board_w: float = 1.98
	var board_h: float = 0.84
	var board_y: float = 1.88
	var post_x: float = 0.78

	# Powder-coated base plates flush at Y = 0.0 + twin architectural aluminum posts
	for sx: float in [-post_x, post_x]:
		var tag: String = "L" if sx < 0.0 else "R"
		_add_box_mesh(root, "BasePlate_" + tag, Vector3(sx, 0.025, 0.0), Vector3(0.24, 0.05, 0.24), dark_steel_mat)
		_add_box_mesh(root, "Post_" + tag, Vector3(sx, 1.18, 0.0), Vector3(0.08, 2.32, 0.08), steel_mat)
		_add_box_mesh(root, "PostCap_" + tag, Vector3(sx, 2.355, 0.0), Vector3(0.095, 0.03, 0.095), dark_steel_mat)

	# Architectural anodized charcoal outer frame
	_add_box_mesh(root, "OuterFrame", Vector3(0.0, board_y, 0.0), Vector3(board_w + 0.06, board_h + 0.06, 0.052), dark_steel_mat)
	# Crisp white institutional signboard face
	_add_box_mesh(root, "WhiteFace", Vector3(0.0, board_y, 0.0), Vector3(board_w, board_h, 0.060), white_mat)
	# Joina City navy header band
	_add_box_mesh(root, "NavyHeaderBand", Vector3(0.0, board_y + 0.16, 0.0), Vector3(board_w - 0.02, 0.44, 0.066), navy_mat)
	# Thin Harare emerald accent rule
	_add_box_mesh(root, "AccentStripe", Vector3(0.0, board_y - 0.075, 0.0), Vector3(board_w - 0.02, 0.035, 0.068), accent_mat)

	# Double-sided crisp service bay typography
	for side_idx: int in range(2):
		var side_sign: float = 1.0 if side_idx == 0 else -1.0
		var rot_y: float = 0.0 if side_sign > 0.0 else 180.0
		var face_z: float = side_sign * 0.038

		_add_crisp_label(
			root,
			"LoadingTitle_" + str(side_idx),
			LOADING_BAY_SIGN_TITLE,
			Vector3(0.0, board_y + 0.16, face_z),
			Vector3(0.0, rot_y, 0.0),
			42,
			0.0019,
			Color(0.98, 0.99, 1.0),
			Color(0.04, 0.09, 0.18),
			5,
			920.0
		)
		_add_crisp_label(
			root,
			"LoadingSub_" + str(side_idx),
			LOADING_BAY_SIGN_SUBTITLE,
			Vector3(0.0, board_y - 0.24, face_z),
			Vector3(0.0, rot_y, 0.0),
			26,
			0.0017,
			Color(0.10, 0.14, 0.20),
			Color(0.95, 0.96, 0.98),
			3,
			980.0
		)

	_add_box_collider(root, "LoadingBaySign_Collider", Vector3(0.0, 1.18, 0.0), Vector3(board_w + 0.10, 2.36, 0.30))

	_counts["loading_bay_signs"] = int(_counts["loading_bay_signs"]) + 1
	_placed_records.append({
		"name": root.name,
		"category": "loading_bay_sign",
		"pos": world_pos,
		"text": LOADING_BAY_SIGN_TITLE,
	})


# =============================================================================
# 5. ARCHITECTURAL HARARE CBD WAYFINDING TOTEMS
# =============================================================================

func _build_wayfinding_totem(parent_node: Node3D, spec: Dictionary) -> void:
	var totem_name: String = str(spec["name"])
	var base_pos: Vector3 = spec["pos"] as Vector3
	var yaw_deg: float = float(spec.get("yaw_deg", 0.0))
	var header_text: String = str(spec["header"])
	var raw_lines: Array = spec["lines"] as Array
	var lines := PackedStringArray()
	for l: Variant in raw_lines:
		lines.append(str(l))

	var gy: float = _sample_ground_y(base_pos.x, base_pos.z)
	var world_pos := Vector3(base_pos.x, gy, base_pos.z)

	var root := Node3D.new()
	root.name = totem_name
	root.position = world_pos
	root.rotation_degrees.y = yaw_deg
	root.add_to_group("v5_harare_signage")
	root.add_to_group("v5_wayfinding_totems")
	parent_node.add_child(root)

	var dark_steel_mat: StandardMaterial3D = _materials["dark_steel"] as StandardMaterial3D
	var green_mat: StandardMaterial3D = _materials["harare_green"] as StandardMaterial3D
	var gold_mat: StandardMaterial3D = _materials["brushed_gold"] as StandardMaterial3D
	var concrete_mat: StandardMaterial3D = _materials["concrete_footing"] as StandardMaterial3D

	# Grounded stone/concrete plinth flush at Y = 0.0
	_add_box_mesh(root, "Plinth", Vector3(0.0, 0.05, 0.0), Vector3(0.76, 0.10, 0.30), concrete_mat)
	# Matte anthracite architectural monolith body (Y = 0.10 to 2.40m)
	_add_box_mesh(root, "MonolithBody", Vector3(0.0, 1.25, 0.0), Vector3(0.64, 2.30, 0.14), dark_steel_mat)
	# Harare Council emerald-green crown header band
	_add_box_mesh(root, "GreenCrown", Vector3(0.0, 2.18, 0.0), Vector3(0.65, 0.38, 0.148), green_mat)
	# Brushed brass vertical edge trim strips
	_add_box_mesh(root, "BrassTrimL", Vector3(-0.325, 1.25, 0.0), Vector3(0.018, 2.30, 0.152), gold_mat)
	_add_box_mesh(root, "BrassTrimR", Vector3(0.325, 1.25, 0.0), Vector3(0.018, 2.30, 0.152), gold_mat)

	var body_text: String = "\n".join(lines)
	for side_idx: int in range(2):
		var side_sign: float = 1.0 if side_idx == 0 else -1.0
		var rot_y: float = 0.0 if side_sign > 0.0 else 180.0
		var face_z: float = side_sign * 0.080

		_add_crisp_label(
			root,
			"TotemHeader_" + str(side_idx),
			header_text,
			Vector3(0.0, 2.18, face_z),
			Vector3(0.0, rot_y, 0.0),
			32,
			0.00145,
			Color(0.98, 0.99, 0.97),
			Color(0.02, 0.14, 0.07),
			5,
			380.0
		)
		_add_crisp_label(
			root,
			"TotemLines_" + str(side_idx),
			body_text,
			Vector3(0.0, 1.48, face_z),
			Vector3(0.0, rot_y, 0.0),
			24,
			0.0014,
			Color(0.95, 0.95, 0.92),
			Color(0.05, 0.06, 0.07),
			4,
			390.0
		)

	_add_box_collider(root, totem_name + "_Collider", Vector3(0.0, 1.20, 0.0), Vector3(0.76, 2.40, 0.30))

	_counts["wayfinding_totems"] = int(_counts["wayfinding_totems"]) + 1
	_placed_records.append({
		"name": totem_name,
		"category": "wayfinding_totem",
		"pos": world_pos,
		"text": header_text,
	})


# =============================================================================
# SHARED PBR MATERIALS & PROCEDURAL IMAGE TEXTURES
# =============================================================================

func _ensure_shared_materials() -> void:
	if not _materials.is_empty():
		return

	_materials["galvanized_steel"] = _make_pbr_mat(Color(0.68, 0.71, 0.73), 0.34, 0.86)
	_materials["dark_steel"] = _make_pbr_mat(Color(0.14, 0.15, 0.17), 0.42, 0.74)
	_materials["concrete_footing"] = _make_pbr_mat(Color(0.56, 0.55, 0.52), 0.88, 0.02)
	_materials["harare_green"] = _make_pbr_mat(Color(0.03, 0.36, 0.17), 0.28, 0.14)
	_materials["enamel_white"] = _make_pbr_mat(Color(0.95, 0.96, 0.94), 0.26, 0.08)
	_materials["dark_walnut"] = _make_pbr_mat(Color(0.24, 0.14, 0.08), 0.38, 0.04)
	_materials["brushed_gold"] = _make_pbr_mat(Color(0.78, 0.60, 0.28), 0.25, 0.88)
	_materials["espresso_board"] = _make_pbr_mat(Color(0.10, 0.08, 0.07), 0.78, 0.04)
	_materials["safety_yellow"] = _make_pbr_mat(Color(0.96, 0.76, 0.04), 0.30, 0.10)
	_materials["safety_black"] = _make_pbr_mat(Color(0.08, 0.08, 0.09), 0.44, 0.22)
	_materials["joina_navy"] = _make_pbr_mat(Color(0.08, 0.20, 0.38), 0.28, 0.14)

	var chevron_mat := StandardMaterial3D.new()
	chevron_mat.albedo_texture = _bake_hazard_chevron_texture()
	chevron_mat.roughness = 0.34
	chevron_mat.metallic = 0.08
	chevron_mat.uv1_scale = Vector3(4.0, 1.0, 1.0)
	_materials["hazard_chevron"] = chevron_mat


func _make_pbr_mat(albedo: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = rough
	mat.metallic = metal
	return mat


func _bake_hazard_chevron_texture() -> ImageTexture:
	var w: int = 128
	var h: int = 32
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var col_yellow := Color(0.96, 0.76, 0.04, 1.0)
	var col_black := Color(0.07, 0.07, 0.08, 1.0)
	for y: int in range(h):
		for x: int in range(w):
			var band: int = int(floor(float(x + y) / 16.0))
			img.set_pixel(x, y, col_black if (band % 2) == 0 else col_yellow)
	return ImageTexture.create_from_image(img)


# =============================================================================
# GEOMETRY, LABEL3D & COLLIDER HELPERS
# =============================================================================

func _add_crisp_label(
	parent_node: Node3D,
	label_name: String,
	label_text: String,
	pos: Vector3,
	rot_deg: Vector3,
	font_px: int,
	px_size: float,
	modulate_col: Color,
	outline_col: Color,
	outline_px: int,
	wrap_width: float = 0.0
) -> Label3D:
	var lbl := Label3D.new()
	lbl.name = label_name
	lbl.text = label_text
	lbl.position = pos
	lbl.rotation_degrees = rot_deg
	lbl.font_size = font_px
	lbl.pixel_size = px_size
	lbl.modulate = modulate_col
	lbl.outline_modulate = outline_col
	lbl.outline_size = outline_px
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.double_sided = false
	lbl.shaded = false
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap_width > 0.0:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.width = wrap_width
	parent_node.add_child(lbl)
	return lbl


func _add_box_mesh(
	parent_node: Node3D,
	mesh_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material
) -> MeshInstance3D:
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
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO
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
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent_node.add_child(mi)
	return mi


func _add_box_collider(
	parent_node: Node3D,
	col_name: String,
	center_pos: Vector3,
	box_size: Vector3
) -> StaticBody3D:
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


func _sample_ground_y(x: float, z: float) -> float:
	if _ground_height_fn.is_valid():
		return float(_ground_height_fn.call(x, z))
	return 0.0


func _clear_children() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

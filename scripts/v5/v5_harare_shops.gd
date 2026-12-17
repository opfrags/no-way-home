class_name V5HarareShops
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare CBD Interactive Shops & Artisan Coffee Bar System
## -----------------------------------------------------------------------------
## Wave 4 Agent 1 — Interactive Harare street kiosks, Joina City Artisan Coffee
## Bar ("Harare Roast"), and Joina Streetwear Pop-Up integrated with:
##   - V5V10WorldProps (exact Joina City Pour-Over Coffee Bar coordinates)
##   - V5HarareMissions ($USD wallet balance & live HUD refresh)
##   - V5WardrobeSystem (live preview & switching across 6 streetwear outfits)
##   - V5PlayerController (temporary Sprint Speed boosts & clean input locking)
##
## Vendor Locations (Godot world space, Y = 0.0 sidewalk plane):
##   1. Harare Roast Coffee Bar  : (-505.5, 0.0, 255.0) — Joina City North Plaza
##   2. First Street Vendor Stall: (-296.0, 0.0,  28.0) — First Street Mall
##   3. Joina Streetwear Pop-Up  : (-525.5, 0.0, 255.0) — Joina City Plaza West
##
## Controls:
##   - [F]   Open nearest vendor when within proximity (non-conflicting with [E])
##   - [Esc] / [F] Close active shop menu
## =============================================================================

signal shop_opened(shop_id: String, shop_name: String)
signal shop_closed(shop_id: String)
signal item_purchased(shop_id: String, item_id: String, price_usd: int, remaining_wallet_usd: int)
signal outfit_selected(outfit_index: int, outfit_name: String)
signal sprint_boost_started(multiplier: float, duration_sec: float, source_name: String)
signal sprint_boost_ended()

# -----------------------------------------------------------------------------
# Exact Harare CBD Vendor Coordinates (Synced with V5V10WorldProps & Landmarks)
# -----------------------------------------------------------------------------
const COFFEE_BAR_POS: Vector3 = Vector3(-505.5, 0.0, 255.0)
const FIRST_STREET_STALL_POS: Vector3 = Vector3(-296.0, 0.0, 28.0)
const STREETWEAR_POPUP_POS: Vector3 = Vector3(-525.5, 0.0, 255.0)

const UI_LAYER_INDEX: int = 34
const TOAST_LAYER_INDEX: int = 96
const DEFAULT_INTERACT_RADIUS: float = 4.8
const TOAST_HOLD_SECONDS: float = 3.2
const TOAST_FADE_IN: float = 0.18
const TOAST_FADE_OUT: float = 0.30

# -----------------------------------------------------------------------------
# Visual Palette (Matches No Way Home V5 Dark-Glass & Harare Amber/Gold Theme)
# -----------------------------------------------------------------------------
const COLOR_SCRIM := Color(0.02, 0.03, 0.06, 0.72)
const COLOR_GLASS_DARK := Color(0.04, 0.06, 0.11, 0.94)
const COLOR_GLASS_CARD := Color(0.07, 0.10, 0.17, 0.92)
const COLOR_GLASS_CARD_HOVER := Color(0.11, 0.15, 0.24, 0.96)
const COLOR_AMBER_GOLD := Color(0.95, 0.76, 0.28, 1.0)
const COLOR_AMBER_WARM := Color(1.0, 0.86, 0.48, 1.0)
const COLOR_AMBER_BORDER := Color(0.95, 0.76, 0.28, 0.65)
const COLOR_AMBER_SOFT := Color(0.95, 0.76, 0.28, 0.16)
const COLOR_COFFEE_CREMA := Color(0.84, 0.56, 0.30, 1.0)
const COLOR_GREEN_CASH := Color(0.32, 0.88, 0.52, 1.0)
const COLOR_GREEN_SOFT := Color(0.20, 0.72, 0.40, 0.20)
const COLOR_TEAL_ACCENT := Color(0.28, 0.84, 0.78, 1.0)
const COLOR_TEAL_SOFT := Color(0.24, 0.78, 0.72, 0.18)
const COLOR_RED_WARN := Color(0.95, 0.40, 0.36, 1.0)
const COLOR_TEXT_MAIN := Color(0.96, 0.96, 0.98, 1.0)
const COLOR_TEXT_WARM := Color(0.94, 0.89, 0.80, 0.95)
const COLOR_TEXT_MUTED := Color(0.66, 0.72, 0.82, 1.0)

## Fallback streetwear metadata if V5WardrobeSystem is not attached yet.
const FALLBACK_OUTFITS: Array[Dictionary] = [
	{"id": "harare_olive_classic", "name": "Harare Olive Classic", "accent_hex": "#5C6B4B", "tagline": "Olive twill overshirt, cream cotton tee & charcoal denim"},
	{"id": "midnight_cbd", "name": "Midnight CBD", "accent_hex": "#3B4F75", "tagline": "Matte black workwear overshirt, crisp white tee & dark indigo"},
	{"id": "highveld_sand", "name": "Highveld Sand", "accent_hex": "#C4AA84", "tagline": "Warm sandstone overshirt, jet-black tee & olive cargos"},
	{"id": "avondale_indigo", "name": "Avondale Indigo", "accent_hex": "#334C7A", "tagline": "Deep navy overshirt, heather-grey tee & washed black denim"},
	{"id": "msasa_terracotta", "name": "Msasa Terracotta", "accent_hex": "#B85639", "tagline": "Burnt terracotta jacket, off-white tee & slate-grey trousers"},
	{"id": "borrowdale_clean", "name": "Borrowdale Clean", "accent_hex": "#2E5E44", "tagline": "Oatmeal overshirt, forest-green tee & crisp white sneakers"},
]

const OUTFIT_TAGLINES: Dictionary = {
	"Harare Olive Classic": "Olive twill overshirt, cream tee & charcoal denim",
	"Midnight CBD": "Matte black workwear, crisp white tee & dark indigo",
	"Highveld Sand": "Sandstone overshirt, jet-black tee & olive cargos",
	"Avondale Indigo": "Deep navy overshirt, heather-grey tee & black denim",
	"Msasa Terracotta": "Burnt rust overshirt, off-white tee & slate trousers",
	"Borrowdale Clean": "Oatmeal overshirt, forest-green tee & white kicks",
}

@export var auto_setup_on_ready: bool = false
@export var fallback_starting_wallet_usd: int = 25
@export var enable_3d_kiosk_visuals: bool = true
@export var enable_kiosk_lights: bool = true

# -----------------------------------------------------------------------------
# External References
# -----------------------------------------------------------------------------
var _player: Node3D = null
var _missions_manager: Node = null
var _wardrobe: Node = null
var _ground_height_fn: Callable = Callable()

# -----------------------------------------------------------------------------
# Shop Catalog & Runtime State
# -----------------------------------------------------------------------------
var _shops: Array[Dictionary] = []
var _shops_by_id: Dictionary = {}
var _initialized: bool = false
var _fallback_wallet_usd: int = 25
var _inventory: Dictionary = {} # item_id -> count

var _nearest_shop_id: String = ""
var _nearest_shop_dist: float = INF
var _active_shop_id: String = ""
var _is_menu_open: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _auto_discover_timer: float = 0.0
var _sim_time: float = 0.0

# Sprint Speed Boost State
var _base_sprint_speed: float = -1.0
var _boost_active: bool = false
var _boost_multiplier: float = 1.0
var _boost_remaining: float = 0.0
var _boost_duration: float = 0.0
var _boost_source_name: String = ""

# 3D Kiosk & Marker Nodes
var _kiosks_root: Node3D = null
var _marker_rings: Array[MeshInstance3D] = []
var _marker_chevrons: Array[MeshInstance3D] = []

# UI Nodes
var _ui_layer: CanvasLayer = null
var _prompt_panel: PanelContainer = null
var _prompt_key_label: Label = null
var _prompt_text_label: Label = null
var _prompt_sub_label: Label = null

var _boost_hud_panel: PanelContainer = null
var _boost_hud_label: Label = null
var _boost_hud_bar: ProgressBar = null

var _menu_scrim: ColorRect = null
var _menu_panel: PanelContainer = null
var _menu_kicker_label: Label = null
var _menu_title_label: Label = null
var _menu_subtitle_label: Label = null
var _menu_wallet_label: Label = null
var _menu_items_vbox: VBoxContainer = null
var _menu_status_label: Label = null

# Warm Notification Toast
var _toast_layer: CanvasLayer = null
var _toast_panel: PanelContainer = null
var _toast_style: StyleBoxFlat = null
var _toast_accent_bar: ColorRect = null
var _toast_title_label: Label = null
var _toast_body_label: Label = null
var _toast_tween: Tween = null


# =============================================================================
# LIFECYCLE & PUBLIC API
# =============================================================================

func _ready() -> void:
	name = "V5HarareShops"
	if auto_setup_on_ready and not _initialized:
		setup(_player, _missions_manager, _wardrobe)


func setup(p_player: Node3D, p_missions_manager: Node = null, p_wardrobe: Node = null) -> void:
	_initialized = true
	_fallback_wallet_usd = maxi(_fallback_wallet_usd, fallback_starting_wallet_usd)

	if p_player != null and is_instance_valid(p_player):
		_player = p_player
		_capture_base_sprint_speed()
	if p_missions_manager != null and is_instance_valid(p_missions_manager):
		_missions_manager = p_missions_manager
	if p_wardrobe != null and is_instance_valid(p_wardrobe):
		_wardrobe = p_wardrobe

	_define_shops_catalog()
	if enable_3d_kiosk_visuals:
		_build_3d_shop_props()
	_build_ui()
	_build_toast_ui()

	if _player == null or _missions_manager == null or _wardrobe == null:
		_try_auto_bind_scene_nodes()


func set_ground_height_fn(ground_height_fn: Callable) -> void:
	_ground_height_fn = ground_height_fn
	if _initialized and enable_3d_kiosk_visuals:
		_build_3d_shop_props()


func get_shop_locations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for shop: Dictionary in _shops:
		result.append({
			"id": str(shop.get("id", "")),
			"name": str(shop.get("name", "")),
			"district": str(shop.get("district", "")),
			"position": shop.get("position", Vector3.ZERO) as Vector3,
			"interact_radius": float(shop.get("interact_radius", DEFAULT_INTERACT_RADIUS)),
			"mode": str(shop.get("mode", "purchase")),
		})
	return result


func get_wallet_usd() -> int:
	if _missions_manager != null and is_instance_valid(_missions_manager):
		if _missions_manager.has_method("get_wallet_usd"):
			return int(_missions_manager.call("get_wallet_usd"))
		var raw_val: Variant = _missions_manager.get("_wallet_usd")
		if typeof(raw_val) == TYPE_INT or typeof(raw_val) == TYPE_FLOAT:
			return int(raw_val)
	return _fallback_wallet_usd


func get_inventory() -> Dictionary:
	return _inventory.duplicate(true)


func is_shop_open() -> bool:
	return _is_menu_open


func get_active_boost_remaining() -> float:
	return _boost_remaining if _boost_active else 0.0


func open_shop(shop_id: String) -> void:
	if not _shops_by_id.has(shop_id):
		return
	if _is_menu_open and _active_shop_id == shop_id:
		return

	_active_shop_id = shop_id
	_is_menu_open = true
	_previous_mouse_mode = Input.get_mouse_mode()
	_set_player_input_locked(true)

	if _prompt_panel != null:
		_prompt_panel.visible = false

	_populate_shop_menu(_shops_by_id[shop_id] as Dictionary)
	if _menu_scrim != null:
		_menu_scrim.visible = true

	var shop_name: String = str((_shops_by_id[shop_id] as Dictionary).get("name", "Harare Shop"))
	shop_opened.emit(shop_id, shop_name)


func close_shop() -> void:
	if not _is_menu_open:
		return
	var closed_id: String = _active_shop_id
	_is_menu_open = false
	_active_shop_id = ""

	if _menu_scrim != null:
		_menu_scrim.visible = false
	_set_player_input_locked(false)
	shop_closed.emit(closed_id)


func _process(delta: float) -> void:
	if not _initialized:
		return
	var dt: float = clampf(delta, 0.0, 0.1)
	_sim_time += dt

	if _player == null or not is_instance_valid(_player) or _missions_manager == null or _wardrobe == null:
		_auto_discover_timer += dt
		if _auto_discover_timer >= 0.8:
			_auto_discover_timer = 0.0
			_try_auto_bind_scene_nodes()

	_animate_shop_markers(dt)
	_tick_sprint_boost(dt)
	_update_proximity_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if not _initialized:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.ctrl_pressed or kev.alt_pressed or kev.meta_pressed:
		return

	var vp: Viewport = get_viewport()
	if vp != null:
		var focus_owner: Control = vp.gui_get_focus_owner()
		if focus_owner is LineEdit or focus_owner is TextEdit:
			return

	if _is_menu_open:
		if kev.keycode == KEY_ESCAPE or kev.keycode == KEY_F:
			close_shop()
			if vp != null:
				vp.set_input_as_handled()
		return

	# Non-conflicting [F] interaction (leaves [E] dedicated to Talk to NPCs)
	if kev.keycode == KEY_F and not _nearest_shop_id.is_empty():
		if _is_player_busy_in_other_ui():
			return
		open_shop(_nearest_shop_id)
		if vp != null:
			vp.set_input_as_handled()


# =============================================================================
# SHOP DEFINITIONS
# =============================================================================

func _define_shops_catalog() -> void:
	_shops.clear()
	_shops_by_id.clear()

	_shops = [
		{
			"id": "harare_roast_coffee",
			"name": "Harare Roast Coffee Bar",
			"kicker": "JOINA PLAZA ARTISAN COFFEE",
			"district": "Joina City North Entrance Plaza",
			"subtitle": "Single-origin Eastern Highlands pours & espresso — fuels a temporary Sprint Speed boost.",
			"position": COFFEE_BAR_POS,
			"interact_radius": 5.4,
			"mode": "purchase",
			"accent_color": COLOR_COFFEE_CREMA,
			"build_kiosk_mesh": false, # V5V10WorldProps builds the walnut counter & 3 pour-over stations here
			"items": [
				{
					"id": "zim_aa_pour_over",
					"name": "Zimbabwean AA Pour-Over",
					"price_usd": 4,
					"description": "Hand-poured Chipinge AA roast with bright citrus & bergamot notes.",
					"effect_tag": "+28% Sprint (45s)",
					"boost_multiplier": 1.28,
					"boost_duration": 45.0,
					"toast_title": "Zimbabwean AA Pour-Over",
					"toast_body": "Warm Chipinge aroma kicks in — Sprint Speed +28% for 45s!",
				},
				{
					"id": "flat_white",
					"name": "Flat White",
					"price_usd": 5,
					"description": "Velvety microfoam over double-ristretto Vumba Highlands espresso.",
					"effect_tag": "+32% Sprint (60s)",
					"boost_multiplier": 1.32,
					"boost_duration": 60.0,
					"toast_title": "Harare Roast Flat White",
					"toast_body": "Smooth double-shot energy — Sprint Speed +32% for 60s!",
				},
				{
					"id": "iced_espresso",
					"name": "Iced Espresso",
					"price_usd": 4,
					"description": "Chilled double espresso over cracked ice for the Harare midday sun.",
					"effect_tag": "+35% Sprint (40s)",
					"boost_multiplier": 1.35,
					"boost_duration": 40.0,
					"toast_title": "Iced Espresso",
					"toast_body": "Crisp cold jolt — Sprint Speed +35% for 40s!",
				},
			],
		},
		{
			"id": "first_street_vendor",
			"name": "First Street Vendor Stall",
			"kicker": "FIRST STREET PEDESTRIAN MALL",
			"district": "First Street Mall Promenade",
			"subtitle": "Fresh street snacks, chilled Mazoe cordial, and instant Econet airtime vouchers.",
			"position": FIRST_STREET_STALL_POS,
			"interact_radius": 4.8,
			"mode": "purchase",
			"accent_color": COLOR_AMBER_GOLD,
			"build_kiosk_mesh": true,
			"kiosk_style": "street_vendor",
			"yaw_deg": -90.0,
			"items": [
				{
					"id": "roasted_maize",
					"name": "Roasted Maize",
					"price_usd": 2,
					"description": "Fire-charred chibage mealie cob dusted with coarse rock salt.",
					"effect_tag": "+15% Sprint (25s)",
					"boost_multiplier": 1.15,
					"boost_duration": 25.0,
					"toast_title": "Roasted Maize (Chibage)",
					"toast_body": "Smoky First Street comfort — Sprint Speed +15% for 25s!",
				},
				{
					"id": "mazoe_orange_crush",
					"name": "Mazoe Orange Crush",
					"price_usd": 2,
					"description": "Ice-cold Zimbabwean classic orange cordial served in a chilled cup.",
					"effect_tag": "+20% Sprint (35s)",
					"boost_multiplier": 1.20,
					"boost_duration": 35.0,
					"toast_title": "Mazoe Orange Crush",
					"toast_body": "Sweet citrus refresh — Sprint Speed +20% for 35s!",
				},
				{
					"id": "econet_airtime_bundle",
					"name": "Econet Airtime Bundle",
					"price_usd": 3,
					"description": "Instant Buddy voice & 4G data top-up voucher for Harare CBD.",
					"effect_tag": "CBD Comms Pack",
					"boost_multiplier": 1.0,
					"boost_duration": 0.0,
					"toast_title": "Econet Airtime Bundle",
					"toast_body": "Recharge confirmed — 4G data & voice active across Harare CBD!",
				},
			],
		},
		{
			"id": "joina_streetwear_popup",
			"name": "Joina Streetwear Pop-Up",
			"kicker": "JOINA PLAZA STYLE COLLECTIVE",
			"district": "Joina City North Plaza West",
			"subtitle": "Preview and switch live between all 6 curated Harare streetwear fits.",
			"position": STREETWEAR_POPUP_POS,
			"interact_radius": 4.8,
			"mode": "wardrobe",
			"accent_color": COLOR_TEAL_ACCENT,
			"build_kiosk_mesh": true,
			"kiosk_style": "streetwear_popup",
			"yaw_deg": 180.0,
			"items": [],
		},
	]

	for shop: Dictionary in _shops:
		_shops_by_id[str(shop["id"])] = shop


# =============================================================================
# 3D SHOP KIOSKS & SUBTLE PROXIMITY MARKERS
# =============================================================================

func _build_3d_shop_props() -> void:
	if _kiosks_root != null and is_instance_valid(_kiosks_root):
		_kiosks_root.queue_free()
		_kiosks_root = null
	_marker_rings.clear()
	_marker_chevrons.clear()

	_kiosks_root = Node3D.new()
	_kiosks_root.name = "HarareShopKiosks"
	add_child(_kiosks_root)

	for shop: Dictionary in _shops:
		var shop_id: String = str(shop["id"])
		var base_pos: Vector3 = shop["position"] as Vector3
		var gy: float = _sample_ground_y(base_pos.x, base_pos.z)
		var world_pos := Vector3(base_pos.x, gy, base_pos.z)
		var accent: Color = shop.get("accent_color", COLOR_AMBER_GOLD) as Color

		var anchor := Node3D.new()
		anchor.name = "ShopAnchor_" + shop_id
		anchor.position = world_pos
		_kiosks_root.add_child(anchor)

		if bool(shop.get("build_kiosk_mesh", false)):
			var style: String = str(shop.get("kiosk_style", "street_vendor"))
			var yaw_deg: float = float(shop.get("yaw_deg", 0.0))
			if style == "street_vendor":
				_build_first_street_vendor_kiosk(anchor, yaw_deg)
			elif style == "streetwear_popup":
				_build_streetwear_popup_kiosk(anchor, yaw_deg)

		# Subtle glowing interaction ring + floating diamond marker (offset cleanly for Coffee Bar)
		var marker_offset: Vector3 = Vector3(0.0, 0.0, -1.65) if shop_id == "harare_roast_coffee" else Vector3(0.0, 0.0, -1.55)
		_build_shop_beacon_marker(anchor, shop_id, marker_offset, accent)


func _build_first_street_vendor_kiosk(parent_node: Node3D, yaw_deg: float) -> void:
	var stall := Node3D.new()
	stall.name = "FirstStreetVendorStallMesh"
	stall.rotation_degrees.y = yaw_deg
	parent_node.add_child(stall)

	var timber_mat := _make_pbr_mat(Color(0.32, 0.20, 0.11), 0.72, 0.02)
	var steel_mat := _make_pbr_mat(Color(0.16, 0.18, 0.20), 0.42, 0.78)
	var awning_orange := _make_pbr_mat(Color(0.86, 0.42, 0.10), 0.82, 0.0)
	var awning_cream := _make_pbr_mat(Color(0.93, 0.88, 0.78), 0.85, 0.0)
	var econet_blue := _make_pbr_mat(Color(0.08, 0.34, 0.72), 0.38, 0.12)
	var brazier_coal := StandardMaterial3D.new()
	brazier_coal.albedo_color = Color(0.95, 0.36, 0.10)
	brazier_coal.emission_enabled = true
	brazier_coal.emission = Color(1.0, 0.42, 0.12)
	brazier_coal.emission_energy_multiplier = 2.2

	# Counter body & display table (2.8m wide x 0.90m tall x 1.1m deep)
	_add_box_mesh(stall, "StallCounter", Vector3(0.0, 0.45, 0.0), Vector3(2.80, 0.90, 1.10), timber_mat)
	_add_box_mesh(stall, "StallTopSlab", Vector3(0.0, 0.92, 0.0), Vector3(2.96, 0.06, 1.24), timber_mat)
	_add_box_collider(stall, "StallCollider", Vector3(0.0, 0.48, 0.0), Vector3(2.96, 0.96, 1.24))

	# 4 corner frame posts
	for px: float in [-1.35, 1.35]:
		for pz: float in [-0.50, 0.50]:
			_add_box_mesh(stall, "Post_%d_%d" % [int(px * 10), int(pz * 10)], Vector3(px, 1.25, pz), Vector3(0.06, 2.50, 0.06), steel_mat)

	# Striped First Street sun awning (alternating Mazoe-orange & cream panels)
	for i: int in range(5):
		var ax: float = -1.20 + float(i) * 0.60
		var mat: Material = awning_orange if (i % 2 == 0) else awning_cream
		var panel: MeshInstance3D = _add_box_mesh(stall, "AwningStripe_" + str(i), Vector3(ax, 2.52, -0.05), Vector3(0.60, 0.06, 1.65), mat)
		panel.rotation_degrees.x = 8.0

	# Glowing maize brazier (left) + Mazoe orange cooler box (center) + Econet recharge sign (right)
	_add_cylinder_mesh(stall, "MaizeBrazierDrum", Vector3(-0.92, 1.08, -0.10), 0.24, 0.28, steel_mat)
	_add_cylinder_mesh(stall, "MaizeBrazierEmbers", Vector3(-0.92, 1.22, -0.10), 0.20, 0.04, brazier_coal)
	_add_box_mesh(stall, "MazoeCoolerBox", Vector3(0.0, 1.12, 0.05), Vector3(0.62, 0.36, 0.40), awning_orange)
	_add_box_mesh(stall, "EconetSignBoard", Vector3(0.95, 1.26, -0.35), Vector3(0.68, 0.48, 0.05), econet_blue)

	if enable_kiosk_lights:
		var warm_light := OmniLight3D.new()
		warm_light.name = "VendorStallWarmLight"
		warm_light.position = Vector3(0.0, 2.25, -0.25)
		warm_light.light_color = Color(1.0, 0.80, 0.50)
		warm_light.light_energy = 1.9
		warm_light.omni_range = 6.0
		warm_light.shadow_enabled = false
		stall.add_child(warm_light)


func _build_streetwear_popup_kiosk(parent_node: Node3D, yaw_deg: float) -> void:
	var booth := Node3D.new()
	booth.name = "JoinaStreetwearPopUpMesh"
	booth.rotation_degrees.y = yaw_deg
	parent_node.add_child(booth)

	var obsidian_mat := _make_pbr_mat(Color(0.09, 0.10, 0.13), 0.32, 0.65)
	var brass_mat := _make_pbr_mat(Color(0.78, 0.62, 0.30), 0.24, 0.88)
	var concrete_mat := _make_pbr_mat(Color(0.24, 0.25, 0.28), 0.78, 0.05)

	# Sleek boutique plinth + matte-black steel showcase frame (3.8m wide x 2.75m tall)
	_add_box_mesh(booth, "BoutiquePlinth", Vector3(0.0, 0.14, 0.0), Vector3(3.80, 0.28, 1.45), concrete_mat)
	_add_box_mesh(booth, "BoutiqueBackWall", Vector3(0.0, 1.45, 0.58), Vector3(3.64, 2.40, 0.12), obsidian_mat)
	_add_box_mesh(booth, "BoutiqueHeaderBeam", Vector3(0.0, 2.70, 0.05), Vector3(3.84, 0.16, 1.20), obsidian_mat)
	_add_box_mesh(booth, "BoutiqueBrassAccent", Vector3(0.0, 2.61, -0.54), Vector3(3.76, 0.035, 0.05), brass_mat)
	_add_box_collider(booth, "BoutiqueCollider", Vector3(0.0, 1.35, 0.10), Vector3(3.84, 2.70, 1.45))

	for sx: float in [-1.84, 1.84]:
		_add_box_mesh(booth, "BoutiquePost_" + str(int(sx * 10)), Vector3(sx, 1.42, -0.45), Vector3(0.08, 2.56, 0.08), obsidian_mat)

	# Brass clothing rail + 6 streetwear garment swatches matching the 6 V5WardrobeSystem fits
	_add_box_mesh(booth, "GarmentRail", Vector3(0.0, 1.82, 0.12), Vector3(3.10, 0.035, 0.035), brass_mat)
	var swatch_colors: Array[Color] = [
		Color("#5C6B4B"), # Harare Olive Classic
		Color("#1C1F24"), # Midnight CBD
		Color("#C4AA84"), # Highveld Sand
		Color("#334C7A"), # Avondale Indigo
		Color("#B85639"), # Msasa Terracotta
		Color("#C7BDAD"), # Borrowdale Clean
	]
	for i: int in range(swatch_colors.size()):
		var gx: float = -1.25 + float(i) * 0.50
		var g_mat := _make_pbr_mat(swatch_colors[i], 0.84, 0.0)
		_add_box_mesh(booth, "GarmentDisplay_" + str(i), Vector3(gx, 1.32, 0.12), Vector3(0.32, 0.84, 0.12), g_mat)

	if enable_kiosk_lights:
		var spot := OmniLight3D.new()
		spot.name = "StreetwearBoutiqueLight"
		spot.position = Vector3(0.0, 2.42, -0.15)
		spot.light_color = Color(0.94, 0.96, 1.0)
		spot.light_energy = 2.0
		spot.omni_range = 6.5
		spot.shadow_enabled = false
		booth.add_child(spot)


func _build_shop_beacon_marker(parent_node: Node3D, shop_id: String, local_offset: Vector3, accent_col: Color) -> void:
	var marker_mat := StandardMaterial3D.new()
	marker_mat.albedo_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.85)
	marker_mat.emission_enabled = true
	marker_mat.emission = accent_col
	marker_mat.emission_energy_multiplier = 2.0
	marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var torus := TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.62
	torus.rings = 24
	torus.ring_segments = 10

	var ring := MeshInstance3D.new()
	ring.name = "ShopRing_" + shop_id
	ring.mesh = torus
	ring.position = Vector3(local_offset.x, 0.06, local_offset.z)
	ring.material_override = marker_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(ring)
	_marker_rings.append(ring)

	var prism := PrismMesh.new()
	prism.size = Vector3(0.28, 0.34, 0.28)
	var chevron := MeshInstance3D.new()
	chevron.name = "ShopChevron_" + shop_id
	chevron.mesh = prism
	chevron.position = Vector3(local_offset.x, 1.85, local_offset.z)
	chevron.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	chevron.material_override = marker_mat
	chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(chevron)
	_marker_chevrons.append(chevron)


func _animate_shop_markers(dt: float) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_sim_time * 3.0)
	for ring: MeshInstance3D in _marker_rings:
		if is_instance_valid(ring):
			var s: float = 0.94 + 0.10 * pulse
			ring.scale = Vector3(s, 1.0, s)
	for chev: MeshInstance3D in _marker_chevrons:
		if is_instance_valid(chev):
			chev.position.y = 1.85 + 0.16 * sin(_sim_time * 2.6)
			chev.rotate_y(dt * 1.6)


# =============================================================================
# PROXIMITY DETECTION & SPRINT SPEED BOOST
# =============================================================================

func _update_proximity_prompt() -> void:
	_nearest_shop_id = ""
	_nearest_shop_dist = INF

	if _is_menu_open or _player == null or not is_instance_valid(_player):
		if _prompt_panel != null:
			_prompt_panel.visible = false
		return

	if _is_player_busy_in_other_ui():
		if _prompt_panel != null:
			_prompt_panel.visible = false
		return

	var p_pos: Vector3 = _player.global_position if _player.is_inside_tree() else _player.position
	for shop: Dictionary in _shops:
		var s_pos: Vector3 = shop["position"] as Vector3
		var dx: float = p_pos.x - s_pos.x
		var dz: float = p_pos.z - s_pos.z
		var dist_xz: float = sqrt(dx * dx + dz * dz)
		var radius: float = float(shop.get("interact_radius", DEFAULT_INTERACT_RADIUS))
		if dist_xz <= radius and dist_xz < _nearest_shop_dist:
			_nearest_shop_dist = dist_xz
			_nearest_shop_id = str(shop["id"])

	if _prompt_panel == null:
		return

	if _nearest_shop_id.is_empty():
		_prompt_panel.visible = false
		return

	var nearest: Dictionary = _shops_by_id[_nearest_shop_id] as Dictionary
	var shop_name: String = str(nearest.get("name", "Harare Shop"))
	var district: String = str(nearest.get("district", "Harare CBD"))
	if _prompt_text_label != null:
		_prompt_text_label.text = "[F] Open %s" % shop_name
	if _prompt_sub_label != null:
		_prompt_sub_label.text = "%s  •  Wallet: $%d USD" % [district, get_wallet_usd()]
	_prompt_panel.visible = true


func _capture_base_sprint_speed() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var raw_speed: Variant = _player.get("sprint_speed")
	if typeof(raw_speed) == TYPE_FLOAT or typeof(raw_speed) == TYPE_INT:
		var spd: float = float(raw_speed)
		if spd > 0.5 and not _boost_active:
			_base_sprint_speed = spd


func _apply_sprint_boost(multiplier: float, duration_sec: float, source_name: String) -> void:
	if multiplier <= 1.0 or duration_sec <= 0.0:
		return
	if _base_sprint_speed <= 0.0:
		_capture_base_sprint_speed()
	if _base_sprint_speed <= 0.0:
		_base_sprint_speed = 6.2

	_boost_active = true
	_boost_multiplier = maxf(multiplier, _boost_multiplier if _boost_remaining > 0.0 else 1.0)
	_boost_duration = maxf(duration_sec, _boost_remaining)
	_boost_remaining = _boost_duration
	_boost_source_name = source_name

	if _player != null and is_instance_valid(_player):
		if _player.get("sprint_speed") != null:
			_player.set("sprint_speed", _base_sprint_speed * _boost_multiplier)

	_refresh_boost_hud()
	sprint_boost_started.emit(_boost_multiplier, _boost_duration, _boost_source_name)


func _tick_sprint_boost(dt: float) -> void:
	if not _boost_active:
		if _boost_hud_panel != null and _boost_hud_panel.visible:
			_boost_hud_panel.visible = false
		return

	_boost_remaining = maxf(0.0, _boost_remaining - dt)
	if _boost_remaining <= 0.0:
		_boost_active = false
		_boost_multiplier = 1.0
		_boost_duration = 0.0
		if _player != null and is_instance_valid(_player) and _base_sprint_speed > 0.0:
			if _player.get("sprint_speed") != null:
				_player.set("sprint_speed", _base_sprint_speed)
		if _boost_hud_panel != null:
			_boost_hud_panel.visible = false
		_show_warm_toast("Coffee Boost Wore Off", "Your sprint speed is back to normal — grab another pour at Harare Roast!", COLOR_TEXT_MUTED)
		sprint_boost_ended.emit()
		return

	_refresh_boost_hud()


func _refresh_boost_hud() -> void:
	if _boost_hud_panel == null:
		return
	_boost_hud_panel.visible = _boost_active
	if not _boost_active:
		return
	var pct: int = int(round((_boost_multiplier - 1.0) * 100.0))
	if _boost_hud_label != null:
		_boost_hud_label.text = "%s  •  +%d%% Sprint (%ds)" % [_boost_source_name, pct, int(ceil(_boost_remaining))]
	if _boost_hud_bar != null and _boost_duration > 0.0:
		_boost_hud_bar.max_value = _boost_duration
		_boost_hud_bar.value = _boost_remaining


# =============================================================================
# WALLET DEDUCTION & PURCHASE EXECUTION
# =============================================================================

func _deduct_wallet_usd(price_usd: int) -> bool:
	if price_usd <= 0:
		return true
	var current_bal: int = get_wallet_usd()
	if current_bal < price_usd:
		return false

	if _missions_manager != null and is_instance_valid(_missions_manager):
		if _missions_manager.has_method("spend_usd"):
			return bool(_missions_manager.call("spend_usd", price_usd))
		var new_bal: int = current_bal - price_usd
		_missions_manager.set("_wallet_usd", new_bal)
		if _missions_manager.has_signal("wallet_changed"):
			_missions_manager.emit_signal("wallet_changed", new_bal, -price_usd)
		if _missions_manager.has_method("_refresh_tracker_ui"):
			_missions_manager.call("_refresh_tracker_ui")
		if _missions_manager.has_method("_rebuild_journal_list"):
			if bool(_missions_manager.get("_is_journal_open")):
				_missions_manager.call("_rebuild_journal_list")
		return true

	_fallback_wallet_usd = current_bal - price_usd
	return true


func _on_purchase_item_pressed(shop_id: String, item: Dictionary) -> void:
	var item_id: String = str(item.get("id", ""))
	var item_name: String = str(item.get("name", "Item"))
	var price_usd: int = int(item.get("price_usd", 0))

	if not _deduct_wallet_usd(price_usd):
		if _menu_status_label != null:
			_menu_status_label.text = "Not enough $USD for %s ($%d). Complete Harare missions [J] to earn cash!" % [item_name, price_usd]
			_menu_status_label.add_theme_color_override("font_color", COLOR_RED_WARN)
		_show_warm_toast("Insufficient Funds", "You need $%d USD for %s. Check your Mission Journal [J]." % [price_usd, item_name], COLOR_RED_WARN)
		return

	_inventory[item_id] = int(_inventory.get(item_id, 0)) + 1

	var mult: float = float(item.get("boost_multiplier", 1.0))
	var dur: float = float(item.get("boost_duration", 0.0))
	if mult > 1.0 and dur > 0.0:
		_apply_sprint_boost(mult, dur, item_name)

	var rem_bal: int = get_wallet_usd()
	var toast_title: String = str(item.get("toast_title", item_name))
	var toast_body: String = str(item.get("toast_body", "Purchased %s for $%d USD." % [item_name, price_usd]))
	var shop_accent: Color = COLOR_AMBER_GOLD
	if _shops_by_id.has(shop_id):
		shop_accent = (_shops_by_id[shop_id] as Dictionary).get("accent_color", COLOR_AMBER_GOLD) as Color

	if _menu_status_label != null:
		_menu_status_label.text = "Purchased %s (-$%d USD) — %s" % [item_name, price_usd, toast_body]
		_menu_status_label.add_theme_color_override("font_color", COLOR_GREEN_CASH)

	_show_warm_toast(toast_title, toast_body, shop_accent)
	item_purchased.emit(shop_id, item_id, price_usd, rem_bal)

	# Refresh wallet pill & button states in open shop modal
	if _is_menu_open and _shops_by_id.has(shop_id):
		_populate_shop_menu(_shops_by_id[shop_id] as Dictionary, false)


func _on_wardrobe_outfit_pressed(outfit_idx: int, outfit_name: String, accent_col: Color) -> void:
	if _wardrobe != null and is_instance_valid(_wardrobe):
		if _wardrobe.has_method("apply_outfit"):
			_wardrobe.call("apply_outfit", outfit_idx, true, true)
	if _menu_status_label != null:
		_menu_status_label.text = "Equipped \"%s\" — looking sharp on Joina Plaza!" % outfit_name
		_menu_status_label.add_theme_color_override("font_color", COLOR_TEAL_ACCENT)
	_show_warm_toast("Joina Streetwear Pop-Up", "Switched fit to %s." % outfit_name, accent_col)
	outfit_selected.emit(outfit_idx, outfit_name)

	if _is_menu_open and _shops_by_id.has("joina_streetwear_popup"):
		_populate_shop_menu(_shops_by_id["joina_streetwear_popup"] as Dictionary, false)


# =============================================================================
# DARK-GLASS SHOP UI, PROXIMITY PROMPT & WARM TOASTS
# =============================================================================

func _build_ui() -> void:
	if _ui_layer != null and is_instance_valid(_ui_layer):
		return

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "HarareShopsUILayer"
	_ui_layer.layer = UI_LAYER_INDEX
	add_child(_ui_layer)

	# 1. Bottom-Center [F] Proximity Prompt Pill (clear of [E] NPC prompt)
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "ShopProximityPrompt"
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -210.0
	_prompt_panel.offset_right = 210.0
	_prompt_panel.offset_top = -132.0
	_prompt_panel.offset_bottom = -74.0
	_prompt_panel.visible = false
	_prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_DARK, COLOR_AMBER_BORDER, 12, 16, 10))
	_ui_layer.add_child(_prompt_panel)

	var prompt_hbox := HBoxContainer.new()
	prompt_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_hbox.add_theme_constant_override("separation", 12)
	_prompt_panel.add_child(prompt_hbox)

	var key_badge := PanelContainer.new()
	key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_badge.add_theme_stylebox_override("panel", _make_panel_style(COLOR_AMBER_SOFT, COLOR_AMBER_GOLD, 6, 10, 4))
	prompt_hbox.add_child(key_badge)

	_prompt_key_label = Label.new()
	_prompt_key_label.text = "F"
	_prompt_key_label.add_theme_font_size_override("font_size", 16)
	_prompt_key_label.add_theme_color_override("font_color", COLOR_AMBER_WARM)
	key_badge.add_child(_prompt_key_label)

	var prompt_vbox := VBoxContainer.new()
	prompt_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_vbox.add_theme_constant_override("separation", 2)
	prompt_hbox.add_child(prompt_vbox)

	_prompt_text_label = Label.new()
	_prompt_text_label.text = "[F] Open Harare Roast Coffee Bar"
	_prompt_text_label.add_theme_font_size_override("font_size", 15)
	_prompt_text_label.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	prompt_vbox.add_child(_prompt_text_label)

	_prompt_sub_label = Label.new()
	_prompt_sub_label.text = "Joina City North Entrance Plaza"
	_prompt_sub_label.add_theme_font_size_override("font_size", 12)
	_prompt_sub_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	prompt_vbox.add_child(_prompt_sub_label)

	# 2. Top-Right Active Coffee / Sprint Boost Pill
	_boost_hud_panel = PanelContainer.new()
	_boost_hud_panel.name = "CoffeeBoostHUD"
	_boost_hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boost_hud_panel.anchor_left = 1.0
	_boost_hud_panel.anchor_right = 1.0
	_boost_hud_panel.anchor_top = 0.0
	_boost_hud_panel.anchor_bottom = 0.0
	_boost_hud_panel.offset_left = -310.0
	_boost_hud_panel.offset_right = -22.0
	_boost_hud_panel.offset_top = 22.0
	_boost_hud_panel.offset_bottom = 76.0
	_boost_hud_panel.visible = false
	_boost_hud_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_DARK, COLOR_COFFEE_CREMA, 10, 12, 8))
	_ui_layer.add_child(_boost_hud_panel)

	var boost_vbox := VBoxContainer.new()
	boost_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boost_vbox.add_theme_constant_override("separation", 5)
	_boost_hud_panel.add_child(boost_vbox)

	_boost_hud_label = Label.new()
	_boost_hud_label.text = "Harare Roast  •  +28% Sprint (45s)"
	_boost_hud_label.add_theme_font_size_override("font_size", 13)
	_boost_hud_label.add_theme_color_override("font_color", COLOR_AMBER_WARM)
	boost_vbox.add_child(_boost_hud_label)

	_boost_hud_bar = ProgressBar.new()
	_boost_hud_bar.show_percentage = false
	_boost_hud_bar.custom_minimum_size = Vector2(0.0, 6.0)
	_boost_hud_bar.max_value = 60.0
	_boost_hud_bar.value = 60.0
	boost_vbox.add_child(_boost_hud_bar)

	# 3. Sleek Dark-Glass Purchase / Wardrobe Modal Overlay
	_menu_scrim = ColorRect.new()
	_menu_scrim.name = "ShopModalScrim"
	_menu_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_scrim.color = COLOR_SCRIM
	_menu_scrim.visible = false
	_ui_layer.add_child(_menu_scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_scrim.add_child(center)

	_menu_panel = PanelContainer.new()
	_menu_panel.name = "ShopModalPanel"
	_menu_panel.custom_minimum_size = Vector2(620.0, 0.0)
	_menu_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_DARK, COLOR_AMBER_BORDER, 16, 24, 20))
	center.add_child(_menu_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	_menu_panel.add_child(root_vbox)

	# Header Row: Kicker + Title on left, Wallet Pill + Close Button on right
	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header_hbox)

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.add_theme_constant_override("separation", 3)
	header_hbox.add_child(title_vbox)

	_menu_kicker_label = Label.new()
	_menu_kicker_label.text = "HARARE CBD VENDOR"
	_menu_kicker_label.add_theme_font_size_override("font_size", 11)
	_menu_kicker_label.add_theme_color_override("font_color", COLOR_AMBER_GOLD)
	title_vbox.add_child(_menu_kicker_label)

	_menu_title_label = Label.new()
	_menu_title_label.text = "Harare Roast Coffee Bar"
	_menu_title_label.add_theme_font_size_override("font_size", 24)
	_menu_title_label.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	title_vbox.add_child(_menu_title_label)

	var right_header := HBoxContainer.new()
	right_header.add_theme_constant_override("separation", 10)
	right_header.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header_hbox.add_child(right_header)

	var wallet_pill := PanelContainer.new()
	wallet_pill.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GREEN_SOFT, COLOR_GREEN_CASH, 8, 12, 6))
	right_header.add_child(wallet_pill)

	_menu_wallet_label = Label.new()
	_menu_wallet_label.text = "$0 USD"
	_menu_wallet_label.add_theme_font_size_override("font_size", 15)
	_menu_wallet_label.add_theme_color_override("font_color", COLOR_GREEN_CASH)
	wallet_pill.add_child(_menu_wallet_label)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.custom_minimum_size = Vector2(96.0, 34.0)
	close_btn.pressed.connect(close_shop)
	right_header.add_child(close_btn)

	_menu_subtitle_label = Label.new()
	_menu_subtitle_label.text = ""
	_menu_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_subtitle_label.add_theme_font_size_override("font_size", 13)
	_menu_subtitle_label.add_theme_color_override("font_color", COLOR_TEXT_WARM)
	root_vbox.add_child(_menu_subtitle_label)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(1.0, 1.0, 1.0, 0.12)
	root_vbox.add_child(divider)

	# Dynamic Items Container
	_menu_items_vbox = VBoxContainer.new()
	_menu_items_vbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(_menu_items_vbox)

	# Footer status line
	_menu_status_label = Label.new()
	_menu_status_label.text = "Press [F] or [Esc] to return to Harare CBD."
	_menu_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_status_label.add_theme_font_size_override("font_size", 12)
	_menu_status_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	root_vbox.add_child(_menu_status_label)


func _populate_shop_menu(shop: Dictionary, reset_status: bool = true) -> void:
	if _menu_items_vbox == null:
		return

	var shop_id: String = str(shop.get("id", ""))
	var accent: Color = shop.get("accent_color", COLOR_AMBER_GOLD) as Color
	var mode: String = str(shop.get("mode", "purchase"))
	var wallet_bal: int = get_wallet_usd()

	if _menu_panel != null:
		_menu_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_DARK, Color(accent.r, accent.g, accent.b, 0.72), 16, 24, 20))
	if _menu_kicker_label != null:
		_menu_kicker_label.text = str(shop.get("kicker", "HARARE CBD"))
		_menu_kicker_label.add_theme_color_override("font_color", accent)
	if _menu_title_label != null:
		_menu_title_label.text = str(shop.get("name", "Harare Shop"))
	if _menu_subtitle_label != null:
		_menu_subtitle_label.text = str(shop.get("subtitle", ""))
	if _menu_wallet_label != null:
		_menu_wallet_label.text = "$%d USD" % wallet_bal
	if reset_status and _menu_status_label != null:
		_menu_status_label.text = "Select an item below • Press [F] or [Esc] to close."
		_menu_status_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)

	for ch: Node in _menu_items_vbox.get_children():
		ch.queue_free()

	if mode == "wardrobe":
		_build_wardrobe_rows()
		return

	var items: Array = shop.get("items", []) as Array
	for item_v: Variant in items:
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v as Dictionary
		var item_id: String = str(item.get("id", ""))
		var item_name: String = str(item.get("name", "Item"))
		var price_usd: int = int(item.get("price_usd", 0))
		var desc: String = str(item.get("description", ""))
		var effect_tag: String = str(item.get("effect_tag", ""))
		var owned_cnt: int = int(_inventory.get(item_id, 0))
		var can_afford: bool = wallet_bal >= price_usd

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_CARD, Color(1.0, 1.0, 1.0, 0.14), 10, 14, 12))
		_menu_items_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 4)
		row.add_child(info_vbox)

		var top_line := HBoxContainer.new()
		top_line.add_theme_constant_override("separation", 8)
		info_vbox.add_child(top_line)

		var name_lbl := Label.new()
		name_lbl.text = item_name
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
		top_line.add_child(name_lbl)

		if not effect_tag.is_empty():
			var tag_pill := PanelContainer.new()
			tag_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(accent.r, accent.g, accent.b, 0.18), accent, 5, 8, 2))
			top_line.add_child(tag_pill)
			var tag_lbl := Label.new()
			tag_lbl.text = effect_tag
			tag_lbl.add_theme_font_size_override("font_size", 11)
			tag_lbl.add_theme_color_override("font_color", accent.lightened(0.18))
			tag_pill.add_child(tag_lbl)

		if owned_cnt > 0:
			var owned_lbl := Label.new()
			owned_lbl.text = "(Bought x%d)" % owned_cnt
			owned_lbl.add_theme_font_size_override("font_size", 11)
			owned_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
			top_line.add_child(owned_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = desc
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		info_vbox.add_child(desc_lbl)

		var buy_btn := Button.new()
		buy_btn.text = "Buy  $%d" % price_usd
		buy_btn.custom_minimum_size = Vector2(108.0, 42.0)
		buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy_btn.add_theme_font_size_override("font_size", 14)
		if can_afford:
			buy_btn.add_theme_color_override("font_color", COLOR_GREEN_CASH)
		else:
			buy_btn.add_theme_color_override("font_color", COLOR_RED_WARN)
		var captured_item: Dictionary = item.duplicate(true)
		buy_btn.pressed.connect(func() -> void: _on_purchase_item_pressed(shop_id, captured_item))
		row.add_child(buy_btn)


func _build_wardrobe_rows() -> void:
	var current_idx: int = -1
	var outfits_list: Array[Dictionary] = []

	if _wardrobe != null and is_instance_valid(_wardrobe):
		if _wardrobe.has_method("get_current_outfit_index"):
			current_idx = int(_wardrobe.call("get_current_outfit_index"))
		var raw_outfits: Variant = _wardrobe.get("OUTFITS")
		if raw_outfits is Array and not (raw_outfits as Array).is_empty():
			for entry_v: Variant in (raw_outfits as Array):
				if entry_v is Dictionary:
					outfits_list.append(entry_v as Dictionary)

	if outfits_list.is_empty():
		outfits_list = FALLBACK_OUTFITS.duplicate(true)

	for idx: int in range(outfits_list.size()):
		var entry: Dictionary = outfits_list[idx]
		var outfit_name: String = str(entry.get("name", "Streetwear Fit %d" % (idx + 1)))
		var accent_hex: String = str(entry.get("accent_hex", "#5C6B4B"))
		var accent_col := Color(accent_hex)
		var tagline: String = str(entry.get("tagline", OUTFIT_TAGLINES.get(outfit_name, "Curated Harare CBD streetwear colorway.")))
		var is_equipped: bool = (idx == current_idx)

		var border_col: Color = COLOR_TEAL_ACCENT if is_equipped else Color(1.0, 1.0, 1.0, 0.14)
		var bg_col: Color = COLOR_GLASS_CARD_HOVER if is_equipped else COLOR_GLASS_CARD

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_style(bg_col, border_col, 10, 14, 10))
		_menu_items_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(18.0, 36.0)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = accent_col
		row.add_child(swatch)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 2)
		row.add_child(info_vbox)

		var title_lbl := Label.new()
		title_lbl.text = "%d. %s" % [idx + 1, outfit_name]
		title_lbl.add_theme_font_size_override("font_size", 15)
		title_lbl.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
		info_vbox.add_child(title_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = tagline
		sub_lbl.add_theme_font_size_override("font_size", 12)
		sub_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		info_vbox.add_child(sub_lbl)

		var equip_btn := Button.new()
		equip_btn.text = "Wearing" if is_equipped else "Preview / Equip"
		equip_btn.disabled = is_equipped
		equip_btn.custom_minimum_size = Vector2(132.0, 36.0)
		equip_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var captured_idx: int = idx
		var captured_name: String = outfit_name
		var captured_col: Color = accent_col
		equip_btn.pressed.connect(func() -> void: _on_wardrobe_outfit_pressed(captured_idx, captured_name, captured_col))
		row.add_child(equip_btn)


func _build_toast_ui() -> void:
	if _toast_layer != null and is_instance_valid(_toast_layer):
		return

	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "HarareShopsToastLayer"
	_toast_layer.layer = TOAST_LAYER_INDEX
	add_child(_toast_layer)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "ShopNotificationToast"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -240.0
	_toast_panel.offset_right = 240.0
	_toast_panel.offset_top = 86.0
	_toast_panel.offset_bottom = 152.0
	_toast_panel.visible = false
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)

	_toast_style = _make_panel_style(COLOR_GLASS_DARK, COLOR_AMBER_GOLD, 12, 16, 10)
	_toast_panel.add_theme_stylebox_override("panel", _toast_style)
	_toast_layer.add_child(_toast_panel)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 12)
	_toast_panel.add_child(hbox)

	_toast_accent_bar = ColorRect.new()
	_toast_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_accent_bar.custom_minimum_size = Vector2(5.0, 38.0)
	_toast_accent_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_toast_accent_bar.color = COLOR_AMBER_GOLD
	hbox.add_child(_toast_accent_bar)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	_toast_title_label = Label.new()
	_toast_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_title_label.text = "Harare Roast Coffee Bar"
	_toast_title_label.add_theme_font_size_override("font_size", 14)
	_toast_title_label.add_theme_color_override("font_color", COLOR_AMBER_WARM)
	vbox.add_child(_toast_title_label)

	_toast_body_label = Label.new()
	_toast_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_body_label.text = ""
	_toast_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_body_label.add_theme_font_size_override("font_size", 12)
	_toast_body_label.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	vbox.add_child(_toast_body_label)


func _show_warm_toast(title_text: String, body_text: String, accent_col: Color = COLOR_AMBER_GOLD) -> void:
	_build_toast_ui()
	if _toast_panel == null:
		return

	if _toast_title_label != null:
		_toast_title_label.text = title_text
		_toast_title_label.add_theme_color_override("font_color", accent_col.lightened(0.20))
	if _toast_body_label != null:
		_toast_body_label.text = body_text
	if _toast_accent_bar != null:
		_toast_accent_bar.color = accent_col
	if _toast_style != null:
		_toast_style.border_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.80)

	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
		_toast_tween = null

	_toast_panel.visible = true
	if not is_inside_tree():
		_toast_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
		return

	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, TOAST_FADE_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(TOAST_HOLD_SECONDS)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, TOAST_FADE_OUT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(func() -> void:
		if _toast_panel != null and is_instance_valid(_toast_panel):
			_toast_panel.visible = false
	)


# =============================================================================
# HELPERS (SCENE AUTO-BIND, INPUT LOCK, PBR MESH & STYLEBOX BUILDERS)
# =============================================================================

func _try_auto_bind_scene_nodes() -> void:
	if not is_inside_tree():
		return
	var root: Node = get_tree().current_scene
	if root == null:
		root = get_tree().root

	if _player == null or not is_instance_valid(_player):
		var players: Array[Node] = get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node3D:
			_player = players[0] as Node3D
			_capture_base_sprint_speed()
		else:
			var found_p: Node = root.find_child("V5PlayerController", true, false)
			if found_p is Node3D:
				_player = found_p as Node3D
				_capture_base_sprint_speed()

	if _missions_manager == null or not is_instance_valid(_missions_manager):
		var found_m: Node = root.find_child("V5HarareMissions", true, false)
		if found_m != null:
			_missions_manager = found_m

	if _wardrobe == null or not is_instance_valid(_wardrobe):
		var found_w: Node = root.find_child("V5WardrobeSystem", true, false)
		if found_w != null:
			_wardrobe = found_w


func _is_player_busy_in_other_ui() -> bool:
	if _player != null and is_instance_valid(_player):
		if _player.has_method("is_input_locked") and bool(_player.call("is_input_locked")):
			return true
		if _player.has_method("is_driving") and bool(_player.call("is_driving")):
			return true
	return false


func _set_player_input_locked(locked: bool) -> void:
	if _player != null and is_instance_valid(_player) and _player.has_method("set_input_locked"):
		_player.call("set_input_locked", locked)
		return
	if DisplayServer.get_name() != "headless":
		if locked:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(_previous_mouse_mode)


func _sample_ground_y(x: float, z: float) -> float:
	if _ground_height_fn.is_valid():
		return float(_ground_height_fn.call(x, z))
	return 0.0


func _make_pbr_mat(albedo: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = rough
	mat.metallic = metal
	return mat


func _make_panel_style(bg_col: Color, border_col: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0.0, 4.0)
	return sb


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


func _add_box_collider(parent_node: Node3D, col_name: String, center_pos: Vector3, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = col_name
	body.position = center_pos
	var col := CollisionShape3D.new()
	col.name = "Shape"
	var box := BoxShape3D.new()
	box.size = box_size
	col.shape = box
	body.add_child(col)
	parent_node.add_child(body)
	return body

class_name V5JoinaEconetShop
extends Node3D
## =============================================================================
## No Way Home (V5) — Joina City Econet Tech Shop (Placement, NPCs & Store UI)
## -----------------------------------------------------------------------------
## Wave 6 Agent 3 — Places the walkable Joina City Econet Tech Shop inside the
## NW Entrance bay (Julius Nyerere Way / Jason Moyo Ave corner, facing the
## Centenary Footbridge entrance corridor & clear of all columns, stairs, and
## storefronts), staffs it with Zimbabwean Econet attendants & browsing
## customers, mounts warm interior lighting, and drives the interactive
## [F] Econet Tech Shop + EcoCash balance menu.
##
## Exact Joina City V2 Coordinate Grounding (from JoinaCityV2Loader):
##   - Joina City World Origin  : Vector3(-519.20, 0.0, 289.00)
##   - Ground Floor Elevation   : Y = 0.0 (LEVEL_GROUND_Y)
##   - NW Entrance Doorway      : Local (-34.0, 0.0, -8.0) -> World (-553.20, 0.0, 281.00)
##                                (West Wall open doorway Z in [-12, -4], facing
##                                 Centenary Footbridge on Julius Nyerere Way)
##   - Underground Parking Ramp : Local X=29.5, Z=25..5 -> World (-489.70, -0.1..-4.2, 314..294)
##   - Econet Shop Center       : Local (-29.20, 0.0, -16.00) -> World (-548.40, 0.0, 273.00)
##                                Facing +Z directly into the NW Entrance corridor.
##                                Clears Storefront_Edgars (Z <= -20.28),
##                                GA_Entrance_Vestibules (Z in [-12,-10]),
##                                West Wall (X = -34.0), and columns (X >= -24.0).
##   - Shop Entrance Position   : Local (-29.20, 0.0, -11.40) -> World (-548.40, 0.0, 277.60)
##                                (1.6m outside the 3.0m open glass doorway)
## =============================================================================

signal shop_opened()
signal shop_closed()
signal item_purchased(item_id: String, item_name: String, price_usd: int, remaining_wallet_usd: int)
signal ecocash_balance_checked(balance_usd: int)

# -----------------------------------------------------------------------------
# Exact Joina City NW Entrance Placement Constants (Godot World Space)
# -----------------------------------------------------------------------------
const JOINA_WORLD_ORIGIN: Vector3 = Vector3(-519.20, 0.0, 289.00)
const GROUND_FLOOR_Y: float = 0.0
## Top surface of Floor_Marbled_Tile_Slab inside joina_econet_tech_shop.glb (exact foot grounding).
const FLOOR_SURFACE_Y: float = 0.02

## Local offset inside Joina City NW concourse bay (12.02m x 10.18m GLB:
## X in [-33.81, -21.79] inside West Wall -34.0; Z in [-20.10, -9.92] clear of Edgars -20.28,
## opening directly into NW Entrance corridor Z in [-12, -4]).
const SHOP_LOCAL_IN_JOINA: Vector3 = Vector3(-27.80, 0.0, -15.10)
## World placement of the Econet Tech Shop root.
const SHOP_WORLD_POS: Vector3 = Vector3(-547.00, 0.0, 273.90)
## Yaw in radians (0.0 = front glass facade & 3.0m open sliding doorway facing +Z into NW corridor).
const SHOP_YAW_RAD: float = 0.0

## Exact GLB shop footprint (12.02m W x 3.807m H x 10.18m D, auto-verified from loaded AABB).
const DEFAULT_SHOP_WIDTH: float = 12.02
const DEFAULT_SHOP_DEPTH: float = 10.18
const DEFAULT_SHOP_HEIGHT: float = 3.81
const DOORWAY_OPEN_WIDTH: float = 3.0
const WALL_THICKNESS: float = 0.20

## Entrance position in shop-local space (1.4m outside the +Z open glass doorway at Z = +5.0).
const SHOP_ENTRANCE_LOCAL_OFFSET: Vector3 = Vector3(0.0, 0.0, 6.40)
## Entrance position in world space (used by Mission 1 Cutscene).
const SHOP_ENTRANCE_WORLD_POS: Vector3 = Vector3(-547.00, 0.0, 280.30)

# -----------------------------------------------------------------------------
# Asset Paths
# -----------------------------------------------------------------------------
const ECONET_SHOP_GLB_PATH: String = "res://assets/blender/joina_city/joina_econet_tech_shop.glb"
const NPC_VARIANT_SHADER_PATH: String = "res://assets/shaders/npc_variant_pbr.gdshader"
const ARP_ANIMATOR_PATH: String = "res://scripts/v5/v5_arp_character_animator.gd"

# -----------------------------------------------------------------------------
# Econet Store Catalog
# -----------------------------------------------------------------------------
const STORE_ITEMS: Array[Dictionary] = [
	{
		"id": "harare_5g_smartphone",
		"name": "5G Harare Smartphone",
		"price_usd": 180,
		"tag": "FLAGSHIP 5G",
		"description": "Dual-SIM 5G handset unlocked for Econet Harare CBD towers with EcoCash & GPS.",
		"toast_body": "5G Harare Smartphone activated on Econet 5G! Ready for Harare CBD missions.",
	},
	{
		"id": "econet_5g_sim_bundle",
		"name": "Econet 5G SIM & Data Bundle",
		"price_usd": 10,
		"tag": "5G DATA + VOICE",
		"description": "Pre-registered Econet 5G SIM card with 15GB high-speed Harare data & Buddy minutes.",
		"toast_body": "Econet 5G SIM registered — 15GB 5G data bundle & Buddy voice live!",
	},
	{
		"id": "fast_charge_power_bank",
		"name": "Fast-Charge Power Bank",
		"price_usd": 25,
		"tag": "20,000mAh PD",
		"description": "20,000mAh USB-C PD power bank built for long Harare CBD days and load-shedding.",
		"toast_body": "Fast-Charge Power Bank packed — never lose comms during Harare load-shedding!",
	},
]

# -----------------------------------------------------------------------------
# Zimbabwean Econet Staff & Customer Roster
# -----------------------------------------------------------------------------
const SHOP_NPCS: Array[Dictionary] = [
	{
		"id": "econet_attendant_tatenda",
		"name": "Tatenda Moyo",
		"role": "attendant",
		"glb": "res://assets/characters/protagonist_streetwear.glb",
		"use_arp_animator": true,
		"attire_mode": "econet_staff_male",
		"local_pos": Vector3(-1.35, FLOOR_SURFACE_Y, -3.92), # Behind white/red Econet counter Bay 2 (Z in [-4.37, -3.47])
		"yaw_rad": 0.05,
		"skin_rgb": Vector3(0.24, 0.14, 0.09), # Rich Mahogany
		"melanin_strength": 0.94,
		"cloth_hue_shift": 0.0,
		"cloth_sat_scale": 1.25,
		"cloth_val_scale": 0.95,
		"cloth_tint": Vector3(0.06, 0.30, 0.90), # Econet Royal Blue uniform
		"cloth_tint_mix": 0.48,
		"phase": 0.4,
	},
	{
		"id": "econet_attendant_rumbidzai",
		"name": "Rumbidzai Chikwanda",
		"role": "attendant",
		"glb": "res://assets/characters/aria_blake.glb",
		"use_arp_animator": true,
		"attire_mode": "econet_staff_female",
		"local_pos": Vector3(1.10, FLOOR_SURFACE_Y, -3.92), # Behind white/red Econet counter Bay 3 (Z in [-4.37, -3.47])
		"yaw_rad": -0.06,
		"skin_rgb": Vector3(0.20, 0.12, 0.08), # Deep Espresso
		"melanin_strength": 0.96,
		"cloth_hue_shift": 0.0,
		"cloth_sat_scale": 1.25,
		"cloth_val_scale": 0.94,
		"cloth_tint": Vector3(0.05, 0.28, 0.88), # Econet Royal Blue blouse + Crimson Red accent
		"cloth_tint_mix": 0.48,
		"phase": 2.1,
	},
	{
		"id": "econet_customer_kudzai",
		"name": "Kudzai Ndlovu",
		"role": "customer",
		"glb": "res://assets/characters/npcs/npc_office_07.glb",
		"use_arp_animator": false,
		"attire_mode": "shader_variant",
		"local_pos": Vector3(0.25, FLOOR_SURFACE_Y, 2.10),
		"yaw_rad": PI * 0.5 - 0.12, # Standing in open aisle facing Island_1 smartphone display
		"skin_rgb": Vector3(0.22, 0.13, 0.09), # Warm Ebony
		"melanin_strength": 0.96,
		"cloth_hue_shift": 0.0,
		"cloth_sat_scale": 1.05,
		"cloth_val_scale": 0.90,
		"cloth_tint": Vector3(0.84, 0.86, 0.90),
		"cloth_tint_mix": 0.14,
		"phase": 3.1,
	},
	{
		"id": "econet_customer_chipo",
		"name": "Chipo Mutasa",
		"role": "customer",
		"glb": "res://assets/characters/npcs/npc_office_09.glb",
		"use_arp_animator": false,
		"attire_mode": "shader_variant",
		"local_pos": Vector3(2.15, FLOOR_SURFACE_Y, 0.65),
		"yaw_rad": PI + 0.08, # Standing in clear walkway between Island_1 & Island_2
		"skin_rgb": Vector3(0.29, 0.17, 0.11), # Rich Mahogany
		"melanin_strength": 0.95,
		"cloth_hue_shift": 0.0,
		"cloth_sat_scale": 1.08,
		"cloth_val_scale": 0.92,
		"cloth_tint": Vector3(0.92, 0.74, 0.60),
		"cloth_tint_mix": 0.14,
		"phase": 4.4,
	},
]

# -----------------------------------------------------------------------------
# Visual Palette (Econet Royal Blue & Red + No Way Home V5 Dark-Glass Theme)
# -----------------------------------------------------------------------------
const UI_LAYER_INDEX: int = 35
const TOAST_LAYER_INDEX: int = 97
const TOAST_HOLD_SECONDS: float = 3.4
const TOAST_FADE_IN: float = 0.18
const TOAST_FADE_OUT: float = 0.30

const COLOR_SCRIM := Color(0.02, 0.04, 0.08, 0.74)
const COLOR_GLASS_DARK := Color(0.04, 0.07, 0.13, 0.95)
const COLOR_GLASS_CARD := Color(0.07, 0.11, 0.20, 0.93)
const COLOR_ECONET_BLUE := Color(0.11, 0.45, 0.96, 1.0)
const COLOR_ECONET_BLUE_BRIGHT := Color(0.36, 0.68, 1.0, 1.0)
const COLOR_ECONET_BLUE_SOFT := Color(0.11, 0.45, 0.96, 0.22)
const COLOR_ECONET_RED := Color(0.92, 0.18, 0.28, 1.0)
const COLOR_ECOCASH_GREEN := Color(0.24, 0.86, 0.50, 1.0)
const COLOR_ECOCASH_SOFT := Color(0.16, 0.68, 0.38, 0.22)
const COLOR_RED_WARN := Color(0.95, 0.40, 0.36, 1.0)
const COLOR_TEXT_MAIN := Color(0.96, 0.97, 0.99, 1.0)
const COLOR_TEXT_WARM := Color(0.88, 0.92, 0.98, 0.95)
const COLOR_TEXT_MUTED := Color(0.64, 0.72, 0.84, 1.0)

@export var auto_setup_on_ready: bool = false
@export var fallback_starting_wallet_usd: int = 50
@export var collision_layer_bits: int = 1
@export var collision_mask_bits: int = 1

# -----------------------------------------------------------------------------
# Runtime State & References
# -----------------------------------------------------------------------------
var _player: Node3D = null
var _missions_manager: Node = null
var _initialized: bool = false
var _fallback_wallet_usd: int = 50
var _inventory: Dictionary = {} # item_id -> count
var _ecocash_checks: int = 0

var _is_player_inside: bool = false
var _is_menu_open: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _auto_discover_timer: float = 0.0
var _sim_time: float = 0.0

# Effective shop dimensions (updated from loaded GLB AABB if present)
var _shop_width: float = DEFAULT_SHOP_WIDTH
var _shop_depth: float = DEFAULT_SHOP_DEPTH
var _shop_height: float = DEFAULT_SHOP_HEIGHT

# Scene Containers
var _model_root: Node3D = null
var _collision_root: Node3D = null
var _lights_root: Node3D = null
var _npcs_root: Node3D = null

var _glb_loaded: bool = false
var _collision_count: int = 0
var _light_count: int = 0
var _spawned_npcs: Array[Dictionary] = []

var _variant_shader: Shader = null
var _white_tex: ImageTexture = null

# UI Nodes
var _ui_layer: CanvasLayer = null
var _prompt_panel: PanelContainer = null
var _menu_scrim: ColorRect = null
var _menu_panel: PanelContainer = null
var _menu_wallet_label: Label = null
var _menu_items_vbox: VBoxContainer = null
var _menu_status_label: Label = null

# Notification Toast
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
	name = "V5JoinaEconetShop"
	if auto_setup_on_ready and not _initialized:
		setup(_player, _missions_manager)


func setup(p_player: Node3D, p_missions_manager: Node = null) -> void:
	_initialized = true
	_fallback_wallet_usd = maxi(_fallback_wallet_usd, fallback_starting_wallet_usd)

	if p_player != null and is_instance_valid(p_player):
		_player = p_player
	if p_missions_manager != null and is_instance_valid(p_missions_manager):
		_missions_manager = p_missions_manager

	# Place shop at exact Joina City NW Entrance bay, flush on Ground Floor Y = 0.0
	position = SHOP_WORLD_POS
	rotation = Vector3(0.0, SHOP_YAW_RAD, 0.0)
	scale = Vector3.ONE

	_ensure_containers()
	_preload_npc_shader()
	_load_econet_shop_glb()
	_build_shop_collision()
	_build_interior_lights()
	_spawn_shop_npcs()
	_build_ui()
	_build_toast_ui()

	if _player == null or _missions_manager == null:
		_try_auto_bind_scene_nodes()


## Returns the world-space position right outside the 3.0m open glass doorway
## (used by the Mission 1 Cutscene and navigation waypoints).
func get_shop_entrance_position() -> Vector3:
	if is_inside_tree():
		return to_global(SHOP_ENTRANCE_LOCAL_OFFSET)
	return SHOP_ENTRANCE_WORLD_POS


func get_shop_world_position() -> Vector3:
	return global_position if is_inside_tree() else SHOP_WORLD_POS


func is_shop_open() -> bool:
	return _is_menu_open


func is_player_inside_shop() -> bool:
	return _is_player_inside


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


func has_item(item_id: String) -> bool:
	return int(_inventory.get(item_id, 0)) > 0


func get_shop_summary() -> Dictionary:
	return {
		"world_position": get_shop_world_position(),
		"entrance_position": get_shop_entrance_position(),
		"joina_local_position": SHOP_LOCAL_IN_JOINA,
		"glb_loaded": _glb_loaded,
		"shop_dimensions": Vector3(_shop_width, _shop_height, _shop_depth),
		"doorway_open_width": DOORWAY_OPEN_WIDTH,
		"collision_shapes": _collision_count,
		"interior_lights": _light_count,
		"npcs_spawned": _spawned_npcs.size(),
		"wallet_usd": get_wallet_usd(),
	}


func open_shop() -> void:
	if _is_menu_open:
		return
	_is_menu_open = true
	_previous_mouse_mode = Input.get_mouse_mode()
	_set_player_input_locked(true)

	if _prompt_panel != null:
		_prompt_panel.visible = false

	_populate_store_menu(true)
	if _menu_scrim != null:
		_menu_scrim.visible = true
	_set_attendants_talking(true)

	shop_opened.emit()


func close_shop() -> void:
	if not _is_menu_open:
		return
	_is_menu_open = false

	if _menu_scrim != null:
		_menu_scrim.visible = false
	_set_attendants_talking(false)
	_set_player_input_locked(false)
	shop_closed.emit()


func _process(delta: float) -> void:
	if not _initialized:
		return
	var dt: float = clampf(delta, 0.0, 0.1)
	_sim_time += dt

	if _player == null or not is_instance_valid(_player) or _missions_manager == null or not is_instance_valid(_missions_manager):
		_auto_discover_timer += dt
		if _auto_discover_timer >= 0.8:
			_auto_discover_timer = 0.0
			_try_auto_bind_scene_nodes()

	_animate_shop_npcs(dt)
	_update_interior_proximity()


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

	if kev.keycode == KEY_F and _is_player_inside:
		if _is_player_busy_in_other_ui():
			return
		open_shop()
		if vp != null:
			vp.set_input_as_handled()


# =============================================================================
# 1. GLB LOADING, FLOOR GROUNDING & MATERIAL TUNING
# =============================================================================

func _load_econet_shop_glb() -> void:
	_clear_children(_model_root)
	_glb_loaded = false
	_shop_width = DEFAULT_SHOP_WIDTH
	_shop_depth = DEFAULT_SHOP_DEPTH
	_shop_height = DEFAULT_SHOP_HEIGHT

	var inst: Node3D = _load_glb_safe(ECONET_SHOP_GLB_PATH)
	if inst == null:
		push_warning("[V5JoinaEconetShop] Shop GLB not yet on disk: " + ECONET_SHOP_GLB_PATH)
		return

	inst.name = "JoinaEconetTechShopMesh"
	inst.position = Vector3.ZERO
	inst.rotation = Vector3.ZERO
	inst.scale = Vector3.ONE
	_model_root.add_child(inst)

	# Auto-ground to exact Ground Floor Y = 0.0 using measured mesh AABB
	var aabb: AABB = _compute_hierarchy_aabb(inst)
	if aabb.size.length_squared() > 0.01:
		var y_shift: float = GROUND_FLOOR_Y - aabb.position.y
		inst.position.y += y_shift
		# Adopt measured footprint if within sane walkable bounds (GLB is 12.02m x 3.81m x 10.18m)
		if aabb.size.x >= 4.0 and aabb.size.x <= 14.0:
			_shop_width = aabb.size.x
		if aabb.size.z >= 3.5 and aabb.size.z <= 12.0:
			_shop_depth = aabb.size.z
		if aabb.size.y >= 2.6 and aabb.size.y <= 4.5:
			_shop_height = aabb.size.y

	_tune_shop_materials_recursive(inst)
	_glb_loaded = true


func _load_glb_safe(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is PackedScene:
			var packed_inst: Node = (res as PackedScene).instantiate()
			if packed_inst is Node3D:
				return packed_inst as Node3D

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err: Error = doc.append_from_file(abs_path, state)
		if err == OK:
			var scene_node: Node = doc.generate_scene(state)
			if scene_node is Node3D:
				return scene_node as Node3D
	return null


func _compute_hierarchy_aabb(root: Node3D) -> AABB:
	var has_bounds: bool = false
	var combined := AABB()
	var stack: Array[Array] = [[root, Transform3D.IDENTITY]]

	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var cur: Node = item[0] as Node
		var xform: Transform3D = item[1] as Transform3D

		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var local_bb: AABB = mi.get_aabb()
				var world_bb: AABB = _transform_aabb(xform, local_bb)
				if not has_bounds:
					combined = world_bb
					has_bounds = true
				else:
					combined = combined.merge(world_bb)

		for ch: Node in cur.get_children():
			if ch is Node3D:
				stack.append([ch, xform * (ch as Node3D).transform])
			else:
				stack.append([ch, xform])

	return combined


func _transform_aabb(xform: Transform3D, aabb: AABB) -> AABB:
	var p: Vector3 = aabb.position
	var s: Vector3 = aabb.size
	var corners: Array[Vector3] = [
		Vector3(p.x, p.y, p.z),
		Vector3(p.x + s.x, p.y, p.z),
		Vector3(p.x, p.y + s.y, p.z),
		Vector3(p.x, p.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z),
		Vector3(p.x + s.x, p.y, p.z + s.z),
		Vector3(p.x, p.y + s.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z + s.z),
	]
	var min_pt: Vector3 = xform * corners[0]
	var max_pt: Vector3 = min_pt
	for i: int in range(1, corners.size()):
		var pt: Vector3 = xform * corners[i]
		min_pt = min_pt.min(pt)
		max_pt = max_pt.max(pt)
	return AABB(min_pt, max_pt - min_pt)


func _tune_shop_materials_recursive(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var mname: String = mi.name.to_lower()
			if mname.contains("glass") or mname.contains("sign") or mname.contains("lightbox") or mname.contains("poster"):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null:
				for s: int in range(mi.mesh.get_surface_count()):
					var mat: Material = mi.get_surface_override_material(s)
					if mat == null:
						mat = mi.mesh.surface_get_material(s)
					if mat is StandardMaterial3D:
						var sm: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						var combined: String = sm.resource_name.to_lower() + " " + mname
						if (combined.contains("glass") or combined.contains("window")) and not combined.contains("decal"):
							sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
							sm.albedo_color = Color(0.76, 0.88, 0.94, 0.16)
							sm.roughness = 0.06
							sm.metallic = 0.08
							sm.cull_mode = BaseMaterial3D.CULL_DISABLED
							sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
						elif combined.contains("lightbox") or combined.contains("sign") or combined.contains("screen") or combined.contains("logo"):
							sm.cull_mode = BaseMaterial3D.CULL_DISABLED
							sm.emission_enabled = true
							if sm.albedo_texture != null and sm.emission_texture == null:
								sm.emission_texture = sm.albedo_texture
							if sm.emission_energy_multiplier < 0.75 or sm.emission_energy_multiplier > 1.05:
								sm.emission_energy_multiplier = 0.95
						mi.set_surface_override_material(s, sm)
		for ch: Node in cur.get_children():
			stack.append(ch)


# =============================================================================
# 2. STATIC COLLISION (WALLS + COUNTERS, 3.0m GLASS DOORWAY COMPLETELY OPEN)
# =============================================================================

func _build_shop_collision() -> void:
	_clear_children(_collision_root)
	_collision_count = 0

	var half_w: float = _shop_width * 0.5
	var half_d: float = _shop_depth * 0.5
	var h: float = _shop_height
	var t: float = WALL_THICKNESS

	# Back wall (North, Z = -half_d)
	_add_box_collider(
		"EconetCol_BackWall",
		Vector3(0.0, h * 0.5, -half_d),
		Vector3(_shop_width, h, t)
	)
	# Left wall (West, X = -half_w)
	_add_box_collider(
		"EconetCol_LeftWall",
		Vector3(-half_w, h * 0.5, 0.0),
		Vector3(t, h, _shop_depth)
	)
	# Right wall (East, X = +half_w)
	_add_box_collider(
		"EconetCol_RightWall",
		Vector3(half_w, h * 0.5, 0.0),
		Vector3(t, h, _shop_depth)
	)

	# Front glass wall (South, Z = +4.96) — split cleanly around 3.0m UNOBSTRUCTED open glass double doorway!
	var front_z: float = minf(half_d, 4.96)
	var door_half: float = DOORWAY_OPEN_WIDTH * 0.5 # 1.5m -> 3.0m clear opening (X in [-1.5, +1.5])
	var flank_w: float = maxf(0.1, half_w - door_half)
	var flank_center_x: float = door_half + flank_w * 0.5
	_add_box_collider(
		"EconetCol_FrontGlass_Left",
		Vector3(-flank_center_x, h * 0.5, front_z),
		Vector3(flank_w, h, t)
	)
	_add_box_collider(
		"EconetCol_FrontGlass_Right",
		Vector3(flank_center_x, h * 0.5, front_z),
		Vector3(flank_w, h, t)
	)
	# Transom header above the 2.75m tall open sliding glass doorway
	var header_y_min: float = 2.75
	var header_h: float = maxf(0.2, h - header_y_min)
	_add_box_collider(
		"EconetCol_FrontDoor_Header",
		Vector3(0.0, header_y_min + header_h * 0.5, front_z),
		Vector3(DOORWAY_OPEN_WIDTH, header_h, t)
	)

	# Rear White/Red Econet Service Counter (exact GLB X in [-4.72, 4.32], Z in [-3.47, -2.59];
	# attendants stand cleanly behind it at Z = -3.92)
	_add_box_collider(
		"EconetCol_ServiceCounter",
		Vector3(-0.20, 0.52, -3.03),
		Vector3(9.04, 1.04, 0.88)
	)
	# Back Credenza behind staff aisle (X in [-4.86, 4.46], Z in [-4.83, -4.37])
	_add_box_collider(
		"EconetCol_BackCredenza",
		Vector3(-0.20, 0.46, -4.60),
		Vector3(9.32, 0.92, 0.46)
	)

	# Two Smartphone & 5G Router Experience Display Islands (exact GLB Island_1 & Island_2)
	_add_box_collider(
		"EconetCol_DisplayIsland_Front",
		Vector3(2.15, 0.50, 2.10),
		Vector3(2.40, 1.00, 1.06)
	)
	_add_box_collider(
		"EconetCol_DisplayIsland_Rear",
		Vector3(2.15, 0.50, -0.65),
		Vector3(2.40, 1.00, 1.06)
	)
	# Left-side Consultation Pods (Pod_1..Pod_4: X in [-5.00, -3.52], Z in [-2.23, 3.82])
	_add_box_collider(
		"EconetCol_ConsultationPods",
		Vector3(-4.26, 0.55, 0.80),
		Vector3(1.48, 1.10, 6.05)
	)
	# Right-side Accessories & 5G Devices Shelving Wall (X in [5.34, 5.84], Z in [-2.07, 3.37])
	_add_box_collider(
		"EconetCol_AccessoriesShelfWall",
		Vector3(5.59, 1.50, 0.65),
		Vector3(0.50, 3.00, 5.44)
	)


func _add_box_collider(node_name: String, center_pos: Vector3, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = collision_layer_bits
	body.collision_mask = collision_mask_bits
	body.position = center_pos

	var col := CollisionShape3D.new()
	col.name = "Shape"
	var box := BoxShape3D.new()
	box.size = box_size
	col.shape = box
	body.add_child(col)

	_collision_root.add_child(body)
	_collision_count += 1
	return body


# =============================================================================
# 3. CRISP WARM-WHITE INTERIOR SHOP LIGHTING (3x OmniLight3D)
# =============================================================================

func _build_interior_lights() -> void:
	_clear_children(_lights_root)
	_light_count = 0

	var light_y: float = minf(3.25, _shop_height - 0.45)
	var warm_white := Color(1.0, 0.94, 0.85)
	var crisp_retail := Color(1.0, 0.95, 0.88)

	# Balanced warm-white interior lighting (0.85-1.05 energy) — prevents ACES clipping on floor/walls
	# 1. Rear-left service counter, attendants & backlit Econet/EcoCash lightboxes
	_add_shop_light("EconetLight_CounterLeft", Vector3(-2.60, light_y, -2.60), warm_white, 0.92, 11.5, 1.15)
	# 2. Rear-right service counter, attendants & SmartBiz lightbox
	_add_shop_light("EconetLight_CounterRight", Vector3(2.40, light_y, -2.60), warm_white, 0.92, 11.5, 1.15)
	# 3. Front display islands, consultation pods & warm doorway spill into NW corridor
	_add_shop_light("EconetLight_DisplayFront", Vector3(0.0, light_y - 0.05, 1.85), crisp_retail, 1.00, 12.5, 1.10)


func _add_shop_light(
	node_name: String,
	pos: Vector3,
	col: Color,
	energy: float,
	omni_range: float,
	attenuation: float
) -> void:
	var omni := OmniLight3D.new()
	omni.name = node_name
	omni.position = pos
	omni.light_color = col
	omni.light_energy = energy
	omni.omni_range = omni_range
	omni.omni_attenuation = attenuation
	omni.shadow_enabled = false
	_lights_root.add_child(omni)
	_light_count += 1


# =============================================================================
# 4. ZIMBABWEAN ECONET ATTENDANTS (2) & BROWSING CUSTOMERS (2)
# =============================================================================

func _preload_npc_shader() -> void:
	if _white_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(1.0, 1.0, 1.0, 1.0))
		_white_tex = ImageTexture.create_from_image(img)

	if _variant_shader == null and ResourceLoader.exists(NPC_VARIANT_SHADER_PATH):
		var res: Resource = ResourceLoader.load(NPC_VARIANT_SHADER_PATH)
		if res is Shader:
			_variant_shader = res as Shader


func _spawn_shop_npcs() -> void:
	_clear_children(_npcs_root)
	_spawned_npcs.clear()

	for spec: Dictionary in SHOP_NPCS:
		var npc_id: String = str(spec.get("id", "econet_npc"))
		var glb_path: String = str(spec.get("glb", "res://assets/characters/npcs/npc_office_01.glb"))
		var local_pos: Vector3 = spec.get("local_pos", Vector3.ZERO) as Vector3
		var yaw_rad: float = float(spec.get("yaw_rad", 0.0))
		var phase: float = float(spec.get("phase", 0.0))
		var use_arp: bool = bool(spec.get("use_arp_animator", false))
		var attire_mode: String = str(spec.get("attire_mode", "shader_variant"))

		var holder := Node3D.new()
		holder.name = npc_id
		var floor_y: float = FLOOR_SURFACE_Y if _glb_loaded else GROUND_FLOOR_Y
		holder.position = Vector3(local_pos.x, floor_y, local_pos.z)
		holder.rotation = Vector3(0.0, yaw_rad, 0.0)

		var visual: Node3D = _load_glb_safe(glb_path)
		var arp_anim: Node = null
		if visual == null:
			visual = _build_fallback_npc_capsule(spec)
		else:
			# Ensure feet sit flush on Y = 0.0
			var bb: AABB = _compute_hierarchy_aabb(visual)
			if bb.size.y > 0.2:
				visual.position.y -= bb.position.y
			if attire_mode == "econet_staff_male" or attire_mode == "econet_staff_female":
				_apply_econet_staff_appearance(visual, spec, attire_mode)
			else:
				_apply_npc_variant_shader(visual, spec)

		holder.add_child(visual)
		_npcs_root.add_child(holder)

		if use_arp and visual != null:
			arp_anim = _attach_arp_animator(visual, phase)

		_spawned_npcs.append({
			"id": npc_id,
			"name": str(spec.get("name", "Econet Staff")),
			"role": str(spec.get("role", "attendant")),
			"node": holder,
			"visual": visual,
			"arp_animator": arp_anim,
			"base_yaw": yaw_rad,
			"base_visual_y": visual.position.y,
			"phase": phase,
		})


func _attach_arp_animator(visual_root: Node3D, phase_offset: float) -> Node:
	if visual_root == null or not is_instance_valid(visual_root):
		return null
	if not ResourceLoader.exists(ARP_ANIMATOR_PATH):
		return null
	var skels: Array[Node] = visual_root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return null
	var anim_res: Resource = ResourceLoader.load(ARP_ANIMATOR_PATH)
	if not (anim_res is Script):
		return null
	var anim_obj: Variant = (anim_res as Script).new()
	if not (anim_obj is Node):
		return null
	var arp_anim: Node = anim_obj as Node
	arp_anim.name = "V5ARPCharacterAnimator"
	arp_anim.set("auto_process", false)
	arp_anim.set("default_state", "idle")
	visual_root.add_child(arp_anim)
	var skel: Skeleton3D = skels[0] as Skeleton3D
	if arp_anim.has_method("is_bound") and not bool(arp_anim.call("is_bound")):
		if arp_anim.has_method("bind_skeleton"):
			arp_anim.call("bind_skeleton", skel, true, visual_root)
	# Advance idle clock by phase_offset so attendants breathe & shift naturally out of sync
	if arp_anim.has_method("update_animation"):
		arp_anim.call("update_animation", phase_offset, "idle", 0.0, 0.0, 0.0, 2.1, 6.2, true)
	return arp_anim


func _set_attendants_talking(talking: bool) -> void:
	for entry: Dictionary in _spawned_npcs:
		if str(entry.get("role", "")) != "attendant":
			continue
		var arp_anim: Variant = entry.get("arp_animator", null)
		if arp_anim is Node and is_instance_valid(arp_anim):
			var anim_node: Node = arp_anim as Node
			if anim_node.has_method("set_talking"):
				anim_node.call("set_talking", talking, 0.78 if talking else 1.0)


func _apply_econet_staff_appearance(visual_root: Node3D, spec: Dictionary, attire_mode: String) -> void:
	## Applies authentic Black Zimbabwean skin tones and Econet Royal Blue / Crimson Red
	## retail staff attire directly to separated ARP character materials.
	var econet_blue := Color(0.05, 0.27, 0.84, 1.0)
	var econet_red := Color(0.84, 0.11, 0.17, 1.0)
	var staff_trousers := Color(0.10, 0.12, 0.17, 1.0)
	var dark_hair := Color(0.055, 0.045, 0.042, 1.0)
	var skin_rgb: Vector3 = spec.get("skin_rgb", Vector3(0.22, 0.13, 0.08)) as Vector3

	var stack: Array[Node] = [visual_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var mname: String = mi.name.to_lower()
			# Hide tactical holster mesh on female Econet retail attendant
			if attire_mode == "econet_staff_female" and mname.contains("holster"):
				mi.visible = false
				continue
			if mi.mesh != null:
				for s: int in range(mi.mesh.get_surface_count()):
					var base_mat: Material = mi.get_surface_override_material(s)
					if base_mat == null:
						base_mat = mi.mesh.surface_get_material(s)
					if not (base_mat is StandardMaterial3D):
						continue
					var sm: StandardMaterial3D = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var rname: String = sm.resource_name.to_lower()

					if attire_mode == "econet_staff_male":
						# protagonist_streetwear.glb: already authentic Black Zimbabwean skin & afro fade
						if rname.contains("skin"):
							sm.albedo_color = Color(0.92, 0.87, 0.83, 1.0)
							sm.roughness = 0.45
							sm.metallic_specular = 0.54
							sm.emission_enabled = true
							sm.emission = Color(skin_rgb.x * 0.14, skin_rgb.y * 0.13, skin_rgb.z * 0.11, 1.0)
							sm.emission_energy_multiplier = 0.45
						elif rname.contains("overshirt"):
							sm.albedo_texture = null
							sm.albedo_color = econet_blue
							sm.roughness = 0.68
							sm.metallic = 0.0
						elif rname.contains("tee"):
							sm.albedo_texture = null
							sm.albedo_color = econet_red
							sm.roughness = 0.78
						elif rname.contains("pants") or rname.contains("denim"):
							sm.albedo_texture = null
							sm.albedo_color = staff_trousers
							sm.roughness = 0.82
						elif rname.contains("olive_accent"):
							sm.albedo_color = econet_blue
					else:
						# aria_blake.glb -> Rumbidzai Chikwanda (Deep Espresso Black Zimbabwean skin + Econet Blue/Red uniform)
						if rname.contains("std_skin") or rname.contains("std_nails"):
							sm.albedo_color = Color(0.25, 0.16, 0.11, 1.0)
							sm.roughness = 0.45
							sm.metallic_specular = 0.54
							sm.emission_enabled = true
							sm.emission = Color(skin_rgb.x * 0.18, skin_rgb.y * 0.16, skin_rgb.z * 0.14, 1.0)
							sm.emission_energy_multiplier = 0.55
						elif rname.contains("hair") or rname.contains("scalp") or rname.contains("eyelash"):
							sm.albedo_color = dark_hair
							sm.roughness = 0.62
						elif rname == "shirt" or rname.contains("shirt"):
							sm.albedo_texture = null
							sm.albedo_color = econet_blue
							sm.roughness = 0.66
							sm.metallic = 0.0
						elif rname.contains("belt"):
							sm.albedo_texture = null
							sm.albedo_color = econet_red
							sm.roughness = 0.44
						elif rname == "pant" or rname.contains("pant") or rname.contains("pocket"):
							sm.albedo_texture = null
							sm.albedo_color = staff_trousers
							sm.roughness = 0.80

					mi.set_surface_override_material(s, sm)
		for ch: Node in cur.get_children():
			stack.append(ch)


func _apply_npc_variant_shader(visual_root: Node3D, spec: Dictionary) -> void:
	var skin_rgb: Vector3 = spec.get("skin_rgb", Vector3(0.24, 0.14, 0.09)) as Vector3
	var melanin: float = float(spec.get("melanin_strength", 0.94))
	var hue_shift: float = float(spec.get("cloth_hue_shift", 0.0))
	var sat_scale: float = float(spec.get("cloth_sat_scale", 1.0))
	var val_scale: float = float(spec.get("cloth_val_scale", 1.0))
	var cloth_tint: Vector3 = spec.get("cloth_tint", Vector3.ONE) as Vector3
	var cloth_tint_mix: float = float(spec.get("cloth_tint_mix", 0.18))

	var stack: Array[Node] = [visual_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				for s: int in range(mi.mesh.get_surface_count()):
					var base_mat: Material = mi.get_surface_override_material(s)
					if base_mat == null:
						base_mat = mi.mesh.surface_get_material(s)
					var new_mat: Material = _create_npc_surface_material(
						base_mat, skin_rgb, melanin, hue_shift, sat_scale, val_scale, cloth_tint, cloth_tint_mix
					)
					if new_mat != null:
						mi.set_surface_override_material(s, new_mat)
		for ch: Node in cur.get_children():
			stack.append(ch)


func _create_npc_surface_material(
	base_mat: Material,
	skin_rgb: Vector3,
	melanin: float,
	hue_shift: float,
	sat_scale: float,
	val_scale: float,
	cloth_tint: Vector3,
	cloth_tint_mix: float
) -> Material:
	var albedo_tex: Texture2D = null
	var normal_tex: Texture2D = null
	var base_color := Color(1.0, 1.0, 1.0, 1.0)
	var base_rough: float = 0.80

	if base_mat is StandardMaterial3D:
		var sm: StandardMaterial3D = base_mat as StandardMaterial3D
		albedo_tex = sm.albedo_texture
		if sm.normal_enabled and sm.normal_texture != null:
			normal_tex = sm.normal_texture
		base_color = sm.albedo_color
		base_rough = sm.roughness

	if _variant_shader != null:
		var sh_mat := ShaderMaterial.new()
		sh_mat.shader = _variant_shader
		sh_mat.set_shader_parameter("albedo_tex", albedo_tex if albedo_tex != null else _white_tex)
		sh_mat.set_shader_parameter("base_color_factor", base_color)
		sh_mat.set_shader_parameter("skin_target_rgb", Color(skin_rgb.x, skin_rgb.y, skin_rgb.z, 1.0))
		sh_mat.set_shader_parameter("skin_melanin_strength", melanin)
		sh_mat.set_shader_parameter("skin_ref_luma", 0.62)
		sh_mat.set_shader_parameter("skin_roughness_override", 0.45)
		sh_mat.set_shader_parameter("skin_specular", 0.54)
		sh_mat.set_shader_parameter("skin_ambient_floor", 0.44)
		sh_mat.set_shader_parameter("cloth_hue_shift", hue_shift)
		sh_mat.set_shader_parameter("cloth_sat_scale", sat_scale)
		sh_mat.set_shader_parameter("cloth_val_scale", val_scale)
		sh_mat.set_shader_parameter("cloth_tint", Color(cloth_tint.x, cloth_tint.y, cloth_tint.z, 1.0))
		sh_mat.set_shader_parameter("cloth_tint_mix", cloth_tint_mix)
		sh_mat.set_shader_parameter("cloth_roughness", clampf(base_rough, 0.45, 0.92))
		if normal_tex != null:
			sh_mat.set_shader_parameter("use_normal_map", true)
			sh_mat.set_shader_parameter("normal_tex", normal_tex)
		return sh_mat

	var fallback := StandardMaterial3D.new()
	fallback.albedo_texture = albedo_tex
	fallback.albedo_color = Color(
		clampf(base_color.r * cloth_tint.x, 0.05, 1.0),
		clampf(base_color.g * cloth_tint.y, 0.05, 1.0),
		clampf(base_color.b * cloth_tint.z, 0.05, 1.0),
		base_color.a
	)
	fallback.roughness = base_rough
	return fallback


func _build_fallback_npc_capsule(spec: Dictionary) -> Node3D:
	var holder := Node3D.new()
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 1.72
	mi.mesh = cap
	mi.position = Vector3(0.0, 0.86, 0.0)
	var mat := StandardMaterial3D.new()
	var tint: Vector3 = spec.get("cloth_tint", Vector3(0.10, 0.36, 0.90)) as Vector3
	mat.albedo_color = Color(tint.x, tint.y, tint.z, 1.0)
	mat.roughness = 0.78
	mi.set_surface_override_material(0, mat)
	holder.add_child(mi)
	return holder


func _animate_shop_npcs(dt: float) -> void:
	for entry: Dictionary in _spawned_npcs:
		var holder: Node3D = entry.get("node", null) as Node3D
		if holder == null or not is_instance_valid(holder):
			continue
		var phase: float = float(entry.get("phase", 0.0))
		var base_yaw: float = float(entry.get("base_yaw", 0.0))
		var arp_anim: Variant = entry.get("arp_animator", null)
		if arp_anim is Node and is_instance_valid(arp_anim):
			var anim_node: Node = arp_anim as Node
			var look_yaw: float = sin(_sim_time * 0.45 + phase) * 0.14
			if anim_node.has_method("set_motion_context"):
				anim_node.call("set_motion_context", look_yaw)
			if anim_node.has_method("update_animation"):
				var state_name: String = "talk" if _is_menu_open else "idle"
				anim_node.call("update_animation", dt, state_name, 0.0, 0.0, 0.0, 2.1, 6.2, false)
			holder.rotation.y = base_yaw
		else:
			var sway_amp: float = 0.075
			var sway_speed: float = 0.48
			holder.rotation.y = base_yaw + sin(_sim_time * sway_speed + phase) * sway_amp
		# Keep feet strictly locked to Y = floor_y (ZERO vertical bobbing / floating)


# =============================================================================
# 5. PROXIMITY DETECTION & INTERACTIVE [F] ECONET TECH SHOP UI
# =============================================================================

func _update_interior_proximity() -> void:
	var inside_now: bool = false
	if _player != null and is_instance_valid(_player) and is_inside_tree():
		var local_p: Vector3 = to_local(_player.global_position)
		var half_w: float = _shop_width * 0.5 - 0.15
		var half_d: float = _shop_depth * 0.5 + 0.35
		inside_now = (
			absf(local_p.x) <= half_w
			and local_p.z >= -half_d
			and local_p.z <= half_d
			and absf(local_p.y - GROUND_FLOOR_Y) <= 2.4
		)

	_is_player_inside = inside_now
	if _prompt_panel != null:
		_prompt_panel.visible = inside_now and not _is_menu_open and not _is_player_busy_in_other_ui()


func _build_ui() -> void:
	if _ui_layer != null and is_instance_valid(_ui_layer):
		return

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "JoinaEconetShopUILayer"
	_ui_layer.layer = UI_LAYER_INDEX
	add_child(_ui_layer)

	# 1. Bottom-Center [F] Econet Tech Shop Proximity Prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "EconetPromptPanel"
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -215.0
	_prompt_panel.offset_right = 215.0
	_prompt_panel.offset_top = -126.0
	_prompt_panel.offset_bottom = -64.0
	_prompt_panel.visible = false
	_prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_DARK, COLOR_ECONET_BLUE, 12, 16, 10))
	_ui_layer.add_child(_prompt_panel)

	var prompt_hbox := HBoxContainer.new()
	prompt_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_hbox.add_theme_constant_override("separation", 12)
	_prompt_panel.add_child(prompt_hbox)

	var key_badge := PanelContainer.new()
	key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_badge.add_theme_stylebox_override("panel", _make_panel_style(COLOR_ECONET_BLUE_SOFT, COLOR_ECONET_BLUE_BRIGHT, 6, 10, 4))
	prompt_hbox.add_child(key_badge)

	var key_lbl := Label.new()
	key_lbl.text = "F"
	key_lbl.add_theme_font_size_override("font_size", 16)
	key_lbl.add_theme_color_override("font_color", COLOR_ECONET_BLUE_BRIGHT)
	key_badge.add_child(key_lbl)

	var prompt_vbox := VBoxContainer.new()
	prompt_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_vbox.add_theme_constant_override("separation", 2)
	prompt_hbox.add_child(prompt_vbox)

	var prompt_title := Label.new()
	prompt_title.text = "[F] Econet Tech Shop"
	prompt_title.add_theme_font_size_override("font_size", 15)
	prompt_title.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	prompt_vbox.add_child(prompt_title)

	var prompt_sub := Label.new()
	prompt_sub.text = "Joina City NW Entrance  •  5G Devices, SIMs & EcoCash"
	prompt_sub.add_theme_font_size_override("font_size", 12)
	prompt_sub.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	prompt_vbox.add_child(prompt_sub)

	# 2. Modal Store Overlay
	_menu_scrim = ColorRect.new()
	_menu_scrim.name = "EconetStoreModalScrim"
	_menu_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_scrim.color = COLOR_SCRIM
	_menu_scrim.visible = false
	_ui_layer.add_child(_menu_scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_scrim.add_child(center)

	_menu_panel = PanelContainer.new()
	_menu_panel.name = "EconetStoreModalPanel"
	_menu_panel.custom_minimum_size = Vector2(640.0, 0.0)
	_menu_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_DARK, COLOR_ECONET_BLUE, 16, 24, 20))
	center.add_child(_menu_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	_menu_panel.add_child(root_vbox)

	# Header Row
	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header_hbox)

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.add_theme_constant_override("separation", 3)
	header_hbox.add_child(title_vbox)

	var kicker := Label.new()
	kicker.text = "ECONET WIRELESS ZIMBABWE  •  JOINA CITY NW ENTRANCE"
	kicker.add_theme_font_size_override("font_size", 11)
	kicker.add_theme_color_override("font_color", COLOR_ECONET_BLUE_BRIGHT)
	title_vbox.add_child(kicker)

	var title_lbl := Label.new()
	title_lbl.text = "Econet Tech Shop"
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	title_vbox.add_child(title_lbl)

	var right_header := HBoxContainer.new()
	right_header.add_theme_constant_override("separation", 10)
	right_header.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header_hbox.add_child(right_header)

	var wallet_pill := PanelContainer.new()
	wallet_pill.add_theme_stylebox_override("panel", _make_panel_style(COLOR_ECOCASH_SOFT, COLOR_ECOCASH_GREEN, 8, 12, 6))
	right_header.add_child(wallet_pill)

	_menu_wallet_label = Label.new()
	_menu_wallet_label.text = "EcoCash: $0 USD"
	_menu_wallet_label.add_theme_font_size_override("font_size", 14)
	_menu_wallet_label.add_theme_color_override("font_color", COLOR_ECOCASH_GREEN)
	wallet_pill.add_child(_menu_wallet_label)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.custom_minimum_size = Vector2(98.0, 34.0)
	close_btn.pressed.connect(close_shop)
	right_header.add_child(close_btn)

	var sub_lbl := Label.new()
	sub_lbl.text = "Official Harare CBD flagship counter — 5G smartphones, SIM bundles, power banks & EcoCash services."
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", COLOR_TEXT_WARM)
	root_vbox.add_child(sub_lbl)

	# Brand accent stripe (Econet Blue + Red)
	var stripe_hbox := HBoxContainer.new()
	stripe_hbox.add_theme_constant_override("separation", 0)
	root_vbox.add_child(stripe_hbox)

	var blue_bar := ColorRect.new()
	blue_bar.custom_minimum_size = Vector2(0.0, 3.0)
	blue_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blue_bar.size_flags_stretch_ratio = 3.0
	blue_bar.color = COLOR_ECONET_BLUE
	stripe_hbox.add_child(blue_bar)

	var red_bar := ColorRect.new()
	red_bar.custom_minimum_size = Vector2(0.0, 3.0)
	red_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	red_bar.size_flags_stretch_ratio = 1.0
	red_bar.color = COLOR_ECONET_RED
	stripe_hbox.add_child(red_bar)

	# Dynamic Store Items & EcoCash Action Container
	_menu_items_vbox = VBoxContainer.new()
	_menu_items_vbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(_menu_items_vbox)

	# Footer status line
	_menu_status_label = Label.new()
	_menu_status_label.text = "Welcome to Econet Joina City! Select a device, bundle, or EcoCash service."
	_menu_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_status_label.add_theme_font_size_override("font_size", 12)
	_menu_status_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	root_vbox.add_child(_menu_status_label)


func _populate_store_menu(reset_status: bool = true) -> void:
	if _menu_items_vbox == null:
		return

	var wallet_bal: int = get_wallet_usd()
	if _menu_wallet_label != null:
		_menu_wallet_label.text = "EcoCash: $%d USD" % wallet_bal
	if reset_status and _menu_status_label != null:
		_menu_status_label.text = "Tatenda: \"Mauya kuEconet Joina City! How can we connect you today?\""
		_menu_status_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)

	for ch: Node in _menu_items_vbox.get_children():
		ch.queue_free()

	# 1. Purchasable Tech Items
	for item: Dictionary in STORE_ITEMS:
		var item_id: String = str(item.get("id", ""))
		var item_name: String = str(item.get("name", "Tech Item"))
		var price_usd: int = int(item.get("price_usd", 0))
		var tag: String = str(item.get("tag", "ECONET"))
		var desc: String = str(item.get("description", ""))
		var owned_count: int = int(_inventory.get(item_id, 0))
		var can_afford: bool = wallet_bal >= price_usd

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GLASS_CARD, Color(0.24, 0.56, 1.0, 0.30), 10, 14, 11))
		_menu_items_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 3)
		row.add_child(info_vbox)

		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 8)
		info_vbox.add_child(title_row)

		var name_lbl := Label.new()
		name_lbl.text = item_name
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
		title_row.add_child(name_lbl)

		var tag_pill := PanelContainer.new()
		tag_pill.add_theme_stylebox_override("panel", _make_panel_style(COLOR_ECONET_BLUE_SOFT, COLOR_ECONET_BLUE, 5, 7, 2))
		title_row.add_child(tag_pill)

		var tag_lbl := Label.new()
		tag_lbl.text = tag if owned_count <= 0 else "%s  •  Owned x%d" % [tag, owned_count]
		tag_lbl.add_theme_font_size_override("font_size", 11)
		tag_lbl.add_theme_color_override("font_color", COLOR_ECONET_BLUE_BRIGHT)
		tag_pill.add_child(tag_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = desc
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		info_vbox.add_child(desc_lbl)

		var buy_btn := Button.new()
		buy_btn.text = "Buy  $%d" % price_usd
		buy_btn.custom_minimum_size = Vector2(118.0, 42.0)
		buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy_btn.add_theme_font_size_override("font_size", 14)
		buy_btn.add_theme_color_override("font_color", COLOR_ECOCASH_GREEN if can_afford else COLOR_RED_WARN)
		var captured_item: Dictionary = item.duplicate(true)
		buy_btn.pressed.connect(func() -> void: _on_buy_item_pressed(captured_item))
		row.add_child(buy_btn)

	# 2. Check EcoCash Balance Action Card
	var ecocash_card := PanelContainer.new()
	ecocash_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.13, 0.11, 0.94), COLOR_ECOCASH_GREEN, 10, 14, 11))
	_menu_items_vbox.add_child(ecocash_card)

	var ec_row := HBoxContainer.new()
	ec_row.add_theme_constant_override("separation", 14)
	ecocash_card.add_child(ec_row)

	var ec_vbox := VBoxContainer.new()
	ec_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ec_vbox.add_theme_constant_override("separation", 3)
	ec_row.add_child(ec_vbox)

	var ec_title := Label.new()
	ec_title.text = "Check EcoCash Balance  (*151#)"
	ec_title.add_theme_font_size_override("font_size", 15)
	ec_title.add_theme_color_override("font_color", COLOR_ECOCASH_GREEN)
	ec_vbox.add_child(ec_title)

	var ec_desc := Label.new()
	ec_desc.text = "Query your live Harare $USD EcoCash wallet synced with your active missions."
	ec_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ec_desc.add_theme_font_size_override("font_size", 12)
	ec_desc.add_theme_color_override("font_color", COLOR_TEXT_WARM)
	ec_vbox.add_child(ec_desc)

	var ec_btn := Button.new()
	ec_btn.text = "Check Balance"
	ec_btn.custom_minimum_size = Vector2(132.0, 42.0)
	ec_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ec_btn.add_theme_font_size_override("font_size", 14)
	ec_btn.add_theme_color_override("font_color", COLOR_ECOCASH_GREEN)
	ec_btn.pressed.connect(_on_check_ecocash_balance_pressed)
	ec_row.add_child(ec_btn)


# =============================================================================
# 6. WALLET INTEGRATION, PURCHASES & ECOCASH BALANCE CHECK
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


func _on_buy_item_pressed(item: Dictionary) -> void:
	var item_id: String = str(item.get("id", ""))
	var item_name: String = str(item.get("name", "Econet Item"))
	var price_usd: int = int(item.get("price_usd", 0))

	if not _deduct_wallet_usd(price_usd):
		var cur_bal: int = get_wallet_usd()
		if _menu_status_label != null:
			_menu_status_label.text = "EcoCash declined: need $%d USD for %s (current balance: $%d USD). Complete missions [J] to earn cash!" % [price_usd, item_name, cur_bal]
			_menu_status_label.add_theme_color_override("font_color", COLOR_RED_WARN)
		_show_toast("EcoCash Insufficient Funds", "Need $%d USD for %s. Balance: $%d USD." % [price_usd, item_name, cur_bal], COLOR_RED_WARN)
		return

	_inventory[item_id] = int(_inventory.get(item_id, 0)) + 1
	var rem_bal: int = get_wallet_usd()
	var toast_body: String = str(item.get("toast_body", "Purchased %s for $%d USD." % [item_name, price_usd]))

	_populate_store_menu(false)
	if _menu_status_label != null:
		_menu_status_label.text = "Purchased %s (-$%d USD) • Remaining EcoCash Balance: $%d USD" % [item_name, price_usd, rem_bal]
		_menu_status_label.add_theme_color_override("font_color", COLOR_ECOCASH_GREEN)

	_show_toast("Econet Tech Shop — " + item_name, toast_body, COLOR_ECONET_BLUE)
	item_purchased.emit(item_id, item_name, price_usd, rem_bal)


func _on_check_ecocash_balance_pressed() -> void:
	_ecocash_checks += 1
	var bal: int = get_wallet_usd()
	if _menu_wallet_label != null:
		_menu_wallet_label.text = "EcoCash: $%d USD" % bal
	if _menu_status_label != null:
		var item_total: int = 0
		for v: Variant in _inventory.values():
			item_total += int(v)
		_menu_status_label.text = "EcoCash *151# SMS: Your USD Wallet Balance is $%d.00 USD  •  Econet Gear Owned: %d" % [bal, item_total]
		_menu_status_label.add_theme_color_override("font_color", COLOR_ECOCASH_GREEN)

	_show_toast("EcoCash USD Balance (*151#)", "Available Balance: $%d.00 USD  •  Joina City Econet Branch" % bal, COLOR_ECOCASH_GREEN)
	ecocash_balance_checked.emit(bal)


# =============================================================================
# 7. TOAST & PLAYER INPUT HELPERS
# =============================================================================

func _build_toast_ui() -> void:
	if _toast_layer != null and is_instance_valid(_toast_layer):
		return

	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "JoinaEconetToastLayer"
	_toast_layer.layer = TOAST_LAYER_INDEX
	add_child(_toast_layer)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "EconetNotificationToast"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -250.0
	_toast_panel.offset_right = 250.0
	_toast_panel.offset_top = 86.0
	_toast_panel.offset_bottom = 152.0
	_toast_panel.visible = false
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)

	_toast_style = _make_panel_style(COLOR_GLASS_DARK, COLOR_ECONET_BLUE, 12, 16, 10)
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
	_toast_accent_bar.color = COLOR_ECONET_BLUE
	hbox.add_child(_toast_accent_bar)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	_toast_title_label = Label.new()
	_toast_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_title_label.text = "Econet Tech Shop"
	_toast_title_label.add_theme_font_size_override("font_size", 14)
	_toast_title_label.add_theme_color_override("font_color", COLOR_ECONET_BLUE_BRIGHT)
	vbox.add_child(_toast_title_label)

	_toast_body_label = Label.new()
	_toast_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_body_label.text = ""
	_toast_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_body_label.add_theme_font_size_override("font_size", 12)
	_toast_body_label.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	vbox.add_child(_toast_body_label)


func _show_toast(title_text: String, body_text: String, accent_col: Color = COLOR_ECONET_BLUE) -> void:
	_build_toast_ui()
	if _toast_panel == null:
		return

	if _toast_title_label != null:
		_toast_title_label.text = title_text
		_toast_title_label.add_theme_color_override("font_color", accent_col.lightened(0.22))
	if _toast_body_label != null:
		_toast_body_label.text = body_text
	if _toast_accent_bar != null:
		_toast_accent_bar.color = accent_col
	if _toast_style != null:
		_toast_style.border_color = accent_col

	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	_toast_panel.visible = true
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, TOAST_FADE_IN)
	_toast_tween.tween_interval(TOAST_HOLD_SECONDS)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, TOAST_FADE_OUT)
	_toast_tween.tween_callback(func() -> void:
		if _toast_panel != null:
			_toast_panel.visible = false
	)


func _set_player_input_locked(locked: bool) -> void:
	if locked:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(_previous_mouse_mode)

	if _player != null and is_instance_valid(_player):
		if _player.has_method("set_input_locked"):
			_player.call("set_input_locked", locked)
		elif "input_locked" in _player:
			_player.set("input_locked", locked)


func _is_player_busy_in_other_ui() -> bool:
	if not is_inside_tree():
		return false
	var tree_root: Node = get_tree().root
	if tree_root == null:
		return false

	for node_name: String in ["V5NPCDialogueUI", "V5HarareMissions", "V5HarareShops", "V5HarareTeleportMap", "V5PhotoMode"]:
		var n: Node = tree_root.find_child(node_name, true, false)
		if n == null:
			continue
		if n.has_method("is_dialogue_open") and bool(n.call("is_dialogue_open")):
			return true
		if n.has_method("is_shop_open") and bool(n.call("is_shop_open")):
			return true
		if n.has_method("is_journal_open") and bool(n.call("is_journal_open")):
			return true
		if n.has_method("is_map_open") and bool(n.call("is_map_open")):
			return true
		if n.has_method("is_photo_mode_active") and bool(n.call("is_photo_mode_active")):
			return true
	return false


func _try_auto_bind_scene_nodes() -> void:
	if not is_inside_tree():
		return
	var tree_root: Node = get_tree().root
	if tree_root == null:
		return

	if _player == null or not is_instance_valid(_player):
		var players: Array[Node] = get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node3D:
			_player = players[0] as Node3D
		else:
			var found_p: Node = tree_root.find_child("FreyaPlayer", true, false)
			if found_p == null:
				found_p = tree_root.find_child("Player", true, false)
			if found_p is Node3D:
				_player = found_p as Node3D

	if _missions_manager == null or not is_instance_valid(_missions_manager):
		var found_m: Node = tree_root.find_child("V5HarareMissions", true, false)
		if found_m != null:
			_missions_manager = found_m


func _make_panel_style(
	bg_col: Color,
	border_col: Color,
	radius: int,
	pad_x: int,
	pad_y: int
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _ensure_containers() -> void:
	_model_root = _get_or_create_node3d("ShopModelRoot")
	_collision_root = _get_or_create_node3d("ShopCollisionRoot")
	_lights_root = _get_or_create_node3d("ShopLightsRoot")
	_npcs_root = _get_or_create_node3d("ShopNPCsRoot")


func _get_or_create_node3d(node_name: String) -> Node3D:
	var existing: Node = get_node_or_null(node_name)
	if existing is Node3D:
		return existing as Node3D
	var n := Node3D.new()
	n.name = node_name
	add_child(n)
	return n


func _clear_children(parent_node: Node) -> void:
	if parent_node == null:
		return
	for ch: Node in parent_node.get_children():
		parent_node.remove_child(ch)
		ch.queue_free()

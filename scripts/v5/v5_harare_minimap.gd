class_name V5HarareMinimap
extends CanvasLayer
## =============================================================================
## No Way Home (V5) — Harare CBD GTA-Style Radar & Minimap HUD
## -----------------------------------------------------------------------------
## Compact rounded dark-glass bottom-left radar (180x180 px, 18px margin) with
## gold/amber Harare border, orbiting True-North ('N') compass indicator, live
## rotating Harare CBD avenues + Joina City footprint, directional player arrow,
## nearby crowd NPC dots, bright gold Hero Story NPC diamonds (Aria Blake &
## Jacket Man), pulsing amber active mission waypoint ring, and live Harare CBD
## street-name pill beneath the radar.
##
## Public API:
##   setup(p_player: Node3D, p_crowd_manager: Node = null, p_missions_manager: Node = null) -> void
## =============================================================================

const HUD_LAYER_INDEX: int = 26
const RADAR_SIZE_PX: float = 180.0
const HUD_MARGIN_PX: float = 18.0
const STREET_LABEL_GAP_PX: float = 6.0
const STREET_LABEL_HEIGHT_PX: float = 24.0
const RADAR_CORNER_RADIUS: int = 16
const DEFAULT_RADAR_RANGE_M: float = 135.0
const HERO_EDGE_MAX_DIST_M: float = 340.0
const STREET_SNAP_MAX_DIST_M: float = 78.0

## Optional OSM street network for subtle secondary CBD street detail.
const OSM_CBD_JSON_PATH: String = "res://data/osm/cbd_core.json"
const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0

## Canonical Joina City V2 world footprint (JoinaCityV2Loader.WORLD_ORIGIN).
const JOINA_CENTER_XZ: Vector2 = Vector2(-519.20, 289.00)
const JOINA_HALF_EXTENTS: Vector2 = Vector2(34.0, 28.0)
const JOINA_ATRIUM_HALF_EXTENTS: Vector2 = Vector2(12.0, 9.0)
const JOINA_PLAZA_MIN_XZ: Vector2 = Vector2(-556.0, 242.0)
const JOINA_PLAZA_MAX_XZ: Vector2 = Vector2(-482.0, 269.5)

## Canonical Hero Story NPC fallback positions (matches V5NPCCrowdManager).
const HERO_ARIA_FALLBACK_POS: Vector3 = Vector3(-515.8, 0.0, 263.5)
const HERO_JACKET_FALLBACK_POS: Vector3 = Vector3(-566.0, 0.0, 336.0)
const CONSTRUCTION_ZONE_POS_XZ: Vector2 = Vector2(-566.0, 336.0)

## Visual Palette (Matches No Way Home V5 Dark-Navy Glass & Harare Amber/Gold).
const COLOR_GLASS_BG := Color(0.035, 0.062, 0.115, 0.88)
const COLOR_GLASS_INNER := Color(0.045, 0.078, 0.140, 0.94)
const COLOR_LABEL_BG := Color(0.035, 0.062, 0.115, 0.90)
const COLOR_GOLD_BORDER := Color(0.95, 0.76, 0.28, 0.86)
const COLOR_GOLD_DIM := Color(0.95, 0.76, 0.28, 0.36)
const COLOR_GOLD_BRIGHT := Color(1.0, 0.88, 0.44, 1.0)
const COLOR_AMBER_PULSE := Color(1.0, 0.68, 0.16, 1.0)
const COLOR_ROAD_PRIMARY := Color(0.42, 0.50, 0.64, 0.82)
const COLOR_ROAD_BOULEVARD := Color(0.56, 0.62, 0.74, 0.90)
const COLOR_ROAD_SECONDARY := Color(0.24, 0.32, 0.44, 0.52)
const COLOR_ROAD_CENTERLINE := Color(0.86, 0.74, 0.38, 0.35)
const COLOR_JOINA_FILL := Color(0.18, 0.28, 0.42, 0.78)
const COLOR_JOINA_OUTLINE := Color(0.95, 0.76, 0.28, 0.88)
const COLOR_JOINA_ATRIUM := Color(0.10, 0.17, 0.28, 0.92)
const COLOR_CROWD_DOT := Color(0.68, 0.94, 1.0, 0.76)
const COLOR_CROWD_HALO := Color(0.32, 0.82, 0.96, 0.22)
const COLOR_PLAYER_FILL := Color(0.99, 0.99, 1.0, 1.0)
const COLOR_PLAYER_OUTLINE := Color(0.96, 0.78, 0.28, 1.0)
const COLOR_TEXT_STREET := Color(0.96, 0.95, 0.92, 0.96)
const COLOR_COMPASS_BG := Color(0.04, 0.07, 0.13, 0.96)
const COLOR_GRID_RING := Color(0.86, 0.71, 0.30, 0.14)

## Primary Harare CBD avenues grounded to V5NPCCrowdManager & OSM cbd_core.json.
const HARARE_AVENUES: Array[Dictionary] = [
	{
		"name": "Samora Machel Ave",
		"width": 5.2,
		"boulevard": true,
		"points": [
			Vector2(-680.0, -195.0),
			Vector2(-560.0, -226.0),
			Vector2(-460.0, -252.0),
			Vector2(-364.0, -278.0),
			Vector2(-290.0, -298.0),
			Vector2(-196.0, -322.0),
			Vector2(-40.0, -356.0),
			Vector2(180.0, -390.0),
		],
	},
	{
		"name": "Jason Moyo Ave",
		"width": 4.2,
		"boulevard": false,
		"points": [
			Vector2(-660.0, 266.0),
			Vector2(-575.0, 247.0),
			Vector2(-519.0, 235.0),
			Vector2(-464.0, 223.0),
			Vector2(-396.0, 207.0),
			Vector2(-310.0, 187.0),
			Vector2(-190.0, 160.0),
			Vector2(-40.0, 132.0),
			Vector2(120.0, 118.0),
		],
	},
	{
		"name": "Speke Ave",
		"width": 4.0,
		"boulevard": false,
		"points": [
			Vector2(-660.0, 366.0),
			Vector2(-566.0, 344.5),
			Vector2(-519.0, 333.5),
			Vector2(-444.0, 315.0),
			Vector2(-384.0, 299.5),
			Vector2(-290.0, 276.0),
			Vector2(-160.0, 246.0),
		],
	},
	{
		"name": "Julius Nyerere Way",
		"width": 5.0,
		"boulevard": true,
		"points": [
			Vector2(-598.0, 440.0),
			Vector2(-588.0, 345.0),
			Vector2(-584.0, 289.0),
			Vector2(-580.0, 245.0),
			Vector2(-566.0, 140.0),
			Vector2(-548.0, 20.0),
			Vector2(-528.0, -110.0),
			Vector2(-506.0, -245.0),
			Vector2(-490.0, -360.0),
		],
	},
	{
		"name": "First Street",
		"width": 4.2,
		"boulevard": false,
		"points": [
			Vector2(-334.0, -210.0),
			Vector2(-326.0, -130.0),
			Vector2(-314.0, -45.0),
			Vector2(-304.0, 26.0),
			Vector2(-284.0, 112.0),
			Vector2(-254.0, 204.0),
			Vector2(-228.0, 290.0),
		],
	},
	{
		"name": "Nelson Mandela Ave",
		"width": 3.4,
		"boulevard": false,
		"points": [
			Vector2(-620.0, -32.0),
			Vector2(-460.0, -64.0),
			Vector2(-310.0, -88.0),
			Vector2(-140.0, -108.0),
			Vector2(60.0, -122.0),
		],
	},
	{
		"name": "Robert Mugabe Rd",
		"width": 3.6,
		"boulevard": false,
		"points": [
			Vector2(-640.0, 420.0),
			Vector2(-480.0, 384.0),
			Vector2(-320.0, 346.0),
			Vector2(-120.0, 298.0),
			Vector2(80.0, 250.0),
		],
	},
]

@export var radar_range_meters: float = DEFAULT_RADAR_RANGE_M
@export var load_osm_secondary_streets: bool = true
@export var rotate_with_heading: bool = true

var _player: Node3D = null
var _crowd_manager: Node = null
var _missions_manager: Node = null

var _ui_built: bool = false
var _hud_root: Control = null
var _radar_panel: PanelContainer = null
var _radar_canvas: _HarareRadarCanvas = null
var _compass_overlay: _HarareCompassOverlay = null
var _street_pill: PanelContainer = null
var _street_label: Label = null

var _osm_secondary_polylines: Array[PackedVector2Array] = []
var _sim_time: float = 0.0
var _street_refresh_accum: float = 0.0
var _current_street_text: String = "Joina City Plaza — Harare CBD"


# =============================================================================
# LIFECYCLE & PUBLIC API
# =============================================================================

func _ready() -> void:
	layer = HUD_LAYER_INDEX
	if load_osm_secondary_streets and _osm_secondary_polylines.is_empty():
		_load_osm_secondary_streets()
	_ensure_ui()


func setup(
	p_player: Node3D,
	p_crowd_manager: Node = null,
	p_missions_manager: Node = null
) -> void:
	layer = HUD_LAYER_INDEX
	_player = p_player
	_crowd_manager = p_crowd_manager
	_missions_manager = p_missions_manager
	if load_osm_secondary_streets and _osm_secondary_polylines.is_empty():
		_load_osm_secondary_streets()
	_ensure_ui()
	_refresh_radar_state(0.0)


func set_player(p_player: Node3D) -> void:
	_player = p_player


func set_crowd_manager(p_crowd_manager: Node) -> void:
	_crowd_manager = p_crowd_manager


func set_missions_manager(p_missions_manager: Node) -> void:
	_missions_manager = p_missions_manager


func set_radar_range_meters(range_m: float) -> void:
	radar_range_meters = clampf(range_m, 60.0, 320.0)


func set_hud_visible(is_visible: bool) -> void:
	visible = is_visible
	if _hud_root != null and is_instance_valid(_hud_root):
		_hud_root.visible = is_visible


func get_current_street_name() -> String:
	return _current_street_text


func _process(delta: float) -> void:
	if not visible:
		return
	if not _ui_built:
		_ensure_ui()
	_sim_time += delta
	_refresh_radar_state(delta)


# =============================================================================
# UI CONSTRUCTION
# =============================================================================

func _ensure_ui() -> void:
	if _ui_built and _hud_root != null and is_instance_valid(_hud_root):
		return
	_ui_built = true

	_hud_root = Control.new()
	_hud_root.name = "HarareMinimapRoot"
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# Bottom-left anchor stack: 180x180 radar + 6px gap + 24px street pill
	var total_h: float = RADAR_SIZE_PX + STREET_LABEL_GAP_PX + STREET_LABEL_HEIGHT_PX
	var stack_holder := Control.new()
	stack_holder.name = "BottomLeftRadarHolder"
	stack_holder.anchor_left = 0.0
	stack_holder.anchor_right = 0.0
	stack_holder.anchor_top = 1.0
	stack_holder.anchor_bottom = 1.0
	stack_holder.offset_left = HUD_MARGIN_PX
	stack_holder.offset_right = HUD_MARGIN_PX + RADAR_SIZE_PX
	stack_holder.offset_top = -(HUD_MARGIN_PX + total_h)
	stack_holder.offset_bottom = -HUD_MARGIN_PX
	stack_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(stack_holder)

	# 1. Rounded dark-glass 180x180 radar frame with gold/amber Harare border
	_radar_panel = PanelContainer.new()
	_radar_panel.name = "RadarGlassFrame"
	_radar_panel.position = Vector2.ZERO
	_radar_panel.size = Vector2(RADAR_SIZE_PX, RADAR_SIZE_PX)
	_radar_panel.custom_minimum_size = Vector2(RADAR_SIZE_PX, RADAR_SIZE_PX)
	_radar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar_panel.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
	_radar_panel.add_theme_stylebox_override("panel", _make_radar_panel_style())
	stack_holder.add_child(_radar_panel)

	# Clipped inner viewport so avenues/blips stay inside the rounded glass frame
	var clip_panel := PanelContainer.new()
	clip_panel.name = "RadarInnerClip"
	clip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_panel.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	clip_panel.add_theme_stylebox_override("panel", _make_inner_clip_style())
	_radar_panel.add_child(clip_panel)

	_radar_canvas = _HarareRadarCanvas.new()
	_radar_canvas.name = "HarareRadarCanvas"
	_radar_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_radar_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_radar_canvas.avenues = HARARE_AVENUES
	_radar_canvas.secondary_polylines = _osm_secondary_polylines
	clip_panel.add_child(_radar_canvas)

	# Unclipped border overlay + orbiting 'N' compass badge on top of radar rim
	_compass_overlay = _HarareCompassOverlay.new()
	_compass_overlay.name = "HarareCompassOverlay"
	_compass_overlay.position = Vector2.ZERO
	_compass_overlay.size = Vector2(RADAR_SIZE_PX, RADAR_SIZE_PX)
	_compass_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack_holder.add_child(_compass_overlay)

	# 2. Compact street-name pill directly beneath the radar
	_street_pill = PanelContainer.new()
	_street_pill.name = "StreetNamePill"
	_street_pill.position = Vector2(0.0, RADAR_SIZE_PX + STREET_LABEL_GAP_PX)
	_street_pill.size = Vector2(RADAR_SIZE_PX, STREET_LABEL_HEIGHT_PX)
	_street_pill.custom_minimum_size = Vector2(RADAR_SIZE_PX, STREET_LABEL_HEIGHT_PX)
	_street_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_street_pill.add_theme_stylebox_override("panel", _make_street_pill_style())
	stack_holder.add_child(_street_pill)

	_street_label = Label.new()
	_street_label.name = "StreetNameLabel"
	_street_label.text = _current_street_text
	_street_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_street_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_street_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_street_label.clip_text = true
	_street_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_street_label.add_theme_font_size_override("font_size", 10)
	_street_label.add_theme_color_override("font_color", COLOR_TEXT_STREET)
	_street_pill.add_child(_street_label)


func _make_radar_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_GLASS_BG
	sb.border_color = COLOR_GOLD_BORDER
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = RADAR_CORNER_RADIUS
	sb.corner_radius_top_right = RADAR_CORNER_RADIUS
	sb.corner_radius_bottom_left = RADAR_CORNER_RADIUS
	sb.corner_radius_bottom_right = RADAR_CORNER_RADIUS
	sb.content_margin_left = 2.0
	sb.content_margin_right = 2.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


func _make_inner_clip_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_GLASS_INNER
	var inner_r: int = maxi(RADAR_CORNER_RADIUS - 2, 4)
	sb.corner_radius_top_left = inner_r
	sb.corner_radius_top_right = inner_r
	sb.corner_radius_bottom_left = inner_r
	sb.corner_radius_bottom_right = inner_r
	return sb


func _make_street_pill_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_LABEL_BG
	sb.border_color = COLOR_GOLD_DIM
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	return sb


# =============================================================================
# LIVE DATA SAMPLING & STATE UPDATE
# =============================================================================

func _refresh_radar_state(delta: float) -> void:
	if _radar_canvas == null or not is_instance_valid(_radar_canvas):
		return

	var player_pos: Vector3 = _sample_player_position()
	var player_xz := Vector2(player_pos.x, player_pos.z)
	var forward_xz: Vector2 = _sample_player_forward_xz()

	var crowd_pts: PackedVector2Array = _sample_crowd_positions_xz(player_xz)
	var hero_entries: Array[Dictionary] = _sample_hero_positions_xz()
	var mission_wp: Dictionary = _sample_active_mission_waypoint()

	_radar_canvas.player_xz = player_xz
	_radar_canvas.forward_xz = forward_xz
	_radar_canvas.radar_range_m = radar_range_meters
	_radar_canvas.sim_time = _sim_time
	_radar_canvas.crowd_positions_xz = crowd_pts
	_radar_canvas.hero_entries = hero_entries
	_radar_canvas.has_mission_waypoint = bool(mission_wp.get("valid", false))
	_radar_canvas.mission_waypoint_xz = mission_wp.get("pos_xz", Vector2.ZERO) as Vector2
	_radar_canvas.queue_redraw()

	if _compass_overlay != null and is_instance_valid(_compass_overlay):
		_compass_overlay.forward_xz = forward_xz
		_compass_overlay.queue_redraw()

	_street_refresh_accum += delta
	if _street_refresh_accum >= 0.25 or delta == 0.0:
		_street_refresh_accum = 0.0
		var next_street: String = _resolve_street_label(player_xz)
		if next_street != _current_street_text:
			_current_street_text = next_street
			if _street_label != null and is_instance_valid(_street_label):
				_street_label.text = _current_street_text


func _sample_player_position() -> Vector3:
	if _player != null and is_instance_valid(_player):
		return _player.global_position if _player.is_inside_tree() else _player.position
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var cam: Camera3D = vp.get_camera_3d()
			if cam != null and is_instance_valid(cam):
				return cam.global_position
	return Vector3(-519.2, 0.0, 268.0)


func _sample_player_forward_xz() -> Vector2:
	if not rotate_with_heading:
		return Vector2(0.0, -1.0)

	# Prefer active Camera3D yaw (GTA-style radar aligned to view direction)
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var cam: Camera3D = vp.get_camera_3d()
			if cam != null and is_instance_valid(cam):
				var cf: Vector3 = -cam.global_basis.z
				var cf2 := Vector2(cf.x, cf.z)
				if cf2.length_squared() > 0.0001:
					return cf2.normalized()

	# Fallback to player node forward basis (-Z in Godot 3D)
	if _player != null and is_instance_valid(_player):
		var pf: Vector3 = -(_player.global_basis.z if _player.is_inside_tree() else _player.basis.z)
		var pf2 := Vector2(pf.x, pf.z)
		if pf2.length_squared() > 0.0001:
			return pf2.normalized()

	return Vector2(0.0, -1.0)


func _sample_crowd_positions_xz(player_xz: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if _crowd_manager == null or not is_instance_valid(_crowd_manager):
		return out

	var max_dist_sq: float = (radar_range_meters * 1.08) * (radar_range_meters * 1.08)

	# Primary path: inspect V5NPCCrowdManager's HarareCrowdNPCs container directly
	var crowd_root: Node = _crowd_manager.get_node_or_null("HarareCrowdNPCs")
	if crowd_root != null:
		for child: Node in crowd_root.get_children():
			if not (child is Node3D):
				continue
			var n3: Node3D = child as Node3D
			if not n3.visible:
				continue
			var p: Vector3 = n3.global_position if n3.is_inside_tree() else n3.position
			var dx: float = p.x - player_xz.x
			var dz: float = p.z - player_xz.y
			if dx * dx + dz * dz <= max_dist_sq:
				out.append(Vector2(p.x, p.z))
		return out

	# Fallback path: custom method if a different crowd manager implementation is passed
	if _crowd_manager.has_method("get_active_crowd_positions"):
		var raw_v: Variant = _crowd_manager.call("get_active_crowd_positions")
		if raw_v is Array:
			for item: Variant in (raw_v as Array):
				if item is Vector3:
					var v3: Vector3 = item as Vector3
					var dx2: float = v3.x - player_xz.x
					var dz2: float = v3.z - player_xz.y
					if dx2 * dx2 + dz2 * dz2 <= max_dist_sq:
						out.append(Vector2(v3.x, v3.z))
	return out


func _sample_hero_positions_xz() -> Array[Dictionary]:
	var heroes: Array[Dictionary] = []
	var found_aria: bool = false
	var found_jacket: bool = false

	if _crowd_manager != null and is_instance_valid(_crowd_manager):
		if _crowd_manager.has_method("get_hero_npc_node"):
			var aria_v: Variant = _crowd_manager.call("get_hero_npc_node", "hero_aria_blake")
			if aria_v is Node3D and is_instance_valid(aria_v):
				var an: Node3D = aria_v as Node3D
				var ap: Vector3 = an.global_position if an.is_inside_tree() else an.position
				heroes.append({"id": "hero_aria_blake", "label": "A", "pos_xz": Vector2(ap.x, ap.z)})
				found_aria = true

			var jacket_v: Variant = _crowd_manager.call("get_hero_npc_node", "hero_jacket_man")
			if jacket_v is Node3D and is_instance_valid(jacket_v):
				var jn: Node3D = jacket_v as Node3D
				var jp: Vector3 = jn.global_position if jn.is_inside_tree() else jn.position
				heroes.append({"id": "hero_jacket_man", "label": "J", "pos_xz": Vector2(jp.x, jp.z)})
				found_jacket = true

		# Pick up any additional hero nodes under HeroStoryNPCs
		var heroes_root: Node = _crowd_manager.get_node_or_null("HeroStoryNPCs")
		if heroes_root != null:
			for child: Node in heroes_root.get_children():
				if not (child is Node3D):
					continue
				var hn: Node3D = child as Node3D
				var hname: String = hn.name.to_lower()
				if found_aria and hname.contains("aria"):
					continue
				if found_jacket and (hname.contains("jacket") or hname.contains("viper")):
					continue
				var hp: Vector3 = hn.global_position if hn.is_inside_tree() else hn.position
				heroes.append({"id": hn.name, "label": "H", "pos_xz": Vector2(hp.x, hp.z)})

	if not found_aria:
		heroes.append({
			"id": "hero_aria_blake",
			"label": "A",
			"pos_xz": Vector2(HERO_ARIA_FALLBACK_POS.x, HERO_ARIA_FALLBACK_POS.z),
		})
	if not found_jacket:
		heroes.append({
			"id": "hero_jacket_man",
			"label": "J",
			"pos_xz": Vector2(HERO_JACKET_FALLBACK_POS.x, HERO_JACKET_FALLBACK_POS.z),
		})
	return heroes


func _sample_active_mission_waypoint() -> Dictionary:
	if _missions_manager == null or not is_instance_valid(_missions_manager):
		return {"valid": false, "pos_xz": Vector2.ZERO}

	# Check if there is an active mission first
	var active_mission: Dictionary = {}
	if _missions_manager.has_method("get_active_mission"):
		var mv: Variant = _missions_manager.call("get_active_mission")
		if mv is Dictionary:
			active_mission = mv as Dictionary

	if active_mission.is_empty():
		return {"valid": false, "pos_xz": Vector2.ZERO}

	# Prefer live waypoint method if available on V5HarareMissions
	if _missions_manager.has_method("get_active_waypoint_world_pos"):
		var wp_v: Variant = _missions_manager.call("get_active_waypoint_world_pos")
		if wp_v is Vector3:
			var wp3: Vector3 = wp_v as Vector3
			return {"valid": true, "pos_xz": Vector2(wp3.x, wp3.z)}

	if _missions_manager.has_method("_get_active_waypoint_world_pos"):
		var wp_priv: Variant = _missions_manager.call("_get_active_waypoint_world_pos")
		if wp_priv is Vector3:
			var wp3p: Vector3 = wp_priv as Vector3
			if wp3p != Vector3.ZERO:
				return {"valid": true, "pos_xz": Vector2(wp3p.x, wp3p.z)}

	# Parse directly from active_mission dictionary
	var objs_v: Variant = active_mission.get("objectives", [])
	if objs_v is Array:
		var objs: Array = objs_v as Array
		var idx: int = int(active_mission.get("active_objective_index", 0))
		if idx >= 0 and idx < objs.size() and objs[idx] is Dictionary:
			var obj: Dictionary = objs[idx] as Dictionary
			var target_npc: String = str(obj.get("target_npc_id", ""))
			if not target_npc.is_empty() and _crowd_manager != null and is_instance_valid(_crowd_manager):
				if _crowd_manager.has_method("get_hero_npc_node"):
					var hv: Variant = _crowd_manager.call("get_hero_npc_node", target_npc)
					if hv is Node3D and is_instance_valid(hv):
						var hn: Node3D = hv as Node3D
						var hp: Vector3 = hn.global_position if hn.is_inside_tree() else hn.position
						return {"valid": true, "pos_xz": Vector2(hp.x, hp.z)}

			var p_vec: Variant = obj.get("position_vec3", null)
			if p_vec is Vector3:
				var v3: Vector3 = p_vec as Vector3
				return {"valid": true, "pos_xz": Vector2(v3.x, v3.z)}

			var p_raw: Variant = obj.get("position", null)
			if p_raw is Array and (p_raw as Array).size() >= 3:
				var arr: Array = p_raw as Array
				return {"valid": true, "pos_xz": Vector2(float(arr[0]), float(arr[2]))}

	return {"valid": false, "pos_xz": Vector2.ZERO}


func _resolve_street_label(player_xz: Vector2) -> String:
	# 1. Joina City North Entrance Plaza (player spawn & Aria Blake terrace)
	if player_xz.x >= JOINA_PLAZA_MIN_XZ.x and player_xz.x <= JOINA_PLAZA_MAX_XZ.x \
	and player_xz.y >= JOINA_PLAZA_MIN_XZ.y and player_xz.y <= JOINA_PLAZA_MAX_XZ.y:
		return "Joina City Plaza — Harare CBD"

	# 2. Joina City Mall interior / podium footprint
	if absf(player_xz.x - JOINA_CENTER_XZ.x) <= JOINA_HALF_EXTENTS.x + 2.0 \
	and absf(player_xz.y - JOINA_CENTER_XZ.y) <= JOINA_HALF_EXTENTS.y + 2.0:
		return "Joina City Mall — Harare CBD"

	# 3. Speke Ave Construction Zone (Jacket Man corner)
	if player_xz.distance_to(CONSTRUCTION_ZONE_POS_XZ) <= 28.0:
		return "Speke Ave — Construction Zone"

	# 4. Closest major Harare CBD avenue
	var best_name: String = "Harare CBD"
	var best_dist: float = STREET_SNAP_MAX_DIST_M
	for ave: Dictionary in HARARE_AVENUES:
		var pts: Array = ave.get("points", []) as Array
		var d: float = _distance_to_polyline(player_xz, pts)
		if d < best_dist:
			best_dist = d
			best_name = str(ave.get("name", "Harare CBD"))
	return best_name


static func _distance_to_polyline(p: Vector2, pts: Array) -> float:
	if pts.size() < 2:
		return INF
	var min_d: float = INF
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i] as Vector2
		var b: Vector2 = pts[i + 1] as Vector2
		var ab: Vector2 = b - a
		var len_sq: float = ab.length_squared()
		var t: float = 0.0
		if len_sq > 0.0001:
			t = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * t
		var d: float = p.distance_to(closest)
		if d < min_d:
			min_d = d
	return min_d


# =============================================================================
# OPTIONAL OSM SECONDARY STREET LOADER (FOR SUBTLE CBD CONTEXT)
# =============================================================================

func _load_osm_secondary_streets() -> void:
	_osm_secondary_polylines.clear()
	var json_text: String = ""
	if FileAccess.file_exists(OSM_CBD_JSON_PATH):
		json_text = FileAccess.get_file_as_string(OSM_CBD_JSON_PATH)
	else:
		var abs_path: String = ProjectSettings.globalize_path(OSM_CBD_JSON_PATH)
		if FileAccess.file_exists(abs_path):
			json_text = FileAccess.get_file_as_string(abs_path)
	if json_text.is_empty():
		return

	var parsed: Variant = JSON.parse_string(json_text)
	if not (parsed is Dictionary):
		return
	var root_dict: Dictionary = parsed as Dictionary
	var roads_v: Variant = root_dict.get("roads", root_dict.get("ways", []))
	if not (roads_v is Array):
		return

	var m_per_lon: float = 111320.0 * cos(deg_to_rad(ORIGIN_LAT))
	var roads: Array = roads_v as Array
	for r_item: Variant in roads:
		if not (r_item is Dictionary):
			continue
		var r_dict: Dictionary = r_item as Dictionary
		var kind: String = str(r_dict.get("kind", r_dict.get("highway", ""))).to_lower()
		if kind == "footway" or kind == "path" or kind == "steps" or kind == "cycleway":
			continue

		var coords_v: Variant = r_dict.get("points", r_dict.get("coords", r_dict.get("nodes", [])))
		if not (coords_v is Array):
			continue
		var coords: Array = coords_v as Array
		if coords.size() < 2:
			continue

		var poly := PackedVector2Array()
		for pt_v: Variant in coords:
			if pt_v is Array and (pt_v as Array).size() >= 2:
				var pa: Array = pt_v as Array
				var a0: float = float(pa[0])
				var a1: float = float(pa[1])
				# Support both [lat, lon] (abs < 90) and pre-projected [x, z]
				if absf(a0) <= 90.0 and absf(a1) <= 180.0 and a0 < 0.0 and a1 > 0.0:
					poly.append(Vector2((a1 - ORIGIN_LON) * m_per_lon, -(a0 - ORIGIN_LAT) * M_PER_DEG_LAT))
				else:
					poly.append(Vector2(a0, a1))
			elif pt_v is Dictionary:
				var pd: Dictionary = pt_v as Dictionary
				if pd.has("lat") and pd.has("lon"):
					var lat: float = float(pd["lat"])
					var lon: float = float(pd["lon"])
					poly.append(Vector2((lon - ORIGIN_LON) * m_per_lon, -(lat - ORIGIN_LAT) * M_PER_DEG_LAT))
				elif pd.has("x") and pd.has("z"):
					poly.append(Vector2(float(pd["x"]), float(pd["z"])))
		if poly.size() >= 2:
			_osm_secondary_polylines.append(poly)


# =============================================================================
# INNER CLASS: CLIPPED RADAR MAP CANVAS
# =============================================================================

class _HarareRadarCanvas extends Control:
	var avenues: Array[Dictionary] = []
	var secondary_polylines: Array[PackedVector2Array] = []
	var player_xz: Vector2 = Vector2(-519.2, 268.0)
	var forward_xz: Vector2 = Vector2(0.0, -1.0)
	var radar_range_m: float = DEFAULT_RADAR_RANGE_M
	var sim_time: float = 0.0

	var crowd_positions_xz: PackedVector2Array = PackedVector2Array()
	var hero_entries: Array[Dictionary] = []
	var has_mission_waypoint: bool = false
	var mission_waypoint_xz: Vector2 = Vector2.ZERO


	func _world_to_radar(world_xz: Vector2, center: Vector2, px_per_m: float, right_xz: Vector2) -> Vector2:
		var delta: Vector2 = world_xz - player_xz
		var lx: float = delta.dot(right_xz)
		var ly: float = -delta.dot(forward_xz)
		return center + Vector2(lx, ly) * px_per_m


	func _draw() -> void:
		if size.x < 16.0 or size.y < 16.0:
			return

		var center: Vector2 = size * 0.5
		var half_min: float = minf(size.x, size.y) * 0.5
		var px_per_m: float = half_min / maxf(radar_range_m, 10.0)
		var right_xz := Vector2(-forward_xz.y, forward_xz.x)

		# 1. Subtle radar range rings & crosshairs
		draw_arc(center, half_min * 0.48, 0.0, TAU, 40, COLOR_GRID_RING, 1.0, true)
		draw_arc(center, half_min * 0.86, 0.0, TAU, 48, COLOR_GRID_RING, 1.0, true)
		draw_line(center + Vector2(-half_min, 0.0), center + Vector2(half_min, 0.0), Color(0.86, 0.71, 0.30, 0.06), 1.0)
		draw_line(center + Vector2(0.0, -half_min), center + Vector2(0.0, half_min), Color(0.86, 0.71, 0.30, 0.06), 1.0)

		# 2. Secondary OSM street context (subtle)
		var cull_dist_sq: float = (radar_range_m * 1.65) * (radar_range_m * 1.65)
		for poly: PackedVector2Array in secondary_polylines:
			var n: int = poly.size()
			if n < 2:
				continue
			for i in range(n - 1):
				var p0: Vector2 = poly[i]
				var p1: Vector2 = poly[i + 1]
				var mid: Vector2 = (p0 + p1) * 0.5
				if (mid - player_xz).length_squared() > cull_dist_sq:
					continue
				var s0: Vector2 = _world_to_radar(p0, center, px_per_m, right_xz)
				var s1: Vector2 = _world_to_radar(p1, center, px_per_m, right_xz)
				draw_line(s0, s1, COLOR_ROAD_SECONDARY, 1.4, true)

		# 3. Primary Harare CBD Avenues (Samora Machel, Jason Moyo, Speke, Julius Nyerere, First St)
		for ave: Dictionary in avenues:
			var pts: Array = ave.get("points", []) as Array
			if pts.size() < 2:
				continue
			var road_w: float = float(ave.get("width", 4.0))
			var is_blvd: bool = bool(ave.get("boulevard", false))
			var screen_pts := PackedVector2Array()
			for pt_v: Variant in pts:
				screen_pts.append(_world_to_radar(pt_v as Vector2, center, px_per_m, right_xz))

			var road_col: Color = COLOR_ROAD_BOULEVARD if is_blvd else COLOR_ROAD_PRIMARY
			draw_polyline(screen_pts, Color(0.02, 0.04, 0.08, 0.65), road_w + 2.0, true)
			draw_polyline(screen_pts, road_col, road_w, true)
			if is_blvd:
				draw_polyline(screen_pts, COLOR_ROAD_CENTERLINE, 1.0, true)

		# 4. Joina City footprint (podium + atrium + gold architectural rim)
		_draw_joina_city_footprint(center, px_per_m, right_xz)

		# 5. Nearby Harare Crowd NPCs (subtle cyan/white dots)
		for npc_xz: Vector2 in crowd_positions_xz:
			var sp: Vector2 = _world_to_radar(npc_xz, center, px_per_m, right_xz)
			if sp.x < -4.0 or sp.x > size.x + 4.0 or sp.y < -4.0 or sp.y > size.y + 4.0:
				continue
			draw_circle(sp, 3.6, COLOR_CROWD_HALO)
			draw_circle(sp, 2.0, COLOR_CROWD_DOT)

		# 6. Hero Story NPCs (Aria Blake & Jacket Man — bright gold diamonds)
		for hero: Dictionary in hero_entries:
			var h_xz: Vector2 = hero.get("pos_xz", Vector2.ZERO) as Vector2
			var dist_m: float = h_xz.distance_to(player_xz)
			var sp: Vector2 = _world_to_radar(h_xz, center, px_per_m, right_xz)
			var clamped_r: float = half_min - 9.0
			var offset: Vector2 = sp - center
			if offset.length() <= clamped_r:
				_draw_gold_diamond(sp, 5.2, 1.0)
			elif dist_m <= HERO_EDGE_MAX_DIST_M:
				var edge_pt: Vector2 = center + offset.normalized() * clamped_r
				_draw_gold_diamond(edge_pt, 3.8, 0.78)

		# 7. Active Mission Waypoint (pulsing amber ring, clamped to rim if distant)
		if has_mission_waypoint:
			_draw_mission_waypoint(center, half_min, px_per_m, right_xz)

		# 8. Center Directional Player Arrow (white/gold)
		_draw_player_arrow(center)


	func _draw_joina_city_footprint(center: Vector2, px_per_m: float, right_xz: Vector2) -> void:
		var j_center: Vector2 = _world_to_radar(JOINA_CENTER_XZ, center, px_per_m, right_xz)
		if j_center.distance_to(center) > size.x * 1.4:
			return

		var hx: float = JOINA_HALF_EXTENTS.x
		var hz: float = JOINA_HALF_EXTENTS.y
		var podium_corners: PackedVector2Array = PackedVector2Array([
			_world_to_radar(JOINA_CENTER_XZ + Vector2(-hx, -hz), center, px_per_m, right_xz),
			_world_to_radar(JOINA_CENTER_XZ + Vector2(hx, -hz), center, px_per_m, right_xz),
			_world_to_radar(JOINA_CENTER_XZ + Vector2(hx, hz), center, px_per_m, right_xz),
			_world_to_radar(JOINA_CENTER_XZ + Vector2(-hx, hz), center, px_per_m, right_xz),
		])
		draw_colored_polygon(podium_corners, COLOR_JOINA_FILL)
		var podium_loop: PackedVector2Array = podium_corners.duplicate()
		podium_loop.append(podium_corners[0])
		draw_polyline(podium_loop, COLOR_JOINA_OUTLINE, 1.5, true)

		# Inner atrium skylight footprint
		var ahx: float = JOINA_ATRIUM_HALF_EXTENTS.x
		var ahz: float = JOINA_ATRIUM_HALF_EXTENTS.y
		var atrium_corners: PackedVector2Array = PackedVector2Array([
			_world_to_radar(JOINA_CENTER_XZ + Vector2(-ahx, -ahz), center, px_per_m, right_xz),
			_world_to_radar(JOINA_CENTER_XZ + Vector2(ahx, -ahz), center, px_per_m, right_xz),
			_world_to_radar(JOINA_CENTER_XZ + Vector2(ahx, ahz), center, px_per_m, right_xz),
			_world_to_radar(JOINA_CENTER_XZ + Vector2(-ahx, ahz), center, px_per_m, right_xz),
		])
		draw_colored_polygon(atrium_corners, COLOR_JOINA_ATRIUM)
		var atrium_loop: PackedVector2Array = atrium_corners.duplicate()
		atrium_loop.append(atrium_corners[0])
		draw_polyline(atrium_loop, Color(0.95, 0.76, 0.28, 0.50), 1.0, true)

		# Subtle "JOINA" micro-label when footprint is visible near center
		var font: Font = ThemeDB.fallback_font
		if font != null and j_center.x > 16.0 and j_center.x < size.x - 16.0 and j_center.y > 16.0 and j_center.y < size.y - 16.0:
			var lbl: String = "JOINA"
			var tsz: Vector2 = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
			draw_string(font, j_center + Vector2(-tsz.x * 0.5, tsz.y * 0.32), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.88, 0.50, 0.85))


	func _draw_gold_diamond(pos: Vector2, radius: float, alpha_mult: float) -> void:
		var pts := PackedVector2Array([
			pos + Vector2(0.0, -radius),
			pos + Vector2(radius * 0.82, 0.0),
			pos + Vector2(0.0, radius),
			pos + Vector2(-radius * 0.82, 0.0),
		])
		var glow_col := Color(1.0, 0.82, 0.24, 0.28 * alpha_mult)
		draw_circle(pos, radius + 2.4, glow_col)
		draw_colored_polygon(pts, Color(1.0, 0.86, 0.34, alpha_mult))
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, Color(0.14, 0.09, 0.02, 0.92 * alpha_mult), 1.3, true)


	func _draw_mission_waypoint(center: Vector2, half_min: float, px_per_m: float, right_xz: Vector2) -> void:
		var raw_pt: Vector2 = _world_to_radar(mission_waypoint_xz, center, px_per_m, right_xz)
		var offset: Vector2 = raw_pt - center
		var clamp_r: float = half_min - 11.0
		var is_clamped: bool = offset.length() > clamp_r
		var draw_pt: Vector2 = center + offset.normalized() * clamp_r if is_clamped else raw_pt

		var pulse_phase: float = fmod(sim_time * 1.45, 1.0)
		var pulse_r: float = lerpf(5.0, 14.5, pulse_phase)
		var pulse_alpha: float = (1.0 - pulse_phase) * 0.88

		# Expanding pulsing amber ring
		draw_arc(draw_pt, pulse_r, 0.0, TAU, 28, Color(COLOR_AMBER_PULSE.r, COLOR_AMBER_PULSE.g, COLOR_AMBER_PULSE.b, pulse_alpha), 2.0, true)
		# Steady inner amber ring + bright core
		draw_circle(draw_pt, 5.2, Color(1.0, 0.68, 0.16, 0.26))
		draw_arc(draw_pt, 5.2, 0.0, TAU, 24, COLOR_AMBER_PULSE, 1.8, true)
		draw_circle(draw_pt, 2.2, COLOR_GOLD_BRIGHT)


	func _draw_player_arrow(center: Vector2) -> void:
		# Subtle dark backing shadow
		var shadow_pts := PackedVector2Array([
			center + Vector2(0.0, -7.8) + Vector2(0.0, 1.2),
			center + Vector2(6.0, 6.2) + Vector2(0.0, 1.2),
			center + Vector2(0.0, 3.0) + Vector2(0.0, 1.2),
			center + Vector2(-6.0, 6.2) + Vector2(0.0, 1.2),
		])
		draw_colored_polygon(shadow_pts, Color(0.0, 0.0, 0.0, 0.55))

		# White/gold directional chevron pointing UP (heading direction)
		var arrow_pts := PackedVector2Array([
			center + Vector2(0.0, -7.5),
			center + Vector2(5.6, 5.8),
			center + Vector2(0.0, 2.8),
			center + Vector2(-5.6, 5.8),
		])
		draw_colored_polygon(arrow_pts, COLOR_PLAYER_FILL)
		var outline := arrow_pts.duplicate()
		outline.append(arrow_pts[0])
		draw_polyline(outline, COLOR_PLAYER_OUTLINE, 1.5, true)


# =============================================================================
# INNER CLASS: ORBITING TRUE-NORTH ('N') COMPASS INDICATOR OVERLAY
# =============================================================================

class _HarareCompassOverlay extends Control:
	var forward_xz: Vector2 = Vector2(0.0, -1.0)


	func _draw() -> void:
		if size.x < 16.0 or size.y < 16.0:
			return

		var center: Vector2 = size * 0.5
		var right_xz := Vector2(-forward_xz.y, forward_xz.x)
		var north_world := Vector2(0.0, -1.0)
		var north_dir := Vector2(north_world.dot(right_xz), -north_world.dot(forward_xz))
		if north_dir.length_squared() < 0.0001:
			north_dir = Vector2(0.0, -1.0)
		else:
			north_dir = north_dir.normalized()

		# Project onto rounded-square perimeter so 'N' hugs the gold radar border smoothly
		var half_w: float = size.x * 0.5 - 1.0
		var half_h: float = size.y * 0.5 - 1.0
		var scale_x: float = half_w / maxf(absf(north_dir.x), 0.0001)
		var scale_y: float = half_h / maxf(absf(north_dir.y), 0.0001)
		var border_t: float = minf(scale_x, scale_y)
		var badge_pos: Vector2 = center + north_dir * border_t

		# Clamp slightly inward from extreme corners to match rounded corner radius
		var inset: float = 9.0
		badge_pos.x = clampf(badge_pos.x, inset, size.x - inset)
		badge_pos.y = clampf(badge_pos.y, inset, size.y - inset)

		var badge_r: float = 9.5
		draw_circle(badge_pos, badge_r + 1.0, Color(0.0, 0.0, 0.0, 0.45))
		draw_circle(badge_pos, badge_r, COLOR_COMPASS_BG)
		draw_arc(badge_pos, badge_r, 0.0, TAU, 24, COLOR_GOLD_BORDER, 1.5, true)

		var font: Font = ThemeDB.fallback_font
		if font != null:
			var tsz: Vector2 = font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			draw_string(
				font,
				badge_pos + Vector2(-tsz.x * 0.5, tsz.y * 0.30),
				"N",
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				10,
				COLOR_GOLD_BRIGHT
			)

extends Node3D
class_name V4EnterableInteriors
## No Way Home (Godot 4.3) — Subagent 6 (MAP-10 / MAP-28 / #41)
## Textured, zero-blockout Enterable Public Building & Doorway System for 8 priority Harare buildings:
##   1. Eastgate Centre (biomimetic atrium concourse, shops, skylight)
##   2. Joina City (multi-level mall lobby, escalators/plaza, shops)
##   3. Highlands Park — Pick n Pay (grocery aisles, checkout counters, warm lighting)
##   4. Westgate Mall (fountain court atrium & retail arcade)
##   5. Sam Levy's Village (Borrowdale courtyard arcade & cafe interior)
##   6. Mbare Musika (covered market stalls, produce stands, bustling shelter)
##   7. Reserve Bank of Zimbabwe (Public Forecourt & Main Lobby)
##   8. Ridgeway Safehouse (crew planning table, weapon locker, bed/rest time-advance, garage door)

signal interior_entered(interior_id: String, display_name: String)
signal interior_exited(interior_id: String, return_world_pos: Vector3)
signal safehouse_interaction(station_id: String, message: String)
signal safehouse_time_advanced(new_preset_name: String)

const INTERIOR_BASE_Y: float = -120.0
const INTERIOR_STRIDE_X: float = 200.0
const DOOR_TRIGGER_RADIUS_M: float = 3.5
const STATION_TRIGGER_RADIUS_M: float = 2.8
const MIN_MATTE_ROUGHNESS: float = 0.66
const MAX_MATTE_METALLIC: float = 0.14

const BUILDING_DEFINITIONS: Array[Dictionary] = [
	{
		"id": "eastgate_centre",
		"name": "Eastgate Centre",
		"interior_title": "Eastgate Centre — Biomimetic Atrium",
		"district": "Central CBD",
		"door_world_pos": [158.96, 0.0, 298.38],
		"door_yaw_deg": 0.0,
		"room_size": [36.0, 14.0, 22.0],
		"accent_color": Color(0.84, 0.45, 0.24)
	},
	{
		"id": "joina_city",
		"name": "Joina City",
		"interior_title": "Joina City — Multi-Level Mall Lobby",
		"district": "Central CBD",
		"door_world_pos": [-572.26, 0.0, 313.49],
		"door_yaw_deg": 0.0,
		"room_size": [34.0, 13.0, 24.0],
		"accent_color": Color(0.24, 0.68, 0.88)
	},
	{
		"id": "highlands_park_pick_n_pay",
		"name": "Highlands Park — Pick n Pay",
		"interior_title": "Highlands Park — Pick n Pay Supermarket",
		"district": "Highlands Park",
		"door_world_pos": [4062.96, 0.0, -3271.21],
		"door_yaw_deg": 18.0,
		"room_size": [30.0, 6.5, 22.0],
		"accent_color": Color(0.16, 0.42, 0.78)
	},
	{
		"id": "westgate_mall",
		"name": "Westgate Mall",
		"interior_title": "Westgate Mall — Fountain Court Atrium",
		"district": "Westgate",
		"door_world_pos": [-8315.83, 0.0, -6770.70],
		"door_yaw_deg": -22.0,
		"room_size": [32.0, 11.0, 24.0],
		"accent_color": Color(0.20, 0.74, 0.72)
	},
	{
		"id": "sam_levys_village",
		"name": "Sam Levy's Village",
		"interior_title": "Sam Levy's Village — Courtyard Arcade & Cafe",
		"district": "Borrowdale",
		"door_world_pos": [3952.82, 0.0, -7582.43],
		"door_yaw_deg": 0.0,
		"room_size": [28.0, 7.5, 20.0],
		"accent_color": Color(0.82, 0.62, 0.30)
	},
	{
		"id": "mbare_musika",
		"name": "Mbare Musika",
		"interior_title": "Mbare Musika — Covered Produce Market",
		"district": "Mbare",
		"door_world_pos": [-1451.84, 0.0, 3292.99],
		"door_yaw_deg": 0.0,
		"room_size": [34.0, 7.5, 24.0],
		"accent_color": Color(0.90, 0.56, 0.18)
	},
	{
		"id": "rbz_lobby",
		"name": "Reserve Bank of Zimbabwe",
		"interior_title": "Reserve Bank of Zimbabwe — Main Lobby",
		"district": "Central CBD",
		"door_world_pos": [-360.31, 0.0, -253.99],
		"door_yaw_deg": 0.0,
		"room_size": [34.0, 12.0, 24.0],
		"accent_color": Color(0.86, 0.72, 0.34)
	},
	{
		"id": "ridgeway_safehouse",
		"name": "Ridgeway Safehouse",
		"interior_title": "Ridgeway Safehouse — Crew HQ",
		"district": "Ridgeway",
		"door_world_pos": [5703.55, 0.0, -3382.31],
		"door_yaw_deg": 10.0,
		"room_size": [22.0, 5.2, 16.0],
		"accent_color": Color(0.28, 0.84, 0.48)
	}
]

@export var auto_build_on_ready: bool = true
@export var transition_fade_seconds: float = 0.16

var _ground_height_callable: Callable = Callable()
var _doors_root: Node3D = null
var _interiors_root: Node3D = null
var _ui_layer: CanvasLayer = null
var _prompt_panel: PanelContainer = null
var _prompt_label: Label = null
var _fade_rect: ColorRect = null

var _mat_cache: Dictionary = {}
var _noise_cache: Dictionary = {}
var _texture_cache: Dictionary = {}

# Runtime interaction registry: Array of Dictionaries describing exterior doors, exit doors, and safehouse stations
var _interactables: Array[Dictionary] = []
var _interior_registry: Dictionary = {}
var _beacon_rings: Array[MeshInstance3D] = []

var _active_interior_id: String = ""
var _return_world_pos: Vector3 = Vector3.ZERO
var _return_yaw_rad: float = 0.0
var _active_interactable: Dictionary = {}
var _is_transitioning: bool = false
var _e_key_was_down: bool = false
var _pulse_time: float = 0.0

# Ridgeway Safehouse interactive garage door state
var _garage_door_mesh: Node3D = null
var _garage_door_closed_y: float = 1.75
var _garage_door_open: bool = false


func _ready() -> void:
	_ensure_roots()
	_build_ui_overlay()
	if auto_build_on_ready:
		build_all_interiors()


func _process(delta: float) -> void:
	_pulse_time += delta
	_animate_door_beacons()
	_update_player_proximity()
	_poll_interact_key()


func set_ground_height_provider(callable_fn: Callable) -> void:
	_ground_height_callable = callable_fn


func is_player_inside_interior() -> bool:
	return _active_interior_id != ""


func get_active_interior_id() -> String:
	return _active_interior_id


func get_interior_definitions() -> Array[Dictionary]:
	return BUILDING_DEFINITIONS.duplicate(true)


func get_registered_interiors() -> Dictionary:
	return _interior_registry.duplicate(true)


func build_all_interiors(anchor_overrides: Dictionary = {}) -> Dictionary:
	_ensure_roots()
	_clear_children(_doors_root)
	_clear_children(_interiors_root)
	_interactables.clear()
	_interior_registry.clear()
	_beacon_rings.clear()
	_build_shared_pbr_materials()

	# Auto-pull synced doorway coordinates from sibling V4AllLandmarks if available
	var merged_anchors: Dictionary = anchor_overrides.duplicate(true)
	if merged_anchors.is_empty():
		var landmarks_node: Node = _find_landmarks_node()
		if landmarks_node != null and landmarks_node.has_method("get_enterable_anchor_positions"):
			merged_anchors = landmarks_node.call("get_enterable_anchor_positions")

	for idx in range(BUILDING_DEFINITIONS.size()):
		var def: Dictionary = BUILDING_DEFINITIONS[idx]
		var iid: String = str(def["id"])
		var display_name: String = str(def["name"])
		var interior_title: String = str(def["interior_title"])
		var district: String = str(def["district"])
		var accent: Color = def["accent_color"] as Color
		var room_size: Vector3 = _arr_to_vec3(def["room_size"], Vector3(28.0, 8.0, 20.0))

		var door_pos: Vector3 = _arr_to_vec3(def["door_world_pos"], Vector3.ZERO)
		var door_yaw_deg: float = float(def.get("door_yaw_deg", 0.0))
		if merged_anchors.has(iid):
			var anc: Dictionary = merged_anchors[iid]
			if anc.has("door_world_pos") and anc["door_world_pos"] is Vector3:
				door_pos = anc["door_world_pos"] as Vector3
			door_yaw_deg = float(anc.get("door_yaw_deg", door_yaw_deg))

		door_pos.y = _sample_ground_height(door_pos.x, door_pos.z)

		# Isolated interior pocket position
		var pocket_origin := Vector3(float(idx) * INTERIOR_STRIDE_X, INTERIOR_BASE_Y, 0.0)
		var interior_spawn := pocket_origin + Vector3(0.0, 0.15, room_size.z * 0.5 - 3.0)
		var exit_marker_pos := pocket_origin + Vector3(0.0, 0.0, room_size.z * 0.5 - 1.25)

		# 1. Exterior glowing doorway marker & trigger at real public entrance
		_create_doorway_marker(
			_doors_root,
			"Door_" + iid,
			door_pos,
			door_yaw_deg,
			"[E] Enter " + display_name,
			accent,
			{
				"kind": "enter",
				"interior_id": iid,
				"display_name": display_name,
				"interior_title": interior_title,
				"district": district,
				"world_pos": door_pos,
				"door_yaw_deg": door_yaw_deg,
				"target_pos": interior_spawn,
				"target_yaw_rad": 0.0,
				"radius": DOOR_TRIGGER_RADIUS_M,
				"prompt": "[E] Enter " + display_name
			}
		)

		# 2. Build fully textured, lit, walkable interior room + bespoke architectural props
		var room_root := Node3D.new()
		room_root.name = "Interior_" + iid
		room_root.position = pocket_origin
		_interiors_root.add_child(room_root)
		_build_interior_architecture(room_root, iid, room_size, accent)

		# 3. Interior exit doorway marker & trigger
		var return_offset: Vector3 = Vector3(0.0, 0.15, 2.2).rotated(Vector3.UP, deg_to_rad(door_yaw_deg))
		_create_doorway_marker(
			room_root,
			"ExitDoor_" + iid,
			Vector3(0.0, 0.0, room_size.z * 0.5 - 1.25),
			180.0,
			"[E] Exit to Harare",
			Color(0.24, 0.90, 0.56),
			{
				"kind": "exit",
				"interior_id": iid,
				"display_name": display_name,
				"interior_title": interior_title,
				"district": district,
				"world_pos": exit_marker_pos,
				"target_pos": door_pos + return_offset,
				"target_yaw_rad": deg_to_rad(door_yaw_deg),
				"radius": DOOR_TRIGGER_RADIUS_M,
				"prompt": "[E] Exit " + display_name + " to Harare"
			}
		)

		_interior_registry[iid] = {
			"id": iid,
			"name": display_name,
			"interior_title": interior_title,
			"district": district,
			"door_world_pos": door_pos,
			"pocket_origin": pocket_origin,
			"interior_spawn": interior_spawn,
			"room_size": room_size
		}

	return {
		"interiors_built": _interior_registry.size(),
		"interactables_registered": _interactables.size(),
		"interior_ids": _interior_registry.keys()
	}


func enter_interior_by_id(interior_id: String, player: Node3D = null) -> bool:
	if not _interior_registry.has(interior_id):
		return false
	var target_player: Node3D = player if player != null else _find_player_node()
	if target_player == null:
		return false
	var info: Dictionary = _interior_registry[interior_id]
	var door_pos: Vector3 = info["door_world_pos"] as Vector3
	var spawn_pos: Vector3 = info["interior_spawn"] as Vector3
	_return_world_pos = door_pos + Vector3(0.0, 0.15, 2.2)
	_return_yaw_rad = 0.0
	_execute_transition(
		target_player,
		spawn_pos,
		0.0,
		interior_id,
		str(info["district"]),
		str(info["interior_title"]),
		true
	)
	return true


func exit_current_interior(player: Node3D = null) -> bool:
	if _active_interior_id == "":
		return false
	var target_player: Node3D = player if player != null else _find_player_node()
	if target_player == null:
		return false
	var prev_id: String = _active_interior_id
	var info: Dictionary = _interior_registry.get(prev_id, {})
	_execute_transition(
		target_player,
		_return_world_pos,
		_return_yaw_rad,
		"",
		str(info.get("district", "Harare")),
		str(info.get("name", "Harare")),
		false
	)
	return true


# =============================================================================
# DOORWAY MARKERS, PROXIMITY & SEAMLESS 'E' TRANSITIONS
# =============================================================================

func _create_doorway_marker(
	parent_node: Node3D,
	node_name: String,
	local_pos: Vector3,
	yaw_deg: float,
	label_text: String,
	glow_color: Color,
	interact_data: Dictionary
) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = local_pos
	holder.rotation_degrees.y = yaw_deg
	parent_node.add_child(holder)

	# Glowing threshold ring on floor
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.05
	ring_mesh.outer_radius = 1.32
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 12
	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "GlowRing"
	ring_mi.mesh = ring_mesh
	ring_mi.position = Vector3(0.0, 0.06, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = glow_color
	ring_mat.emission_enabled = true
	ring_mat.emission = glow_color
	ring_mat.emission_energy_multiplier = 2.2
	ring_mat.roughness = 0.72
	ring_mat.metallic = 0.10
	ring_mi.material_override = ring_mat
	holder.add_child(ring_mi)
	_beacon_rings.append(ring_mi)

	# Illuminated doorway arch frame (left/right jambs + header bar)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = glow_color.lerp(Color(0.95, 0.96, 0.98), 0.35)
	frame_mat.emission_enabled = true
	frame_mat.emission = glow_color
	frame_mat.emission_energy_multiplier = 1.5
	frame_mat.roughness = 0.70
	frame_mat.metallic = 0.12

	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.14, 2.75, 0.14)
		post.mesh = pm
		post.position = Vector3(side * 1.15, 1.375, 0.0)
		post.material_override = frame_mat
		holder.add_child(post)

	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(2.44, 0.16, 0.18)
	lintel.mesh = lm
	lintel.position = Vector3(0.0, 2.82, 0.0)
	lintel.material_override = frame_mat
	holder.add_child(lintel)

	# Floating 3D doorway label
	var lbl := Label3D.new()
	lbl.name = "DoorLabel"
	lbl.text = label_text
	lbl.position = Vector3(0.0, 3.25, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 44
	lbl.pixel_size = 0.0065
	lbl.modulate = Color(1.0, 0.98, 0.90)
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.05, 0.07, 0.10, 0.92)
	holder.add_child(lbl)

	# Area3D trigger for clean physics overlap
	var area := Area3D.new()
	area.name = "DoorTrigger"
	area.monitoring = true
	area.monitorable = false
	area.collision_layer = 0
	area.collision_mask = 0xFFFFFFFF
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = float(interact_data.get("radius", DOOR_TRIGGER_RADIUS_M))
	cyl.height = 3.2
	col.shape = cyl
	col.position = Vector3(0.0, 1.6, 0.0)
	area.add_child(col)
	holder.add_child(area)

	interact_data["area"] = area
	interact_data["marker_node"] = holder
	_interactables.append(interact_data)


func _animate_door_beacons() -> void:
	var pulse: float = 1.6 + 0.65 * sin(_pulse_time * 3.0)
	for ring in _beacon_rings:
		if not is_instance_valid(ring):
			continue
		var mat := ring.material_override as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = pulse


func _update_player_proximity() -> void:
	if _is_transitioning:
		_set_prompt_visible(false, "")
		return
	var player: Node3D = _find_player_node()
	if player == null:
		_active_interactable = {}
		_set_prompt_visible(false, "")
		return

	var ppos: Vector3 = player.global_position
	var best: Dictionary = {}
	var best_dist: float = INF

	for item in _interactables:
		var mpos: Vector3 = item.get("world_pos", Vector3.ZERO) as Vector3
		var radius: float = float(item.get("radius", DOOR_TRIGGER_RADIUS_M))
		# Vertical band filter so exterior and interior triggers never cross-trigger
		if absf(ppos.y - mpos.y) > 4.5:
			continue
		var horiz_dist: float = Vector2(ppos.x - mpos.x, ppos.z - mpos.z).length()
		if horiz_dist <= radius and horiz_dist < best_dist:
			best_dist = horiz_dist
			best = item

	_active_interactable = best
	if not best.is_empty():
		_set_prompt_visible(true, str(best.get("prompt", "[E] Interact")))
	else:
		_set_prompt_visible(false, "")


func _poll_interact_key() -> void:
	var e_down: bool = Input.is_key_pressed(KEY_E)
	var just_pressed: bool = e_down and not _e_key_was_down
	_e_key_was_down = e_down
	if not just_pressed or _is_transitioning or _active_interactable.is_empty():
		return

	var player: Node3D = _find_player_node()
	if player == null:
		return

	var kind: String = str(_active_interactable.get("kind", ""))
	if kind == "enter":
		var iid: String = str(_active_interactable.get("interior_id", ""))
		var door_pos: Vector3 = _active_interactable.get("world_pos", player.global_position) as Vector3
		var yaw_deg: float = float(_active_interactable.get("door_yaw_deg", 0.0))
		var out_offset: Vector3 = Vector3(0.0, 0.15, 2.3).rotated(Vector3.UP, deg_to_rad(yaw_deg))
		_return_world_pos = door_pos + out_offset
		_return_yaw_rad = deg_to_rad(yaw_deg)
		_execute_transition(
			player,
			_active_interactable.get("target_pos", Vector3.ZERO) as Vector3,
			float(_active_interactable.get("target_yaw_rad", 0.0)),
			iid,
			str(_active_interactable.get("district", "Harare")),
			str(_active_interactable.get("interior_title", "")),
			true
		)
	elif kind == "exit":
		var ret_pos: Vector3 = _return_world_pos
		if ret_pos.length_squared() < 0.01:
			ret_pos = _active_interactable.get("target_pos", Vector3.ZERO) as Vector3
		_execute_transition(
			player,
			ret_pos,
			_return_yaw_rad,
			"",
			str(_active_interactable.get("district", "Harare")),
			str(_active_interactable.get("display_name", "Harare")),
			false
		)
	elif kind == "safehouse_station":
		_handle_safehouse_station(str(_active_interactable.get("station_id", "")))


func _execute_transition(
	player: Node3D,
	target_pos: Vector3,
	target_yaw_rad: float,
	new_interior_id: String,
	district_name: String,
	title_label: String,
	entering: bool
) -> void:
	_is_transitioning = true
	_set_prompt_visible(false, "")
	if player.has_method("set_input_locked"):
		player.call("set_input_locked", true)

	# Fade to black
	if _fade_rect != null and is_inside_tree():
		var tw_in := create_tween()
		tw_in.tween_property(_fade_rect, "color:a", 1.0, transition_fade_seconds)
		await tw_in.finished

	# Zero velocity & teleport cleanly with floor clearance (zero physics glitches)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	if player.has_method("teleport_to"):
		player.call("teleport_to", target_pos, target_yaw_rad)
	else:
		player.global_position = target_pos
		player.rotation.y = target_yaw_rad

	var prev_id: String = _active_interior_id
	_active_interior_id = new_interior_id

	# Wait one physics frame so CharacterBody3D collision state updates cleanly
	if is_inside_tree():
		await get_tree().physics_frame

	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO

	# Update HUD & emit signals
	_update_hud_for_transition(entering, district_name, title_label)
	if entering:
		interior_entered.emit(new_interior_id, title_label)
	else:
		interior_exited.emit(prev_id, target_pos)

	# Fade back in
	if _fade_rect != null and is_inside_tree():
		var tw_out := create_tween()
		tw_out.tween_property(_fade_rect, "color:a", 0.0, transition_fade_seconds * 1.25)
		await tw_out.finished

	if player.has_method("set_input_locked"):
		player.call("set_input_locked", false)
	_is_transitioning = false


func _update_hud_for_transition(entering: bool, district_name: String, title_label: String) -> void:
	var hud: Node = _find_hud_node()
	if hud == null:
		return
	if entering:
		if hud.has_method("set_district_name"):
			hud.call("set_district_name", district_name, title_label)
		if hud.has_method("show_toast"):
			hud.call("show_toast", "Entered " + title_label, 2.8)
	else:
		if hud.has_method("clear_district_override"):
			hud.call("clear_district_override")
		if hud.has_method("show_toast"):
			hud.call("show_toast", "Exited " + title_label + " — Back in " + district_name, 2.4)


func _handle_safehouse_station(station_id: String) -> void:
	var hud: Node = _find_hud_node()
	if station_id == "planning_table":
		var msg := "Crew Planning Table: Harare district targets & safehouse routes reviewed."
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", msg, 3.2)
		safehouse_interaction.emit(station_id, msg)
	elif station_id == "weapon_locker":
		var msg := "Weapon Locker: Tactical loadout & gear inspected."
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", msg, 2.8)
		safehouse_interaction.emit(station_id, msg)
	elif station_id == "bed_rest":
		var preset_name: String = "Next Time Window"
		var lighting: Node = _find_lighting_node()
		if lighting != null and lighting.has_method("cycle_preset"):
			lighting.call("cycle_preset")
			if lighting.has_method("get_current_preset_name"):
				preset_name = str(lighting.call("get_current_preset_name"))
		if hud != null and hud.has_method("set_time_preset"):
			hud.call("set_time_preset", preset_name, "")
		var msg := "Rested at Ridgeway Safehouse — Time advanced to " + preset_name + "."
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", msg, 3.2)
		safehouse_time_advanced.emit(preset_name)
		safehouse_interaction.emit(station_id, msg)
	elif station_id == "garage_door":
		_garage_door_open = not _garage_door_open
		if _garage_door_mesh != null and is_instance_valid(_garage_door_mesh) and is_inside_tree():
			var target_y: float = _garage_door_closed_y + (2.4 if _garage_door_open else 0.0)
			var tw := create_tween()
			tw.tween_property(_garage_door_mesh, "position:y", target_y, 0.55).set_trans(Tween.TRANS_SINE)
		var state_txt: String = "Opened" if _garage_door_open else "Closed"
		var msg := "Ridgeway Safehouse Garage Door " + state_txt + "."
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", msg, 2.4)
		safehouse_interaction.emit(station_id, msg)


# =============================================================================
# ARCHITECTURAL INTERIOR BUILDERS (ZERO-BLOCKOUT PBR TEXTURED & LIT)
# =============================================================================

func _build_interior_architecture(root: Node3D, iid: String, sz: Vector3, accent: Color) -> void:
	match iid:
		"eastgate_centre":
			_build_eastgate_interior(root, sz, accent)
		"joina_city":
			_build_joina_city_interior(root, sz, accent)
		"highlands_park_pick_n_pay":
			_build_pick_n_pay_interior(root, sz, accent)
		"westgate_mall":
			_build_westgate_interior(root, sz, accent)
		"sam_levys_village":
			_build_sam_levys_interior(root, sz, accent)
		"mbare_musika":
			_build_mbare_musika_interior(root, sz, accent)
		"rbz_lobby":
			_build_rbz_lobby_interior(root, sz, accent)
		"ridgeway_safehouse":
			_build_ridgeway_safehouse_interior(root, sz, accent)
		_:
			_build_shell(root, sz, "terrazzo", "plaster_warm", "concrete_rib", false)


func _build_eastgate_interior(root: Node3D, sz: Vector3, _accent: Color) -> void:
	# Biomimetic terracotta brick & concrete atrium concourse with overhead skylight
	_build_shell(root, sz, "terrazzo_warm", "terracotta_brick", "concrete_rib", true)
	# Overhead sunlit glass skylight atrium frame
	_add_box(root, Vector3(0.0, sz.y - 0.15, 0.0), Vector3(14.0, 0.25, sz.z - 4.0), "skylight_glass", false)
	for z_rib in [-7.0, -3.5, 0.0, 3.5, 7.0]:
		_add_box(root, Vector3(0.0, sz.y - 0.55, z_rib), Vector3(16.0, 0.5, 0.45), "concrete_rib", false)

	# Upper mezzanine walkways & brick piers along both sides
	for side in [-1.0, 1.0]:
		_add_box(root, Vector3(side * 12.5, 5.2, 0.0), Vector3(10.5, 0.45, sz.z - 1.0), "terrazzo_warm", true)
		_add_box(root, Vector3(side * 7.45, 5.95, 0.0), Vector3(0.18, 1.1, sz.z - 2.0), "steel_dark", true)
		for z_col in [-8.0, -2.5, 2.5, 8.0]:
			_add_box(root, Vector3(side * 7.6, sz.y * 0.5, z_col), Vector3(1.1, sz.y, 1.1), "terracotta_brick", true)
		# Ground & mezzanine retail shopfronts
		for z_shop in [-6.5, 0.0, 6.5]:
			_add_box(root, Vector3(side * 16.2, 2.1, z_shop), Vector3(2.8, 4.2, 5.2), "retail_facade", true)
			_add_box(root, Vector3(side * 14.7, 2.0, z_shop), Vector3(0.12, 2.8, 3.8), "shop_glass", false)
			_add_box(root, Vector3(side * 14.5, 3.8, z_shop), Vector3(0.25, 0.55, 4.2), "accent_terracotta", false)

	# Central atrium planters & benches
	for z_pl in [-5.0, 0.0, 5.0]:
		_add_box(root, Vector3(0.0, 0.45, z_pl), Vector3(3.4, 0.9, 2.2), "terracotta_brick", true)
		_add_box(root, Vector3(0.0, 1.25, z_pl), Vector3(2.6, 0.8, 1.6), "foliage_green", false)
		_add_box(root, Vector3(2.6, 0.45, z_pl), Vector3(0.7, 0.5, 2.0), "warm_timber", true)
		_add_box(root, Vector3(-2.6, 0.45, z_pl), Vector3(0.7, 0.5, 2.0), "warm_timber", true)

	_add_interior_lights(root, [
		Vector3(0.0, sz.y - 1.5, -5.5),
		Vector3(0.0, sz.y - 1.5, 0.0),
		Vector3(0.0, sz.y - 1.5, 5.5),
		Vector3(-11.0, 4.2, 0.0),
		Vector3(11.0, 4.2, 0.0)
	], Color(1.0, 0.94, 0.84), 3.6, 26.0)


func _build_joina_city_interior(root: Node3D, sz: Vector3, _accent: Color) -> void:
	# Multi-level mall lobby, escalators/plaza, retail galleries
	_build_shell(root, sz, "terrazzo_cool", "office_facade", "plaster_cool", false)
	# Upper gallery balconies
	for side in [-1.0, 1.0]:
		_add_box(root, Vector3(side * 12.2, 5.4, 0.0), Vector3(9.2, 0.4, sz.z - 1.0), "terrazzo_cool", true)
		_add_box(root, Vector3(side * 7.7, 6.1, 0.0), Vector3(0.15, 1.05, sz.z - 2.0), "shop_glass", true)
		for z_s in [-7.5, -1.5, 4.5]:
			_add_box(root, Vector3(side * 15.6, 2.2, z_s), Vector3(2.4, 4.4, 5.0), "retail_facade", true)
			_add_box(root, Vector3(side * 14.3, 2.0, z_s), Vector3(0.1, 3.0, 3.8), "shop_glass", false)

	# Diagonal escalator pair connecting lobby to upper gallery
	for side in [-1.0, 1.0]:
		var esc := _add_box(root, Vector3(side * 2.4, 2.6, -2.5), Vector3(1.6, 0.45, 9.5), "steel_dark", true)
		esc.rotation_degrees.x = -29.0 * side
		var rail := _add_box(root, Vector3(side * 3.2, 3.2, -2.5), Vector3(0.14, 0.9, 9.5), "shop_glass", false)
		rail.rotation_degrees.x = -29.0 * side

	# Central mall directory kiosk & seating plaza
	_add_box(root, Vector3(0.0, 1.4, 4.5), Vector3(1.4, 2.8, 0.6), "steel_dark", true)
	_add_box(root, Vector3(0.0, 1.6, 4.85), Vector3(1.1, 1.6, 0.08), "accent_cyan", false)
	_add_box(root, Vector3(0.0, 0.45, -8.5), Vector3(6.0, 0.9, 2.2), "warm_timber", true)

	_add_interior_lights(root, [
		Vector3(0.0, sz.y - 1.4, -6.0),
		Vector3(0.0, sz.y - 1.4, 2.0),
		Vector3(-10.5, 4.3, 0.0),
		Vector3(10.5, 4.3, 0.0)
	], Color(0.95, 0.97, 1.0), 3.4, 25.0)


func _build_pick_n_pay_interior(root: Node3D, sz: Vector3, _accent: Color) -> void:
	# Highlands Park — Pick n Pay: grocery aisles, stocked shelves, checkout counters, warm lighting
	_build_shell(root, sz, "terrazzo_cool", "plaster_warm", "plaster_cool", false)

	# Back refrigerated produce & dairy cold-chain wall
	_add_box(root, Vector3(0.0, 1.6, -sz.z * 0.5 + 1.2), Vector3(sz.x - 4.0, 3.2, 1.6), "steel_light", true)
	_add_box(root, Vector3(0.0, 3.45, -sz.z * 0.5 + 1.3), Vector3(sz.x - 4.0, 0.55, 1.8), "accent_blue", false)

	# 5 double-sided grocery aisles with multi-tier packaged goods
	var stock_mats: PackedStringArray = ["stock_red", "stock_gold", "stock_green", "stock_blue", "stock_cream"]
	for i in range(5):
		var ax: float = -10.0 + float(i) * 5.0
		_add_box(root, Vector3(ax, 1.25, -1.8), Vector3(1.1, 2.5, 10.5), "steel_light", true)
		for tier in range(3):
			var smat: String = stock_mats[(i + tier) % stock_mats.size()]
			_add_box(root, Vector3(ax, 0.65 + float(tier) * 0.72, -1.8), Vector3(1.24, 0.42, 9.8), smat, false)

	# 4 Pick n Pay checkout counters near the front entrance
	for c in range(4):
		var cx: float = -7.5 + float(c) * 5.0
		_add_box(root, Vector3(cx, 0.52, 6.2), Vector3(1.1, 1.04, 3.0), "accent_blue", true)
		_add_box(root, Vector3(cx, 1.06, 6.2), Vector3(0.65, 0.08, 2.6), "steel_dark", false)
		_add_box(root, Vector3(cx + 0.45, 2.1, 5.2), Vector3(0.45, 0.45, 0.12), "accent_red", false)

	_add_interior_lights(root, [
		Vector3(-8.0, sz.y - 0.8, -4.0),
		Vector3(0.0, sz.y - 0.8, -4.0),
		Vector3(8.0, sz.y - 0.8, -4.0),
		Vector3(-6.0, sz.y - 0.8, 5.0),
		Vector3(6.0, sz.y - 0.8, 5.0)
	], Color(1.0, 0.96, 0.88), 3.0, 20.0)


func _build_westgate_interior(root: Node3D, sz: Vector3, _accent: Color) -> void:
	# Westgate Mall: Fountain Court Atrium & retail arcade
	_build_shell(root, sz, "sandstone_tile", "plaster_warm", "plaster_cool", true)
	_add_box(root, Vector3(0.0, sz.y - 0.2, 0.0), Vector3(14.0, 0.2, 14.0), "skylight_glass", false)

	# Central tiered Fountain Court basin
	_add_cylinder(root, Vector3(0.0, 0.42, 0.0), 3.6, 0.85, "sandstone_tile", true)
	_add_cylinder(root, Vector3(0.0, 0.72, 0.0), 3.1, 0.28, "water_fountain", false)
	_add_cylinder(root, Vector3(0.0, 1.45, 0.0), 1.35, 1.35, "sandstone_tile", true)
	_add_cylinder(root, Vector3(0.0, 2.35, 0.0), 0.55, 0.85, "sandstone_tile", false)

	# Surrounding arched colonnade & retail arcade shops
	for side in [-1.0, 1.0]:
		for z_p in [-7.5, -2.5, 2.5, 7.5]:
			_add_cylinder(root, Vector3(side * 9.5, sz.y * 0.48, z_p), 0.55, sz.y * 0.96, "sandstone_tile", true)
		for z_s in [-6.0, 0.0, 6.0]:
			_add_box(root, Vector3(side * 14.5, 2.2, z_s), Vector3(2.6, 4.4, 5.0), "retail_facade", true)
			_add_box(root, Vector3(side * 13.1, 2.0, z_s), Vector3(0.1, 2.8, 3.8), "shop_glass", false)

	# Cafe tables around the fountain
	for pos in [Vector3(-5.5, 0.0, -4.5), Vector3(5.5, 0.0, -4.5), Vector3(-5.5, 0.0, 4.5), Vector3(5.5, 0.0, 4.5)]:
		_add_cylinder(root, pos + Vector3(0.0, 0.42, 0.0), 0.65, 0.84, "warm_timber", true)

	_add_interior_lights(root, [
		Vector3(0.0, sz.y - 1.2, 0.0),
		Vector3(-9.0, 4.8, -5.0),
		Vector3(9.0, 4.8, -5.0),
		Vector3(-9.0, 4.8, 5.0),
		Vector3(9.0, 4.8, 5.0)
	], Color(1.0, 0.95, 0.86), 3.4, 24.0)


func _build_sam_levys_interior(root: Node3D, sz: Vector3, _accent: Color) -> void:
	# Sam Levy's Village: Borrowdale courtyard arcade & cozy cafe interior
	_build_shell(root, sz, "cobble_courtyard", "terracotta_brick", "warm_timber", false)

	# Raised timber cafe deck on the right half
	_add_box(root, Vector3(5.5, 0.12, -1.0), Vector3(13.0, 0.24, 14.5), "warm_timber", true)
	# Espresso bar counter & pastry display case
	_add_box(root, Vector3(9.5, 0.58, -1.5), Vector3(1.6, 1.16, 7.5), "terracotta_brick", true)
	_add_box(root, Vector3(9.5, 1.20, -1.5), Vector3(1.8, 0.12, 7.7), "warm_timber", false)
	_add_box(root, Vector3(9.0, 1.55, 0.6), Vector3(0.9, 0.65, 1.8), "shop_glass", false)

	# Cafe seating clusters
	for tz in [-4.5, -1.5, 1.5, 4.5]:
		_add_box(root, Vector3(4.2, 0.42, tz), Vector3(1.1, 0.84, 1.1), "warm_timber", true)
		_add_box(root, Vector3(1.6, 0.42, tz), Vector3(1.1, 0.84, 1.1), "warm_timber", true)

	# Boutique village arcade arches on the left half
	for z_b in [-5.5, 0.0, 5.5]:
		_add_box(root, Vector3(-11.8, 2.2, z_b), Vector3(3.6, 4.4, 4.8), "plaster_warm", true)
		_add_box(root, Vector3(-9.9, 2.0, z_b), Vector3(0.12, 2.8, 3.6), "shop_glass", false)
		_add_box(root, Vector3(-9.4, 3.7, z_b), Vector3(1.4, 0.25, 4.4), "accent_terracotta", false)

	_add_interior_lights(root, [
		Vector3(5.0, 5.2, -3.5),
		Vector3(5.0, 5.2, 3.0),
		Vector3(-5.0, 5.5, -3.0),
		Vector3(-5.0, 5.5, 3.0)
	], Color(1.0, 0.88, 0.72), 3.0, 20.0)


func _build_mbare_musika_interior(root: Node3D, sz: Vector3, _accent: Color) -> void:
	# Mbare Musika: covered steel-truss market shelter, produce stands, bustling stalls
	_build_shell(root, sz, "market_concrete", "corrugated_iron", "corrugated_iron", true)

	# Exposed steel roof trusses & support columns
	for z_truss in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		_add_box(root, Vector3(0.0, sz.y - 0.7, z_truss), Vector3(sz.x - 1.0, 0.35, 0.28), "steel_dark", false)
		for side in [-1.0, 1.0]:
			_add_box(root, Vector3(side * 12.5, sz.y * 0.5, z_truss), Vector3(0.32, sz.y, 0.32), "steel_dark", true)

	# Mount real Blender mbare_market_stall.glb props if available, plus rich produce stands
	var stall_scene_path := "res://assets/blender/props/mbare_market_stall.glb"
	var tarp_mats: PackedStringArray = ["accent_terracotta", "accent_blue", "stock_green", "stock_gold"]
	var crate_mats: PackedStringArray = ["stock_red", "stock_gold", "stock_green", "stock_cream"]

	var stall_idx: int = 0
	for sx in [-10.0, -3.8, 3.8, 10.0]:
		for sz_pos in [-6.5, -1.0, 4.5]:
			var mounted_glb: bool = false
			if stall_idx < 4 and ResourceLoader.exists(stall_scene_path):
				var res: Resource = ResourceLoader.load(stall_scene_path)
				if res is PackedScene:
					var inst: Node = (res as PackedScene).instantiate()
					if inst is Node3D:
						var snode: Node3D = inst as Node3D
						snode.position = Vector3(sx, 0.0, sz_pos)
						snode.rotation_degrees.y = 90.0 if sx < 0.0 else -90.0
						root.add_child(snode)
						mounted_glb = true
			if not mounted_glb:
				# Timber produce table + colorful crates + overhead tarp awning
				_add_box(root, Vector3(sx, 0.48, sz_pos), Vector3(2.8, 0.96, 1.8), "warm_timber", true)
				_add_box(root, Vector3(sx - 0.65, 1.12, sz_pos), Vector3(0.9, 0.35, 0.9), crate_mats[stall_idx % 4], false)
				_add_box(root, Vector3(sx + 0.65, 1.12, sz_pos), Vector3(0.9, 0.35, 0.9), crate_mats[(stall_idx + 1) % 4], false)
				_add_box(root, Vector3(sx, 2.55, sz_pos), Vector3(3.1, 0.12, 2.2), tarp_mats[stall_idx % 4], false)
			stall_idx += 1

	_add_interior_lights(root, [
		Vector3(-7.0, 5.8, -5.0),
		Vector3(7.0, 5.8, -5.0),
		Vector3(-7.0, 5.8, 4.0),
		Vector3(7.0, 5.8, 4.0),
		Vector3(0.0, 6.2, 0.0)
	], Color(1.0, 0.89, 0.70), 3.1, 22.0)


func _build_rbz_lobby_interior(root: Node3D, sz: Vector3, _accent: Color) -> void:
	# Reserve Bank of Zimbabwe: Granite colonnade & stately public banking hall
	_build_shell(root, sz, "granite_floor", "granite_wall", "concrete_rib", false)

	# Monumental fluted granite colonnade flanking the central nave
	for side in [-1.0, 1.0]:
		for z_c in [-7.5, -2.5, 2.5, 7.5]:
			_add_cylinder(root, Vector3(side * 8.2, sz.y * 0.5, z_c), 0.72, sz.y, "granite_wall", true)
			_add_box(root, Vector3(side * 8.2, 0.45, z_c), Vector3(1.8, 0.9, 1.8), "granite_floor", true)

	# Curved-style public banking reception & teller counters with brass trim
	_add_box(root, Vector3(0.0, 0.62, -6.5), Vector3(12.0, 1.24, 1.6), "granite_wall", true)
	_add_box(root, Vector3(0.0, 1.28, -6.5), Vector3(12.2, 0.14, 1.8), "accent_gold", false)
	# Rear state emblem wall plaque
	_add_box(root, Vector3(0.0, 5.2, -sz.z * 0.5 + 0.35), Vector3(4.2, 4.2, 0.25), "accent_gold", false)
	# Security turnstile portal near entrance
	for tx in [-2.8, 0.0, 2.8]:
		_add_box(root, Vector3(tx, 0.55, 5.5), Vector3(0.32, 1.1, 1.4), "steel_dark", true)

	_add_interior_lights(root, [
		Vector3(0.0, sz.y - 1.5, -6.0),
		Vector3(0.0, sz.y - 1.5, 0.0),
		Vector3(0.0, sz.y - 1.5, 6.0),
		Vector3(-11.0, 5.5, 0.0),
		Vector3(11.0, 5.5, 0.0)
	], Color(1.0, 0.94, 0.82), 3.6, 26.0)


func _build_ridgeway_safehouse_interior(root: Node3D, sz: Vector3, _accent: Color) -> void:
	# Ridgeway Safehouse: Crew Planning Table, Weapon Locker, Bed/Rest Time-Advance, Garage Door
	_build_shell(root, sz, "warm_timber", "residential_wall", "plaster_warm", false)
	var pocket: Vector3 = root.position

	# 1. Crew Planning Table (center)
	_add_box(root, Vector3(0.0, 0.45, -0.5), Vector3(3.4, 0.9, 2.0), "warm_timber", true)
	_add_box(root, Vector3(0.0, 0.93, -0.5), Vector3(2.8, 0.06, 1.5), "accent_cyan", false)
	_register_safehouse_station(
		root, "planning_table", Vector3(0.0, 0.0, -0.5), pocket + Vector3(0.0, 0.0, -0.5),
		"[E] Inspect Crew Planning Table", Color(0.28, 0.82, 0.96)
	)

	# 2. Weapon Locker (rear-left wall — uses real Blender safehouse_weapon_locker.glb if present)
	var locker_local := Vector3(-7.8, 0.0, -5.6)
	var locker_path := "res://assets/blender/props/safehouse_weapon_locker.glb"
	var locker_mounted: bool = false
	if ResourceLoader.exists(locker_path):
		var res: Resource = ResourceLoader.load(locker_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				var lnode: Node3D = inst as Node3D
				lnode.position = locker_local
				root.add_child(lnode)
				locker_mounted = true
	if not locker_mounted:
		_add_box(root, locker_local + Vector3(0.0, 1.15, 0.0), Vector3(2.0, 2.3, 0.9), "steel_dark", true)
		_add_box(root, locker_local + Vector3(0.0, 1.15, 0.48), Vector3(1.6, 1.8, 0.08), "accent_gold", false)
	_register_safehouse_station(
		root, "weapon_locker", locker_local + Vector3(0.0, 0.0, 1.2), pocket + locker_local + Vector3(0.0, 0.0, 1.2),
		"[E] Open Weapon Locker", Color(0.92, 0.68, 0.24)
	)

	# 3. Bed / Rest Time-Advance (rear-right corner)
	var bed_local := Vector3(7.2, 0.0, -4.8)
	_add_box(root, bed_local + Vector3(0.0, 0.32, 0.0), Vector3(2.4, 0.64, 3.2), "warm_timber", true)
	_add_box(root, bed_local + Vector3(0.0, 0.72, 0.15), Vector3(2.2, 0.24, 2.7), "linen_bed", false)
	_add_box(root, bed_local + Vector3(0.0, 0.90, -1.1), Vector3(1.8, 0.22, 0.55), "stock_cream", false)
	_register_safehouse_station(
		root, "bed_rest", bed_local + Vector3(-1.5, 0.0, 0.5), pocket + bed_local + Vector3(-1.5, 0.0, 0.5),
		"[E] Rest at Bed (Advance Time)", Color(0.36, 0.88, 0.54)
	)

	# 4. Animated Sectional Garage Door (left side wall)
	var garage_local := Vector3(-sz.x * 0.5 + 0.35, 1.75, 2.0)
	_garage_door_closed_y = 1.75
	_garage_door_open = false
	_garage_door_mesh = _add_box(root, garage_local, Vector3(0.24, 3.5, 5.2), "corrugated_iron", true)
	_register_safehouse_station(
		root, "garage_door", Vector3(-sz.x * 0.5 + 2.0, 0.0, 2.0), pocket + Vector3(-sz.x * 0.5 + 2.0, 0.0, 2.0),
		"[E] Toggle Garage Door", Color(0.88, 0.52, 0.24)
	)

	_add_interior_lights(root, [
		Vector3(0.0, 4.3, -0.5),
		Vector3(-6.5, 4.2, -4.0),
		Vector3(6.5, 4.2, -4.0),
		Vector3(0.0, 4.2, 4.5)
	], Color(1.0, 0.90, 0.74), 2.8, 18.0)


func _register_safehouse_station(
	parent_node: Node3D,
	station_id: String,
	local_pos: Vector3,
	world_pos: Vector3,
	prompt_text: String,
	color: Color
) -> void:
	var lbl := Label3D.new()
	lbl.text = prompt_text
	lbl.position = local_pos + Vector3(0.0, 2.05, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 34
	lbl.pixel_size = 0.0055
	lbl.modulate = color.lerp(Color.WHITE, 0.55)
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.06, 0.09, 0.92)
	parent_node.add_child(lbl)

	_interactables.append({
		"kind": "safehouse_station",
		"station_id": station_id,
		"interior_id": "ridgeway_safehouse",
		"world_pos": world_pos,
		"radius": STATION_TRIGGER_RADIUS_M,
		"prompt": prompt_text
	})


func _build_shell(
	root: Node3D,
	sz: Vector3,
	floor_mat: String,
	wall_mat: String,
	ceil_mat: String,
	open_skylight_center: bool
) -> void:
	# Walkable solid floor slab (top surface flush at Y = 0.0)
	_add_box(root, Vector3(0.0, -0.25, 0.0), Vector3(sz.x, 0.5, sz.z), floor_mat, true)
	# Perimeter walls with solid collision
	_add_box(root, Vector3(0.0, sz.y * 0.5, -sz.z * 0.5), Vector3(sz.x, sz.y, 0.5), wall_mat, true)
	_add_box(root, Vector3(0.0, sz.y * 0.5, sz.z * 0.5), Vector3(sz.x, sz.y, 0.5), wall_mat, true)
	_add_box(root, Vector3(-sz.x * 0.5, sz.y * 0.5, 0.0), Vector3(0.5, sz.y, sz.z), wall_mat, true)
	_add_box(root, Vector3(sz.x * 0.5, sz.y * 0.5, 0.0), Vector3(0.5, sz.y, sz.z), wall_mat, true)
	# Ceiling
	if open_skylight_center:
		var side_w: float = maxf((sz.x - 14.0) * 0.5, 2.0)
		_add_box(root, Vector3(-sz.x * 0.5 + side_w * 0.5, sz.y, 0.0), Vector3(side_w, 0.4, sz.z), ceil_mat, true)
		_add_box(root, Vector3(sz.x * 0.5 - side_w * 0.5, sz.y, 0.0), Vector3(side_w, 0.4, sz.z), ceil_mat, true)
	else:
		_add_box(root, Vector3(0.0, sz.y, 0.0), Vector3(sz.x, 0.4, sz.z), ceil_mat, true)


func _add_box(parent_node: Node3D, pos: Vector3, size: Vector3, mat_key: String, with_collision: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _mat_cache.get(mat_key, _mat_cache.get("plaster_warm"))
	parent_node.add_child(mi)
	if with_collision:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 1
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		mi.add_child(body)
	return mi


func _add_cylinder(
	parent_node: Node3D,
	pos: Vector3,
	radius: float,
	height: float,
	mat_key: String,
	with_collision: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 20
	mi.mesh = cm
	mi.position = pos
	mi.material_override = _mat_cache.get(mat_key, _mat_cache.get("plaster_warm"))
	parent_node.add_child(mi)
	if with_collision:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 1
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		col.shape = shape
		body.add_child(col)
		mi.add_child(body)
	return mi


func _add_interior_lights(
	parent_node: Node3D,
	positions: Array[Vector3],
	color: Color,
	energy: float,
	range_m: float
) -> void:
	for p in positions:
		var light := OmniLight3D.new()
		light.position = p
		light.light_color = color
		light.light_energy = energy
		light.omni_range = range_m
		light.omni_attenuation = 1.15
		light.shadow_enabled = false
		parent_node.add_child(light)


# =============================================================================
# PBR MATERIAL LIBRARY (REAL HARARE FACADE TEXTURES + PROCEDURAL DETAIL MAPS)
# =============================================================================

func _build_shared_pbr_materials() -> void:
	if not _mat_cache.is_empty():
		return
	# Real Harare PBR facade textures from res://assets/textures/harare_facades/
	_mat_cache["office_facade"] = _make_textured_pbr(
		"res://assets/textures/harare_facades/cbd_office", Color(0.88, 0.89, 0.92), 0.72, 0.12, 0.14
	)
	_mat_cache["retail_facade"] = _make_textured_pbr(
		"res://assets/textures/harare_facades/cbd_retail", Color(0.94, 0.90, 0.84), 0.74, 0.10, 0.18
	)
	_mat_cache["corrugated_iron"] = _make_textured_pbr(
		"res://assets/textures/harare_facades/industrial_msasa", Color(0.66, 0.68, 0.70), 0.72, 0.15, 0.22
	)
	_mat_cache["residential_wall"] = _make_textured_pbr(
		"res://assets/textures/harare_facades/residential_suburb", Color(0.92, 0.87, 0.78), 0.80, 0.05, 0.20
	)

	# Matte procedural PBR architectural materials (every surface has normal + roughness detail)
	_mat_cache["terracotta_brick"] = _make_procedural_pbr("brick", Color(0.66, 0.36, 0.24), 0.84, 0.05, 0.08)
	_mat_cache["terrazzo_warm"] = _make_procedural_pbr("terrazzo_w", Color(0.82, 0.77, 0.68), 0.68, 0.08, 0.14)
	_mat_cache["terrazzo_cool"] = _make_procedural_pbr("terrazzo_c", Color(0.84, 0.86, 0.88), 0.68, 0.08, 0.14)
	_mat_cache["sandstone_tile"] = _make_procedural_pbr("sandstone", Color(0.80, 0.71, 0.56), 0.80, 0.05, 0.09)
	_mat_cache["cobble_courtyard"] = _make_procedural_pbr("cobble", Color(0.58, 0.54, 0.48), 0.88, 0.04, 0.16)
	_mat_cache["market_concrete"] = _make_procedural_pbr("concrete", Color(0.52, 0.50, 0.47), 0.90, 0.04, 0.10)
	_mat_cache["concrete_rib"] = _make_procedural_pbr("conc_rib", Color(0.66, 0.64, 0.60), 0.86, 0.05, 0.07)
	_mat_cache["granite_floor"] = _make_procedural_pbr("granite_f", Color(0.30, 0.31, 0.33), 0.68, 0.12, 0.12)
	_mat_cache["granite_wall"] = _make_procedural_pbr("granite_w", Color(0.38, 0.37, 0.36), 0.76, 0.10, 0.09)
	_mat_cache["plaster_warm"] = _make_procedural_pbr("plaster_w", Color(0.90, 0.86, 0.79), 0.82, 0.04, 0.05)
	_mat_cache["plaster_cool"] = _make_procedural_pbr("plaster_c", Color(0.86, 0.88, 0.90), 0.80, 0.04, 0.05)
	_mat_cache["warm_timber"] = _make_procedural_pbr("timber", Color(0.50, 0.33, 0.20), 0.76, 0.05, 0.11)
	_mat_cache["steel_dark"] = _make_procedural_pbr("steel_d", Color(0.24, 0.26, 0.29), 0.66, 0.15, 0.12)
	_mat_cache["steel_light"] = _make_procedural_pbr("steel_l", Color(0.76, 0.78, 0.80), 0.68, 0.14, 0.10)
	_mat_cache["foliage_green"] = _make_procedural_pbr("foliage", Color(0.22, 0.44, 0.22), 0.88, 0.02, 0.18)
	_mat_cache["linen_bed"] = _make_procedural_pbr("linen", Color(0.32, 0.42, 0.56), 0.88, 0.02, 0.14)

	# Retail & market stock accents (matte anti-glare)
	_mat_cache["accent_terracotta"] = _make_procedural_pbr("acc_tc", Color(0.76, 0.36, 0.20), 0.76, 0.06, 0.09)
	_mat_cache["accent_blue"] = _make_procedural_pbr("acc_bl", Color(0.14, 0.34, 0.66), 0.72, 0.08, 0.09)
	_mat_cache["accent_red"] = _make_procedural_pbr("acc_rd", Color(0.76, 0.18, 0.18), 0.72, 0.08, 0.09)
	_mat_cache["accent_gold"] = _make_procedural_pbr("acc_gd", Color(0.78, 0.62, 0.24), 0.66, 0.15, 0.08)
	_mat_cache["accent_cyan"] = _make_procedural_pbr("acc_cy", Color(0.18, 0.62, 0.76), 0.68, 0.10, 0.08)
	_mat_cache["stock_red"] = _make_procedural_pbr("stk_r", Color(0.78, 0.24, 0.22), 0.78, 0.05, 0.20)
	_mat_cache["stock_gold"] = _make_procedural_pbr("stk_g", Color(0.86, 0.68, 0.22), 0.78, 0.05, 0.20)
	_mat_cache["stock_green"] = _make_procedural_pbr("stk_gr", Color(0.26, 0.58, 0.28), 0.80, 0.04, 0.20)
	_mat_cache["stock_blue"] = _make_procedural_pbr("stk_b", Color(0.22, 0.46, 0.76), 0.78, 0.05, 0.20)
	_mat_cache["stock_cream"] = _make_procedural_pbr("stk_c", Color(0.88, 0.84, 0.74), 0.80, 0.04, 0.20)

	# Glass & fountain water (allowed translucent/reflective)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.72, 0.86, 0.94, 0.38)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.14
	glass.metallic = 0.08
	_mat_cache["shop_glass"] = glass

	var skylight := StandardMaterial3D.new()
	skylight.albedo_color = Color(0.85, 0.93, 1.0, 0.32)
	skylight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skylight.emission_enabled = true
	skylight.emission = Color(0.90, 0.95, 1.0)
	skylight.emission_energy_multiplier = 1.15
	skylight.roughness = 0.18
	_mat_cache["skylight_glass"] = skylight

	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.20, 0.68, 0.74, 0.72)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.12
	water.metallic = 0.05
	water.normal_enabled = true
	water.normal_texture = _get_noise_texture("water_n", 0.08, true)
	_mat_cache["water_fountain"] = water


func _make_textured_pbr(
	prefix_path: String,
	tint: Color,
	rough_floor: float,
	metal_cap: float,
	uv_scale: float
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = maxf(rough_floor, MIN_MATTE_ROUGHNESS)
	mat.metallic = minf(metal_cap, MAX_MATTE_METALLIC)
	mat.metallic_specular = 0.30
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)

	var alb: Texture2D = _load_tex(prefix_path + "_albedo.png")
	if alb != null:
		mat.albedo_texture = alb
	var nrm: Texture2D = _load_tex(prefix_path + "_normal.png")
	if nrm != null:
		mat.normal_enabled = true
		mat.normal_texture = nrm
	else:
		mat.normal_enabled = true
		mat.normal_texture = _get_noise_texture(prefix_path + "_n", 0.08, true)
	var rgh: Texture2D = _load_tex(prefix_path + "_roughness.png")
	if rgh != null:
		mat.roughness_texture = rgh
	return mat


func _make_procedural_pbr(
	key: String,
	tint: Color,
	rough_val: float,
	metal_val: float,
	noise_freq: float
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = _get_noise_texture(key + "_a", noise_freq, false)
	mat.normal_enabled = true
	mat.normal_scale = 0.55
	mat.normal_texture = _get_noise_texture(key + "_n", noise_freq, true)
	mat.roughness = maxf(rough_val, MIN_MATTE_ROUGHNESS)
	mat.metallic = minf(metal_val, MAX_MATTE_METALLIC)
	mat.metallic_specular = 0.28
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	return mat


func _load_tex(res_path: String) -> Texture2D:
	if _texture_cache.has(res_path):
		return _texture_cache[res_path] as Texture2D
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			_texture_cache[res_path] = res
			return res as Texture2D
	return null


func _get_noise_texture(key: String, freq: float, as_normal: bool) -> Texture2D:
	if _noise_cache.has(key):
		return _noise_cache[key] as Texture2D
	var noise := FastNoiseLite.new()
	noise.seed = key.hash()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.as_normal_map = as_normal
	tex.bump_strength = 4.5 if as_normal else 1.0
	tex.noise = noise
	if not as_normal:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(0.82, 0.82, 0.82), Color(1.0, 1.0, 1.0)])
		tex.color_ramp = grad
	_noise_cache[key] = tex
	return tex


# =============================================================================
# UI OVERLAY (INTERACTION PROMPT PILL + SMOOTH TRANSITION FADE)
# =============================================================================

func _build_ui_overlay() -> void:
	if _ui_layer != null and is_instance_valid(_ui_layer):
		return
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "InteriorTransitionUI"
	_ui_layer.layer = 40
	add_child(_ui_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeOverlay"
	_fade_rect.color = Color(0.02, 0.03, 0.05, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_layer.add_child(_fade_rect)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractPromptPill"
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -220.0
	_prompt_panel.offset_right = 220.0
	_prompt_panel.offset_top = -108.0
	_prompt_panel.offset_bottom = -64.0

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.13, 0.88)
	sb.border_color = Color(0.95, 0.72, 0.25, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	_prompt_panel.add_theme_stylebox_override("panel", sb)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 18)
	_prompt_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	_prompt_panel.add_child(_prompt_label)
	_ui_layer.add_child(_prompt_panel)


func _set_prompt_visible(show_it: bool, text: String) -> void:
	if _prompt_panel == null or not is_instance_valid(_prompt_panel):
		return
	_prompt_panel.visible = show_it
	if show_it and _prompt_label != null:
		_prompt_label.text = text


# =============================================================================
# SCENE TREE DISCOVERY HELPERS
# =============================================================================

func _ensure_roots() -> void:
	if _doors_root == null or not is_instance_valid(_doors_root):
		_doors_root = get_node_or_null("ExteriorDoorways") as Node3D
		if _doors_root == null:
			_doors_root = Node3D.new()
			_doors_root.name = "ExteriorDoorways"
			add_child(_doors_root)

	if _interiors_root == null or not is_instance_valid(_interiors_root):
		_interiors_root = get_node_or_null("InteriorPockets") as Node3D
		if _interiors_root == null:
			_interiors_root = Node3D.new()
			_interiors_root.name = "InteriorPockets"
			add_child(_interiors_root)


func _clear_children(parent_node: Node) -> void:
	for c in parent_node.get_children():
		c.queue_free()


func _sample_ground_height(x: float, z: float) -> float:
	if _ground_height_callable.is_valid():
		var val: Variant = _ground_height_callable.call(x, z)
		if typeof(val) == TYPE_FLOAT or typeof(val) == TYPE_INT:
			return float(val)
	var cur: Node = get_parent()
	while cur != null:
		if cur.has_method("get_ground_height"):
			return float(cur.call("get_ground_height", x, z))
		cur = cur.get_parent()
	return 0.0


func _find_player_node() -> Node3D:
	if not is_inside_tree():
		return null
	var grouped: Array[Node] = get_tree().get_nodes_in_group("player")
	for g in grouped:
		if g is Node3D:
			return g as Node3D
	var root: Node = get_tree().current_scene
	if root == null:
		root = get_tree().root
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CharacterBody3D:
			return n as Node3D
		for c in n.get_children():
			stack.append(c)
	return null


func _find_hud_node() -> Node:
	if not is_inside_tree():
		return null
	var root: Node = get_tree().current_scene
	if root == null:
		root = get_tree().root
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.has_method("set_district_name") and n.has_method("show_toast"):
			return n
		for c in n.get_children():
			stack.append(c)
	return null


func _find_lighting_node() -> Node:
	if not is_inside_tree():
		return null
	var root: Node = get_tree().current_scene
	if root == null:
		root = get_tree().root
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.has_method("cycle_preset") and n.has_method("get_current_preset_name"):
			return n
		for c in n.get_children():
			stack.append(c)
	return null


func _find_landmarks_node() -> Node:
	if not is_inside_tree():
		return null
	var root: Node = get_tree().current_scene
	if root == null:
		root = get_tree().root
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.has_method("get_enterable_anchor_positions"):
			return n
		for c in n.get_children():
			stack.append(c)
	return null


func _arr_to_vec3(val: Variant, fallback: Vector3) -> Vector3:
	if val is Array and (val as Array).size() >= 3:
		var a: Array = val as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback

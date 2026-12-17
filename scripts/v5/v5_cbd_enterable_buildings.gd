class_name V5CBDEnterableBuildings
extends Node3D
## =============================================================================
## No Way Home (V5) — Enterable Harare CBD Building Interiors & Walkable
## Perimeter Colliders (Swarm Subagent 6)
## -----------------------------------------------------------------------------
## Provides TRUE seamless walk-in building interiors at real Harare CBD
## coordinates (no teleport boxes, no solid doorway-blocking AABBs):
##   - 4-wall perimeter StaticBody3D colliders with a 4.5m–8.0m open ground-level
##     doorway gap (left jamb wall, right jamb wall, overhead lintel beam)
##   - Solid upper-tower StaticBody3D collision strictly above the lobby ceiling
##   - Walkable interior floor slab, ceiling/skylight slab, & furnished lobby
##     colliders (columns, counters, escalators, seating, pews, kiosks, piers)
##   - Seamless Area3D interior presence detection (emits building_entered /
##     building_exited signals and optional HUD toast notifications)
##
## All 9 Hero GLB Harare CBD Enterable Buildings (Zero Procedural Filler Boxes):
##   1. Joina City Mall Concourse        (Jason Moyo Ave entrance)
##   2. Reserve Bank of Zimbabwe         (Samora Machel Ave colonnade entrance)
##   3. Eastgate Centre Biomimetic Atrium(Robert Mugabe Rd entrance)
##   4. Meikles Hotel Grand Lobby        (Porte-cochere facing Africa Unity Sq)
##   5. Karigamombe Centre Arcade        (Samora Machel / Julius Nyerere)
##   6. Old Mutual Centre Lobby          (Third St / Jason Moyo Ave)
##   7. ZB Life Banking Hall             (Jason Moyo Ave / First St)
##   8. Parliament Foyer                 (Nelson Mandela Ave / Third St)
##   9. Anglican Cathedral Nave          (St Mary & All Saints, Africa Unity Sq)
## =============================================================================

signal building_entered(building_id: String, display_name: String)
signal building_exited(building_id: String, display_name: String)
signal interiors_built(summary: Dictionary)

const WALL_THICKNESS_M: float = 0.65
const FLOOR_THICKNESS_M: float = 0.50
const CEILING_THICKNESS_M: float = 0.45
const MIN_DOORWAY_WIDTH_M: float = 4.0
const MAX_DOORWAY_WIDTH_M: float = 8.0

## Hero landmark exclusion zones synced with Wave-3 CBD placements
const HERO_LANDMARK_EXCLUSIONS: Array[Dictionary] = [
	{"id": "dominican_convent_showcase", "center": Vector2(-35.0, -184.0), "radius": 42.0},
	{"id": "joina_city_mall", "center": Vector2(-519.2, 289.0), "radius": 42.0},
	{"id": "harare_main_post_office", "center": Vector2(-520.0, 192.0), "radius": 36.0},
	{"id": "century_mall_harare", "center": Vector2(-611.28, -177.49), "radius": 36.0},
]

## Authoritative Harare CBD enterable building definitions aligned with
## HarareGeo (ORIGIN_LAT = -17.8292, ORIGIN_LON = 31.0522) and cbd_core.json.
## Doorway face conventions (local space before yaw_deg rotation):
##   "north" => -Z face, "south" => +Z face, "east" => +X face, "west" => -X face
const CBD_BUILDING_DEFINITIONS: Array[Dictionary] = [
	{
		"id": "joina_city_mall",
		"name": "Joina City Mall Concourse",
		"street": "Jason Moyo Ave",
		"world_pos": Vector3(-519.2, 0.0, 289.0),
		"yaw_deg": 0.0,
		"footprint": Vector2(36.0, 34.0),
		"lobby_height": 11.5,
		"upper_tower_height": 72.0,
		"door_face": "north",
		"door_width": 8.0,
		"door_height": 5.2,
		"accent_color": Color(0.22, 0.68, 0.88),
		"has_hero_glb": true,
		"exterior_shell_collision_only": true,
	},
	{
		"id": "rbz_banking_hall",
		"name": "Reserve Bank of Zimbabwe Banking Hall",
		"street": "Samora Machel Ave",
		"world_pos": Vector3(-290.46, 0.0, -339.34),
		"yaw_deg": 0.0,
		"footprint": Vector2(36.0, 34.0),
		"lobby_height": 11.0,
		"upper_tower_height": 108.0,
		"door_face": "south",
		"door_width": 7.0,
		"door_height": 5.4,
		"accent_color": Color(0.86, 0.72, 0.34),
		"has_hero_glb": true,
		"exterior_shell_collision_only": true,
	},
	{
		"id": "eastgate_centre_atrium",
		"name": "Eastgate Centre Biomimetic Atrium",
		"street": "Robert Mugabe Rd",
		"world_pos": Vector3(54.60, 0.0, 248.48),
		"yaw_deg": 0.0,
		"footprint": Vector2(44.0, 30.0),
		"lobby_height": 13.5,
		"upper_tower_height": 24.0,
		"door_face": "south",
		"door_width": 8.0,
		"door_height": 5.4,
		"accent_color": Color(0.82, 0.44, 0.24),
		"has_hero_glb": true,
		"exterior_shell_collision_only": true,
	},
	{
		"id": "meikles_hotel_lobby",
		"name": "Meikles Hotel Grand Lobby",
		"street": "Jason Moyo Ave (Africa Unity Square)",
		"world_pos": Vector3(58.40, 0.0, 126.74),
		"yaw_deg": 0.0,
		"footprint": Vector2(34.0, 26.0),
		"lobby_height": 8.5,
		"upper_tower_height": 34.0,
		"door_face": "north",
		"door_width": 6.0,
		"door_height": 4.6,
		"accent_color": Color(0.85, 0.68, 0.36),
		"has_hero_glb": true,
		"exterior_shell_collision_only": true,
	},
	{
		"id": "karigamombe_arcade",
		"name": "Karigamombe Centre Shopping Arcade",
		"street": "Samora Machel Ave",
		"world_pos": Vector3(-457.87, 0.0, -201.13),
		"yaw_deg": 0.0,
		"footprint": Vector2(24.0, 20.0),
		"lobby_height": 7.5,
		"upper_tower_height": 38.0,
		"door_face": "north",
		"door_width": 5.5,
		"door_height": 4.4,
		"accent_color": Color(0.76, 0.42, 0.28),
		"has_hero_glb": true,
		"exterior_shell_collision_only": true,
	},
	{
		"id": "old_mutual_lobby",
		"name": "Old Mutual Centre Lobby",
		"street": "Third St & Jason Moyo Ave",
		"world_pos": Vector3(137.97, 0.0, 21.26),
		"yaw_deg": 0.0,
		"footprint": Vector2(32.0, 26.0),
		"lobby_height": 8.5,
		"upper_tower_height": 36.0,
		"door_face": "west",
		"door_width": 5.5,
		"door_height": 4.5,
		"accent_color": Color(0.20, 0.60, 0.42),
		"has_hero_glb": true,
		"exterior_shell_collision_only": true,
	},
	{
		"id": "zb_life_banking_hall",
		"name": "ZB Life Banking Hall",
		"street": "Jason Moyo Ave & First St",
		"world_pos": Vector3(-31.85, 0.0, 177.63),
		"yaw_deg": 0.0,
		"footprint": Vector2(30.0, 26.0),
		"lobby_height": 8.0,
		"upper_tower_height": 48.0,
		"door_face": "north",
		"door_width": 5.5,
		"door_height": 4.4,
		"accent_color": Color(0.18, 0.62, 0.34),
		"has_hero_glb": true,
		"exterior_shell_collision_only": true,
	},
	{
		"id": "parliament_foyer",
		"name": "Parliament of Zimbabwe Foyer",
		"street": "Nelson Mandela Ave",
		"world_pos": Vector3(-2.03, 0.0, -129.24),
		"yaw_deg": 0.0,
		"footprint": Vector2(28.0, 24.0),
		"lobby_height": 9.0,
		"upper_tower_height": 14.0,
		"door_face": "south",
		"door_width": 5.0,
		"door_height": 4.6,
		"accent_color": Color(0.74, 0.22, 0.24),
		"has_hero_glb": true,
		"exterior_shell_collision_only": true,
	},
	{
		"id": "anglican_cathedral_nave",
		"name": "Anglican Cathedral Nave",
		"street": "Nelson Mandela Ave (Africa Unity Square)",
		"world_pos": Vector3(-101.65, 0.0, -118.79),
		"yaw_deg": 0.0,
		"footprint": Vector2(24.0, 38.0),
		"lobby_height": 13.0,
		"upper_tower_height": 12.0,
		"door_face": "south",
		"door_width": 4.6,
		"door_height": 4.8,
		"accent_color": Color(0.78, 0.64, 0.38),
		"has_hero_glb": true,
		"exterior_shell_collision_only": true,
	},
]

@export var auto_build_on_ready: bool = true
@export var enable_interior_lights: bool = true
@export var show_entrance_signage: bool = true
@export var collision_layer_bits: int = 1
@export var collision_mask_bits: int = 1

var _ground_height_callable: Callable = Callable()
var _buildings_root: Node3D = null
var _mat_cache: Dictionary = {}
var _noise_cache: Dictionary = {}
var _texture_cache: Dictionary = {}

## Registry keyed by building_id -> metadata & collider/node references
var _building_registry: Dictionary = {}
var _active_building_id: String = ""


func _ready() -> void:
	_ensure_root()
	if auto_build_on_ready:
		build_all_buildings()


# =============================================================================
# PUBLIC API
# =============================================================================

func set_ground_height_provider(callable_fn: Callable) -> void:
	_ground_height_callable = callable_fn


func build_interiors(ground_provider: Variant = null) -> Dictionary:
	if ground_provider is Callable:
		_ground_height_callable = ground_provider as Callable
	return build_all_buildings()


func build_all_buildings(anchor_overrides: Dictionary = {}) -> Dictionary:
	_ensure_root()
	_clear_children(_buildings_root)
	_building_registry.clear()
	_active_building_id = ""
	_build_shared_materials()

	var total_wall_colliders: int = 0
	var total_furniture_colliders: int = 0
	var total_lights: int = 0

	for def: Dictionary in CBD_BUILDING_DEFINITIONS:
		var has_hero_glb: bool = bool(def.get("has_hero_glb", false))
		if not has_hero_glb:
			continue
		var exterior_shell_collision_only: bool = bool(def.get("exterior_shell_collision_only", true))
		var bid: String = str(def["id"])
		# Joina City uses the full modular Blender V2 PBR loader (JoinaCityV2Loader) with exact collision
		if bid == "joina_city_mall":
			continue
		var display_name: String = str(def["name"])
		var street: String = str(def["street"])
		var world_pos: Vector3 = def["world_pos"] as Vector3
		var yaw_deg: float = float(def.get("yaw_deg", 0.0))
		var footprint: Vector2 = def["footprint"] as Vector2
		var lobby_h: float = float(def["lobby_height"])
		var upper_h: float = float(def["upper_tower_height"])
		var door_face: String = str(def["door_face"])
		var door_w: float = clampf(float(def["door_width"]), MIN_DOORWAY_WIDTH_M, MAX_DOORWAY_WIDTH_M)
		var door_h: float = minf(float(def["door_height"]), lobby_h - 0.8)
		var accent: Color = def["accent_color"] as Color

		if anchor_overrides.has(bid):
			var ov: Dictionary = anchor_overrides[bid]
			if ov.has("world_pos") and ov["world_pos"] is Vector3:
				world_pos = ov["world_pos"] as Vector3
			yaw_deg = float(ov.get("yaw_deg", yaw_deg))

		var gy: float = _sample_ground_height(world_pos.x, world_pos.z)
		world_pos.y = gy

		var b_root := Node3D.new()
		b_root.name = "Enterable_" + bid
		b_root.position = world_pos
		b_root.rotation_degrees.y = yaw_deg
		_buildings_root.add_child(b_root)

		var stats: Dictionary = {
			"wall_colliders": 0,
			"furniture_colliders": 0,
			"lights": 0,
		}

		# 1. Build 4-wall walkable perimeter shell with open doorway gap + upper tower collider
		var shell_info: Dictionary = _build_walkable_perimeter_shell(
			b_root, bid, footprint, lobby_h, upper_h, door_face, door_w, door_h, stats, exterior_shell_collision_only
		)

		# 2. Build bespoke furnished interior lobby & architectural details
		_build_bespoke_interior(b_root, bid, footprint, lobby_h, door_face, door_w, door_h, accent, stats)

		# 3. Build exterior architectural doorway portal & street signage
		if show_entrance_signage:
			_build_entrance_portal_frame(b_root, display_name, street, footprint, door_face, door_w, door_h, accent, exterior_shell_collision_only)

		# 4. Build seamless Area3D presence volume inside lobby
		_build_interior_presence_zone(b_root, bid, display_name, footprint, lobby_h)

		var doorway_local: Vector3 = shell_info["doorway_center_local"] as Vector3
		var doorway_world: Vector3 = world_pos + doorway_local.rotated(Vector3.UP, deg_to_rad(yaw_deg))

		_building_registry[bid] = {
			"id": bid,
			"name": display_name,
			"street": street,
			"node": b_root,
			"world_pos": world_pos,
			"yaw_deg": yaw_deg,
			"footprint": footprint,
			"lobby_height": lobby_h,
			"upper_tower_height": upper_h,
			"door_face": door_face,
			"door_width": door_w,
			"door_height": door_h,
			"doorway_local": doorway_local,
			"doorway_world": doorway_world,
			"wall_colliders": int(stats["wall_colliders"]),
			"furniture_colliders": int(stats["furniture_colliders"]),
			"lights": int(stats["lights"]),
		}

		total_wall_colliders += int(stats["wall_colliders"])
		total_furniture_colliders += int(stats["furniture_colliders"])
		total_lights += int(stats["lights"])

	var summary: Dictionary = {
		"buildings_built": _building_registry.size(),
		"building_ids": _building_registry.keys(),
		"total_wall_colliders": total_wall_colliders,
		"total_furniture_colliders": total_furniture_colliders,
		"total_lights": total_lights,
	}
	interiors_built.emit(summary)
	return summary


func get_building_registry() -> Dictionary:
	return _building_registry.duplicate(true)


func get_landmark_exclusions() -> Array[Dictionary]:
	return HERO_LANDMARK_EXCLUSIONS


func get_building_info(building_id: String) -> Dictionary:
	return _building_registry.get(building_id, {})


func get_active_building_id() -> String:
	return _active_building_id


func is_player_inside_building() -> bool:
	return _active_building_id != ""


## Programmatically audits every enterable building to verify:
##   1. Doorway width is strictly within 4.0m–8.0m.
##   2. Zero StaticBody3D BoxShape3D colliders block the ground-level doorway walk-in corridor.
##   3. Perimeter walls, floor slab, ceiling slab, and upper-tower collision all exist.
func verify_doorway_clearances() -> Dictionary:
	var all_clear: bool = true
	var per_building: Dictionary = {}

	for bid: String in _building_registry.keys():
		var info: Dictionary = _building_registry[bid]
		var b_root: Node3D = info["node"] as Node3D
		var door_w: float = float(info["door_width"])
		var door_h: float = float(info["door_height"])
		var door_local: Vector3 = info["doorway_local"] as Vector3
		var face: String = str(info["door_face"])

		# Test corridor AABB passing straight through the open doorway at walking height (Y: 0.25m..2.1m)
		var corridor_size := Vector3(door_w - 0.6, 1.85, 3.6)
		if face == "east" or face == "west":
			corridor_size = Vector3(3.6, 1.85, door_w - 0.6)
		var corridor_aabb := AABB(
			Vector3(door_local.x - corridor_size.x * 0.5, 0.25, door_local.z - corridor_size.z * 0.5),
			corridor_size
		)

		var blocking_shapes: PackedStringArray = PackedStringArray()
		var collider_count: int = 0
		var stack: Array[Node] = [b_root]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is CollisionShape3D and cur.get_parent() is StaticBody3D:
				collider_count += 1
				var cs: CollisionShape3D = cur as CollisionShape3D
				if cs.shape is BoxShape3D:
					var bsz: Vector3 = (cs.shape as BoxShape3D).size
					var rel_pos: Vector3 = _get_local_pos_relative_to(cs, b_root)
					var shape_aabb := AABB(rel_pos - bsz * 0.5, bsz)
					if shape_aabb.intersects(corridor_aabb):
						blocking_shapes.append(str(cs.get_parent().name) + "/" + str(cs.name))
			for ch: Node in cur.get_children():
				stack.append(ch)

		var width_ok: bool = door_w >= MIN_DOORWAY_WIDTH_M and door_w <= MAX_DOORWAY_WIDTH_M
		var height_ok: bool = door_h >= 3.2
		var clear_ok: bool = blocking_shapes.is_empty() and width_ok and height_ok and collider_count >= 7
		if not clear_ok:
			all_clear = false

		per_building[bid] = {
			"clear": clear_ok,
			"door_width_m": door_w,
			"door_height_m": door_h,
			"collider_count": collider_count,
			"blocking_shapes": blocking_shapes,
		}

	return {
		"all_clear": all_clear,
		"buildings_checked": per_building.size(),
		"details": per_building,
	}


# =============================================================================
# 4-WALL WALKABLE PERIMETER COLLIDER & UPPER-TOWER SHELL BUILDER
# =============================================================================

func _build_walkable_perimeter_shell(
	root: Node3D,
	bid: String,
	footprint: Vector2,
	lobby_h: float,
	upper_h: float,
	door_face: String,
	door_w: float,
	door_h: float,
	stats: Dictionary,
	exterior_shell_collision_only: bool = true
) -> Dictionary:
	var w: float = footprint.x
	var d: float = footprint.y
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var t: float = WALL_THICKNESS_M

	var mat_keys: Dictionary = _get_shell_materials(bid)
	var floor_mat: String = str(mat_keys["floor"])
	var wall_mat: String = str(mat_keys["wall"])
	var ceil_mat: String = str(mat_keys["ceiling"])
	var tower_mat: String = str(mat_keys["tower"])
	var open_skylight: bool = bool(mat_keys.get("skylight", false))

	var shell_node := Node3D.new()
	shell_node.name = "WalkableShell"
	root.add_child(shell_node)

	# 1. Walkable Interior Floor Slab (top surface flush at Y = 0.02m so it sits cleanly above urban concrete)
	_add_collidable_box(
		shell_node, "FloorSlab",
		Vector3(0.0, -FLOOR_THICKNESS_M * 0.5 + 0.02, 0.0),
		Vector3(w, FLOOR_THICKNESS_M, d),
		floor_mat, stats, true
	)

	# 2. Four Perimeter Walls — ONLY the designated entrance wall is split with an open doorway gap!
	# When exterior_shell_collision_only is true, exterior walls are collision-only so zero boxes render over hero GLBs.
	var doorway_center := Vector3.ZERO

	# NORTH WALL (-Z)
	if door_face == "north":
		_add_wall_with_doorway_z(shell_node, "NorthWall", -hd + t * 0.5, w, lobby_h, t, door_w, door_h, wall_mat, stats, exterior_shell_collision_only)
		doorway_center = Vector3(0.0, 0.0, -hd)
	else:
		_add_shell_box(shell_node, "NorthWall", Vector3(0.0, lobby_h * 0.5, -hd + t * 0.5), Vector3(w, lobby_h, t), wall_mat, stats, exterior_shell_collision_only)

	# SOUTH WALL (+Z)
	if door_face == "south":
		_add_wall_with_doorway_z(shell_node, "SouthWall", hd - t * 0.5, w, lobby_h, t, door_w, door_h, wall_mat, stats, exterior_shell_collision_only)
		doorway_center = Vector3(0.0, 0.0, hd)
	else:
		_add_shell_box(shell_node, "SouthWall", Vector3(0.0, lobby_h * 0.5, hd - t * 0.5), Vector3(w, lobby_h, t), wall_mat, stats, exterior_shell_collision_only)

	# WEST WALL (-X)
	if door_face == "west":
		_add_wall_with_doorway_x(shell_node, "WestWall", -hw + t * 0.5, d - t * 2.0, lobby_h, t, door_w, door_h, wall_mat, stats, exterior_shell_collision_only)
		doorway_center = Vector3(-hw, 0.0, 0.0)
	else:
		_add_shell_box(shell_node, "WestWall", Vector3(-hw + t * 0.5, lobby_h * 0.5, 0.0), Vector3(t, lobby_h, d - t * 2.0), wall_mat, stats, exterior_shell_collision_only)

	# EAST WALL (+X)
	if door_face == "east":
		_add_wall_with_doorway_x(shell_node, "EastWall", hw - t * 0.5, d - t * 2.0, lobby_h, t, door_w, door_h, wall_mat, stats, exterior_shell_collision_only)
		doorway_center = Vector3(hw, 0.0, 0.0)
	else:
		_add_shell_box(shell_node, "EastWall", Vector3(hw - t * 0.5, lobby_h * 0.5, 0.0), Vector3(t, lobby_h, d - t * 2.0), wall_mat, stats, exterior_shell_collision_only)

	# 3. Lobby Ceiling Slab (split with glass skylight bay for Eastgate biomimetic atrium)
	var ceil_y: float = lobby_h + CEILING_THICKNESS_M * 0.5
	if open_skylight:
		var sky_w: float = minf(w * 0.44, 18.0)
		var side_w: float = maxf((w - sky_w) * 0.5, 2.0)
		_add_shell_box(shell_node, "CeilingLeft", Vector3(-hw + side_w * 0.5, ceil_y, 0.0), Vector3(side_w, CEILING_THICKNESS_M, d), ceil_mat, stats, exterior_shell_collision_only)
		_add_shell_box(shell_node, "CeilingRight", Vector3(hw - side_w * 0.5, ceil_y, 0.0), Vector3(side_w, CEILING_THICKNESS_M, d), ceil_mat, stats, exterior_shell_collision_only)
		if not exterior_shell_collision_only:
			_add_visual_box(shell_node, "SkylightGlassRoof", Vector3(0.0, lobby_h + 0.15, 0.0), Vector3(sky_w, 0.18, d - 2.0), "skylight_glass")
	else:
		_add_shell_box(shell_node, "CeilingSlab", Vector3(0.0, ceil_y, 0.0), Vector3(w, CEILING_THICKNESS_M, d), ceil_mat, stats, exterior_shell_collision_only)

	# 4. Solid Upper-Tower Collision (strictly collision-only on hero GLBs so no box exteriors render over GLBs!)
	if upper_h > 1.0:
		var tower_base_y: float = lobby_h + CEILING_THICKNESS_M
		if open_skylight:
			# Twin perimeter upper-office blocks flanking the open glass atrium (Eastgate Centre) — collision-only
			var wing_w: float = maxf((w - 16.0) * 0.5, 4.0)
			_add_shell_box(
				shell_node, "UpperTowerWestWing",
				Vector3(-hw + wing_w * 0.5, tower_base_y + upper_h * 0.5, 0.0),
				Vector3(wing_w, upper_h, d),
				tower_mat, stats, true
			)
			_add_shell_box(
				shell_node, "UpperTowerEastWing",
				Vector3(hw - wing_w * 0.5, tower_base_y + upper_h * 0.5, 0.0),
				Vector3(wing_w, upper_h, d),
				tower_mat, stats, true
			)
		else:
			_add_shell_box(
				shell_node, "UpperTowerVolume",
				Vector3(0.0, tower_base_y + upper_h * 0.5, 0.0),
				Vector3(w, upper_h, d),
				tower_mat, stats, exterior_shell_collision_only
			)

	return {
		"doorway_center_local": doorway_center,
	}


func _add_shell_box(
	parent_node: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat_key: String,
	stats: Dictionary,
	collision_only: bool
) -> void:
	if collision_only:
		_add_collision_only_box(parent_node, node_name, pos, size, stats, true)
	else:
		_add_collidable_box(parent_node, node_name, pos, size, mat_key, stats, true)


func _add_wall_with_doorway_z(
	parent_node: Node3D,
	wall_prefix: String,
	wall_z: float,
	total_width: float,
	wall_h: float,
	thickness: float,
	door_w: float,
	door_h: float,
	mat_key: String,
	stats: Dictionary,
	collision_only: bool = true
) -> void:
	var seg_w: float = maxf((total_width - door_w) * 0.5, 1.0)
	var half_span: float = door_w * 0.5 + seg_w * 0.5
	# Left & Right ground-to-ceiling wall segments flanking the open doorway
	_add_shell_box(parent_node, wall_prefix + "_Left", Vector3(-half_span, wall_h * 0.5, wall_z), Vector3(seg_w, wall_h, thickness), mat_key, stats, collision_only)
	_add_shell_box(parent_node, wall_prefix + "_Right", Vector3(half_span, wall_h * 0.5, wall_z), Vector3(seg_w, wall_h, thickness), mat_key, stats, collision_only)
	# Overhead lintel header strictly above door_h
	var header_h: float = maxf(wall_h - door_h, 0.4)
	_add_shell_box(parent_node, wall_prefix + "_Header", Vector3(0.0, door_h + header_h * 0.5, wall_z), Vector3(door_w, header_h, thickness), mat_key, stats, collision_only)


func _add_wall_with_doorway_x(
	parent_node: Node3D,
	wall_prefix: String,
	wall_x: float,
	total_depth: float,
	wall_h: float,
	thickness: float,
	door_w: float,
	door_h: float,
	mat_key: String,
	stats: Dictionary,
	collision_only: bool = true
) -> void:
	var seg_d: float = maxf((total_depth - door_w) * 0.5, 1.0)
	var half_span: float = door_w * 0.5 + seg_d * 0.5
	_add_shell_box(parent_node, wall_prefix + "_North", Vector3(wall_x, wall_h * 0.5, -half_span), Vector3(thickness, wall_h, seg_d), mat_key, stats, collision_only)
	_add_shell_box(parent_node, wall_prefix + "_South", Vector3(wall_x, wall_h * 0.5, half_span), Vector3(thickness, wall_h, seg_d), mat_key, stats, collision_only)
	var header_h: float = maxf(wall_h - door_h, 0.4)
	_add_shell_box(parent_node, wall_prefix + "_Header", Vector3(wall_x, door_h + header_h * 0.5, 0.0), Vector3(thickness, header_h, door_w), mat_key, stats, collision_only)


# =============================================================================
# BESPOKE FURNISHED INTERIORS FOR ALL 10 HARARE CBD BUILDINGS
# =============================================================================

func _build_bespoke_interior(
	root: Node3D,
	bid: String,
	fp: Vector2,
	lobby_h: float,
	_door_face: String,
	_door_w: float,
	_door_h: float,
	accent: Color,
	stats: Dictionary
) -> void:
	var furn := Node3D.new()
	furn.name = "FurnishedInterior"
	root.add_child(furn)

	match bid:
		"joina_city_mall":
			_furnish_joina_city_concourse(furn, fp, lobby_h, stats)
		"rbz_banking_hall":
			_furnish_rbz_banking_hall(furn, fp, lobby_h, stats)
		"eastgate_centre_atrium":
			_furnish_eastgate_atrium(furn, fp, lobby_h, stats)
		"meikles_hotel_lobby":
			_furnish_meikles_grand_lobby(furn, fp, lobby_h, stats)
		"karigamombe_arcade":
			_furnish_karigamombe_arcade(furn, fp, lobby_h, stats)
		"old_mutual_lobby":
			_furnish_old_mutual_lobby(furn, fp, lobby_h, stats)
		"zb_life_banking_hall":
			_furnish_zb_life_banking_hall(furn, fp, lobby_h, stats)
		"parliament_foyer":
			_furnish_parliament_foyer(furn, fp, lobby_h, stats)
		"anglican_cathedral_nave":
			_furnish_anglican_cathedral_nave(furn, fp, lobby_h, stats)
		_:
			_add_lobby_lights(furn, [Vector3(0.0, lobby_h - 1.2, 0.0)], Color(1.0, 0.96, 0.90), 3.0, 22.0, stats)

	# Subtle accent floor inlay strip inside entrance threshold
	var _unused_accent: Color = accent


## 1. Joina City Mall Concourse (entrance: north -Z off Jason Moyo Ave)
func _furnish_joina_city_concourse(root: Node3D, fp: Vector2, h: float, stats: Dictionary) -> void:
	# Polished marble atrium floor inlay
	_add_visual_box(root, "MarbleAtriumInlay", Vector3(0.0, 0.04, 1.0), Vector3(14.0, 0.04, 22.0), "marble_cream")

	# Interior marble columns flanking the central mall concourse
	for side: float in [-1.0, 1.0]:
		for z_col: float in [-10.0, -3.0, 4.0, 11.0]:
			_add_collidable_cylinder(root, "AtriumCol", Vector3(side * 8.4, h * 0.5, z_col), 0.58, h, "marble_white", stats)
			_add_visual_box(root, "ColBase", Vector3(side * 8.4, 0.35, z_col), Vector3(1.45, 0.7, 1.45), "granite_dark")

		# Upper mezzanine retail balconies + glass balustrades
		_add_collidable_box(root, "UpperGallery", Vector3(side * 12.6, 5.4, 0.0), Vector3(9.4, 0.42, fp.y - 2.0), "marble_white", stats, false)
		_add_collidable_box(root, "GalleryRail", Vector3(side * 8.0, 6.15, 0.0), Vector3(0.16, 1.1, fp.y - 3.0), "shop_glass", stats, false)

		# Ground-floor retail storefronts (3 shops per side)
		for z_shop: float in [-9.0, 0.0, 9.0]:
			_add_collidable_box(root, "RetailBay", Vector3(side * 15.8, 2.2, z_shop), Vector3(3.0, 4.4, 7.2), "retail_facade", stats, false)
			_add_visual_box(root, "ShopGlass", Vector3(side * 14.22, 2.0, z_shop), Vector3(0.12, 3.0, 5.6), "shop_glass")
			_add_visual_box(root, "ShopSign", Vector3(side * 14.08, 3.85, z_shop), Vector3(0.22, 0.58, 6.2), "emissive_cyan")

	# Twin criss-crossing escalator banks set back in the rear concourse (leaves north doorway completely open)
	for side: float in [-1.0, 1.0]:
		var esc: MeshInstance3D = _add_collidable_box(root, "EscalatorBank", Vector3(side * 2.5, 2.75, 4.2), Vector3(1.65, 0.48, 10.6), "steel_dark", stats, false)
		esc.rotation_degrees.x = -29.0 * side
		var rail: MeshInstance3D = _add_visual_box(root, "EscalatorRail", Vector3(side * 3.35, 3.35, 4.2), Vector3(0.12, 0.95, 10.6), "shop_glass")
		rail.rotation_degrees.x = -29.0 * side

	# Mall directory totem & lounge benches (offset from doorway center line)
	_add_collidable_box(root, "DirectoryKiosk", Vector3(-4.6, 1.35, -7.5), Vector3(1.3, 2.7, 0.55), "steel_dark", stats, false)
	_add_visual_box(root, "DirectoryScreen", Vector3(-4.6, 1.55, -7.82), Vector3(1.0, 1.55, 0.08), "emissive_cyan")
	_add_collidable_box(root, "AtriumBench", Vector3(4.8, 0.42, -7.5), Vector3(3.2, 0.55, 1.1), "warm_timber", stats, false)

	# Glowing ceiling light strips & OmniLights
	for z_l: float in [-10.0, -3.0, 4.0, 11.0]:
		_add_visual_box(root, "CeilingLightStrip", Vector3(0.0, h - 0.14, z_l), Vector3(12.0, 0.14, 0.45), "emissive_warm")
	_add_lobby_lights(root, [
		Vector3(0.0, h - 1.2, -9.0),
		Vector3(0.0, h - 1.2, 0.0),
		Vector3(0.0, h - 1.2, 9.0),
		Vector3(-11.0, 4.2, 0.0),
		Vector3(11.0, 4.2, 0.0),
	], Color(0.96, 0.98, 1.0), 3.6, 26.0, stats)


## 2. Reserve Bank of Zimbabwe Banking Hall (entrance: south +Z off Samora Machel Ave)
func _furnish_rbz_banking_hall(root: Node3D, fp: Vector2, h: float, stats: Dictionary) -> void:
	# Polished granite & cream marble inlaid floor medallion
	_add_visual_box(root, "RBZFloorMedallion", Vector3(0.0, 0.04, 0.0), Vector3(10.0, 0.04, 16.0), "marble_cream")

	# Monumental fluted granite colonnade flanking the banking nave
	for side: float in [-1.0, 1.0]:
		for z_c: float in [-10.0, -3.5, 3.0, 9.5]:
			_add_collidable_cylinder(root, "GraniteColumn", Vector3(side * 8.6, h * 0.5, z_c), 0.72, h, "granite_wall", stats)
			_add_collidable_box(root, "ColumnPlinth", Vector3(side * 8.6, 0.45, z_c), Vector3(1.85, 0.9, 1.85), "granite_dark", stats, false)

	# Stepped granite & brass teller counters along north rear wall
	_add_collidable_box(root, "TellerCounterMain", Vector3(0.0, 0.62, -9.8), Vector3(14.0, 1.24, 1.8), "granite_wall", stats, false)
	_add_visual_box(root, "TellerBrassTrim", Vector3(0.0, 1.28, -9.8), Vector3(14.3, 0.12, 2.0), "brass_gold")
	_add_visual_box(root, "TellerGlassScreen", Vector3(0.0, 2.05, -9.4), Vector3(13.6, 1.45, 0.10), "shop_glass")
	for div_x: float in [-5.0, -1.7, 1.7, 5.0]:
		_add_visual_box(root, "TellerDivider", Vector3(div_x, 2.05, -9.4), Vector3(0.14, 1.5, 0.24), "brass_gold")

	# Rear state emblem plaque on north wall
	_add_visual_box(root, "StateEmblemPlaque", Vector3(0.0, 5.4, -fp.y * 0.5 + 0.82), Vector3(4.6, 4.6, 0.22), "brass_gold")

	# Security turnstile pedestals inside south entrance (with 3.2m wide clear central walkway!)
	for tx: float in [-4.2, -2.2, 2.2, 4.2]:
		_add_collidable_box(root, "SecurityTurnstile", Vector3(tx, 0.55, 8.2), Vector3(0.36, 1.1, 1.45), "steel_dark", stats, false)

	# Grand brass chandelier + recessed ceiling coffers
	_add_visual_box(root, "GrandChandelier", Vector3(0.0, h - 2.2, -1.0), Vector3(4.8, 0.35, 4.8), "brass_gold")
	_add_visual_box(root, "ChandelierGlow", Vector3(0.0, h - 2.45, -1.0), Vector3(4.2, 0.18, 4.2), "emissive_warm")
	for z_r: float in [-9.0, 0.0, 8.0]:
		_add_visual_box(root, "RecessedStrip", Vector3(0.0, h - 0.14, z_r), Vector3(10.0, 0.12, 0.38), "emissive_warm")

	_add_lobby_lights(root, [
		Vector3(0.0, h - 1.8, -8.5),
		Vector3(0.0, h - 2.6, -1.0),
		Vector3(0.0, h - 1.8, 8.0),
		Vector3(-12.0, 5.0, 0.0),
		Vector3(12.0, 5.0, 0.0),
	], Color(1.0, 0.94, 0.80), 3.8, 28.0, stats)


## 3. Eastgate Centre Biomimetic Atrium (entrance: south +Z off Robert Mugabe Rd)
func _furnish_eastgate_atrium(root: Node3D, fp: Vector2, h: float, stats: Dictionary) -> void:
	# Concrete skylight ribs spanning the biomimetic glass roof
	for z_rib: float in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		_add_visual_box(root, "BiomimeticRib", Vector3(0.0, h - 0.55, z_rib), Vector3(19.0, 0.55, 0.50), "concrete_rib")

	# Multi-level elevated walkway bridge spanning across the atrium (Y = 5.4m, well above walking headroom!)
	_add_collidable_box(root, "AtriumWalkwayBridge", Vector3(0.0, 5.4, -1.5), Vector3(18.0, 0.45, 3.6), "terrazzo_warm", stats, false)
	_add_collidable_box(root, "BridgeRailNorth", Vector3(0.0, 6.15, -3.22), Vector3(18.0, 1.05, 0.14), "steel_dark", stats, false)
	_add_collidable_box(root, "BridgeRailSouth", Vector3(0.0, 6.15, 0.22), Vector3(18.0, 1.05, 0.14), "steel_dark", stats, false)

	# Terracotta brick interior piers, side mezzanines, & ground-floor cafes/shops
	for side: float in [-1.0, 1.0]:
		_add_collidable_box(root, "MezzanineDeck", Vector3(side * 15.2, 5.4, 0.0), Vector3(12.0, 0.45, fp.y - 1.8), "terrazzo_warm", stats, false)
		_add_collidable_box(root, "MezzanineRail", Vector3(side * 9.3, 6.15, 0.0), Vector3(0.16, 1.05, fp.y - 2.4), "steel_dark", stats, false)
		for z_pier: float in [-10.5, -3.5, 3.5, 10.5]:
			_add_collidable_box(root, "TerracottaPier", Vector3(side * 9.4, h * 0.5, z_pier), Vector3(1.25, h, 1.25), "terracotta_brick", stats, false)

		# Ground-floor cafe counters & shopfronts
		for z_s: float in [-8.0, 0.0, 8.0]:
			_add_collidable_box(root, "CafeShopBay", Vector3(side * 19.6, 2.2, z_s), Vector3(3.2, 4.4, 6.2), "retail_facade", stats, false)
			_add_visual_box(root, "CafeGlass", Vector3(side * 17.9, 2.0, z_s), Vector3(0.12, 2.9, 4.8), "shop_glass")
			_add_visual_box(root, "CafeAwning", Vector3(side * 17.3, 3.7, z_s), Vector3(1.4, 0.28, 5.4), "terracotta_brick")

		# Cafe seating clusters outside the shops
		for z_t: float in [-6.5, 0.0, 6.5]:
			_add_collidable_cylinder(root, "CafeTable", Vector3(side * 13.5, 0.42, z_t), 0.65, 0.84, "warm_timber", stats)

	# Central atrium terracotta planters & timber benches (placed clear of the south doorway)
	for z_pl: float in [-8.0, -1.5]:
		_add_collidable_box(root, "AtriumPlanter", Vector3(0.0, 0.48, z_pl), Vector3(3.6, 0.96, 2.2), "terracotta_brick", stats, false)
		_add_visual_box(root, "PlanterFoliage", Vector3(0.0, 1.32, z_pl), Vector3(2.8, 0.85, 1.6), "foliage_green")
		_add_collidable_box(root, "PlanterBenchW", Vector3(-2.6, 0.42, z_pl), Vector3(0.75, 0.50, 2.0), "warm_timber", stats, false)
		_add_collidable_box(root, "PlanterBenchE", Vector3(2.6, 0.42, z_pl), Vector3(0.75, 0.50, 2.0), "warm_timber", stats, false)

	_add_lobby_lights(root, [
		Vector3(0.0, h - 1.6, -8.0),
		Vector3(0.0, h - 1.6, 0.0),
		Vector3(0.0, h - 1.6, 8.0),
		Vector3(-14.0, 4.2, 0.0),
		Vector3(14.0, 4.2, 0.0),
	], Color(1.0, 0.94, 0.84), 3.8, 28.0, stats)


## 4. Meikles Hotel Grand Lobby (entrance: north -Z porte-cochere facing Africa Unity Square)
func _furnish_meikles_grand_lobby(root: Node3D, fp: Vector2, h: float, stats: Dictionary) -> void:
	# Exterior porte-cochere canopy & marble columns outside north entrance (-Z)
	var pc_z: float = -fp.y * 0.5 - 3.6
	_add_collidable_box(root, "PorteCochereCanopy", Vector3(0.0, 4.85, pc_z), Vector3(13.0, 0.55, 7.2), "marble_cream", stats, false)
	_add_visual_box(root, "PorteCochereBrassTrim", Vector3(0.0, 4.55, pc_z - 3.55), Vector3(13.1, 0.16, 0.16), "brass_gold")
	for px: float in [-5.8, 5.8]:
		_add_collidable_cylinder(root, "PorteCochereCol", Vector3(px, 2.35, pc_z - 2.6), 0.46, 4.7, "marble_white", stats)

	# Plush lobby carpet & marble border
	_add_visual_box(root, "GrandLobbyRug", Vector3(0.0, 0.04, 1.0), Vector3(12.0, 0.04, 14.0), "crimson_carpet")

	# Grand Reception Desk (south-west rear)
	_add_collidable_box(root, "ReceptionDesk", Vector3(-6.2, 0.58, 7.2), Vector3(7.6, 1.16, 1.45), "mahogany_wood", stats, false)
	_add_visual_box(root, "ReceptionMarbleTop", Vector3(-6.2, 1.20, 7.2), Vector3(7.9, 0.10, 1.65), "marble_cream")
	_add_visual_box(root, "ReceptionBackdrop", Vector3(-6.2, 3.6, 11.4), Vector3(8.5, 4.8, 0.25), "mahogany_wood")
	_add_visual_box(root, "MeiklesBrassSign", Vector3(-6.2, 4.4, 11.2), Vector3(4.2, 0.65, 0.12), "brass_gold")

	# Lounge sofa clusters & coffee tables (east & west wings)
	for lx: float in [-10.5, 10.5]:
		_add_collidable_box(root, "LoungeSofaBack", Vector3(lx, 0.45, -1.5), Vector3(1.2, 0.90, 4.2), "lounge_velvet", stats, false)
		_add_collidable_box(root, "LoungeTable", Vector3(lx + (-2.4 if lx > 0.0 else 2.4), 0.30, -1.5), Vector3(1.4, 0.52, 2.4), "mahogany_wood", stats, false)
		_add_collidable_box(root, "LoungeArmchair", Vector3(lx + (-4.4 if lx > 0.0 else 4.4), 0.45, -1.5), Vector3(1.1, 0.85, 1.1), "lounge_velvet", stats, false)

	# Warm brass chandeliers
	for cx: float in [-5.0, 5.0]:
		_add_visual_box(root, "BrassChandelier", Vector3(cx, h - 1.6, 0.5), Vector3(2.4, 0.32, 2.4), "brass_gold")
		_add_visual_box(root, "BrassChandelierGlow", Vector3(cx, h - 1.82, 0.5), Vector3(1.9, 0.18, 1.9), "emissive_warm")

	_add_lobby_lights(root, [
		Vector3(0.0, h - 1.8, -5.0),
		Vector3(-5.0, h - 2.0, 0.5),
		Vector3(5.0, h - 2.0, 0.5),
		Vector3(-6.2, 4.2, 7.0),
		Vector3(0.0, 4.2, pc_z),
	], Color(1.0, 0.88, 0.68), 3.4, 24.0, stats)


## 5. Karigamombe Centre Shopping Arcade (entrance: north -Z)
func _furnish_karigamombe_arcade(root: Node3D, _fp: Vector2, h: float, stats: Dictionary) -> void:
	_add_visual_box(root, "ArcadeRunner", Vector3(0.0, 0.04, 0.0), Vector3(5.8, 0.04, 17.6), "terrazzo_warm")
	for side: float in [-1.0, 1.0]:
		for z_s: float in [-5.6, 0.2, 6.0]:
			_add_collidable_box(root, "ArcadeShop", Vector3(side * 9.6, 2.1, z_s), Vector3(2.6, 4.2, 4.6), "retail_facade", stats, false)
			_add_visual_box(root, "ArcadeGlass", Vector3(side * 8.24, 1.9, z_s), Vector3(0.12, 2.7, 3.6), "shop_glass")
			_add_visual_box(root, "ArcadeSign", Vector3(side * 8.12, 3.65, z_s), Vector3(0.20, 0.50, 4.0), "terracotta_brick")
		for z_c: float in [-2.6, 3.4]:
			_add_collidable_cylinder(root, "ArcadeCol", Vector3(side * 5.0, h * 0.5, z_c), 0.38, h, "concrete_rib", stats)

	# Central directory & planter bench at rear
	_add_collidable_box(root, "ArcadePlanter", Vector3(0.0, 0.45, 6.2), Vector3(2.8, 0.90, 1.8), "terracotta_brick", stats, false)
	_add_visual_box(root, "ArcadeFoliage", Vector3(0.0, 1.25, 6.2), Vector3(2.1, 0.75, 1.2), "foliage_green")
	for z_l: float in [-6.0, 0.0, 6.0]:
		_add_visual_box(root, "ArcadeCeilingLight", Vector3(0.0, h - 0.14, z_l), Vector3(6.8, 0.12, 0.36), "emissive_warm")

	_add_lobby_lights(root, [
		Vector3(0.0, h - 1.1, -6.0),
		Vector3(0.0, h - 1.1, 0.5),
		Vector3(0.0, h - 1.1, 7.0),
	], Color(1.0, 0.94, 0.84), 3.2, 22.0, stats)


## 6. Old Mutual Centre Lobby (entrance: west -X)
func _furnish_old_mutual_lobby(root: Node3D, _fp: Vector2, h: float, stats: Dictionary) -> void:
	# Corporate granite concierge desk (facing west entrance)
	_add_collidable_box(root, "ConciergeDesk", Vector3(3.5, 0.56, 0.0), Vector3(1.6, 1.12, 6.4), "granite_dark", stats, false)
	_add_visual_box(root, "ConciergeTrim", Vector3(3.5, 1.16, 0.0), Vector3(1.75, 0.08, 6.6), "emissive_emerald")

	# Elevator bank core along east rear wall
	_add_collidable_box(root, "ElevatorCore", Vector3(13.2, h * 0.5, 0.0), Vector3(3.6, h, 14.0), "granite_wall", stats, false)
	for ez: float in [-4.5, -1.5, 1.5, 4.5]:
		_add_visual_box(root, "ElevatorDoor", Vector3(11.35, 1.45, ez), Vector3(0.10, 2.9, 1.9), "steel_light")
		_add_visual_box(root, "ElevatorFrame", Vector3(11.30, 3.02, ez), Vector3(0.14, 0.22, 2.1), "brass_gold")

	# Waiting lounge seating on north & south flanks
	for side: float in [-1.0, 1.0]:
		_add_collidable_box(root, "WaitingSofa", Vector3(-3.5, 0.44, side * 9.2), Vector3(4.2, 0.88, 1.15), "lounge_velvet", stats, false)
		_add_collidable_box(root, "CoffeeTable", Vector3(-3.5, 0.28, side * 7.2), Vector3(2.4, 0.48, 1.1), "warm_timber", stats, false)
		_add_collidable_cylinder(root, "LobbyPillar", Vector3(5.0, h * 0.5, side * 8.5), 0.55, h, "marble_white", stats)

	for x_l: float in [-7.0, 0.0, 7.0]:
		_add_visual_box(root, "CofferLight", Vector3(x_l, h - 0.14, 0.0), Vector3(0.42, 0.12, 12.0), "emissive_warm")

	_add_lobby_lights(root, [
		Vector3(-7.0, h - 1.2, 0.0),
		Vector3(1.0, h - 1.2, 0.0),
		Vector3(8.5, h - 1.2, 0.0),
	], Color(0.96, 0.98, 1.0), 3.3, 24.0, stats)


## 7. ZB Life Banking Hall (entrance: north -Z)
func _furnish_zb_life_banking_hall(root: Node3D, fp: Vector2, h: float, stats: Dictionary) -> void:
	# Banking teller counter row along south rear wall
	_add_collidable_box(root, "ZBTellerCounter", Vector3(0.0, 0.58, 8.2), Vector3(14.5, 1.16, 1.6), "marble_white", stats, false)
	_add_visual_box(root, "ZBTellerAccent", Vector3(0.0, 1.20, 8.2), Vector3(14.7, 0.10, 1.75), "emissive_emerald")
	_add_visual_box(root, "ZBTellerGlass", Vector3(0.0, 1.95, 7.8), Vector3(14.0, 1.35, 0.10), "shop_glass")
	_add_visual_box(root, "ZBLogoWall", Vector3(0.0, 4.2, fp.y * 0.5 - 0.85), Vector3(7.5, 2.2, 0.20), "emissive_emerald")

	# Customer consultation booths along east & west walls
	for side: float in [-1.0, 1.0]:
		for z_b: float in [-4.5, 2.0]:
			_add_collidable_box(root, "ConsultDesk", Vector3(side * 10.6, 0.42, z_b), Vector3(2.2, 0.84, 1.4), "warm_timber", stats, false)
			_add_visual_box(root, "BoothPartition", Vector3(side * 11.2, 1.2, z_b + 2.4), Vector3(3.4, 2.4, 0.14), "shop_glass")

	# Queue guide stanchion posts (wide central gap left open)
	for qx: float in [-4.5, 4.5]:
		_add_collidable_cylinder(root, "QueuePost", Vector3(qx, 0.5, 3.2), 0.14, 1.0, "brass_gold", stats)

	for z_p: float in [-6.0, 0.0, 6.0]:
		_add_visual_box(root, "CeilingPanel", Vector3(0.0, h - 0.14, z_p), Vector3(11.0, 0.12, 1.4), "emissive_warm")

	_add_lobby_lights(root, [
		Vector3(0.0, h - 1.1, -6.0),
		Vector3(0.0, h - 1.1, 0.5),
		Vector3(0.0, h - 1.1, 7.0),
	], Color(0.95, 1.0, 0.96), 3.3, 24.0, stats)


## 8. Parliament of Zimbabwe Foyer (entrance: south +Z)
func _furnish_parliament_foyer(root: Node3D, fp: Vector2, h: float, stats: Dictionary) -> void:
	# Ceremonial crimson carpet runner from south entrance to north chamber doors
	_add_visual_box(root, "CeremonialCarpet", Vector3(0.0, 0.04, 0.0), Vector3(4.2, 0.04, fp.y - 2.4), "crimson_carpet")

	# Classical colonial-era fluted columns & oak wainscoting
	for side: float in [-1.0, 1.0]:
		for z_c: float in [-7.0, 0.0, 7.0]:
			_add_collidable_cylinder(root, "FoyerColumn", Vector3(side * 6.8, h * 0.5, z_c), 0.52, h, "marble_cream", stats)
		_add_visual_box(root, "OakWainscot", Vector3(side * (fp.x * 0.5 - 0.80), 1.4, 0.0), Vector3(0.22, 2.8, fp.y - 2.0), "mahogany_wood")

	# Ceremonial double oak doors to parliamentary chamber on north wall
	_add_visual_box(root, "ChamberDoors", Vector3(0.0, 2.3, -fp.y * 0.5 + 0.80), Vector3(4.6, 4.6, 0.24), "mahogany_wood")
	_add_visual_box(root, "ChamberCrest", Vector3(0.0, 5.4, -fp.y * 0.5 + 0.85), Vector3(2.8, 1.6, 0.18), "brass_gold")

	# Security & visitor registration desk (offset to east flank)
	_add_collidable_box(root, "VisitorDesk", Vector3(8.4, 0.58, 3.5), Vector3(2.4, 1.16, 4.6), "mahogany_wood", stats, false)

	# Warm brass pendant chandeliers
	for z_ch: float in [-5.0, 4.0]:
		_add_visual_box(root, "FoyerChandelier", Vector3(0.0, h - 1.8, z_ch), Vector3(2.6, 0.35, 2.6), "brass_gold")
		_add_visual_box(root, "FoyerChandelierGlow", Vector3(0.0, h - 2.05, z_ch), Vector3(2.0, 0.18, 2.0), "emissive_warm")

	_add_lobby_lights(root, [
		Vector3(0.0, h - 2.2, -5.0),
		Vector3(0.0, h - 2.2, 4.0),
		Vector3(-8.5, 4.8, 0.0),
		Vector3(8.5, 4.8, 0.0),
	], Color(1.0, 0.90, 0.72), 3.5, 24.0, stats)


## 9. Anglican Cathedral Nave (St Mary & All Saints — entrance: south +Z)
func _furnish_anglican_cathedral_nave(root: Node3D, fp: Vector2, h: float, stats: Dictionary) -> void:
	# Central stone processional aisle
	_add_visual_box(root, "NaveAisle", Vector3(0.0, 0.04, 0.0), Vector3(3.8, 0.04, fp.y - 3.0), "sandstone_tile")

	# Tall stone arcade piers & glowing stained-glass clerestory windows
	for side: float in [-1.0, 1.0]:
		for z_p: float in [-12.0, -6.0, 0.0, 6.0, 12.0]:
			_add_collidable_cylinder(root, "NavePier", Vector3(side * 7.8, h * 0.5, z_p), 0.58, h, "sandstone_tile", stats)
		for z_w: float in [-9.0, -3.0, 3.0, 9.0]:
			_add_visual_box(root, "StainedGlassWindow", Vector3(side * (fp.x * 0.5 - 0.75), 6.2, z_w), Vector3(0.18, 4.8, 2.2), "stained_glass")

		# Rows of oak timber pews (wide 4.4m central aisle kept completely clear!)
		for z_pew: float in [-6.0, -3.4, -0.8, 1.8, 4.4, 7.0, 9.6]:
			_add_collidable_box(root, "OakPew", Vector3(side * 5.2, 0.48, z_pew), Vector3(4.6, 0.96, 0.72), "mahogany_wood", stats, false)

	# Raised chancel dais & stone altar at north end (-Z)
	_add_collidable_box(root, "ChancelDais", Vector3(0.0, 0.25, -13.2), Vector3(12.0, 0.50, 7.4), "sandstone_tile", stats, false)
	_add_collidable_box(root, "HighAltar", Vector3(0.0, 1.05, -14.8), Vector3(4.2, 1.10, 1.5), "marble_cream", stats, false)
	_add_visual_box(root, "AltarCross", Vector3(0.0, 3.6, -15.4), Vector3(0.26, 2.4, 0.16), "brass_gold")
	_add_visual_box(root, "AltarCrossBar", Vector3(0.0, 4.1, -15.4), Vector3(1.5, 0.24, 0.16), "brass_gold")

	# Vaulted nave ribs
	for z_v: float in [-12.0, -6.0, 0.0, 6.0, 12.0]:
		_add_visual_box(root, "VaultRib", Vector3(0.0, h - 0.5, z_v), Vector3(fp.x - 1.8, 0.55, 0.45), "sandstone_tile")

	_add_lobby_lights(root, [
		Vector3(0.0, h - 2.6, -13.5),
		Vector3(0.0, h - 2.6, -4.0),
		Vector3(0.0, h - 2.6, 5.0),
		Vector3(0.0, h - 2.6, 13.0),
	], Color(1.0, 0.88, 0.68), 3.6, 28.0, stats)


## 10. First Street Mall Shops (entrance: east +X off First Street Pedestrian Mall)
func _furnish_first_street_shops(root: Node3D, _fp: Vector2, h: float, stats: Dictionary) -> void:
	# Retail gallery display counters along west rear wall
	for z_c: float in [-8.5, 0.0, 8.5]:
		_add_collidable_box(root, "ShopCounter", Vector3(-6.8, 0.52, z_c), Vector3(1.4, 1.04, 6.2), "warm_timber", stats, false)
		_add_visual_box(root, "VitrineGlass", Vector3(-6.8, 1.32, z_c), Vector3(1.2, 0.55, 5.8), "shop_glass")
		_add_collidable_box(root, "BackShelf", Vector3(-9.6, 1.45, z_c), Vector3(0.9, 2.9, 6.4), "retail_facade", stats, false)

	# Island merchandise display tables (offset north & south of the east entrance corridor!)
	for z_d: float in [-8.5, 8.5]:
		_add_collidable_box(root, "MerchIsland", Vector3(1.5, 0.46, z_d), Vector3(3.4, 0.92, 2.4), "warm_timber", stats, false)
		_add_visual_box(root, "MerchDisplayTop", Vector3(1.5, 1.08, z_d), Vector3(2.8, 0.32, 1.8), "terracotta_brick")

	# Overhead ceiling light tracks
	for z_l: float in [-9.0, 0.0, 9.0]:
		_add_visual_box(root, "TrackLightBar", Vector3(-1.0, h - 0.18, z_l), Vector3(14.0, 0.12, 0.28), "emissive_warm")

	_add_lobby_lights(root, [
		Vector3(-2.0, h - 1.0, -8.5),
		Vector3(-2.0, h - 1.0, 0.0),
		Vector3(-2.0, h - 1.0, 8.5),
	], Color(1.0, 0.95, 0.86), 3.2, 20.0, stats)


# =============================================================================
# ENTRANCE PORTAL FRAME & SEAMLESS INTERIOR PRESENCE DETECTION
# =============================================================================

func _build_entrance_portal_frame(
	root: Node3D,
	display_name: String,
	street: String,
	fp: Vector2,
	door_face: String,
	door_w: float,
	door_h: float,
	accent: Color,
	exterior_shell_collision_only: bool = true
) -> void:
	var portal := Node3D.new()
	portal.name = "EntrancePortal"
	var hw: float = fp.x * 0.5
	var hd: float = fp.y * 0.5
	match door_face:
		"north":
			portal.position = Vector3(0.0, 0.0, -hd - 0.15)
			portal.rotation_degrees.y = 180.0
		"south":
			portal.position = Vector3(0.0, 0.0, hd + 0.15)
			portal.rotation_degrees.y = 0.0
		"west":
			portal.position = Vector3(-hw - 0.15, 0.0, 0.0)
			portal.rotation_degrees.y = -90.0
		"east":
			portal.position = Vector3(hw + 0.15, 0.0, 0.0)
			portal.rotation_degrees.y = 90.0
	root.add_child(portal)

	if not exterior_shell_collision_only:
		# Decorative non-blocking architectural canopy & illuminated lintel fascia
		var canopy_mat := StandardMaterial3D.new()
		canopy_mat.albedo_color = accent.lerp(Color(0.18, 0.20, 0.24), 0.55)
		canopy_mat.roughness = 0.68
		canopy_mat.metallic = 0.16

		var fascia := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(door_w + 1.4, 0.65, 1.35)
		fascia.mesh = fm
		fascia.position = Vector3(0.0, door_h + 0.35, 0.55)
		fascia.material_override = canopy_mat
		portal.add_child(fascia)

	# 3D signage above open doorway
	var lbl := Label3D.new()
	lbl.name = "EntranceSign"
	lbl.text = display_name + "\n" + street
	lbl.position = Vector3(0.0, door_h + 1.15, 0.72)
	lbl.font_size = 44
	lbl.pixel_size = 0.008
	lbl.modulate = Color(1.0, 0.98, 0.92)
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.06, 0.08, 0.11, 0.94)
	portal.add_child(lbl)


func _build_interior_presence_zone(
	root: Node3D,
	bid: String,
	display_name: String,
	fp: Vector2,
	lobby_h: float
) -> void:
	var area := Area3D.new()
	area.name = "InteriorPresenceZone"
	area.monitoring = true
	area.monitorable = false
	area.collision_layer = 0
	area.collision_mask = 0xFFFFFFFF

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(fp.x - 1.6, 4.0), maxf(lobby_h - 0.6, 3.0), maxf(fp.y - 1.6, 4.0))
	col.shape = shape
	col.position = Vector3(0.0, shape.size.y * 0.5 + 0.1, 0.0)
	area.add_child(col)
	root.add_child(area)

	area.body_entered.connect(_on_zone_body_entered.bind(bid, display_name))
	area.body_exited.connect(_on_zone_body_exited.bind(bid, display_name))


func _on_zone_body_entered(body: Node3D, bid: String, display_name: String) -> void:
	if not _is_player_body(body):
		return
	_active_building_id = bid
	building_entered.emit(bid, display_name)
	_notify_hud(true, display_name)


func _on_zone_body_exited(body: Node3D, bid: String, display_name: String) -> void:
	if not _is_player_body(body):
		return
	if _active_building_id == bid:
		_active_building_id = ""
	building_exited.emit(bid, display_name)
	_notify_hud(false, display_name)


func _is_player_body(body: Node3D) -> bool:
	if body == null:
		return false
	if body.is_in_group("player"):
		return true
	return body is CharacterBody3D


func _notify_hud(entering: bool, display_name: String) -> void:
	if not is_inside_tree():
		return
	var root_node: Node = get_tree().current_scene
	if root_node == null:
		root_node = get_tree().root
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.has_method("show_toast"):
			if entering:
				n.call("show_toast", "Entered " + display_name, 2.5)
			else:
				n.call("show_toast", "Exited " + display_name, 2.0)
			return
		for c: Node in n.get_children():
			stack.append(c)


# =============================================================================
# GEOMETRY & COLLIDER PRIMITIVE HELPERS
# =============================================================================

func _add_collision_only_box(
	parent_node: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	stats: Dictionary,
	is_shell_wall: bool
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name + "_Body"
	body.position = pos
	body.collision_layer = collision_layer_bits
	body.collision_mask = collision_mask_bits
	var col := CollisionShape3D.new()
	col.name = node_name + "_Col"
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent_node.add_child(body)

	if is_shell_wall:
		stats["wall_colliders"] = int(stats["wall_colliders"]) + 1
	else:
		stats["furniture_colliders"] = int(stats["furniture_colliders"]) + 1
	return body


func _add_collidable_box(
	parent_node: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat_key: String,
	stats: Dictionary,
	is_shell_wall: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _mat_cache.get(mat_key, _mat_cache.get("marble_cream"))
	parent_node.add_child(mi)

	var body := StaticBody3D.new()
	body.name = node_name + "_Body"
	body.collision_layer = collision_layer_bits
	body.collision_mask = collision_mask_bits
	var col := CollisionShape3D.new()
	col.name = node_name + "_Col"
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	mi.add_child(body)

	if is_shell_wall:
		stats["wall_colliders"] = int(stats["wall_colliders"]) + 1
	else:
		stats["furniture_colliders"] = int(stats["furniture_colliders"]) + 1
	return mi


func _add_visual_box(
	parent_node: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat_key: String
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _mat_cache.get(mat_key, _mat_cache.get("marble_cream"))
	parent_node.add_child(mi)
	return mi


func _add_collidable_cylinder(
	parent_node: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat_key: String,
	stats: Dictionary
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 18
	mi.mesh = cm
	mi.position = pos
	mi.material_override = _mat_cache.get(mat_key, _mat_cache.get("marble_white"))
	parent_node.add_child(mi)

	var body := StaticBody3D.new()
	body.name = node_name + "_Body"
	body.collision_layer = collision_layer_bits
	body.collision_mask = collision_mask_bits
	var col := CollisionShape3D.new()
	col.name = node_name + "_Col"
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	col.shape = shape
	body.add_child(col)
	mi.add_child(body)

	stats["furniture_colliders"] = int(stats["furniture_colliders"]) + 1
	return mi


func _add_lobby_lights(
	parent_node: Node3D,
	positions: Array[Vector3],
	color: Color,
	energy: float,
	range_m: float,
	stats: Dictionary
) -> void:
	if not enable_interior_lights:
		return
	for p: Vector3 in positions:
		var light := OmniLight3D.new()
		light.position = p
		light.light_color = color
		light.light_energy = energy
		light.omni_range = range_m
		light.omni_attenuation = 1.15
		light.shadow_enabled = false
		parent_node.add_child(light)
		stats["lights"] = int(stats["lights"]) + 1


# =============================================================================
# PBR ARCHITECTURAL MATERIALS
# =============================================================================

func _get_shell_materials(bid: String) -> Dictionary:
	match bid:
		"joina_city_mall":
			return {"floor": "marble_white", "wall": "office_facade", "ceiling": "plaster_cool", "tower": "office_facade", "skylight": false}
		"rbz_banking_hall":
			return {"floor": "granite_dark", "wall": "granite_wall", "ceiling": "concrete_rib", "tower": "granite_wall", "skylight": false}
		"eastgate_centre_atrium":
			return {"floor": "terrazzo_warm", "wall": "terracotta_brick", "ceiling": "concrete_rib", "tower": "terracotta_brick", "skylight": true}
		"meikles_hotel_lobby":
			return {"floor": "marble_cream", "wall": "plaster_warm", "ceiling": "plaster_warm", "tower": "sandstone_tile", "skylight": false}
		"karigamombe_arcade":
			return {"floor": "terrazzo_warm", "wall": "retail_facade", "ceiling": "plaster_cool", "tower": "office_facade", "skylight": false}
		"old_mutual_lobby":
			return {"floor": "granite_dark", "wall": "office_facade", "ceiling": "plaster_cool", "tower": "office_facade", "skylight": false}
		"zb_life_banking_hall":
			return {"floor": "marble_white", "wall": "office_facade", "ceiling": "plaster_cool", "tower": "office_facade", "skylight": false}
		"parliament_foyer":
			return {"floor": "marble_cream", "wall": "sandstone_tile", "ceiling": "plaster_warm", "tower": "sandstone_tile", "skylight": false}
		"anglican_cathedral_nave":
			return {"floor": "sandstone_tile", "wall": "sandstone_tile", "ceiling": "concrete_rib", "tower": "sandstone_tile", "skylight": false}
		_:
			return {"floor": "terrazzo_warm", "wall": "plaster_warm", "ceiling": "plaster_cool", "tower": "office_facade", "skylight": false}


func _build_shared_materials() -> void:
	if not _mat_cache.is_empty():
		return

	# Real Harare facade PBR textures when present in project
	_mat_cache["office_facade"] = _make_textured_pbr("res://assets/textures/harare_facades/cbd_office", Color(0.86, 0.88, 0.92), 0.72, 0.12, 0.14)
	_mat_cache["retail_facade"] = _make_textured_pbr("res://assets/textures/harare_facades/cbd_retail", Color(0.92, 0.88, 0.82), 0.74, 0.10, 0.18)

	# Polished lobby stones & architectural finishes
	_mat_cache["marble_white"] = _make_procedural_pbr("marble_w", Color(0.88, 0.89, 0.91), 0.36, 0.08, 0.09)
	_mat_cache["marble_cream"] = _make_procedural_pbr("marble_c", Color(0.90, 0.86, 0.77), 0.38, 0.08, 0.09)
	_mat_cache["granite_dark"] = _make_procedural_pbr("granite_d", Color(0.24, 0.25, 0.27), 0.34, 0.14, 0.12)
	_mat_cache["granite_wall"] = _make_procedural_pbr("granite_w", Color(0.38, 0.37, 0.36), 0.68, 0.12, 0.09)
	_mat_cache["terrazzo_warm"] = _make_procedural_pbr("terrazzo_w", Color(0.82, 0.77, 0.68), 0.58, 0.06, 0.14)
	_mat_cache["terracotta_brick"] = _make_procedural_pbr("brick_tc", Color(0.68, 0.36, 0.23), 0.84, 0.04, 0.09)
	_mat_cache["sandstone_tile"] = _make_procedural_pbr("sandstone", Color(0.80, 0.72, 0.58), 0.78, 0.04, 0.09)
	_mat_cache["concrete_rib"] = _make_procedural_pbr("conc_rib", Color(0.66, 0.64, 0.60), 0.84, 0.04, 0.07)
	_mat_cache["plaster_warm"] = _make_procedural_pbr("plaster_w", Color(0.91, 0.87, 0.80), 0.82, 0.03, 0.05)
	_mat_cache["plaster_cool"] = _make_procedural_pbr("plaster_c", Color(0.86, 0.88, 0.90), 0.80, 0.03, 0.05)
	_mat_cache["warm_timber"] = _make_procedural_pbr("timber", Color(0.52, 0.34, 0.20), 0.72, 0.05, 0.11)
	_mat_cache["mahogany_wood"] = _make_procedural_pbr("mahogany", Color(0.34, 0.16, 0.10), 0.52, 0.08, 0.11)
	_mat_cache["steel_dark"] = _make_procedural_pbr("steel_d", Color(0.22, 0.24, 0.27), 0.56, 0.22, 0.12)
	_mat_cache["steel_light"] = _make_procedural_pbr("steel_l", Color(0.76, 0.78, 0.82), 0.44, 0.32, 0.10)
	_mat_cache["brass_gold"] = _make_procedural_pbr("brass_g", Color(0.82, 0.66, 0.26), 0.34, 0.45, 0.08)
	_mat_cache["crimson_carpet"] = _make_procedural_pbr("carpet_cr", Color(0.54, 0.12, 0.14), 0.92, 0.0, 0.18)
	_mat_cache["lounge_velvet"] = _make_procedural_pbr("velvet_lg", Color(0.22, 0.30, 0.38), 0.88, 0.02, 0.16)
	_mat_cache["foliage_green"] = _make_procedural_pbr("foliage", Color(0.20, 0.44, 0.22), 0.88, 0.02, 0.18)

	# Translucent glass & skylight
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.74, 0.88, 0.95, 0.34)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.14
	glass.metallic = 0.08
	_mat_cache["shop_glass"] = glass

	var skylight := StandardMaterial3D.new()
	skylight.albedo_color = Color(0.86, 0.94, 1.0, 0.30)
	skylight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skylight.emission_enabled = true
	skylight.emission = Color(0.92, 0.96, 1.0)
	skylight.emission_energy_multiplier = 1.25
	skylight.roughness = 0.16
	_mat_cache["skylight_glass"] = skylight

	var stained := StandardMaterial3D.new()
	stained.albedo_color = Color(0.42, 0.56, 0.86, 0.85)
	stained.emission_enabled = true
	stained.emission = Color(0.62, 0.70, 0.96)
	stained.emission_energy_multiplier = 1.4
	stained.roughness = 0.28
	_mat_cache["stained_glass"] = stained

	# Emissive lighting & signage accents
	_mat_cache["emissive_warm"] = _make_emissive(Color(1.0, 0.95, 0.82), 2.2)
	_mat_cache["emissive_cyan"] = _make_emissive(Color(0.24, 0.78, 0.96), 1.8)
	_mat_cache["emissive_emerald"] = _make_emissive(Color(0.18, 0.72, 0.42), 1.5)


func _make_emissive(col: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.45
	return mat


func _make_textured_pbr(
	prefix_path: String,
	tint: Color,
	rough_val: float,
	metal_val: float,
	uv_scale: float
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough_val
	mat.metallic = metal_val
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
	mat.normal_scale = 0.45
	mat.normal_texture = _get_noise_texture(key + "_n", noise_freq, true)
	mat.roughness = rough_val
	mat.metallic = metal_val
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
	tex.bump_strength = 4.0 if as_normal else 1.0
	tex.noise = noise
	if not as_normal:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(0.84, 0.84, 0.84), Color(1.0, 1.0, 1.0)])
		tex.color_ramp = grad
	_noise_cache[key] = tex
	return tex


# =============================================================================
# UTILITY HELPERS
# =============================================================================

func _ensure_root() -> void:
	if _buildings_root == null or not is_instance_valid(_buildings_root):
		_buildings_root = get_node_or_null("EnterableCBDBuildings") as Node3D
		if _buildings_root == null:
			_buildings_root = Node3D.new()
			_buildings_root.name = "EnterableCBDBuildings"
			add_child(_buildings_root)


func _clear_children(parent_node: Node) -> void:
	for c: Node in parent_node.get_children():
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


func _get_local_pos_relative_to(node: Node3D, ancestor: Node3D) -> Vector3:
	var pos: Vector3 = Vector3.ZERO
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			pos += (cur as Node3D).position
		cur = cur.get_parent()
	return pos

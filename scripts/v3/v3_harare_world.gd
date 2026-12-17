extends Node3D
class_name V3HarareWorld
## =============================================================================
## No Way Home (V3) — V3HarareWorld (Master Playable World Assembly)
## -----------------------------------------------------------------------------
## Unified master scene orchestrating the playable Harare V3 open world:
##   - V3TerrainGrounder (measured terrain chunks + textured fallback ground)
##   - Harare Highveld lighting & sky (v3_harare_lighting + fallback sky)
##   - Terrain-conforming Harare arterial roads (10 m segments, left/right
##     vertex height sampling at +0.06 m, cached matte asphalt PBR textures)
##   - CBD / Eastgate / Mbare district pack (auto-draped + PBR textured)
##   - North / West / Suburbs district pack (auto-draped + PBR textured)
##   - Harare Traffic & NPCs (v3_harare_life: kombis, vehicles, pedestrians)
##   - Player (v3_player with fallback), HUD (v3_hud), Q Teleport Map (v3_teleport_map)
##
## All external scenes and private assets are loaded gracefully via
## ResourceLoader.exists() / FileAccess.file_exists() with zero hard
## dependencies. Every teleport request and landmark mount is routed through
## V3TerrainGrounder.get_ground_height() / ground_node_to_terrain().
## =============================================================================

signal world_booted(report: Dictionary)
signal player_teleported(world_pos: Vector3, destination_name: String)
signal district_changed(district_id: String, display_name: String)
signal pack_mounted(pack_slot: String, node: Node3D)

const ROAD_SURFACE_OFFSET_Y: float = 0.06
const ROAD_MARKING_OFFSET_Y: float = 0.075
const ROAD_SEGMENT_LEN_M: float = 10.0

## Canonical Harare V3 landmarks (HarareGeo projection: +X east, -Z north, 1u = 1m).
const HARARE_LANDMARKS: Array[Dictionary] = [
	{
		"id": "africa_unity_square",
		"name": "Africa Unity Square (CBD)",
		"district": "central_harare",
		"pos": Vector2(32.0, 33.0),
		"yaw": 0.0,
	},
	{
		"id": "cbd_origin",
		"name": "Harare CBD Origin",
		"district": "central_harare",
		"pos": Vector2(0.0, 0.0),
		"yaw": 0.0,
	},
	{
		"id": "eastgate_centre",
		"name": "Eastgate Centre / 4th St",
		"district": "central_harare",
		"pos": Vector2(465.0, 145.0),
		"yaw": -1.57,
	},
	{
		"id": "mbare_musika",
		"name": "Mbare Musika",
		"district": "mbare",
		"pos": Vector2(-1450.0, 3270.0),
		"yaw": 0.0,
	},
	{
		"id": "highlands_park",
		"name": "Highlands Park",
		"district": "highlands_park",
		"pos": Vector2(4005.0, -3338.0),
		"yaw": 0.0,
	},
	{
		"id": "ridgeway",
		"name": "Ridgeway",
		"district": "ridgeway",
		"pos": Vector2(5720.0, -3316.0),
		"yaw": 0.0,
	},
	{
		"id": "borrowdale",
		"name": "Borrowdale / Sam Levy's Village",
		"district": "borrowdale",
		"pos": Vector2(4058.0, -7706.0),
		"yaw": 0.0,
	},
	{
		"id": "avondale",
		"name": "Avondale / Mount Pleasant",
		"district": "avondale_mount_pleasant",
		"pos": Vector2(-974.0, -4002.0),
		"yaw": 0.0,
	},
	{
		"id": "westgate",
		"name": "Westgate Mall",
		"district": "westgate",
		"pos": Vector2(-8285.0, -6988.0),
		"yaw": 0.0,
	},
	{
		"id": "belvedere_stadium",
		"name": "National Sports Stadium (Belvedere)",
		"district": "belvedere_warren_park",
		"pos": Vector2(-4415.0, 88.0),
		"yaw": 0.0,
	},
	{
		"id": "airport_road",
		"name": "RGM Airport Road (Waterfalls)",
		"district": "waterfalls_airport_road",
		"pos": Vector2(1091.0, 8769.0),
		"yaw": 0.0,
	},
]

const ARTERIAL_ROADS: Array[Dictionary] = [
	{
		"name": "SamoraMachel_East",
		"width": 14.0,
		"points": [Vector2(0.0, 0.0), Vector2(465.0, 145.0), Vector2(4005.0, -3338.0), Vector2(5720.0, -3316.0)],
	},
	{
		"name": "SimonMazorodze_Mbare",
		"width": 14.0,
		"points": [Vector2(0.0, 0.0), Vector2(-1450.0, 3270.0)],
	},
	{
		"name": "BorrowdaleRd_North",
		"width": 12.0,
		"points": [Vector2(32.0, 33.0), Vector2(84.0, -882.0), Vector2(4058.0, -7706.0)],
	},
	{
		"name": "Nemakonde_Westgate",
		"width": 13.0,
		"points": [Vector2(0.0, 0.0), Vector2(-974.0, -4002.0), Vector2(-8285.0, -6988.0)],
	},
	{
		"name": "BulawayoRd_Belvedere",
		"width": 13.0,
		"points": [Vector2(0.0, 0.0), Vector2(-4415.0, 88.0)],
	},
	{
		"name": "AirportRd_South",
		"width": 12.0,
		"points": [Vector2(465.0, 145.0), Vector2(1091.0, 8769.0)],
	},
]

const LIGHTING_CANDIDATES: PackedStringArray = [
	"res://scenes/v3/v3_harare_lighting.tscn",
	"res://scenes/world/v3_harare_lighting.tscn",
	"res://v3/v3_harare_lighting.tscn",
	"res://scenes/world/environment/harare_world_environment.tscn",
]

const CBD_PACK_CANDIDATES: PackedStringArray = [
	"res://scenes/v3/v3_cbd_eastgate_mbare.tscn",
	"res://scripts/v3/v3_cbd_eastgate_mbare_pack.gd",
	"res://v3/v3_cbd_eastgate_mbare_pack.gd",
	"res://scenes/zones/central_harare/central_harare.tscn",
	"res://scenes/zones/mbare/mbare.tscn",
]

const SUBURBS_PACK_CANDIDATES: PackedStringArray = [
	"res://scenes/v3/v3_north_west_suburbs.tscn",
	"res://scripts/v3/v3_suburbs_pack.gd",
	"res://v3/v3_suburbs_pack.gd",
	"res://scenes/zones/borrowdale/borrowdale.tscn",
	"res://scenes/zones/highlands_park/highlands_park.tscn",
	"res://scenes/zones/ridgeway/ridgeway.tscn",
	"res://scenes/zones/avondale_mount_pleasant/avondale_mount_pleasant.tscn",
	"res://scenes/zones/westgate/westgate.tscn",
]

const TRAFFIC_PACK_CANDIDATES: PackedStringArray = [
	"res://scenes/v3/v3_harare_life.tscn",
	"res://scripts/v3/v3_harare_life.gd",
	"res://v3/v3_harare_life.tscn",
	"res://scenes/v3/v3_harare_traffic.tscn",
	"res://scripts/v3/v3_traffic_manager.gd",
]

const PLAYER_SCENE_CANDIDATES: PackedStringArray = [
	"res://scenes/v3/v3_player.tscn",
	"res://scenes/player/v3_player.tscn",
	"res://v3/v3_player.tscn",
	"res://scenes/player/player.tscn",
]

const HUD_SCENE_CANDIDATES: PackedStringArray = [
	"res://scenes/v3/v3_hud.tscn",
	"res://scenes/ui/v3_hud.tscn",
	"res://v3/v3_hud.tscn",
	"res://scenes/ui/game_hud.tscn",
]

const TELEPORT_MAP_CANDIDATES: PackedStringArray = [
	"res://scenes/v3/v3_teleport_map.tscn",
	"res://scenes/ui/v3_teleport_map.tscn",
	"res://v3/v3_teleport_map.tscn",
]

@export var auto_boot_on_ready: bool = true
@export var default_spawn_id: String = "africa_unity_square"
@export var player_spawn_clearance_y: float = 0.35
@export var build_arterial_roads: bool = true
@export var enable_legacy_zone_fallback: bool = true
@export var player_scene_override: String = ""
@export var hud_scene_override: String = ""
@export var teleport_map_scene_override: String = ""

var terrain_grounder: V3TerrainGrounder = null
var environment_root: Node3D = null
var roads_root: Node3D = null
var cbd_eastgate_mbare_root: Node3D = null
var north_west_suburbs_root: Node3D = null
var traffic_npc_root: Node3D = null
var player_root: Node3D = null
var ui_root: Node = null

var lighting_node: Node = null
var life_node: Node = null
var player: Node3D = null
var hud: Node = null
var teleport_map: Node = null
var current_district_id: String = "central_harare"
var current_district_name: String = "Africa Unity Square (CBD)"

var _fallback_hud_label: Label = null
var _fallback_map_panel: PanelContainer = null
var _fallback_map_open: bool = false
var _using_fallback_player: bool = false
var _using_fallback_map: bool = false
var _district_check_accum: float = 0.0
var _draped_zone_roads: int = 0
var _pbr_textured_meshes: int = 0
var _boot_report: Dictionary = {}


func _ready() -> void:
	_ensure_scene_containers()
	if auto_boot_on_ready:
		call_deferred("boot_world")


func _physics_process(delta: float) -> void:
	if _using_fallback_player and is_instance_valid(player) and player is CharacterBody3D:
		_step_fallback_player(player as CharacterBody3D, delta)

	_district_check_accum += delta
	if _district_check_accum >= 0.5 and is_instance_valid(player):
		_district_check_accum = 0.0
		_update_current_district_from_player()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _using_fallback_map:
		return
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.physical_keycode == KEY_Q or key_event.keycode == KEY_Q:
		toggle_teleport_map()
		get_viewport().set_input_as_handled()


## Orchestrates the full V3 Harare world boot sequence in dependency order.
func boot_world() -> Dictionary:
	_ensure_scene_containers()
	_draped_zone_roads = 0
	_pbr_textured_meshes = 0

	# 1. Terrain & ground collision
	var terrain_summary: Dictionary = terrain_grounder.build_terrain()
	await get_tree().physics_frame
	await get_tree().physics_frame

	# 2. Lighting & Harare sky
	var env_source: String = _setup_environment()

	# 3. Arterial roads draped onto measured terrain (10 m segments, left/right vertex sampling)
	var road_segments: int = 0
	if build_arterial_roads:
		road_segments = _build_grounded_arterial_roads()

	# 4. District packs (CBD/Eastgate/Mbare + North/West/Suburbs)
	var cbd_loaded: PackedStringArray = _mount_pack_group(
		"cbd_eastgate_mbare",
		cbd_eastgate_mbare_root,
		CBD_PACK_CANDIDATES,
		3
	)
	var suburbs_loaded: PackedStringArray = _mount_pack_group(
		"north_west_suburbs",
		north_west_suburbs_root,
		SUBURBS_PACK_CANDIDATES,
		3
	)
	_mount_optional_private_landmarks()

	# Let newly mounted collision shapes settle before spawning player/traffic
	await get_tree().physics_frame

	# 5. Player
	var player_source: String = _spawn_player()

	# 6. Traffic & NPCs (v3_harare_life)
	var traffic_loaded: PackedStringArray = _mount_traffic_and_npcs()

	# 7. HUD & Q Teleport Map
	var hud_source: String = _setup_hud()
	var map_source: String = _setup_teleport_map()

	# 8. Cross-wire lighting -> traffic/HUD
	_wire_lighting_signals()

	# 9. Initial grounded spawn
	teleport_to_landmark(default_spawn_id)

	_boot_report = {
		"terrain": terrain_summary,
		"environment": env_source,
		"road_segments": road_segments,
		"draped_zone_roads": _draped_zone_roads,
		"pbr_textured_meshes": _pbr_textured_meshes,
		"cbd_pack": cbd_loaded,
		"suburbs_pack": suburbs_loaded,
		"traffic_npcs": traffic_loaded,
		"player": player_source,
		"hud": hud_source,
		"teleport_map": map_source,
		"spawn": default_spawn_id,
	}
	world_booted.emit(_boot_report)
	return _boot_report


func get_boot_report() -> Dictionary:
	return _boot_report.duplicate(true)


func get_harare_landmarks() -> Array[Dictionary]:
	return HARARE_LANDMARKS.duplicate(true)


## Convenience proxy so external systems (smoke test, traffic, HUD) can query
## ground height directly from the world root.
func get_ground_height(x: float, z: float, terrain_only: bool = true) -> float:
	if terrain_grounder != null:
		return terrain_grounder.get_ground_height(x, z, terrain_only)
	return 0.0


## Public integration hook: mounts a district pack or landmark scene into a
## named slot, drapes any flat road meshes onto terrain, applies cached matte
## PBR textures + LOD culling, and optionally grounds it flush onto terrain.
func mount_pack_scene(
	slot_name: String,
	scene_path: String,
	ground_to_terrain: bool = false,
	sink_offset: float = 0.0
) -> Node3D:
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return null
	var res: Resource = load(scene_path)
	var inst: Node = _instantiate_scene_or_script(res)
	if not (inst is Node3D):
		if inst != null:
			inst.queue_free()
		return null
	var node: Node3D = inst as Node3D
	var target_parent: Node3D = _resolve_slot_root(slot_name)
	target_parent.add_child(node)
	if terrain_grounder != null:
		if ground_to_terrain:
			terrain_grounder.ground_node_to_terrain(node, sink_offset, true)
		_draped_zone_roads += terrain_grounder.drape_existing_road_meshes(node, ROAD_SURFACE_OFFSET_Y)
		_pbr_textured_meshes += terrain_grounder.apply_pbr_textures_recursive(node)
	pack_mounted.emit(slot_name, node)
	return node


## Teleports the player to global (x, z) grounded cleanly via
## V3TerrainGrounder.get_ground_height(x, z).
func teleport_player_to(
	x: float,
	z: float,
	yaw: float = NAN,
	destination_name: String = ""
) -> Vector3:
	var ground_y: float = get_ground_height(x, z, true)
	var target_pos := Vector3(x, ground_y + player_spawn_clearance_y, z)

	if is_instance_valid(player):
		if player.has_method("teleport_to"):
			var target_yaw: float = 0.0 if is_nan(yaw) else yaw
			player.call("teleport_to", target_pos, target_yaw)
		else:
			player.global_position = target_pos
			if player is CharacterBody3D:
				(player as CharacterBody3D).velocity = Vector3.ZERO
			if not is_nan(yaw):
				player.rotation.y = yaw

	var label: String = destination_name if not destination_name.is_empty() else _nearest_landmark_name(x, z)
	current_district_name = label
	_notify_hud_location(label, target_pos)
	player_teleported.emit(target_pos, label)
	return target_pos


## Teleports the player to a canonical Harare landmark by id or display name.
func teleport_to_landmark(landmark_id: String) -> bool:
	var query: String = landmark_id.strip_edges().to_lower()
	for entry: Dictionary in HARARE_LANDMARKS:
		var eid: String = str(entry.get("id", "")).to_lower()
		var ename: String = str(entry.get("name", "")).to_lower()
		if eid == query or ename == query or ename.contains(query):
			var xz: Vector2 = entry.get("pos", Vector2.ZERO) as Vector2
			var yaw: float = float(entry.get("yaw", 0.0))
			current_district_id = str(entry.get("district", "central_harare"))
			teleport_player_to(xz.x, xz.y, yaw, str(entry.get("name", eid)))
			district_changed.emit(current_district_id, current_district_name)
			return true
	return false


## Toggles the Q Teleport Map UI (supports both custom v3_teleport_map and fallback).
func toggle_teleport_map() -> void:
	if is_instance_valid(teleport_map) and not _using_fallback_map:
		if teleport_map.has_method("toggle_map"):
			teleport_map.call("toggle_map")
			return
		if teleport_map.has_method("toggle"):
			teleport_map.call("toggle")
			return
		if teleport_map is CanvasItem:
			var ci: CanvasItem = teleport_map as CanvasItem
			ci.visible = not ci.visible
			return
		if teleport_map is CanvasLayer:
			var cl: CanvasLayer = teleport_map as CanvasLayer
			cl.visible = not cl.visible
			return

	if is_instance_valid(_fallback_map_panel):
		_fallback_map_open = not _fallback_map_open
		_fallback_map_panel.visible = _fallback_map_open
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _fallback_map_open else Input.MOUSE_MODE_CAPTURED


func _ensure_scene_containers() -> void:
	terrain_grounder = get_node_or_null("TerrainGrounder") as V3TerrainGrounder
	if terrain_grounder == null:
		terrain_grounder = V3TerrainGrounder.new()
		terrain_grounder.name = "TerrainGrounder"
		terrain_grounder.auto_build_on_ready = false
		add_child(terrain_grounder)

	environment_root = _get_or_create_node3d("EnvironmentRoot")
	roads_root = _get_or_create_node3d("RoadsRoot")
	cbd_eastgate_mbare_root = _get_or_create_node3d("CBDEastgateMbareRoot")
	north_west_suburbs_root = _get_or_create_node3d("NorthWestSuburbsRoot")
	traffic_npc_root = _get_or_create_node3d("TrafficNPCRoot")
	player_root = _get_or_create_node3d("PlayerRoot")

	ui_root = get_node_or_null("UIRoot")
	if ui_root == null:
		ui_root = Node.new()
		ui_root.name = "UIRoot"
		add_child(ui_root)


func _get_or_create_node3d(node_name: String) -> Node3D:
	var existing: Node3D = get_node_or_null(NodePath(node_name)) as Node3D
	if existing != null:
		return existing
	var created := Node3D.new()
	created.name = node_name
	add_child(created)
	return created


func _resolve_slot_root(slot_name: String) -> Node3D:
	match slot_name:
		"cbd", "cbd_eastgate_mbare":
			return cbd_eastgate_mbare_root
		"suburbs", "north_west_suburbs":
			return north_west_suburbs_root
		"roads":
			return roads_root
		"traffic", "npcs", "traffic_npcs":
			return traffic_npc_root
		_:
			return self


func _setup_environment() -> String:
	if environment_root.get_child_count() > 0:
		lighting_node = environment_root.get_child(0)
		return "scene_embedded"

	for env_path: String in LIGHTING_CANDIDATES:
		if not ResourceLoader.exists(env_path):
			continue
		var packed: Resource = load(env_path)
		if packed is PackedScene:
			var inst: Node = (packed as PackedScene).instantiate()
			environment_root.add_child(inst)
			lighting_node = inst
			return env_path

	# Zero-dependency Harare highveld daylight sky + directional sun fallback.
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.44, 0.82, 1.0)
	sky_mat.sky_horizon_color = Color(0.70, 0.80, 0.90, 1.0)
	sky_mat.ground_bottom_color = Color(0.22, 0.19, 0.14, 1.0)
	sky_mat.ground_horizon_color = Color(0.48, 0.50, 0.54, 1.0)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.79, 0.86, 1.0)
	env.fog_density = 0.00035
	env.fog_sky_affect = 0.25

	var world_env := WorldEnvironment.new()
	world_env.name = "HarareWorldEnvironment"
	world_env.environment = env
	environment_root.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "HarareSunLight"
	sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86, 1.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	environment_root.add_child(sun)

	return "fallback_harare_highveld"


func _wire_lighting_signals() -> void:
	if not is_instance_valid(lighting_node):
		return
	if lighting_node.has_signal("time_of_day_changed"):
		lighting_node.connect("time_of_day_changed", Callable(self, "_on_time_of_day_changed"))


func _on_time_of_day_changed(preset_name: String, is_night: bool) -> void:
	if is_instance_valid(life_node) and life_node.has_method("set_dusk_active"):
		life_node.call("set_dusk_active", is_night)
	if is_instance_valid(hud) and hud.has_method("set_time_preset"):
		hud.call("set_time_preset", preset_name)


func _build_grounded_arterial_roads() -> int:
	for child: Node in roads_root.get_children():
		child.queue_free()

	var result: Dictionary = terrain_grounder.build_draped_road_network(
		ARTERIAL_ROADS,
		ROAD_SEGMENT_LEN_M,
		ROAD_SURFACE_OFFSET_Y,
		ROAD_MARKING_OFFSET_Y
	)
	var holder: Node3D = result.get("node") as Node3D
	if holder != null:
		roads_root.add_child(holder)
	return int(result.get("segments", 0))


func _mount_pack_group(
	slot_name: String,
	parent_node: Node3D,
	candidates: PackedStringArray,
	v3_prefix_count: int
) -> PackedStringArray:
	var loaded := PackedStringArray()
	var found_v3_pack: bool = false

	for i: int in range(candidates.size()):
		var path: String = candidates[i]
		var is_legacy: bool = i >= v3_prefix_count
		if is_legacy and (found_v3_pack or not enable_legacy_zone_fallback):
			continue
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = load(path)
		var inst: Node = _instantiate_scene_or_script(res)
		if inst == null:
			continue
		parent_node.add_child(inst)
		if inst is Node3D:
			var n3d: Node3D = inst as Node3D
			if n3d.has_method("set_terrain_grounder"):
				n3d.call("set_terrain_grounder", terrain_grounder)
			elif _has_property(n3d, "terrain_grounder"):
				n3d.set("terrain_grounder", terrain_grounder)
			# Ground non-ZoneRoot landmark packs directly so nothing floats.
			if not n3d.has_method("build_zone"):
				terrain_grounder.ground_children_to_terrain(n3d, 0.0, true)
			# Drape any flat roads onto measured terrain + ensure matte PBR textures & LODs.
			_draped_zone_roads += terrain_grounder.drape_existing_road_meshes(n3d, ROAD_SURFACE_OFFSET_Y)
			_pbr_textured_meshes += terrain_grounder.apply_pbr_textures_recursive(n3d)
			pack_mounted.emit(slot_name, n3d)
		loaded.append(path)
		if not is_legacy:
			found_v3_pack = true

	return loaded


func _mount_optional_private_landmarks() -> void:
	var optional_glbs: Array[Dictionary] = [
		{
			"name": "EastgateLandmark",
			"path": "res://private_content/Eastgate.glb",
			"pos": Vector2(465.0, 145.0),
			"slot": cbd_eastgate_mbare_root,
		},
		{
			"name": "MbareV7Landmark",
			"path": "res://private_content/Mbare_V7.glb",
			"pos": Vector2(-1450.0, 3270.0),
			"slot": cbd_eastgate_mbare_root,
		},
	]
	for item: Dictionary in optional_glbs:
		var path: String = str(item["path"])
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = load(path)
		if not (res is PackedScene):
			continue
		var inst: Node = (res as PackedScene).instantiate()
		if inst is Node3D:
			var n3d: Node3D = inst as Node3D
			n3d.name = str(item["name"])
			var xz: Vector2 = item["pos"] as Vector2
			n3d.position = Vector3(xz.x, 0.0, xz.y)
			(item["slot"] as Node3D).add_child(n3d)
			terrain_grounder.ground_node_to_terrain(n3d, 0.05, true)
			_pbr_textured_meshes += terrain_grounder.apply_pbr_textures_recursive(n3d)


func _mount_traffic_and_npcs() -> PackedStringArray:
	var loaded := PackedStringArray()
	for path: String in TRAFFIC_PACK_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = load(path)
		var inst: Node = _instantiate_scene_or_script(res)
		if inst == null:
			continue
		traffic_npc_root.add_child(inst)
		life_node = inst
		if inst.has_method("set_terrain_provider"):
			inst.call("set_terrain_provider", terrain_grounder)
		elif inst.has_method("set_terrain_grounder"):
			inst.call("set_terrain_grounder", terrain_grounder)
		elif _has_property(inst, "terrain_grounder"):
			inst.set("terrain_grounder", terrain_grounder)
		if is_instance_valid(player):
			if inst.has_method("set_player"):
				inst.call("set_player", player)
			elif _has_property(inst, "player"):
				inst.set("player", player)
		loaded.append(path)
		break
	return loaded


func _spawn_player() -> String:
	var candidates := PackedStringArray()
	if not player_scene_override.is_empty():
		candidates.append(player_scene_override)
	candidates.append_array(PLAYER_SCENE_CANDIDATES)

	for path: String in candidates:
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = load(path)
		if not (res is PackedScene):
			continue
		var inst: Node = (res as PackedScene).instantiate()
		if inst is Node3D:
			player = inst as Node3D
			player.name = "V3Player"
			player_root.add_child(player)
			_using_fallback_player = false
			if player.has_method("set_terrain_grounder"):
				player.call("set_terrain_grounder", terrain_grounder)
			return path
		inst.queue_free()

	player = _create_fallback_player()
	player_root.add_child(player)
	_using_fallback_player = true
	return "fallback_player"


func _create_fallback_player() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = "V3FallbackPlayer"
	body.collision_layer = 2
	body.collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.875, 0.0)
	body.add_child(col)

	var mesh := MeshInstance3D.new()
	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = 0.35
	cap_mesh.height = 1.75
	mesh.mesh = cap_mesh
	mesh.position = Vector3(0.0, 0.875, 0.0)
	mesh.material_override = terrain_grounder.get_cached_pbr_material("building_plaster")
	body.add_child(mesh)

	var cam := Camera3D.new()
	cam.name = "FallbackCamera"
	cam.position = Vector3(0.0, 2.4, 4.8)
	cam.rotation_degrees = Vector3(-14.0, 0.0, 0.0)
	cam.current = true
	body.add_child(cam)
	return body


func _step_fallback_player(body: CharacterBody3D, delta: float) -> void:
	if _fallback_map_open:
		return
	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_dir.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_dir.x += 1.0

	var speed: float = 12.0 if Input.is_key_pressed(KEY_SHIFT) else 6.0
	var dir3 := Vector3(input_dir.x, 0.0, input_dir.y).normalized()
	body.velocity.x = dir3.x * speed
	body.velocity.z = dir3.z * speed

	if not body.is_on_floor():
		body.velocity.y -= 20.0 * delta
	elif Input.is_key_pressed(KEY_SPACE):
		body.velocity.y = 7.0
	else:
		body.velocity.y = 0.0

	body.move_and_slide()


func _setup_hud() -> String:
	var candidates := PackedStringArray()
	if not hud_scene_override.is_empty():
		candidates.append(hud_scene_override)
	candidates.append_array(HUD_SCENE_CANDIDATES)

	for path: String in candidates:
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = load(path)
		if not (res is PackedScene):
			continue
		hud = (res as PackedScene).instantiate()
		hud.name = "V3HUD"
		ui_root.add_child(hud)
		if hud.has_method("bind_world"):
			hud.call("bind_world", self)
		if is_instance_valid(player):
			if hud.has_method("bind_player"):
				hud.call("bind_player", player)
			elif hud.has_method("set_player"):
				hud.call("set_player", player)
		return path

	var layer := CanvasLayer.new()
	layer.name = "V3FallbackHUD"
	ui_root.add_child(layer)

	_fallback_hud_label = Label.new()
	_fallback_hud_label.position = Vector2(20.0, 20.0)
	_fallback_hud_label.add_theme_color_override("font_color", Color.WHITE)
	_fallback_hud_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_fallback_hud_label.add_theme_constant_override("outline_size", 4)
	_fallback_hud_label.text = "HARARE V3 | [Q] Teleport Map"
	layer.add_child(_fallback_hud_label)
	hud = layer
	return "fallback_hud"


func _setup_teleport_map() -> String:
	var candidates := PackedStringArray()
	if not teleport_map_scene_override.is_empty():
		candidates.append(teleport_map_scene_override)
	candidates.append_array(TELEPORT_MAP_CANDIDATES)

	for path: String in candidates:
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = load(path)
		if not (res is PackedScene):
			continue
		teleport_map = (res as PackedScene).instantiate()
		teleport_map.name = "V3TeleportMap"
		ui_root.add_child(teleport_map)
		_using_fallback_map = false
		_wire_teleport_map_signals(teleport_map)
		return path

	_build_fallback_teleport_map()
	_using_fallback_map = true
	return "fallback_teleport_map"


func _wire_teleport_map_signals(map_node: Node) -> void:
	if is_instance_valid(player) and map_node.has_method("set_player_node"):
		map_node.call("set_player_node", player)
	if map_node.has_method("set_landmarks"):
		map_node.call("set_landmarks", HARARE_LANDMARKS)
	if map_node.has_method("set_terrain_grounder"):
		map_node.call("set_terrain_grounder", terrain_grounder)

	if map_node.has_signal("map_opened"):
		map_node.connect("map_opened", Callable(self, "_on_external_map_state_changed").bind(true))
	if map_node.has_signal("map_closed"):
		map_node.connect("map_closed", Callable(self, "_on_external_map_state_changed").bind(false))

	for sig_name: String in [
		"teleport_requested",
		"destination_selected",
		"warp_requested",
	]:
		if map_node.has_signal(sig_name):
			map_node.connect(sig_name, Callable(self, "_on_external_teleport_signal"))


func _on_external_map_state_changed(is_open: bool) -> void:
	if is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", is_open)
	if is_instance_valid(hud) and hud.has_method("set_map_open"):
		hud.call("set_map_open", is_open)


## Flexible handler supporting Dictionary (world_pos / pos / x,z / id), Vector3,
## Vector2, or String landmark ID signals emitted by v3_teleport_map.
func _on_external_teleport_signal(arg0: Variant = null, arg1: Variant = null, arg2: Variant = null) -> void:
	if arg0 is Vector3:
		var v3: Vector3 = arg0 as Vector3
		var label: String = str(arg1) if arg1 != null else ""
		teleport_player_to(v3.x, v3.z, NAN, label)
	elif arg0 is Vector2:
		var v2: Vector2 = arg0 as Vector2
		var label2: String = str(arg1) if arg1 != null else ""
		teleport_player_to(v2.x, v2.y, NAN, label2)
	elif (typeof(arg0) == TYPE_FLOAT or typeof(arg0) == TYPE_INT) and (typeof(arg1) == TYPE_FLOAT or typeof(arg1) == TYPE_INT):
		var label3: String = str(arg2) if arg2 != null else ""
		teleport_player_to(float(arg0), float(arg1), NAN, label3)
	elif arg0 is Dictionary:
		var d: Dictionary = arg0 as Dictionary
		var dname: String = str(d.get("name", d.get("display_name", "")))
		var dyaw: float = float(d.get("yaw", NAN))
		if d.has("world_pos"):
			var wp: Variant = d["world_pos"]
			if wp is Vector3:
				teleport_player_to((wp as Vector3).x, (wp as Vector3).z, dyaw, dname)
				return
			elif wp is Array and (wp as Array).size() >= 3:
				var arr: Array = wp as Array
				teleport_player_to(float(arr[0]), float(arr[2]), dyaw, dname)
				return
		if d.has("pos") and d["pos"] is Vector2:
			var p2: Vector2 = d["pos"] as Vector2
			teleport_player_to(p2.x, p2.y, dyaw, dname)
		elif d.has("pos") and d["pos"] is Vector3:
			var p3: Vector3 = d["pos"] as Vector3
			teleport_player_to(p3.x, p3.z, dyaw, dname)
		elif d.has("x") and d.has("z"):
			teleport_player_to(float(d["x"]), float(d["z"]), dyaw, dname)
		elif d.has("id"):
			teleport_to_landmark(str(d["id"]))
	elif arg0 is String or arg0 is StringName:
		teleport_to_landmark(str(arg0))


func _build_fallback_teleport_map() -> void:
	var layer := CanvasLayer.new()
	layer.name = "V3FallbackTeleportMap"
	layer.layer = 20
	ui_root.add_child(layer)

	var panel := PanelContainer.new()
	panel.name = "TeleportPanel"
	panel.visible = false
	panel.position = Vector2(40.0, 80.0)
	panel.custom_minimum_size = Vector2(360.0, 420.0)
	layer.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var header := Label.new()
	header.text = "HARARE FAST TRAVEL [Q to close]"
	vbox.add_child(header)

	for entry: Dictionary in HARARE_LANDMARKS:
		var btn := Button.new()
		btn.text = str(entry.get("name", "Landmark"))
		var eid: String = str(entry.get("id", ""))
		btn.pressed.connect(_on_fallback_landmark_pressed.bind(eid))
		vbox.add_child(btn)

	_fallback_map_panel = panel
	teleport_map = layer


func _on_fallback_landmark_pressed(landmark_id: String) -> void:
	teleport_to_landmark(landmark_id)
	if _fallback_map_open:
		toggle_teleport_map()


func _update_current_district_from_player() -> void:
	var pos: Vector3 = player.global_position
	var best_id: String = current_district_id
	var best_name: String = current_district_name
	var best_dist_sq: float = INF
	for entry: Dictionary in HARARE_LANDMARKS:
		var xz: Vector2 = entry.get("pos", Vector2.ZERO) as Vector2
		var dx: float = pos.x - xz.x
		var dz: float = pos.z - xz.y
		var d2: float = dx * dx + dz * dz
		if d2 < best_dist_sq:
			best_dist_sq = d2
			best_id = str(entry.get("district", "central_harare"))
			best_name = str(entry.get("name", "Harare"))

	if best_name != current_district_name or best_id != current_district_id:
		current_district_id = best_id
		current_district_name = best_name
		district_changed.emit(current_district_id, current_district_name)
	_notify_hud_location(current_district_name, pos)


func _notify_hud_location(label: String, pos: Vector3) -> void:
	if is_instance_valid(_fallback_hud_label):
		_fallback_hud_label.text = "%s  |  (%.0f, %.1f, %.0f)  |  [Q] Map" % [label, pos.x, pos.y, pos.z]
	if is_instance_valid(hud):
		if hud.has_method("set_district_name"):
			hud.call("set_district_name", label)
		elif hud.has_method("set_district"):
			hud.call("set_district", label)
		elif hud.has_method("update_district"):
			hud.call("update_district", label)
		elif hud.has_method("set_location_label"):
			hud.call("set_location_label", label)


func _nearest_landmark_name(x: float, z: float) -> String:
	var best_name: String = "Harare"
	var best_dist_sq: float = INF
	for entry: Dictionary in HARARE_LANDMARKS:
		var xz: Vector2 = entry.get("pos", Vector2.ZERO) as Vector2
		var d2: float = (x - xz.x) * (x - xz.x) + (z - xz.y) * (z - xz.y)
		if d2 < best_dist_sq:
			best_dist_sq = d2
			best_name = str(entry.get("name", "Harare"))
	return best_name


func _instantiate_scene_or_script(res: Resource) -> Node:
	if res is PackedScene:
		return (res as PackedScene).instantiate()
	if res is Script:
		var obj: Variant = (res as Script).new()
		if obj is Node:
			return obj as Node
		if obj is Object and not (obj is RefCounted):
			(obj as Object).free()
	return null


func _has_property(obj: Object, prop_name: String) -> bool:
	for p: Dictionary in obj.get_property_list():
		if str(p.get("name", "")) == prop_name:
			return true
	return false

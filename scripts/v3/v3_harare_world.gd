extends Node3D
class_name V3HarareWorld
## ==============================================================================
## No Way Home (V3) вЂ” V3HarareWorld (Master Playable World Assembly)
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
	"res://sccripts/v3/v3_traffic_manager.gd",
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
var current_district_name: String = "Africa Unity Square (CBDй)"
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
		CBD_PACK_CANDIDATES.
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
func teleport_player_to((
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
	
B‚]\€Ы\Ћ€›ЩLСH™\Э[™Щ]
››ЩHЉH\И›ЩLС‚ZY€Ы\€OHќ[‚‚B\›ШYЧЬ›ЫЭYШЪ[
Ы\ЉB‚\™]\›€[ќ
™\Э[™Щ]
њЩYЫY[ќИ‹
JB‚‚™ќ[ИЫ[Э[ќЬXЪЧЩЬ›Э\
‚\ЫЭЫ[YN€Эљ[™Л‚\\™[ќЫ›ЩN€›ЩLС‚XШ[™Y]\О€XЪЩYЭљ[™Р\њ^K‚]ЊЧЬ™Yљ^ШЫЭ[ќ€[ќЉHO€XЪЩYЭљ[™Р\њ^N‚‚]\€ШYYЏHXЪЩYЭљ[™Р\њ^J
B‚]\€›Э[™ЭЊЧЬXЪО€›ЫЫH[ЩB‚‚Y›Ь€N€[ќ[€[™ЩJШ[™Y]\ЛњЪ^™J
JN‚‚B]\€]€Эљ[™ИHШ[™Y]\ЦЪWB‚B]\€\ЧЫYШXЮN€›ЫЫHHЏHЊЧЬ™Yљ^ШЫЭ[ќ‚BZY€\ЧЫYШXЮH[™
›Э[™ЭЊЧЬXЪИЬ€›Э[X›WЫYШXЮWЮ›Ы™WЩ[XЪКN‚‚BBXЫЫќ[ќYB‚BZY€›Э™\ЫЭ\ЩSШY\‹™^\ЭК]
N‚‚BBXЫЫќ[ќYB‚B]\€™\О€™\ЫЭ\ЩHHШY
]
B‚B]\€[њЭ€›ЩHHЪ[њЭ[ќX]WЬШЩ[™WЫЬ—ЬШЬљ\
™\КB‚BZY€[њЭOHќ[‚‚BBXЫЫќ[ќYB‚B\\™[ќЫ›ЩKYШЪ[
[њЭ
B‚BZY€[њЭ\И›ЩLС‚‚BB]\€ЊЩ€›ЩLСH[њЭ\И›ЩLС‚BBZY€ЊЩљ\ЧЫY]Щ
њЩ]Э\њZ[—ЩЬ›Э[™\€ЉN‚‚BBB[ЊЩШ[
њЩ]Э\њZ[—ЩЬ›Э[™\€‹\њZ[—ЩЬ›Э[™\ЉB‚BBY[Y€Ъ\ЧЬ›Ь\ќJЊЩќ\њZ[—ЩЬ›Э[™\€ЉN‚‚BBB[ЊЩњЩ]
ќ\њZ[—ЩЬ›Э[™\€‹\њZ[—ЩЬ›Э[™\ЉB‚BBHИЬ›Э[™›Ы‹V›Ы™T›ЫЭ[™X\љИXЪЬИ\™XЭHЫИ›Э[™И›Ш]Л‚‚BBZY€›ЭЊЩљ\ЧЫY]Щ
ќZ[Ю›Ы™HЉN‚‚BBB]\њZ[—ЩЬ›Э[™\‹™Ь›Э[™ШЪ[™[—ЭЧЭ\њZ[ЉЊЩЊќYJB‚BBHИ\H[ћH›]›ШYИЫќИYX\Э\™Y\њZ[€
И[њЭ\™HX]H”€^\™\И	€СЛ‚‚BBWЩ\YЮ›Ы™WЬ›ШYИ
ПH\њZ[—ЩЬ›Э[™\‹™\WЩ^\Э[™ЧЬ›ШYЫY\Ъ\КЊЩ“РQФХT‘ђPСWУС‘”СUЦJB‚BBWЬњ—Э^\™YЫY\Ъ\И
ПH\њZ[—ЩЬ›Э[™\‹\WЬњ—Э^\™\ЧЬ™XЭ\њЪ]™JЊЩ
B‚BB\XЪЧЫ[Э[ќY™[Z]
ЫЭЫ[YKЊЩ
B‚B[ШYY\[™
]
B‚BZY€›Э\ЧЫYШXЮN‚‚BBY›Э[™ЭЊЧЬXЪИHќYB‚‚\™]\›€ШYY‚‚™ќ[ИЫ[Э[ќЫЬ[Ы[Ьљ]]WЫ[™X\љЬК
HO€›ЪY‚‚]\€Ь[Ы[ЩЫњО€\њ^VСXЭ[Ы\ћWHHВ‚B^В‚BBH›[YHЋ€‘X\ЭШ]S[™X\љИ‹‚BBHњ]Ћ€њ™\О‹ЛЬљ]]WШЫЫќ[ќСX\ЭШ]K™Ы€‹‚BBHњЬИЋ€™XЭЬЊЉЌKЊMKЊ
K‚BBHњЫЭЋ€Ш™ЩX\ЭШ]WЫX\™WЬ›ЫЭ‚B_K‚B^В‚BBH›[YHЋ€“X\™UЌУ[™X\љИ‹‚BBHњ]Ћ€њ™\О‹ЛЬљ]]WШЫЫќ[ќУX\™WХЌЛ™Ы€‹‚BBHњЬИЋ€™XЭЬЊЉLMLЊМЌМЊ
K‚BBHњЫЭЋ€Ш™ЩX\ЭШ]WЫX\™WЬ›ЫЭ‚B_K‚WB‚Y›Ь€][N€XЭ[Ы\ћH[€Ь[Ы[ЩЫњО‚‚B]\€]€Эљ[™ИHЭЉ][VИњ]—JB‚BZY€›Э™\ЫЭ\ЩSШY\‹™^\ЭК]
N‚‚BBXЫЫќ[ќYB‚B]\€™\О€™\ЫЭ\ЩHHШY
]
B‚BZY€›Э
™\И\ИXЪЩYШЩ[™JN‚‚BBXЫЫќ[ќYB‚B]\€[њЭ€›ЩHH
™\И\ИXЪЩYШЩ[™JKљ[њЭ[ќX]J
B‚BZY€[њЭ\И›ЩLС‚‚BB]\€ЊЩ€›ЩLСH[њЭ\И›ЩLС‚BB[ЊЩ›[YHHЭЉ][VИ›[YH—JB‚BB]\€Ћ€™XЭЬЊ€H][VИњЬИ—H\И™XЭЬЊ‚‚BB[ЊЩњЬЪ][Ы€H™XЭЬЊК‹ћЊ‹ћJB‚BBJ][VИњЫЭ—H\И›ЩLС
KYШЪ[
ЊЩ
B‚BB]\њZ[—ЩЬ›Э[™\‹™Ь›Э[™Ы›ЩWЭЧЭ\њZ[ЉЊЩЊKќYJB‚BBWЬњ—Э^\™YЫY\Ъ\И
ПH\њZ[—ЩЬ›Э[™\‹\WЬњ—Э^\™\ЧЬ™XЭ\њЪ]™JЊЩ
B‚‚™ќ[ИЫ[Э[ќЭY™љXЧШ[™ЫњЬК
HO€XЪЩYЭљ[™Р\њ^N‚‚]\€ШYYЏHXЪЩYЭљ[™Р\њ^J
B‚Y›Ь€]€Эљ[™И[€ђQ‘’PЧФPТЧРРS‘QUTО‚‚BZY€›Э™\ЫЭ\ЩSШY\‹™^\ЭК]
N‚‚BBXЫЫќ[ќYB‚B]\€™\О€™\ЫЭ\ЩHHШY
]
B‚B]\€[њЭ€›ЩHHЪ[њЭ[ќX]WЬШЩ[™WЫЬ—ЬШЬљ\
™\КB‚BZY€[њЭOHќ[‚‚BBXЫЫќ[ќYB‚B]Y™љXЧЫњЧЬ›ЫЭYШЪ[
[њЭ
B‚B[Y™WЫ›ЩHH[њЭ‚BZY€[њЭљ\ЧЫY]Щ
њЩ]Э\њZ[—Ь›ЭљY\€ЉN‚‚BBZ[њЭШ[
њЩ]Э\њZ[—Ь›ЭљY\€‹\њZ[—ЩЬ›Э[™\ЉB‚BY[Y€[њЭљ\ЧЫY]Щ
њЩ]Э\њZ[—ЩЬ›Э[™\€ЉN‚‚BBZ[њЭШ[
њЩ]Э\њZ[—ЩЬ›Э[™\€‹\њZ[—ЩЬ›Э[™\ЉB‚BY[Y€Ъ\ЧЬ›Ь\ќJ[њЭќ\њZ[—ЩЬ›Э[™\€ЉN‚‚BBZ[њЭњЩ]
ќ\њZ[—ЩЬ›Э[™\€‹\њZ[—ЩЬ›Э[™\ЉB‚BZY€\ЧЪ[њЭ[ЩWЭ[Y
^Y\ЉN‚‚BBZY€[њЭљ\ЧЫY]Щ
њЩ]Ь^Y\€ЉN‚‚BBBZ[њЭШ[
њЩ]Ь^Y\€‹^Y\ЉB‚BBY[Y€Ъ\ЧЬ›Ь\ќJ[њЭњ^Y\€ЉN‚‚BBBZ[њЭњЩ]
њ^Y\€‹^Y\ЉB‚B[ШYY\[™
]
B‚BXњ™XZВ‚\™]\›€ШYY‚‚™ќ[ИЬЬ]Ы—Ь^Y\Љ
HO€Эљ[™О‚‚]\€Ш[™Y]\ИЏHXЪЩYЭљ[™Р\њ^J
B‚ZY€›Э^Y\—ЬШЩ[™WЫЭ™\њљYKљ\ЧЩ[\J
N‚‚BXШ[™Y]\Л\[™
^Y\—ЬШЩ[™WЫЭ™\њљYJB‚XШ[™Y]\Л\[™Ш\њ^JVQT—ФРСS‘WРРS‘QUTКB‚‚Y›Ь€]€Эљ[™И[€Ш[™Y]\О‚‚BZY€›Э™\ЫЭ\ЩSШY\‹™^\ЭК]
N‚‚BBXЫЫќ[ќYB‚B]\€™\О€™\ЫЭ\ЩHHШY
]
B‚BZY€›Э
™\И\ИXЪЩYШЩ[™JN‚‚BBXЫЫќ[ќYB‚B]\€[њЭ€›ЩHH
™\И\ИXЪЩYШЩ[™JKљ[њЭ[ќX]J
B‚BZY€[њЭ\И›ЩLС‚‚BB\^Y\€H[њЭ\И›ЩLС‚BB\^Y\‹›[YHH•ЊФ^Y\€‚‚BB\^Y\—Ь›ЫЭYШЪ[
^Y\ЉB‚BBWЭ\Ъ[™ЧЩ[XЪЧЬ^Y\€H[ЩB‚BBZY€^Y\‹љ\ЧЫY]Щ
ќЩ]Э\њZ[—ЩЬ›Э[™\€ЉN‚‚BBB\^Y\‹Ш[
њЩ]Э\њZ[—ЩЬ›Э[™\€‹\њZ[—ЩЬ›Э[™\ЉB‚BB\™]\›€]‚BZ[њЭњ]Y]YWЩњ™YJ
B‚‚\^Y\€HШЬ™X]WЩ[XЪЧЬ^Y\Љ
B‚\^Y\—Ь›ЫЭYШЪ[
^Y\ЉB‚WЭ\Ъ[™ЧЩ[XЪЧЬ^Y\€HќYB‚\™]\›€™[XЪЧЬ^Y\€‚‚‚™ќ[ИШЬ™X]WЩ[XЪЧЬ^Y\Љ
HO€Ъ\XЭ\ђ›ЩLС‚‚]\€›ЩHЏHЪ\XЭ\ђ›ЩLС›™]К
B‚X›ЩK›[YHH•ЊС[XЪФ^Y\€‚‚X›ЩKЫЫ\Ъ[Ы—Ы^Y\€H‚‚X›ЩKЫЫ\Ъ[Ы—ЫX\ЪИHB‚‚]\€ЫЫЏHЫЫ\Ъ[Ы”Ъ\LС›™]К
B‚]\€Ш\ЏHШ\Э[TЪ\LС›™]К
B‚XШ\њY]\ИHЊНB‚XШ\љZYЪHKЌНB‚XЫЫњЪ\HHШ\‚XЫЫњЬЪ][Ы€H™XЭЬЊКЊЋНKЊ
B‚X›ЩKYШЪ[
ЫЫ
B‚‚]\€Y\ЪЏHY\Ъ[њЭ[ЩLС›™]К
B‚]\€Ш\ЫY\ЪЏHШ\Э[SY\Ъ›™]К
B‚XШ\ЫY\ЪњY]\ИHЊНB‚XШ\ЫY\ЪљZYЪHKЌНB‚[Y\Ъ›Y\ЪHШ\ЫY\Ъ‚[Y\ЪњЬЪ][Ы€H™XЭЬЊКЊЋНKЊ
B‚[Y\Ъ›X]\љX[ЫЭ™\њљYHH\њZ[—ЩЬ›Э[™\‹™Щ]ШШXЪYЬњ—ЫX]\љX[
ќZ[[™ЧЬ\Э\€ЉB‚X›ЩKYШЪ[
Y\Ъ
B‚‚]\€Ш[HЏHШ[Y\LС›™]К
B‚XШ[K›[YHH‘[XЪРШ[Y\H‚‚XШ[KњЬЪ][Ы€H™XЭЬЊКЊ‹ЌЋ
B‚XШ[Kњ›Э][Ы—ЩYЬ™Y\ИH™XЭЬЊКLMЊЊЊ
B‚XШ[KЭ\њ™[ќHќYB‚X›ЩKYШЪ[
Ш[JB‚\™]\›€›ЩB‚‚™ќ[ИЬЭ\Щ[XЪЧЬ^Y\Љ›ЩN€Ъ\XЭ\ђ›ЩLС[N€›Ш]
HO€›ЪY‚‚ZY€Щ[XЪЧЫX\ЫЬ[Ћ‚‚B\™]\›‚‚]\€[њ]Щ\€ЏH™XЭЬЊ‹–‘T“В‚ZY€[њ]љ\ЧЪЩ^WЬ™\ЬЩY
СVWХКHЬ€[њ]љ\ЧЪЩ^WЬ™\ЬЩY
СVWХT
N‚‚BZ[њ]Щ\‹ћHOHKЊ‚ZY€[њ]љ\ЧЪЩ^WЬ™\ЬЩY
СVWФКHЬ€[њ]љ\ЧЪЩ^WЬ™\ЬЩY
СVWСХУЉN‚‚BZ[њ]Щ\‹ћH
ПHKЊ‚ZY€[њ]љ\ЧЪЩ^WЬ™\ЬЩY
СVWРJHЬ€[њ]љ\ЧЪЩ^WЬ™\ЬЩY
СVWУQ•
N‚‚BZ[њ]Щ\‹ћOHKЊ‚ZY€[њ]љ\ЧЪЩ^WЬ™\ЬЩY
СVWС
HЬ€[њ]љ\ЧЪЩ^WЬ™\ЬЩY
СVWФ’QТ
N‚‚BZ[њ]Щ\‹ћ
ПHKЊ‚‚]\€ЬYY€›Ш]HL‹ЊY€[њ]љ\ЧЪЩ^WЬ™\ЬЩY
СVWФТQ•
H[ЩH‹Њ‚]\€\ЊИЏH™XЭЬЊК[њ]Щ\‹ћЊ[њ]Щ\‹ћJK››Ь›X[^™Y

B‚X›ЩKќ™[ШЪ]KћH\ЊЛћ
€ЬYY‚X›ЩKќ™[ШЪ]Kћ€H\ЊЛћ€
€ЬYY‚‚ZY€›Э›ЩKљ\ЧЫЫ—Щ›ЫЬЉ
N‚‚BX›ЩKќ™[ШЪ]KћHOHЊЊ
€[B‚Y[Y€[њ]љ\ЧЪЩ^WЬ™\ЬЩY
СVWФФPСJN‚‚BX›ЩKќ™[ШЪ]KћHHЛЊ‚Y[ЩN‚‚BX›ЩKќ™[ШЪ]KћHHЊ‚‚X›ЩK›[Э™WШ[™ЬЫYJ
B‚‚™ќ[ИЬЩ]\ЪY

HO€Эљ[™О‚‚]\€Ш[™Y]\ИЏHXЪЩYЭљ[™Р\њ^J
B‚ZY€›ЭYЬШЩ[™WЫЭ™\њљYKљ\ЧЩ[\J
N‚‚BXШ[™Y]\Л\[™
YЬШЩ[™WЫЭ™\њљYJB‚XШ[™Y]\Л\[™Ш\њ^JQФРСS‘WРРS‘QUTКB‚‚Y›Ь€]€Эљ[™И[€Ш[™Y]\О‚‚BZY€›Э™\ЫЭ\ЩSШY\‹™^\ЭК]
N‚‚BBXЫЫќ[ќYB‚B]\€™\О€™\ЫЭ\ЩHHШY
]
B‚BZY€›Э
™\И\ИXЪЩYШЩ[™JN‚‚BBXЫЫќ[ќYB‚BZYH
™\И\ИXЪЩYШЩ[™JKљ[њЭ[ќX]J
B‚BZY›[YHH•ЊТQ‚‚B]ZWЬ›ЫЭYШЪ[
Y
B‚BZY€Yљ\ЧЫY]Щ
љ[™ЭЫЬ›ЉN‚‚BBZYШ[
љ[™ЭЫЬ›‹Щ[ЉB‚BZY€\ЧЪ[њЭ[ЩWЭ[Y
^Y\ЉN‚‚BBZY€Yљ\ЧЫY]Щ
љ[™Ь^Y\€ЉN‚‚BBBZYШ[
љ[™Ь^Y\€‹^Y\ЉB‚BBY[Y€Yљ\ЧЫY]Щ
њЩ]Ь^Y\€ЉN‚‚BBBZYШ[
њЩ]Ь^Y\€‹^Y\ЉB‚B\™]\›€]‚‚]\€^Y\€ЏHШ[ќ\У^Y\‹›™]К
B‚[^Y\‹›[YHH•ЊС[XЪТQ‚‚]ZWЬ›ЫЭYШЪ[
^Y\ЉB‚‚WЩ[XЪЧЪYЫX™[HX™[›™]К
B‚WЩ[XЪЧЪYЫX™[њЬЪ][Ы€H™XЭЬЊЉЊЊЊЊ
B‚WЩ[XЪЧЪYЫX™[YЭ[YWШЫЫЬ—ЫЭ™\њљYJ™›ЫќШЫЫЬ€‹ЫЫЬ‹•ТUJB‚WЩ[XЪЧЪYЫX™[YЭ[YWШЫЫЬ—ЫЭ™\њљYJ™›ЫќЫЭ][™WШЫЫЬ€‹ЫЫЬ‹ђ“PТКB‚WЩ[XЪЧЪYЫX™[YЭ[YWШЫЫњЭ[ќЫЭ™\њљYJ›Э][™WЬЪ^™H‹
B‚WЩ[XЪЧЪYЫX™[ќ^H’TђT‘HЊИФWH[\ЬќX\‚‚[^Y\‹YШЪ[
Щ[XЪЧЪYЫX™[
B‚ZYH^Y\‚‚\™]\›€™[XЪЧЪY‚‚‚™ќ[ИЬЩ]\Э[\ЬќЫX\

HO€Эљ[™О‚‚]\€Ш[™Y]\ИЏHXЪЩYЭљ[™Р\њ^J
B‚ZY€›Э[\ЬќЫX\ЬШЩ[™WЫЭ™\њљYKљ\ЧЩ[\J
N‚‚BXШ[™Y]\Л\[™
[\ЬќЫX\ЬШЩ[™WЫЭ™\њљYJB‚XШ[™Y]\Л\[™Ш\њ^JSTФ•УPTРРS‘QUTКB‚‚Y›Ь€]€Эљ[™И[€Ш[™Y]\О‚‚BZY€›Э™\ЫЭ\ЩSШY\‹™^\ЭК]
N‚‚BBXЫЫќ[ќYB‚B]\€™\О€™\ЫЭ\ЩHHШY
]
B‚BZY€›Э
™\И\ИXЪЩYШЩ[™JN‚‚BBXЫЫќ[ќYB‚B][\ЬќЫX\H
™\И\ИXЪЩYШЩ[™JKљ[њЭ[ќX]J
B‚B][\ЬќЫX\›[YHH•ЊХ[\ЬќX\‚‚B]ZWЬ›ЫЭYШЪ[
[\ЬќЫX\
B‚BWЭ\Ъ[™ЧЩ[XЪЧЫX\H[ЩB‚BWЭЪ\™WЭ[\ЬќЫX\ЬЪYЫ[К[\ЬќЫX\
B‚B\™]\›€]‚‚WШќZ[Щ[XЪЧЭ[\ЬќЫX\

B‚WЭ\Ъ[™ЧЩ[XЪЧЫX\HќYB‚\™]\›€™[XЪЧЭ[\ЬќЫX\‚‚‚™ќ[ИЭЪ\™WЭ[\ЬќЫX\ЬЪYЫ[КX\Ы›ЩN€›ЩJHO€›ЪY‚‚ZY€\ЧЪ[њЭ[ЩWЭ[Y
^Y\ЉH[™X\Ы›ЩKљ\ЧЫY]Щ
њЩ]Ь^Y\—Ы›ЩHЉN‚‚B[X\Ы›ЩKШ[
њЩ]Ь^Y\—Ы›ЩH‹^Y\ЉB‚ZY€X\Ы›ЩKљ\ЧЫY]Щ
њЩ]Ы[™X\љЬИЉN‚‚B[X\Ы›ЩKШ[
њЩ]Ы[™X\љЬИ‹TђT‘WУS‘PT’ФКB‚ZY€X\Ы›ЩKљ\ЧЫY]Щ
њЩ]Э\њZ[—ЩЬ›Э[™\€ЉN‚‚B[X\Ы›ЩKШ[
њЩ]Э\њZ[—ЩЬ›Э[™\€‹\њZ[—ЩЬ›Э[™\ЉB‚‚ZY€X\Ы›ЩKљ\ЧЬЪYЫ[
›X\ЫЬ[™YЉN‚‚B[X\Ы›ЩKЫЫ›™XЭ
›X\ЫЬ[™Y‹Ш[X›JЩ[‹—ЫЫ—Щ^\›[ЫX\ЬЭ]WШЪ[™ЩYЉKљ[™
ќYJJB‚ZY€X\Ы›ЩKљ\ЧЬЪYЫ[
›X\ШЫЬЩYЉN‚‚B[X\Ы›ЩKЫЫ›™XЭ
›X\ШЫЬЩY‹Ш[X›JЩ[‹—ЫЫ—Щ^\›[ЫX\ЬЭ]WШЪ[™ЩYЉKљ[™
[ЩJJB‚‚Y›Ь€ЪYЧЫ[YN€Эљ[™И[€В‚BHќ[\ЬќЬ™\]Y\ЭY‹‚BH™\Э[][Ы—ЬЩ[XЭY‹‚BHќШ\њЬ™\]Y\ЭY‹‚WN‚‚BZY€X\Ы›ЩKљ\ЧЬЪYЫ[
ЪYЧЫ[YJN‚‚BB[X\Ы›ЩKЫЫ›™XЭ
ЪYЧЫ[YKШ[X›JЩ[‹—ЫЫ—Щ^\›[Э[\ЬќЬЪYЫ[ЉJB‚‚™ќ[ИЫЫ—Щ^\›[ЫX\ЬЭ]WШЪ[™ЩY
\ЧЫЬ[Ћ€›ЫЫ
HO€›ЪY‚‚ZY€\ЧЪ[њЭ[ЩWЭ[Y
^Y\ЉH[™^Y\‹љ\ЧЫY]Щ
њЩ]Ъ[њ]ЫШЪЩYЉN‚‚B\^Y\‹Ш[
њЩ]Ъ[њ]ЫШЪЩY‹\ЧЫЬ[ЉB‚ZY€\ЧЪ[њЭ[ЩWЭ[Y
Y
H[™Yљ\ЧЫY]Щ
њЩ]ЫX\ЫЬ[€ЉN‚‚BZYШ[
њЩ]ЫX\ЫЬ[€‹\ЧЫЬ[ЉB‚‚€ИИ›^X›H[™\€Э\Ьќ[™ИXЭ[Ы\ћH
ЫЬ›ЬЬИИЬИИ€ИY
K™XЭЬЊЛ€ИИ™XЭЬЊ‹Ь€Эљ[™И[™X\љИQЪYЫ[И[Z]YћHЊЧЭ[\ЬќЫX\‚™ќ[ИЫЫ—Щ^\›[Э[\ЬќЬЪYЫ[
\™М€\љX[ќHќ[\™МN€\љX[ќHќ[\™МЋ€\љX[ќHќ[
HO€›ЪY‚‚ZY€\™М\И™XЭЬЊО‚‚B]\€ЊО€™XЭЬЊИH\™М\И™XЭЬЊВ‚B]\€X™[€Эљ[™ИHЭЉ\™МJHY€\™МHOHќ[[ЩH€‚‚B][\ЬќЬ^Y\—ЭКЊЛћЊЛћ‹ђS‹X™[
B‚Y[Y€\™М\И™XЭЬЊЋ‚‚B]\€ЊЋ€™XЭЬЊ€H\™М\И™XЭЬЊ‚‚B]\€X™[Ћ€Эљ[™ИHЭЉ\™МJHY€\™МHOHќ[[ЩH€‚‚B][\ЬќЬ^Y\—ЭКЊ‹ћЊ‹ћKђS‹X™[ЉB‚Y[Y€
\[ЩЉ\™М
HOHTWС“РUЬ€\[ЩЉ\™М
HOHTWТS•
H[™
\[ЩЉ\™МJHOHTWС“РUЬ€\[ЩЉ\™МJHOHTWТS•
N‚‚B]\€X™[О€Эљ[™ИHЭЉ\™МЉHY€\™М€OHќ[[ЩH€‚‚B][\ЬќЬ^Y\—ЭК›Ш]
\™М
K›Ш]
\™МJKђS‹X™[КB‚Y[Y€\™М\ИXЭ[Ы\ћN‚‚B]\€€XЭ[Ы\ћHH\™М\ИXЭ[Ы\ћB‚B]\€[YN€Эљ[™ИHЭЉ™Щ]
›[YH‹™Щ]
™\Ь^WЫ[YH‹€ЉJJB‚B]\€X]О€›Ш]H›Ш]
™Щ]
ћX]И‹ђSЉJB‚BZY€љ\КќЫЬ›ЬЬИЉN‚‚BB]\€Ь€\љX[ќHИќЫЬ›ЬЬИ—B‚BBZY€Ь\И™XЭЬЊО‚‚BBB][\ЬќЬ^Y\—ЭК
Ь\И™XЭЬЊКKћ
Ь\И™XЭЬЊКKћ‹X]Л[YJB‚BBB\™]\›‚‚BBY[Y€Ь\И\њ^H[™
Ь\И\њ^JKњЪ^™J
HЏHО‚‚BBB]\€\њЋ€\њ^HHЬ\И\њ^B‚BBB][\ЬќЬ^Y\—ЭК›Ш]
\њ–МJK›Ш]
\њ–М—JKX]Л[YJB‚BBB\™]\›‚‚BZY€љ\КњЬИЉH[™ИњЬИ—H\И™XЭЬЊЋ‚‚BB]\€Ћ€™XЭЬЊ€HИњЬИ—H\И™XЭЬЊ‚‚BB][\ЬќЬ^Y\—ЭК‹ћ‹ћKX]Л[YJB‚BY[Y€љ\КњЬИЉH[™ИњЬИ—H\И™XЭЬЊО‚‚BB]\€О€™XЭЬЊИHИњЬИ—H\И™XЭЬЊВ‚BB][\ЬќЬ^Y\—ЭКЛћЛћ‹X]Л[YJB‚BY[Y€љ\КћЉH[™љ\Кћ€ЉN‚‚BB][\ЬќЬ^Y\—ЭК›Ш]
Ић—JK›Ш]
Ић€—JKX]Л[YJB‚BY[Y€љ\КљYЉN‚‚BB][\ЬќЭЧЫ[™X\љКЭЉИљY—JJB‚Y[Y€\™М\ИЭљ[™ИЬ€\™М\ИЭљ[™У[YN‚‚B][\ЬќЭЧЫ[™X\љКЭЉ\™М
JB‚‚™ќ[ИШќZ[Щ[XЪЧЭ[\ЬќЫX\

HO€›ЪY‚‚]\€^Y\€ЏHШ[ќ\У^Y\‹›™]К
B‚[^Y\‹›[YHH•ЊС[XЪХ[\ЬќX\‚‚[^Y\‹›^Y\€HЊ‚]ZWЬ›ЫЭYШЪ[
^Y\ЉB‚‚]\€[™[ЏH[™[ЫЫќZ[™\‹›™]К
B‚\[™[›[YHH•[\Ьќ[™[‚‚\[™[ќљ\ЪX›HH[ЩB‚\[™[њЬЪ][Ы€H™XЭЬЊЉЊЊ
B‚\[™[Э\ЭЫWЫZ[љ[][WЬЪ^™HH™XЭЬЊЉНЊЊЊЊ
B‚[^Y\‹YШЪ[
[™[
B‚‚]\€›ЮЏHђ›ЮЫЫќZ[™\‹›™]К
B‚\[™[YШЪ[
›Ю
B‚‚]\€XY\€ЏHX™[›™]К
B‚ZXY\‹ќ^H’TђT‘HђTХђU‘SФHИЫЬЩWH‚‚]›ЮYШЪ[
XY\ЉB‚‚Y›Ь€[ќћN€XЭ[Ы\ћH[€TђT‘WУS‘PT’ФО‚‚B]\€ќ€ЏHќ]Ы‹›™]К
B‚BXќ‹ќ^HЭЉ[ќћK™Щ]
›[YH‹“[™X\љИЉJB‚B]\€ZY€Эљ[™ИHЭЉ[ќћK™Щ]
љY‹€ЉJB‚BXќ‹њ™\ЬЩYЫЫ›™XЭ
ЫЫ—Щ[XЪЧЫ[™X\љЧЬ™\ЬЩYљ[™
ZY
JB‚B]›ЮYШЪ[
ќЉB‚‚WЩ[XЪЧЫX\Ь[™[H[™[‚][\ЬќЫX\H^Y\‚‚‚™ќ[ИЫЫ—Щ[XЪЧЫ[™X\љЧЬ™\ЬЩY
[™X\љЧЪY€Эљ[™КHO€›ЪY‚‚][\ЬќЭЧЫ[™X\љК[™X\љЧЪY
B‚ZY€Щ[XЪЧЫX\ЫЬ[Ћ‚‚B]ЩЩЫWЭ[\ЬќЫX\

B‚‚™ќ[ИЭ\]WШЭ\њ™[ќЩ\ЭљXЭЩњ›ЫWЬ^Y\Љ
HO€›ЪY‚‚]\€ЬО€™XЭЬЊИH^Y\‹™ЫШ[ЬЬЪ][Ы‚‚]\€™\ЭЪY€Эљ[™ИHЭ\њ™[ќЩ\ЭљXЭЪY‚]\€™\ЭЫ[YN€Эљ[™ИHЭ\њ™[ќЩ\ЭљXЭЫ[YB‚]\€™\ЭЩ\ЭЬЬN€›Ш]HS‘‚‚Y›Ь€[ќћN€XЭ[Ы\ћH[€TђT‘WУS‘PT’ФО‚‚B]\€Ћ€™XЭЬЊ€H[ќћK™Щ]
њЬИ‹™XЭЬЊ‹–‘T“КH\И™XЭЬЊ‚‚B]\€€›Ш]HЬЛћH‹ћ‚B]\€Ћ€›Ш]HЬЛћ€H‹ћB‚B]\€Ћ€›Ш]H
€
И€
€‚‚BZY€€™\ЭЩ\ЭЬЬN‚‚BBX™\ЭЩ\ЭЬЬHH‚‚BBX™\ЭЪYHЭЉ[ќћK™Щ]
™\ЭљXЭ‹Щ[ќ[Ъ\\™HЉJB‚BBX™\ЭЫ[YHHЭЉ[ќћK™Щ]
›[YH‹’\\™HЉJB‚‚ZY€™\ЭЫ[YHOHЭ\њ™[ќЩ\ЭљXЭЫ[YHЬ€™\ЭЪYOHЭ\њ™[ќЩ\ЭљXЭЪY‚‚BXЭ\њ™[ќЩ\ЭљXЭЪYH™\ЭЪY‚BXЭ\њ™[ќЩ\ЭљXЭЫ[YHH™\ЭЫ[YB‚BY\ЭљXЭШЪ[™ЩY™[Z]
Э\њ™[ќЩ\ЭљXЭЪYЭ\њ™[ќЩ\ЭљXЭЫ[YJB‚WЫ›ЭYћWЪYЫШШ][ЫЉЭ\њ™[ќЩ\ЭљXЭЫ[YKЬКB‚‚™ќ[ИЫ›ЭYћWЪYЫШШ][ЫЉX™[€Эљ[™ЛЬО€™XЭЬЊКHO€›ЪY‚‚ZY€\ЧЪ[њЭ[ЩWЭ[Y
Щ[XЪЧЪYЫX™[
N‚‚BWЩ[XЪЧЪYЫX™[ќ^H‰\И
	KЊ‹	KЊY‹	KЊЉHФWHX\€	HЫX™[ЬЛћЬЛћKЬЛћ—B‚ZY€\ЧЪ[њЭ[ЩWЭ[Y
Y
N‚‚BZY€Yљ\ЧЫY]Щ
њЩ]Щ\ЭљXЭЫ[YHЉN‚‚BBZYШ[
њЩ]Щ\ЭљXЭЫ[YH‹X™[
B‚BY[Y€Yљ\ЧЫY]Щ
њЩ]Щ\ЭљXЭЉN‚‚BBZYШ[
њЩ]Щ\ЭљXЭ‹X™[
B‚BY[Y€Yљ\ЧЫY]Щ
ќ\]WЩ\ЭљXЭЉN‚‚BBZYШ[
ќ\]WЩ\ЭљXЭ‹X™[
B‚BY[Y€Yљ\ЧЫY]Щ
њЩ]ЫШШ][Ы—ЫX™[ЉN‚‚BBZYШ[
њЩ]ЫШШ][Ы—ЫX™[‹X™[
B‚‚™ќ[ИЫ™X\™\ЭЫ[™X\љЧЫ[YJ€›Ш]Ћ€›Ш]
HO€Эљ[™О‚‚]\€™\ЭЫ[YN€Эљ[™ИH’\\™H‚‚]\€™\ЭЩ\ЭЬЬN€›Ш]HS‘‚‚Y›Ь€[ќћN€XЭ[Ы\ћH[€TђT‘WУS‘PT’ФО‚‚B]\€Ћ€™XЭЬЊ€H[ќћK™Щ]
њЬИ‹™XЭЬЊ‹–‘T“КH\И™XЭЬЊ‚‚B]\€Ћ€›Ш]H
H‹ћ
H
€
H‹ћ
H
И
€H‹ћJH
€
€H‹ћJB‚BZY€€™\ЭЩ\ЭЬЬN‚‚BBX™\ЭЩ\ЭЬЬHH‚‚BBX™\ЭЫ[YHHЭЉ[ќћK™Щ]
›[YH‹’\\™HЉJB‚\™]\›€™\ЭЫ[YB‚‚™ќ[ИЪ[њЭ[ќX]WЬШЩ[™WЫЬ—ЬШЬљ\
™\О€™\ЫЭ\ЩJHO€›ЩN‚‚ZY€™\И\ИXЪЩYШЩ[™N‚‚B\™]\›€
™\И\ИXЪЩYШЩ[™JKљ[њЭ[ќX]J
B‚ZY€™\И\ИШЬљ\‚‚B]\€ШљЋ€\љX[ќH
™\И\ИШЬљ\
K›™]К
B‚BZY€Шљ€\И›ЩN‚‚BB\™]\›€Шљ€\И›ЩB‚BZY€Шљ€\ИШљ™XЭ[™›Э
Шљ€\И™YђЫЭ[ќY
N‚‚BBJШљ€\ИШљ™XЭ
K™њ™YJ
B‚\™]\›€ќ[‚‚™ќ[ИЪ\ЧЬ›Ь\ќJШљЋ€Шљ™XЭ›ЬЫ[YN€Эљ[™КHO€›ЫЫ‚‚Y›Ь€€XЭ[Ы\ћH[€Шљ‹™Щ]Ь›Ь\ќWЫ\Э

N‚‚BZY€ЭЉ™Щ]
›[YH‹€ЉJHOH›ЬЫ[YN‚‚BB\™]\›€ќYB‚\™]\›€[ЩB
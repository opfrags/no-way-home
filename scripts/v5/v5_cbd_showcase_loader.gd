class_name V5CBDShowcaseLoader
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare CBD Full Showcase & Integration Loader (Subagent 9)
## -----------------------------------------------------------------------------
## Mounts the complete V5 Harare CBD stack cleanly in Godot 4.3:
##   - V5HarareLighting (CC0 Highveld HDRI sky, ACES Filmic, PCF sun, SSAO)
##   - V5CBDUrbanGround (zero-grass urban ground, Africa Unity Square park only)
##   - V5CBDRoads (Samora Machel Ave, Jason Moyo Ave, sidewalks, curbs, crosswalks)
##   - V5CBDTraffic (live kombis, mushikashika sedans, ZRP patrol vans)
##   - V5CBDArchitecture (OSM commercial CBD blocks with StaticBody3D colliders)
##   - V5CBDStreetscape (palms, jacarandas, streetlamps, traffic robots, kiosks)
##   - V5CBDEnterableBuildings (walk-in interiors with clear doorways & furniture)
##   - V5CBDPedestrians (CBD sidewalk pedestrians & shoppers)
##   - ALL 15 Real Harare CBD .glb Landmark Replicas:
##       1. rbz_tower.glb
##       2. joina_city_tower.glb
##       3. eastgate_biomimetic_centre.glb
##       4. first_street_mall_canopy.glb
##       5. fourth_street_kombi_rank.glb
##       6. africa_unity_square_fountain.glb
##       7. karigamombe_centre.glb
##       8. fidelity_life_tower.glb
##       9. meikles_hotel.glb
##      10. old_mutual_centre.glb
##      11. parliament_zimbabwe.glb
##      12. anglican_cathedral_harare.glb
##      13. zb_life_towers.glb
##      14. herald_house.glb
##      15. harvest_house.glb
##   - Freya character with V5AnimationDriver (full-joint articulation)
##   - V5Mission01CBD ("Mission 01: Samora Machel Drop" playable 3-stage mission)
## =============================================================================

signal showcase_ready(summary: Dictionary)

const CBD_LANDMARKS: Array[Dictionary] = [
	{
		"id": "rbz_tower",
		"name": "Reserve Bank of Zimbabwe (RBZ Tower)",
		"glb": "rbz_tower.glb",
		"pos": Vector3(-290.46, 0.0, -339.34),
		"yaw_deg": 0.0,
		"enterable_id": "rbz_banking_hall",
	},
	{
		"id": "joina_city_tower",
		"name": "Joina City Tower",
		"glb": "joina_city_tower.glb",
		"pos": Vector3(-517.37, 0.0, 267.18),
		"yaw_deg": 0.0,
		"enterable_id": "joina_city_mall",
	},
	{
		"id": "eastgate_biomimetic_centre",
		"name": "Eastgate Biomimetic Centre",
		"glb": "eastgate_biomimetic_centre.glb",
		"pos": Vector3(54.60, 0.0, 248.48),
		"yaw_deg": 0.0,
		"enterable_id": "eastgate_centre_atrium",
	},
	{
		"id": "first_street_mall_canopy",
		"name": "First Street Mall Canopy",
		"glb": "first_street_mall_canopy.glb",
		"pos": Vector3(-307.32, 0.0, 22.11),
		"yaw_deg": 0.0,
		"enterable_id": "first_street_shops",
	},
	{
		"id": "fourth_street_kombi_rank",
		"name": "Fourth Street Kombi Rank",
		"glb": "fourth_street_kombi_rank.glb",
		"pos": Vector3(385.0, 0.0, -20.0),
		"yaw_deg": 0.0,
		"enterable_id": "",
	},
	{
		"id": "africa_unity_square_fountain",
		"name": "Africa Unity Square Fountain",
		"glb": "africa_unity_square_fountain.glb",
		"pos": Vector3(31.79, 0.0, 33.17),
		"yaw_deg": 0.0,
		"enterable_id": "",
	},
	{
		"id": "karigamombe_centre",
		"name": "Karigamombe Centre",
		"glb": "karigamombe_centre.glb",
		"pos": Vector3(-457.87, 0.0, -201.13),
		"yaw_deg": 0.0,
		"enterable_id": "karigamombe_arcade",
	},
	{
		"id": "fidelity_life_tower",
		"name": "Fidelity Life Tower",
		"glb": "fidelity_life_tower.glb",
		"pos": Vector3(-594.69, 0.0, 10.82),
		"yaw_deg": 0.0,
		"enterable_id": "",
	},
	{
		"id": "meikles_hotel",
		"name": "Meikles Hotel",
		"glb": "meikles_hotel.glb",
		"pos": Vector3(58.40, 0.0, 126.74),
		"yaw_deg": 0.0,
		"enterable_id": "meikles_hotel_lobby",
	},
	{
		"id": "old_mutual_centre",
		"name": "Old Mutual Centre",
		"glb": "old_mutual_centre.glb",
		"pos": Vector3(137.97, 0.0, 21.26),
		"yaw_deg": 0.0,
		"enterable_id": "old_mutual_lobby",
	},
	{
		"id": "parliament_zimbabwe",
		"name": "Parliament of Zimbabwe",
		"glb": "parliament_zimbabwe.glb",
		"pos": Vector3(-2.03, 0.0, -129.24),
		"yaw_deg": 0.0,
		"enterable_id": "parliament_foyer",
	},
	{
		"id": "anglican_cathedral_harare",
		"name": "Anglican Cathedral of St Mary & All Saints",
		"glb": "anglican_cathedral_harare.glb",
		"pos": Vector3(-101.65, 0.0, -118.79),
		"yaw_deg": 0.0,
		"enterable_id": "anglican_cathedral_nave",
	},
	{
		"id": "zb_life_towers",
		"name": "ZB Life Towers",
		"glb": "zb_life_towers.glb",
		"pos": Vector3(-31.85, 0.0, 177.63),
		"yaw_deg": 0.0,
		"enterable_id": "zb_life_banking_hall",
	},
	{
		"id": "herald_house",
		"name": "Herald House (Zimpapers)",
		"glb": "herald_house.glb",
		"pos": Vector3(-144.84, 0.0, 71.59),
		"yaw_deg": 0.0,
		"enterable_id": "",
	},
	{
		"id": "harvest_house",
		"name": "Harvest House",
		"glb": "harvest_house.glb",
		"pos": Vector3(-235.0, 0.0, -55.0),
		"yaw_deg": 0.0,
		"enterable_id": "",
	},
]

const LIGHTING_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_harare_lighting.gd",
	"res://v5_staging/integration/v5_harare_lighting.gd",
	"res://v5_harare_lighting.gd",
]

const URBAN_GROUND_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_cbd_urban_ground.gd",
	"res://v5_staging/ground/v5_cbd_urban_ground.gd",
	"res://v5_staging/urban_ground/v5_cbd_urban_ground.gd",
	"res://v5_cbd_urban_ground.gd",
]

const ROADS_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_cbd_roads.gd",
	"res://v5_staging/roads/v5_cbd_roads.gd",
	"res://v5_cbd_roads.gd",
	"res://scripts/v4/v4_draped_roads.gd",
]

const TRAFFIC_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_cbd_traffic.gd",
	"res://v5_staging/traffic/v5_cbd_traffic.gd",
	"res://v5_staging/roads/v5_cbd_traffic.gd",
	"res://v5_cbd_traffic.gd",
	"res://scripts/v4/v4_living_traffic.gd",
]

const ARCHITECTURE_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_cbd_architecture.gd",
	"res://v5_staging/architecture/v5_cbd_architecture.gd",
	"res://v5_cbd_architecture.gd",
	"res://scripts/v4/v4_harare_architecture.gd",
]

const STREETSCAPE_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_cbd_streetscape.gd",
	"res://v5_staging/props/v5_cbd_streetscape.gd",
	"res://v5_staging/streetscape/v5_cbd_streetscape.gd",
	"res://v5_cbd_streetscape.gd",
]

const ENTERABLE_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_cbd_enterable_buildings.gd",
	"res://v5_staging/interiors/v5_cbd_enterable_buildings.gd",
	"res://v5_staging/enterables/v5_cbd_enterable_buildings.gd",
	"res://v5_cbd_enterable_buildings.gd",
]

const PEDESTRIANS_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_cbd_pedestrians.gd",
	"res://v5_staging/animations/v5_cbd_pedestrians.gd",
	"res://v5_staging/pedestrians/v5_cbd_pedestrians.gd",
	"res://v5_staging/props/v5_cbd_pedestrians.gd",
	"res://v5_cbd_pedestrians.gd",
]

const ANIM_DRIVER_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_animation_driver.gd",
	"res://v5_staging/animations/v5_animation_driver.gd",
	"res://v5_staging/character/v5_animation_driver.gd",
	"res://v5_animation_driver.gd",
	"res://scripts/v4/v4_animation_driver.gd",
]

const MISSION_01_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_mission_01_cbd.gd",
	"res://v5_staging/integration/v5_mission_01_cbd.gd",
	"res://v5_mission_01_cbd.gd",
]

const LANDMARK_DIR_CANDIDATES: PackedStringArray = [
	"res://assets/blender/central_harare",
	"res://v5_staging/landmarks_real",
	"res://v5_staging/landmarks",
	"res://assets/landmarks/cbd",
]

const FREYA_GLB_CANDIDATES: PackedStringArray = [
	"res://private_content/Freya.glb",
	"res://assets/characters/Freya.glb",
	"res://assets/characters/tariro.glb",
	"res://assets/characters/munashe_jeremy.glb",
]

@export var auto_build_on_ready: bool = true
@export var freya_spawn_pos: Vector3 = Vector3(-290.46, 0.0, -305.0)

var lighting_root: Node3D
var ground_root: Node3D
var roads_root: Node3D
var traffic_root: Node3D
var architecture_root: Node3D
var streetscape_root: Node3D
var enterables_root: Node3D
var pedestrians_root: Node3D
var landmarks_root: Node3D
var actors_root: Node3D
var mission_root: Node3D

var lighting_node: Node = null
var urban_ground_node: Node = null
var roads_node: Node = null
var traffic_node: Node = null
var architecture_node: Node = null
var streetscape_node: Node = null
var enterables_node: Node = null
var pedestrians_node: Node = null
var animation_driver: Node = null
var freya_node: Node3D = null
var mission_01_node: Node = null

var _loaded_landmarks: Dictionary = {}
var _missing_landmarks: PackedStringArray = PackedStringArray()
var _summary: Dictionary = {}


func _ready() -> void:
	_ensure_hierarchy()
	if auto_build_on_ready:
		build_showcase()


func _ensure_hierarchy() -> void:
	lighting_root = _get_or_create_node3d("LightingRoot")
	ground_root = _get_or_create_node3d("GroundRoot")
	roads_root = _get_or_create_node3d("RoadsRoot")
	traffic_root = _get_or_create_node3d("TrafficRoot")
	architecture_root = _get_or_create_node3d("ArchitectureRoot")
	streetscape_root = _get_or_create_node3d("StreetscapeRoot")
	enterables_root = _get_or_create_node3d("EnterablesRoot")
	pedestrians_root = _get_or_create_node3d("PedestriansRoot")
	landmarks_root = _get_or_create_node3d("LandmarksRoot")
	actors_root = _get_or_create_node3d("ActorsRoot")
	mission_root = _get_or_create_node3d("MissionRoot")


func build_showcase() -> Dictionary:
	_ensure_hierarchy()

	# 1. Realistic Harare Highveld HDRI Lighting
	var lighting_src: String = _mount_subsystem(
		LIGHTING_CANDIDATES, "V5HarareLighting", lighting_root,
		["build_lighting", "setup"]
	)
	if lighting_src == "not_found":
		_setup_highveld_lighting_fallback()
		lighting_src = "fallback_procedural_lighting"

	# 2. Zero-Grass CBD Urban Ground
	var ground_src: String = _mount_subsystem(
		URBAN_GROUND_CANDIDATES, "V5CBDUrbanGround", ground_root,
		["build_cbd_ground", "build_ground", "setup", "build"]
	)
	if ground_src == "not_found":
		_build_urban_concrete_fallback()
		ground_src = "fallback_urban_concrete"

	# 3. Draped Harare CBD Road Network
	roads_root.position.y = 0.05
	var roads_src: String = _mount_subsystem(
		ROADS_CANDIDATES, "V5CBDRoads", roads_root,
		["setup", "build_roads", "build_cbd_roads", "build"]
	)

	# 4. Commercial CBD Architecture with StaticBody3D Collisions
	var arch_src: String = _mount_subsystem(
		ARCHITECTURE_CANDIDATES, "V5CBDArchitecture", architecture_root,
		["build_architecture", "build_cbd_architecture", "setup", "build"]
	)
	if is_instance_valid(architecture_node) and architecture_node.has_method("build_district_from_osm_file"):
		for osm_pair: Array in [
			["res://data/osm/cbd_core.json", "cbd_core"],
			["res://data/osm/eastgate_fourth.json", "eastgate_fourth"],
		]:
			if FileAccess.file_exists(str(osm_pair[0])):
				architecture_node.call(
					"build_district_from_osm_file",
					architecture_root,
					str(osm_pair[0]),
					str(osm_pair[1]),
					self
				)

	# 5. Streetscape Props (palms, jacarandas, traffic robots, kiosks, benches)
	var street_src: String = _mount_subsystem(
		STREETSCAPE_CANDIDATES, "V5CBDStreetscape", streetscape_root,
		["build_streetscape", "build_cbd_streetscape", "setup", "build"]
	)

	# 6. Enterable CBD Buildings (open doorways + furnished interiors + colliders)
	var enterables_src: String = _mount_subsystem(
		ENTERABLE_CANDIDATES, "V5CBDEnterableBuildings", enterables_root,
		["build_interiors", "build_enterable_buildings", "build_all_buildings", "setup", "build"]
	)

	# 7. Live Harare CBD Road Traffic
	var traffic_src: String = _mount_subsystem(
		TRAFFIC_CANDIDATES, "V5CBDTraffic", traffic_root,
		["build_traffic", "spawn_traffic", "setup", "build"]
	)

	# 8. Live Harare CBD Sidewalk Pedestrians
	var pedestrians_src: String = _mount_subsystem(
		PEDESTRIANS_CANDIDATES, "V5CBDPedestrians", pedestrians_root,
		["build_pedestrians", "spawn_pedestrians", "setup", "build"]
	)

	# 9. All 15 Real Harare CBD .glb Landmark Replicas
	_load_cbd_landmarks()

	# 10. Freya + V5AnimationDriver (spawned outside RBZ Tower on Samora Machel Ave)
	var freya_src: String = _setup_freya_with_driver()

	# 11. Playable Mission 01: "Samora Machel Drop"
	var mission_src: String = _setup_mission_01()

	_summary = {
		"lighting": lighting_src,
		"ground": ground_src,
		"roads": roads_src,
		"traffic": traffic_src,
		"architecture": arch_src,
		"streetscape": street_src,
		"enterables": enterables_src,
		"pedestrians": pedestrians_src,
		"landmarks_loaded": _loaded_landmarks.keys(),
		"landmarks_loaded_count": _loaded_landmarks.size(),
		"landmarks_expected_count": CBD_LANDMARKS.size(),
		"landmarks_missing": _missing_landmarks,
		"freya": freya_src,
		"mission_01": mission_src,
	}
	showcase_ready.emit(_summary)
	return _summary


func get_showcase_summary() -> Dictionary:
	return _summary


func get_landmark_node(landmark_id: String) -> Node3D:
	return _loaded_landmarks.get(landmark_id, null) as Node3D


func get_loaded_landmarks() -> Dictionary:
	return _loaded_landmarks


func get_lighting_node() -> Node:
	return lighting_node


func get_traffic_node() -> Node:
	return traffic_node


func get_enterables_node() -> Node:
	return enterables_node


func get_pedestrians_node() -> Node:
	return pedestrians_node


func get_freya_node() -> Node3D:
	return freya_node


func get_animation_driver() -> Node:
	return animation_driver


func get_mission_01_node() -> Node:
	return mission_01_node


func get_ground_height(_x: float, _z: float, _terrain_only: bool = true) -> float:
	return 0.0


# ---------------------------------------------------------------------------
# Subsystem Mounting
# ---------------------------------------------------------------------------

func _mount_subsystem(
	candidates: PackedStringArray,
	node_name: String,
	parent_node: Node3D,
	build_methods: PackedStringArray
) -> String:
	for path: String in candidates:
		if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
			continue
		var res: Resource = load(path)
		if res == null:
			continue
		var inst: Node = _instantiate_resource(res)
		if inst == null:
			continue
		inst.name = node_name
		if inst.get("auto_build_on_ready") != null:
			inst.set("auto_build_on_ready", false)
		parent_node.add_child(inst)
		for m: String in build_methods:
			if inst.has_method(m):
				_invoke_build_method(inst, m, parent_node)
				break
		_assign_subsystem_ref(node_name, inst)
		return path
	return "not_found"


func _invoke_build_method(inst: Node, method_name: String, parent_node: Node3D) -> void:
	var args: Array = _get_method_args(inst, method_name)
	if args.is_empty():
		inst.call(method_name)
		return
	var first_arg: Dictionary = args[0] as Dictionary
	var arg_type: int = int(first_arg.get("type", TYPE_NIL))
	var arg_name: String = str(first_arg.get("name", "")).to_lower()
	if arg_type == TYPE_CALLABLE or arg_name.contains("ground") or arg_name.contains("height"):
		inst.call(method_name, Callable(self, "get_ground_height"))
	elif arg_type == TYPE_OBJECT and (arg_name.contains("parent") or arg_name.contains("root")):
		inst.call(method_name, parent_node)
	else:
		inst.call(method_name)


func _get_method_args(obj: Object, method_name: String) -> Array:
	for info: Dictionary in obj.get_method_list():
		if str(info.get("name", "")) == method_name:
			return info.get("args", []) as Array
	return []


func _assign_subsystem_ref(node_name: String, inst: Node) -> void:
	match node_name:
		"V5HarareLighting":
			lighting_node = inst
		"V5CBDUrbanGround":
			urban_ground_node = inst
		"V5CBDRoads":
			roads_node = inst
		"V5CBDTraffic":
			traffic_node = inst
		"V5CBDArchitecture":
			architecture_node = inst
		"V5CBDStreetscape":
			streetscape_node = inst
		"V5CBDEnterableBuildings":
			enterables_node = inst
		"V5CBDPedestrians":
			pedestrians_node = inst


# ---------------------------------------------------------------------------
# All 15 Real Harare CBD Landmarks (.glb via ResourceLoader or GLTFDocument)
# ---------------------------------------------------------------------------

func _load_cbd_landmarks() -> void:
	_loaded_landmarks.clear()
	_missing_landmarks.clear()

	for lm: Dictionary in CBD_LANDMARKS:
		var lid: String = str(lm["id"])
		var glb_name: String = str(lm["glb"])
		var pos: Vector3 = lm["pos"] as Vector3
		var yaw_deg: float = float(lm.get("yaw_deg", 0.0))
		var enterable_id: String = str(lm.get("enterable_id", ""))

		var glb_path: String = _find_glb_path(glb_name)
		if glb_path == "":
			_missing_landmarks.append(lid + ":" + glb_name)
			continue

		var inst: Node3D = _load_glb_node(glb_path)
		if inst == null:
			_missing_landmarks.append(lid + ":load_failed")
			continue

		inst.name = lid
		var gy: float = get_ground_height(pos.x, pos.z)
		inst.position = Vector3(pos.x, gy, pos.z)
		inst.rotation_degrees.y = yaw_deg
		landmarks_root.add_child(inst)

		# Ensure exterior StaticBody3D collision on non-enterable landmarks that lack one.
		# Enterable buildings already have doorway-cutout perimeter StaticBody3D hulls
		# managed by V5CBDEnterableBuildings.
		if enterable_id.is_empty() and not _has_static_body(inst):
			_attach_exterior_collider(inst)

		_loaded_landmarks[lid] = inst


func _find_glb_path(glb_name: String) -> String:
	for dir_path: String in LANDMARK_DIR_CANDIDATES:
		var candidate: String = dir_path.path_join(glb_name)
		if ResourceLoader.exists(candidate) or FileAccess.file_exists(candidate):
			return candidate
	return ""


func _load_glb_node(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D

	var abs_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err: Error = doc.append_from_file(abs_path, state)
		if err == OK:
			var scene_node: Node = doc.generate_scene(state)
			if scene_node is Node3D:
				return scene_node as Node3D
	return null


func _has_static_body(root_node: Node) -> bool:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is StaticBody3D:
			return true
		for ch: Node in cur.get_children():
			stack.append(ch)
	return false


func _attach_exterior_collider(landmark_node: Node3D) -> void:
	var combined_aabb := AABB()
	var has_bounds: bool = false
	var stack: Array[Node] = [landmark_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var aabb: AABB = mi.get_aabb()
				if not has_bounds:
					combined_aabb = aabb
					has_bounds = true
				else:
					combined_aabb = combined_aabb.merge(aabb)
		for ch: Node in cur.get_children():
			stack.append(ch)

	if not has_bounds or combined_aabb.size.length() < 0.5:
		return

	var body := StaticBody3D.new()
	body.name = landmark_node.name + "_ExteriorCollider"
	body.collision_layer = 1
	body.collision_mask = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(
		maxf(combined_aabb.size.x, 2.0),
		maxf(combined_aabb.size.y, 2.0),
		maxf(combined_aabb.size.z, 2.0)
	)
	col.shape = box
	col.position = combined_aabb.get_center()
	body.add_child(col)
	landmark_node.add_child(body)


# ---------------------------------------------------------------------------
# Freya + V5AnimationDriver
# ---------------------------------------------------------------------------

func _setup_freya_with_driver() -> String:
	var driver_path: String = ""
	for cand: String in ANIM_DRIVER_CANDIDATES:
		if ResourceLoader.exists(cand) or FileAccess.file_exists(cand):
			var script_res: Resource = load(cand)
			if script_res != null:
				var drv: Node = _instantiate_resource(script_res)
				if drv != null:
					drv.name = "V5AnimationDriver"
					actors_root.add_child(drv)
					animation_driver = drv
					driver_path = cand
					break

	var freya_path: String = ""
	for fcand: String in FREYA_GLB_CANDIDATES:
		if ResourceLoader.exists(fcand) or FileAccess.file_exists(fcand):
			freya_path = fcand
			break

	if is_instance_valid(animation_driver):
		if animation_driver is Node3D:
			var gy: float = get_ground_height(freya_spawn_pos.x, freya_spawn_pos.z)
			(animation_driver as Node3D).position = Vector3(freya_spawn_pos.x, gy, freya_spawn_pos.z)
			freya_node = animation_driver as Node3D
		if animation_driver.has_method("load_character"):
			animation_driver.call("load_character", "freya")
		elif animation_driver.has_method("set_character"):
			animation_driver.call("set_character", "freya")

	if _find_first_skeleton(actors_root) == null and freya_path != "":
		var raw_freya: Node3D = _load_glb_node(freya_path)
		if raw_freya != null:
			raw_freya.name = "Freya"
			var gy2: float = get_ground_height(freya_spawn_pos.x, freya_spawn_pos.z)
			raw_freya.position = Vector3(freya_spawn_pos.x, gy2, freya_spawn_pos.z)
			actors_root.add_child(raw_freya)
			freya_node = raw_freya
			if is_instance_valid(animation_driver) and animation_driver.has_method("bind_character"):
				animation_driver.call("bind_character", raw_freya)

	return driver_path if driver_path != "" else freya_path


# ---------------------------------------------------------------------------
# Playable Mission 01: "Samora Machel Drop"
# ---------------------------------------------------------------------------

func _setup_mission_01() -> String:
	for cand: String in MISSION_01_CANDIDATES:
		if not ResourceLoader.exists(cand) and not FileAccess.file_exists(cand):
			continue
		var res: Resource = load(cand)
		if res == null:
			continue
		var inst: Node = _instantiate_resource(res)
		if inst == null:
			continue
		inst.name = "V5Mission01CBD"
		if inst.get("auto_start") != null:
			inst.set("auto_start", false)
		mission_root.add_child(inst)
		mission_01_node = inst

		var anchors: Dictionary = {
			"rbz_spawn": freya_spawn_pos,
			"joina_entrance": Vector3(-517.37, 0.0, 245.0),
			"joina_concourse": Vector3(-517.37, 0.25, 267.18),
			"extraction": Vector3(31.79, 0.0, 10.0),
		}
		if is_instance_valid(enterables_node) and enterables_node.has_method("get_building_info"):
			var jinfo: Dictionary = enterables_node.call("get_building_info", "joina_city_mall")
			if not jinfo.is_empty():
				if jinfo.has("world_pos") and jinfo["world_pos"] is Vector3:
					anchors["joina_concourse"] = (jinfo["world_pos"] as Vector3) + Vector3(0.0, 0.25, 0.0)
				if jinfo.has("door_world_pos") and jinfo["door_world_pos"] is Vector3:
					anchors["joina_entrance"] = jinfo["door_world_pos"] as Vector3

		if inst.has_method("setup"):
			inst.call("setup", freya_node, Callable(self, "get_ground_height"), anchors)
		return cand
	return "not_found"


func _find_first_skeleton(root_node: Node) -> Skeleton3D:
	if root_node == null:
		return null
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Skeleton3D:
			return cur as Skeleton3D
		for ch: Node in cur.get_children():
			stack.append(ch)
	return null


# ---------------------------------------------------------------------------
# Fallbacks (only used if V5HarareLighting or V5CBDUrbanGround is absent)
# ---------------------------------------------------------------------------

func _setup_highveld_lighting_fallback() -> void:
	if lighting_root.get_child_count() > 0:
		return
	var sun := DirectionalLight3D.new()
	sun.name = "HighveldSunFallback"
	sun.rotation_degrees = Vector3(-42.0, -48.0, 0.0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	lighting_root.add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.42, 0.80)
	sky_mat.sky_horizon_color = Color(0.76, 0.83, 0.90)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_density = 0.00016

	var we := WorldEnvironment.new()
	we.name = "HighveldEnvironmentFallback"
	we.environment = env
	lighting_root.add_child(we)


func _build_urban_concrete_fallback() -> void:
	var body := StaticBody3D.new()
	body.name = "CBDConcreteBase"
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2400.0, 2400.0)
	mi.mesh = plane
	mi.position = Vector3(0.0, -0.02, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.29, 0.30)
	mat.roughness = 0.92
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var shape := WorldBoundaryShape3D.new()
	shape.plane = Plane(Vector3.UP, 0.0)
	col.shape = shape
	body.add_child(col)
	ground_root.add_child(body)


func _instantiate_resource(res: Resource) -> Node:
	if res is PackedScene:
		return (res as PackedScene).instantiate()
	if res is Script:
		var obj: Variant = (res as Script).new()
		if obj is Node:
			return obj as Node
	return null


func _get_or_create_node3d(node_name: String) -> Node3D:
	var existing: Node = get_node_or_null(node_name)
	if existing is Node3D:
		return existing as Node3D
	var n := Node3D.new()
	n.name = node_name
	add_child(n)
	return n

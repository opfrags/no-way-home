class_name V5CBDShowcaseLoader
extends Node3D
## =============================================================================
## No Way Home (V5) â€” Harare CBD Full Showcase & Integration Loader (Subagent 9)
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
##   - V5Mission01CBD ("Mission 01: Samora Machel Drop" playable 3-stage mission"½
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
		"iaw_deg": 0.0,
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
	[˜ÈÜÙ]\Ùœ™^XWÝÚ]Ùš]™\Š
HOˆÝš[™Î‚‚]˜\ˆš]™\—Ü]ˆÝš[™ÈHˆ‚‚Y›ÜˆØ[™ˆÝš[™È[ˆS’SWÑ’U‘T—ÐÐS‘QUTÎ‚‚BZYˆ™\ÛÝ\˜ÙSØY\‹™^\ÝÊØ[™
HÜˆš[PXØÙ\ÜË™š[WÙ^\ÝÊØ[™
N‚‚BB]˜\ˆØÜš\Ü™\Îˆ™\ÛÝ\˜ÙHHØY
Ø[™
B‚BBZYˆØÜš\Ü™\ÈOH[‚‚BBB]˜\ˆŽˆ›ÙHHÚ[œÝ[X]WÜ™\ÛÝ\˜ÙJØÜš\Ü™\ÊB‚BBBZYˆˆOH[‚‚BBBBY‹›˜[YHH•P[š[X][Û‘š]™\ˆ‚‚BBBBXXÝÜœ×Ü›ÛÝ˜YØÚ[
ŠB‚BBBBX[š[X][Û—Ùš]™\ˆH‚‚BBBBYš]™\—Ü]HØ[™‚BBBBXœ™XZÂ‚‚]˜\ˆœ™^XWÜ]ˆÝš[™ÈHˆ‚‚Y›Üˆ˜Ø[™ˆÝš[™È[ˆ”‘VPWÑÓ—ÐÐS‘QUTÎ‚‚BZYˆ™\ÛÝ\˜ÙSØY\‹™^\ÝÊ˜Ø[™
HÜˆš[PXØÙ\ÜË™š[WÙ^\ÝÊ˜Ø[™
N‚‚BBYœ™^XWÜ]H˜Ø[™‚BBXœ™XZÂ‚‚ZYˆ\×Ú[œÝ[˜ÙWÝ˜[Y
[š[X][Û—Ùš]™\ŠN‚‚BZYˆ[š[X][Û—Ùš]™\ˆ\È›ÙLÑ‚‚BB]˜\ˆÞNˆ›Ø]HÙ]ÙÜ›Ý[™ÚZYÚ
œ™^XWÜÜ]Û—ÜÜËžœ™^XWÜÜ]Û—ÜÜËžŠB‚BBJ[š[X][Û—Ùš]™\ˆ\È›ÙLÑ
KœÜÚ][ÛˆH™XÝÜŒÊœ™^XWÜÜ]Û—ÜÜËžÞKœ™^XWÜÜ]Û—ÜÜËžŠB‚BBYœ™^XWÛ›ÙHH[š[X][Û—Ùš]™\ˆ\È›ÙLÑ‚BZYˆ[š[X][Û—Ùš]™\‹š\×ÛY]Ù
›ØYØÚ\˜XÝ\ˆŠN‚‚BBX[š[X][Û—Ùš]™\‹˜Ø[
›ØYØÚ\˜XÝ\ˆ‹™œ™^XHŠB‚BY[Yˆ[š[X][Û—Ùš]™\‹š\×ÛY]Ù
œÙ]ØÚ\˜XÝ\ˆŠN‚‚BBX[š[X][Û—Ùš]™\‹˜Ø[
œÙ]ØÚ\˜XÝ\ˆ‹™œ™^XHŠB‚‚ZYˆÙš[™Ùš\œÝÜÚÙ[]ÛŠXÝÜœ×Ü›ÛÝ
HOH[[™œ™^XWÜ]OHˆŽ‚‚B]˜\ˆ˜]×Ùœ™^XNˆ›ÙLÑHÛØYÙÛ—Û›ÙJœ™^XWÜ]
B‚BZYˆ˜]×Ùœ™^XHOH[‚‚BB\˜]×Ùœ™^XK›˜[YHH‘œ™^XH‚‚BB]˜\ˆÞLŽˆ›Ø]HÙ]ÙÜ›Ý[™ÚZYÚ
œ™^XWÜÜ]Û—ÜÜËžœ™^XWÜÜ]Û—ÜÜËžŠB‚BB\˜]×Ùœ™^XKœÜÚ][ÛˆH™XÝÜŒÊœ™^XWÜÜ]Û—ÜÜËžÞL‹œ™^XWÜÜ]Û—ÜÜËžŠB‚BBXXÝÜœ×Ü›ÛÝ˜YØÚ[
˜]×Ùœ™^XJB‚BBYœ™^XWÛ›ÙHH˜]×Ùœ™^XB‚BBZYˆ\×Ú[œÝ[˜ÙWÝ˜[Y
[š[X][Û—Ùš]™\ŠH[™[š[X][Û—Ùš]™\‹š\×ÛY]Ù
˜š[™ØÚ\˜XÝ\ˆŠN‚‚BBBX[š[X][Û—Ùš]™\‹˜Ø[
˜š[™ØÚ\˜XÝ\ˆ‹˜]×Ùœ™^XJB‚‚\™]\›ˆš]™\—Ü]Yˆš]™\—Ü]OHˆˆ[ÙHœ™^XWÜ]‚‚ˆÈKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKBˆÈ^XX›HZ\ÜÚ[ÛˆNˆ”Ø[[Ü˜HXXÚ[›Ü‚ˆÈKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKB‚™[˜ÈÜÙ]\ÛZ\ÜÚ[Û—ÌJ
HOˆÝš[™Î‚‚Y›ÜˆØ[™ˆÝš[™È[ˆRTÔÒSÓ—ÌWÐÐS‘QUTÎ‚‚BZYˆ›Ý™\ÛÝ\˜ÙSØY\‹™^\ÝÊØ[™
H[™›Ýš[PXØÙ\ÜË™š[WÙ^\ÝÊØ[™
N‚‚BBXÛÛ[YB‚B]˜\ˆ™\Îˆ™\ÛÝ\˜ÙHHØY
Ø[™
B‚BZYˆ™\ÈOH[‚‚BBXÛÛ[YB‚B]˜\ˆ[œÝˆ›ÙHHÚ[œÝ[X]WÜ™\ÛÝ\˜ÙJ™\ÊB‚BZYˆ[œÝOH[‚‚BBXÛÛ[YB‚BZ[œÝ›˜[YHH•SZ\ÜÚ[ÛŒPÐ‘‚BZYˆ[œÝ™Ù]
˜]]×ÜÝ\ŠHOH[‚‚BBZ[œÝœÙ]
˜]]×ÜÝ\‹˜[ÙJB‚B[Z\ÜÚ[Û—Ü›ÛÝ˜YØÚ[
[œÝ
B‚B[Z\ÜÚ[Û—ÌWÛ›ÙHH[œÝ‚‚B]˜\ˆ[˜ÚÜœÎˆXÝ[Û˜\žHHÂ‚BBHœ˜ž—ÜÜ]ÛˆŽˆœ™^XWÜÜ]Û—ÜÜË‚BBHš›Ú[˜WÙ[˜[˜ÙHŽˆ™XÝÜŒÊMLMËŒÍËŒKŒ
K‚BBHš›Ú[˜WØÛÛ˜ÛÝ\œÙHŽˆ™XÝÜŒÊMLMËŒÍËŒKËŒN
K‚BBH™^˜XÝ[ÛˆŽˆ™XÝÜŒÊÌKÎKŒLŒ
K‚B_B‚BZYˆ\×Ú[œÝ[˜ÙWÝ˜[Y
[\˜X›\×Û›ÙJH[™[\˜X›\×Û›ÙKš\×ÛY]Ù
™Ù]ØZ[[™×Ú[™›ÈŠN‚‚BB]˜\ˆš[™›ÎˆXÝ[Û˜\žHH[\˜X›\×Û›ÙK˜Ø[
™Ù]ØZ[[™×Ú[™›È‹š›Ú[˜WØÚ]WÛX[ŠB‚BBZYˆ›Ýš[™›Ëš\×Ù[\J
N‚‚BBBZYˆš[™›Ëš\ÊÛÜ›ÜÜÈŠH[™š[™›ÖÈÛÜ›ÜÜÈ—H\È™XÝÜŒÎ‚‚BBBBX[˜ÚÜœÖÈš›Ú[˜WØÛÛ˜ÛÝ\œÙH—HH
š[™›ÖÈÛÜ›ÜÜÈ—H\È™XÝÜŒÊH
È™XÝÜŒÊŒŒKŒ
B‚BBBZYˆš[™›Ëš\Ê™ÛÜ—ÝÛÜ›ÜÜÈŠH[™š[™›ÖÈ™ÛÜ—ÝÛÜ›ÜÜÈ—H\È™XÝÜŒÎ‚‚BBBBX[˜ÚÜœÖÈš›Ú[˜WÙ[˜[˜ÙH—HHš[™›ÖÈ™ÛÜ—ÝÛÜ›ÜÜÈ—H\È™XÝÜŒÂ‚‚BZYˆ[œÝš\×ÛY]Ù
œÙ]\ŠN‚‚BBZ[œÝ˜Ø[
œÙ]\‹œ™^XWÛ›ÙKØ[X›JÙ[‹™Ù]ÙÜ›Ý[™ÚZYÚŠK[˜ÚÜœÊB‚B\™]\›ˆØ[™‚\™]\›ˆ››ÝÙ›Ý[™‚‚‚™[˜ÈÙš[™Ùš\œÝÜÚÙ[]ÛŠ›ÛÝÛ›ÙNˆ›ÙJHOˆÚÙ[]ÛŒÑ‚‚ZYˆ›ÛÝÛ›ÙHOH[‚‚B\™]\›ˆ[‚]˜\ˆÝXÚÎˆ\œ˜^VÓ›ÙWHHÜ›ÛÝÛ›ÙWB‚]Ú[H›ÝÝXÚËš\×Ù[\J
N‚‚B]˜\ˆÝ\Žˆ›ÙHHÝXÚËœÜØ˜XÚÊ
B‚BZYˆÝ\ˆ\ÈÚÙ[]ÛŒÑ‚‚BB\™]\›ˆÝ\ˆ\ÈÚÙ[]ÛŒÑ‚BY›ÜˆÚˆ›ÙH[ˆÝ\‹™Ù]ØÚ[™[Š
N‚‚BB\ÝXÚË˜\[™
Ú
B‚\™]\›ˆ[‚‚ˆÈKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKBˆÈ˜[˜XÚÜÈ
Û›H\ÙYYˆR\˜\™SYÚ[™ÈÜˆPÐ‘\˜˜[‘Ü›Ý[™\ÈXœÙ[
BˆÈKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKB‚™[˜ÈÜÙ]\ÚYÚ™[ÛYÚ[™×Ù˜[˜XÚÊ
HOˆ›ÚY‚‚ZYˆYÚ[™×Ü›ÛÝ™Ù]ØÚ[ØÛÝ[

Hˆ‚‚B\™]\›‚‚]˜\ˆÝ[ˆH\™XÝ[Û˜[YÚÑ›™]Ê
B‚\Ý[‹›˜[YHH’YÚ™[Ý[‘˜[˜XÚÈ‚‚\Ý[‹œ›Ý][Û—ÙYÜ™Y\ÈH™XÝÜŒÊM‹ŒMŒŒ
B‚\Ý[‹›YÚÙ[™\™ÞHHKB‚\Ý[‹›YÚØÛÛÜˆHÛÛÜŠKŒŽMŽ
B‚\Ý[‹œÚYÝ×Ù[˜X›YHYB‚[YÚ[™×Ü›ÛÝ˜YØÚ[
Ý[ŠB‚‚]˜\ˆÚÞWÛX]H›ØÙY\˜[ÚÞSX]\šX[›™]Ê
B‚\ÚÞWÛX]œÚÞWÝÜØÛÛÜˆHÛÛÜŠŒM‹‹Ž
B‚\ÚÞWÛX]œÚÞWÚÜš^›Û—ØÛÛÜˆHÛÛÜŠÍ‹ŽËŽL
B‚]˜\ˆÚÞHHÚÞK›™]Ê
B‚\ÚÞKœÚÞWÛX]\šX[HÚÞWÛX]‚‚]˜\ˆ[ˆH[š\›Û›Y[›™]Ê
B‚Y[‹˜˜XÚÙÜ›Ý[™Û[ÙHH[š\›Û›Y[‘×ÔÒÖB‚Y[‹œÚÞHHÚÞB‚Y[‹Û™[X\Û[ÙHH[š\›Û›Y[•Ó‘WÓPTT—ÐPÑTÂ‚Y[‹˜[XšY[ÛYÚÜÛÝ\˜ÙHH[š\›Û›Y[SP’QS•ÔÓÕTÑWÔÒÖB‚Y[‹œ™Y›XÝYÛYÚÜÛÝ\˜ÙHH[š\›Û›Y[”‘Q“PÕSÓ—ÔÓÕTÑWÔÒÖB‚Y[‹œÜØ[×Ù[˜X›YHYB‚Y[‹™›Ù×Ù[˜X›YHYB‚Y[‹™›Ù×Ù[œÚ]HHŒM‚‚‚]˜\ˆÙHHÛÜ›[š\›Û›Y[›™]Ê
B‚]ÙK›˜[YHH’YÚ™[[š\›Û›Y[˜[˜XÚÈ‚‚]ÙK™[š\›Û›Y[H[‚‚[YÚ[™×Ü›ÛÝ˜YØÚ[
ÙJB‚‚™[˜ÈØZ[Ý\˜˜[—ØÛÛ˜Ü™]WÙ˜[˜XÚÊ
HOˆ›ÚY‚‚]˜\ˆ›ÙHHÝ]XÐ›ÙLÑ›™]Ê
B‚X›ÙK›˜[YHHÐ‘ÛÛ˜Ü™]P˜\ÙH‚‚]˜\ˆZHHY\Ú[œÝ[˜ÙLÑ›™]Ê
B‚]˜\ˆ[™HH[™SY\Ú›™]Ê
B‚\[™KœÚ^™HH™XÝÜŒŠŒŒ
B‚[ZK›Y\ÚH[™B‚[ZKœÜÚ][ÛˆH™XÝÜŒÊŒLŒ‹Œ
B‚]˜\ˆX]HÝ[™\™X]\šX[Ñ›™]Ê
B‚[X]˜[™Y×ØÛÛÜˆHÛÛÜŠŒŽŒŽKŒÌ
B‚[X]œ›ÝYÚ™\ÜÈHŽL‚‚[ZK›X]\šX[ÛÝ™\œšYHHX]‚X›ÙK˜YØÚ[
ZJB‚‚]˜\ˆÛÛHÛÛ\Ú[Û”Ú\LÑ›™]Ê
B‚]˜\ˆÚ\HHÛÜ››Ý[™\žTÚ\LÑ›™]Ê
B‚\Ú\Kœ[™HH[™J™XÝÜŒË•TŒ
B‚XÛÛœÚ\HHÚ\B‚X›ÙK˜YØÚ[
ÛÛ
B‚YÜ›Ý[™Ü›ÛÝ˜YØÚ[
›ÙJB‚‚™[˜ÈÚ[œÝ[X]WÜ™\ÛÝ\˜ÙJ™\Îˆ™\ÛÝ\˜ÙJHOˆ›ÙN‚‚ZYˆ™\È\ÈXÚÙYØÙ[™N‚‚B\™]\›ˆ
™\È\ÈXÚÙYØÙ[™JKš[œÝ[X]J
B‚ZYˆ™\È\ÈØÜš\‚‚B]˜\ˆØšŽˆ˜\šX[H
™\È\ÈØÜš\
K›™]Ê
B‚BZYˆØšˆ\È›ÙN‚‚BB\™]\›ˆØšˆ\È›ÙB‚\™]\›ˆ[‚‚™[˜ÈÙÙ]ÛÜ—ØÜ™X]WÛ›ÙLÙ
›ÙWÛ˜[YNˆÝš[™ÊHOˆ›ÙLÑ‚‚]˜\ˆ^\Ý[™Îˆ›ÙHHÙ]Û›ÙWÛÜ—Û[
›ÙWÛ˜[YJB‚ZYˆ^\Ý[™È\È›ÙLÑ‚‚B\™]\›ˆ^\Ý[™È\È›ÙLÑ‚]˜\ˆˆH›ÙLÑ›™]Ê
B‚[‹›˜[YHH›ÙWÛ˜[YB‚XYØÚ[
ŠB‚\™]\›ˆ‚
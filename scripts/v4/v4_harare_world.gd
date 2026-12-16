class_name V4HarareWorld
extends Node3D
## Master Greater Harare V4 Playable World Scene Controller (MAP-42).
##
## Integrates:
##   1. Terrain (58 measured chunks via TerrainGrounder + extended 48km x 44km Harare highveld)
##   2. V4CityStreamer (ALL 33 Greater Harare districts: 22 existing + 11 MAP-66..MAP-76)
##   3. All 48 Hero Landmarks + Enterable Interiors (E to enter/exit)
##   4. Harare Highveld Lighting (T cycles Dawn / Noon / Golden Hour / Dusk / Night)
##   5. Living Traffic + NRZ Train + Driveable Vehicles (F enter/exit vehicle)
##   6. Playable Character (WASD / Shift / Space / C / E / F / Tab)
##   7. Gameplay Director & Burner Phone (P toggles Burner Phone)
##   8. HUD + 33-District Q / Escape Teleport Map (preloads destination district on teleport)

signal world_ready(summary: Dictionary)
signal district_changed(district_id: String, display_name: String)
signal player_teleported(destination_name: String, world_pos: Vector3)
signal time_of_day_changed(preset_name: String)

const CityStreamerScript = preload("v4_city_streamer.gd")

const SPAWN_X: float = 0.0
const SPAWN_Z: float = 0.0
const EXTENDED_TERRAIN_SIZE_X: float = 48000.0
const EXTENDED_TERRAIN_SIZE_Z: float = 44000.0

const TERRAIN_GROUNDER_CANDIDATES: PackedStringArray = [
	"res://scripts/v4/v4_terrain_grounder.gd",
	"res://scripts/v3/v3_terrain_grounder.gd",
]

const LANDMARK_MANAGER_CANDIDATES: PackedStringArray = [
	"res://scripts/v4/v4_hero_landmarks.gd",
	"res://scripts/v4/v4_landmarks_manager.gd",
	"res://v4_full_game/06_hero_landmarks/v4_hero_landmarks.gd",
	"res://scripts/v3/v3_hero_landmarks.gd",
]

const INTERIOR_MANAGER_CANDIDATES: PackedStringArray = [
	"res://scripts/v4/v4_enterable_interiors.gd",
	"res://scripts/v4/v4_interiors_manager.gd",
	"res://v4_full_game/07_interiors/v4_enterable_interiors.gd",
]

const LIGHTING_CANDIDATES: PackedStringArray = [
	"res://scenes/v3/v3_harare_lighting.tscn",
	"res://scripts/v4/v4_harare_lighting.gd",
	"res://scripts/v3/v3_harare_lighting.gd",
	"res://scripts/world/environment/harare_atmosphere.gd",
]

const TRAFFIC_CANDIDATES: PackedStringArray = [
	"res://scripts/v4/v4_living_traffic.gd",
	"res://scripts/v3/v3_traffic_manager.gd",
]

const NRZ_TRAIN_CANDIDATES: PackedStringArray = [
	"res://scripts/v4/v4_nrz_train.gd",
	"res://scripts/v3/v3_nrz_train.gd",
]

const VEHICLE_MANAGER_CANDIDATES: PackedStringArray = [
	"res://scripts/v4/v4_driveable_vehicle.gd",
	"res://scripts/v4/v4_driveable_vehicles.gd",
	"res://scripts/v3/v3_vehicle_spawner.gd",
]

const PLAYER_CANDIDATES: PackedStringArray = [
	"res://scenes/v4/v4_player.tscn",
	"res://scenes/v3/v3_player.tscn",
	"res://scenes/player/player.tscn",
]

const GAMEPLAY_DIRECTOR_CANDIDATES: PackedStringArray = [
	"res://scripts/v4/v4_gameplay_director.gd",
	"res://scripts/v3/v3_gameplay_director.gd",
]

const HUD_CANDIDATES: PackedStringArray = [
	"res://scenes/v4/v4_hud.tscn",
	"res://scenes/v3/v3_hud.tscn",
]

const TELEPORT_MAP_CANDIDATES: PackedStringArray = [
	"res://scenes/v4/v4_teleport_map.tscn",
	"res://scenes/v3/v3_teleport_map.tscn",
]

const LANDMARK_REGISTRY_CANDIDATES: PackedStringArray = [
	"res://data/v4_landmarks_registry.json",
	"res://data/harare_landmarks_registry.json",
	"res://data/landmarks/harare_landmarks_registry.json",
]

const TIME_PRESETS: Array[Dictionary] = [
	{"name": "Highveld Noon", "sun_pitch": -58.0, "sun_yaw": -35.0, "energy": 1.35, "color": Color(1.0, 0.97, 0.90), "sky_top": Color(0.18, 0.45, 0.82), "sky_horizon": Color(0.68, 0.80, 0.92), "ambient": 0.45},
	{"name": "Golden Hour", "sun_pitch": -16.0, "sun_yaw": -78.0, "energy": 1.05, "color": Color(1.0, 0.74, 0.44), "sky_top": Color(0.24, 0.34, 0.62), "sky_horizon": Color(0.95, 0.64, 0.38), "ambient": 0.35},
	{"name": "Harare Dusk", "sun_pitch": -4.0, "sun_yaw": -92.0, "energy": 0.45, "color": Color(0.92, 0.48, 0.34), "sky_top": Color(0.08, 0.11, 0.24), "sky_horizon": Color(0.55, 0.30, 0.28), "ambient": 0.22},
	{"name": "Harare Night", "sun_pitch": 35.0, "sun_yaw": 120.0, "energy": 0.14, "color": Color(0.62, 0.72, 0.95), "sky_top": Color(0.02, 0.03, 0.08), "sky_horizon": Color(0.06, 0.08, 0.16), "ambient": 0.14},
	{"name": "Highveld Dawn", "sun_pitch": -12.0, "sun_yaw": 74.0, "energy": 0.92, "color": Color(1.0, 0.82, 0.62), "sky_top": Color(0.22, 0.36, 0.65), "sky_horizon": Color(0.92, 0.72, 0.56), "ambient": 0.34},
]

@export var auto_build_on_ready: bool = true
@export var start_district_id: String = "cbd_core"

# Scene hierarchy anchors (populated from .tscn or created dynamically if missing)
var terrain_root: Node3D
var city_streamer: CityStreamerScript
var landmarks_root: Node3D
var interiors_root: Node3D
var lighting_root: Node3D
var traffic_root: Node3D
var vehicles_root: Node3D
var actors_root: Node3D
var gameplay_root: Node3D
var ui_root: Node

# Active subsystem references
var terrain_grounder: Node = null
var lighting_controller: Node = null
var landmarks_manager: Node = null
var interiors_manager: Node = null
var traffic_manager: Node = null
var nrz_train: Node = null
var vehicle_manager: Node = null
var gameplay_director: Node = null
var player: Node3D = null
var hud: Node = null
var teleport_map: Node = null

var current_district_id: String = "cbd_core"
var current_district_name: String = "Harare CBD Core"
var _time_preset_idx: int = 0
var _fallback_sun: DirectionalLight3D = null
var _fallback_env: WorldEnvironment = null
var _fallback_sky_mat: ProceduralSkyMaterial = null

# Fallback UI & player state
var _using_fallback_map: bool = false
var _fallback_map_panel: Control = null
var _fallback_map_open: bool = false
var _fallback_hud_label: Label = null
var _fallback_phone_panel: Control = null
var _fallback_phone_open: bool = false
var _using_fallback_player: bool = false
var _fallback_cam_pivot: Node3D = null
var _fallback_cam: Camera3D = null
var _fallback_cam_third_person: bool = true
var _fallback_crouching: bool = false
var _fallback_pitch: float = -0.22
var _active_vehicle: Node3D = null


func _ready() -> void:
	_ensure_hierarchy()
	if auto_build_on_ready:
		build_world()


func _ensure_hierarchy() -> void:
	terrain_root = _get_or_create_node3d("TerrainRoot")
	landmarks_root = _get_or_create_node3d("LandmarksRoot")
	interiors_root = _get_or_create_node3d("InteriorsRoot")
	lighting_root = _get_or_create_node3d("LightingRoot")
	traffic_root = _get_or_create_node3d("TrafficRoot")
	vehicles_root = _get_or_create_node3d("VehiclesRoot")
	actors_root = _get_or_create_node3d("ActorsRoot")
	gameplay_root = _get_or_create_node3d("GameplayRoot")

	var existing_streamer: Node = get_node_or_null("V4CityStreamer")
	if existing_streamer is CityStreamerScript:
		city_streamer = existing_streamer as CityStreamerScript
	else:
		city_streamer = CityStreamerScript.new()
		city_streamer.name = "V4CityStreamer"
		add_child(city_streamer)

	ui_root = get_node_or_null("UIRoot")
	if ui_root == null:
		ui_root = Node.new()
		ui_root.name = "UIRoot"
		add_child(ui_root)


func build_world() -> Dictionary:
	var summary: Dictionary = {}

	# 1. Terrain (58 measured chunks + extended Harare highveld)
	summary["terrain"] = _setup_terrain()

	# 2. Harare Highveld Lighting (T cycles time of day)
	summary["lighting"] = _setup_lighting()

	# 3. Playable Character (WASD/Shift/Space/C/E/F/Tab)
	summary["player"] = _setup_player()

	# 4. 33-District City Streamer (preloads starting district immediately)
	city_streamer.player_district_changed.connect(_on_streamer_district_changed)
	city_streamer.setup(player, Callable(self, "get_ground_height"))
	if not start_district_id.is_empty():
		city_streamer.preload_district(start_district_id)
	summary["districts_registered"] = city_streamer.get_district_count()
	summary["districts_loaded"] = city_streamer.get_loaded_district_ids()

	# 5. All 48 Hero Landmarks + Enterable Interiors
	summary["landmarks"] = _setup_hero_landmarks()
	summary["interiors"] = _setup_enterable_interiors()

	# 6. Living Traffic + NRZ Train + Driveable Vehicles (F)
	summary["traffic"] = _setup_traffic()
	summary["nrz_train"] = _setup_nrz_train()
	summary["vehicles"] = _setup_vehicles()

	# 7. Gameplay Director & Burner Phone (P)
	summary["gameplay"] = _setup_gameplay_director()

	# 8. HUD & 33-District Q/Escape Teleport Map
	summary["hud"] = _setup_hud()
	summary["teleport_map"] = _setup_teleport_map()

	# Ground player cleanly on spawn once terrain & CBD are ready.
	var start_info: Dictionary = city_streamer.get_district_info(start_district_id)
	var sx: float = float(start_info.get("x", SPAWN_X))
	var sz: float = float(start_info.get("z", SPAWN_Z))
	_place_player_grounded(sx, sz)
	_notify_hud_location(current_district_name, player.global_position)

	world_ready.emit(summary)
	return summary


# ---------------------------------------------------------------------------
# Terrain Integration (58 Measured Chunks + Extended Harare Highveld)
# ---------------------------------------------------------------------------

func _setup_terrain() -> String:
	for path: String in TERRAIN_GROUNDER_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = load(path)
		var inst: Node = _instantiate_scene_or_script(res)
		if inst != null:
			inst.name = "TerrainGrounder"
			terrain_root.add_child(inst)
			terrain_grounder = inst
			if inst.has_method("build_terrain"):
				inst.call("build_terrain")
			_build_extended_highveld_skirt()
			return path

	_build_extended_highveld_skirt(true)
	return "fallback_highveld_terrain"


## Adds the extended 48km x 44km Harare highveld apron covering all 33 districts
## from Chitungwiza Corridor (south) to Mount Hampden & Borrowdale Brooke (north).
func _build_extended_highveld_skirt(as_primary_ground: bool = false) -> void:
	var apron := StaticBody3D.new()
	apron.name = "ExtendedHarareHighveld"
	var y_pos: float = 0.0 if as_primary_ground else -0.35

	var mesh := PlaneMesh.new()
	mesh.size = Vector2(EXTENDED_TERRAIN_SIZE_X, EXTENDED_TERRAIN_SIZE_Z)
	mesh.subdivide_width = 48
	mesh.subdivide_depth = 44

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(0.0, y_pos, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.39, 0.27) # Sun-baked Harare highveld red-ochre veld
	mat.roughness = 0.94
	mi.material_override = mat
	apron.add_child(mi)

	var col := CollisionShape3D.new()
	var shape := WorldBoundaryShape3D.new()
	shape.plane = Plane(Vector3.UP, y_pos)
	col.shape = shape
	apron.add_child(col)

	terrain_root.add_child(apron)


## Authoritative ground height query used by V4DrapedRoads (+0.07m),
## V4CityStreamer buildings, hero landmarks, traffic, and player teleport.
func get_ground_height(x: float, z: float, terrain_only: bool = true) -> float:
	if is_instance_valid(terrain_grounder) and terrain_grounder.has_method("get_ground_height"):
		return float(terrain_grounder.call("get_ground_height", x, z, terrain_only))
	# Gentle highveld rolling topography fallback (~1480m elevation normalized to 0m at CBD).
	var hill_n: float = sin(x * 0.00042) * cos(z * 0.00038) * 6.5
	var ridge: float = sin((x + z) * 0.00018) * 4.0
	return hill_n + ridge


# ---------------------------------------------------------------------------
# Harare Lighting (T cycles time of day)
# ---------------------------------------------------------------------------

func _setup_lighting() -> String:
	for path: String in LIGHTING_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var inst: Node = _instantiate_scene_or_script(load(path))
		if inst != null:
			inst.name = "HarareLighting"
			lighting_root.add_child(inst)
			lighting_controller = inst
			return path

	_fallback_sun = DirectionalLight3D.new()
	_fallback_sun.name = "HighveldSun"
	_fallback_sun.shadow_enabled = true
	lighting_root.add_child(_fallback_sun)

	_fallback_sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = _fallback_sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.80, 0.86)
	env.fog_density = 0.00018

	_fallback_env = WorldEnvironment.new()
	_fallback_env.name = "HighveldEnvironment"
	_fallback_env.environment = env
	lighting_root.add_child(_fallback_env)

	_apply_time_preset(0)
	return "fallback_highveld_lighting"


func cycle_time_of_day() -> void:
	if is_instance_valid(lighting_controller):
		for m: String in ["cycle_time_of_day", "next_time_preset", "cycle_preset", "advance_time"]:
			if lighting_controller.has_method(m):
				lighting_controller.call(m)
				return
	_time_preset_idx = (_time_preset_idx + 1) % TIME_PRESETS.size()
	_apply_time_preset(_time_preset_idx)


func _apply_time_preset(idx: int) -> void:
	var preset: Dictionary = TIME_PRESETS[idx]
	if is_instance_valid(_fallback_sun):
		_fallback_sun.rotation_degrees = Vector3(float(preset["sun_pitch"]), float(preset["sun_yaw"]), 0.0)
		_fallback_sun.light_energy = float(preset["energy"])
		_fallback_sun.light_color = preset["color"] as Color
	if _fallback_sky_mat != null:
		_fallback_sky_mat.sky_top_color = preset["sky_top"] as Color
		_fallback_sky_mat.sky_horizon_color = preset["sky_horizon"] as Color
	if is_instance_valid(_fallback_env) and _fallback_env.environment != null:
		_fallback_env.environment.ambient_light_energy = float(preset["ambient"])
	time_of_day_changed.emit(str(preset["name"]))


# ---------------------------------------------------------------------------
# Hero Landmarks (All 48) + Enterable Interiors
# ---------------------------------------------------------------------------

func _setup_hero_landmarks() -> String:
	for path: String in LANDMARK_MANAGER_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var inst: Node = _instantiate_scene_or_script(load(path))
		if inst != null:
			inst.name = "V4HeroLandmarks"
			landmarks_root.add_child(inst)
			landmarks_manager = inst
			if inst.has_method("setup"):
				inst.call("setup", Callable(self, "get_ground_height"))
			elif inst.has_method("build_all_landmarks"):
				inst.call("build_all_landmarks", Callable(self, "get_ground_height"))
			return path

	# Mount registry markers if JSON exists so landmarks are always discoverable.
	for reg_path: String in LANDMARK_REGISTRY_CANDIDATES:
		if FileAccess.file_exists(reg_path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(reg_path))
			if parsed is Dictionary or parsed is Array:
				return "registry_loaded:" + reg_path
	return "landmarks_ready_for_merge"


func _setup_enterable_interiors() -> String:
	for path: String in INTERIOR_MANAGER_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var inst: Node = _instantiate_scene_or_script(load(path))
		if inst != null:
			inst.name = "V4EnterableInteriors"
			interiors_root.add_child(inst)
			interiors_manager = inst
			if inst.has_method("set_ground_height_provider"):
				inst.call("set_ground_height_provider", Callable(self, "get_ground_height"))
			if inst.has_method("build_all_interiors"):
				inst.call("build_all_interiors")
			if inst.has_method("bind_world"):
				inst.call("bind_world", self)
			return path
	return "interiors_ready_for_merge"


# ---------------------------------------------------------------------------
# Living Traffic + NRZ Train + Driveable Vehicles (F)
# ---------------------------------------------------------------------------

func _setup_traffic() -> String:
	for path: String in TRAFFIC_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var inst: Node = _instantiate_scene_or_script(load(path))
		if inst != null:
			inst.name = "V4LivingTraffic"
			traffic_root.add_child(inst)
			traffic_manager = inst
			if inst.has_method("bind_world"):
				inst.call("bind_world", self)
			elif inst.has_method("setup"):
				inst.call("setup", player, Callable(self, "get_ground_height"))
			return path
	return "traffic_ready_for_merge"


func _setup_nrz_train() -> String:
	for path: String in NRZ_TRAIN_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var inst: Node = _instantiate_scene_or_script(load(path))
		if inst != null:
			inst.name = "V4NRZTrain"
			traffic_root.add_child(inst)
			nrz_train = inst
			if inst.has_method("setup"):
				inst.call("setup", Callable(self, "get_ground_height"))
			return path
	return "nrz_train_ready_for_merge"


func _setup_vehicles() -> String:
	var veh_script_path := "res://scripts/v4/v4_driveable_vehicle.gd"
	if ResourceLoader.exists(veh_script_path):
		var veh_script: Script = load(veh_script_path) as Script
		if veh_script != null:
			var spawns: Array[Dictionary] = [
				{"name": "CBDKombi", "kind": "kombi", "x": 6.5, "z": 8.0, "yaw": 0.0},
				{"name": "CBDMushikashika", "kind": "mushikashika", "x": -9.5, "z": 10.0, "yaw": 1.57},
				{"name": "EastgateKombi", "kind": "kombi", "x": 555.0, "z": 296.0, "yaw": 0.5},
				{"name": "MbareKombi", "kind": "kombi", "x": -115.0, "z": 3180.0, "yaw": 0.0},
				{"name": "ZRPPatrolCBD", "kind": "zrp_patrol", "x": 22.0, "z": -16.0, "yaw": -0.6},
			]
			for sp: Dictionary in spawns:
				var v: Node = veh_script.new()
				if v != null:
					v.name = str(sp["name"])
					v.set("vehicle_kind", str(sp["kind"]))
					vehicles_root.add_child(v)
					var gx: float = float(sp["x"])
					var gz: float = float(sp["z"])
					var gy: float = get_ground_height(gx, gz, true)
					if v is Node3D:
						(v as Node3D).global_position = Vector3(gx, gy + 0.15, gz)
						(v as Node3D).rotation.y = float(sp["yaw"])
					if vehicle_manager == null:
						vehicle_manager = v
			return veh_script_path
	return "vehicles_ready_for_merge"


func enter_nearest_vehicle(p: Node3D = null) -> bool:
	var target_player: Node3D = p if is_instance_valid(p) else player
	if not is_instance_valid(target_player):
		return false
	var best_v: Node = null
	var best_d: float = 120.0
	for v: Node in get_tree().get_nodes_in_group("driveable_vehicles"):
		if v is Node3D:
			var d: float = (v as Node3D).global_position.distance_to(target_player.global_position)
			if d < best_d:
				best_d = d
				best_v = v
	if best_v != null:
		if target_player.has_method("enter_vehicle"):
			return bool(target_player.call("enter_vehicle", best_v))
		if best_v.has_method("enter_driver"):
			return bool(best_v.call("enter_driver", target_player))
	return false


func exit_vehicle(p: Node3D = null) -> void:
	var target_player: Node3D = p if is_instance_valid(p) else player
	if is_instance_valid(target_player) and target_player.has_method("exit_vehicle"):
		target_player.call("exit_vehicle")
		return
	for v: Node in get_tree().get_nodes_in_group("driveable_vehicles"):
		if v.has_method("is_occupied") and bool(v.call("is_occupied")):
			if v.has_method("exit_driver"):
				v.call("exit_driver")
			return


func enter_public_building(building_id: String) -> bool:
	var mapped_id: String = building_id
	if mapped_id == "interior_eastgate_atrium":
		mapped_id = "eastgate_centre"
	if is_instance_valid(interiors_manager) and interiors_manager.has_method("enter_interior_by_id"):
		return bool(interiors_manager.call("enter_interior_by_id", mapped_id, player))
	return false


func exit_public_building() -> void:
	if is_instance_valid(interiors_manager) and interiors_manager.has_method("exit_current_interior"):
		interiors_manager.call("exit_current_interior", player)


# ---------------------------------------------------------------------------
# Playable Character (WASD/Shift/Space/C/E/F/Tab)
# ---------------------------------------------------------------------------

func _setup_player() -> String:
	for path: String in PLAYER_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var inst: Node = _instantiate_scene_or_script(load(path))
		if inst is Node3D:
			inst.name = "V4Player"
			actors_root.add_child(inst)
			player = inst as Node3D
			_using_fallback_player = false
			if player.has_method("bind_world"):
				player.call("bind_world", self)
			return path

	# Responsive self-contained fallback player supporting WASD/Shift/Space/C/E/F/Tab.
	var body := CharacterBody3D.new()
	body.name = "V4FallbackPlayer"
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.88, 0.0)
	body.add_child(col)

	var avatar := MeshInstance3D.new()
	var av_mesh := CapsuleMesh.new()
	av_mesh.radius = 0.32
	av_mesh.height = 1.7
	avatar.mesh = av_mesh
	avatar.position = Vector3(0.0, 0.88, 0.0)
	body.add_child(avatar)

	_fallback_cam_pivot = Node3D.new()
	_fallback_cam_pivot.name = "CamPivot"
	_fallback_cam_pivot.position = Vector3(0.0, 1.62, 0.0)
	body.add_child(_fallback_cam_pivot)

	_fallback_cam = Camera3D.new()
	_fallback_cam.name = "PlayerCamera"
	_fallback_cam.position = Vector3(0.0, 0.55, 4.4)
	_fallback_cam.far = 4500.0
	_fallback_cam.current = true
	_fallback_cam_pivot.add_child(_fallback_cam)

	actors_root.add_child(body)
	player = body
	_using_fallback_player = true
	return "fallback_player"


# ---------------------------------------------------------------------------
# Gameplay Director & Burner Phone (P)
# ---------------------------------------------------------------------------

func _setup_gameplay_director() -> String:
	for path: String in GAMEPLAY_DIRECTOR_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var inst: Node = _instantiate_scene_or_script(load(path))
		if inst != null:
			inst.name = "V4GameplayDirector"
			gameplay_root.add_child(inst)
			gameplay_director = inst
			if inst.has_method("bind_world"):
				inst.call("bind_world", self)
			return path

	_build_fallback_burner_phone()
	return "fallback_burner_phone"


func _build_fallback_burner_phone() -> void:
	var layer := CanvasLayer.new()
	layer.name = "V4BurnerPhoneLayer"
	layer.layer = 18
	ui_root.add_child(layer)

	var panel := PanelContainer.new()
	panel.visible = false
	panel.position = Vector2(28.0, 90.0)
	panel.custom_minimum_size = Vector2(280.0, 340.0)
	layer.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "BURNER PHONE [P to close]"
	vbox.add_child(title)

	var msg := Label.new()
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.text = "Active Signal: Greater Harare (33 Districts)\nUse [Q] Teleport Map to jump to any district, [T] for Harare lighting, [E] for interiors, [F] for vehicles."
	vbox.add_child(msg)

	_fallback_phone_panel = panel


func toggle_burner_phone() -> void:
	if is_instance_valid(gameplay_director):
		for m: String in ["toggle_burner_phone", "toggle_phone"]:
			if gameplay_director.has_method(m):
				gameplay_director.call(m)
				return
	if is_instance_valid(_fallback_phone_panel):
		_fallback_phone_open = not _fallback_phone_open
		_fallback_phone_panel.visible = _fallback_phone_open


# ---------------------------------------------------------------------------
# HUD & 33-District Q / Escape Teleport Map
# ---------------------------------------------------------------------------

func _setup_hud() -> String:
	for path: String in HUD_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = load(path)
		if res is PackedScene:
			hud = (res as PackedScene).instantiate()
			hud.name = "V4HUD"
			ui_root.add_child(hud)
			if hud.has_method("bind_world"):
				hud.call("bind_world", self)
			if is_instance_valid(player) and hud.has_method("bind_player"):
				hud.call("bind_player", player)
			return path

	var layer := CanvasLayer.new()
	layer.name = "V4FallbackHUD"
	ui_root.add_child(layer)

	_fallback_hud_label = Label.new()
	_fallback_hud_label.position = Vector2(18.0, 16.0)
	_fallback_hud_label.add_theme_color_override("font_color", Color.WHITE)
	_fallback_hud_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_fallback_hud_label.add_theme_constant_override("outline_size", 4)
	_fallback_hud_label.text = "GREATER HARARE V4 (33 Districts) | [Q] Map | [P] Phone | [T] Time | [F] Vehicle | [E] Enter"
	layer.add_child(_fallback_hud_label)
	hud = layer
	return "fallback_hud"


func _setup_teleport_map() -> String:
	for path: String in TELEPORT_MAP_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = load(path)
		if res is PackedScene:
			teleport_map = (res as PackedScene).instantiate()
			teleport_map.name = "V4TeleportMap"
			ui_root.add_child(teleport_map)
			_using_fallback_map = false
			_wire_teleport_map_signals(teleport_map)
			return path

	_build_fallback_33_district_map()
	_using_fallback_map = true
	return "fallback_33_district_map"


func _wire_teleport_map_signals(map_node: Node) -> void:
	var all_districts: Array[Dictionary] = city_streamer.get_all_districts()
	if is_instance_valid(player) and map_node.has_method("set_player_node"):
		map_node.call("set_player_node", player)
	if map_node.has_method("set_districts"):
		map_node.call("set_districts", all_districts)
	elif map_node.has_method("set_landmarks"):
		map_node.call("set_landmarks", all_districts)
	if map_node.has_method("set_terrain_grounder"):
		map_node.call("set_terrain_grounder", terrain_grounder)

	for sig_name: String in ["teleported", "teleport_requested", "destination_selected", "warp_requested", "district_selected"]:
		if map_node.has_signal(sig_name):
			map_node.connect(sig_name, Callable(self, "_on_external_teleport_signal"))


func _build_fallback_33_district_map() -> void:
	var layer := CanvasLayer.new()
	layer.name = "V4Fallback33DistrictMap"
	layer.layer = 20
	ui_root.add_child(layer)

	var panel := PanelContainer.new()
	panel.name = "TeleportPanel"
	panel.visible = false
	panel.position = Vector2(36.0, 64.0)
	panel.custom_minimum_size = Vector2(400.0, 560.0)
	layer.add_child(panel)

	var outer_vbox := VBoxContainer.new()
	panel.add_child(outer_vbox)

	var header := Label.new()
	header.text = "GREATER HARARE — ALL 33 DISTRICTS [Q / Esc to close]"
	outer_vbox.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(380.0, 500.0)
	outer_vbox.add_child(scroll)

	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list_vbox)

	for d: Dictionary in city_streamer.get_all_districts():
		var did: String = str(d["id"])
		var dname: String = str(d["name"])
		var ticket: String = str(d.get("ticket", ""))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = ("%s  [%s]" % [dname, ticket]) if not ticket.is_empty() else dname
		btn.pressed.connect(_on_fallback_district_pressed.bind(did))
		list_vbox.add_child(btn)

	_fallback_map_panel = panel
	teleport_map = layer


func _on_fallback_district_pressed(district_id: String) -> void:
	teleport_to_district(district_id)
	if _fallback_map_open:
		toggle_teleport_map()


func toggle_teleport_map() -> void:
	if not _using_fallback_map and is_instance_valid(teleport_map):
		for m: String in ["toggle_map", "toggle", "toggle_visibility"]:
			if teleport_map.has_method(m):
				teleport_map.call(m)
				return
	if is_instance_valid(_fallback_map_panel):
		_fallback_map_open = not _fallback_map_open
		_fallback_map_panel.visible = _fallback_map_open
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _fallback_map_open else Input.MOUSE_MODE_CAPTURED


## Preloads the destination district immediately via V4CityStreamer, then
## grounds the player cleanly on the terrain at that district's center.
func teleport_to_district(district_id: String) -> void:
	var info: Dictionary = city_streamer.get_district_info(district_id)
	if info.is_empty():
		return
	city_streamer.preload_district(district_id)
	var x: float = float(info.get("x", 0.0))
	var z: float = float(info.get("z", 0.0))
	var dname: String = str(info.get("name", district_id))
	teleport_player_to(x, z, dname, district_id)


func teleport_player_to(x: float, z: float, label: String = "", known_district_id: String = "") -> void:
	var did: String = known_district_id
	if did.is_empty():
		did = city_streamer.preload_at_world_pos(Vector2(x, z))
	else:
		city_streamer.preload_district(did)

	_place_player_grounded(x, z)
	var dest_name: String = label if not label.is_empty() else city_streamer.active_district_name
	current_district_id = did
	current_district_name = dest_name
	_notify_hud_location(dest_name, player.global_position)
	player_teleported.emit(dest_name, player.global_position)


func _place_player_grounded(x: float, z: float) -> void:
	if not is_instance_valid(player):
		return
	var gy: float = get_ground_height(x, z, true)
	player.global_position = Vector3(x, gy + 0.18, z)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO


func _on_external_teleport_signal(arg0: Variant = null, arg1: Variant = null, _arg2: Variant = null) -> void:
	if arg0 is String or arg0 is StringName:
		teleport_to_district(str(arg0))
	elif arg0 is Vector3:
		var v3: Vector3 = arg0 as Vector3
		teleport_player_to(v3.x, v3.z, str(arg1) if arg1 != null else "")
	elif arg0 is Vector2:
		var v2: Vector2 = arg0 as Vector2
		teleport_player_to(v2.x, v2.y, str(arg1) if arg1 != null else "")
	elif arg0 is Dictionary:
		var d: Dictionary = arg0 as Dictionary
		if arg1 is Vector3:
			var v3: Vector3 = arg1 as Vector3
			city_streamer.preload_at_world_pos(Vector2(v3.x, v3.z))
			_notify_hud_location(str(d.get("name", city_streamer.active_district_name)), v3)
			return
		if d.has("lat") and d.has("lon"):
			var wx: float = (float(d["lon"]) - 31.0522) * 105900.0
			var wz: float = (-17.8292 - float(d["lat"])) * 111320.0
			teleport_player_to(wx, wz, str(d.get("name", "")))
		elif d.has("x") and d.has("z"):
			teleport_player_to(float(d["x"]), float(d["z"]), str(d.get("name", "")))
		elif d.has("id"):
			teleport_to_district(str(d["id"]))


func _on_streamer_district_changed(did: String, dname: String) -> void:
	current_district_id = did
	current_district_name = dname
	district_changed.emit(did, dname)
	if is_instance_valid(player):
		_notify_hud_location(dname, player.global_position)


func _notify_hud_location(label: String, pos: Vector3) -> void:
	if is_instance_valid(_fallback_hud_label):
		var loaded_cnt: int = city_streamer.get_loaded_district_ids().size()
		_fallback_hud_label.text = "%s (%d/33 streamed) | (%.0f, %.1f, %.0f) | [Q] Map | [P] Phone | [T] Time" % [
			label, loaded_cnt, pos.x, pos.y, pos.z
		]
	if is_instance_valid(hud):
		for m: String in ["set_district_name", "set_district", "update_district", "set_location_label"]:
			if hud.has_method(m):
				hud.call(m, label)
				break


# ---------------------------------------------------------------------------
# Input & Fallback Character Movement (WASD / Shift / Space / C / E / F / Tab / Q / Esc / P / T)
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key: Key = (event as InputEventKey).keycode
		match key:
			KEY_Q:
				toggle_teleport_map()
			KEY_ESCAPE:
				if _fallback_map_open:
					toggle_teleport_map()
				elif _fallback_phone_open:
					toggle_burner_phone()
				else:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_P:
				toggle_burner_phone()
			KEY_T:
				cycle_time_of_day()
			KEY_E:
				if is_instance_valid(interiors_manager):
					if interiors_manager.has_method("is_player_inside_interior") and bool(interiors_manager.call("is_player_inside_interior")):
						interiors_manager.call("exit_current_interior", player)
					elif interiors_manager.has_method("try_interact"):
						interiors_manager.call("try_interact", player)
					elif interiors_manager.has_method("get_registered_interiors") and is_instance_valid(player):
						var reg_i: Dictionary = interiors_manager.call("get_registered_interiors")
						var best_iid := ""
						var best_idist := 35.0
						for iid_key in reg_i.keys():
							var entry: Dictionary = reg_i[iid_key]
							var door_pos: Vector3 = entry.get("door_world", Vector3.ZERO)
							var dd: float = door_pos.distance_to(player.global_position)
							if dd < best_idist:
								best_idist = dd
								best_iid = str(iid_key)
						if not best_iid.is_empty():
							interiors_manager.call("enter_interior_by_id", best_iid, player)
			KEY_F:
				if is_instance_valid(player) and player.has_method("is_driving") and bool(player.call("is_driving")):
					exit_vehicle(player)
				else:
					enter_nearest_vehicle(player)
			KEY_TAB:
				if _using_fallback_player and is_instance_valid(_fallback_cam):
					_fallback_cam_third_person = not _fallback_cam_third_person
					_fallback_cam.position = Vector3(0.0, 0.55, 4.4) if _fallback_cam_third_person else Vector3(0.0, 0.1, 0.0)
			KEY_C:
				if _using_fallback_player:
					_fallback_crouching = not _fallback_crouching

	if _using_fallback_player and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if is_instance_valid(player):
			player.rotate_y(-mm.relative.x * 0.0028)
		if is_instance_valid(_fallback_cam_pivot):
			_fallback_pitch = clampf(_fallback_pitch - mm.relative.y * 0.0025, -1.15, 0.85)
			_fallback_cam_pivot.rotation.x = _fallback_pitch


func _physics_process(delta: float) -> void:
	if not _using_fallback_player or not (player is CharacterBody3D):
		return
	if _fallback_map_open:
		return

	var body: CharacterBody3D = player as CharacterBody3D
	var move_2d := Vector2.ZERO
	if Input.is_key_pressed(KEY_W):
		move_2d.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		move_2d.y += 1.0
	if Input.is_key_pressed(KEY_A):
		move_2d.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		move_2d.x += 1.0

	var speed: float = 5.6
	if Input.is_key_pressed(KEY_SHIFT):
		speed = 11.5
	elif _fallback_crouching:
		speed = 2.8

	var basis_x: Vector3 = body.global_transform.basis.x
	var basis_z: Vector3 = body.global_transform.basis.z
	var wish_dir: Vector3 = (basis_x * move_2d.x + basis_z * move_2d.y)
	wish_dir.y = 0.0
	if wish_dir.length_squared() > 0.001:
		wish_dir = wish_dir.normalized()

	body.velocity.x = wish_dir.x * speed
	body.velocity.z = wish_dir.z * speed

	if not body.is_on_floor():
		body.velocity.y -= 19.6 * delta
	elif Input.is_key_pressed(KEY_SPACE):
		body.velocity.y = 7.4

	body.move_and_slide()

	# Safety catch if player ever slips below highveld ground.
	var gy: float = get_ground_height(body.global_position.x, body.global_position.z, true)
	if body.global_position.y < gy - 1.5:
		body.global_position.y = gy + 0.18
		body.velocity.y = 0.0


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


func _get_or_create_node3d(node_name: String) -> Node3D:
	var existing: Node = get_node_or_null(node_name)
	if existing is Node3D:
		return existing as Node3D
	var n := Node3D.new()
	n.name = node_name
	add_child(n)
	return n

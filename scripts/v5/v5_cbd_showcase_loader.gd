class_name V5CBDShowcaseLoader
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare CBD Full Showcase & Integration Loader (Wave-3)
## -----------------------------------------------------------------------------
## Mounts the complete V5 Harare CBD Map-First stack cleanly in Godot 4.3:
##   - Pure ProceduralSkyMaterial Highveld lighting & Time-of-Day cycling ([T])
##     starting on "Harare Highveld Daylight" (zero PanoramaSkyMaterial sky trees)
##   - V5CBDUrbanGround (zero-grass urban ground, Africa Unity Square park only)
##   - V5CBDRoads flush at Y = 0.0 (Samora Machel Ave, Jason Moyo Ave, Julius Nyerere Way)
##   - V5CBDArchitecture (hero landmark exclusions synced)
##   - V5CBDStreetscape (palms, jacarandas, streetlamps, traffic robots, kiosks)
##   - V5CBDEnterableBuildings (9 hero GLB collision-only shells + walkable interiors)
##   - ALL 34/34 Real Harare CBD .glb Landmark Replicas:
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
##      16. harare_main_post_office.glb
##      17. century_mall_harare.glb
##      18. dominican_convent_harare.glb
##      19. cabs_centre_harare.glb
##      20. construction_house_harare.glb
##      21. first_capital_foodworld_block.glb
##      22. southampton_life_centre.glb
##      23. angwa_city_harare.glb
##      24. batanai_gardens_harare.glb
##      25. munhumutapa_building.glb
##      26. kaguvi_building.glb
##      27. zimre_centre_harare.glb
##      28. nssa_house_harare.glb
##      29. linquenda_house_harare.glb
##      30. regal_star_house.glb
##      31. harare_town_house.glb
##      32. first_mutual_99_jason_moyo.glb
##      33. jason_moyo_verandah_arcade.glb
##      34. julius_nyerere_commercial_block.glb
##   - Freya character with V5AnimationDriver
##   - V5HarareTeleportMap ([Q] fast-travel overlay, [Tab] camera modes, [T] TOD)
##   - Map-First Lock: ZERO traffic, ZERO NPCs, ZERO missions
## =============================================================================

signal showcase_ready(summary: Dictionary)
signal time_of_day_changed(preset_name: String, preset_index: int)
signal camera_mode_changed(mode_name: String)

const CBD_LANDMARKS: Array[Dictionary] = [
	{
		"id": "rbz_tower",
		"name": "Reserve Bank of Zimbabwe (RBZ Tower)",
		"glb": "rbz_tower.glb",
		"pos": Vector3(-290.46, 0.0, -339.34),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "rbz_banking_hall",
	},
	{
		"id": "joina_city_tower",
		"name": "Joina City Tower (V2 Modular PBR)",
		"glb": "res://scripts/v5/joina_city_v2_loader.gd",
		"pos": Vector3(-519.20, 0.0, 289.00),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "joina_city_mall",
	},
	{
		"id": "eastgate_biomimetic_centre",
		"name": "Eastgate Biomimetic Centre",
		"glb": "eastgate_biomimetic_centre.glb",
		"pos": Vector3(54.60, 0.0, 248.48),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "eastgate_centre_atrium",
	},
	{
		"id": "first_street_mall_canopy",
		"name": "First Street Mall Canopy",
		"glb": "first_street_mall_canopy.glb",
		"pos": Vector3(-307.32, 0.0, 22.11),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "fourth_street_kombi_rank",
		"name": "Fourth Street Kombi Rank",
		"glb": "fourth_street_kombi_rank.glb",
		"pos": Vector3(385.0, 0.0, -20.0),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "africa_unity_square_fountain",
		"name": "Africa Unity Square Fountain",
		"glb": "africa_unity_square_fountain.glb",
		"pos": Vector3(31.79, 0.0, 33.17),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "karigamombe_centre",
		"name": "Karigamombe Centre",
		"glb": "karigamombe_centre.glb",
		"pos": Vector3(-457.87, 0.0, -201.13),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "karigamombe_arcade",
	},
	{
		"id": "fidelity_life_tower",
		"name": "Fidelity Life Tower",
		"glb": "fidelity_life_tower.glb",
		"pos": Vector3(-594.69, 0.0, 10.82),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "meikles_hotel",
		"name": "Meikles Hotel",
		"glb": "meikles_hotel.glb",
		"pos": Vector3(58.40, 0.0, 126.74),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "meikles_hotel_lobby",
	},
	{
		"id": "old_mutual_centre",
		"name": "Old Mutual Centre",
		"glb": "old_mutual_centre.glb",
		"pos": Vector3(137.97, 0.0, 21.26),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "old_mutual_lobby",
	},
	{
		"id": "parliament_zimbabwe",
		"name": "Parliament of Zimbabwe",
		"glb": "parliament_zimbabwe.glb",
		"pos": Vector3(-2.03, 0.0, -129.24),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "parliament_foyer",
	},
	{
		"id": "anglican_cathedral_harare",
		"name": "Anglican Cathedral of St Mary & All Saints",
		"glb": "anglican_cathedral_harare.glb",
		"pos": Vector3(-101.65, 0.0, -118.79),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "anglican_cathedral_nave",
	},
	{
		"id": "zb_life_towers",
		"name": "ZB Life Towers",
		"glb": "zb_life_towers.glb",
		"pos": Vector3(-31.85, 0.0, 177.63),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "zb_life_banking_hall",
	},
	{
		"id": "herald_house",
		"name": "Herald House (Zimpapers)",
		"glb": "herald_house.glb",
		"pos": Vector3(-144.84, 0.0, 71.59),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "harvest_house",
		"name": "Harvest House",
		"glb": "harvest_house.glb",
		"pos": Vector3(-235.0, 0.0, -55.0),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "harare_main_post_office",
		"name": "Harare Main Post Office (ZimPost)",
		"glb": "harare_main_post_office.glb",
		"pos": Vector3(-520.0, 0.0, 192.0),
		"yaw_deg": 13.8,
		"scale": 0.88,
		"enterable_id": "",
	},
	{
		"id": "century_mall_harare",
		"name": "Century Mall / Century Towers",
		"glb": "century_mall_harare.glb",
		"pos": Vector3(-611.28, 0.0, -177.49),
		"yaw_deg": 12.1,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "dominican_convent_harare",
		"name": "Dominican Convent High School",
		"glb": "dominican_convent_harare.glb",
		"pos": Vector3(-35.0, 0.0, -184.0),
		"yaw_deg": 194.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "cabs_centre_harare",
		"name": "CABS Centre (Jason Moyo Ave)",
		"glb": "cabs_centre_harare.glb",
		"pos": Vector3(-132.11, 0.0, 109.61),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "construction_house_harare",
		"name": "Construction House (Leopold Takawira & Jason Moyo)",
		"glb": "construction_house_harare.glb",
		"pos": Vector3(-771.06, 0.0, 258.15),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "first_capital_foodworld_block",
		"name": "First Capital Bank / Foodworld Block (Jason Moyo & First St)",
		"glb": "first_capital_foodworld_block.glb",
		"pos": Vector3(-423.68, 0.0, 241.28),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "southampton_life_centre",
		"name": "Southampton Life Centre (Jason Moyo & Second St)",
		"glb": "southampton_life_centre.glb",
		"pos": Vector3(-107.33, 0.0, 168.27),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "angwa_city_harare",
		"name": "Angwa City (Angwa St & Kwame Nkrumah Ave)",
		"glb": "angwa_city_harare.glb",
		"pos": Vector3(-506.13, 0.0, -32.06),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "batanai_gardens_harare",
		"name": "Batanai Gardens (First St & Jason Moyo Ave)",
		"glb": "batanai_gardens_harare.glb",
		"pos": Vector3(-216.11, 0.0, 194.55),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "munhumutapa_building",
		"name": "Munhumutapa Building (Samora Machel Ave, Causeway)",
		"glb": "munhumutapa_building.glb",
		"pos": Vector3(45.91, 0.0, -421.01),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "kaguvi_building",
		"name": "Kaguvi Building (Fourth St & Central Ave)",
		"glb": "kaguvi_building.glb",
		"pos": Vector3(194.53, 0.0, -614.77),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "zimre_centre_harare",
		"name": "Zimre Centre (Kwame Nkrumah & Leopold Takawira)",
		"glb": "zimre_centre_harare.glb",
		"pos": Vector3(-720.45, 0.0, -85.94),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "nssa_house_harare",
		"name": "NSSA House / Social Security Centre (Samora Machel & Second St)",
		"glb": "nssa_house_harare.glb",
		"pos": Vector3(-277.91, 0.0, -488.82),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "linquenda_house_harare",
		"name": "Linquenda House (Nelson Mandela Ave)",
		"glb": "linquenda_house_harare.glb",
		"pos": Vector3(-168.02, 0.0, -25.30),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "regal_star_house",
		"name": "Regal Star House (George Silundika Ave)",
		"glb": "regal_star_house.glb",
		"pos": Vector3(-245.16, 0.0, 85.19),
		"yaw_deg": 0.0,
		"scale": 1.0,
		"enterable_id": "",
	},
	# Wave-9 Joina City Precinct Hero Landmarks (31..34)
	{
		"id": "harare_town_house",
		"name": "Harare Town House (Julius Nyerere Way)",
		"glb": "harare_town_house.glb",
		"pos": Vector3(-532.50, 0.0, 108.00),
		"yaw_deg": 13.8,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "first_mutual_99_jason_moyo",
		"name": "First Mutual / 99 Jason Moyo Ave",
		"glb": "first_mutual_99_jason_moyo.glb",
		"pos": Vector3(-385.71, 0.0, 173.52),
		"yaw_deg": 14.3,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "jason_moyo_verandah_arcade",
		"name": "Jason Moyo Verandah Arcade (Julius Nyerere & Jason Moyo)",
		"glb": "jason_moyo_verandah_arcade.glb",
		"pos": Vector3(-615.50, 0.0, 212.00),
		"yaw_deg": -2.5,
		"scale": 1.0,
		"enterable_id": "",
	},
	{
		"id": "julius_nyerere_commercial_block",
		"name": "Julius Nyerere Commercial Block (SW of Joina City)",
		"glb": "julius_nyerere_commercial_block.glb",
		"pos": Vector3(-619.07, 0.0, 380.74),
		"yaw_deg": -3.5,
		"scale": 1.0,
		"enterable_id": "",
	},
]

## Pure ProceduralSkyMaterial Time-of-Day presets (NEVER PanoramaSkyMaterial — zero sky trees!)
const TIME_OF_DAY_PRESETS: Array[Dictionary] = [
	{
		"name": "Harare Highveld Daylight",
		"sun_rot_deg": Vector3(-48.0, -42.0, 0.0),
		"sun_energy": 1.55,
		"sun_color": Color(1.0, 0.96, 0.88),
		"sky_top": Color(0.14, 0.42, 0.82),
		"sky_horizon": Color(0.74, 0.84, 0.93),
		"ground_bottom": Color(0.24, 0.23, 0.22),
		"ground_horizon": Color(0.62, 0.65, 0.68),
		"ambient_energy": 0.56,
		"exposure": 1.04,
		"fog_color": Color(0.82, 0.86, 0.91),
		"fog_density": 0.00014,
	},
	{
		"name": "Highveld Golden Sunset",
		"sun_rot_deg": Vector3(-16.0, -78.0, 0.0),
		"sun_energy": 1.28,
		"sun_color": Color(1.0, 0.74, 0.44),
		"sky_top": Color(0.18, 0.30, 0.58),
		"sky_horizon": Color(0.95, 0.62, 0.36),
		"ground_bottom": Color(0.18, 0.14, 0.12),
		"ground_horizon": Color(0.72, 0.50, 0.36),
		"ambient_energy": 0.44,
		"exposure": 1.08,
		"fog_color": Color(0.92, 0.70, 0.50),
		"fog_density": 0.00020,
	},
	{
		"name": "Harare Twilight Dusk",
		"sun_rot_deg": Vector3(-6.0, -96.0, 0.0),
		"sun_energy": 0.52,
		"sun_color": Color(0.88, 0.56, 0.48),
		"sky_top": Color(0.06, 0.10, 0.24),
		"sky_horizon": Color(0.46, 0.32, 0.40),
		"ground_bottom": Color(0.08, 0.08, 0.11),
		"ground_horizon": Color(0.24, 0.20, 0.26),
		"ambient_energy": 0.34,
		"exposure": 1.12,
		"fog_color": Color(0.32, 0.28, 0.38),
		"fog_density": 0.00024,
	},
	{
		"name": "Harare CBD Night",
		"sun_rot_deg": Vector3(-54.0, 120.0, 0.0),
		"sun_energy": 0.22,
		"sun_color": Color(0.56, 0.68, 0.92),
		"sky_top": Color(0.01, 0.02, 0.07),
		"sky_horizon": Color(0.05, 0.08, 0.16),
		"ground_bottom": Color(0.02, 0.02, 0.04),
		"ground_horizon": Color(0.06, 0.08, 0.12),
		"ambient_energy": 0.26,
		"exposure": 1.15,
		"fog_color": Color(0.06, 0.08, 0.14),
		"fog_density": 0.00026,
	},
	{
		"name": "Highveld Crisp Dawn",
		"sun_rot_deg": Vector3(-22.0, 68.0, 0.0),
		"sun_energy": 1.18,
		"sun_color": Color(1.0, 0.86, 0.72),
		"sky_top": Color(0.16, 0.36, 0.70),
		"sky_horizon": Color(0.92, 0.78, 0.68),
		"ground_bottom": Color(0.20, 0.19, 0.18),
		"ground_horizon": Color(0.68, 0.62, 0.58),
		"ambient_energy": 0.48,
		"exposure": 1.05,
		"fog_color": Color(0.88, 0.82, 0.76),
		"fog_density": 0.00018,
	},
]

const OPEN_CANOPY_LANDMARKS: PackedStringArray = [
	"fourth_street_kombi_rank",
	"first_street_mall_canopy",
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

const PLAYER_CONTROLLER_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_player_controller.gd",
]

const ANIM_DRIVER_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_animation_driver.gd",
	"res://v5_staging/animations/v5_animation_driver.gd",
	"res://v5_staging/character/v5_animation_driver.gd",
	"res://v5_animation_driver.gd",
	"res://scripts/v4/v4_animation_driver.gd",
]

const TELEPORT_MAP_CANDIDATES: PackedStringArray = [
	"res://scripts/v5/v5_harare_teleport_map.gd",
]

const NPC_CROWD_MANAGER_PATH := "res://scripts/v5/v5_npc_crowd_manager.gd"
const NPC_DIALOGUE_UI_PATH := "res://scripts/v5/v5_npc_dialogue_ui.gd"
const V10_WORLD_PROPS_PATH := "res://scripts/v5/v5_v10_world_props.gd"
const HARARE_MISSIONS_PATH := "res://scripts/v5/v5_harare_missions.gd"
const HARARE_TRAFFIC_PATH := "res://scripts/v5/v5_harare_traffic_manager.gd"
const DAY_NIGHT_CYCLE_PATH := "res://scripts/v5/v5_day_night_cycle.gd"
const HARARE_AUDIO_MANAGER_PATH := "res://scripts/v5/v5_harare_audio_manager.gd"
const WARDROBE_SYSTEM_PATH := "res://scripts/v5/v5_wardrobe_system.gd"
const HARARE_MINIMAP_PATH := "res://scripts/v5/v5_harare_minimap.gd"
const PHOTO_MODE_PATH := "res://scripts/v5/v5_photo_mode.gd"
const HARARE_SHOPS_PATH := "res://scripts/v5/v5_harare_shops.gd"
const CONTROLS_OVERLAY_PATH := "res://scripts/v5/v5_controls_overlay.gd"
const HARARE_SIGNAGE_PATH := "res://scripts/v5/v5_harare_signage.gd"
const HARARE_WEATHER_PATH := "res://scripts/v5/v5_harare_weather.gd"
const NPC_AMBIENT_CHATTER_PATH := "res://scripts/v5/v5_npc_ambient_chatter.gd"
const PLAYER_EMOTES_PATH := "res://scripts/v5/v5_player_emotes.gd"
const HARARE_NIGHT_MARKET_PATH := "res://scripts/v5/v5_harare_night_market.gd"
const JOINA_ECONET_SHOP_PATH := "res://scripts/v5/v5_joina_econet_shop.gd"
const MISSION1_CUTSCENE_PATH := "res://scripts/v5/v5_mission1_cutscene.gd"
const WORLD_COLLISION_BUILDER_PATH := "res://scripts/v5/v5_world_collision_builder.gd"
const ZESA_GRID_PATH := "res://scripts/systems/zesa_grid_controller.gd"
const SHADOW_HEAT_PATH := "res://scripts/systems/shadow_heat_director.gd"
const _WORLD_COLLISION_BUILDER := preload("res://scripts/v5/v5_world_collision_builder.gd")

const LANDMARK_DIR_CANDIDATES: PackedStringArray = [
	"res://assets/blender/central_harare",
	"res://assets/central_harare",
	"res://v5_staging/landmarks_real",
	"res://v5_staging/landmarks",
	"res://assets/landmarks/cbd",
]

const FREYA_GLB_CANDIDATES: PackedStringArray = [
	"res://private_content/Freya.glb",
	"res://private_content/Freya.gltf",
	"res://assets/characters/Freya.glb",
	"res://assets/characters/tariro.glb",
	"res://assets/characters/munashe_jeremy.glb",
]

const CAMERA_MODES: PackedStringArray = [
	"third_person",
	"orbit_drone",
	"top_down_overview",
]

@export var auto_build_on_ready: bool = true
## Clean road/plaza spawn grounded at Y = 0.0 right outside Joina City in Harare CBD.
@export var freya_spawn_pos: Vector3 = Vector3(-519.2, 0.0, 268.0)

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
var v10_props_root: Node3D
var ui_root: Node

var lighting_node: Node = null
var urban_ground_node: Node = null
var roads_node: Node = null
var traffic_node: Node = null
var architecture_node: Node = null
var streetscape_node: Node = null
var enterables_node: Node = null
var pedestrians_node: Node = null
var player_controller: CharacterBody3D = null
var animation_driver: Node = null
var freya_node: Node3D = null
var mission_01_node: Node = null
var teleport_map_node: Node = null
var npc_crowd_manager_node: Node = null
var npc_dialogue_ui_node: Node = null
var v10_world_props_node: Node = null
var harare_missions_node: Node = null
var day_night_cycle_node: Node = null
var zesa_grid_node: Node = null
var shadow_heat_node: Node = null
var harare_audio_manager_node: Node = null
var wardrobe_system_node: Node = null
var harare_minimap_node: Node = null
var photo_mode_node: Node = null
var harare_shops_node: Node = null
var controls_overlay_node: Node = null
var harare_signage_node: Node = null
var harare_weather_node: Node = null
var npc_ambient_chatter_node: Node = null
var player_emotes_node: Node = null
var harare_night_market_node: Node = null
var joina_econet_shop_node: Node = null
var mission1_cutscene_node: Node = null

var _sun_light: DirectionalLight3D = null
var _world_env: WorldEnvironment = null
var _tod_index: int = 0
var _camera_mode_index: int = 0
var _showcase_camera: Camera3D = null

var _loaded_landmarks: Dictionary = {}
var _missing_landmarks: PackedStringArray = PackedStringArray()
var _summary: Dictionary = {}
var _world_collision_summary: Dictionary = {}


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
	v10_props_root = _get_or_create_node3d("V10WorldPropsRoot")
	ui_root = get_node_or_null("UIRoot")
	if ui_root == null:
		ui_root = Node.new()
		ui_root.name = "UIRoot"
		add_child(ui_root)


func build_showcase() -> Dictionary:
	_ensure_hierarchy()

	# 1. Pure ProceduralSkyMaterial Harare Highveld Lighting (zero sky trees!)
	var lighting_src: String = _mount_subsystem(
		LIGHTING_CANDIDATES, "V5HarareLighting", lighting_root,
		["build_lighting", "setup"]
	)
	if lighting_src == "not_found":
		_setup_highveld_lighting_fallback()
		lighting_src = "fallback_procedural_lighting"
	_cache_lighting_nodes()
	# Always enforce pure ProceduralSkyMaterial starting on Harare Highveld Daylight
	apply_time_of_day(0)

	# 2. Zero-Grass CBD Urban Ground
	var ground_src: String = _mount_subsystem(
		URBAN_GROUND_CANDIDATES, "V5CBDUrbanGround", ground_root,
		["build_cbd_ground", "build_ground", "setup", "build"]
	)
	if ground_src == "not_found":
		_build_urban_concrete_fallback()
		ground_src = "fallback_urban_concrete"

	# 3. Draped Harare CBD Road Network — flush with V5CBDUrbanGround at Y = 0.0
	roads_root.position.y = 0.0
	var roads_src: String = _mount_subsystem(
		ROADS_CANDIDATES, "V5CBDRoads", roads_root,
		["setup", "build_roads", "build_cbd_roads", "build"]
	)

	# 4. Commercial CBD Architecture (with Wave-3 Dominican Convent & new landmark exclusions)
	var arch_src: String = _mount_subsystem(
		ARCHITECTURE_CANDIDATES, "V5CBDArchitecture", architecture_root,
		["build_architecture", "build_cbd_architecture", "setup", "build"]
	)
	if is_instance_valid(architecture_node) and architecture_node.has_method("register_hero_exclusion"):
		architecture_node.call("register_hero_exclusion", "dominican_convent_showcase", Vector2(-35.0, -184.0), 42.0)
		architecture_node.call("register_hero_exclusion", "joina_city_wave3", Vector2(-519.2, 289.0), 42.0)
		architecture_node.call("register_hero_exclusion", "harare_main_post_office", Vector2(-520.0, 192.0), 36.0)
		architecture_node.call("register_hero_exclusion", "century_mall_harare", Vector2(-611.28, -177.49), 36.0)
		architecture_node.call("register_hero_exclusion", "harare_town_house", Vector2(-532.50, 108.00), 18.0)
		architecture_node.call("register_hero_exclusion", "first_mutual_99_jason_moyo", Vector2(-385.71, 173.52), 22.8)
		architecture_node.call("register_hero_exclusion", "jason_moyo_verandah_arcade", Vector2(-615.50, 212.00), 19.0)
		architecture_node.call("register_hero_exclusion", "julius_nyerere_commercial_block", Vector2(-619.07, 380.74), 22.5)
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

	# 6. Enterable CBD Buildings (9 hero GLB collision-only shells + furnished interiors)
	var enterables_src: String = _mount_subsystem(
		ENTERABLE_CANDIDATES, "V5CBDEnterableBuildings", enterables_root,
		["build_interiors", "build_enterable_buildings", "build_all_buildings", "setup", "build"]
	)

	# 7. Map-First Lock: ZERO traffic, ZERO NPCs, ZERO missions
	traffic_node = null
	pedestrians_node = null
	mission_01_node = null

	# 8. All 30/30 Real Harare CBD .glb Landmark Replicas
	_load_cbd_landmarks()

	# 9. Playable Main Character (Protagonist Streetwear default, [C] toggle to Freya) + V5AnimationDriver
	var freya_src: String = _setup_freya_with_driver()

	# 10. Sleek Q Harare Teleport Map UI Overlay
	var map_src: String = _setup_teleport_map()

	# 11. V10 World Props, Street Signage, Night Market & Joina City Econet Tech Shop
	#     (all mounted BEFORE universal world collision & NPC spawning)
	var v10_props_src: String = _setup_v10_world_props()
	var v10_signage_src: String = _setup_v10_harare_signage()
	var v10_night_market_src: String = _setup_v10_harare_night_market()
	var v10_econet_shop_src: String = _setup_v10_joina_econet_shop()

	# 11b. Universal Building, Floor, Wall & Object Collision Pass (BEFORE NPCs spawn!)
	_world_collision_summary = _build_universal_world_collisions()

	# 12. V10 NPC Crowd Manager (guarded via ResourceLoader.exists + load)
	var v10_crowd_src: String = _setup_v10_npc_crowd_manager()

	# 13. V10 NPC Dialogue UI wired to player_controller & crowd_manager
	var v10_dialogue_src: String = _setup_v10_npc_dialogue_ui()

	# 14. V10 Harare Missions System (8 story & side-hustle missions + 3D golden beacon + [J] journal)
	var v10_missions_src: String = _setup_v10_harare_missions()
	if is_instance_valid(joina_econet_shop_node) and is_instance_valid(harare_missions_node):
		joina_econet_shop_node.set("_missions_manager", harare_missions_node)

	# 15. V10 Harare Traffic Manager (16 moving Harare Kombis, Mushikashika Sedans & ZRP Patrol Vans)
	var v10_traffic_src: String = _setup_v10_harare_traffic()

	# 16. V10 Day-Night & Dynamic Atmosphere Controller ([T] presets + [Shift+T] live 24h cycle)
	var v10_day_night_src: String = _setup_v10_day_night_cycle()

	# 17. V10 Harare Soundscape & Audio Manager (zone crossfades, concrete footsteps, UI chimes, [M] mute)
	var v10_audio_src: String = _setup_v10_harare_audio_manager()

	# 18. V10 Protagonist Streetwear Wardrobe Swapper ([O] cycles 6 Harare streetwear fits)
	var v10_wardrobe_src: String = _setup_v10_wardrobe_system()

	# 19. V10 Harare CBD Live Minimap & Street Compass HUD
	var v10_minimap_src: String = _setup_v10_harare_minimap()

	# 20. V10 Free-Cam Photo Mode ([P] toggle, [F12] screenshot)
	var v10_photo_mode_src: String = _setup_v10_photo_mode()

	# 21. V10 Harare CBD Shops, Kiosks & Streetwear Boutiques
	var v10_shops_src: String = _setup_v10_harare_shops()
	if is_instance_valid(harare_shops_node):
		_WORLD_COLLISION_BUILDER.ensure_prop_collisions(harare_shops_node)

	# 22. V10 Controls Cheat-Sheet Overlay ([H] / [F1])
	var v10_controls_src: String = _setup_v10_controls_overlay()

	# 23. V10 Dynamic Harare Weather & Rain Controller ([G] cycles Clear/Clouds/Rain)
	var v10_weather_src: String = _setup_v10_harare_weather()

	# 24. V10 Ambient NPC 3D Chatter Bubbles
	var v10_chatter_src: String = _setup_v10_npc_ambient_chatter()

	# 25. V10 Player Procedural Emotes System ([1]-[4] / [V])
	var v10_emotes_src: String = _setup_v10_player_emotes()

	# 29. V10.5 Mission 1 Intro Cutscene ([V] Play Mission 1 Cutscene)
	var v10_mission1_cutscene_src: String = _setup_v10_mission1_cutscene()

	# 30. SYS-02 ZESA Load-Shedding & Diesel Sabotage Controller (live V13 build)
	# Daily CBD load-shedding window [22:00-23:30], exact 12 s generator switchover
	# blind spot, 90 s extended blackout on contaminated diesel. [Z] trips the CBD
	# feeder for 45 s, [X] sabotages feeder + diesel. Bridges to any LOC-01
	# ZesaCbdGridController in group "zesa_grid_controllers".
	var sys02_zesa_src: String = _setup_sys02_zesa_controller()

	# 31. SYS-03 4-Tier Shadow Heat AI Director ([B] +30 heat, [Y] clear heat)
	var sys03_heat_src: String = _setup_sys03_shadow_heat_director()

	_summary = {
		"lighting": lighting_src,
		"sky_material": "ProceduralSkyMaterial",
		"time_of_day": get_current_time_of_day_name(),
		"ground": ground_src,
		"roads": roads_src,
		"roads_y": roads_root.position.y,
		"traffic": v10_traffic_src,
		"architecture": arch_src,
		"streetscape": street_src,
		"enterables": enterables_src,
		"pedestrians": v10_crowd_src,
		"landmarks_loaded": _loaded_landmarks.keys(),
		"landmarks_loaded_count": _loaded_landmarks.size(),
		"landmarks_expected_count": CBD_LANDMARKS.size(),
		"landmarks_missing": _missing_landmarks,
		"freya": freya_src,
		"mission_01": v10_missions_src,
		"teleport_map": map_src,
		"v10_world_props": v10_props_src,
		"v10_npc_crowd": v10_crowd_src,
		"v10_npc_dialogue_ui": v10_dialogue_src,
		"v10_harare_missions": v10_missions_src,
		"v10_harare_traffic": v10_traffic_src,
		"v10_day_night_cycle": v10_day_night_src,
		"v10_harare_audio": v10_audio_src,
		"v10_wardrobe_system": v10_wardrobe_src,
		"v10_harare_minimap": v10_minimap_src,
		"v10_photo_mode": v10_photo_mode_src,
		"v10_harare_shops": v10_shops_src,
		"v10_controls_overlay": v10_controls_src,
		"v10_harare_signage": v10_signage_src,
		"v10_harare_weather": v10_weather_src,
		"v10_npc_ambient_chatter": v10_chatter_src,
		"v10_player_emotes": v10_emotes_src,
		"v10_harare_night_market": v10_night_market_src,
		"v10_joina_econet_shop": v10_econet_shop_src,
		"v10_mission1_cutscene": v10_mission1_cutscene_src,
		"sys02_zesa_grid": sys02_zesa_src,
		"sys03_shadow_heat": sys03_heat_src,
		"world_collisions": _world_collision_summary,
	}
	showcase_ready.emit(_summary)
	return _summary


# ---------------------------------------------------------------------------
# Input Shortcuts: [T] Time-of-Day, [Tab] Camera Mode, [Q] Teleport Map
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(player_controller) and bool(player_controller.get("is_dialogue_open")):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev: InputEventKey = event as InputEventKey
		if kev.keycode == KEY_T:
			if not is_instance_valid(day_night_cycle_node):
				cycle_time_of_day()
				get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_TAB:
			toggle_camera_mode()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_Q:
			if is_instance_valid(teleport_map_node) and teleport_map_node.has_method("toggle_map"):
				teleport_map_node.call("toggle_map")
				get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Pure ProceduralSkyMaterial Time-of-Day System (Zero Sky Trees)
# ---------------------------------------------------------------------------

func cycle_time_of_day() -> String:
	if is_instance_valid(day_night_cycle_node) and day_night_cycle_node.has_method("cycle_preset"):
		var preset: Variant = day_night_cycle_node.call("cycle_preset")
		if preset is Dictionary:
			return str((preset as Dictionary).get("name", get_current_time_of_day_name()))
	var next_idx: int = (_tod_index + 1) % TIME_OF_DAY_PRESETS.size()
	return apply_time_of_day(next_idx)


func apply_time_of_day(preset_index: int) -> String:
	_tod_index = posmod(preset_index, TIME_OF_DAY_PRESETS.size())
	var cfg: Dictionary = TIME_OF_DAY_PRESETS[_tod_index]
	var preset_name: String = str(cfg["name"])

	_cache_lighting_nodes()
	if _sun_light == null or not is_instance_valid(_sun_light):
		_setup_highveld_lighting_fallback()
		_cache_lighting_nodes()

	if is_instance_valid(_sun_light):
		_sun_light.rotation_degrees = cfg["sun_rot_deg"] as Vector3
		_sun_light.light_energy = float(cfg["sun_energy"])
		_sun_light.light_color = cfg["sun_color"] as Color
		_sun_light.shadow_enabled = true

	if is_instance_valid(_world_env):
		var env: Environment = _world_env.environment
		if env == null:
			env = Environment.new()
			_world_env.environment = env

		# Always use pure ProceduralSkyMaterial (NEVER PanoramaSkyMaterial!)
		var proc_sky := ProceduralSkyMaterial.new()
		proc_sky.sky_top_color = cfg["sky_top"] as Color
		proc_sky.sky_horizon_color = cfg["sky_horizon"] as Color
		proc_sky.ground_bottom_color = cfg["ground_bottom"] as Color
		proc_sky.ground_horizon_color = cfg["ground_horizon"] as Color
		proc_sky.sun_angle_max = 26.0
		proc_sky.sun_curve = 0.14

		var sky := Sky.new()
		sky.sky_material = proc_sky
		sky.radiance_size = Sky.RADIANCE_SIZE_256

		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = float(cfg["exposure"])
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.85
		env.ambient_light_energy = float(cfg["ambient_energy"])
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.ssao_enabled = true
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_light_color = cfg["fog_color"] as Color
		env.fog_density = float(cfg["fog_density"])

	time_of_day_changed.emit(preset_name, _tod_index)
	return preset_name


func get_current_time_of_day_name() -> String:
	return str(TIME_OF_DAY_PRESETS[_tod_index]["name"])


func get_time_of_day_index() -> int:
	return _tod_index


func _cache_lighting_nodes() -> void:
	if is_instance_valid(lighting_node):
		if lighting_node.has_method("get_sun_light"):
			var sl: Variant = lighting_node.call("get_sun_light")
			if sl is DirectionalLight3D:
				_sun_light = sl as DirectionalLight3D
		if lighting_node.has_method("get_world_environment"):
			var we: Variant = lighting_node.call("get_world_environment")
			if we is WorldEnvironment:
				_world_env = we as WorldEnvironment

	if not is_instance_valid(_sun_light) or not is_instance_valid(_world_env):
		var stack: Array[Node] = [lighting_root]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is DirectionalLight3D and not is_instance_valid(_sun_light):
				_sun_light = cur as DirectionalLight3D
			elif cur is WorldEnvironment and not is_instance_valid(_world_env):
				_world_env = cur as WorldEnvironment
			for ch: Node in cur.get_children():
				stack.append(ch)


# ---------------------------------------------------------------------------
# Camera Mode Toggle ([Tab])
# ---------------------------------------------------------------------------

func toggle_camera_mode() -> String:
	_camera_mode_index = (_camera_mode_index + 1) % CAMERA_MODES.size()
	var mode_name: String = CAMERA_MODES[_camera_mode_index]
	var anchor: Vector3 = _get_active_actor_position()

	var player_cam: Camera3D = _find_player_camera()
	if mode_name == "third_person" and is_instance_valid(player_cam):
		player_cam.current = true
		if is_instance_valid(_showcase_camera):
			_showcase_camera.current = false
	else:
		_ensure_showcase_camera()
		if mode_name == "orbit_drone":
			_showcase_camera.position = anchor + Vector3(28.0, 22.0, 28.0)
			_showcase_camera.look_at(anchor + Vector3(0.0, 6.0, 0.0), Vector3.UP)
		elif mode_name == "top_down_overview":
			_showcase_camera.position = anchor + Vector3(0.0, 145.0, 24.0)
			_showcase_camera.look_at(anchor, Vector3.UP)
		else:
			_showcase_camera.position = anchor + Vector3(0.0, 3.2, 7.0)
			_showcase_camera.look_at(anchor + Vector3(0.0, 1.5, 0.0), Vector3.UP)
		_showcase_camera.current = true

	camera_mode_changed.emit(mode_name)
	return mode_name


func _ensure_showcase_camera() -> void:
	if _showcase_camera == null or not is_instance_valid(_showcase_camera):
		_showcase_camera = Camera3D.new()
		_showcase_camera.name = "ShowcaseModeCamera"
		_showcase_camera.fov = 72.0
		_showcase_camera.far = 2500.0
		add_child(_showcase_camera)


func _find_player_camera() -> Camera3D:
	if not is_inside_tree():
		return null
	for grp: String in ["players", "player"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if n.has_method("get_camera"):
				var c: Variant = n.call("get_camera")
				if c is Camera3D:
					return c as Camera3D
	return null


func _get_active_actor_position() -> Vector3:
	if is_inside_tree():
		for grp: String in ["players", "player"]:
			for n: Node in get_tree().get_nodes_in_group(grp):
				if n is Node3D:
					return (n as Node3D).global_position
	if is_instance_valid(freya_node):
		return freya_node.global_position
	return freya_spawn_pos


# ---------------------------------------------------------------------------
# Public Accessors
# ---------------------------------------------------------------------------

func get_showcase_summary() -> Dictionary:
	return _summary


func get_world_collision_summary() -> Dictionary:
	return _world_collision_summary


func _build_universal_world_collisions() -> Dictionary:
	return _WORLD_COLLISION_BUILDER.build_world_collisions(self)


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


func get_npc_crowd_manager_node() -> Node:
	return npc_crowd_manager_node


func get_npc_dialogue_ui_node() -> Node:
	return npc_dialogue_ui_node


func get_v10_world_props_node() -> Node:
	return v10_world_props_node


func get_harare_missions_node() -> Node:
	return harare_missions_node



func _setup_sys02_zesa_controller() -> String:
	if not ResourceLoader.exists(ZESA_GRID_PATH):
		return "not_found"
	var res: Resource = load(ZESA_GRID_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "ZesaGridController"
	if inst.get("debug_keys") != null:
		inst.set("debug_keys", true)
	if inst.get("debug_district") != null:
		inst.set("debug_district", "cbd_core")
	if inst.get("start_time_hours") != null:
		inst.set("start_time_hours", 21.5)
	add_child(inst)
	inst.call("register_district", "cbd_core", [[22.0, 23.5]], {"id": "cbd_genset_01", "capacity_kva": 600.0})
	zesa_grid_node = inst
	return ZESA_GRID_PATH



func _setup_sys03_shadow_heat_director() -> String:
	if not ResourceLoader.exists(SHADOW_HEAT_PATH):
		return "not_found"
	var res: Resource = load(SHADOW_HEAT_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "ShadowHeatDirector"
	if inst.get("debug_keys") != null:
		inst.set("debug_keys", true)
	add_child(inst)
	if is_instance_valid(zesa_grid_node):
		if inst.has_method("set_zesa_controller"):
			inst.call("set_zesa_controller", zesa_grid_node)
	# Tier 1 static spotters on real CBD corners (Joina, RBZ, Eastgate, Africa Unity Sq).
	var corners: Array[Vector3] = [
		Vector3(-517.37, 0.0, 245.0), Vector3(-290.46, 0.0, -305.0),
		Vector3(54.6, 0.0, 235.0), Vector3(31.79, 0.0, 33.17),
	]
	for i: int in corners.size():
		inst.call("register_spotter", "cbd_corner_%d" % i, corners[i])
	shadow_heat_node = inst
	return SHADOW_HEAT_PATH


func get_shadow_heat_node() -> Node:
	return shadow_heat_node


func get_zesa_grid_node() -> Node:
	return zesa_grid_node


func get_day_night_cycle_node() -> Node:
	return day_night_cycle_node


func get_harare_audio_manager_node() -> Node:
	return harare_audio_manager_node


func get_wardrobe_system_node() -> Node:
	return wardrobe_system_node


func get_harare_minimap_node() -> Node:
	return harare_minimap_node


func get_photo_mode_node() -> Node:
	return photo_mode_node


func get_harare_shops_node() -> Node:
	return harare_shops_node


func get_controls_overlay_node() -> Node:
	return controls_overlay_node


func get_harare_signage_node() -> Node:
	return harare_signage_node


func get_harare_weather_node() -> Node:
	return harare_weather_node


func get_npc_ambient_chatter_node() -> Node:
	return npc_ambient_chatter_node


func get_player_emotes_node() -> Node:
	return player_emotes_node


func get_harare_night_market_node() -> Node:
	return harare_night_market_node


func get_joina_econet_shop_node() -> Node:
	return joina_econet_shop_node


func get_mission1_cutscene_node() -> Node:
	return mission1_cutscene_node


func get_player_controller() -> CharacterBody3D:
	return player_controller


func get_freya_node() -> Node3D:
	return freya_node


func get_animation_driver() -> Node:
	return animation_driver


func get_mission_01_node() -> Node:
	return mission_01_node


func get_teleport_map_node() -> Node:
	return teleport_map_node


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
		"V5CBDArchitecture":
			architecture_node = inst
		"V5CBDStreetscape":
			streetscape_node = inst
		"V5CBDEnterableBuildings":
			enterables_node = inst


# ---------------------------------------------------------------------------
# All 34/34 Real Harare CBD Landmarks (.glb via ResourceLoader or GLTFDocument)
# ---------------------------------------------------------------------------

func _load_cbd_landmarks() -> void:
	_loaded_landmarks.clear()
	_missing_landmarks.clear()

	for lm: Dictionary in CBD_LANDMARKS:
		var lid: String = str(lm["id"])
		var glb_name: String = str(lm["glb"])
		var pos: Vector3 = lm["pos"] as Vector3
		var yaw_deg: float = float(lm.get("yaw_deg", 0.0))
		var lm_scale: float = float(lm.get("scale", 1.0))
		var enterable_id: String = str(lm.get("enterable_id", ""))

		var inst: Node3D = null
		if lid == "joina_city_tower" and glb_name.ends_with(".gd"):
			var v2_script: Resource = load(glb_name)
			if v2_script != null:
				var v2_node: Node = _instantiate_resource(v2_script)
				if v2_node is Node3D:
					inst = v2_node as Node3D
		else:
			var glb_path: String = _find_glb_path(glb_name)
			if glb_path == "" or (not FileAccess.file_exists(glb_path) and not ResourceLoader.exists(glb_path)):
				_missing_landmarks.append(lid + ":" + glb_name)
				continue
			inst = _load_glb_node(glb_path)
		if inst == null:
			_missing_landmarks.append(lid + ":load_failed")
			continue

		inst.name = lid
		var gy: float = get_ground_height(pos.x, pos.z)
		inst.position = Vector3(pos.x, gy, pos.z)
		inst.rotation_degrees.y = yaw_deg
		if not is_equal_approx(lm_scale, 1.0):
			inst.scale = Vector3.ONE * lm_scale
		landmarks_root.add_child(inst)

		# Ensure exterior StaticBody3D collision on non-enterable landmarks that lack one.
		# Enterable buildings have doorway-cutout perimeter StaticBody3D hulls in V5CBDEnterableBuildings.
		if enterable_id.is_empty() and not _has_static_body(inst):
			_attach_exterior_collider(inst)

		_loaded_landmarks[lid] = inst


func _find_glb_path(glb_name: String) -> String:
	# Accept full res://, user://, or absolute filesystem paths cleanly
	if glb_name.begins_with("res://") or glb_name.begins_with("user://") or glb_name.begins_with("/"):
		if ResourceLoader.exists(glb_name) or FileAccess.file_exists(glb_name):
			return glb_name
		var bare_name: String = glb_name.get_file()
		for dir_path: String in LANDMARK_DIR_CANDIDATES:
			var fallback_candidate: String = dir_path.path_join(bare_name)
			if ResourceLoader.exists(fallback_candidate) or FileAccess.file_exists(fallback_candidate):
				return fallback_candidate
		return ""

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


func _compute_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var chain: Array[Transform3D] = []
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			chain.append((cur as Node3D).transform)
		cur = cur.get_parent()
	var rel := Transform3D.IDENTITY
	for i in range(chain.size() - 1, -1, -1):
		rel = rel * chain[i]
	return rel


func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var p0: Vector3 = xform * aabb.get_endpoint(0)
	var out := AABB(p0, Vector3.ZERO)
	for i in range(1, 8):
		out = out.expand(xform * aabb.get_endpoint(i))
	return out


func _attach_exterior_collider(landmark_node: Node3D) -> void:
	var lid: String = landmark_node.name

	# Open canopies: no solid enclosing box collider so players walk freely underneath
	if OPEN_CANOPY_LANDMARKS.has(lid):
		return

	# Compact 4.6 x 3.2 x 4.6m central basin collider for Africa Unity Square Fountain
	if lid == "africa_unity_square_fountain":
		var fbody := StaticBody3D.new()
		fbody.name = lid + "_BasinCollider"
		fbody.collision_layer = 1
		fbody.collision_mask = 1
		var fcol := CollisionShape3D.new()
		var fbox := BoxShape3D.new()
		fbox.size = Vector3(4.6, 3.2, 4.6)
		fcol.shape = fbox
		fcol.position = Vector3(0.0, 1.6, 0.0)
		fbody.add_child(fcol)
		landmark_node.add_child(fbody)
		return

	# Compute transformed child mesh AABBs in landmark_node local space
	var combined_aabb := AABB()
	var has_bounds: bool = false
	var stack: Array[Node] = [landmark_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var rel_xform: Transform3D = _compute_relative_transform(mi, landmark_node)
				var local_aabb: AABB = _transform_aabb(mi.get_aabb(), rel_xform)
				if not has_bounds:
					combined_aabb = local_aabb
					has_bounds = true
				else:
					combined_aabb = combined_aabb.merge(local_aabb)
		for ch: Node in cur.get_children():
			stack.append(ch)

	if not has_bounds or combined_aabb.size.length() < 0.5:
		return

	# 0.90x horizontal inset so landmark colliders never bleed onto adjacent roads
	var body := StaticBody3D.new()
	body.name = lid + "_ExteriorCollider"
	body.collision_layer = 1
	body.collision_mask = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(
		maxf(combined_aabb.size.x * 0.90, 2.0),
		maxf(combined_aabb.size.y, 2.0),
		maxf(combined_aabb.size.z * 0.90, 2.0)
	)
	col.shape = box
	col.position = combined_aabb.get_center()
	body.add_child(col)
	landmark_node.add_child(body)


# ---------------------------------------------------------------------------
# Freya + V5AnimationDriver
# ---------------------------------------------------------------------------

func _setup_freya_with_driver() -> String:
	var gy: float = get_ground_height(freya_spawn_pos.x, freya_spawn_pos.z)
	var spawn_vec := Vector3(freya_spawn_pos.x, gy, freya_spawn_pos.z)

	# 1. Mount full playable V5PlayerController (CharacterBody3D + CameraRig + V5AnimationDriver + Freya.glb)
	var player_path: String = ""
	for pcand: String in PLAYER_CONTROLLER_CANDIDATES:
		if ResourceLoader.exists(pcand) or FileAccess.file_exists(pcand):
			var p_res: Resource = load(pcand)
			if p_res != null:
				var p_inst: Node = _instantiate_resource(p_res)
				if p_inst is CharacterBody3D:
					var player := p_inst as CharacterBody3D
					player.name = "V5PlayerController"
					player.position = spawn_vec
					actors_root.add_child(player)
					player_controller = player
					freya_node = player
					if player.has_method("get_animation_driver"):
						animation_driver = player.call("get_animation_driver") as Node
					if player.has_method("select_character") and _find_first_skeleton(player) == null:
						if not bool(player.call("select_character", "protagonist")):
							player.call("select_character", "freya")
					player_path = pcand
					break

	# 2. Fallback to bare V5AnimationDriver only if V5PlayerController script is unavailable
	if player_controller == null:
		for cand: String in ANIM_DRIVER_CANDIDATES:
			if ResourceLoader.exists(cand) or FileAccess.file_exists(cand):
				var script_res: Resource = load(cand)
				if script_res != null:
					var drv: Node = _instantiate_resource(script_res)
					if drv != null:
						drv.name = "V5AnimationDriver"
						actors_root.add_child(drv)
						animation_driver = drv
						player_path = cand
						break
		if is_instance_valid(animation_driver):
			if animation_driver is Node3D:
				(animation_driver as Node3D).position = spawn_vec
				freya_node = animation_driver as Node3D
			if animation_driver.has_method("load_character"):
				animation_driver.call("load_character", "freya")
			elif animation_driver.has_method("set_character"):
				animation_driver.call("set_character", "freya")

	var freya_path: String = ""
	for fcand: String in FREYA_GLB_CANDIDATES:
		if ResourceLoader.exists(fcand) or FileAccess.file_exists(fcand):
			freya_path = fcand
			break

	if _find_first_skeleton(actors_root) == null and freya_path != "":
		var raw_freya: Node3D = _load_glb_node(freya_path)
		if raw_freya != null:
			raw_freya.name = "Freya"
			if is_instance_valid(player_controller):
				raw_freya.position = Vector3.ZERO
				player_controller.add_child(raw_freya)
			else:
				raw_freya.position = spawn_vec
				actors_root.add_child(raw_freya)
				freya_node = raw_freya
			if is_instance_valid(animation_driver) and animation_driver.has_method("bind_character"):
				animation_driver.call("bind_character", raw_freya)

	return player_path if player_path != "" else freya_path


# ---------------------------------------------------------------------------
# Q Harare Teleport Map UI Mounting
# ---------------------------------------------------------------------------

func _setup_teleport_map() -> String:
	for cand: String in TELEPORT_MAP_CANDIDATES:
		if not ResourceLoader.exists(cand) and not FileAccess.file_exists(cand):
			continue
		var res: Resource = load(cand)
		if res == null:
			continue
		var inst: Node = _instantiate_resource(res)
		if inst == null:
			continue
		inst.name = "V5HarareTeleportMap"
		ui_root.add_child(inst)
		teleport_map_node = inst
		if inst.has_method("setup"):
			inst.call("setup", freya_node, Callable(self, "_on_teleport_map_requested"))
		if is_instance_valid(player_controller) and player_controller.has_method("set_input_locked") and inst.has_signal("map_toggled"):
			inst.connect("map_toggled", Callable(player_controller, "set_input_locked"))
		return cand
	return "not_found"


# ---------------------------------------------------------------------------
# V10 Systems Mounting (Safe ResourceLoader.exists + load Guards)
# ---------------------------------------------------------------------------

func _setup_v10_world_props() -> String:
	if not ResourceLoader.exists(V10_WORLD_PROPS_PATH):
		return "not_found"
	var res: Resource = load(V10_WORLD_PROPS_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5V10WorldProps"
	var had_auto_flag: bool = inst.get("auto_build_on_ready") != null
	if had_auto_flag:
		inst.set("auto_build_on_ready", false)
	v10_props_root.add_child(inst)
	if had_auto_flag or inst.get_child_count() == 0:
		for m: String in ["build_world_props", "build_props", "setup", "build"]:
			if inst.has_method(m):
				_invoke_build_method(inst, m, v10_props_root)
				break
	v10_world_props_node = inst
	return V10_WORLD_PROPS_PATH


func _setup_v10_npc_crowd_manager() -> String:
	if not ResourceLoader.exists(NPC_CROWD_MANAGER_PATH):
		return "not_found"
	var res: Resource = load(NPC_CROWD_MANAGER_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5NPCCrowdManager"
	var had_auto_flag: bool = inst.get("auto_build_on_ready") != null
	if had_auto_flag:
		inst.set("auto_build_on_ready", false)
	pedestrians_root.add_child(inst)
	if had_auto_flag or inst.get_child_count() == 0:
		for m: String in ["spawn_crowd", "build_crowd", "setup", "build"]:
			if inst.has_method(m):
				_invoke_build_method(inst, m, pedestrians_root)
				break
	npc_crowd_manager_node = inst
	pedestrians_node = inst
	return NPC_CROWD_MANAGER_PATH


func _setup_v10_npc_dialogue_ui() -> String:
	if not ResourceLoader.exists(NPC_DIALOGUE_UI_PATH):
		return "not_found"
	var res: Resource = load(NPC_DIALOGUE_UI_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5NPCDialogueUI"
	ui_root.add_child(inst)
	npc_dialogue_ui_node = inst
	if inst.has_method("setup"):
		inst.call("setup", player_controller, npc_crowd_manager_node)
	if inst.has_signal("dialogue_state_changed"):
		if is_instance_valid(player_controller) and player_controller.has_method("set_input_locked"):
			if not inst.is_connected("dialogue_state_changed", Callable(player_controller, "set_input_locked")):
				inst.connect("dialogue_state_changed", Callable(player_controller, "set_input_locked"))
		if not inst.is_connected("dialogue_state_changed", Callable(self, "_on_v10_dialogue_state_changed")):
			inst.connect("dialogue_state_changed", Callable(self, "_on_v10_dialogue_state_changed"))
	return NPC_DIALOGUE_UI_PATH


func _on_v10_dialogue_state_changed(is_open: bool) -> void:
	if is_instance_valid(player_controller):
		player_controller.set("is_dialogue_open", is_open)
	if is_open and is_instance_valid(harare_audio_manager_node) and harare_audio_manager_node.has_method("play_ui_dialogue"):
		harare_audio_manager_node.call("play_ui_dialogue")


func _setup_v10_harare_missions() -> String:
	if not ResourceLoader.exists(HARARE_MISSIONS_PATH):
		return "not_found"
	var res: Resource = load(HARARE_MISSIONS_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5HarareMissions"
	if inst.get("auto_initialize_on_ready") != null:
		inst.set("auto_initialize_on_ready", false)
	mission_root.add_child(inst)
	harare_missions_node = inst
	mission_01_node = inst
	if inst.has_method("setup"):
		inst.call("setup", player_controller, npc_crowd_manager_node, Callable(self, "get_ground_height"))
	if inst.has_signal("journal_toggled") and is_instance_valid(player_controller) and player_controller.has_method("set_input_locked"):
		if not inst.is_connected("journal_toggled", Callable(player_controller, "set_input_locked")):
			inst.connect("journal_toggled", Callable(player_controller, "set_input_locked"))
	return HARARE_MISSIONS_PATH


func _setup_v10_harare_traffic() -> String:
	if not ResourceLoader.exists(HARARE_TRAFFIC_PATH):
		return "not_found"
	var res: Resource = load(HARARE_TRAFFIC_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5HarareTrafficManager"
	if inst.get("auto_build_on_ready") != null:
		inst.set("auto_build_on_ready", false)
	traffic_root.add_child(inst)
	traffic_node = inst
	if inst.has_method("setup"):
		inst.call("setup", Callable(self, "get_ground_height"), player_controller)
	return HARARE_TRAFFIC_PATH


func _setup_v10_day_night_cycle() -> String:
	if not ResourceLoader.exists(DAY_NIGHT_CYCLE_PATH):
		return "not_found"
	var res: Resource = load(DAY_NIGHT_CYCLE_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5DayNightCycle"
	if inst.get("auto_initialize_on_ready") != null:
		inst.set("auto_initialize_on_ready", false)
	lighting_root.add_child(inst)
	day_night_cycle_node = inst
	if inst.has_method("bind_nodes") and is_instance_valid(_sun_light) and is_instance_valid(_world_env):
		inst.call("bind_nodes", _sun_light, _world_env)
	if inst.has_method("setup"):
		inst.call("setup", lighting_node)
	if inst.has_signal("preset_changed"):
		if not inst.is_connected("preset_changed", Callable(self, "_on_day_night_preset_changed")):
			inst.connect("preset_changed", Callable(self, "_on_day_night_preset_changed"))
	return DAY_NIGHT_CYCLE_PATH


func _on_day_night_preset_changed(preset_id: String, preset_index: int, display_label: String) -> void:
	if is_instance_valid(traffic_node) and traffic_node.has_method("set_night_mode"):
		traffic_node.call("set_night_mode", preset_id == "night")
	if is_instance_valid(harare_night_market_node) and harare_night_market_node.has_method("set_time_of_day_preset"):
		harare_night_market_node.call("set_time_of_day_preset", preset_id)
	time_of_day_changed.emit(display_label, preset_index)


func _setup_v10_harare_audio_manager() -> String:
	if not ResourceLoader.exists(HARARE_AUDIO_MANAGER_PATH):
		return "not_found"
	var res: Resource = load(HARARE_AUDIO_MANAGER_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5HarareAudioManager"
	ui_root.add_child(inst)
	harare_audio_manager_node = inst
	if inst.has_method("set_player") and is_instance_valid(player_controller):
		inst.call("set_player", player_controller)
	if is_instance_valid(harare_missions_node) and harare_missions_node.has_signal("mission_completed"):
		if not harare_missions_node.is_connected("mission_completed", Callable(self, "_on_v10_mission_completed")):
			harare_missions_node.connect("mission_completed", Callable(self, "_on_v10_mission_completed"))
	return HARARE_AUDIO_MANAGER_PATH


func _on_v10_mission_completed(_mission_id: String, _reward_usd: int, _total_wallet_usd: int) -> void:
	if is_instance_valid(harare_audio_manager_node) and harare_audio_manager_node.has_method("play_mission_complete"):
		harare_audio_manager_node.call("play_mission_complete")


func _setup_v10_wardrobe_system() -> String:
	if not ResourceLoader.exists(WARDROBE_SYSTEM_PATH):
		return "not_found"
	var res: Resource = load(WARDROBE_SYSTEM_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5WardrobeSystem"
	ui_root.add_child(inst)
	wardrobe_system_node = inst
	if inst.has_method("setup") and is_instance_valid(player_controller):
		inst.call("setup", player_controller)
	return WARDROBE_SYSTEM_PATH


func _setup_v10_harare_minimap() -> String:
	if not ResourceLoader.exists(HARARE_MINIMAP_PATH):
		return "not_found"
	var res: Resource = load(HARARE_MINIMAP_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5HarareMinimap"
	ui_root.add_child(inst)
	harare_minimap_node = inst
	if inst.has_method("setup"):
		inst.call("setup", player_controller, npc_crowd_manager_node, harare_missions_node)
	return HARARE_MINIMAP_PATH


func _setup_v10_photo_mode() -> String:
	if not ResourceLoader.exists(PHOTO_MODE_PATH):
		return "not_found"
	var res: Resource = load(PHOTO_MODE_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5PhotoMode"
	ui_root.add_child(inst)
	photo_mode_node = inst
	if inst.has_method("setup"):
		inst.call("setup", player_controller)
	return PHOTO_MODE_PATH


func _setup_v10_harare_shops() -> String:
	if not ResourceLoader.exists(HARARE_SHOPS_PATH):
		return "not_found"
	var res: Resource = load(HARARE_SHOPS_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5HarareShops"
	if inst.get("auto_setup_on_ready") != null:
		inst.set("auto_setup_on_ready", false)
	v10_props_root.add_child(inst)
	harare_shops_node = inst
	if inst.has_method("set_ground_height_fn"):
		inst.call("set_ground_height_fn", Callable(self, "get_ground_height"))
	if inst.has_method("setup"):
		inst.call("setup", player_controller, harare_missions_node, wardrobe_system_node)
	return HARARE_SHOPS_PATH


func _setup_v10_controls_overlay() -> String:
	if not ResourceLoader.exists(CONTROLS_OVERLAY_PATH):
		return "not_found"
	var res: Resource = load(CONTROLS_OVERLAY_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5ControlsOverlay"
	ui_root.add_child(inst)
	controls_overlay_node = inst
	if inst.has_method("setup"):
		inst.call("setup", player_controller)
	return CONTROLS_OVERLAY_PATH


func _setup_v10_harare_signage() -> String:
	if not ResourceLoader.exists(HARARE_SIGNAGE_PATH):
		return "not_found"
	var res: Resource = load(HARARE_SIGNAGE_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5HarareSignage"
	if inst.get("auto_build_on_ready") != null:
		inst.set("auto_build_on_ready", false)
	streetscape_root.add_child(inst)
	harare_signage_node = inst
	if inst.has_method("setup"):
		inst.call("setup", Callable(self, "get_ground_height"))
	return HARARE_SIGNAGE_PATH


func _setup_v10_harare_weather() -> String:
	if not ResourceLoader.exists(HARARE_WEATHER_PATH):
		return "not_found"
	var res: Resource = load(HARARE_WEATHER_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5HarareWeather"
	lighting_root.add_child(inst)
	harare_weather_node = inst
	if inst.has_method("setup"):
		inst.call("setup", player_controller)
	return HARARE_WEATHER_PATH


func _setup_v10_npc_ambient_chatter() -> String:
	if not ResourceLoader.exists(NPC_AMBIENT_CHATTER_PATH):
		return "not_found"
	var res: Resource = load(NPC_AMBIENT_CHATTER_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5NPCAmbientChatter"
	pedestrians_root.add_child(inst)
	npc_ambient_chatter_node = inst
	if inst.has_method("setup"):
		inst.call("setup", player_controller, npc_crowd_manager_node)
	return NPC_AMBIENT_CHATTER_PATH


func _setup_v10_player_emotes() -> String:
	if not ResourceLoader.exists(PLAYER_EMOTES_PATH):
		return "not_found"
	var res: Resource = load(PLAYER_EMOTES_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5PlayerEmotes"
	actors_root.add_child(inst)
	player_emotes_node = inst
	if inst.has_method("setup"):
		inst.call("setup", player_controller)
	return PLAYER_EMOTES_PATH


func _setup_v10_harare_night_market() -> String:
	if not ResourceLoader.exists(HARARE_NIGHT_MARKET_PATH):
		return "not_found"
	var res: Resource = load(HARARE_NIGHT_MARKET_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5HarareNightMarket"
	if inst.get("auto_build_on_ready") != null:
		inst.set("auto_build_on_ready", false)
	v10_props_root.add_child(inst)
	harare_night_market_node = inst
	if inst.has_method("setup"):
		inst.call("setup", Callable(self, "get_ground_height"))
	return HARARE_NIGHT_MARKET_PATH


func _setup_v10_joina_econet_shop() -> String:
	if not ResourceLoader.exists(JOINA_ECONET_SHOP_PATH):
		return "not_found"
	var res: Resource = load(JOINA_ECONET_SHOP_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5JoinaEconetShop"
	if inst.get("auto_build_on_ready") != null:
		inst.set("auto_build_on_ready", false)
	if inst.get("auto_setup_on_ready") != null:
		inst.set("auto_setup_on_ready", false)
	if inst is Node3D:
		v10_props_root.add_child(inst)
	else:
		ui_root.add_child(inst)
	joina_econet_shop_node = inst
	if inst.has_method("set_ground_height_fn"):
		inst.call("set_ground_height_fn", Callable(self, "get_ground_height"))
	if inst.has_method("setup"):
		_invoke_dynamic_setup(inst)
	if is_instance_valid(player_controller) and player_controller.has_method("set_input_locked"):
		for sig_name: String in ["shop_toggled", "shop_state_changed", "ui_toggled"]:
			if inst.has_signal(sig_name) and not inst.is_connected(sig_name, Callable(player_controller, "set_input_locked")):
				inst.connect(sig_name, Callable(player_controller, "set_input_locked"))
	return JOINA_ECONET_SHOP_PATH


func _setup_v10_mission1_cutscene() -> String:
	if not ResourceLoader.exists(MISSION1_CUTSCENE_PATH):
		return "not_found"
	var res: Resource = load(MISSION1_CUTSCENE_PATH)
	if res == null:
		return "load_failed"
	var inst: Node = _instantiate_resource(res)
	if inst == null:
		return "instantiate_failed"
	inst.name = "V5Mission1Cutscene"
	if inst.get("auto_build_on_ready") != null:
		inst.set("auto_build_on_ready", false)
	if inst.get("auto_initialize_on_ready") != null:
		inst.set("auto_initialize_on_ready", false)
	if inst is Node3D:
		mission_root.add_child(inst)
	else:
		ui_root.add_child(inst)
	mission1_cutscene_node = inst
	if inst.has_method("setup"):
		_invoke_dynamic_setup(inst)
	if is_instance_valid(player_controller) and player_controller.has_method("set_input_locked"):
		for sig_name: String in ["cutscene_state_changed", "cutscene_toggled"]:
			if inst.has_signal(sig_name) and not inst.is_connected(sig_name, Callable(player_controller, "set_input_locked")):
				inst.connect(sig_name, Callable(player_controller, "set_input_locked"))
	return MISSION1_CUTSCENE_PATH


func _invoke_dynamic_setup(inst: Node) -> void:
	var method_info: Dictionary = {}
	for info: Dictionary in inst.get_method_list():
		if str(info.get("name", "")) == "setup":
			method_info = info
			break
	if method_info.is_empty():
		inst.call("setup")
		return
	var args: Array = method_info.get("args", []) as Array
	if args.is_empty():
		inst.call("setup")
		return
	var default_args: Array = method_info.get("default_args", []) as Array
	var required_count: int = maxi(0, args.size() - default_args.size())
	var call_args: Array = []
	for i: int in range(args.size()):
		var arg: Dictionary = args[i] as Dictionary
		var arg_type: int = int(arg.get("type", TYPE_NIL))
		var arg_name: String = str(arg.get("name", "")).to_lower()
		var resolved: bool = false
		var val: Variant = null
		if arg_type == TYPE_CALLABLE or arg_name.contains("ground") or arg_name.contains("height"):
			val = Callable(self, "get_ground_height")
			resolved = true
		elif arg_name.contains("player"):
			val = player_controller
			resolved = true
		elif arg_name.contains("crowd") or arg_name.contains("npc"):
			val = npc_crowd_manager_node
			resolved = true
		elif arg_name.contains("mission"):
			val = harare_missions_node
			resolved = true
		elif arg_name.contains("wardrobe"):
			val = wardrobe_system_node
			resolved = true
		elif arg_name.contains("audio"):
			val = harare_audio_manager_node
			resolved = true
		elif arg_name.contains("day_night") or arg_name.contains("lighting"):
			val = day_night_cycle_node if is_instance_valid(day_night_cycle_node) else lighting_node
			resolved = true
		elif arg_name.contains("econet"):
			val = joina_econet_shop_node
			resolved = true
		elif arg_name.contains("shop"):
			val = harare_shops_node
			resolved = true
		elif arg_name.contains("cam"):
			val = _find_player_camera()
			resolved = true
		elif arg_name.contains("loader") or arg_name.contains("showcase") or arg_name.contains("world") or arg_name.contains("parent") or arg_name.contains("root"):
			val = self
			resolved = true
		if not resolved:
			if i >= required_count:
				break
			if arg_type == TYPE_OBJECT or arg_type == TYPE_NIL:
				val = null
			else:
				break
		call_args.append(val)
	inst.callv("setup", call_args)


func _on_teleport_map_requested(_landmark_id: String, _display_name: String, target_pos: Vector3, yaw_deg: float) -> void:
	var gy: float = get_ground_height(target_pos.x, target_pos.z)
	var dest := Vector3(target_pos.x, maxf(target_pos.y, gy + 0.15), target_pos.z)

	var moved_player: bool = false
	if is_inside_tree():
		for grp: String in ["players", "player"]:
			for n: Node in get_tree().get_nodes_in_group(grp):
				if n is Node3D:
					if n.has_method("teleport_to"):
						n.call("teleport_to", dest, deg_to_rad(yaw_deg))
					else:
						(n as Node3D).global_position = dest
						(n as Node3D).rotation_degrees.y = yaw_deg
					moved_player = true

	if not moved_player and is_instance_valid(freya_node):
		freya_node.global_position = dest
		freya_node.rotation_degrees.y = yaw_deg

	if is_instance_valid(_showcase_camera) and _showcase_camera.current:
		var mode_name: String = CAMERA_MODES[_camera_mode_index]
		if mode_name == "top_down_overview":
			_showcase_camera.position = dest + Vector3(0.0, 145.0, 24.0)
			_showcase_camera.look_at(dest, Vector3.UP)
		else:
			_showcase_camera.position = dest + Vector3(28.0, 22.0, 28.0)
			_showcase_camera.look_at(dest + Vector3(0.0, 6.0, 0.0), Vector3.UP)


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
# Pure ProceduralSkyMaterial Fallback Lighting (Never PanoramaSkyMaterial)
# ---------------------------------------------------------------------------

func _setup_highveld_lighting_fallback() -> void:
	if lighting_root.get_child_count() > 0:
		return
	var cfg: Dictionary = TIME_OF_DAY_PRESETS[0]
	var sun := DirectionalLight3D.new()
	sun.name = "HighveldSunFallback"
	sun.rotation_degrees = cfg["sun_rot_deg"] as Vector3
	sun.light_energy = float(cfg["sun_energy"])
	sun.light_color = cfg["sun_color"] as Color
	sun.shadow_enabled = true
	lighting_root.add_child(sun)
	_sun_light = sun

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = cfg["sky_top"] as Color
	sky_mat.sky_horizon_color = cfg["sky_horizon"] as Color
	sky_mat.ground_bottom_color = cfg["ground_bottom"] as Color
	sky_mat.ground_horizon_color = cfg["ground_horizon"] as Color
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(cfg["exposure"])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(cfg["ambient_energy"])
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_density = float(cfg["fog_density"])
	env.fog_light_color = cfg["fog_color"] as Color

	var we := WorldEnvironment.new()
	we.name = "HighveldEnvironmentFallback"
	we.environment = env
	lighting_root.add_child(we)
	_world_env = we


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
		if not (res as Script).can_instantiate():
			return null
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

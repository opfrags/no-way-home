extends Node3D
class_name V3HarareLife
## =============================================================================
## No Way Home (V3) — V3HarareLife (Traffic, NRZ Train & Ambient Street Life)
## -----------------------------------------------------------------------------
## Lightweight, laptop-friendly living-world spawner and simulator for Harare:
##   - Cruising & parked Harare vehicles (Kombi, Mushikashika Sedan, ZRP Van)
##     along major Harare corridors (Samora Machel Ave, Julius Nyerere Way,
##     Borrowdale Rd, Simon Mazorodze Rd) using Zimbabwe left-hand traffic.
##   - Textured NRZ Harare Train (DE10A diesel locomotive + 2 passenger coaches
##     + 1 freight boxcar) with matte PBR textures & warm night headlight beam
##     running smoothly along a terrain-conformed railway corridor south of
##     CBD / Harare Station / Southerton / Mbare.
##   - Extra Harare street life along CBD, Eastgate & Mbare:
##       * MultiMesh textured Jacaranda trees (2 draw calls total for ~22 trees).
##       * Shaded kombi rank queue shelters at 4th St Rank, Eastgate & Mbare Musika.
##       * Ambient & queued pedestrians/crew NPCs (Munashe Jeremy, Tariro, Gary,
##         ZRP Officer) with gentle procedural walk-bob & ground snapping.
##   - Zero-glare PBR material audit preserving full albedo/normal textures:
##       * NPCs: matte skin/clothes (roughness >= 0.72, metallic = 0.0, no glare).
##       * Vehicles: clean realistic paint (roughness 0.35-0.45, controlled specular).
##   - Terrain-conforming grounding via get_ground_height(x, z) + strict
##     distance-based visibility_range_end for high laptop FPS.
##   - Gracefully skips any missing GLB so there are zero runtime errors.
##
## Coordinate Contract (matches HarareGeo / MAP_CONTRACT.md):
##   1 unit = 1 metre | +X = east | -Z = north | +Y = up | y = 0 ground datum
##   World origin: Samora Machel Ave x Julius Nyerere Way (-17.8292, 31.0522)
##   Vehicle & character GLBs in rebuild_staging face +Z with feet/tires at y=0.
## =============================================================================

signal living_world_ready(summary: Dictionary)

# -----------------------------------------------------------------------------
# Configuration & Performance Budgets
# -----------------------------------------------------------------------------
@export_group("Lifecycle")
@export var spawn_on_ready: bool = true
@export var verbose_logging: bool = false
## Optional NodePath to a terrain node exposing get_ground_height(x, z) or sample_height(x, z).
@export var terrain_node_path: NodePath = NodePath("")

@export_group("Asset Search Roots")
@export var vehicle_search_dirs: PackedStringArray = PackedStringArray([
	"res://assets/blender/vehicles",
	"res://assets/vehicles",
])
@export var character_search_dirs: PackedStringArray = PackedStringArray([
	"res://assets/blender/characters",
	"res://assets/characters",
])

@export_group("Laptop Performance Budgets")
@export_range(0, 48, 1) var max_active_vehicles: int = 18
@export_range(0, 48, 1) var max_active_npcs: int = 24
@export var enable_nrz_train: bool = true
@export var enable_street_details: bool = true
## Entities beyond this radius from the active camera pause per-frame updates.
@export_range(80.0, 2000.0, 10.0) var active_sim_radius_m: float = 420.0
## Dynamic SpotLight3D headlights only activate within this camera distance.
@export_range(40.0, 500.0, 10.0) var headlight_light_radius_m: float = 160.0
## GeometryInstance3D visibility culling distances.
@export_range(100.0, 1200.0, 10.0) var vehicle_visibility_end_m: float = 380.0
@export_range(60.0, 600.0, 10.0) var npc_visibility_end_m: float = 180.0
@export_range(120.0, 1200.0, 10.0) var train_visibility_end_m: float = 520.0
@export_range(80.0, 600.0, 10.0) var street_detail_visibility_end_m: float = 220.0
## Disabling shadows on high-submesh NPC GLBs & street props saves ~2,000 shadow draw calls.
@export var npc_cast_shadows: bool = false
@export var vehicle_cast_shadows: bool = true

@export_group("Terrain-Conforming Grounding")
@export var enable_ground_snap: bool = true
@export_range(40.0, 500.0, 10.0) var ground_snap_radius_m: float = 180.0
@export_range(0.05, 0.5, 0.05) var ground_snap_interval_s: float = 0.15
@export var enable_vehicle_slope_pitch: bool = true

@export_group("Zero-Glare Material Audit")
@export_range(0.72, 0.98, 0.01) var npc_min_roughness: float = 0.78
@export_range(0.35, 0.45, 0.01) var vehicle_paint_roughness: float = 0.40

@export_group("NRZ Harare Train")
@export_range(4.0, 30.0, 0.5) var train_speed_mps: float = 14.5
@export_range(60.0, 600.0, 10.0) var train_headlight_radius_m: float = 240.0

@export_group("Night & Headlights")
@export var force_night_headlights: bool = false
@export var dusk_hour: float = 18.0
@export var dawn_hour: float = 6.0

# -----------------------------------------------------------------------------
# HarareGeo-Compatible Constants (zero external class_name hard dependency)
# -----------------------------------------------------------------------------
const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0
const ROAD_SURFACE_OFFSET_Y: float = 0.02
const SIDEWALK_SURFACE_OFFSET_Y: float = 0.04
const RAIL_SURFACE_OFFSET_Y: float = 0.16
const WORLD_COLLISION_MASK: int = 1
const GROUND_RAY_HALF_HEIGHT: float = 60.0

# Exact headlight / taillight / roof-beacon anchors measured from vehicle GLBs
# (all three vehicle GLBs face +Z with tires resting near y = 0.0).
const VEHICLE_SPECS: Dictionary = {
	"harare_kombi": {
		"file": "harare_kombi.glb",
		"y_offset": 0.004,
		"wheelbase_half": 1.65,
		"speed_mps": 11.5,
		"turn_rate": 4.2,
		"headlight_l": Vector3(-0.63, 0.93, 2.51),
		"headlight_r": Vector3(0.63, 0.93, 2.51),
		"spot_pos": Vector3(0.0, 0.96, 2.54),
		"taillight_l": Vector3(-0.72, 0.86, -2.38),
		"taillight_r": Vector3(0.72, 0.86, -2.38),
		"has_beacon": false,
	},
	"mushikashika_sedan": {
		"file": "mushikashika_sedan.glb",
		"y_offset": 0.004,
		"wheelbase_half": 1.45,
		"speed_mps": 13.5,
		"turn_rate": 4.8,
		"headlight_l": Vector3(-0.58, 0.72, 2.22),
		"headlight_r": Vector3(0.58, 0.72, 2.22),
		"spot_pos": Vector3(0.0, 0.76, 2.25),
		"taillight_l": Vector3(-0.64, 0.84, -2.08),
		"taillight_r": Vector3(0.64, 0.84, -2.08),
		"has_beacon": false,
	},
	"zrp_patrol_van": {
		"file": "zrp_patrol_van.glb",
		"y_offset": 0.024,
		"wheelbase_half": 1.80,
		"speed_mps": 12.0,
		"turn_rate": 3.8,
		"headlight_l": Vector3(-0.65, 1.02, 2.68),
		"headlight_r": Vector3(0.65, 1.02, 2.68),
		"spot_pos": Vector3(0.0, 1.04, 2.71),
		"taillight_l": Vector3(-0.78, 0.96, -2.55),
		"taillight_r": Vector3(0.78, 0.96, -2.55),
		"has_beacon": true,
		"beacon_y": 2.86,
		"beacon_z": 0.35,
	},
}

const CHARACTER_FILES: Dictionary = {
	"munashe_jeremy": "munashe_jeremy.glb",
	"tariro": "tariro.glb",
	"gary": "gary.glb",
	"zrp_officer": "zrp_officer.glb",
}

# -----------------------------------------------------------------------------
# Major Harare Traffic Corridors (HarareGeo World Metres, Left-Hand Loops)
# -----------------------------------------------------------------------------
const TRAFFIC_ROUTES: Array[Dictionary] = [
	{
		"id": "samora_machel_ave",
		"label": "Samora Machel Avenue (Belvedere <-> CBD <-> Eastlea)",
		"waypoints": [
			Vector3(-980.0, 0.0, -135.0),
			Vector3(-536.0, 0.0, -244.0),
			Vector3(-191.0, 0.0, -330.0),
			Vector3(48.0, 0.0, -388.0),
			Vector3(173.0, 0.0, -420.0),
			Vector3(880.0, 0.0, -592.0),
			Vector3(876.0, 0.0, -608.0),
			Vector3(177.0, 0.0, -404.0),
			Vector3(-98.0, 0.0, -337.0),
			Vector3(-510.0, 0.0, -232.0),
			Vector3(-976.0, 0.0, -121.0),
		],
		"vehicles": [
			{"kind": "harare_kombi", "phase": 0.05, "speed_scale": 0.95},
			{"kind": "mushikashika_sedan", "phase": 0.28, "speed_scale": 1.08},
			{"kind": "harare_kombi", "phase": 0.54, "speed_scale": 1.00},
			{"kind": "zrp_patrol_van", "phase": 0.78, "speed_scale": 0.92},
		],
	},
	{
		"id": "julius_nyerere_way",
		"label": "Julius Nyerere Way (North CBD <-> Joina City <-> South CBD)",
		"waypoints": [
			Vector3(-221.0, 0.0, -452.0),
			Vector3(-442.0, 0.0, -379.0),
			Vector3(-471.0, 0.0, -300.0),
			Vector3(-486.0, 0.0, -238.0),
			Vector3(-563.0, 0.0, 245.0),
			Vector3(-588.0, 0.0, 657.0),
			Vector3(-603.0, 0.0, 660.0),
			Vector3(-527.0, 0.0, -174.0),
			Vector3(-510.0, 0.0, -232.0),
			Vector3(-486.0, 0.0, -326.0),
			Vector3(-225.0, 0.0, -468.0),
		],
		"vehicles": [
			{"kind": "harare_kombi", "phase": 0.10, "speed_scale": 0.92},
			{"kind": "mushikashika_sedan", "phase": 0.36, "speed_scale": 1.05},
			{"kind": "harare_kombi", "phase": 0.63, "speed_scale": 0.98},
			{"kind": "mushikashika_sedan", "phase": 0.86, "speed_scale": 1.02},
		],
	},
	{
		"id": "borrowdale_rd",
		"label": "Borrowdale Road (North CBD <-> Vainona <-> Sam Levy's Village)",
		"waypoints": [
			Vector3(79.0, 0.0, -882.0),
			Vector3(1035.0, 0.0, -2575.0),
			Vector3(1990.0, 0.0, -4270.0),
			Vector3(2945.0, 0.0, -5960.0),
			Vector3(3684.0, 0.0, -7426.0),
			Vector3(3893.0, 0.0, -7657.0),
			Vector3(3905.0, 0.0, -7652.0),
			Vector3(3696.0, 0.0, -7420.0),
			Vector3(2957.0, 0.0, -5954.0),
			Vector3(2002.0, 0.0, -4264.0),
			Vector3(1047.0, 0.0, -2569.0),
			Vector3(91.0, 0.0, -882.0),
		],
		"vehicles": [
			{"kind": "mushikashika_sedan", "phase": 0.12, "speed_scale": 1.12},
			{"kind": "zrp_patrol_van", "phase": 0.45, "speed_scale": 1.00},
			{"kind": "harare_kombi", "phase": 0.76, "speed_scale": 1.04},
		],
	},
	{
		"id": "simon_mazorodze_rd",
		"label": "Simon Mazorodze Road (South CBD <-> Southerton <-> Mbare Musika)",
		"waypoints": [
			Vector3(-56.0, 0.0, -116.0),
			Vector3(-550.0, 0.0, 680.0),
			Vector3(-1028.0, 0.0, 1139.0),
			Vector3(-1473.0, 0.0, 1954.0),
			Vector3(-1532.0, 0.0, 3489.0),
			Vector3(-1544.0, 0.0, 3485.0),
			Vector3(-1486.0, 0.0, 1950.0),
			Vector3(-1040.0, 0.0, 1133.0),
			Vector3(-562.0, 0.0, 676.0),
			Vector3(-44.0, 0.0, -116.0),
		],
		"vehicles": [
			{"kind": "harare_kombi", "phase": 0.08, "speed_scale": 1.00},
			{"kind": "mushikashika_sedan", "phase": 0.42, "speed_scale": 1.06},
			{"kind": "zrp_patrol_van", "phase": 0.74, "speed_scale": 0.96},
		],
	},
]

# -----------------------------------------------------------------------------
# NRZ Harare Railway Corridor (South of CBD / Harare Station <-> Southerton <-> Mbare)
# Closed dual-track loop aligned with Kenneth Kaunda Ave south & Paisley/Lytton rail line.
# -----------------------------------------------------------------------------
const NRZ_RAIL_WAYPOINTS: Array[Vector3] = [
	Vector3(780.0, 0.0, 520.0),     # East approach (Msasa side)
	Vector3(280.0, 0.0, 620.0),     # South of Eastgate / Kenneth Kaunda
	Vector3(-310.0, 0.0, 795.0),    # Harare Railway Station
	Vector3(-760.0, 0.0, 1080.0),   # Southerton North yard
	Vector3(-1240.0, 0.0, 1680.0),  # Southerton Industrial
	Vector3(-1720.0, 0.0, 2460.0),  # Mbare / Paisley corridor
	Vector3(-2180.0, 0.0, 2940.0),  # Mbare South siding
	# Parallel return track (offset 12 m south/east for smooth closed-loop run)
	Vector3(-2168.0, 0.0, 2952.0),
	Vector3(-1708.0, 0.0, 2472.0),
	Vector3(-1228.0, 0.0, 1692.0),
	Vector3(-748.0, 0.0, 1092.0),
	Vector3(-298.0, 0.0, 807.0),
	Vector3(292.0, 0.0, 632.0),
	Vector3(792.0, 0.0, 532.0),
]

const NRZ_CONSIST_SPECS: Array[Dictionary] = [
	{"id": "NRZ_DE10A_Locomotive", "kind": "loco", "offset_m": 0.0, "length": 14.4, "bogie_half": 5.2},
	{"id": "NRZ_PassengerCoach_1", "kind": "passenger", "offset_m": 15.8, "length": 14.2, "bogie_half": 5.0},
	{"id": "NRZ_PassengerCoach_2", "kind": "passenger", "offset_m": 31.2, "length": 14.2, "bogie_half": 5.0},
	{"id": "NRZ_FreightBoxcar_3", "kind": "freight", "offset_m": 46.6, "length": 13.6, "bogie_half": 4.8},
]

# Static parked vehicles at authentic Harare ranks & kerbsides (zero per-frame cost).
const PARKED_VEHICLES: Array[Dictionary] = [
	{"id": "rank_fourth_st_kombi_1", "kind": "harare_kombi", "pos": Vector3(368.0, 0.0, -38.0), "yaw_deg": 90.0},
	{"id": "rank_fourth_st_kombi_2", "kind": "harare_kombi", "pos": Vector3(394.0, 0.0, -38.0), "yaw_deg": 88.0},
	{"id": "eastgate_mushikashika_drop", "kind": "mushikashika_sedan", "pos": Vector3(114.0, 0.0, 264.0), "yaw_deg": 180.0},
	{"id": "mbare_musika_zrp_post", "kind": "zrp_patrol_van", "pos": Vector3(-1402.0, 0.0, 3250.0), "yaw_deg": -25.0},
]

# Shaded Kombi Rank Queue Shelters (CBD 4th St Rank, Eastgate, Mbare Musika).
const KOMBI_SHELTER_SPECS: Array[Dictionary] = [
	{"id": "Shelter_FourthSt_North", "pos": Vector3(372.0, 0.0, -32.0), "yaw_deg": 0.0, "width": 12.0, "depth": 3.4},
	{"id": "Shelter_FourthSt_East", "pos": Vector3(392.0, 0.0, -32.0), "yaw_deg": 0.0, "width": 10.0, "depth": 3.4},
	{"id": "Shelter_Eastgate_West", "pos": Vector3(118.0, 0.0, 256.0), "yaw_deg": 90.0, "width": 9.0, "depth": 3.0},
	{"id": "Shelter_Mbare_NorthRank", "pos": Vector3(-1436.0, 0.0, 3244.0), "yaw_deg": 0.0, "width": 14.0, "depth": 3.6},
	{"id": "Shelter_Mbare_SouthRank", "pos": Vector3(-1468.0, 0.0, 3304.0), "yaw_deg": 180.0, "width": 12.0, "depth": 3.6},
]

# Iconic Harare Jacaranda Trees (CBD avenues, Africa Unity Square, Eastgate & Mbare).
# Batched into 2 MultiMeshInstance3D draw calls (trunks + blossoms) with strict LOD.
const JACARANDA_POSITIONS: Array[Vector3] = [
	# Africa Unity Square perimeter
	Vector3(10.0, 0.0, 10.0),
	Vector3(54.0, 0.0, 10.0),
	Vector3(54.0, 0.0, 56.0),
	Vector3(10.0, 0.0, 56.0),
	# Samora Machel Ave verge (CBD)
	Vector3(-240.0, 0.0, -310.0),
	Vector3(-140.0, 0.0, -335.0),
	Vector3(-40.0, 0.0, -360.0),
	Vector3(80.0, 0.0, -390.0),
	Vector3(210.0, 0.0, -422.0),
	# First Street Mall & Joina City promenade
	Vector3(-290.0, 0.0, -24.0),
	Vector3(-290.0, 0.0, 24.0),
	Vector3(-552.0, 0.0, 232.0),
	Vector3(-552.0, 0.0, 296.0),
	# Eastgate Centre & 4th St edge
	Vector3(116.0, 0.0, 234.0),
	Vector3(198.0, 0.0, 234.0),
	Vector3(198.0, 0.0, 298.0),
	Vector3(350.0, 0.0, -40.0),
	Vector3(412.0, 0.0, -40.0),
	# Mbare Musika shaded verge
	Vector3(-1496.0, 0.0, 3242.0),
	Vector3(-1404.0, 0.0, 3242.0),
	Vector3(-1496.0, 0.0, 3304.0),
	Vector3(-1404.0, 0.0, 3304.0),
]

# -----------------------------------------------------------------------------
# Ambient Harare Pedestrians, Crew NPCs & Shaded Rank Queues (24 NPCs)
# -----------------------------------------------------------------------------
const NPC_SPECS: Array[Dictionary] = [
	# --- CBD: Africa Unity Square, First Street Mall & Joina City ---
	{
		"id": "cbd_unity_munashe",
		"kind": "munashe_jeremy",
		"hub": "CBD",
		"mode": "walk",
		"speed_mps": 1.42,
		"waypoints": [
			Vector3(14.0, 0.0, 14.0),
			Vector3(50.0, 0.0, 14.0),
			Vector3(50.0, 0.0, 52.0),
			Vector3(14.0, 0.0, 52.0),
		],
	},
	{
		"id": "cbd_unity_tariro",
		"kind": "tariro",
		"hub": "CBD",
		"mode": "walk",
		"speed_mps": 1.35,
		"waypoints": [
			Vector3(52.0, 0.0, 50.0),
			Vector3(12.0, 0.0, 50.0),
			Vector3(12.0, 0.0, 16.0),
			Vector3(52.0, 0.0, 16.0),
		],
	},
	{"id": "cbd_unity_zrp_beat", "kind": "zrp_officer", "hub": "CBD", "mode": "idle", "pos": Vector3(8.0, 0.0, 26.0), "yaw_deg": 65.0},
	{
		"id": "cbd_first_st_gary",
		"kind": "gary",
		"hub": "CBD",
		"mode": "walk",
		"speed_mps": 1.38,
		"waypoints": [
			Vector3(-297.0, 0.0, -18.0),
			Vector3(-297.0, 0.0, 18.0),
			Vector3(-292.0, 0.0, 18.0),
			Vector3(-292.0, 0.0, -18.0),
		],
	},
	{"id": "cbd_first_st_tariro", "kind": "tariro", "hub": "CBD", "mode": "idle", "pos": Vector3(-298.5, 0.0, 4.0), "yaw_deg": -75.0},
	{
		"id": "cbd_joina_munashe",
		"kind": "munashe_jeremy",
		"hub": "CBD",
		"mode": "walk",
		"speed_mps": 1.45,
		"waypoints": [
			Vector3(-548.0, 0.0, 240.0),
			Vector3(-548.0, 0.0, 290.0),
			Vector3(-542.0, 0.0, 290.0),
			Vector3(-542.0, 0.0, 240.0),
		],
	},
	{
		"id": "cbd_samora_stroll_gary",
		"kind": "gary",
		"hub": "CBD",
		"mode": "walk",
		"speed_mps": 1.36,
		"waypoints": [
			Vector3(-190.0, 0.0, -315.0),
			Vector3(-75.0, 0.0, -342.0),
			Vector3(-75.0, 0.0, -348.0),
			Vector3(-190.0, 0.0, -321.0),
		],
	},
	# --- Eastgate Centre & Fourth Street Kombi Rank (with shaded queue) ---
	{
		"id": "eastgate_promenade_tariro",
		"kind": "tariro",
		"hub": "Eastgate",
		"mode": "walk",
		"speed_mps": 1.36,
		"waypoints": [
			Vector3(120.0, 0.0, 238.0),
			Vector3(196.0, 0.0, 238.0),
			Vector3(196.0, 0.0, 294.0),
			Vector3(120.0, 0.0, 294.0),
		],
	},
	{
		"id": "eastgate_promenade_gary",
		"kind": "gary",
		"hub": "Eastgate",
		"mode": "walk",
		"speed_mps": 1.40,
		"waypoints": [
			Vector3(194.0, 0.0, 292.0),
			Vector3(122.0, 0.0, 292.0),
			Vector3(122.0, 0.0, 240.0),
			Vector3(194.0, 0.0, 240.0),
		],
	},
	{"id": "eastgate_entrance_munashe", "kind": "munashe_jeremy", "hub": "Eastgate", "mode": "idle", "pos": Vector3(123.0, 0.0, 266.0), "yaw_deg": -90.0},
	{"id": "eastgate_zrp_guard", "kind": "zrp_officer", "hub": "Eastgate", "mode": "idle", "pos": Vector3(158.0, 0.0, 236.0), "yaw_deg": 180.0},
	{"id": "eastgate_shelter_q1", "kind": "tariro", "hub": "Eastgate", "mode": "idle", "pos": Vector3(118.2, 0.0, 254.2), "yaw_deg": -90.0},
	{"id": "eastgate_shelter_q2", "kind": "gary", "hub": "Eastgate", "mode": "idle", "pos": Vector3(118.2, 0.0, 256.8), "yaw_deg": -85.0},
	{
		"id": "fourth_st_rank_gary",
		"kind": "gary",
		"hub": "Eastgate",
		"mode": "walk",
		"speed_mps": 1.32,
		"waypoints": [
			Vector3(356.0, 0.0, -35.0),
			Vector3(406.0, 0.0, -35.0),
			Vector3(406.0, 0.0, -8.0),
			Vector3(356.0, 0.0, -8.0),
		],
	},
	# Shaded 4th Street Kombi Rank queue under Shelter_FourthSt_North
	{"id": "fourth_st_queue_1", "kind": "munashe_jeremy", "hub": "Eastgate", "mode": "idle", "pos": Vector3(368.8, 0.0, -32.2), "yaw_deg": 180.0},
	{"id": "fourth_st_queue_2", "kind": "tariro", "hub": "Eastgate", "mode": "idle", "pos": Vector3(371.4, 0.0, -32.2), "yaw_deg": 175.0},
	{"id": "fourth_st_queue_3", "kind": "gary", "hub": "Eastgate", "mode": "idle", "pos": Vector3(374.0, 0.0, -32.2), "yaw_deg": 185.0},
	# --- Mbare Musika Market & Shaded Rank Queue ---
	{
		"id": "mbare_musika_munashe",
		"kind": "munashe_jeremy",
		"hub": "Mbare Musika",
		"mode": "walk",
		"speed_mps": 1.44,
		"waypoints": [
			Vector3(-1490.0, 0.0, 3248.0),
			Vector3(-1412.0, 0.0, 3248.0),
			Vector3(-1412.0, 0.0, 3298.0),
			Vector3(-1490.0, 0.0, 3298.0),
		],
	},
	{
		"id": "mbare_musika_tariro",
		"kind": "tariro",
		"hub": "Mbare Musika",
		"mode": "walk",
		"speed_mps": 1.34,
		"waypoints": [
			Vector3(-1415.0, 0.0, 3296.0),
			Vector3(-1488.0, 0.0, 3296.0),
			Vector3(-1488.0, 0.0, 3250.0),
			Vector3(-1415.0, 0.0, 3250.0),
		],
	},
	{"id": "mbare_musika_gary", "kind": "gary", "hub": "Mbare Musika", "mode": "idle", "pos": Vector3(-1452.0, 0.0, 3250.0), "yaw_deg": 180.0},
	{
		"id": "mbare_musika_zrp_1",
		"kind": "zrp_officer",
		"hub": "Mbare Musika",
		"mode": "walk",
		"speed_mps": 1.25,
		"waypoints": [
			Vector3(-1406.0, 0.0, 3246.0),
			Vector3(-1406.0, 0.0, 3292.0),
		],
	},
	{"id": "mbare_musika_zrp_2", "kind": "zrp_officer", "hub": "Mbare Musika", "mode": "idle", "pos": Vector3(-1492.0, 0.0, 3272.0), "yaw_deg": 90.0},
	# Shaded Mbare Musika Kombi Queue under Shelter_Mbare_NorthRank
	{"id": "mbare_queue_1", "kind": "tariro", "hub": "Mbare Musika", "mode": "idle", "pos": Vector3(-1439.5, 0.0, 3244.0), "yaw_deg": 0.0},
	{"id": "mbare_queue_2", "kind": "munashe_jeremy", "hub": "Mbare Musika", "mode": "idle", "pos": Vector3(-1436.0, 0.0, 3244.0), "yaw_deg": 5.0},
]

# -----------------------------------------------------------------------------
# Runtime State
# -----------------------------------------------------------------------------
var _scene_cache: Dictionary = {}
var _audited_mat_cache: Dictionary = {}
var _skipped_assets: PackedStringArray = PackedStringArray()

var _traffic_root: Node3D
var _parked_root: Node3D
var _npc_root: Node3D
var _train_root: Node3D
var _street_root: Node3D
var _terrain_provider: Node = null

var _vehicles: Array[Dictionary] = []
var _parked_nodes: Array[Node3D] = []
var _npcs: Array[Dictionary] = []
var _shelter_nodes: Array[Node3D] = []

# NRZ Train runtime state
var _rail_waypoints: PackedVector3Array = PackedVector3Array()
var _rail_seg_lengths: PackedFloat32Array = PackedFloat32Array()
var _rail_total_len: float = 0.0
var _train_dist_m: float = 1150.0
var _train_cars: Array[Dictionary] = []
var _train_spot: SpotLight3D = null
var _train_glow_root: Node3D = null
var _train_snap_timer: float = 0.0

# Shared light & procedural PBR materials
var _headlight_mat: StandardMaterial3D
var _taillight_mat: StandardMaterial3D
var _beacon_red_mat: StandardMaterial3D
var _beacon_blue_mat: StandardMaterial3D
var _lens_mesh: SphereMesh
var _beacon_mesh: BoxMesh

var _is_night: bool = false
var _elapsed_time: float = 0.0
var _camera_refresh_accum: float = 0.0
var _night_poll_accum: float = 0.0
var _cached_focus_pos: Vector3 = Vector3.ZERO
var _has_focus_pos: bool = false


func _ready() -> void:
	add_to_group("harare_streetlights")
	_init_shared_light_resources()
	_ensure_containers()
	_resolve_terrain_provider()
	if spawn_on_ready:
		rebuild_living_world()
		call_deferred("_resnap_all_entities_to_ground")


func _process(delta: float) -> void:
	_elapsed_time += delta
	_camera_refresh_accum += delta
	if _camera_refresh_accum >= 0.45:
		_camera_refresh_accum = 0.0
		_refresh_focus_position()

	_night_poll_accum += delta
	if _night_poll_accum >= 2.0:
		_night_poll_accum = 0.0
		_poll_day_night_fallback()

	var night_active: bool = force_night_headlights or _is_night
	_update_vehicles(delta, night_active)
	_update_nrz_train(delta, night_active)
	_update_npcs(delta)


# -----------------------------------------------------------------------------
# Public API (Day/Night Hook, Ground Height Query & Rebuild)
# -----------------------------------------------------------------------------
## Called automatically by HarareDayNightCycle via group "harare_streetlights".
func set_dusk_active(enabled: bool) -> void:
	if _is_night == enabled:
		return
	_is_night = enabled
	_apply_night_state_to_all(force_night_headlights or _is_night)


func set_grid_powered(_enabled: bool) -> void:
	pass


func set_terrain_provider(provider: Node) -> void:
	_terrain_provider = provider
	_resnap_all_entities_to_ground()


## Unified terrain-conforming height query used by vehicles, NRZ train, street props & NPCs.
func get_ground_height(world_x: float, world_z: float) -> float:
	var base_y: float = 0.0
	var has_provider_y: bool = false

	if _terrain_provider != null and is_instance_valid(_terrain_provider):
		if _terrain_provider.has_method("get_ground_height"):
			base_y = float(_terrain_provider.call("get_ground_height", world_x, world_z))
			has_provider_y = true
		elif _terrain_provider.has_method("sample_height"):
			base_y = float(_terrain_provider.call("sample_height", world_x, world_z))
			has_provider_y = true

	if enable_ground_snap and is_inside_tree():
		var w3d: World3D = get_world_3d()
		if w3d != null and w3d.direct_space_state != null:
			var origin: Vector3 = Vector3(world_x, base_y + GROUND_RAY_HALF_HEIGHT, world_z)
			var target: Vector3 = Vector3(world_x, base_y - GROUND_RAY_HALF_HEIGHT, world_z)
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, target, WORLD_COLLISION_MASK)
			query.collide_with_areas = false
			query.collide_with_bodies = true
			var hit: Dictionary = w3d.direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				var hit_pos: Vector3 = hit["position"] as Vector3
				return hit_pos.y

	if has_provider_y:
		return base_y
	return 0.0


static func latlon_to_world(lat: float, lon: float) -> Vector3:
	var m_per_deg_lon: float = 111320.0 * cos(deg_to_rad(ORIGIN_LAT))
	return Vector3(
		(lon - ORIGIN_LON) * m_per_deg_lon,
		0.0,
		-(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	)


func rebuild_living_world() -> Dictionary:
	if _headlight_mat == null:
		_init_shared_light_resources()
	_ensure_containers()
	_clear_spawned()
	_skipped_assets.clear()
	_resolve_terrain_provider()
	_refresh_focus_position()

	var cruising_count: int = _spawn_cruising_traffic()
	var parked_count: int = _spawn_parked_vehicles(cruising_count)
	var npc_count: int = _spawn_ambient_npcs()
	var train_cars_count: int = _spawn_nrz_train() if enable_nrz_train else 0
	var street_counts: Dictionary = _spawn_harare_street_details() if enable_street_details else {"jacarandas": 0, "shelters": 0}

	_apply_night_state_to_all(force_night_headlights or _is_night)

	var summary: Dictionary = {
		"cruising_vehicles": cruising_count,
		"parked_vehicles": parked_count,
		"total_vehicles": cruising_count + parked_count,
		"npcs": npc_count,
		"nrz_train_cars": train_cars_count,
		"jacaranda_trees": int(street_counts.get("jacarandas", 0)),
		"kombi_shelters": int(street_counts.get("shelters", 0)),
		"routes": TRAFFIC_ROUTES.size(),
		"skipped_assets": _skipped_assets,
	}
	living_world_ready.emit(summary)
	return summary


func get_runtime_summary() -> Dictionary:
	return {
		"cruising_vehicles": _vehicles.size(),
		"parked_vehicles": _parked_nodes.size(),
		"npcs": _npcs.size(),
		"nrz_train_cars": _train_cars.size(),
		"kombi_shelters": _shelter_nodes.size(),
		"jacaranda_trees": JACARANDA_POSITIONS.size() if enable_street_details else 0,
		"night_headlights": force_night_headlights or _is_night,
		"skipped_assets": _skipped_assets,
	}


# -----------------------------------------------------------------------------
# Container, Terrain Discovery & Shared Resource Setup
# -----------------------------------------------------------------------------
func _ensure_containers() -> void:
	_traffic_root = _get_or_create_container("CruisingTraffic")
	_parked_root = _get_or_create_container("ParkedVehicles")
	_npc_root = _get_or_create_container("AmbientNPCs")
	_train_root = _get_or_create_container("NRZTrain")
	_street_root = _get_or_create_container("HarareStreetLife")


func _get_or_create_container(node_name: String) -> Node3D:
	var existing: Node3D = get_node_or_null(node_name) as Node3D
	if existing != null:
		return existing
	var created: Node3D = Node3D.new()
	created.name = node_name
	add_child(created)
	return created


func _resolve_terrain_provider() -> void:
	if not terrain_node_path.is_empty():
		var explicit_node: Node = get_node_or_null(terrain_node_path)
		if explicit_node != null:
			_terrain_provider = explicit_node
			return

	if not is_inside_tree():
		return

	var terrain_group_nodes: Array[Node] = get_tree().get_nodes_in_group("harare_terrain")
	for cand: Node in terrain_group_nodes:
		if cand.has_method("get_ground_height") or cand.has_method("sample_height"):
			_terrain_provider = cand
			return

	var root: Node = get_tree().current_scene
	if root != null:
		for candidate_name: String in ["HarareTerrain", "HarareTerrainFoundation", "V3Terrain"]:
			var found: Node = root.find_child(candidate_name, true, false)
			if found != null and (found.has_method("get_ground_height") or found.has_method("sample_height")):
				_terrain_provider = found
				return


func _clear_spawned() -> void:
	_vehicles.clear()
	_parked_nodes.clear()
	_npcs.clear()
	_shelter_nodes.clear()
	_train_cars.clear()
	_train_spot = null
	_train_glow_root = null
	for container: Node3D in [_traffic_root, _parked_root, _npc_root, _train_root, _street_root]:
		if container == null:
			continue
		for child: Node in container.get_children():
			child.queue_free()


func _init_shared_light_resources() -> void:
	_headlight_mat = StandardMaterial3D.new()
	_headlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_headlight_mat.albedo_color = Color(1.0, 0.96, 0.84)
	_headlight_mat.emission_enabled = true
	_headlight_mat.emission = Color(1.0, 0.95, 0.80)
	_headlight_mat.emission_energy_multiplier = 2.6

	_taillight_mat = StandardMaterial3D.new()
	_taillight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_taillight_mat.albedo_color = Color(1.0, 0.14, 0.10)
	_taillight_mat.emission_enabled = true
	_taillight_mat.emission = Color(1.0, 0.10, 0.08)
	_taillight_mat.emission_energy_multiplier = 2.0

	_beacon_red_mat = StandardMaterial3D.new()
	_beacon_red_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_red_mat.albedo_color = Color(1.0, 0.08, 0.08)
	_beacon_red_mat.emission_enabled = true
	_beacon_red_mat.emission = Color(1.0, 0.08, 0.08)
	_beacon_red_mat.emission_energy_multiplier = 3.0

	_beacon_blue_mat = StandardMaterial3D.new()
	_beacon_blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_blue_mat.albedo_color = Color(0.10, 0.42, 1.0)
	_beacon_blue_mat.emission_enabled = true
	_beacon_blue_mat.emission = Color(0.10, 0.42, 1.0)
	_beacon_blue_mat.emission_energy_multiplier = 3.0

	_lens_mesh = SphereMesh.new()
	_lens_mesh.radius = 0.09
	_lens_mesh.height = 0.18
	_lens_mesh.radial_segments = 8
	_lens_mesh.rings = 4

	_beacon_mesh = BoxMesh.new()
	_beacon_mesh.size = Vector3(0.32, 0.10, 0.16)


# -----------------------------------------------------------------------------
# Procedural Matte PBR Texture Generator (Zero Glare, Full Texture Detail)
# -----------------------------------------------------------------------------
static func _make_textured_matte_material(
	base_col: Color,
	accent_col: Color,
	pattern: String,
	roughness_val: float,
	metallic_val: float = 0.0,
	uv_scale: Vector3 = Vector3.ONE
) -> StandardMaterial3D:
	var size: int = 64
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in size:
		for x: int in size:
			var h: int = ((x * 374761393 + y * 668265263) ^ (x * y * 1274126177)) & 255
			var grain: float = (float(h) / 255.0 - 0.5) * 0.12
			var col: Color = base_col
			if pattern == "nrz_livery":
				# Maroon upper/lower body with crisp NRZ ochre-yellow waist stripe
				if y >= 26 and y <= 36:
					col = accent_col
				elif y == 25 or y == 37:
					col = Color(0.12, 0.11, 0.11)
			elif pattern == "nrz_coach":
				# NRZ cream upper, maroon lower, ochre trim stripe & dark window band
				if y >= 14 and y <= 28 and (x % 16) >= 3 and (x % 16) <= 12:
					col = Color(0.11, 0.14, 0.18)
				elif y >= 34 and y <= 39:
					col = accent_col
				elif y > 39:
					col = Color(0.42, 0.11, 0.12)
			elif pattern == "corrugated":
				var wave: float = sin(float(x) * 0.98) * 0.09
				col = base_col.lerp(accent_col, clampf(0.5 + wave * 3.0, 0.0, 1.0))
			elif pattern == "bark":
				var ridge: float = sin(float(x) * 0.72 + sin(float(y) * 0.25)) * 0.5 + 0.5
				col = base_col.lerp(accent_col, ridge * 0.55)
			elif pattern == "jacaranda":
				var d: float = sin(float(x) * 0.45) * cos(float(y) * 0.45)
				col = base_col.lerp(accent_col, clampf(0.45 + d * 0.45, 0.0, 1.0))
			elif pattern == "ballast":
				col = base_col.lerp(accent_col, float(h) / 255.0)
			col.r = clampf(col.r + grain, 0.0, 1.0)
			col.g = clampf(col.g + grain, 0.0, 1.0)
			col.b = clampf(col.b + grain, 0.0, 1.0)
			img.set_pixel(x, y, col)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = clampf(roughness_val, 0.24, 0.96)
	mat.metallic = clampf(metallic_val, 0.0, 0.5)
	mat.metallic_specular = 0.16 if roughness_val >= 0.70 else 0.24
	mat.clearcoat_enabled = false
	mat.uv1_scale = uv_scale
	return mat


# -----------------------------------------------------------------------------
# Safe GLB Loading & Zero-Glare Full-Texture Material Audit
# -----------------------------------------------------------------------------
func _load_glb_scene(filename: String, search_dirs: PackedStringArray) -> PackedScene:
	if _scene_cache.has(filename):
		return _scene_cache[filename] as PackedScene

	for dir_path: String in search_dirs:
		var candidate: String = dir_path.path_join(filename)
		if ResourceLoader.exists(candidate):
			var res: Resource = ResourceLoader.load(candidate)
			if res is PackedScene:
				_scene_cache[filename] = res
				return res as PackedScene

	_scene_cache[filename] = null
	if not _skipped_assets.has(filename):
		_skipped_assets.append(filename)
		if verbose_logging:
			push_warning("V3HarareLife: GLB not found, skipping gracefully -> %s" % filename)
	return null


func _configure_mesh_and_audit_materials(root: Node, vis_end_m: float, cast_shadows: bool, is_npc: bool, asset_key: String) -> void:
	var stack: Array[Node] = [root]
	var shadow_mode: GeometryInstance3D.ShadowCastingSetting = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is GeometryInstance3D:
			var gi: GeometryInstance3D = node as GeometryInstance3D
			gi.visibility_range_end = vis_end_m
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			gi.cast_shadow = shadow_mode
		if node is MeshInstance3D:
			var mi: MeshInstance3D = node as MeshInstance3D
			if mi.mesh != null:
				var surf_count: int = mi.mesh.get_surface_count()
				for s_idx: int in surf_count:
					var active_mat: Material = mi.get_active_material(s_idx)
					if active_mat is StandardMaterial3D:
						var audited: StandardMaterial3D = _get_audited_material(
							active_mat as StandardMaterial3D,
							is_npc,
							asset_key
						)
						mi.set_surface_override_material(s_idx, audited)
		for child: Node in node.get_children():
			stack.append(child)


func _get_audited_material(src: StandardMaterial3D, is_npc: bool, asset_key: String) -> StandardMaterial3D:
	var mat_name: String = src.resource_name.to_lower()
	var cache_key: String = "%s::%s::%d" % [asset_key, mat_name, src.get_instance_id()]
	if _audited_mat_cache.has(cache_key):
		return _audited_mat_cache[cache_key] as StandardMaterial3D

	var dup: StandardMaterial3D = src.duplicate() as StandardMaterial3D
	dup.roughness_texture = null
	dup.metallic_texture = null
	dup.clearcoat_enabled = false
	dup.rim_enabled = false

	if is_npc:
		var target_rough: float = maxf(npc_min_roughness, 0.72)
		if "skin" in mat_name:
			target_rough = maxf(npc_min_roughness, 0.76)
		elif "eye" in mat_name:
			target_rough = maxf(npc_min_roughness, 0.72)
		else:
			target_rough = maxf(npc_min_roughness + 0.06, 0.84)
		dup.roughness = clampf(target_rough, 0.72, 0.98)
		dup.metallic = 0.0
		dup.metallic_specular = 0.12
	else:
		if "rubber" in mat_name or "tire" in mat_name or "dash" in mat_name or "seat" in mat_name or "matte" in mat_name or "canopy" in mat_name or "bumper" in mat_name or "tarp" in mat_name or "crate" in mat_name:
			dup.roughness = 0.80
			dup.metallic = 0.0
			dup.metallic_specular = 0.14
		elif "glass" in mat_name:
			dup.roughness = 0.24
			dup.metallic = 0.0
			dup.metallic_specular = 0.30
		elif "chrome" in mat_name or "alloy" in mat_name or "rotor" in mat_name or "mirror" in mat_name:
			dup.roughness = 0.36
			dup.metallic = 0.50
			dup.metallic_specular = 0.30
		else:
			dup.roughness = clampf(vehicle_paint_roughness, 0.35, 0.45)
			dup.metallic = 0.12
			dup.metallic_specular = 0.26

	_audited_mat_cache[cache_key] = dup
	return dup


# -----------------------------------------------------------------------------
# NRZ Harare Train (Locomotive + 3 Coaches + Terrain-Conformed Track Bed)
# -----------------------------------------------------------------------------
func _spawn_nrz_train() -> int:
	_rail_waypoints = PackedVector3Array()
	for pt: Vector3 in NRZ_RAIL_WAYPOINTS:
		_rail_waypoints.append(pt)
	_rail_seg_lengths = _compute_loop_segments(_rail_waypoints)
	_rail_total_len = 0.0
	for seg_l: float in _rail_seg_lengths:
		_rail_total_len += seg_l
	if _rail_total_len <= 1.0:
		return 0

	# Build lightweight terrain-conformed gravel ballast & dual steel rail track.
	_build_nrz_track_ribbon()

	# Shared matte PBR materials for the NRZ consist (zero glare, full procedural texture).
	var loco_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.46, 0.11, 0.12), Color(0.84, 0.62, 0.14), "nrz_livery", 0.62, 0.15
	)
	var coach_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.82, 0.79, 0.70), Color(0.82, 0.60, 0.15), "nrz_coach", 0.66, 0.08
	)
	var freight_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.45, 0.22, 0.16), Color(0.35, 0.17, 0.12), "corrugated", 0.78, 0.06, Vector3(3.0, 1.0, 1.0)
	)
	var chassis_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.14, 0.14, 0.15), Color(0.10, 0.10, 0.11), "ballast", 0.84, 0.12
	)
	var roof_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.32, 0.33, 0.35), Color(0.24, 0.25, 0.27), "corrugated", 0.76, 0.10
	)
	var glass_mat: StandardMaterial3D = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.12, 0.16, 0.20)
	glass_mat.roughness = 0.26
	glass_mat.metallic = 0.0
	glass_mat.metallic_specular = 0.28

	for spec: Dictionary in NRZ_CONSIST_SPECS:
		var car_node: Node3D = Node3D.new()
		car_node.name = str(spec["id"])
		var kind: String = str(spec["kind"])
		var car_len: float = float(spec["length"])

		# Heavy matte undercarriage + dual bogies
		_add_train_box(car_node, "Chassis", Vector3(2.9, 0.55, car_len - 0.3), Vector3(0.0, 0.65, 0.0), chassis_mat)
		_add_train_box(car_node, "BogieFront", Vector3(2.55, 0.62, 2.5), Vector3(0.0, 0.36, float(spec["bogie_half"])), chassis_mat)
		_add_train_box(car_node, "BogieRear", Vector3(2.55, 0.62, 2.5), Vector3(0.0, 0.36, -float(spec["bogie_half"])), chassis_mat)

		if kind == "loco":
			# NRZ DE10A diesel-electric body, forward cab, roof exhaust & cowcatcher
			_add_train_box(car_node, "EngineHood", Vector3(2.75, 2.35, car_len - 3.6), Vector3(0.0, 2.10, -1.2), loco_mat)
			_add_train_box(car_node, "DriverCab", Vector3(2.95, 2.65, 3.2), Vector3(0.0, 2.25, car_len * 0.5 - 2.3), loco_mat)
			_add_train_box(car_node, "CabWindshield", Vector3(2.65, 0.85, 0.14), Vector3(0.0, 2.85, car_len * 0.5 - 0.68), glass_mat)
			_add_train_box(car_node, "RoofUnit", Vector3(2.35, 0.38, car_len - 2.0), Vector3(0.0, 3.45, -0.3), roof_mat)
			_add_train_box(car_node, "Cowcatcher", Vector3(2.85, 0.58, 0.72), Vector3(0.0, 0.48, car_len * 0.5 + 0.15), chassis_mat)

			# Warm night headlight beam (single shadowless SpotLight3D) + glowing lenses
			var spot: SpotLight3D = SpotLight3D.new()
			spot.name = "NRZHeadlightBeam"
			spot.position = Vector3(0.0, 2.35, car_len * 0.5 + 0.25)
			spot.rotation_degrees = Vector3(-7.0, 180.0, 0.0)
			spot.light_color = Color(1.0, 0.90, 0.68)
			spot.light_energy = 4.2
			spot.spot_range = 42.0
			spot.spot_attenuation = 1.25
			spot.spot_angle = 32.0
			spot.shadow_enabled = false
			spot.visible = false
			car_node.add_child(spot)
			_train_spot = spot

			var glow_root: Node3D = Node3D.new()
			glow_root.name = "NRZNightLenses"
			glow_root.visible = false
			car_node.add_child(glow_root)
			_train_glow_root = glow_root

			for hl_pos: Vector3 in [
				Vector3(0.0, 3.15, car_len * 0.5 - 0.62),
				Vector3(-0.92, 1.32, car_len * 0.5 - 0.12),
				Vector3(0.92, 1.32, car_len * 0.5 - 0.12),
			]:
				var hl: MeshInstance3D = MeshInstance3D.new()
				hl.mesh = _lens_mesh
				hl.scale = Vector3(1.5, 1.5, 0.8)
				hl.material_override = _headlight_mat
				hl.position = hl_pos
				hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				hl.visibility_range_end = train_visibility_end_m
				glow_root.add_child(hl)
		elif kind == "passenger":
			_add_train_box(car_node, "CoachBody", Vector3(2.92, 2.55, car_len - 0.5), Vector3(0.0, 2.20, 0.0), coach_mat)
			_add_train_box(car_node, "CoachRoof", Vector3(2.72, 0.30, car_len - 0.6), Vector3(0.0, 3.58, 0.0), roof_mat)
		else:
			# Freight boxcar with ribbed oxide-red walls & rear red marker lights
			_add_train_box(car_node, "FreightBody", Vector3(2.94, 2.70, car_len - 0.5), Vector3(0.0, 2.28, 0.0), freight_mat)
			_add_train_box(car_node, "FreightRoof", Vector3(2.98, 0.22, car_len - 0.4), Vector3(0.0, 3.70, 0.0), roof_mat)
			for tl_x: float in [-0.95, 0.95]:
				var tl: MeshInstance3D = MeshInstance3D.new()
				tl.mesh = _lens_mesh
				tl.scale = Vector3(1.2, 1.2, 0.6)
				tl.material_override = _taillight_mat
				tl.position = Vector3(tl_x, 1.45, -car_len * 0.5 + 0.15)
				tl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				tl.visibility_range_end = train_visibility_end_m
				car_node.add_child(tl)

		_train_root.add_child(car_node)
		_train_cars.append({
			"node": car_node,
			"offset_m": float(spec["offset_m"]),
			"bogie_half": float(spec["bogie_half"]),
			"ground_y": RAIL_SURFACE_OFFSET_Y,
			"target_pitch": 0.0,
		})

	_position_nrz_train_immediate()
	return _train_cars.size()


func _add_train_box(parent: Node3D, part_name: String, box_size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = part_name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = train_visibility_end_m
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _build_nrz_track_ribbon() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ballast_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.32, 0.30, 0.28), Color(0.22, 0.21, 0.20), "ballast", 0.92, 0.0, Vector3(2.0, 240.0, 1.0)
	)
	var half_w: float = 2.1
	var step_m: float = 24.0
	var sample_count: int = maxi(int(_rail_total_len / step_m), 16)

	var ring_l: Array[Vector3] = []
	var ring_r: Array[Vector3] = []
	for i: int in sample_count + 1:
		var d: float = fposmod(float(i) * (_rail_total_len / float(sample_count)), _rail_total_len)
		var s: Dictionary = _sample_loop_position(_rail_waypoints, _rail_seg_lengths, d)
		var p: Vector3 = s["pos"] as Vector3
		var fwd: Vector3 = s["dir"] as Vector3
		var right: Vector3 = Vector3(fwd.z, 0.0, -fwd.x).normalized()
		var gy: float = get_ground_height(p.x, p.z) + 0.08
		ring_l.append(Vector3(p.x - right.x * half_w, gy, p.z - right.z * half_w))
		ring_r.append(Vector3(p.x + right.x * half_w, gy, p.z + right.z * half_w))

	for i: int in sample_count:
		var v0: float = float(i) / float(sample_count)
		var v1: float = float(i + 1) / float(sample_count)
		var a: Vector3 = ring_l[i]
		var b: Vector3 = ring_r[i]
		var c: Vector3 = ring_r[i + 1]
		var d_pt: Vector3 = ring_l[i + 1]
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v0))
		st.add_vertex(a)
		st.set_uv(Vector2(1.0, v0))
		st.add_vertex(b)
		st.set_uv(Vector2(1.0, v1))
		st.add_vertex(c)
		st.set_uv(Vector2(0.0, v0))
		st.add_vertex(a)
		st.set_uv(Vector2(1.0, v1))
		st.add_vertex(c)
		st.set_uv(Vector2(0.0, v1))
		st.add_vertex(d_pt)

	var track_mi: MeshInstance3D = MeshInstance3D.new()
	track_mi.name = "NRZTrackBed"
	track_mi.mesh = st.commit()
	track_mi.material_override = ballast_mat
	track_mi.visibility_range_end = train_visibility_end_m
	track_mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	track_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_train_root.add_child(track_mi)


func _position_nrz_train_immediate() -> void:
	if _train_cars.is_empty() or _rail_total_len <= 1.0:
		return
	for car: Dictionary in _train_cars:
		var node: Node3D = car["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var car_d: float = fposmod(_train_dist_m - float(car["offset_m"]), _rail_total_len)
		var sample: Dictionary = _sample_loop_position(_rail_waypoints, _rail_seg_lengths, car_d)
		var pos: Vector3 = sample["pos"] as Vector3
		var dir: Vector3 = sample["dir"] as Vector3
		var gy: float = get_ground_height(pos.x, pos.z) + RAIL_SURFACE_OFFSET_Y
		pos.y = gy
		car["ground_y"] = gy
		node.position = pos
		node.rotation.y = atan2(dir.x, dir.z)


func _update_nrz_train(delta: float, night_active: bool) -> void:
	if _train_cars.is_empty() or _rail_total_len <= 1.0:
		return

	_train_dist_m = fposmod(_train_dist_m + train_speed_mps * delta, _rail_total_len)

	var loco_node: Node3D = _train_cars[0]["node"] as Node3D
	var loco_dist_sq: float = _distance_sq_to_focus(loco_node.global_position) if is_instance_valid(loco_node) else 0.0
	var light_rad_sq: float = train_headlight_radius_m * train_headlight_radius_m

	if _train_glow_root != null and _train_glow_root.visible != night_active:
		_train_glow_root.visible = night_active
	if _train_spot != null:
		var want_spot: bool = night_active and (not _has_focus_pos or loco_dist_sq <= light_rad_sq)
		if _train_spot.visible != want_spot:
			_train_spot.visible = want_spot

	# Always advance train distance so schedule stays continuous, but only snap/transform when near camera.
	var train_sim_rad_sq: float = (train_visibility_end_m + 120.0) * (train_visibility_end_m + 120.0)
	if _has_focus_pos and loco_dist_sq > train_sim_rad_sq:
		var head_sample: Dictionary = _sample_loop_position(_rail_waypoints, _rail_seg_lengths, _train_dist_m)
		loco_node.position = head_sample["pos"] as Vector3
		return

	_train_snap_timer += delta
	var do_snap: bool = enable_ground_snap and _train_snap_timer >= ground_snap_interval_s
	if do_snap:
		_train_snap_timer = 0.0

	for car: Dictionary in _train_cars:
		var node: Node3D = car["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var car_d: float = fposmod(_train_dist_m - float(car["offset_m"]), _rail_total_len)
		var sample: Dictionary = _sample_loop_position(_rail_waypoints, _rail_seg_lengths, car_d)
		var pos: Vector3 = sample["pos"] as Vector3
		var dir: Vector3 = sample["dir"] as Vector3

		if do_snap:
			var gy: float = get_ground_height(pos.x, pos.z) + RAIL_SURFACE_OFFSET_Y
			car["ground_y"] = gy
			var half_b: float = float(car["bogie_half"])
			var front_h: float = get_ground_height(pos.x + dir.x * half_b, pos.z + dir.z * half_b)
			var rear_h: float = get_ground_height(pos.x - dir.x * half_b, pos.z - dir.z * half_b)
			car["target_pitch"] = clampf(-atan2(front_h - rear_h, half_b * 2.0), -0.20, 0.20)

		pos.y = lerpf(node.position.y, float(car["ground_y"]), clampf(12.0 * delta, 0.0, 1.0))
		node.position = pos
		node.rotation.y = lerp_angle(node.rotation.y, atan2(dir.x, dir.z), clampf(8.0 * delta, 0.0, 1.0))
		node.rotation.x = lerpf(node.rotation.x, float(car["target_pitch"]), clampf(8.0 * delta, 0.0, 1.0))


# -----------------------------------------------------------------------------
# Extra Harare Street Life (MultiMesh Jacarandas & Shaded Kombi Rank Shelters)
# -----------------------------------------------------------------------------
func _spawn_harare_street_details() -> Dictionary:
	var jac_count: int = _spawn_jacaranda_multimesh()
	var shelter_count: int = _spawn_kombi_rank_shelters()
	return {"jacarandas": jac_count, "shelters": shelter_count}


func _spawn_jacaranda_multimesh() -> int:
	var count: int = JACARANDA_POSITIONS.size()
	if count == 0:
		return 0

	var bark_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.28, 0.22, 0.18), Color(0.18, 0.14, 0.11), "bark", 0.90, 0.0, Vector3(2.0, 3.0, 1.0)
	)
	var blossom_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.54, 0.36, 0.78), Color(0.32, 0.44, 0.28), "jacaranda", 0.84, 0.0, Vector3(3.0, 3.0, 1.0)
	)

	var trunk_mesh: CylinderMesh = CylinderMesh.new()
	trunk_mesh.top_radius = 0.20
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 4.2
	trunk_mesh.radial_segments = 7
	trunk_mesh.rings = 1

	var canopy_mesh: SphereMesh = SphereMesh.new()
	canopy_mesh.radius = 2.8
	canopy_mesh.height = 3.2
	canopy_mesh.radial_segments = 10
	canopy_mesh.rings = 6

	var trunk_mm: MultiMesh = MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = trunk_mesh
	trunk_mm.instance_count = count

	var canopy_mm: MultiMesh = MultiMesh.new()
	canopy_mm.transform_format = MultiMesh.TRANSFORM_3D
	canopy_mm.mesh = canopy_mesh
	canopy_mm.instance_count = count * 2

	for i: int in count:
		var p: Vector3 = JACARANDA_POSITIONS[i]
		var gy: float = get_ground_height(p.x, p.z)
		var yaw: float = float(i) * 1.17
		var scale_f: float = 0.88 + fposmod(float(i) * 0.23, 0.30)

		var t_basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3(scale_f, scale_f, scale_f))
		trunk_mm.set_instance_transform(i, Transform3D(t_basis, Vector3(p.x, gy + 2.1 * scale_f, p.z)))

		var c1_basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3(1.15 * scale_f, 0.82 * scale_f, 1.10 * scale_f))
		canopy_mm.set_instance_transform(i * 2, Transform3D(c1_basis, Vector3(p.x, gy + 4.9 * scale_f, p.z)))

		var off_x: float = cos(yaw) * 1.15 * scale_f
		var off_z: float = sin(yaw) * 1.15 * scale_f
		var c2_basis: Basis = Basis(Vector3.UP, yaw + 0.9).scaled(Vector3(0.88 * scale_f, 0.72 * scale_f, 0.92 * scale_f))
		canopy_mm.set_instance_transform(i * 2 + 1, Transform3D(c2_basis, Vector3(p.x + off_x, gy + 4.35 * scale_f, p.z + off_z)))

	var trunk_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	trunk_mmi.name = "JacarandaTrunks"
	trunk_mmi.multimesh = trunk_mm
	trunk_mmi.material_override = bark_mat
	trunk_mmi.visibility_range_end = street_detail_visibility_end_m
	trunk_mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	trunk_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_street_root.add_child(trunk_mmi)

	var canopy_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	canopy_mmi.name = "JacarandaBlossoms"
	canopy_mmi.multimesh = canopy_mm
	canopy_mmi.material_override = blossom_mat
	canopy_mmi.visibility_range_end = street_detail_visibility_end_m
	canopy_mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	canopy_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_street_root.add_child(canopy_mmi)

	return count


func _spawn_kombi_rank_shelters() -> int:
	var roof_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.52, 0.55, 0.56), Color(0.36, 0.39, 0.40), "corrugated", 0.76, 0.14, Vector3(4.0, 1.0, 1.0)
	)
	var pole_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.18, 0.32, 0.24), Color(0.13, 0.23, 0.17), "ballast", 0.80, 0.08
	)
	var bench_mat: StandardMaterial3D = _make_textured_matte_material(
		Color(0.42, 0.38, 0.34), Color(0.34, 0.31, 0.28), "ballast", 0.88, 0.0
	)

	var spawned: int = 0
	for spec: Dictionary in KOMBI_SHELTER_SPECS:
		var holder: Node3D = Node3D.new()
		holder.name = str(spec["id"])
		var pos: Vector3 = spec["pos"] as Vector3
		pos.y = get_ground_height(pos.x, pos.z) + SIDEWALK_SURFACE_OFFSET_Y
		holder.position = pos
		holder.rotation_degrees.y = float(spec["yaw_deg"])

		var w: float = float(spec["width"])
		var d: float = float(spec["depth"])

		# Sloped corrugated shade canopy
		var roof_mi: MeshInstance3D = MeshInstance3D.new()
		var roof_box: BoxMesh = BoxMesh.new()
		roof_box.size = Vector3(w, 0.12, d)
		roof_mi.mesh = roof_box
		roof_mi.material_override = roof_mat
		roof_mi.position = Vector3(0.0, 2.85, 0.0)
		roof_mi.rotation_degrees.x = -6.0
		roof_mi.visibility_range_end = street_detail_visibility_end_m
		roof_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(roof_mi)

		# Support posts along the rear/sides
		var pole_mesh: BoxMesh = BoxMesh.new()
		pole_mesh.size = Vector3(0.14, 2.85, 0.14)
		for px: float in [-w * 0.44, 0.0, w * 0.44]:
			var post: MeshInstance3D = MeshInstance3D.new()
			post.mesh = pole_mesh
			post.material_override = pole_mat
			post.position = Vector3(px, 1.425, -d * 0.36)
			post.visibility_range_end = street_detail_visibility_end_m
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(post)

		# Concrete commuter waiting bench under shade
		var bench_mi: MeshInstance3D = MeshInstance3D.new()
		var bench_box: BoxMesh = BoxMesh.new()
		bench_box.size = Vector3(w * 0.78, 0.48, 0.52)
		bench_mi.mesh = bench_box
		bench_mi.material_override = bench_mat
		bench_mi.position = Vector3(0.0, 0.24, -d * 0.22)
		bench_mi.visibility_range_end = street_detail_visibility_end_m
		bench_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(bench_mi)

		_street_root.add_child(holder)
		_shelter_nodes.append(holder)
		spawned += 1

	return spawned


# -----------------------------------------------------------------------------
# Vehicle Spawning & Terrain-Conforming Simulation
# -----------------------------------------------------------------------------
func _spawn_cruising_traffic() -> int:
	var spawned: int = 0
	for route: Dictionary in TRAFFIC_ROUTES:
		var raw_pts: Array = route.get("waypoints", [])
		if raw_pts.size() < 2:
			continue
		var waypoints: PackedVector3Array = PackedVector3Array()
		for pt: Variant in raw_pts:
			waypoints.append(pt as Vector3)

		var seg_lengths: PackedFloat32Array = _compute_loop_segments(waypoints)
		var total_len: float = 0.0
		for seg_l: float in seg_lengths:
			total_len += seg_l
		if total_len <= 0.1:
			continue

		var route_vehicles: Array = route.get("vehicles", [])
		for idx: int in route_vehicles.size():
			if spawned >= max_active_vehicles:
				return spawned
			var v_cfg: Dictionary = route_vehicles[idx] as Dictionary
			var kind: String = str(v_cfg.get("kind", "harare_kombi"))
			if not VEHICLE_SPECS.has(kind):
				continue
			var spec: Dictionary = VEHICLE_SPECS[kind] as Dictionary
			var packed: PackedScene = _load_glb_scene(str(spec["file"]), vehicle_search_dirs)
			if packed == null:
				continue

			var holder: Node3D = Node3D.new()
			holder.name = "%s_%s_%d" % [str(route.get("id", "route")), kind, idx]
			var visual: Node = packed.instantiate()
			if visual is Node3D:
				(visual as Node3D).position.y = float(spec.get("y_offset", 0.0))
			_configure_mesh_and_audit_materials(visual, vehicle_visibility_end_m, vehicle_cast_shadows, false, kind)
			holder.add_child(visual)

			var light_rig: Dictionary = _attach_vehicle_lights(holder, spec)
			_traffic_root.add_child(holder)

			var phase: float = clampf(float(v_cfg.get("phase", 0.0)), 0.0, 0.999)
			var start_dist: float = phase * total_len
			var sample: Dictionary = _sample_loop_position(waypoints, seg_lengths, start_dist)
			var start_pos: Vector3 = sample["pos"] as Vector3
			var start_dir: Vector3 = sample["dir"] as Vector3
			var start_y: float = get_ground_height(start_pos.x, start_pos.z) + ROAD_SURFACE_OFFSET_Y
			start_pos.y = start_y
			holder.position = start_pos
			holder.rotation.y = atan2(start_dir.x, start_dir.z)

			_vehicles.append({
				"node": holder,
				"waypoints": waypoints,
				"wp_idx": int(sample["next_idx"]),
				"speed": float(spec.get("speed_mps", 11.5)) * float(v_cfg.get("speed_scale", 1.0)),
				"turn_rate": float(spec.get("turn_rate", 4.0)),
				"wheelbase_half": float(spec.get("wheelbase_half", 1.55)),
				"spot": light_rig["spot"],
				"glow_root": light_rig["glow_root"],
				"beacon_red": light_rig["beacon_red"],
				"beacon_blue": light_rig["beacon_blue"],
				"ground_y": start_y,
				"target_pitch": 0.0,
				"snap_timer": fposmod(float(spawned) * 0.04, ground_snap_interval_s),
				"phase_seed": float(spawned) * 1.37,
			})
			spawned += 1
	return spawned


func _spawn_parked_vehicles(already_spawned: int) -> int:
	var spawned: int = 0
	for p_cfg: Dictionary in PARKED_VEHICLES:
		if already_spawned + spawned >= max_active_vehicles:
			break
		var kind: String = str(p_cfg.get("kind", "harare_kombi"))
		if not VEHICLE_SPECS.has(kind):
			continue
		var spec: Dictionary = VEHICLE_SPECS[kind] as Dictionary
		var packed: PackedScene = _load_glb_scene(str(spec["file"]), vehicle_search_dirs)
		if packed == null:
			continue

		var holder: Node3D = Node3D.new()
		holder.name = str(p_cfg.get("id", "parked_%d" % spawned))
		var pos: Vector3 = p_cfg.get("pos", Vector3.ZERO) as Vector3
		pos.y = get_ground_height(pos.x, pos.z) + ROAD_SURFACE_OFFSET_Y
		holder.position = pos
		holder.rotation_degrees.y = float(p_cfg.get("yaw_deg", 0.0))

		var visual: Node = packed.instantiate()
		if visual is Node3D:
			(visual as Node3D).position.y = float(spec.get("y_offset", 0.0))
		_configure_mesh_and_audit_materials(visual, vehicle_visibility_end_m, vehicle_cast_shadows, false, kind)
		holder.add_child(visual)
		_parked_root.add_child(holder)
		_parked_nodes.append(holder)
		spawned += 1
	return spawned


func _attach_vehicle_lights(holder: Node3D, spec: Dictionary) -> Dictionary:
	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = "HeadlightBeam"
	spot.position = spec.get("spot_pos", Vector3(0.0, 0.9, 2.4)) as Vector3
	spot.rotation_degrees = Vector3(-9.0, 180.0, 0.0)
	spot.light_color = Color(1.0, 0.95, 0.82)
	spot.light_energy = 2.6
	spot.spot_range = 24.0
	spot.spot_attenuation = 1.4
	spot.spot_angle = 36.0
	spot.spot_angle_attenuation = 1.2
	spot.shadow_enabled = false
	spot.visible = false
	holder.add_child(spot)

	var glow_root: Node3D = Node3D.new()
	glow_root.name = "NightLenses"
	glow_root.visible = false
	holder.add_child(glow_root)

	for key: String in ["headlight_l", "headlight_r"]:
		var hl: MeshInstance3D = MeshInstance3D.new()
		hl.mesh = _lens_mesh
		hl.material_override = _headlight_mat
		hl.position = spec.get(key, Vector3.ZERO) as Vector3
		hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hl.visibility_range_end = vehicle_visibility_end_m
		glow_root.add_child(hl)

	for key: String in ["taillight_l", "taillight_r"]:
		var tl: MeshInstance3D = MeshInstance3D.new()
		tl.mesh = _lens_mesh
		tl.material_override = _taillight_mat
		tl.position = spec.get(key, Vector3.ZERO) as Vector3
		tl.scale = Vector3(0.85, 0.85, 0.5)
		tl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tl.visibility_range_end = vehicle_visibility_end_m
		glow_root.add_child(tl)

	var beacon_red: MeshInstance3D = null
	var beacon_blue: MeshInstance3D = null
	if bool(spec.get("has_beacon", false)):
		var by: float = float(spec.get("beacon_y", 2.86))
		var bz: float = float(spec.get("beacon_z", 0.35))
		beacon_red = MeshInstance3D.new()
		beacon_red.mesh = _beacon_mesh
		beacon_red.material_override = _beacon_red_mat
		beacon_red.position = Vector3(-0.24, by, bz)
		beacon_red.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beacon_red.visibility_range_end = vehicle_visibility_end_m
		glow_root.add_child(beacon_red)

		beacon_blue = MeshInstance3D.new()
		beacon_blue.mesh = _beacon_mesh
		beacon_blue.material_override = _beacon_blue_mat
		beacon_blue.position = Vector3(0.24, by, bz)
		beacon_blue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beacon_blue.visibility_range_end = vehicle_visibility_end_m
		glow_root.add_child(beacon_blue)

	return {
		"spot": spot,
		"glow_root": glow_root,
		"beacon_red": beacon_red,
		"beacon_blue": beacon_blue,
	}


func _update_vehicles(delta: float, night_active: bool) -> void:
	var sim_rad_sq: float = active_sim_radius_m * active_sim_radius_m
	var light_rad_sq: float = headlight_light_radius_m * headlight_light_radius_m
	var snap_rad_sq: float = ground_snap_radius_m * ground_snap_radius_m

	for entry: Dictionary in _vehicles:
		var node: Node3D = entry["node"] as Node3D
		if not is_instance_valid(node):
			continue

		var dist_sq: float = _distance_sq_to_focus(node.global_position)
		var spot: SpotLight3D = entry["spot"] as SpotLight3D
		var glow_root: Node3D = entry["glow_root"] as Node3D

		if glow_root != null and glow_root.visible != night_active:
			glow_root.visible = night_active
		if spot != null:
			var want_spot: bool = night_active and (not _has_focus_pos or dist_sq <= light_rad_sq)
			if spot.visible != want_spot:
				spot.visible = want_spot

		if night_active and entry["beacon_red"] != null and entry["beacon_blue"] != null:
			var flash_phase: bool = fposmod(_elapsed_time * 3.2 + float(entry["phase_seed"]), 1.0) < 0.5
			(entry["beacon_red"] as MeshInstance3D).visible = flash_phase
			(entry["beacon_blue"] as MeshInstance3D).visible = not flash_phase

		if _has_focus_pos and dist_sq > sim_rad_sq:
			continue

		var waypoints: PackedVector3Array = entry["waypoints"] as PackedVector3Array
		var wp_idx: int = int(entry["wp_idx"])
		var target: Vector3 = waypoints[wp_idx]
		var pos: Vector3 = node.position
		var to_target: Vector3 = Vector3(target.x - pos.x, 0.0, target.z - pos.z)
		var dist: float = to_target.length()
		var step: float = float(entry["speed"]) * delta

		if dist <= maxf(step * 1.15, 1.5):
			wp_idx = (wp_idx + 1) % waypoints.size()
			entry["wp_idx"] = wp_idx
			target = waypoints[wp_idx]
			to_target = Vector3(target.x - pos.x, 0.0, target.z - pos.z)
			dist = to_target.length()

		var move_dir: Vector3 = Vector3(sin(node.rotation.y), 0.0, cos(node.rotation.y))
		if dist > 0.001:
			move_dir = to_target / dist
			pos.x += move_dir.x * step
			pos.z += move_dir.z * step
			var desired_yaw: float = atan2(move_dir.x, move_dir.z)
			node.rotation.y = lerp_angle(node.rotation.y, desired_yaw, clampf(float(entry["turn_rate"]) * delta, 0.0, 1.0))

		if enable_ground_snap and (not _has_focus_pos or dist_sq <= snap_rad_sq):
			var snap_t: float = float(entry["snap_timer"]) + delta
			if snap_t >= ground_snap_interval_s:
				snap_t = 0.0
				var center_h: float = get_ground_height(pos.x, pos.z) + ROAD_SURFACE_OFFSET_Y
				entry["ground_y"] = center_h
				if enable_vehicle_slope_pitch:
					var half_wb: float = float(entry["wheelbase_half"])
					var front_h: float = get_ground_height(pos.x + move_dir.x * half_wb, pos.z + move_dir.z * half_wb)
					var rear_h: float = get_ground_height(pos.x - move_dir.x * half_wb, pos.z - move_dir.z * half_wb)
					entry["target_pitch"] = clampf(-atan2(front_h - rear_h, half_wb * 2.0), -0.26, 0.26)
			entry["snap_timer"] = snap_t

		pos.y = lerpf(pos.y, float(entry["ground_y"]), clampf(12.0 * delta, 0.0, 1.0))
		node.rotation.x = lerpf(node.rotation.x, float(entry["target_pitch"]), clampf(8.0 * delta, 0.0, 1.0))
		node.position = pos


# -----------------------------------------------------------------------------
# Ambient NPC Spawning & Procedural Walk-Bob / Terrain-Conforming Grounding
# -----------------------------------------------------------------------------
func _spawn_ambient_npcs() -> int:
	var spawned: int = 0
	for spec: Dictionary in NPC_SPECS:
		if spawned >= max_active_npcs:
			break
		var kind: String = str(spec.get("kind", "munashe_jeremy"))
		if not CHARACTER_FILES.has(kind):
			continue
		var packed: PackedScene = _load_glb_scene(str(CHARACTER_FILES[kind]), character_search_dirs)
		if packed == null:
			continue

		var holder: Node3D = Node3D.new()
		holder.name = str(spec.get("id", "npc_%d" % spawned))

		var visual_pivot: Node3D = Node3D.new()
		visual_pivot.name = "VisualPivot"
		var visual: Node = packed.instantiate()
		_configure_mesh_and_audit_materials(visual, npc_visibility_end_m, npc_cast_shadows, true, kind)
		visual_pivot.add_child(visual)
		holder.add_child(visual_pivot)
		_npc_root.add_child(holder)

		var mode: String = str(spec.get("mode", "idle"))
		var waypoints: PackedVector3Array = PackedVector3Array()
		var start_pos: Vector3 = spec.get("pos", Vector3.ZERO) as Vector3
		var base_yaw: float = deg_to_rad(float(spec.get("yaw_deg", 0.0)))

		if mode == "walk":
			var raw_pts: Array = spec.get("waypoints", [])
			for pt: Variant in raw_pts:
				waypoints.append(pt as Vector3)
			if waypoints.size() >= 2:
				start_pos = waypoints[0]
				var init_dir: Vector3 = waypoints[1] - waypoints[0]
				base_yaw = atan2(init_dir.x, init_dir.z)
			else:
				mode = "idle"

		var start_y: float = get_ground_height(start_pos.x, start_pos.z) + SIDEWALK_SURFACE_OFFSET_Y
		start_pos.y = start_y
		holder.position = start_pos
		holder.rotation.y = base_yaw

		_npcs.append({
			"node": holder,
			"pivot": visual_pivot,
			"mode": mode,
			"waypoints": waypoints,
			"wp_idx": 1 if waypoints.size() >= 2 else 0,
			"speed": float(spec.get("speed_mps", 1.35)),
			"base_yaw": base_yaw,
			"bob_phase": float(spawned) * 1.13,
			"ground_y": start_y,
			"snap_timer": fposmod(float(spawned) * 0.05, ground_snap_interval_s),
		})
		spawned += 1
	return spawned


func _update_npcs(delta: float) -> void:
	var sim_rad_sq: float = active_sim_radius_m * active_sim_radius_m
	var snap_rad_sq: float = ground_snap_radius_m * ground_snap_radius_m

	for entry: Dictionary in _npcs:
		var node: Node3D = entry["node"] as Node3D
		var pivot: Node3D = entry["pivot"] as Node3D
		if not is_instance_valid(node) or not is_instance_valid(pivot):
			continue

		var dist_sq: float = _distance_sq_to_focus(node.global_position)
		if _has_focus_pos and dist_sq > sim_rad_sq:
			continue

		var mode: String = str(entry["mode"])
		var pos: Vector3 = node.position

		if mode == "walk":
			var waypoints: PackedVector3Array = entry["waypoints"] as PackedVector3Array
			var wp_idx: int = int(entry["wp_idx"])
			var target: Vector3 = waypoints[wp_idx]
			var to_target: Vector3 = Vector3(target.x - pos.x, 0.0, target.z - pos.z)
			var dist: float = to_target.length()
			var step: float = float(entry["speed"]) * delta

			if dist <= maxf(step * 1.2, 0.35):
				wp_idx = (wp_idx + 1) % waypoints.size()
				entry["wp_idx"] = wp_idx
				target = waypoints[wp_idx]
				to_target = Vector3(target.x - pos.x, 0.0, target.z - pos.z)
				dist = to_target.length()

			if dist > 0.001:
				var dir: Vector3 = to_target / dist
				pos.x += dir.x * step
				pos.z += dir.z * step
				var desired_yaw: float = atan2(dir.x, dir.z)
				node.rotation.y = lerp_angle(node.rotation.y, desired_yaw, clampf(6.5 * delta, 0.0, 1.0))

			var bob_phase: float = float(entry["bob_phase"]) + delta * float(entry["speed"]) * 5.2
			entry["bob_phase"] = bob_phase
			pivot.position.y = absf(sin(bob_phase)) * 0.042
			pivot.rotation.z = sin(bob_phase) * 0.036
			pivot.rotation.x = 0.045
		else:
			var idle_phase: float = float(entry["bob_phase"]) + delta * 1.65
			entry["bob_phase"] = idle_phase
			pivot.position.y = (sin(idle_phase) * 0.5 + 0.5) * 0.010
			pivot.rotation.z = 0.0
			pivot.rotation.x = 0.0
			node.rotation.y = float(entry["base_yaw"]) + sin(idle_phase * 0.32) * 0.14

		if enable_ground_snap and (not _has_focus_pos or dist_sq <= snap_rad_sq):
			var snap_t: float = float(entry["snap_timer"]) + delta
			if snap_t >= ground_snap_interval_s:
				snap_t = 0.0
				entry["ground_y"] = get_ground_height(pos.x, pos.z) + SIDEWALK_SURFACE_OFFSET_Y
			entry["snap_timer"] = snap_t

		pos.y = lerpf(pos.y, float(entry["ground_y"]), clampf(14.0 * delta, 0.0, 1.0))
		node.position = pos


## Deferred post-ready ground snap so entities conform once terrain colliders are active.
func _resnap_all_entities_to_ground() -> void:
	_resolve_terrain_provider()
	for entry: Dictionary in _vehicles:
		var node: Node3D = entry["node"] as Node3D
		if is_instance_valid(node):
			var h: float = get_ground_height(node.position.x, node.position.z) + ROAD_SURFACE_OFFSET_Y
			entry["ground_y"] = h
			node.position.y = h
	for p_node: Node3D in _parked_nodes:
		if is_instance_valid(p_node):
			p_node.position.y = get_ground_height(p_node.position.x, p_node.position.z) + ROAD_SURFACE_OFFSET_Y
	for s_node: Node3D in _shelter_nodes:
		if is_instance_valid(s_node):
			s_node.position.y = get_ground_height(s_node.position.x, s_node.position.z) + SIDEWALK_SURFACE_OFFSET_Y
	for entry: Dictionary in _npcs:
		var node: Node3D = entry["node"] as Node3D
		if is_instance_valid(node):
			var h: float = get_ground_height(node.position.x, node.position.z) + SIDEWALK_SURFACE_OFFSET_Y
			entry["ground_y"] = h
			node.position.y = h
	_position_nrz_train_immediate()


# -----------------------------------------------------------------------------
# Helpers: Day/Night Polling, Loop Sampling, Camera Focus
# -----------------------------------------------------------------------------
func _refresh_focus_position() -> void:
	if not is_inside_tree():
		_has_focus_pos = false
		return
	var vp: Viewport = get_viewport()
	if vp != null:
		var cam: Camera3D = vp.get_camera_3d()
		if cam != null:
			_cached_focus_pos = cam.global_position
			_has_focus_pos = true
			return
	_has_focus_pos = false


func _distance_sq_to_focus(world_pos: Vector3) -> float:
	if not _has_focus_pos:
		return 0.0
	var dx: float = world_pos.x - _cached_focus_pos.x
	var dz: float = world_pos.z - _cached_focus_pos.z
	return dx * dx + dz * dz


func _poll_day_night_fallback() -> void:
	if not is_inside_tree():
		return
	var root: Node = get_tree().current_scene
	if root == null:
		return
	var env_node: Node = root.find_child("HarareWorldEnvironment", true, false)
	if env_node == null:
		return
	var tod_var: Variant = env_node.get("time_of_day")
	if tod_var is float or tod_var is int:
		var tod: float = float(tod_var)
		var should_be_night: bool = (tod >= dusk_hour) or (tod < dawn_hour)
		if should_be_night != _is_night:
			set_dusk_active(should_be_night)


func _apply_night_state_to_all(night_active: bool) -> void:
	for entry: Dictionary in _vehicles:
		var glow_root: Node3D = entry["glow_root"] as Node3D
		if is_instance_valid(glow_root):
			glow_root.visible = night_active
		var spot: SpotLight3D = entry["spot"] as SpotLight3D
		if is_instance_valid(spot) and not night_active:
			spot.visible = false
	if is_instance_valid(_train_glow_root):
		_train_glow_root.visible = night_active
	if is_instance_valid(_train_spot) and not night_active:
		_train_spot.visible = false


static func _compute_loop_segments(waypoints: PackedVector3Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var n: int = waypoints.size()
	for i: int in n:
		var a: Vector3 = waypoints[i]
		var b: Vector3 = waypoints[(i + 1) % n]
		out.append(Vector2(b.x - a.x, b.z - a.z).length())
	return out


static func _sample_loop_position(waypoints: PackedVector3Array, seg_lengths: PackedFloat32Array, dist_along: float) -> Dictionary:
	var n: int = waypoints.size()
	var remaining: float = maxf(dist_along, 0.0)
	for i: int in n:
		var seg_l: float = seg_lengths[i]
		var next_i: int = (i + 1) % n
		if remaining <= seg_l or i == n - 1:
			var a: Vector3 = waypoints[i]
			var b: Vector3 = waypoints[next_i]
			var t: float = clampf(remaining / maxf(seg_l, 0.001), 0.0, 1.0)
			var pos: Vector3 = a.lerp(b, t)
			var flat_dir: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
			if flat_dir.length_squared() < 0.0001:
				flat_dir = Vector3.BACK
			return {"pos": pos, "dir": flat_dir, "next_idx": next_i}
		remaining -= seg_l
	return {"pos": waypoints[0], "dir": Vector3.BACK, "next_idx": 1 % n}

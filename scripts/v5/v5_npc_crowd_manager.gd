class_name V5NPCCrowdManager
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare CBD Ordered NPC Crowd & Hero NPC Manager
## -----------------------------------------------------------------------------
## Wave 7 Overhaul: Zero Random Scatter, 100% Foot-to-Ground Normalization,
## Strict Physics Ground-Snap, & 3-Whisker Solid Wall-Collision Steering.
##
## Features:
##   - 512 unique story-driven Harare NPCs loaded from res://data/npcs/harare_500_npcs.json
##     (72 simultaneously active ordered slots across 8 Harare CBD zones:
##     12 on Joina City Front Plaza & NW Entrance Walkway, 16 inside Joina City
##     Ground Atrium & Econet Tech Shop queue, and 44 across Harare CBD sidewalk
##     circuits, plus 2 Hero Story NPCs = 74 active NPCs).
##   - Exact GLB foot-to-origin AABB normalization: local Y = 0.000 is guaranteed
##     to be the exact soles of every NPC's shoes (all 25 crowd GLBs + Aria Blake
##     + Jacket Man + fallback meshes).
##   - Waits 2 physics frames after V5WorldCollisionBuilder completes before
##     finalizing spawn clearance (4-dir horizontal 0.75m + upward + point +
##     building exclusion AABB checks) and strict PhysicsRayQueryParameters3D
##     ground-snap on collision_mask = 1 (World).
##   - Every-frame physics ground-snap (never snapping onto rooftops > y + 1.5m,
##     smooth <= 0.45m curb/ramp step-up) + 3-whisker wall-collision steering
##     (center 1.3m, +/-32 deg 1.1m) + 0.85m NPC personal-space separation +
##     zero-phasing final sweep guard.
##   - Full public API preserved for Dialogue HUD, Ambient Chatter, Minimap,
##     Missions, and Mission 1 Cutscene.
## =============================================================================

signal npc_discovered(npc_id: String, discovered_count: int, total_count: int)
signal crowd_ready(summary: Dictionary)

const NPC_ROSTER_JSON_PATH: String = "res://data/npcs/harare_500_npcs.json"
const NPC_VARIANT_SHADER_PATH: String = "res://assets/shaders/npc_variant_pbr.gdshader"
const NPC_GLB_DIR: String = "res://assets/characters/npcs"
const HERO_GLB_DIR: String = "res://assets/characters"
const ARP_ANIMATOR_PATH: String = "res://scripts/v5/v5_arp_character_animator.gd"
const WORLD_COLLISION_BUILDER_PATH: String = "res://scripts/v5/v5_world_collision_builder.gd"

const TARGET_ROSTER_COUNT: int = 512
const ACTIVE_CROWD_POOL_SIZE: int = 72

## Distance LOD thresholds (meters) for 60 FPS performance.
const LOD_HIDE_DIST: float = 110.0
const LOD_SLOW_DIST: float = 65.0
const LOD_HIDE_DIST_SQ: float = LOD_HIDE_DIST * LOD_HIDE_DIST
const LOD_SLOW_DIST_SQ: float = LOD_SLOW_DIST * LOD_SLOW_DIST
const LOD_SLOW_TICK_INTERVAL: float = 0.065

## Physics warmup frames before finalizing world-collision clearance & ground-snap.
const PHYSICS_WARMUP_FRAMES: int = 2

## Strict ground-snap raycast bounds (collision_mask = 1, World).
const GROUND_RAY_TOP_OFFSET: float = 1.8
const GROUND_RAY_BOTTOM_OFFSET: float = 4.0
const GROUND_MAX_ROOF_DELTA: float = 1.5
const GROUND_MAX_STEP_UP: float = 0.45
const GROUND_FALLBACK_Y: float = 0.0

## Solid wall, building & NPC collision avoidance constants.
const SPAWN_CLEARANCE_RADIUS: float = 0.75
const SPAWN_BUILDING_MARGIN: float = 0.75
const WAIST_HEIGHT_OFFSET: float = 0.90
const HEAD_CHECK_TOP_OFFSET: float = 1.95
const WHISKER_CENTER_LEN: float = 1.30
const WHISKER_SIDE_LEN: float = 1.10
const WHISKER_SIDE_ANGLE_RAD: float = deg_to_rad(32.0)
const SWEEP_GUARD_MARGIN: float = 0.45
const NPC_PERSONAL_SPACE: float = 0.85
const NPC_PERSONAL_SPACE_SQ: float = NPC_PERSONAL_SPACE * NPC_PERSONAL_SPACE

## Player spawn reference from V5CBDShowcaseLoader.freya_spawn_pos.
const PLAYER_SPAWN_REF: Vector3 = Vector3(-519.2, 0.0, 268.0)

## Canonical Joina City V2 world origin (from JoinaCityV2Loader.WORLD_ORIGIN).
const JOINA_WORLD_ORIGIN: Vector3 = Vector3(-519.20, 0.0, 289.00)

## Hero Story NPC exact world placements.
const ARIA_BLAKE_POS: Vector3 = Vector3(-515.8, 0.0, 263.5)
const ARIA_BLAKE_YAW_DEG: float = -28.0
const JACKET_MAN_POS: Vector3 = Vector3(-566.0, 0.0, 336.0)
const JACKET_MAN_YAW_DEG: float = 42.0

## Default NPC GLB catalog (25 photogrammetry crowd variants).
const NPC_GLB_CATALOG: PackedStringArray = [
	"res://assets/characters/npcs/npc_casual_01.glb",
	"res://assets/characters/npcs/npc_casual_02.glb",
	"res://assets/characters/npcs/npc_casual_03.glb",
	"res://assets/characters/npcs/npc_casual_04.glb",
	"res://assets/characters/npcs/npc_casual_05.glb",
	"res://assets/characters/npcs/npc_office_01.glb",
	"res://assets/characters/npcs/npc_office_02.glb",
	"res://assets/characters/npcs/npc_office_03.glb",
	"res://assets/characters/npcs/npc_office_04.glb",
	"res://assets/characters/npcs/npc_office_05.glb",
	"res://assets/characters/npcs/npc_office_06.glb",
	"res://assets/characters/npcs/npc_office_07.glb",
	"res://assets/characters/npcs/npc_office_08.glb",
	"res://assets/characters/npcs/npc_office_09.glb",
	"res://assets/characters/npcs/npc_office_10.glb",
	"res://assets/characters/npcs/npc_everyday_01.glb",
	"res://assets/characters/npcs/npc_everyday_02.glb",
	"res://assets/characters/npcs/npc_everyday_03.glb",
	"res://assets/characters/npcs/npc_everyday_04.glb",
	"res://assets/characters/npcs/npc_everyday_05.glb",
	"res://assets/characters/npcs/npc_youth_01.glb",
	"res://assets/characters/npcs/npc_youth_02.glb",
	"res://assets/characters/npcs/npc_youth_03.glb",
	"res://assets/characters/npcs/npc_youth_04.glb",
	"res://assets/characters/npcs/npc_youth_05.glb",
]

## Fallback GLBs already shipped in res://assets/characters/ if crowd GLBs are absent.
const FALLBACK_CHARACTER_GLBS: PackedStringArray = [
	"res://assets/characters/tariro.glb",
	"res://assets/characters/gary.glb",
	"res://assets/characters/munashe_jeremy.glb",
	"res://assets/characters/zrp_officer.glb",
]

## Authentic Black Zimbabwean skin tone palette (sRGB, warm caramel-brown to deep mahogany-ebony).
const ZIMBABWE_SKIN_PALETTE: Array[Vector3] = [
	Vector3(0.16, 0.095, 0.065), # Deep Ebony
	Vector3(0.20, 0.12, 0.08),   # Deep Espresso
	Vector3(0.26, 0.15, 0.095),  # Rich Mahogany
	Vector3(0.32, 0.19, 0.12),   # Warm Chestnut
	Vector3(0.38, 0.23, 0.145),  # Warm Umber
	Vector3(0.45, 0.28, 0.175),  # Warm Caramel-Brown
]

## Authentic Harare everyday clothing palettes (earth tones, indigo denim, crisp shirts, rich accents).
const HARARE_CLOTHING_PALETTE: Array[Dictionary] = [
	{"name": "terracotta_earth", "tint": Vector3(0.72, 0.36, 0.22), "hue": 0.02, "sat": 1.05, "val": 0.94, "mix": 0.42, "rough": 0.84},
	{"name": "warm_ochre",       "tint": Vector3(0.80, 0.58, 0.22), "hue": 0.04, "sat": 1.08, "val": 0.96, "mix": 0.40, "rough": 0.82},
	{"name": "indigo_denim",     "tint": Vector3(0.20, 0.31, 0.54), "hue": -0.04, "sat": 1.12, "val": 0.90, "mix": 0.46, "rough": 0.86},
	{"name": "crisp_white",      "tint": Vector3(0.90, 0.91, 0.90), "hue": 0.0, "sat": 0.65, "val": 1.08, "mix": 0.38, "rough": 0.76},
	{"name": "light_blue_shirt", "tint": Vector3(0.62, 0.78, 0.92), "hue": -0.02, "sat": 0.95, "val": 1.02, "mix": 0.44, "rough": 0.74},
	{"name": "maroon_accent",    "tint": Vector3(0.54, 0.14, 0.18), "hue": 0.01, "sat": 1.14, "val": 0.90, "mix": 0.46, "rough": 0.80},
	{"name": "mustard_gold",     "tint": Vector3(0.82, 0.62, 0.16), "hue": 0.03, "sat": 1.12, "val": 0.96, "mix": 0.42, "rough": 0.82},
	{"name": "forest_green",     "tint": Vector3(0.16, 0.38, 0.22), "hue": -0.02, "sat": 1.08, "val": 0.90, "mix": 0.46, "rough": 0.84},
	{"name": "warm_khaki",       "tint": Vector3(0.72, 0.64, 0.48), "hue": 0.01, "sat": 0.88, "val": 0.96, "mix": 0.38, "rough": 0.85},
	{"name": "slate_navy",       "tint": Vector3(0.22, 0.28, 0.42), "hue": -0.03, "sat": 0.96, "val": 0.88, "mix": 0.44, "rough": 0.78},
	{"name": "burnt_sienna",     "tint": Vector3(0.60, 0.28, 0.16), "hue": 0.02, "sat": 1.10, "val": 0.92, "mix": 0.44, "rough": 0.84},
	{"name": "charcoal_cotton",  "tint": Vector3(0.32, 0.33, 0.36), "hue": 0.0, "sat": 0.75, "val": 0.86, "mix": 0.36, "rough": 0.87},
]

## Econet staff & promo uniform accents (Econet Royal Blue & Red).
const ECONET_STAFF_PALETTE: Array[Dictionary] = [
	{"name": "econet_blue", "tint": Vector3(0.07, 0.32, 0.90), "hue": 0.0, "sat": 1.24, "val": 0.96, "mix": 0.54, "rough": 0.76},
	{"name": "econet_red",  "tint": Vector3(0.82, 0.12, 0.16), "hue": 0.0, "sat": 1.22, "val": 0.95, "mix": 0.52, "rough": 0.78},
]

## Everyday Harare crowd GLBs (casual, everyday, youth — preferred in mall/shop spaces).
const HARARE_EVERYDAY_GLBS: PackedStringArray = [
	"res://assets/characters/npcs/npc_casual_01.glb",
	"res://assets/characters/npcs/npc_casual_02.glb",
	"res://assets/characters/npcs/npc_casual_03.glb",
	"res://assets/characters/npcs/npc_casual_04.glb",
	"res://assets/characters/npcs/npc_casual_05.glb",
	"res://assets/characters/npcs/npc_everyday_01.glb",
	"res://assets/characters/npcs/npc_everyday_02.glb",
	"res://assets/characters/npcs/npc_everyday_03.glb",
	"res://assets/characters/npcs/npc_everyday_04.glb",
	"res://assets/characters/npcs/npc_everyday_05.glb",
	"res://assets/characters/npcs/npc_youth_01.glb",
	"res://assets/characters/npcs/npc_youth_02.glb",
	"res://assets/characters/npcs/npc_youth_03.glb",
	"res://assets/characters/npcs/npc_youth_04.glb",
	"res://assets/characters/npcs/npc_youth_05.glb",
]

const ZONE_ORDER: PackedStringArray = [
	"joina_plaza",
	"joina_atrium",
	"jason_moyo",
	"speke_ave",
	"julius_nyerere",
	"first_street",
	"samora_machel",
	"construction_zone",
]

## Active slot budget across all 8 Harare CBD zones (sum == 72; 28 at Joina City:
## 12 on Joina Front Plaza & NW Entrance Walkway + 16 inside Ground Atrium & Econet Tech Shop).
const ZONE_SLOT_QUOTAS: Dictionary = {
	"joina_plaza": 12,
	"joina_atrium": 16,
	"jason_moyo": 8,
	"speke_ave": 8,
	"julius_nyerere": 7,
	"first_street": 7,
	"samora_machel": 8,
	"construction_zone": 6,
}

## Ordered, intentional Harare CBD pedestrian routes & stationary groups.
## ZERO random scatter: walkers follow disciplined two-way sidewalk lanes,
## while idles form intentional conversational pairs, storefront browsers,
## and an ordered 4-person Econet Tech Shop queue.
const ZONE_LAYOUTS: Dictionary = {
	"joina_plaza": {
		"lane_half_width": 0.50,
		"walker_count": 6,
		"routes": [
			# Route 0: Jason Moyo Ave North Plaza pedestrian lane (well clear of road & podium wall)
			[
				Vector3(-548.0, 0.0, 256.8),
				Vector3(-532.0, 0.0, 257.6),
				Vector3(-519.2, 0.0, 258.0),
				Vector3(-505.0, 0.0, 257.2),
				Vector3(-491.0, 0.0, 256.2),
			],
			# Route 1: Julius Nyerere Way West Walkway along Joina City west frontage
			[
				Vector3(-560.5, 0.0, 256.0),
				Vector3(-560.0, 0.0, 274.0),
				Vector3(-559.8, 0.0, 294.0),
				Vector3(-560.5, 0.0, 312.0),
			],
		],
		"idles": [
			# NE Plaza Conversational Pair A (2 friends facing each other)
			{"pos": Vector3(-508.2, 0.0, 261.2), "yaw_deg": 90.0, "group": "ne_plaza_pair_a"},
			{"pos": Vector3(-506.4, 0.0, 261.2), "yaw_deg": -90.0, "group": "ne_plaza_pair_a"},
			# North Plaza Conversational Pair B (2 friends facing each other near entrance)
			{"pos": Vector3(-524.8, 0.0, 263.4), "yaw_deg": 90.0, "group": "north_plaza_pair_b"},
			{"pos": Vector3(-523.0, 0.0, 263.4), "yaw_deg": -90.0, "group": "north_plaza_pair_b"},
			# NW Entrance Walkway Conversational Pair C (2 friends facing each other)
			{"pos": Vector3(-541.4, 0.0, 259.6), "yaw_deg": 90.0, "group": "nw_walkway_pair_c"},
			{"pos": Vector3(-539.6, 0.0, 259.6), "yaw_deg": -90.0, "group": "nw_walkway_pair_c"},
		],
	},
	"joina_atrium": {
		"lane_half_width": 0.38,
		"walker_count": 8,
		"routes": [
			# Route 0: NW Entrance corridor -> Info Desk -> South Atrium promenade
			[
				Vector3(-543.5, 0.0, 278.4),
				Vector3(-534.5, 0.0, 277.6),
				Vector3(-526.0, 0.0, 277.6),
				Vector3(-522.8, 0.0, 282.5),
				Vector3(-523.6, 0.0, 291.0),
				Vector3(-522.8, 0.0, 298.8),
			],
			# Route 1: North Main Entrance -> Info Desk -> East Arcade (Bata / ProCare)
			[
				Vector3(-519.2, 0.0, 266.0),
				Vector3(-516.8, 0.0, 274.8),
				Vector3(-515.6, 0.0, 281.4),
				Vector3(-511.2, 0.0, 284.0),
				Vector3(-504.4, 0.0, 284.6),
				Vector3(-504.4, 0.0, 291.6),
			],
			# Route 2: Central Atrium concourse loop
			[
				Vector3(-523.8, 0.0, 298.6),
				Vector3(-515.6, 0.0, 298.6),
				Vector3(-514.6, 0.0, 287.5),
				Vector3(-516.0, 0.0, 282.0),
				Vector3(-523.4, 0.0, 282.4),
				Vector3(-523.8, 0.0, 292.4),
			],
		],
		"idles": [
			# Ordered Econet Tech Shop Queue (4 customers queued neatly toward +Z doorway at -548.4, 277.6)
			{"pos": Vector3(-548.4, 0.0, 277.0), "yaw_deg": 180.0, "group": "econet_queue"},
			{"pos": Vector3(-548.4, 0.0, 278.2), "yaw_deg": 180.0, "group": "econet_queue"},
			{"pos": Vector3(-548.4, 0.0, 279.4), "yaw_deg": 180.0, "group": "econet_queue"},
			{"pos": Vector3(-548.4, 0.0, 280.6), "yaw_deg": 180.0, "group": "econet_queue"},
			# Bata / East Arcade Storefront Browsing Pair (facing shopfront)
			{"pos": Vector3(-504.6, 0.0, 285.8), "yaw_deg": 90.0, "group": "bata_browsers"},
			{"pos": Vector3(-504.6, 0.0, 287.6), "yaw_deg": 84.0, "group": "bata_browsers"},
			# Econet Promo Kiosk & Info Desk Browsing Pair
			{"pos": Vector3(-524.4, 0.0, 292.6), "yaw_deg": -90.0, "group": "atrium_kiosk_pair"},
			{"pos": Vector3(-519.2, 0.0, 276.0), "yaw_deg": 0.0, "group": "atrium_info_desk"},
		],
	},
	"jason_moyo": {
		"lane_half_width": 0.50,
		"walker_count": 6,
		"routes": [
			# North sidewalk two-way lane along Jason Moyo Ave
			[
				Vector3(-554.0, 0.0, 239.5),
				Vector3(-496.0, 0.0, 226.0),
				Vector3(-464.0, 0.0, 218.5),
				Vector3(-396.0, 0.0, 202.5),
				Vector3(-314.0, 0.0, 183.0),
			],
			# South sidewalk two-way lane along Jason Moyo Ave
			[
				Vector3(-322.0, 0.0, 195.5),
				Vector3(-400.0, 0.0, 215.5),
				Vector3(-468.0, 0.0, 231.5),
				Vector3(-546.0, 0.0, 249.0),
			],
		],
		"idles": [
			# Jason Moyo sidewalk conversational pair
			{"pos": Vector3(-472.6, 0.0, 232.0), "yaw_deg": 90.0, "group": "jason_moyo_pair"},
			{"pos": Vector3(-470.8, 0.0, 232.0), "yaw_deg": -90.0, "group": "jason_moyo_pair"},
		],
	},
	"speke_ave": {
		"lane_half_width": 0.50,
		"walker_count": 6,
		"routes": [
			# North sidewalk lane along Speke Ave
			[
				Vector3(-564.0, 0.0, 344.5),
				Vector3(-530.0, 0.0, 336.0),
				Vector3(-499.0, 0.0, 328.5),
				Vector3(-444.0, 0.0, 314.0),
				Vector3(-386.0, 0.0, 299.0),
			],
			# South sidewalk lane along Speke Ave
			[
				Vector3(-392.0, 0.0, 309.5),
				Vector3(-448.0, 0.0, 325.0),
				Vector3(-504.0, 0.0, 339.5),
				Vector3(-556.0, 0.0, 352.5),
			],
		],
		"idles": [
			# Speke Ave conversational pair
			{"pos": Vector3(-522.4, 0.0, 326.0), "yaw_deg": 90.0, "group": "speke_pair"},
			{"pos": Vector3(-520.6, 0.0, 326.0), "yaw_deg": -90.0, "group": "speke_pair"},
		],
	},
	"julius_nyerere": {
		"lane_half_width": 0.50,
		"walker_count": 5,
		"routes": [
			# East sidewalk lane along Julius Nyerere Way
			[
				Vector3(-575.5, 0.0, 348.0),
				Vector3(-573.8, 0.0, 295.0),
				Vector3(-570.5, 0.0, 245.0),
				Vector3(-558.5, 0.0, 142.0),
				Vector3(-543.0, 0.0, 24.0),
			],
			# West sidewalk lane along Julius Nyerere Way
			[
				Vector3(-601.0, 0.0, 162.0),
				Vector3(-602.8, 0.0, 248.0),
				Vector3(-604.2, 0.0, 342.0),
			],
		],
		"idles": [
			# Julius Nyerere sidewalk conversational pair
			{"pos": Vector3(-574.5, 0.0, 265.0), "yaw_deg": 0.0, "group": "nyerere_pair"},
			{"pos": Vector3(-574.5, 0.0, 266.8), "yaw_deg": 180.0, "group": "nyerere_pair"},
		],
	},
	"first_street": {
		"lane_half_width": 0.50,
		"walker_count": 5,
		"routes": [
			# West pedestrian promenade lane along First Street Mall
			[
				Vector3(-326.0, 0.0, -126.0),
				Vector3(-314.0, 0.0, -45.0),
				Vector3(-304.0, 0.0, 26.0),
				Vector3(-284.0, 0.0, 112.0),
				Vector3(-254.0, 0.0, 200.0),
			],
			# East pedestrian promenade lane along First Street Mall
			[
				Vector3(-245.0, 0.0, 206.0),
				Vector3(-274.0, 0.0, 116.0),
				Vector3(-296.0, 0.0, 30.0),
				Vector3(-308.0, 0.0, -58.0),
			],
		],
		"idles": [
			# First Street Mall conversational pair
			{"pos": Vector3(-302.4, 0.0, 18.0), "yaw_deg": 90.0, "group": "first_st_pair"},
			{"pos": Vector3(-300.6, 0.0, 18.0), "yaw_deg": -90.0, "group": "first_st_pair"},
		],
	},
	"samora_machel": {
		"lane_half_width": 0.50,
		"walker_count": 6,
		"routes": [
			# South sidewalk lane along Samora Machel Ave
			[
				Vector3(-500.0, 0.0, -240.0),
				Vector3(-438.0, 0.0, -258.0),
				Vector3(-364.0, 0.0, -278.0),
				Vector3(-290.0, 0.0, -298.0),
				Vector3(-200.0, 0.0, -321.0),
			],
			# North sidewalk lane along Samora Machel Ave
			[
				Vector3(-204.0, 0.0, -337.0),
				Vector3(-296.0, 0.0, -314.0),
				Vector3(-370.0, 0.0, -294.0),
				Vector3(-444.0, 0.0, -274.0),
			],
		],
		"idles": [
			# Samora Machel Ave conversational pair
			{"pos": Vector3(-368.8, 0.0, -280.0), "yaw_deg": 90.0, "group": "samora_pair"},
			{"pos": Vector3(-367.0, 0.0, -280.0), "yaw_deg": -90.0, "group": "samora_pair"},
		],
	},
	"construction_zone": {
		"lane_half_width": 0.45,
		"walker_count": 4,
		"routes": [
			# Construction Zone perimeter sidewalk loop (south-west of Joina City)
			[
				Vector3(-580.0, 0.0, 344.0),
				Vector3(-562.0, 0.0, 338.5),
				Vector3(-546.0, 0.0, 342.0),
				Vector3(-554.0, 0.0, 358.0),
			],
			# West perimeter sidewalk along Construction House
			[
				Vector3(-738.0, 0.0, 254.0),
				Vector3(-735.0, 0.0, 274.0),
				Vector3(-724.0, 0.0, 286.0),
			],
		],
		"idles": [
			# Construction perimeter conversational pair
			{"pos": Vector3(-561.5, 0.0, 333.5), "yaw_deg": 90.0, "group": "construction_pair"},
			{"pos": Vector3(-559.7, 0.0, 333.5), "yaw_deg": -90.0, "group": "construction_pair"},
		],
	},
}

## Hero Story NPC definitions (always spawned at iconic Harare CBD locations).
const HERO_NPCS: Array[Dictionary] = [
	{
		"id": "hero_aria_blake",
		"name": "Aria Blake",
		"role": "Investigative Journalist & Fixer",
		"zone": "joina_plaza",
		"behavior": "hangout_idle",
		"is_hero": true,
		"glb": "res://assets/characters/aria_blake.glb",
		"pos": ARIA_BLAKE_POS,
		"yaw_deg": ARIA_BLAKE_YAW_DEG,
		"story": "Aria Blake — Investigative Journalist & Fixer tracking a missing shipment through Harare CBD",
		"dialogue": [
			"Keep your voice down—Joina City's cameras loop every ninety seconds, and someone is watching the north plaza.",
			"A container vanished off the Beitbridge manifest two nights ago and surfaced on a Samora Machel courier ledger.",
			"Ask around Jason Moyo and First Street if you want names, or head down to the Speke Ave construction corner and look for Jacket Man.",
			"Watch yourself out there. In Harare CBD, everyone's selling a story—the trick is knowing who already paid for it.",
		],
	},
	{
		"id": "hero_jacket_man",
		"name": "Tendai 'Viper' Moyo",
		"alias": "Jacket Man",
		"role": "Mercenary Biker",
		"zone": "construction_zone",
		"behavior": "hangout_idle",
		"is_hero": true,
		"glb": "res://assets/characters/jacket_man.glb",
		"pos": JACKET_MAN_POS,
		"yaw_deg": JACKET_MAN_YAW_DEG,
		"story": "Tendai 'Viper' Moyo (Jacket Man) — Gritty Harare mercenary biker guarding a back-alley drop near the Speke Ave construction corner.",
		"dialogue": [
			"You're standing on my corner, stranger. Either you've got work for a rider or you're lost past Joina City.",
			"Aria sent you? Figures. That journalist has a habit of poking cages along Speke Avenue and leaving me to hear the sirens.",
			"Yeah, I saw the unmarked van cut down Julius Nyerere Way before dawn—heavy suspension, no plates, heading past Construction House.",
			"Stay sharp if you chase that crate. My bike's fueled and my engine runs hotter than the ZRP patrol cruisers.",
		],
	},
]

@export var auto_build_on_ready: bool = true
@export var active_pool_size: int = ACTIVE_CROWD_POOL_SIZE
@export var enable_distance_lod: bool = true
@export var ground_collision_mask: int = 1

var _heroes_root: Node3D = null
var _crowd_root: Node3D = null

var _roster: Array[Dictionary] = []
var _roster_by_id: Dictionary = {}
var _zone_rosters: Dictionary = {}
var _zone_cursors: Dictionary = {}
var _active_ids: Dictionary = {}
var _discovered_ids: Dictionary = {}

var _hero_slots: Array[Dictionary] = []
var _active_slots: Array[Dictionary] = []
var _slot_by_node: Dictionary = {}

var _glb_template_cache: Dictionary = {}
var _variant_shader: Shader = null
var _shader_uniform_types: Dictionary = {}
var _white_tex: ImageTexture = null
var _arp_animator_script: Script = null

var _building_exclusion_aabbs: Array[AABB] = []
var _physics_warmup_frames: int = 0
var _initial_ground_snap_done: bool = false
var _relocated_on_spawn_count: int = 0

var _talking_slot: Dictionary = {}
var _talking_player_pos: Vector3 = Vector3.ZERO
var _sim_time: float = 0.0
var _stream_check_accum: float = 0.0
var _built: bool = false
var _ground_height_fn: Callable = Callable()


func _ready() -> void:
	if auto_build_on_ready and not _built:
		build_crowd()


func _exit_tree() -> void:
	for key: Variant in _glb_template_cache.keys():
		var tmpl: Variant = _glb_template_cache[key]
		if tmpl is Node and is_instance_valid(tmpl):
			(tmpl as Node).free()
	_glb_template_cache.clear()


func setup(ground_height_fn: Callable = Callable()) -> Dictionary:
	_ground_height_fn = ground_height_fn
	return build_crowd()


func build_crowd() -> Dictionary:
	_built = true
	_physics_warmup_frames = 0
	_initial_ground_snap_done = false
	_relocated_on_spawn_count = 0
	_building_exclusion_aabbs.clear()

	_ensure_containers()
	_clear_spawned_nodes()
	_ensure_white_texture()
	_load_variant_shader()
	_load_arp_animator_script()
	_load_roster_json()

	_spawn_hero_npcs()
	_spawn_pooled_crowd()

	var summary: Dictionary = {
		"total_roster": get_total_roster_count(),
		"heroes_spawned": _hero_slots.size(),
		"crowd_active": _active_slots.size(),
		"total_active": _hero_slots.size() + _active_slots.size(),
		"shader_loaded": _variant_shader != null,
		"glb_templates_cached": _glb_template_cache.size(),
		"discovered": get_discovered_count(),
		"zone_counts": get_zone_counts(),
	}
	crowd_ready.emit(summary)
	return summary


func _physics_process(delta: float) -> void:
	if not _built or not is_inside_tree():
		return
	var dt: float = clampf(delta, 0.0, 0.1)
	_sim_time += dt

	var space_state: PhysicsDirectSpaceState3D = _get_space_state()
	if space_state == null:
		return

	# Wait 2 physics frames after world collisions are built before finalizing
	# spawn clearance (4-dir wall check + building exclusion) & ground-snap.
	if not _initial_ground_snap_done:
		_physics_warmup_frames += 1
		if _physics_warmup_frames < PHYSICS_WARMUP_FRAMES:
			return
		_finalize_all_npcs_after_physics_ready(space_state)
		_initial_ground_snap_done = true
		return

	var ref_pos: Vector3 = _get_player_or_camera_position()

	# Update Hero Story NPCs (ground-snapped, idle motion + face player when talking)
	for slot: Dictionary in _hero_slots:
		_tick_npc_slot(slot, dt, ref_pos, true, space_state)

	# Update 72 active ordered crowd NPCs (3-whisker wall steering + every-frame ground-snap)
	for slot: Dictionary in _active_slots:
		_tick_npc_slot(slot, dt, ref_pos, false, space_state)

	# Periodic dynamic identity streaming as player moves across Harare CBD
	_stream_check_accum += dt
	if _stream_check_accum >= 2.5:
		_stream_check_accum = 0.0
		_stream_distant_crowd_identities(ref_pos)


# =============================================================================
# PUBLIC API FOR DIALOGUE HUD, AMBIENT CHATTER, MINIMAP & MISSIONS
# =============================================================================

func get_nearest_interactable_npc(world_pos: Vector3, max_dist: float = 3.8) -> Dictionary:
	var best_dist_sq: float = max_dist * max_dist
	var best_slot: Dictionary = {}

	for slot: Dictionary in _hero_slots:
		var node: Node3D = slot.get("node", null) as Node3D
		if node == null or not is_instance_valid(node) or not node.visible:
			continue
		var d_sq: float = world_pos.distance_squared_to(_node_world_pos(node))
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best_slot = slot

	for slot: Dictionary in _active_slots:
		var node: Node3D = slot.get("node", null) as Node3D
		if node == null or not is_instance_valid(node) or not node.visible:
			continue
		var d_sq: float = world_pos.distance_squared_to(_node_world_pos(node))
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best_slot = slot

	if best_slot.is_empty():
		return {}

	return {
		"node": best_slot["node"] as Node3D,
		"data": (best_slot["data"] as Dictionary).duplicate(true),
		"distance": sqrt(best_dist_sq),
	}


func set_talking_npc(npc_node: Node3D, player_pos: Vector3) -> void:
	if npc_node == null or not is_instance_valid(npc_node):
		clear_talking_npc()
		return
	var iid: int = npc_node.get_instance_id()
	if not _slot_by_node.has(iid):
		return
	if not _talking_slot.is_empty() and _talking_slot.get("node", null) != npc_node:
		_set_slot_arp_talking(_talking_slot, false)
	var slot: Dictionary = _slot_by_node[iid] as Dictionary
	_talking_slot = slot
	_talking_player_pos = player_pos
	_set_slot_arp_talking(slot, true)
	var rec: Dictionary = slot.get("data", {}) as Dictionary
	var npc_id: String = str(rec.get("id", ""))
	if not npc_id.is_empty():
		mark_npc_discovered(npc_id)


func clear_talking_npc() -> void:
	if not _talking_slot.is_empty():
		_set_slot_arp_talking(_talking_slot, false)
	_talking_slot = {}


func get_total_roster_count() -> int:
	return _roster.size()


func get_total_npc_count() -> int:
	return _roster.size()


func get_discovered_count() -> int:
	return _discovered_ids.size()


func get_discovered_npcs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cid: Variant in _discovered_ids.keys():
		var key: String = str(cid)
		if _roster_by_id.has(key):
			out.append((_roster_by_id[key] as Dictionary).duplicate(true))
	return out


func mark_npc_discovered(npc_id: String) -> void:
	if npc_id.is_empty():
		return
	if _discovered_ids.has(npc_id):
		return
	_discovered_ids[npc_id] = true
	npc_discovered.emit(npc_id, _discovered_ids.size(), get_total_roster_count())


func get_all_npc_records() -> Array[Dictionary]:
	return _roster


func get_active_npcs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot: Dictionary in _hero_slots:
		var node: Node3D = slot.get("node", null) as Node3D
		if node != null and is_instance_valid(node):
			out.append({
				"node": node,
				"data": (slot["data"] as Dictionary).duplicate(true),
				"pos": _node_world_pos(node),
				"zone": str(slot.get("zone", "")),
				"is_hero": true,
			})
	for slot: Dictionary in _active_slots:
		var node: Node3D = slot.get("node", null) as Node3D
		if node != null and is_instance_valid(node):
			out.append({
				"node": node,
				"data": (slot["data"] as Dictionary).duplicate(true),
				"pos": _node_world_pos(node),
				"zone": str(slot.get("zone", "")),
				"is_hero": false,
			})
	return out


func get_nearby_npcs(world_pos: Vector3, radius: float = 45.0) -> Array[Dictionary]:
	var r_sq: float = radius * radius
	var out: Array[Dictionary] = []
	for entry: Dictionary in get_active_npcs():
		var p: Vector3 = entry["pos"] as Vector3
		var d_sq: float = world_pos.distance_squared_to(p)
		if d_sq <= r_sq:
			entry["distance"] = sqrt(d_sq)
			out.append(entry)
	return out


func get_zone_counts() -> Dictionary:
	var counts: Dictionary = {}
	for z: String in ZONE_ORDER:
		counts[z] = 0
	for slot: Dictionary in _active_slots:
		var z: String = str(slot.get("zone", ""))
		counts[z] = int(counts.get(z, 0)) + 1
	return counts


func get_roster_stats() -> Dictionary:
	return {
		"total": get_total_roster_count(),
		"active": _active_slots.size() + _hero_slots.size(),
		"crowd_active": _active_slots.size(),
		"heroes_active": _hero_slots.size(),
		"discovered": _discovered_ids.size(),
		"zone_counts": get_zone_counts(),
		"physics_snapped": _initial_ground_snap_done,
		"relocated_on_spawn": _relocated_on_spawn_count,
	}


func get_hero_npc_node(hero_id: String) -> Node3D:
	for slot: Dictionary in _hero_slots:
		var rec: Dictionary = slot.get("data", {}) as Dictionary
		if str(rec.get("id", "")) == hero_id:
			return slot.get("node", null) as Node3D
	return null


func is_physics_snap_complete() -> bool:
	return _initial_ground_snap_done


# =============================================================================
# DATA LOADING (512-NPC JSON + SHADER + GLB CACHE)
# =============================================================================

func _ensure_containers() -> void:
	if _heroes_root == null or not is_instance_valid(_heroes_root):
		_heroes_root = get_node_or_null("HeroStoryNPCs") as Node3D
		if _heroes_root == null:
			_heroes_root = Node3D.new()
			_heroes_root.name = "HeroStoryNPCs"
			add_child(_heroes_root)

	if _crowd_root == null or not is_instance_valid(_crowd_root):
		_crowd_root = get_node_or_null("HarareCrowdNPCs") as Node3D
		if _crowd_root == null:
			_crowd_root = Node3D.new()
			_crowd_root.name = "HarareCrowdNPCs"
			add_child(_crowd_root)


func _clear_spawned_nodes() -> void:
	_hero_slots.clear()
	_active_slots.clear()
	_slot_by_node.clear()
	_active_ids.clear()
	_talking_slot = {}
	for root_n: Node3D in [_heroes_root, _crowd_root]:
		if root_n == null or not is_instance_valid(root_n):
			continue
		for ch: Node in root_n.get_children():
			root_n.remove_child(ch)
			ch.queue_free()


func _ensure_white_texture() -> void:
	if _white_tex != null:
		return
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 1.0))
	_white_tex = ImageTexture.create_from_image(img)


func _load_variant_shader() -> void:
	_variant_shader = null
	_shader_uniform_types.clear()

	if ResourceLoader.exists(NPC_VARIANT_SHADER_PATH):
		var res: Resource = load(NPC_VARIANT_SHADER_PATH)
		if res is Shader:
			_variant_shader = res as Shader
	if _variant_shader == null:
		var abs_path: String = ProjectSettings.globalize_path(NPC_VARIANT_SHADER_PATH)
		if FileAccess.file_exists(abs_path):
			var code: String = FileAccess.get_file_as_string(abs_path)
			if not code.is_empty():
				var sh := Shader.new()
				sh.code = code
				_variant_shader = sh

	if _variant_shader != null:
		for u_info: Dictionary in _variant_shader.get_shader_uniform_list(true):
			var uname: String = str(u_info.get("name", ""))
			if not uname.is_empty():
				_shader_uniform_types[uname] = int(u_info.get("type", TYPE_NIL))


func _load_arp_animator_script() -> void:
	if _arp_animator_script != null:
		return
	if ResourceLoader.exists(ARP_ANIMATOR_PATH):
		var res: Resource = load(ARP_ANIMATOR_PATH)
		if res is Script:
			_arp_animator_script = res as Script


func _load_roster_json() -> void:
	_roster.clear()
	_roster_by_id.clear()
	_zone_rosters.clear()
	_zone_cursors.clear()
	for z: String in ZONE_ORDER:
		_zone_rosters[z] = []
		_zone_cursors[z] = 0

	var raw_entries: Array = []
	var json_text: String = ""
	if FileAccess.file_exists(NPC_ROSTER_JSON_PATH):
		json_text = FileAccess.get_file_as_string(NPC_ROSTER_JSON_PATH)
	else:
		var abs_json: String = ProjectSettings.globalize_path(NPC_ROSTER_JSON_PATH)
		if FileAccess.file_exists(abs_json):
			json_text = FileAccess.get_file_as_string(abs_json)

	if not json_text.is_empty():
		var parsed: Variant = JSON.parse_string(json_text)
		if parsed is Array:
			raw_entries = parsed as Array
		elif parsed is Dictionary:
			var d: Dictionary = parsed as Dictionary
			for key: String in ["npcs", "roster", "characters", "items", "entries"]:
				if d.has(key) and d[key] is Array:
					raw_entries = d[key] as Array
					break

	if raw_entries.is_empty():
		raw_entries = _generate_fallback_roster(TARGET_ROSTER_COUNT)

	for i: int in range(raw_entries.size()):
		if not (raw_entries[i] is Dictionary):
			continue
		var norm: Dictionary = _normalize_npc_record(raw_entries[i] as Dictionary, i)
		_roster.append(norm)
		_roster_by_id[str(norm["id"])] = norm
		var zone_key: String = str(norm["zone"])
		if not _zone_rosters.has(zone_key):
			zone_key = ZONE_ORDER[i % ZONE_ORDER.size()]
			norm["zone"] = zone_key
		(_zone_rosters[zone_key] as Array).append(norm)

	# Guarantee every zone has entries for streaming even if JSON distribution is skewed
	for z: String in ZONE_ORDER:
		if (_zone_rosters[z] as Array).is_empty() and not _roster.is_empty():
			for k: int in range(mini(32, _roster.size())):
				(_zone_rosters[z] as Array).append(_roster[(k * 7) % _roster.size()])


func _normalize_npc_record(src: Dictionary, idx: int) -> Dictionary:
	var rec: Dictionary = src.duplicate(true)
	var npc_id: String = str(rec.get("id", rec.get("npc_id", "harare_npc_%03d" % (idx + 1))))
	var npc_name: String = str(rec.get("name", rec.get("full_name", "Harare Resident #%d" % (idx + 1))))
	var role: String = str(rec.get("role", rec.get("occupation", rec.get("archetype", "Harare Commuter"))))
	var raw_zone: String = str(rec.get("hangout_zone", rec.get("zone", rec.get("district", rec.get("home_zone", ""))))).to_lower().strip_edges()
	var zone: String = _canonicalize_zone(raw_zone, idx)
	var raw_behavior: String = str(rec.get("behavior", rec.get("ai_behavior", rec.get("routine", "")))).to_lower().strip_edges()
	var behavior: String = _canonicalize_behavior(raw_behavior, zone, idx)

	var raw_model: String = str(rec.get("model", rec.get("glb", rec.get("model_path", rec.get("mesh_path", "")))))
	if raw_model.is_empty() and rec.has("mesh_category") and rec.has("mesh_index"):
		var m_cat: String = str(rec.get("mesh_category", "")).to_lower().strip_edges()
		var m_idx: int = int(rec.get("mesh_index", 1))
		if not m_cat.is_empty() and m_idx > 0:
			raw_model = "npc_%s_%02d.glb" % [m_cat, m_idx]
	var glb_path: String = _resolve_npc_glb_path(raw_model, idx)

	var story: String = str(rec.get("story", rec.get("backstory", rec.get("bio", ""))))
	if story.is_empty():
		story = "%s works as a %s around %s in Harare CBD." % [npc_name, role, zone.replace("_", " ").capitalize()]

	var dialogue_lines: Array[String] = []
	var raw_dlg: Variant = rec.get("dialogue", rec.get("dialogue_lines", rec.get("lines", [])))
	if raw_dlg is Array:
		for line_v: Variant in (raw_dlg as Array):
			var s_line: String = str(line_v).strip_edges()
			if not s_line.is_empty():
				dialogue_lines.append(s_line)
	elif raw_dlg is String and not (raw_dlg as String).strip_edges().is_empty():
		dialogue_lines.append((raw_dlg as String).strip_edges())
	if dialogue_lines.is_empty():
		dialogue_lines = [
			"Mhoro! Busy afternoon down here near %s." % zone.replace("_", " ").capitalize(),
			"You hear people talking by Joina City? Everyone's got a tip on what moved through the CBD.",
		]

	rec["id"] = npc_id
	rec["name"] = npc_name
	rec["role"] = role
	rec["zone"] = zone
	rec["behavior"] = behavior
	rec["glb"] = glb_path
	rec["story"] = story
	rec["dialogue"] = dialogue_lines
	# Keep Joina City Atrium & everyday Harare shoppers in authentic casual/everyday/youth attire
	# unless the citizen's role is explicitly corporate/banking/office.
	var role_low: String = role.to_lower()
	var is_corporate_role: bool = (
		role_low.contains("analyst")
		or role_low.contains("bank")
		or role_low.contains("accountant")
		or role_low.contains("lawyer")
		or role_low.contains("executive")
		or role_low.contains("manager")
	)
	if zone == "joina_atrium" and glb_path.contains("npc_office_") and not is_corporate_role:
		glb_path = HARARE_EVERYDAY_GLBS[idx % HARARE_EVERYDAY_GLBS.size()]
		rec["glb"] = glb_path

	rec["is_hero"] = bool(rec.get("is_hero", false))
	var raw_skin: Vector3 = _parse_rgb_vec3(rec.get("skin_rgb", [0.26, 0.15, 0.095]), Vector3(0.26, 0.15, 0.095))
	rec["skin_rgb"] = _sanitize_zimbabwe_skin_rgb(raw_skin, idx)
	rec["melanin_strength"] = clampf(float(rec.get("melanin_strength", 0.93)), 0.88, 0.98)
	rec["outfit_hue_shift"] = float(rec.get("outfit_hue_shift", 0.0))
	rec["outfit_sat_scale"] = float(rec.get("outfit_sat_scale", 1.0))
	rec["outfit_val_scale"] = float(rec.get("outfit_val_scale", 1.0))
	rec["outfit_tint_rgb"] = _parse_rgb_vec3(rec.get("outfit_tint_rgb", [1.0, 1.0, 1.0]), Vector3(1.0, 1.0, 1.0))
	rec["height_scale"] = clampf(float(rec.get("height_scale", rec.get("scale", 1.0))), 0.88, 1.12)
	rec["seed_idx"] = idx
	return rec


func _canonicalize_zone(raw_zone: String, idx: int) -> String:
	if ZONE_LAYOUTS.has(raw_zone):
		return raw_zone
	if raw_zone.contains("atrium") or raw_zone.contains("mall") or raw_zone.contains("interior"):
		return "joina_atrium"
	if raw_zone.contains("joina") or raw_zone.contains("plaza"):
		return "joina_plaza"
	if raw_zone.contains("samora") or raw_zone.contains("rbz"):
		return "samora_machel"
	if raw_zone.contains("jason") or raw_zone.contains("moyo"):
		return "jason_moyo"
	if raw_zone.contains("speke") or raw_zone.contains("agostinho"):
		return "speke_ave"
	if raw_zone.contains("first"):
		return "first_street"
	if raw_zone.contains("julius") or raw_zone.contains("nyerere"):
		return "julius_nyerere"
	if raw_zone.contains("construct"):
		return "construction_zone"
	return ZONE_ORDER[idx % ZONE_ORDER.size()]


func _canonicalize_behavior(raw_behavior: String, zone: String, idx: int) -> String:
	match raw_behavior:
		"walk_sidewalk", "commute_rush", "browse_mall", "hangout_idle", "vendor_stand":
			return raw_behavior
	if raw_behavior.contains("rush") or raw_behavior.contains("commut"):
		return "commute_rush"
	if raw_behavior.contains("browse") or raw_behavior.contains("shop"):
		return "browse_mall"
	if raw_behavior.contains("vendor") or raw_behavior.contains("stall") or raw_behavior.contains("hawker"):
		return "vendor_stand"
	if raw_behavior.contains("idle") or raw_behavior.contains("hang") or raw_behavior.contains("stand"):
		return "hangout_idle"
	if zone == "joina_atrium":
		return "browse_mall" if (idx % 3 != 0) else "hangout_idle"
	var defaults: PackedStringArray = ["walk_sidewalk", "walk_sidewalk", "commute_rush", "hangout_idle", "vendor_stand"]
	return defaults[idx % defaults.size()]


func _resolve_npc_glb_path(raw_model: String, idx: int) -> String:
	if not raw_model.is_empty():
		if raw_model.begins_with("res://") or raw_model.begins_with("/"):
			return raw_model
		var candidate: String = NPC_GLB_DIR.path_join(raw_model)
		if not candidate.ends_with(".glb"):
			candidate += ".glb"
		return candidate
	return NPC_GLB_CATALOG[idx % NPC_GLB_CATALOG.size()]


func _parse_rgb_vec3(val: Variant, fallback: Vector3) -> Vector3:
	if val is Vector3:
		return val as Vector3
	if val is Color:
		var c: Color = val as Color
		return Vector3(c.r, c.g, c.b)
	if val is Array and (val as Array).size() >= 3:
		var a: Array = val as Array
		var r: float = float(a[0])
		var g: float = float(a[1])
		var b: float = float(a[2])
		if r > 1.0 or g > 1.0 or b > 1.0:
			r /= 255.0
			g /= 255.0
			b /= 255.0
		return Vector3(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0))
	if val is String and (val as String).begins_with("#"):
		var c2: Color = Color.html(val as String)
		return Vector3(c2.r, c2.g, c2.b)
	return fallback


func _generate_fallback_roster(count: int) -> Array:
	var first_names: PackedStringArray = [
		"Tatenda", "Rumbidzai", "Kudzai", "Nyasha", "Tinashe", "Chiedza",
		"Farai", "Rutendo", "Simba", "Anesu", "Blessing", "Tariro",
		"Tapiwa", "Vimbai", "Panashe", "Munashe", "Shingi", "Rudo",
	]
	var last_names: PackedStringArray = [
		"Moyo", "Ncube", "Sibanda", "Dube", "Ndlovu", "Chikwanda",
		"Mutasa", "Gumbo", "Chiwenga", "Banda", "Mupfumi", "Katsande",
		"Makoni", "Zvinavashe", "Hove", "Chigumba", "Marufu", "Nyoni",
	]
	var roles: PackedStringArray = [
		"CBD Commuter", "Joina City Shopper", "Street Vendor", "Accountant",
		"Kombi Rank Runner", "Tech Entrepreneur", "University Student", "Courier",
	]
	var out: Array = []
	for i: int in range(count):
		var fn: String = first_names[i % first_names.size()]
		var ln: String = last_names[(i / first_names.size()) % last_names.size()]
		var z: String = ZONE_ORDER[i % ZONE_ORDER.size()]
		var r: String = roles[(i * 3) % roles.size()]
		out.append({
			"id": "harare_npc_%03d" % (i + 1),
			"name": "%s %s" % [fn, ln],
			"role": r,
			"zone": z,
			"behavior": _canonicalize_behavior("", z, i),
			"model": NPC_GLB_CATALOG[i % NPC_GLB_CATALOG.size()],
			"skin_rgb": [0.16 + float(i % 4) * 0.09, 0.09 + float(i % 4) * 0.06, 0.06 + float(i % 4) * 0.04],
			"melanin_strength": 0.65 + float(i % 5) * 0.07,
			"outfit_hue_shift": fmod(float(i) * 0.137, 1.0) - 0.5,
			"outfit_sat_scale": 0.85 + float(i % 4) * 0.10,
			"outfit_val_scale": 0.85 + float((i + 1) % 4) * 0.08,
			"outfit_tint_rgb": [0.85 + float(i % 3) * 0.07, 0.84 + float((i + 1) % 3) * 0.07, 0.82 + float((i + 2) % 3) * 0.08],
		})
	return out


# =============================================================================
# EXACT FOOT-TO-GROUND GLB NORMALIZATION & CACHING
# =============================================================================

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


func _instantiate_cached_glb(primary_path: String, fallback_idx: int) -> Node3D:
	var candidates: PackedStringArray = PackedStringArray([primary_path])
	if not primary_path.begins_with("res://"):
		candidates.append(NPC_GLB_DIR.path_join(primary_path))
		candidates.append(HERO_GLB_DIR.path_join(primary_path))
	candidates.append(FALLBACK_CHARACTER_GLBS[fallback_idx % FALLBACK_CHARACTER_GLBS.size()])

	for path: String in candidates:
		if path.is_empty():
			continue
		if _glb_template_cache.has(path):
			var tmpl: Node3D = _glb_template_cache[path] as Node3D
			if is_instance_valid(tmpl):
				return tmpl.duplicate() as Node3D
		if ResourceLoader.exists(path) or FileAccess.file_exists(ProjectSettings.globalize_path(path)):
			var loaded: Node3D = _load_glb_node(path)
			if loaded != null:
				var normalized_wrapper: Node3D = _wrap_and_normalize_feet_to_zero(loaded)
				_glb_template_cache[path] = normalized_wrapper
				return normalized_wrapper.duplicate() as Node3D

	return _build_fallback_capsule_visual()


func _wrap_and_normalize_feet_to_zero(loaded_glb: Node3D) -> Node3D:
	## Wraps loaded_glb in a clean local-space root and shifts loaded_glb.position.y
	## by -min_y so local Y = 0.000 is GUARANTEED to be the exact soles of the shoes.
	var wrapper := Node3D.new()
	wrapper.name = "FootNormalizedGLB"
	wrapper.add_child(loaded_glb)

	var min_y: float = _compute_subtree_min_y_in_root(wrapper)
	if min_y != INF and absf(min_y) > 0.0001 and absf(min_y) < 10.0:
		loaded_glb.position.y -= min_y
	return wrapper


func _compute_subtree_min_y_in_root(root_node: Node3D) -> float:
	var min_y: float = INF
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var aabb: AABB = mi.get_aabb()
				var rel: Transform3D = _compute_relative_transform(mi, root_node)
				for i: int in range(8):
					var pt: Vector3 = rel * aabb.get_endpoint(i)
					if pt.y < min_y:
						min_y = pt.y
		for ch: Node in cur.get_children():
			stack.append(ch)
	return min_y


func _compute_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var chain: Array[Transform3D] = []
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			chain.append((cur as Node3D).transform)
		cur = cur.get_parent()
	var rel := Transform3D.IDENTITY
	for i: int in range(chain.size() - 1, -1, -1):
		rel = rel * chain[i]
	return rel


func _build_fallback_capsule_visual() -> Node3D:
	var holder := Node3D.new()
	holder.name = "FallbackNPCVisual"
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.72
	mi.mesh = cap
	mi.position = Vector3(0.0, 0.86, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.58, 0.64)
	mat.roughness = 0.82
	mi.set_surface_override_material(0, mat)
	holder.add_child(mi)
	return holder


# =============================================================================
# SHADER VARIANT APPLICATION (npc_variant_pbr.gdshader + StandardMaterial3D fallback)
# =============================================================================

func _sanitize_zimbabwe_skin_rgb(raw_rgb: Vector3, seed_idx: int) -> Vector3:
	var luma: float = raw_rgb.x * 0.299 + raw_rgb.y * 0.587 + raw_rgb.z * 0.114
	var warmth_rg: float = raw_rgb.x - raw_rgb.y
	var warmth_rb: float = raw_rgb.x - raw_rgb.z
	# If pale, washed-out, or greyscale/cool, map deterministically to our authentic Black Zimbabwean palette
	if luma > 0.42 or luma < 0.08 or warmth_rg < 0.03 or warmth_rb < 0.055:
		var base_tone: Vector3 = ZIMBABWE_SKIN_PALETTE[abs(seed_idx) % ZIMBABWE_SKIN_PALETTE.size()]
		var jitter: float = fposmod(float(abs(seed_idx * 17 + 5)), 100.0) / 100.0
		var scale: float = lerpf(0.94, 1.06, jitter)
		return Vector3(
			clampf(base_tone.x * scale, 0.14, 0.48),
			clampf(base_tone.y * scale, 0.085, 0.30),
			clampf(base_tone.z * scale, 0.055, 0.19)
		)
	return Vector3(
		clampf(raw_rgb.x, 0.14, 0.48),
		clampf(raw_rgb.y, 0.085, 0.30),
		clampf(raw_rgb.z, 0.055, 0.19)
	)


func _resolve_harare_clothing_style(rec: Dictionary, group_tag: String, seed_idx: int) -> Dictionary:
	var role_low: String = str(rec.get("role", "")).to_lower()
	var grp_low: String = group_tag.to_lower()
	var is_econet_staff: bool = (
		role_low.contains("econet")
		or role_low.contains("telecom")
		or role_low.contains("sim ")
		or role_low.contains("ecocash")
		or grp_low.contains("atrium_kiosk")
		or grp_low.contains("econet_staff")
	)
	if is_econet_staff:
		return ECONET_STAFF_PALETTE[abs(seed_idx) % ECONET_STAFF_PALETTE.size()]
	return HARARE_CLOTHING_PALETTE[abs(seed_idx) % HARARE_CLOTHING_PALETTE.size()]


func _is_dedicated_skin_surface(base_mat: Material, mesh_name: String) -> bool:
	var mat_name: String = base_mat.resource_name.to_lower() if base_mat != null else ""
	var m_low: String = mesh_name.to_lower()
	for token: String in ["skin", "face", "head", "hand", "neck", "ear"]:
		if mat_name.contains(token) or m_low.contains(token):
			return true
	return false


func _apply_npc_variant_materials(visual_root: Node3D, rec: Dictionary, group_tag: String = "") -> void:
	var seed_idx: int = int(rec.get("seed_idx", abs(str(rec.get("id", "")).hash())))
	var raw_skin: Vector3 = _parse_rgb_vec3(rec.get("skin_rgb", Vector3(0.26, 0.15, 0.095)), Vector3(0.26, 0.15, 0.095))
	var skin_v3: Vector3 = _sanitize_zimbabwe_skin_rgb(raw_skin, seed_idx)
	var melanin: float = clampf(float(rec.get("melanin_strength", 0.93)), 0.88, 0.98)

	var cloth_style: Dictionary = _resolve_harare_clothing_style(rec, group_tag, seed_idx)
	var hue_shift: float = float(cloth_style.get("hue", 0.0)) + clampf(float(rec.get("outfit_hue_shift", 0.0)) * 0.12, -0.04, 0.04)
	var sat_scale: float = clampf(float(cloth_style.get("sat", 1.0)), 0.65, 1.30)
	var val_scale: float = clampf(float(cloth_style.get("val", 0.95)), 0.82, 1.12)
	var tint_v3: Vector3 = cloth_style.get("tint", Vector3(0.72, 0.36, 0.22)) as Vector3
	var tint_mix: float = clampf(float(cloth_style.get("mix", 0.42)), 0.32, 0.58)
	var cloth_rough: float = clampf(float(cloth_style.get("rough", 0.82)), 0.72, 0.88)

	var stack: Array[Node] = [visual_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var surf_count: int = mi.mesh.get_surface_count()
				for s: int in range(surf_count):
					var base_mat: Material = mi.get_surface_override_material(s)
					if base_mat == null:
						base_mat = mi.mesh.surface_get_material(s)
					var force_skin: float = 1.0 if _is_dedicated_skin_surface(base_mat, mi.name) else 0.0
					var new_mat: Material = _build_variant_surface_material(
						base_mat, skin_v3, melanin, force_skin, hue_shift, sat_scale, val_scale, tint_v3, tint_mix, cloth_rough
					)
					if new_mat != null:
						mi.set_surface_override_material(s, new_mat)
		for ch: Node in cur.get_children():
			stack.append(ch)


func _build_variant_surface_material(
	base_mat: Material,
	skin_v3: Vector3,
	melanin: float,
	force_skin: float,
	hue_shift: float,
	sat_scale: float,
	val_scale: float,
	tint_v3: Vector3,
	tint_mix: float,
	cloth_rough: float
) -> Material:
	var albedo_tex: Texture2D = null
	var normal_tex: Texture2D = null
	var base_color := Color(1.0, 1.0, 1.0, 1.0)
	if base_mat is StandardMaterial3D:
		var sm: StandardMaterial3D = base_mat as StandardMaterial3D
		albedo_tex = sm.albedo_texture
		if sm.normal_enabled and sm.normal_texture != null:
			normal_tex = sm.normal_texture
		base_color = sm.albedo_color
	elif base_mat is ShaderMaterial:
		var prev_sh: ShaderMaterial = base_mat as ShaderMaterial
		var prev_tex: Variant = prev_sh.get_shader_parameter("albedo_tex")
		if prev_tex is Texture2D:
			albedo_tex = prev_tex as Texture2D
		var prev_norm: Variant = prev_sh.get_shader_parameter("normal_tex")
		if prev_norm is Texture2D:
			normal_tex = prev_norm as Texture2D

	var safe_cloth_rough: float = clampf(cloth_rough, 0.72, 0.88)

	if _variant_shader != null:
		var sh_mat := ShaderMaterial.new()
		sh_mat.shader = _variant_shader
		sh_mat.set_shader_parameter("albedo_tex", albedo_tex if albedo_tex != null else _white_tex)
		_set_shader_param_if_declared(sh_mat, "base_color_factor", base_color)

		_set_color_or_vec3_uniform(sh_mat, "skin_target_rgb", skin_v3)
		_set_color_or_vec3_uniform(sh_mat, "skin_rgb", skin_v3)
		_set_shader_param_if_declared(sh_mat, "skin_melanin_strength", melanin)
		_set_shader_param_if_declared(sh_mat, "melanin_strength", melanin)
		_set_shader_param_if_declared(sh_mat, "force_skin_override", force_skin)
		_set_shader_param_if_declared(sh_mat, "cloth_hue_shift", hue_shift)
		_set_shader_param_if_declared(sh_mat, "outfit_hue_shift", hue_shift)
		_set_shader_param_if_declared(sh_mat, "cloth_sat_scale", sat_scale)
		_set_shader_param_if_declared(sh_mat, "outfit_sat_scale", sat_scale)
		_set_shader_param_if_declared(sh_mat, "cloth_val_scale", val_scale)
		_set_shader_param_if_declared(sh_mat, "outfit_val_scale", val_scale)
		_set_color_or_vec3_uniform(sh_mat, "cloth_tint", tint_v3)
		_set_color_or_vec3_uniform(sh_mat, "outfit_tint_rgb", tint_v3)
		_set_shader_param_if_declared(sh_mat, "cloth_tint_mix", tint_mix)
		_set_shader_param_if_declared(sh_mat, "cloth_roughness", safe_cloth_rough)
		_set_shader_param_if_declared(sh_mat, "metallic", 0.0)

		if normal_tex != null:
			_set_shader_param_if_declared(sh_mat, "use_normal_map", true)
			_set_shader_param_if_declared(sh_mat, "normal_tex", normal_tex)
		return sh_mat

	var dup_mat: StandardMaterial3D = (base_mat.duplicate() as StandardMaterial3D) if (base_mat is StandardMaterial3D) else StandardMaterial3D.new()
	if albedo_tex != null:
		dup_mat.albedo_texture = albedo_tex
	var tint_col := Color(
		clampf(base_color.r * tint_v3.x * val_scale, 0.05, 1.0),
		clampf(base_color.g * tint_v3.y * val_scale, 0.05, 1.0),
		clampf(base_color.b * tint_v3.z * val_scale, 0.05, 1.0),
		base_color.a
	)
	dup_mat.albedo_color = tint_col
	dup_mat.roughness = safe_cloth_rough
	dup_mat.metallic = 0.0
	return dup_mat


func _set_shader_param_if_declared(sh_mat: ShaderMaterial, uniform_name: String, value: Variant) -> void:
	if _shader_uniform_types.is_empty() or _shader_uniform_types.has(uniform_name):
		sh_mat.set_shader_parameter(uniform_name, value)


func _set_color_or_vec3_uniform(sh_mat: ShaderMaterial, uniform_name: String, v3: Vector3) -> void:
	if not _shader_uniform_types.is_empty() and not _shader_uniform_types.has(uniform_name):
		return
	var utype: int = int(_shader_uniform_types.get(uniform_name, TYPE_VECTOR3))
	if utype == TYPE_COLOR:
		sh_mat.set_shader_parameter(uniform_name, Color(v3.x, v3.y, v3.z, 1.0))
	else:
		sh_mat.set_shader_parameter(uniform_name, v3)


# =============================================================================
# ORDERED HERO & 72-SLOT POOLED CROWD SPAWNING (ZERO RANDOM SCATTER)
# =============================================================================

func _spawn_hero_npcs() -> void:
	for i: int in range(HERO_NPCS.size()):
		var hdef: Dictionary = HERO_NPCS[i].duplicate(true)
		var root := Node3D.new()
		root.name = "Hero_" + str(hdef["id"])
		var spawn_pos: Vector3 = hdef["pos"] as Vector3
		spawn_pos.y = _fallback_ground_y(spawn_pos)
		root.position = spawn_pos
		root.rotation.y = deg_to_rad(float(hdef.get("yaw_deg", 0.0)))
		_heroes_root.add_child(root)

		var visual_holder := Node3D.new()
		visual_holder.name = "VisualRig"
		root.add_child(visual_holder)

		var glb_path: String = str(hdef["glb"])
		var model_node: Node3D = _instantiate_cached_glb(glb_path, i)
		visual_holder.add_child(model_node)
		var hero_phase: float = float(i) * 1.7 + 0.4
		var arp_animator: Node = _attach_arp_animator(model_node, hero_phase)
		var arp_bound: bool = arp_animator != null and arp_animator.has_method("is_bound") and bool(arp_animator.call("is_bound"))

		var slot: Dictionary = {
			"node": root,
			"visual": visual_holder,
			"arp_animator": arp_animator,
			"arp_bound": arp_bound,
			"model_path": glb_path,
			"data": hdef,
			"zone": str(hdef["zone"]),
			"behavior": "hangout_idle",
			"group": "hero",
			"is_hero": true,
			"route": [],
			"wp_idx": 0,
			"wp_dir": 1,
			"lane_offset": 0.0,
			"walk_speed": 0.0,
			"actual_speed": 0.0,
			"stride_accum": hero_phase,
			"base_yaw": root.rotation.y,
			"phase": hero_phase,
			"head_turn_freq": 0.34 + float(i) * 0.07,
			"head_turn_amp": 0.14,
			"lod_accum": 0.0,
			"loop_count": 0,
			"stuck_timer": 0.0,
		}
		_hero_slots.append(slot)
		_slot_by_node[root.get_instance_id()] = slot


func _attach_arp_animator_to_hero(model_node: Node3D) -> Node:
	return _attach_arp_animator(model_node, 0.0)


func _attach_arp_animator(model_node: Node3D, initial_phase: float = 0.0) -> Node:
	if model_node == null or not is_instance_valid(model_node):
		return null
	if _arp_animator_script == null:
		_load_arp_animator_script()
	if _arp_animator_script == null:
		return null

	var existing: Node = model_node.get_node_or_null("V5ARPCharacterAnimator")
	if existing != null and is_instance_valid(existing):
		return existing

	var anim_obj: Variant = _arp_animator_script.new()
	if not (anim_obj is Node):
		return null
	var arp_anim: Node = anim_obj as Node
	arp_anim.name = "V5ARPCharacterAnimator"
	arp_anim.set("auto_process", false)
	arp_anim.set("default_state", "idle")
	model_node.add_child(arp_anim)

	var skels: Array[Node] = model_node.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		var skel: Skeleton3D = skels[0] as Skeleton3D
		if arp_anim.has_method("is_bound") and not bool(arp_anim.call("is_bound")):
			if arp_anim.has_method("bind_skeleton"):
				arp_anim.call("bind_skeleton", skel, true, model_node)
		# Seed unique idle/breathing phase offset so no two citizens move in lockstep
		if initial_phase > 0.001 and arp_anim.has_method("update_animation"):
			var phase_dt: float = fposmod(initial_phase, 0.95)
			arp_anim.call("update_animation", minf(phase_dt, 0.1), "idle", 0.0, 0.0, 0.0)
	return arp_anim


func _set_slot_arp_talking(slot: Dictionary, talking: bool) -> void:
	var arp_anim: Variant = slot.get("arp_animator", null)
	if arp_anim is Node and is_instance_valid(arp_anim):
		var anim_node: Node = arp_anim as Node
		if anim_node.has_method("set_talking"):
			anim_node.call("set_talking", talking, 0.85 if talking else 1.0)


func _spawn_pooled_crowd() -> void:
	var target_total: int = maxi(1, active_pool_size)
	var spawned: int = 0

	for zone_key: String in ZONE_ORDER:
		var quota: int = int(ZONE_SLOT_QUOTAS.get(zone_key, 6))
		if spawned + quota > target_total:
			quota = target_total - spawned
		if quota <= 0:
			break

		var layout: Dictionary = ZONE_LAYOUTS[zone_key] as Dictionary
		var routes: Array = layout.get("routes", []) as Array
		var idles: Array = layout.get("idles", []) as Array
		var lane_half: float = float(layout.get("lane_half_width", 0.50))
		var planned_walkers: int = mini(quota, int(layout.get("walker_count", quota)))
		if routes.is_empty():
			planned_walkers = 0

		for s: int in range(quota):
			var rec: Dictionary = _pull_next_identity_for_zone(zone_key)
			if rec.is_empty():
				break
			var is_walker_slot: bool = (s < planned_walkers) and not routes.is_empty()
			var slot: Dictionary = _create_ordered_crowd_slot(
				rec,
				zone_key,
				s,
				is_walker_slot,
				planned_walkers,
				routes,
				idles,
				lane_half
			)
			_active_slots.append(slot)
			_slot_by_node[(slot["node"] as Node3D).get_instance_id()] = slot
			spawned += 1


func _create_ordered_crowd_slot(
	rec: Dictionary,
	zone_key: String,
	local_idx: int,
	is_walker_slot: bool,
	total_walkers_in_zone: int,
	routes: Array,
	idles: Array,
	lane_half: float
) -> Dictionary:
	var root := Node3D.new()
	root.name = "Crowd_%s_%02d" % [zone_key, local_idx]
	_crowd_root.add_child(root)

	var visual_holder := Node3D.new()
	visual_holder.name = "VisualRig"
	root.add_child(visual_holder)

	var route_pts: Array[Vector3] = []
	var wp_idx: int = 0
	var wp_dir: int = 1
	var lane_offset: float = 0.0
	var spawn_pos: Vector3 = PLAYER_SPAWN_REF + Vector3(3.0, 0.0, -6.0)
	var spawn_yaw: float = 0.0
	var group_tag: String = "sidewalk_lane"
	var assigned_behavior: String = str(rec.get("behavior", "walk_sidewalk"))
	var walk_speed: float = 0.0

	if is_walker_slot and not routes.is_empty():
		var route_count: int = routes.size()
		var route_idx: int = local_idx % route_count
		var rank_on_route: int = local_idx / route_count
		var walkers_on_route: int = maxi(1, int(ceil(float(total_walkers_in_zone - route_idx) / float(route_count))))

		var raw_route: Array = routes[route_idx] as Array
		for pt_v: Variant in raw_route:
			route_pts.append(pt_v as Vector3)

		# Disciplined two-way sidewalk lanes: even rank walks forward (+lane), odd rank walks reverse (-lane)
		wp_dir = 1 if (rank_on_route % 2 == 0) else -1
		lane_offset = lane_half * float(wp_dir)

		# Evenly spaced deterministic progress along the full polyline (ZERO random scatter)
		var u_progress: float = (float(rank_on_route) + 0.5) / float(walkers_on_route)
		var sample: Dictionary = _sample_polyline_at_fraction(route_pts, u_progress)
		wp_idx = int(sample["seg_idx"])
		var base_pt: Vector3 = sample["pos"] as Vector3
		var seg_dir: Vector3 = sample["dir"] as Vector3
		var right_v: Vector3 = Vector3(-seg_dir.z, 0.0, seg_dir.x).normalized() if seg_dir.length_squared() > 0.001 else Vector3.RIGHT
		spawn_pos = base_pt + right_v * lane_offset

		var face_dir: Vector3 = seg_dir * float(wp_dir)
		if face_dir.length_squared() > 0.001:
			spawn_yaw = atan2(face_dir.x, face_dir.z)

		# Natural citizen walking speed variation strictly within 1.12–1.42 m/s
		var speed_seed: int = abs(str(rec.get("id", "")).hash() + local_idx * 31 + zone_key.hash())
		var speed_u: float = float(speed_seed % 1000) / 999.0
		if zone_key == "joina_atrium":
			assigned_behavior = "browse_mall"
			walk_speed = lerpf(1.12, 1.26, speed_u)
			group_tag = "atrium_corridor_%d" % route_idx
		elif assigned_behavior == "commute_rush":
			walk_speed = lerpf(1.28, 1.42, speed_u)
			group_tag = "%s_lane_%d" % [zone_key, route_idx]
		else:
			assigned_behavior = "walk_sidewalk"
			walk_speed = lerpf(1.15, 1.38, speed_u)
			group_tag = "%s_lane_%d" % [zone_key, route_idx]
	elif not idles.is_empty():
		var idle_idx: int = (local_idx - total_walkers_in_zone) % idles.size()
		if idle_idx < 0:
			idle_idx = local_idx % idles.size()
		var idle_cfg: Dictionary = idles[idle_idx] as Dictionary
		spawn_pos = idle_cfg["pos"] as Vector3
		var base_deg: float = float(idle_cfg.get("yaw_deg", 0.0))
		# Slight organic stance angle offset (+/- 4..9 deg) so conversing pairs & queues look natural
		var stance_sign: float = 1.0 if (local_idx % 2 == 0) else -1.0
		var stance_offset_deg: float = stance_sign * (4.0 + float((local_idx * 7) % 6))
		spawn_yaw = deg_to_rad(base_deg + stance_offset_deg)
		group_tag = str(idle_cfg.get("group", zone_key + "_station"))
		assigned_behavior = "hangout_idle"
		walk_speed = 0.0
	elif not routes.is_empty():
		var fallback_r: Array = routes[0] as Array
		spawn_pos = fallback_r[local_idx % fallback_r.size()] as Vector3
		spawn_yaw = 0.0
		assigned_behavior = "hangout_idle"
		walk_speed = 0.0

	spawn_pos.y = _fallback_ground_y(spawn_pos)
	root.position = spawn_pos
	root.rotation.y = spawn_yaw

	var phase_seed: float = fposmod(float(local_idx) * 1.37 + float(abs(zone_key.hash()) % 17) * 0.41, TAU)
	var slot: Dictionary = {
		"node": root,
		"visual": visual_holder,
		"arp_animator": null,
		"arp_bound": false,
		"model_path": "",
		"data": rec,
		"zone": zone_key,
		"behavior": assigned_behavior,
		"group": group_tag,
		"is_hero": false,
		"route": route_pts,
		"wp_idx": wp_idx,
		"wp_dir": wp_dir,
		"lane_offset": lane_offset,
		"walk_speed": walk_speed,
		"actual_speed": 0.0,
		"stride_accum": phase_seed,
		"base_yaw": spawn_yaw,
		"phase": phase_seed,
		"head_turn_freq": 0.28 + fposmod(float(local_idx) * 0.073, 0.24),
		"head_turn_amp": 0.11 + fposmod(float(local_idx) * 0.037, 0.09),
		"lod_accum": fmod(float(local_idx) * 0.013, LOD_SLOW_TICK_INTERVAL),
		"loop_count": 0,
		"stuck_timer": 0.0,
	}
	_bind_identity_to_slot(slot, rec, local_idx)
	return slot


func _sample_polyline_at_fraction(pts: Array[Vector3], frac: float) -> Dictionary:
	if pts.size() < 2:
		return {"pos": pts[0] if not pts.is_empty() else Vector3.ZERO, "dir": Vector3.FORWARD, "seg_idx": 0}
	var seg_lengths: PackedFloat32Array = PackedFloat32Array()
	var total_len: float = 0.0
	for i: int in range(pts.size() - 1):
		var d: float = Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z).length()
		seg_lengths.append(d)
		total_len += d
	if total_len <= 0.001:
		return {"pos": pts[0], "dir": Vector3.FORWARD, "seg_idx": 0}

	var target_dist: float = clampf(frac, 0.02, 0.98) * total_len
	var accum: float = 0.0
	for i: int in range(seg_lengths.size()):
		var sl: float = seg_lengths[i]
		if accum + sl >= target_dist or i == seg_lengths.size() - 1:
			var local_t: float = clampf((target_dist - accum) / maxf(sl, 0.001), 0.0, 1.0)
			var pos: Vector3 = pts[i].lerp(pts[i + 1], local_t)
			var dir: Vector3 = pts[i + 1] - pts[i]
			dir.y = 0.0
			dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
			return {"pos": pos, "dir": dir, "seg_idx": i}
		accum += sl

	var last_dir: Vector3 = pts[pts.size() - 1] - pts[pts.size() - 2]
	last_dir.y = 0.0
	return {
		"pos": pts[pts.size() - 1],
		"dir": last_dir.normalized() if last_dir.length_squared() > 0.0001 else Vector3.FORWARD,
		"seg_idx": pts.size() - 2,
	}


func _bind_identity_to_slot(slot: Dictionary, rec: Dictionary, fallback_idx: int) -> void:
	var old_rec: Dictionary = slot.get("data", {}) as Dictionary
	var old_id: String = str(old_rec.get("id", ""))
	if not old_id.is_empty():
		_active_ids.erase(old_id)

	var new_id: String = str(rec.get("id", ""))
	if not new_id.is_empty():
		_active_ids[new_id] = true

	slot["data"] = rec
	var target_glb: String = str(rec.get("glb", NPC_GLB_CATALOG[fallback_idx % NPC_GLB_CATALOG.size()]))
	var visual_holder: Node3D = slot["visual"] as Node3D

	if str(slot.get("model_path", "")) != target_glb or visual_holder.get_child_count() == 0:
		for ch: Node in visual_holder.get_children():
			visual_holder.remove_child(ch)
			ch.queue_free()
		var inst: Node3D = _instantiate_cached_glb(target_glb, fallback_idx)
		visual_holder.add_child(inst)
		var arp_anim: Node = _attach_arp_animator(inst, float(slot.get("phase", 0.0)))
		slot["arp_animator"] = arp_anim
		slot["arp_bound"] = arp_anim != null and arp_anim.has_method("is_bound") and bool(arp_anim.call("is_bound"))
		slot["model_path"] = target_glb
	elif slot.get("arp_animator", null) == null and visual_holder.get_child_count() > 0:
		var first_child: Node = visual_holder.get_child(0)
		if first_child is Node3D:
			var arp_anim2: Node = _attach_arp_animator(first_child as Node3D, float(slot.get("phase", 0.0)))
			slot["arp_animator"] = arp_anim2
			slot["arp_bound"] = arp_anim2 != null and arp_anim2.has_method("is_bound") and bool(arp_anim2.call("is_bound"))

	var h_scale: float = float(rec.get("height_scale", 1.0))
	visual_holder.scale = Vector3.ONE * h_scale
	_apply_npc_variant_materials(visual_holder, rec, str(slot.get("group", "")))


func _pull_next_identity_for_zone(zone_key: String) -> Dictionary:
	var pool: Array = _zone_rosters.get(zone_key, _roster) as Array
	if pool.is_empty():
		pool = _roster
	if pool.is_empty():
		return {}

	var cursor: int = int(_zone_cursors.get(zone_key, 0))
	var pool_size: int = pool.size()
	for attempt: int in range(pool_size):
		var idx: int = (cursor + attempt) % pool_size
		var cand: Dictionary = pool[idx] as Dictionary
		var cid: String = str(cand.get("id", ""))
		if not _active_ids.has(cid):
			_zone_cursors[zone_key] = (idx + 1) % pool_size
			return cand

	for g_idx: int in range(_roster.size()):
		var g_cand: Dictionary = _roster[(cursor + g_idx) % _roster.size()]
		if not _active_ids.has(str(g_cand.get("id", ""))):
			_zone_cursors[zone_key] = (cursor + g_idx + 1) % _roster.size()
			return g_cand

	_zone_cursors[zone_key] = (cursor + 1) % pool_size
	return pool[cursor % pool_size] as Dictionary


func _stream_distant_crowd_identities(ref_pos: Vector3) -> void:
	var cycled: int = 0
	for i: int in range(_active_slots.size()):
		if cycled >= 4:
			break
		var slot: Dictionary = _active_slots[i]
		if not _talking_slot.is_empty() and _talking_slot.get("node", null) == slot.get("node", null):
			continue
		var node: Node3D = slot["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var d_sq: float = ref_pos.distance_squared_to(_node_world_pos(node))
		if d_sq > LOD_HIDE_DIST_SQ and int(slot.get("loop_count", 0)) >= 1:
			var next_rec: Dictionary = _pull_next_identity_for_zone(str(slot["zone"]))
			if not next_rec.is_empty():
				_bind_identity_to_slot(slot, next_rec, i)
				slot["loop_count"] = 0
				cycled += 1


# =============================================================================
# POST-COLLISION PHYSICS FINALIZATION (2 FRAMES AFTER WORLD COLLISIONS READY)
# =============================================================================

func _finalize_all_npcs_after_physics_ready(space_state: PhysicsDirectSpaceState3D) -> void:
	_cache_building_exclusion_aabbs()

	for slot: Dictionary in _hero_slots:
		_validate_and_snap_spawn_slot(slot, space_state)

	for slot: Dictionary in _active_slots:
		_validate_and_snap_spawn_slot(slot, space_state)


func _cache_building_exclusion_aabbs() -> void:
	_building_exclusion_aabbs.clear()
	var showcase_root: Node = _find_showcase_root()
	if showcase_root == null:
		return
	if ResourceLoader.exists(WORLD_COLLISION_BUILDER_PATH):
		var builder_res: Resource = load(WORLD_COLLISION_BUILDER_PATH)
		if builder_res != null and builder_res.has_method("get_building_exclusion_aabbs"):
			var raw_aabbs: Variant = builder_res.call("get_building_exclusion_aabbs", showcase_root)
			if raw_aabbs is Array:
				for item: Variant in (raw_aabbs as Array):
					if item is AABB:
						_building_exclusion_aabbs.append(item as AABB)


func _find_showcase_root() -> Node:
	var cur: Node = self
	while cur != null:
		if cur.get_node_or_null("ArchitectureRoot") != null or cur.get_node_or_null("LandmarksRoot") != null:
			return cur
		cur = cur.get_parent()
	if is_inside_tree() and get_tree().current_scene != null:
		return get_tree().current_scene
	return get_parent()


func _validate_and_snap_spawn_slot(slot: Dictionary, space_state: PhysicsDirectSpaceState3D) -> void:
	var node: Node3D = slot["node"] as Node3D
	if node == null or not is_instance_valid(node):
		return

	var pos: Vector3 = _node_world_pos(node)
	var snapped_y: float = _raycast_ground_y(pos, pos.y, space_state)
	var test_pos := Vector3(pos.x, snapped_y, pos.z)

	if _is_spawn_point_valid(test_pos, space_state):
		node.global_position = test_pos
		return

	# Automatically relocate to the nearest clear waypoint / sidewalk spot!
	var relocated: Vector3 = _find_nearest_clear_position(test_pos, slot, space_state)
	node.global_position = relocated
	_relocated_on_spawn_count += 1


func _is_spawn_point_valid(world_pos: Vector3, space_state: PhysicsDirectSpaceState3D) -> bool:
	# 1. Must NOT be inside any solid exterior building exclusion AABB
	if _is_inside_building_aabb(world_pos, SPAWN_BUILDING_MARGIN):
		return false

	# 2. Must have a real solid floor/sidewalk collider directly beneath feet
	var ground_hit: Dictionary = _raycast_ground_hit(world_pos, world_pos.y, space_state)
	if ground_hit.is_empty():
		return false
	var floor_y: float = (ground_hit["position"] as Vector3).y
	var waist_pt := Vector3(world_pos.x, floor_y + WAIST_HEIGHT_OFFSET, world_pos.z)

	# 3. Waist point must NOT be inside any StaticBody3D collider
	var pq := PhysicsPointQueryParameters3D.new()
	pq.position = waist_pt
	pq.collision_mask = ground_collision_mask
	pq.collide_with_areas = false
	pq.collide_with_bodies = true
	if not space_state.intersect_point(pq, 2).is_empty():
		return false

	# 4. Upward raycast (0.25m -> 1.95m) must be clear (not trapped inside a solid box)
	var up_q := PhysicsRayQueryParameters3D.create(
		Vector3(world_pos.x, floor_y + 0.25, world_pos.z),
		Vector3(world_pos.x, floor_y + HEAD_CHECK_TOP_OFFSET, world_pos.z),
		ground_collision_mask
	)
	up_q.collide_with_areas = false
	up_q.collide_with_bodies = true
	if not space_state.intersect_ray(up_q).is_empty():
		return false

	# 5. 4-direction horizontal clearance raycast (0.75m radius at waist height y + 0.9m)
	var dirs: Array[Vector3] = [
		Vector3(1.0, 0.0, 0.0),
		Vector3(-1.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3(0.0, 0.0, -1.0),
	]
	for d: Vector3 in dirs:
		var hq := PhysicsRayQueryParameters3D.create(
			waist_pt,
			waist_pt + d * SPAWN_CLEARANCE_RADIUS,
			ground_collision_mask
		)
		hq.collide_with_areas = false
		hq.collide_with_bodies = true
		if not space_state.intersect_ray(hq).is_empty():
			return false

	return true


func _find_nearest_clear_position(
	origin_pos: Vector3,
	slot: Dictionary,
	space_state: PhysicsDirectSpaceState3D
) -> Vector3:
	# Stage 1: Deterministic concentric rings around the desired position
	var radii: PackedFloat32Array = PackedFloat32Array([1.0, 1.8, 2.8, 4.0, 5.5, 7.5, 10.0])
	var angle_steps: int = 12
	for r: float in radii:
		for a_idx: int in range(angle_steps):
			var ang: float = TAU * float(a_idx) / float(angle_steps)
			var cand := Vector3(
				origin_pos.x + cos(ang) * r,
				origin_pos.y,
				origin_pos.z + sin(ang) * r
			)
			var g_hit: Dictionary = _raycast_ground_hit(cand, origin_pos.y, space_state)
			if g_hit.is_empty():
				continue
			cand.y = (g_hit["position"] as Vector3).y
			if _is_spawn_point_valid(cand, space_state):
				return cand

	# Stage 2: Search along the slot's own route or zone routes
	var zone_key: String = str(slot.get("zone", "joina_plaza"))
	var candidate_anchors: Array[Vector3] = []
	var slot_route: Array = slot.get("route", []) as Array
	for pt_v: Variant in slot_route:
		candidate_anchors.append(pt_v as Vector3)
	if ZONE_LAYOUTS.has(zone_key):
		var layout: Dictionary = ZONE_LAYOUTS[zone_key] as Dictionary
		for r_arr: Variant in (layout.get("routes", []) as Array):
			for pt_v: Variant in (r_arr as Array):
				candidate_anchors.append(pt_v as Vector3)

	for anchor: Vector3 in candidate_anchors:
		var a_hit: Dictionary = _raycast_ground_hit(anchor, anchor.y, space_state)
		if not a_hit.is_empty():
			var a_pos := Vector3(anchor.x, (a_hit["position"] as Vector3).y, anchor.z)
			if _is_spawn_point_valid(a_pos, space_state):
				return a_pos
		for r2: float in [1.5, 3.0, 5.0]:
			for a_idx: int in range(8):
				var ang: float = TAU * float(a_idx) / 8.0
				var cand2 := Vector3(anchor.x + cos(ang) * r2, anchor.y, anchor.z + sin(ang) * r2)
				var g_hit2: Dictionary = _raycast_ground_hit(cand2, anchor.y, space_state)
				if g_hit2.is_empty():
					continue
				cand2.y = (g_hit2["position"] as Vector3).y
				if _is_spawn_point_valid(cand2, space_state):
					return cand2

	# Stage 3: Guaranteed clear fallback at Joina North Plaza promenade
	var safe_plaza := Vector3(-519.2, 0.0, 258.0)
	safe_plaza.y = _raycast_ground_y(safe_plaza, 0.0, space_state)
	return safe_plaza


func _is_inside_building_aabb(world_pos: Vector3, horiz_margin: float) -> bool:
	var test_y: float = world_pos.y + WAIST_HEIGHT_OFFSET
	for bb: AABB in _building_exclusion_aabbs:
		if test_y < bb.position.y - 0.5 or test_y > bb.position.y + bb.size.y + 0.5:
			continue
		if (
			world_pos.x >= bb.position.x - horiz_margin
			and world_pos.x <= bb.position.x + bb.size.x + horiz_margin
			and world_pos.z >= bb.position.z - horiz_margin
			and world_pos.z <= bb.position.z + bb.size.z + horiz_margin
		):
			return true
	return false


# =============================================================================
# SOLID WALL-COLLISION STEERING, PERSONAL SPACE & EVERY-FRAME GROUND-SNAP
# =============================================================================

func _tick_npc_slot(
	slot: Dictionary,
	dt: float,
	ref_pos: Vector3,
	is_hero: bool,
	space_state: PhysicsDirectSpaceState3D
) -> void:
	var node: Node3D = slot["node"] as Node3D
	var visual: Node3D = slot["visual"] as Node3D
	if not is_instance_valid(node) or not is_instance_valid(visual):
		return

	var node_pos: Vector3 = _node_world_pos(node)
	var is_talking: bool = (not _talking_slot.is_empty()) and (_talking_slot.get("node", null) == node)
	var dist_sq: float = ref_pos.distance_squared_to(node_pos)

	# Distance LOD culling (> 110m hides mesh, > 65m slows tick rate)
	if enable_distance_lod and not is_talking:
		if dist_sq > LOD_HIDE_DIST_SQ:
			if node.visible:
				node.visible = false
			if not is_hero and float(slot["walk_speed"]) > 0.0:
				slot["loop_count"] = int(slot["loop_count"]) + 1
			return
		if not node.visible:
			node.visible = true
		if dist_sq > LOD_SLOW_DIST_SQ:
			var acc: float = float(slot["lod_accum"]) + dt
			if acc < LOD_SLOW_TICK_INTERVAL:
				slot["lod_accum"] = acc
				return
			slot["lod_accum"] = 0.0
			dt = acc
	else:
		if not node.visible:
			node.visible = true

	var phase: float = float(slot["phase"])
	var arp_anim_v: Variant = slot.get("arp_animator", null)
	var arp_anim: Node = (arp_anim_v as Node) if (arp_anim_v is Node and is_instance_valid(arp_anim_v)) else null
	var arp_bound: bool = bool(slot.get("arp_bound", false)) and arp_anim != null
	var start_pos: Vector3 = node_pos
	var start_yaw: float = node.rotation.y

	# Talking state: pause walking, smoothly turn toward player, drive talk gesture
	if is_talking:
		var talk_snapped_y: float = _smooth_ground_snap_y(node_pos, node_pos.y, dt, space_state)
		if absf(talk_snapped_y - node_pos.y) > 0.001:
			node.global_position.y = talk_snapped_y
		var to_player: Vector3 = _talking_player_pos - node_pos
		to_player.y = 0.0
		if to_player.length_squared() > 0.002:
			var target_yaw: float = atan2(to_player.x, to_player.z)
			node.rotation.y = lerp_angle(node.rotation.y, target_yaw, minf(1.0, dt * 6.5))
		slot["actual_speed"] = 0.0
		if arp_anim != null:
			if arp_anim.has_method("update_animation"):
				arp_anim.call("update_animation", dt, "talk", 0.0, 0.0, 0.0)
			elif arp_anim.has_method("update_locomotion"):
				arp_anim.call("update_locomotion", dt, 0.0, false, false)
		if arp_bound:
			visual.position.y = lerpf(visual.position.y, 0.0, minf(1.0, dt * 8.0))
			visual.rotation.x = lerpf(visual.rotation.x, 0.0, minf(1.0, dt * 8.0))
			visual.rotation.z = lerpf(visual.rotation.z, 0.0, minf(1.0, dt * 8.0))
		else:
			var talk_t: float = _sim_time * 1.8 + phase
			visual.position.y = lerpf(visual.position.y, absf(sin(talk_t)) * 0.003, minf(1.0, dt * 8.0))
			visual.rotation.x = lerpf(visual.rotation.x, 0.0, minf(1.0, dt * 8.0))
			visual.rotation.z = lerpf(visual.rotation.z, sin(talk_t * 0.5) * 0.012, minf(1.0, dt * 6.0))
		return

	var walk_speed: float = float(slot["walk_speed"])
	var route: Array = slot["route"] as Array
	var organic_look_yaw: float = 0.0

	if walk_speed > 0.0 and route.size() >= 2:
		var wp_idx: int = int(slot["wp_idx"])
		var wp_dir: int = int(slot["wp_dir"])
		var next_idx: int = wp_idx + wp_dir
		if next_idx >= route.size() or next_idx < 0:
			wp_dir = -wp_dir
			slot["wp_dir"] = wp_dir
			# Mirror lane offset on turnaround so walkers stay on their right-hand sidewalk lane
			slot["lane_offset"] = -float(slot["lane_offset"])
			next_idx = clampi(wp_idx + wp_dir, 0, route.size() - 1)
			slot["loop_count"] = int(slot["loop_count"]) + 1
			if not is_hero and dist_sq > LOD_SLOW_DIST_SQ:
				var next_rec: Dictionary = _pull_next_identity_for_zone(str(slot["zone"]))
				if not next_rec.is_empty():
					_bind_identity_to_slot(slot, next_rec, wp_idx)
					arp_anim_v = slot.get("arp_animator", null)
					arp_anim = (arp_anim_v as Node) if (arp_anim_v is Node and is_instance_valid(arp_anim_v)) else null
					arp_bound = bool(slot.get("arp_bound", false)) and arp_anim != null

		var prev_pt: Vector3 = route[wp_idx] as Vector3
		var target_pt: Vector3 = route[next_idx] as Vector3
		var seg_v: Vector3 = target_pt - prev_pt
		seg_v.y = 0.0
		var right_v: Vector3 = Vector3(-seg_v.z, 0.0, seg_v.x).normalized() if seg_v.length_squared() > 0.01 else Vector3.RIGHT
		var lane_target: Vector3 = target_pt + right_v * float(slot["lane_offset"])

		var to_wp: Vector3 = lane_target - node_pos
		to_wp.y = 0.0
		var wp_dist: float = to_wp.length()
		var moved_this_frame: bool = false

		if wp_dist <= 0.70:
			slot["wp_idx"] = next_idx
			slot["stuck_timer"] = 0.0
		elif wp_dist > 0.001:
			var desired_dir: Vector3 = to_wp / wp_dist
			var steer_res: Dictionary = _compute_collision_safe_direction(
				node_pos,
				desired_dir,
				node,
				space_state
			)
			var blocked_all: bool = bool(steer_res["blocked_all"])
			var steer_dir: Vector3 = steer_res["dir"] as Vector3

			if blocked_all:
				# Reverse cleanly along the sidewalk lane when dead-ended
				slot["wp_dir"] = -wp_dir
				slot["lane_offset"] = -float(slot["lane_offset"])
				slot["wp_idx"] = clampi(next_idx, 0, route.size() - 1)
				slot["stuck_timer"] = 0.0
			else:
				var step: float = minf(walk_speed * dt, wp_dist)
				var candidate_pos := Vector3(
					node_pos.x + steer_dir.x * step,
					node_pos.y,
					node_pos.z + steer_dir.z * step
				)

				# Final zero-phasing sweep guard: NEVER allow global_position to cross a collider or building AABB
				if _is_step_clear(node_pos, candidate_pos, steer_dir, space_state):
					candidate_pos.y = _smooth_ground_snap_y(candidate_pos, node_pos.y, dt, space_state)
					node.global_position = candidate_pos
					moved_this_frame = true
					slot["stuck_timer"] = 0.0
					var desired_yaw: float = atan2(steer_dir.x, steer_dir.z)
					node.rotation.y = lerp_angle(node.rotation.y, desired_yaw, minf(1.0, dt * 6.0))
				else:
					var stuck_t: float = float(slot["stuck_timer"]) + dt
					slot["stuck_timer"] = stuck_t
					if stuck_t >= 0.45:
						slot["wp_dir"] = -wp_dir
						slot["lane_offset"] = -float(slot["lane_offset"])
						slot["stuck_timer"] = 0.0

		# Every-frame ground-snap safeguard even on turnarounds / pauses
		if not moved_this_frame:
			var cur_p: Vector3 = _node_world_pos(node)
			var snapped_y: float = _smooth_ground_snap_y(cur_p, cur_p.y, dt, space_state)
			if absf(snapped_y - cur_p.y) > 0.001:
				node.global_position.y = snapped_y
	else:
		# Stationary / conversational / Econet queue / Hero NPCs: strict ground lock
		var idle_snapped_y: float = _smooth_ground_snap_y(node_pos, node_pos.y, dt, space_state)
		if absf(idle_snapped_y - node_pos.y) > 0.001:
			node.global_position.y = idle_snapped_y

		var base_yaw: float = float(slot["base_yaw"])
		var head_freq: float = float(slot.get("head_turn_freq", 0.36))
		var head_amp: float = float(slot.get("head_turn_amp", 0.14))
		organic_look_yaw = (
			sin(_sim_time * head_freq + phase) * head_amp
			+ sin(_sim_time * head_freq * 0.47 + phase * 1.7) * 0.05
		)
		var target_idle_yaw: float = base_yaw + organic_look_yaw * (0.45 if arp_bound else 0.90)
		node.rotation.y = lerp_angle(node.rotation.y, target_idle_yaw, minf(1.0, dt * 2.4))

	# =========================================================================
	# ZERO GLIDING — TRUE VELOCITY-DRIVEN ANIMATION LOCK
	# Measure actual horizontal displacement AFTER wall avoidance & ground-snap
	# =========================================================================
	var end_pos: Vector3 = _node_world_pos(node)
	var horizontal_delta: float = Vector2(end_pos.x - start_pos.x, end_pos.z - start_pos.z).length()
	var actual_speed: float = horizontal_delta / maxf(dt, 0.001)
	var is_moving: bool = actual_speed > 0.08
	slot["actual_speed"] = actual_speed
	var yaw_delta: float = wrapf(node.rotation.y - start_yaw, -PI, PI)
	var turn_rate: float = yaw_delta / maxf(dt, 0.001)

	if arp_anim != null:
		if not is_moving and arp_anim.has_method("set_motion_context"):
			arp_anim.call("set_motion_context", organic_look_yaw)
		if arp_anim.has_method("update_locomotion"):
			arp_anim.call("update_locomotion", dt, actual_speed, is_moving, false)
		elif arp_anim.has_method("update_animation"):
			var anim_state: String = "walk" if is_moving else "idle"
			arp_anim.call("update_animation", dt, anim_state, actual_speed, 0.0, turn_rate)

	if arp_bound:
		# Skeleton-driven NPC: keep visual wrapper flat so skeleton drives full stride & idle cleanly
		visual.position.y = lerpf(visual.position.y, 0.0, minf(1.0, dt * 8.0))
		visual.rotation.x = lerpf(visual.rotation.x, 0.0, minf(1.0, dt * 8.0))
		visual.rotation.z = lerpf(visual.rotation.z, 0.0, minf(1.0, dt * 8.0))
	else:
		# Static photogrammetry fallback: stride phase strictly advances by actual horizontal_delta
		if is_moving:
			var stride_acc: float = fposmod(float(slot.get("stride_accum", phase)) + horizontal_delta * 2.85, TAU)
			slot["stride_accum"] = stride_acc
			var speed_weight: float = clampf(actual_speed / 1.25, 0.2, 1.15)
			visual.position.y = absf(sin(stride_acc)) * 0.015 * speed_weight
			visual.rotation.z = sin(stride_acc) * 0.018 * speed_weight
			visual.rotation.x = (0.018 + sin(stride_acc * 2.0) * 0.007) * speed_weight
		else:
			var idle_t: float = _sim_time * (1.35 + fposmod(phase, 0.35)) + phase
			visual.position.y = lerpf(visual.position.y, absf(sin(idle_t)) * 0.0025, minf(1.0, dt * 8.0))
			visual.rotation.z = lerpf(visual.rotation.z, sin(idle_t * 0.52) * 0.010, minf(1.0, dt * 6.0))
			visual.rotation.x = lerpf(visual.rotation.x, sin(idle_t * 0.68) * 0.004, minf(1.0, dt * 6.0))


func _compute_collision_safe_direction(
	world_pos: Vector3,
	desired_dir: Vector3,
	self_node: Node3D,
	space_state: PhysicsDirectSpaceState3D
) -> Dictionary:
	# 1. NPC-to-NPC personal space separation (0.85m radius)
	var sep_vec: Vector3 = _compute_npc_separation_vector(world_pos, self_node)
	var combined_dir: Vector3 = desired_dir + sep_vec * 0.65
	combined_dir.y = 0.0
	if combined_dir.length_squared() > 0.0001:
		combined_dir = combined_dir.normalized()
	else:
		combined_dir = desired_dir

	# 2. Cast 3 forward whisker raycasts at waist height (y + 0.9m) on collision_mask = 1
	var waist_origin := Vector3(world_pos.x, world_pos.y + WAIST_HEIGHT_OFFSET, world_pos.z)
	var dir_left: Vector3 = combined_dir.rotated(Vector3.UP, WHISKER_SIDE_ANGLE_RAD)
	var dir_right: Vector3 = combined_dir.rotated(Vector3.UP, -WHISKER_SIDE_ANGLE_RAD)

	var hit_c: Dictionary = _cast_whisker(waist_origin, combined_dir, WHISKER_CENTER_LEN, space_state)
	var hit_l: Dictionary = _cast_whisker(waist_origin, dir_left, WHISKER_SIDE_LEN, space_state)
	var hit_r: Dictionary = _cast_whisker(waist_origin, dir_right, WHISKER_SIDE_LEN, space_state)

	var c_blocked: bool = not hit_c.is_empty()
	var l_blocked: bool = not hit_l.is_empty()
	var r_blocked: bool = not hit_r.is_empty()

	if not c_blocked and not l_blocked and not r_blocked:
		return {"dir": combined_dir, "blocked_all": false}

	# Dead-end / corner: all 3 whiskers blocked -> reverse cleanly
	if c_blocked and l_blocked and r_blocked:
		return {"dir": -desired_dir, "blocked_all": true}

	# Steer smoothly along obstacle tangent normal or toward the clearer side
	var steer_dir: Vector3 = combined_dir
	if c_blocked:
		var hit_normal: Vector3 = (hit_c["normal"] as Vector3)
		hit_normal.y = 0.0
		if hit_normal.length_squared() > 0.001:
			hit_normal = hit_normal.normalized()
			var tang_a := Vector3(-hit_normal.z, 0.0, hit_normal.x)
			var tang_b := -tang_a
			if l_blocked and not r_blocked:
				steer_dir = dir_right
			elif r_blocked and not l_blocked:
				steer_dir = dir_left
			else:
				steer_dir = tang_a if tang_a.dot(desired_dir) >= tang_b.dot(desired_dir) else tang_b
			steer_dir = (steer_dir + hit_normal * 0.35).normalized()
		else:
			steer_dir = dir_right if l_blocked else dir_left
	elif l_blocked and not r_blocked:
		steer_dir = (combined_dir + dir_right * 0.65).normalized()
	elif r_blocked and not l_blocked:
		steer_dir = (combined_dir + dir_left * 0.65).normalized()

	steer_dir.y = 0.0
	if steer_dir.length_squared() < 0.0001:
		return {"dir": -desired_dir, "blocked_all": true}
	return {"dir": steer_dir.normalized(), "blocked_all": false}


func _cast_whisker(
	origin: Vector3,
	dir: Vector3,
	length: float,
	space_state: PhysicsDirectSpaceState3D
) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * length, ground_collision_mask)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	return space_state.intersect_ray(q)


func _is_step_clear(
	from_pos: Vector3,
	to_pos: Vector3,
	move_dir: Vector3,
	space_state: PhysicsDirectSpaceState3D
) -> bool:
	# Reject any step that enters a solid building exclusion AABB
	if _is_inside_building_aabb(to_pos, 0.55):
		return false

	# Direct waist-height sweep ray from current position to next position + body margin
	var p0 := Vector3(from_pos.x, from_pos.y + WAIST_HEIGHT_OFFSET, from_pos.z)
	var p1 := Vector3(
		to_pos.x + move_dir.x * SWEEP_GUARD_MARGIN,
		from_pos.y + WAIST_HEIGHT_OFFSET,
		to_pos.z + move_dir.z * SWEEP_GUARD_MARGIN
	)
	var q := PhysicsRayQueryParameters3D.create(p0, p1, ground_collision_mask)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	if not space_state.intersect_ray(q).is_empty():
		return false

	# Ensure the destination still has a valid walkable floor beneath it
	var g_hit: Dictionary = _raycast_ground_hit(to_pos, from_pos.y, space_state)
	if g_hit.is_empty():
		return false
	return true


func _compute_npc_separation_vector(world_pos: Vector3, self_node: Node3D) -> Vector3:
	var push := Vector3.ZERO
	for slot: Dictionary in _hero_slots:
		var other: Node3D = slot.get("node", null) as Node3D
		if other == null or other == self_node or not is_instance_valid(other):
			continue
		var diff: Vector3 = world_pos - _node_world_pos(other)
		diff.y = 0.0
		var d_sq: float = diff.length_squared()
		if d_sq > 0.0001 and d_sq < NPC_PERSONAL_SPACE_SQ:
			var d: float = sqrt(d_sq)
			push += (diff / d) * ((NPC_PERSONAL_SPACE - d) / NPC_PERSONAL_SPACE)

	for slot: Dictionary in _active_slots:
		var other: Node3D = slot.get("node", null) as Node3D
		if other == null or other == self_node or not is_instance_valid(other) or not other.visible:
			continue
		var diff: Vector3 = world_pos - _node_world_pos(other)
		diff.y = 0.0
		var d_sq: float = diff.length_squared()
		if d_sq > 0.0001 and d_sq < NPC_PERSONAL_SPACE_SQ:
			var d: float = sqrt(d_sq)
			push += (diff / d) * ((NPC_PERSONAL_SPACE - d) / NPC_PERSONAL_SPACE)

	return push


# =============================================================================
# STRICT PHYSICS GROUND-SNAP & PLAYER POSITION LOOKUP
# =============================================================================

func _get_space_state() -> PhysicsDirectSpaceState3D:
	if not is_inside_tree():
		return null
	var w3d: World3D = get_world_3d()
	if w3d == null:
		return null
	return w3d.direct_space_state


func _node_world_pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func _raycast_ground_hit(
	world_pos: Vector3,
	ref_y: float,
	space_state: PhysicsDirectSpaceState3D
) -> Dictionary:
	if space_state == null:
		return {}
	var max_allowed_y: float = ref_y + GROUND_MAX_ROOF_DELTA
	var from_pt := Vector3(world_pos.x, ref_y + GROUND_RAY_TOP_OFFSET, world_pos.z)
	var to_pt := Vector3(world_pos.x, ref_y - GROUND_RAY_BOTTOM_OFFSET, world_pos.z)
	var exclude: Array[RID] = []

	# Retry up to 3 times if a low overhang/canopy > ref_y + 1.5m is hit first
	for _attempt: int in range(3):
		var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt, ground_collision_mask)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		query.exclude = exclude
		var hit: Dictionary = space_state.intersect_ray(query)
		if hit.is_empty():
			return {}
		var hit_pos: Vector3 = hit["position"] as Vector3
		if hit_pos.y <= max_allowed_y:
			return hit
		var rid_v: Variant = hit.get("rid", RID())
		if rid_v is RID:
			exclude.append(rid_v as RID)
		from_pt.y = hit_pos.y - 0.08
		if from_pt.y <= to_pt.y:
			return {}
	return {}


func _raycast_ground_y(
	world_pos: Vector3,
	ref_y: float,
	space_state: PhysicsDirectSpaceState3D
) -> float:
	var hit: Dictionary = _raycast_ground_hit(world_pos, ref_y, space_state)
	if not hit.is_empty():
		return (hit["position"] as Vector3).y
	return _fallback_ground_y(world_pos)


func _smooth_ground_snap_y(
	world_pos: Vector3,
	cur_y: float,
	dt: float,
	space_state: PhysicsDirectSpaceState3D
) -> float:
	var hit: Dictionary = _raycast_ground_hit(world_pos, cur_y, space_state)
	if hit.is_empty():
		return cur_y
	var target_y: float = (hit["position"] as Vector3).y
	var dy: float = target_y - cur_y
	if absf(dy) <= 0.025:
		return target_y
	# Smooth curb/ramp step-up clamped to <= 0.45m per step (never snapping onto rooftops)
	var clamped_target: float = cur_y + clampf(dy, -GROUND_MAX_STEP_UP, GROUND_MAX_STEP_UP)
	return lerpf(cur_y, clamped_target, minf(1.0, dt * 20.0))


func _fallback_ground_y(world_pos: Vector3) -> float:
	if _ground_height_fn.is_valid():
		var h: Variant = _ground_height_fn.call(world_pos.x, world_pos.z)
		if h is float or h is int:
			return float(h)
	return GROUND_FALLBACK_Y


func _get_player_or_camera_position() -> Vector3:
	if is_inside_tree():
		for grp: String in ["players", "player"]:
			for n: Node in get_tree().get_nodes_in_group(grp):
				if n is Node3D and is_instance_valid(n):
					return _node_world_pos(n as Node3D)
		var vp: Viewport = get_viewport()
		if vp != null:
			var cam: Camera3D = vp.get_camera_3d()
			if cam != null and is_instance_valid(cam):
				return _node_world_pos(cam)
	return PLAYER_SPAWN_REF

extends Node3D
class_name V4GameplayDirector
## =============================================================================
## No Way Home (Harare V4) — Full Gameplay Systems Director
## =============================================================================
## Self-contained, zero-error Phase 2 + Phase 3 gameplay runtime for Harare V4:
##   1. Burner Phone UI (`P` to open, `Escape` / `P` to close):
##      - Active Mission Tracker (Act 1-3 Harare storyline: CBD, Eastgate,
##        Mbare, Ridgeway Safehouse, Borrowdale, Avondale, Highfield,
##        Southerton, RBZ Tower, RGM Airport)
##      - Side Jobs (Kombi Rush Run, Mbare Market Drop, Borrowdale Delivery,
##        Airport Escape) with pickup/dropoff checkpoints & bonus timers
##      - Crew Stats (Freya, Munashe, Tariro, Gary) with skills, perks, XP
##      - Cash (USD) & Ridgeway Safehouse Upgrades + Rest/Heat Scrub
##   2. ZRP Heat System (0-5 stars):
##      - Wanted heat tracking, automatic out-of-sight cooldown, accelerated
##        cooldown near/resting at Ridgeway Safehouse, and ZRP patrol alerts
##        spawned at higher heat levels (2-5 stars).
##   3. Interactive 3D Golden Beacon Markers:
##      - Tall glowing light pillars, rotating 3D golden crystals, ground
##        trigger rings, and live distance Label3D billboards in Harare world
##        coordinates so players can walk or drive to objectives and complete
##        missions/side jobs directly in-game.
## =============================================================================

signal phone_toggled(is_open: bool)
signal cash_changed(new_cash_usd: int, delta_usd: int)
signal xp_changed(new_xp: int, new_level: int)
signal mission_started(mission_id: String)
signal mission_stage_completed(mission_id: String, stage_index: int)
signal mission_completed(mission_id: String, reward_usd: int, reward_xp: int)
signal side_job_started(job_id: String)
signal side_job_completed(job_id: String, total_usd: int, reward_xp: int)
signal heat_level_changed(new_level: int, previous_level: int)
signal zrp_patrol_alert_spawned(heat_level: int, alert_title: String, world_pos: Vector3)
signal active_crew_changed(crew_id: String)
signal safehouse_upgraded(upgrade_id: String, new_tier: int, cost_usd: int)
signal safehouse_rested(safehouse_id: String, heat_cleared: int)

enum PhoneTab {
	MISSIONS,
	SIDE_JOBS,
	CREW,
	SAFEHOUSE,
}

## Harare V4 geo-contract coordinates (+X East, -Z North, +Y Up; 1 unit = 1m,
## origin at Samora Machel Ave x Julius Nyerere Way: -17.8292, 31.0522).
const HARARE_ORIGIN_LAT: float = -17.8292
const HARARE_ORIGIN_LON: float = 31.0522
const METERS_PER_DEG_LAT: float = 110575.0
const METERS_PER_DEG_LON: float = 105975.0

const RIDGEWAY_SAFEHOUSE_POS: Vector3 = Vector3(5701.38, 0.5, -3394.62)
const RIDGEWAY_COOLDOWN_RADIUS: float = 75.0
const RIDGEWAY_COOLDOWN_MULTIPLIER: float = 3.0

const ZRP_HEAT_TITLES: Array[String] = [
	"CLEAR — No ZRP Attention",
	"1★ MUNICIPAL TRAFFIC CHECK",
	"2★ ZRP PATROL UNIT DISPATCHED",
	"3★ ZRP ARTERIAL ROADBLOCK ALERT",
	"4★ ZRP TACTICAL RESPONSE PURSUIT",
	"5★ HARARE FULL LOCKDOWN & AIRPORT CORDON",
]

@export_group("Gameplay Tuning")
@export var starting_cash_usd: int = 1250
@export var default_trigger_radius_m: float = 15.0
@export var vehicle_trigger_bonus_m: float = 7.0
@export var base_heat_cooldown_seconds: float = 30.0
@export var zrp_alert_interval_seconds: float = 18.0
@export var auto_start_act1_mission: bool = true
@export var enable_teleport_assist_in_phone: bool = true

@export_group("Optional Scene Overrides")
@export var player_node_path: NodePath = NodePath("")

## Core runtime state
var cash_usd: int = 1250
var total_xp: int = 0
var crew_level: int = 1
var active_crew_id: String = "freya"

## Mission state
var story_missions: Array[Dictionary] = []
var completed_missions: Dictionary = {}
var active_mission_index: int = 0
var active_stage_index: int = 0

## Side job state
var side_jobs: Array[Dictionary] = []
var active_side_job_id: String = ""
var active_side_job_phase: int = 0  # 0 = pickup, 1 = dropoff
var active_side_job_timer: float = 0.0
var side_jobs_completed_count: int = 0

## Crew state
var crew_roster: Array[Dictionary] = []

## Safehouse & upgrades state
var safehouse_upgrades: Array[Dictionary] = []
var purchased_upgrades: Dictionary = {}
var unlocked_safehouses: Dictionary = {
	"ridgeway": true,
	"avondale": false,
	"borrowdale": false,
}
var rest_count: int = 0

## ZRP Heat System state
var heat_level: int = 0
var heat_cooldown_timer: float = 0.0
var in_police_los: bool = false
var _zrp_alert_timer: float = 0.0
var active_patrol_alerts: Array[Dictionary] = []

## Phone & UI state
var is_phone_open: bool = false
var active_phone_tab: PhoneTab = PhoneTab.MISSIONS
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _toast_timer: float = 0.0
var _zrp_banner_timer: float = 0.0
var _ui_refresh_accum: float = 0.0
var _beacon_anim_time: float = 0.0
var _player_search_accum: float = 0.0
var _cached_player: Node3D = null

## Scene child references (created in _ready if not present in .tscn)
var _beacon_root: Node3D = null
var _mission_beacon: Node3D = null
var _side_job_beacon: Node3D = null
var _safehouse_beacon: Node3D = null
var _zrp_alert_beacons_root: Node3D = null

var _hud_layer: CanvasLayer = null
var _hud_cash_label: Label = null
var _hud_xp_label: Label = null
var _hud_heat_label: Label = null
var _hud_heat_bar: ProgressBar = null
var _hud_objective_label: Label = null
var _hud_distance_label: Label = null
var _hud_side_job_label: Label = null
var _zrp_banner_panel: PanelContainer = null
var _zrp_banner_label: Label = null
var _toast_panel: PanelContainer = null
var _toast_label: Label = null

var _phone_layer: CanvasLayer = null
var _phone_root: Control = null
var _phone_cash_label: Label = null
var _phone_heat_label: Label = null
var _phone_xp_label: Label = null
var _phone_tab_buttons: Dictionary = {}
var _phone_content_vbox: VBoxContainer = null
var _phone_footer_label: Label = null


func _ready() -> void:
	add_to_group("v4_gameplay_director")
	add_to_group("gameplay_director")
	cash_usd = starting_cash_usd
	_init_crew_data()
	_init_story_missions()
	_init_side_jobs()
	_init_safehouse_upgrades()
	_ensure_scene_nodes()
	_build_hud_ui()
	_build_burner_phone_ui()
	_create_safehouse_beacon()
	if auto_start_act1_mission and not story_missions.is_empty():
		start_mission(0, false)
	_set_phone_open(false, false)
	_refresh_hud()


func _process(delta: float) -> void:
	_beacon_anim_time += delta
	_player_search_accum += delta
	if _cached_player == null or not is_instance_valid(_cached_player) or _player_search_accum >= 2.0:
		_player_search_accum = 0.0
		_cached_player = _find_active_player()

	_update_zrp_heat(delta)
	_update_side_job_timer(delta)
	_update_beacons_and_proximity(delta)
	_update_banners(delta)

	_ui_refresh_accum += delta
	if _ui_refresh_accum >= 0.2:
		_ui_refresh_accum = 0.0
		_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event
	if not key_event.pressed or key_event.echo:
		return

	if key_event.keycode == KEY_P:
		toggle_phone()
		get_viewport().set_input_as_handled()
		return

	if key_event.keycode == KEY_ESCAPE and is_phone_open:
		_set_phone_open(false, true)
		get_viewport().set_input_as_handled()
		return


# =============================================================================
# Data Initialization (Phase 2 & Phase 3 Harare Content)
# =============================================================================

func _init_crew_data() -> void:
	crew_roster = [
		{
			"id": "freya",
			"name": "Freya",
			"callsign": "Vanguard",
			"role": "Lead Operative & Harare Scout",
			"home_district": "Central Harare CBD",
			"perk": "Highveld Agility (+15% sprint & faster waypoint capture)",
			"skills": {
				"driving": 82,
				"hacking": 78,
				"stealth": 86,
				"negotiation": 80,
				"muscle": 76,
				"marksmanship": 84,
			},
		},
		{
			"id": "munashe",
			"name": "Munashe Chikwanda",
			"callsign": "Muna",
			"role": "Getaway Driver & Street Navigator",
			"home_district": "Mbare",
			"perk": "Kombi Wheelman (-15% ZRP evasion cooldown & drift control)",
			"skills": {
				"driving": 92,
				"hacking": 45,
				"stealth": 70,
				"negotiation": 68,
				"muscle": 64,
				"marksmanship": 65,
			},
		},
		{
			"id": "tariro",
			"name": "Tariro Moyo",
			"callsign": "Tazi",
			"role": "Tech Specialist & Infiltrator",
			"home_district": "Central Harare",
			"perk": "Eastgate Circuit Breaker (+45% terminal hack & keycard spoof)",
			"skills": {
				"driving": 62,
				"hacking": 95,
				"stealth": 88,
				"negotiation": 64,
				"muscle": 48,
				"marksmanship": 72,
			},
		},
		{
			"id": "gary",
			"name": "Gary Sibanda",
			"callsign": "G-Man",
			"role": "Fixer, Negotiator & Heavy Muscle",
			"home_district": "Borrowdale",
			"perk": "Sam Levy's Fixer (-30% ZRP bribe cost & breach power)",
			"skills": {
				"driving": 66,
				"hacking": 40,
				"stealth": 54,
				"negotiation": 93,
				"muscle": 91,
				"marksmanship": 82,
			},
		},
	]


func _init_story_missions() -> void:
	story_missions = [
		# --- ACT 1: CBD / Eastgate / Mbare / Ridgeway Safehouse ---
		{
			"id": "M01_FOURTH_STREET_PICKUP",
			"act": 1,
			"title": "Fourth Street Pickup",
			"lead": "Freya & Munashe",
			"reward_usd": 450,
			"reward_xp": 250,
			"stages": [
				{
					"label": "Fourth Street Kombi Rank",
					"objective": "Meet Tariro at Fourth Street Kombi Rank in Harare CBD",
					"district": "Central Harare CBD",
					"pos": Vector3(381.51, 0.5, -22.11),
					"radius": 16.0,
					"heat_delta": 0,
				},
				{
					"label": "Eastgate Centre Drop",
					"objective": "Swing past Eastgate Shopping Centre to collect the manifest",
					"district": "Central Harare CBD",
					"pos": Vector3(158.96, 0.5, 265.38),
					"radius": 18.0,
					"heat_delta": 1,
				},
				{
					"label": "Mbare Musika Market",
					"objective": "Deliver the package inside Mbare Musika Market",
					"district": "Mbare",
					"pos": Vector3(-1451.84, 0.5, 3272.99),
					"radius": 20.0,
					"heat_delta": 0,
				},
			],
		},
		{
			"id": "M02_EASTGATE_LEDGER",
			"act": 1,
			"title": "The Eastgate Ledger",
			"lead": "Munashe & Tariro",
			"reward_usd": 750,
			"reward_xp": 350,
			"stages": [
				{
					"label": "Eastgate Service Entry",
					"objective": "Infiltrate Eastgate Shopping Centre back-office terminal",
					"district": "Central Harare CBD",
					"pos": Vector3(158.96, 0.5, 265.38),
					"radius": 16.0,
					"heat_delta": 2,
				},
				{
					"label": "Africa Unity Square",
					"objective": "Break ZRP pursuit and regroup at Africa Unity Square",
					"district": "Central Harare CBD",
					"pos": Vector3(31.79, 0.5, 33.17),
					"radius": 18.0,
					"heat_delta": 0,
				},
			],
		},
		{
			"id": "M03_BORROWDALE_ALIBI",
			"act": 1,
			"title": "Borrowdale Alibi",
			"lead": "Tariro & Gary",
			"reward_usd": 950,
			"reward_xp": 420,
			"stages": [
				{
					"label": "Sam Levy's Village",
					"objective": "Meet Gary at Sam Levy's Village Clock Tower",
					"district": "Borrowdale",
					"pos": Vector3(3952.82, 0.5, -7596.43),
					"radius": 20.0,
					"heat_delta": 1,
				},
				{
					"label": "Ridgeway Safehouse",
					"objective": "Return undetected to the Ridgeway North Safehouse",
					"district": "Ridgeway",
					"pos": RIDGEWAY_SAFEHOUSE_POS,
					"radius": 22.0,
					"heat_delta": 0,
				},
			],
		},
		{
			"id": "M04_AIRPORT_ROAD_INTERCEPTION",
			"act": 1,
			"title": "Airport Road Interception",
			"lead": "Freya, Munashe & Gary",
			"reward_usd": 1400,
			"reward_xp": 550,
			"stages": [
				{
					"label": "Airport Road Welcome Arch",
					"objective": "Intercept the syndicate convoy along RGM Airport Road",
					"district": "Airport Road",
					"pos": Vector3(4588.66, 0.5, 10150.69),
					"radius": 25.0,
					"heat_delta": 2,
				},
				{
					"label": "Westgate Shopping Mall",
					"objective": "Shake ZRP patrol units and regroup at Westgate Mall",
					"district": "Westgate",
					"pos": Vector3(-8308.34, 0.5, -6789.24),
					"radius": 24.0,
					"heat_delta": 0,
				},
			],
		},
		# --- ACT 2: Avondale / Highfield / Southerton / Borrowdale ---
		{
			"id": "M05_AVONDALE_SIGNAL_DROP",
			"act": 2,
			"title": "Avondale Signal Drop",
			"lead": "Tariro & Munashe",
			"reward_usd": 2200,
			"reward_xp": 700,
			"stages": [
				{
					"label": "Avondale Shopping Centre",
					"objective": "Triangulate the dead-drop relay at Avondale Shopping Centre",
					"district": "Avondale",
					"pos": Vector3(-1345.87, 0.5, -3284.05),
					"radius": 20.0,
					"heat_delta": 1,
				},
				{
					"label": "Reps Theatre Alley",
					"objective": "Tap the telecom junction box behind Reps Theatre",
					"district": "Avondale",
					"pos": Vector3(-1462.44, 0.5, -3394.62),
					"radius": 18.0,
					"heat_delta": 2,
				},
			],
		},
		{
			"id": "M06_HIGHFIELD_DEAD_RECKONING",
			"act": 2,
			"title": "Highfield Dead Reckoning",
			"lead": "Munashe & Gary",
			"reward_usd": 3100,
			"reward_xp": 850,
			"stages": [
				{
					"label": "Machipisa Shopping Centre",
					"objective": "Meet the informant at Machipisa in Highfield",
					"district": "Highfield",
					"pos": Vector3(-5383.46, 0.5, 6700.78),
					"radius": 20.0,
					"heat_delta": 2,
				},
				{
					"label": "Gwanzura Stadium",
					"objective": "Pursue the syndicate lieutenant past Gwanzura Stadium",
					"district": "Highfield",
					"pos": Vector3(-6125.28, 0.5, 7198.37),
					"radius": 24.0,
					"heat_delta": 1,
				},
			],
		},
		{
			"id": "M07_SOUTHERTON_IRON_CONVOY",
			"act": 2,
			"title": "Southerton Iron Convoy",
			"lead": "Full Crew",
			"reward_usd": 4800,
			"reward_xp": 1100,
			"stages": [
				{
					"label": "Southerton Grain Silos",
					"objective": "Recon the Southerton industrial yard & disable jammers",
					"district": "Southerton",
					"pos": Vector3(-3253.39, 0.5, 2421.57),
					"radius": 22.0,
					"heat_delta": 3,
				},
				{
					"label": "Workington Foundry Exit",
					"objective": "Break through the syndicate pincer via Workington",
					"district": "Workington",
					"pos": Vector3(-2490.38, 0.5, 1503.81),
					"radius": 24.0,
					"heat_delta": 0,
				},
			],
		},
		{
			"id": "M08_BORROWDALE_DOUBLE_CROSS",
			"act": 2,
			"title": "Borrowdale Double-Cross",
			"lead": "Full Crew",
			"reward_usd": 6500,
			"reward_xp": 1400,
			"stages": [
				{
					"label": "Borrowdale Racecourse",
					"objective": "Stage getaway vehicles near Borrowdale Park Racecourse",
					"district": "Borrowdale",
					"pos": Vector3(4376.71, 0.5, -7872.87),
					"radius": 22.0,
					"heat_delta": 3,
				},
				{
					"label": "Sam Levy's Exfil",
					"objective": "Recover the master ledger and exfil past Sam Levy's Village",
					"district": "Borrowdale",
					"pos": Vector3(3952.82, 0.5, -7596.43),
					"radius": 24.0,
					"heat_delta": 1,
				},
			],
		},
		# --- ACT 3: RBZ Vault Heist & RGM Airport Climax ---
		{
			"id": "M09_SAMORA_BLACKOUT",
			"act": 3,
			"title": "Samora Machel Blackout",
			"lead": "Freya, Tariro & Gary",
			"reward_usd": 8000,
			"reward_xp": 1600,
			"stages": [
				{
					"label": "Samora Machel x Julius Nyerere",
					"objective": "Stage the crew in Central CBD and loop the RBZ CCTV grid",
					"district": "Central Harare CBD",
					"pos": Vector3(0.0, 0.5, 0.0),
					"radius": 18.0,
					"heat_delta": 1,
				},
				{
					"label": "RBZ Service Tunnel",
					"objective": "Regroup at Reserve Bank of Zimbabwe Tower service entry",
					"district": "Central Harare CBD",
					"pos": Vector3(-360.31, 0.5, -287.49),
					"radius": 18.0,
					"heat_delta": 2,
				},
			],
		},
		{
			"id": "M10_RBZ_VAULT_LEDGER",
			"act": 3,
			"title": "The RBZ Ledger",
			"lead": "Full Crew",
			"reward_usd": 25000,
			"reward_xp": 2500,
			"stages": [
				{
					"label": "RBZ Tower Vault",
					"objective": "Breach the RBZ Tower vault and extract the bearer ledger",
					"district": "Central Harare CBD",
					"pos": Vector3(-360.31, 0.5, -287.49),
					"radius": 18.0,
					"heat_delta": 4,
				},
				{
					"label": "Hatfield Seke Rd Breakout",
					"objective": "Smash the CBD cordon and break south into Hatfield",
					"district": "Hatfield",
					"pos": Vector3(3603.11, 0.5, 5550.81),
					"radius": 26.0,
					"heat_delta": 1,
				},
			],
		},
		{
			"id": "M11_RGM_AIRPORT_RUN",
			"act": 3,
			"title": "No Way Home: RGM Airport Run",
			"lead": "Full Crew",
			"reward_usd": 50000,
			"reward_xp": 4000,
			"stages": [
				{
					"label": "Airport Road Roadblock",
					"objective": "Punch through the 5-star ZRP roadblock at Airport Arch",
					"district": "Airport Road",
					"pos": Vector3(4588.66, 0.5, 10150.69),
					"radius": 26.0,
					"heat_delta": 5,
				},
				{
					"label": "RGM International Airport",
					"objective": "Reach the RGM Airport cargo apron for Wheels Up Over Harare",
					"district": "RGM Airport",
					"pos": Vector3(5298.68, 0.5, 11300.66),
					"radius": 30.0,
					"heat_delta": 0,
				},
			],
		},
	]


func _init_side_jobs() -> void:
	side_jobs = [
		{
			"id": "SJ_KOMBI_RUSH",
			"title": "Kombi Rush Run",
			"district": "Harare CBD",
			"summary": "Haul peak-hour commuters from Fourth Street Kombi Rank to First Street Mall before municipal cops box you in.",
			"payout_usd": 120,
			"bonus_usd": 45,
			"reward_xp": 150,
			"heat_stars": 1,
			"time_limit": 150.0,
			"pickup_label": "Fourth Street Kombi Rank",
			"pickup_pos": Vector3(381.51, 0.5, -22.11),
			"dropoff_label": "First Street Mall",
			"dropoff_pos": Vector3(-307.32, 0.5, 0.0),
		},
		{
			"id": "SJ_MBARE_DROP",
			"title": "Mbare Market Drop",
			"district": "Mbare",
			"summary": "Move boxed spares out of Mbare Musika stalls and drop them with the fence near Rufaro Stadium.",
			"payout_usd": 180,
			"bonus_usd": 60,
			"reward_xp": 220,
			"heat_stars": 2,
			"time_limit": 180.0,
			"pickup_label": "Mbare Musika Stalls",
			"pickup_pos": Vector3(-1451.84, 0.5, 3272.99),
			"dropoff_label": "Rufaro Stadium Drop",
			"dropoff_pos": Vector3(-1186.91, 0.5, 3571.54),
		},
		{
			"id": "SJ_BORROWDALE_DELIVERY",
			"title": "Borrowdale Delivery",
			"district": "Borrowdale -> Ridgeway",
			"summary": "Run high-value VIP parcels from Sam Levy's Village to the Ridgeway North Safehouse lockup.",
			"payout_usd": 320,
			"bonus_usd": 90,
			"reward_xp": 340,
			"heat_stars": 2,
			"time_limit": 200.0,
			"pickup_label": "Sam Levy's Village",
			"pickup_pos": Vector3(3952.82, 0.5, -7596.43),
			"dropoff_label": "Ridgeway Safehouse",
			"dropoff_pos": RIDGEWAY_SAFEHOUSE_POS,
		},
		{
			"id": "SJ_AIRPORT_ESCAPE",
			"title": "Airport Escape",
			"district": "Airport Road",
			"summary": "Sprint a hot courier package past the Airport Welcome Arch straight to the RGM Airport cargo apron.",
			"payout_usd": 450,
			"bonus_usd": 150,
			"reward_xp": 500,
			"heat_stars": 3,
			"time_limit": 165.0,
			"pickup_label": "Airport Welcome Arch",
			"pickup_pos": Vector3(4588.66, 0.5, 10150.69),
			"dropoff_label": "RGM Airport Cargo Apron",
			"dropoff_pos": Vector3(5298.68, 0.5, 11300.66),
		},
	]


func _init_safehouse_upgrades() -> void:
	safehouse_upgrades = [
		{
			"id": "locker_steel_rack",
			"name": "Reinforced Steel Rack (Tier 1)",
			"category": "Ridgeway Armory",
			"cost_usd": 650,
			"effect": "8 weapon slots + armor refill at Ridgeway Safehouse.",
		},
		{
			"id": "ridgeway_kombi_bay",
			"name": "Ridgeway Kombi Tuning Bay",
			"category": "Ridgeway Garage",
			"cost_usd": 900,
			"effect": "Boosts getaway vehicle durability and +20% Side Job cash payouts.",
		},
		{
			"id": "comms_scrambler",
			"name": "Burner Comms Scrambler",
			"category": "Counter-ZRP Tech",
			"cost_usd": 1100,
			"effect": "Cuts ZRP wanted heat cooldown time by 35% city-wide.",
		},
		{
			"id": "unlock_avondale_flat",
			"name": "Avondale Flat Safehouse",
			"category": "Property Unlock",
			"cost_usd": 1200,
			"effect": "Unlocks Avondale hideout near King George Rd (+$500 stash bonus).",
		},
		{
			"id": "locker_tactical_armory",
			"name": "Tactical Crew Armory (Tier 2)",
			"category": "Ridgeway Armory",
			"cost_usd": 1800,
			"effect": "14 weapon slots + weapon mod bench unlocked.",
		},
		{
			"id": "unlock_borrowdale_compound",
			"name": "Borrowdale Compound",
			"category": "Property Unlock",
			"cost_usd": 3500,
			"effect": "Walled northern villa: instant 5-star ZRP heat scrub on rest.",
		},
	]


# =============================================================================
# Public Gameplay API (Missions, Side Jobs, Economy, Heat, Crew, Safehouse)
# =============================================================================

func toggle_phone() -> void:
	_set_phone_open(not is_phone_open, true)


func _set_phone_open(open_state: bool, manage_mouse: bool) -> void:
	is_phone_open = open_state
	if _phone_layer != null:
		_phone_layer.visible = open_state
	if manage_mouse:
		if open_state:
			_previous_mouse_mode = Input.mouse_mode
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = _previous_mouse_mode
	if open_state:
		_rebuild_phone_content()
	phone_toggled.emit(open_state)


func add_cash(amount_usd: int, reason: String = "") -> void:
	if amount_usd == 0:
		return
	cash_usd = maxi(0, cash_usd + amount_usd)
	cash_changed.emit(cash_usd, amount_usd)
	if not reason.is_empty():
		var prefix: String = "+$" if amount_usd > 0 else "-$"
		show_toast("%s%d USD — %s" % [prefix, absi(amount_usd), reason])
	if is_phone_open:
		_rebuild_phone_content()


func spend_cash(amount_usd: int) -> bool:
	if amount_usd <= 0:
		return true
	if cash_usd < amount_usd:
		show_toast("Insufficient funds: need $%d USD (have $%d USD)" % [amount_usd, cash_usd])
		return false
	cash_usd -= amount_usd
	cash_changed.emit(cash_usd, -amount_usd)
	if is_phone_open:
		_rebuild_phone_content()
	return true


func add_xp(amount_xp: int) -> void:
	if amount_xp <= 0:
		return
	total_xp += amount_xp
	var new_level: int = 1 + int(total_xp / 500)
	var leveled_up: bool = new_level > crew_level
	crew_level = new_level
	xp_changed.emit(total_xp, crew_level)
	if leveled_up:
		show_toast("CREW LEVEL UP! Now Level %d (%d XP)" % [crew_level, total_xp])


func start_mission(mission_idx: int, announce: bool = true) -> void:
	if mission_idx < 0 or mission_idx >= story_missions.size():
		return
	active_mission_index = mission_idx
	active_stage_index = 0
	var mission: Dictionary = story_missions[active_mission_index]
	var mission_id: String = str(mission.get("id", ""))
	_update_mission_beacon()
	mission_started.emit(mission_id)
	if announce:
		show_toast("Act %d Mission Active: %s" % [int(mission.get("act", 1)), str(mission.get("title", ""))])
	if is_phone_open:
		_rebuild_phone_content()


func complete_active_mission_stage() -> void:
	if active_mission_index < 0 or active_mission_index >= story_missions.size():
		return
	var mission: Dictionary = story_missions[active_mission_index]
	var stages: Array = mission.get("stages", [])
	if active_stage_index < 0 or active_stage_index >= stages.size():
		return

	var stage: Dictionary = stages[active_stage_index]
	var mission_id: String = str(mission.get("id", ""))
	var heat_delta: int = int(stage.get("heat_delta", 0))
	if heat_delta > 0:
		report_offense(heat_delta, str(stage.get("label", "Mission Activity")))

	mission_stage_completed.emit(mission_id, active_stage_index)
	active_stage_index += 1

	if active_stage_index >= stages.size():
		completed_missions[mission_id] = true
		var reward_usd: int = int(mission.get("reward_usd", 500))
		var reward_xp: int = int(mission.get("reward_xp", 250))
		add_cash(reward_usd)
		add_xp(reward_xp)
		mission_completed.emit(mission_id, reward_usd, reward_xp)
		show_toast("MISSION COMPLETE: %s (+$%d USD, +%d XP)" % [str(mission.get("title", "")), reward_usd, reward_xp])

		# Auto-advance to next uncompleted Act 1-3 mission
		var next_idx: int = active_mission_index + 1
		if next_idx < story_missions.size():
			start_mission(next_idx, false)
		else:
			_clear_beacon(_mission_beacon)
			_mission_beacon = null
	else:
		var next_stage: Dictionary = stages[active_stage_index]
		add_xp(75)
		show_toast("Objective Cleared (+75 XP) -> Next: %s" % str(next_stage.get("label", "")))
		_update_mission_beacon()

	if is_phone_open:
		_rebuild_phone_content()


func start_side_job(job_id: String) -> void:
	var job: Dictionary = _get_side_job_by_id(job_id)
	if job.is_empty():
		return
	active_side_job_id = job_id
	active_side_job_phase = 0
	active_side_job_timer = float(job.get("time_limit", 150.0))
	_update_side_job_beacon()
	side_job_started.emit(job_id)
	show_toast("Side Job Active: %s — Head to %s" % [str(job.get("title", "")), str(job.get("pickup_label", ""))])
	if is_phone_open:
		_rebuild_phone_content()


func cancel_side_job() -> void:
	if active_side_job_id.is_empty():
		return
	active_side_job_id = ""
	active_side_job_phase = 0
	active_side_job_timer = 0.0
	_clear_beacon(_side_job_beacon)
	_side_job_beacon = null
	show_toast("Side Job cancelled.")
	if is_phone_open:
		_rebuild_phone_content()


func _advance_side_job_checkpoint() -> void:
	var job: Dictionary = _get_side_job_by_id(active_side_job_id)
	if job.is_empty():
		return

	if active_side_job_phase == 0:
		active_side_job_phase = 1
		var heat_stars: int = int(job.get("heat_stars", 1))
		if heat_stars > 0:
			report_offense(1, str(job.get("title", "Side Job")))
		_update_side_job_beacon()
		show_toast("Pickup Secured! Deliver to %s" % str(job.get("dropoff_label", "")))
	else:
		var base_usd: int = int(job.get("payout_usd", 100))
		var bonus_usd: int = int(job.get("bonus_usd", 25)) if active_side_job_timer > 30.0 else 0
		var garage_mult: float = 1.2 if bool(purchased_upgrades.get("ridgeway_kombi_bay", false)) else 1.0
		var total_usd: int = int(round((base_usd + bonus_usd) * garage_mult))
		var reward_xp: int = int(job.get("reward_xp", 150))
		side_jobs_completed_count += 1
		var finished_id: String = active_side_job_id
		active_side_job_id = ""
		active_side_job_phase = 0
		active_side_job_timer = 0.0
		_clear_beacon(_side_job_beacon)
		_side_job_beacon = null
		add_cash(total_usd)
		add_xp(reward_xp)
		side_job_completed.emit(finished_id, total_usd, reward_xp)
		show_toast("SIDE JOB COMPLETE: %s (+$%d USD, +%d XP)" % [str(job.get("title", "")), total_usd, reward_xp])

	if is_phone_open:
		_rebuild_phone_content()


func set_active_crew(crew_id: String) -> void:
	for member in crew_roster:
		if str(member.get("id", "")) == crew_id:
			active_crew_id = crew_id
			active_crew_changed.emit(crew_id)
			show_toast("Active Crew Lead: %s (%s)" % [str(member.get("name", "")), str(member.get("role", ""))])
			if is_phone_open:
				_rebuild_phone_content()
			return


func purchase_safehouse_upgrade(upgrade_id: String) -> bool:
	if bool(purchased_upgrades.get(upgrade_id, false)):
		show_toast("Upgrade already owned.")
		return false
	for upg in safehouse_upgrades:
		if str(upg.get("id", "")) == upgrade_id:
			var cost: int = int(upg.get("cost_usd", 0))
			if not spend_cash(cost):
				return false
			purchased_upgrades[upgrade_id] = true
			if upgrade_id == "unlock_avondale_flat":
				unlocked_safehouses["avondale"] = true
			elif upgrade_id == "unlock_borrowdale_compound":
				unlocked_safehouses["borrowdale"] = true
			add_xp(120)
			safehouse_upgraded.emit(upgrade_id, purchased_upgrades.size(), cost)
			show_toast("Purchased: %s (+120 XP)" % str(upg.get("name", "")))
			if is_phone_open:
				_rebuild_phone_content()
			return true
	return false


func rest_at_ridgeway_safehouse() -> void:
	var cleared: int = heat_level
	rest_count += 1
	in_police_los = false
	set_heat_level(0)
	_clear_all_patrol_alerts()
	safehouse_rested.emit("ridgeway", cleared)
	if cleared > 0:
		show_toast("Rested at Ridgeway Safehouse — Cleared %d★ ZRP Heat!" % cleared)
	else:
		show_toast("Rested at Ridgeway Safehouse — Crew refreshed & heat clear.")
	if is_phone_open:
		_rebuild_phone_content()


func bribe_zrp_clearance() -> bool:
	if heat_level <= 0:
		show_toast("No active ZRP heat to clear.")
		return false
	var per_star: int = 175 if active_crew_id == "gary" else 250
	var cost: int = per_star * heat_level
	if not spend_cash(cost):
		return false
	in_police_los = false
	set_heat_level(0)
	_clear_all_patrol_alerts()
	show_toast("Gary's Fixer Network scrubbed ZRP dispatch (-$%d USD)." % cost)
	return true


# =============================================================================
# ZRP Heat System (0-5 Stars + Patrol Alerts)
# =============================================================================

func report_offense(severity: int = 1, source_label: String = "Harare Street Offense") -> void:
	var target_level: int = clampi(heat_level + maxi(1, severity), 0, 5)
	set_heat_level(target_level)
	if heat_level >= 2:
		_spawn_zrp_patrol_alert(source_label)


func set_heat_level(level: int) -> void:
	var clamped: int = clampi(level, 0, 5)
	var prev: int = heat_level
	heat_level = clamped
	if heat_level > 0:
		heat_cooldown_timer = _get_effective_heat_cooldown()
	else:
		heat_cooldown_timer = 0.0
		_clear_all_patrol_alerts()
	if clamped != prev:
		heat_level_changed.emit(heat_level, prev)
		if heat_level > prev:
			_show_zrp_banner(ZRP_HEAT_TITLES[heat_level])
	if is_phone_open:
		_rebuild_phone_content()


func set_in_police_los(visible_to_zrp: bool) -> void:
	in_police_los = visible_to_zrp


func _get_effective_heat_cooldown() -> float:
	var cd: float = base_heat_cooldown_seconds
	if bool(purchased_upgrades.get("comms_scrambler", false)):
		cd *= 0.65
	if active_crew_id == "munashe":
		cd *= 0.85
	return maxf(8.0, cd)


func _update_zrp_heat(delta: float) -> void:
	if heat_level <= 0:
		return

	# Check proximity to Ridgeway Safehouse for accelerated heat cooldown
	var cooldown_rate: float = 1.0
	if _cached_player != null and is_instance_valid(_cached_player):
		var dist_ridgeway: float = _flat_distance(_cached_player.global_position, RIDGEWAY_SAFEHOUSE_POS)
		if dist_ridgeway <= RIDGEWAY_COOLDOWN_RADIUS:
			cooldown_rate = RIDGEWAY_COOLDOWN_MULTIPLIER
			in_police_los = false

	if not in_police_los:
		heat_cooldown_timer -= delta * cooldown_rate
		if heat_cooldown_timer <= 0.0:
			set_heat_level(heat_level - 1)
			if heat_level == 0:
				show_toast("ZRP Heat Cleared — Out of sight.")

	# Periodic ZRP Patrol Alerts at heat >= 2
	if heat_level >= 2:
		_zrp_alert_timer += delta
		var interval: float = maxf(8.0, zrp_alert_interval_seconds - float(heat_level) * 2.0)
		if _zrp_alert_timer >= interval:
			_zrp_alert_timer = 0.0
			_spawn_zrp_patrol_alert("ZRP Sector Sweep")


func _spawn_zrp_patrol_alert(context_label: String) -> void:
	var base_pos: Vector3 = Vector3.ZERO
	if _cached_player != null and is_instance_valid(_cached_player):
		base_pos = _cached_player.global_position
	var angle: float = randf() * TAU
	var offset_dist: float = randf_range(45.0, 95.0)
	var alert_pos: Vector3 = base_pos + Vector3(cos(angle) * offset_dist, 0.0, sin(angle) * offset_dist)
	alert_pos.y = _sample_ground_y(alert_pos)

	var alert_title: String = "%s (%s)" % [ZRP_HEAT_TITLES[heat_level], context_label]
	var alert_entry: Dictionary = {
		"title": alert_title,
		"pos": alert_pos,
		"heat": heat_level,
		"ttl": 22.0,
		"beacon": null,
	}

	if _zrp_alert_beacons_root != null:
		var beacon: Node3D = _build_3d_beacon(
			"ZRP Patrol Alert",
			alert_pos,
			Color(0.95, 0.18, 0.22, 1.0),
			Color(0.18, 0.45, 0.98, 1.0),
			10.0,
			42.0
		)
		_zrp_alert_beacons_root.add_child(beacon)
		alert_entry["beacon"] = beacon

	active_patrol_alerts.append(alert_entry)
	while active_patrol_alerts.size() > 3:
		var oldest: Dictionary = active_patrol_alerts.pop_front()
		var old_b: Variant = oldest.get("beacon", null)
		if old_b is Node3D and is_instance_valid(old_b):
			old_b.queue_free()

	_show_zrp_banner("ZRP PATROL ALERT: %s" % alert_title)
	zrp_patrol_alert_spawned.emit(heat_level, alert_title, alert_pos)


func _clear_all_patrol_alerts() -> void:
	for entry in active_patrol_alerts:
		var b: Variant = entry.get("beacon", null)
		if b is Node3D and is_instance_valid(b):
			b.queue_free()
	active_patrol_alerts.clear()
	_zrp_alert_timer = 0.0


# =============================================================================
# Interactive 3D Golden Beacons & Proximity Completion
# =============================================================================

func _ensure_scene_nodes() -> void:
	_beacon_root = get_node_or_null("BeaconRoot") as Node3D
	if _beacon_root == null:
		_beacon_root = Node3D.new()
		_beacon_root.name = "BeaconRoot"
		add_child(_beacon_root)

	_zrp_alert_beacons_root = _beacon_root.get_node_or_null("ZRPAlertBeacons") as Node3D
	if _zrp_alert_beacons_root == null:
		_zrp_alert_beacons_root = Node3D.new()
		_zrp_alert_beacons_root.name = "ZRPAlertBeacons"
		_beacon_root.add_child(_zrp_alert_beacons_root)


func _create_safehouse_beacon() -> void:
	_clear_beacon(_safehouse_beacon)
	var pos: Vector3 = RIDGEWAY_SAFEHOUSE_POS
	pos.y = _sample_ground_y(pos)
	_safehouse_beacon = _build_3d_beacon(
		"RIDGEWAY SAFEHOUSE (Rest / Cool Heat)",
		pos,
		Color(0.28, 0.80, 0.96, 1.0),
		Color(0.96, 0.78, 0.30, 1.0),
		12.0,
		55.0
	)
	_beacon_root.add_child(_safehouse_beacon)


func _update_mission_beacon() -> void:
	_clear_beacon(_mission_beacon)
	_mission_beacon = null
	var stage: Dictionary = _get_active_mission_stage()
	if stage.is_empty():
		return
	var pos: Vector3 = stage.get("pos", Vector3.ZERO)
	pos.y = _sample_ground_y(pos)
	var radius: float = float(stage.get("radius", default_trigger_radius_m))
	var label_text: String = "MISSION: %s" % str(stage.get("label", "Objective"))
	_mission_beacon = _build_3d_beacon(
		label_text,
		pos,
		Color(1.0, 0.82, 0.20, 1.0),
		Color(1.0, 0.92, 0.45, 1.0),
		radius,
		90.0
	)
	_beacon_root.add_child(_mission_beacon)


func _update_side_job_beacon() -> void:
	_clear_beacon(_side_job_beacon)
	_side_job_beacon = null
	var job: Dictionary = _get_side_job_by_id(active_side_job_id)
	if job.is_empty():
		return
	var is_pickup: bool = (active_side_job_phase == 0)
	var pos: Vector3 = job.get("pickup_pos", Vector3.ZERO) if is_pickup else job.get("dropoff_pos", Vector3.ZERO)
	pos.y = _sample_ground_y(pos)
	var prefix: String = "PICKUP: " if is_pickup else "DROPOFF: "
	var target_name: String = str(job.get("pickup_label", "")) if is_pickup else str(job.get("dropoff_label", ""))
	_side_job_beacon = _build_3d_beacon(
		prefix + target_name,
		pos,
		Color(0.24, 0.92, 0.56, 1.0),
		Color(1.0, 0.85, 0.25, 1.0),
		18.0,
		75.0
	)
	_beacon_root.add_child(_side_job_beacon)


func _build_3d_beacon(
	title_text: String,
	world_pos: Vector3,
	pillar_color: Color,
	crystal_color: Color,
	trigger_radius: float,
	pillar_height: float
) -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	root.set_meta("base_title", title_text)

	# 1. Translucent vertical golden light pillar
	var pillar := MeshInstance3D.new()
	pillar.name = "LightPillar"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.65
	cyl.bottom_radius = 1.15
	cyl.height = pillar_height
	cyl.radial_segments = 16
	pillar.mesh = cyl
	pillar.position = Vector3(0.0, pillar_height * 0.5, 0.0)
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pillar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pillar_mat.albedo_color = Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.28)
	pillar_mat.emission_enabled = true
	pillar_mat.emission = pillar_color
	pillar_mat.emission_energy_multiplier = 2.2
	pillar.material_override = pillar_mat
	root.add_child(pillar)

	# 2. Rotating golden diamond waypoint crystal
	var crystal := MeshInstance3D.new()
	crystal.name = "WaypointCrystal"
	var prism := SphereMesh.new()
	prism.radius = 1.1
	prism.height = 2.6
	prism.radial_segments = 4
	prism.rings = 2
	crystal.mesh = prism
	crystal.position = Vector3(0.0, 4.2, 0.0)
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crystal_mat.albedo_color = crystal_color
	crystal_mat.emission_enabled = true
	crystal_mat.emission = crystal_color
	crystal_mat.emission_energy_multiplier = 2.8
	crystal.material_override = crystal_mat
	root.add_child(crystal)

	# 3. Ground checkpoint ring
	var ring := MeshInstance3D.new()
	ring.name = "GroundRing"
	var torus := TorusMesh.new()
	var vis_radius: float = clampf(trigger_radius * 0.35, 2.5, 6.5)
	torus.inner_radius = vis_radius - 0.35
	torus.outer_radius = vis_radius
	torus.rings = 24
	torus.ring_segments = 12
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.25, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.72)
	ring_mat.emission_enabled = true
	ring_mat.emission = pillar_color
	ring_mat.emission_energy_multiplier = 2.0
	ring.material_override = ring_mat
	root.add_child(ring)

	# 4. Floating billboard Label3D
	var lbl := Label3D.new()
	lbl.name = "BeaconLabel"
	lbl.text = title_text
	lbl.position = Vector3(0.0, 7.2, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 42
	lbl.pixel_size = 0.015
	lbl.modulate = crystal_color
	lbl.outline_modulate = Color(0.04, 0.06, 0.09, 0.95)
	lbl.outline_size = 10
	root.add_child(lbl)

	return root


func _clear_beacon(beacon: Node3D) -> void:
	if beacon != null and is_instance_valid(beacon):
		beacon.queue_free()


func _update_beacons_and_proximity(delta: float) -> void:
	var player_pos: Vector3 = _get_player_position()
	var in_vehicle: bool = _is_player_in_vehicle()
	var radius_bonus: float = vehicle_trigger_bonus_m if in_vehicle else 0.0

	# Animate & check Main Mission golden beacon
	if _mission_beacon != null and is_instance_valid(_mission_beacon):
		_animate_beacon(_mission_beacon, player_pos)
		var stage: Dictionary = _get_active_mission_stage()
		if not stage.is_empty() and _cached_player != null:
			var trigger_r: float = float(stage.get("radius", default_trigger_radius_m)) + radius_bonus
			if _flat_distance(player_pos, _mission_beacon.global_position) <= trigger_r:
				complete_active_mission_stage()

	# Animate & check Side Job checkpoint beacon
	if _side_job_beacon != null and is_instance_valid(_side_job_beacon):
		_animate_beacon(_side_job_beacon, player_pos)
		if not active_side_job_id.is_empty() and _cached_player != null:
			var trigger_r: float = 18.0 + radius_bonus
			if _flat_distance(player_pos, _side_job_beacon.global_position) <= trigger_r:
				_advance_side_job_checkpoint()

	# Animate Ridgeway Safehouse beacon
	if _safehouse_beacon != null and is_instance_valid(_safehouse_beacon):
		_animate_beacon(_safehouse_beacon, player_pos)

	# Update ZRP patrol alert beacons TTL
	var i: int = active_patrol_alerts.size() - 1
	while i >= 0:
		var entry: Dictionary = active_patrol_alerts[i]
		var ttl: float = float(entry.get("ttl", 0.0)) - delta
		entry["ttl"] = ttl
		var b: Variant = entry.get("beacon", null)
		if ttl <= 0.0:
			if b is Node3D and is_instance_valid(b):
				b.queue_free()
			active_patrol_alerts.remove_at(i)
		elif b is Node3D and is_instance_valid(b):
			_animate_beacon(b, player_pos)
		i -= 1


func _animate_beacon(beacon: Node3D, player_pos: Vector3) -> void:
	var crystal: Node3D = beacon.get_node_or_null("WaypointCrystal") as Node3D
	if crystal != null:
		crystal.rotation.y = _beacon_anim_time * 1.8
		crystal.position.y = 4.2 + sin(_beacon_anim_time * 2.6) * 0.45

	var ring: Node3D = beacon.get_node_or_null("GroundRing") as Node3D
	if ring != null:
		var pulse: float = 1.0 + sin(_beacon_anim_time * 3.0) * 0.08
		ring.scale = Vector3(pulse, 1.0, pulse)

	var lbl: Label3D = beacon.get_node_or_null("BeaconLabel") as Label3D
	if lbl != null:
		var base_title: String = str(beacon.get_meta("base_title", "Waypoint"))
		var dist: float = _flat_distance(player_pos, beacon.global_position)
		lbl.text = "%s\n[%s]" % [base_title, _format_distance(dist)]


func _update_side_job_timer(delta: float) -> void:
	if active_side_job_id.is_empty():
		return
	active_side_job_timer = maxf(0.0, active_side_job_timer - delta)
	if active_side_job_timer <= 0.0:
		var failed_job: Dictionary = _get_side_job_by_id(active_side_job_id)
		var title: String = str(failed_job.get("title", "Side Job"))
		cancel_side_job()
		show_toast("Time expired on %s — Try again from Burner Phone [P]" % title)


func _update_banners(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer == 0.0 and _toast_panel != null:
			_toast_panel.visible = false

	if _zrp_banner_timer > 0.0:
		_zrp_banner_timer = maxf(0.0, _zrp_banner_timer - delta)
		if _zrp_banner_timer == 0.0 and _zrp_banner_panel != null:
			_zrp_banner_panel.visible = false


# =============================================================================
# HUD & Burner Phone UI Construction (Zero External Dependencies)
# =============================================================================

func _make_panel_style(bg: Color, border: Color, radius: int = 10, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	return sb


func _build_hud_ui() -> void:
	_hud_layer = get_node_or_null("GameplayHUDLayer") as CanvasLayer
	if _hud_layer == null:
		_hud_layer = CanvasLayer.new()
		_hud_layer.name = "GameplayHUDLayer"
		_hud_layer.layer = 25
		add_child(_hud_layer)

	# Top-Right Compact Gameplay Tracker Card
	var card := PanelContainer.new()
	card.name = "TopRightTrackerPanel"
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.offset_left = -345.0
	card.offset_top = 14.0
	card.offset_right = -14.0
	card.offset_bottom = 198.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.055, 0.075, 0.11, 0.82), Color(0.92, 0.72, 0.28, 0.55), 10, 1)
	)
	_hud_layer.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_row)

	_hud_cash_label = Label.new()
	_hud_cash_label.text = "$1,250 USD"
	_hud_cash_label.add_theme_font_size_override("font_size", 18)
	_hud_cash_label.add_theme_color_override("font_color", Color(0.30, 0.90, 0.56, 1.0))
	_hud_cash_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_hud_cash_label)

	_hud_xp_label = Label.new()
	_hud_xp_label.text = "LVL 1 | 0 XP"
	_hud_xp_label.add_theme_font_size_override("font_size", 13)
	_hud_xp_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.34, 1.0))
	top_row.add_child(_hud_xp_label)

	_hud_heat_label = Label.new()
	_hud_heat_label.text = "ZRP HEAT: ☆☆☆☆☆"
	_hud_heat_label.add_theme_font_size_override("font_size", 14)
	_hud_heat_label.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90, 1.0))
	vbox.add_child(_hud_heat_label)

	_hud_heat_bar = ProgressBar.new()
	_hud_heat_bar.min_value = 0.0
	_hud_heat_bar.max_value = 100.0
	_hud_heat_bar.value = 0.0
	_hud_heat_bar.show_percentage = false
	_hud_heat_bar.custom_minimum_size = Vector2(0, 6)
	_hud_heat_bar.visible = false
	vbox.add_child(_hud_heat_bar)

	_hud_objective_label = Label.new()
	_hud_objective_label.text = "Mission: Fourth Street Pickup"
	_hud_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_objective_label.add_theme_font_size_override("font_size", 13)
	_hud_objective_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55, 1.0))
	vbox.add_child(_hud_objective_label)

	_hud_distance_label = Label.new()
	_hud_distance_label.text = "Golden Beacon: --"
	_hud_distance_label.add_theme_font_size_override("font_size", 12)
	_hud_distance_label.add_theme_color_override("font_color", Color(0.75, 0.83, 0.92, 1.0))
	vbox.add_child(_hud_distance_label)

	_hud_side_job_label = Label.new()
	_hud_side_job_label.text = ""
	_hud_side_job_label.visible = false
	_hud_side_job_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_side_job_label.add_theme_font_size_override("font_size", 12)
	_hud_side_job_label.add_theme_color_override("font_color", Color(0.32, 0.94, 0.62, 1.0))
	vbox.add_child(_hud_side_job_label)

	var hint_lbl := Label.new()
	hint_lbl.text = "[P] Open Burner Phone  |  Golden Beacons = Objectives"
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color(0.62, 0.69, 0.78, 0.92))
	vbox.add_child(hint_lbl)

	# Top-Center ZRP Patrol Alert Banner
	_zrp_banner_panel = PanelContainer.new()
	_zrp_banner_panel.name = "ZRPAlertBanner"
	_zrp_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_zrp_banner_panel.offset_left = -280.0
	_zrp_banner_panel.offset_top = 16.0
	_zrp_banner_panel.offset_right = 280.0
	_zrp_banner_panel.offset_bottom = 60.0
	_zrp_banner_panel.visible = false
	_zrp_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zrp_banner_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.38, 0.06, 0.08, 0.92), Color(0.98, 0.28, 0.30, 0.95), 8, 2)
	)
	_hud_layer.add_child(_zrp_banner_panel)

	_zrp_banner_label = Label.new()
	_zrp_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zrp_banner_label.add_theme_font_size_override("font_size", 15)
	_zrp_banner_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.94, 1.0))
	_zrp_banner_panel.add_child(_zrp_banner_label)

	# Bottom-Center Reward / Status Toast
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "RewardToastBanner"
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -310.0
	_toast_panel.offset_top = -104.0
	_toast_panel.offset_right = 310.0
	_toast_panel.offset_bottom = -58.0
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.07, 0.10, 0.14, 0.92), Color(0.96, 0.78, 0.28, 0.90), 8, 2)
	)
	_hud_layer.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62, 1.0))
	_toast_panel.add_child(_toast_label)


func _build_burner_phone_ui() -> void:
	_phone_layer = get_node_or_null("BurnerPhoneLayer") as CanvasLayer
	if _phone_layer == null:
		_phone_layer = CanvasLayer.new()
		_phone_layer.name = "BurnerPhoneLayer"
		_phone_layer.layer = 35
		add_child(_phone_layer)

	_phone_root = Control.new()
	_phone_root.name = "BurnerPhoneRoot"
	_phone_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_phone_layer.add_child(_phone_root)

	# Dim backdrop
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.48)
	_phone_root.add_child(dim)

	# Sleek Harare Burner Phone Handset Frame (anchored right-center)
	var handset := PanelContainer.new()
	handset.name = "BurnerHandset"
	handset.set_anchors_preset(Control.PRESET_CENTER)
	handset.offset_left = -290.0
	handset.offset_top = -310.0
	handset.offset_right = 290.0
	handset.offset_bottom = 310.0
	handset.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.06, 0.08, 0.115, 0.96), Color(0.95, 0.74, 0.26, 0.85), 18, 2)
	)
	_phone_root.add_child(handset)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 8)
	handset.add_child(main_vbox)

	# Status Bar
	var status_row := HBoxContainer.new()
	main_vbox.add_child(status_row)

	var carrier_lbl := Label.new()
	carrier_lbl.text = "ECONET 4G  //  HARARE BURNER OS"
	carrier_lbl.add_theme_font_size_override("font_size", 14)
	carrier_lbl.add_theme_color_override("font_color", Color(0.95, 0.76, 0.30, 1.0))
	carrier_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(carrier_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.pressed.connect(func() -> void: _set_phone_open(false, true))
	status_row.add_child(close_btn)

	# Cash / XP / ZRP Heat Summary Strip
	var metrics_panel := PanelContainer.new()
	metrics_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.09, 0.12, 0.17, 0.95), Color(0.30, 0.38, 0.50, 0.5), 8, 1)
	)
	main_vbox.add_child(metrics_panel)

	var metrics_row := HBoxContainer.new()
	metrics_row.add_theme_constant_override("separation", 12)
	metrics_panel.add_child(metrics_row)

	_phone_cash_label = Label.new()
	_phone_cash_label.add_theme_font_size_override("font_size", 15)
	_phone_cash_label.add_theme_color_override("font_color", Color(0.32, 0.92, 0.58, 1.0))
	_phone_cash_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metrics_row.add_child(_phone_cash_label)

	_phone_xp_label = Label.new()
	_phone_xp_label.add_theme_font_size_override("font_size", 13)
	_phone_xp_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.36, 1.0))
	metrics_row.add_child(_phone_xp_label)

	_phone_heat_label = Label.new()
	_phone_heat_label.add_theme_font_size_override("font_size", 14)
	_phone_heat_label.add_theme_color_override("font_color", Color(0.98, 0.42, 0.42, 1.0))
	metrics_row.add_child(_phone_heat_label)

	# Tab Bar
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	main_vbox.add_child(tab_row)

	var tabs: Array[Dictionary] = [
		{"tab": PhoneTab.MISSIONS, "label": "Missions (Act 1-3)"},
		{"tab": PhoneTab.SIDE_JOBS, "label": "Side Jobs"},
		{"tab": PhoneTab.CREW, "label": "Crew Stats"},
		{"tab": PhoneTab.SAFEHOUSE, "label": "Safehouse & ZRP"},
	]
	for t_info in tabs:
		var btn := Button.new()
		btn.text = str(t_info["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tab_enum: PhoneTab = t_info["tab"]
		btn.pressed.connect(func() -> void:
			active_phone_tab = tab_enum
			_rebuild_phone_content()
		)
		tab_row.add_child(btn)
		_phone_tab_buttons[tab_enum] = btn

	# Scrollable Content Area
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)

	_phone_content_vbox = VBoxContainer.new()
	_phone_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phone_content_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_phone_content_vbox)

	# Footer
	_phone_footer_label = Label.new()
	_phone_footer_label.text = "Press [P] or [Esc] to close phone  |  Walk/Drive into 3D Golden Beacons"
	_phone_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phone_footer_label.add_theme_font_size_override("font_size", 11)
	_phone_footer_label.add_theme_color_override("font_color", Color(0.62, 0.70, 0.80, 0.90))
	main_vbox.add_child(_phone_footer_label)


func _rebuild_phone_content() -> void:
	if _phone_content_vbox == null:
		return

	_phone_cash_label.text = "CASH: $%d USD" % cash_usd
	_phone_xp_label.text = "LVL %d (%d XP)" % [crew_level, total_xp]
	_phone_heat_label.text = "ZRP: %s" % _format_heat_stars(heat_level)

	for child in _phone_content_vbox.get_children():
		child.queue_free()

	for tab_key in _phone_tab_buttons.keys():
		var btn: Button = _phone_tab_buttons[tab_key]
		btn.disabled = (tab_key == active_phone_tab)

	match active_phone_tab:
		PhoneTab.MISSIONS:
			_populate_missions_tab()
		PhoneTab.SIDE_JOBS:
			_populate_side_jobs_tab()
		PhoneTab.CREW:
			_populate_crew_tab()
		PhoneTab.SAFEHOUSE:
			_populate_safehouse_tab()


func _populate_missions_tab() -> void:
	var player_pos: Vector3 = _get_player_position()
	for idx in range(story_missions.size()):
		var m: Dictionary = story_missions[idx]
		var m_id: String = str(m.get("id", ""))
		var is_done: bool = bool(completed_missions.get(m_id, false))
		var is_active: bool = (idx == active_mission_index and not is_done)

		var border_col: Color = Color(0.96, 0.78, 0.25, 0.95) if is_active else (
			Color(0.28, 0.80, 0.50, 0.65) if is_done else Color(0.28, 0.34, 0.44, 0.55)
		)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.12, 0.17, 0.92), border_col, 8, 1))
		_phone_content_vbox.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var status_tag: String = "[ACTIVE]" if is_active else ("[DONE]" if is_done else "[AVAILABLE]")
		var title_lbl := Label.new()
		title_lbl.text = "ACT %d — %s  %s" % [int(m.get("act", 1)), str(m.get("title", "")), status_tag]
		title_lbl.add_theme_font_size_override("font_size", 14)
		title_lbl.add_theme_color_override(
			"font_color",
			Color(1.0, 0.88, 0.42, 1.0) if is_active else Color(0.88, 0.92, 0.96, 1.0)
		)
		vb.add_child(title_lbl)

		var meta_lbl := Label.new()
		meta_lbl.text = "Lead: %s  |  Reward: $%d USD + %d XP" % [
			str(m.get("lead", "Crew")),
			int(m.get("reward_usd", 0)),
			int(m.get("reward_xp", 0)),
		]
		meta_lbl.add_theme_font_size_override("font_size", 12)
		meta_lbl.add_theme_color_override("font_color", Color(0.66, 0.76, 0.86, 1.0))
		vb.add_child(meta_lbl)

		var stages: Array = m.get("stages", [])
		var stage_idx: int = active_stage_index if is_active else 0
		if stage_idx < stages.size():
			var st: Dictionary = stages[stage_idx]
			var st_pos: Vector3 = st.get("pos", Vector3.ZERO)
			var dist_str: String = _format_distance(_flat_distance(player_pos, st_pos))
			var obj_lbl := Label.new()
			obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			obj_lbl.text = "Stage %d/%d: %s (%s — %s)" % [
				stage_idx + 1,
				stages.size(),
				str(st.get("objective", "")),
				str(st.get("district", "Harare")),
				dist_str,
			]
			obj_lbl.add_theme_font_size_override("font_size", 12)
			obj_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98, 1.0))
			vb.add_child(obj_lbl)

			var btn_row := HBoxContainer.new()
			btn_row.add_theme_constant_override("separation", 6)
			vb.add_child(btn_row)

			if not is_active:
				var track_btn := Button.new()
				track_btn.text = "Replay Mission" if is_done else "Track Mission"
				var target_idx: int = idx
				track_btn.pressed.connect(func() -> void: start_mission(target_idx, true))
				btn_row.add_child(track_btn)
			elif enable_teleport_assist_in_phone:
				var warp_btn := Button.new()
				warp_btn.text = "Fast Travel Near Beacon"
				var target_pos: Vector3 = st_pos
				warp_btn.pressed.connect(func() -> void: _teleport_player_near(target_pos))
				btn_row.add_child(warp_btn)


func _populate_side_jobs_tab() -> void:
	var header := Label.new()
	header.text = "Harare Repeatable Side Jobs (Completed: %d)" % side_jobs_completed_count
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95, 1.0))
	_phone_content_vbox.add_child(header)

	for job in side_jobs:
		var j_id: String = str(job.get("id", ""))
		var is_active: bool = (j_id == active_side_job_id)
		var border_col: Color = Color(0.28, 0.94, 0.60, 0.95) if is_active else Color(0.28, 0.36, 0.46, 0.55)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.12, 0.17, 0.92), border_col, 8, 1))
		_phone_content_vbox.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var title_lbl := Label.new()
		title_lbl.text = "%s — %s  %s" % [
			str(job.get("title", "")),
			str(job.get("district", "")),
			"[ACTIVE]" if is_active else "",
		]
		title_lbl.add_theme_font_size_override("font_size", 14)
		title_lbl.add_theme_color_override("font_color", Color(0.35, 0.95, 0.65, 1.0))
		vb.add_child(title_lbl)

		var desc_lbl := Label.new()
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.text = str(job.get("summary", ""))
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94, 1.0))
		vb.add_child(desc_lbl)

		var pay_lbl := Label.new()
		pay_lbl.text = "Pay: $%d USD (+$%d Speed Bonus) | +%d XP | Heat Risk: %d★" % [
			int(job.get("payout_usd", 0)),
			int(job.get("bonus_usd", 0)),
			int(job.get("reward_xp", 0)),
			int(job.get("heat_stars", 1)),
		]
		pay_lbl.add_theme_font_size_override("font_size", 12)
		pay_lbl.add_theme_color_override("font_color", Color(0.96, 0.82, 0.38, 1.0))
		vb.add_child(pay_lbl)

		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		vb.add_child(btn_row)

		if is_active:
			var cancel_btn := Button.new()
			cancel_btn.text = "Cancel Side Job"
			cancel_btn.pressed.connect(func() -> void: cancel_side_job())
			btn_row.add_child(cancel_btn)
			if enable_teleport_assist_in_phone:
				var next_pos: Vector3 = job.get("pickup_pos", Vector3.ZERO) if active_side_job_phase == 0 else job.get("dropoff_pos", Vector3.ZERO)
				var warp_btn := Button.new()
				warp_btn.text = "Fast Travel Near Checkpoint"
				warp_btn.pressed.connect(func() -> void: _teleport_player_near(next_pos))
				btn_row.add_child(warp_btn)
		else:
			var start_btn := Button.new()
			start_btn.text = "Accept Side Job"
			start_btn.pressed.connect(func() -> void: start_side_job(j_id))
			btn_row.add_child(start_btn)


func _populate_crew_tab() -> void:
	for member in crew_roster:
		var c_id: String = str(member.get("id", ""))
		var is_lead: bool = (c_id == active_crew_id)
		var border_col: Color = Color(0.96, 0.78, 0.25, 0.95) if is_lead else Color(0.28, 0.36, 0.46, 0.55)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.12, 0.17, 0.92), border_col, 8, 1))
		_phone_content_vbox.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var head_row := HBoxContainer.new()
		vb.add_child(head_row)

		var name_lbl := Label.new()
		name_lbl.text = "%s \"%s\" — %s" % [
			str(member.get("name", "")),
			str(member.get("callsign", "")),
			str(member.get("role", "")),
		]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45, 1.0) if is_lead else Color(0.92, 0.95, 0.99, 1.0))
		head_row.add_child(name_lbl)

		var select_btn := Button.new()
		select_btn.text = "ACTIVE LEAD" if is_lead else "Set Lead"
		select_btn.disabled = is_lead
		select_btn.pressed.connect(func() -> void: set_active_crew(c_id))
		head_row.add_child(select_btn)

		var perk_lbl := Label.new()
		perk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		perk_lbl.text = "Perk: %s" % str(member.get("perk", ""))
		perk_lbl.add_theme_font_size_override("font_size", 12)
		perk_lbl.add_theme_color_override("font_color", Color(0.36, 0.90, 0.65, 1.0))
		vb.add_child(perk_lbl)

		var skills: Dictionary = member.get("skills", {})
		var level_bonus: int = mini(10, (crew_level - 1) * 2)
		var stats_lbl := Label.new()
		stats_lbl.text = "DRV %d | HCK %d | STL %d | NEG %d | MSC %d | MRK %d" % [
			mini(99, int(skills.get("driving", 50)) + level_bonus),
			mini(99, int(skills.get("hacking", 50)) + level_bonus),
			mini(99, int(skills.get("stealth", 50)) + level_bonus),
			mini(99, int(skills.get("negotiation", 50)) + level_bonus),
			mini(99, int(skills.get("muscle", 50)) + level_bonus),
			mini(99, int(skills.get("marksmanship", 50)) + level_bonus),
		]
		stats_lbl.add_theme_font_size_override("font_size", 12)
		stats_lbl.add_theme_color_override("font_color", Color(0.74, 0.82, 0.92, 1.0))
		vb.add_child(stats_lbl)


func _populate_safehouse_tab() -> void:
	# Ridgeway Safehouse & ZRP Heat Controls Card
	var sh_card := PanelContainer.new()
	sh_card.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.08, 0.13, 0.18, 0.95), Color(0.30, 0.78, 0.96, 0.80), 8, 1)
	)
	_phone_content_vbox.add_child(sh_card)

	var sh_vb := VBoxContainer.new()
	sh_vb.add_theme_constant_override("separation", 6)
	sh_card.add_child(sh_vb)

	var sh_title := Label.new()
	sh_title.text = "RIDGEWAY SAFEHOUSE & ZRP HEAT CONTROL"
	sh_title.add_theme_font_size_override("font_size", 14)
	sh_title.add_theme_color_override("font_color", Color(0.42, 0.86, 1.0, 1.0))
	sh_vb.add_child(sh_title)

	var sh_status := Label.new()
	sh_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sh_status.text = "Status: %s  |  Patrol Alerts Active: %d\nRest at Ridgeway Safehouse to scrub ZRP wanted heat instantly." % [
		ZRP_HEAT_TITLES[heat_level],
		active_patrol_alerts.size(),
	]
	sh_status.add_theme_font_size_override("font_size", 12)
	sh_status.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96, 1.0))
	sh_vb.add_child(sh_status)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	sh_vb.add_child(action_row)

	var rest_btn := Button.new()
	rest_btn.text = "Rest at Ridgeway (Clear Heat)"
	rest_btn.pressed.connect(func() -> void: rest_at_ridgeway_safehouse())
	action_row.add_child(rest_btn)

	var bribe_btn := Button.new()
	var bribe_rate: int = 175 if active_crew_id == "gary" else 250
	bribe_btn.text = "Fixer Bribe ($%d)" % (bribe_rate * maxi(1, heat_level))
	bribe_btn.disabled = (heat_level <= 0)
	bribe_btn.pressed.connect(func() -> void: bribe_zrp_clearance())
	action_row.add_child(bribe_btn)

	if enable_teleport_assist_in_phone:
		var travel_btn := Button.new()
		travel_btn.text = "Go to Ridgeway"
		travel_btn.pressed.connect(func() -> void: _teleport_player_near(RIDGEWAY_SAFEHOUSE_POS))
		action_row.add_child(travel_btn)

	# Safehouse Upgrades List
	var upg_header := Label.new()
	upg_header.text = "SAFEHOUSE & CREW UPGRADES"
	upg_header.add_theme_font_size_override("font_size", 13)
	upg_header.add_theme_color_override("font_color", Color(0.96, 0.80, 0.34, 1.0))
	_phone_content_vbox.add_child(upg_header)

	for upg in safehouse_upgrades:
		var u_id: String = str(upg.get("id", ""))
		var owned: bool = bool(purchased_upgrades.get(u_id, false))
		var cost: int = int(upg.get("cost_usd", 0))
		var u_card := PanelContainer.new()
		u_card.add_theme_stylebox_override(
			"panel",
			_make_panel_style(
				Color(0.09, 0.12, 0.17, 0.92),
				Color(0.30, 0.86, 0.56, 0.75) if owned else Color(0.30, 0.36, 0.46, 0.55),
				8,
				1
			)
		)
		_phone_content_vbox.add_child(u_card)

		var u_row := HBoxContainer.new()
		u_row.add_theme_constant_override("separation", 8)
		u_card.add_child(u_row)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u_row.add_child(info_vb)

		var u_name := Label.new()
		u_name.text = "%s  [%s]" % [str(upg.get("name", "")), str(upg.get("category", ""))]
		u_name.add_theme_font_size_override("font_size", 13)
		u_name.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
		info_vb.add_child(u_name)

		var u_eff := Label.new()
		u_eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		u_eff.text = str(upg.get("effect", ""))
		u_eff.add_theme_font_size_override("font_size", 11)
		u_eff.add_theme_color_override("font_color", Color(0.70, 0.78, 0.88, 1.0))
		info_vb.add_child(u_eff)

		var buy_btn := Button.new()
		buy_btn.text = "OWNED" if owned else "Buy $%d" % cost
		buy_btn.disabled = owned or (cash_usd < cost)
		buy_btn.pressed.connect(func() -> void: purchase_safehouse_upgrade(u_id))
		u_row.add_child(buy_btn)


# =============================================================================
# HUD Refresh & Notifications
# =============================================================================

func _refresh_hud() -> void:
	if _hud_cash_label == null:
		return
	var player_pos: Vector3 = _get_player_position()

	_hud_cash_label.text = "$%d USD" % cash_usd
	_hud_xp_label.text = "LVL %d | %d XP" % [crew_level, total_xp]

	var stars: String = _format_heat_stars(heat_level)
	_hud_heat_label.text = "ZRP HEAT: %s" % stars
	if heat_level >= 3:
		var blink: bool = int(_beacon_anim_time * 4.0) % 2 == 0
		_hud_heat_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.28, 0.30, 1.0) if blink else Color(0.32, 0.62, 1.0, 1.0)
		)
	elif heat_level > 0:
		_hud_heat_label.add_theme_color_override("font_color", Color(1.0, 0.66, 0.24, 1.0))
	else:
		_hud_heat_label.add_theme_color_override("font_color", Color(0.74, 0.82, 0.90, 1.0))

	if heat_level > 0:
		_hud_heat_bar.visible = true
		var max_cd: float = _get_effective_heat_cooldown()
		_hud_heat_bar.value = clampf((heat_cooldown_timer / max_cd) * 100.0, 0.0, 100.0)
	else:
		_hud_heat_bar.visible = false

	var stage: Dictionary = _get_active_mission_stage()
	if not stage.is_empty():
		var m: Dictionary = story_missions[active_mission_index]
		_hud_objective_label.text = "Act %d: %s — %s" % [
			int(m.get("act", 1)),
			str(m.get("title", "")),
			str(stage.get("objective", "")),
		]
		var target_pos: Vector3 = stage.get("pos", Vector3.ZERO)
		_hud_distance_label.text = "Golden Beacon (%s): %s" % [
			str(stage.get("label", "")),
			_format_distance(_flat_distance(player_pos, target_pos)),
		]
	else:
		_hud_objective_label.text = "Harare Storyline Complete! Free Roam & Side Jobs"
		_hud_distance_label.text = "Open Burner Phone [P] for Side Jobs"

	if not active_side_job_id.is_empty():
		var job: Dictionary = _get_side_job_by_id(active_side_job_id)
		var target_pos: Vector3 = job.get("pickup_pos", Vector3.ZERO) if active_side_job_phase == 0 else job.get("dropoff_pos", Vector3.ZERO)
		var phase_lbl: String = "Pickup" if active_side_job_phase == 0 else "Dropoff"
		_hud_side_job_label.visible = true
		_hud_side_job_label.text = "Side Job (%s): %s | %s | %.0fs" % [
			phase_lbl,
			str(job.get("title", "")),
			_format_distance(_flat_distance(player_pos, target_pos)),
			active_side_job_timer,
		]
	else:
		_hud_side_job_label.visible = false


func show_toast(message: String, duration: float = 4.2) -> void:
	if _toast_panel == null or _toast_label == null:
		return
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = duration


func _show_zrp_banner(message: String, duration: float = 4.5) -> void:
	if _zrp_banner_panel == null or _zrp_banner_label == null:
		return
	_zrp_banner_label.text = message
	_zrp_banner_panel.visible = true
	_zrp_banner_timer = duration


# =============================================================================
# Scene Discovery & Coordinate Helpers
# =============================================================================

func _find_active_player() -> Node3D:
	if not player_node_path.is_empty():
		var explicit_node: Node3D = get_node_or_null(player_node_path) as Node3D
		if explicit_node != null:
			return explicit_node

	var tree: SceneTree = get_tree()
	if tree == null:
		return null

	for grp in ["v4_player", "v3_player", "player"]:
		var nodes: Array[Node] = tree.get_nodes_in_group(grp)
		for n in nodes:
			if n is Node3D and is_instance_valid(n):
				return n as Node3D

	if tree.current_scene != null:
		for candidate_name in ["Player", "Freya", "PlayerController", "V3Player", "V4Player"]:
			var found: Node = tree.current_scene.find_child(candidate_name, true, false)
			if found is Node3D:
				return found as Node3D

	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		return cam
	return null


func _get_player_position() -> Vector3:
	if _cached_player != null and is_instance_valid(_cached_player):
		return _cached_player.global_position
	return Vector3.ZERO


func _is_player_in_vehicle() -> bool:
	if _cached_player == null or not is_instance_valid(_cached_player):
		return false
	if _cached_player is VehicleBody3D:
		return true
	if _cached_player.has_method("is_in_vehicle"):
		return bool(_cached_player.call("is_in_vehicle"))
	return false


func _teleport_player_near(target_pos: Vector3) -> void:
	if _cached_player == null or not is_instance_valid(_cached_player):
		show_toast("No active player found to fast-travel.")
		return
	var dest: Vector3 = target_pos + Vector3(18.0, 0.0, 18.0)
	dest.y = _sample_ground_y(dest) + 1.2
	_cached_player.global_position = dest
	_set_phone_open(false, true)
	show_toast("Fast-traveled near objective beacon.")


func _sample_ground_y(pos: Vector3) -> float:
	var world_3d: World3D = get_world_3d()
	if world_3d == null or world_3d.direct_space_state == null:
		return pos.y
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(pos.x, 220.0, pos.z),
		Vector3(pos.x, -40.0, pos.z)
	)
	var hit: Dictionary = world_3d.direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit.get("position", pos)
		return hit_pos.y + 0.15
	return pos.y


func _get_active_mission_stage() -> Dictionary:
	if active_mission_index < 0 or active_mission_index >= story_missions.size():
		return {}
	var m: Dictionary = story_missions[active_mission_index]
	if bool(completed_missions.get(str(m.get("id", "")), false)):
		return {}
	var stages: Array = m.get("stages", [])
	if active_stage_index < 0 or active_stage_index >= stages.size():
		return {}
	return stages[active_stage_index]


func _get_side_job_by_id(job_id: String) -> Dictionary:
	for j in side_jobs:
		if str(j.get("id", "")) == job_id:
			return j
	return {}


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _format_distance(meters: float) -> String:
	if meters >= 1000.0:
		return "%.2f km" % (meters / 1000.0)
	return "%d m" % int(round(meters))


func _format_heat_stars(level: int) -> String:
	var out: String = ""
	for i in range(5):
		out += "★" if i < level else "☆"
	return out


static func lat_lon_to_harare_world(lat: float, lon: float) -> Vector3:
	var x: float = (lon - HARARE_ORIGIN_LON) * METERS_PER_DEG_LON
	var z: float = -(lat - HARARE_ORIGIN_LAT) * METERS_PER_DEG_LAT
	return Vector3(x, 0.5, z)

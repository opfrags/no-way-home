extends Node3D
class_name GameBootstrap
## =============================================================================
## No Way Home — GameBootstrap (SYS-08)
## Top-level playable Phase 2 vertical-slice coordinator for Harare, Zimbabwe.
## Wires CoopHUD, CharacterSwitcher, MissionManager, ZRPHeatManager, and
## KombiTrafficSpawner, loads Act 1 Harare missions, spawns the initial fleet,
## and launches M01_FOURTH_STREET_PICKUP.
## =============================================================================

@export var mission_catalog_path: String = "res://data/missions/act1_harare_missions.json"
@export var initial_mission_id: String = "M01_FOURTH_STREET_PICKUP"
@export var default_district_name: String = "Central Harare CBD"

@onready var coop_hud: CoopHUD = $CoopHUD
@onready var character_switcher: CharacterSwitcher = $CharacterSwitcher
@onready var mission_manager: MissionManager = $MissionManager
@onready var zrp_heat_manager: ZRPHeatManager = $ZRPHeatManager
@onready var kombi_traffic_spawner: KombiTrafficSpawner = $KombiTrafficSpawner

var loaded_mission_count: int = 0
var spawned_vehicle_count: int = 0
var active_waypoint: Vector3 = Vector3.ZERO


func _ready() -> void:
	_connect_signals()
	_initialize_hud()
	_bootstrap_phase2_slice()


func _connect_signals() -> void:
	if character_switcher != null:
		if not character_switcher.active_character_changed.is_connected(_on_active_character_changed):
			character_switcher.active_character_changed.connect(_on_active_character_changed)
		if not character_switcher.coop_mode_changed.is_connected(_on_coop_mode_changed):
			character_switcher.coop_mode_changed.connect(_on_coop_mode_changed)

	if mission_manager != null:
		if not mission_manager.stage_advanced.is_connected(_on_stage_advanced):
			mission_manager.stage_advanced.connect(_on_stage_advanced)
		if not mission_manager.mission_completed.is_connected(_on_mission_completed):
			mission_manager.mission_completed.connect(_on_mission_completed)

	if zrp_heat_manager != null:
		if not zrp_heat_manager.heat_level_changed.is_connected(_on_heat_level_changed):
			zrp_heat_manager.heat_level_changed.connect(_on_heat_level_changed)


func _initialize_hud() -> void:
	if coop_hud == null:
		return
	coop_hud.set_district_name(default_district_name)
	var initial_heat := zrp_heat_manager.heat_level if zrp_heat_manager != null else 0
	coop_hud.set_heat_level(initial_heat)
	if character_switcher != null:
		var p1 := character_switcher.get_active_character()
		var p2 := character_switcher.p2_character if character_switcher.is_coop_active else ""
		coop_hud.set_crew_status(p1, p2)


func _bootstrap_phase2_slice() -> void:
	if kombi_traffic_spawner != null:
		spawned_vehicle_count = kombi_traffic_spawner.spawn_initial_fleet()

	if mission_manager != null:
		loaded_mission_count = mission_manager.load_catalog(mission_catalog_path)
		if loaded_mission_count > 0:
			mission_manager.start_mission(initial_mission_id)


func _unhandled_input(event: InputEvent) -> void:
	if character_switcher == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			character_switcher.switch_next()


func _on_active_character_changed(character_id: String) -> void:
	if coop_hud != null:
		coop_hud.set_crew_status(character_id)


func _on_coop_mode_changed(is_coop: bool, p1_id: String, p2_id: String) -> void:
	if coop_hud != null:
		coop_hud.set_crew_status(p1_id, p2_id if is_coop else "")


func _on_stage_advanced(_mission_id: String, stage_index: int, objective: String, waypoint: Vector3) -> void:
	active_waypoint = waypoint
	if coop_hud == null:
		return
	coop_hud.set_objective_text(objective)
	if mission_manager != null and not mission_manager.active_mission.is_empty():
		var stages: Array = mission_manager.active_mission.get("stages", [])
		if stage_index >= 0 and stage_index < stages.size():
			var district_id := str(stages[stage_index].get("district", ""))
			if district_id != "":
				coop_hud.set_district_name(district_id.replace("_", " "))


func _on_mission_completed(mission_id: String) -> void:
	if coop_hud != null:
		coop_hud.set_objective_text("Mission Complete: %s" % mission_id)


func _on_heat_level_changed(new_level: int) -> void:
	if coop_hud != null:
		coop_hud.set_heat_level(new_level)

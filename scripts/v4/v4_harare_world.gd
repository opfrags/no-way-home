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

const TRAFFIC_CANDIDATES: PackedString_Array = [
extends Node3D
class_name HarareDayNightCycle
## HarareDayNightCycle — Physically grounded sun/moon lighting & sky controller for No Way Home.
##
## Required Node Hierarchy (see scenes/world/environment/harare_world_environment.tscn):
##   HarareWorldEnvironment (Node3D, this script)
##   ├── WorldEnvironment (Environment with ProceduralSkyMaterial)
##   ├── SunLight (DirectionalLight3D)
##   └── MoonLight (DirectionalLight3D)
##
## Extending / Hooking into Phase 2:
##   - Add any streetlight or building-window node to the `"harare_streetlights"` group
##     and implement `set_grid_powered(enabled: bool)` to react automatically to dusk/dawn
##     and future ZESA load-shedding events via `set_district_power(district_id, powered)`.

signal time_phase_changed(phase_name: String) # "dawn", "day", "golden_hour", "night"
signal streetlights_toggled(enabled: bool)

## Harare geographic latitude (approx. 17.83 deg South) used to tilt the solar arc.
@export_range(-90.0, 90.0, 0.01) var latitude_deg: float = -17.8292
## Current in-game time in 24-hour decimal format (e.g., 16.5 = 16:30 CAT).
@export_range(0.0, 24.0, 0.01) var time_of_day: float = 15.5
## Real-world minutes for a full 24-hour in-game day (48.0 = GTA-style 2-min per hour).
@export_range(1.0, 1440.0, 1.0) var day_length_minutes: float = 48.0
## Pause time progression during testing or cutscenes.
@export var pause_cycle: bool = false

@export_group("Scene References")
@export var world_environment: WorldEnvironment
@export var sun_light: DirectionalLight3D
@export var moon_light: DirectionalLight3D

@export_group("Harare Highveld Atmosphere")
@export var day_sky_top: Color = Color(0.18, 0.44, 0.82)
@export var day_sky_horizon: Color = Color(0.68, 0.80, 0.92)
@export var golden_sky_top: Color = Color(0.28, 0.34, 0.58)
@export var golden_sky_horizon: Color = Color(0.95, 0.56, 0.30)
@export var night_sky_top: Color = Color(0.02, 0.03, 0.07)
@export var night_sky_horizon: Color = Color(0.06, 0.08, 0.14)

var _current_phase: String = ""
var _streetlights_on: bool = false
var _sky_material: ProceduralSkyMaterial

func _ready() -> void:
	if world_environment and world_environment.environment and world_environment.environment.sky:
		_sky_material = world_environment.environment.sky.sky_material as ProceduralSkyMaterial
	_apply_lighting()

func _process(delta: float) -> void:
	if not pause_cycle:
		var hours_per_second := 24.0 / (day_length_minutes * 60.0)
		time_of_day = fposmod(time_of_day + delta * hours_per_second, 24.0)
	_apply_lighting()

func _apply_lighting() -> void:
	# Convert 24h clock to solar angle: 06:00 sunrise (0 rad), 12:00 zenith (PI/2), 18:00 sunset (PI).
	var sun_angle_rad := ((time_of_day - 6.0) / 24.0) * TAU
	var sun_elevation := sin(sun_angle_rad)

	if sun_light:
		# Rotate sun around X for elevation and Y for Harare's northern winter/summer azimuth tilt.
		sun_light.rotation.x = -sun_angle_rad
		sun_light.rotation.y = deg_to_rad(180.0 + latitude_deg)
		sun_light.visible = sun_elevation > -0.05
		sun_light.light_energy = clampf(sun_elevation * 1.45, 0.0, 1.35)
		# Warm golden-hour tint when sun is low on the horizon.
		var warm_factor := clampf(1.0 - absf(sun_elevation) * 3.0, 0.0, 1.0)
		sun_light.light_color = Color(1.0, 0.96, 0.90).lerp(Color(1.0, 0.62, 0.35), warm_factor)

	if moon_light:
		moon_light.rotation.x = -sun_angle_rad + PI
		moon_light.rotation.y = deg_to_rad(180.0 + latitude_deg)
		moon_light.visible = sun_elevation <= 0.05
		moon_light.light_energy = clampf(-sun_elevation * 0.25, 0.0, 0.22)

	_update_sky_colors(sun_elevation)
	_update_phase_and_streetlights(sun_elevation)

func _update_sky_colors(sun_elevation: float) -> void:
	if not _sky_material:
		return
	var top_col: Color
	var horizon_col: Color
	if sun_elevation > 0.2:
		var t := clampf((sun_elevation - 0.2) / 0.5, 0.0, 1.0)
		top_col = golden_sky_top.lerp(day_sky_top, t)
		horizon_col = golden_sky_horizon.lerp(day_sky_horizon, t)
	elif sun_elevation > -0.1:
		var t := clampf((sun_elevation + 0.1) / 0.3, 0.0, 1.0)
		top_col = night_sky_top.lerp(golden_sky_top, t)
		horizon_col = night_sky_horizon.lerp(golden_sky_horizon, t)
	else:
		top_col = night_sky_top
		horizon_col = night_sky_horizon

	_sky_material.sky_top_color = top_col
	_sky_material.sky_horizon_color = horizon_col
	_sky_material.ground_horizon_color = horizon_col.darkened(0.35)

func _update_phase_and_streetlights(sun_elevation: float) -> void:
	var next_phase := "night"
	if sun_elevation > 0.22:
		next_phase = "day"
	elif sun_elevation > -0.02:
		next_phase = "dawn" if time_of_day < 12.0 else "golden_hour"

	if next_phase != _current_phase:
		_current_phase = next_phase
		time_phase_changed.emit(next_phase)

	var should_light := sun_elevation < 0.05
	if should_light != _streetlights_on:
		_streetlights_on = should_light
		streetlights_toggled.emit(should_light)
		# Notify all registered streetlamps/storefronts in the scene tree.
		get_tree().call_group("harare_streetlights", "set_dusk_active", should_light)

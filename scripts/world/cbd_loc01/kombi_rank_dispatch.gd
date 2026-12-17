# ==============================================================================
# File: scripts/world/cbd_loc01/kombi_rank_dispatch.gd
# Project: No Way Home — Harare Open-World (Godot 4.3 Forward+)
# Task: LOC-01 | Sub-Agent: LOC01-A07 | Date: 2026-12-17
# Scope: Copacabana & Fourth Street Rank kombi bay occupancy, route queue
#        dispatch, hwindi callout triggers, and rush-hour density scaling.
# ==============================================================================
class_name KombiRankDispatch
extends Node3D

signal kombi_dispatched(rank_id: String, route_name: String, bay_index: int)
signal hwindi_callout(rank_id: String, route_name: String, callout_line: String)

@export var rank_id: String = "copacabana_rank"
@export var routes: PackedStringArray = PackedStringArray(["Mbare", "Highfield", "Warren Park", "Avondale", "Westgate"])
@export var base_dispatch_interval_sec: float = 18.0
@export var rush_hour_multiplier: float = 1.6

var _bay_occupied: Array[bool] = []
var _dispatch_timer: float = 0.0
var _next_route_idx: int = 0


func _ready() -> void:
	_bay_occupied.resize(maxi(routes.size(), 1))
	for i: int in range(_bay_occupied.size()):
		_bay_occupied[i] = false


func _process(delta: float) -> void:
	_dispatch_timer += delta
	if _dispatch_timer >= base_dispatch_interval_sec:
		_dispatch_timer = 0.0
		dispatch_next_kombi()


func dispatch_next_kombi() -> void:
	if routes.is_empty():
		return
	var bay_idx: int = _next_route_idx % routes.size()
	var route_name: String = routes[bay_idx]
	_bay_occupied[bay_idx] = not _bay_occupied[bay_idx]
	_next_route_idx += 1
	kombi_dispatched.emit(rank_id, route_name, bay_idx)
	hwindi_callout.emit(rank_id, route_name, "%s! %s! Pinda mukombi!" % [route_name, route_name])

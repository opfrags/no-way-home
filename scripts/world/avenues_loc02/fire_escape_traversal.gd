# ==============================================================================
# Project: No Way Home (Godot 4.3 Forward+, Warnings-as-Errors)
# Agent:   LOC02-A04 | Task: LOC-02 (Climbable Fire Escapes & Rooftop Tanks)
# Date:    2026-12-18
# Parent:  ZoneRoot_Avenues
# ==============================================================================
class_name FireEscapeTraversal
extends Node3D

signal climb_zone_entered(player: Node3D, is_drop_ladder: bool)
signal climb_zone_exited(player: Node3D)
signal drop_ladder_released(mission_tag: String)
signal rooftop_vantage_changed(player: Node3D, on_rooftop: bool)
signal bench_vision_toggled(active: bool)

const PLAYER_COLLISION_LAYER_MASK: int = 2
const DROP_TRAVEL_METERS: float = 2.95
const DROP_ANIM_SECONDS: float = 0.55

@export var climb_area_path: NodePath = NodePath("")
@export var drop_ladder_area_path: NodePath = NodePath("")
@export var release_area_path: NodePath = NodePath("")
@export var rooftop_vantage_area_path: NodePath = NodePath("")
@export var drop_ladder_pivot_path: NodePath = NodePath("")
@export var highlight_root_path: NodePath = NodePath("")
@export var bottom_exit_path: NodePath = NodePath("")
@export var top_exit_path: NodePath = NodePath("")
@export var cover_markers_root_path: NodePath = NodePath("")
@export var climb_min_y: float = 0.0
@export var climb_max_y: float = 12.8
@export var start_drop_ladder_deployed: bool = false

var _climb_area: Area3D = null
var _drop_ladder_area: Area3D = null
var _release_area: Area3D = null
var _rooftop_area: Area3D = null
var _drop_ladder_pivot: Node3D = null
var _highlight_root: Node3D = null
var _bottom_exit: Marker3D = null
var _top_exit: Marker3D = null
var _cover_markers: Array[Marker3D] = []
var _highlight_meshes: Array[MeshInstance3D] = []
var _players_in_release: Array[Node3D] = []
var _players_on_rooftop: Array[Node3D] = []
var _active_climber: Node3D = null
var _drop_ladder_deployed: bool = false
var _bench_vision_active: bool = false
var _highlight_material: StandardMaterial3D = null

func _ready() -> void:
	add_to_group("bench_vision_targets")
	add_to_group("avenues_fire_escapes")
	_climb_area = get_node_or_null(climb_area_path) as Area3D
	_drop_ladder_area = get_node_or_null(drop_ladder_area_path) as Area3D
	_release_area = get_node_or_null(release_area_path) as Area3D
	_rooftop_area = get_node_or_null(rooftop_vantage_area_path) as Area3D
	_drop_ladder_pivot = get_node_or_null(drop_ladder_pivot_path) as Node3D
	_highlight_root = get_node_or_null(highlight_root_path) as Node3D
	_bottom_exit = get_node_or_null(bottom_exit_path) as Marker3D
	_top_exit = get_node_or_null(top_exit_path) as Marker3D
	_cache_cover_markers()
	_cache_highlight_meshes(_highlight_root)
	_connect_areas()
	if start_drop_ladder_deployed:
		release_drop_ladder("INIT", true)

func _connect_areas() -> void:
	if _climb_area != null:
		_climb_area.body_entered.connect(_on_climb_body_entered.bind(false))
		_climb_area.body_exited.connect(_on_climb_body_exited)
	if _drop_ladder_area != null:
		_drop_ladder_area.monitoring = _drop_ladder_deployed
		_drop_ladder_area.body_entered.connect(_on_climb_body_entered.bind(true))
		_drop_ladder_area.body_exited.connect(_on_climb_body_exited)
	if _release_area != null:
		_release_area.body_entered.connect(_on_release_body_entered)
		_release_area.body_exited.connect(_on_release_body_exited)
	if _rooftop_area != null:
		_rooftop_area.body_entered.connect(_on_rooftop_body_entered)
		_rooftop_area.body_exited.connect(_on_rooftop_body_exited)

func _is_player_body(body: Node) -> bool:
	if body == null or not (body is Node3D):
		return false
	if body.is_in_group("player"):
		return true
	var col: CollisionObject3D = body as CollisionObject3D
	return col != null and (col.collision_layer & PLAYER_COLLISION_LAYER_MASK) != 0

func _on_climb_body_entered(body: Node, is_drop_ladder: bool) -> void:
	if not _is_player_body(body):
		return
	var player: Node3D = body as Node3D
	_active_climber = player
	climb_zone_entered.emit(player, is_drop_ladder)

func _on_climb_body_exited(body: Node) -> void:
	if not _is_player_body(body):
		return
	var player: Node3D = body as Node3D
	if _active_climber == player:
		_active_climber = null
	climb_zone_exited.emit(player)

func _on_release_body_entered(body: Node) -> void:
	if not _is_player_body(body):
		return
	var player: Node3D = body as Node3D
	if not _players_in_release.has(player):
		_players_in_release.append(player)

func _on_release_body_exited(body: Node) -> void:
	var player: Node3D = body as Node3D
	if player != null:
		_players_in_release.erase(player)

func _on_rooftop_body_entered(body: Node) -> void:
	if not _is_player_body(body):
		return
	var player: Node3D = body as Node3D
	if not _players_on_rooftop.has(player):
		_players_on_rooftop.append(player)
		rooftop_vantage_changed.emit(player, true)

func _on_rooftop_body_exited(body: Node) -> void:
	var player: Node3D = body as Node3D
	if player != null and _players_on_rooftop.has(player):
		_players_on_rooftop.erase(player)
		rooftop_vantage_changed.emit(player, false)

func can_release_drop_ladder(player: Node3D) -> bool:
	return (not _drop_ladder_deployed) and _players_in_release.has(player)

func release_drop_ladder(mission_tag: String = "M01", instant: bool = false) -> bool:
	if _drop_ladder_deployed:
		return false
	_drop_ladder_deployed = true
	if _drop_ladder_area != null:
		_drop_ladder_area.monitoring = true
	if _drop_ladder_pivot != null:
		var target_y: float = _drop_ladder_pivot.position.y - DROP_TRAVEL_METERS
		if instant:
			_drop_ladder_pivot.position.y = target_y
		else:
			var tween: Tween = create_tween()
			tween.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tween.tween_property(_drop_ladder_pivot, "position:y", target_y, DROP_ANIM_SECONDS)
	drop_ladder_released.emit(mission_tag)
	return true

func is_drop_ladder_deployed() -> bool:
	return _drop_ladder_deployed

func is_player_on_rooftop(player: Node3D) -> bool:
	return _players_on_rooftop.has(player)

func get_climb_bounds_y() -> Vector2:
	var min_y: float = climb_min_y if _drop_ladder_deployed else 3.2
	return Vector2(global_position.y + min_y, global_position.y + climb_max_y)

func get_exit_position(at_top: bool) -> Vector3:
	if at_top and _top_exit != null:
		return _top_exit.global_position
	if (not at_top) and _bottom_exit != null:
		return _bottom_exit.global_position
	return global_position

func get_nearest_cover_marker(from_world_pos: Vector3) -> Marker3D:
	var best: Marker3D = null
	var best_dist_sq: float = INF
	for marker: Marker3D in _cover_markers:
		var dist_sq: float = marker.global_position.distance_squared_to(from_world_pos)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best = marker
	return best

func set_bench_vision_highlight(enabled: bool, tint: Color = Color(0.22, 0.88, 0.96, 0.45)) -> void:
	_bench_vision_active = enabled
	if _highlight_meshes.is_empty():
		_cache_highlight_meshes(_highlight_root)
	if enabled and _highlight_material == null:
		_highlight_material = StandardMaterial3D.new()
		_highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_highlight_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_highlight_material.albedo_color = tint
		_highlight_material.emission_enabled = true
		_highlight_material.emission = Color(tint.r, tint.g, tint.b, 1.0)
		_highlight_material.emission_energy_multiplier = 1.6
	elif enabled and _highlight_material != null:
		_highlight_material.albedo_color = tint
	var overlay: Material = _highlight_material if enabled else null
	for mesh_inst: MeshInstance3D in _highlight_meshes:
		mesh_inst.material_overlay = overlay
	bench_vision_toggled.emit(enabled)

func _cache_cover_markers() -> void:
	_cover_markers.clear()
	var root: Node = get_node_or_null(cover_markers_root_path)
	if root == null:
		return
	for child: Node in root.get_children():
		var marker: Marker3D = child as Marker3D
		if marker != null:
			_cover_markers.append(marker)

func _cache_highlight_meshes(node: Node) -> void:
	if node == null:
		return
	var mesh_inst: MeshInstance3D = node as MeshInstance3D
	if mesh_inst != null:
		_highlight_meshes.append(mesh_inst)
	for child: Node in node.get_children():
		_cache_highlight_meshes(child)

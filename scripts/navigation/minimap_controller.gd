extends Control
class_name MinimapController
## =============================================================================
## No Way Home — MinimapController (SYS-09)
## Renders world-space scaled Harare minimap with player directional arrow,
## partner co-op blip, ZRP patrol blips, GPS corridor breadcrumbs, and active
## mission waypoint marker.
## =============================================================================

@export var player_path: NodePath
@export var partner_path: NodePath
@export var gps_router_path: NodePath

@export var world_radius_m: float = 250.0
@export var radar_padding_px: float = 8.0
@export var rotate_with_player: bool = false
@export var zrp_group_name: StringName = &"zrp_patrol"
@export var route_refresh_interval_sec: float = 0.2

@export var background_color: Color = Color(0.06, 0.08, 0.11, 0.88)
@export var border_color: Color = Color(0.85, 0.72, 0.25, 0.92)
@export var grid_color: Color = Color(0.28, 0.36, 0.44, 0.35)
@export var route_color: Color = Color(0.98, 0.78, 0.18, 0.92)
@export var player_color: Color = Color(0.95, 0.98, 1.0, 1.0)
@export var partner_color: Color = Color(0.22, 0.85, 0.95, 1.0)
@export var waypoint_color: Color = Color(1.0, 0.82, 0.14, 1.0)
@export var zrp_red_color: Color = Color(0.95, 0.2, 0.22, 1.0)
@export var zrp_blue_color: Color = Color(0.2, 0.48, 1.0, 1.0)

var player_node: Node3D = null
var partner_node: Node3D = null
var gps_router: HarareGPSRouter = null
var zrp_patrol_nodes: Array[Node3D] = []

var _route_timer: float = 0.0
var _blink_timer: float = 0.0

@onready var street_label: Label = get_node_or_null("InfoBar/StreetLabel") as Label
@onready var distance_label: Label = get_node_or_null("InfoBar/DistanceLabel") as Label
@onready var compass_label: Label = get_node_or_null("CompassLabel") as Label


func _ready() -> void:
	if not player_path.is_empty():
		player_node = get_node_or_null(player_path) as Node3D
	if not partner_path.is_empty():
		partner_node = get_node_or_null(partner_path) as Node3D
	if not gps_router_path.is_empty():
		gps_router = get_node_or_null(gps_router_path) as HarareGPSRouter
	queue_redraw()


func _process(delta: float) -> void:
	_blink_timer += delta
	_route_timer += delta
	if _route_timer >= route_refresh_interval_sec:
		_route_timer = 0.0
		if gps_router != null and gps_router.has_active_waypoint:
			gps_router.update_route(_get_player_world_pos())
		_update_hud_labels()
	queue_redraw()


func set_player(node: Node3D) -> void:
	player_node = node
	queue_redraw()


func set_partner(node: Node3D) -> void:
	partner_node = node
	queue_redraw()


func set_gps_router(router: HarareGPSRouter) -> void:
	gps_router = router
	queue_redraw()


func set_zrp_patrols(patrols: Array[Node3D]) -> void:
	zrp_patrol_nodes = patrols
	queue_redraw()


func set_waypoint_latlon(lat: float, lon: float, label: String = "") -> void:
	if gps_router != null:
		gps_router.set_waypoint_latlon(lat, lon, label)
		gps_router.update_route(_get_player_world_pos())
		_update_hud_labels()
	queue_redraw()


func set_waypoint_world(world_pos: Vector3, label: String = "") -> void:
	if gps_router != null:
		gps_router.set_waypoint_world(world_pos, label)
		gps_router.update_route(_get_player_world_pos())
		_update_hud_labels()
	queue_redraw()


func clear_waypoint() -> void:
	if gps_router != null:
		gps_router.clear_waypoint()
		_update_hud_labels()
	queue_redraw()


## Projects a 3D world position onto minimap local pixel space using world_radius_m.
func world_to_minimap(world_pos: Vector3) -> Vector2:
	var center: Vector2 = _get_radar_center()
	var radius_px: float = _get_radar_radius()
	var origin: Vector3 = _get_player_world_pos()
	var rel := Vector2(world_pos.x - origin.x, world_pos.z - origin.z)

	if rotate_with_player:
		var yaw: float = _get_player_yaw()
		rel = rel.rotated(yaw)

	var scale_px_per_m: float = radius_px / maxf(world_radius_m, 1.0)
	return center + rel * scale_px_per_m


func _draw() -> void:
	var center: Vector2 = _get_radar_center()
	var radius_px: float = _get_radar_radius()
	if radius_px <= 4.0:
		return

	# Radar disc background and world-space range rings
	draw_circle(center, radius_px, background_color)
	draw_arc(center, radius_px * 0.5, 0.0, TAU, 48, grid_color, 1.0, true)
	draw_line(center + Vector2(-radius_px, 0.0), center + Vector2(radius_px, 0.0), grid_color, 1.0)
	draw_line(center + Vector2(0.0, -radius_px), center + Vector2(0.0, radius_px), grid_color, 1.0)

	# GPS route corridor polyline and breadcrumbs
	_draw_gps_route(center, radius_px)

	# ZRP patrol blips
	_draw_zrp_patrols(center, radius_px)

	# Co-op partner blip
	_draw_partner_blip(center, radius_px)

	# Active mission waypoint marker
	_draw_waypoint_marker(center, radius_px)

	# Player directional arrow at center
	_draw_player_arrow(center)

	# Outer rim border
	draw_arc(center, radius_px, 0.0, TAU, 64, border_color, 2.0, true)


func _draw_gps_route(center: Vector2, radius_px: float) -> void:
	if gps_router == null or not gps_router.has_active_waypoint:
		return
	var route_points: PackedVector3Array = gps_router.current_route_points
	if route_points.size() < 2:
		return

	var screen_pts := PackedVector2Array()
	for wp in route_points:
		var projected: Vector2 = world_to_minimap(wp)
		screen_pts.append(_clamp_to_radar(projected, center, radius_px - 4.0))

	draw_polyline(screen_pts, route_color, 2.5, true)

	for crumb in gps_router.current_breadcrumbs:
		var pos: Vector3 = crumb.get("position", Vector3.ZERO)
		var projected: Vector2 = world_to_minimap(pos)
		if projected.distance_to(center) <= radius_px - 4.0:
			draw_circle(projected, 2.5, route_color)


func _draw_zrp_patrols(center: Vector2, radius_px: float) -> void:
	var patrols: Array[Node3D] = _collect_zrp_patrols()
	var flash_red: bool = int(floor(_blink_timer * 4.0)) % 2 == 0
	var blip_color: Color = zrp_red_color if flash_red else zrp_blue_color
	var ring_color: Color = zrp_blue_color if flash_red else zrp_red_color

	for patrol in patrols:
		if not is_instance_valid(patrol):
			continue
		var projected: Vector2 = world_to_minimap(patrol.global_position)
		if projected.distance_to(center) > radius_px - 4.0:
			continue
		draw_circle(projected, 5.0, ring_color)
		draw_circle(projected, 3.2, blip_color)


func _draw_partner_blip(center: Vector2, radius_px: float) -> void:
	if partner_node == null or not is_instance_valid(partner_node):
		return
	var projected: Vector2 = world_to_minimap(partner_node.global_position)
	var clamped: Vector2 = _clamp_to_radar(projected, center, radius_px - 6.0)
	draw_circle(clamped, 5.5, Color(0.05, 0.1, 0.14, 0.95))
	draw_circle(clamped, 4.0, partner_color)


func _draw_waypoint_marker(center: Vector2, radius_px: float) -> void:
	if gps_router == null or not gps_router.has_active_waypoint:
		return
	var projected: Vector2 = world_to_minimap(gps_router.active_waypoint_world)
	var clamped: Vector2 = _clamp_to_radar(projected, center, radius_px - 6.0)
	var diamond := PackedVector2Array([
		clamped + Vector2(0.0, -7.0),
		clamped + Vector2(6.0, 0.0),
		clamped + Vector2(0.0, 7.0),
		clamped + Vector2(-6.0, 0.0),
	])
	draw_colored_polygon(diamond, waypoint_color)
	draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color(0.1, 0.08, 0.02, 1.0), 1.5, true)


func _draw_player_arrow(center: Vector2) -> void:
	var heading_angle: float = 0.0 if rotate_with_player else -_get_player_yaw()
	var raw_pts := PackedVector2Array([
		Vector2(0.0, -9.0),
		Vector2(6.5, 7.5),
		Vector2(0.0, 3.5),
		Vector2(-6.5, 7.5),
	])
	var rotated := PackedVector2Array()
	for p in raw_pts:
		rotated.append(center + p.rotated(heading_angle))
	draw_colored_polygon(rotated, player_color)
	draw_polyline(PackedVector2Array([rotated[0], rotated[1], rotated[2], rotated[3], rotated[0]]), Color(0.05, 0.08, 0.12, 1.0), 1.5, true)


func _collect_zrp_patrols() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for p in zrp_patrol_nodes:
		if is_instance_valid(p):
			result.append(p)
	if is_inside_tree() and zrp_group_name != &"":
		for n in get_tree().get_nodes_in_group(zrp_group_name):
			var n3d := n as Node3D
			if n3d != null and is_instance_valid(n3d) and not result.has(n3d):
				result.append(n3d)
	return result


func _get_player_world_pos() -> Vector3:
	if player_node != null and is_instance_valid(player_node):
		return player_node.global_position
	return Vector3.ZERO


func _get_player_yaw() -> float:
	if player_node != null and is_instance_valid(player_node):
		return player_node.global_rotation.y
	return 0.0


func _get_radar_radius() -> float:
	var usable_height: float = maxf(size.y - 44.0, 40.0)
	return maxf(minf(size.x, usable_height) * 0.5 - radar_padding_px, 16.0)


func _get_radar_center() -> Vector2:
	var radius_px: float = _get_radar_radius()
	return Vector2(size.x * 0.5, radius_px + radar_padding_px)


func _clamp_to_radar(pt: Vector2, center: Vector2, max_radius: float) -> Vector2:
	var offset: Vector2 = pt - center
	var dist: float = offset.length()
	if dist > max_radius and dist > 0.001:
		return center + offset * (max_radius / dist)
	return pt


func _update_hud_labels() -> void:
	if compass_label != null:
		if not rotate_with_player or gps_router == null:
			compass_label.text = "N"
		else:
			compass_label.text = gps_router.bearing_to_cardinal(fposmod(rad_to_deg(-_get_player_yaw()), 360.0))

	if gps_router == null or not gps_router.has_active_waypoint:
		if street_label != null:
			street_label.text = "HARARE GPS: STANDBY"
		if distance_label != null:
			distance_label.text = "-- m"
		return

	if street_label != null:
		street_label.text = gps_router.get_next_instruction()
	if distance_label != null:
		var dist_m: float = gps_router.current_distance_m
		var cardinal: String = gps_router.bearing_to_cardinal(gps_router.current_bearing_deg)
		var dist_text: String = ("%.1f km" % (dist_m / 1000.0)) if dist_m >= 1000.0 else ("%d m" % int(round(dist_m)))
		distance_label.text = "%s • %s (%d°)" % [dist_text, cardinal, int(round(gps_router.current_bearing_deg))]

extends Node3D
class_name HarareZoneStreamer
## HarareZoneStreamer — Distance-based Harare district streaming & LOD coordinator
## engineered for both solo play (with character switching) and asymmetric 2-player local co-op.
##
## How It Works:
##   - Register every Harare district root (Central Harare, Highlands Park, Ridgeway,
##     Mbare, Westgate, Borrowdale) as entries in `zones`.
##   - Every `poll_interval_sec`, measures the closest distance from ANY active player
##     (Player 1 Munashe/Jeremy OR Player 2 Tariro) to each zone center.
##   - Uses hysteresis (`unload_radius > load_radius`) so walking near a suburb boundary
##     (e.g., Highlands Park <-> Ridgeway) never causes rapid load/unload thrashing.
##
## Extending for Future Agents:
##   - Add your player nodes to the `"players"` group so this streamer tracks them automatically.
##   - For heavy zones (like Central Harare's 36 sectors), split sectors into sub-zones
##     with smaller load/unload radii and register them here.

signal zone_loaded(zone_id: String)
signal zone_unloaded(zone_id: String)

## Dictionary array describing each streamable Harare district:
## { "id": "highlands_park", "scene_path": "res://scenes/zones/highlands_park/main.tscn",
##   "center": Vector3(0, 0, 0), "load_radius": 650.0, "unload_radius": 800.0 }
@export var zones: Array[Dictionary] = []
## How frequently (in seconds) to re-evaluate player distances to zone centers.
@export_range(0.1, 2.0, 0.05) var poll_interval_sec: float = 0.5
## Parent node under which loaded district scenes are instanced (defaults to self).
@export var world_container: Node3D

var _loaded_instances: Dictionary = {} # zone_id -> Node3D
var _pending_paths: Dictionary = {} # zone_id -> scene_path currently loading in background
var _timer: float = 0.0

func _ready() -> void:
	if world_container == null:
		world_container = self

func _process(delta: float) -> void:
	_poll_threaded_loads()
	_timer += delta
	if _timer < poll_interval_sec:
		return
	_timer = 0.0
	_evaluate_zones()

func _evaluate_zones() -> void:
	var players := get_tree().get_nodes_in_group("players")
	if players.is_empty():
		return

	for zone_cfg in zones:
		var zone_id: String = str(zone_cfg.get("id", ""))
		var scene_path: String = str(zone_cfg.get("scene_path", ""))
		var center: Vector3 = zone_cfg.get("center", Vector3.ZERO)
		var load_r: float = float(zone_cfg.get("load_radius", 650.0))
		var unload_r: float = float(zone_cfg.get("unload_radius", 800.0))
		if zone_id == "" or scene_path == "":
			continue

		# Co-op safe: keep a zone loaded if EITHER Player 1 or Player 2 is within range.
		var min_dist := INF
		for p in players:
			if p is Node3D:
				var d := (p as Node3D).global_position.distance_to(center)
				if d < min_dist:
					min_dist = d

		var is_loaded := _loaded_instances.has(zone_id)
		var is_loading := _pending_paths.has(zone_id)

		if not is_loaded and not is_loading and min_dist <= load_r:
			if ResourceLoader.exists(scene_path):
				var err := ResourceLoader.load_threaded_request(scene_path)
				if err == OK:
					_pending_paths[zone_id] = scene_path
		elif is_loaded and min_dist >= unload_r:
			var inst: Node = _loaded_instances[zone_id]
			if is_instance_valid(inst):
				inst.queue_free()
			_loaded_instances.erase(zone_id)
			zone_unloaded.emit(zone_id)

func _poll_threaded_loads() -> void:
	var completed: Array[String] = []
	for zone_id in _pending_paths.keys():
		var path: String = _pending_paths[zone_id]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed := ResourceLoader.load_threaded_get(path) as PackedScene
			if packed:
				var inst := packed.instantiate()
				world_container.add_child(inst)
				_loaded_instances[zone_id] = inst
				zone_loaded.emit(zone_id)
			completed.append(zone_id)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			completed.append(zone_id)

	for zone_id in completed:
		_pending_paths.erase(zone_id)

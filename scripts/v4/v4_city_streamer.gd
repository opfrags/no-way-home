class_name V4CityStreamer
extends Node3D
## Greater Harare V4 33-District Dynamic City Streamer (MAP-40).
##
## Manages ALL 33 Greater Harare districts (the 22 existing OSM zones + the 11
## new MAP-66..MAP-76 districts), streaming nearby districts within radius around
## the player (with hysteresis and per-frame load budgeting for smooth laptop FPS)
## and immediately preloading destination districts on Q teleport.
##
## Delegates zero-blockout buildings to V4HarareArchitecture (with a multi-part
## Harare architectural PBR fallback when the external module is absent) and
## terrain-draped roads to V4DrapedRoads. Eliminates doubled colliders and seam
## gaps across district boundaries via global spatial-hash ownership tracking.

signal district_loaded(district_id: String, display_name: String)
signal district_unloaded(district_id: String)
signal player_district_changed(district_id: String, display_name: String)

const DrapedRoads = preload("v4_draped_roads.gd")

const ORIGIN_LAT: float = -17.8292
const ORIGIN_LON: float = 31.0522
const M_PER_DEG_LAT: float = 110574.0

const BUILDING_DEDUP_CELL_M: float = 5.0
const MAX_BUILDINGS_PER_DISTRICT: int = 380
const BUILDING_FOUNDATION_SINK_M: float = 1.6

const ARCH_SCRIPT_CANDIDATES: PackedStringArray = [
	"res://scripts/v4/v4_harare_architecture.gd",
	"res://scripts/world/v4_harare_architecture.gd",
	"res://v4_full_game/05_architecture_pbr/v4_harare_architecture.gd",
	"res://v4_full_game/06_architecture/v4_harare_architecture.gd",
]

const OSM_DIR_CANDIDATES: PackedStringArray = [
	"res://data/osm/",
	"res://data/osm/v4/",
	"res://v4_full_game/01_osm_north/",
	"res://v4_full_game/02_osm_west_south/",
	"res://v4_full_game/03_osm_outer/",
	"res://v4_full_game/04_missing_11_districts/",
]

## Complete 33-District Greater Harare Registry:
## 22 existing OSM zones + 11 new MAP-66..MAP-76 districts.
const DISTRICTS_33: Array[Dictionary] = [
	# --- 22 Existing Greater Harare OSM Zones ---
	{"id": "cbd_core", "name": "Harare CBD Core", "lat": -17.8292, "lon": 31.0522, "archetype": "cbd", "radius": 1150.0, "priority": 100},
	{"id": "cbd_frontages", "name": "CBD Civic & Frontages", "lat": -17.8265, "lon": 31.0495, "archetype": "cbd", "radius": 1050.0, "priority": 98},
	{"id": "eastgate_fourth", "name": "Eastgate & Fourth Street", "lat": -17.8315, "lon": 31.0565, "archetype": "cbd", "radius": 1050.0, "priority": 96},
	{"id": "eastlea_milton_park", "name": "Eastlea & Milton Park", "lat": -17.8220, "lon": 31.0740, "archetype": "suburban", "radius": 1600.0, "priority": 85},
	{"id": "avondale_mount_pleasant", "name": "Avondale & Mount Pleasant", "lat": -17.7930, "lon": 31.0430, "archetype": "suburban_leafy", "radius": 2100.0, "priority": 88},
	{"id": "belvedere_warren_park", "name": "Belvedere & Warren Park", "lat": -17.8300, "lon": 31.0105, "archetype": "suburban", "radius": 2000.0, "priority": 82},
	{"id": "mbare", "name": "Mbare & Mbare Musika", "lat": -17.8590, "lon": 31.0375, "archetype": "high_density", "radius": 1750.0, "priority": 92},
	{"id": "southerton_workington", "name": "Southerton & Workington", "lat": -17.8660, "lon": 31.0220, "archetype": "industrial", "radius": 1950.0, "priority": 80},
	{"id": "highlands_park", "name": "Highlands", "lat": -17.7990, "lon": 31.0900, "archetype": "suburban_leafy", "radius": 1850.0, "priority": 84},
	{"id": "ridgeway", "name": "Ridgeway", "lat": -17.7992, "lon": 31.1062, "archetype": "suburban_leafy", "radius": 1550.0, "priority": 78},
	{"id": "greendale_msasa", "name": "Greendale & Msasa", "lat": -17.8240, "lon": 31.1175, "archetype": "industrial", "radius": 2200.0, "priority": 80},
	{"id": "borrowdale", "name": "Borrowdale Village", "lat": -17.7595, "lon": 31.0905, "archetype": "suburban_leafy", "radius": 2300.0, "priority": 86},
	{"id": "vainona_pomona", "name": "Vainona & Pomona", "lat": -17.7480, "lon": 31.0680, "archetype": "suburban_leafy", "radius": 1900.0, "priority": 78},
	{"id": "chisipite_glen_lorne", "name": "Chisipite & Glen Lorne", "lat": -17.7785, "lon": 31.1315, "archetype": "suburban_leafy", "radius": 2400.0, "priority": 76},
	{"id": "mabelreign_marlborough", "name": "Mabelreign & Marlborough", "lat": -17.7785, "lon": 31.0085, "archetype": "suburban", "radius": 2100.0, "priority": 78},
	{"id": "westgate", "name": "Westgate", "lat": -17.7660, "lon": 30.9740, "archetype": "commercial", "radius": 1950.0, "priority": 80},
	{"id": "hatfield_cranborne", "name": "Hatfield & Cranborne", "lat": -17.8670, "lon": 31.0850, "archetype": "suburban", "radius": 2100.0, "priority": 79},
	{"id": "waterfalls_airport_road", "name": "Waterfalls & Airport Road", "lat": -17.9085, "lon": 31.0625, "archetype": "corridor", "radius": 2600.0, "priority": 82},
	{"id": "highfield_glen_norah", "name": "Highfield & Glen Norah", "lat": -17.9000, "lon": 30.9970, "archetype": "high_density", "radius": 2400.0, "priority": 78},
	{"id": "kuwadzana_dzivarasekwa", "name": "Kuwadzana & Dzivarasekwa", "lat": -17.8215, "lon": 30.9485, "archetype": "high_density", "radius": 2500.0, "priority": 74},
	{"id": "budiriro_glen_view", "name": "Budiriro & Glen View", "lat": -17.9050, "lon": 30.9465, "archetype": "high_density", "radius": 2500.0, "priority": 74},
	{"id": "mabvuku_tafara_epworth", "name": "Mabvuku, Tafara & Epworth", "lat": -17.8685, "lon": 31.1750, "archetype": "high_density", "radius": 2800.0, "priority": 72},

	# --- 11 New Greater Harare Districts (MAP-66 through MAP-76) ---
	{"id": "chitungwiza_corridor", "name": "Chitungwiza Corridor (Seke Rd)", "lat": -17.9650, "lon": 31.0750, "archetype": "corridor", "radius": 3000.0, "priority": 76, "ticket": "MAP-66"},
	{"id": "borrowdale_brooke", "name": "Borrowdale Brooke", "lat": -17.7350, "lon": 31.1250, "archetype": "suburban_leafy", "radius": 2100.0, "priority": 75, "ticket": "MAP-67"},
	{"id": "greystone_park", "name": "Greystone Park", "lat": -17.7520, "lon": 31.1160, "archetype": "suburban_leafy", "radius": 1850.0, "priority": 74, "ticket": "MAP-68"},
	{"id": "sunningdale", "name": "Sunningdale", "lat": -17.8620, "lon": 31.0550, "archetype": "high_density", "radius": 1450.0, "priority": 77, "ticket": "MAP-69"},
	{"id": "arcadia", "name": "Arcadia", "lat": -17.8485, "lon": 31.0620, "archetype": "suburban", "radius": 1400.0, "priority": 79, "ticket": "MAP-70"},
	{"id": "rugare", "name": "Rugare", "lat": -17.8620, "lon": 31.0030, "archetype": "high_density", "radius": 1500.0, "priority": 76, "ticket": "MAP-71"},
	{"id": "kambuzuma", "name": "Kambuzuma", "lat": -17.8560, "lon": 30.9850, "archetype": "high_density", "radius": 1750.0, "priority": 75, "ticket": "MAP-72"},
	{"id": "mufakose", "name": "Mufakose", "lat": -17.8660, "lon": 30.9460, "archetype": "high_density", "radius": 1950.0, "priority": 74, "ticket": "MAP-73"},
	{"id": "bluff_hill", "name": "Bluff Hill", "lat": -17.7720, "lon": 30.9860, "archetype": "suburban", "radius": 1750.0, "priority": 76, "ticket": "MAP-74"},
	{"id": "gunhill", "name": "Gunhill", "lat": -17.7860, "lon": 31.0660, "archetype": "suburban_leafy", "radius": 1450.0, "priority": 81, "ticket": "MAP-75"},
	{"id": "mount_hampden", "name": "Mount Hampden (New Parliament)", "lat": -17.7400, "lon": 30.9350, "archetype": "civic_new", "radius": 2600.0, "priority": 84, "ticket": "MAP-76"},
]

@export var load_radius_m: float = 2600.0
@export var unload_radius_m: float = 3500.0
@export var max_loaded_districts: int = 7
@export var stream_check_interval_s: float = 0.45
@export var max_districts_per_tick: int = 1
@export var build_road_colliders: bool = false
@export var enable_procedural_fallback_buildings: bool = true

var player_node: Node3D = null
var ground_height_fn: Callable = Callable()
var active_district_id: String = "cbd_core"
var active_district_name: String = "Harare CBD Core"

var _district_by_id: Dictionary = {}
var _district_world_xz: Dictionary = {}
var _loaded_districts: Dictionary = {} # id -> { node, building_keys, road_keys, int_keys, last_touched }
var _pinned_districts: Dictionary = {}

# Global spatial-hash registries prevent doubled colliders & overlapping meshes across seams.
var _claimed_building_keys: Dictionary = {}
var _claimed_road_segments: Dictionary = {}
var _claimed_intersections: Dictionary = {}

var _arch_script: Script = null
var _arch_instance: Variant = null
var _stream_timer: float = 0.0
var _initialized: bool = false

# Cached fallback PBR materials (zero flat untextured blockouts).
var _fallback_mats: Dictionary = {}


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	for entry: Dictionary in DISTRICTS_33:
		var did: String = str(entry["id"])
		_district_by_id[did] = entry
		_district_world_xz[did] = latlon_to_world_xz(float(entry["lat"]), float(entry["lon"]))
	_discover_architecture_module()


func _process(delta: float) -> void:
	if not is_instance_valid(player_node):
		return
	_stream_timer += delta
	if _stream_timer < stream_check_interval_s:
		return
	_stream_timer = 0.0
	update_streaming_for_position(Vector2(player_node.global_position.x, player_node.global_position.z))


## Binds the player and terrain height sampler, then immediately preloads the
## starting district (and nearby CBD core).
func setup(player: Node3D, height_callable: Callable) -> void:
	_ensure_initialized()
	player_node = player
	ground_height_fn = height_callable
	if is_instance_valid(player_node):
		preload_at_world_pos(Vector2(player_node.global_position.x, player_node.global_position.z))


static func m_per_deg_lon() -> float:
	return 111320.0 * cos(deg_to_rad(ORIGIN_LAT))


static func latlon_to_world_xz(lat: float, lon: float) -> Vector2:
	return Vector2(
		(lon - ORIGIN_LON) * m_per_deg_lon(),
		-(lat - ORIGIN_LAT) * M_PER_DEG_LAT
	)


## Returns all 33 districts enriched with precomputed world XZ coordinates
## (ideal for the 33-District Q/Escape Teleport Map).
func get_all_districts() -> Array[Dictionary]:
	_ensure_initialized()
	var out: Array[Dictionary] = []
	for entry: Dictionary in DISTRICTS_33:
		var copy: Dictionary = entry.duplicate(true)
		var did: String = str(entry["id"])
		var xz: Vector2 = _district_world_xz.get(did, Vector2.ZERO) as Vector2
		copy["world_xz"] = xz
		copy["x"] = xz.x
		copy["z"] = xz.y
		copy["loaded"] = _loaded_districts.has(did)
		out.append(copy)
	return out


func get_district_count() -> int:
	return DISTRICTS_33.size()


func get_loaded_district_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for k: Variant in _loaded_districts.keys():
		ids.append(str(k))
	return ids


func get_district_info(district_id: String) -> Dictionary:
	_ensure_initialized()
	if not _district_by_id.has(district_id):
		return {}
	var copy: Dictionary = (_district_by_id[district_id] as Dictionary).duplicate(true)
	var xz: Vector2 = _district_world_xz.get(district_id, Vector2.ZERO) as Vector2
	copy["world_xz"] = xz
	copy["x"] = xz.x
	copy["z"] = xz.y
	return copy


func get_nearest_district_id(world_xz: Vector2) -> String:
	_ensure_initialized()
	var best_id: String = "cbd_core"
	var best_d2: float = INF
	for entry: Dictionary in DISTRICTS_33:
		var did: String = str(entry["id"])
		var center: Vector2 = _district_world_xz[did] as Vector2
		var d2: float = world_xz.distance_squared_to(center)
		if d2 < best_d2:
			best_d2 = d2
			best_id = did
	return best_id


## Immediately preloads a specific district (called on Q teleport before placing
## the player) and trims excess far districts to keep laptop FPS smooth.
func preload_district(district_id: String) -> bool:
	_ensure_initialized()
	if not _district_by_id.has(district_id):
		return false
	var ok: bool = _load_district(district_id)
	var center: Vector2 = _district_world_xz[district_id] as Vector2
	_update_active_district(district_id)
	_evict_far_districts(center, district_id)
	return ok


## Immediately preloads the district containing world_xz (and any adjacent
## overlapping district within 950m, e.g. CBD Core + Eastgate/Frontages).
func preload_at_world_pos(world_xz: Vector2) -> String:
	_ensure_initialized()
	var nearest_id: String = get_nearest_district_id(world_xz)
	_load_district(nearest_id)

	# Preload immediate close overlap (e.g. CBD trio) so no seam gap is visible on arrival.
	for entry: Dictionary in DISTRICTS_33:
		var did: String = str(entry["id"])
		if did == nearest_id:
			continue
		var center: Vector2 = _district_world_xz[did] as Vector2
		if world_xz.distance_to(center) <= 950.0:
			_load_district(did)

	_update_active_district(nearest_id)
	_evict_far_districts(world_xz, nearest_id)
	return nearest_id


## Periodic streaming tick: loads up to max_districts_per_tick nearby districts
## within load_radius_m and unloads districts beyond unload_radius_m.
func update_streaming_for_position(world_xz: Vector2) -> void:
	_ensure_initialized()
	var nearest_id: String = get_nearest_district_id(world_xz)
	_update_active_district(nearest_id)

	# 1. Unload far districts beyond hysteresis unload_radius_m.
	var to_unload: Array[String] = []
	for did_var: Variant in _loaded_districts.keys():
		var did: String = str(did_var)
		if _pinned_districts.has(did) or did == nearest_id:
			continue
		var entry: Dictionary = _district_by_id[did] as Dictionary
		var center: Vector2 = _district_world_xz[did] as Vector2
		var effective_unload: float = maxf(unload_radius_m, float(entry.get("radius", 1600.0)) + 1400.0)
		if world_xz.distance_to(center) > effective_unload:
			to_unload.append(did)

	for did: String in to_unload:
		unload_district(did)

	# 2. Collect candidate districts inside load_radius_m, sorted nearest-first.
	var candidates: Array[Dictionary] = []
	for entry: Dictionary in DISTRICTS_33:
		var did: String = str(entry["id"])
		if _loaded_districts.has(did):
			continue
		var center: Vector2 = _district_world_xz[did] as Vector2
		var dist: float = world_xz.distance_to(center)
		var effective_load: float = maxf(load_radius_m, float(entry.get("radius", 1600.0)) + 650.0)
		if dist <= effective_load:
			candidates.append({"id": did, "dist": dist})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) < float(b["dist"])
	)

	var loaded_this_tick: int = 0
	for cand: Dictionary in candidates:
		if loaded_this_tick >= max_districts_per_tick:
			break
		if _loaded_districts.size() >= max_loaded_districts:
			_evict_far_districts(world_xz, nearest_id)
			if _loaded_districts.size() >= max_loaded_districts:
				break
		if _load_district(str(cand["id"])):
			loaded_this_tick += 1


func unload_district(district_id: String) -> void:
	if not _loaded_districts.has(district_id):
		return
	var rec: Dictionary = _loaded_districts[district_id] as Dictionary
	var node: Node = rec.get("node", null) as Node
	if is_instance_valid(node):
		node.queue_free()

	# Release all spatial-hash claims owned by this district.
	for k: String in (rec.get("building_keys", PackedStringArray()) as PackedStringArray):
		if _claimed_building_keys.get(k, "") == district_id:
			_claimed_building_keys.erase(k)
	for k: String in (rec.get("road_keys", PackedStringArray()) as PackedStringArray):
		if _claimed_road_segments.get(k, "") == district_id:
			_claimed_road_segments.erase(k)
	for k: String in (rec.get("int_keys", PackedStringArray()) as PackedStringArray):
		if _claimed_intersections.get(k, "") == district_id:
			_claimed_intersections.erase(k)

	_loaded_districts.erase(district_id)
	district_unloaded.emit(district_id)


func _evict_far_districts(focus_xz: Vector2, keep_id: String) -> void:
	while _loaded_districts.size() > max_loaded_districts:
		var farthest_id: String = ""
		var farthest_d2: float = -1.0
		for did_var: Variant in _loaded_districts.keys():
			var did: String = str(did_var)
			if did == keep_id or _pinned_districts.has(did):
				continue
			var center: Vector2 = _district_world_xz[did] as Vector2
			var d2: float = focus_xz.distance_squared_to(center)
			if d2 > farthest_d2:
				farthest_d2 = d2
				farthest_id = did
		if farthest_id.is_empty():
			break
		unload_district(farthest_id)


func _update_active_district(district_id: String) -> void:
	if not _district_by_id.has(district_id):
		return
	var entry: Dictionary = _district_by_id[district_id] as Dictionary
	var dname: String = str(entry.get("name", district_id))
	if district_id != active_district_id or dname != active_district_name:
		active_district_id = district_id
		active_district_name = dname
		player_district_changed.emit(active_district_id, active_district_name)


func _load_district(district_id: String) -> bool:
	if _loaded_districts.has(district_id):
		return true
	if not _district_by_id.has(district_id):
		return false

	var entry: Dictionary = _district_by_id[district_id] as Dictionary
	var archetype: String = str(entry.get("archetype", "suburban"))
	var dname: String = str(entry.get("name", district_id))

	var district_root := Node3D.new()
	district_root.name = "District_%s" % district_id
	add_child(district_root)

	var osm_path: String = _resolve_osm_json_path(district_id)
	var roads_arr: Array = []
	var buildings_arr: Array = []

	if not osm_path.is_empty():
		var raw_text: String = FileAccess.get_file_as_string(osm_path)
		var parsed: Variant = JSON.parse_string(raw_text)
		if parsed is Dictionary:
			var pdict: Dictionary = parsed as Dictionary
			if pdict.get("roads", []) is Array:
				roads_arr = pdict["roads"] as Array
			if pdict.get("buildings", []) is Array:
				buildings_arr = pdict["buildings"] as Array

	# 1. Build terrain-draped roads (+0.07m above get_ground_height) with seam dedup.
	var road_res: Dictionary = DrapedRoads.build_roads_for_district(
		district_id,
		roads_arr,
		ground_height_fn,
		archetype,
		_claimed_road_segments,
		_claimed_intersections,
		build_road_colliders
	)
	var road_node: Node3D = road_res.get("node", null) as Node3D
	if is_instance_valid(road_node):
		district_root.add_child(road_node)

	# 2. Build zero-blockout buildings via V4HarareArchitecture (or PBR architectural fallback).
	var claimed_bldg_keys := PackedStringArray()
	var bldg_node: Node3D = _build_district_buildings(
		district_id, archetype, buildings_arr, claimed_bldg_keys
	)
	if is_instance_valid(bldg_node):
		district_root.add_child(bldg_node)

	_loaded_districts[district_id] = {
		"node": district_root,
		"building_keys": claimed_bldg_keys,
		"road_keys": road_res.get("claimed_segments", PackedStringArray()),
		"int_keys": road_res.get("claimed_intersections", PackedStringArray()),
		"osm_path": osm_path,
	}

	district_loaded.emit(district_id, dname)
	return true


func _resolve_osm_json_path(district_id: String) -> String:
	for dir_path: String in OSM_DIR_CANDIDATES:
		var candidate: String = "%s%s.json" % [dir_path, district_id]
		if FileAccess.file_exists(candidate):
			return candidate
	return ""


# ---------------------------------------------------------------------------
# V4HarareArchitecture Integration + Zero-Blockout Harare PBR Fallback
# ---------------------------------------------------------------------------

func _discover_architecture_module() -> void:
	for path: String in ARCH_SCRIPT_CANDIDATES:
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Script:
				_arch_script = res as Script
				_arch_instance = _arch_script.new()
				return


func _build_district_buildings(
	district_id: String,
	archetype: String,
	buildings_arr: Array,
	out_claimed_keys: PackedStringArray
) -> Node3D:
	var root := Node3D.new()
	root.name = "Buildings_%s" % district_id

	if buildings_arr.is_empty():
		return root

	# Filter buildings through the global cross-district spatial-hash registry
	# so overlapping district JSONs NEVER produce doubled meshes or colliders.
	var unique_buildings: Array[Dictionary] = []
	for b_var: Variant in buildings_arr:
		if unique_buildings.size() >= MAX_BUILDINGS_PER_DISTRICT:
			break
		if not (b_var is Dictionary):
			continue
		var b: Dictionary = b_var as Dictionary
		var pts: Variant = b.get("pts", [])
		if not (pts is Array) or (pts as Array).size() < 3:
			continue
		var centroid: Vector2 = _polygon_world_centroid(pts as Array)
		var bkey: String = "%d_%d" % [
			int(round(centroid.x / BUILDING_DEDUP_CELL_M)),
			int(round(centroid.y / BUILDING_DEDUP_CELL_M)),
		]
		if _claimed_building_keys.has(bkey):
			continue
		_claimed_building_keys[bkey] = district_id
		out_claimed_keys.append(bkey)
		unique_buildings.append(b)

	if unique_buildings.is_empty():
		return root

	# Preferred path: delegate to V4HarareArchitecture if loaded.
	if _arch_instance != null:
		if _arch_instance.has_method("build_district_buildings"):
			var res: Variant = _arch_instance.call(
				"build_district_buildings", root, unique_buildings, district_id, ground_height_fn, {"archetype": archetype}
			)
			if res is Node3D:
				root.add_child(res as Node3D)
			return root
		elif _arch_instance.has_method("build_buildings_for_district"):
			var res2: Variant = _arch_instance.call(
				"build_buildings_for_district", district_id, unique_buildings, ground_height_fn, archetype
			)
			if res2 is Node3D:
				root.add_child(res2 as Node3D)
				return root

	if not enable_procedural_fallback_buildings:
		return root

	# Zero-blockout multi-part Harare architectural fallback:
	# plinth foundation + PBR stucco/brick/glass walls + window fascia bands + pitched/parapet roof.
	_build_architectural_fallback_batch(root, archetype, unique_buildings)
	return root


func _build_architectural_fallback_batch(
	parent: Node3D,
	archetype: String,
	buildings: Array[Dictionary]
) -> void:
	var st_walls := SurfaceTool.new()
	st_walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_plinth := SurfaceTool.new()
	st_plinth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_windows := SurfaceTool.new()
	st_windows.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_roof := SurfaceTool.new()
	st_roof.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_body := StaticBody3D.new()
	col_body.name = "BuildingsCollider"
	var has_geom: bool = false

	var is_cbd: bool = (archetype == "cbd" or archetype == "commercial" or archetype == "civic_new")

	for b: Dictionary in buildings:
		var raw_pts: Array = b["pts"] as Array
		var poly := PackedVector2Array()
		for pt_var: Variant in raw_pts:
			if pt_var is Array and (pt_var as Array).size() >= 2:
				var p: Vector2 = latlon_to_world_xz(float((pt_var as Array)[0]), float((pt_var as Array)[1]))
				poly.append(p)
		if poly.size() < 3:
			continue

		# Compute oriented bounding footprint & minimum terrain elevation so plinth never floats.
		var min_x: float = INF
		var max_x: float = -INF
		var min_z: float = INF
		var max_z: float = -INF
		var min_gy: float = INF
		var max_gy: float = -INF
		for p: Vector2 in poly:
			min_x = minf(min_x, p.x)
			max_x = maxf(max_x, p.x)
			min_z = minf(min_z, p.y)
			max_z = maxf(max_z, p.y)
			var gy: float = _sample_ground(p.x, p.y)
			min_gy = minf(min_gy, gy)
			max_gy = maxf(max_gy, gy)

		var size_x: float = clampf(max_x - min_x, 4.0, 75.0)
		var size_z: float = clampf(max_z - min_z, 4.0, 75.0)
		var cx: float = (min_x + max_x) * 0.5
		var cz: float = (min_z + max_z) * 0.5
		var levels: int = _parse_levels(b.get("levels", 0), archetype)
		var wall_h: float = float(levels) * 3.35
		var base_y: float = max_gy
		var plinth_bottom: float = min_gy - BUILDING_FOUNDATION_SINK_M

		# 1. Foundation plinth (tucks cleanly into sloping Harare terrain).
		_append_box(st_plinth, Vector3(cx, (plinth_bottom + base_y + 0.45) * 0.5, cz), Vector3(size_x + 0.3, (base_y + 0.45) - plinth_bottom, size_z + 0.3))

		# 2. Main structural facade mass.
		var facade_base: float = base_y + 0.45
		_append_box(st_walls, Vector3(cx, facade_base + wall_h * 0.5, cz), Vector3(size_x, wall_h, size_z))

		# 3. Horizontal glazed window bands per floor (gives architectural rhythm).
		for fl: int in range(mini(levels, 12)):
			var wy: float = facade_base + float(fl) * 3.35 + 1.85
			_append_box(st_windows, Vector3(cx, wy, cz), Vector3(size_x + 0.08, 1.25, size_z + 0.08))

		# 4. Roof: parapet cornice + rooftop plant on CBD/civic, or pitched hipped overhang on suburbs.
		var roof_y: float = facade_base + wall_h
		if is_cbd or levels >= 4:
			_append_box(st_roof, Vector3(cx, roof_y + 0.35, cz), Vector3(size_x + 0.45, 0.7, size_z + 0.45))
			if size_x > 10.0 and size_z > 10.0:
				_append_box(st_plinth, Vector3(cx, roof_y + 1.45, cz), Vector3(size_x * 0.38, 1.5, size_z * 0.38))
		else:
			_append_pitched_roof(st_roof, Vector3(cx, roof_y, cz), size_x + 0.9, size_z + 0.9, clampf(minf(size_x, size_z) * 0.22, 1.1, 3.2))

		# Single clean BoxShape3D collider per building (fast physics, zero doubled colliders).
		var total_h: float = (roof_y + 0.7) - plinth_bottom
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size_x, total_h, size_z)
		col.shape = box
		col.position = Vector3(cx, plinth_bottom + total_h * 0.5, cz)
		col_body.add_child(col)
		has_geom = true

	if not has_geom:
		col_body.queue_free()
		return

	_commit_mesh_child(parent, "WallsBatch", st_walls, _get_fallback_material("wall_" + archetype))
	_commit_mesh_child(parent, "PlinthBatch", st_plinth, _get_fallback_material("plinth"))
	_commit_mesh_child(parent, "WindowsBatch", st_windows, _get_fallback_material("glass"))
	_commit_mesh_child(parent, "RoofBatch", st_roof, _get_fallback_material("roof_" + archetype))
	parent.add_child(col_body)


func _commit_mesh_child(parent: Node3D, node_name: String, st: SurfaceTool, mat: StandardMaterial3D) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)


func _get_fallback_material(key: String) -> StandardMaterial3D:
	if _fallback_mats.has(key):
		return _fallback_mats[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	noise.fractal_octaves = 3
	noise.seed = key.hash()

	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise

	match key:
		"plinth":
			mat.albedo_color = Color(0.42, 0.40, 0.37)
			mat.roughness = 0.90
		"glass":
			mat.albedo_color = Color(0.14, 0.24, 0.34)
			mat.metallic = 0.55
			mat.roughness = 0.16
		"wall_cbd", "wall_commercial", "wall_civic_new":
			mat.albedo_color = Color(0.84, 0.78, 0.69)
			mat.roughness = 0.78
			mat.albedo_texture = tex
		"wall_high_density":
			mat.albedo_color = Color(0.76, 0.58, 0.44)
			mat.roughness = 0.88
			mat.albedo_texture = tex
		"wall_industrial":
			mat.albedo_color = Color(0.66, 0.68, 0.70)
			mat.roughness = 0.80
			mat.albedo_texture = tex
		"roof_cbd", "roof_commercial", "roof_civic_new":
			mat.albedo_color = Color(0.36, 0.36, 0.38)
			mat.roughness = 0.85
		"roof_high_density", "roof_industrial":
			mat.albedo_color = Color(0.48, 0.34, 0.27)
			mat.metallic = 0.35
			mat.roughness = 0.62
		_:
			if key.begins_with("roof_"):
				mat.albedo_color = Color(0.56, 0.26, 0.18) # Classic Harare terracotta roof tiles
				mat.roughness = 0.78
			else:
				mat.albedo_color = Color(0.89, 0.85, 0.76) # Warm Zimbabwean cream plaster
				mat.roughness = 0.84
				mat.albedo_texture = tex

	_fallback_mats[key] = mat
	return mat


static func _append_box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5

	var p000 := center + Vector3(-hx, -hy, -hz)
	var p100 := center + Vector3(hx, -hy, -hz)
	var p110 := center + Vector3(hx, hy, -hz)
	var p010 := center + Vector3(-hx, hy, -hz)
	var p001 := center + Vector3(-hx, -hy, hz)
	var p101 := center + Vector3(hx, -hy, hz)
	var p111 := center + Vector3(hx, hy, hz)
	var p011 := center + Vector3(-hx, hy, hz)

	# 4 walls + top face (omit buried bottom face for fewer triangles).
	_quad(st, p001, p101, p111, p011) # +Z
	_quad(st, p100, p000, p010, p110) # -Z
	_quad(st, p101, p100, p110, p111) # +X
	_quad(st, p000, p001, p011, p010) # -X
	_quad(st, p011, p111, p110, p010) # +Y


static func _append_pitched_roof(st: SurfaceTool, base_center: Vector3, sx: float, sz: float, h: float) -> void:
	var hx: float = sx * 0.5
	var hz: float = sz * 0.5
	var c0 := base_center + Vector3(-hx, 0.0, -hz)
	var c1 := base_center + Vector3(hx, 0.0, -hz)
	var c2 := base_center + Vector3(hx, 0.0, hz)
	var c3 := base_center + Vector3(-hx, 0.0, hz)
	var apex := base_center + Vector3(0.0, h, 0.0)

	_tri(st, c0, c1, apex)
	_tri(st, c1, c2, apex)
	_tri(st, c2, c3, apex)
	_tri(st, c3, c0, apex)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(b)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c)

	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(d)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(b)
	st.set_uv(Vector2(0.5, 1.0))
	st.add_vertex(c)


func _polygon_world_centroid(raw_pts: Array) -> Vector2:
	var sum := Vector2.ZERO
	var cnt: int = 0
	for pt_var: Variant in raw_pts:
		if pt_var is Array and (pt_var as Array).size() >= 2:
			sum += latlon_to_world_xz(float((pt_var as Array)[0]), float((pt_var as Array)[1]))
			cnt += 1
	return (sum / float(cnt)) if cnt > 0 else Vector2.ZERO


func _parse_levels(raw: Variant, archetype: String) -> int:
	var parsed: int = 0
	if raw is int:
		parsed = raw as int
	elif raw is float:
		parsed = int(raw)
	else:
		var s: String = str(raw).strip_edges()
		if s.is_valid_int():
			parsed = s.to_int()
	if parsed > 0:
		return clampi(parsed, 1, 24)
	match archetype:
		"cbd":
			return 5
		"civic_new", "commercial":
			return 3
		"industrial":
			return 2
		_:
			return 1


func _sample_ground(x: float, z: float) -> float:
	if ground_height_fn.is_valid():
		return float(ground_height_fn.call(x, z))
	return 0.0

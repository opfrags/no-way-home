extends RefCounted
class_name HarareFullMapManifest
## =============================================================================
## No Way Home — HarareFullMapManifest (MAP-26 Unified World Registry)
## -----------------------------------------------------------------------------
## Single source of truth listing all 14 Gemini-authored Harare districts
## (MAP-12..MAP-25) plus reserved streaming slots for Hermes's MAP-01..MAP-10
## districts. Every world center is computed strictly through
## `HarareGeo.to_world(lat, lon)` so all 24+ districts align at true Harare
## distances with zero seams (1 unit = 1 metre, +X = east, -Z = north).
##
## Usage:
##   var count := HarareFullMapManifest.register_all_zones(zone_streamer)
##
## Note: `HarareZoneStreamer` checks `ResourceLoader.exists(scene_path)` before
## threaded loading, so reserved Hermes slots are completely safe to register
## ahead of merge and activate automatically the moment their `.tscn` lands.
## =============================================================================


## Returns all 14 completed Gemini Harare district entries (MAP-12..MAP-25),
## each containing its `HarareGeo.to_world()` center, `.tscn` scene path,
## streaming radii, bounding box, and Blender `.glb` hero landmark paths.
static func get_gemini_districts() -> Array[Dictionary]:
	return [
		{
			"task_id": "MAP-12",
			"id": "avondale_mount_pleasant",
			"display_name": "Avondale / Mount Pleasant",
			"owner": "gemini",
			"scene_path": "res://scenes/zones/avondale_mount_pleasant/avondale_mount_pleasant.tscn",
			"data_path": "res://data/osm/avondale_mount_pleasant.json",
			"center_lat_lon": Vector2(-17.7930, 31.0430),
			"center": HarareGeo.to_world(-17.7930, 31.0430),
			"bbox": [-17.8080, -17.7780, 31.0300, 31.0560],
			"load_radius": 2200.0,
			"unload_radius": 2600.0,
			"hero_glbs": [
				"res://assets/blender/avondale_mount_pleasant/avondale_clock_pavilion.glb",
				"res://assets/blender/avondale_mount_pleasant/uz_great_hall.glb",
			],
		},
		{
			"task_id": "MAP-13",
			"id": "greendale_msasa",
			"display_name": "Greendale / Msasa",
			"owner": "gemini",
			"scene_path": "res://scenes/zones/greendale_msasa/greendale_msasa.tscn",
			"data_path": "res://data/osm/greendale_msasa.json",
			"center_lat_lon": Vector2(-17.8240, 31.1175),
			"center": HarareGeo.to_world(-17.8240, 31.1175),
			"bbox": [-17.8440, -17.8040, 31.0900, 31.1450],
			"load_radius": 3200.0,
			"unload_radius": 3700.0,
			"hero_glbs": [
				"res://assets/blender/greendale_msasa/kamfinsa_arcade.glb",
				"res://assets/blender/greendale_msasa/msasa_gantry_crane.glb",
			],
		},
		{
			"task_id": "MAP-14",
			"id": "waterfalls_airport_road",
			"display_name": "Waterfalls / RGM Airport Road",
			"owner": "gemini",
			"scene_path": "res://scenes/zones/waterfalls_airport_road/waterfalls_airport_road.tscn",
			"data_path": "res://data/osm/waterfalls_airport_road.json",
			"center_lat_lon": Vector2(-17.9085, 31.0625),
			"center": HarareGeo.to_world(-17.9085, 31.0625),
			"bbox": [-17.9420, -17.8750, 31.0100, 31.1150],
			"load_radius": 5200.0,
			"unload_radius": 5800.0,
			"hero_glbs": [
				"res://assets/blender/waterfalls_airport_road/rgm_airport_control_tower.glb",
				"res://assets/blender/waterfalls_airport_road/airport_road_welcome_arch.glb",
			],
		},
		{
			"task_id": "MAP-15",
			"id": "belvedere_warren_park",
			"display_name": "Belvedere / Warren Park",
			"owner": "gemini-map15",
			"scene_path": "res://scenes/zones/belvedere_warren_park/belvedere_warren_park.tscn",
			"data_path": "res://data/osm/belvedere_warren_park.json",
			"center_lat_lon": Vector2(-17.8300, 31.0105),
			"center": HarareGeo.to_world(-17.8300, 31.0105),
			"bbox": [-17.8480, -17.8120, 30.9850, 31.0360],
			"load_radius": 3200.0,
			"unload_radius": 3700.0,
			"hero_glbs": [
				"res://assets/blender/belvedere_warren_park/national_sports_stadium_bowl.glb",
				"res://assets/blender/belvedere_warren_park/longcheng_plaza_arch.glb",
			],
		},
		{
			"task_id": "MAP-16",
			"id": "mabelreign_marlborough",
			"display_name": "Mabelreign / Marlborough",
			"owner": "gemini-map16",
			"scene_path": "res://scenes/zones/mabelreign_marlborough/mabelreign_marlborough.tscn",
			"data_path": "res://data/osm/mabelreign_marlborough.json",
			"center_lat_lon": Vector2(-17.7785, 31.0085),
			"center": HarareGeo.to_world(-17.7785, 31.0085),
			"bbox": [-17.8050, -17.7520, 30.9850, 31.0320],
			"load_radius": 3600.0,
			"unload_radius": 4100.0,
			"hero_glbs": [
				"res://assets/blender/mabelreign_marlborough/stortford_parade_arcade.glb",
				"res://assets/blender/mabelreign_marlborough/marlborough_water_tower.glb",
			],
		},
		{
			"task_id": "MAP-17",
			"id": "hatfield_cranborne",
			"display_name": "Hatfield & Cranborne",
			"owner": "gemini-map17",
			"scene_path": "res://scenes/zones/hatfield_cranborne/hatfield_cranborne.tscn",
			"data_path": "res://data/osm/hatfield_cranborne.json",
			"center_lat_lon": Vector2(-17.8670, 31.0850),
			"center": HarareGeo.to_world(-17.8670, 31.0850),
			"bbox": [-17.8960, -17.8380, 31.0580, 31.1120],
			"load_radius": 3800.0,
			"unload_radius": 4300.0,
			"hero_glbs": [
				"res://assets/blender/hatfield_cranborne/kilwinning_market_canopy.glb",
				"res://assets/blender/hatfield_cranborne/cranborne_clock_monument.glb",
			],
		},
		{
			"task_id": "MAP-18",
			"id": "highfield_glen_norah",
			"display_name": "Highfield / Glen Norah",
			"owner": "gemini-map18",
			"scene_path": "res://scenes/zones/highfield_glen_norah/highfield_glen_norah.tscn",
			"data_path": "res://data/osm/highfield_glen_norah.json",
			"center_lat_lon": Vector2(-17.9000, 30.9970),
			"center": HarareGeo.to_world(-17.9000, 30.9970),
			"bbox": [-17.9280, -17.8720, 30.9720, 31.0220],
			"load_radius": 3600.0,
			"unload_radius": 4100.0,
			"hero_glbs": [
				"res://assets/blender/highfield_glen_norah/gwanzura_stadium_grandstand.glb",
				"res://assets/blender/highfield_glen_norah/machipisa_market_hall.glb",
			],
		},
		{
			"task_id": "MAP-19",
			"id": "kuwadzana_dzivarasekwa",
			"display_name": "Kuwadzana / Dzivarasekwa",
			"owner": "gemini-map19",
			"scene_path": "res://scenes/zones/kuwadzana_dzivarasekwa/kuwadzana_dzivarasekwa.tscn",
			"data_path": "res://data/osm/kuwadzana_dzivarasekwa.json",
			"center_lat_lon": Vector2(-17.8215, 30.9485),
			"center": HarareGeo.to_world(-17.8215, 30.9485),
			"bbox": [-17.8550, -17.7880, 30.9150, 30.9820],
			"load_radius": 4200.0,
			"unload_radius": 4800.0,
			"hero_glbs": [
				"res://assets/blender/kuwadzana_dzivarasekwa/kuwadzana_terminus_canopy.glb",
				"res://assets/blender/kuwadzana_dzivarasekwa/dzivarasekwa_clock_plaza.glb",
			],
		},
		{
			"task_id": "MAP-20",
			"id": "chisipite_glen_lorne",
			"display_name": "Chisipite & Glen Lorne",
			"owner": "gemini-map20",
			"scene_path": "res://scenes/zones/chisipite_glen_lorne/chisipite_glen_lorne.tscn",
			"data_path": "res://data/osm/chisipite_glen_lorne.json",
			"center_lat_lon": Vector2(-17.7785, 31.1315),
			"center": HarareGeo.to_world(-17.7785, 31.1315),
			"bbox": [-17.8050, -17.7520, 31.0950, 31.1680],
			"load_radius": 4200.0,
			"unload_radius": 4800.0,
			"hero_glbs": [
				"res://assets/blender/chisipite_glen_lorne/chisipite_courtyard_pavilion.glb",
				"res://assets/blender/chisipite_glen_lorne/glen_lorne_estate_gatehouse.glb",
			],
		},
		{
			"task_id": "MAP-21",
			"id": "budiriro_glen_view",
			"display_name": "Budiriro / Glen View",
			"owner": "gemini-map21",
			"scene_path": "res://scenes/zones/budiriro_glen_view/budiriro_glen_view.tscn",
			"data_path": "res://data/osm/budiriro_glen_view.json",
			"center_lat_lon": Vector2(-17.9050, 30.9465),
			"center": HarareGeo.to_world(-17.9050, 30.9465),
			"bbox": [-17.9350, -17.8750, 30.9150, 30.9780],
			"load_radius": 4000.0,
			"unload_radius": 4600.0,
			"hero_glbs": [
				"res://assets/blender/budiriro_glen_view/glen_view_complex_hall.glb",
				"res://assets/blender/budiriro_glen_view/budiriro_civic_hall.glb",
			],
		},
		{
			"task_id": "MAP-22",
			"id": "mabvuku_tafara_epworth",
			"display_name": "Mabvuku / Tafara / Epworth",
			"owner": "gemini-map22",
			"scene_path": "res://scenes/zones/mabvuku_tafara_epworth/mabvuku_tafara_epworth.tscn",
			"data_path": "res://data/osm/mabvuku_tafara_epworth.json",
			"center_lat_lon": Vector2(-17.8685, 31.1750),
			"center": HarareGeo.to_world(-17.8685, 31.1750),
			"bbox": [-17.9120, -17.8250, 31.1350, 31.2150],
			"load_radius": 5200.0,
			"unload_radius": 5800.0,
			"hero_glbs": [
				"res://assets/blender/mabvuku_tafara_epworth/chiremba_balancing_rocks.glb",
				"res://assets/blender/mabvuku_tafara_epworth/mabvuku_community_hall.glb",
			],
		},
		{
			"task_id": "MAP-23",
			"id": "southerton_workington",
			"display_name": "Southerton / Workington",
			"owner": "gemini-map23",
			"scene_path": "res://scenes/zones/southerton_workington/southerton_workington.tscn",
			"data_path": "res://data/osm/southerton_workington.json",
			"center_lat_lon": Vector2(-17.8660, 31.0220),
			"center": HarareGeo.to_world(-17.8660, 31.0220),
			"bbox": [-17.8900, -17.8420, 30.9980, 31.0460],
			"load_radius": 3200.0,
			"unload_radius": 3700.0,
			"hero_glbs": [
				"res://assets/blender/southerton_workington/southerton_industrial_silo.glb",
				"res://assets/blender/southerton_workington/workington_factory_hall.glb",
			],
		},
		{
			"task_id": "MAP-24",
			"id": "eastlea_milton_park",
			"display_name": "Eastlea / Milton Park",
			"owner": "gemini-map24",
			"scene_path": "res://scenes/zones/eastlea_milton_park/eastlea_milton_park.tscn",
			"data_path": "res://data/osm/eastlea_milton_park.json",
			"center_lat_lon": Vector2(-17.8220, 31.0740),
			"center": HarareGeo.to_world(-17.8220, 31.0740),
			"bbox": [-17.8380, -17.8060, 31.0550, 31.0930],
			"load_radius": 2600.0,
			"unload_radius": 3100.0,
			"hero_glbs": [
				"res://assets/blender/eastlea_milton_park/eastlea_shopping_canopy.glb",
				"res://assets/blender/eastlea_milton_park/milton_park_sports_pavilion.glb",
			],
		},
		{
			"task_id": "MAP-25",
			"id": "vainona_pomona",
			"display_name": "Vainona / Pomona",
			"owner": "gemini-map25",
			"scene_path": "res://scenes/zones/vainona_pomona/vainona_pomona.tscn",
			"data_path": "res://data/osm/vainona_pomona.json",
			"center_lat_lon": Vector2(-17.7480, 31.0680),
			"center": HarareGeo.to_world(-17.7480, 31.0680),
			"bbox": [-17.7720, -17.7240, 31.0450, 31.0910],
			"load_radius": 3200.0,
			"unload_radius": 3700.0,
			"hero_glbs": [
				"res://assets/blender/vainona_pomona/pomona_wholesale_arcade.glb",
				"res://assets/blender/vainona_pomona/vainona_garden_pavilion.glb",
			],
		},
	]


## Reserved streaming slots for the Hermes 10-agent crew (MAP-01..MAP-10).
## MAP-01 owns the top-level world assembly (`scenes/world/`) and MAP-10 owns
## shared interior scripting (`scripts/world/interiors/`), while MAP-02..MAP-09
## own the core Harare districts below. These slots remain dormant until their
## `.tscn` files exist on disk.
static func get_hermes_reserved_districts() -> Array[Dictionary]:
	return [
		{
			"task_id": "MAP-02..MAP-04",
			"id": "central_harare",
			"display_name": "Central Harare CBD (Landmarks, Frontages, Eastgate & 4th St)",
			"owner": "hermes-02/03/04",
			"reserved": true,
			"scene_path": "res://scenes/zones/central_harare/central_harare.tscn",
			"center_lat_lon": Vector2(-17.8292, 31.0522),
			"center": HarareGeo.to_world(-17.8292, 31.0522),
			"load_radius": 1800.0,
			"unload_radius": 2200.0,
			"hero_glbs": [],
		},
		{
			"task_id": "MAP-05",
			"id": "highlands_park",
			"display_name": "Highlands Park",
			"owner": "hermes-05",
			"reserved": true,
			"scene_path": "res://scenes/zones/highlands_park/highlands_park.tscn",
			"center_lat_lon": Vector2(-17.8010, 31.0920),
			"center": HarareGeo.to_world(-17.8010, 31.0920),
			"load_radius": 2000.0,
			"unload_radius": 2400.0,
			"hero_glbs": [],
		},
		{
			"task_id": "MAP-06",
			"id": "ridgeway",
			"display_name": "Ridgeway",
			"owner": "hermes-06",
			"reserved": true,
			"scene_path": "res://scenes/zones/ridgeway/ridgeway.tscn",
			"center_lat_lon": Vector2(-17.8080, 31.0800),
			"center": HarareGeo.to_world(-17.8080, 31.0800),
			"load_radius": 1800.0,
			"unload_radius": 2200.0,
			"hero_glbs": [],
		},
		{
			"task_id": "MAP-07",
			"id": "mbare",
			"display_name": "Mbare / Musika",
			"owner": "hermes-07",
			"reserved": true,
			"scene_path": "res://scenes/zones/mbare/mbare.tscn",
			"center_lat_lon": Vector2(-17.8590, 31.0390),
			"center": HarareGeo.to_world(-17.8590, 31.0390),
			"load_radius": 2200.0,
			"unload_radius": 2600.0,
			"hero_glbs": [],
		},
		{
			"task_id": "MAP-08",
			"id": "westgate",
			"display_name": "Westgate",
			"owner": "hermes-08",
			"reserved": true,
			"scene_path": "res://scenes/zones/westgate/westgate.tscn",
			"center_lat_lon": Vector2(-17.7720, 30.9680),
			"center": HarareGeo.to_world(-17.7720, 30.9680),
			"load_radius": 2600.0,
			"unload_radius": 3100.0,
			"hero_glbs": [],
		},
		{
			"task_id": "MAP-09",
			"id": "borrowdale",
			"display_name": "Borrowdale / Sam Levy's Village",
			"owner": "hermes-09",
			"reserved": true,
			"scene_path": "res://scenes/zones/borrowdale/borrowdale.tscn",
			"center_lat_lon": Vector2(-17.7610, 31.0850),
			"center": HarareGeo.to_world(-17.7610, 31.0850),
			"load_radius": 2800.0,
			"unload_radius": 3300.0,
			"hero_glbs": [],
		},
	]


## Returns the combined list of Gemini districts + Hermes reserved slots.
static func get_all_districts(include_reserved: bool = true) -> Array[Dictionary]:
	var combined: Array[Dictionary] = get_gemini_districts()
	if include_reserved:
		combined.append_array(get_hermes_reserved_districts())
	return combined


## Returns every registered Blender `.glb` hero landmark path across MAP-12..MAP-25.
static func get_all_hero_glbs() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for entry: Dictionary in get_gemini_districts():
		var glbs: Array = entry.get("hero_glbs", [])
		for path in glbs:
			out.append(str(path))
	return out


## Populates a `HarareZoneStreamer` instance with all Harare district entries
## (skipping any duplicate `id` already present in `streamer.zones`).
## Returns the total number of newly registered zones.
static func register_all_zones(streamer: HarareZoneStreamer, include_reserved: bool = true) -> int:
	if streamer == null:
		return 0

	var existing_ids: Dictionary = {}
	for z: Dictionary in streamer.zones:
		var zid: String = str(z.get("id", ""))
		if zid != "":
			existing_ids[zid] = true

	var added: int = 0
	for entry: Dictionary in get_all_districts(include_reserved):
		var zid: String = str(entry.get("id", ""))
		if zid == "" or existing_ids.has(zid):
			continue
		streamer.zones.append({
			"id": zid,
			"scene_path": str(entry.get("scene_path", "")),
			"center": entry.get("center", Vector3.ZERO),
			"load_radius": float(entry.get("load_radius", 2500.0)),
			"unload_radius": float(entry.get("unload_radius", 3000.0)),
		})
		existing_ids[zid] = true
		added += 1

	return added

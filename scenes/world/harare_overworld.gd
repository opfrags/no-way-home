extends Node3D
class_name HarareOverworld
## =============================================================================
## No Way Home — HarareOverworld (MAP-01 Master World Scene)
## -----------------------------------------------------------------------------
## Top-level playable Harare world assembly. Mounts the Harare day/night sky,
## registers all 20 streamable Harare districts via `HarareFullMapManifest`,
## and creates real-world lat/lon co-op spawn markers across the city.
## =============================================================================

const DEFAULT_SPAWNS := {
	"AfricaUnitySquareCBD": Vector2(-17.8295, 31.0525),
	"SamLevysVillageBorrowdale": Vector2(-17.7605, 31.0895),
	"MbareMusika": Vector2(-17.8588, 31.0385),
	"WestgateMall": Vector2(-17.7678, 30.9738),
	"RGMAirportRoad": Vector2(-17.9120, 31.0928),
}

@onready var zone_streamer: HarareZoneStreamer = $HarareZoneStreamer
@onready var spawn_points_root: Node3D = $SpawnPoints

var registered_zone_count: int = 0

func _ready() -> void:
	_populate_spawn_markers()
	if zone_streamer != null:
		registered_zone_count = HarareFullMapManifest.register_all_zones(zone_streamer, true)

func _populate_spawn_markers() -> void:
	if spawn_points_root == null:
		return
	for sname in DEFAULT_SPAWNS.keys():
		var ll: Vector2 = DEFAULT_SPAWNS[sname]
		var m := Marker3D.new()
		m.name = sname
		m.position = HarareGeo.to_world(ll.x, ll.y)
		spawn_points_root.add_child(m)

func get_spawn_position(spawn_name: String = "AfricaUnitySquareCBD") -> Vector3:
	if spawn_points_root != null:
		var m := spawn_points_root.get_node_or_null(spawn_name) as Node3D
		if m != null:
			return m.global_position
	return HarareGeo.to_world(-17.8295, 31.0525)

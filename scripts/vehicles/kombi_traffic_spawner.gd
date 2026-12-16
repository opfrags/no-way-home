extends Node3D
class_name KombiTrafficSpawner
## =============================================================================
## No Way Home — KombiTrafficSpawner (SYS-01)
## Streams Harare kombis, mushikashika sedans, and ZRP patrol vans along major
## arterial corridors (Samora Machel, Julius Nyerere, Enterprise, Seke Rd).
## =============================================================================

const CORRIDOR_ANCHORS := [
	{"name": "SamoraMachelCBD", "lat": -17.8266, "lon": 31.0490, "vehicle": "res://scenes/vehicles/harare_kombi.tscn"},
	{"name": "FourthStreetRank", "lat": -17.8290, "lon": 31.0558, "vehicle": "res://scenes/vehicles/harare_kombi.tscn"},
	{"name": "MbareMusikaApproach", "lat": -17.8588, "lon": 31.0385, "vehicle": "res://scenes/vehicles/harare_kombi.tscn"},
	{"name": "BorrowdaleRd", "lat": -17.7610, "lon": 31.0890, "vehicle": "res://scenes/vehicles/mushikashika_sedan.tscn"},
	{"name": "LomagundiWestgate", "lat": -17.7670, "lon": 30.9750, "vehicle": "res://scenes/vehicles/mushikashika_sedan.tscn"},
	{"name": "CBDPatrol", "lat": -17.8300, "lon": 31.0510, "vehicle": "res://scenes/vehicles/zrp_patrol_van.tscn"},
]

@export var max_active_vehicles: int = 12
var spawned_vehicles: Array[Node3D] = []

func spawn_initial_fleet() -> int:
	var count := 0
	for anchor in CORRIDOR_ANCHORS:
		if spawned_vehicles.size() >= max_active_vehicles:
			break
		var path: String = anchor["vehicle"]
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var inst := packed.instantiate() as Node3D
		inst.name = anchor["name"]
		inst.position = HarareGeo.to_world(anchor["lat"], anchor["lon"]) + Vector3(0.0, 0.35, 0.0)
		add_child(inst)
		spawned_vehicles.append(inst)
		count += 1
	return count

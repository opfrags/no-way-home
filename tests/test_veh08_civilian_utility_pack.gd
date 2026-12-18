extends SceneTree
## Strict-typed headless verification test suite for VEH-08 Harare Civilian & Utility Traffic Pack.
## Run with: godot --headless --script res://tests/test_veh08_civilian_utility_pack.gd

const DATA_PATH: String = "res://data/vehicles/veh08_civilian_utility_pack.json"
const GLB_PATH: String = "res://assets/models/vehicles/veh08_civilian_utility_pack_pbr.glb"
const SCENE_PATH: String = "res://scenes/vehicles/veh08_civilian_utility_pack.tscn"
const CTRL_PATH: String = "res://scripts/vehicles/veh08_traffic_pack_controller.gd"

const EXPECTED_IDS: PackedStringArray = [
	"city_of_harare_van",
	"toyota_vitz",
	"toyota_wish",
	"zesa_utility_pickup",
	"zupco_commuter_bus"
]

var _failures: Array[String] = []


func _init() -> void:
	_test_required_files_exist()
	_test_json_schema_and_harare_purity()
	_test_controller_logic()

	if _failures.is_empty():
		print("[PASS] test_veh08_civilian_utility_pack: All assertions passed.")
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)


func _assert(cond: bool, message: String) -> void:
	if not cond:
		_failures.append(message)


func _test_required_files_exist() -> void:
	_assert(FileAccess.file_exists(DATA_PATH), "Missing data JSON: " + DATA_PATH)
	_assert(FileAccess.file_exists(GLB_PATH), "Missing PBR GLB: " + GLB_PATH)
	_assert(FileAccess.file_exists(SCENE_PATH), "Missing TSCN scene: " + SCENE_PATH)
	_assert(FileAccess.file_exists(CTRL_PATH), "Missing controller script: " + CTRL_PATH)


func _test_json_schema_and_harare_purity() -> void:
	var f: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
	_assert(f != null, "Unable to read " + DATA_PATH)
	if f == null:
		return
	var text: String = f.get_as_text()
	f.close()

	# Strict 100% Harare, Zimbabwe rule
	_assert(text.contains("Harare"), "JSON must reference Harare, Zimbabwe")
	_assert(not text.to_lower().contains("gweru"), "Forbidden non-Harare city found in JSON")

	var parsed: Variant = JSON.parse_string(text)
	_assert(typeof(parsed) == TYPE_DICTIONARY, "JSON root must be a Dictionary")
	if typeof(parsed) != TYPE_DICTIONARY:
		return

	var root: Dictionary = parsed as Dictionary
	var vehicles: Array = root.get("vehicles", []) as Array
	_assert(vehicles.size() == 5, "Expected 5 vehicles in VEH-08 pack, found %d" % vehicles.size())

	var seen_ids: PackedStringArray = PackedStringArray()
	for entry_v: Variant in vehicles:
		var spec: Dictionary = entry_v as Dictionary
		var vid: String = str(spec.get("id", ""))
		seen_ids.append(vid)
		_assert(float(spec.get("wheel_radius_m", 0.0)) > 0.2, "Invalid wheel_radius_m for " + vid)
		_assert(float(spec.get("mass_kg", 0.0)) >= 900.0, "Invalid mass_kg for " + vid)
		_assert(float(spec.get("max_speed_kmh", 0.0)) >= 80.0, "Invalid max_speed_kmh for " + vid)
		_assert(not str(spec.get("harare_plate", "")).is_empty(), "Missing Harare plate for " + vid)

	seen_ids.sort()
	_assert(seen_ids == EXPECTED_IDS, "Vehicle IDs mismatch: got %s" % str(seen_ids))


func _test_controller_logic() -> void:
	var ctrl_script: Script = load(CTRL_PATH) as Script
	_assert(ctrl_script != null, "Failed to load controller script")
	if ctrl_script == null:
		return

	var ctrl: Node3D = ctrl_script.new() as Node3D
	_assert(ctrl != null, "Failed to instantiate Veh08TrafficPackController")
	if ctrl == null:
		return

	var loaded: bool = ctrl.call("load_pack_data") as bool
	_assert(loaded, "Controller failed to load pack data JSON")

	var ids: PackedStringArray = ctrl.call("get_vehicle_ids") as PackedStringArray
	_assert(ids == EXPECTED_IDS, "Controller get_vehicle_ids mismatch")

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261218
	var picked: String = ctrl.call("pick_weighted_harare_vehicle", "Harare CBD", rng) as String
	_assert(EXPECTED_IDS.has(picked), "Weighted Harare CBD pick invalid: " + picked)

	var zesa_spec: Dictionary = ctrl.call("get_vehicle_spec", "zesa_utility_pickup") as Dictionary
	_assert(bool(zesa_spec.get("has_amber_beacon", false)), "ZESA pickup must have amber beacon")

	ctrl.free()

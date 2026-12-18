# ==============================================================================
# VEH-02: Toyota HiAce / Quantum Kombi Unit & Smoke Test
# Validates:
#   1. JSON manifest (data/vehicles/veh02_hiace_kombi.json) & 3 Harare routes
#   2. Scene loads & instantiates cleanly as Veh02KombiController (VehicleBody3D)
#   3. Collision mask rule (layer 4, mask 5 — never includes player layer 2)
#   4. 4 VehicleWheel3D nodes + rear wheel NodePath wiring
#   5. 3 Harare route livery switcher (mbare_cbd, chitungwiza_copacabana, highfield_market_square)
#   6. Articulated SlidingDoor_Left animation & hwindi shout signal
#   7. CrowdBoardingArea trigger auto-opens sliding door & tracks commuters/passengers
#
# Run headless:
#   godot --headless --path . --script res://tests/test_veh02_hiace_kombi.gd
# ==============================================================================
extends SceneTree

const KOMBI_SCENE_PATH: String = "res://scenes/vehicles/veh02_hiace_kombi.tscn"
const KOMBI_MANIFEST_PATH: String = "res://data/vehicles/veh02_hiace_kombi.json"
const KOMBI_GLB_PATH: String = "res://assets/models/vehicles/veh02_hiace_kombi_pbr.glb"
const KombiControllerScript = preload("res://scripts/vehicles/veh02_kombi_controller.gd")

const EXPECTED_ROUTES: Array[String] = [
	"mbare_cbd",
	"chitungwiza_copacabana",
	"highfield_market_square",
]

var _checks: int = 0
var _failures: int = 0
var _ran: bool = false


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("[PASS] ", label)
	else:
		_failures += 1
		printerr("[FAIL] ", label)


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	print("=== VEH-02 Toyota HiAce / Quantum Kombi Unit & Smoke Test ===")
	_test_manifest_and_assets()
	var kombi := _test_scene_instantiation()
	if kombi != null:
		_test_route_livery_switcher(kombi)
		_test_sliding_door_animation(kombi)
		_test_crowd_boarding_area(kombi)
		kombi.free()

	print("\nVEH-02 Summary: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("VEH02_HIACE_KOMBI_TEST_OK")
	quit(0 if _failures == 0 else 1)
	return true


func _test_manifest_and_assets() -> void:
	_check(FileAccess.file_exists(KOMBI_MANIFEST_PATH), "Manifest JSON exists: %s" % KOMBI_MANIFEST_PATH)
	_check(FileAccess.file_exists(KOMBI_GLB_PATH), "PBR GLB model exists: %s" % KOMBI_GLB_PATH)
	_check(ResourceLoader.exists(KOMBI_SCENE_PATH), "Kombi scene exists: %s" % KOMBI_SCENE_PATH)

	var text := FileAccess.get_file_as_string(KOMBI_MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(text)
	_check(parsed is Dictionary, "Manifest parses as Dictionary")
	if parsed is Dictionary:
		var data := parsed as Dictionary
		_check(str(data.get("vehicle_id", "")) == "VEH-02", "Manifest vehicle_id == VEH-02")
		var liveries: Array = data.get("route_liveries", []) as Array
		_check(liveries.size() == 3, "Manifest defines exactly 3 Harare route liveries")
		for lv: Variant in liveries:
			if lv is Dictionary:
				var d := lv as Dictionary
				var rid := str(d.get("id", ""))
				_check(EXPECTED_ROUTES.has(rid), "Manifest route ID recognized: %s" % rid)
				_check(FileAccess.file_exists(str(d.get("stripe_texture", ""))), "Stripe texture exists for %s" % rid)
				_check(FileAccess.file_exists(str(d.get("board_texture", ""))), "Route board texture exists for %s" % rid)


func _test_scene_instantiation() -> Veh02KombiController:
	var packed := ResourceLoader.load(KOMBI_SCENE_PATH) as PackedScene
	_check(packed != null, "Veh02HiAceKombi PackedScene loads")
	if packed == null:
		return null

	var inst := packed.instantiate()
	_check(inst is Veh02KombiController, "Scene root uses Veh02KombiController (extends ZimVehicleController)")
	if not (inst is Veh02KombiController):
		if inst != null:
			inst.free()
		return null

	var kombi := inst as Veh02KombiController
	root.add_child(kombi)

	_check(kombi.collision_layer == 4, "Collision layer == 4 (vehicle)")
	_check(kombi.collision_mask == 5, "Collision mask == 5 (world|vehicle, excludes player layer 2)")
	_check(kombi.get_node_or_null("WheelFL") is VehicleWheel3D, "WheelFL present as VehicleWheel3D")
	_check(kombi.get_node_or_null("WheelFR") is VehicleWheel3D, "WheelFR present as VehicleWheel3D")
	_check(kombi.get_node_or_null("WheelRL") is VehicleWheel3D, "WheelRL present as VehicleWheel3D")
	_check(kombi.get_node_or_null("WheelRR") is VehicleWheel3D, "WheelRR present as VehicleWheel3D")
	_check(kombi.rear_left_wheel != null and kombi.rear_right_wheel != null, "Rear wheels resolved for handbrake slide")
	_check(kombi.crowd_boarding_area != null, "CrowdBoardingArea Area3D wired")
	_check(kombi.get_node_or_null("DriverSeat") is Area3D, "DriverSeat Area3D present")
	_check(kombi.get_node_or_null("PedestrianSensor") is Area3D, "PedestrianSensor Area3D present")
	_check(kombi.sliding_door_node != null, "SlidingDoor_Left articulated mesh found inside GLB")
	return kombi


func _test_route_livery_switcher(kombi: Veh02KombiController) -> void:
	var emitted_routes: Array[String] = []
	kombi.livery_changed.connect(func(rid: String, _rname: String) -> void:
		emitted_routes.append(rid)
	)

	var routes := kombi.get_available_routes()
	_check(routes.size() == 3, "Controller exposes 3 Harare routes")

	for rid: String in EXPECTED_ROUTES:
		var ok := kombi.set_route_livery(rid)
		_check(ok and kombi.active_route_id == rid, "Switched route livery cleanly to %s" % rid)

	var invalid_ok := kombi.set_route_livery("nonexistent_route")
	_check(not invalid_ok, "Rejects unknown route livery ID")
	_check(emitted_routes.size() == 3, "livery_changed signal emitted for all 3 valid switches")

	var cycled := kombi.cycle_route_livery()
	_check(cycled == "mbare_cbd", "cycle_route_livery wraps back to mbare_cbd")


func _test_sliding_door_animation(kombi: Veh02KombiController) -> void:
	var chants: Array[String] = []
	kombi.hwindi_shouted.connect(func(_rid: String, chant: String) -> void:
		chants.append(chant)
	)

	var closed_pos := kombi.sliding_door_node.position if kombi.sliding_door_node != null else Vector3.ZERO
	kombi.set_sliding_door_open(true)
	_check(kombi.is_sliding_door_open(), "Sliding door target set to open")
	_check(chants.size() == 1 and chants[0].length() > 0, "hwindi_shouted emitted authentic Harare chant")

	for _i in range(25):
		kombi._physics_process(0.05)

	_check(is_equal_approx(kombi.get_sliding_door_progress(), 1.0), "Sliding door animation reaches 1.0 open")
	if kombi.sliding_door_node != null:
		var delta_pos := kombi.sliding_door_node.position - closed_pos
		_check(delta_pos.x < -0.08, "SlidingDoor_Left popped outward along -X curb side")
		_check(delta_pos.z > 0.80, "SlidingDoor_Left slid rearward along +Z guide rail")

	kombi.set_sliding_door_open(false)
	for _i in range(25):
		kombi._physics_process(0.05)
	_check(is_equal_approx(kombi.get_sliding_door_progress(), 0.0), "Sliding door closes cleanly back to 0.0")


func _test_crowd_boarding_area(kombi: Veh02KombiController) -> void:
	var dummy_commuter := Node3D.new()
	dummy_commuter.name = "HarareCommuterNPC"
	root.add_child(dummy_commuter)

	kombi._on_boarding_body_entered(dummy_commuter)
	_check(kombi.get_waiting_commuter_count() == 1, "CrowdBoardingArea tracks waiting commuter")
	_check(kombi.is_sliding_door_open(), "Crowd arrival auto-opens sliding door while stopped")

	var boarded := kombi.board_passenger(dummy_commuter)
	_check(boarded and kombi.get_boarded_passenger_count() == 1, "Passenger boards kombi cleanly")
	_check(kombi.get_waiting_commuter_count() == 0, "Boarded passenger removed from waiting queue")

	kombi._on_boarding_body_exited(dummy_commuter)
	_check(not kombi.is_sliding_door_open(), "Sliding door closes when boarding crowd clears")

	dummy_commuter.free()

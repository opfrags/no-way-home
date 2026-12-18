# Headless unit & smoke test for VEH-06 (VIP & Government Motorcade Pack)
# Run with: godot --headless --path . --script res://tests/test_veh06_vip_motorcade.gd
extends SceneTree

const SCENE_PATH: String = "res://scenes/vehicles/veh06_vip_motorcade.tscn"
const DATA_PATH: String = "res://data/vehicles/veh06_vip_motorcade.json"
const GLB_PATH: String = "res://assets/models/vehicles/veh06_vip_motorcade_pbr.glb"

var _failures: int = 0
var _relay_shorted_events: Array = []
var _rear_door_events: Array = []
var _strobe_events: Array = []
var _formation_events: Array = []
var _variant_events: Array = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("FAIL: " + msg)
		_failures += 1


func _init() -> void:
	_run_tests()
	if _failures == 0:
		print("VEH06_VIP_MOTORCADE_TEST_OK")
		quit(0)
	else:
		push_error("VEH06_VIP_MOTORCADE_TEST_FAILED (%d failures)" % _failures)
		quit(1)


func _run_tests() -> void:
	# 1. File existence checks
	_assert(FileAccess.file_exists(SCENE_PATH), "Scene file missing: " + SCENE_PATH)
	_assert(FileAccess.file_exists(DATA_PATH), "Manifest JSON missing: " + DATA_PATH)
	_assert(FileAccess.file_exists(GLB_PATH), "PBR GLB missing: " + GLB_PATH)

	# 2. Manifest JSON schema checks
	var raw: String = FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	_assert(parsed is Dictionary, "Manifest JSON did not parse as Dictionary")
	var manifest: Dictionary = parsed as Dictionary
	_assert(String(manifest.get("pack_id", "")) == "VEH-06", "pack_id must be VEH-06")
	var variants: Dictionary = manifest.get("variants", {})
	for req_variant in ["viper_lc300", "escort_fortuner", "maybach_papa_gold", "govt_exec_sedan"]:
		_assert(variants.has(req_variant), "Missing variant in manifest: " + req_variant)

	# 3. Instantiate scene & verify node hierarchy
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	_assert(packed != null, "Failed to load PackedScene: " + SCENE_PATH)
	if packed == null:
		return

	var vehicle := packed.instantiate() as Veh06VipMotorcadeController
	_assert(vehicle != null, "Root node is not Veh06VipMotorcadeController")
	if vehicle == null:
		return

	root.add_child(vehicle)

	_assert(vehicle.get_node_or_null("VisualMesh") != null, "Missing VisualMesh node")
	_assert(vehicle.get_node_or_null("ChildLockRelayAnchor") != null, "Missing ChildLockRelayAnchor")
	_assert(vehicle.get_node_or_null("ChildLockRelayInteractArea") != null, "Missing ChildLockRelayInteractArea")
	_assert(vehicle.get_node_or_null("GrilleStrobeBlue") != null, "Missing GrilleStrobeBlue")
	_assert(vehicle.get_node_or_null("GrilleStrobeRed") != null, "Missing GrilleStrobeRed")
	_assert(vehicle.get_node_or_null("RoofStrobeBlue") != null, "Missing RoofStrobeBlue")
	_assert(vehicle.get_node_or_null("RoofStrobeRed") != null, "Missing RoofStrobeRed")

	# Connect signals
	vehicle.child_lock_relay_shorted.connect(func(actor: String, method: String) -> void:
		_relay_shorted_events.append({"actor": actor, "method": method})
	)
	vehicle.rear_doors_state_changed.connect(func(unlocked: bool) -> void:
		_rear_door_events.append(unlocked)
	)
	vehicle.motorcade_strobes_changed.connect(func(active: bool) -> void:
		_strobe_events.append(active)
	)
	vehicle.escort_formation_changed.connect(func(fid: String, spd: float, spc: float) -> void:
		_formation_events.append({"id": fid, "speed": spd, "spacing": spc})
	)
	vehicle.variant_changed.connect(func(vid: String, dname: String) -> void:
		_variant_events.append({"id": vid, "name": dname})
	)

	# 4. Default Viper LC300 & M01 shortable rear-door child-lock relay
	_assert(vehicle.active_variant == "viper_lc300", "Default variant must be viper_lc300")
	_assert(vehicle.has_m01_child_lock_relay(), "Viper LC300 must expose M01 child-lock relay")
	_assert(not vehicle.can_open_rear_doors_from_inside(), "Rear doors must start child-locked on M01")
	_assert(not vehicle.set_motorcade_strobes(true), "Viper LC300 should not activate strobes")

	var shorted_ok: bool = vehicle.short_child_lock_relay("kuda_player", "paperclip_bridge")
	_assert(shorted_ok, "short_child_lock_relay must succeed on Viper LC300")
	_assert(vehicle.is_child_lock_relay_shorted, "Relay shorted flag must be true")
	_assert(vehicle.can_open_rear_doors_from_inside(), "Rear doors must unlock after relay short")
	_assert(_relay_shorted_events.size() == 1, "child_lock_relay_shorted signal must fire once")
	_assert(_rear_door_events.size() == 1 and _rear_door_events[0] == true, "rear_doors_state_changed(true) expected")

	# Idempotency: second short should return false
	_assert(not vehicle.short_child_lock_relay("kuda_player", "paperclip_bridge"), "Double-shorting must return false")

	vehicle.reset_child_lock_relay()
	_assert(not vehicle.is_child_lock_relay_shorted, "Reset must clear shorted flag")
	_assert(not vehicle.can_open_rear_doors_from_inside(), "Reset must re-engage child lock")

	# 5. Switch to Maybach Papa Gold
	_assert(vehicle.select_variant("maybach_papa_gold"), "select_variant(maybach_papa_gold) failed")
	_assert(not vehicle.has_m01_child_lock_relay(), "Maybach should not have M01 child-lock relay")
	_assert(not vehicle.short_child_lock_relay("kuda_player"), "Shorting relay on Maybach must fail")

	# 6. Switch to Govt Executive Sedan & verify strobes + escort formation
	_assert(vehicle.select_variant("govt_exec_sedan"), "select_variant(govt_exec_sedan) failed")
	_assert(vehicle.strobe_capable, "Govt sedan must be strobe_capable")
	_assert(vehicle.set_escort_formation("high_speed_escort"), "high_speed_escort formation failed")
	_assert(vehicle.strobes_active, "high_speed_escort must engage strobes on govt_exec_sedan")
	_assert(vehicle.formation_target_speed_kmh >= 100.0, "High speed escort target speed expected >= 100 km/h")

	_assert(vehicle.toggle_motorcade_strobes(), "toggle_motorcade_strobes should succeed")
	_assert(not vehicle.strobes_active, "Strobes should toggle off")

	# 7. Switch to Escort Fortuner & verify tight_convoy
	_assert(vehicle.select_variant("escort_fortuner"), "select_variant(escort_fortuner) failed")
	_assert(vehicle.set_escort_formation("tight_convoy"), "tight_convoy formation failed")
	_assert(vehicle.strobes_active, "tight_convoy should engage escort strobes on Fortuner")

	# 8. Invalid variant/formation rejection
	_assert(not vehicle.select_variant("nonexistent_car"), "Invalid variant must return false")
	_assert(not vehicle.set_escort_formation("invalid_formation"), "Invalid formation must return false")

	var state: Dictionary = vehicle.get_motorcade_state()
	_assert(String(state.get("active_variant", "")) == "escort_fortuner", "State dictionary mismatch")

	vehicle.queue_free()

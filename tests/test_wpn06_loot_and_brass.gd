extends SceneTree
## =============================================================================
## Headless regression test for WPN-06 — Persistent Lootable Bodies & Brass
## Run: godot --headless --path . --script res://tests/test_wpn06_loot_and_brass.gd
## =============================================================================

const BodyManagerScript: Script = preload("res://scripts/systems/persistent_body_loot_manager.gd")
const BrassManagerScript: Script = preload("res://scripts/systems/brass_policing_manager.gd")
const BodyScene: PackedScene = preload("res://scenes/systems/persistent_lootable_body.tscn")
const SHADOW_HEAT_PATH: String = "res://scripts/systems/shadow_heat_director.gd"

var _fail: int = 0
var _events: Array[Array] = []


class MockShadowHeatDirector extends Node:
	var heat: float = 0.0
	var tier: int = 0
	var last_known_position: Vector3 = Vector3.ZERO
	var _qualify_timer: float = 0.0
	const THRESHOLDS: Array[float] = [0.0, 15.0, 40.0, 65.0, 90.0]

	func _ready() -> void:
		add_to_group("shadow_heat_director")

	func add_heat(amount: float, _reason: String = "action") -> void:
		heat = clampf(heat + amount, 0.0, 100.0)

	func advance(delta: float) -> void:
		var wanted: int = 0
		for i: int in range(1, THRESHOLDS.size()):
			if heat >= THRESHOLDS[i]:
				wanted = i
		if wanted > tier:
			_qualify_timer += delta
			if _qualify_timer >= 2.5:
				_qualify_timer = 0.0
				tier += 1
		else:
			_qualify_timer = 0.0

	func clear_heat(_reason: String = "cleared") -> void:
		heat = 0.0
		tier = 0
		_qualify_timer = 0.0

	func get_tier() -> int:
		return tier


func _check(ok: bool, label: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		_fail += 1


func _on_body_looted(body_id: String, actor_id: String, loot: Dictionary) -> void:
	_events.append(["body_looted", body_id, actor_id, loot])


func _on_body_discovered(body_id: String, role: String, _pos: Vector3, heat_added: float) -> void:
	_events.append(["body_discovered", body_id, role, heat_added])


func _on_body_stowed(body_id: String, vehicle_id: String, count: int, cap: int) -> void:
	_events.append(["body_stowed", body_id, vehicle_id, count, cap])


func _on_blood_trail(body_id: String, _pos: Vector3) -> void:
	_events.append(["blood_trail", body_id])


func _on_casing_policed(casing_id: String, caliber: String, actor_id: String, remaining: int) -> void:
	_events.append(["casing_policed", casing_id, caliber, actor_id, remaining])


func _on_forensic_sweep(casing_id: String, caliber: String, district_id: String, heat_added: float, floor_delta: float) -> void:
	_events.append(["forensic_sweep", casing_id, caliber, district_id, heat_added, floor_delta])


func _count_events(kind: String) -> int:
	var n: int = 0
	for e: Array in _events:
		if str(e[0]) == kind:
			n += 1
	return n


func _advance_node(node: Node, seconds: float, step: float = 0.1) -> void:
	var left: float = seconds
	while left > 0.0:
		var dt: float = minf(step, left)
		node.call("advance", dt)
		left -= dt


func _create_shadow_heat_director() -> Node:
	if ResourceLoader.exists(SHADOW_HEAT_PATH):
		var sh_script: Script = load(SHADOW_HEAT_PATH) as Script
		if sh_script != null:
			var real_dir: Node = sh_script.new() as Node
			real_dir.name = "ShadowHeatDirector"
			real_dir.set("auto_tick", false)
			real_dir.set("decay_per_second", 0.0)
			return real_dir
	var mock_dir: Node = MockShadowHeatDirector.new()
	mock_dir.name = "ShadowHeatDirector"
	return mock_dir


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== WPN-06 Persistent Lootable Bodies & Brass Policing Tests ===")

	var shadow_heat: Node = _create_shadow_heat_director()
	root.add_child(shadow_heat)

	var body_mgr: Node = BodyManagerScript.new() as Node
	body_mgr.name = "PersistentBodyLootManager"
	body_mgr.set("auto_tick", false)
	body_mgr.call("set_shadow_heat_director", shadow_heat)
	body_mgr.connect("body_looted", Callable(self, "_on_body_looted"))
	body_mgr.connect("body_discovered", Callable(self, "_on_body_discovered"))
	body_mgr.connect("body_stowed_in_trunk", Callable(self, "_on_body_stowed"))
	body_mgr.connect("blood_trail_created", Callable(self, "_on_blood_trail"))
	root.add_child(body_mgr)

	var brass_mgr: Node = BrassManagerScript.new() as Node
	brass_mgr.name = "BrassPolicingManager"
	brass_mgr.set("auto_tick", false)
	brass_mgr.call("set_shadow_heat_director", shadow_heat)
	brass_mgr.connect("casing_policed", Callable(self, "_on_casing_policed"))
	brass_mgr.connect("forensic_sweep_triggered", Callable(self, "_on_forensic_sweep"))
	root.add_child(brass_mgr)

	# --- A: Config & Scene Verification --------------------------------------
	_check(bool(body_mgr.call("is_config_loaded")), "A1 body manager loaded wpn06_loot_and_brass_config.json")
	_check(bool(brass_mgr.call("is_config_loaded")), "A2 brass manager loaded wpn06_loot_and_brass_config.json")

	var body_visual: Node3D = BodyScene.instantiate() as Node3D
	root.add_child(body_visual)
	_check(body_visual != null and body_visual.has_node("InteractionArea") and body_visual.has_node("LootAnchor"), "A3 persistent_lootable_body.tscn instantiates with InteractionArea & LootAnchor")

	# --- B: Body Persistence & Scarcity-Bound Looting ------------------------
	body_mgr.call("set_player_block", "cbd_core")
	var enforcer_opts: Dictionary = {
		"block_id": "cbd_core",
		"in_mission_perimeter": false,
		"body_node": body_visual,
		"loot": {
			"bullets": {"9x19mm": 2, "9x18mm": 1, "7.62x25mm": 1, "12ga": 1},
			"usd_total": 186,
			"burner_phones": [{"phone_id": "burner_enforcer_01", "owner_role": "syndicate_enforcer", "intel_tag": "joina_gate_code", "decoy_ready": true}],
			"keys": ["car_key_hilux_gd6"],
			"keycards": ["rfid_joina_service_lift"],
		},
	}
	var rec_enforcer: Dictionary = body_mgr.call("register_body", "body_enforcer_01", "syndicate_enforcer", Vector3(10.0, 0.0, 10.0), true, enforcer_opts) as Dictionary
	_check(not rec_enforcer.is_empty() and bool(body_mgr.call("has_body", "body_enforcer_01")), "B1 armed enforcer body registered and persistent")

	# Verify physical USD bills breakdown ($186 = 1x$100 + 1x$50 + 1x$20 + 1x$10 + 1x$5 + 1x$1)
	var enforcer_loot_preview: Dictionary = rec_enforcer["loot"] as Dictionary
	var bills: Dictionary = enforcer_loot_preview["usd_bills"] as Dictionary
	var bills_sum: int = 0
	for denom_k: Variant in bills.keys():
		bills_sum += int(str(denom_k)) * int(bills[denom_k])
	_check(bills_sum == 186 and int(bills.get("100", 0)) == 1 and int(bills.get("50", 0)) == 1 and int(bills.get("20", 0)) == 1 and int(bills.get("10", 0)) == 1 and int(bills.get("5", 0)) == 1 and int(bills.get("1", 0)) == 1, "B2 physical USD bills decompose $186 across $1/$5/$10/$20/$50/$100")

	# Civilian strictly has 0 bullets
	var civ_rec: Dictionary = body_mgr.call("register_body", "body_civ_01", "civilian_pedestrian", Vector3(40.0, 0.0, 40.0), false, {"seed": 42, "block_id": "cbd_core"}) as Dictionary
	var civ_loot: Dictionary = civ_rec["loot"] as Dictionary
	_check((civ_loot["bullets"] as Dictionary).is_empty(), "B3 unarmed civilian strictly drops 0 bullets")

	# Search duration (2.2s) and no double-looting
	_check(bool(body_mgr.call("begin_search", "body_enforcer_01", "player_1")), "B4 begin_search starts pat-down")
	var partial_search: Dictionary = body_mgr.call("advance_search", "body_enforcer_01", 1.0) as Dictionary
	_check(not bool(partial_search["completed"]), "B5 search does not complete before 2.2s")
	var done_search: Dictionary = body_mgr.call("advance_search", "body_enforcer_01", 1.3) as Dictionary
	_check(bool(done_search["completed"]), "B6 search completes after 2.2s")
	var looted_bundle: Dictionary = done_search["loot"] as Dictionary
	var looted_bullets: Dictionary = looted_bundle["bullets"] as Dictionary
	_check(int(looted_bullets.get("9x19mm", 0)) == 2 and int(looted_bullets.get("9x18mm", 0)) == 1 and int(looted_bullets.get("7.62x25mm", 0)) == 1 and int(looted_bullets.get("12ga", 0)) == 1, "B7 all 4 individual bullet calibers extracted")
	_check((looted_bundle["burner_phones"] as Array).size() == 1 and (looted_bundle["keys"] as Array).has("car_key_hilux_gd6") and (looted_bundle["keycards"] as Array).has("rfid_joina_service_lift"), "B8 burner phone, car key, and RFID keycard extracted")
	_check(not bool(body_mgr.call("begin_search", "body_enforcer_01", "player_1")), "B9 already-looted body cannot be double-looted")

	# No instant despawn: remains persistent in active block and for 15 min after leaving block
	body_mgr.call("advance", 600.0)
	_check(bool(body_mgr.call("has_body", "body_enforcer_01")), "B10 body persists indefinitely in active block")
	body_mgr.call("set_player_block", "mbare")
	body_mgr.call("advance", 300.0)
	_check(bool(body_mgr.call("has_body", "body_enforcer_01")), "B11 body still persists 5 min after leaving block (no instant despawn)")
	body_mgr.call("set_player_block", "cbd_core")

	# --- C: Drag, Carry, Blood Trail & Vehicle Trunk Concealment -------------
	var carry_drag: Dictionary = body_mgr.call("start_carry", "body_enforcer_01", "player_1", BodyManagerScript.CarryMode.COLLAR_DRAG) as Dictionary
	_check(bool(carry_drag["ok"]) and is_equal_approx(float(carry_drag["speed_mult"]), 0.45) and not bool(carry_drag["blocks_weapon_draw"]), "C1 collar drag starts at 0.45x speed without blocking weapon draw")
	body_mgr.call("update_carried_body_position", "player_1", Vector3(12.0, 0.0, 10.0))
	body_mgr.call("update_carried_body_position", "player_1", Vector3(14.0, 0.0, 10.0))
	_check(_count_events("blood_trail") >= 2, "C2 dragging lethal body leaves blood trail points")

	# Register Honda Fit (cap 1) and Hilux GD-6 (cap 3)
	body_mgr.call("register_vehicle_trunk", "veh_honda_fit_01", "honda_fit")
	body_mgr.call("register_vehicle_trunk", "veh_hilux_01", "toyota_hilux_gd6")

	var stow_res: Dictionary = body_mgr.call("stow_carried_body_in_trunk", "player_1", "veh_honda_fit_01") as Dictionary
	_check(bool(stow_res["ok"]) and int(stow_res["trunk_count"]) == 1 and int(stow_res["trunk_capacity"]) == 1, "C3 body stowed in Honda Fit boot (1/1)")
	_check(not body_visual.visible, "C4 stowed body visual hidden when in trunk")

	# Trunk capacity limit (Honda Fit rejects 2nd body)
	var stow_full: Dictionary = body_mgr.call("stow_body_in_trunk", "body_civ_01", "veh_honda_fit_01") as Dictionary
	_check(not bool(stow_full["ok"]) and str(stow_full["reason"]) == "trunk_full", "C5 Honda Fit rejects 2nd body (trunk_full)")

	# Fireman carry non-lethal body leaves 0 blood trail
	var blood_before_nonlethal: int = _count_events("blood_trail")
	var carry_fireman: Dictionary = body_mgr.call("start_carry", "body_civ_01", "player_1", BodyManagerScript.CarryMode.FIREMAN_CARRY) as Dictionary
	_check(bool(carry_fireman["ok"]) and is_equal_approx(float(carry_fireman["speed_mult"]), 0.60) and bool(carry_fireman["blocks_weapon_draw"]), "C6 fireman carry starts at 0.60x speed and blocks weapon draw")
	body_mgr.call("update_carried_body_position", "player_1", Vector3(45.0, 0.0, 40.0))
	_check(_count_events("blood_trail") == blood_before_nonlethal, "C7 non-lethal body leaves zero blood trail")
	var drop_shadow: Dictionary = body_mgr.call("drop_body", "player_1", Vector3(45.0, 0.0, 40.0), 8.0, false) as Dictionary
	_check(bool(drop_shadow["ok"]) and bool(drop_shadow["concealed"]), "C8 dropping body in <15 lux shadow conceals it")

	# --- D: Patrol Discovery & SYS-03 Shadow Heat Integration ----------------
	shadow_heat.call("clear_heat", "test_reset")
	# Patrol walks right past trunk-stowed body and shadow-hidden non-lethal body -> 0 discovery, 0 heat!
	var found_hidden_1: Array[String] = body_mgr.call("check_patrol_discovery", Vector3(14.0, 0.0, 10.0), "zrp_patrol", true)
	var found_hidden_2: Array[String] = body_mgr.call("check_patrol_discovery", Vector3(45.0, 0.0, 40.0), "zrp_patrol", true)
	_check(found_hidden_1.is_empty() and found_hidden_2.is_empty() and float(shadow_heat.get("heat")) == 0.0, "D1 trunk-stowed and shadow-hidden non-lethal bodies prevent patrol discovery & Shadow Heat")

	# Exposed body IS discovered by ZRP patrol -> pushes heat >= 40 -> escalates to Tier 2 SILENT_ZRP_BOXIN
	body_mgr.call("register_body", "body_exposed_01", "syndicate_enforcer", Vector3(100.0, 0.0, 100.0), true, {"block_id": "cbd_core"})
	var found_exposed: Array[String] = body_mgr.call("check_patrol_discovery", Vector3(105.0, 0.0, 100.0), "zrp_patrol", false)
	_check(found_exposed.has("body_exposed_01") and float(shadow_heat.get("heat")) >= 40.0, "D2 exposed body discovered by ZRP patrol adds >=40 Shadow Heat")
	# Advance ShadowHeatDirector through Tier 1 (2.5s) and Tier 2 (2.5s)
	_advance_node(shadow_heat, 5.5)
	_check(int(shadow_heat.call("get_tier")) >= 2, "D3 exposed body discovery escalates SYS-03 Shadow Heat to Tier 2 (Silent ZRP Box-In)")

	# Corrupt ZRP roadblock trunk inspection catches stowed body
	shadow_heat.call("clear_heat", "test_reset")
	var inspect_res: Dictionary = body_mgr.call("inspect_vehicle_trunk", "veh_honda_fit_01", "zrp_roadblock", Vector3(14.0, 0.0, 10.0)) as Dictionary
	_check((inspect_res["bodies_found"] as Array).has("body_enforcer_01") and float(shadow_heat.get("heat")) >= 45.0, "D4 ZRP roadblock trunk inspection exposes stowed body and spikes Shadow Heat")

	# --- E: Physical Brass Policing & Forensic Risk Timers -------------------
	shadow_heat.call("clear_heat", "test_reset")
	var c1: Dictionary = brass_mgr.call("eject_casing", "9x19mm", Vector3(2.0, 0.0, 2.0), "cbd_core", "cz75_pre_b") as Dictionary
	var c2: Dictionary = brass_mgr.call("eject_casing", "7.62x25mm", Vector3(20.0, 0.0, 20.0), "cbd_core", "tokarev_tt33") as Dictionary
	var c3: Dictionary = brass_mgr.call("eject_casing", "12ga", Vector3(25.0, 0.0, 25.0), "graniteside", "shotgun_12ga") as Dictionary
	_check(not c1.is_empty() and not c2.is_empty() and not c3.is_empty(), "E1 fired brass casings persist on ground across calibers")
	_check(float(c1["forensic_timer_s"]) < float(c3["forensic_timer_s"]), "E2 Harare CBD forensic timer is faster than Graniteside industrial zone")

	# Must kneel to police brass
	var stand_attempt: Dictionary = brass_mgr.call("begin_policing_nearest", "player_1", Vector3(2.2, 0.0, 2.0), false) as Dictionary
	_check(not bool(stand_attempt["ok"]) and str(stand_attempt["reason"]) == "must_kneel", "E3 standing player cannot police brass (must kneel)")

	# Kneel & police c1 for 2.0s -> eliminates forensic trail
	var kneel_attempt: Dictionary = brass_mgr.call("begin_policing_nearest", "player_1", Vector3(2.2, 0.0, 2.0), true) as Dictionary
	_check(bool(kneel_attempt["ok"]) and str(kneel_attempt["casing_id"]) == str(c1["casing_id"]), "E4 kneeling player begins policing nearest 9x19mm brass")
	var mid_police: Dictionary = brass_mgr.call("advance_policing", "player_1", 1.0, true) as Dictionary
	_check(not bool(mid_police["completed"]), "E5 brass policing requires full 2.0s")
	var done_police: Dictionary = brass_mgr.call("advance_policing", "player_1", 1.1, true) as Dictionary
	_check(bool(done_police["completed"]) and int((brass_mgr.call("get_policed_brass_counts") as Dictionary).get("9x19mm", 0)) == 1, "E6 brass policing completes and collects 9x19mm casing")

	# Advance time past c2's CBD forensic timer -> c2 is swept (adds heat & +1.5 floor), c1 is already policed (no sweep)
	var c2_timer: float = float(c2["forensic_timer_s"])
	brass_mgr.call("advance", c2_timer + 1.0)
	_check(_count_events("forensic_sweep") == 1, "E7 unpoliced CBD 7.62x25mm brass triggers forensic sweep while policed 9x19mm does not")
	_check(float(shadow_heat.get("heat")) > 0.0, "E8 unpoliced brass sweep adds Shadow Heat to SYS-03")
	_check(is_equal_approx(float(brass_mgr.call("get_district_forensic_floor", "cbd_core")), 1.5), "E9 unpoliced CBD brass raises persistent cbd_core forensic heat floor")

	# Graniteside casing swept manually by Syndicate sweep -> adds heat, does NOT raise high-forensic floor
	var swept_gs: Array[String] = brass_mgr.call("trigger_forensic_sweep", "graniteside", Vector3(25.0, 0.0, 25.0), 10.0)
	_check(swept_gs.size() == 1 and is_equal_approx(float(brass_mgr.call("get_district_forensic_floor", "graniteside")), 0.0), "E10 Graniteside sweep triggers heat without high-forensic CBD/Avenues/Borrowdale floor penalty")

	print("-----------------------------------------------------------------")
	if _fail == 0:
		print("WPN06_LOOT_AND_BRASS_TEST_OK")
		quit(0)
	else:
		print("WPN06_LOOT_AND_BRASS_TEST_FAIL count=%d" % _fail)
		quit(1)

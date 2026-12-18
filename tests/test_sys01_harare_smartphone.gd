extends SceneTree
## Headless regression test for SYS-01 — In-Game Harare Smartphone UI.
## Run: godot --headless --path . --script res://tests/test_sys01_harare_smartphone.gd

const PhoneScene: PackedScene = preload("res://scenes/ui/harare_smartphone_ui.tscn")
const ZesaScript: Script = preload("res://scripts/systems/zesa_grid_controller.gd")
const HeatScript: Script = preload("res://scripts/systems/shadow_heat_director.gd")

var _fail: int = 0
var _events: Array[String] = []


func _check(ok: bool, label: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		_fail += 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== SYS-01 Harare Smartphone UI tests ===")

	# Mount SYS-02 ZesaGridController (registered in both zesa_grid_controller and zesa_grid_controllers)
	var zesa: Node = ZesaScript.new() as Node
	zesa.name = "ZesaGridController"
	zesa.set("auto_tick", false)
	zesa.set("seconds_per_game_hour", 600.0)
	zesa.add_to_group("zesa_grid_controllers")
	root.add_child(zesa)
	zesa.call("register_district", "cbd_core", [[22.0, 23.5]], {"id": "cbd_genset_01", "capacity_kva": 600.0})
	zesa.call("register_district", "avenues", [[18.0, 22.0]], {"id": "avenues_genset_01", "capacity_kva": 400.0})

	# Mount SYS-03 ShadowHeatDirector
	var heat: Node = HeatScript.new() as Node
	heat.name = "ShadowHeatDirector"
	heat.set("auto_tick", false)
	heat.set("escalation_delay_s", 0.0)
	heat.call("set_zesa_controller", zesa)
	root.add_child(heat)

	# Mount SYS-01 Harare Smartphone UI scene
	var phone: CanvasLayer = PhoneScene.instantiate() as CanvasLayer
	_check(phone != null, "A0 HarareSmartphoneUI scene instantiates as CanvasLayer")
	root.add_child(phone)

	# Connect signal recorders
	phone.connect("air_gap_mode_changed", func(enabled: bool) -> void: _events.append("air_gap:%s" % str(enabled)))
	phone.connect("minimap_visibility_requested", func(vis: bool) -> void: _events.append("minimap:%s" % str(vis)))
	phone.connect("imei_target_locked", func(tid: String, _pos: Vector2, _acc: float) -> void: _events.append("imei_lock:" + tid))
	phone.connect("burner_sim_swapped", func(_old_id: String, new_id: String, _imei: String) -> void: _events.append("sim_swap:" + new_id))
	phone.connect("cell_tower_lock_dropped", func() -> void: _events.append("tower_lock_dropped"))
	phone.connect("dialogue_choice_selected", func(cid: String, mid: String, ch: String) -> void: _events.append("choice:%s:%s:%s" % [cid, mid, ch]))

	# --- A: Scene & JSON bootstrap ---
	_check(phone.is_in_group("harare_smartphone"), "A1 phone joins harare_smartphone group")
	_check(phone.get_node_or_null("ZimTokFeed") != null, "A2 ZimTokFeed child node mounted")
	phone.call("set_phone_open", true)
	_check(bool(phone.get("is_phone_open")), "A3 phone opens cleanly")

	# --- B: Physical USD Cash Ledger (bills, rent, phone repairs) ---
	# Seeded bills: 1x100 + 2x50 + 5x20 + 3x10 + 3x5 + 2x2 + 1x1 = 350 USD
	_check(int(phone.call("get_cash_total_usd")) == 350, "B1 initial physical USD bill total is $350")
	_check(bool(phone.call("add_cash_bills", 20, 2, "kombi_side_job")), "B2 add_cash_bills adds 2x$20 bills")
	_check(int(phone.call("get_cash_total_usd")) == 390, "B3 total updated to $390 USD")
	_check(not bool(phone.call("spend_cash", 999, "invalid")), "B4 overspend rejected cleanly")
	_check(int(phone.call("get_rent_remaining_usd")) == 180, "B5 Flat 3B rent remaining is $180 USD")
	_check(bool(phone.call("pay_rent", 80)), "B6 partial rent payment succeeds")
	_check(int(phone.call("get_rent_remaining_usd")) == 100 and int(phone.call("get_cash_total_usd")) == 310, "B7 rent due=$100 & cash=$310 after $80 rent")
	var job_id: String = str(phone.call("log_repair_job", "Tendai", "Tecno Camon 20 Screen", 55, 25, "cbd_core"))
	var profit: int = int(phone.call("complete_repair_job", job_id))
	_check(profit == 30 and int(phone.call("get_cash_total_usd")) == 340, "B8 repair job logs & pays $30 USD net profit")

	# --- C: Air-Gap Mode & SYS-03 Viper's Sweep RF trace integration ---
	heat.call("set_player_seen", true, Vector3(10.0, 0.0, 20.0))
	heat.call("add_heat", 70.0, "test_sweep")
	heat.call("advance", 0.1)
	heat.call("advance", 0.1)
	heat.call("advance", 0.1)
	_check(int(heat.call("get_tier")) == 3, "C1 ShadowHeatDirector reaches Tier 3 Viper's Sweep")
	_check(bool(heat.get("rf_trace_active")), "C2 RF trace is active before Air-Gap Mode")

	phone.call("set_air_gap_mode", true)
	_check(bool(phone.get("air_gap_mode")), "C3 Air-Gap Mode enabled on phone")
	_check(not bool(phone.get("gps_enabled")) and not bool(phone.get("minimap_enabled")), "C4 Air-Gap kills GPS & minimap")
	_check(_events.has("minimap:false"), "C5 minimap_visibility_requested(false) emitted")
	_check(not bool(heat.get("rf_trace_active")), "C6 Air-Gap kills ShadowHeatDirector RF trace")
	_check(not bool(phone.call("start_imei_ping", "tinashe_redmi")), "C7 IMEI Ping Radar blocked while Air-Gap is ON")
	_check(not bool(phone.call("start_call", "tariro")), "C8 outgoing calls blocked while Air-Gap is ON")

	phone.call("set_air_gap_mode", false)
	_check(bool(phone.get("gps_enabled")) and bool(phone.get("minimap_enabled")), "C9 disabling Air-Gap restores GPS & minimap")
	_check(bool(heat.get("rf_trace_active")), "C10 RF trace resumes when Air-Gap disabled during Viper's Sweep")

	# --- D: IMEI Ping Radar 3-tower triangulation ---
	_check(bool(phone.call("start_imei_ping", "tinashe_redmi")), "D1 IMEI Ping Radar arms when online")
	for tower_idx: int in range(3):
		var true_deg: float = float(phone.call("get_true_tower_bearing_deg", tower_idx))
		var hit: bool = bool(phone.call("sample_tower_bearing", tower_idx, true_deg + 4.0))
		_check(hit, "D2.%d Harare cell tower %d bearing locks within tolerance" % [tower_idx, tower_idx])
	_check(bool(phone.get("radar_locked")), "D3 IMEI target locked after 3-tower triangulation")
	_check(_events.has("imei_lock:tinashe_redmi"), "D4 imei_target_locked signal emitted")
	_check(bool(phone.get("cell_tower_locked")), "D5 repeated active RF pings trigger cell_tower_locked")

	# --- E: Burner SIM Swap ---
	var old_sim: Dictionary = (phone.get("active_sim") as Dictionary).duplicate(true)
	var spare_before: int = int(phone.call("get_spare_sim_count"))
	var heat_before_swap: float = float(heat.get("heat"))
	_check(bool(phone.call("swap_burner_sim")), "E1 Burner SIM swap succeeds")
	var new_sim: Dictionary = phone.get("active_sim") as Dictionary
	_check(str(new_sim.get("sim_id", "")) != str(old_sim.get("sim_id", "")), "E2 active SIM ID rotated")
	_check(str(new_sim.get("imei", "")) != str(old_sim.get("imei", "")), "E3 active IMEI rotated")
	_check(int(phone.call("get_spare_sim_count")) == spare_before - 1, "E4 spare SIM pool decremented")
	_check(float(phone.get("rf_signature_exposure")) == 0.0 and not bool(phone.get("cell_tower_locked")), "E5 RF signature reset & cell-tower lock dropped")
	_check(_events.has("tower_lock_dropped"), "E6 cell_tower_lock_dropped signal emitted")
	_check(float(heat.get("heat")) < heat_before_swap, "E7 SIM swap applies ShadowHeat relief")

	# --- F: Calls & Texts Inbox ---
	var unread_start: int = int(phone.call("get_unread_message_count"))
	_check(unread_start >= 3, "F1 seeded Harare mission threads have unread messages")
	_check(bool(phone.call("reply_to_thread", "tariro", 0)), "F2 mission dialogue reply succeeds")
	_check(_events.has("choice:tariro:M01_FOURTH_STREET_PICKUP:accept_m01"), "F3 dialogue_choice_selected emitted with mission ID")
	_check(bool(phone.call("start_call", "tariro")), "F4 outgoing call to Tariro succeeds")
	phone.call("end_call")
	_check(str(phone.get("active_call_contact_id")) == "", "F5 call ends cleanly")

	# --- G: ZESA Schedule App & SYS-02 ZesaGridController integration ---
	heat.call("clear_heat", "zesa_test_setup")
	zesa.call("register_district", "industrial_west", [[20.0, 24.0]], {"id": "workington_genset_01", "capacity_kva": 800.0})
	phone.call("open_app", "zesa_schedule")
	var snap_before: Dictionary = phone.call("get_zesa_app_snapshot") as Dictionary
	var wrk_before: Dictionary = (snap_before.get("districts", {}) as Dictionary).get("industrial_west", {}) as Dictionary
	_check(bool(wrk_before.get("powered", false)), "G1 Workington feeder starts powered on ZESA app")

	zesa.call("sabotage_diesel", "workington_genset_01", true)
	zesa.call("trigger_zesa_blackout", "industrial_west", 45.0, "diesel_sabotage")
	var blind_rem: float = float(phone.call("get_feeder_countdown_s", "industrial_west"))
	_check(blind_rem > 11.0 and blind_rem <= 12.0, "G2 ZESA app reports 12s genset switchover blind-spot countdown (%.2fs)" % blind_rem)

	_advance_zesa(zesa, 12.2)
	var ext_rem: float = float(phone.call("get_feeder_countdown_s", "industrial_west"))
	_check(ext_rem > 85.0 and ext_rem <= 90.0, "G3 ZESA app tracks 90s extended blackout after contaminated diesel fail (%.2fs)" % ext_rem)

	# --- H: Live ZimTok Viral Skit Feed ---
	var zimtok: Node = phone.get_node("ZimTokFeed")
	_check(int(zimtok.call("get_feed_count")) >= 5, "H1 ZimTok loaded ambient + reactive Harare skits")
	var m01_skit: Dictionary = phone.call("notify_mission_completed", "M01_FOURTH_STREET_PICKUP", "cbd_core") as Dictionary
	_check(str(m01_skit.get("id", "")) == "zt_react_m01", "H2 ZimTok injects reactive Fourth Street skit on M01 completion")
	var top_skit: Dictionary = zimtok.call("get_current_skit") as Dictionary
	var likes_before: int = int(top_skit.get("likes", 0))
	var likes_after: int = int(zimtok.call("like_skit", str(top_skit.get("id", ""))))
	_check(likes_after == likes_before + 1, "H3 liking ZimTok skit increments counter")
	var trending: Array = zimtok.call("get_trending_hashtags", 3) as Array
	_check(trending.size() == 3, "H4 trending Harare hashtags computed")

	# Verify 100% Harare purity (zero Gweru references in feed or apps)
	var raw_apps: String = FileAccess.get_file_as_string("res://data/ui/sys01_smartphone_apps.json")
	var raw_skits: String = FileAccess.get_file_as_string("res://data/ui/sys01_zimtok_skits.json")
	_check(not raw_apps.to_lower().contains("gweru") and not raw_skits.to_lower().contains("gweru"), "H5 100% Harare purity verified (zero Gweru strings)")

	print("SYS01_HARARE_SMARTPHONE_TEST_%s (%d failed)" % ["OK" if _fail == 0 else "FAIL", _fail])
	quit(0 if _fail == 0 else 1)


func _advance_zesa(zesa: Node, seconds: float) -> void:
	var step: float = 0.05
	var left: float = seconds
	while left > 0.0:
		var d: float = minf(step, left)
		zesa.call("advance", d)
		left -= d

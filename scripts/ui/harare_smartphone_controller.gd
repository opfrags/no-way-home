class_name HarareSmartphoneController
extends CanvasLayer
## =============================================================================
## No Way Home — SYS-01: In-Game Harare Smartphone UI Controller
## -----------------------------------------------------------------------------
## Full Harare smartphone OS running on CanvasLayer with strict-typed GDScript:
##   1. Physical USD Cash Ledger (bill denominations, Flat 3B rent, repair jobs)
##   2. Air-Gap Mode Toggle (kills GPS/minimap & Viper's Sweep RF trace)
##   3. IMEI Ping Radar (3-tower Harare signal triangulation overlay/minigame)
##   4. Burner SIM Swap (rotates SIM/IMEI, resets RF signature, drops tower lock)
##   5. Calls & Texts Inbox (threaded mission dialogue & crew comms)
##   6. ZESA Schedule App (live Harare stage & feeder countdowns via SYS-02)
##   7. Live ZimTok Viral Skit Feed (reacts to missions, street events, ZESA)
##
## Integrations:
##   - Discovers & binds nodes in groups "zesa_grid_controllers" and
##     "zesa_grid_controller" (SYS-02 ZesaGridController)
##   - Discovers & binds nodes in group "shadow_heat_director"
##     (SYS-03 ShadowHeatDirector)
## =============================================================================

signal phone_toggled(is_open: bool)
signal app_changed(app_id: String)
signal cash_ledger_changed(total_usd: int, bills: Dictionary)
signal rent_paid(amount_usd: int, remaining_due_usd: int)
signal repair_job_completed(job_id: String, net_profit_usd: int)
signal air_gap_mode_changed(enabled: bool)
signal gps_state_changed(enabled: bool)
signal minimap_visibility_requested(visible: bool)
signal imei_ping_updated(target_id: String, signal_strength: float, confidence: float)
signal imei_target_locked(target_id: String, estimated_position: Vector2, accuracy_m: float)
signal rf_signature_spiked(amount: float, reason: String)
signal burner_sim_swapped(old_sim_id: String, new_sim_id: String, new_imei: String)
signal cell_tower_lock_dropped()
signal call_started(contact_id: String, contact_name: String)
signal call_ended(contact_id: String)
signal message_received(contact_id: String, message_id: String, body: String)
signal dialogue_choice_selected(contact_id: String, mission_id: String, choice_id: String)
signal zesa_stage_changed(stage: int, district_id: String)

const DEFAULT_APPS_JSON_PATH: String = "res://data/ui/sys01_smartphone_apps.json"
const BILL_DENOMINATIONS: Array[int] = [100, 50, 20, 10, 5, 2, 1]

@export var apps_json_path: String = DEFAULT_APPS_JSON_PATH
@export var toggle_key: Key = KEY_P
@export var start_open: bool = false
@export var auto_bind_world_systems: bool = true

# UI references (resolved safely so controller also works headless without .tscn)
@onready var phone_root: Control = get_node_or_null("PhoneRoot") as Control
@onready var phone_frame: PanelContainer = get_node_or_null("PhoneRoot/PhoneFrame") as PanelContainer
@onready var carrier_label: Label = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/StatusBar/CarrierLabel") as Label
@onready var clock_label: Label = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/StatusBar/ClockLabel") as Label
@onready var rf_badge_label: Label = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/StatusBar/RfBadgeLabel") as Label
@onready var close_button: Button = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/StatusBar/CloseButton") as Button
@onready var air_gap_button: Button = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/QuickStrip/AirGapToggleButton") as Button
@onready var sim_swap_button: Button = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/QuickStrip/SimSwapButton") as Button
@onready var tab_cash_button: Button = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/TabBar/CashTabButton") as Button
@onready var tab_comms_button: Button = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/TabBar/CommsTabButton") as Button
@onready var tab_zesa_button: Button = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/TabBar/ZesaTabButton") as Button
@onready var tab_radar_button: Button = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/TabBar/RadarTabButton") as Button
@onready var tab_sim_button: Button = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/TabBar/SimTabButton") as Button
@onready var tab_zimtok_button: Button = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/TabBar/ZimTokTabButton") as Button
@onready var app_content_vbox: VBoxContainer = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/ContentScroll/AppContentVBox") as VBoxContainer
@onready var radar_overlay_panel: PanelContainer = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/RadarOverlayPanel") as PanelContainer
@onready var radar_status_label: Label = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/RadarOverlayPanel/RadarVBox/RadarStatusLabel") as Label
@onready var radar_lock_bar: ProgressBar = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/RadarOverlayPanel/RadarVBox/RadarLockBar") as ProgressBar
@onready var footer_status_label: Label = get_node_or_null("PhoneRoot/PhoneFrame/Margin/RootVBox/FooterStatusLabel") as Label
@onready var zimtok_feed: ZimTokFeedController = get_node_or_null("ZimTokFeed") as ZimTokFeedController

# Phone UI state
var is_phone_open: bool = false
var active_app_id: String = "cash_ledger"
var app_definitions: Array[Dictionary] = []

# 1. Physical USD Cash Ledger state
var bill_counts: Dictionary = {100: 0, 50: 0, 20: 0, 10: 0, 5: 0, 2: 0, 1: 0}
var rent_property: String = "Flat 3B, Baines Ave (Avenues)"
var rent_landlord: String = "Baba Chipo"
var rent_monthly_due_usd: int = 280
var rent_paid_usd: int = 0
var repair_jobs: Array[Dictionary] = []
var ledger_history: Array[Dictionary] = []

# 2. Air-Gap & 4. Burner SIM state
var air_gap_mode: bool = false
var gps_enabled: bool = true
var minimap_enabled: bool = true
var cellular_connected: bool = true
var active_sim: Dictionary = {}
var spare_sim_pool: Array[Dictionary] = []
var rf_signature_exposure: float = 0.0
var cell_tower_locked: bool = false
var sim_swap_heat_relief: float = 12.0

# 3. IMEI Ping Radar state
var radar_towers: Array[Dictionary] = []
var radar_targets: Dictionary = {}
var active_radar_target_id: String = ""
var active_radar_target_pos: Vector2 = Vector2.ZERO
var radar_tower_locks: Dictionary = {}
var radar_signal_strength: float = 0.0
var radar_confidence: float = 0.0
var radar_locked: bool = false
var radar_lock_threshold: float = 0.85
var radar_bearing_tolerance_deg: float = 18.0
var rf_ping_heat_penalty: float = 4.0

# 5. Calls & Texts Inbox state
var contacts: Dictionary = {}
var threads: Dictionary = {}
var active_call_contact_id: String = ""
var _next_msg_seq: int = 100
var _next_job_seq: int = 100

# 6. ZESA Schedule App state
var zesa_stage: int = 2
var zesa_districts_meta: Dictionary = {}
var zesa_live_status: Dictionary = {}

# External system bindings
var _zesa_controller: Node = null
var _shadow_heat_director: Node = null
var _economy_manager: Node = null
var _shadow_heat_tier: int = 0
var _shadow_heat_value: float = 0.0


func _ready() -> void:
	add_to_group("harare_smartphone")
	add_to_group("zesa_power_consumer")
	_ensure_zimtok_feed()
	load_config_from_json(apps_json_path)
	_connect_ui_signals()
	if auto_bind_world_systems:
		discover_and_bind_world_systems()
	set_phone_open(start_open, false)
	_refresh_ui()


func _process(_delta: float) -> void:
	if is_instance_valid(_zesa_controller) and is_phone_open and active_app_id == "zesa_schedule":
		_sync_zesa_snapshots()
		_refresh_status_bar()


func _unhandled_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == toggle_key:
		toggle_phone()
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _ensure_zimtok_feed() -> void:
	if zimtok_feed == null:
		zimtok_feed = ZimTokFeedController.new()
		zimtok_feed.name = "ZimTokFeed"
		add_child(zimtok_feed)
	if not zimtok_feed.feed_updated.is_connected(_on_zimtok_feed_updated):
		zimtok_feed.feed_updated.connect(_on_zimtok_feed_updated)


# -----------------------------------------------------------------------------
# Config Loading
# -----------------------------------------------------------------------------

func load_config_from_json(json_path: String = DEFAULT_APPS_JSON_PATH) -> bool:
	if not FileAccess.file_exists(json_path):
		_seed_defaults()
		return false

	var raw_text: String = FileAccess.get_file_as_string(json_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		_seed_defaults()
		return false

	var root_dict: Dictionary = parsed as Dictionary
	_load_device_config(root_dict.get("device", {}) as Dictionary)
	_load_apps_config(root_dict.get("apps", []) as Array)
	_load_cash_config(root_dict.get("cash_ledger", {}) as Dictionary)
	_load_comms_config(root_dict.get("comms_seed", {}) as Dictionary)
	_load_radar_config(root_dict.get("imei_radar", {}) as Dictionary)
	_load_zesa_config(root_dict.get("zesa_feeders", {}) as Dictionary)
	return true


func _seed_defaults() -> void:
	active_sim = {
		"sim_id": "sim_econet_01",
		"carrier": "Econet 4G",
		"msisdn": "+263 77 284 9103",
		"iccid": "8926301000481920014",
		"imei": "358912094418271",
		"tower_zone": "cbd_core",
	}
	spare_sim_pool = [
		{
			"sim_id": "sim_netone_02",
			"carrier": "NetOne LTE",
			"msisdn": "+263 71 604 2289",
			"iccid": "8926302000719045521",
			"imei": "358912094419804",
			"tower_zone": "mbare",
		},
	]
	bill_counts = {100: 1, 50: 2, 20: 5, 10: 3, 5: 3, 2: 2, 1: 1}
	rent_monthly_due_usd = 280
	rent_paid_usd = 100
	radar_towers = [
		{"id": "tower_joina", "name": "Joina City Rooftop Mast", "district": "cbd_core", "position": Vector2(0.0, 0.0)},
		{"id": "tower_rbz", "name": "RBZ Tower Repeater", "district": "cbd_core", "position": Vector2(420.0, -180.0)},
		{"id": "tower_kopje", "name": "Harare Kopje Hill Sector", "district": "industrial_west", "position": Vector2(-360.0, 290.0)},
	]


func _load_device_config(device_cfg: Dictionary) -> void:
	var start_sim_raw: Variant = device_cfg.get("starting_sim", {})
	if start_sim_raw is Dictionary and not (start_sim_raw as Dictionary).is_empty():
		active_sim = (start_sim_raw as Dictionary).duplicate(true)
	spare_sim_pool.clear()
	var pool_raw: Variant = device_cfg.get("spare_sim_pool", [])
	if pool_raw is Array:
		for entry: Variant in (pool_raw as Array):
			if entry is Dictionary:
				spare_sim_pool.append((entry as Dictionary).duplicate(true))
	sim_swap_heat_relief = float(device_cfg.get("sim_swap_heat_relief", 12.0))


func _load_apps_config(apps_raw: Array) -> void:
	app_definitions.clear()
	for item: Variant in apps_raw:
		if item is Dictionary:
			app_definitions.append((item as Dictionary).duplicate(true))


func _load_cash_config(cash_cfg: Dictionary) -> void:
	bill_counts = {100: 0, 50: 0, 20: 0, 10: 0, 5: 0, 2: 0, 1: 0}
	var bills_raw: Variant = cash_cfg.get("starting_bills", {})
	if bills_raw is Dictionary:
		var bills_dict: Dictionary = bills_raw as Dictionary
		for denom: int in BILL_DENOMINATIONS:
			bill_counts[denom] = maxi(0, int(bills_dict.get(str(denom), 0)))

	var rent_raw: Variant = cash_cfg.get("rent_obligation", {})
	if rent_raw is Dictionary:
		var r: Dictionary = rent_raw as Dictionary
		rent_property = str(r.get("property", rent_property))
		rent_landlord = str(r.get("landlord", rent_landlord))
		rent_monthly_due_usd = maxi(0, int(r.get("monthly_due_usd", 280)))
		rent_paid_usd = clampi(int(r.get("paid_usd", 0)), 0, rent_monthly_due_usd)

	repair_jobs.clear()
	var jobs_raw: Variant = cash_cfg.get("initial_repair_jobs", [])
	if jobs_raw is Array:
		for job: Variant in (jobs_raw as Array):
			if job is Dictionary:
				repair_jobs.append((job as Dictionary).duplicate(true))


func _load_comms_config(comms_cfg: Dictionary) -> void:
	contacts.clear()
	var contacts_raw: Variant = comms_cfg.get("contacts", [])
	if contacts_raw is Array:
		for c: Variant in (contacts_raw as Array):
			if c is Dictionary:
				var cdict: Dictionary = (c as Dictionary).duplicate(true)
				var cid: String = str(cdict.get("id", ""))
				if cid != "":
					contacts[cid] = cdict

	threads.clear()
	var threads_raw: Variant = comms_cfg.get("threads", [])
	if threads_raw is Array:
		for t: Variant in (threads_raw as Array):
			if t is Dictionary:
				var tdict: Dictionary = (t as Dictionary).duplicate(true)
				var cid: String = str(tdict.get("contact_id", ""))
				if cid != "":
					threads[cid] = tdict


func _load_radar_config(radar_cfg: Dictionary) -> void:
	radar_towers.clear()
	var towers_raw: Variant = radar_cfg.get("towers", [])
	if towers_raw is Array:
		for t: Variant in (towers_raw as Array):
			if t is Dictionary:
				var td: Dictionary = (t as Dictionary).duplicate(true)
				var pos_arr: Variant = td.get("position", [0.0, 0.0])
				if pos_arr is Array and (pos_arr as Array).size() >= 2:
					var pa: Array = pos_arr as Array
					td["position"] = Vector2(float(pa[0]), float(pa[1]))
				else:
					td["position"] = Vector2.ZERO
				radar_towers.append(td)

	radar_targets.clear()
	var targets_raw: Variant = radar_cfg.get("default_targets", [])
	if targets_raw is Array:
		for tg: Variant in (targets_raw as Array):
			if tg is Dictionary:
				var tgd: Dictionary = (tg as Dictionary).duplicate(true)
				var pos_arr: Variant = tgd.get("position", [0.0, 0.0])
				if pos_arr is Array and (pos_arr as Array).size() >= 2:
					var pa: Array = pos_arr as Array
					tgd["position"] = Vector2(float(pa[0]), float(pa[1]))
				else:
					tgd["position"] = Vector2.ZERO
				var tid: String = str(tgd.get("id", ""))
				if tid != "":
					radar_targets[tid] = tgd

	radar_lock_threshold = float(radar_cfg.get("lock_confidence_threshold", 0.85))
	radar_bearing_tolerance_deg = float(radar_cfg.get("bearing_tolerance_deg", 18.0))
	rf_ping_heat_penalty = float(radar_cfg.get("rf_ping_heat_penalty", 4.0))


func _load_zesa_config(zesa_cfg: Dictionary) -> void:
	zesa_stage = int(zesa_cfg.get("default_stage", 2))
	zesa_districts_meta.clear()
	zesa_live_status.clear()
	var dists_raw: Variant = zesa_cfg.get("districts", [])
	if dists_raw is Array:
		for d: Variant in (dists_raw as Array):
			if d is Dictionary:
				var dd: Dictionary = (d as Dictionary).duplicate(true)
				var did: String = str(dd.get("district_id", ""))
				if did != "":
					zesa_districts_meta[did] = dd
					zesa_live_status[did] = {
						"district_id": did,
						"display_name": str(dd.get("display_name", did)),
						"feeder_code": str(dd.get("feeder_code", "")),
						"powered": true,
						"power_source": "grid",
						"blind_spot_active": false,
						"blind_spot_remaining": 0.0,
						"blackout_remaining": 0.0,
						"diesel_contaminated": false,
					}


# -----------------------------------------------------------------------------
# World System Discovery & Wiring (SYS-02 ZESA & SYS-03 Shadow Heat)
# -----------------------------------------------------------------------------

func discover_and_bind_world_systems() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	# SYS-02 ZesaGridController (supports both "zesa_grid_controllers" and "zesa_grid_controller")
	var zesa_nodes: Array[Node] = []
	for n: Node in tree.get_nodes_in_group("zesa_grid_controllers"):
		zesa_nodes.append(n)
	for n: Node in tree.get_nodes_in_group("zesa_grid_controller"):
		if not zesa_nodes.has(n):
			zesa_nodes.append(n)
	if not zesa_nodes.is_empty():
		bind_zesa_controller(zesa_nodes[0])

	# SYS-03 ShadowHeatDirector
	var heat_nodes: Array[Node] = tree.get_nodes_in_group("shadow_heat_director")
	if not heat_nodes.is_empty():
		bind_shadow_heat_director(heat_nodes[0])


func bind_zesa_controller(controller: Node) -> void:
	if controller == null:
		return
	_zesa_controller = controller
	if controller.has_signal("district_power_changed") and not controller.is_connected("district_power_changed", _on_zesa_district_power_changed):
		controller.connect("district_power_changed", _on_zesa_district_power_changed)
	if controller.has_signal("blackout_started") and not controller.is_connected("blackout_started", _on_zesa_blackout_started):
		controller.connect("blackout_started", _on_zesa_blackout_started)
	if controller.has_signal("blackout_ended") and not controller.is_connected("blackout_ended", _on_zesa_blackout_ended):
		controller.connect("blackout_ended", _on_zesa_blackout_ended)
	if controller.has_signal("switchover_started") and not controller.is_connected("switchover_started", _on_zesa_switchover_started):
		controller.connect("switchover_started", _on_zesa_switchover_started)
	if controller.has_signal("generator_online") and not controller.is_connected("generator_online", _on_zesa_generator_online):
		controller.connect("generator_online", _on_zesa_generator_online)
	if controller.has_signal("generator_failed") and not controller.is_connected("generator_failed", _on_zesa_generator_failed):
		controller.connect("generator_failed", _on_zesa_generator_failed)
	if controller.has_signal("blind_spot_changed") and not controller.is_connected("blind_spot_changed", _on_zesa_blind_spot_changed):
		controller.connect("blind_spot_changed", _on_zesa_blind_spot_changed)
	_sync_zesa_snapshots()
	_refresh_ui()


func bind_shadow_heat_director(director: Node) -> void:
	if director == null:
		return
	_shadow_heat_director = director
	if director.has_signal("heat_changed") and not director.is_connected("heat_changed", _on_shadow_heat_changed):
		director.connect("heat_changed", _on_shadow_heat_changed)
	if director.has_signal("tier_changed") and not director.is_connected("tier_changed", _on_shadow_tier_changed):
		director.connect("tier_changed", _on_shadow_tier_changed)
	if director.has_signal("sweep_dispatched") and not director.is_connected("sweep_dispatched", _on_shadow_sweep_dispatched):
		director.connect("sweep_dispatched", _on_shadow_sweep_dispatched)
	if director.has_signal("air_gap_required") and not director.is_connected("air_gap_required", _on_shadow_air_gap_required):
		director.connect("air_gap_required", _on_shadow_air_gap_required)
	if director.has_signal("citywide_blackout_requested") and not director.is_connected("citywide_blackout_requested", _on_shadow_citywide_blackout):
		director.connect("citywide_blackout_requested", _on_shadow_citywide_blackout)
	if director.has_method("set_air_gap_mode"):
		director.call("set_air_gap_mode", air_gap_mode)
	_refresh_ui()


func bind_economy_manager(manager: Node) -> void:
	_economy_manager = manager


## ZESA consumer group hook (compatible with SYS-02 zesa_power_consumer group).
func set_district_power(district_id: String, powered: bool) -> void:
	if not zesa_live_status.has(district_id):
		zesa_live_status[district_id] = {
			"district_id": district_id,
			"display_name": district_id.capitalize(),
			"feeder_code": "HRE-" + district_id.to_upper(),
			"powered": powered,
			"power_source": "grid" if powered else "none",
			"blind_spot_active": false,
			"blind_spot_remaining": 0.0,
			"blackout_remaining": 0.0,
			"diesel_contaminated": false,
		}
	else:
		(zesa_live_status[district_id] as Dictionary)["powered"] = powered
	_refresh_ui()


# -----------------------------------------------------------------------------
# Open / Close / Navigation
# -----------------------------------------------------------------------------

func toggle_phone() -> void:
	set_phone_open(not is_phone_open)


func set_phone_open(open: bool, emit_flag: bool = true) -> void:
	is_phone_open = open
	visible = open
	if phone_root != null:
		phone_root.visible = open
	if open:
		_sync_zesa_snapshots()
		_refresh_ui()
	if emit_flag:
		phone_toggled.emit(is_phone_open)


func open_app(app_id: String) -> void:
	active_app_id = app_id
	if app_id == "zimtok" and zimtok_feed != null:
		zimtok_feed.mark_all_viewed()
	if app_id == "zesa_schedule":
		_sync_zesa_snapshots()
	app_changed.emit(app_id)
	_refresh_ui()


# -----------------------------------------------------------------------------
# 1. Physical USD Cash Ledger (Bills, Rent & Phone Repairs)
# -----------------------------------------------------------------------------

func get_cash_total_usd() -> int:
	var total: int = 0
	for denom: int in BILL_DENOMINATIONS:
		total += denom * int(bill_counts.get(denom, 0))
	return total


func get_bill_breakdown() -> Dictionary:
	return bill_counts.duplicate(true)


func add_cash_bills(denomination: int, count: int, note: String = "cash_in") -> bool:
	if count <= 0 or not BILL_DENOMINATIONS.has(denomination):
		return false
	bill_counts[denomination] = int(bill_counts.get(denomination, 0)) + count
	var amount: int = denomination * count
	_record_ledger_entry("cash_in", amount, note)
	if is_instance_valid(_economy_manager) and _economy_manager.has_method("add_cash"):
		_economy_manager.call("add_cash", amount, note)
	cash_ledger_changed.emit(get_cash_total_usd(), get_bill_breakdown())
	_refresh_ui()
	return true


func add_cash_amount(amount_usd: int, note: String = "payout") -> bool:
	if amount_usd <= 0:
		return false
	var remaining: int = amount_usd
	for denom: int in BILL_DENOMINATIONS:
		var qty: int = remaining / denom
		if qty > 0:
			bill_counts[denom] = int(bill_counts.get(denom, 0)) + qty
			remaining -= qty * denom
	_record_ledger_entry("cash_in", amount_usd, note)
	if is_instance_valid(_economy_manager) and _economy_manager.has_method("add_cash"):
		_economy_manager.call("add_cash", amount_usd, note)
	cash_ledger_changed.emit(get_cash_total_usd(), get_bill_breakdown())
	_refresh_ui()
	return true


func spend_cash(amount_usd: int, category: String = "expense", note: String = "") -> bool:
	if amount_usd <= 0 or get_cash_total_usd() < amount_usd:
		return false
	var new_total: int = get_cash_total_usd() - amount_usd
	# Re-pack physical USD denominations cleanly (simulates making change at shop/rank)
	var rem: int = new_total
	for denom: int in BILL_DENOMINATIONS:
		var qty: int = rem / denom
		bill_counts[denom] = qty
		rem -= qty * denom
	_record_ledger_entry(category, -amount_usd, note if note != "" else category)
	cash_ledger_changed.emit(get_cash_total_usd(), get_bill_breakdown())
	_refresh_ui()
	return true


func get_rent_remaining_usd() -> int:
	return maxi(0, rent_monthly_due_usd - rent_paid_usd)


func pay_rent(amount_usd: int) -> bool:
	var due: int = get_rent_remaining_usd()
	if amount_usd <= 0 or due <= 0:
		return false
	var payment: int = mini(amount_usd, due)
	if not spend_cash(payment, "rent", "Rent payment to " + rent_landlord):
		return false
	rent_paid_usd += payment
	rent_paid.emit(payment, get_rent_remaining_usd())
	_set_footer_status("Paid $%d USD rent (%s). Remaining: $%d USD." % [payment, rent_property, get_rent_remaining_usd()])
	_refresh_ui()
	return true


func log_repair_job(client: String, device: String, fee_usd: int, parts_cost_usd: int, district: String = "cbd_core") -> String:
	var job_id: String = "rep_%03d" % _next_job_seq
	_next_job_seq += 1
	repair_jobs.append({
		"job_id": job_id,
		"client": client,
		"device": device,
		"fee_usd": maxi(0, fee_usd),
		"parts_cost_usd": maxi(0, parts_cost_usd),
		"status": "in_progress",
		"district": district,
	})
	_refresh_ui()
	return job_id


func complete_repair_job(job_id: String) -> int:
	for job: Dictionary in repair_jobs:
		if str(job.get("job_id", "")) == job_id and str(job.get("status", "")) != "completed":
			job["status"] = "completed"
			var fee: int = int(job.get("fee_usd", 0))
			var parts: int = int(job.get("parts_cost_usd", 0))
			var net_profit: int = maxi(0, fee - parts)
			if net_profit > 0:
				add_cash_amount(net_profit, "repair:" + job_id)
			repair_job_completed.emit(job_id, net_profit)
			_set_footer_status("Repair %s complete (+$%d USD net)." % [job_id, net_profit])
			_refresh_ui()
			return net_profit
	return -1


func _record_ledger_entry(category: String, amount_usd: int, note: String) -> void:
	ledger_history.push_front({
		"category": category,
		"amount_usd": amount_usd,
		"note": note,
		"balance_after_usd": get_cash_total_usd(),
	})
	if ledger_history.size() > 25:
		ledger_history.pop_back()


# -----------------------------------------------------------------------------
# 2. Air-Gap Mode Toggle (Integrates with SYS-03 ShadowHeatDirector)
# -----------------------------------------------------------------------------

func toggle_air_gap_mode() -> bool:
	return set_air_gap_mode(not air_gap_mode)


func set_air_gap_mode(enabled: bool) -> bool:
	if air_gap_mode == enabled:
		return air_gap_mode
	air_gap_mode = enabled
	gps_enabled = not enabled
	minimap_enabled = not enabled
	cellular_connected = not enabled

	if enabled and active_call_contact_id != "":
		end_call()

	if zimtok_feed != null:
		zimtok_feed.set_network_offline(enabled)

	if is_instance_valid(_shadow_heat_director) and _shadow_heat_director.has_method("set_air_gap_mode"):
		_shadow_heat_director.call("set_air_gap_mode", enabled)

	air_gap_mode_changed.emit(enabled)
	gps_state_changed.emit(gps_enabled)
	minimap_visibility_requested.emit(minimap_enabled)
	_set_footer_status(
		"AIR-GAP ON: GPS/Minimap killed, RF trace blocked." if enabled else "AIR-GAP OFF: Cellular & GPS online."
	)
	_refresh_ui()
	return air_gap_mode


# -----------------------------------------------------------------------------
# 3. IMEI Ping Radar (3-Tower Harare Signal Triangulation Minigame)
# -----------------------------------------------------------------------------

func start_imei_ping(target_id: String, custom_position: Vector2 = Vector2.INF) -> bool:
	if air_gap_mode:
		_set_footer_status("IMEI Radar blocked: disable Air-Gap Mode to transmit ping.")
		return false

	var target_pos: Vector2 = custom_position
	if target_pos == Vector2.INF:
		if radar_targets.has(target_id):
			var tg: Dictionary = radar_targets[target_id] as Dictionary
			target_pos = tg.get("position", Vector2(120.0, 80.0)) as Vector2
		else:
			target_pos = Vector2(120.0, 80.0)

	active_radar_target_id = target_id
	active_radar_target_pos = target_pos
	radar_tower_locks.clear()
	radar_signal_strength = 0.25
	radar_confidence = 0.0
	radar_locked = false

	_apply_rf_ping_exposure("imei_ping_start")
	imei_ping_updated.emit(active_radar_target_id, radar_signal_strength, radar_confidence)
	_set_footer_status("IMEI Ping armed for %s — align 3 Harare cell towers." % target_id)
	_refresh_ui()
	return true


## Submits a bearing (degrees 0..360) from one of the 3 Harare cell towers.
## Returns true if the bearing falls within tolerance of the target's true angle.
func sample_tower_bearing(tower_index: int, bearing_deg: float) -> bool:
	if air_gap_mode or active_radar_target_id == "":
		return false
	if tower_index < 0 or tower_index >= radar_towers.size():
		return false

	var tower: Dictionary = radar_towers[tower_index]
	var tower_pos: Vector2 = tower.get("position", Vector2.ZERO) as Vector2
	var delta_vec: Vector2 = active_radar_target_pos - tower_pos
	var true_bearing_deg: float = fposmod(rad_to_deg(delta_vec.angle()), 360.0)
	var candidate_deg: float = fposmod(bearing_deg, 360.0)
	var angle_err: float = absf(wrapf(candidate_deg - true_bearing_deg, -180.0, 180.0))

	var accuracy_ratio: float = clampf(1.0 - (angle_err / maxf(radar_bearing_tolerance_deg * 2.0, 1.0)), 0.0, 1.0)
	radar_signal_strength = clampf(0.25 + 0.75 * accuracy_ratio, 0.0, 1.0)

	var matched: bool = angle_err <= radar_bearing_tolerance_deg
	if matched:
		radar_tower_locks[str(tower.get("id", "tower_%d" % tower_index))] = {
			"bearing_deg": candidate_deg,
			"error_deg": angle_err,
		}

	var locked_towers: int = radar_tower_locks.size()
	var total_towers: int = maxi(1, radar_towers.size())
	radar_confidence = clampf(float(locked_towers) / float(total_towers), 0.0, 1.0)
	_apply_rf_ping_exposure("imei_tower_sample")
	imei_ping_updated.emit(active_radar_target_id, radar_signal_strength, radar_confidence)

	if not radar_locked and radar_confidence >= radar_lock_threshold:
		radar_locked = true
		var accuracy_m: float = clampf(15.0 + angle_err * 1.5, 5.0, 60.0)
		imei_target_locked.emit(active_radar_target_id, active_radar_target_pos, accuracy_m)
		_set_footer_status("IMEI LOCKED: %s (±%.0fm)" % [active_radar_target_id, accuracy_m])

	_refresh_ui()
	return matched


func get_true_tower_bearing_deg(tower_index: int) -> float:
	if tower_index < 0 or tower_index >= radar_towers.size():
		return 0.0
	var tower_pos: Vector2 = (radar_towers[tower_index] as Dictionary).get("position", Vector2.ZERO) as Vector2
	return fposmod(rad_to_deg((active_radar_target_pos - tower_pos).angle()), 360.0)


func _apply_rf_ping_exposure(reason: String) -> void:
	rf_signature_exposure = clampf(rf_signature_exposure + 18.0, 0.0, 100.0)
	if rf_signature_exposure >= 60.0:
		cell_tower_locked = true
	rf_signature_spiked.emit(18.0, reason)
	if is_instance_valid(_shadow_heat_director) and _shadow_heat_tier >= 3 and not air_gap_mode:
		if _shadow_heat_director.has_method("add_heat"):
			_shadow_heat_director.call("add_heat", rf_ping_heat_penalty, reason)


# -----------------------------------------------------------------------------
# 4. Burner SIM Swap (Resets RF Signature & Drops Cell-Tower Lock)
# -----------------------------------------------------------------------------

func get_spare_sim_count() -> int:
	return spare_sim_pool.size()


func add_spare_sim(sim_record: Dictionary) -> void:
	if sim_record.has("sim_id"):
		spare_sim_pool.append(sim_record.duplicate(true))
		_refresh_ui()


func swap_burner_sim() -> bool:
	if spare_sim_pool.is_empty():
		_set_footer_status("No spare burner SIMs left! Visit Mbare Musika fence.")
		return false

	var old_sim_id: String = str(active_sim.get("sim_id", "unknown"))
	var next_sim: Dictionary = spare_sim_pool.pop_front() as Dictionary
	active_sim = next_sim
	rf_signature_exposure = 0.0
	var had_lock: bool = cell_tower_locked
	cell_tower_locked = false

	if is_instance_valid(_shadow_heat_director) and _shadow_heat_director.has_method("add_heat"):
		_shadow_heat_director.call("add_heat", -sim_swap_heat_relief, "burner_sim_swap")

	burner_sim_swapped.emit(old_sim_id, str(active_sim.get("sim_id", "")), str(active_sim.get("imei", "")))
	if had_lock:
		cell_tower_lock_dropped.emit()
	_set_footer_status("SIM swapped -> %s (%s). RF trace reset." % [
		str(active_sim.get("carrier", "HarareNet")),
		str(active_sim.get("msisdn", "")),
	])
	_refresh_ui()
	return true


# -----------------------------------------------------------------------------
# 5. Calls & Texts Inbox (Mission Dialogue Threads)
# -----------------------------------------------------------------------------

func get_unread_message_count() -> int:
	var count: int = 0
	for cid: Variant in threads.keys():
		var thread_dict: Dictionary = threads[cid] as Dictionary
		var msgs: Variant = thread_dict.get("messages", [])
		if msgs is Array:
			for m: Variant in (msgs as Array):
				if m is Dictionary and not bool((m as Dictionary).get("read", false)):
					count += 1
	return count


func receive_message(contact_id: String, body: String, mission_id: String = "", choices: Array = []) -> String:
	var msg_id: String = "msg_%04d" % _next_msg_seq
	_next_msg_seq += 1
	if not threads.has(contact_id):
		threads[contact_id] = {
			"contact_id": contact_id,
			"mission_id": mission_id,
			"messages": [],
		}
	var thread_dict: Dictionary = threads[contact_id] as Dictionary
	if mission_id != "":
		thread_dict["mission_id"] = mission_id
	var msg: Dictionary = {
		"id": msg_id,
		"sender": contact_id,
		"timestamp": _format_clock_hhmm(),
		"body": body,
		"read": false,
		"choices": choices.duplicate(true),
	}
	(thread_dict["messages"] as Array).append(msg)
	message_received.emit(contact_id, msg_id, body)
	_refresh_ui()
	return msg_id


func mark_thread_read(contact_id: String) -> void:
	if not threads.has(contact_id):
		return
	var thread_dict: Dictionary = threads[contact_id] as Dictionary
	var msgs: Variant = thread_dict.get("messages", [])
	if msgs is Array:
		for m: Variant in (msgs as Array):
			if m is Dictionary:
				(m as Dictionary)["read"] = true
	_refresh_ui()


func reply_to_thread(contact_id: String, choice_index: int) -> bool:
	if air_gap_mode:
		_set_footer_status("Cannot send SMS in Air-Gap Mode.")
		return false
	if not threads.has(contact_id):
		return false
	var thread_dict: Dictionary = threads[contact_id] as Dictionary
	var msgs: Array = thread_dict.get("messages", []) as Array
	if msgs.is_empty():
		return false
	var last_msg: Dictionary = msgs[msgs.size() - 1] as Dictionary
	var choices: Array = last_msg.get("choices", []) as Array
	if choice_index < 0 or choice_index >= choices.size():
		return false

	var chosen: Dictionary = choices[choice_index] as Dictionary
	var choice_id: String = str(chosen.get("id", "reply"))
	var choice_label: String = str(chosen.get("label", ""))
	last_msg["read"] = true
	last_msg["choices"] = []
	msgs.append({
		"id": "msg_%04d" % _next_msg_seq,
		"sender": "player",
		"timestamp": _format_clock_hhmm(),
		"body": choice_label,
		"read": true,
		"choices": [],
	})
	_next_msg_seq += 1

	var mission_id: String = str(thread_dict.get("mission_id", ""))
	dialogue_choice_selected.emit(contact_id, mission_id, choice_id)
	_set_footer_status("Sent reply to %s." % _get_contact_name(contact_id))
	_refresh_ui()
	return true


func start_call(contact_id: String) -> bool:
	if air_gap_mode:
		_set_footer_status("Call failed: Air-Gap Mode active.")
		return false
	if not contacts.has(contact_id):
		return false
	active_call_contact_id = contact_id
	var cname: String = _get_contact_name(contact_id)
	call_started.emit(contact_id, cname)
	_set_footer_status("On call with %s..." % cname)
	_refresh_ui()
	return true


func end_call() -> void:
	if active_call_contact_id == "":
		return
	var ended_id: String = active_call_contact_id
	active_call_contact_id = ""
	call_ended.emit(ended_id)
	_set_footer_status("Call ended.")
	_refresh_ui()


func _get_contact_name(contact_id: String) -> String:
	if contacts.has(contact_id):
		return str((contacts[contact_id] as Dictionary).get("name", contact_id.capitalize()))
	return contact_id.capitalize()


# -----------------------------------------------------------------------------
# 6. ZESA Schedule App (Integrates with SYS-02 ZesaGridController)
# -----------------------------------------------------------------------------

func get_zesa_app_snapshot() -> Dictionary:
	_sync_zesa_snapshots()
	return {
		"stage": zesa_stage,
		"time_hours": _get_zesa_time_hours(),
		"districts": zesa_live_status.duplicate(true),
	}


func get_feeder_countdown_s(district_id: String) -> float:
	_sync_zesa_snapshots()
	if not zesa_live_status.has(district_id):
		return 0.0
	var st: Dictionary = zesa_live_status[district_id] as Dictionary
	var blind_rem: float = float(st.get("blind_spot_remaining", 0.0))
	if bool(st.get("blind_spot_active", false)) and blind_rem > 0.0:
		return blind_rem
	return float(st.get("blackout_remaining", 0.0))


func _sync_zesa_snapshots() -> void:
	if not is_instance_valid(_zesa_controller):
		return
	if not _zesa_controller.has_method("get_registered_districts") or not _zesa_controller.has_method("get_state_snapshot"):
		return
	var districts: PackedStringArray = _zesa_controller.call("get_registered_districts") as PackedStringArray
	var dark_count: int = 0
	for district_id: String in districts:
		var snap: Dictionary = _zesa_controller.call("get_state_snapshot", district_id) as Dictionary
		if snap.is_empty():
			continue
		var meta: Dictionary = zesa_districts_meta.get(district_id, {}) as Dictionary
		var powered: bool = bool(snap.get("powered", true))
		if not powered:
			dark_count += 1
		var blackout_rem: float = float(snap.get("extended_remaining", 0.0)) if bool(snap.get("extended_blackout", false)) else float(snap.get("manual_blackout_remaining", 0.0))
		zesa_live_status[district_id] = {
			"district_id": district_id,
			"display_name": str(meta.get("display_name", district_id.replace("_", " ").capitalize())),
			"feeder_code": str(meta.get("feeder_code", "HRE-" + district_id.to_upper())),
			"powered": powered,
			"power_source": str(snap.get("power_source", "grid")),
			"blind_spot_active": bool(snap.get("blind_spot_active", false)),
			"blind_spot_remaining": float(snap.get("blind_spot_remaining", 0.0)),
			"blackout_remaining": blackout_rem,
			"diesel_contaminated": bool(snap.get("diesel_contaminated", false)),
		}
	if districts.size() > 0:
		var computed_stage: int = 4 if dark_count == districts.size() and dark_count > 0 else clampi(1 + dark_count, 1, 4)
		if computed_stage != zesa_stage:
			zesa_stage = computed_stage
			zesa_stage_changed.emit(zesa_stage, "citywide" if dark_count == districts.size() else "")


func _get_zesa_time_hours() -> float:
	if is_instance_valid(_zesa_controller):
		var t: Variant = _zesa_controller.get("time_hours")
		if t != null:
			return float(t)
	return 12.0


func _format_clock_hhmm() -> String:
	var h_float: float = _get_zesa_time_hours()
	var h: int = int(floorf(h_float)) % 24
	var m: int = int(floorf((h_float - floorf(h_float)) * 60.0)) % 60
	return "%02d:%02d" % [h, m]


# -----------------------------------------------------------------------------
# 7. ZimTok Event Hooks
# -----------------------------------------------------------------------------

func notify_mission_completed(mission_id: String, district_id: String = "cbd_core") -> Dictionary:
	if zimtok_feed == null:
		return {}
	return zimtok_feed.on_mission_completed(mission_id, district_id)


func notify_street_event(event_type: String, district_id: String = "cbd_core", detail: String = "") -> Dictionary:
	if zimtok_feed == null:
		return {}
	return zimtok_feed.on_street_event(event_type, district_id, detail)


# -----------------------------------------------------------------------------
# Signal Handlers from SYS-02 & SYS-03
# -----------------------------------------------------------------------------

func _on_zesa_district_power_changed(district_id: String, _powered: bool, _source: String) -> void:
	_sync_zesa_snapshots()
	zesa_stage_changed.emit(zesa_stage, district_id)
	_refresh_ui()


func _on_zesa_blackout_started(district_id: String, duration_s: float, reason: String) -> void:
	_sync_zesa_snapshots()
	if zimtok_feed != null:
		zimtok_feed.on_zesa_blackout_started(district_id, duration_s, reason)
	_refresh_ui()


func _on_zesa_blackout_ended(_district_id: String, _reason: String) -> void:
	_sync_zesa_snapshots()
	_refresh_ui()


func _on_zesa_switchover_started(_district_id: String, _genset_id: String, _blind_spot_s: float) -> void:
	_sync_zesa_snapshots()
	_refresh_ui()


func _on_zesa_generator_online(_district_id: String, _genset_id: String) -> void:
	_sync_zesa_snapshots()
	_refresh_ui()


func _on_zesa_generator_failed(district_id: String, _genset_id: String, _reason: String) -> void:
	_sync_zesa_snapshots()
	if zimtok_feed != null:
		zimtok_feed.on_street_event("diesel_sabotage", district_id)
	_refresh_ui()


func _on_zesa_blind_spot_changed(_district_id: String, _active: bool) -> void:
	_sync_zesa_snapshots()
	_refresh_ui()


func _on_shadow_heat_changed(heat: float, tier: int) -> void:
	_shadow_heat_value = heat
	_shadow_heat_tier = tier
	_refresh_status_bar()


func _on_shadow_tier_changed(previous_tier: int, new_tier: int, reason: String) -> void:
	_shadow_heat_tier = new_tier
	if new_tier >= 3 and not air_gap_mode:
		cell_tower_locked = true
		rf_signature_exposure = maxf(rf_signature_exposure, 75.0)
	if zimtok_feed != null:
		zimtok_feed.on_shadow_heat_tier_changed(previous_tier, new_tier, reason)
	_refresh_ui()


func _on_shadow_sweep_dispatched(_squad_id: String, _target: Vector3) -> void:
	if not air_gap_mode:
		cell_tower_locked = true
		_set_footer_status("WARNING: Viper's Sweep RF trace active! Enable Air-Gap Mode.")
	_refresh_ui()


func _on_shadow_air_gap_required(active: bool) -> void:
	if active and not air_gap_mode:
		_set_footer_status("ALERT: Enable Air-Gap Mode to break Viper's Sweep RF lock!")
	_refresh_status_bar()


func _on_shadow_citywide_blackout(_duration_s: float) -> void:
	zesa_stage = 4
	zesa_stage_changed.emit(4, "citywide")
	_refresh_ui()


func _on_zimtok_feed_updated(_total_count: int) -> void:
	if active_app_id == "zimtok":
		_refresh_ui()


# -----------------------------------------------------------------------------
# UI Wiring & Rendering
# -----------------------------------------------------------------------------

func _connect_ui_signals() -> void:
	if close_button != null and not close_button.pressed.is_connected(_on_close_pressed):
		close_button.pressed.connect(_on_close_pressed)
	if air_gap_button != null and not air_gap_button.pressed.is_connected(_on_air_gap_button_pressed):
		air_gap_button.pressed.connect(_on_air_gap_button_pressed)
	if sim_swap_button != null and not sim_swap_button.pressed.is_connected(_on_sim_swap_button_pressed):
		sim_swap_button.pressed.connect(_on_sim_swap_button_pressed)
	if tab_cash_button != null and not tab_cash_button.pressed.is_connected(_on_tab_cash_pressed):
		tab_cash_button.pressed.connect(_on_tab_cash_pressed)
	if tab_comms_button != null and not tab_comms_button.pressed.is_connected(_on_tab_comms_pressed):
		tab_comms_button.pressed.connect(_on_tab_comms_pressed)
	if tab_zesa_button != null and not tab_zesa_button.pressed.is_connected(_on_tab_zesa_pressed):
		tab_zesa_button.pressed.connect(_on_tab_zesa_pressed)
	if tab_radar_button != null and not tab_radar_button.pressed.is_connected(_on_tab_radar_pressed):
		tab_radar_button.pressed.connect(_on_tab_radar_pressed)
	if tab_sim_button != null and not tab_sim_button.pressed.is_connected(_on_tab_sim_pressed):
		tab_sim_button.pressed.connect(_on_tab_sim_pressed)
	if tab_zimtok_button != null and not tab_zimtok_button.pressed.is_connected(_on_tab_zimtok_pressed):
		tab_zimtok_button.pressed.connect(_on_tab_zimtok_pressed)


func _on_close_pressed() -> void:
	set_phone_open(false)


func _on_air_gap_button_pressed() -> void:
	toggle_air_gap_mode()


func _on_sim_swap_button_pressed() -> void:
	swap_burner_sim()


func _on_tab_cash_pressed() -> void:
	open_app("cash_ledger")


func _on_tab_comms_pressed() -> void:
	open_app("comms")


func _on_tab_zesa_pressed() -> void:
	open_app("zesa_schedule")


func _on_tab_radar_pressed() -> void:
	open_app("imei_radar")


func _on_tab_sim_pressed() -> void:
	open_app("sim_security")


func _on_tab_zimtok_pressed() -> void:
	open_app("zimtok")


func _set_footer_status(msg: String) -> void:
	if footer_status_label != null:
		footer_status_label.text = msg


func _refresh_status_bar() -> void:
	if carrier_label != null:
		if air_gap_mode:
			carrier_label.text = "AIR-GAP [NO RF]"
		else:
			carrier_label.text = str(active_sim.get("carrier", "Econet 4G"))
	if clock_label != null:
		clock_label.text = _format_clock_hhmm()
	if rf_badge_label != null:
		if air_gap_mode:
			rf_badge_label.text = "SAFE"
		elif cell_tower_locked or _shadow_heat_tier >= 3:
			rf_badge_label.text = "RF TRACE!"
		else:
			rf_badge_label.text = "RF %.0f%%" % rf_signature_exposure
	if air_gap_button != null:
		air_gap_button.text = "Air-Gap: ON" if air_gap_mode else "Air-Gap: OFF"
	if sim_swap_button != null:
		sim_swap_button.text = "Swap SIM (%d)" % get_spare_sim_count()


func _refresh_ui() -> void:
	_refresh_status_bar()
	if radar_overlay_panel != null:
		radar_overlay_panel.visible = (active_app_id == "imei_radar")
		if radar_status_label != null:
			if air_gap_mode:
				radar_status_label.text = "RADAR OFFLINE — Air-Gap Mode Active"
			elif active_radar_target_id == "":
				radar_status_label.text = "IMEI Radar Standby — Select target below"
			else:
				radar_status_label.text = "Target: %s | Sig %.0f%% | Lock %.0f%%" % [
					active_radar_target_id,
					radar_signal_strength * 100.0,
					radar_confidence * 100.0,
				]
		if radar_lock_bar != null:
			radar_lock_bar.value = radar_confidence * 100.0

	if app_content_vbox == null:
		return
	for child: Node in app_content_vbox.get_children():
		child.queue_free()

	match active_app_id:
		"cash_ledger":
			_render_cash_ledger()
		"comms":
			_render_comms()
		"zesa_schedule":
			_render_zesa_schedule()
		"imei_radar":
			_render_imei_radar()
		"sim_security":
			_render_sim_security()
		"zimtok":
			_render_zimtok()


func _add_info_label(text: String) -> void:
	if app_content_vbox == null:
		return
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app_content_vbox.add_child(lbl)


func _render_cash_ledger() -> void:
	_add_info_label("PHYSICAL USD CASH: $%d USD" % get_cash_total_usd())
	var bill_parts: PackedStringArray = PackedStringArray()
	for denom: int in BILL_DENOMINATIONS:
		var qty: int = int(bill_counts.get(denom, 0))
		if qty > 0:
			bill_parts.append("$%dx%d" % [denom, qty])
	_add_info_label("Bills: " + (", ".join(bill_parts) if not bill_parts.is_empty() else "None"))
	_add_info_label("Rent (%s): Paid $%d / $%d USD (Due: $%d)" % [
		rent_property, rent_paid_usd, rent_monthly_due_usd, get_rent_remaining_usd()
	])
	_add_info_label("Phone Repair Bench (%d jobs):" % repair_jobs.size())
	for job: Dictionary in repair_jobs:
		_add_info_label("• %s — %s ($%d fee / $%d parts) [%s]" % [
			str(job.get("client", "")),
			str(job.get("device", "")),
			int(job.get("fee_usd", 0)),
			int(job.get("parts_cost_usd", 0)),
			str(job.get("status", "")),
		])


func _render_comms() -> void:
	_add_info_label("CALLS & TEXTS (Unread: %d)" % get_unread_message_count())
	if active_call_contact_id != "":
		_add_info_label("ACTIVE CALL: %s" % _get_contact_name(active_call_contact_id))
	for cid: Variant in threads.keys():
		var cid_str: String = str(cid)
		var thread_dict: Dictionary = threads[cid_str] as Dictionary
		var msgs: Array = thread_dict.get("messages", []) as Array
		var preview: String = str((msgs[msgs.size() - 1] as Dictionary).get("body", "")) if not msgs.is_empty() else ""
		_add_info_label("[%s] %s" % [_get_contact_name(cid_str), preview])


func _render_zesa_schedule() -> void:
	_add_info_label("ZESA HARARE GRID — STAGE %d | Clock %s" % [zesa_stage, _format_clock_hhmm()])
	for did: Variant in zesa_live_status.keys():
		var st: Dictionary = zesa_live_status[did] as Dictionary
		var status_txt: String = "ON (%s)" % str(st.get("power_source", "grid")).to_upper()
		if bool(st.get("blind_spot_active", false)) and float(st.get("blind_spot_remaining", 0.0)) > 0.0:
			status_txt = "BLIND SPOT %.1fs" % float(st.get("blind_spot_remaining", 0.0))
		elif not bool(st.get("powered", true)):
			status_txt = "BLACKOUT %.1fs" % float(st.get("blackout_remaining", 0.0))
		_add_info_label("• %s [%s]: %s" % [
			str(st.get("display_name", str(did))),
			str(st.get("feeder_code", "")),
			status_txt,
		])


func _render_imei_radar() -> void:
	_add_info_label("IMEI PING RADAR — 3 HARARE TOWERS")
	for tower: Dictionary in radar_towers:
		var tid: String = str(tower.get("id", ""))
		var locked_str: String = "LOCKED" if radar_tower_locks.has(tid) else "SCANNING"
		_add_info_label("• %s: %s" % [str(tower.get("name", tid)), locked_str])


func _render_sim_security() -> void:
	_add_info_label("AIR-GAP MODE: %s (GPS: %s | Minimap: %s)" % [
		"ON" if air_gap_mode else "OFF",
		"ON" if gps_enabled else "OFF",
		"ON" if minimap_enabled else "OFF",
	])
	_add_info_label("Active SIM: %s (%s)" % [str(active_sim.get("carrier", "")), str(active_sim.get("msisdn", ""))])
	_add_info_label("IMEI: %s | RF Exposure: %.0f%% | Tower Lock: %s" % [
		str(active_sim.get("imei", "")),
		rf_signature_exposure,
		"YES" if cell_tower_locked else "NO",
	])
	_add_info_label("Spare Burner SIMs: %d" % get_spare_sim_count())


func _render_zimtok() -> void:
	if zimtok_feed == null:
		return
	var snap: Dictionary = zimtok_feed.get_feed_snapshot()
	var top_skit: Dictionary = snap.get("top_skit", {}) as Dictionary
	_add_info_label("ZIMTOK HARARE LIVE (%s)" % ("OFFLINE CACHE" if air_gap_mode else "ONLINE"))
	if not top_skit.is_empty():
		_add_info_label("%s (%s)" % [str(top_skit.get("handle", "")), str(top_skit.get("district", ""))])
		_add_info_label(str(top_skit.get("caption", "")))
		_add_info_label("♥ %d  |  ↗ %d  |  %ds" % [
			int(top_skit.get("likes", 0)),
			int(top_skit.get("shares", 0)),
			int(top_skit.get("duration_s", 0)),
		])

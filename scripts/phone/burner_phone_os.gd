extends Control
class_name BurnerPhoneOS
## =============================================================================
## No Way Home — BurnerPhoneOS (SYS-15)
## In-game Harare burner phone & comms OS managing contacts (Tariro, Gary,
## Mbare Fence), incoming SMS tips, mission accept callbacks, and vehicle
## delivery requests.
## =============================================================================

signal phone_toggled(is_open: bool)
signal contact_called(contact_id: String, contact_name: String)
signal sms_received(sms_id: String, sender_id: String, body: String)
signal sms_read(sms_id: String)
signal mission_accepted(mission_id: String, sender_id: String)
signal vehicle_delivery_requested(vehicle_id: String, vehicle_scene_path: String, drop_district: String)

enum AppTab {
	CONTACTS,
	MESSAGES,
	DELIVERY,
}

@export var toggle_key: Key = KEY_P
@export var start_open: bool = false
@export var default_drop_district: String = "central_harare"
@export var vehicle_delivery_cooldown_sec: float = 15.0

@onready var phone_frame: PanelContainer = get_node_or_null("PhoneFrame")
@onready var carrier_label: Label = get_node_or_null("PhoneFrame/Margin/RootVBox/StatusBar/CarrierLabel")
@onready var unread_badge_label: Label = get_node_or_null("PhoneFrame/Margin/RootVBox/StatusBar/UnreadBadgeLabel")
@onready var close_button: Button = get_node_or_null("PhoneFrame/Margin/RootVBox/StatusBar/CloseButton")
@onready var contacts_tab_button: Button = get_node_or_null("PhoneFrame/Margin/RootVBox/TabBar/ContactsTabButton")
@onready var messages_tab_button: Button = get_node_or_null("PhoneFrame/Margin/RootVBox/TabBar/MessagesTabButton")
@onready var delivery_tab_button: Button = get_node_or_null("PhoneFrame/Margin/RootVBox/TabBar/DeliveryTabButton")
@onready var content_list: VBoxContainer = get_node_or_null("PhoneFrame/Margin/RootVBox/ContentScroll/ContentList")
@onready var footer_status_label: Label = get_node_or_null("PhoneFrame/Margin/RootVBox/FooterStatusLabel")

var is_phone_open: bool = false
var active_tab: AppTab = AppTab.CONTACTS
var contacts: Dictionary = {}
var sms_inbox: Array[Dictionary] = []
var deliverable_vehicles: Dictionary = {}
var accepted_missions: PackedStringArray = PackedStringArray()

var _mission_accept_callbacks: Array[Callable] = []
var _next_sms_seq: int = 1
var _delivery_cooldown_remaining: float = 0.0


func _ready() -> void:
	_seed_default_contacts()
	_seed_default_vehicles()
	_seed_initial_sms_tips()
	_connect_ui_signals()
	set_phone_open(start_open, false)
	_refresh_ui()


func _process(delta: float) -> void:
	if _delivery_cooldown_remaining > 0.0:
		_delivery_cooldown_remaining = maxf(0.0, _delivery_cooldown_remaining - delta)
		if _delivery_cooldown_remaining == 0.0 and active_tab == AppTab.DELIVERY:
			_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == toggle_key:
			toggle_phone()
			get_viewport().set_input_as_handled()


func _seed_default_contacts() -> void:
	if not contacts.is_empty():
		return
	contacts = {
		"tariro": {
			"id": "tariro",
			"name": "Tariro",
			"role": "Crew / Fixer",
			"district": "Fourth Street Rank",
			"number": "+263 77 412 8801",
			"status": "ONLINE",
		},
		"gary": {
			"id": "gary",
			"name": "Gary",
			"role": "Crew / Wheelman",
			"district": "Sam Levy's Village",
			"number": "+263 71 903 4420",
			"status": "ONLINE",
		},
		"mbare_fence": {
			"id": "mbare_fence",
			"name": "Mbare Fence",
			"role": "Black-Market Broker",
			"district": "Mbare Musika",
			"number": "+263 78 650 1194",
			"status": "BURNER",
		},
	}


func _seed_default_vehicles() -> void:
	if not deliverable_vehicles.is_empty():
		return
	deliverable_vehicles = {
		"harare_kombi": {
			"id": "harare_kombi",
			"display_name": "Harare Kombi",
			"scene_path": "res://scenes/vehicles/harare_kombi.tscn",
			"provider_id": "gary",
			"fee_usd": 150,
		},
		"mushikashika_sedan": {
			"id": "mushikashika_sedan",
			"display_name": "Mushikashika Sedan",
			"scene_path": "res://scenes/vehicles/mushikashika_sedan.tscn",
			"provider_id": "gary",
			"fee_usd": 250,
		},
		"zrp_patrol_van": {
			"id": "zrp_patrol_van",
			"display_name": "Unmarked ZRP Patrol Van",
			"scene_path": "res://scenes/vehicles/zrp_patrol_van.tscn",
			"provider_id": "mbare_fence",
			"fee_usd": 500,
		},
	}


func _seed_initial_sms_tips() -> void:
	if not sms_inbox.is_empty():
		return
	receive_sms(
		"tariro",
		"Fourth Street rank is clear for now. Meet me by the kombi bay before ZRP rotates.",
		"M01_FOURTH_STREET_PICKUP",
		true
	)
	receive_sms(
		"mbare_fence",
		"Tip: Eastgate back-office ledger moves after dusk. Bring a keycard or breach as a pair.",
		"M02_EASTGATE_LEDGER",
		true
	)
	receive_sms(
		"gary",
		"I've got a clean kombi and a mushikashika tucked near CBD. Ping Delivery tab if you need wheels.",
		"",
		true
	)


func _connect_ui_signals() -> void:
	if close_button != null and not close_button.pressed.is_connected(close_phone):
		close_button.pressed.connect(close_phone)
	if contacts_tab_button != null and not contacts_tab_button.pressed.is_connected(_on_contacts_tab_pressed):
		contacts_tab_button.pressed.connect(_on_contacts_tab_pressed)
	if messages_tab_button != null and not messages_tab_button.pressed.is_connected(_on_messages_tab_pressed):
		messages_tab_button.pressed.connect(_on_messages_tab_pressed)
	if delivery_tab_button != null and not delivery_tab_button.pressed.is_connected(_on_delivery_tab_pressed):
		delivery_tab_button.pressed.connect(_on_delivery_tab_pressed)


func toggle_phone() -> void:
	set_phone_open(not is_phone_open)


func open_phone() -> void:
	set_phone_open(true)


func close_phone() -> void:
	set_phone_open(false)


func set_phone_open(open: bool, emit_signal_flag: bool = true) -> void:
	is_phone_open = open
	visible = open
	if phone_frame != null:
		phone_frame.visible = open
	if open:
		_refresh_ui()
	if emit_signal_flag:
		phone_toggled.emit(is_phone_open)


func select_tab(tab: AppTab) -> void:
	active_tab = tab
	_refresh_ui()


func get_contact(contact_id: String) -> Dictionary:
	return contacts.get(contact_id, {})


func add_or_update_contact(contact_id: String, display_name: String, role: String, district: String, number: String) -> void:
	contacts[contact_id] = {
		"id": contact_id,
		"name": display_name,
		"role": role,
		"district": district,
		"number": number,
		"status": "ONLINE",
	}
	_refresh_ui()


func call_contact(contact_id: String) -> bool:
	if not contacts.has(contact_id):
		_set_footer_status("Unknown contact: %s" % contact_id)
		return false
	var c: Dictionary = contacts[contact_id]
	var cname := str(c.get("name", contact_id))
	_set_footer_status("Dialing %s (%s)..." % [cname, str(c.get("number", ""))])
	contact_called.emit(contact_id, cname)
	return true


func receive_sms(sender_id: String, body: String, mission_id: String = "", is_tip: bool = true) -> String:
	var sms_id := "sms_%04d" % _next_sms_seq
	_next_sms_seq += 1
	var sender_name := str(contacts.get(sender_id, {}).get("name", sender_id.capitalize()))
	var record: Dictionary = {
		"id": sms_id,
		"sender_id": sender_id,
		"sender_name": sender_name,
		"body": body,
		"mission_id": mission_id,
		"is_tip": is_tip,
		"read": false,
		"mission_accepted": false,
	}
	sms_inbox.push_front(record)
	_update_unread_badge()
	_set_footer_status("New SMS from %s" % sender_name)
	sms_received.emit(sms_id, sender_id, body)
	if active_tab == AppTab.MESSAGES:
		_refresh_ui()
	return sms_id


func mark_sms_read(sms_id: String) -> bool:
	for msg in sms_inbox:
		if str(msg.get("id", "")) == sms_id:
			if not bool(msg.get("read", false)):
				msg["read"] = true
				_update_unread_badge()
				sms_read.emit(sms_id)
				if active_tab == AppTab.MESSAGES:
					_refresh_ui()
			return true
	return false


func get_unread_sms_count() -> int:
	var count := 0
	for msg in sms_inbox:
		if not bool(msg.get("read", false)):
			count += 1
	return count


func register_mission_accept_callback(callback: Callable) -> void:
	if callback.is_valid() and not _mission_accept_callbacks.has(callback):
		_mission_accept_callbacks.append(callback)


func unregister_mission_accept_callback(callback: Callable) -> void:
	_mission_accept_callbacks.erase(callback)


func bind_mission_manager(manager: Node) -> void:
	if manager == null or not manager.has_method("start_mission"):
		return
	register_mission_accept_callback(Callable(self, "_forward_mission_to_manager").bind(manager))


func _forward_mission_to_manager(mission_id: String, _sender_id: String, manager: Node) -> void:
	if is_instance_valid(manager) and manager.has_method("start_mission"):
		manager.call("start_mission", mission_id)


func accept_mission_from_sms(sms_id: String) -> bool:
	for msg in sms_inbox:
		if str(msg.get("id", "")) == sms_id:
			var mid := str(msg.get("mission_id", ""))
			if mid == "":
				return false
			msg["read"] = true
			msg["mission_accepted"] = true
			return accept_mission(mid, str(msg.get("sender_id", "")))
	return false


func accept_mission(mission_id: String, sender_id: String = "") -> bool:
	if mission_id == "":
		return false
	if not accepted_missions.has(mission_id):
		accepted_missions.append(mission_id)
	for cb in _mission_accept_callbacks:
		if cb.is_valid():
			cb.call(mission_id, sender_id)
	_set_footer_status("Mission accepted: %s" % mission_id)
	_update_unread_badge()
	mission_accepted.emit(mission_id, sender_id)
	_refresh_ui()
	return true


func request_vehicle_delivery(vehicle_id: String, drop_district: String = "") -> bool:
	if _delivery_cooldown_remaining > 0.0:
		_set_footer_status("Delivery busy (%.0fs)" % ceilf(_delivery_cooldown_remaining))
		return false
	if not deliverable_vehicles.has(vehicle_id):
		_set_footer_status("Vehicle unavailable: %s" % vehicle_id)
		return false

	var v: Dictionary = deliverable_vehicles[vehicle_id]
	var district := drop_district if drop_district != "" else default_drop_district
	var scene_path := str(v.get("scene_path", ""))
	var display_name := str(v.get("display_name", vehicle_id))
	var provider_id := str(v.get("provider_id", "gary"))

	_delivery_cooldown_remaining = vehicle_delivery_cooldown_sec
	_set_footer_status("En route: %s -> %s" % [display_name, district.replace("_", " ").capitalize()])
	vehicle_delivery_requested.emit(vehicle_id, scene_path, district)
	receive_sms(
		provider_id,
		"Dropping off %s near %s now. Keys under the visor." % [display_name, district.replace("_", " ").capitalize()],
		"",
		false
	)
	_refresh_ui()
	return true


func _refresh_ui() -> void:
	_update_unread_badge()
	if content_list == null:
		return
	for child in content_list.get_children():
		child.queue_free()

	match active_tab:
		AppTab.CONTACTS:
			_render_contacts_tab()
		AppTab.MESSAGES:
			_render_messages_tab()
		AppTab.DELIVERY:
			_render_delivery_tab()


func _render_contacts_tab() -> void:
	for contact_id in contacts.keys():
		var c: Dictionary = contacts[contact_id]
		var card := VBoxContainer.new()
		var header := Label.new()
		header.text = "%s — %s" % [str(c.get("name", contact_id)), str(c.get("role", ""))]
		card.add_child(header)

		var sub := Label.new()
		sub.text = "%s | %s" % [str(c.get("district", "")), str(c.get("number", ""))]
		card.add_child(sub)

		var call_btn := Button.new()
		call_btn.text = "Call %s" % str(c.get("name", contact_id))
		call_btn.pressed.connect(call_contact.bind(contact_id))
		card.add_child(call_btn)

		content_list.add_child(card)


func _render_messages_tab() -> void:
	if sms_inbox.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No SMS messages."
		content_list.add_child(empty_lbl)
		return

	for msg in sms_inbox:
		var sms_id := str(msg.get("id", ""))
		var card := VBoxContainer.new()
		var prefix := "[NEW] " if not bool(msg.get("read", false)) else ""
		var tag := " (TIP)" if bool(msg.get("is_tip", false)) else ""
		var title := Label.new()
		title.text = "%s%s%s" % [prefix, str(msg.get("sender_name", "Unknown")), tag]
		card.add_child(title)

		var body_lbl := Label.new()
		body_lbl.text = str(msg.get("body", ""))
		body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(body_lbl)

		var actions := HBoxContainer.new()
		if not bool(msg.get("read", false)):
			var read_btn := Button.new()
			read_btn.text = "Mark Read"
			read_btn.pressed.connect(mark_sms_read.bind(sms_id))
			actions.add_child(read_btn)

		var mid := str(msg.get("mission_id", ""))
		if mid != "":
			var accept_btn := Button.new()
			var already_accepted := bool(msg.get("mission_accepted", false)) or accepted_missions.has(mid)
			accept_btn.text = "Accepted" if already_accepted else "Accept Mission"
			accept_btn.disabled = already_accepted
			accept_btn.pressed.connect(accept_mission_from_sms.bind(sms_id))
			actions.add_child(accept_btn)

		if actions.get_child_count() > 0:
			card.add_child(actions)
		content_list.add_child(card)


func _render_delivery_tab() -> void:
	for vehicle_id in deliverable_vehicles.keys():
		var v: Dictionary = deliverable_vehicles[vehicle_id]
		var card := VBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s ($%d)" % [str(v.get("display_name", vehicle_id)), int(v.get("fee_usd", 0))]
		card.add_child(lbl)

		var btn := Button.new()
		if _delivery_cooldown_remaining > 0.0:
			btn.text = "Cooldown (%.0fs)" % ceilf(_delivery_cooldown_remaining)
			btn.disabled = true
		else:
			btn.text = "Request Drop (%s)" % default_drop_district.replace("_", " ").capitalize()
			btn.pressed.connect(request_vehicle_delivery.bind(vehicle_id, default_drop_district))
		card.add_child(btn)
		content_list.add_child(card)


func _update_unread_badge() -> void:
	if unread_badge_label != null:
		unread_badge_label.text = "SMS: %d" % get_unread_sms_count()


func _set_footer_status(text: String) -> void:
	if footer_status_label != null:
		footer_status_label.text = text


func _on_contacts_tab_pressed() -> void:
	select_tab(AppTab.CONTACTS)


func _on_messages_tab_pressed() -> void:
	select_tab(AppTab.MESSAGES)


func _on_delivery_tab_pressed() -> void:
	select_tab(AppTab.DELIVERY)

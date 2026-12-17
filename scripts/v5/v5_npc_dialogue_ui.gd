class_name V5NPCDialogueUI
extends CanvasLayer
## =============================================================================
## No Way Home (V5) — Interactive NPC Story, Dialogue & Harare Citizens HUD
## -----------------------------------------------------------------------------
## Sleek dark-glass & Harare amber/gold open-world UI built 100% programmatically:
##   1. Top-Right Micro-Counter:
##      "Harare Citizens: X / 512  [N] Directory  |  [C] Swap Character"
##   2. Bottom-Center Proximity Pill Prompt:
##      "[E] Talk to <Name>  •  <Occupation>"
##      Polls crowd_manager.get_nearest_interactable_npc(player.global_position, 3.8)
##   3. Interactive Bottom-Third Story & Dialogue Card (Press [E] near NPC):
##      - Header: Full Name, Age, Occupation Badge, Home Suburb, Story/Citizen Tag
##      - Personal Story Box: Italicized warm-white 2-3 sentence individual backstory
##      - Active Dialogue Line: Typewriter reveal (skippable with [E] / [Space]),
##        cycling through all dialogue lines + rumor_or_tip street tip
##      - Footer Controls: [E] Next / [E] Close and [ESC] Leave
##   4. Harare Citizens Directory Overlay (Press [N]):
##      - "Harare Citizens Discovered: X / 512" + progress bar
##      - Live search across discovered NPCs + preview of nearby citizens in your
##        current Harare zone + Story Characters tab
## =============================================================================

signal dialogue_state_changed(is_open: bool)

# -----------------------------------------------------------------------------
# Visual Palette (Matches No Way Home V5 Dark-Navy & Harare Amber/Gold Theme)
# -----------------------------------------------------------------------------
const COLOR_SCRIM := Color(0.02, 0.04, 0.08, 0.76)
const COLOR_GLASS_DARK := Color(0.04, 0.07, 0.13, 0.92)
const COLOR_GLASS_DEEP := Color(0.03, 0.05, 0.10, 0.96)
const COLOR_GLASS_CARD := Color(0.06, 0.10, 0.18, 0.94)
const COLOR_STORY_BG := Color(0.09, 0.12, 0.19, 0.84)
const COLOR_AMBER_GOLD := Color(0.92, 0.73, 0.28, 1.0)
const COLOR_AMBER_BRIGHT := Color(1.0, 0.85, 0.44, 1.0)
const COLOR_AMBER_BORDER := Color(0.92, 0.73, 0.28, 0.62)
const COLOR_AMBER_SUBTLE := Color(0.92, 0.73, 0.28, 0.24)
const COLOR_TEAL_ACCENT := Color(0.26, 0.84, 0.78, 1.0)
const COLOR_TEXT_MAIN := Color(0.96, 0.96, 0.97, 1.0)
const COLOR_TEXT_WARM := Color(0.94, 0.90, 0.82, 0.95)
const COLOR_TEXT_MUTED := Color(0.66, 0.72, 0.82, 1.0)
const COLOR_BADGE_STORY_BG := Color(0.88, 0.66, 0.18, 0.22)
const COLOR_BADGE_CITIZEN_BG := Color(0.14, 0.21, 0.34, 0.88)
const COLOR_BADGE_OCC_BG := Color(0.10, 0.17, 0.28, 0.92)
const COLOR_KEYCAP_BG := Color(0.92, 0.73, 0.28, 0.18)
const COLOR_RUMOR_BG := Color(0.92, 0.56, 0.18, 0.18)
const COLOR_RUMOR_TEXT := Color(1.0, 0.78, 0.38, 1.0)

const INTERACT_RANGE: float = 3.8
const NEARBY_DIRECTORY_RADIUS: float = 95.0
const DEFAULT_TOTAL_CITIZENS: int = 512
const TYPEWRITER_CHARS_PER_SEC: float = 52.0
const HUD_SYNC_INTERVAL: float = 0.75

# -----------------------------------------------------------------------------
# External References
# -----------------------------------------------------------------------------
var _player: Node3D = null
var _crowd_manager: Node = null

# -----------------------------------------------------------------------------
# Runtime State
# -----------------------------------------------------------------------------
var _is_dialogue_open: bool = false
var _is_directory_open: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

var _nearest_npc_raw: Variant = null
var _nearest_npc_record: Dictionary = {}

var _active_npc_node: Node3D = null
var _active_npc_record: Dictionary = {}
var _dialogue_entries: Array[Dictionary] = [] # [{ "text": String, "is_tip": bool }]
var _current_line_index: int = 0
var _typewriter_visible_chars: float = 0.0
var _typewriter_done: bool = true

var _discovered_records: Dictionary = {} # npc_id_str -> normalized Dictionary
var _discovered_order: Array[String] = []
var _hud_sync_timer: float = 0.0
var _directory_tab: String = "discovered" # "discovered" | "nearby" | "story"
var _search_query: String = ""

# -----------------------------------------------------------------------------
# UI Nodes
# -----------------------------------------------------------------------------
var _root: Control = null

# Top-Right Micro-Counter
var _micro_counter_panel: PanelContainer = null
var _micro_counter_label: Label = null

# Bottom-Center Proximity Pill
var _prompt_anchor: Control = null
var _prompt_panel: PanelContainer = null
var _prompt_name_label: Label = null
var _prompt_occ_label: Label = null

# Bottom-Third Dialogue Card
var _dialogue_anchor: Control = null
var _dialogue_card: PanelContainer = null
var _dlg_name_label: Label = null
var _dlg_age_label: Label = null
var _dlg_occ_badge: PanelContainer = null
var _dlg_occ_label: Label = null
var _dlg_suburb_label: Label = null
var _dlg_tag_badge: PanelContainer = null
var _dlg_tag_label: Label = null
var _dlg_story_rt: RichTextLabel = null
var _dlg_tip_badge: PanelContainer = null
var _dlg_line_counter_label: Label = null
var _dlg_text_label: RichTextLabel = null
var _dlg_next_btn: Button = null
var _dlg_leave_btn: Button = null

# Harare Citizens Directory Overlay
var _directory_scrim: ColorRect = null
var _directory_panel: PanelContainer = null
var _dir_title_count_label: Label = null
var _dir_zone_label: Label = null
var _dir_progress_bar: ProgressBar = null
var _dir_search_input: LineEdit = null
var _dir_tab_discovered_btn: Button = null
var _dir_tab_nearby_btn: Button = null
var _dir_tab_story_btn: Button = null
var _dir_list_vbox: VBoxContainer = null
var _dir_empty_label: Label = null


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_ui_built()
	_refresh_micro_counter()


func _ensure_ui_built() -> void:
	if _root != null:
		return
	_build_ui()


## Connects the UI to the active player controller and crowd manager.
func setup(p_player: Node3D, p_crowd_manager: Node) -> void:
	_player = p_player
	_crowd_manager = p_crowd_manager
	_ensure_ui_built()
	_sync_discovered_from_manager()
	_refresh_micro_counter()


func is_dialogue_open() -> bool:
	return _is_dialogue_open


func is_directory_open() -> bool:
	return _is_directory_open


func refresh_hud_counts() -> void:
	_sync_discovered_from_manager()
	_refresh_micro_counter()
	if _is_directory_open:
		_rebuild_directory_list()


func _process(delta: float) -> void:
	# Periodically sync citizen discovery count with crowd_manager
	_hud_sync_timer += delta
	if _hud_sync_timer >= HUD_SYNC_INTERVAL:
		_hud_sync_timer = 0.0
		_sync_discovered_from_manager()
		_refresh_micro_counter()

	# Animate active dialogue typewriter
	if _is_dialogue_open:
		_update_typewriter(delta)
		_set_prompt_visible(false)
		return

	# Hide proximity prompt while directory is open
	if _is_directory_open:
		_set_prompt_visible(false)
		return

	# Poll nearest interactable NPC within 3.8m
	_poll_nearest_npc()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	var keycode: Key = key_event.keycode

	# Handle Directory Overlay input first
	if _is_directory_open:
		if keycode == KEY_ESCAPE:
			if _dir_search_input != null and _dir_search_input.has_focus():
				_dir_search_input.release_focus()
			set_directory_open(false)
			get_viewport().set_input_as_handled()
			return
		if keycode == KEY_N:
			if _dir_search_input != null and _dir_search_input.has_focus():
				return
			set_directory_open(false)
			get_viewport().set_input_as_handled()
			return
		return

	# Handle Active Dialogue Card input
	if _is_dialogue_open:
		if keycode == KEY_ESCAPE:
			close_dialogue()
			get_viewport().set_input_as_handled()
			return
		if keycode == KEY_E or keycode == KEY_SPACE:
			_advance_or_skip_dialogue()
			get_viewport().set_input_as_handled()
			return
		return

	# Gameplay state: [N] toggles Harare Citizens Directory
	if keycode == KEY_N:
		toggle_directory()
		get_viewport().set_input_as_handled()
		return

	# Gameplay state: [E] opens dialogue with nearest interactable NPC
	if keycode == KEY_E and not _nearest_npc_record.is_empty():
		open_dialogue_with_npc(_nearest_npc_raw)
		get_viewport().set_input_as_handled()
		return


# =============================================================================
# Proximity Polling & Crowd Manager Integration
# =============================================================================

func _safe_global_pos(node: Node3D) -> Vector3:
	if node == null or not is_instance_valid(node):
		return Vector3.ZERO
	return node.global_position if node.is_inside_tree() else node.position


func _poll_nearest_npc() -> void:
	_ensure_ui_built()
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_nearest_npc_raw = null
		_nearest_npc_record = {}
		_set_prompt_visible(false)
		return
	if _crowd_manager == null or not is_instance_valid(_crowd_manager):
		_nearest_npc_raw = null
		_nearest_npc_record = {}
		_set_prompt_visible(false)
		return
	if not _crowd_manager.has_method("get_nearest_interactable_npc"):
		_nearest_npc_raw = null
		_nearest_npc_record = {}
		_set_prompt_visible(false)
		return

	var result: Variant = _crowd_manager.call("get_nearest_interactable_npc", _safe_global_pos(_player), INTERACT_RANGE)
	if result == null:
		_nearest_npc_raw = null
		_nearest_npc_record = {}
		_set_prompt_visible(false)
		return
	if result is Dictionary and (result as Dictionary).is_empty():
		_nearest_npc_raw = null
		_nearest_npc_record = {}
		_set_prompt_visible(false)
		return

	var record: Dictionary = _extract_npc_record(result)
	if record.is_empty():
		_nearest_npc_raw = null
		_nearest_npc_record = {}
		_set_prompt_visible(false)
		return

	_nearest_npc_raw = result
	_nearest_npc_record = record
	_prompt_name_label.text = "Talk to %s" % str(record.get("name", "Harare Citizen"))
	_prompt_occ_label.text = str(record.get("occupation", "Local Resident"))
	_set_prompt_visible(true)


func _set_prompt_visible(show_prompt: bool) -> void:
	if _prompt_anchor == null:
		return
	_prompt_anchor.visible = show_prompt


# =============================================================================
# Interactive Story & Dialogue Card Flow
# =============================================================================

func open_dialogue_with_npc(npc_entry: Variant) -> void:
	_ensure_ui_built()
	var record: Dictionary = _extract_npc_record(npc_entry)
	if record.is_empty():
		return

	_active_npc_record = record
	var node_val: Variant = record.get("node", null)
	_active_npc_node = node_val as Node3D if node_val is Node3D else null

	# Build full line sequence: dialogue lines + rumor_or_tip street tip
	_dialogue_entries.clear()
	var lines_raw: Variant = record.get("dialogue_lines", [])
	if lines_raw is Array:
		for raw_line in (lines_raw as Array):
			var text_str: String = str(raw_line).strip_edges()
			if not text_str.is_empty():
				_dialogue_entries.append({
					"text": text_str,
					"is_tip": false,
				})

	var tip_str: String = str(record.get("rumor_or_tip", "")).strip_edges()
	if not tip_str.is_empty():
		_dialogue_entries.append({
			"text": tip_str,
			"is_tip": true,
		})

	if _dialogue_entries.is_empty():
		_dialogue_entries.append({
			"text": "Good day in Harare. Stay sharp out on the avenues.",
			"is_tip": false,
		})

	# Notify crowd manager & mark discovered
	var npc_id_val: Variant = record.get("id", "")
	if _crowd_manager != null and is_instance_valid(_crowd_manager):
		if _crowd_manager.has_method("set_talking_npc") and _player != null and is_instance_valid(_player):
			_crowd_manager.call("set_talking_npc", _active_npc_node, _safe_global_pos(_player))
		if _crowd_manager.has_method("mark_npc_discovered"):
			_crowd_manager.call("mark_npc_discovered", npc_id_val)

	_register_local_discovery(record)
	_refresh_micro_counter()

	# Populate Dialogue Card header & story box
	_populate_dialogue_header(record)
	_current_line_index = 0
	_show_dialogue_line(0)

	_is_dialogue_open = true
	_dialogue_anchor.visible = true
	_set_prompt_visible(false)
	dialogue_state_changed.emit(true)


func close_dialogue() -> void:
	if not _is_dialogue_open:
		return
	_is_dialogue_open = false
	_dialogue_anchor.visible = false
	_active_npc_node = null
	_active_npc_record = {}
	_dialogue_entries.clear()

	if _crowd_manager != null and is_instance_valid(_crowd_manager):
		if _crowd_manager.has_method("clear_talking_npc"):
			_crowd_manager.call("clear_talking_npc")

	dialogue_state_changed.emit(false)


func _populate_dialogue_header(record: Dictionary) -> void:
	var full_name: String = str(record.get("name", "Harare Citizen"))
	var age_val: int = int(record.get("age", 0))
	var occupation: String = str(record.get("occupation", "Resident"))
	var suburb: String = _format_suburb_text(str(record.get("suburb", "Harare CBD")))
	var is_story: bool = bool(record.get("is_story_character", false))
	var citizen_num: int = int(record.get("citizen_number", 0))
	var total_citizens: int = _get_total_npc_count()
	var backstory: String = str(record.get("backstory", "")).strip_edges()

	_dlg_name_label.text = full_name
	_dlg_age_label.text = "Age %d" % age_val if age_val > 0 else ""
	_dlg_age_label.visible = age_val > 0
	_dlg_occ_label.text = occupation
	_dlg_suburb_label.text = suburb

	if is_story:
		_dlg_tag_label.text = "STORY CHARACTER"
		_dlg_tag_label.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT)
		_dlg_tag_badge.add_theme_stylebox_override(
			"panel",
			_make_box(COLOR_BADGE_STORY_BG, COLOR_AMBER_GOLD, 1, 6, 10, 4)
		)
	else:
		var num_display: String = "%03d" % maxi(citizen_num, 1)
		_dlg_tag_label.text = "CITIZEN #%s / %d" % [num_display, total_citizens]
		_dlg_tag_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		_dlg_tag_badge.add_theme_stylebox_override(
			"panel",
			_make_box(COLOR_BADGE_CITIZEN_BG, Color(0.32, 0.42, 0.58, 0.55), 1, 6, 10, 4)
		)

	if backstory.is_empty():
		backstory = "A familiar face moving through the heart of Harare."
	_dlg_story_rt.text = "[i]%s[/i]" % _escape_bbcode(backstory)


func _show_dialogue_line(index: int) -> void:
	if index < 0 or index >= _dialogue_entries.size():
		return
	var entry: Dictionary = _dialogue_entries[index]
	var line_text: String = str(entry.get("text", ""))
	var is_tip: bool = bool(entry.get("is_tip", false))

	_dlg_tip_badge.visible = is_tip
	_dlg_line_counter_label.text = "%d / %d" % [index + 1, _dialogue_entries.size()]

	if is_tip:
		_dlg_text_label.text = "[color=#ffd27a]\"%s\"[/color]" % _escape_bbcode(line_text)
	else:
		_dlg_text_label.text = "\"%s\"" % _escape_bbcode(line_text)

	_dlg_text_label.visible_characters = 0
	_typewriter_visible_chars = 0.0
	_typewriter_done = false
	_update_dialogue_footer_buttons()


func _update_typewriter(delta: float) -> void:
	if _typewriter_done or _dlg_text_label == null:
		return
	var total_chars: int = _dlg_text_label.get_total_character_count()
	if total_chars <= 0:
		_typewriter_done = true
		_update_dialogue_footer_buttons()
		return

	_typewriter_visible_chars += delta * TYPEWRITER_CHARS_PER_SEC
	var next_count: int = int(_typewriter_visible_chars)
	if next_count >= total_chars:
		_dlg_text_label.visible_characters = -1
		_typewriter_done = true
		_update_dialogue_footer_buttons()
	else:
		_dlg_text_label.visible_characters = next_count


func _advance_or_skip_dialogue() -> void:
	if not _typewriter_done:
		_dlg_text_label.visible_characters = -1
		_typewriter_done = true
		_update_dialogue_footer_buttons()
		return

	if _current_line_index + 1 < _dialogue_entries.size():
		_current_line_index += 1
		_show_dialogue_line(_current_line_index)
	else:
		close_dialogue()


func _update_dialogue_footer_buttons() -> void:
	if _dlg_next_btn == null:
		return
	if not _typewriter_done:
		_dlg_next_btn.text = "[E / SPACE] Skip"
	elif _current_line_index + 1 < _dialogue_entries.size():
		_dlg_next_btn.text = "[E] Next"
	else:
		_dlg_next_btn.text = "[E] Close"


# =============================================================================
# Harare Citizens Directory Overlay ([N])
# =============================================================================

func toggle_directory() -> void:
	set_directory_open(not _is_directory_open)


func set_directory_open(open: bool) -> void:
	_ensure_ui_built()
	if _is_directory_open == open:
		return

	# Close active dialogue cleanly if opening directory
	if open and _is_dialogue_open:
		close_dialogue()

	_is_directory_open = open
	_directory_scrim.visible = open

	if open:
		_previous_mouse_mode = Input.get_mouse_mode()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_sync_discovered_from_manager()
		_refresh_micro_counter()
		_update_directory_header()
		_rebuild_directory_list()
		dialogue_state_changed.emit(true)
	else:
		if _dir_search_input != null and _dir_search_input.has_focus():
			_dir_search_input.release_focus()
		Input.set_mouse_mode(_previous_mouse_mode)
		dialogue_state_changed.emit(false)


func _on_directory_tab_selected(tab_id: String) -> void:
	_directory_tab = tab_id
	_update_tab_button_styles()
	_rebuild_directory_list()


func _on_directory_search_changed(new_text: String) -> void:
	_search_query = new_text.strip_edges().to_lower()
	_rebuild_directory_list()


func _update_directory_header() -> void:
	var discovered_count: int = _get_discovered_count()
	var total_count: int = _get_total_npc_count()
	_dir_title_count_label.text = "Harare Citizens Discovered: %d / %d" % [discovered_count, total_count]
	_dir_progress_bar.max_value = float(maxi(total_count, 1))
	_dir_progress_bar.value = float(clampi(discovered_count, 0, total_count))

	var zone_name: String = _get_current_zone_name()
	_dir_zone_label.text = "Current Zone: %s" % zone_name
	_update_tab_button_styles()


func _update_tab_button_styles() -> void:
	var discovered_count: int = _get_discovered_count()
	var nearby_list: Array[Dictionary] = _get_nearby_npc_records()
	var story_count: int = _get_story_npc_records().size()

	_dir_tab_discovered_btn.text = "Discovered (%d)" % discovered_count
	_dir_tab_nearby_btn.text = "Nearby Zone (%d)" % nearby_list.size()
	_dir_tab_story_btn.text = "Story Characters (%d)" % story_count

	_apply_tab_style(_dir_tab_discovered_btn, _directory_tab == "discovered")
	_apply_tab_style(_dir_tab_nearby_btn, _directory_tab == "nearby")
	_apply_tab_style(_dir_tab_story_btn, _directory_tab == "story")


func _rebuild_directory_list() -> void:
	if _dir_list_vbox == null:
		return
	for child in _dir_list_vbox.get_children():
		child.queue_free()

	var items: Array[Dictionary] = []
	if _directory_tab == "nearby":
		items = _get_nearby_npc_records()
	elif _directory_tab == "story":
		items = _get_story_npc_records()
	else:
		items = _get_discovered_npc_records()

	# Filter by search query
	var filtered: Array[Dictionary] = []
	for rec in items:
		if _matches_search(rec, _search_query):
			filtered.append(rec)

	if filtered.is_empty():
		_dir_empty_label.visible = true
		if not _search_query.is_empty():
			_dir_empty_label.text = "No Harare citizens match \"%s\"." % _search_query
		elif _directory_tab == "nearby":
			_dir_empty_label.text = "No citizens detected nearby in %s right now. Explore the avenues to meet locals." % _get_current_zone_name()
		elif _directory_tab == "story":
			_dir_empty_label.text = "Meet Aria Blake or Jacket Man in Harare CBD to log their story dossiers here."
		else:
			_dir_empty_label.text = "No citizens discovered yet. Approach anyone on the streets of Harare and press [E] to hear their story."
		return

	_dir_empty_label.visible = false
	var total_citizens: int = _get_total_npc_count()
	for rec in filtered:
		var card: PanelContainer = _build_directory_citizen_card(rec, total_citizens)
		_dir_list_vbox.add_child(card)


func _build_directory_citizen_card(rec: Dictionary, total_citizens: int) -> PanelContainer:
	var is_story: bool = bool(rec.get("is_story_character", false))
	var id_key: String = str(rec.get("id", ""))
	var is_discovered: bool = _discovered_records.has(id_key) or bool(rec.get("discovered", false))
	var border_col: Color = COLOR_AMBER_GOLD if is_story else (COLOR_AMBER_SUBTLE if is_discovered else Color(0.24, 0.32, 0.46, 0.45))

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_box(COLOR_GLASS_CARD, border_col, 1, 10, 14, 12))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	# Top row: Name + Age + Occupation + Tag
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.text = str(rec.get("name", "Harare Citizen"))
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT if is_story else COLOR_TEXT_MAIN)
	top_row.add_child(name_lbl)

	var age_val: int = int(rec.get("age", 0))
	if age_val > 0:
		var age_lbl := Label.new()
		age_lbl.text = "•  Age %d" % age_val
		age_lbl.add_theme_font_size_override("font_size", 13)
		age_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		top_row.add_child(age_lbl)

	var occ_badge := PanelContainer.new()
	occ_badge.add_theme_stylebox_override("panel", _make_box(COLOR_BADGE_OCC_BG, COLOR_AMBER_SUBTLE, 1, 5, 8, 2))
	var occ_lbl := Label.new()
	occ_lbl.text = str(rec.get("occupation", "Resident"))
	occ_lbl.add_theme_font_size_override("font_size", 12)
	occ_lbl.add_theme_color_override("font_color", COLOR_TEXT_WARM)
	occ_badge.add_child(occ_lbl)
	top_row.add_child(occ_badge)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	var tag_badge := PanelContainer.new()
	var tag_lbl := Label.new()
	tag_lbl.add_theme_font_size_override("font_size", 11)
	if is_story:
		tag_badge.add_theme_stylebox_override("panel", _make_box(COLOR_BADGE_STORY_BG, COLOR_AMBER_GOLD, 1, 5, 8, 2))
		tag_lbl.text = "STORY CHARACTER"
		tag_lbl.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT)
	else:
		var num_val: int = maxi(int(rec.get("citizen_number", 1)), 1)
		var status_suffix: String = "" if is_discovered else "  •  NEARBY"
		tag_badge.add_theme_stylebox_override("panel", _make_box(COLOR_BADGE_CITIZEN_BG, Color(0.32, 0.42, 0.58, 0.5), 1, 5, 8, 2))
		tag_lbl.text = "CITIZEN #%03d / %d%s" % [num_val, total_citizens, status_suffix]
		tag_lbl.add_theme_color_override("font_color", COLOR_TEAL_ACCENT if not is_discovered else COLOR_TEXT_MUTED)
	tag_badge.add_child(tag_lbl)
	top_row.add_child(tag_badge)

	# Suburb & Zone line
	var meta_lbl := Label.new()
	var suburb_str: String = _format_suburb_text(str(rec.get("suburb", "Harare")))
	var dist_val: float = float(rec.get("distance", -1.0))
	if dist_val >= 0.0 and _directory_tab == "nearby":
		meta_lbl.text = "%s  •  %.0fm away" % [suburb_str, dist_val]
	else:
		meta_lbl.text = suburb_str
	meta_lbl.add_theme_font_size_override("font_size", 12)
	meta_lbl.add_theme_color_override("font_color", COLOR_AMBER_GOLD)
	vbox.add_child(meta_lbl)

	# Story text (full story if discovered; preview teaser if nearby & undiscovered)
	var story_rt := RichTextLabel.new()
	story_rt.bbcode_enabled = true
	story_rt.fit_content = true
	story_rt.scroll_active = false
	story_rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_rt.add_theme_font_size_override("normal_font_size", 13)
	story_rt.add_theme_font_size_override("italics_font_size", 13)
	story_rt.add_theme_color_override("default_color", COLOR_TEXT_WARM if is_discovered else COLOR_TEXT_MUTED)

	var backstory: String = str(rec.get("backstory", "")).strip_edges()
	if is_discovered or is_story:
		story_rt.text = "[i]%s[/i]" % _escape_bbcode(backstory if not backstory.is_empty() else "Resident of Harare.")
	else:
		story_rt.text = "[i]Spotted nearby in %s. Approach and press [E] to learn their full story and street tip.[/i]" % _escape_bbcode(_get_current_zone_name())
	vbox.add_child(story_rt)

	# Street tip preview for discovered citizens
	var tip_str: String = str(rec.get("rumor_or_tip", "")).strip_edges()
	if is_discovered and not tip_str.is_empty():
		var tip_lbl := Label.new()
		tip_lbl.text = "Street Tip: \"%s\"" % tip_str
		tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip_lbl.add_theme_font_size_override("font_size", 12)
		tip_lbl.add_theme_color_override("font_color", COLOR_RUMOR_TEXT)
		vbox.add_child(tip_lbl)

	return card


# =============================================================================
# Data Normalization & Crowd Manager Duck-Typing Helpers
# =============================================================================

func _extract_npc_record(raw: Variant) -> Dictionary:
	if raw == null:
		return {}

	var src: Dictionary = {}
	var npc_node: Node3D = null

	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		if d.has("node") and d["node"] is Node3D:
			npc_node = d["node"] as Node3D
		elif d.has("npc_node") and d["npc_node"] is Node3D:
			npc_node = d["npc_node"] as Node3D
		elif d.has("npc") and d["npc"] is Node3D:
			npc_node = d["npc"] as Node3D

		# Merge nested profile/story dictionary if present
		if d.has("profile") and d["profile"] is Dictionary:
			src = (d["profile"] as Dictionary).duplicate(true)
		elif d.has("story") and d["story"] is Dictionary:
			src = (d["story"] as Dictionary).duplicate(true)
		elif d.has("data") and d["data"] is Dictionary:
			src = (d["data"] as Dictionary).duplicate(true)
		else:
			src = d.duplicate(true)

		# Carry top-level overrides (like distance or id)
		for k in ["id", "npc_id", "name", "full_name", "display_name", "distance", "zone", "discovered"]:
			if d.has(k) and not src.has(k):
				src[k] = d[k]
	elif raw is Node3D:
		npc_node = raw as Node3D
		if npc_node.has_method("get_npc_profile"):
			var p: Variant = npc_node.call("get_npc_profile")
			if p is Dictionary:
				src = (p as Dictionary).duplicate(true)
		elif npc_node.has_method("get_story_data"):
			var s: Variant = npc_node.call("get_story_data")
			if s is Dictionary:
				src = (s as Dictionary).duplicate(true)
		elif npc_node.has_meta("npc_data") and npc_node.get_meta("npc_data") is Dictionary:
			src = (npc_node.get_meta("npc_data") as Dictionary).duplicate(true)
		elif npc_node.has_meta("profile") and npc_node.get_meta("profile") is Dictionary:
			src = (npc_node.get_meta("profile") as Dictionary).duplicate(true)
		elif npc_node.has_meta("story") and npc_node.get_meta("story") is Dictionary:
			src = (npc_node.get_meta("story") as Dictionary).duplicate(true)
		else:
			var prop_data: Variant = npc_node.get("npc_data")
			if prop_data is Dictionary:
				src = (prop_data as Dictionary).duplicate(true)
			else:
				src["name"] = str(npc_node.name)
	else:
		return {}

	var full_name: String = _pick_str(src, ["full_name", "name", "display_name"], "Harare Citizen")
	var id_val: Variant = src.get("id", src.get("npc_id", full_name.to_lower().replace(" ", "_")))
	var age_val: int = int(src.get("age", 0))
	var occupation: String = _pick_str(src, ["occupation", "role", "job", "profession"], "Harare Resident")
	var suburb: String = _pick_str(src, ["home_suburb", "suburb", "neighborhood", "district", "origin"], "Harare CBD")
	var backstory: String = _pick_str(src, ["backstory", "personal_story", "bio", "story_text", "story"], "")
	var rumor_tip: String = _pick_str(src, ["rumor_or_tip", "street_tip", "rumor", "tip"], "")
	var zone_name: String = _pick_str(src, ["zone", "current_zone", "harare_zone"], "")

	var lines: Array[String] = []
	var raw_lines: Variant = src.get("dialogue_lines", src.get("dialogue", src.get("lines", [])))
	if raw_lines is Array:
		for item in (raw_lines as Array):
			var s_item: String = str(item).strip_edges()
			if not s_item.is_empty():
				lines.append(s_item)

	var lower_name: String = full_name.to_lower()
	var lower_id: String = str(id_val).to_lower()
	var is_story: bool = bool(src.get("is_story_character", src.get("is_story", src.get("story_character", false))))
	if not is_story:
		if lower_name.contains("aria blake") or lower_name.contains("jacket man") or lower_id.contains("aria") or lower_id.contains("jacket_man"):
			is_story = true

	var citizen_num: int = int(src.get("citizen_number", src.get("index", src.get("npc_index", 0))))
	if citizen_num <= 0:
		citizen_num = _extract_number_from_id(id_val)

	var dist_val: float = float(src.get("distance", -1.0))
	if dist_val < 0.0 and npc_node != null and is_instance_valid(npc_node) and _player != null and is_instance_valid(_player):
		dist_val = _safe_global_pos(_player).distance_to(_safe_global_pos(npc_node))

	return {
		"id": id_val,
		"node": npc_node,
		"name": full_name,
		"age": age_val,
		"occupation": occupation,
		"suburb": suburb,
		"backstory": backstory,
		"dialogue_lines": lines,
		"rumor_or_tip": rumor_tip,
		"is_story_character": is_story,
		"citizen_number": citizen_num,
		"zone": zone_name,
		"distance": dist_val,
		"discovered": bool(src.get("discovered", false)),
	}


func _pick_str(d: Dictionary, keys: Array[String], fallback: String) -> String:
	for k in keys:
		if d.has(k):
			var val: Variant = d[k]
			if val is String and not (val as String).strip_edges().is_empty():
				return (val as String).strip_edges()
	return fallback


func _extract_number_from_id(id_val: Variant) -> int:
	if id_val is int:
		return int(id_val)
	var s: String = str(id_val)
	var digits: String = ""
	for i in range(s.length()):
		var ch: String = s.substr(i, 1)
		if ch >= "0" and ch <= "9":
			digits += ch
	if not digits.is_empty():
		return int(digits)
	return 1


func _format_suburb_text(raw_suburb: String) -> String:
	var clean: String = raw_suburb.strip_edges()
	if clean.is_empty():
		return "From Harare, Zimbabwe"
	if clean.to_lower().begins_with("from "):
		return clean
	if clean.to_lower().contains("harare"):
		return "From %s" % clean
	return "From %s, Harare" % clean


func _register_local_discovery(record: Dictionary) -> void:
	var key: String = str(record.get("id", record.get("name", "")))
	if key.is_empty():
		return
	var saved: Dictionary = record.duplicate(true)
	saved["discovered"] = true
	if not _discovered_records.has(key):
		_discovered_order.push_front(key)
	_discovered_records[key] = saved


func _sync_discovered_from_manager() -> void:
	if _crowd_manager == null or not is_instance_valid(_crowd_manager):
		return
	var raw_list: Variant = null
	if _crowd_manager.has_method("get_discovered_npcs"):
		raw_list = _crowd_manager.call("get_discovered_npcs")
	elif _crowd_manager.has_method("get_discovered_profiles"):
		raw_list = _crowd_manager.call("get_discovered_profiles")

	if raw_list is Array:
		for item in (raw_list as Array):
			var rec: Dictionary = _extract_npc_record(item)
			if not rec.is_empty():
				_register_local_discovery(rec)
	elif raw_list is Dictionary:
		for val in (raw_list as Dictionary).values():
			var rec: Dictionary = _extract_npc_record(val)
			if not rec.is_empty():
				_register_local_discovery(rec)


func _get_total_npc_count() -> int:
	if _crowd_manager != null and is_instance_valid(_crowd_manager):
		if _crowd_manager.has_method("get_total_npc_count"):
			return maxi(int(_crowd_manager.call("get_total_npc_count")), 1)
		if _crowd_manager.has_method("get_citizen_count"):
			return maxi(int(_crowd_manager.call("get_citizen_count")), 1)
		var prop_total: Variant = _crowd_manager.get("total_npc_count")
		if prop_total != null and int(prop_total) > 0:
			return int(prop_total)
	return DEFAULT_TOTAL_CITIZENS


func _get_discovered_count() -> int:
	var count: int = _discovered_records.size()
	if _crowd_manager != null and is_instance_valid(_crowd_manager):
		if _crowd_manager.has_method("get_discovered_count"):
			count = maxi(count, int(_crowd_manager.call("get_discovered_count")))
	return count


func _get_discovered_npc_records() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key in _discovered_order:
		if _discovered_records.has(key):
			result.append(_discovered_records[key])
	return result


func _get_story_npc_records() -> Array[Dictionary]:
	var seen: Dictionary = {}
	var result: Array[Dictionary] = []

	for rec in _get_discovered_npc_records():
		if bool(rec.get("is_story_character", false)):
			var k: String = str(rec.get("id", ""))
			if not seen.has(k):
				seen[k] = true
				result.append(rec)

	for rec in _get_nearby_npc_records():
		if bool(rec.get("is_story_character", false)):
			var k: String = str(rec.get("id", ""))
			if not seen.has(k):
				seen[k] = true
				result.append(rec)

	return result


func _get_nearby_npc_records() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _crowd_manager == null or not is_instance_valid(_crowd_manager):
		return result
	if _player == null or not is_instance_valid(_player):
		return result

	var raw_nearby: Variant = null
	if _crowd_manager.has_method("get_nearby_npcs"):
		raw_nearby = _crowd_manager.call("get_nearby_npcs", _safe_global_pos(_player), NEARBY_DIRECTORY_RADIUS)
	elif _crowd_manager.has_method("get_npcs_near"):
		raw_nearby = _crowd_manager.call("get_npcs_near", _safe_global_pos(_player), NEARBY_DIRECTORY_RADIUS)
	elif _crowd_manager.has_method("get_active_npcs"):
		raw_nearby = _crowd_manager.call("get_active_npcs")
	elif _crowd_manager.has_method("get_all_npcs"):
		raw_nearby = _crowd_manager.call("get_all_npcs")

	if raw_nearby is Array:
		for item in (raw_nearby as Array):
			var rec: Dictionary = _extract_npc_record(item)
			if rec.is_empty():
				continue
			var d: float = float(rec.get("distance", 0.0))
			if d <= NEARBY_DIRECTORY_RADIUS or d < 0.0:
				result.append(rec)

	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("distance", 9999.0)) < float(b.get("distance", 9999.0))
	)
	if result.size() > 40:
		result.resize(40)
	return result


func _get_current_zone_name() -> String:
	if _crowd_manager != null and is_instance_valid(_crowd_manager) and _player != null and is_instance_valid(_player):
		if _crowd_manager.has_method("get_zone_name_at"):
			var z: String = str(_crowd_manager.call("get_zone_name_at", _safe_global_pos(_player))).strip_edges()
			if not z.is_empty():
				return z
		if _crowd_manager.has_method("get_current_zone"):
			var z2: String = str(_crowd_manager.call("get_current_zone", _safe_global_pos(_player))).strip_edges()
			if not z2.is_empty():
				return z2
	if not _nearest_npc_record.is_empty():
		var nz: String = str(_nearest_npc_record.get("zone", "")).strip_edges()
		if not nz.is_empty():
			return nz
	return "Harare CBD"


func _matches_search(rec: Dictionary, query: String) -> bool:
	if query.is_empty():
		return true
	var haystack: String = "%s %s %s %s %s %s" % [
		str(rec.get("name", "")),
		str(rec.get("occupation", "")),
		str(rec.get("suburb", "")),
		str(rec.get("zone", "")),
		str(rec.get("backstory", "")),
		str(rec.get("rumor_or_tip", "")),
	]
	return haystack.to_lower().contains(query)


func _refresh_micro_counter() -> void:
	if _micro_counter_label == null:
		return
	var discovered_count: int = _get_discovered_count()
	var total_count: int = _get_total_npc_count()
	_micro_counter_label.text = "Harare Citizens: %d / %d   [N] Directory  |  [C] Swap Character" % [discovered_count, total_count]


func _escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")


# =============================================================================
# Programmatic UI Construction (Responsive for 1280x720 & 1920x1080)
# =============================================================================

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "V5NPCDialogueRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_micro_counter()
	_build_proximity_prompt()
	_build_dialogue_card()
	_build_directory_overlay()


func _build_micro_counter() -> void:
	_micro_counter_panel = PanelContainer.new()
	_micro_counter_panel.name = "HarareCitizensMicroCounter"
	_micro_counter_panel.anchor_left = 1.0
	_micro_counter_panel.anchor_right = 1.0
	_micro_counter_panel.anchor_top = 0.0
	_micro_counter_panel.anchor_bottom = 0.0
	_micro_counter_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_micro_counter_panel.offset_left = -24.0
	_micro_counter_panel.offset_right = -20.0
	_micro_counter_panel.offset_top = 18.0
	_micro_counter_panel.offset_bottom = 52.0
	_micro_counter_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_micro_counter_panel.add_theme_stylebox_override(
		"panel",
		_make_box(COLOR_GLASS_DARK, COLOR_AMBER_SUBTLE, 1, 16, 14, 7)
	)
	_root.add_child(_micro_counter_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_micro_counter_panel.add_child(hbox)

	var accent_dot := PanelContainer.new()
	accent_dot.custom_minimum_size = Vector2(8.0, 8.0)
	accent_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accent_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent_dot.add_theme_stylebox_override("panel", _make_box(COLOR_AMBER_GOLD, COLOR_AMBER_BRIGHT, 0, 4, 0, 0))
	hbox.add_child(accent_dot)

	_micro_counter_label = Label.new()
	_micro_counter_label.text = "Harare Citizens: 0 / 512   [N] Directory  |  [C] Swap Character"
	_micro_counter_label.add_theme_font_size_override("font_size", 13)
	_micro_counter_label.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	_micro_counter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_micro_counter_label)


func _build_proximity_prompt() -> void:
	_prompt_anchor = CenterContainer.new()
	_prompt_anchor.name = "ProximityPromptAnchor"
	_prompt_anchor.anchor_left = 0.0
	_prompt_anchor.anchor_right = 1.0
	_prompt_anchor.anchor_top = 1.0
	_prompt_anchor.anchor_bottom = 1.0
	_prompt_anchor.offset_top = -104.0
	_prompt_anchor.offset_bottom = -44.0
	_prompt_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_anchor.visible = false
	_root.add_child(_prompt_anchor)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_style: StyleBoxFlat = _make_box(COLOR_GLASS_DARK, COLOR_AMBER_BORDER, 2, 22, 18, 9)
	pill_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	pill_style.shadow_size = 12
	pill_style.shadow_offset = Vector2(0.0, 4.0)
	_prompt_panel.add_theme_stylebox_override("panel", pill_style)
	_prompt_anchor.add_child(_prompt_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(hbox)

	var key_badge := PanelContainer.new()
	key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_badge.add_theme_stylebox_override("panel", _make_box(COLOR_KEYCAP_BG, COLOR_AMBER_GOLD, 1, 6, 8, 2))
	var key_lbl := Label.new()
	key_lbl.text = "E"
	key_lbl.add_theme_font_size_override("font_size", 14)
	key_lbl.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT)
	key_badge.add_child(key_lbl)
	hbox.add_child(key_badge)

	_prompt_name_label = Label.new()
	_prompt_name_label.text = "Talk to Citizen"
	_prompt_name_label.add_theme_font_size_override("font_size", 15)
	_prompt_name_label.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	hbox.add_child(_prompt_name_label)

	var dot_lbl := Label.new()
	dot_lbl.text = "•"
	dot_lbl.add_theme_font_size_override("font_size", 15)
	dot_lbl.add_theme_color_override("font_color", COLOR_AMBER_GOLD)
	hbox.add_child(dot_lbl)

	_prompt_occ_label = Label.new()
	_prompt_occ_label.text = "Occupation"
	_prompt_occ_label.add_theme_font_size_override("font_size", 14)
	_prompt_occ_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	hbox.add_child(_prompt_occ_label)


func _build_dialogue_card() -> void:
	_dialogue_anchor = MarginContainer.new()
	_dialogue_anchor.name = "DialogueCardAnchor"
	_dialogue_anchor.anchor_left = 0.14
	_dialogue_anchor.anchor_right = 0.86
	_dialogue_anchor.anchor_top = 0.62
	_dialogue_anchor.anchor_bottom = 0.96
	_dialogue_anchor.offset_left = 0.0
	_dialogue_anchor.offset_right = 0.0
	_dialogue_anchor.offset_top = 0.0
	_dialogue_anchor.offset_bottom = 0.0
	_dialogue_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_anchor.visible = false
	_root.add_child(_dialogue_anchor)

	var center_wrap := VBoxContainer.new()
	center_wrap.alignment = BoxContainer.ALIGNMENT_END
	center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_anchor.add_child(center_wrap)

	_dialogue_card = PanelContainer.new()
	_dialogue_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_style: StyleBoxFlat = _make_box(COLOR_GLASS_DEEP, COLOR_AMBER_BORDER, 2, 14, 22, 16)
	card_style.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	card_style.shadow_size = 20
	card_style.shadow_offset = Vector2(0.0, 6.0)
	_dialogue_card.add_theme_stylebox_override("panel", card_style)
	center_wrap.add_child(_dialogue_card)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 10)
	_dialogue_card.add_child(main_vbox)

	# --- Header Row ---
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	main_vbox.add_child(header_row)

	_dlg_name_label = Label.new()
	_dlg_name_label.text = "Citizen Name"
	_dlg_name_label.add_theme_font_size_override("font_size", 21)
	_dlg_name_label.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	header_row.add_child(_dlg_name_label)

	_dlg_age_label = Label.new()
	_dlg_age_label.text = "Age 30"
	_dlg_age_label.add_theme_font_size_override("font_size", 14)
	_dlg_age_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	_dlg_age_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(_dlg_age_label)

	_dlg_occ_badge = PanelContainer.new()
	_dlg_occ_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dlg_occ_badge.add_theme_stylebox_override("panel", _make_box(COLOR_BADGE_OCC_BG, COLOR_AMBER_SUBTLE, 1, 6, 10, 3))
	_dlg_occ_label = Label.new()
	_dlg_occ_label.text = "Occupation"
	_dlg_occ_label.add_theme_font_size_override("font_size", 13)
	_dlg_occ_label.add_theme_color_override("font_color", COLOR_TEXT_WARM)
	_dlg_occ_badge.add_child(_dlg_occ_label)
	header_row.add_child(_dlg_occ_badge)

	_dlg_suburb_label = Label.new()
	_dlg_suburb_label.text = "From Mbare, Harare"
	_dlg_suburb_label.add_theme_font_size_override("font_size", 13)
	_dlg_suburb_label.add_theme_color_override("font_color", COLOR_AMBER_GOLD)
	_dlg_suburb_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(_dlg_suburb_label)

	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header_spacer)

	_dlg_tag_badge = PanelContainer.new()
	_dlg_tag_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dlg_tag_badge.add_theme_stylebox_override("panel", _make_box(COLOR_BADGE_CITIZEN_BG, COLOR_AMBER_SUBTLE, 1, 6, 10, 4))
	_dlg_tag_label = Label.new()
	_dlg_tag_label.text = "CITIZEN #001 / 512"
	_dlg_tag_label.add_theme_font_size_override("font_size", 12)
	_dlg_tag_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	_dlg_tag_badge.add_child(_dlg_tag_label)
	header_row.add_child(_dlg_tag_badge)

	# --- Personal Story Box ---
	var story_panel := PanelContainer.new()
	var story_style: StyleBoxFlat = _make_box(COLOR_STORY_BG, COLOR_AMBER_GOLD, 0, 8, 14, 9)
	story_style.border_width_left = 3
	story_panel.add_theme_stylebox_override("panel", story_style)
	main_vbox.add_child(story_panel)

	_dlg_story_rt = RichTextLabel.new()
	_dlg_story_rt.bbcode_enabled = true
	_dlg_story_rt.fit_content = true
	_dlg_story_rt.scroll_active = false
	_dlg_story_rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_story_rt.add_theme_font_size_override("normal_font_size", 13)
	_dlg_story_rt.add_theme_font_size_override("italics_font_size", 13)
	_dlg_story_rt.add_theme_color_override("default_color", COLOR_TEXT_WARM)
	story_panel.add_child(_dlg_story_rt)

	# --- Active Dialogue Line Row ---
	var dlg_meta_row := HBoxContainer.new()
	dlg_meta_row.add_theme_constant_override("separation", 8)
	main_vbox.add_child(dlg_meta_row)

	_dlg_tip_badge = PanelContainer.new()
	_dlg_tip_badge.visible = false
	_dlg_tip_badge.add_theme_stylebox_override("panel", _make_box(COLOR_RUMOR_BG, COLOR_RUMOR_TEXT, 1, 5, 8, 2))
	var tip_lbl := Label.new()
	tip_lbl.text = "STREET TIP"
	tip_lbl.add_theme_font_size_override("font_size", 11)
	tip_lbl.add_theme_color_override("font_color", COLOR_RUMOR_TEXT)
	_dlg_tip_badge.add_child(tip_lbl)
	dlg_meta_row.add_child(_dlg_tip_badge)

	var dlg_meta_spacer := Control.new()
	dlg_meta_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlg_meta_row.add_child(dlg_meta_spacer)

	_dlg_line_counter_label = Label.new()
	_dlg_line_counter_label.text = "1 / 4"
	_dlg_line_counter_label.add_theme_font_size_override("font_size", 12)
	_dlg_line_counter_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	dlg_meta_row.add_child(_dlg_line_counter_label)

	_dlg_text_label = RichTextLabel.new()
	_dlg_text_label.bbcode_enabled = true
	_dlg_text_label.fit_content = true
	_dlg_text_label.scroll_active = false
	_dlg_text_label.custom_minimum_size = Vector2(0.0, 48.0)
	_dlg_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_text_label.add_theme_font_size_override("normal_font_size", 17)
	_dlg_text_label.add_theme_color_override("default_color", COLOR_TEXT_MAIN)
	main_vbox.add_child(_dlg_text_label)

	# --- Footer Controls ---
	var footer_sep := ColorRect.new()
	footer_sep.custom_minimum_size = Vector2(0.0, 1.0)
	footer_sep.color = COLOR_AMBER_SUBTLE
	footer_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(footer_sep)

	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 12)
	main_vbox.add_child(footer_row)

	var hint_lbl := Label.new()
	hint_lbl.text = "Press [E] or [SPACE] to continue"
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	hint_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer_row.add_child(hint_lbl)

	var footer_spacer := Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(footer_spacer)

	_dlg_leave_btn = Button.new()
	_dlg_leave_btn.text = "[ESC] Leave"
	_dlg_leave_btn.focus_mode = Control.FOCUS_NONE
	_style_action_button(_dlg_leave_btn, false)
	_dlg_leave_btn.pressed.connect(close_dialogue)
	footer_row.add_child(_dlg_leave_btn)

	_dlg_next_btn = Button.new()
	_dlg_next_btn.text = "[E] Next"
	_dlg_next_btn.focus_mode = Control.FOCUS_NONE
	_style_action_button(_dlg_next_btn, true)
	_dlg_next_btn.pressed.connect(_advance_or_skip_dialogue)
	footer_row.add_child(_dlg_next_btn)


func _build_directory_overlay() -> void:
	_directory_scrim = ColorRect.new()
	_directory_scrim.name = "HarareCitizensDirectoryOverlay"
	_directory_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_directory_scrim.color = COLOR_SCRIM
	_directory_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_directory_scrim.visible = false
	_root.add_child(_directory_scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 64)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 44)
	_directory_scrim.add_child(margin)

	_directory_panel = PanelContainer.new()
	_directory_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_directory_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel_style: StyleBoxFlat = _make_box(COLOR_GLASS_DEEP, COLOR_AMBER_BORDER, 2, 16, 24, 20)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.6)
	panel_style.shadow_size = 24
	_directory_panel.add_theme_stylebox_override("panel", panel_style)
	margin.add_child(_directory_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_directory_panel.add_child(vbox)

	# --- Directory Header ---
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	vbox.add_child(header_row)

	var title_col := VBoxContainer.new()
	title_col.add_theme_constant_override("separation", 3)
	header_row.add_child(title_col)

	_dir_title_count_label = Label.new()
	_dir_title_count_label.text = "Harare Citizens Discovered: 0 / 512"
	_dir_title_count_label.add_theme_font_size_override("font_size", 22)
	_dir_title_count_label.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT)
	title_col.add_child(_dir_title_count_label)

	_dir_zone_label = Label.new()
	_dir_zone_label.text = "Current Zone: Harare CBD"
	_dir_zone_label.add_theme_font_size_override("font_size", 13)
	_dir_zone_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	title_col.add_child(_dir_zone_label)

	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header_spacer)

	var close_btn := Button.new()
	close_btn.text = "[N / ESC] Close"
	close_btn.focus_mode = Control.FOCUS_NONE
	_style_action_button(close_btn, false)
	close_btn.pressed.connect(func() -> void: set_directory_open(false))
	header_row.add_child(close_btn)

	# --- Discovery Progress Bar ---
	_dir_progress_bar = ProgressBar.new()
	_dir_progress_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_dir_progress_bar.show_percentage = false
	_dir_progress_bar.max_value = float(DEFAULT_TOTAL_CITIZENS)
	_dir_progress_bar.value = 0.0
	_dir_progress_bar.add_theme_stylebox_override("background", _make_box(Color(0.10, 0.14, 0.22, 0.9), Color(0, 0, 0, 0), 0, 4, 0, 0))
	_dir_progress_bar.add_theme_stylebox_override("fill", _make_box(COLOR_AMBER_GOLD, Color(0, 0, 0, 0), 0, 4, 0, 0))
	vbox.add_child(_dir_progress_bar)

	# --- Controls Row: Tabs + Search ---
	var controls_row := HBoxContainer.new()
	controls_row.add_theme_constant_override("separation", 10)
	vbox.add_child(controls_row)

	_dir_tab_discovered_btn = Button.new()
	_dir_tab_discovered_btn.text = "Discovered (0)"
	_dir_tab_discovered_btn.focus_mode = Control.FOCUS_NONE
	_dir_tab_discovered_btn.pressed.connect(func() -> void: _on_directory_tab_selected("discovered"))
	controls_row.add_child(_dir_tab_discovered_btn)

	_dir_tab_nearby_btn = Button.new()
	_dir_tab_nearby_btn.text = "Nearby Zone (0)"
	_dir_tab_nearby_btn.focus_mode = Control.FOCUS_NONE
	_dir_tab_nearby_btn.pressed.connect(func() -> void: _on_directory_tab_selected("nearby"))
	controls_row.add_child(_dir_tab_nearby_btn)

	_dir_tab_story_btn = Button.new()
	_dir_tab_story_btn.text = "Story Characters (0)"
	_dir_tab_story_btn.focus_mode = Control.FOCUS_NONE
	_dir_tab_story_btn.pressed.connect(func() -> void: _on_directory_tab_selected("story"))
	controls_row.add_child(_dir_tab_story_btn)

	var controls_spacer := Control.new()
	controls_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_row.add_child(controls_spacer)

	_dir_search_input = LineEdit.new()
	_dir_search_input.custom_minimum_size = Vector2(280.0, 34.0)
	_dir_search_input.placeholder_text = "Search name, suburb, occupation, story..."
	_dir_search_input.clear_button_enabled = true
	_dir_search_input.add_theme_font_size_override("font_size", 13)
	_dir_search_input.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	_dir_search_input.add_theme_color_override("font_placeholder_color", COLOR_TEXT_MUTED)
	_dir_search_input.add_theme_stylebox_override("normal", _make_box(COLOR_GLASS_CARD, COLOR_AMBER_SUBTLE, 1, 8, 12, 6))
	_dir_search_input.add_theme_stylebox_override("focus", _make_box(COLOR_GLASS_CARD, COLOR_AMBER_GOLD, 1, 8, 12, 6))
	_dir_search_input.text_changed.connect(_on_directory_search_changed)
	controls_row.add_child(_dir_search_input)

	# --- Scrollable Roster Area ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var scroll_inner := VBoxContainer.new()
	scroll_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_inner.add_theme_constant_override("separation", 10)
	scroll.add_child(scroll_inner)

	_dir_empty_label = Label.new()
	_dir_empty_label.text = "No citizens discovered yet."
	_dir_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dir_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dir_empty_label.add_theme_font_size_override("font_size", 15)
	_dir_empty_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	_dir_empty_label.custom_minimum_size = Vector2(0.0, 80.0)
	scroll_inner.add_child(_dir_empty_label)

	_dir_list_vbox = VBoxContainer.new()
	_dir_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dir_list_vbox.add_theme_constant_override("separation", 10)
	scroll_inner.add_child(_dir_list_vbox)


# =============================================================================
# Style Helpers
# =============================================================================

func _make_box(
	bg_col: Color,
	border_col: Color,
	border_w: int,
	radius: int,
	pad_x: int,
	pad_y: int
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb


func _style_action_button(btn: Button, is_primary: bool) -> void:
	btn.add_theme_font_size_override("font_size", 13)
	if is_primary:
		btn.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT)
		btn.add_theme_color_override("font_hover_color", COLOR_TEXT_MAIN)
		btn.add_theme_stylebox_override("normal", _make_box(COLOR_KEYCAP_BG, COLOR_AMBER_GOLD, 1, 8, 14, 7))
		btn.add_theme_stylebox_override("hover", _make_box(Color(0.92, 0.73, 0.28, 0.34), COLOR_AMBER_BRIGHT, 1, 8, 14, 7))
		btn.add_theme_stylebox_override("pressed", _make_box(Color(0.92, 0.73, 0.28, 0.45), COLOR_AMBER_BRIGHT, 1, 8, 14, 7))
	else:
		btn.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		btn.add_theme_color_override("font_hover_color", COLOR_TEXT_MAIN)
		btn.add_theme_stylebox_override("normal", _make_box(COLOR_GLASS_CARD, Color(0.32, 0.40, 0.54, 0.55), 1, 8, 14, 7))
		btn.add_theme_stylebox_override("hover", _make_box(Color(0.12, 0.18, 0.29, 0.96), COLOR_AMBER_SUBTLE, 1, 8, 14, 7))
		btn.add_theme_stylebox_override("pressed", _make_box(Color(0.08, 0.13, 0.22, 0.96), COLOR_AMBER_SUBTLE, 1, 8, 14, 7))


func _apply_tab_style(btn: Button, active: bool) -> void:
	btn.add_theme_font_size_override("font_size", 13)
	if active:
		btn.add_theme_color_override("font_color", COLOR_AMBER_BRIGHT)
		btn.add_theme_color_override("font_hover_color", COLOR_AMBER_BRIGHT)
		btn.add_theme_stylebox_override("normal", _make_box(COLOR_KEYCAP_BG, COLOR_AMBER_GOLD, 1, 8, 14, 7))
		btn.add_theme_stylebox_override("hover", _make_box(Color(0.92, 0.73, 0.28, 0.26), COLOR_AMBER_BRIGHT, 1, 8, 14, 7))
	else:
		btn.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		btn.add_theme_color_override("font_hover_color", COLOR_TEXT_MAIN)
		btn.add_theme_stylebox_override("normal", _make_box(COLOR_GLASS_CARD, Color(0.28, 0.36, 0.50, 0.45), 1, 8, 14, 7))
		btn.add_theme_stylebox_override("hover", _make_box(Color(0.11, 0.17, 0.28, 0.92), COLOR_AMBER_SUBTLE, 1, 8, 14, 7))

class_name V5NPCAmbientChatter
extends Node3D
## =============================================================================
## No Way Home (V5) — Harare Street Chatter & Living Crowd Voices
## -----------------------------------------------------------------------------
## Attaches cleanly alongside V5NPCCrowdManager so walking through Harare CBD &
## Joina City feels alive with passing Zimbabwean street voices:
##   - Every 4.0–7.0 seconds, selects a nearby visible Harare NPC (4m–18m from
##     player, never the NPC currently in active [E] dialogue).
##   - Pops a subtle, billboarded floating Label3D right above their head with
##     soft fade-in/out over 3.5s, warm white text, and a subtle dark outline.
##   - Pulls authentic dialogue lines & Harare greetings from
##     res://data/npcs/harare_500_npcs.json (and active crowd slot records).
##   - Caps simultaneous floating bubbles to max 2 for a clean, cinematic view.
## =============================================================================

signal chatter_spawned(npc_id: String, npc_name: String, line: String)

const NPC_ROSTER_JSON_PATH: String = "res://data/npcs/harare_500_npcs.json"

## Timing & spatial tuning
const MIN_INTERVAL_SEC: float = 4.0
const MAX_INTERVAL_SEC: float = 7.0
const MIN_CHATTER_DIST: float = 4.0
const MAX_CHATTER_DIST: float = 18.0
const MIN_CHATTER_DIST_SQ: float = MIN_CHATTER_DIST * MIN_CHATTER_DIST
const MAX_CHATTER_DIST_SQ: float = MAX_CHATTER_DIST * MAX_CHATTER_DIST

## Bubble lifecycle & cap
const MAX_ACTIVE_BUBBLES: int = 2
const BUBBLE_DURATION_SEC: float = 3.5
const FADE_IN_SEC: float = 0.45
const FADE_OUT_SEC: float = 0.75
const NPC_REPEAT_COOLDOWN_SEC: float = 18.0

## Floating Label3D visual styling
const HEAD_BASE_HEIGHT: float = 2.08
const FLOAT_RISE_METERS: float = 0.14
const COLOR_WARM_WHITE := Color(0.99, 0.96, 0.89, 1.0)
const COLOR_DARK_OUTLINE := Color(0.06, 0.05, 0.04, 0.88)
const LABEL_FONT_SIZE: int = 26
const LABEL_OUTLINE_SIZE: int = 7
const LABEL_PIXEL_SIZE: float = 0.0046
const LABEL_WRAP_WIDTH: float = 460.0
const MAX_DISPLAY_CHARS: int = 128

## Fallback Harare greetings used only if JSON cannot be read
const FALLBACK_HARARE_GREETINGS: PackedStringArray = [
	"Mhoro shamwari!",
	"Maswera sei?",
	"Sharp sharp! Harare is moving today.",
	"Hesi boss! Watch the kombis on Jason Moyo.",
	"Zvirisei? Joina City is packed this afternoon.",
	"Kanjani! Fresh air up by First Street.",
]

@export var chatter_enabled: bool = true
@export var require_camera_frustum: bool = true

var _player: Node3D = null
var _crowd_manager: Node = null
var _bubbles_root: Node3D = null

var _rng := RandomNumberGenerator.new()
var _sim_time: float = 0.0
var _next_spawn_timer: float = 2.5

## Active floating bubbles (capped at MAX_ACTIVE_BUBBLES == 2)
## Each entry: { "label": Label3D, "npc_node": Node3D, "npc_id": String,
##               "elapsed": float, "duration": float, "head_offset_y": float,
##               "force_fade": bool }
var _active_bubbles: Array[Dictionary] = []

## Per-NPC cooldowns and last-line memory to avoid repetition
var _npc_cooldown_until: Dictionary = {} # npc_id -> float (_sim_time)
var _npc_last_line_idx: Dictionary = {}  # npc_id -> int

## Cached dialogue & extracted Harare greetings from harare_500_npcs.json
var _json_loaded: bool = false
var _json_dialogue_by_id: Dictionary = {} # npc_id -> Array[String]
var _json_greetings_pool: Array[String] = []


func _ready() -> void:
	_rng.randomize()
	_ensure_bubbles_root()
	_load_harare_npc_json()
	_next_spawn_timer = _rng.randf_range(2.2, MIN_INTERVAL_SEC)


func _exit_tree() -> void:
	clear_all_bubbles()


## Attaches cleanly alongside V5NPCCrowdManager.
func setup(p_player: Node3D, p_crowd_manager: Node) -> void:
	_player = p_player
	_crowd_manager = p_crowd_manager
	_ensure_bubbles_root()
	if not _json_loaded:
		_load_harare_npc_json()
	_next_spawn_timer = _rng.randf_range(2.0, MIN_INTERVAL_SEC)


func set_enabled(p_enabled: bool) -> void:
	chatter_enabled = p_enabled
	if not chatter_enabled:
		clear_all_bubbles()


func clear_all_bubbles() -> void:
	for entry: Dictionary in _active_bubbles:
		var lbl: Label3D = entry.get("label", null) as Label3D
		if lbl != null and is_instance_valid(lbl):
			lbl.queue_free()
	_active_bubbles.clear()


func get_active_bubble_count() -> int:
	return _active_bubbles.size()


func get_status() -> Dictionary:
	return {
		"enabled": chatter_enabled,
		"active_bubbles": _active_bubbles.size(),
		"max_bubbles": MAX_ACTIVE_BUBBLES,
		"json_loaded": _json_loaded,
		"json_npc_count": _json_dialogue_by_id.size(),
		"greetings_pool_size": _json_greetings_pool.size(),
		"has_player": _player != null and is_instance_valid(_player),
		"has_crowd_manager": _crowd_manager != null and is_instance_valid(_crowd_manager),
	}


func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	_sim_time += dt

	_update_active_bubbles(dt)

	if not chatter_enabled:
		return
	if _crowd_manager == null or not is_instance_valid(_crowd_manager):
		return

	_next_spawn_timer -= dt
	if _next_spawn_timer > 0.0:
		return

	# Always schedule the next chatter check in the 4–7s window
	_next_spawn_timer = _rng.randf_range(MIN_INTERVAL_SEC, MAX_INTERVAL_SEC)

	if _active_bubbles.size() >= MAX_ACTIVE_BUBBLES:
		return

	_try_spawn_ambient_chatter()


# =============================================================================
# BUBBLE LIFECYCLE & SMOOTH HEAD TRACKING
# =============================================================================

func _ensure_bubbles_root() -> void:
	if _bubbles_root != null and is_instance_valid(_bubbles_root):
		return
	_bubbles_root = get_node_or_null("AmbientChatterBubbles") as Node3D
	if _bubbles_root == null:
		_bubbles_root = Node3D.new()
		_bubbles_root.name = "AmbientChatterBubbles"
		add_child(_bubbles_root)


func _update_active_bubbles(dt: float) -> void:
	if _active_bubbles.is_empty():
		return

	var talking_node: Node3D = _get_talking_npc_node()
	var talking_id: String = _get_talking_npc_id()

	var idx: int = _active_bubbles.size() - 1
	while idx >= 0:
		var entry: Dictionary = _active_bubbles[idx]
		var lbl: Label3D = entry.get("label", null) as Label3D
		var npc_node: Node3D = entry.get("npc_node", null) as Node3D
		var npc_id: String = str(entry.get("npc_id", ""))

		if lbl == null or not is_instance_valid(lbl) or npc_node == null or not is_instance_valid(npc_node) or not npc_node.visible:
			if lbl != null and is_instance_valid(lbl):
				lbl.queue_free()
			_active_bubbles.remove_at(idx)
			idx -= 1
			continue

		var elapsed: float = float(entry.get("elapsed", 0.0)) + dt
		var duration: float = float(entry.get("duration", BUBBLE_DURATION_SEC))

		# If the player starts [E] dialogue with this NPC, immediately dismiss their ambient bubble
		var entered_dialogue: bool = (
			(talking_node != null and npc_node == talking_node)
			or (not talking_id.is_empty() and npc_id == talking_id)
		)
		if entered_dialogue and not bool(entry.get("force_fade", false)):
			entry["force_fade"] = true
			elapsed = maxf(elapsed, duration - 0.25)

		entry["elapsed"] = elapsed

		if elapsed >= duration:
			lbl.queue_free()
			_active_bubbles.remove_at(idx)
			idx -= 1
			continue

		# Soft ease-in / hold / ease-out alpha curve over 3.5s
		var alpha: float = 1.0
		if elapsed < FADE_IN_SEC:
			alpha = _smoothstep01(elapsed / FADE_IN_SEC)
		elif elapsed > duration - FADE_OUT_SEC:
			alpha = _smoothstep01((duration - elapsed) / FADE_OUT_SEC)

		lbl.modulate = Color(COLOR_WARM_WHITE.r, COLOR_WARM_WHITE.g, COLOR_WARM_WHITE.b, COLOR_WARM_WHITE.a * alpha)
		lbl.outline_modulate = Color(COLOR_DARK_OUTLINE.r, COLOR_DARK_OUTLINE.g, COLOR_DARK_OUTLINE.b, COLOR_DARK_OUTLINE.a * alpha)

		# Follow walking NPC smoothly above their head with a subtle upward drift
		var progress: float = clampf(elapsed / duration, 0.0, 1.0)
		var drift_y: float = FLOAT_RISE_METERS * _smoothstep01(progress)
		var head_y: float = float(entry.get("head_offset_y", HEAD_BASE_HEIGHT))
		var npc_pos: Vector3 = _node_world_pos(npc_node)
		_set_node_world_pos(lbl, Vector3(npc_pos.x, npc_pos.y + head_y + drift_y, npc_pos.z))

		idx -= 1


func _try_spawn_ambient_chatter() -> void:
	var player_pos: Vector3 = _get_player_position()
	var talking_node: Node3D = _get_talking_npc_node()
	var talking_id: String = _get_talking_npc_id()
	var cam: Camera3D = _get_active_camera()

	var candidates: Array[Dictionary] = _collect_candidate_slots(player_pos, talking_node, talking_id, cam)
	if candidates.is_empty():
		return

	var chosen: Dictionary = candidates[_rng.randi_range(0, candidates.size() - 1)]
	var npc_node: Node3D = chosen["node"] as Node3D
	var rec: Dictionary = chosen.get("data", {}) as Dictionary
	var npc_id: String = str(rec.get("id", npc_node.name))
	var npc_name: String = str(rec.get("name", "Harare Citizen"))
	var line: String = _pick_chatter_line(rec, npc_id)
	if line.is_empty():
		return

	var h_scale: float = clampf(float(rec.get("height_scale", 1.0)), 0.88, 1.16)
	var head_offset_y: float = HEAD_BASE_HEIGHT * h_scale

	var lbl: Label3D = _create_chatter_label(line)
	_ensure_bubbles_root()
	_bubbles_root.add_child(lbl)

	var npc_pos: Vector3 = _node_world_pos(npc_node)
	_set_node_world_pos(lbl, Vector3(npc_pos.x, npc_pos.y + head_offset_y, npc_pos.z))

	_active_bubbles.append({
		"label": lbl,
		"npc_node": npc_node,
		"npc_id": npc_id,
		"elapsed": 0.0,
		"duration": BUBBLE_DURATION_SEC,
		"head_offset_y": head_offset_y,
		"force_fade": false,
	})
	_npc_cooldown_until[npc_id] = _sim_time + NPC_REPEAT_COOLDOWN_SEC
	chatter_spawned.emit(npc_id, npc_name, line)


func _create_chatter_label(text_line: String) -> Label3D:
	var lbl := Label3D.new()
	lbl.name = "ChatterBubble"
	lbl.text = text_line
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.shaded = false
	lbl.double_sided = true
	lbl.no_depth_test = false
	lbl.fixed_size = false
	lbl.render_priority = 12
	lbl.font_size = LABEL_FONT_SIZE
	lbl.outline_size = LABEL_OUTLINE_SIZE
	lbl.pixel_size = LABEL_PIXEL_SIZE
	lbl.width = LABEL_WRAP_WIDTH
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	# Start fully transparent for the soft fade-in
	lbl.modulate = Color(COLOR_WARM_WHITE.r, COLOR_WARM_WHITE.g, COLOR_WARM_WHITE.b, 0.0)
	lbl.outline_modulate = Color(COLOR_DARK_OUTLINE.r, COLOR_DARK_OUTLINE.g, COLOR_DARK_OUTLINE.b, 0.0)
	return lbl


# =============================================================================
# CANDIDATE NPC SELECTION (4m–18m, VISIBLE, NOT IN ACTIVE [E] DIALOGUE)
# =============================================================================

func _collect_candidate_slots(
	player_pos: Vector3,
	talking_node: Node3D,
	talking_id: String,
	cam: Camera3D
) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var all_slots: Array = []

	var crowd_slots_v: Variant = _crowd_manager.get("_active_slots")
	if crowd_slots_v is Array:
		all_slots.append_array(crowd_slots_v as Array)

	var hero_slots_v: Variant = _crowd_manager.get("_hero_slots")
	if hero_slots_v is Array:
		all_slots.append_array(hero_slots_v as Array)

	for slot_v: Variant in all_slots:
		if not (slot_v is Dictionary):
			continue
		var slot: Dictionary = slot_v as Dictionary
		var node_v: Variant = slot.get("node", null)
		if not (node_v is Node3D):
			continue
		var npc_node: Node3D = node_v as Node3D
		if not is_instance_valid(npc_node) or not npc_node.visible:
			continue
		if npc_node.is_inside_tree() and not npc_node.is_visible_in_tree():
			continue

		# Never select the NPC currently in active [E] dialogue
		if talking_node != null and npc_node == talking_node:
			continue
		var rec: Dictionary = slot.get("data", {}) as Dictionary
		var npc_id: String = str(rec.get("id", npc_node.name))
		if not talking_id.is_empty() and npc_id == talking_id:
			continue

		# Skip NPCs already displaying a bubble or on repeat cooldown
		if _has_active_bubble_for(npc_node, npc_id):
			continue
		if float(_npc_cooldown_until.get(npc_id, -1.0)) > _sim_time:
			continue

		# Distance band: strictly 4m–18m from player
		var npc_pos: Vector3 = _node_world_pos(npc_node)
		var dist_sq: float = player_pos.distance_squared_to(npc_pos)
		if dist_sq < MIN_CHATTER_DIST_SQ or dist_sq > MAX_CHATTER_DIST_SQ:
			continue

		# Camera frustum visibility check so chatter appears on visible NPCs
		if require_camera_frustum and cam != null:
			var head_pos: Vector3 = npc_pos + Vector3(0.0, HEAD_BASE_HEIGHT, 0.0)
			if cam.is_position_behind(head_pos) or not cam.is_position_in_frustum(head_pos):
				continue

		candidates.append(slot)

	return candidates


func _has_active_bubble_for(npc_node: Node3D, npc_id: String) -> bool:
	for entry: Dictionary in _active_bubbles:
		if entry.get("npc_node", null) == npc_node:
			return true
		if not npc_id.is_empty() and str(entry.get("npc_id", "")) == npc_id:
			return true
	return false


func _get_talking_npc_node() -> Node3D:
	if _crowd_manager == null or not is_instance_valid(_crowd_manager):
		return null
	var talking_v: Variant = _crowd_manager.get("_talking_slot")
	if talking_v is Dictionary:
		var t_slot: Dictionary = talking_v as Dictionary
		if not t_slot.is_empty():
			var n_v: Variant = t_slot.get("node", null)
			if n_v is Node3D and is_instance_valid(n_v):
				return n_v as Node3D
	return null


func _get_talking_npc_id() -> String:
	if _crowd_manager == null or not is_instance_valid(_crowd_manager):
		return ""
	var talking_v: Variant = _crowd_manager.get("_talking_slot")
	if talking_v is Dictionary:
		var t_slot: Dictionary = talking_v as Dictionary
		if not t_slot.is_empty():
			var rec_v: Variant = t_slot.get("data", {})
			if rec_v is Dictionary:
				return str((rec_v as Dictionary).get("id", ""))
	return ""


# =============================================================================
# AUTHENTIC HARARE DIALOGUE & GREETINGS (harare_500_npcs.json)
# =============================================================================

func _load_harare_npc_json() -> void:
	_json_loaded = false
	_json_dialogue_by_id.clear()
	_json_greetings_pool.clear()

	var raw_text: String = ""
	if FileAccess.file_exists(NPC_ROSTER_JSON_PATH):
		raw_text = FileAccess.get_file_as_string(NPC_ROSTER_JSON_PATH)
	else:
		var abs_path: String = ProjectSettings.globalize_path(NPC_ROSTER_JSON_PATH)
		if FileAccess.file_exists(abs_path):
			raw_text = FileAccess.get_file_as_string(abs_path)

	if raw_text.is_empty():
		return

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return

	var root_dict: Dictionary = parsed as Dictionary
	var npcs_v: Variant = root_dict.get("npcs", [])
	if not (npcs_v is Array):
		return

	var seen_greetings: Dictionary = {}
	for rec_v: Variant in (npcs_v as Array):
		if not (rec_v is Dictionary):
			continue
		var rec: Dictionary = rec_v as Dictionary
		var npc_id: String = str(rec.get("id", ""))
		var dlg_v: Variant = rec.get("dialogue", [])
		if not (dlg_v is Array):
			continue

		var lines: Array[String] = []
		for item_v: Variant in (dlg_v as Array):
			var s: String = str(item_v).strip_edges()
			if s.is_empty():
				continue
			lines.append(s)
			# Extract short authentic Harare greeting openers (e.g. "Mhoro shamwari!", "Sharp sharp!")
			var greeting: String = _extract_short_greeting(s)
			if not greeting.is_empty() and not seen_greetings.has(greeting):
				seen_greetings[greeting] = true
				_json_greetings_pool.append(greeting)

		if not npc_id.is_empty() and not lines.is_empty():
			_json_dialogue_by_id[npc_id] = lines

	_json_loaded = not _json_dialogue_by_id.is_empty()


func _pick_chatter_line(rec: Dictionary, npc_id: String) -> String:
	var lines: Array[String] = []

	# 1. Prefer the NPC's own authentic dialogue lines from their active record
	var dlg_v: Variant = rec.get("dialogue", [])
	if dlg_v is Array:
		for item_v: Variant in (dlg_v as Array):
			var s: String = str(item_v).strip_edges()
			if not s.is_empty():
				lines.append(s)

	# 2. Fall back to harare_500_npcs.json lookup by NPC id
	if lines.is_empty() and _json_dialogue_by_id.has(npc_id):
		var cached: Array = _json_dialogue_by_id[npc_id] as Array
		for item_v: Variant in cached:
			lines.append(str(item_v))

	# 3. Mix in a crisp Harare greeting (~25% chance) so passersby occasionally toss a quick hello
	if not lines.is_empty() and _rng.randf() < 0.25:
		var quick_greet: String = _extract_short_greeting(lines[_rng.randi_range(0, lines.size() - 1)])
		if not quick_greet.is_empty():
			return quick_greet

	if not lines.is_empty():
		var chosen_idx: int = _rng.randi_range(0, lines.size() - 1)
		var last_idx: int = int(_npc_last_line_idx.get(npc_id, -1))
		if lines.size() > 1 and chosen_idx == last_idx:
			chosen_idx = (chosen_idx + 1) % lines.size()
		_npc_last_line_idx[npc_id] = chosen_idx
		return _trim_for_bubble(lines[chosen_idx])

	# 4. Final fallback: authentic Harare greetings extracted from harare_500_npcs.json
	if not _json_greetings_pool.is_empty():
		return _json_greetings_pool[_rng.randi_range(0, _json_greetings_pool.size() - 1)]

	return FALLBACK_HARARE_GREETINGS[_rng.randi_range(0, FALLBACK_HARARE_GREETINGS.size() - 1)]


func _extract_short_greeting(line: String) -> String:
	var excl_idx: int = line.find("!")
	var q_idx: int = line.find("?")
	var cut: int = -1
	if excl_idx >= 3 and excl_idx <= 28:
		cut = excl_idx
	if q_idx >= 3 and q_idx <= 28 and (cut == -1 or q_idx < cut):
		cut = q_idx
	if cut == -1:
		return ""
	return line.substr(0, cut + 1).strip_edges()


func _trim_for_bubble(line: String) -> String:
	if line.length() <= MAX_DISPLAY_CHARS:
		return line
	var cut_at: int = line.rfind(" ", MAX_DISPLAY_CHARS - 3)
	if cut_at < 40:
		cut_at = MAX_DISPLAY_CHARS - 3
	return line.substr(0, cut_at).strip_edges() + "..."


# =============================================================================
# SPATIAL & MATH HELPERS
# =============================================================================

func _get_player_position() -> Vector3:
	if _player != null and is_instance_valid(_player):
		return _node_world_pos(_player)
	if is_inside_tree():
		for grp: String in ["players", "player"]:
			for n: Node in get_tree().get_nodes_in_group(grp):
				if n is Node3D and is_instance_valid(n):
					return _node_world_pos(n as Node3D)
		var cam: Camera3D = _get_active_camera()
		if cam != null:
			return _node_world_pos(cam)
	return Vector3.ZERO


func _get_active_camera() -> Camera3D:
	if not is_inside_tree():
		return null
	var vp: Viewport = get_viewport()
	if vp == null:
		return null
	var cam: Camera3D = vp.get_camera_3d()
	if cam != null and is_instance_valid(cam):
		return cam
	return null


func _node_world_pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func _set_node_world_pos(node: Node3D, world_pos: Vector3) -> void:
	if node.is_inside_tree():
		node.global_position = world_pos
	else:
		node.position = world_pos


func _smoothstep01(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

extends Node
class_name HeistPlanner
## =============================================================================
## No Way Home — HeistPlanner (SYS-13)
## Heist Planning Board & Safehouse Hub controller for configuring the heist
## approach (STEALTH, DISGUISE, LOUD), assigning crew roles to Munashe, Tariro,
## and Gary, and tracking required prep items (keycards, forged plates,
## getaway kombi).
## =============================================================================

enum Approach {
	STEALTH,
	DISGUISE,
	LOUD,
}

enum CrewRole {
	UNASSIGNED,
	INFILTRATOR,
	HACKER,
	DRIVER,
	GUNMAN,
	LOOKOUT,
}

const APPROACH_NAMES: Dictionary = {
	Approach.STEALTH: "STEALTH",
	Approach.DISGUISE: "DISGUISE",
	Approach.LOUD: "LOUD",
}

const APPROACH_DESCRIPTIONS: Dictionary = {
	Approach.STEALTH: "Silent entry after hours. Low ZRP response if alarms stay off.",
	Approach.DISGUISE: "Walk in under cover with forged credentials and plates.",
	Approach.LOUD: "Heavy breach through the front. High ZRP heat from the start.",
}

const ROLE_NAMES: Dictionary = {
	CrewRole.UNASSIGNED: "Unassigned",
	CrewRole.INFILTRATOR: "Infiltrator",
	CrewRole.HACKER: "Hacker",
	CrewRole.DRIVER: "Driver",
	CrewRole.GUNMAN: "Gunman",
	CrewRole.LOOKOUT: "Lookout",
}

const CREW_MEMBERS: PackedStringArray = PackedStringArray([
	"Munashe",
	"Tariro",
	"Gary",
])

const PREP_ITEM_LABELS: Dictionary = {
	"keycards": "Keycards",
	"forged_plates": "Forged Plates",
	"getaway_kombi": "Getaway Kombi",
}

const APPROACH_REQUIRED_PREP: Dictionary = {
	Approach.STEALTH: ["keycards", "getaway_kombi"],
	Approach.DISGUISE: ["keycards", "forged_plates", "getaway_kombi"],
	Approach.LOUD: ["forged_plates", "getaway_kombi"],
}

signal approach_changed(approach: Approach, approach_name: String)
signal role_assigned(member: String, role: CrewRole, role_name: String)
signal prep_item_updated(item_id: String, acquired: bool)
signal heist_readiness_changed(is_ready: bool, missing_requirements: PackedStringArray)
signal heist_launched(plan_summary: Dictionary)

var current_approach: Approach = Approach.STEALTH

var crew_roles: Dictionary = {
	"Munashe": CrewRole.INFILTRATOR,
	"Tariro": CrewRole.HACKER,
	"Gary": CrewRole.DRIVER,
}

var prep_items: Dictionary = {
	"keycards": false,
	"forged_plates": false,
	"getaway_kombi": false,
}

var _ui_bound: bool = false
var _stealth_button: Button
var _disguise_button: Button
var _loud_button: Button
var _approach_desc_label: Label
var _role_options: Dictionary = {}
var _prep_checks: Dictionary = {}
var _prep_summary_label: Label
var _status_label: Label
var _launch_button: Button


func _ready() -> void:
	_bind_board_ui()
	_refresh_ui()
	_emit_readiness()


func set_approach(approach: Approach) -> void:
	if not APPROACH_NAMES.has(approach):
		return
	current_approach = approach
	approach_changed.emit(current_approach, get_approach_name(current_approach))
	_refresh_ui()
	_emit_readiness()


func set_approach_by_name(approach_name: String) -> bool:
	var normalized := approach_name.strip_edges().to_upper()
	for approach_key in APPROACH_NAMES.keys():
		if APPROACH_NAMES[approach_key] == normalized:
			set_approach(approach_key)
			return true
	return false


func get_approach_name(approach: Approach = current_approach) -> String:
	return str(APPROACH_NAMES.get(approach, "STEALTH"))


func assign_role(member: String, role: CrewRole) -> bool:
	if not crew_roles.has(member) or not ROLE_NAMES.has(role):
		return false
	crew_roles[member] = role
	role_assigned.emit(member, role, get_role_name(role))
	_refresh_ui()
	_emit_readiness()
	return true


func assign_role_by_name(member: String, role_name: String) -> bool:
	var normalized := role_name.strip_edges().to_lower()
	for role_key in ROLE_NAMES.keys():
		if str(ROLE_NAMES[role_key]).to_lower() == normalized:
			return assign_role(member, role_key)
	return false


func get_role(member: String) -> CrewRole:
	return crew_roles.get(member, CrewRole.UNASSIGNED)


func get_role_name(role: CrewRole) -> String:
	return str(ROLE_NAMES.get(role, "Unassigned"))


func set_prep_item(item_id: String, acquired: bool) -> bool:
	if not prep_items.has(item_id):
		return false
	prep_items[item_id] = acquired
	prep_item_updated.emit(item_id, acquired)
	_refresh_ui()
	_emit_readiness()
	return true


func has_prep_item(item_id: String) -> bool:
	return bool(prep_items.get(item_id, false))


func get_required_prep_items(approach: Approach = current_approach) -> PackedStringArray:
	var result := PackedStringArray()
	var req_list: Array = APPROACH_REQUIRED_PREP.get(approach, [])
	for item_id in req_list:
		result.append(str(item_id))
	return result


func get_missing_prep_items(approach: Approach = current_approach) -> PackedStringArray:
	var missing := PackedStringArray()
	for item_id in get_required_prep_items(approach):
		if not has_prep_item(item_id):
			missing.append(item_id)
	return missing


func are_prep_items_ready() -> bool:
	return get_missing_prep_items().is_empty()


func are_roles_ready() -> bool:
	var used_roles: Dictionary = {}
	for member in CREW_MEMBERS:
		var role: CrewRole = get_role(member)
		if role == CrewRole.UNASSIGNED:
			return false
		if used_roles.has(role):
			return false
		used_roles[role] = true
	return true


func get_missing_requirements() -> PackedStringArray:
	var missing := PackedStringArray()
	var seen_roles: Dictionary = {}
	for member in CREW_MEMBERS:
		var role: CrewRole = get_role(member)
		if role == CrewRole.UNASSIGNED:
			missing.append("Assign role to %s" % member)
		elif seen_roles.has(role):
			missing.append("Duplicate role: %s" % get_role_name(role))
		else:
			seen_roles[role] = member

	for item_id in get_missing_prep_items():
		var label := str(PREP_ITEM_LABELS.get(item_id, item_id))
		missing.append("Acquire %s" % label)

	return missing


func is_heist_ready() -> bool:
	return are_roles_ready() and are_prep_items_ready()


func get_plan_summary() -> Dictionary:
	var roles_by_name: Dictionary = {}
	for member in CREW_MEMBERS:
		roles_by_name[member] = get_role_name(get_role(member))

	return {
		"approach": get_approach_name(),
		"roles": roles_by_name,
		"prep_items": prep_items.duplicate(),
		"required_prep_items": Array(get_required_prep_items()),
		"missing_prep_items": Array(get_missing_prep_items()),
		"ready": is_heist_ready(),
	}


func launch_heist() -> bool:
	if not is_heist_ready():
		_emit_readiness()
		return false
	heist_launched.emit(get_plan_summary())
	return true


func _emit_readiness() -> void:
	heist_readiness_changed.emit(is_heist_ready(), get_missing_requirements())


func _bind_board_ui() -> void:
	var board := get_parent()
	if board == null:
		return

	var base := "BoardPanel/MarginContainer/MainVBox"
	_stealth_button = board.get_node_or_null(base + "/ColumnsHBox/ApproachColumn/StealthButton")
	_disguise_button = board.get_node_or_null(base + "/ColumnsHBox/ApproachColumn/DisguiseButton")
	_loud_button = board.get_node_or_null(base + "/ColumnsHBox/ApproachColumn/LoudButton")
	_approach_desc_label = board.get_node_or_null(base + "/ColumnsHBox/ApproachColumn/ApproachDescLabel")

	if _stealth_button != null:
		_stealth_button.pressed.connect(func() -> void: set_approach(Approach.STEALTH))
	if _disguise_button != null:
		_disguise_button.pressed.connect(func() -> void: set_approach(Approach.DISGUISE))
	if _loud_button != null:
		_loud_button.pressed.connect(func() -> void: set_approach(Approach.LOUD))

	var crew_col := base + "/ColumnsHBox/CrewColumn"
	var member_paths := {
		"Munashe": crew_col + "/MunasheRow/MunasheRoleOption",
		"Tariro": crew_col + "/TariroRow/TariroRoleOption",
		"Gary": crew_col + "/GaryRow/GaryRoleOption",
	}
	for member in member_paths.keys():
		var opt: OptionButton = board.get_node_or_null(member_paths[member])
		if opt != null:
			opt.clear()
			for role_key in ROLE_NAMES.keys():
				opt.add_item(str(ROLE_NAMES[role_key]), int(role_key))
			opt.item_selected.connect(func(idx: int) -> void:
				var role_id: int = opt.get_item_id(idx)
				assign_role(member, role_id as CrewRole)
			)
			_role_options[member] = opt

	var prep_col := base + "/ColumnsHBox/PrepColumn"
	var prep_paths := {
		"keycards": prep_col + "/KeycardsCheck",
		"forged_plates": prep_col + "/ForgedPlatesCheck",
		"getaway_kombi": prep_col + "/GetawayKombiCheck",
	}
	for item_id in prep_paths.keys():
		var chk: CheckBox = board.get_node_or_null(prep_paths[item_id])
		if chk != null:
			chk.toggled.connect(func(pressed: bool) -> void:
				set_prep_item(item_id, pressed)
			)
			_prep_checks[item_id] = chk

	_prep_summary_label = board.get_node_or_null(prep_col + "/PrepSummaryLabel")
	_status_label = board.get_node_or_null(base + "/FooterBar/StatusLabel")
	_launch_button = board.get_node_or_null(base + "/FooterBar/LaunchButton")
	if _launch_button != null:
		_launch_button.pressed.connect(func() -> void: launch_heist())

	_ui_bound = true


func _refresh_ui() -> void:
	if not _ui_bound:
		return

	if _stealth_button != null:
		_stealth_button.set_pressed_no_signal(current_approach == Approach.STEALTH)
	if _disguise_button != null:
		_disguise_button.set_pressed_no_signal(current_approach == Approach.DISGUISE)
	if _loud_button != null:
		_loud_button.set_pressed_no_signal(current_approach == Approach.LOUD)
	if _approach_desc_label != null:
		_approach_desc_label.text = str(APPROACH_DESCRIPTIONS.get(current_approach, ""))

	for member in _role_options.keys():
		var opt: OptionButton = _role_options[member]
		var target_id: int = int(get_role(member))
		var idx := opt.get_item_index(target_id)
		if idx >= 0:
			opt.select(idx)

	var req := get_required_prep_items()
	for item_id in _prep_checks.keys():
		var chk: CheckBox = _prep_checks[item_id]
		var label := str(PREP_ITEM_LABELS.get(item_id, item_id))
		var tag := " [REQUIRED]" if req.has(item_id) else " [OPTIONAL]"
		chk.text = label + tag
		chk.set_pressed_no_signal(has_prep_item(item_id))

	if _prep_summary_label != null:
		var missing_prep := get_missing_prep_items()
		if missing_prep.is_empty():
			_prep_summary_label.text = "All required prep gear secured for %s." % get_approach_name()
		else:
			var names: PackedStringArray = PackedStringArray()
			for item_id in missing_prep:
				names.append(str(PREP_ITEM_LABELS.get(item_id, item_id)))
			_prep_summary_label.text = "Missing (%s): %s" % [get_approach_name(), ", ".join(names)]

	var ready := is_heist_ready()
	if _status_label != null:
		if ready:
			_status_label.text = "STATUS: READY FOR %s LAUNCH" % get_approach_name()
		else:
			var reqs := get_missing_requirements()
			_status_label.text = "STATUS: %s" % "; ".join(reqs)
	if _launch_button != null:
		_launch_button.disabled = not ready

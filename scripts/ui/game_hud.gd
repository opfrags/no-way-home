extends CanvasLayer
## =============================================================================
## No Way Home — GameHUD (minimal playable shell)
## -----------------------------------------------------------------------------
## Shows who you are controlling, the current mode, and the prompt for whatever
## is in reach. Also owns mouse capture and the solo <-> local co-op toggle, so
## the blockout is actually playable with F5 instead of only test-drivable.
##
## Required node hierarchy (scenes/ui/game_hud.tscn):
##   GameHUD (CanvasLayer, THIS SCRIPT)
##   └── Margin (MarginContainer)
##       ├── StatusLabel (Label, top-left)
##       └── PromptBox (VBoxContainer, bottom-left)
##           ├── P1Prompt (Label)
##           └── P2Prompt (Label)
##
## Controls: Esc releases/captures the mouse, F2 toggles solo / local co-op.
##
## Extension notes for other agents:
##   - Split-screen co-op: replace the single prompt column with per-viewport
##     HUDs; the data source (GameContext + get_interaction_target) stays.
##   - Mission subtitles, phone UI and money counters hang off this node.
## =============================================================================

class_name GameHUD

@onready var status_label: Label = $Margin/StatusLabel
@onready var p1_prompt: Label = $Margin/PromptBox/P1Prompt
@onready var p2_prompt: Label = $Margin/PromptBox/P2Prompt


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_mouse"):
		var captured := Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if captured else Input.MOUSE_MODE_CAPTURED)
	if Input.is_action_just_pressed("toggle_coop"):
		var next: int = 0 if GameContext.mode == 1 else 1
		GameContext.set_mode(next)

	var mode_name := "SOLO" if GameContext.mode == 0 else "LOCAL CO-OP"
	var active: Node = GameContext.get_active_player()
	var active_name: String = active.character_name if active and "character_name" in active else "—"
	status_label.text = "%s · %s   [Tab] switch  [F2] co-op  [Esc] mouse" % [active_name, mode_name]

	p1_prompt.text = _prompt_for(0)
	p2_prompt.text = _prompt_for(1) if GameContext.mode == 1 else ""


func _prompt_for(slot: int) -> String:
	var player: Node = GameContext.get_player(slot)
	if player == null or not player.controlled:
		return ""
	var key := "E" if slot == 0 else "Enter"
	if "driving_vehicle" in player and player.driving_vehicle != null:
		return "P%d  [%s] Buda (get out)" % [slot + 1, key]
	var target: Node = player.get_interaction_target()
	if target == null:
		return ""
	return "P%d  [%s] %s" % [slot + 1, key, target.get_prompt(player)]

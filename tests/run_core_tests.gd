extends Node
## =============================================================================
## No Way Home — headless core-systems test
## -----------------------------------------------------------------------------
## Verifies the base-game systems that must work before any mission is built:
## movement, solo character switching, local co-op, vehicle enter/drive/exit,
## and two-way enterable buildings with interior streaming.
##
## Run it (no assets, no display, no GPU needed):
##   godot --headless --path . res://tests/core_tests.tscn
##
## It runs as a normal scene (not --script) so the GameContext autoload exists
## exactly as it does in the real game.
##
## Every check prints PASS/FAIL; the process exits 1 on any failure so CI can
## gate commits on it. Add new checks in _run() and keep them deterministic:
## drive input with Input.action_press/release, never with real key events.
## =============================================================================

const BLOCKOUT := "res://scenes/base/harare_blockout.tscn"

var _failures: int = 0
var _checks: int = 0


func _ready() -> void:
	_run()


func _check(label: String, condition: bool, detail: String = "") -> void:
	_checks += 1
	if condition:
		print("PASS  ", label)
	else:
		_failures += 1
		print("FAIL  ", label, "  ", detail)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _release_all() -> void:
	for verb in ["move_forward", "move_back", "move_left", "move_right", "jump",
			"interact", "switch_character", "up", "down", "sprint"]:
		for prefix in ["p1_", "p2_"]:
			Input.action_release(prefix + verb)


func _run() -> void:
	var lock_script := load("res://scripts/world/interiors/locked_doorway.gd") as Script
	_check("locked doorway script can instantiate", lock_script != null and lock_script.can_instantiate())
	if lock_script != null and lock_script.can_instantiate():
		var door: Doorway = lock_script.new() as Doorway
		_check("locked doorway uses the inherited lock by default", door.is_locked)
		door.call("unlock")
		_check("locked doorway unlocks", not door.is_locked)
		door.call("lock")
		_check("locked doorway relocks", door.is_locked)
		door.free()

	var scene: PackedScene = load(BLOCKOUT)
	_check("blockout scene loads", scene != null)
	if scene == null:
		_finish()
		return

	var world := scene.instantiate()
	add_child(world)
	await _frames(5)

	var p1: CharacterBody3D = world.get_node("Munashe")
	var p2: CharacterBody3D = world.get_node("Tariro")
	var kombi: VehicleBody3D = world.get_node("Kombi")
	var zone: Node = world.get_node("PhoneShopZone")
	var door_out: Area3D = world.get_node("ShopDoorOutside")
	var door_in: Area3D = world.get_node("ShopDoorInside")

	# --- registration & solo control ---------------------------------------
	_check("both pawns registered", GameContext.get_registered_slots().size() == 2,
		str(GameContext.get_registered_slots()))
	_check("solo starts on P1", p1.controlled and not p2.controlled)

	# --- movement -----------------------------------------------------------
	var start: Vector3 = p1.global_position
	Input.action_press("p1_move_forward")
	await _frames(45)
	_release_all()
	await _frames(10)
	var travelled := start.distance_to(p1.global_position)
	_check("P1 walks forward", travelled > 1.5, "moved %.2f m" % travelled)
	_check("P1 still on the ground", p1.is_on_floor())

	# --- solo character switch ---------------------------------------------
	Input.action_press("p1_switch_character")
	await _frames(3)
	_release_all()
	await _frames(3)
	_check("Tab switches to Tariro", GameContext.active_slot == 1, str(GameContext.active_slot))
	_check("switch hands over control", p2.controlled and not p1.controlled)

	var p2_start: Vector3 = p2.global_position
	Input.action_press("p2_move_forward")
	await _frames(45)
	_release_all()
	await _frames(5)
	_check("P2 moves on its own action set",
		p2_start.distance_to(p2.global_position) > 1.5,
		"moved %.2f m" % p2_start.distance_to(p2.global_position))

	# --- local co-op --------------------------------------------------------
	GameContext.set_mode(1) # Mode.LOCAL_COOP
	await _frames(2)
	_check("co-op controls both pawns", p1.controlled and p2.controlled)
	_check("switching is disabled in co-op", GameContext.switch_to_slot(0) == false)

	# --- vehicle enter / drive / exit --------------------------------------
	var seat: Area3D = kombi.get_node("DriverSeat")
	p1.global_position = seat.global_position + Vector3(0.6, 0.0, 0.0)
	p1.velocity = Vector3.ZERO
	await _frames(6)
	_check("seat is offered as a target", p1.get_interaction_target() == seat)
	_check("empty kombi is enterable", seat.can_interact(p1))
	p1.try_interact()
	await _frames(3)
	_check("P1 is driving", p1.driving_vehicle == kombi)
	_check("kombi marked occupied", kombi.is_occupied == true)
	_check("driver prefix handed to car", kombi.active_driver_prefix == "p1_",
		kombi.active_driver_prefix)
	_check("seated pawn hidden", p1.visible == false)
	_check("occupied kombi rejects second driver", seat.can_interact(p2) == false)

	var car_start: Vector3 = kombi.global_position
	Input.action_press("p1_up")
	await _frames(90)
	_release_all()
	await _frames(5)
	var drove := car_start.distance_to(kombi.global_position)
	_check("kombi drives under P1 input", drove > 0.5, "moved %.2f m" % drove)

	# Capture the marker BEFORE exiting: the kombi is still rolling, so its
	# marker keeps moving after the driver is on the pavement.
	var exit_marker: Marker3D = kombi.get_node("ExitMarker")
	var exit_target: Vector3 = exit_marker.global_position
	p1.exit_vehicle()
	_check("driver lands at exit marker",
		p1.global_position.distance_to(exit_target) < 0.05,
		"%.2f m off" % p1.global_position.distance_to(exit_target))
	await _frames(20)
	_check("exit clears occupancy", kombi.is_occupied == false and p1.driving_vehicle == null)
	_check("exit restores the pawn", p1.visible == true and p1.collision.disabled == false)
	# Regression guard: wheel raycasts must never see the player layer, or the
	# car is launched at ~70 m/s the instant the driver steps out.
	_check("car stays sane after exit", kombi.linear_velocity.length() < 15.0,
		"%.1f m/s" % kombi.linear_velocity.length())
	_check("vehicle mask excludes players", (kombi.collision_mask & 2) == 0,
		str(kombi.collision_mask))
	_check("driver settles on the pavement", p1.is_on_floor())

	# --- enterable building, solo + co-op ----------------------------------
	_check("interior starts unloaded", zone.is_loaded() == false)
	p1.global_position = door_out.global_position + Vector3(-0.4, -1.0, 0.0)
	await _frames(6)
	_check("street door is a target", p1.get_interaction_target() == door_out)
	p1.try_interact()
	await _frames(4)
	var inside: Marker3D = world.get_node("EntryMarkerInside")
	_check("doorway puts P1 inside", p1.global_position.distance_to(inside.global_position) < 0.2)
	_check("interior streamed in", zone.is_loaded() == true)
	_check("P1 counted as occupant", zone.occupants.size() == 1)
	_check("player records its zone", p1.current_zone == zone)

	p2.global_position = door_out.global_position + Vector3(-0.4, -1.0, 0.0)
	await _frames(6)
	p2.try_interact()
	await _frames(4)
	_check("co-op: both inside, zone still loaded",
		zone.occupants.size() == 2 and zone.is_loaded())

	p1.global_position = door_in.global_position + Vector3(-0.4, -1.0, 0.0)
	await _frames(6)
	p1.try_interact()
	await _frames(4)
	_check("P1 steps back out to the street", p1.current_zone == null)
	_check("interior stays for the player still inside",
		zone.occupants.size() == 1 and zone.is_loaded())

	p2.global_position = door_in.global_position + Vector3(-0.4, -1.0, 0.0)
	await _frames(6)
	p2.try_interact()
	await _frames(6)
	_check("empty shop releases its interior",
		zone.occupants.is_empty() and zone.is_loaded() == false)

	# --- HUD / mode toggle --------------------------------------------------
	var hud: CanvasLayer = world.get_node("HUD")
	_check("HUD is in the blockout", hud != null)
	GameContext.set_mode(0) # back to solo
	await _frames(2)
	Input.action_press("toggle_coop")
	await _frames(3)
	Input.action_release("toggle_coop")
	await _frames(3)
	_check("F2 switches to local co-op", GameContext.mode == 1, str(GameContext.mode))
	Input.action_press("toggle_coop")
	await _frames(3)
	Input.action_release("toggle_coop")
	await _frames(3)
	_check("F2 switches back to solo", GameContext.mode == 0, str(GameContext.mode))

	GameContext.switch_to_slot(0)
	p1.global_position = seat.global_position + Vector3(0.6, 0.0, 0.0)
	await _frames(6)
	var prompt_text: String = hud._prompt_for(0)
	_check("HUD offers the kombi prompt", prompt_text.contains("Pinda"), prompt_text)

	_finish()


func _finish() -> void:
	print("---")
	print("%d checks, %d failures" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
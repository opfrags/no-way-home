extends SceneTree
## =============================================================================
## No Way Home — VEH-05 (10,000L Diesel Bowser) Headless Unit & Smoke Test
## Run: godot --headless --path . --script res://tests/test_veh05_diesel_bowser.gd
## =============================================================================

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("FAIL: " + msg)
	else:
		print("PASS: " + msg)


func _initialize() -> void:
	print("=== VEH-05 Diesel Bowser (M12) Verification Suite ===")

	# 1. Manifest JSON check
	var manifest_path := "res://data/vehicles/veh05_diesel_bowser.json"
	_assert(FileAccess.file_exists(manifest_path), "Manifest JSON exists at " + manifest_path)
	if FileAccess.file_exists(manifest_path):
		var raw := FileAccess.get_file_as_string(manifest_path)
		var parsed = JSON.parse_string(raw)
		_assert(parsed is Dictionary, "Manifest JSON parses cleanly")
		if parsed is Dictionary:
			_assert(parsed.get("vehicle_id") == "VEH-05", "Manifest vehicle_id == VEH-05")
			_assert(parsed.get("tank_specs", {}).get("capacity_litres") == 10000, "Manifest tank capacity == 10000L")
			_assert(parsed.get("tank_specs", {}).get("hazmat_un_number") == "UN 1202", "Manifest UN code == UN 1202")

	# 2. PBR GLB exists on disk
	var glb_path := "res://assets/models/vehicles/veh05_diesel_bowser_pbr.glb"
	_assert(FileAccess.file_exists(glb_path), "PBR GLB exists at " + glb_path)

	# 3. Load and instantiate scene
	var scene_path := "res://scenes/vehicles/veh05_diesel_bowser.tscn"
	_assert(ResourceLoader.exists(scene_path), "Scene exists at " + scene_path)
	var packed := load(scene_path) as PackedScene
	_assert(packed != null, "PackedScene loads without error")

	if packed != null:
		var bowser := packed.instantiate() as Veh05DieselBowserController
		_assert(bowser != null, "Root instantiates as Veh05DieselBowserController")
		if bowser != null:
			root.add_child(bowser)

			# Verify key M12 nodes
			_assert(bowser.get_node_or_null("RearLadderClimbArea") != null, "RearLadderClimbArea present")
			_assert(bowser.get_node_or_null("TopCatwalkHatchArea") != null, "TopCatwalkHatchArea present")
			_assert(bowser.get_node_or_null("LadderBottomMarker") != null, "LadderBottomMarker present")
			_assert(bowser.get_node_or_null("CatwalkTopMarker") != null, "CatwalkTopMarker present")
			_assert(bowser.get_node_or_null("M12_SabotageHatchSocket") != null, "M12_SabotageHatchSocket present")
			_assert(bowser.get_node_or_null("WheelFL") != null and bowser.get_node_or_null("WheelRR") != null, "VehicleWheel3D nodes present")
			_assert(bowser.collision_mask == 5, "Collision mask excludes player layer (mask == 5)")

			# 4. Test climbable rear ladder flow
			var climber := Node3D.new()
			climber.name = "MunasheTestActor"
			root.add_child(climber)
			climber.global_position = bowser.get_ladder_bottom_position()

			var climb_started_flag := [false]
			var climb_completed_flag := [false]
			bowser.ladder_climb_started.connect(func(_a): climb_started_flag[0] = true)
			bowser.ladder_climb_completed.connect(func(_a): climb_completed_flag[0] = true)

			_assert(bowser.start_ladder_climb(climber), "start_ladder_climb succeeds near rear ladder")
			_assert(climb_started_flag[0], "ladder_climb_started signal emitted")

			var top_pos := bowser.finish_ladder_climb(climber)
			_assert(climb_completed_flag[0], "ladder_climb_completed signal emitted")
			_assert(bowser.is_actor_on_catwalk(climber), "Actor registered on top catwalk")
			_assert(climber.global_position.distance_to(top_pos) < 0.01, "Actor placed at CatwalkTopMarker")

			# 5. Test top catwalk manhole hatch sabotage state machine & M12 signal
			var hatch_opened_flag := [false]
			var hatch_sabotaged_flag := [false]
			var m12_signal_flag := [false]
			var m12_payload := [""]
			bowser.catwalk_hatch_opened.connect(func(_a): hatch_opened_flag[0] = true)
			bowser.catwalk_hatch_sabotaged.connect(func(_a, pid):
				hatch_sabotaged_flag[0] = true
				m12_payload[0] = pid
			)
			bowser.m12_diesel_bowser_sabotaged.connect(func(_b, _a, _pid): m12_signal_flag[0] = true)

			_assert(bowser.get_hatch_state_name() == "LOCKED", "Initial hatch state is LOCKED")
			_assert(bowser.open_catwalk_hatch(climber), "open_catwalk_hatch succeeds from catwalk")
			_assert(hatch_opened_flag[0] and bowser.get_hatch_state_name() == "OPEN", "Hatch transitions to OPEN")

			_assert(bowser.sabotage_catwalk_hatch(climber, "m12_diesel_sugar_charge"), "sabotage_catwalk_hatch succeeds")
			_assert(hatch_sabotaged_flag[0] and m12_signal_flag[0], "M12 sabotage signals emitted")
			_assert(m12_payload[0] == "m12_diesel_sugar_charge", "Sabotage payload ID preserved")
			_assert(bowser.get_hatch_state_name() == "SABOTAGED", "Hatch transitions to SABOTAGED")
			_assert(bowser.diesel_contaminated and bowser.engine_disabled, "Diesel contaminated and engine disabled after sabotage")
			_assert(not bowser.sabotage_catwalk_hatch(climber, "duplicate"), "Duplicate sabotage rejected")

			# 6. Lighting toggles & reset
			bowser.set_headlights_enabled(true)
			_assert(bowser.headlights_enabled, "Headlights toggle on")
			bowser.reset_bowser_state()
			_assert(bowser.get_hatch_state_name() == "LOCKED" and not bowser.engine_disabled, "Reset restores LOCKED and driveable state")

			climber.queue_free()
			bowser.queue_free()

	if _failures.is_empty():
		print("ALL_VEH05_CHECKS_PASSED")
		quit(0)
	else:
		print("VEH05_CHECKS_FAILED: ", _failures.size())
		quit(1)

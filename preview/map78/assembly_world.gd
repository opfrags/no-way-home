extends Node3D
## MAP-78 opt-in game assembly. Never becomes project.godot's default by itself.
## Missing terrain is a visible hold, not flat fallback. Debug transfer is not a route.

const Terrain = preload("res://preview/map78/registered_terrain.gd")
const Player = preload("res://scenes/player/player.tscn")
const Hud = preload("res://scenes/ui/game_hud.tscn")
const AREA_NAMES = ["cbd_core","cbd_frontages","eastgate_fourth","highlands_park","ridgeway"]
var terrain: Node3D
var district_roots: Dictionary = {}
var players: Array[CharacterBody3D] = []
var note: Label
var current_area := "cbd_core"
var valid := false
var district_manifest: Array = []
var test_mode := false
var material_review := false

func _ready() -> void:
	test_mode = "--smoke" in OS.get_cmdline_user_args()
	material_review = "--materials-review" in OS.get_cmdline_user_args()
	call_deferred("boot")

func boot() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	note = Label.new()
	note.position = Vector2(20,100)
	note.add_theme_color_override("font_color",Color.WHITE)
	note.add_theme_color_override("font_outline_color",Color.BLACK)
	note.add_theme_constant_override("outline_size",6)
	ui.add_child(note)
	district_manifest = HarareFullMapManifest.get_all_districts(true)
	var trial := Terrain.new()
	trial.source_dir = "res://preview/map78/fixtures"
	trial.regular_manifest = "assembly_terrain.json"
	if not trial.load_source():
		trial.free()
		hold("Local verified terrain fixtures are missing or changed.")
		return
	terrain = trial
	add_child(terrain)
	for area: String in AREA_NAMES:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/osm/"+area+".json"))
		if not data is Dictionary:
			hold("Missing district data: "+area)
			return
		var zone := Node3D.new()
		zone.name = area
		add_child(zone)
		var opts := {"flat_ground_fragments":terrain.uncovered_rects,"provisional_facade_materials":material_review}
		var stats := ZoneBuilder.build_into(zone,data,opts)
		if int(stats.get("cells",0))<=0 or not zone.find_children("Ground","MeshInstance3D",true,false).is_empty():
			hold("Some "+area+" cells have no registered terrain.")
			return
		district_roots[area] = zone
		if material_review:
			var textured_nodes := 0
			for n: MeshInstance3D in zone.find_children("Buildings_*","MeshInstance3D",true,false):
				var mat := n.material_override as StandardMaterial3D
				if mat != null and mat.albedo_texture != null and mat.normal_texture != null and mat.roughness_texture != null:
					textured_nodes += 1
			print("MAP78_FACADES area=",area," textured_batches=",textured_nodes)
	await get_tree().physics_frame
	await get_tree().physics_frame
	add_child(Hud.instantiate())
	for slot in range(2):
		var pawn: CharacterBody3D = Player.instantiate()
		pawn.set("player_slot",slot)
		add_child(pawn)
		players.append(pawn)
	valid = true
	if not transfer("cbd_core"):
		hold("No safe measured CBD spawn.")
		return
	if test_mode:
		await verify_gameplay()

func hold(reason: String) -> void:
	valid = false
	note.text = "ASSEMBLY HELD: "+reason
	push_error(reason)
	if test_mode:
		get_tree().quit(1)

func measured_spawn(area: String, slot: int) -> Dictionary:
	var zone: Node3D = district_roots.get(area)
	if zone == null:
		return {}
	var shift := Vector3(0,0,0) if slot==0 else Vector3(3.0,0,0)
	var s: Vector3 = zone.to_global(ZoneBuilder.street_spawn(zone,shift))
	var check := Vector2(s.x,s.z)
	var y: float = terrain.sample_height(check)
	if not is_finite(y):
		return {}
	if slot == 1 and zone.to_global(ZoneBuilder.street_spawn(zone)).distance_to(s)<1.2:
		# Select a nearby open lateral lane if nearest list samples are identical.
		for delta: Vector2 in [Vector2(1.6,0),Vector2(-1.6,0),Vector2(0,1.6),Vector2(0,-1.6)]:
			var p := check+delta
			var hh: float = terrain.sample_height(p)
			if is_finite(hh) and absf(hh-y)<0.25 and _floor_only(p,hh):
				return {"p":Vector3(p.x,hh+0.5,p.y)}
		return {}
	return {"p":Vector3(s.x,y+0.5,s.z)} if _floor_only(check,y) else {}

func _floor_only(p: Vector2, y: float) -> bool:
	var a := Vector3(p.x,y+2.0,p.y)
	var b := Vector3(p.x,y-0.5,p.y)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))
	return not hit.is_empty() and hit.collider.name=="GroundCollision" and absf(hit.position.y-y)<0.01

func transfer(area: String) -> bool:
	if not valid:
		return false
	var places: Array[Vector3] = []
	for slot in range(players.size()):
		var place := measured_spawn(area,slot)
		if place.is_empty():
			return false
		places.append(place.p)
	for i in range(players.size()):
		players[i].teleport_to(places[i])
	current_area = area
	note.text = "MAP ASSEMBLY PREVIEW   |   "+area.replace("_"," ").to_upper()+"\nF7 CBD / F8 Highlands Park / F9 Ridgeway (debug travel)\nFive district scenes on measured terrain. City connections and entrances are not certified."+("\nGeneric PBR blockout materials are provisional." if material_review else "")
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if not valid or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_F7: transfer("cbd_core")
		KEY_F8: transfer("highlands_park")
		KEY_F9: transfer("ridgeway")

func verify_gameplay() -> void:
	var result := 0
	for area: String in ["cbd_core","highlands_park","ridgeway"]:
		if not transfer(area):
			result += 1
			print("MAP78_FAIL could not stage ",area)
			continue
		for i in 60:
			await get_tree().physics_frame
		var both_grounded := players[0].is_on_floor() and players[1].is_on_floor()
		var before := players[0].global_position
		Input.action_press("p1_move_forward")
		for i in 83:
			await get_tree().physics_frame
		Input.action_release("p1_move_forward")
		var moved := before.distance_to(players[0].global_position)
		var ok := both_grounded and moved>2.0 and players[0].is_on_floor()
		print("MAP78_PLAY area=",area," two_pawns_grounded=",both_grounded," moved_m=",moved," pass=",ok)
		if not ok: result += 1
		var out := OS.get_environment("NWH_CAPTURE_OUT")
		if not out.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var save := image.save_png(out.path_join("Godot assembly - "+area+".png"))
			print("MAP78_CAPTURE area=",area," save=",save)
			if save!=OK: result += 1
	print("MAP78_RESULT manifest_districts=",district_manifest.size()," pilot_scene_layers=",district_roots.size()," terrain_chunks=",terrain.coverage_rects().size()," failures=",result)
	get_tree().quit(result)

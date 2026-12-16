extends Node3D

const Registered = preload("res://entry_review/registered_entrance.gd")
const PIN := "af06f2a10398734a70c537de0a1c0d649f2a868d5c98d7299a0a83f52ae2acff"

const Pawn = preload("res://scenes/player/player.tscn")
var failed := 0
var checks := 0
var a
var b
var venue: InteriorZone
var locked: Doorway
var entry: Doorway
var exit: Doorway
var street: Marker3D
var foyer: Marker3D
var counts: Array[int] = []
var streams: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func mark(at: Vector3) -> Marker3D:
	var x := Marker3D.new()
	x.position = at
	add_child(x)
	return x

func slab(at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(18, 1, 16)
	shape.shape = box
	body.position = at
	body.add_child(shape)
	add_child(body)

func door(label: String, at: Vector3, dst: Marker3D, zone: InteriorZone, disabled: bool = false) -> Doorway:
	var x := Doorway.new()
	x.name = label
	x.position = at
	x.collision_layer = 8
	x.collision_mask = 0
	x.destination_path = NodePath("../" + str(get_path_to(dst)))
	if zone:
		x.interior_zone_path = NodePath("../" + str(get_path_to(zone)))
	x.is_locked = disabled
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 2.0, 1.2)
	c.position.y = 0.5
	c.shape = box
	x.add_child(c)
	add_child(x)
	return x

func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print(("PASS " if ok else "FAIL ") + name)

func settle() -> void:
	for i in range(8):
		await get_tree().physics_frame

func near_point(p, m: Marker3D) -> bool:
	return p.global_position.distance_to(m.position) < 0.18

func _run() -> void:
	GameContext.set_mode(GameContext.Mode.SOLO)
	slab(Vector3(0, -0.5, 0))
	slab(Vector3(30, -0.5, 0))
	var room := Node3D.new()
	var scene := PackedScene.new()
	scene.pack(room)
	room.free()
	var record := {
		"id":"SyntheticPublicVenue","status":"approved_public","footprint_sha":PIN,
		"exterior_trigger":Vector3(2,0,0),"exterior_landing":Vector3(2.8,0.02,0),
		"interior_trigger":Vector3(30.8,0,0),"interior_landing":Vector3(30,0.02,0),
		"room_origin":Vector3(30,0,0),"exterior_yaw":0.0,"interior_yaw":PI
	}
	var no_evidence := record.duplicate()
	no_evidence.status = "hold"
	check(Registered.mount(self,no_evidence,PIN,scene).has("hold"),"unapproved record refused")
	check(Registered.mount(self,record,"a".repeat(64),scene).has("hold"),"changed footprint refused")
	var no_sill := record.duplicate()
	no_sill.erase("exterior_landing")
	check(Registered.mount(self,no_sill,PIN,scene).has("hold"),"missing landing refused")
	var result := Registered.mount(self,record,PIN,scene)
	if result.has("hold"):
		check(false,"valid fixture did not mount: "+result.hold)
		get_tree().quit(1)
		return
	check(Registered.mount(self,record,PIN,scene).has("hold"),"duplicate ID refused")
	venue = result.zone
	street = result.street
	foyer = result.room
	venue.occupants_changed.connect(func(n: int) -> void: counts.append(n))
	venue.interior_loaded.connect(func(_x: Node3D) -> void: streams.append("load"))
	venue.interior_unloaded.connect(func() -> void: streams.append("unload"))
	locked = door("LockedAlternate", Vector3(-4, 0, 0), foyer, venue, true)
	entry = result.entry
	exit = result.exit

	a = Pawn.instantiate()
	a.position = Vector3(-4, 0.02, 0)
	add_child(a)
	await settle()
	check(a.get_interaction_target() == null and not a.try_interact() and absf(a.position.x + 4) < 0.02 and not venue.is_loaded(), "locked alternate rejected in actual pawn area reach")
	a.teleport_to(street.position)
	await settle()
	check(a.get_interaction_target() == entry and a.try_interact() and near_point(a, foyer) and a.current_zone == venue and venue.is_loaded(), "solo public threshold enters correct landing")
	await settle()
	check(a.get_interaction_target() == exit and a.try_interact() and near_point(a, street) and a.current_zone == null and not venue.is_loaded(), "solo exits to street and unloads when last")
	GameContext.set_mode(GameContext.Mode.LOCAL_COOP)
	b = Pawn.instantiate()
	b.player_slot = 1
	b.position = Vector3(-4, 0.02, 0)
	add_child(b)
	await settle()
	check(a.controlled and b.controlled, "GameContext local co-op controls both actual slots")
	check(a.try_interact() and near_point(a, foyer) and b.current_zone == null and not b.try_interact(), "co-op split: one enters while alternate stays locked")
	b.teleport_to(street.position)
	await settle()
	var shared_instance := venue.get_instance()
	check(b.try_interact() and venue.get_instance() == shared_instance and venue.occupants.size() == 2 and near_point(b, foyer), "co-op both inside same streamed instance")
	a.teleport_to(Vector3(31.2, 0.02, 0))
	b.teleport_to(Vector3(29.8, 0.02, 0))
	await settle()
	check(a.try_interact() and near_point(a, street) and b.current_zone == venue and venue.get_instance() == shared_instance and venue.occupants.size() == 1, "first co-op exit: only exiting player returns to street")
	await settle()
	check(b.try_interact() and near_point(b, street) and b.current_zone == null and venue.occupants.is_empty() and not venue.is_loaded(), "last co-op exit: street return and room unloaded")
	check(counts == [1,0,1,2,1,0] and streams == ["load","unload","load","unload"], "stream signal counts and paired resource lifecycle")
	print("FIXTURE %d/%d passed (synthetic scene; local pawns; no district gate)" % [checks-failed, checks])
	get_tree().quit(1 if failed else 0)

extends RefCounted
## Build one scene-ready public entrance using explicit, source-approved markers.
## No fallback to a guessed footprint edge, world y=0, or generic room.

static func mount(parent: Node3D, definition: Dictionary, footprint_sha: String, room: PackedScene) -> Dictionary:
	if not is_instance_valid(parent) or not parent.is_inside_tree() or room == null:
		return {"hold": "Missing live parent or authored interior"}
	if definition.get("status", "") != "approved_public" or definition.get("footprint_sha", "") != footprint_sha or footprint_sha.length() != 64 or not footprint_sha.is_valid_hex_number():
		return {"hold": "Unapproved entrance or changed footprint"}
	var id := str(definition.get("id", ""))
	if not id.is_valid_identifier() or parent.has_node(NodePath(id)):
		return {"hold": "Invalid or duplicate entrance ID"}
	var keys := ["exterior_trigger", "exterior_landing", "interior_trigger", "interior_landing", "room_origin"]
	for key: String in keys:
		var v: Variant = definition.get(key)
		if not v is Vector3 or not v.is_finite():
			return {"hold": "Missing or invalid explicit marker: " + key}
	for key: String in ["exterior_yaw", "interior_yaw"]:
		var t: Variant = definition.get(key)
		if not (t is float or t is int) or not is_finite(float(t)):
			return {"hold": "Invalid explicit orientation: " + key}
	var ext: Vector3 = definition.exterior_landing
	var inside: Vector3 = definition.interior_landing
	var ext_trigger: Vector3 = definition.exterior_trigger
	var int_trigger: Vector3 = definition.interior_trigger
	if ext.distance_to(ext_trigger) > 2.0 or inside.distance_to(int_trigger) > 2.0 or ext.distance_to(inside) < 0.65:
		return {"hold": "Markers do not form a usable pair of thresholds"}
	var holder := Node3D.new()
	holder.name = id
	var zone := InteriorZone.new()
	zone.name = "Zone"
	zone.interior_scene = room
	zone.position = definition.room_origin
	holder.add_child(zone)
	_add_marker(holder, "Street", ext, float(definition.exterior_yaw))
	_add_marker(holder, "Room", inside, float(definition.interior_yaw))
	var entry := _add_trigger(holder, "Entry", ext_trigger, NodePath("../Room"), NodePath("../Zone"))
	var exit := _add_trigger(holder, "Exit", int_trigger, NodePath("../Street"), NodePath(""))
	holder.set_meta("footprint_sha",footprint_sha)
	parent.add_child(holder)
	return {"holder":holder,"zone":zone,"entry":entry,"exit":exit,"street":holder.get_node("Street"),"room":holder.get_node("Room")}

static func _add_marker(parent: Node3D, label: String, at: Vector3, yaw: float) -> void:
	var m := Marker3D.new()
	m.name = label
	m.position = at
	m.rotation.y = yaw
	parent.add_child(m)

static func _add_trigger(parent: Node3D,label: String, at: Vector3, target: NodePath, zone: NodePath) -> Doorway:
	var d := Doorway.new()
	d.name = label
	d.position = at
	d.collision_layer = 8
	d.collision_mask = 0
	d.destination_path = target
	d.interior_zone_path = zone
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2,2.0,1.2)
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position.y = 0.5
	d.add_child(c)
	parent.add_child(d)
	return d

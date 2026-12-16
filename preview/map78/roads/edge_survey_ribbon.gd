extends RefCounted
## Measured edge pairs, not road class width estimates. Inputs in local metres,
## perpendicular/reviewed and in matching left/right station order with observed y.
## No automatic snapping, camber, bridge deck, sidewalk or junction inference.

static func build(left: PackedVector3Array, right: PackedVector3Array, evidence: Dictionary) -> Dictionary:
	if evidence.get("status") != "measured" or str(evidence.get("source_id","")).strip_edges().is_empty():
		return {"hold":"No reviewed metre-scale edge source"}
	if not evidence.get("grade_verified",false):
		return {"hold":"Height datum and road/deck grade not verified"}
	if left.size()!=right.size() or left.size()<2:
		return {"hold":"Need matching left/right stations"}
	var widths := PackedFloat32Array()
	var direction := PackedVector2Array()
	for i in range(left.size()):
		if not left[i].is_finite() or not right[i].is_finite():
			return {"hold":"Nonfinite edge"}
		var a := Vector2(left[i].x,left[i].z)
		var b := Vector2(right[i].x,right[i].z)
		var width := a.distance_to(b)
		if width<0.9 or width>55.0:
			return {"hold":"Width outside calibration limits"}
		var across := (b-a)/width
		if i>0:
			var previous := Vector2(left[i-1].x+right[i-1].x,left[i-1].z+right[i-1].z)*0.5
			var along := (a+b)*0.5-previous
			if along.length() < 0.20 or absf(across.dot(along.normalized())) > 0.25:
				return {"hold":"Mismatched or diagonal stations"}
			if across.dot(direction[i-1])<0.0:
				return {"hold":"Edges swap sides"}
		direction.append(across)
		widths.append(width)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(left.size()-1):
		_tri(s,left[i],right[i],right[i+1])
		_tri(s,left[i],right[i+1],left[i+1])
	s.index()
	s.generate_normals()
	return {"mesh":s.commit(),"widths_m":widths,"provenance":evidence.source_id}

static func _tri(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3) -> void:
	s.add_vertex(a)
	if (b-a).cross(c-a).y>0.0:
		s.add_vertex(c)
		s.add_vertex(b)
	else:
		s.add_vertex(b)
		s.add_vertex(c)

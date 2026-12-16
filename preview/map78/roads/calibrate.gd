extends SceneTree
const Ribbon=preload("res://preview/map78/roads/edge_survey_ribbon.gd")
const Surface=preload("res://preview/map78/roads/asphalt_metric.gdshader")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var l:=PackedVector3Array([Vector3(-3.1,0,8),Vector3(-3.1,0,0),Vector3(-3.1,-0.15,-8),Vector3(-3.1,-0.24,-18)])
	var r:=PackedVector3Array([Vector3(3.1,0,8),Vector3(3.1,0,0),Vector3(3.1,-0.15,-8),Vector3(3.1,-0.24,-18)])
	var proof:Dictionary={"status":"measured","grade_verified":true,"source_id":"synthetic calibration only; not a real street"}
	var stage:=Ribbon.build(l,r,proof)
	assert(not stage.has("hold"))
	for w:float in stage.widths_m:
		assert(absf(w-6.2)<0.00001)
	assert(Ribbon.build(l,r,{}).has("hold"))
	var swap:=r.duplicate()
	swap[1]=Vector3(-6,0,0)
	assert(Ribbon.build(l,swap,proof).has("hold"))
	var skew:=r.duplicate()
	skew[1]=Vector3(3.1,0,4)
	assert(Ribbon.build(l,skew,proof).has("hold"))
	proof.grade_verified=false
	assert(Ribbon.build(l,r,proof).has("hold"))
	var node:=Node3D.new()
	root.add_child(node)
	var m:=MeshInstance3D.new()
	m.mesh=stage.mesh
	var material:=ShaderMaterial.new()
	material.shader=Surface
	m.material_override=material
	node.add_child(m)
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("#a4afb7")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color.WHITE
	e.ambient_light_energy=0.75
	env.environment=e
	node.add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,-48,0)
	sun.light_energy=1.1
	node.add_child(sun)
	var c:=Camera3D.new()
	node.add_child(c)
	c.position=Vector3(-2.2,1.68,4.0)
	c.look_at(Vector3(0.2,0,-10))
	c.make_current()
	print("MAP78_ROAD_CALIBRATION width_m=6.2 four_widths=pass four_holds=pass triangle_faces=",m.mesh.get_faces().size()/3)
	var dest:=OS.get_environment("NWH_CAPTURE_OUT")
	if not dest.is_empty() and DisplayServer.get_name()!="headless":
		for i in range(7):
			await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(dest.path_join("Asphalt calibration - geometry and material test.png"))==OK)
	quit(0)

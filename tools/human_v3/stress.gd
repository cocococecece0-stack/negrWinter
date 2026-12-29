extends SceneTree
## Run against either checkout, with an absolute script path. Headless measures
## animation CPU. Vulkan collects counters, without reading back the viewport.
const Walker = preload("res://native/aurelia_walker.gd")
func _initialize(): call_deferred("_run")
func _run():
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position.y=1.52
	camera.fov=68.
	var cast := Node3D.new()
	root.add_child(cast)
	var people: Array[Walker] = []
	for i in 32:
		var actor := Walker.new()
		cast.add_child(actor)
		actor.setup(Color("38515b"),i%4,["Winter","Office","Dock","Guild"][floori(i/4.)%4])
		actor.position = Vector3((i%8-3.5)*1.04,0.,-[5.,11.,19.,36.][floori(i/8.)])
		actor.busy = i%7==0
		actor.seated = i%11==1
		actor.set_process(false)
		people.append(actor)
	var rendered := DisplayServer.get_name()!="headless"
	var samples := []
	var iterations := 3 if rendered else 120
	for batch in 7:
		var start := Time.get_ticks_usec()
		for j in iterations:
			var k := batch*iterations+j
			for actor in people:
				if not (actor.busy or actor.seated): actor.pose(k*.023,1.38)
				actor._process(1./60.)
			if rendered: await RenderingServer.frame_post_draw
		if batch>1: samples.append((Time.get_ticks_usec()-start)/float(iterations))
	var far := 0
	for person in people:
		if person.rig_size==11: far+=1
	assert(far==8)
	samples.sort()
	if rendered:
		var stream := Viewport.RENDER_INFO_TYPE_VISIBLE
		print("STRESS draws ",root.get_render_info(stream,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" primitives ",root.get_render_info(stream,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" video MiB ",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1))
	else: print("STRESS 32 visible (8 far) median CPU us/step ",snapped(samples[2],.1))
	cast.free()
	print("PASS 32 actors, four distances")
	quit()

extends SceneTree
## Run against either checkout, with an absolute script path. Headless measures
## animation CPU. Vulkan collects counters, without reading back the viewport.
const Walker = preload("res://native/aurelia_walker.gd")
func _initialize(): call_deferred("_run")
func _run():
	print("Viewport ",root.size," scale ",root.scaling_3d_scale)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position.y=1.52
	camera.fov=68.
	for n in [24,32,48]:
		for wide in [false,true]:
			await _measure(n,wide)
			await process_frame
			await process_frame
	quit()

func _measure(n:int,wide:bool):
	var cast := Node3D.new()
	root.add_child(cast)
	var people: Array[Walker] = []
	var depths := [8.,19.,29.,36.,43.,50.] if wide else [5.,11.,19.,36.,40.,46.]
	var expected := 0
	for i in n:
		var actor := Walker.new()
		cast.add_child(actor)
		actor.setup(Color("38515b"),i%4,["Winter","Office","Dock","Guild"][floori(i/4.)%4])
		var z: float = depths[floori(i/8.)]
		if z>25: expected+=1
		actor.position = Vector3((i%8-3.5)*1.04,0.,-z)
		actor.busy = i%7==0
		actor.seated = i%11==1
		actor.set_process(false)
		people.append(actor)
	var rendered := DisplayServer.get_name()!="headless"
	var times := []
	var batch_size := 1 if rendered else 120
	var warm := 16 if rendered else 2
	for batch in warm+(32 if rendered else 9):
		var start := Time.get_ticks_usec()
		for j in batch_size:
			var k := batch*batch_size+j
			for actor in people:
				if not (actor.busy or actor.seated): actor.pose(k*.023,1.38)
				actor._process(1./60.)
				if actor.is_processing(): actor.set_process(false)
			if rendered: await RenderingServer.frame_post_draw
		if batch>=warm: times.append((Time.get_ticks_usec()-start)/float(batch_size))
	var far := 0
	for person in people:
		if person.rig_size==11: far+=1
	assert(far==expected)
	times.sort()
	var result := {"actors":n,"wide":wide,"far":far,"us50":roundi(times[times.size()/2]),"us95":roundi(times[ceili(times.size()*.95)-1])}
	if rendered:
		var stream := Viewport.RENDER_INFO_TYPE_VISIBLE
		result.draws=root.get_render_info(stream,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		result.primitives=root.get_render_info(stream,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		result.video_mib=snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1)
	print("SAMPLE ",JSON.stringify(result))
	cast.free()

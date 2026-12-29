extends SceneTree
## Production batches only. Never depend on GPU MultiMesh readback in dummy mode.
const Props = preload("res://native/environment/props.gd")
var demo
var pool: Props
var seen := {}

func _initialize():
	call_deferred("_run")

func _seek(kind: String) -> Props.Item:
	for items in pool.batches.values():
		for item in items.values():
			if item.kind==kind and item.node.is_visible_in_tree(): return item
	return null

func _hit(item: Props.Item) -> Props.Spring:
	pool.reset()
	var side := Vector3.BACK
	if item.kind=="ServiceLeaf": side = item.axes.inverse()*Vector3.BACK
	var shoulder := item.centre+side*(item.half.z+.25)
	pool.impulse(shoulder,-side*4.)
	for response in pool.active:
		if response.item==item: return response
	return null

func _support(item: Props.Item):
	var t := item.last_pose
	if item.kind=="Pendant":
		assert(item.rest.origin.is_equal_approx(t.origin))
	elif item.kind=="ServiceLeaf":
		assert((t*(item.rest.affine_inverse()*item.pivot)).is_equal_approx(item.pivot))
	else:
		var floor_y := (item.rest*item.box).position.y
		assert(absf((t*item.box).position.y-floor_y)<.0003,item.kind)
		assert((t*(item.rest.affine_inverse()*item.pivot)-item.pivot).length()<.22,item.kind)

func _spring(item: Props.Item):
	var peaks := []
	for rate in [30,60]:
		var response := _hit(item)
		assert(response,item.kind)
		var peak := 0.
		for k in rate*6:
			pool.simulate(1./rate,item.centre+Vector3.UP*4.)
			_support(item)
			if response.item==null: break
			peak = maxf(peak,response.travel.length())
		assert(peak>.1 and peak<=1.001 and item.last_pose==item.rest,item.kind)
		peaks.append(peak)
	assert(absf(peaks[0]-peaks[1])<.07,item.kind)
	seen[item.kind] = true

func _slide(item: Props.Item):
	var peaks := []
	for rate in [30,60]:
		Engine.physics_ticks_per_second = rate
		var response := _hit(item)
		assert(response and response.slider,item.kind)
		var body := response.slider
		assert(body.mass==Props.SPECS[item.kind].x and body.collision_layer==0)
		for k in rate*3:
			await physics_frame
			pool.simulate(1./rate,item.centre+Vector3.UP*4.)
			_support(item)
			if not response.item: break
		print(item.kind," ",rate,"Hz physics ticks=",body.ticks," peak mm=",roundi(body.peak*1000.))
		assert(body.ticks>=2 and body.peak>.001 and body.peak<=body.stroke+.0001)
		assert(body.freeze and body.collision_mask==0 and item.last_pose==item.rest)
		peaks.append(body.peak)
	assert(absf(peaks[0]-peaks[1])<.019)
	Engine.physics_ticks_per_second = 60
	seen[item.kind] = true

func _run():
	root.disable_3d = true
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	pool = demo.get_node("Climate/PropResponse")
	pool.set_physics_process(false)
	demo.player.set_physics_process(false)
	for id in [0,2,8,9,10]:
		assert(city.travel(id))
		var visits := [demo.player.position]
		if id==9: visits.append_array([Vector3(11980,1,-300),Vector3(11980,1,300)])
		if id==10: visits.append_array([Vector3(16014,1,79),Vector3(16100,1,87)])
		for point in visits:
			demo.player.position = point
			city.stream(point)
			for j in 4: await physics_frame
			var n: int = demo.world.events.size()
			for kind in Props.SPECS:
				if seen.has(kind): continue
				var item := _seek(kind)
				if not item: continue
				if Props.ToolBody.SURFACES.has(kind):
					await _slide(item)
				else: _spring(item)
			assert(demo.world.events.size()==n)
			print(id," tested ",seen.keys())
			pool.reset()
		if id==9:
			var tool := _seek("Spanner")
			assert(tool and _hit(tool))
			demo.world.rewind_sector()
			assert(pool.active_count()==0 and tool.last_pose==tool.rest)
			assert(_hit(tool))
		if id==10:
			for proxy in pool.sliders: assert(proxy.freeze and proxy.collision_mask==0)
	assert(seen.size()>=12 and seen.has("Pendant") and seen.has("Spanner") and seen.has("ServiceLeaf"))
	assert(pool.peak_active<=12 and pool.sliders.size()==4)
	print("PASS ",seen.size()," contact classes, support, rigid slides, sleep, rewind and teardown")
	quit()

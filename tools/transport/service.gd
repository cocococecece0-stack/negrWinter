extends SceneTree
const Fleet = preload("res://native/transport/service.gd")
func _initialize(): call_deferred("_run")

func _run():
	var fleet := Fleet.new()
	fleet.yard = true
	root.add_child(fleet)
	var listener := Camera3D.new()
	root.add_child(listener)
	listener.position = Vector3(31,2,8)
	listener.look_at(Vector3(31,1,0))
	fleet.yard_step(.01,listener.position,true)
	for mesh in [fleet.near,fleet.far]:
		assert(mesh.get_surface_count()==1)
		var b: AABB = mesh.get_aabb()
		assert(absf(b.position.y)<.04 and absf(b.size.z-4.87)<.08)
		var a: Array = mesh.surface_get_arrays(0)
		var count := [0,0]
		var min_y := [1.,1.]
		for k in a[Mesh.ARRAY_VERTEX].size():
			var tag: Color = a[Mesh.ARRAY_COLOR][k]
			if maxf(tag.g,tag.b)>.6 and tag.r<.1 and minf(tag.g,tag.b)<.1:
				var i := int(tag.b>.6)
				var p: Vector3 = a[Mesh.ARRAY_VERTEX][k]
				assert(absf(p.z-[-1.4327,1.3523][i])<.45)
				min_y[i] = minf(p.y,min_y[i])
				count[i]+=1
		assert(count.min()>50 and min_y.max()<.04)
		print("VAN ",mesh.surface_get_array_index_len(0)/3," triangles, axle vertices ",count," tyre y ",min_y)
	for i in 300: fleet.yard_step(1./60.,Vector3(30,1,0),true)
	assert(fleet.speed[0]==0. and absf(fleet.station[0]-33.41)<.01)
	assert(not fleet.voices[0].motor.playing)
	for i in 300:
		fleet.yard_step(1./60.,listener.position,true)
		if fleet.direction>0.: break
	assert(fleet.direction>0. and not fleet.voices[0].motor.playing)
	for i in 135: fleet.yard_step(1./60.,listener.position,true)
	assert(fleet.speed[0]>0.)
	assert(fleet.voices[0].motor.playing)
	fleet.yard_step(.1,Vector3(200,1,0),true)
	assert(not fleet.visible and fleet.hulls[0].collision_layer==0 and not fleet.voices[0].motor.playing)
	print("PASS delivery bay, yield, reverse, LOD, emitter sleep")
	fleet.queue_free()
	quit()

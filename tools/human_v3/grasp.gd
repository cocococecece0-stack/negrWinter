extends SceneTree
func _initialize(): call_deferred("_run")

func _run():
	var hands := preload("res://native/morozov_viewmodel.gd").new()
	root.add_child(hands)
	for arm in hands.arms:
		var mesh: Mesh = arm.get_child(0).mesh
		var a := mesh.surface_get_arrays(mesh.get_surface_count()-1)
		var thumb := 0
		var finger := 0
		for uv in a[Mesh.ARRAY_TEX_UV2]:
			if uv.y>.8: finger+=1
			if uv.x>.8: thumb+=1
		assert(thumb>20 and finger>20 and finger<a[Mesh.ARRAY_TEX_UV2].size()*.39)
		print("Independent vertices ",thumb," thumb, ",finger," index")
	hands.play_action("interact")
	for tick in 17: hands.update_pose(1./60.,Vector3.ZERO,true,false)
	assert(hands.curl.y-hands.index_curl.y>.32 and hands.gestures.x==0.)
	hands.play_action("rewind")
	for tick in 25: hands.update_pose(1./60.,Vector3.ZERO,true,false)
	assert(hands.gestures.x>.95 and hands.indicator.emission_energy_multiplier>2.)
	for tick in 90: hands.update_pose(1./60.,Vector3.ZERO,true,false)
	assert(hands.gestures==Vector2.ZERO and absf(hands.index_curl.y-.27)<.001)
	hands.free()
	print("PASS different grip, interruption by rewind and idle return")
	quit()

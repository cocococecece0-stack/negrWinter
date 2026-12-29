extends SceneTree
## Numerical checks only. Run with and without --touch.
const Walker = preload("res://native/aurelia_walker.gd")
const Bay = preload("res://native/living/bay.gd")
func _initialize(): call_deferred("_test")

func _test():
	var hardware = preload("res://native/living/signal_kit.gd").new()
	for batch in hardware.batches:
		var bounds: AABB = batch.mesh.get_aabb()
		assert(batch.instance_count==4 and bounds.end.y>4.9 and bounds.position.y<0.)
	var lot := Node3D.new()
	root.add_child(lot)
	for i in 8:
		var bay = Bay.fit(lot,Vector3.ZERO,i)
		assert(bay.mesh.get_aabb().size.z>1. and bay.get_node("FloatGlass").position.z>.9)
		bay.free()
	var person := Walker.new()
	root.add_child(person)
	person.setup(Color.WHITE,1,"Winter")
	for profile in ["mobile_far","mobile","pc"]:
		var data := Walker.source(profile)
		assert(data.size()==4)
		for role in data:
			person.outfit = role
			person.current_lod = ""
			person._lod(profile)
			var mesh: Mesh = person.garment.mesh
			var skin: Skin = person.garment.skin
			var expected := 11 if profile=="mobile_far" else 13
			assert(mesh.get_surface_count()==1 and skin.get_bind_count()==expected and person.rig_size==expected)
			var arrays := mesh.surface_get_arrays(0)
			assert(arrays[Mesh.ARRAY_TANGENT]!=null)
			var poses: Array[Transform3D] = []
			for j in expected:
				var joint := person.rig.find_bone(skin.get_bind_name(j))
				assert(joint>=0)
				poses.append(person.rig.get_bone_global_pose(joint)*skin.get_bind_pose(j))
			var lo := Vector3.INF
			var hi := -Vector3.INF
			for v in arrays[Mesh.ARRAY_VERTEX].size():
				var p := Vector3.ZERO
				for k in range(4*v,4*v+4):
					var bone: int = arrays[Mesh.ARRAY_BONES][k]
					p += (poses[bone]*arrays[Mesh.ARRAY_VERTEX][v])*arrays[Mesh.ARRAY_WEIGHTS][k]
				lo = lo.min(p)
				hi = hi.max(p)
			print(profile," ",role," skinned ",lo," ",hi)
			assert(lo.y>-.17 and lo.y<.16 and hi.y>1.55 and hi.y<2.)
			assert(hi.x-lo.x<1.3 and hi.z-lo.z<1.)
	for step in 11:
		person.sit_fraction = step*.1
		person._apply(1./60.)
		for boot in [5,8]:
			var ankle := person.rig.get_bone_global_pose(person.joints[boot]).origin
			assert(absf(ankle.y-.108)<.012)
	person.sit_fraction = 0.
	person.seated = true
	person._apply(.12)
	var seated := person.rig.get_bone_global_pose(person.joints[5]).origin
	print("Seated ankle ",seated)
	assert(seated.z<-.33 and absf(seated.y-.108)<.02)
	person.free()
	var arms := preload("res://native/morozov_viewmodel.gd").new()
	root.add_child(arms)
	for arm in arms.arms:
		var mesh: Mesh = arm.get_child(0).mesh
		var surface := mesh.get_surface_count()-1
		var uv: PackedVector2Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV2]
		var high := 0.
		for coord in uv: high = maxf(high,coord.x)
		assert(high>.9)
	arms.free()
	print("PASS: signal pivots, eight room kits, 12 skinned LODs, seated pose, two thumb maps")
	quit()

extends SceneTree
## Audit the imported loops rather than counting the source files.
const Walker = preload("res://native/aurelia_walker.gd")
func _initialize(): call_deferred("_run")

func _run():
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(.38,1.6,-1.3)
	camera.look_at(Vector3.UP)
	var person := Walker.new()
	root.add_child(person)
	person.setup(Color.WHITE,0,"Winter")
	person.set_process(false)
	for profile in ["mobile","pc"]:
		var heads := {}
		for id in 17:
			var kit = Walker.Wardrobe.acquire(profile,id)
			var arrays: Array = kit.mesh.surface_get_arrays(0)
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var pattern: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var expr: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			assert(expr.size()==positions.size())
			var lid := Vector2i.ZERO
			var jaw := 0
			var iris := Vector2i.ZERO
			var portrait := PackedVector3Array()
			for i in positions.size():
				var v := positions[i]
				assert(v.is_finite() and normals[i].is_finite())
				var band := floori(pattern[i].x*.5)
				var side := int(v.x>0.)
				if band==4:
					var st := Vector2((pattern[i].x-8.05)/.9,pattern[i].y)*4.-Vector2(2.,3.)
					assert(st.distance_to(Vector2(.92,.92))>.17)
					iris[side]+=1
				elif band==1 and v.y>1.47:
					portrait.push_back(v)
					if expr[i].x<.24 and expr[i].x>.005: lid[side]+=1
					if expr[i].x>.51 and absf(expr[i].x-.75)>.01: jaw+=1
			assert(mini(iris.x,iris.y)>55 and mini(lid.x,lid.y)>6 and jaw>20)
			heads[hash(portrait)]=true
		assert(heads.size()==17)
		print(profile," 17 distinct heads, bilateral eyelids, cornea mask and speech UV")
	person.speaking=true
	var peak := Vector4.ZERO
	for k in 420:
		person._process(1./60.)
		peak=peak.max(person.face.last.abs())
	print("Expression peaks ",peak)
	assert(peak.x>.95 and peak.y>.07 and peak.z>.005)
	camera.position.z=-31.
	for k in 20: person._process(1./60.)
	assert(person.face.last==Vector4.ZERO and person.rig_size==11)
	person.free()
	print("PASS imported portraits, blinks, gaze, speech and LOD release")
	quit()

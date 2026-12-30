extends SceneTree
const Art=preload("res://assets/characters/creatures_v4/articulation.gd")
const City=preload("res://native/city.gd")
func _initialize(): call_deferred("_run")

func _run():
	var city=City.new()
	var min_ring:=INF
	var rear:=INF
	for tier in ["mobile","pc","far"]:
		for i in city.gates.size():
			var base: Vector3=city.gates[i]
			for key in Art.GATES:
				var gate=Art.gate_at(Transform3D(Basis.IDENTITY,base),key,tier)
				root.add_child(gate)
				var part=gate.find_child("Masonry",true,false)
				assert(absf(part.get_aabb().position.y)<.001)
				assert(gate.find_child("VFX",true,false).global_position.distance_to(base+Vector3.UP*3.5)<.001)
				assert(gate.find_children("*","CollisionObject3D").is_empty())
				for v in part.mesh.get_faces():
					assert(absf(v.x)<9.5 and absf(v.z)<9.5)
					min_ring=minf(min_ring,Vector2(v.x,v.y-3.5).length())
				gate.free()
		var wings=Art.spawn("wings",tier)
		var sentinel=Art.spawn("sentinel",tier)
		root.add_child(wings)
		root.add_child(sentinel)
		var spans:=[]
		for pair in [["folded","neutral"],["neutral","open"]]:
			for tick in 13:
				Art.pose(wings,"wings",pair[0],pair[1],tick/12.)
				Art.pose(sentinel,"sentinel","rest","awake",tick/12.)
				assert(sentinel.find_child("Target",true,false).global_position.is_zero_approx())
				assert(sentinel.find_child("Spall",true,false).visible==(tick<12))
				var r=wings.find_child("TipR",true,false).global_position
				var l=wings.find_child("TipL",true,false).global_position
				spans.append(r.x-l.x)
				assert(absf(l.x+r.x)<.001 and l.x<0. and r.is_finite())
				for part in wings.find_children("*","MeshInstance3D"):
					if part.name=="Harness": continue
					for vertex in part.mesh.get_faces():
						var p=part.to_global(vertex)
						rear=minf(rear,p.z)
						assert(p.z>.195 and p.y>.32 and (p.x>0)==part.name.ends_with("R"))
		print("ART ",tier," tip separation ",spans.front()," / ",spans[12]," / ",spans.back())
		assert(spans.back()>3.7)
		wings.free()
		sentinel.free()
	city.free()
	assert(min_ring>3.555)
	print("PASS 72 gate mounts, 78 articulated poses. min radial ",min_ring,", min sail/spar z ",rear)
	quit()

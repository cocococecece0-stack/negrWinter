extends SceneTree
## OpenGL / Vulkan with --disable-render-loop. This reads imported mesh
## vertices and submitted instance transforms, never an image.
const Lots = preload("res://native/morozov_winter/clearance.gd")

func _initialize(): call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("MultiMesh readback needs a rendering device. Use X11 and --disable-render-loop.")
		quit(2)
		return
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	var dressing = demo.get_node("StreetDressing")
	assert(dressing.tree_count==16 and dressing.real_tree_assets)
	var rooms: Array[AABB] = []
	for i in 4:
		var label: String = ["Flat_01","Flat_02","Shop","Workshop"][i]
		var center: Vector3 = demo.interiors.get_node(label).global_position
		assert(center==Lots.SITES[i])
		rooms.append(AABB(center-Vector3(4.125,.14,3.625),Vector3(8.25,6.16,7.25)))
	var faults := 0
	var changed := 0
	var total := 0
	var closest := INF
	var roots := {}
	for side in [-1,1]:
		for cell in 2:
			for variant in 2:
				var label := "Fir_%d_%d_%d_"%[side,cell,variant]
				var close: MultiMesh = dressing.get_node(label+"near").multimesh
				var outer: MultiMesh = dressing.get_node(label+"far").multimesh
				assert(close.instance_count==2 and outer.instance_count==2)
				for j in 2:
					var i := cell*4+j*2+variant
					var old := Transform3D(Basis(Vector3.UP,(i*3+side)*.89).scaled_local(Vector3.ONE*(.51+float((i*7+side+4)%5)*.041)),
						Vector3(side*(9.95 if i in [2,3,4,5] else 12.4),-.12,-17.5+i*5.))
					var current := close.get_instance_transform(j)
					assert(current.is_equal_approx(outer.get_instance_transform(j)))
					assert(is_equal_approx(current.origin.z,old.origin.z))
					assert(absf(current.origin.x)>7.7 and current.basis.determinant()>0.)
					roots[current.origin] = true
					if not current.is_equal_approx(old): changed += 1
					for mesh: Mesh in [close.mesh,outer.mesh]:
						for surf in 2:
							for point: Vector3 in mesh.surface_get_arrays(surf)[Mesh.ARRAY_VERTEX]:
								var after := current*point
								total += 1
								for room in rooms:
									if room.has_point(old*point): faults += 1
									var delta := after-after.clamp(room.position,room.end)
									closest = minf(closest,delta.length())
									assert(not room.grow(Lots.GUARD-.002).has_point(after))
	assert(faults>0 and changed==8 and roots.size()==16)
	print("PASS M10 wind margin, both tiers: old intersections=",faults," after=0 vertices=",total,
			" min distance=",closest," moved=",changed)
	demo.free()
	for i in 3: await process_frame
	quit()

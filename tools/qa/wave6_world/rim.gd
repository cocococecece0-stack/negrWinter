extends SceneTree
## Enter the real main scene. Cross-check every HLOD member against the
## collision owner, including material, transform, clearance and bounds.
func _initialize(): call_deferred("run")

func run():
	root.disable_3d=true
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 5: await process_frame
	var world:Node3D=current_scene.city
	var groups:=world.find_children("Foreland_*","MultiMeshInstance3D",false,false)
	var paired:={}
	var sample:=0
	for group:MultiMeshInstance3D in groups:
		var mm:=group.multimesh
		assert(group.visibility_range_begin>0. and group.visibility_range_end==0.)
		assert(mm.mesh.get_meta("scan_sha256")==FileAccess.get_sha256("res://assets/scans/coast_rocks_03.glb"))
		for i in mm.instance_count:
			var t:=mm.get_instance_transform(i)
			assert(not paired.has(t.origin))
			paired[t.origin]=[group,t]
	for solid in world.solids:
		if not solid[1].has_meta("relief"): continue
		var r:MeshInstance3D=solid[1]
		var group:MultiMeshInstance3D=r.get_node(r.visibility_parent)
		var pair:Array=paired[r.position]
		assert(pair[0]==group and pair[1].is_equal_approx(r.transform))
		assert(group.material_override==r.get_active_material(0))
		var far:AABB=r.transform*group.multimesh.mesh.get_aabb()
		assert(far.position.distance_to(solid[0].position)<.01 and far.end.distance_to(solid[0].end)<.01)
		var d:=group.get_aabb().get_center().distance_to(far.get_center())
		assert(d+group.visibility_range_begin+group.visibility_range_begin_margin<r.visibility_range_end)
		paired.erase(r.position)
		sample+=1
	assert(sample==224 and paired.is_empty())
	var apron=world.get_node("SkylineApron")
	var a=apron.mesh.surface_get_arrays(0)
	for n:Vector3 in a[Mesh.ARRAY_NORMAL]: assert(n.is_finite() and n.y>0.)
	for i in 384:
		var p:Vector3=a[Mesh.ARRAY_VERTEX][a[Mesh.ARRAY_INDEX][6*i]]
		assert(absf(maxf(absf(p.x),absf(p.z))-1080.)<.002 and absf(p.y+.03)<.001)
	print("FORELAND_PASS grouped=",groups.size()," owners=",sample," seam=384 facets=",a[Mesh.ARRAY_INDEX].size()/3)
	current_scene.queue_free()
	for i in 6: await process_frame
	quit()

extends RefCounted
## Garden runs keep the four original bench centres and entrance breaks.
const Kit = preload("res://native/morozov_props/kit.gd")

static func yard(parent: Node3D):
	var root := Node3D.new()
	root.name = "SnowGardens"
	parent.add_child(root)
	for bay in [-1.,1.]:
		var poses := []
		var rails := []
		for side in [-1.,1.]:
			var turn := Basis(Vector3.UP,-side*PI*.5)
			var seat := Transform3D(turn,Vector3(9.34*side,0,13.2*bay))
			poses.append(seat)
			for end in [-1.,1.]:
				rails.append(seat.translated_local(Vector3(2.65*end,0,0)))
		Kit.group(root,"seat",0,poses,16.,56.)
		Kit.group(root,"rail",0,rails,16.,56.)
	_posts(parent.get_parent().get_node_or_null("StreetDressing"))

static func _posts(dressing: Node3D):
	if not dressing: return
	# The 24 square posts are already isolated from the curb and snow
	# batches. Substitute their visuals only, keeping the original node.
	for node in dressing.get_children():
		if not node is MultiMeshInstance3D: continue
		var mm: MultiMesh = node.multimesh
		if mm.instance_count!=24 or not mm.mesh is BoxMesh: continue
		var poses := []
		for side in [-1.,1.]:
			for i in 12:
				var at := Vector3(side*6.1,.36,-18.+3.3*i)
				if DisplayServer.get_name()!="headless":
					var tr := mm.get_instance_transform(poses.size())
					if not tr.origin.is_equal_approx(at) or not tr.basis.get_scale().is_equal_approx(Vector3(.13,.72,.13)):
						return
				poses.append(Transform3D(Basis.IDENTITY,at-Vector3.UP*.36))
		node.name = "CurbPosts"
		mm.mesh = Kit.mesh("post")
		node.material_override = Kit.finish(0,Kit.Library.YARD)
		Kit.fill(node,poses)
		var far := Kit.batch(dressing,"post",0,true,Kit.Library.YARD)
		Kit.fill(far,poses)
		var bounds: AABB = mm.mesh.get_aabb().merge(far.multimesh.mesh.get_aabb())
		var box: AABB = poses[0]*bounds
		for pose: Transform3D in poses: box = box.merge(pose*bounds)
		node.custom_aabb = box
		far.custom_aabb = box
		node.visibility_range_end = 26.
		far.visibility_range_begin = 26.
		return

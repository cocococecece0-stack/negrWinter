extends RefCounted
## Only the lantern hall at the central ferry stop. All positions in metres.
const Prop = preload("res://native/street_prop.gd")

static func mesh_for(id: String, child := "") -> Mesh:
	var source := (load(Prop.ROOT+id+".glb") as PackedScene).instantiate()
	var part := source.find_child(child if child else "*",true,false) as MeshInstance3D
	var mesh := part.mesh
	source.free()
	return mesh

static func batch(parent: Node3D, label: String, mesh: Mesh, finish: Material, poses: Array[Transform3D], range_m: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = poses.size()
	for i in poses.size(): mm.set_instance_transform(i,poses[i])
	var group := MultiMeshInstance3D.new()
	group.name = label
	group.multimesh = mm
	group.material_override = finish
	group.visibility_range_end = range_m
	group.visibility_range_end_margin = 2.
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(group)
	return group

static func counters(exhibit: Node3D):
	var id := "chinese_commode"
	var cabinet := mesh_for(id)
	var wood := Prop.finish_for(id)
	var bounds := cabinet.get_aabb()
	# Two cabinets in each direction fill the existing 4 x 1.2 m counter.
	# Keep separate bounds per island so a near drawer cannot force the
	# highest mesh LOD on all the matching furniture across the room.
	var size := Vector3(1.995,.813,.596)
	var scale_basis := Basis.from_scale(size/bounds.size)
	for side: float in [-1.,1.]:
		for row in 3:
			var poses: Array[Transform3D] = []
			for facing: float in [-1.,1.]:
				var axes := Basis(Vector3.UP,PI if facing<0. else 0.)*scale_basis
				for dx: float in [-1.,1.]:
					var center := Vector3(side*8.+dx,.32,(row-1)*5.+facing*.30)
					poses.append(Transform3D(axes,center-axes*bounds.get_center()))
			batch(exhibit,"CarvedBase%d%d" % [int(side>0.),row],cabinet,wood,poses,36.)

static func front(proxy: MeshInstance3D):
	var id := "chinese_screen_panels"
	var finish := Prop.finish_for(id)
	for leaf in ["a","b"]:
		var panel := mesh_for(id,id+"_"+leaf)
		var poses := panel_poses(panel,leaf)
		var group := batch(proxy,"Peacock_"+leaf,panel,finish,poses,0.)
		group.visibility_parent = NodePath("..")

static func panel_poses(panel: Mesh, leaf: String) -> Array[Transform3D]:
	# Both leaves have a common hinge. The left leaf was authored
	# folded by 30 degrees. Open it against the existing masonry.
	var rotation := Basis(Vector3.UP,.524 if leaf=="b" else 0.)
	var size := Vector3(.676,1.603,.072)
	var basis := Basis.from_scale(Vector3(.938/size.x,2.66/size.y,1.54))*rotation
	var poses: Array[Transform3D] = []
	for side: float in [-1.,1.]:
		for bay in 5:
			var center := Vector3(side*(3.3+bay*2.)+(.47 if leaf=="a" else -.47),2.2,.132)
			poses.append(Transform3D(basis,center-basis*panel.get_aabb().get_center()))
	return poses

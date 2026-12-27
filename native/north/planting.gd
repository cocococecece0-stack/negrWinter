extends RefCounted
## Borrow the already textured meshes from the spawn courtyard, never
## duplicate their materials or add a new set of real-time lights.
static func place(body: Node3D, first: bool):
	var group := Node3D.new()
	group.name = "StreetFurniture"
	body.add_child(group)
	var city = body.get_parent()
	var scene = city.scene
	var dressing = scene.get_node("StreetDressing")
	var lighting = scene.get_node("WinterStreet/Lighting")
	var trees := [
		[Vector3(-17,0,25),Vector3(-14,0,42),Vector3(-19,0,46)],
		[Vector3(14,0,29),Vector3(17,0,37),Vector3(13,0,46)]
	] if first else [
		[Vector3(-12,0,54),Vector3(-15.4,0,59),Vector3(-14,0,80),Vector3(-12,0,87)],
		[Vector3(15,0,56),Vector3(12,0,65),Vector3(13,0,77),Vector3(14,0,83)]
	]
	for side in 2:
		for point in trees[side]:
			city._solid(body,point-body.position+Vector3.UP*1.28,Vector3(.21,2.74,.21))
		for level in ["near","far"]:
			var source := dressing.get_node_or_null("Fir_-1_0_%d_%s"%[side,level]) as MultiMeshInstance3D
			if not source: continue
			var near: bool = level=="near"
			# Keep each stand under 22 m. A single centre for the entire
			# block submitted all four near trees even across the junction.
			for start in range(0,trees[side].size(),3 if first else 2):
				var stand: Array = trees[side].slice(start,start+(3 if first else 2))
				var batch := _batch(group,source.multimesh.mesh,stand,true)
				batch.visibility_range_begin = 0. if near else 13.
				batch.visibility_range_end = 13. if near else 62.
	var lamps := [Vector3(-18,0,39),Vector3(17,0,25)] if first else [Vector3(-12,0,75),Vector3(13,0,60),Vector3(12,0,89)]
	for point in lamps:
		city._solid(body,point-body.position+Vector3.UP*1.81,Vector3(.24,3.8,.24))
	var lamp := lighting.lamp_mesh.duplicate() as Mesh
	# Diffusing glass instead of a transparent shell hiding a tiny bulb.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("fff1cd")
	glass.emission_enabled = true
	glass.emission = Color("ffcb87")
	glass.emission_energy_multiplier = 1.18
	for surface in lamp.get_surface_count():
		var mat := lamp.surface_get_material(surface)
		if mat and "glass" in mat.resource_name.to_lower():
			lamp.surface_set_material(surface,glass)
	_batch(group,lamp,lamps,false).visibility_range_end = 47.
	if not first: _benches(group,body)

static func _benches(group: Node3D, body: StaticBody3D):
	var source: Node = load("res://assets/scans/painted_wooden_bench.glb").instantiate()
	var mesh: Mesh = source.find_children("*","MeshInstance3D",true,false)[0].mesh
	source.free()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/painted_wooden_bench_diff_1k.jpg")
	mat.normal_enabled = true
	mat.normal_texture = load("res://assets/painted_wooden_bench_nor_gl_1k.jpg")
	mat.roughness = .79
	var points := [Vector3(-14,0,66),Vector3(13,0,73.5),Vector3(-12,0,83)]
	var benches := _batch(group,mesh,points,false)
	benches.material_override = mat
	benches.visibility_range_end = 40.
	var bounds := mesh.get_aabb()
	var factor := .86/bounds.size.y
	var foot := bounds.get_center()-Vector3.UP*bounds.size.y*.5
	for i in points.size():
		var p: Vector3 = points[i]-body.position-Vector3.UP*.062
		var basis := Basis(Vector3.UP,-signf(p.x)*PI*.5).scaled(Vector3.ONE*factor)
		benches.multimesh.set_instance_transform(i,Transform3D(basis,p-basis*foot))
		body.get_parent()._solid(body,p+Vector3.UP*.36,Vector3(bounds.size.z*factor,.72,bounds.size.x*factor))

static func _batch(group: Node3D, mesh: Mesh, points: Array, trees: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = points.size()
	for i in points.size():
		var p: Vector3 = points[i]
		var yaw := p.z*1.37 if trees else (0. if p.x<0. else PI)
		var scale_m := .39+.044*posmod(int(p.z),6) if trees else 1.
		var frame := Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_m)
		mm.set_instance_transform(i,Transform3D(frame,p-group.get_parent().position-Vector3.UP*.091))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(node)
	return node

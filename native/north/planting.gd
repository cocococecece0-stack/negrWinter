extends RefCounted
## Borrow the already textured meshes from the spawn courtyard, never
## duplicate their materials or add a new set of real-time lights.
static func place(body: Node3D, first: bool):
	var scene = body.get_parent().scene
	var dressing = scene.get_node("StreetDressing")
	var lighting = scene.get_node("WinterStreet/Lighting")
	var trees := [
		[Vector3(-17,0,25),Vector3(-14,0,42),Vector3(-19,0,46)],
		[Vector3(14,0,29),Vector3(17,0,37),Vector3(13,0,46)]
	] if first else [
		[Vector3(-13,0,54),Vector3(-12,0,62),Vector3(-14,0,80),Vector3(-12,0,87)],
		[Vector3(15,0,56),Vector3(12,0,65),Vector3(13,0,77),Vector3(14,0,83)]
	]
	for side in 2:
		for level in ["near","far"]:
			var source := dressing.get_node_or_null("Fir_-1_0_%d_%s"%[side,level]) as MultiMeshInstance3D
			if not source: continue
			var near: bool = level=="near"
			var batch := _batch(body,source.multimesh.mesh,trees[side],true)
			batch.visibility_range_begin = 0. if near else 24.
			batch.visibility_range_end = 24. if near else 88.
	var lamps := [Vector3(-18,0,39),Vector3(17,0,25)] if first else [Vector3(-12,0,75),Vector3(13,0,60),Vector3(12,0,89)]
	_batch(body,lighting.lamp_mesh,lamps,false).visibility_range_end = 57.

static func _batch(body: Node3D, mesh: Mesh, points: Array, trees: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = points.size()
	for i in points.size():
		var p: Vector3 = points[i]
		var yaw := p.z*1.37 if trees else (0. if p.x<0. else PI)
		var scale_m := .39+.044*posmod(int(p.z),6) if trees else 1.
		var frame := Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_m)
		mm.set_instance_transform(i,Transform3D(frame,p-body.position-Vector3.UP*.091))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.get_node("Severny14" if body.position.z==0. else "Severny16").add_child(node)
	node.transform = node.get_parent().transform.affine_inverse()
	return node

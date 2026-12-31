extends RefCounted
## Locate a real opening from its authored finish ID. No test geometry.
func pane(lib,eye:Vector3)->Dictionary:
	var best:={}
	var limit:=INF
	for id in lib.links:
		var node=instance_from_id(id)
		if not node.is_visible_in_tree(): continue
		for pair in lib.links[id]:
			var rec:Dictionary=lib.entries[pair[0]]
			if rec.domain!="facade": continue
			var src:String=rec.src.shader.resource_path
			var northern:=src.ends_with("north/elevation.gdshader")
			if not northern and not src.ends_with("urban_art/skin.gdshader"): continue
			var mesh:Mesh
			var tf:Transform3D=node.global_transform
			if node is MultiMeshInstance3D:
				var mm:MultiMesh=node.multimesh
				if not mm.instance_count or not mm.visible_instance_count: continue
				mesh=mm.mesh
				var near:=INF
				var which:=0
				for j in (mm.instance_count if mm.visible_instance_count<0 else mm.visible_instance_count):
					var d:float=eye.distance_squared_to(tf*mm.get_instance_transform(j).origin)
					if d<near:
						near=d
						which=j
				tf=tf*mm.get_instance_transform(which)
			else: mesh=node.mesh
			var arr:=mesh.surface_get_arrays(maxi(0,pair[1]))
			var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2 if northern else Mesh.ARRAY_TEX_UV]
			var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			for j in range(0,(idx.size() if idx.size() else v.size())-2,3):
				var k:=idx[j] if idx.size() else j
				if roundi(uv[k].x) not in ([5,6] if northern else [2]): continue
				var a:=tf*v[k]
				var b:=tf*v[idx[j+1] if idx.size() else j+1]
				var c:=tf*v[idx[j+2] if idx.size() else j+2]
				var face:Vector3=(c-a).cross(b-a)
				if face.length()<.41 or absf(face.normalized().y)>.18: continue
				var p:Vector3=(a+b+c)/3.
				if p.y<3.3 or p.y>14.: continue
				var score:=eye.distance_to(p)
				if score>=limit: continue
				limit=score
				best={"point":p,"normal":face.normalized(),"source":src}
	return best

func inspect(tree,d,cam:Camera3D):
	var opening:=pane(d.library,cam.global_position)
	assert(not opening.is_empty())
	var aim:Vector3=opening.point
	var n:Vector3=opening.normal
	var right:=Vector3.UP.cross(n).normalized()
	print("PANE ",opening)
	var pose:=cam.global_transform
	var point:=preload("layers.gd").new()
	point.view=cam.get_viewport()
	point.pose="shield"
	# Front of the panel, then the sign at grazing incidence.
	for side in [0.,2.5]:
		cam.global_position=Vector3(-5.+side,1.51,13.52)
		cam.look_at(Vector3(-5.,1.2,12.))
		if tree.live: point.sample("cabinet_"+str(side))
	cam.global_transform=pose
	point.pose="window"
	for offset in [Vector2(1.8,0.),Vector2(1.2,6.7),Vector2(4.,-3.),Vector2(41.,0.),Vector2(43.,0.),Vector2(109.,0.),Vector2(111.,0.)]:
		cam.global_position=aim+n*offset.x+right*offset.y
		cam.look_at(aim+Vector3.UP*(3.15 if offset.y<0. else 0.))
		print("ANGLE ",cam.global_position," ",-cam.global_basis.z)
		if tree.live: point.sample(str(offset))
	cam.global_transform=pose
	point.pose="weather"
	for front in ["clear","cloud","rain","storm","snow","fog","clear"]:
		d.present(17.95,front)
		await tree.wait(1)
		if tree.live: point.sample(front+"_start")
		await tree.wait(62)
		if tree.live: point.sample(front+"_settled")
		assert(d.light.mix_state.air.distance_to(d.light.FRONTS[front])<.023)
	print("INSPECTION_OK")

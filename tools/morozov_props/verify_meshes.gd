extends SceneTree
## Verify the actual engine imports. The mobile_far package has the same
## pivots as the two near packages. Interiors may omit the remote mesh.
const ROOT := "res://assets/morozov_props/"

func _initialize():
	var counts := {}
	var frames := {}
	for profile in ["mobile","pc","mobile_far"]:
		var folder: String = ROOT+profile+"/"
		var total := 0
		var models := 0
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".obj"): continue
			var path := folder+file
			var mesh := load(path) as ArrayMesh
			assert(mesh and mesh.get_surface_count()==1,path)
			var a := mesh.surface_get_arrays(0)
			var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
			var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			assert(not p.is_empty() and not ids.is_empty() and ids.size()%3==0,path)
			assert(n.size()==p.size() and uv.size()==p.size() and t.size()==4*p.size(),path)
			assert(a[Mesh.ARRAY_COLOR].size()==p.size(),path)
			for i in p.size():
				assert(p[i].is_finite() and uv[i].is_finite(),path)
				assert(absf(n[i].length()-1.)<.002,path)
				var tangent := Vector3(t[i*4],t[i*4+1],t[i*4+2])
				assert(absf(tangent.length()-1.)<.002 and absf(n[i].dot(tangent))<.01,path)
			for j in range(0,ids.size(),3):
				var u := ids[j]
				var v := ids[j+1]
				var w := ids[j+2]
				var face := (p[w]-p[u]).cross(p[v]-p[u])
				assert(face.length()>1e-10,path+" zero triangle "+str(j))
				assert(face.dot(n[u]+n[v]+n[w])>0.,path+" winding "+str(j))
				assert(absf((uv[v]-uv[u]).cross(uv[w]-uv[u]))>1e-11,path+" collapsed UV "+str(j))
				var finish := floori(uv[u].x/32.)
				assert(finish==floori(uv[v].x/32.) and finish==floori(uv[w].x/32.),path)
			var bounds := mesh.get_aabb()
			if profile=="mobile":
				counts[file] = ids.size()
				frames[file] = bounds
			else:
				assert(counts.has(file))
				if profile=="mobile_far": assert(ids.size()<=counts[file],path)
				var frame: AABB = frames[file]
				assert(frame.get_center().distance_to(bounds.get_center())<.21,path+" pivot")
			total += ids.size()/3
			models += 1
		assert(models>0)
		print("IMPORT ",profile," meshes=",models," triangles=",total)
	print("PROPS MESH PASS")
	quit()

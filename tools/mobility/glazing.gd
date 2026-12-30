extends SceneTree
const Fleet = preload("res://native/transport/garage/catalog.gd")
const Coach = preload("res://native/transport/garage/coach.gd")

func _initialize(): call_deferred("_run")

func _run():
	var failures := 0
	for spec in Fleet.Fleet:
		for tier in ["mobile","pc"]:
			var donor: Node = load(spec.root+tier+".glb").instantiate()
			var pane := donor.find_child("Panes",true,false) as MeshInstance3D
			var faces := pane.mesh.get_faces()
			var gaps := []
			for side in [-1.,1.]:
				for j in 13:
					var turn := Basis(Vector3.BACK,-1.114*j/12.)
					for i in 9:
						var x := lerpf(-.428,.05,i/8.)
						var q := turn*Vector3(x,.069+.04*x,0)
						x = q.x+.132+side*spec.blade.x
						var h := q.y*cos(spec.slope)
						var u := x*x
						var fit: Array = Coach.GLASS[spec.key]
						var z: float = fit[0].dot(Vector4(1,h,h*h,h*h*h))+u*fit[1].dot(Vector4(1,h,h*h,u))-.019
						var at := Vector3(x,h+spec.blade.y,z)
						var nearest := INF
						for k in range(0,faces.size(),3):
							if faces[k].z>spec.column.z+.4: continue
							var hit = Geometry3D.segment_intersects_triangle(at-Vector3.BACK*.07,at+Vector3.BACK*.07,faces[k],faces[k+1],faces[k+2])
							if hit!=null: nearest = minf(nearest,hit.z-z)
						if nearest==INF: continue
						gaps.append(nearest)
						if nearest<.008 or nearest>.041: failures+=1
			gaps.sort()
			print(spec.key," ",tier," rays ",gaps.size()," blade centre to glass along Z (mm) ",gaps.front()*1000," / ",gaps[gaps.size()/2]*1000," / ",gaps.back()*1000)
			assert(gaps.size()>=228)
			donor.free()
	print("GLASS outside tolerance ",failures)
	assert(failures==0)
	print("PASS 13 sweep angles per screen on both LODs")
	quit()

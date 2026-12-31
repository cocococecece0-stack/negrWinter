extends SceneTree
## Offline, from the already licensed PR133 meshes. Output is loaded only
## during inspection, never in place of normal driving LODs.
const Hold=preload("res://native/transport/vehicle_registry/hold.gd")
var planes:Array[Plane]
var base:SurfaceTool
var lid:SurfaceTool
var count:=0
var original:=0.
var area:=0.

func _emit(st:SurfaceTool,poly:Array):
	for j in range(1,poly.size()-1):
		var v:Vector3=poly[0][0]
		var n:Vector3=(poly[j][0]-v).cross(poly[j+1][0]-v)
		if n.length_squared()<1.e-19: continue
		if st==lid: count+=1
		area+=n.length()*.5
		for i in [0,j,j+1]:
			st.set_uv(poly[i][2])
			st.set_normal(poly[i][1])
			st.add_vertex(poly[i][0])

func _cut(poly:Array):
	for plane in planes:
		var keep:=[]
		var scrap:=[]
		var last:Array=poly[-1]
		var a:=plane.distance_to(last[0])
		for pt in poly:
			var b:=plane.distance_to(pt[0])
			if (a<0.)!=(b<0.):
				var t:=a/(a-b)
				var split:=[last[0].lerp(pt[0],t),last[1].lerp(pt[1],t).normalized(),last[2].lerp(pt[2],t)]
				scrap.append(split)
				keep.append(split)
			if b<0.: scrap.append(pt)
			else: keep.append(pt)
			a=b
			last=pt
		if scrap.size()>=3: _emit(base,scrap)
		if keep.size()<3: return
		poly=keep
	_emit(lid,poly)

func cut_surface(mesh:Mesh,name:String,library:MeshLibrary):
	var a:=mesh.surface_get_arrays(0)
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	assert(mesh.get_surface_count()==1 and indices.size()>0)
	count=0
	original=0.
	area=0.
	base=SurfaceTool.new()
	lid=SurfaceTool.new()
	for st in [base,lid]: st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,indices.size(),3):
		var poly:=[]
		for j in 3:
			var k:=indices[i+j]
			poly.append([points[k],a[1][k],a[4][k] if a[4]!=null else Vector2.ZERO])
		original+=.5*(points[indices[i+1]]-points[indices[i]]).cross(points[indices[i+2]]-points[indices[i]]).length()
		_cut(poly)
	assert(absf(area-original)<original*.0001+1.e-6,str([name,area,original]))
	if count==0: return
	for st in [base,lid]:
		st.index()
		if a[4]!=null: st.generate_tangents()
		var out:ArrayMesh=st.commit()
		assert(out.get_surface_count()==1)
		var id:=library.get_last_unused_item_id()
		library.create_item(id)
		library.set_item_name(id,name+("_lid" if st==lid else ""))
		library.set_item_mesh(id,out)

func _initialize():
	var dir:=Hold.PATH
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for model in Hold.CUT:
		var data:Vector4=Hold.CUT[model]
		planes.assign([Plane(Vector3.BACK,data.z),Plane(Vector3.UP,data.y),
			Plane(Vector3.RIGHT,-data.x),Plane(Vector3.LEFT,-data.x)])
		for tier in ["mobile","pc"]:
			var path:String="res://assets/vehicles/hero_v4/"+model+"/"+tier+".glb"
			var donor=load(path).instantiate()
			var library:=MeshLibrary.new()
			for part in donor.find_children("*","MeshInstance3D",true,false):
				if part.name in ["Coach","Trim","Panes","Tail"]:
					cut_surface(part.mesh,part.name,library)
			donor.free()
			assert(library.find_item_by_name("Coach_lid")!=-1)
			library.set_meta("source_sha256",FileAccess.get_sha256(path))
			library.set_meta("cut",data)
			var dest:String=dir+model+"_"+tier+".res"
			assert(ResourceSaver.save(library,dest,ResourceSaver.FLAG_COMPRESS)==OK)
			print("BAY ",model," ",tier," surfaces=",library.get_item_list().size())
	print("LUGGAGE_BAKE_PASS")
	quit()

extends SceneTree
## Validate the actual saved topology, including both owners of every rim edge.
const Contract=preload("res://native/interface/qa/survey_contract.gd")
const Rift=preload("res://native/noctis_rift/profile.gd")
const Geo=preload("res://native/country/geo.gd")

func _initialize():
	Geo.prepare()
	var model:Mesh=load(Contract.MESH)
	var plate:Texture2D=load(Contract.PLATE)
	assert(Contract.available(plate,model) and Contract.diagnostic.is_empty())
	assert(Geo.tracks.size()==13 and Geo.WORLD==Rect2(-4950,-2650,12000,12000))
	var charts:={}
	for key:Vector3i in model.get_meta("towns"):
		charts[key.x]=true
	assert(charts.size()==4)
	var net:PackedVector3Array=Rift.mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var wanted:={}
	for z in range(0,Rift.NZ+1,2):
		for x in range(0,Rift.NX+1,2):
			var point:=net[z*Rift.ROW+x]+Rift.BASE
			wanted[Geo.xz(point)]=point.y
	var data:=model.surface_get_arrays(0)
	var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var triangles:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var ids:={}
	for i in vertices.size():
		var q:=Geo.xz(vertices[i])
		if wanted.has(q) and absf(wanted[q]-vertices[i].y)<.001:
			ids[i]=true
	assert(ids.size()==wanted.size())
	var counts:={}
	var area:=0.
	var faces:=0
	for i in range(0,triangles.size(),3):
		var a:=triangles[i]
		var b:=triangles[i+1]
		var c:=triangles[i+2]
		if not (ids.has(a) or ids.has(b) or ids.has(c)): continue
		for pair in [Vector2i(a,b),Vector2i(b,c),Vector2i(c,a)]:
			if ids.has(pair.x) and ids.has(pair.y):
				counts[pair]=counts.get(pair,0)+1
		if ids.has(a) and ids.has(b) and ids.has(c):
			var twice:=Geo.xz(vertices[b]-vertices[a]).cross(Geo.xz(vertices[c]-vertices[a]))
			assert(twice>0.)
			area+=twice*.5
			faces+=1
	for edge in counts:
		assert(counts[edge]==1 and counts.get(Vector2i(edge.y,edge.x))==1)
	assert(faces==7000 and is_equal_approx(area,Geo.CITY[3].get_area()))
	print("SURVEY_PASS regions=",charts.keys()," tracks=",Geo.tracks.size()," knots=",ids.size(),
		" oriented_edges=",counts.size()," faces=",faces," area=",area," fallback=false")
	quit()

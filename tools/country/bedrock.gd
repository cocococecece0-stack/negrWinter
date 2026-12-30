extends SceneTree
## Check BOTH actual imported outcrop meshes against L0/L1/L2 triangles.
const G=preload("res://native/country/geo.gd")
const S=preload("res://native/country/section.gd")
const U=preload("res://native/country/undergrowth.gd")
func _initialize():
	G.prepare()
	var samples:=[]
	for id in ["tor","tor_far"]:
		var scene=load("res://assets/country/field/"+id+".glb").instantiate()
		var node=scene if scene is MeshInstance3D else scene.find_children("*","MeshInstance3D",true,false)[0]
		var a=node.mesh.surface_get_arrays(0)
		var facing:=Vector3.ZERO
		var j:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for i in range(0,j.size(),3):
			var p:=v[j[i]]
			facing+=(v[j[i+2]]-p).cross(v[j[i+1]]-p)
		assert(facing.normalized().dot(Vector3(0,1,1).normalized())>.84,str(facing))
		samples.append(v)
		scene.free()
	var total:=0
	var free:=0
	var buried:=0
	var worst:=-INF
	for loc in [Vector2(5990,4090),Vector2(5746,2636),Vector2(5570,3060),Vector2(5450,5710)]:
		for lod in [5,10,25]:
			var sector=S.new()
			sector.build(G.key(loc),lod)
			var outcrops:Array=sector.flora.get(U.CLIFF,[])
			for j in range(0,outcrops.size(),2):
				var xf:Transform3D=outcrops[j]
				for vertices:PackedVector3Array in samples:
					var low:=INF
					var high:=-INF
					for pt:Vector3 in xf*vertices:
						var gap:=pt.y-sector.soil(G.xz(pt))
						low=minf(low,gap)
						high=maxf(high,gap)
						if low<-.05 and high>.01: break
					worst=maxf(worst,low)
					if low>0.: free+=1
					if high<0.: buried+=1
					total+=1
	print("BEDROCK LOD checks=",total," floating=",free," buried=",buried," max lower bound=",worst)
	assert(free==0 and total>100)
	quit()

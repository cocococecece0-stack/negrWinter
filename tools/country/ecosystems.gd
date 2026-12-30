extends SceneTree
## Topology & habitat check, no renderer capture. Each of these real cells is
## built independently at three resolutions, including shorelines and cuts.
const G=preload("res://native/country/geo.gd")
const S=preload("res://native/country/section.gd")
const Wood=preload("res://native/country/woodland.gd")

func _initialize(): call_deferred("go")
func go():
	G.prepare()
	var wood=Wood.new()
	root.add_child(wood)
	var specimens:={}
	var checked:=0
	var peak:=0
	for at in [Vector2(-1210,6250),Vector2(1040,8180),Vector2(5990,4090),Vector2(180,7160),Vector2(5746,2636),Vector2(-1980,6192),Vector2(-3910,7770),Vector2(5800,2780),Vector2(-4000,310),Vector2(4030,7280),Vector2(2000,7510),Vector2(4630,-2410)]:
		var seen:={}
		var roots:=[]
		var k:=G.key(at)
		for lod in [5,10,25]:
			var sec:=S.new()
			sec.build(k,lod)
			var border:={}
			for j in sec.ground_vertices:
				var v:=sec.vertices[j]
				if v.x==0 or v.z==0 or v.x==200 or v.z==200: border[G.xz(v)]=v.y
			var area:=0.
			for i in range(0,sec.ground_end,3):
				var a:=G.xz(sec.vertices[sec.indices[i]])
				var b:=G.xz(sec.vertices[sec.indices[i+1]])
				var c:=G.xz(sec.vertices[sec.indices[i+2]])
				var tri:=(b-a).cross(c-a)*.5
				assert(tri>0.)
				area+=tri
			assert(area==40000.,str([at,area]))
			var current:=[]
			for s:Vector4 in sec.stems:
				var q:=Vector2(s.x,s.z)
				assert(absf(sec.soil(q)-s.y-.16*absf(s.w))<.002)
				assert(G.shoulder(q,G.floor_at(q))>=5.75 and G.pad(q)>=10.)
				current.append(Vector3(s.x,s.w,s.z))
				checked+=1
			var cursors:=[0,0]
			for tree in sec.stems:
				var f:=int(tree.w<0.)
				var j:int=cursors[f]
				var page:PackedFloat32Array=sec.canopies[f]
				assert(page[j+3]==tree.x and page[j+7]==tree.y and page[j+11]==tree.z)
				assert(page[j+5]==absf(tree.w) and page[j+13]>=0. and page[j+13]<=1.)
				cursors[f]+=16
			for f in 2: assert(cursors[f]==sec.canopies[f].size())
			if lod==5:
				roots=current
				seen=border
				wood.plant(k,sec)
				for kind:int in sec.flora: specimens[kind]=true
				peak=maxi(peak,sec.points.size()/3)
				print("HABITAT ",k," roots=",roots.size()," cohorts=",sec.flora.size()," collision=",sec.points.size()/3)
			else:
				assert(seen==border and seen.size()==160)
				assert(roots==current and sec.points.is_empty())
	# Exercise both a whole page and slices crossing all three rings.
	for distance in [0.,27.,88.,420.,1000.,1080.,2400.]:
		var camera:=Vector2(-1210.+distance,6250.)
		var expected:=[0,0,0,0,0,0]
		for pages in wood.plots.values():
			for species in 2:
				var roots:PackedFloat32Array=pages[species]
				for i in range(0,roots.size(),16):
					var v:=Vector2(roots[i+3],roots[i+11])-camera
					if v.length_squared()>1080.*1080.: continue
					expected[species*3+(0 if v.length_squared()<729. else (1 if v.length_squared()<7744. else 2))]+=1
		wood.last=Vector2.INF
		wood.update_visible(camera,.51)
		var actual:=[]
		for group in wood.near_batches: actual.append(group.multimesh.visible_instance_count)
		assert(wood.alternates.size()==8)
		for i in wood.alternates.size():
			actual[(i/4)*3+i%2]+=wood.alternates[i].multimesh.visible_instance_count
		assert(actual==expected,str([distance,actual,expected]))
	for i in 8: assert(specimens.has(i))
	assert(checked>1000)
	for node in wood.floor_cover.views:
		var mesh:Mesh=node.multimesh.mesh
		var data:=mesh.surface_get_arrays(0)
		assert(data[Mesh.ARRAY_TEX_UV] and data[Mesh.ARRAY_NORMAL] and data[Mesh.ARRAY_TANGENT])
		for key in ["plate","relief","arm"]:
			var tex:Texture2D=node.material_override.get_shader_parameter(key)
			assert(tex and tex.get_width() in [512,1024])
	wood.free()
	print("HABITAT PASS checks=",checked," peak faces=",peak)
	quit()

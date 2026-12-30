extends SceneTree
## Runtime readback of resource arrays. No dependence on bake intermediates.
const G=preload("res://native/country/geo.gd")
func _initialize():
	G.prepare()
	var ridges=load("res://native/country/ridges.res")
	var ink:Image=ridges.get_meta("land")
	assert(ink.get_format()==Image.FORMAT_RGBAH)
	var peak:=0.
	for j in 481:
		for i in 481:
			var h:=G.sample(-4950+i*25,-2650+j*25)
			peak=maxf(peak,absf(h-ink.get_pixel(i+38,j+38).a))
	assert(peak<.26)
	for level in ["mobile","desktop"]:
		var mesh:Mesh=ridges.get_meta(level)
		var v:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var ids:PackedInt32Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		var edges:={}
		for i in range(0,ids.size(),3):
			for a in 3:
				var p:=ids[i+a]
				var q:=ids[i+(a+1)%3]
				var e:=Vector2i(mini(p,q),maxi(p,q))
				edges[e]=edges.get(e,0)+1
		# No cracks at 25/50 m transition, even with the anchor offset.
		var radius:=2240. if level=="mobile" else 3380.
		for e:Vector2i in edges:
			if edges[e]==2: continue
			assert(edges[e]==1)
			var mid:Vector3=(v[e.x]+v[e.y])*.5
			assert(mid.length()<=637. or mid.length()>=radius+159.,str(mid))
		print("RING ",level," faces=",ids.size()/3," peak_elevation_error=",peak)
	var water:Mesh=G.data.get_meta("water")
	var plates:PackedVector3Array=water.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var areas:={}
	for i in range(0,plates.size()-4,4):
		var z:=roundi((plates[i].z+6000.)/50.)
		for x in range(roundi((plates[i].x+6000.)/50.),roundi((plates[i+1].x+6000.)/50.)):
			areas[Vector2i(x,z)]=true
	for z in 240:
		for x in 240:
			if areas.has(Vector2i(x,z)): continue
			for u in 11:
				for v in 11:
					assert(G.sample(-4950+x*50+u*5,-2650+z*50+v*5)>=G.SEA)
	assert(areas.size()<30000)
	print("CONTINUITY PASS patches=",areas.size(),"/57600 elevation nodes=",481*481)
	quit()

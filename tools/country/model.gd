extends SceneTree
## Bake the world relief and share the actual parcel transforms with horizon L2.
const B=preload("res://native/interface/relief.gd")
const G=preload("res://native/country/geo.gd")
const Cities=preload("res://native/interface/geography.gd")
var xyz:=PackedVector3Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()
var towers:={}
var count:=0
var board
func _initialize(): call_deferred("bake")

func vertex(p:Vector3,c:Color):
	xyz.append(p)
	colors.append(c.srgb_to_linear())
func join(i:int,j:int,k:int,l:int):
	indices.append_array(PackedInt32Array([i,j,k,k,j,l]))
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone:Color):
	var s:=xyz.size()
	for p in [a,b,c,d]: vertex(p,tone)
	join(s,s+1,s+2,s+3)

func bake():
	G.prepare()
	board=B.new()
	root.add_child(board)
	board.lod=1
	for z in range(241):
		for x in range(241):
			var a:=x*50-4950
			var b:=z*50-2650
			var h:=G.sample(a,b)
			var n:=Vector3(G.sample(a-25,b)-G.sample(a+25,b),50,G.sample(a,b-25)-G.sample(a,b+25)).normalized()
			var soil:=G.field(a,b)
			var tone:=Color("8b815f").lerp(Color("4f7258"),soil.g).lerp(Color("254d42"),soil.b)
			tone=tone.lerp(Color("716b64"),smoothstep(.08,.48,1.-n.y))
			tone=tone.lerp(Color("d9e0dd"),soil.r*(1.-.58*soil.b)).darkened(soil.a*.29)
			var region:=G.inside(Vector2(a,b))
			if region>=0: tone=[Color("879796"),Color("9c8779"),Color("537b79"),Color("736c7c")][region]
			tone=tone.darkened(.52*(1.-maxf(0.,n.dot(Vector3(-.7,.55,.45).normalized()))))
			vertex(Vector3(a,h,b),tone)
			if x and z:
				var i:=xyz.size()-1
				join(i-242,i-241,i-1,i)
	var surface:=[]
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX]=xyz.duplicate()
	surface[Mesh.ARRAY_COLOR]=colors.duplicate()
	surface[Mesh.ARRAY_INDEX]=indices.duplicate()
	var ridges:=ArrayMesh.new()
	ridges.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	assert(ResourceSaver.save(ridges,"res://native/country/ridges.res",ResourceSaver.FLAG_COMPRESS)==OK)
	var sea:=G.SEA
	quad(Vector3(-4950,sea,-2650),Vector3(7050,sea,-2650),Vector3(-4950,sea,9350),Vector3(7050,sea,9350),Color("23516a"))
	for j in G.tracks.size():
		var path:=G.tracks[j]
		var rail:=j>=11
		for i in range(0,path.size()-1,3):
			var a:=path[i]+Vector3.UP*3.
			var b:=path[mini(i+3,path.size()-1)]+Vector3.UP*3.
			var u:=Vector3.UP.cross(b-a).normalized()*(6. if rail else G.widths[j]*.85)
			quad(a-u,a+u,b-u,b+u,Color("e4a453") if rail else (Color("f1ddad") if j<6 else Color("bbaf90")))
			if G.bridges[j][i]:
				quad(a-u,b-u,a-u-Vector3.UP*4,b-u-Vector3.UP*4,Color("725540"))
	for f in 4:
		board.city=f
		var shift:Vector3=G.SHIFT[f]
		for k in Cities.cover(Cities.LIMIT[f],f):
			var at:=Vector3(k.x*100,0,k.y*100)+shift
			var cell:=Vector3i(f,floori(at.x/400),floori(at.z/400))
			if not towers.has(cell): towers[cell]=[PackedFloat32Array(),PackedFloat32Array(),PackedFloat32Array()]
			var parts:Array=towers[cell]
			if f!=3:
				for axis:Vector3 in [Vector3.RIGHT,Vector3.BACK]:
					var river:=f==2 and k.y==0 and axis==Vector3.RIGHT
					var center:=at+Vector3.UP*(.45 if river else 1.)
					var u:=axis*50.
					var v:=Vector3.UP.cross(axis)*(10. if river else 5.)
					quad(center-u-v,center+u-v,center-u+v,center+u+v,Color("194f63") if river else Color("505d60"))
			board.parcels(k)
			if f==3:
				board.block(k.x*100.,23.,38.,46.,8.,-8.,Color("84746a"))
				board.block(k.x*100.,-12.,4.,26.,1.,0.,Color("cca365"))
				board.block(k.x*100.,68.,32.,49.,7.,-7.,Color("938878"))
				if k.x<162: board.block(k.x*100.+50,70.,72.,6.,2.,0.,Color("bf955c"))
			for slot in 3:
				var data:PackedFloat32Array=board.buffers[slot]
				for i in range(0,data.size(),16):
					data[i+3]+=shift.x
					data[i+7]+=shift.y
					data[i+11]+=shift.z
					var tint:Color=[Color(Cities.P.COLORS[Cities.P.district(k)]) if f==0 else Color("acb6bf"),Color("6998aa") if k.x>82 else Color("af7961"),Color("bb8762"),Color("93798b")][f]
					for col in 3: data[i+12+col]=lerpf(data[i+12+col],tint[col],.52)
					count+=1
				parts[slot].append_array(data)
				board.buffers[slot]=PackedFloat32Array()
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=xyz
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.set_meta("towns",towers)
	mesh.set_meta("instances",count)
	assert(ResourceSaver.save(mesh,"res://native/country/relief.res",ResourceSaver.FLAG_COMPRESS)==OK)
	print("BAKED ",indices.size()/3," faces, ",count," transforms in ",towers.size()," blocks")
	board.queue_free()
	quit()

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

# Keep the 50 m continent and its town buffers. Replace only the 35 cells
# under Noctis with the actual rift sampled every 5 m. Adjacent triangles
# fan out to the same vertex IDs along the four sides, without skirts.
const Rift=preload("res://native/noctis_rift/profile.gd")
const PITCH:=5
var rim_cells:Array[PackedInt32Array]=[]

func rift_patch(stride:int,first:Vector2):
	var box:Rect2=G.CITY[3]
	var origin:=Vector2i((box.position-first)/50.)
	var grid:=Vector2i(box.size/PITCH)
	var points:PackedVector3Array=Rift.mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rows:=PackedInt32Array()
	var rim:={}
	var step:=int(PITCH/Rift.CELL)
	var ratio:=50/PITCH
	for z in grid.y+1:
		for x in grid.x+1:
			var p:=points[(z*Rift.ROW+x)*step]+Rift.BASE
			var id:=(origin.y+z/ratio)*stride+origin.x+x/ratio
			if x%ratio==0 and z%ratio==0:
				assert(G.xz(xyz[id]).is_equal_approx(G.xz(p)))
				xyz[id]=p
			else:
				colors.append(colors[id])
				id=xyz.size()
				xyz.append(p)
			rows.append(id)
			if x==0 or z==0 or x==grid.x or z==grid.y:
				rim[Vector2i(G.xz(p))]=id
			if x and z:
				var k:=rows.size()-1
				join(rows[k-grid.x-2],rows[k-grid.x-1],rows[k-1],id)
	for corners in rim_cells:
		var center:=xyz.size()
		xyz.append((xyz[corners[0]]+xyz[corners[1]]+xyz[corners[2]]+xyz[corners[3]])*.25)
		colors.append(colors[corners[0]])
		for j in 4:
			var a:=corners[j]
			var b:=corners[(j+1)%4]
			var start:=Vector2i(G.xz(xyz[a]))
			var end:=Vector2i(G.xz(xyz[b]))
			if rim.has(start) and rim.has(end):
				var delta:Vector2i=(end-start)/ratio
				for n in range(1,ratio):
					var next:int=rim[start+n*delta]
					indices.append_array(PackedInt32Array([center,a,next]))
					a=next
			indices.append_array(PackedInt32Array([center,a,b]))
	assert(rim_cells.size()==2*(grid.x+grid.y)/ratio)
	print("RIFT_SURVEY samples=",rows.size()," stitched=",rim.size()," fans=",rim_cells.size())

func bake():
	G.prepare()
	board=B.new()
	root.add_child(board)
	board.lod=1
	var shelf:=preload("shelf.gd").new()
	shelf.bake()
	# Draw a ragged, low-contrast fringe beyond the playable perimeter.
	# Keep the same world projection as the registered road centrelines.
	const RIM=14
	const GRID=241+2*RIM
	for z in GRID:
		for x in GRID:
			var a:=(x-RIM)*50-4950
			var b:=(z-RIM)*50-2650
			var ink:=shelf.image.get_pixel((x-RIM)*2+shelf.BORDER,(z-RIM)*2+shelf.BORDER)
			var outside:=Vector2(a,b).distance_to(Vector2(a,b).clamp(G.WORLD.position,G.WORLD.end))
			var erosion:=sin(a*.0026+b*.0022)*134.+cos(a*.0044-b*.007)*72.+sin(a*.016+b*.021)*39.
			var weather:=smoothstep(-135.,446.+erosion,outside) if outside>0. else 0.
			var tone:=Color(ink.r,ink.g,ink.b)
			if ink.a<G.SEA:
				tone=Color("407379").lerp(Color("21475f"),smoothstep(0.,28.,G.SEA-ink.a)).srgb_to_linear()
			tone=tone.lerp(Color("25323d").srgb_to_linear(),weather)
			var h:=maxf(ink.a,G.SEA)
			xyz.append(Vector3(a,h,b))
			colors.append(tone)
			if x and z:
				var i:=xyz.size()-1
				var center:=Vector2(a-25,b-25)
				var box:Rect2=G.CITY[3]
				if box.has_point(center): continue
				if center.distance_squared_to(center.clamp(box.position,box.end))==625.:
					rim_cells.append(PackedInt32Array([i-GRID-1,i-GRID,i,i-1]))
				else: join(i-GRID-1,i-GRID,i-1,i)
	rift_patch(GRID,G.xz(xyz[0]))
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
					# Thin secondary streets at world scale, preserve all lanes
					# and their true centre, accent long through routes.
					var span:=k.y if axis==Vector3.RIGHT else k.x
					var main:=posmod(span,10)==0
					var weight:=5.2 if main else 1.45
					var v:=Vector3.UP.cross(axis)*(10. if river else weight)
					var asphalt:=Color("535e61") if main else Color("758087")
					quad(center-u-v,center+u-v,center-u+v,center+u+v,Color("194f63") if river else asphalt)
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
					# Roof snow cover and planted yards match the same sample
					# as their ground. Preserve the actual locations and sizes.
					if f==0:
						var soil:=G.habitat(roundi(data[i+3]/5.)*5,roundi(data[i+11]/5.)*5)
						tint=tint.lerp(Color("a5ae99"),soil.b*.5).darkened(soil.b*.26)
					for col in 3: data[i+12+col]=lerpf(data[i+12+col],tint[col],.62)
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

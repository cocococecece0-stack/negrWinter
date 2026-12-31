extends RefCounted
## Shared survey for the map and distance shell. 25 m matches the outer
## streamed sectors. Only the last 700 m outside the playable rim are used
## by the atlas. No extra destinations, traffic, or simulation cells.
const G=preload("res://native/country/geo.gd")
const D=preload("res://native/horizon/parcel.gd")
const BORDER=38
const SIDE=481+BORDER*2
const STEP=25
var image:=Image.create_empty(SIDE,SIDE,false,Image.FORMAT_RGBAH)

func sample_at(x:int,z:int) -> Color:
	var q:=Vector2(x,z)
	var p:=q.clamp(G.WORLD.position,G.WORLD.end)
	var outside:=q.distance_to(p)
	var h:=G.sample(int(p.x),int(p.y))
	var soil:=G.habitat(int(p.x),int(p.y))
	var dx:=G.sample(x-25,z)-G.sample(x+25,z)
	var dz:=G.sample(x,z-25)-G.sample(x,z+25)
	var n:=Vector3(dx,50,dz).normalized()
	var slope:=smoothstep(.04,.44,1.-n.y)
	var tone:=Color("a5946d").lerp(Color("607d5a"),soil.g).lerp(Color("284c42"),soil.b)
	tone=tone.lerp(Color("766f69").lerp(Color("555b65"),smoothstep(4600.,5750.,q.x)),slope)
	tone=tone.lerp(Color("dae4e6"),soil.r*(1.-.72*soil.b)*(1.-slope*.91)).darkened(soil.a*.31)
	if outside>0.:
		# Beyond the playable divide, continue rock spurs into the
		# neighbouring range, and let southern headlands sink into the bay.
		var high:=sin(x*.004+z*.003)*56.+cos(z*.012-x*.006)*21.+sin(x*.032+z*.021)*8.
		var inland:=1.-smoothstep(7800.,8670.,q.y)
		var end_height:=lerpf(-62.,151.+high,inland)
		h=lerpf(h,end_height,smoothstep(0.,820.,outside))
		tone=tone.lerp(Color("66727a"),smoothstep(0.,810.,outside))
	else:
		var region:=G.inside(q)
		if region==0:
			# Carry the snowfield into the fringe, with the original district
			# boundaries, cadastral centres and exposed industrial land.
			var k:=Vector2i((q*.01).round())
			var district:=D.district(k)
			var core:=1.-smoothstep(250.,1310.,Vector2(k-D.CENTERS[district]).length()*100.)
			var exposure:=soil.b*.45+soil.g*.30+soil.a*.25
			var lots:=smoothstep(0.,1040.,-G.margin(q,0))
			var street:=Color("bbc5c2").lerp(Color(D.COLORS[district]),.13+core*.46)
			if district in [2,3,6,7]: street=street.lerp(Color("8c928a"),.34)
			tone=tone.lerp(street,lots*(.46+.39*core)*(1.-.71*exposure))
		elif region>0:
			var city:Color=[Color.WHITE,Color("a08e7e"),Color("537b79"),Color("736c7c")][region]
			tone=tone.lerp(city,smoothstep(0.,180.,-G.margin(q,region))*.75)
	var light:=maxf(0.,n.dot(Vector3(-.7,.75,.45).normalized()))
	tone=tone.darkened(.52*(1.-light)).srgb_to_linear()
	tone.a=h
	return tone

func bake():
	for row in SIDE:
		for col in SIDE:
			image.set_pixel(col,row,sample_at(-4950+(col-BORDER)*STEP,-2650+(row-BORDER)*STEP))
	var data:=Resource.new()
	data.set_meta("land",image)
	# A coarse continuation beyond the 950 m collar. No extra physics or
	# addressable sectors. Its 4 km margin covers the longest PC camera.
	var divide:=Image.create_empty(201,201,false,Image.FORMAT_RGBAH)
	for j in 201:
		for i in 201:
			var x:=-4950+(i-40)*100
			var z:=-2650+(j-40)*100
			var p:=Vector2(x,z)
			var outer:=p.distance_to(p.clamp(G.WORLD.position,G.WORLD.end))
			var c:=sample_at(x,z)
			var weight:=smoothstep(540.,1580.,outer)
			var drainage:=sin(.0027*x-.0013*z+sin(z*.004))+.63*cos(.0037*z+.0051*x)
			var shelf:=smoothstep(7370.,8930.,z+221.*drainage)
			var rock:=lerpf(229.+111.*drainage+35.*sin(z*.012+x*.009),G.SEA-6.,shelf)
			var h:=maxf(G.SEA,lerpf(c.a,rock,weight))
			c=c.lerp(Color("667888").lerp(Color("adc4ce"),smoothstep(172.,390.,h)).srgb_to_linear(),weight)
			if h<=G.SEA+.1: c=Color("234656").srgb_to_linear()
			c.a=h
			divide.set_pixel(i,j,c)
	data.set_meta("divide",divide)
	data.set_meta("mobile",ring(2500))
	data.set_meta("desktop",ring(3650))
	assert(ResourceSaver.save(data,"res://native/country/ridges.res",ResourceSaver.FLAG_COMPRESS)==OK)

func ring(limit:int) -> ArrayMesh:
	# One indexed draw follows the player in exact multiples of 200 m.
	# Use a common 25 m inner band. Split only the shared 50 m edge.
	var vertices:=PackedVector3Array()
	var indices:=PackedInt32Array()
	var seen:={}
	for stride in [25,50]:
		var extent:int=1450 if stride==25 else limit
		for z in range(-extent,extent,stride):
			for x in range(-extent,extent,stride):
				var r:=maxi(abs(x*2+stride),abs(z*2+stride))
				if r<900 or (stride==50 and r<2900): continue
				if Vector2(x,z).length()>limit+60.: continue
				var a:=Vector2i(x,z)
				var b:=a+Vector2i(stride,0)
				var c:=a+Vector2i(stride,stride)
				var d:=a+Vector2i(0,stride)
				var points:=[a,b,c,d]
				var corners:=[]
				for i in 4:
					var j:Vector2i=points[i]
					var k:Vector2i=points[(i+1)%4]
					corners.append(point(j,seen,vertices))
					if stride==50 and maxi(abs(j.x+k.x),abs(j.y+k.y))==2900:
						corners.append(point((j+k)/2,seen,vertices))
				if corners.size()==4:
					indices.append_array(PackedInt32Array([corners[0],corners[1],corners[3],corners[3],corners[1],corners[2]]))
				else:
					var mid:=point(a+Vector2i(25,25),seen,vertices)
					for i in corners.size(): indices.append_array(PackedInt32Array([mid,corners[i-1],corners[i]]))
	var surface:=[]
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX]=vertices
	surface[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	mesh.custom_aabb=AABB(Vector3(-limit,-280,-limit),Vector3(2*limit,810,2*limit))
	print("SHELF ",limit," m ",indices.size()/3," triangles")
	return mesh

func point(q:Vector2i,seen:Dictionary,vertices:PackedVector3Array) -> int:
	if not seen.has(q):
		seen[q]=vertices.size()
		vertices.append(Vector3(q.x,0.,q.y))
	return seen[q]

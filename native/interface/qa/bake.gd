extends SceneTree
## Cartographic ink only. Rebuild after a country/parcel bake with Godot
## --headless -s native/interface/qa/bake.gd. Never writes a country asset.
const G=preload("res://native/country/geo.gd")
const S=preload("res://native/country/section.gd")
const Forest=preload("res://native/country/woodland.gd")
const Grids=preload("res://native/interface/geography.gd")
const Road=preload("res://native/interface/navigation.gd")
const N:=1536
const TARGET:="res://native/interface/survey.res"
var ink:=Image.create(N,N,false,Image.FORMAT_RGBA8)
var scale:=float(N)/G.WORLD.size.x
var marks:={}
var roots:=0
var tall:=0
var count:=0

func pix(q:Vector2) -> Vector2i:
	return Vector2i(((q-G.WORLD.position)*scale).round())

func stamp(q:Vector2,extent:Vector2,col:Color):
	var a:=pix(q-extent*.5)
	var b:=pix(q+extent*.5)
	var r:=Rect2i(a,(b-a).max(Vector2i.ONE)).intersection(Rect2i(0,0,N,N))
	if r.has_area(): ink.fill_rect(r,col)

func relief():
	var cold:=Color("779697")
	var warm:=Color("477967")
	var valley:=Color("ac9e76")
	var peak:=Color("d7e1db")
	for j in N:
		var z:=G.WORLD.position.y+(j+.5)/scale
		for i in N:
			var x:=G.WORLD.position.x+(i+.5)/scale
			var p:=Vector2(x,z)
			var h:=G.height(p)
			var u:=G.height(p-Vector2(13,0))-G.height(p+Vector2(13,0))
			var v:=G.height(p-Vector2(0,13))-G.height(p+Vector2(0,13))
			var lit:=Vector3(u,11.,v).normalized().dot(Vector3(-.56,.58,-.59))
			var pigment:=warm.lerp(cold,1.-smoothstep(5900,7500,z-1.45*h))
			pigment=pigment.lerp(valley,.8*smoothstep(42,161,h)).lerp(peak,smoothstep(161,285,h))
			var slope:=sqrt(u*u+v*v)
			var ridge:float=1.-smoothstep(0.,clampf(slope*.28,.45,3.),absf(wrapf(h,-12.5,12.5)))
			var shadow:=smoothstep(4.,36.,G.height(p-Vector2(70,66))-h)
			pigment*=clampf(.77+.36*lit-.21*shadow-.08*ridge*smoothstep(1.,6.,slope),.35,1.24)
			if h<G.SEA+4.:
				var shore:=smoothstep(G.SEA-7.,G.SEA+.2,h)
				var sea:=Color("112d43").lerp(Color("25606b"),shore)
				pigment=sea.lerp(Color("c7b589"),smoothstep(G.SEA-.3,G.SEA+1.,h)).lerp(pigment,smoothstep(G.SEA+1.,G.SEA+4.,h))
			pigment.a=1.
			ink.set_pixel(i,j,pigment)

func woods():
	var lo:=G.key(G.WORLD.position)
	var hi:=G.key(G.WORLD.end)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var k:=Vector2i(x,z)
			var s:=S.new()
			s.step=20
			s.base=Vector3(G.origin(k).x,0,G.origin(k).y)
			Forest.sow(s,k)
			for tree:Vector4 in s.stems:
				var at:=pix(Vector2(tree.x,tree.z))
				if not Rect2i(1,1,N-2,N-2).has_point(at): continue
				var dark:=Color("1b4043") if tree.w>0 else Color("173d35")
				ink.set_pixelv(at,ink.get_pixelv(at).lerp(dark,.91))
				ink.set_pixelv(at+Vector2i.RIGHT,ink.get_pixelv(at+Vector2i.RIGHT).lerp(dark,.53))
				var end:=at+Vector2i.ONE
				ink.set_pixelv(end,ink.get_pixelv(end).lerp(dark,.43))
				roots+=1

func settlements():
	var colors:=[Color("587682"),Color("94775c"),Color("775e52"),Color("516b70"),Color("628578"),Color("667382"),Color("6f746b"),Color("718289")]
	for f in 3:
		var offset:=G.xz(G.SHIFT[f])
		for k:Vector2i in Grids.cover(Grids.LIMIT[f],f):
			var region:=Grids.P.district(k)
			var tone:Color=colors[region] if f==0 else (Color("a27655") if f==1 else Color("48837f"))
			var center:=Vector2(k)*100.+offset
			var data:=Grids.tile(k)
			var weighted:=Grids.summary(k).z
			var base:=ink.get_pixelv(pix(center))
			tone=base.lerp(tone,.39+.29*smoothstep(15.,65.,weighted))
			stamp(center,Vector2(100,100),tone.darkened(.28))
			for n in range(0,data.size(),Grids.STRIDE):
				var box:=Grids.footprint(data,n)
				var at:=box.get_center()+offset
				if data[n+7]>=Grids.P.Use.CARGO: continue
				stamp(at+Vector2(.32,.31)*minf(data[n+4],58.),box.size,tone.darkened(.57))
				stamp(at,box.size,tone.lightened(clampf(data[n+4]*.0025,0,.28)))
				count+=1
		# Only existing edges. Emphasise longitudinal corridors at overview.
		var road:=Road.street(f)
		for i in road.get_point_ids():
			for j in road.get_point_connections(i):
				if i>=j: continue
				var a:=road.get_point_position(i)
				var b:=road.get_point_position(j)
				var mid:=(a+b)*.5
				var datum:=mid.x if is_equal_approx(a.x,b.x) else mid.y
				var main:=absf(wrapf(datum,-500.,500.))<1.
				var size:=(a-b).abs()
				if main: stamp(mid+offset,size.max(Vector2.ONE*35.),Color("253c45"))
				stamp(mid+offset,size.max(Vector2.ONE*(17. if main else 9.)),Color("ab9e83") if main else Color("384e5c"))
	if Grids.LIMIT[2].has_area():
		stamp(G.CITY[2].get_center(),Vector2(G.CITY[2].size.x,20),Color("173a4d"))

func index_towns():
	var town:Dictionary=load("res://native/country/relief.res").get_meta("towns")
	for k:Vector3i in town:
		var sets:Array=town[k]
		var keep:=[]
		for a in 3:
			var row:PackedFloat32Array=sets[a]
			var ids:=PackedInt32Array()
			var highest:={}
			for i in range(0,row.size(),16):
				var cell:=Vector2i(roundi(row[i+3]*.01),roundi(row[i+11]*.01))
				var score:=row[i+7]+row[i+5]*.5+sqrt(row[i]*row[i+10])*.25
				if k.x!=0 or a>0:
					if k.x!=0 or posmod(hash(cell),5)==1: ids.append(i)
				elif not highest.has(cell) or highest[cell][0]<score: highest[cell]=[score,i]
			for win in highest.values(): ids.append(win[1])
			keep.append(ids)
			tall+=ids.size()
		marks[k]=keep

func _initialize():
	G.prepare()
	relief()
	woods()
	settlements()
	index_towns()
	ink.generate_mipmaps()
	var plate:=ImageTexture.create_from_image(ink)
	plate.set_meta("dominants",marks)
	plate.set_meta("source",FileAccess.get_sha256("res://native/country/relief.res"))
	assert(ResourceSaver.save(plate,TARGET,ResourceSaver.FLAG_COMPRESS)==OK)
	print("SURVEY ",roots," actual stems, ",count," footprints, ",tall," overview transforms")
	quit()

extends SceneTree
## Cartographic ink only. Rebuild after a country/parcel bake with Godot
## --headless -s native/interface/qa/bake.gd. Never writes a country asset.
const G=preload("res://native/country/geo.gd")
const S=preload("res://native/country/section.gd")
const Forest=preload("res://native/country/woodland.gd")
const Grids=preload("res://native/interface/geography.gd")
const Road=preload("res://native/interface/navigation.gd")
const Contract=preload("survey_contract.gd")
const N:=Contract.EDGE
const TARGET:=Contract.PLATE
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

const Rift=preload("../../noctis_rift/profile.gd")
var bed:PackedVector3Array

func height(p:Vector2)->float:
	if not G.CITY[3].has_point(p): return G.height(p)
	var uv:Vector2=(p-G.CITY[3].position)/Rift.CELL
	var k:=floori(uv.x)+floori(uv.y)*Rift.ROW
	var f:=uv-uv.floor()
	return Rift.BASE.y+lerpf(lerpf(bed[k].y,bed[k+1].y,f.x),
		lerpf(bed[k+Rift.ROW].y,bed[k+Rift.ROW+1].y,f.x),f.y)

func relief():
	bed=Rift.mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var cold:=Color("73948b")
	var warm:=Color("386456")
	var valley:=Color("ad8857")
	var peak:=Color("e7dabe")
	for j in N:
		var z:=G.WORLD.position.y+(j+.5)/scale
		for i in N:
			var x:=G.WORLD.position.x+(i+.5)/scale
			var p:=Vector2(x,z)
			var h:=height(p)
			var u:=height(p-Vector2(13,0))-height(p+Vector2(13,0))
			var v:=height(p-Vector2(0,13))-height(p+Vector2(0,13))
			var lit:=Vector3(u,11.,v).normalized().dot(Vector3(-.56,.58,-.59))
			var pigment:=warm.lerp(cold,1.-smoothstep(5900,7500,z-1.45*h))
			pigment=pigment.lerp(valley,.8*smoothstep(42,161,h)).lerp(peak,smoothstep(161,285,h))
			var slope:=sqrt(u*u+v*v)
			var ridge:float=1.-smoothstep(0.,clampf(slope*.28,.45,3.),absf(wrapf(h,-12.5,12.5)))
			var shadow:=smoothstep(4.,36.,height(p-Vector2(70,66))-h)
			var form:=height(p-Vector2(123,118))-height(p+Vector2(123,118))
			var ridge_sun:=clampf(form/126.,-.44,.46)
			var shoulder:=smoothstep(0.,56.,h)
			pigment=pigment.lerp(Color("46555d"),.44*smoothstep(7.,19.,slope))
			pigment*=clampf(.76+.46*lit-.31*shadow-.17*ridge*smoothstep(1.,6.,slope)+ridge_sun*(.41+.24*shoulder),.24,1.27)
			if h<G.SEA+4.:
				var shore:=smoothstep(G.SEA-7.,G.SEA+.2,h)
				var sea:=Color("091e32").lerp(Color("19515b"),shore)
				sea=sea.lerp(Color("5bb5a8"),.5*smoothstep(G.SEA-1.8,G.SEA,h))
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
			# Preserve the real extent of the apron, tree stands and cargo gaps.
			if weighted>0:
				stamp(center,Vector2(100,100),base.lerp(tone.darkened(.23),.44+.5*smoothstep(0.,55.,weighted)))
			for n in range(0,data.size(),Grids.STRIDE):
				var box:=Grids.footprint(data,n)
				var at:=box.get_center()+offset
				if data[n+7]>=Grids.P.Use.CARGO:
					stamp(at,box.size,Color("51816e") if data[n+7]==Grids.P.Use.PERGOLA else Color("58646a"))
					continue
				stamp(at+Vector2(.32,.31)*minf(data[n+4],58.),box.size,tone.darkened(.57))
				var cap:=tone.lightened(clampf(data[n+4]*.0025,0,.28))
				if f==2: cap=cap.lerp(Grids.P.Canal.TONES[int(data[n+6])],.55)
				stamp(at,box.size,cap)
				count+=1
		# Only existing edges. Emphasise longitudinal corridors at overview.
		var road:=Road.street(f)
		var axis:=[{},{}]
		for item in Grids.poi(f):
			if item[2] not in ["district","train","ferry"]: continue
			for d in 2: axis[d][roundi(item[1][d]/100.)]=true
		for j in 6:
			for terminal in [G.tracks[j][0],G.tracks[j][-1]]:
				var q:Vector2=G.xz(terminal)-offset
				if not Grids.LIMIT[f].grow(105.).has_point(q): continue
				for d in 2: axis[d][roundi(q[d]/100.)]=true
		for i in road.get_point_ids():
			for j in road.get_point_connections(i):
				if i>=j: continue
				var a:=road.get_point_position(i)
				var b:=road.get_point_position(j)
				var mid:=(a+b)*.5
				var datum:=mid.x if is_equal_approx(a.x,b.x) else mid.y
				var main:bool=axis[0 if is_equal_approx(a.x,b.x) else 1].has(roundi(datum/100.))
				var size:=(a-b).abs()
				if main: stamp(mid+offset,size.max(Vector2.ONE*29.),Color("253c45"))
				stamp(mid+offset,size.max(Vector2.ONE*(13. if main else 7.)),Color("e2c992") if main else Color("42525a"))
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
					if k.x!=0 or row[i+7]>46. and posmod(hash(cell),4)==0: ids.append(i)
				elif not highest.has(cell) or highest[cell][0]<score: highest[cell]=[score,i]
			for win in highest.values(): ids.append(win[1])
			ids.sort()
			keep.append(ids)
			tall+=ids.size()
		marks[k]=keep

func stop(message:String):
	printerr("SURVEY_INVALID ",message,". Rebuild with godot --headless -s native/interface/qa/bake.gd")
	quit(3)

func negative(plate:Texture2D,mesh:Mesh) -> bool:
	var info:Dictionary=plate.get_meta("manifest")
	var real:Dictionary=info.inputs
	for key in [Contract.MESH,Contract.BASIN,Contract.RIFT,Contract.BELFRY,
			"res://native/noctis_rift/profile.gd","res://native/country/section.gd",
			"res://native/interface/navigation.gd","res://native/country/woodland.gd"]:
		var single:=real.duplicate()
		single[key]="0".repeat(64)
		if key not in Contract.compare(info,single): return false
	var legacy:=info.duplicate()
	legacy.schema-=1
	if "schema" not in Contract.compare(legacy,real): return false
	var ids:Dictionary=plate.get_meta("dominants").duplicate(true)
	var first:Vector3i=ids.keys()[0]
	var towns:Dictionary=mesh.get_meta("towns")
	ids[first][0]=PackedInt32Array([towns[first][0].size()])
	if "offset" not in Contract.indices(ids,towns,true): return false
	if Contract.valid_point(Vector3.INF) or Contract.valid_point(Vector3(G.WORLD.end.x+5.,0,0)): return false
	print("NEGATIVE_PASS wrong SHA / shore / road / forest / schema / offset / bounds")
	return true

func _initialize():
	G.prepare()
	var mesh:Mesh=load(Contract.MESH)
	var args:=OS.get_cmdline_user_args()
	if "--verify" in args or "--negative" in args:
		var existing:Texture2D=load(TARGET)
		var error:=Contract.verify(existing,mesh,true)
		if error:
			stop(error)
			return
		if "--negative" in args and not negative(existing,mesh):
			stop("negative case accepted")
			return
		print("SURVEY_OK ",existing.get_meta("manifest").content," source=",existing.get_meta("source"))
		quit()
		return
	var inputs:=Contract.inputs()
	for key in inputs:
		if inputs[key]=="":
			stop("missing "+key)
			return
	relief()
	woods()
	settlements()
	index_towns()
	ink.generate_mipmaps()
	var plate:=ImageTexture.create_from_image(ink)
	plate.set_meta("dominants",marks)
	plate.set_meta("source",inputs[Contract.MESH])
	var summary:=Contract.manifest(ink,marks,inputs)
	plate.set_meta("manifest",summary)
	var temp:=TARGET.get_basename()+".building.res"
	if ResourceSaver.save(plate,temp,ResourceSaver.FLAG_COMPRESS)!=OK:
		stop("write failed")
		return
	var reopened:Texture2D=ResourceLoader.load(temp,"",ResourceLoader.CACHE_MODE_IGNORE)
	var problem:=Contract.verify(reopened,mesh,true)
	if problem or DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(TARGET))!=OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		stop(problem if problem else "replace failed")
		return
	print("SURVEY ",roots," actual stems, ",count," footprints, ",tall," overview transforms")
	print(JSON.stringify(summary))
	print("SURVEY_OK ",summary.content," SHA256 ",FileAccess.get_sha256(TARGET))
	quit()

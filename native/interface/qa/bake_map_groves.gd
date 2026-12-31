extends SceneTree
## Offline cartographic generalisation, never world generation at map open.
## Each symbol is anchored to the strongest real stem in a 67 m plot.
const Geo=preload("../../country/geo.gd")
const Section=preload("../../country/section.gd")
const Forest=preload("../../country/woodland.gd")
const SAVE="res://native/interface/map_groves.res"
const PATHS=["res://native/country/basin.res","res://native/country/geo.gd","res://native/country/section.gd","res://native/country/woodland.gd"]
func _initialize(): call_deferred("bake")
func bake():
	Geo.prepare()
	var packed:=PackedFloat32Array()
	var lo:=Geo.key(Geo.WORLD.position)
	var hi:=Geo.key(Geo.WORLD.end)
	var observations:=0
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var cell:=Vector2i(x,z)
			var s:=Section.new()
			s.step=20
			var base:=Geo.origin(cell)
			s.base=Vector3(base.x,0,base.y)
			Forest.sow(s,cell)
			observations+=s.stems.size()
			var plots:={}
			for t:Vector4 in s.stems:
				var pos:=Vector2(t.x,t.z)
				var key:=Vector2i(((pos-base)*.015).floor())
				if not plots.has(key): plots[key]=[t,1]
				else:
					plots[key][1]+=1
					if absf(t.w)>absf(plots[key][0].w): plots[key][0]=t
			for pick:Array in plots.values():
				if pick[1]<5: continue
				var t:Vector4=pick[0]
				var p:=Vector2(t.x,t.z)
				# Exact height of the 50 m triangle used by the map mesh.
				var a:=(p/50.).floor()*50.
				var uv:=(p-a)/50.
				var nw:=maxf(Geo.SEA,Geo.sample(int(a.x),int(a.y)))
				var ne:=maxf(Geo.SEA,Geo.sample(int(a.x)+50,int(a.y)))
				var sw:=maxf(Geo.SEA,Geo.sample(int(a.x),int(a.y)+50))
				var se:=maxf(Geo.SEA,Geo.sample(int(a.x)+50,int(a.y)+50))
				var y:=nw+(ne-nw)*uv.x+(sw-nw)*uv.y if uv.x+uv.y<=1. else se+(sw-se)*(1.-uv.x)+(ne-se)*(1.-uv.y)
				var width:=clampf(8.+sqrt(float(pick[1]))*5.,15.,38.)
				var h:=minf(26.,absf(t.w)*13.5)
				var soil:=Geo.habitat(roundi(t.x*.2)*5,roundi(t.z*.2)*5)
				var ink:=Color("314e42") if t.w>0 else Color("62654d")
				ink=ink.lerp(Color("859693"),soil.r*.38)
				packed.append_array(PackedFloat32Array([width,0,0,t.x,0,h,0,y+h*.5-.35,0,0,width,t.z,ink.r,ink.g,ink.b,1.]))
	var info:=Resource.new()
	var hashes:={}
	for path in PATHS: hashes[path]=FileAccess.get_sha256(path)
	info.set_meta("inputs",hashes)
	info.set_meta("groves",packed)
	assert(packed.size()>=1600 and packed.size()/16<=36000)
	assert(ResourceSaver.save(info,SAVE,ResourceSaver.FLAG_COMPRESS)==OK)
	print("GROVES_BAKED ",packed.size()/16," plot representatives from ",observations," actual stems; each symbol at one original stem.")
	quit()

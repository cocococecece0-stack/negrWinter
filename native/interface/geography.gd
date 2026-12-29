extends RefCounted
## Metres in world XZ. One immutable cache entry per generator cell.
## The cache never holds a Node, Material, World3D or save reference.
const VERSION := 2
const INDEX:="res://native/interface/cities.res"
const P = preload("res://native/horizon/parcel.gd")
const D = preload("res://native/morozov_districts.gd")
const A = preload("res://native/aurelia.gd")
const X = preload("res://native/xinhai_line.gd")
const Dock = preload("res://native/xinhai_port.gd")
const N = preload("res://native/noctis.gd")
const Tower = preload("res://native/noctis_belfry.gd")
const Guild = preload("res://native/noctis_streets.gd")
const LIMIT := [Rect2(-3000,-2000,8000,8000),Rect2(7000,-1000,2000,2000),Rect2(11750,-350,500,700),Rect2(15942,-92,326,206)]
const TITLES := ["Морозов","Аурелия","Синьхай","Ноктис"]
const STRIDE := 12
enum Col { XPOS, ZPOS, WIDTH, DEPTH, HEIGHT, LEVELS, PLAN, USE, TURN, RISE, ORDER, CORNER }
static var from_generators:=false
static var initialized:=false
static var tiles := {}
static var places := {}
static var skylines := {}

static func family(region: int) -> int: return maxi(0,region-7)
static func xz(v: Vector3) -> Vector2: return Vector2(v.x,v.z)
static func cell(p: Vector2) -> Vector2i: return Vector2i((p*.01).round())
static func stable(k: Vector2i, corner: int) -> String: return "%d/%d/%d/%d"%[VERSION,k.x,k.y,corner]

static func cover(box: Rect2, city: int) -> Array[Vector2i]:
	var r := box.intersection(LIMIT[city])
	var out: Array[Vector2i] = []
	if not r.has_area(): return out
	var lo := cell(r.position+Vector2.ONE*.001)
	var hi := cell(r.end-Vector2.ONE*.001)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			if city==3 and (x>162 or x<160 or z!=0): continue
			out.append(Vector2i(x,z))
	return out

static func prepare():
	if from_generators or initialized: return
	initialized=true
	if not ResourceLoader.exists(INDEX): return
	var baked:=ResourceLoader.load(INDEX)
	if baked and baked.get_meta("atlas_version")==VERSION and baked.get_meta("stride")==STRIDE:
		tiles=baked.get_meta("lots")
		skylines=baked.get_meta("blocks")

static func tile(k: Vector2i) -> PackedFloat32Array:
	prepare()
	if tiles.has(k): return tiles[k]
	var out := PackedFloat32Array()
	var area := P.district(k)
	var lots := P.survey(k)
	if area==10 and k.x in [160,161,162] and k.y==0:
		for hand in [-1,1]:
			for bay in 4: lots.append(P.pier(k.x-160,hand,bay))
	for lot in lots:
		var pos := xz(lot.position())
		if not LIMIT[family(area)].has_point(pos): continue
		var d := lot.extent
		out.append_array(PackedFloat32Array([pos.x,pos.y,d.x,d.z,d.y,lot.floors,lot.style,lot.kind,lot.turn,lot.rise,lot.frontage,lot.id.z]))
	tiles[k] = out
	return out

static func footprint(col: PackedFloat32Array,i: int) -> Rect2:
	var s := Vector2(col[i+2],col[i+3])
	return Rect2(Vector2(col[i],col[i+1])-s*.5,s)

# The envelope is the union of actual built lots. Do not fill the airfield
# or stack towers on cargo pads when an overview tile is mostly empty.
static func summary(k: Vector2i) -> Vector4:
	prepare()
	if skylines.has(k): return skylines[k]
	var row := tile(k)
	var size := Rect2()
	var h := 0.
	var n := 0
	for i in range(0,row.size(),STRIDE):
		if row[i+7]>=P.Use.CARGO: continue
		var box := footprint(row,i)
		size = size.merge(box) if n>0 else box
		n += 1
		h += row[i+4]+row[i+9]*.45
	var a := Vector4(size.get_center().x,size.get_center().y,h/maxi(n,1),n)
	skylines[k] = a
	return a

static func region_lines(c: int) -> Array:
	if c==0: return [[-1000.,1000.,3000.],[2000.]]
	if c==1: return [[8200.],[200.]]
	if c==2: return [[],[-150.,150.]]
	return [[],[]]

static func poi(c: int) -> Array:
	if places.has(c): return places[c]
	var list := []
	if c==0:
		for i in 8:
			var p := Vector2(P.CENTERS[i])*100.
			list.append([D.NAMES[i],p,"district",0])
			list.append(["Ретранслятор · "+D.NAMES[i],p+xz(D.STOPS[i]),"signal",0])
		list.append(["Северная 12",Vector2(0,-7),"place",0])
		list.append(["Лестница · Северная",Vector2(0,8),"stairs",0])
	elif c==1:
		for i in 4:
			list.append([A.NAMES[i],xz(A.HUB+A.PLAZAS[i]),"district",0])
			list.append([A.Venue.NAMES[i]+" · "+A.NAMES[i],xz(A.HUB+A.PLAZAS[i])+Vector2(-29,39.6),"place",0])
		list.append(["Монорельс",xz(A.HUB+preload("res://native/transport/exchange.gd").ENTRY),"train",0])
		list.append(["Лифт",xz(A.HUB+A.LIFT),"lift",0])
		list.append(["Архив",xz(A.HUB+A.ARCHIVE),"place",48])
		for k in cover(LIMIT[1],1):
			var data:=tile(k)
			for offset in range(0,data.size(),STRIDE):
				if data[offset+Col.USE]!=P.Use.GALLERY: continue
				var plan:=footprint(data,offset)
				var entrance:=Vector2(plan.get_center().x,plan.end.y+1.)
				list.append(["Галерея %d·%d"%[k.x,k.y],entrance,"gallery",0])
	elif c==2:
		for i in 3:
			list.append([X.TITLES[i],Vector2(12004.6,X.STOPS[i]),"train",0])
			list.append(["Подстанция · "+X.TITLES[i],Vector2(12008. if i==1 else 11980.,X.STOPS[i]),"signal",0])
		for i in 4:
			var bank := 1. if i%2 else -1.
			list.append([Dock.NAMES[i],Vector2(11926.+100.*i,bank*21.),"place",0])
			for side in [-1,1]:
				list.append(["%s · %d"%["Северный причал" if side<0 else "Южный причал",i+1],Vector2(11926.+100.*i,side*Dock.PIER),"ferry",0])
		list.append(["Чайный павильон",Vector2(11980,-303),"place",0])
		list.append(["Верфь · HX-07",Vector2(11980,300),"place",0])
	else:
		for i in 3:
			var p := Vector2(16000.+100.*i,0.)
			list.append([N.TITLES[i],p+xz(N.SEALS[i]),"district",0])
			list.append([Guild.ROOMS[i],p+Vector2(0,84),"place",0])
			list.append(["Врата · "+N.TITLES[i],p+Vector2(0,-30),"gate",0])
		var base := Vector2(16150,21.5)
		list.append(["Подъёмник",base+xz(Tower.LAND),"lift",0])
		for i in 3: list.append([Tower.NAMES[i],base+xz(Tower.LOCATIONS[i]),"place",32])
		list.append(["Венец",base+Vector2(0,9),"gate",64])
		list.append(["Западная арка",base+xz(Tower.WEST),"gate",32])
		list.append(["Улица Фонарей",Vector2(16100,70),"place",0])
	places[c] = list
	return list

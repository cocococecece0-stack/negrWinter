extends SceneTree
const W=preload("res://native/world/wave4/geography.gd")
const G=W.Geo
const R=W.Regions
const Contract=preload("res://native/core/causal_v4/contract.gd")
const DIR="res://docs/handoff/wave4/world/"
const BASE="6be39aba49f18e4ba886679530ed2fe960f28d13"
var ids:={}
var points:=[]
var aliases:={}
var counts:={}
var built:=0
var parcels:=0

func register(id:String):
	assert(Contract.identifier(id) and not ids.has(id),id)
	ids[id]=true

func add(id:String,title:String,kind:String,p:Vector3,f:int,source:String,access:String="host",alias:=""):
	register(id)
	var q:Vector3=p+G.SHIFT[f] if f<4 else p
	if f<4:
		assert(W.chart_position(q,f).distance_to(p)<.002)
		assert(G.WORLD.has_point(G.xz(q)),str(id,q))
	if not alias.is_empty():
		assert(not aliases.has(alias))
		aliases[alias]=id
	points.append({"id":id,"label":title,"kind":kind,"region":R.IDS[f],"chart":W.row(p),
		"world":W.row(q) if f!=5 else null,"origin":source,"access":access,"collision":"host","lod":"host"})

func _initialize(): call_deferred("run")
func run():
	G.prepare()
	var file:=FileAccess.open(DIR+"PARCELS.csv",FileAccess.WRITE)
	file.store_line("lot_id,profile,kind,x,y,z,width,height,depth,rise,style,entrance,legacy_atlas_id")
	for f in 4:
		var rect:Rect2i=W.CADASTRE[f]
		for x in range(rect.position.x,rect.end.x):
			for z in range(rect.position.y,rect.end.y):
				var k:=Vector2i(x,z)
				for lot in W.cell(k):
					var id:=W.parcel_id(lot.id)
					register(id)
					var name:=W.profile(k)
					counts[name]=counts.get(name,0)+1
					var q:Vector3=G.address(lot.position(),lot.district)
					assert(G.WORLD.has_point(G.xz(q)))
					assert(W.chart_position(q,f).distance_to(lot.position())<.002)
					var legacy:=W.ENTRY.stable(k,lot.id.z)
					file.store_csv_line(PackedStringArray([id,name,W.Plan.Use.keys()[lot.kind],q.x,q.y,q.z,lot.extent.x,lot.extent.y,lot.extent.z,lot.rise,lot.style,int(lot.entrance),legacy]))
					parcels+=1
					built+=int(lot.built())
		for poi in W.ENTRY.poi(f):
			var p:=Vector3(poi[1].x,poi[3],poi[1].y)
			add(W.point_id(R.IDS[f],poi[2],p),poi[0],poi[2],p,f,"interface/geography","story" if f>0 else "host")
	file.close()
	var encounters=preload("res://native/life/encounters.gd").ROWS
	for district in encounters:
		for story in encounters[district]:
			add("encounter."+story[0],story[2],"encounter",story[1],G.chart(district),"life/encounters","story",story[0])
	var sites:=preload("res://native/country/places.gd").new()
	sites.setup({"scene":null})
	for i in sites.layout.size():
		var spec:Array=sites.layout[i]
		add(W.point_id("CORRIDORS",spec[0],spec[1]),spec[0],"outpost",spec[1],4,"country/places","host",spec[0]+"_"+str(i))
	sites.free()
	var atlas:=preload("res://native/city.gd").new()
	var features:=R.atlas_features(atlas)
	for id in features: add(id,id,"flight" if id.begins_with("atlas.gate") else "arena",features[id],5,"regions_v4/registry","separate_chart")
	atlas.free()
	for j in 4:
		var key:String=preload("res://native/interior_world/layout.gd").MOROZOV[j]
		add("north."+key,key,"room",Vector3(-15 if j<2 else 15,0,(-4 if j%2==0 else 5)+3.5),0,"morozov_interiors","door","morozov/north/demo/"+key+"/door")
	add("north.breaker","ЩР 12","panel",Vector3(-5,1,14.5),0,"unified/north","approach","morozov/north/demo/power/main")
	var axes:=[]
	for i in G.tracks.size():
		register(R.axis(i))
		axes.append(W.survey(i))
		assert(not W.availability(i,null,{"damage":true}).open)
	assert(counts.size()==18 and axes.size()==13)
	var data:={"abi":R.ABI,"source":BASE,"bounds":[G.WORLD.position.x,G.WORLD.position.y,G.WORLD.end.x,G.WORLD.end.y],
		"metres":1,"sea":G.SEA,"chart_shifts":G.SHIFT.map(W.row),"locations":points,"aliases":aliases,
		"profiles":counts,"lots":parcels,"built_lots":built,"axes":axes,"layers":W.L3,"atlas_link":R.ATLAS_LINK}
	FileAccess.open(DIR+"WORLD_INVENTORY.json",FileAccess.WRITE).store_string(JSON.stringify(data,"  ")+"\n")
	print("INVENTORY ",ids.size()," ids, lots=",parcels," built=",built," pois=",points.size()," ",counts)
	quit()

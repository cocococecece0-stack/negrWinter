extends RefCounted
const Book=preload("res://data/living_v4/neighbors.gd")
const REGIONS:=["MOROZOV","AURELIA","XINHAI","NOCTIS","CORRIDORS","ATLAS"]
const PLACES:=[["morozov.stop.0","morozov.stop.2","morozov.stop.6"],["aurelia.plaza.0","aurelia.plaza.1","aurelia.plaza.3"],["xinhai.pier.0","xinhai.pier.1","xinhai.pier.2"],["noctis.court.0","noctis.court.1","noctis.court.2"],["corridors.axis.00","corridors.axis.01","corridors.axis.02"],["atlas.gate.0","atlas.gate.1","atlas.gate.2"]]
const COUNTS:=[80,80,72,60,36,0]
const DAY:=720*60 # Existing three 240s coastal phases, beginning at noon. Fixed 60 Hz.
var records:={}
var order:=[]
var region_index:={}
var plans:={}
var observed:={}
var leases:={}
var cursor:=0
var generation:=-1
var last_tick:=-1
func _init():
	for region in REGIONS: region_index[region]=[]
	for id in Book.PEOPLE:
		var p:Array=Book.PEOPLE[id]
		_add(id,p[1],p[3],p[4],p[5],p[6])
	for z in REGIONS.size():
		var n:int=COUNTS[z]
		for i in n:
			var shift:int=[6,9,14,22][i%4]
			var a:Array=PLACES[z]
			_add("cit.%d.%03d"%[z,i],REGIONS[z],[a[i%3],a[(i+1)%3],a[(i+2)%3]],shift,(shift+8)%24,["cit.%d.%03d"%[z,(i+1)%n],"cit.%d.%03d"%[z,(i+n-1)%n]])
func _add(id:String,region:String,places:Array,start:int,end:int,edges:Array):
	records[id]={"id":id,"region":region,"places":places,"start":start,"end":end,"edges":edges}
	order.append(id)
	region_index[region].append(id)
const REFUGE={
	"MOROZOV":["morozov.stop.0","пекарня","отогревается у печи"],
	"AURELIA":["aurelia.plaza.1","верхняя галерея","ищет сухой проход"],
	"XINHAI":["xinhai.pier.1","рыночный навес","пережидает ливень"],
	"NOCTIS":["noctis.court.2","архив","прислушивается к бою часов"],
	"CORRIDORS":["corridors.axis.00","пост","ждёт попутную машину"],
	"ATLAS":["atlas.gate.0","Врата","прислушивается к ветру"]}
static func shift(row:Dictionary,tick:int)->int:
	var hour:=posmod(12+tick/(DAY/24),24)
	var gap:=posmod(hour-int(row.start),24)
	return 1 if gap<posmod(int(row.end)-int(row.start),24) else (2 if gap<14 else 0)

func plan(id:String,tick:int,storms:Dictionary={})->Dictionary:
	var row:Dictionary=records.get(id,{})
	if row.is_empty(): return {}
	var where:=shift(row,tick)
	var refuge:Array=REFUGE[row.region]
	var shelter:bool=storms.get(row.region,false) and where!=0
	var echo:bool=row.region=="NOCTIS" and storms.get("chrono",false)
	var mood:String=["отдыхает","занятие по душе","на прогулке"][where]
	return {"id":id,"region":row.region,"anchor":refuge[0] if shelter or echo else row.places[where],
		"activity":"shelter" if shelter else ["home","work","rest"][where],
		"mood":"узнаёт знакомый звон" if echo else (refuge[2] if shelter else mood),
		"place":refuge[1] if shelter or echo else "", "ticks_to_check":1800-tick%1800}
func batch(tick:int,gen:int,storms:Dictionary={})->int:
	if gen!=generation or tick<last_tick:
		generation=gen
		plans.clear()
		observed.clear()
		leases.clear()
		cursor=0
		last_tick=-1
	if last_tick>=0 and tick-last_tick<30: return 0
	last_tick=tick
	for i in 20:
		var id:String=order[cursor]
		plans[id]=plan(id,tick,storms)
		cursor=(cursor+1)%order.size()
	return 20
func tiers(distances:Dictionary,tick:int)->Dictionary:
	# Classify real mounted bodies; locomotion/meshes remain with their existing owner.
	var rows:=[]
	for id in distances:
		var d=distances[id]
		if records.has(id) and (d is int or d is float) and is_finite(d) and d>=0: rows.append([id,float(d),leases.get(id,-1)>tick])
	rows.sort_custom(func(a,b):return a[2] if a[2]!=b[2] else (a[1]<b[1] if a[1]!=b[1] else a[0]<b[0]))
	var next:={}
	var near:=0
	var far:=0
	for r in rows:
		var old:int=observed.get(r[0],2)
		if near<8 and (r[2] or r[1]<(65 if old==0 else 55)):
			next[r[0]]=0
			near+=1
		elif far<20 and r[1]<(238 if old<2 else 220):
			next[r[0]]=1
			far+=1
	observed=next
	for id in leases.keys():
		if leases[id]<=tick or not observed.has(id): leases.erase(id)
	return observed.duplicate()
func hold(id:String,tick:int):
	if observed.has(id): leases[id]=tick+300

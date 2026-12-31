extends RefCounted
## Pure forecast indexed by the existing Ledger seconds. No process, RNG
## state, wall clock, save slot, copy of the ledger or mutable event queue.
const DAY:=720.
const WINDOW:=120.
const PLACES:=["MOROZOV","AURELIA","XINHAI","NOCTIS","CORRIDORS","ATLAS"]
const BRIDGE:=["snow","cloud","steam","overcast_deck","snow","cloud"]
const STORMS:=["surge","storm","blizzard","chrono_storm","hail","held_rain"]
const FAIR:=["clear","stars","eclipse","shower","aurora","moon","pillars","gold","fireflies"]
# Weights per four-hour slot. On the coast a shower near the setting
# sun can produce a bow. A midday eclipse requires a separate alignment.
const NORTH:={"snow":30,"blizzard":15,"cloud":13,"clear":16,"fog":9,"glaze":9,"sleet":8}
const MELT:={"thaw":26,"sleet":18,"snow":16,"glaze":9,"clear":15,"fog":9,"cloud":7}
const SEA:={"clear":22,"cloud":16,"drizzle":18,"rain":13,"storm":9,"surge":6,"salt":9,"fog":5,"hail":2}
const DELTA:={"steam":21,"cloud":13,"rain":18,"drizzle":12,"storm":15,"fog":6,"clear":12,"held_rain":3}
const GORGE:={"blue":20,"moon":11,"overcast_deck":17,"rain":22,"storm":9,"fog":7,"stars":7,"chrono_storm":5,"shower":2}
const UPLAND:={"cloud":16,"breakthrough":18,"overcast_deck":16,"clear":19,"storm":10,"rain":12,"fog":6,"chrono_storm":3}
var catalog=preload("res://native/rendering/wave4/weather/WeatherPreset.tres").duplicate()
var cells:=[{},{},{},{},{},{}]
var front_seed:=-1
var serial:=-1
var phase_s:=0.

func _init():
	if not catalog.validate():push_error("Invalid WeatherPreset records")

static func hour(seconds:float)->float:
	return fposmod(12.+seconds*24./DAY,24.)

static func roll(key:int,zone:int,slot:int,salt:int)->int:
	# Bounded integer operations also give the same result after JSON restores.
	var v:=(key+1)*92821+(zone+7)*4783+slot*137631+salt*39119
	v=((v^(v>>16))*48271)&0x7fffffff
	v=((v^(v>>11))*69621)&0x7fffffff
	return (v^(v>>15))%10000

static func season(key:int,slot:int)->float:
	# A continuous eight-day thermal cycle, never an abrupt biome switch.
	return .5-.5*cos(TAU*(slot/48.+float(key%97)/97.))

static func choose(key:int,zone:int,slot:int)->String:
	var segment:=posmod(slot,6)
	var night:=segment in [2,3]
	var polar:=zone in [0,4]
	# Approach the first seeded front from the shipping startup modes.
	if slot<0:return ["snow","cloud","cloud","blue","snow","cloud"][zone]
	var warm:=season(key,slot)
	var rare:=roll(key,zone,slot,1)
	if polar and night and warm<.62:
		if rare<560:return "aurora"
		if rare<1880:return "pillars"
	if segment==0 and zone not in [2,3] and rare<84:return "eclipse"
	if zone==1 and segment in [1,4] and rare<940:return "sunshower"
	if night and zone==2 and rare<1320:return "fireflies"
	if night and zone!=3 and rare>=9350:return "shower" if rare>=9870 else "stars"
	if segment in [1,4] and zone!=3 and rare>=7580:return "gold" if rare<8830 else "crimson"
	var choices:Dictionary=[NORTH,SEA,DELTA,GORGE,NORTH,UPLAND][zone]
	if polar and roll(key,zone,slot,2)<int(warm*8150.):choices=MELT
	var pick:=roll(key,zone,slot,3)
	for label in choices:
		pick-=100*int(choices[label])
		if pick<0:
			if night and label=="clear":return "stars"
			return label
	return "cloud"

func _mass(key:int,z:int,n:int)->Dictionary:
	var id:=choose(key,z,n)
	var r:Dictionary=catalog.table[id]
	var thermal:=season(key,n)
	var t:float=r.degrees
	if z in [0,4]:
		t=clampf(t,-28.,-3.)+4.*thermal
		if id=="thaw":t=1.+3.*thermal
		if id=="sleet":t=.7
		if id=="glaze":t=-2.6
		if z==4:t-=.65
	elif z==1:t=lerpf(9.,23.,thermal)-(3. if r.rain>.45 else 0.)
	elif z==2:t=lerpf(18.,28.,thermal)
	elif z==3:t=lerpf(3.,9.,thermal)
	var vector:Vector2=r.wind.rotated((roll(key,z,n,4)*.0001-.5)*.68)
	return {"id":id,"t":t,"rain":35.*r.rain*r.rain,"snow":8.7*r.snow*r.snow,
		"wind":vector,"cloud":r.cloud,"haze":1.-r.range,"humid":clampf(.48+.38*r.cloud+.26*r.rain,.35,.99)}

func _cell(key:int,z:int,n:int)->Dictionary:
	var old:=_mass(key,z,n-1)
	var next:=_mass(key,z,n)
	var via:bool=(old.id in FAIR and next.id in STORMS) or (old.id in STORMS and next.id in FAIR)
	var span:=68. if via else 36.+float(roll(key,z,n,5)%25)
	var middle:Dictionary={}
	if via:
		var shoulder:Dictionary=catalog.table[BRIDGE[z]]
		middle={"id":shoulder.id,"wind":old.wind.lerp(next.wind,.5),"rain":35.*shoulder.rain*shoulder.rain,
			"snow":8.7*shoulder.snow*shoulder.snow,"t":.5*(old.t+next.t),
			"cloud":shoulder.cloud,"humid":.82,"haze":1.-shoulder.range}
	return {"old":old,"next":next,"via":middle,"span":span,"serial":n,
		"roll":roll(key,z,n,6),"following":choose(key,z,n+1)}

func sample(key:int,seconds:float):
	var n:=floori((maxf(seconds,0.)+.000001)/WINDOW)
	phase_s=maxf(0.,seconds-float(n)*WINDOW)
	if serial!=n or front_seed!=key:
		front_seed=key
		serial=n
		for z in PLACES.size():cells[z]=_cell(key,z,n)
	for row in cells:
		var x:=phase_s/float(row.span)
		var via:bool=not row.via.is_empty()
		row.a=row.via if via and x>=.5 else row.old
		row.b=row.via if via and x<.5 else row.next
		row.blend=smoothstep(0.,1.,x*2.-(1. if x>=.5 else 0.) if via else x)
		row.id=row.a.id if row.blend<.5 else row.b.id
		row.flash=0.
		if row.id in ["storm","surge","chrono_storm","hail"]:
			var lag:=phase_s-(75.+float(row.roll%16))
			if row.roll%3==1 and lag>10.:lag-=12.
			if lag>=0. and lag<1.5:row.flash=smoothstep(0.,.114,lag)*exp(-5.4*maxf(0.,lag-.114))

func outlook(z:int)->Dictionary:
	if z<0 or z>=cells.size() or front_seed<0:return {}
	var row:Dictionary=cells[z]
	return {"region_id":PLACES[z],"current":row.id,"target":row.next.id,"following":row.following,
		"via":row.via.get("id",""),"blend_seconds":row.span,"remaining_s":WINDOW-phase_s,
		"slot":serial,"season":season(front_seed,serial),"flash":row.flash}

func switch_for(z:int)->int:
	var id:String=cells[z].id
	var h:=hour(serial*WINDOW+phase_s)
	var dark:=h<5.8 or h>=18.45
	match z:
		0,4:return 2 if id=="blizzard" else (1 if dark or id in ["aurora","pillars","glaze"] else 0)
		1:return int(catalog.table[id].rain>.02)
		2:return 3 if catalog.table[id].rain>.02 else (1 if dark else (2 if id=="clear" else 0))
		3:return 1 if catalog.table[id].rain>.02 else 2
		_:return 2 if id in STORMS else (0 if catalog.table[id].rain>.02 else 1)

const NAMES:={"clear":"Ясно","cloud":"Пасмурно","gold":"Золотой час","crimson":"Багровые облака",
	"blue":"Синие сумерки","stars":"Звёздная ночь","snow":"Тихий снег","sleet":"Мокрый снег",
	"blizzard":"Метель","glaze":"Ледяной дождь","pillars":"Световые столбы","drizzle":"Морось",
	"rain":"Дождь","storm":"Гроза","hail":"Град","sunshower":"Слепой дождь","surge":"Шторм",
	"fog":"Туман","salt":"Морская дымка","steam":"Влажный воздух","overcast_deck":"Тучи над городом",
	"breakthrough":"Просвет","aurora":"Северное сияние","shower":"Звездопад","eclipse":"Затмение",
	"moon":"Большая луна","fireflies":"Светлячки","held_rain":"Застывший дождь",
	"chrono_storm":"Золотая гроза","thaw":"Оттепель"}
static func caption(id:String)->String:
	return NAMES.get(id,"Облачно")

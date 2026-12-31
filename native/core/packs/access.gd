extends RefCounted
## Contract boundary for 01 (route) and 05 (UI). A signed PNG is not a city.
## In the source checkout geometry is installed locally. In a split distribution
## the integrator must explicitly supply capabilities after a full content check.
signal decision(dto:Dictionary)
const REGIONS:=["city_morozov","city_aurelia","city_xinhai","city_noctis"]
const ACTIONS:=["Быстрый вход","Скачать весь мир"]
const LABELS:={"unavailable":"Нужна сеть","queued":"Подготавливается","downloading":"Загружается",
	"verify":"Проверяется","staged":"Проверяется","ready":"Обновление при следующем запуске",
	"active":"Доступно","paused":"Пауза","failed":"Сбой"}
var installed:Dictionary={}
var split:=false
var intent:={}
var serial:=0

func request(record:Dictionary, route_id:String, full:=false) -> Dictionary:
	serial+=1
	intent.clear()
	var district:int=record.get("region",-1)
	if district not in range(-1,11): return {"allowed":false,"reason":"region"}
	var region:String=REGIONS[maxi(0,district-7)]
	var needs:Array=["core_shared",region]
	if full: needs=REGIONS+["core_shared","corridors","atlas","audio_extra"]
	else:
		if record.get("outside",false): needs.append("corridors")
		if record.get("atlas",false): needs.append("atlas")
	var missing:=[]
	if split:
		for id in needs:
			if installed.get(id)!=true: missing.append(id)
	intent={"token":serial,"route":route_id,"slot":record.get("slot",-1),"region":region,
		"required":needs,"missing":missing,"allowed":missing.is_empty(),"mode":ACTIONS[int(full)]}
	decision.emit(intent.duplicate(true))
	return intent.duplicate(true)

func resume(token:int, route_id:String) -> bool:
	if intent.is_empty() or serial!=token or route_id!=intent.route: return false
	for id in intent.required:
		if split and installed.get(id)!=true: return false
	cancel()
	return true

func cancel():
	serial+=1
	intent.clear()

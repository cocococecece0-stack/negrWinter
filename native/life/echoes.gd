extends RefCounted
## A counterfactual uses two real, ordered opening edges and a local rewind.
## The consequence is a normal, separately reversible fixture change.
signal discovered(id: String, poi: Dictionary)
const KEY := "observations_v1"
const NAMES := ["ящик","лампа","предмет","шкафчик"]
# title, prerequisite, last edge to reverse, resulting mechanism
const RULES := {
	"morozov/flat01":["Свет прежнего жильца",0,2,1],
	"morozov/workshop":["Заедавшая защёлка",2,1,3],
	"aurelia/0":["Скрытый отсек",1,3,0],
	"aurelia/aurelia_exhibit_8200_200":["Свет экспоната",3,2,1],
	"xinhai/3":["Запасной ключ",2,0,3],
	"xinhai/tea":["Отражение в фарфоре",3,1,0],
	"noctis/1":["Обратный ход",0,3,1],
	"noctis/2":["Печатная форма",1,2,3],
}
var life
var points := {}

func setup(owner):
	life = owner
	owner.scene.world.slot_loaded.connect(load_points)
	load_points()

func load_points():
	points = {}
	var saved = life.scene.world.progress.get(KEY)
	if not saved is Dictionary: return
	for id in RULES:
		var v = saved.get(id)
		if not v is Array or v.size()!=3: continue
		if v.all(func(n): return (n is int or n is float) and is_finite(n)):
			points[id] = v.duplicate()

func poi() -> Array:
	var result := []
	for id in points:
		var xyz: Array = points[id]
		result.append({"id":"echo/"+id,"title":RULES[id][0],"position":Vector3(xyz[0],xyz[1],xyz[2])})
	return result

func primed(f, rule: Array) -> bool:
	if not f.power: return false
	for i in 4:
		if f.target[i]!=(i==rule[1] or i==rule[2]): return false
	var last := false
	for i in range(f.world.events.size()-1,-1,-1):
		var e: Dictionary = f.world.events[i]
		if not e.object_id.begins_with(f.key): continue
		if not life.climate.journal.includes(e): return false
		if e.object_id==f.key+f.ACTIONS[rule[1]]: return last and e.get("after",{}).get("active")==true
		if e.object_id==f.key+f.ACTIONS[rule[2]] and not last:
			if not e.get("after",{}).get("active"): return false
			last = true
	return false

func clue(zone: String, fixture, i: int) -> String:
	if not RULES.has(zone) or points.has(zone) or i>=4: return ""
	var r: Array = RULES[zone]
	if i!=r[2] and i!=r[1]: return ""
	if not fixture.power: return "Для опыта нужно питание"
	var names := NAMES.duplicate()
	names[2] = fixture.item[3].to_lower()
	if i==r[2] and primed(fixture,r): return "Откат · "+r[0]
	return "След · "+names[r[1]]+" → "+names[r[2]]+" → Откат"

func use(zone: String, f, i: int, rewind: bool) -> bool:
	var r: Array = RULES.get(zone,[])
	if not rewind or r.is_empty() or i!=r[2] or not primed(f,r): return f.activate(i,rewind)
	f.world.begin_batch()
	var ok: bool = f.activate(i,true)
	if ok and f.activate(r[3],false):
		var at: Vector3 = f.to_global(Vector3(0.,0.,1.52))
		var first := not points.has(zone)
		points[zone] = [at.x,at.y,at.z]
		f.world.progress[KEY] = points
		life.notify(r[0]+" · "+["выдвинулся ящик","загорелась лампа","","открылся шкафчик"][r[3]],3.)
		if first:
			discovered.emit("echo/"+zone,{"title":r[0],"position":at})
	f.world.end_batch()
	return ok

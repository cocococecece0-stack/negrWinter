extends RefCounted
## Loaded by Actions, after the mission, vehicle, door, seat and local resident.
## The street owns its landmarks. Only the closest encounter leases a set.
const Anthology = preload("encounters/stage.gd")
const ROWS := {
	4:[
		["06",Vector3(-1976,-.09,4019.99),"Голос в домофоне",preload("encounters/intercom.gd")],
	],
	6:[
		["04",Vector3(2019,-.09,4014.7),"Собачья свадьба",preload("encounters/dogs.gd")],
	],
	1:[
		["01",Vector3(-1976,-.09,13.32),"Последний трамвай",preload("encounters/tram.gd")],
	],
	0:[
		["02",Vector3(12.49,0,-2.92),"Горячий хлеб в 03:40",preload("encounters/bread.gd")],
		["03",Vector3.ZERO,"Сигнал с Северной, 12",preload("encounters/signal.gd")]
	],
	8:[
		["14",Vector3(8375,-.09,413),"Чайки и контрабандист",preload("encounters/gull.gd")],
		["13",Vector3(8026,-.09,19.64),"Забытая вилла",preload("encounters/villa.gd")],
		["10",Vector3(8422,-.09,413),"Регата из мусора",preload("encounters/regatta.gd")],
		["09",Vector3(7972.074,1.057,431.5),"Столик у воды",preload("encounters/water_table.gd")],
		["15",Vector3(8375.45,.659,29.45),"Последнее письмо с причала",preload("encounters/rest.gd")]
	],
	9:[
		["24",Vector3(12200,-.09,18),"Дождь вверх",preload("encounters/updraft.gd")],
		["22",Vector3(12008,-.09,-288),"Кот с ключом от шлюза",preload("encounters/cat.gd")],
		["20",Vector3(12107,-.09,10.2),"Кухня на плаву",preload("encounters/noodles.gd")],
		["17",Vector3(12000,0,0),"Пагода под водой",preload("encounters/pagoda.gd")],
		["19",Vector3(12032,.757,-20.3),"Кассета без конца",preload("encounters/tape.gd")]
	],
	10:[
		["30",Vector3(16200,-.10,70),"Похороны манекена",preload("encounters/tailors.gd")],
		["28",Vector3(16156,31.90,26.5),"Исповедь на колокольне",preload("encounters/belfry.gd")],
		["26",Vector3(15983.86,-.10,79.85),"Аукцион просроченных снов",preload("encounters/dreams.gd")],
		["25",Vector3(16082.84,1.086,86.41),"Часовая стрелка против хода",preload("encounters/hour.gd")],
		["29",Vector3(16217.2,1.086,93.41),"Картограф без лица",preload("encounters/imprint.gd")]
	],
}
var notes := preload("encounters/notes.gd").new()
var life
var active
var pending := {}
var finger := -1
var down := Vector2.ZERO
var sector := -1

func setup(owner):
	life = owner
	notes.attach(owner)
	life.scene.world.before_rewind.connect(_before)

func _before(_kind: StringName, _ids: Array):
	cancel()
	if active:
		active.watch = ""
		active.replay = -100.

func cancel():
	pending.clear()
	finger = -1

func clear():
	cancel()
	if active:
		active.release()
		active.free()
	active = null
	sector = -1

func allowed() -> bool:
	var city = life.scene.districts
	if not city.active or not life.scene.mission.completed: return false
	match city.district:
		0,1,4,6: return true
		8: return city.aurelia and city.chapter.stage>=3
		9: return city.xinhai and city.canal.step==city.canal.ROUTE.size()
		10: return city.night_city!=null and city.night_city.progress>=3 and city.night_city.streets.bits==7
	return false

func tick():
	if life.scene.transit.opened:
		cancel()
		if active: active.watch = ""
		return
	if not allowed():
		if active: clear()
		return
	var district: int = life.climate.journal.sector()
	var p: Vector3 = life.player.global_position
	var nearest := 15.*15.
	var row := []
	for r in ROWS.get(district,[]):
		if r[0]=="29" and life.scene.districts.night_city.streets.delivery<3: continue
		if r[0]=="28":
			var tower = life.scene.districts.night_city.tower
			if not tower or not tower.visible or tower.riding or p.y<30.: continue
		var d := p.distance_squared_to(r[1])
		if active and active.id==r[0]: d *= .8
		if d<nearest:
			row = r
			nearest = d
	if active and (row.is_empty() or active.id!=row[0] or sector!=district): clear()
	if row.is_empty(): return
	if active:
		active.sync()
	else:
		sector = district
		active = row[3].new()
		life.add_child(active)
		active.install(life,notes,row)

func select(fresh := false) -> String:
	if not active or sector!=life.climate.journal.sector(): return ""
	if fresh:
		if not allowed(): return ""
		active.sync()
	active.point = active.focus()
	if active.point.is_empty():
		return ""
	return active.hint(active.point)

func _ticket(reverse: bool) -> Array:
	return [active.id,active.point,active.step,active.seen,active.outcome,sector,reverse,life.scene.world.next_event_id,active.hint(active.point)]

func use(reverse: bool) -> bool:
	if not pending.is_empty() or select(true).is_empty(): return false
	if reverse and not notes.can_undo(active.id): return false
	var source := finger
	if source<0 and active is Anthology: source = active.key_source(reverse)
	if source!=-1:
		pending = {"index":source,"ticket":_ticket(reverse),"at":life.player.global_position}
		return true
	_fire(reverse)
	return true

func drag(index: int, pos: Vector2):
	if pending.get("index")==index and pos.distance_to(down)>32.: cancel()

func release(index: int, canceled: bool):
	if pending.get("index")!=index: return
	var expected: Array = pending.ticket
	if life.player.global_position.distance_to(pending.at)>.26: canceled = true
	cancel()
	if canceled or not life.free_hands() or select(true).is_empty(): return
	if not life.citizens.select().is_empty() or life.pool.focus(life.player.ray): return
	var reverse: bool = expected[6]
	if expected==_ticket(reverse): _fire(reverse)

func _fire(reverse: bool):
	if reverse: active.rewind()
	else: active.use(active.point)
	life.player.viewmodel.play_action("rewind" if reverse else "interact")
	life.refresh()

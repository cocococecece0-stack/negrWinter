extends RefCounted
## No new world state. Borrow the operating train, North supply and tower
## receiver for three different playable answers. Each can be left and resumed.
const POWER := "morozov/north/demo/power/main"
const RETURN := [
	["seat","tea","dawn"],
	["record","duplicate","signed"],
	["rollcall","wait","everyone"],
	["morning","loop","unison"]
]
static func visit(m, here: int) -> String:
	if m.flag("visit_"+str(here)): return ["again_north","again_archive","again_water","again_bell"][here]
	if here==1 and m.trust("vera")<1: return "vacancy"
	if here==2 and m.pick("shift")==0: return "missing"
	if here==0 and m.trust("semyon")<=0: return "number"
	return RETURN[here][m.pick("rift")]

static func goal(d, here: int):
	var city = d.city
	var m = d.memory
	if not m.flag("epilogue"):
		d._goal("Последний вызов · слушай, кто ответил из вагона.")
		d._give(m.ending(),"Последний вызов")
		return
	match m.ending():
		"depart":
			if here!=1:
				d._goal("Атлас → Аурелия. Прокатись с пассажиром ещё раз.")
				return
			var a = city.chapter
			d._goal("Монорельс Биржи · ответь, когда состав тронется.",a.HUB+a.exchange.ENTRY)
			if a.direction==a.exchange.RIDING and a.exchange.release<0. and a.clock-a.exchange.arrival>=6.:
				var window = a.exchange.commute.rider
				if not m.flag("knock_back"): d._give("knock_back","Стукнуть в окно","knock_back",window if window.seated else null)
				else: d._give("answer","Ответить вторым стуком","goodbye",window if window.seated else null)
		"stay":
			if not city.active or city.district!=0:
				d._goal("Атлас → Северный. Зажги свет на кухне.")
				return
			if not d.game.world.states[POWER].active:
				d._goal("Верни питание дому у западного щита.",Vector3(-5,1,12))
				return
			var room = d.p.interior_world
			d._goal("Вернись к столу в квартире 01.",Vector3(-15,1,-.5))
			if room.inside and room.zone=="morozov/flat01":
				var table = room.active
				if table and table.seat:
					d._goal("Сядь у стола. Лика ждёт, пока ты поставишь чай.",table.seat.global_position)
					if table.seat.sitting and table.seat.fraction>=.95:
						d._give("answer","Поставить чай","again")
		"chorus":
			if here!=3:
				d._goal("Атлас → Ноктис → Звонница. Настрой Венец.")
				return
			var n = city.night_city
			if n.court!=1:
				var gate: Vector3 = n.BACK if n.court==2 else n.EXIT
				d._goal("Вернись во двор Звонницы.",n.HUB+Vector3.RIGHT*(n.court*100)+gate+Vector3.UP)
				return
			var t = n.tower
			if d.p.position.y<23.:
				d._goal("На лифте Звонницы до западных врат.",t.to_global(t.LAND+Vector3.UP))
			elif d.p.position.y<54.:
				d._goal("Западные врата · на Венец.",t.to_global(t.WEST+Vector3.UP))
			else:
				var receiver: Vector3 = t.to_global(t.ROOF+Vector3(0,1,-6))
				d._goal("Передай все голоса с высоты 64 м.",receiver)
				if t.bits&8 and d._near(receiver): d._give("answer","Открыть частоту")

# Anchors refer to existing surfaces. Read from confirmed choices on every
# visit, including after a reload. No second set of switches or scene state.
static func inscription(m, here: int) -> String:
	var end := int(m.pick("rift"))
	match here:
		0: return ["07   /   У окна · пусто" if m.pick("shift")==0 else "07   /   Смена · место у окна","Лика и Курьер   /   22:37","07   /   Лика · прибыла"][end]
		1:
			var access := "Открыто · подпись Веры" if m.pick("archive")==0 else "Опечатано · лента у Лики"
			return access+"
"+["22:38   /   Один голос","22:37   /   Дубликат","Шесть подписей"][end]
		2:
			if m.pick("shift")==0: return "Двое остались у воды"
			return ["Смена на борту","Рейс повторён","Оба берега ответили"][end]
		_: return ["Часы идут  ·  22:38","Снова  ·  22:37","Пустой удар  ·  Шесть голосов"][end]

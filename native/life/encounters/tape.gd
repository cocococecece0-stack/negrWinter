extends "res://native/life/encounters/place.gd"
## A captive spindle, slid by the player's sight line along the guide.
## It cannot be carried through a wall. Walking away parks it in the middle.
const HUB := Vector3(0,.103,0)
var spindle
var tape
var cover
var counter
var slide := 0.
var side := 0

func build():
	answers = ["archive","broadcast"]
	var m := Kit.new()
	m.box(Vector3(0,-.06,0),Vector3(.637,.12,.286),OAK,Kit.ASH)
	m.box(Vector3(0,.042,0),Vector3(.715,.084,.31),INK,Kit.METAL)
	m.box(Vector3(0,.091,0),Vector3(.64,.016,.13),GOLD,Kit.METAL)
	for i in [-1.,1.]:
		wheel(m,Vector3(i*.232,.102,0),.095,PAPER)
		target("archive" if i<0. else "radio",Vector3(i*.23,.132,0),.121)
	mesh(m,"Deck")
	m = Kit.new()
	m.taper(Vector3.ZERO,.041,.094,.094,OAK,Kit.METAL,24)
	wheel(m,Vector3.UP*.047,.092,GOLD)
	for i in 3:
		var d := TAU*i/3.
		m.beam(Vector3.UP*.047,Vector3(.089*cos(d),.047,.089*sin(d)),.014,.012,PAPER)
	spindle = mesh(m,"Reel",HUB)
	m = Kit.new()
	m.box(Vector3.ZERO,Vector3(1,.005,.011),OAK,Kit.PAINT)
	tape = mesh(m,"Tape")
	cover = slip(Vector3(-.232,.16,0))
	counter = lamp(Vector3(.289,.092,.126),.023,BLUE)
	target("reel",HUB,.134)

func display():
	var gaze: Vector3 = -life.player.ray.global_basis.z
	var over := eye+gaze*((HUB.y-eye.y)/minf(-.05,gaze.y))
	slide = 0.
	if outcome!="": slide = -.232 if outcome=="archive" else .232
	elif step==1 and absf(over.z)<.27 and eye.length()<2.7:
		slide = clampf(over.x,-.232,.232)
	side = int(signf(slide)) if absf(slide)>.166 else 0
	spindle.position.x = slide
	spindle.rotation.y = -slide*10. if step or outcome!="" else now*2.
	cover.visible = outcome=="archive"
	counter.visible = outcome=="broadcast" or (outcome=="" and fposmod(now,2.)<.45)
	tape.position = Vector3((slide-.32)*.5,.127,.072)
	tape.scale.x = .32+slide
	if outcome=="" and step==0 and counter.visible:
		chime(counter.position,106.,"[Щелчок. Снова начало спора]",int(now/2.))

func hint(part: String) -> String:
	if outcome!="": return "Проверить катушку"
	if step==0: return "Подхватить катушку"
	if part=="archive" and side<0: return "Запечатать запись"
	if part=="radio" and side>0: return "Включить на причале"
	return "Вести взглядом по пазу"

func use(part: String):
	if outcome!="":
		say("Архивная печать цела. Катушка неподвижна." if outcome=="archive" else "Голубая лампа горит ровно. Смена услышала конец разговора.")
	elif not step: move(1,"«Я не ушёл. Я ждал на другом берегу». Ведите катушку взглядом влево к архиву или вправо к эфиру.",1)
	elif part=="archive" and side<0: decide(0,"Личная запись уходит в конверт. Причал затихает.")
	elif part=="radio" and side>0: decide(1,"С берега отзываются. «Я тоже ждал». Петля больше не повторяется.")
	else: say("Наведите катушку на левое или правое кольцо и коснитесь ещё раз.")

func undone(_old: int):
	say("Катушка вернулась в середину. Снова слышно начало спора.")

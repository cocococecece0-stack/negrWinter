extends "res://native/life/encounters/place.gd"
## The cartographer's reversed woodcut, on the east book stall at the Rift.
var map
var inked
var paper
var flame
var raking := false
var exposed := false

func build():
	answers = ["publish","seal"]
	var m := Kit.new()
	m.box(Vector3(-.01,.028,0),Vector3(.396,.056,.475),OAK,Kit.ASH)
	for side in [-1.,1.]:
		m.taper(Vector3(0,0,side*.424),.033,.101,.092,GOLD,Kit.METAL,16)
	m.taper(Vector3(0,.034,-.424),.244,.052,.041,PAPER,Kit.PAINT,12)
	mesh(m,"Woodcut")
	m = Kit.new()
	var path := [Vector3(.117,0,-.181),Vector3(.063,0,-.105),Vector3(.084,0,-.023),
		Vector3(-.106,0,.072),Vector3(-.084,0,.132),Vector3(-.128,0,.181)]
	for i in range(1,path.size()): m.beam(path[i-1],path[i],.022,.008,INK)
	for i in 3:
		var p := Vector3(.03,0,.087+i*.031)
		m.beam(p,p+Vector3.RIGHT*.106,.009,.006,RED)
	wheel(m,path[3],.044,RED,.009)
	map = mesh(m,"Negative",Vector3.UP*.062)
	inked = mesh(m,"River",Vector3.UP*.079)
	m = Kit.new()
	m.box(Vector3.ZERO,Vector3(.342,.007,.44),PAPER,Kit.PAINT)
	paper = mesh(m,"Folio")
	flame = lamp(Vector3(0,.324,-.424),.042)
	target("wick",flame.position,.176)
	target("sheet",Vector3(0,.126,0),.22)
	target("wax",Vector3(0,.045,.424),.158)

func display():
	var side := feet.z<-.45 and feet.x<-.73
	var towards: Vector3 = -life.player.ray.global_basis.z
	raking = side and towards.dot((Vector3.UP*.12-eye).normalized())>.988
	light.position = flame.position
	light.light_energy = .46+.15*sin(now*4.) if step==0 or outcome=="publish" else .05
	map.visible = step==0 and not seen and outcome==""
	paper.position = Vector3.UP*.07
	paper.rotation.x = 0.
	if map.visible:
		paper.rotation.x = -.78
		paper.position = Vector3(0,.246,.149)
	if outcome=="seal": paper.position = Vector3(0,.065,.166)
	inked.visible = (seen and raking and outcome=="") or outcome=="publish"
	if not seen: exposed = false
	if seen and raking: exposed = true
	flame.visible = outcome!="seal" and (not step or outcome=="publish")

func hint(part: String) -> String:
	if outcome!="": return "Рассмотреть оттиск"
	if not seen: return "Откатить прижим" if step else "Прижать лист"
	if not exposed: return "Читать со стороны свечи"
	return "Запечатать" if part=="wax" else "Оставить карту читателям"

func use(part: String):
	if outcome!="":
		say("На прилавке открыта карта старой переправы." if outcome=="publish" else "Печать хранит тайну. Свеча погасла.")
	elif not seen: move(1,"На бумаге только копоть. Поднимите лист Откатом, пока воск тёплый.")
	elif not exposed: say("Шагните к свече и посмотрите вдоль листа.")
	elif part=="wax": decide(1,"Печать легла поверх дороги. Картографу оставили его тайну.")
	else: decide(0,"Переправа проступает под светом. Теперь её увидит каждый читатель.")

func witness(_old: int) -> int: return 1
func undone(_old: int):
	say("На доске река течёт вспять. Смотрите на оттиск со стороны свечи.")

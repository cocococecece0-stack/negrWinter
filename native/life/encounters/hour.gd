extends "res://native/life/encounters/place.gd"
## Only this escapement and loose envelope run backwards. The customer
## remains an existing patron, with an expiring lease, not a second actor.
const FACE := Vector3(-.07,.054,.29)
const ACTOR := "court/1"
var letter
var hand
var red
var latch
var visitor := 0
var reaction := ""
var watched := false
var start := -1.

func build():
	answers = ["deliver","shelter"]
	var m := Kit.new()
	m.taper(FACE-Vector3.UP*.054,.054,.215,.2,OAK,Kit.ASH,32)
	m.taper(FACE,.008,.185,.185,PAPER,Kit.PAINT,32)
	wheel(m,FACE+Vector3.UP*.01,.192,GOLD)
	for i in 13:
		var t := TAU*i/13.
		var d := Vector3(sin(t),0,cos(t))
		m.beam(FACE+Vector3.UP*.011+d*.131,FACE+Vector3.UP*.011+d*.167,.013,.007,RED if not i else INK)
	m.box(Vector3(-.064,.019,-.32),Vector3(.288,.038,.255),OAK,Kit.ASH)
	m.box(Vector3(-.064,.047,-.413),Vector3(.284,.024,.041),GOLD,Kit.METAL)
	mesh(m,"Thirteen")
	m = Kit.new()
	m.beam(Vector3.ZERO,Vector3(0,0,.153),.016,.009,INK)
	hand = mesh(m,"Counterhand",FACE+Vector3.UP*.02)
	letter = slip(Vector3.ZERO)
	red = lamp(FACE+Vector3.UP*.038,.029)
	latch = lamp(Vector3(-.06,.079,-.412),.028,BLUE)
	target("clock",FACE,.215)
	target("post",Vector3(-.06,.082,-.32),.174)
	target("seal",Vector3(-.056,.131,0),.142)

func display():
	var t := minf(1.,age) if step else fposmod(now,3.)/3.
	if not step and seen: t = 0.
	if now-replay<1.: t = 1.-maxf(0.,now-replay)
	var loss := smoothstep(.1,.94,t)
	hand.rotation.y = -TAU*t if outcome=="" else now
	letter.position = Vector3(-.06+.23*loss,.355-.344*loss*loss,0)
	letter.rotation.z = -.68*sin(t*PI)
	red.visible = t>.79 and outcome==""
	latch.visible = (seen!=0 and outcome=="") or outcome=="shelter"
	if outcome!="":
		letter.position = Vector3(-.064,.045,-.31) if outcome=="shelter" else Vector3(-.068,.084,.29)
		letter.rotation.z = 0.
		var actor = life.citizens.live.get(ACTOR)
		if is_instance_valid(actor) and (visitor!=actor.get_instance_id() or reaction!=outcome):
			var action := &"hail" if outcome=="deliver" else &"adjust"
			if life.citizens.request(ACTOR,StringName(name),action,5.2):
				leases[ACTOR] = true
				visitor = actor.get_instance_id()
				reaction = outcome
		return
	if step and age<1.:
		gesture(ACTOR,&"wait",1.)
		if eye.length()<2.85 and focus()!="":
			if start<0.: start = now
			if now-start>=.6: watched = true
		else: start = -1.
	if red.visible: chime(FACE,286.,"[Лишний удар. Конверт соскальзывает]",int(now/3.))

func hint(part: String) -> String:
	if outcome!="": return "Взглянуть на письмо"
	if step: return "Вернуть секунду" if age>=1. else "Следить за письмом"
	if not seen: return "Поймать тринадцатый удар"
	if part=="seal": return "Перехватить конверт"
	return "Подложить под зажим" if part=="post" else "Перенести на часы"

func use(part: String):
	if outcome!="":
		say("Покупатель зовёт адресата. Письмо на виду." if outcome=="deliver" else "Мастер укрывает письмо под зажимом, пока не придёт хозяин.")
	elif not seen or part=="seal" or step:
		watched = false
		start = -1.
		replay = -100.
		move(1,"Смотрите на конверт целую секунду. Откат вернёт его к краю часов.")
	elif part=="clock": decide(0,"Письмо перекрыло циферблат. Покупатель заметил имя и зовёт хозяина.")
	else: decide(1,"Прохожий поправляет зажим. Теперь ветер не унесёт конверт.")

func witness(_old: int) -> int:
	return int(watched and age>=1.)

func undone(_old: int):
	if seen:
		gesture(ACTOR,&"survey",6.)
		say("Теперь переложите письмо на часы или под синий зажим.")
	else: say("Секунда оборвалась. Запустите часы ещё раз и проследите за письмом.")

extends "res://native/life/encounters/place.gd"
## A writing leaf fitted across the east rim of Botanica's real fountain.
## The two rings are coaxial only from opposite ends of the narrow aisle.
var rings := []
var letter
var glint
var hand
var line := 0
var steady := false

func build():
	answers = ["return","drift"]
	var m := Kit.new()
	m.box(Vector3.ZERO,Vector3(.45,.054,1.12),OAK,Kit.ASH)
	for z in [-.47,.47]:
		m.box(Vector3(0,.03,z),Vector3(.45,.012,.034),GOLD,Kit.METAL)
	m.taper(Vector3(.05,.026,0),.043,.106,.106,GOLD,Kit.METAL,24)
	m.taper(Vector3(.05,.069,0),.004,.096,.096,PAPER,Kit.PAINT,24)
	for i in 12:
		var t := TAU*i/12.
		m.box(Vector3(.05+.081*sin(t),.074,.081*cos(t)),Vector3(.01,.005,.012),INK,Kit.METAL)
	mesh(m,"WritingLeaf")
	m = Kit.new()
	m.beam(Vector3.ZERO,Vector3(0,0,.074),.008,.004,RED)
	hand = mesh(m,"Seconds",Vector3(.05,.08,0))
	for side in [-1.,1.]:
		m = Kit.new()
		wheel(m,Vector3.ZERO,.064,GOLD,.014)
		m.taper(Vector3(.063,.004,0),.021,.016,.01,BLUE,Kit.GLASS)
		rings.append(mesh(m,"WeddingBand",Vector3(.07,.037,.32*side)))
	letter = slip(Vector3(-.103,.032,0))
	letter.rotation.y = PI*.5
	glint = lamp(Vector3(-.125,.071,0),.024,BLUE)
	target("watch",hand.position,.16)
	target("near",rings[0].position,.179)
	target("far",rings[1].position,.179)

func display():
	hand.rotation.y = -floor(now)*TAU/60.
	# The real console has a 2.55 m interaction sphere. Use its outside
	# sight lines, beyond the console and inside the planter on the right.
	line = 0
	if feet.x>1.51 and feet.x<2.09 and absf(feet.z)>.78 and absf(feet.z)<1.58:
		line = 1 if feet.z<0. else 2
	var gaze: Vector3 = -life.player.ray.global_basis.z
	var aligned := line!=0 and gaze.dot((hand.position-eye).normalized())>.993
	steady = observe("line%d"%line if aligned else "",1.1) and aligned
	glint.visible = steady and step==0 and outcome==""
	if outcome=="" and eye.length()<3.1:
		chime(hand.position,820.,"[Тикают часы. На бортике два кольца]",int(now))
	if outcome=="return":
		rings[1].position = rings[0].position+Vector3(0,0,.146)
		letter.position = Vector3(.066,.034,.248)
	elif outcome=="drift":
		letter.position = Vector3(-.48,.047,.39)
		rings[1].position = Vector3(.07,.037,.32)
	else:
		rings[1].position = Vector3(.07,.037,.32)
		letter.position = Vector3(-.103,.032,.2*(3-2*step) if step else 0.)

func hint(_part: String) -> String:
	if outcome!="": return "Посмотреть на воду"
	if step: return "Оставить ответ" if step==1 else "Отпустить письмо"
	if not line: return "Найти створ колец"
	return "Разобрать отражение" if steady else "Смотреть на циферблат"

func use(_part: String):
	if outcome!="":
		say("Два кольца рядом. На письме новый почерк." if outcome=="return" else "Кольца на разных концах. Бумага плавает в фонтане.")
	elif step==1: decide(0,"«Вернусь сюда завтра». Под ответом вскоре проступает второе «Я тоже».")
	elif step==2: decide(1,"Вы отпускаете письмо в воду. «Дальше каждый сам».")
	elif not steady: say("Встаньте по диагонали у любого конца столика. Смотрите на часы до блика.")
	elif line==1: move(1,"Со стороны входа видно «Подожди». Оставить ответ? Откат вернёт письмо.",1)
	else: move(2,"Со стороны сада видно «Отпусти». Пустить письмо по воде? Откат вернёт его.",2)

func undone(_old: int):
	say("Конверт снова под часами. С другого конца бортика отражение читается иначе.")

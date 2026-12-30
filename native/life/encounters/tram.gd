extends "res://native/life/encounters/stage.gd"
## End of the depot siding. Two open bays in the north wall, no moving collider.
var coach
var mist
var writing
var beam
var luggage
var open := false
var halt

func build():
	answers = ["depot","address"]
	var m := Kit.new()
	for z in [-.76,.76]:
		m.box(Vector3(0,.016,z),Vector3(12,.026,.06),INK,Kit.METAL)
	for i in 19:
		m.box(Vector3(-5.7+i*.63,.008,0),Vector3(.19,.013,2.2),OAK,Kit.ASH)
	mesh(m,"Siding")
	m = Kit.new()
	m.box(Vector3(0,.047,0),Vector3(8.8,.048,2.6),OAK,Kit.PARQUET)
	m.box(Vector3(0,2.48,0),Vector3(8.93,.15,2.68),INK,Kit.METAL)
	m.box(Vector3(0,2.61,0),Vector3(8.53,.16,2.25),INK,Kit.METAL)
	for s in [-1.,1.]:
		m.beam(Vector3(0,2.7,0),Vector3(s,3.24,0),.049,.049,INK)
		m.beam(Vector3(s,3.24,0),Vector3(0,3.78,0),.049,.049,INK)
		m.box(Vector3(4.35*s,1.25,0),Vector3(.11,2.4,2.59),RED,Kit.PAINT)
		m.box(Vector3(4.35*s,1.57,0),Vector3(.135,1.,2.15),BLUE,Kit.GLASS)
		m.box(Vector3(4.35*s,.62,0),Vector3(.16,.19,.38),HOT,Kit.LIGHT)
		block(Vector3(4.35*s,1.22,0),Vector3(.12,2.44,2.6))
		m.box(Vector3(0,2.26,s*1.25),Vector3(8.7,.28,.12),RED,Kit.PAINT)
		for x in range(-4,5):
			if s<0 and abs(x) in [2,3]: continue
			var a := Vector3(x*.96,0,s*1.25)
			m.box(a+Vector3.UP*.52,Vector3(.96,.96,.084),RED,Kit.PAINT)
			m.box(a+Vector3.UP,Vector3(.96,.085,.136),GOLD,Kit.METAL)
			m.box(a+Vector3.UP*1.58,Vector3(.96,1.08,.04),Color("627c80"),Kit.GLASS)
			m.box(a+Vector3(-.455,1.59,0),Vector3(.052,1.19,.083),PAPER,Kit.PAINT)
			if x%2==0: m.box(a+Vector3(0,2.35,-s*.55),Vector3(.69,.024,.106),HOT,Kit.LIGHT)
		bench(m,Vector3(s*3.23,.07,.88),1.98)
		block(Vector3(s*3.23,.27,.88),Vector3(1.98,.55,.44))
		block(Vector3(s*3.84,1.2,-1.25),Vector3(.97,2.4,.11))
	block(Vector3(0,1.2,1.25),Vector3(8.66,2.4,.11))
	block(Vector3(0,1.2,-1.25),Vector3(2.89,2.4,.11))
	block(Vector3(0,2.53,0),Vector3(8.9,.22,2.62))
	signboard(m,Vector3(0,2.26,-1.33),"0   СТАРЫЙ ВОКЗАЛ",2.6)
	coach = mesh(m,"LastCar")
	m = Kit.new()
	for i in 21:
		m.box(Vector3((i-10)*.041,1.52,1.212),Vector3(.04,.93-.1*sin(i),.01),Color("8ea2a3"),Kit.GLASS)
	for i in 4:
		m.beam(Vector3(-.36+i*.05,1.31,1.2),Vector3(.1+i*.067,1.73,1.2),.022,.01,PAPER)
	mist = mesh(m,"Condensation")
	m = Kit.new()
	plaque(m,"НИНА",Vector3(0,1.56,1.181),.78,.213)
	writing = mesh(m,"FingerWriting")
	beam = lamp(Vector3.ZERO,.1)
	halt = lamp(Vector3(-1.08,1.37,1.15),.11,RED)
	target("glass",Vector3(0,1.52,1.18),.42)
	target("stop",halt.position,.24)
	m = Kit.new()
	m.box(Vector3.ZERO,Vector3(.58,.391,.22),OAK,Kit.ASH)
	for x in [-.18,.18]: m.box(Vector3(x,0,0),Vector3(.032,.396,.231),GOLD,Kit.METAL)
	m.box(Vector3(0,.214,0),Vector3(.17,.05,.04),INK,Kit.METAL)
	plaque(m,"АУРЕЛИЯ",Vector3(0,0,-.12),.29,.061)
	luggage = mesh(m,"Suitcase")
	target("case",Vector3(1.12,.29,.9),.35)

func display():
	var gone := outcome=="address"
	coach.visible = not gone
	if barrier.collision_layer!=int(not gone): barrier.collision_layer = int(not gone)
	var phase := cycle(17.)*17.
	open = phase<10.
	mist.visible = not gone and step==0
	writing.visible = not gone and (seen>0 or outcome=="depot")
	halt.visible = not gone
	beam.visible = not gone
	beam.position = Vector3(0 if outcome!="" else sin(phase*TAU/17.)*3.6,2.24,.38)
	glow(beam.position,0. if gone else (1.35 if open else .24))
	luggage.position = Vector3(1.12,.287,.9) if not gone else Vector3(2.39,.24,-1.24)
	trace = luggage if gone else writing
	if outcome=="" and open and phase<1.: chime(Vector3.ZERO,602.,"Звонок. Свет внутри дрогнул.",int(now/17.))

func hint(part: String) -> String:
	if outcome!="": return ""
	if seen==0: return "Стекло · Откат вернёт штрихи" if step else "Стереть след ладони на стекле"
	if not open: return "Ждать следующего звонка"
	if part=="glass": return "Нина · кнопка или чемодан"
	return "Взять чемодан Нины" if part=="case" else "Красная кнопка · оставить вагон в депо"

func use(part: String):
	if seen==0:
		if step and not notes.can_undo(id): move(0,"Стекло снова запотело. Попробуйте ещё раз.")
		elif not step and part=="glass": move(1,"Вместе с паром исчезла подпись. Откат вернёт её.")
		else: say("На среднем окне четыре бороздки.")
	elif not open: say("Свет вернётся. Обе двери открыты.")
	elif part=="stop": decide(0,"Красный огонь горит постоянно. В депо оставили вагон с именем Нины.")
	elif part=="case": decide(1,"Вагон погас. На бирке чемодана — Нина, Аурелия.")
	else: say("Красная кнопка остановит рейс. На чемодане адрес.")

func witness(old: int) -> int: return int(old==1)
func undone(_old: int): say("На стекле — НИНА. До звонка можно нажать стоп или выбрать чемодан.")

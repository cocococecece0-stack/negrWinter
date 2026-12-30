extends "res://native/life/encounters/stage.gd"
const EAR := Vector3(0,1.42,-.2)
var amber
var blue
var flowers
var father
var close := false
var far := false
var clips := {}

func build():
	answers = ["quiet","reply"]
	var m := Kit.new()
	for x in [-.63,.63]:
		m.box(Vector3(x,1.17,0),Vector3(.13,2.34,.26),INK,Kit.STONE)
	m.box(Vector3(0,1.17,.02),Vector3(1.18,2.34,.18),OAK,Kit.ASH)
	m.box(Vector3(0,1.39,-.115),Vector3(.47,.59,.105),INK,Kit.METAL)
	for i in 7: m.box(Vector3(0,1.35+.034*i,-.174),Vector3(.32,.014,.012),GOLD,Kit.METAL)
	signboard(m,Vector3(0,2.05,-.09),"ПОДЪЕЗД 4")
	mesh(m,"SalvagedDoor")
	block(Vector3(0,1.16,0),Vector3(1.38,2.32,.26))
	amber = lamp(EAR+Vector3(-.145,-.21,0),.048)
	blue = lamp(EAR+Vector3(.145,-.21,0),.048,BLUE)
	target("ear",EAR,.27,4.35)
	lamp(Vector3(-.58,1.06,-.15),.067,RED)
	lamp(Vector3(.58,1.06,-.15),.067,BLUE)
	target("cord",Vector3(-.58,1.06,-.15),.178)
	target("answer",Vector3(.58,1.06,-.15),.178)
	m = Kit.new()
	for i in 7:
		var b := Vector3((i-3)*.048,.33+.06*sin(i),0)
		m.beam(Vector3.ZERO,b,.01,.01,Color("477642"))
		m.taper(b,.076,.026,.062,RED if i%2 else PAPER,Kit.CLOTH)
	flowers = mesh(m,"Carnations")
	father = actor(Vector3(1.14,0,-.42),OAK,"Winter")

func display():
	var d := eye.distance_to(EAR)
	close = d<1.62
	far = d>2.5
	var pulse := cycle(3.)<.42
	amber.visible = outcome=="quiet" or (pulse and not close and outcome=="")
	blue.visible = outcome=="reply" or (not pulse and close and outcome=="")
	glow(EAR+Vector3.FORWARD*.24,.54 if amber.visible or blue.visible else .05,BLUE if blue.visible else HOT)
	var beat := int(now/3.)*2+int(close)
	if outcome!="" or d>=4.4:
		if voice.playing: voice.stop()
	elif beat!=last_sound and not life.scene.transit.opened:
		last_sound = beat
		if life.message.is_empty(): say("«Папа. Я дома»" if close else "«Ты уже дома?» — хрипит динамик",1.65)
		if not clips.has(close):
			clips[close] = load("res://native/life/encounters/"+("home" if close else "gate")+".wav")
		voice.position = EAR
		voice.stream = clips[close]
		voice.play()
	aftermath(flowers,Vector3(-.51,.02,-.36))
	flowers.visible = outcome=="quiet"
	if outcome=="reply":
		perform(father,father.position,feet,&"hail")
		greet(father.position,"Отец. «С тех пор я отвечаю с первого звонка».",272.)
		trace = father
	else: father.visible = false

func hint(part: String) -> String:
	if outcome!="": return ""
	if step==3: return "Красная кнопка · выключить" if part=="cord" else "Синяя · «Я тебя слышу»"
	if step==1: return "Подойти к синей лампе и послушать"
	if step==2: return "Отойти на три шага и сравнить"
	return "Слушать домофон"

func use(part: String):
	if step==3:
		if part=="cord": decide(0,"Реле отпустило. Кто-то оставил у двери семь гвоздик.")
		elif part=="answer": decide(1,"«Спасибо. Я полгода звонил сам себе». Отец вышел к подъезду.")
		else: say("Красная выключает, синяя для ответа.")
	elif part=="ear" and ((step==1 and close) or (step==2 and far)):
		move(3,"Две половины разговора. Отец всё ещё ждёт ответа." if notes.result("03")=="" else "Лида с Северной узнала голос отца.",3)
	elif part=="ear" and step==0 and (close or far):
		move(2 if close else 1,"«Папа, я дома». Отойти на три шага." if close else "«Ты уже дома?» Вблизи слышно другую половину.",2 if close else 1)
	else: say("Один ответ слышен вплотную, другой с трёх шагов.")

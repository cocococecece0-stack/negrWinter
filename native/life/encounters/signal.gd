extends "res://native/life/encounters/place.gd"
## A delayed sound on the opposite side of the stairs. The second flash is
## upstairs, not the reflection in the vestibule. No hint through the wall.
const BELL := Vector3(1.42,1.52,-4.4)
const LANDING := Vector3(-2.13,4.81,2.5)
var pane
var echo
var upper
var cards := []
var ribbon
var flash := false

func build():
	answers = ["escort","neighbours"]
	var m := Kit.new()
	m.box(Vector3.ZERO,Vector3(.095,.5,.62),INK,Kit.METAL)
	for i in 4: m.box(Vector3(-.052,-.15+i*.04,0),Vector3(.016,.018,.35),GOLD)
	m.box(Vector3(.116,.81,0),Vector3(.12,.28,.59),INK,Kit.METAL)
	m.pose = Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(.047,.81,0))
	m.lettering("12",Vector3.ZERO,.26,.16,HOT)
	mesh(m,"Intercom",BELL)
	pane = lamp(BELL+Vector3(-.065,.098,0),.084)
	target("bell",BELL,.34)
	target("echo",LANDING-Vector3.UP*2.7,.24)
	for i in 2:
		var at := LANDING+Vector3(0,0,i*.59-.295)
		var tag := slip(at)
		tag.rotation = Vector3(PI*.5,PI*.5,0)
		cards.append(tag)
		target(["coat","key"][i],at,.223)
	m = Kit.new()
	m.box(LANDING+Vector3(-.092,0,0),Vector3(.134,.52,1.03),INK,Kit.METAL)
	m.box(LANDING+Vector3(-.024,.197,0),Vector3(.04,.083,.927),GOLD,Kit.METAL)
	mesh(m,"NoticeRail")
	echo = lamp(LANDING+Vector3.UP*.2-Vector3.UP*2.9,.071)
	upper = lamp(LANDING+Vector3.UP*.2,.102,BLUE)
	ribbon = slip(BELL+Vector3(-.063,.015,0),BLUE)
	ribbon.rotation = Vector3(PI*.5,-PI*.5,0)
	light.position = BELL+Vector3.LEFT*.21

func display():
	var t := fposmod(now-replay if now-replay>=0. and now-replay<4. else now,4.)
	# Answering silences both floors. Rewind splits the simultaneous
	# glints: a short reflection below and a delayed answer upstairs.
	flash = t<.34 or (t>.65 and t<1.)
	pane.visible = (flash or step!=0) and outcome==""
	echo.visible = not step and outcome=="" and flash
	upper.visible = (not step and t>1.3 and t<2.1 and outcome=="") or outcome=="neighbours"
	if not step and outcome=="":
		if flash: chime(BELL,308.,"[Два коротких щелчка в тамбуре]",int(now*0.25)*3+int(t>.5))
		elif upper.visible: chime(LANDING,159.,"[Скрип ступени выше. Один длинный свет]",int(now*0.25)*3+2)
	if upper.visible:
		light.position = upper.position+Vector3.RIGHT*.27
		light.light_color = BLUE
		light.light_energy = 1.05
	else:
		light.position = BELL+Vector3.LEFT*.21
		light.light_color = HOT
		light.light_energy = 1.4 if pane.visible else 0.
	ribbon.visible = outcome=="escort"
	for i in 2: cards[i].visible = outcome=="" or outcome==answers[i]

func hint(part: String) -> String:
	if outcome!="": return "Узнать, кто ответил"
	if part=="echo": return "Сравнить вспышки"
	if part=="bell":
		if seen and not step: return "Повторить сигнал"
		return "Слушать / Откат" if step else "Прислушаться к домофону"
	if not seen: return "Сопоставить вспышки"
	return "Встретить у выхода" if part=="coat" else "Позвать соседей"

func use(part: String):
	if outcome!="":
		say("У домофона благодарность. Лида переехала к сестре." if outcome=="escort" else "У ящиков светло. Соседи теперь провожают Лиду по лестнице.")
	elif part=="echo": say("Снизу два коротких, как у входа. Здесь лишь отблеск. Ищите долгую вспышку.")
	elif part=="bell":
		if seen:
			move(1,"Два коротких. Длинный — на одну площадку выше. Там две записки.")
		else: move(1,"«Лида, я не вижу ступеней…» Звук раздвоился. Откатите вызов.")
	elif not seen: say("Снизу отзывается домофон. Верните его вызов в тамбуре.")
	elif part=="coat": decide(0,"Вы провожаете Лиду. У домофона осталась голубая записка.")
	else: decide(1,"«Дальше мы вместе». Над ящиками больше не гаснет свет.")

func witness(_old: int) -> int: return 1

func undone(_old: int):
	say("Первым щёлкнул домофон. Длинный свет и скрип ступени — выше. Там две записки.",5.)

extends "res://native/life/encounters/stage.gd"
## Two pierced shutters. From each brass stud one aperture frames a lit date.
var cover
var beam
var contact
var aligned := false
var side := 0
var pages

func build():
	answers = ["archive","night"]
	var m := Kit.new()
	m.box(Vector3(0,1.23,.39),Vector3(4.8,2.46,.22),Color("ac7955"),Kit.STONE)
	signboard(m,Vector3(0,2.14,.234),"ВИЛЛА   ЛУЧ",1.72)
	# A salvaged entrance exhibited beneath the Exchange arcade.
	for y in [.142,1.91,2.415]:
		m.box(Vector3(0,y,.362),Vector3(5.,.114,.471),PAPER,Kit.STONE)
	for x in [-2.28,-1.57,1.57,2.28]:
		m.taper(Vector3(x,.156,.156),2.218,.129,.077,PAPER,Kit.STONE,12)
		m.taper(Vector3(x,2.195,.156),.149,.09,.17,GOLD,Kit.METAL,12)
	m.box(Vector3(0,2.547,.342),Vector3(5.17,.155,.642),INK,Kit.TILE)
	m.box(Vector3(0,.568,.242),Vector3(1.22,.67,.063),INK,Kit.METAL)
	for s in [-1.,1.]:
		var a := Vector3(s*1.97,.02,-2.52)
		wheel(m,a,.347,GOLD,.036)
		var slit := a.lerp(Vector3(s*.38,1.45,.22),.58)
		slit.y = 1.52
		m.taper(Vector3(slit.x,0,slit.z),1.28,.17,.083,PAPER,Kit.STONE,12)
		for x in [-.175,.175]: m.box(slit+Vector3.RIGHT*x,Vector3(.106,.57,.12),INK,Kit.METAL)
		for y in [-.24,.24]: m.box(slit+Vector3.UP*y,Vector3(.364,.09,.12),GOLD,Kit.METAL)
		block(Vector3(slit.x,.64,slit.z),Vector3(.358,1.28,.226))
		plaque(m,"1932" if s<0 else "1962",Vector3(s*.38,1.45,.219),.233,.111)
		m.beam(Vector3(s*.4,.032,.16),a,.024,.012,GOLD)
		m.beam(Vector3(slit.x,.023,slit.z),Vector3(slit.x*.52,.023,.25),.165,.009,INK)
	mesh(m,"SunDials")
	block(Vector3(0,1.23,.4),Vector3(4.8,2.46,.26))
	m = Kit.new()
	m.box(Vector3.ZERO,Vector3(1.22,.64,.091),OAK,Kit.ASH)
	signboard(m,Vector3(0,0,-.074),"ПОДВАЛ")
	cover = mesh(m,"Shutter")
	pages = slip(Vector3(0,.589,.175))
	pages.rotation.x = -PI*.5
	target("left",Vector3(-.38,1.45,.218),.21,4.2)
	target("right",Vector3(.38,1.45,.218),.21,4.2)
	target("cellar",Vector3(0,.58,-.032),.38)
	beam = lamp(Vector3(1.94,1.48,.12),.11)
	target("light",beam.position,.23)
	contact = actor(Vector3(1.93,0,-.526),RED,"Office")

func display():
	side = 1 if feet.x<0 else 2
	var in_line := absf(absf(feet.x)-1.97)<.42 and absf(feet.z+2.52)<.48
	aligned = watched("left" if side==1 else "right",in_line)
	var open := outcome=="archive"
	cover.position = Vector3(-1.27*settle(.82) if open else 0.,.58,.089)
	pages.visible = open
	beam.visible = outcome=="night" or (not open and (aligned or step==3 or cycle(3.)<.52))
	glow(Vector3(.38 if side==2 else -.38,1.45,-.48),1.7 if aligned else .48)
	if outcome=="night" and life.scene.districts.chapter.night:
		perform(contact,contact.position,feet,&"hail")
		greet(contact.position,"«В тридцать втором меня провожали у этих колонн».",306.)
	else: contact.visible = false
	trace = pages if open else beam

func hint(part: String) -> String:
	if outcome!="": return ""
	if step==3: return "Сдвинуть ставню" if part=="cellar" else "Зажечь фонарь для хозяйки"
	return "Прочитать год" if aligned else "Совместить прорези с латунного круга"

func use(part: String):
	if step==3:
		if part=="cellar": decide(0,"За ставней — письма домой. Последний конверт ждал тридцать лет.")
		elif part=="light": decide(1,"Подвал закрыт. Ночью хозяйка выйдет к фонарю.")
		else: say("Под датами ставня, в углу лампа.")
	elif not aligned or side==step: say("Второй год читается из другого круга. Не двигайтесь мгновение.")
	elif step==0: move(side,"На одном камне две даты. Отойдите к другому кругу.",side)
	else: move(3,"1932 и 1962. «Вернусь, когда зажжёшь свет». Открыть ставню или позвать хозяйку?",3)

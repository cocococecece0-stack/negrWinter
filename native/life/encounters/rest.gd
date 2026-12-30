extends "res://native/life/encounters/place.gd"
## No music or speech samples. The two knocks and silent third beat share
## one clock with the visible striker; the player can decline the last beat.
var lid
var striker
var pulse
var letter
var phase := 0.
var in_gap := false

func build():
	answers = ["answer","listen"]
	var m := Kit.new()
	m.box(Vector3(0,.056,0),Vector3(.34,.112,.31),OAK,Kit.ASH)
	for i in 7:
		var z := -.115+.037*i
		m.beam(Vector3(-.11,.12,z),Vector3(.105-.011*i,.12,z),.016,.014,GOLD)
	m.taper(Vector3(.113,.114,.09),.016,.033,.027,RED,Kit.PAINT,12)
	mesh(m,"Reeds")
	m = Kit.new()
	m.box(Vector3(0,.012,0),Vector3(.34,.024,.31),INK,Kit.ASH)
	m.box(Vector3(0,.026,0),Vector3(.27,.009,.23),GOLD,Kit.METAL)
	lid = mesh(m,"Lid",Vector3(0,.14,0))
	m = Kit.new()
	m.beam(Vector3.ZERO,Vector3(-.17,0,0),.013,.012,GOLD)
	m.taper(Vector3(-.165,-.016,0),.034,.023,.02,PAPER,Kit.ASH)
	striker = mesh(m,"Mallet",Vector3(.128,.165,0))
	pulse = lamp(Vector3(-.108,.143,0),.031)
	letter = slip(Vector3(-.19,.003,.04))
	letter.rotation.y = PI*.5
	target("box",Vector3(0,.115,0),.285)

func display():
	var t := age if step else now
	phase = fposmod(t,4.8)
	var tap := phase<.4 or (phase>1.18 and phase<1.58)
	in_gap = phase>=2.22 and phase<3.18
	pulse.visible = outcome=="answer" or (outcome=="" and (tap or in_gap))
	light.position = pulse.position+Vector3.UP*.18
	light.light_energy = .45 if pulse.visible else 0.
	striker.rotation.z = -.44 if in_gap else (-.03 if tap else -.23)
	lid.rotation.z = 1.43 if outcome!="listen" else 0.
	lid.position.x = .176 if outcome!="listen" else 0.
	lid.position.y = .302 if outcome!="listen" else .14
	letter.visible = outcome=="listen"
	striker.visible = outcome!="listen"
	if outcome!="listen" and (tap or (in_gap and outcome=="answer")):
		var beat := int(t/4.8)*3+int(phase>1.)+int(phase>2.)
		chime(pulse.position,197.,"[Тук]" if phase<1. else ("[Второй стук]" if phase<2. else "[Ответ]"),beat)

func hint(_part: String) -> String:
	if outcome!="": return "Остановиться у шкатулки"
	if not step: return "Завести шкатулку"
	if in_gap: return "Ответить в паузе"
	return "Закрыть в тишине" if age>=3.18 and phase>=3.18 else "Слушать два удара"

func use(_part: String):
	if outcome!="": say("Теперь шкатулка отстукивает ответ." if outcome=="answer" else "Крышка опущена. Из-под неё выглядывает письмо.")
	elif not step:
		last_sound = -1
		move(1,"«Последний паром ушёл». Коснитесь на долгой вспышке или закройте после неё.",1)
	elif in_gap: decide(0,"Вместо пропущенного гудка — ваш стук. Теперь их три.")
	elif phase>=3.18: decide(1,"Вы дослушали тишину. Под шкатулкой письмо с причала.")
	else: say("[Тук. Тук.] Дождитесь поднятого молоточка.",1.)

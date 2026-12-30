extends "res://native/life/encounters/stage.gd"
var skiff
var cook
var cup
var knot
var float_lamp
var high := false
var splash := -1
var bobbing := false

func build():
	answers = ["east","supper"]
	var m := Kit.new()
	# Deck 42 cm above the canal. Raised asymmetric bow under the bridge.
	for i in 13:
		var u := (i-6)/6.
		var rail := .723-.412*pow(absf(u),3.)
		var rise := .266*pow(absf(u),4.)
		m.box(Vector3(i*.32-1.92,rise-.12,0),Vector3(.326,.35,rail*2.),OAK,Kit.ASH)
		for s in [-1.,1.]:
			m.box(Vector3(i*.32-1.92,rise+.146,rail*s),Vector3(.327,.183,.072),RED,Kit.PAINT)
	for x in [-1.26,1.26]:
		for z in [-.51,.51]: m.taper(Vector3(x,0,z),1.96,.049,.047,OAK,Kit.ASH)
	for i in 9:
		m.box(Vector3(i*.33-1.31,1.96+.1*pow((i-4.)/4.,2),0),Vector3(.33,.087,1.62),RED if i%2 else PAPER,Kit.CLOTH)
	m.box(Vector3(0,.78,.42),Vector3(2.97,.08,.432),OAK,Kit.ASH)
	for i in 6: m.taper(Vector3(i*.4-1.,.82,.42),.147,.065,.131,PAPER,Kit.TILE,12)
	m.taper(Vector3(-.96,1.357,.55),.42,.14,.131,HOT,Kit.LIGHT,12)
	skiff = mesh(m,"FloatingKitchen")
	# Reuse the cut already resident with the express passenger.
	cook = actor(Vector3.ZERO,RED,"Dock",7)
	m = Kit.new()
	for x in [-.72,.72]:
		m.taper(Vector3(x,1.113,.129),.273,.046,.046,GOLD,Kit.METAL)
	m.box(Vector3(0,1.21,.137),Vector3(1.8,.064,.272),OAK,Kit.ASH)
	mesh(m,"ServingRail")
	knot = lamp(Vector3(-.7,1.36,.196),.094,BLUE)
	target("line",knot.position,.237)
	m = Kit.new()
	m.taper(Vector3.ZERO,.169,.08,.145,PAPER,Kit.TILE,14)
	m.beam(Vector3(0,.05,0),Vector3(.14,.34,0),.015,.015,OAK)
	cup = mesh(m,"WaitingBowl",Vector3(.56,1.253,.12))
	target("bowl",cup.position+Vector3.UP*.093,.207)
	float_lamp = lamp(Vector3.ZERO,.092)
	target("float",Vector3.ZERO,.247,4.1)
	if notes.result("17")=="passage": slip(Vector3(.063,1.248,.16),BLUE)

func display():
	var crest := sin(TAU*cycle(5.2))
	high = crest>.43
	var east := outcome=="east"
	var berth := outcome=="supper"
	var t := settle(1.78)
	var drift := -.72+.214*crest
	skiff.position = Vector3(lerpf(drift,2.526,t) if east else drift,-.146+.089*crest,-1.68+(.416*t if berth else 0.))
	skiff.rotation.z = .042*crest if outcome=="" else .01*crest
	var a := Vector3(.17,.077,-.14)
	perform(cook,skiff.transform*a,feet,&"hail" if berth else &"adjust")
	float_lamp.position = skiff.transform*Vector3(.22,1.62,.777)
	targets.float[0] = float_lamp.position
	glow(float_lamp.position,1.1 if high else .48)
	bobbing = watched("float",outcome=="" and not step,.55)
	cup.position.x = .56-t if berth else .56
	cup.position.y = 1.255+.08*maxf(crest,0.) if not berth else 1.255
	cup.rotation.z = -.24*crest if not berth else 0.
	knot.visible = not east
	if berth: greet(cup.position,"Повар. «Ваше место я никому не отдаю».",485.)
	trace = skiff if east else cup
	var beat := int(now/5.2)
	if high and splash!=beat and feet.length()<7.:
		splash = beat
		life.climate.contact.wakes.hit(Vector2(107.+skiff.position.x,10.2+skiff.position.z),.43)
		if not step and outcome=="": chime(float_lamp.position,507.,"Волна приподнимает лампу и миску.",beat)

func hint(part: String) -> String:
	if outcome!="": return ""
	if not step: return "Проследить ход лампы на лодке"
	return "Поставить вторую миску" if part=="bowl" else ("Ослабить синий конец" if high else "Дождаться гребня")

func use(part: String):
	if not step:
		if bobbing: move(1,"Нос зацепился. На гребне ослабить синий конец или поставить миску для двоих.")
		else: say("Смотрите на подвесную лампу, не на поручень.")
	elif part=="line" and high: decide(0,"Волна вывела нос. Кухня встала восточнее моста.")
	elif part=="bowl": decide(1,"Повар понял приглашение. Теперь ужинают прямо у перил.")
	else: say("Сейчас трос внатяг. Поймайте подъём миски.")

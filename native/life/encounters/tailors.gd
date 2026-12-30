extends "res://native/life/encounters/stage.gd"
var bier
var flames := []
var mourners := []
var warm := false
var shield := false
var gust := 0.
var pin
var sash

func build():
	answers = ["tailor","procession"]
	var m := Kit.new()
	m.box(Vector3(0,.76,0),Vector3(2.35,.124,.8),OAK,Kit.ASH)
	for s in [-1.,1.]:
		m.box(Vector3(0,.82,s*.36),Vector3(3.15,.076,.06),GOLD,Kit.METAL)
		for z in [-.29,.29]: m.taper(Vector3(s*.855,0,z),.74,.058,.047,INK,Kit.METAL)
		m.taper(Vector3(s*.969,.836,-.256),.28,.041,.039,PAPER,Kit.PAINT)
	# Linen dress form on its side. The two bearers are live resident rigs.
	m.pose = Transform3D(Basis(Vector3.BACK,PI*.5),Vector3(.49,1.067,0))
	for section in [[0.,.29,.22,.146],[.29,.27,.146,.227],[.56,.168,.227,.081],[.728,.097,.081,.074]]:
		m.taper(Vector3.UP*section[0],section[1],section[2],section[3],PAPER,Kit.CLOTH,14)
	wheel(m,Vector3.UP*.31,.155,RED,.035)
	m.pose = Transform3D.IDENTITY
	bier = mesh(m,"LastFitting")
	for s in [-1.,1.]:
		mourners.append(actor(Vector3.ZERO,INK if s<0 else RED,"Guild"))
		flames.append(lamp(Vector3(s*.969,1.151,-.256),.074))
	target("wax",Vector3(0,1.004,-.39),.369)
	target("tailor",Vector3.ZERO,.39)
	target("ribbon",Vector3.ZERO,.236)
	pin = slip(Vector3.ZERO,RED if notes.result("29")=="publish" else PAPER)
	m = Kit.new()
	m.box(Vector3.ZERO,Vector3(.063,.51,.028),RED,Kit.CLOTH)
	sash = mesh(m,"Streamer")

func display():
	var t := smoothstep(0.,3.91,age) if step else 0.
	if outcome!="": t = 1.
	var x := 3.6*t+2.59*settle(1.92) if outcome=="procession" else 3.6*t
	bier.position.x = x
	var wind: float = life.climate.wind_velocity.length()
	gust = (.5+.5*sin(TAU*cycle(4.8)))*clampf(.69+wind*.052,.69,1.)
	shield = absf(feet.x-x)<.79 and feet.z<-.58 and feet.z>-2.1
	warm = shield or gust<.265 or step>0
	sash.position = Vector3(x+.01,1.019,-.432)
	sash.rotation.x = -gust*1.34
	targets.wax[0] = sash.position
	for i in 2:
		var s := i*2.-1.
		var a := Vector3(x+s*1.67,0,.15)
		var moving := (step and t<1. and outcome=="") or (outcome=="procession" and x<6.18)
		perform(mourners[i],a,a+Vector3.RIGHT if moving else feet,&"hail" if outcome=="tailor" else &"demur",x,1. if moving else 0.)
		flames[i].position = Vector3(x+s*.969,1.168,-.256+.076*gust)
		flames[i].visible = warm
		if i: targets.tailor[0] = a+Vector3.UP*1.24
	glow(bier.position+Vector3.UP*1.35,.962 if warm else .024)
	pin.position = Vector3(x+.69,.837,-.25)
	pin.visible = outcome!="tailor"
	targets.ribbon[0] = pin.position
	if outcome=="tailor": greet(mourners[1].position,"Портной. «У вас тоже одно плечо чуть выше. Свои люди».",237.)
	trace = bier if outcome=="procession" else mourners[1]

func hint(part: String) -> String:
	if outcome!="": return ""
	if not step: return "Дать знак нести" if warm else "Закрыть огонь спиной к ветру"
	return "Выслушать портного" if part=="tailor" else "Оставить выкройку и пропустить"

func use(part: String):
	if not step:
		if part=="wax" and warm: move(1,"«Тридцать лет не шелохнулся на примерке». Пройдите рядом со свечами.")
		else: say("Лента показывает ветер. Встаньте у середины носилок или ждите затишья.")
	elif age<3.91: say("Носильщики ещё идут.")
	elif part=="tailor": decide(0,"«Он один ни разу не жаловался на рукава». Портной узнаёт вас и машет.")
	elif part=="ribbon": decide(1,"Последняя выкройка осталась с манекеном. Кортеж отошёл к восточному ряду.")
	else: say("Дальше идёт портной. На носилках его последняя выкройка.")

extends "res://native/life/encounters/stage.gd"
var cat
var tail
var legs := []
var latch
var hatch
var dry
var trust := false
var retreat := -5.
var home := false

# Rings perpendicular to the spine, specified as x, centre height, radii y and z.
func fur(m, rings: Array):
	var previous := []
	for r in rings:
		var band := []
		for j in 12:
			var a := TAU*j/12.
			band.append(Vector3(r.x,r.y+r.z*cos(a),r.w*sin(a)))
		if previous:
			for j in 12:
				m.face(previous[j-1],previous[j],band[j],band[j-1],PAPER if j in [6,7] else Color("80543b"),Kit.CLOTH)
		previous = band

func build():
	answers = ["dry","hatch"]
	var m := Kit.new()
	fur(m,[Vector4(-.247,.25,.007,.007),Vector4(-.18,.232,.102,.089),
		Vector4(-.102,.234,.098,.086),Vector4(.075,.238,.081,.073),
		Vector4(.142,.258,.097,.082),Vector4(.194,.316,.079,.076),
		Vector4(.23,.347,.08,.081),Vector4(.281,.34,.053,.056),Vector4(.313,.325,.008,.012)])
	for s in [-1.,1.]:
		m.taper(Vector3(.217,.397,.048*s),.077,.037,.002,OAK,Kit.CLOTH,5)
		m.box(Vector3(.276,.365,.039*s),Vector3(.016,.017,.02),GOLD,Kit.LIGHT)
		for j in 3:
			m.beam(Vector3(.287,.314,.015*s),Vector3(.311,.307+.012*j,.113*s),.002,.002,PAPER)
	cat = mesh(m,"MooringCat")
	for x in [-.137,.134]:
		for z in [-.05,.05]:
			m = Kit.new()
			m.taper(Vector3(0,-.183,0),.207,.015,.035,OAK,Kit.CLOTH)
			m.box(Vector3(.014,-.187,0),Vector3(.063,.029,.038),PAPER,Kit.CLOTH)
			var leg := mesh(m,"Paw")
			leg.reparent(cat,false)
			leg.position = Vector3(x,.204,z)
			legs.append(leg)
	m = Kit.new()
	var p := Vector3.ZERO
	for i in 10:
		var q := Vector3(-.156*sin(i*.26),i*.034,.051*sin(i*.42))
		if i: m.beam(p,q,.032,.032,OAK if i<7 else PAPER)
		p = q
	tail = mesh(m,"Tail")
	tail.reparent(cat,false)
	tail.position = Vector3(-.195,.28,0)
	m = Kit.new()
	wheel(m,Vector3.ZERO,.045,GOLD,.012)
	m.box(Vector3(.099,0,0),Vector3(.122,.023,.023),HOT,Kit.LIGHT)
	m.box(Vector3(.144,0,.02),Vector3(.038,.023,.042),GOLD,Kit.METAL)
	latch = mesh(m,"BrassKey")
	latch.rotation.x = PI*.5
	m = Kit.new()
	bench(m,Vector3(3.73,0,.82),2.07)
	m.box(Vector3(4.33,.882,1.),Vector3(.83,.78,.31),INK,Kit.METAL)
	signboard(m,Vector3(4.33,1.113,.826),"ШЛЮЗ",.68)
	mesh(m,"Lockers")
	m = Kit.new()
	m.box(Vector3(.34,0,0),Vector3(.688,.351,.035),OAK,Kit.ASH)
	hatch = mesh(m,"Hatch",Vector3(3.98,.74,.798))
	m = Kit.new()
	m.box(Vector3.ZERO,Vector3(.53,.085,.33),BLUE if notes.result("19")=="broadcast" else RED,Kit.CLOTH)
	dry = mesh(m,"Towel",Vector3(3.19,.52,.817))
	target("key",Vector3.ZERO,.293)
	target("towel",dry.position,.277)
	target("lock",Vector3(4.51,.737,.746),.246)

func display():
	var done := outcome!=""
	if not step and not done and feet.length()<3. and life.player.velocity.length()>2.6: retreat = now
	var shy := 1.-smoothstep(.65,2.82,now-retreat)
	var t := smoothstep(.5,5.4,age) if step else 0.
	if done: t = 1.
	home = t>.98 and feet.x>2.3
	cat.position = Vector3(3.48*t+1.45*shy,0,-.44*sin(t*PI*2.))
	cat.rotation.y = 0. if t>0. and t<1. else PI*.45
	if outcome=="dry": cat.position = Vector3(3.19,.566,.808)
	cat.visible = feet.distance_squared_to(cat.position)<85.
	tail.rotation.x = .57*sin(now*2.)
	for i in 4:
		var walk := 1. if (t>.01 and t<.99) or shy>.1 else 0.
		legs[i].rotation.z = walk*.53*sin(now*9.)*(1. if i in [0,3] else -1.)
	latch.position = cat.transform*Vector3(.334,.286,0)
	if outcome=="hatch": latch.position = Vector3(4.43,.766,.816)
	targets.key[0] = latch.position
	hatch.rotation.y = 1.42*settle(.77) if outcome=="hatch" else 0.
	trace = hatch if outcome=="hatch" else cat
	trust = watched("key",not done and not step and shy==0. and life.player.velocity.length()<.2 and feet.length()>1.55,1.46)
	if trust: chime(latch.position,728.,"Ключ звякнул. Кот поднял хвост.",int(now/6.))

func hint(part: String) -> String:
	if outcome!="": return ""
	if not step: return "Протянуть руку" if trust else "Замереть в двух шагах от кота"
	return "Отпереть ячейку" if part=="lock" else "Проводить до сухого полотенца"

func use(part: String):
	if not step:
		if trust: move(1,"Он не отдаёт ключ. Ждёт, пока вы пойдёте следом.")
		else: say("Кот отступает от быстрых шагов. Не подходите вплотную.")
	elif not home: say("Пусть сам выберет дорогу.")
	elif part=="lock": decide(1,"За дверцей тепло. Ключ остался в гнезде смотрителя.")
	elif part=="towel": decide(0,"Кот перебрался на сухое и уснул, не выпуская ключа.")

extends "res://native/life/encounters/basin.gd"
var raft
var lines := []
var medal
var level := false
var heel := 0.
var admiral

func build():
	answers = ["memorial","afloat"]
	pond()
	var m := Kit.new()
	for x in [-.54,-.27,0.,.27,.54]:
		m.box(Vector3(x,.08,0),Vector3(.25,.081,.76),OAK,Kit.ASH)
	for x in [-.48,.48]:
		m.box(Vector3(x,0,0),Vector3(.192,.18,.77),BLUE,Kit.PAINT)
	m.taper(Vector3.ZERO,1.24,.036,.026,GOLD,Kit.METAL)
	for j in 7:
		var a := Vector3(.03,.29+.125*j,.1*sin(j*.46))
		var b := Vector3(.03,.415+.125*j,.1*sin((j+1)*.46))
		m.face(a,b,b+Vector3.RIGHT*(.52-j*.07),a+Vector3.RIGHT*(.59-j*.07),RED if j%2 else PAPER,Kit.CLOTH)
		m.face(a,a+Vector3.RIGHT*(.59-j*.07),b+Vector3.RIGHT*(.52-j*.07),b,PAPER,Kit.CLOTH)
	m.taper(Vector3(-.37,.12,.08),.269,.15,.112,INK,Kit.METAL,12)
	raft = mesh(m,"AdmiralsWashtub")
	for s in [-1.,1.]:
		var at := Vector3(s*.79,.743,-1.)
		target("port" if s<0 else "starboard",at,.25)
		lamp(at,.08,RED if s<0 else BLUE)
		m = Kit.new()
		m.box(Vector3(0,0,.5),Vector3(.019,.019,1.),GOLD,Kit.CLOTH)
		lines.append(mesh(m,"Tow",at))
	if notes.result("09")=="drift": slip(Vector3(1.19,.69,-.7))
	m = Kit.new()
	signboard(m,Vector3.ZERO,"КУБОК МЫСА",1.27)
	medal = mesh(m,"Cup")
	admiral = actor(Vector3(-2.38,0,-1.17),INK,"Office")

func display():
	ripple()
	# Hand position changes the effective lever. Counter-tension produces
	# a damped roll; step 3/4 remembers which drum was wound first.
	var s := -1. if step in [1,3] else 1.
	var pull := clampf(1.+feet.x*s*.19,.73,1.25)
	var t := smoothstep(0.,.54,age)
	heel = s*pull*(.28+.086*sin(age*5.)*exp(-age))*t if step else .063*sin(now*2.)
	var x := s*.74*pull*t if step else 0.
	if step>=3:
		heel = s*.28*cos(age*5.)*exp(-age*2.1)
		x = s*.74*(1.-smoothstep(0.,.83,age))
	level = step>=3 and age>.72 and absf(heel)<.065
	var afloat := outcome=="afloat"
	var u := settle(1.55)
	var at := Vector3(x,.623+.024*sin(now*2.),.84-.54*(1. if step>=3 else t if step else 0.))
	var berth := Vector3(2.21,at.y,.84) if afloat else Vector3(0,.811,-.82)
	raft.position = at.lerp(berth,u)
	if not afloat: raft.position.y+=sin(u*PI)*.22
	raft.rotation.z = heel*(1.-u)
	aftermath(medal,Vector3(0,.921,-1.19))
	medal.visible = outcome=="memorial"
	if afloat: trace = raft
	for i in 2:
		var line = lines[i]
		var end: Vector3 = raft.position+raft.basis*Vector3(-.5+i,.08,-.355)
		line.look_at(end,Vector3.UP,true)
		line.scale.z = end.distance_to(line.position)
		line.visible = u<.995
	perform(admiral,admiral.position,raft.position,&"hail" if afloat else &"survey")

func hint(part: String) -> String:
	if outcome!="": return ""
	if not step: return "Потянуть "+("красный" if part=="port" else "синий")+" конец"
	if step>=3: return "На постамент" if part=="port" else "Отвести к дальнему борту"
	return "Уравновесить вторым концом"

func use(part: String):
	var side := 1 if part=="port" else 2
	if not step: move(side,"Адмирал придержал ведро. «Захлёстывает! Другой конец!»")
	elif step>=3:
		if not level: say("Парус ещё качается.")
		elif side==1: decide(0,"Приз зрительских симпатий. Таз водружён на почётное место.")
		else: decide(1,"Плот дошёл до восточной стенки. Адмирал салютует.")
	elif side==step or age<.54: say("Этот трос натянут. Дайте плоту повернуться.")
	else: move(step+2,"Мачта выпрямилась. Красный трос тянет к настилу, синий ведёт вдоль берега.")

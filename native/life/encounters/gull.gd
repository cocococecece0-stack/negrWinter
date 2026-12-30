extends "res://native/life/encounters/basin.gd"
var bird
var wings := []
var hostess
var porter
var ring
var landed := false
var noticed := false

func build():
	answers = ["return","alibi"]
	pond()
	hostess = actor(Vector3(2.31,0,-1.),RED,"Office")
	porter = actor(Vector3(-2.3,0,-1.),BLUE)
	var m := Kit.new()
	# Breast, nape and forked tail, swept along +X.
	m.beam(Vector3(-.19,0,0),Vector3(.16,.025,0),.095,.134,PAPER,Kit.CLOTH)
	m.taper(Vector3(.12,.015,0),.121,.079,.044,PAPER,Kit.CLOTH)
	m.beam(Vector3(.15,.085,0),Vector3(.269,.06,0),.028,.026,HOT)
	for s in [-1.,1.]:
		m.box(Vector3(.153,.102,.051*s),Vector3(.016,.017,.017),INK)
		m.beam(Vector3(-.134,0,0),Vector3(-.3,.036,.06*s),.017,.073,PAPER,Kit.CLOTH)
	bird = mesh(m,"Gull")
	for s in [-1.,1.]:
		m = Kit.new()
		for i in 8:
			var a := Vector3(i*.023-.071,0,0)
			var b := Vector3(.144-i*.012,.084,s*.335)
			m.beam(a,b,.04,.018,PAPER,Kit.CLOTH)
			m.beam(b,b+Vector3(-.22,.037,s*(.082+.026*i)),.033,.015,INK if i>4 else PAPER,Kit.CLOTH)
		var wing := mesh(m,"Primaries")
		wing.reparent(bird,false)
		wings.append(wing)
	m = Kit.new()
	wheel(m,Vector3.ZERO,.08,HOT,.019)
	m.box(Vector3(.088,0,0),Vector3(.075,.037,.065),GOLD,Kit.LIGHT)
	ring = mesh(m,"CafeNapkinRing")
	ring.rotation.x = PI*.5
	target("ring",Vector3.ZERO,.31,4.18)
	target("owner",hostess.position+Vector3.UP*1.24,.43)
	target("porter",porter.position+Vector3.UP*1.24,.43)

func display():
	ripple()
	var t := cycle(10.)
	var u := smoothstep(.05,.41,t)-smoothstep(.58,.95,t)
	var x := lerpf(-2.24,2.24,u)
	var h := 4.*u*(1.-u)
	landed = t>=.41 and t<=.58
	if step or outcome!="":
		h = 0.
		x = 1.08 if outcome!="alibi" else -1.08
	bird.position = Vector3(x,.81+h*1.55,-.86)
	# Keep the beak over one spot for the whole perch. Turning halfway
	# through the pause used to move the focus out from under a held tap.
	bird.rotation.y = PI*(smoothstep(.581,.665,t)-smoothstep(.951,.998,t)) if not step else 0.
	for i in 2: wings[i].rotation.x = (i*2.-1.)*(.12 if h<.05 else .74*sin(now*13.))
	var at: Vector3 = bird.position+bird.basis*Vector3(.24,-.017,0)
	if outcome=="return": at = hostess.position+Vector3(0,1.22,-.18)
	if outcome=="alibi": at = Vector3(-1.32,.95,-1.06)
	ring.position = at
	targets.ring[0] = at
	trace = ring
	noticed = watched("ring",landed and feet.x>.53,.35)
	perform(hostess,hostess.position,bird.position,&"hail" if landed or outcome=="return" else &"survey")
	perform(porter,porter.position,feet,&"hail" if outcome=="alibi" else &"demur")
	if not step and landed and outcome=="": chime(at,946.,"Хозяйка поднимает руку. «Моё кольцо для салфеток!»",int(now/10.))

func hint(part: String) -> String:
	if outcome!="": return ""
	if step: return "Оправдать носильщика" if part=="porter" else "Вернуть хозяйке"
	return "Разглядеть клеймо" if noticed else "Проследить блеск до поднятой руки"

func use(part: String):
	if not step:
		if noticed: move(1,"Клеймо кафе. Носильщик ни при чём. Хозяйка в красном всё ещё сердится.")
		else: say("Чайка садится на обоих концах. Кто узнал кольцо?")
	elif part=="owner": decide(0,"Кольцо снова у хозяйки. Чайку оставили завтракать.")
	elif part=="porter": decide(1,"Птица сама стащила кольцо с кнехта. Носильщик машет вам с причала.")
	else: say("Поговорить с кем-то из двоих.")

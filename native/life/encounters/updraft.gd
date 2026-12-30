extends "res://native/life/encounters/stage.gd"
var streaks := []
var shadow
var mirror
var aligned := false
var source
var print_marks := []

func build():
	answers = ["stop","fade"]
	for j in 4:
		var m := Kit.new()
		for i in 11:
			var a := Vector3(sin(i*3.3+j*1.4)*1.82,0,cos(i*1.6+j)*.643)
			m.beam(a,a+Vector3(.015,.132,0),.012,.012,BLUE,Kit.LIGHT)
		streaks.append(mesh(m,"ReverseRain"))
	var m := Kit.new()
	m.box(Vector3.ZERO,Vector3(2.81,.01,.48),INK,Kit.STONE)
	shadow = mesh(m,"Shadow")
	for i in 5:
		m = Kit.new()
		m.box(Vector3.ZERO,Vector3(.242,.014,.098),PAPER,Kit.STONE)
		var at := Vector3(i*.875-1.75,.045,-.84+.099*(i%2))
		print_marks.append(mesh(m,"DrySole",at))
	m = Kit.new()
	m.box(Vector3.ZERO,Vector3(.69,.74,.054),BLUE,Kit.GLASS)
	for s in [-1.,1.]: m.box(Vector3(.34*s,0,0),Vector3(.045,.82,.091),GOLD,Kit.METAL)
	m.box(Vector3(0,-.57,.04),Vector3(.074,1.12,.077),OAK,Kit.ASH)
	mirror = mesh(m,"WeatherGlass",Vector3(1.75,1.09,.32))
	source = lamp(Vector3(-1.75,.14,.21),.118,BLUE)
	target("source",source.position,.28)
	target("mirror",mirror.position,.37)
	target("foot",Vector3(0,.05,-.83),.283)

func display():
	var direction := -1. if step==1 or outcome=="fade" else 1.
	for j in 4:
		streaks[j].visible = outcome==""
		streaks[j].position.y = .07+3.23*cycle(1.67,j*.418)*direction+(3.23 if direction<0 else 0.)
	shadow.position = Vector3(direction*.45,.032,-.16)
	shadow.rotation.y = .19*direction
	mirror.rotation.x = -1.39 if outcome=="stop" else 0.
	source.visible = outcome!="stop"
	glow(mirror.position,.0 if not source.visible else .69,BLUE)
	for i in 5:
		print_marks[i].visible = outcome!="stop" or i==0
		print_marks[i].rotation.y = .22*direction
	aligned = watched("mirror",feet.x>1.13 and feet.z<-.35,.86)
	trace = mirror if outcome=="stop" else print_marks.back()

func hint(part: String) -> String:
	if outcome!="": return ""
	if not step: return "У левой капли · перевернуть тень"
	if step==1: return "По сухим следам вправо · смотреть в стекло"
	return "Опрокинуть стекло" if part=="mirror" else "Выждать на среднем следе"

func use(part: String):
	if not step and part=="source": move(1,"Капли падают, тень ушла влево. Идите против тени к стеклу.")
	elif step==1 and aligned: move(2,"Дождь снова взлетел. Накрыть ключ стеклом или дать кругу замкнуться.")
	elif step==2 and part=="mirror": decide(0,"Стекло легло лицом вниз. Остался один сухой след.")
	elif step==2 and part=="foot" and absf(feet.x)<.54 and age>2.2: decide(1,"Последняя капля растаяла. Пять сухих следов возвращаются под арку.")
	else: say("Слева свет, справа зеркало. В середине нужно постоять спокойно.")

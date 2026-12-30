extends "res://native/life/encounters/stage.gd"
## The memorial cord is mechanically separate from the campaign bell switch.
var writing
var note
var cord
var ringer
var still := false
var peal := -100.

func build():
	answers = ["peal","farewell"]
	var m := Kit.new()
	m.box(Vector3(0,.68,.06),Vector3(1.26,1.36,.367),INK,Kit.STONE)
	m.box(Vector3(0,1.385,.06),Vector3(1.37,.072,.44),GOLD,Kit.METAL)
	signboard(m,Vector3(0,1.19,-.143),"ИМЕНА")
	m.beam(Vector3(2.1,1.42,-1.7),Vector3(3.38,8.1,-5.),.036,.036,GOLD,Kit.CLOTH)
	mesh(m,"WetLedger")
	block(Vector3(0,.688,.06),Vector3(1.25,1.376,.365))
	m = Kit.new()
	plaque(m,"ЭЛИЯ",Vector3(0,.889,-.139),.74,.17)
	writing = mesh(m,"Name")
	note = slip(Vector3(-.88,.036,-.41),BLUE)
	if notes.result("25")=="deliver": slip(Vector3(.31,1.432,.061))
	m = Kit.new()
	m.taper(Vector3.DOWN*.37,.412,.112,.071,HOT,Kit.METAL,14)
	wheel(m,Vector3.DOWN*.347,.12,GOLD,.034)
	cord = mesh(m,"Cord",Vector3(2.1,1.42,-1.7))
	target("name",Vector3(0,.884,-.15),.332)
	target("bell",cord.position+Vector3.DOWN*.228,.281)
	target("letter",note.position,.238)
	ringer = actor(Vector3(-1.32,0,.09),INK,"Guild")

func display():
	still = watched("name",life.player.velocity.length()<.11,1.19)
	writing.visible = (not step and outcome=="") or outcome=="peal"
	if outcome=="farewell":
		note.position = Vector3(0,1.432,0)
		trace = note
	else: trace = writing
	var dt := now-peal
	cord.rotation.z = .58*exp(-dt)*sin(10.*dt) if dt>=0. and dt<4. else 0.
	glow(Vector3(0,1.46,-.69),1.7 if outcome=="peal" else .49)
	perform(ringer,ringer.position,feet,&"demur" if outcome=="farewell" else &"wait")

func hint(part: String) -> String:
	if outcome!="": return ""
	if not seen: return "Откат · вспомнить имя" if step else "Тихо читать мокрый камень"
	return "Потянуть малый шнур" if part=="bell" else "Оставить прощальное письмо"

func use(part: String):
	if not seen:
		if step and not notes.can_undo(id): move(0,"Влага проступила вновь. Прочтите имя.")
		elif not step and still: move(1,"Капли стёрли имя. Верните последнюю секунду Откатом.")
		else: say("Если постоять тихо, можно прочесть имя до дождя.")
	elif part=="bell":
		decide(0,"Малый звон прозвучал один раз. Элия осталась на камне.")
		if outcome=="peal":
			peal = now
			chime(cord.position,218.,"Один низкий удар",int(now))
	elif part=="letter": decide(1,"Звонарь поклонился. На месте имени он оставил сложенное письмо.")
	else: say("Письмо у ног. Шнур у колокола.")

func witness(old: int) -> int: return int(old==1)
func undone(_old: int): say("Элия. Теперь вы оба помните. Шнур справа, письмо у камня.")

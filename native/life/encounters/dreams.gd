extends "res://native/life/encounters/stage.gd"
var seller
var lantern
var vials := []
var seal
var reveal := false
var swapped := false

func build():
	answers = ["expose","keepsake"]
	seller = actor(Vector3(-.566,0,0),Color("733427"),"Guild")
	var m := Kit.new()
	m.box(Vector3(.116,.905,0),Vector3(.59,.11,1.93),OAK,Kit.ASH)
	for s in [-1.,1.]:
		m.box(Vector3(.116,.431,s*.855),Vector3(.46,.862,.076),GOLD,Kit.METAL)
	mesh(m,"Auction")
	block(Vector3(.116,.472,0),Vector3(.574,.954,1.92))
	lantern = lamp(Vector3(.166,1.225,-.737),.122)
	target("lamp",lantern.position,.206)
	for i in 2:
		m = Kit.new()
		var c := BLUE if i else Color("b46d39")
		m.taper(Vector3.ZERO,.18,.069,.11,c,Kit.GLASS,16)
		m.taper(Vector3.UP*.18,.09,.11,.049,c,Kit.GLASS,16)
		m.taper(Vector3.UP*.27,.091,.046,.048,GOLD,Kit.METAL,12)
		m.taper(Vector3.UP*.36,.052,.04,.047,OAK,Kit.ASH)
		# Both have the same blue wax, only one has a second brass collar.
		wheel(m,Vector3.UP*.12,.101,BLUE,.021)
		if not i: wheel(m,Vector3.UP*.184,.116,GOLD,.026)
		vials.append(mesh(m,"Dream"))
		target("left" if not i else "right",Vector3.ZERO,.17)
	seal = slip(Vector3(.269,.973,.68),RED)

func display():
	var t := smoothstep(.32,1.35,age) if step else 0.
	swapped = t>=.99
	var exposed := outcome=="expose"
	if exposed: t = 0.
	for i in 2:
		var s := 1. if i else -1.
		var at := Vector3(.137+.115*sin(t*PI)*s,.967+.41*sin(t*PI)*i,.155+s*.244*cos(t*PI))
		vials[i].position = at
		targets["left" if not i else "right"][0] = at+Vector3.UP*.159
	if outcome=="keepsake":
		vials[1].visible = false
		vials[0].position = Vector3(.14,.974,.68)
	seal.visible = exposed
	trace = seal if exposed else vials[0]
	reveal = watched("lamp",feet.z<-.68 and feet.x>.6,.51)
	glow(lantern.position+Vector3.UP*.154,1.56 if step or reveal else .28)
	perform(seller,seller.position,feet,&"demur" if exposed else (&"adjust" if step else &"survey"))
	if step and age<.64: chime(lantern.position,806.,"Два стеклянных щелчка. Синяя печать на обеих.",int(now-age))

func hint(part: String) -> String:
	if outcome!="": return ""
	if not step: return "Подсветить склянки сбоку" if reveal else "Посмотреть на лампу с северного края"
	if part=="lamp": return "Откат · сверить ободок"
	return "Оставить настоящий сон" if part=="left" else "Показать подмену"

func use(part: String):
	if not step:
		if reveal: move(1,"«Только сегодня — вчерашние сны». Следите за двойным ободком.")
		else: say("Северный торец. Свет должен пройти сквозь обе склянки.")
	elif not swapped or part=="lamp": say("Латунное колечко только на одной. Можно проследить подмену Откатом.")
	elif part=="right": decide(0,"Продавец раскланялся и положил на стол признание с красной печатью.")
	else: decide(1,"«Помнишь лестницу над морем?» На подушке осталась единственная колба.")

func witness(old: int) -> int: return int(old==1 and swapped)
func undone(_old: int): say("Синяя пломба вернулась, лишний ободок теперь ближе к лампе.")

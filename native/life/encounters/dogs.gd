extends "res://native/life/encounters/stage.gd"
var pack := []
var clips := []
var scarf
var keeper
var bowl
var calm := false
var near_den := false
var fled := -10.

func build():
	answers = ["keeper","den"]
	for breed in ["Husky","ShibaInu","ShibaInu"]:
		var pup = load("res://native/life/encounters/"+breed+".glb").instantiate()
		add_child(pup)
		pup.scale = Vector3.ONE*[.24,.175,.146][pack.size()]
		var player = pup.find_children("*","AnimationPlayer")[0]
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		clips.append(player)
		pack.append(pup)
	var m := Kit.new()
	bench(m,Vector3(3.2,0,.97),1.9)
	for j in 6:
		m.taper(Vector3(2.6+j*.24,.1,1.29),.88,.094,.094,RED,Kit.METAL,12)
	m.box(Vector3(3.2,1.,1.29),Vector3(1.66,.066,.09),GOLD,Kit.METAL)
	mesh(m,"WarmPipes")
	keeper = actor(Vector3(-3,0,.45),Color("527065"),"Winter")
	m = Kit.new()
	m.box(Vector3.ZERO,Vector3(.46,.052,.14),RED,Kit.CLOTH)
	for x in [-.16,.16]:
		m.box(Vector3(x,-.06,0),Vector3(.06,.18,.145),PAPER,Kit.CLOTH)
	scarf = mesh(m,"BestScarf")
	target("scarf",Vector3(0,.43,-.12),.39)
	target("keeper",keeper.position+Vector3.UP*1.21,.47)
	target("nest",Vector3(3.2,.49,.84),.39)
	bowl = lamp(Vector3(3.2,.12,.18),.105)
	if notes.result("02")=="share": slip(Vector3(3.75,.48,.98))

func display():
	var done := outcome!=""
	if not done and not step and feet.length()<3. and life.player.velocity.length()>3.2: fled = now
	var shy := 1.-smoothstep(.6,2.5,now-fled)
	var t := smoothstep(.3,5.,age) if step else 0.
	if done: t = 1.
	near_den = t>.94 and feet.x>1.85
	var procession := step>0 and t<.98 and not done
	for i in 3:
		var dog = pack[i]
		var f := float(i)
		dog.position = Vector3(-f*.71+3.49*t+shy*1.5,0,-.16+f*.28+.36*sin(t*PI*2.+f)*sin(PI*t))
		if outcome=="keeper": dog.position.x = -2.28+f*.66
		dog.rotation.y = PI*.5 if procession or shy>.15 else atan2(feet.x-dog.position.x,feet.z-dog.position.z)
		dog.visible = feet.distance_squared_to(dog.position)<110.
		if dog.visible:
			var anim = clips[i]
			var key := "Walk" if procession or shy>.15 else ("Eating" if i==1 and outcome=="den" else "Idle_2" if i else "Idle")
			if anim.current_animation!=key: anim.play(key)
			anim.seek(fposmod(now+f*.4,anim.current_animation_length),true)
	var a: Vector3 = pack[0].position+pack[0].basis*Vector3(0,.482,.499)
	if outcome=="keeper": a = keeper.position+Vector3(0,1.396,-.15)
	elif outcome=="den": a = Vector3(3.2,.532,.9)
	scarf.position = a
	targets.scarf[0] = a
	calm = watched("scarf",shy==0. and life.player.velocity.length()<.25 and not step,1.)
	bowl.visible = outcome=="den"
	if bowl.visible: greet(bowl.position,"Младший трогает миску лапой. Шафер требует добавки.",597.)
	elif outcome=="keeper": greet(keeper.position,"«Опять свидетель? Шарф, пожалуйста, при себе держи!»",316.)
	trace = scarf
	glow(bowl.position,.67 if bowl.visible else .25)
	perform(keeper,keeper.position,feet,&"hail" if outcome=="keeper" else &"survey")

func hint(part: String) -> String:
	if outcome!="": return ""
	if not step: return "Предложить ладонь" if calm else "Замереть у полосатого шарфа"
	return "Вернуть дворнику" if part=="keeper" else "Идти за шаферами к трубам"

func use(part: String):
	if not step:
		if calm: move(1,"Дворник смеётся. «Жених мой шарф донашивает!» Псы ведут к трубам.")
		else: say("От быстрых шагов псы пятятся. Дайте обнюхать руку.")
	elif part=="keeper": decide(0,"Дворник повязал шарф. Теперь вся свадьба ходит за ним.")
	elif near_den and part=="nest": decide(1,"Шарф подстелили у труб. Младший принёс миску.")
	else: say("Дворник зовёт. У труб освободилось место на скамье.")

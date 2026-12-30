extends "res://native/life/encounters/place.gd"
## The actual scale and till on the front counter of Shop.
const SCALE := Vector3(0,1.467,0)
const TILL := Vector3(1.11,1.43,.09)
var buns := []
var letter
var baker
var open := false
var previous := 0.
var sign_glow

func build():
	answers = ["truth","share"]
	target("scale",SCALE+Vector3.UP*.08,.34)
	target("till",TILL,.3)
	const Maps = preload("res://native/morozov_surface_detail.gd")
	const TRAY = "res://assets/interior_world/tray_"
	var tray = load(TRAY+("mobile" if preload("res://native/morozov_visual_profile.gd").mobile() else "pc")+".glb").instantiate()
	var pastry: Mesh = tray.find_child("Pastry",true,false).mesh
	var finish := ORMMaterial3D.new()
	finish.albedo_texture = Maps.vram_plate(TRAY+"diff.jpg")
	finish.normal_enabled = true
	finish.normal_texture = Maps.vram_plate(TRAY+"nor_gl.jpg",true)
	finish.orm_texture = Maps.vram_plate(TRAY+"arm.jpg")
	finish.ao_enabled = true
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var bounds := pastry.get_aabb()
	for i in 2:
		var roll := MeshInstance3D.new()
		roll.mesh = pastry
		roll.material_override = finish
		add_child(roll)
		roll.scale = Vector3.ONE*.218/bounds.size[bounds.size.max_axis_index()]
		roll.rotation.y = i*PI
		roll.position = SCALE+Vector3((i-.5)*.244,0,0)-roll.basis*Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
		buns.append(roll)
	tray.free()
	letter = slip(Vector3(1.11,1.02,.32))
	var m := Kit.new()
	m.box(Vector3.ZERO,Vector3(.61,.24,.036),INK,Kit.METAL)
	m.lettering("03:40",Vector3(0,0,.021),.48,.138,HOT,Kit.LIGHT)
	mesh(m,"NightShift",Vector3(1.02,1.8,2.562))
	sign_glow = lamp(Vector3(1.4,1.8,2.59))
	light.position = Vector3(.35,1.86,.12)

func display():
	# Noon at the beginning of the three 240 s coastal phases. A started
	# conversation is never timed out, even if the player leaves for days.
	open = step>0 or fposmod(now-470.,720.)<80. or outcome=="share"
	if outcome=="truth": open = false
	light.light_energy = 1.48 if open else 0.
	sign_glow.visible = open
	letter.visible = not open or step>0
	for i in 2: buns[i].visible = open and (i==0 or step==0 or outcome=="share")
	if open and not is_instance_valid(baker):
		baker = preload("res://native/aurelia_walker.gd").new()
		add_child(baker)
		baker.setup(Color("78513e"),6,"Winter")
		baker.position = Vector3(.2,.026,-1.08)
		baker.rotation.y = PI
	if not open and is_instance_valid(baker):
		baker.free()
		baker = null
	if open:
		baker.life_action = &"adjust" if step==0 and outcome=="" else &"hail"
		if now>previous: baker.pose(0.,0.)
	previous = now

func hint(part: String) -> String:
	if not outcome.is_empty(): return "Прочитать записку" if not open else "Зайти на огонёк"
	if not open: return "Узнать время выпечки"
	if step==0: return "Снять тёплый хлеб с весов" if part=="scale" else "Узнать о пекаре"
	return "Разделить хлеб молча" if part=="scale" else "Рассказать о сыне"

func use(part: String):
	if outcome=="truth": say("«Уехала встречать Лёшу. Ключ у соседей».")
	elif outcome=="share": say("«Оставила ещё одну булку. Вдруг ночью кто зайдёт».")
	elif not open:
		var minute := int(fposmod(now*2.+720.,1440.))
		say("Сейчас %02d:%02d. «Пеку с 03:40 до 06:20. Дождитесь света»."%[minute/60,minute%60])
	elif step==0 and part=="till": say("«Поможете? Снимите хлеб с весов. Осторожно, горячий».")
	elif step==0: move(1,"«Вы с рейса? Лёша там был?» У кассы — его письмо. Можно просто разломить хлеб.",1)
	elif part=="till": decide(0,"«Он жив? Остался на станции?.. Я сама за ним поеду». На кассе остаётся записка.")
	else: decide(1,"Хлеб хрустит на двоих. «Оставлю свет. Пусть видят, что здесь ждут».")

func undone(_old: int):
	say("Обе булки снова на весах. Имя Лёши вы помните.")

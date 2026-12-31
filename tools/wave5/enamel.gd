extends "res://tools/animation_v2/entry.gd"
## A disposable production scene; locks the material contract to all live donors.
const Fleet=preload("res://native/transport/garage/catalog.gd")
var fails:=0
func verify(ok:bool,label:String):
	if not ok:
		fails+=1
		printerr("FAILED ",label)
func run():
	if not args.has("--disposable") or FileAccess.file_exists("user://tide.cfg"):
		quit(2)
		return
	change_scene_to_file("res://native/main.tscn")
	await ticks(6)
	var g=current_scene
	g.ui.toggle("")
	g.set_physics_process(false)
	var car=g.car
	for i in Fleet.Fleet.size():
		Fleet.mount(car,i)
		car.pick_up()
		var key:String=car.spec.key
		var unit=car.coach
		var coat:ShaderMaterial=unit.body_finish
		var orig:=Color(Fleet.Paint[i])
		verify(coat.get_shader_parameter("enamel").is_equal_approx(orig),key+" paint")
		verify(coat.get_shader_parameter("axles")==Vector2(car.spec.front,car.spec.rear),key+" wheel centres")
		for side in ["L","R"]:
			verify(unit.find_child("Leaf"+side,true,false).material_override==coat,key+" articulated door "+side)
		verify(unit.live.get_node("Coach").material_override==coat,key+" body")
		verify(unit.live.get_node("Trim").material_override!=coat and unit.live.get_node("Panes").material_override!=coat,key+" no grime on glass/trim")
		if key=="courier":
			for s in ["L","R"]:
				verify(unit.find_child("GateCoach"+s,true,false).material_override==coat,"moving cargo door "+s)
		var state:=Vector2(.32+i*.05,.81-i*.04)
		car.registry.current.dirt=state.x
		car.registry.current.salt=state.y
		car.registry.finish(car)
		verify(coat.get_shader_parameter("residue").is_equal_approx(state),key+" driving residue")
		car.step(1./60.,Vector3.ZERO,false,false,true)
		verify(coat.get_shader_parameter("rain")==1.,key+" parked rain")
		var data:Dictionary=car.checkpoint()
		verify(car.workshop("wash") and coat.get_shader_parameter("residue")==Vector2.ZERO,key+" clear both")
		car.restore(data)
		verify(unit.body_finish.get_shader_parameter("residue").is_equal_approx(state),key+" restore after wash")
		unit.set_far(true)
		verify(unit.live.get_node("Coach").material_override==coat,key+" far")
		unit.set_far(false)
		verify(unit.live.get_node("Coach").material_override==coat,key+" near")
		car.step(1./60.,Vector3.ZERO,false,false,false)
		verify(coat.get_shader_parameter("rain")==0.,key+" dry again")
		print("FINISH ",key)
	g.queue_free()
	await ticks(5)
	print("ENAMEL fleet=",Fleet.Fleet.size()," failures=",fails)
	quit(1 if fails else 0)

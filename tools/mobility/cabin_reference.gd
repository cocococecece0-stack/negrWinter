extends SceneTree
## Existing driveway, original entry key, actual steering, camera and registry.
## A disposable save only. This does not replace the full fleet/geometric QA.
var failures:=0
func _initialize():call_deferred("run")
func need(ok:bool,label:String):
	if not ok:
		failures+=1
		printerr("FAIL ",label)
func run():
	if not OS.get_cmdline_user_args().has("--disposable") or FileAccess.file_exists("user://tide.cfg"):
		quit(2)
		return
	var g=load("res://native/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.toggle("")
	g.music.stop()
	var c=g.car
	for key in ["saloon","pacific"]:
		c.Catalog.mount(c,c.Catalog.lookup(key))
		g.hero.position=c.to_global(Vector3(-2.35,0,c.spec.seat.z-.064))
		var previous:float=g.cam.fov
		g.command(KEY_E)
		for i in 72:g.move(1./60.)
		need(c.occupied and not c.swinging,key+" entered")
		if not c.cockpit:g.command(KEY_C)
		g.day=false
		g.weather=2
		g.atmosphere()
		for i in 80:g.drive(1./60.,Vector3.ZERO,true,false)
		var unit=c.coach
		var mat:ShaderMaterial=unit.cockpit_finish
		need(mat!=null and unit.live.get_node("Trim").material_override==mat,key+" trim material")
		need(c.column.get_node("Steer").material_override==mat,key+" textured wheel")
		need(unit.cabin.cup and unit.cabin.steam.emitting,key+" actual coffee in cold wet cabin")
		need(unit.film>.99 and absf(unit.screen.get_shader_parameter("phase")-c.sweep)<.001,key+" original mask follows moving blade")
		need(is_equal_approx(g.cam.fov,62. if key=="saloon" else 60.),key+" cockpit lens")
		need(g.cam.position.distance_to(c.to_global(c.spec.eye))<.002,key+" unchanged eye")
		for i in 36:g.drive(1./60.,Vector3.FORWARD,false,false)
		need(roundi(mat.get_shader_parameter("kmh"))==roundi(absf(c.velocity)*3.6) and c.velocity>0.,key+" live gauge input")
		c.registry.current.fuel=.375
		unit.sync(1./60.)
		need(is_equal_approx(mat.get_shader_parameter("fuel"),.375),key+" live fuel, not staged needle")
		g.command(KEY_C)
		for i in 4:g.drive(1./60.,Vector3.ZERO,true,false)
		need(not c.cockpit and is_equal_approx(g.cam.fov,previous),key+" lens restored on chase view")
		for i in 110:g.drive(1./60.,Vector3.ZERO,true,false)
		g.command(KEY_E)
		for i in 70:g.move(1./60.)
		need(not c.occupied and not c.swinging and g.hero.visible,key+" safe exit")
		unit.set_far(true)
		need(not mat.get_shader_parameter("close_detail") and mat.get_shader_parameter("liner_diff")==null,key+" far texture release")
		unit.set_far(false)
		need(mat.get_shader_parameter("close_detail") and mat.get_shader_parameter("liner_diff")!=null,key+" near restore")
		print("COCKPIT_REF ",key," eye=",c.spec.eye," profile=",mat.get_shader_parameter("profile")," fov=",unit.cabin.fov_for(key))
	g.free()
	await process_frame
	print("COCKPIT_REF_RESULT failures=",failures)
	quit(1 if failures else 0)

extends "res://tools/rendering_v4/fronts.gd"
## The old fronts launcher assumes a synchronous KEY_8 handoff after seven
## frames. Reuse its actual gameplay checks after BootShell has handed off.
func ready_when(test:Callable):
	for frame in 1200:
		if test.call():return
		OS.delay_msec(1)
		await process_frame
	assert(false,"BootShell handoff")

func _run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-rv4-") and "--disposable" in args and "--title-menu" in args)
	Engine.physics_ticks_per_second=int(arg("hz","30"))
	root.disable_3d=DisplayServer.get_name()=="headless"
	assert(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))==OK)
	await ready_when(func():return current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.MENU)
	var title=current_scene.front
	assert(title.active_record.state=="empty")
	title.choose("new")
	title.choose("confirm")
	await ready_when(func():return current_scene and current_scene.scene_file_path=="res://native/main.tscn" and current_scene.ready_to_play and current_scene.ui.menu=="")
	current_scene.command(KEY_M)
	assert(current_scene.ui.menu=="map")
	current_scene.command(KEY_8)
	await ready_when(func():return current_scene and current_scene.has_node("Mission") and is_instance_valid(current_scene.player))
	await wait(14)
	game=current_scene
	director=game.get_node("RenderV4")
	game.world.transient=true
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.get_node("MissionHUD").explore()
	city=game.districts
	city.signals=255
	game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	print("WX_BOOT ",game.scene_file_path," ",Engine.physics_ticks_per_second)
	if arg("point") in ["","door"]:await door()
	if arg("point") in ["","storm"]:await storm()
	if arg("point") in ["","cabin"]:await cabin()
	if arg("point") in ["","field"]:await field_contract()
	assert(passed==(4 if arg("point")=="" else 1))
	var ref:WeakRef=weakref(director.precipitation)
	unload_current_scene()
	await wait(12)
	assert(not ref.get_ref())
	print("WX_CONTRACT_PASS ",passed)
	quit()

func field_contract():
	assert(city.travel(0))
	var player=game.player
	player.position=Vector3(3.8,1.,-4.3)
	player.rotation=Vector3(0.,-PI*.5,0.)
	director.present(15.,"storm",true)
	await elapse(2.)
	var field=director.precipitation
	var fx=director.fx
	var spray=director.climate.spray
	var optics:Camera3D=director.view()
	assert(not field.ceiling and field.visible)
	var n:int=field.multimesh.visible_instance_count
	var air:Vector4=director.light.mix_state.air
	var grade:int=Options.values.quality
	Options.values.quality=2
	await wait(3)
	var fast:int=field.multimesh.visible_instance_count
	assert(fast<n and director.light.mix_state.air==air)
	Options.values.quality=grade
	await wait(3)
	assert(field.multimesh.visible_instance_count==n)
	var counted:int=fx.emitted
	var hits:int=spray.impacts
	await elapse(1.)
	assert(fx.emitted>counted and spray.impacts>hits and spray.last_impact.is_finite())
	print("WX_BUDGET high=",n," fast=",fast," air=",air," accepted=",fx.emitted-counted," hits=",spray.impacts-hits)
	director.hold_rain(2.)
	await elapse(.3)
	assert(field.suspended and fx.hold)
	var at:Vector3=field.drops
	var phase:float=field.turbulence
	var drops:=0
	var old:PackedVector3Array=fx.positions.duplicate()
	var before:int=spray.impacts
	await elapse(.47)
	assert(field.drops==at and field.turbulence==phase and spray.impacts==before)
	for j in fx.limit:
		var q:Vector4=fx.particles[j]
		if q.y==7. and q.w>0.:
			drops+=1
			assert(q.z<=.0141 and old[j].distance_to(fx.positions[j])<.001)
	assert(drops>0)
	director.hold_rain(0.)
	await elapse(1.4)
	assert(not field.suspended and not fx.hold and field.bearing.y<0.)
	director.present(15.,"clear",true)
	await elapse(2.)
	assert(not field.visible and not field.is_physics_processing() and field.multimesh.visible_instance_count==0)
	for q in fx.particles:assert(not (q.y in [5.,6.,7.,8.] and q.w>0.))
	assert(director.view()==optics)
	print("WX_FREEZE ",drops," beads, stable phase; clear released")
	passed+=1

extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const HUB := Vector3(12000,0,0)
const OUTPUT := "/tmp/xinhai-final"
var take := "irrigation"
var demo
var city
var cam: Camera3D
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take=arg.trim_prefix("--take=")
	call_deferred("_run")
func _run():
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	demo=Demo.instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	await process_frame
	city=demo.districts
	city.signals=255
	demo.world.progress["aurelia_stage"]=3
	demo.world.progress["aurelia_ending"]="send"
	demo.world.progress["xinhai_canal"]=3
	demo.world.progress["xinhai_grid"]=3
	assert(city.travel(9))
	var idx := 0 if take=="irrigation" else 1
	var yard=city.line.yards[idx]
	var origin: Vector3=yard.global_position
	var player=demo.player
	player.set_physics_process(false)
	player.global_position=origin+Vector3(24,1,0)
	city.stream(player.global_position)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=72.
	cam.far=380.
	cam.make_current()
	for i in 6:
		await process_frame
		await RenderingServer.frame_post_draw
	assert(not yard.running and yard.workers.size()==2)
	assert(yard.near(yard.to_local(player.global_position)))
	var start_x: float=yard.machine.position.x
	var worker_start: Vector3=yard.workers[0].position
	var moved := false
	var worker_moved := false
	for f in 120:
		var t := float(f)/119.
		cam.global_position=origin+Vector3(lerpf(18.,22.,t),lerpf(4.,5.3,t),lerpf(-11.,-8.,t))
		cam.look_at(origin+Vector3(31.,2.8,0.))
		if f==12:
			assert(player.interact_aimed())
			assert(yard.running)
		if f==101:
			assert(player.interact_aimed())
			assert(not yard.running)
		if f==109:
			assert(player.interact_aimed())
			assert(yard.running)
		if absf(yard.machine.position.x-start_x)>.5: moved=true
		if yard.workers[0].position.distance_to(worker_start)>.5: worker_moved=true
		if f%15==0: print("YARD ",take," frame=",f," running=",yard.running," machine=",yard.machine.position.x," worker=",yard.workers[0].position)
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUTPUT+"/%04d.png"%f)!=OK:
			quit(1)
			return
	assert(moved and worker_moved and yard.running)
	assert((city.line.machines & yard.bit)!=0)
	print("XINHAI FINAL CAPTURE PASS ",take," active=",yard.running," moved=",moved," worker=",worker_moved)
	quit(0)

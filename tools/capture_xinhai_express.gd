extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const HUB := Vector3(12000,0,0)
const OUTPUT := "/tmp/xinhai-express"
const FRAMES := 165
var demo
var city
var line
var camera: Camera3D
var take := "express"
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take=arg.trim_prefix("--take=")
	call_deferred("_run")
func settle(n: int):
	for i in n:
		await process_frame
		await RenderingServer.frame_post_draw
func pose(pos: Vector3, target: Vector3):
	camera.global_position=pos
	camera.look_at(target)
func player_at(pos: Vector3):
	demo.player.global_position=pos
	demo.player.velocity=Vector3.ZERO
	city.stream(pos)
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
	if take=="signal": demo.world.progress["xinhai_grid"]=3
	assert(city.travel(9))
	assert(city.xinhai)
	line=city.line
	assert(is_instance_valid(line))
	demo.player.set_physics_process(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	camera=Camera3D.new()
	root.add_child(camera)
	camera.fov=73.
	camera.far=480.
	camera.make_current()
	var z := float(-300 if take=="gardens" else 300)
	var center := HUB+Vector3(-20,0,z)
	if take=="express":
		player_at(HUB+Vector3(4.6,1,32))
		await settle(3)
		assert(demo.player.interact_aimed())
		assert(city.canal.riding and line.destination==0)
	elif take=="signal":
		center=HUB+Vector3(8,0,32)
		player_at(center+Vector3.UP)
		await settle(4)
	else:
		player_at(center+Vector3.UP)
		await settle(4)
	var activated := false
	for f in FRAMES:
		var t:=float(f)/float(FRAMES-1)
		if take=="express":
			var cp: Vector3=line.car.global_position
			pose(cp+Vector3(-7.5,3.8,lerpf(10.,8.,t)),cp+Vector3(0,1.2,-.5))
			if f%30==0: print("EXPRESS ",f," z=",cp.z," aboard=",line.aboard," npc=",line.passenger.position)
		elif take=="signal":
			pose(center+Vector3(lerpf(-2.,-.6,t),1.95,lerpf(3.7,2.7,t)),center+Vector3(0,1.55,-1.))
			if f==48:
				assert(demo.player.interact_aimed())
				assert(line.grid==7)
				activated=true
		else:
			if f<75:
				var k:=float(f)/75.
				pose(center+Vector3(lerpf(23.,8.,k),lerpf(9.,4.,k),5.),center+Vector3(-3.,1.5,0))
			else:
				var k:=float(f-75)/90.
				pose(center+Vector3(lerpf(5.,2.8,k),2.2,lerpf(4.,3.,k)),center+Vector3(0,1.55,-1.))
			if f==105:
				assert(demo.player.interact_aimed())
				assert(line.grid==(1 if take=="gardens" else 2))
				activated=true
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUTPUT+"/%04d.png"%f)!=OK:
			quit(1)
			return
	if take=="express":
		assert(line.station==0 and not city.canal.riding)
	else:
		assert(activated)
	print("XINHAI EXPRESS CAPTURE PASS ",take," grid=",line.grid," station=",line.station)
	quit(0)

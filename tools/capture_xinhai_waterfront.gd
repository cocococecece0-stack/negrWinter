extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const OUTPUT := "/tmp/xinhai-frames"
var demo
var city
var camera: Camera3D
var take := "halls"
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take=arg.trim_prefix("--take=")
	call_deferred("_run")
func settle(n: int):
	for i in n:
		await process_frame
		await RenderingServer.frame_post_draw
func shot(name: String, pos: Vector3, target: Vector3):
	camera.global_position=pos
	camera.look_at(target)
	await settle(4)
	if root.get_texture().get_image().save_png(OUTPUT+"/"+name+".png")!=OK:
		push_error("Failed saving "+name)
		quit(2)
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
	demo.world.progress["aurelia_ending"]="rewind"
	assert(city.travel(9))
	assert(city.xinhai)
	demo.player.set_physics_process(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	camera=Camera3D.new()
	root.add_child(camera)
	camera.fov=75.
	camera.far=700.
	camera.make_current()
	var names := ["workshop","lanterns","observatory","turbines"]
	if take=="halls":
		for i in 4:
			city.canal.visit(city,i)
			await settle(4)
			var room=city.canal.port(city)
			assert(room and room.index==i)
			var o: Vector3=room.global_position
			var side: float=room.bank
			demo.player.global_position=o+Vector3(0,1,side*32.6)
			assert(room.nearby(demo.player)==1)
			assert(demo.player.interact_aimed())
			assert(room.powered)
			await settle(12)
			await shot(names[i],o+Vector3(7,2.4,side*29),o+Vector3(0,2.3,side*35))
			print("HALL ",i," powered=",room.powered," walkers=",room.walkers.size())
	else:
		city.canal.visit(city,1)
		await settle(4)
		var room=city.canal.port(city)
		assert(room and room.index==1)
		var o: Vector3=room.global_position
		var side: float=room.bank
		await shot("canal-overview",o+Vector3(18,13,side*22),o+Vector3(-22,2,0))
		await shot("waterfront",o+Vector3(-7,2.5,side*17),o+Vector3(0,2.6,side*35))
		demo.player.global_position=o+Vector3(0,1,side*12)
		assert(room.nearby(demo.player)==0)
		assert(demo.player.interact_aimed())
		assert(city.canal.riding)
		for k in 30: await physics_frame
		await shot("ferry-departure",o+Vector3(8,3.2,side*13),room.boat.global_position+Vector3.UP)
		for k in 100: await physics_frame
		assert(city.canal.riding)
		await shot("ferry-crossing",o+Vector3(7,3.5,side*10),room.boat.global_position+Vector3.UP)
		print("FERRY crossing boat=",room.boat.global_position," passenger=",demo.player.global_position)
	print("XINHAI CAPTURE PASS ",take)
	quit(0)

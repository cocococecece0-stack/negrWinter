extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const HUB := Vector3(16000,0,0)
const OUTPUT := "/tmp/noctis-frames"
var demo
var city
var night
var cam: Camera3D
func _initialize():
	call_deferred("_run")
func shot(name: String,pos: Vector3,target: Vector3):
	cam.global_position=pos
	cam.look_at(target)
	for i in 6:
		await process_frame
		await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(OUTPUT+"/"+name+".png")!=OK:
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
	demo.world.progress["aurelia_ending"]="send"
	demo.world.progress["xinhai_canal"]=3
	demo.world.progress["xinhai_grid"]=7
	assert(city.travel(10))
	night=city.night_city
	assert(is_instance_valid(night))
	var player=demo.player
	player.set_physics_process(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=75.
	cam.far=400.
	cam.make_current()
	var names := ["silence","bell","rift"]
	for i in 3:
		assert(night.court==i and night.progress==i)
		assert(not night.bridges[i].visible)
		var origin := HUB+Vector3.RIGHT*100.*i
		await shot(names[i]+"-court",origin+Vector3(9,7.5,34),origin+Vector3(0,7,4))
		await shot(names[i]+"-gap",origin+Vector3(7,6,4),origin+Vector3(0,1,-19))
		var seal: Vector3=night.SEALS[i]
		player.global_position=origin+seal+Vector3.UP
		assert(player.interact_aimed())
		assert(night.bridges[i].visible and night.bridges[i].collision_layer==1)
		await shot(names[i]+"-bridge",origin+Vector3(6,6,3),origin+Vector3(0,1,-23))
		player.global_position=origin+night.EXIT+Vector3.UP
		assert(player.interact_aimed())
		print("NOCTIS court=",i," bridge=",night.bridges[i].visible," progress=",night.progress)
	assert(night.progress==4)
	print("NOCTIS CAPTURE PASS")
	quit(0)

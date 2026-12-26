extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const OUTPUT := "/tmp/noctis-belfry"
var demo
var city
var night
var tower
var cam: Camera3D
func _initialize():
	call_deferred("_run")
func settle(n: int):
	for i in n:
		await process_frame
		await RenderingServer.frame_post_draw
func shot(name: String, pos: Vector3, target: Vector3):
	cam.global_position=tower.global_position+pos
	cam.look_at(tower.global_position+target)
	await settle(6)
	if root.get_texture().get_image().save_png(OUTPUT+"/"+name+".png")!=OK:
		quit(2)
func at(pos: Vector3):
	demo.player.global_position=tower.global_position+pos+Vector3.UP
	demo.player.velocity=Vector3.ZERO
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
	demo.world.progress["noctis_seals"]=4
	assert(city.travel(10))
	night=city.night_city
	night.visit(1)
	tower=night.tower
	assert(is_instance_valid(tower))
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
	await shot("01-belfry-over-void",Vector3(-36,18,-23),Vector3(0,21,0))
	at(tower.LAND)
	assert(player.interact_aimed() and tower.riding)
	for i in 180: await physics_frame
	assert(tower.lift.position.y>8 and tower.lift.position.y<24)
	await shot("02-lift-shaft",Vector3(5,21,7),Vector3(0,16,0))
	for i in 195: await physics_frame
	assert(tower.high and not tower.riding)
	player.set_physics_process(false)
	at(tower.ARCHIVE)
	await shot("03-archive-before",tower.ARCHIVE+Vector3(5,3,9),tower.ARCHIVE+Vector3(0,5,-2))
	assert(player.interact_aimed() and tower.bits==1)
	for i in 135: await physics_frame
	assert(tower.inversion>.99)
	await shot("04-archive-inverted",tower.ARCHIVE+Vector3(5,3,9),tower.ARCHIVE+Vector3(0,7,-2))
	at(tower.DOME)
	assert(player.interact_aimed())
	assert(player.interact_aimed() and tower.bits==3)
	await shot("05-observatory",tower.DOME+Vector3(5,3,-9),tower.DOME+Vector3(0,6,1))
	at(tower.BELL)
	assert(player.interact_aimed() and tower.bits==7)
	await shot("06-bronze-bell",Vector3(3,36,7),Vector3(9.4,39,0))
	assert(tower.roof_open())
	at(tower.WEST)
	assert(player.interact_aimed())
	assert(player.global_position.y>64)
	await shot("07-crown-skyline",Vector3(0,69,7),Vector3(30,64,-20))
	await shot("08-crown-floating-towers",Vector3(-20,78,-24),Vector3(5,57,12))
	at(tower.ROOF-Vector3(0,0,6))
	assert(player.interact_aimed() and tower.bits==15)
	await shot("09-crown-altar",Vector3(7,69,7),Vector3(0,65,-8))
	print("NOCTIS BELFRY CAPTURE PASS bits=",tower.bits," roof=",tower.roof_open()," inversion=",tower.inversion)
	quit(0)

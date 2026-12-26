extends SceneTree
const Demo=preload("res://native/morozov_destructible_demo.tscn")
const HUB:=Vector3(16000,0,0)
const OUTPUT:="/tmp/noctis-final"
var take:="lanterns"
var demo
var city
var night
var street
var cam: Camera3D
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take=arg.trim_prefix("--take=")
	call_deferred("_run")
func at(pos:Vector3):
	demo.player.global_position=HUB+pos+Vector3.UP
	demo.player.velocity=Vector3.ZERO
	night.update(demo.player)
func pose(pos:Vector3,target:Vector3):
	cam.global_position=HUB+pos
	cam.look_at(HUB+target)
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
	street=night.streets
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
	assert(street.actors.size()==6)
	assert(not street.bridges[0].visible and not street.bridges[1].visible)
	# Activate the actual workshop controls; no geometry is added.
	for i in 3:
		at(Vector3(i*100.,0,88))
		assert(player.interact_aimed())
		assert(street.bits & (1<<i))
	assert(street.bridges[0].visible and street.bridges[1].visible)
	assert(street.bridges[0].collision_layer==1 and street.bridges[1].collision_layer==1)
	var idx := 0 if take=="lanterns" else 1 if take=="clock" else 2
	var center:=Vector3(100.*idx,0,0)
	if take=="lanterns":
		for i in [2,1]:
			at(Vector3(i*100.,0,88))
			assert(player.interact_aimed())
		assert(street.delivery==2 and not street.lanterns.visible)
		at(Vector3(0,0,88))
	else:
		at(center+Vector3(0,0,88))
	# Capture state and geometry from a dedicated camera.
	var machine=street.machines[idx]
	var start:Transform3D=machine.transform
	var start_actor:Vector3=street.actors[2*idx+1].position
	var moved:=false
	var npc_moved:=false
	for f in 120:
		var t:=float(f)/119.
		if take=="lanterns":
			if f<82:
				pose(Vector3(13,5.2,lerpf(68.,70.,t)),Vector3(65,3.5,70))
			else:
				pose(Vector3(4.5,3.1,84),Vector3(0,4.4,94))
			if f==40:
				assert(player.interact_aimed())
				assert(street.delivery==3 and street.lanterns.visible)
		else:
			if f<55:
				pose(center+Vector3(lerpf(14.,5.,t),6.1,66.),center+Vector3(0,3.6,88))
			else:
				pose(center+Vector3(lerpf(4.8,3.5,t),3.,84),center+Vector3(0,4.2,94))
		if not machine.transform.is_equal_approx(start): moved=true
		if street.actors[2*idx+1].position.distance_to(start_actor)>.4: npc_moved=true
		if f%15==0: print("LOWER ",take," frame=",f," bits=",street.bits," delivery=",street.delivery," machine=",machine.position," walker=",street.actors[2*idx+1].position)
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUTPUT+"/%04d.png"%f)!=OK:
			quit(1)
			return
	assert(moved and npc_moved)
	if take=="lanterns":
		assert(street.delivery==3 and street.lanterns.visible)
		print("lantern instances=",street.lanterns.get_child(0).multimesh.instance_count)
	print("NOCTIS LOWER CAPTURE PASS ",take," bits=",street.bits," delivery=",street.delivery," actor_moved=",npc_moved)
	quit(0)

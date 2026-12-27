extends SceneTree
const Demo=preload("res://native/morozov_destructible_demo.tscn")
const OUTPUT:="/tmp/graphics-first"
var take:="morozov"
var demo
var city
var cam:Camera3D
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take=arg.trim_prefix("--take=")
	call_deferred("_run")
func place(p:Vector3,target:Vector3):
	demo.player.global_position=p
	city.stream(p)
	cam.global_position=p
	cam.look_at(target)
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
	demo.world.progress["noctis_streets"]=7
	demo.world.progress["noctis_imprint"]=3
	var id:int={"morozov":0,"aurelia":8,"xinhai":9,"noctis":10}[take]
	assert(city.travel(id))
	demo.player.set_physics_process(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=73.
	cam.far=250.
	cam.make_current()
	var origin:Vector3=city.point(id)
	if take=="morozov":
		demo.get_node("Weather").set_weather(0)
	elif take=="aurelia":
		city.chapter.lighting(true,false)
		city.chapter.set_rain(true,false)
	elif take=="noctis":
		city.night_city.visit(0)
	for f in 90:
		var t:=float(f)/89.
		match take:
			"morozov":
				place(origin+Vector3(lerpf(2.,.4,t),1.35,lerpf(23.,12.,t)),origin+Vector3(-1.4,1.6,-2))
				if f==45: demo.get_node("Weather").set_weather(1)
			"aurelia":
				place(origin+Vector3(8.6,1.45,lerpf(30.,22.,t)),origin+Vector3(0,1.5,-14))
			"xinhai":
				place(origin+Vector3(lerpf(-1.,2.,t),lerpf(3.2,2.5,t),-6.8),origin+Vector3(60,-1.,3))
			"noctis":
				if f<45:
					place(origin+Vector3(4.8,2.1,lerpf(19.,14.,t*2.)),origin+Vector3(1.8,1.5,10.4))
				else:
					place(origin+Vector3(lerpf(4.5,2.5,(t-.5)*2.),2.6,84),origin+Vector3(0,3.4,94))
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUTPUT+"/%04d.png"%f)!=OK:
			quit(1)
			return
	print("GRAPHICS CAPTURE PASS ",take," renderer=",RenderingServer.get_current_rendering_method()," scale=",root.scaling_3d_scale," shadows=",demo.weather_sun.shadow_enabled)
	quit(0)

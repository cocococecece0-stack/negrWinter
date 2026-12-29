extends SceneTree
const Prints = preload("res://native/environment/prints.gd")
const Air = preload("res://native/environment/air_mass.gd")

func _initialize():
	call_deferred("_run")

func _bounded():
	var map := Prints.new()
	var air := Air.new()
	air.step(0,2,.1)
	for i in 64: map.contact(Vector2(.5*i,0),Vector2.RIGHT,1.,i%2==0)
	map.raster(Vector2(31.,0.))
	assert(map.last==32 and map.next==0 and map.stamp[31].x==31.5)
	var st := (Vector2(31.5,0.)-map.origin)/map.GRID
	assert(map.field.get_pixel(int(st.x),int(st.y)).r8==32)
	for n in 10: map.raster(Vector2(31.,0.))
	assert(map.uploads==1)
	map.settle(air,21.)
	assert(map.depths[30]>map.depths[31] and map.depths[31]<.5)
	air.step(0,0,.1)
	for j in 160: air.step(0,0,.5)
	map.settle(air,22.)
	map.raster(Vector2(31.,0.))
	assert(map.field.get_pixel(int(st.x),int(st.y)).r8==0 and map.depths[30]==0.)

func _run():
	_bounded()
	root.disable_3d = true
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	var layer = demo.get_node("Climate").contact
	var audio = demo.get_node("Climate").sound
	assert(audio.samples.size()==31 and audio.beds.size()==3 and audio.spatial.size()==5)
	for clip in audio.samples.values(): assert(clip.get_length()>.05)
	var p = demo.player
	assert(city.travel(0))
	p.position = Vector3(6.,1.,12.)
	p.rotation = Vector3.ZERO
	for i in 26: await physics_frame
	p.touch_move = Vector2.UP
	for i in 67: await physics_frame
	p.touch_move = Vector2.ZERO
	var map: Prints = layer.prints
	print("Player ",p.position," contacts ",layer.impacts," stamps ",map.last," materials ",map.targets.size())
	assert(map.last>=4 and map.last<=10 and map.targets.size()>=3)
	assert(demo.get_node("Climate").spray.totals.y>=4*map.last)
	assert(audio.foot_index==layer.impacts and audio.last_step.begins_with("snow"))
	var heard := false
	for voice in audio.spatial:
		if voice.stream==audio.samples[audio.last_step] and voice.global_position.distance_to(p.global_position)<1.3:
			heard = true
	assert(heard)
	for mat in map.targets: assert(mat.get_shader_parameter("local_press")==map.texture)
	assert(map.soles[0].x*map.soles[1].x < 0.)
	assert(layer.surface_profile(p.position+Vector3.UP*6.)==Vector4.ZERO)
	assert(layer.surface_profile(p.position-Vector3.UP*.9,Vector3.RIGHT)==Vector4.ZERO)
	layer.wheel_contact(p.position-Vector3.UP*.9,Vector2.UP,.8)
	assert(layer.pulse.w>0.)
	assert(map.stamp[map.last-1].w<0.)
	assert(city.travel(9))
	for i in 6: await physics_frame
	assert(map.last==0 and map.targets.is_empty())
	var port = city.canal.port(city)
	p.position = port.global_position+Vector3(0,.81,12.*port.from_side)
	for i in 5: await physics_frame
	assert(port.use(p) and port.aboard)
	var hits: int = layer.impacts
	for i in 145: await physics_frame
	print("Ferry wakes ",layer.wakes.hits)
	assert(demo.get_node("Climate").canopy.blocked)
	assert(layer.wakes.hits>3 and layer.wakes.live and layer.impacts==hits)
	var input: PackedVector4Array = city.canal.water.get_shader_parameter("surface_hits")
	assert(input.size()==4 and input[0].w>0. and input[0].z<2.2)
	for i in 320: await physics_frame
	assert(not layer.wakes.live and not city.canal.riding)
	assert(city.travel(0))
	for i in 6: await physics_frame
	assert(map.last==0 and not layer.wakes.written)
	print("PASS local pressure, deposition, wheel input, real walk and ferry, release and return")
	quit()

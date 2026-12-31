extends SceneTree
## Integration test run only against a throwaway project with connect.patch.
## Renderer-independent invariants. Does not measure the quality of an image.
const SCENE="res://native/morozov_destructible_demo.tscn"
const SOURCE="morozov/north/demo/floor_00/section_00"
var host
var rig
var measured:=0.

func _initialize():
	assert(OS.get_environment("XDG_DATA_HOME").contains("rv4-"))
	Engine.physics_ticks_per_second=30
	root.disable_3d=true
	seed(420753)
	call_deferred("_run")

func frames(n:int):
	for i in n: await process_frame

func start():
	host=load(SCENE).instantiate()
	root.add_child(host)
	rig=host.get_node("RenderV4")
	assert(rig)
	host.mission._set_stage(3)
	host.mission._process(.016)
	host.districts.signals=255
	host.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	await frames(6)

func ramp(hour:float,front:String):
	rig.present(hour,front)
	var exposure:float=host.weather_environment.environment.tonemap_exposure
	if front=="storm": host.districts.line.sky.select(1) # switch between two sampled frames
	var prev:float=rig.light.mix_state.phase
	var peak:=0.
	for j in 61:
		var t:=Time.get_ticks_usec()
		await process_frame
		var value:float=host.weather_environment.environment.tonemap_exposure
		var p:float=rig.light.mix_state.phase
		measured=maxf(measured,absf(exposure-value))
		assert(absf(exposure-value)<.012 and absf(p-prev)<.084)
		exposure=value
		prev=p
		peak=maxf(peak,Time.get_ticks_usec()-t)
	print("FRONT ",front," phase=",prev," exposure=",exposure," max_step_us=",peak)
	assert(rig.light.mix_state.air.distance_to(rig.light.catalog.table[front].air)<.023)

func cabinet():
	var player=host.player
	var original:Vector3=player.position
	player.set_physics_process(false)
	for offset in [Vector3(-5.,1.,14.),Vector3(124.,1.,-13.),Vector3(-5.,1.,14.)]:
		player.position=offset
		await frames(4)
		var bound:=0
		for panel in rig.library.cabinets.values():
			if panel.material_override:
				var material:ShaderMaterial=panel.material_override
				assert(material.shader.resource_path.ends_with("enamel.gdshader"))
				for key in ["paint","patina","relief"]: assert(material.get_shader_parameter(key) is Texture2D)
				bound+=1
		assert((bound>0)==(offset.x<0.))
		print("SWITCHGEAR ",offset," surfaces=",bound)
	player.position=original
	player.set_physics_process(true)
	await frames(3)

func _run():
	await start()
	assert(host.weather_sun.directional_shadow_max_distance<=70.)
	assert(not host.weather_environment.environment.ssao_enabled)
	assert(not host.weather_environment.environment.ssr_enabled)
	assert(rig.quality.ribbon_slots==12)
	var low=host.weather_sun.directional_shadow_max_distance
	host.weather_sun.directional_shadow_max_distance=36.
	await frames(2)
	assert(host.weather_sun.directional_shadow_max_distance==36.)
	host.weather_sun.directional_shadow_max_distance=low
	await cabinet()
	var book=host.world
	var count:int=book.events.size()
	assert(book.damage(SOURCE,17.))
	await frames(6)
	assert(book.rewind_object(SOURCE))
	assert(rig.rewind==1.)
	await frames(3)
	var left:float=rig.rewind
	paused=true
	await frames(18)
	assert(rig.rewind==left)
	paused=false
	await frames(39)
	assert(rig.rewind==0. and rig.fx.active==0)
	book.rewind_sector()
	assert(rig.rewind==1. and count==book.events.size())
	print("OBJECT + PAUSE + SECTOR")
	assert(host.districts.travel(9))
	await frames(16)
	host.districts.line.sky.select(2)
	rig.present(12.,"clear",true)
	await frames(3)
	for j in 6:
		await ramp([14.,16.,17.8,18.4,20.,23.][j],["cloud","rain","storm","snow","fog","clear"][j])
	assert(book.events.size()==count)
	print("MAX EXPOSURE DELTA ",measured)
	for a in 4:
		var sky=rig.light
		var air:Vector4=sky.catalog.table.rain.air
		var prev=sky.solar(0.,a,air,.45,0.)
		for i in range(1,1441):
			var s=sky.solar(i/60.,a,air,.45,0.)
			assert(s.sun.distance_to(prev.sun)<.024 and absf(s.energy-prev.energy)<.044)
			prev=s
		assert(prev.sun.distance_to(sky.solar(0.,a,air,.45,0.).sun)<.0001)
	assert(rig.library.counts.has("water") and rig.library.counts.has("road"))
	var same:=0
	for rec in rig.library.entries.values():
		if not rec.src is ShaderMaterial: continue
		assert(rec.src!=rec.mat and rec.src.shader!=rec.mat.shader)
		for u in rec.src.shader.get_shader_uniform_list():
			var t=rec.src.get_shader_parameter(u.name)
			if t is Texture:
				assert(rec.mat.get_shader_parameter(u.name)==t)
				same+=1
	assert(same>4)
	print("TEXTURE REFERENCES ",same)
	# Roundtrip actual game climate. Let the built-in front supply all input.
	rig.present(-1.,"",true)
	await frames(96)
	var h:float=rig.light.local_time
	var before:Dictionary=rig.light.mix_state.duplicate()
	assert(book.save_world())
	print("SAVED ",h," ",before.phase)
	host.queue_free()
	await frames(6)
	await start()
	assert(host.districts.travel(9))
	await frames(6)
	rig.present(-1.,"",true)
	await frames(3)
	var after:Dictionary=rig.light.mix_state
	assert(absf(rig.light.local_time-h)<.55)
	assert(absf(after.phase-before.phase)<.01 and absf(after.exposure-before.exposure)<.008)
	print("RESTORED ",rig.light.local_time," ",after.phase)
	host.queue_free()
	await frames(6)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames(5)
	var main=current_scene
	main.music.stop()
	main.music.stream=null
	main.set_physics_process(false)
	main.ui.menu=""
	rig=main.get_node("RenderV4")
	var target:Vector3=main.city.gates[0]+Vector3.UP*3.5
	main.hero.position=target+Vector3.BACK*18.
	await frames(5)
	assert(rig.light.source.region=="ATLAS")
	rig.echo_inspect(target)
	await frames(2)
	assert(rig.fx.active>0)
	rig.muted=true
	assert(rig.cue("fork",target+Vector3.UP*3.,target))
	assert(rig.fx.gain<.2)
	rig.fx.stop_all()
	assert(not rig.fx.active)
	var pool:int=rig.fx.get_child_count()
	for i in 56: rig.cue("fork",target+Vector3.UP*4.,target)
	await frames(3)
	assert(rig.fx.active==rig.quality.ribbon_slots and rig.fx.get_child_count()==pool)
	await frames(36)
	assert(rig.fx.active==0)
	main.queue_free()
	await frames(6)
	OS.delay_msec(90)
	print("CONTINUITY_OK")
	quit()

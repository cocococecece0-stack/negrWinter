extends "res://tools/rendering_v4/civil_boot.gd"

# A/B with the very same script passed by absolute path in both worktrees.
# The entry/input gate precedes disposable progression unlock and fixed viewpoints.
class Stamp extends Node:
	var us := 0
	func _process(_dt:float):
		us = Time.get_ticks_usec()

var begin := Stamp.new()
var end := Stamp.new()
var start_us := Time.get_ticks_usec()
const CASES := [[12.,"clear"],[17.+7./60.,"clear"],[19.+7./60.,"clear"],[23.6,"clear"],[16.,"rain"],[18.,"storm"],[21.,"blizzard"]]

func report(row:Dictionary):
	print("S5 ",JSON.stringify(row))

func raster()->int:
	if not live:return 0
	var mark:=Time.get_ticks_usec()
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	return Time.get_ticks_usec()-mark

func stats()->Dictionary:
	var info:={"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT))}
	if OS.get_name()=="Linux":
		var status:=FileAccess.open("/proc/self/status",FileAccess.READ)
		if status:
			for i in 40:
				var line:=status.get_line()
				if line.begins_with("VmRSS:") or line.begins_with("VmHWM:"):
					info[line.get_slice(":",0)+"_KiB"]=line.get_slice(":",1).strip_edges().get_slice(" ",0).to_int()
	if live:
		for kind in [Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_TYPE_SHADOW]:
			var prefix:="shadow_" if kind==Viewport.RENDER_INFO_TYPE_SHADOW else ""
			info[prefix+"calls"]=root.get_render_info(kind,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			info[prefix+"prim"]=root.get_render_info(kind,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		info.video_B=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		info.texture_B=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	return info

func _run():
	Engine.physics_ticks_per_second=int(arg("hz","30"))
	if live:
		RenderingServer.render_loop_enabled=false
		if "--timestamps" in args:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	report({"stage":"start","rev":arg("source"),"version":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"live":live,"device":RenderingServer.get_video_adapter_name(),"size":str(root.size),"hz":Engine.physics_ticks_per_second,"seed":SEED})
	await boot()
	root.disable_3d=not live
	var t:=Time.get_ticks_usec()-start_us
	var first:=raster()
	var p=game.player
	var pad=game.get_node("TouchControls")
	var screen:=root.get_visible_rect().size
	var pos:Vector3=p.global_position
	var input:=InputEventScreenTouch.new()
	input.index=1
	input.pressed=true
	input.position=pad.stick_center(screen)+Vector2.UP*pad.stick_radius(screen)*.67
	assert(pad.handle_touch(input))
	await wait(8)
	print("INPUT ",screen," ",input.position," ",pad.enabled," ",pad.touches," ",p.touch_move," ",game.mission.stage)
	var accepted:bool=p.touch_move.length()>.12
	var dist:=pos.distance_to(p.global_position)
	input=input.duplicate()
	input.pressed=false
	assert(pad.handle_touch(input))
	await wait(3)
	var ready:=stats()
	ready.merge({"stage":"entry","boot_us":t,"first_draw_us":first,"input_us":Time.get_ticks_usec()-start_us,"distance":dist,"pressed":accepted,"released":p.touch_move.is_zero_approx(),"floor":p.is_on_floor(),"cam":root.get_camera_3d()==p.camera})
	report(ready)
	assert(accepted and ready.released and dist>.02 and ready.floor and ready.cam)
	if live:assert(ready.calls>0)
	unlock()
	begin.process_priority=director.process_priority-1
	end.process_priority=director.process_priority+1
	game.add_child(begin)
	game.add_child(end)
	for point in arg("point","north,m1,exchange,canal,bridge").split(","):
		await view_at(point)
	unload_current_scene()
	await wait(16)
	report(stats())
	print("WAVE9_SLOT5_PROFILE_PASS")
	quit()

func view_at(point:String):
	assert(point=="m1" or VIEWS.has(point))
	var v:Array=[0,Vector3(-1998.,2.1,5933.),Vector3(-1995.,6.,5970.)] if point=="m1" else VIEWS[point]
	if not city.active or city.district!=v[0]:assert(city.travel(v[0]))
	var hub:Vector3=Vector3.ZERO if point=="m1" else city.point(v[0])
	if v[0]==10:
		city.night_city.visit(1)
		hub=city.night_city.HUB
	var p=game.player
	p.set_physics_process(false)
	p.rotation=Vector3.ZERO
	cam=p.camera
	cam.fov=68.
	p.position=hub+v[1]-cam.position
	city.stream(p.position)
	cam.look_at(hub+v[2])
	await wait(16)
	for index in arg("states","0,1,2,3,4,5,6").split(","):
		assert(index.is_valid_int() and int(index)>=0 and int(index)<CASES.size())
		var spec:Array=CASES[int(index)]
		director.present(spec[0],spec[1],true)
		await wait(20)
		assert(director.view()==cam and cam==root.get_camera_3d() and director.light.chosen==spec[1])
		var warm:=raster()
		await wait(2)
		raster()
		var timings:=[]
		var viewport_us:=[]
		var rid:=root.get_viewport_rid()
		for i in int(arg("frames","120")):
			await process_frame
			timings.append([frame_us,step,end.us-begin.us,raster()])
			# Completed viewport queries can trail the requested frame by several
			# frames. Do not add them to the synchronous wall clock.
			if live and "--timestamps" in args:
				viewport_us.append([RenderingServer.viewport_get_measured_render_time_cpu(rid)*1000.,RenderingServer.viewport_get_measured_render_time_gpu(rid)*1000.])
		var m:Dictionary=director.light.mix_state
		var data:=stats()
		data.merge({"stage":point,"weather":spec[1],"hour":spec[0],"eye":str(cam.global_position),"look":str(-cam.global_basis.z),"fov":cam.fov,"field":director.precipitation.multimesh.visible_instance_count if director.precipitation.visible else 0,"wet":m.wet,"sun":str(m.disc),"above":m.above,"bank":m.deck,"cloud":m.cloud,"warm_us":warm,"samples_us":timings,"viewport_us":viewport_us})
		report(data)
		if live:
			assert(data.calls>0 and data.prim>0)
			if arg("shots")!="":
				assert(root.get_texture().get_image().save_png(arg("shots").path_join(point+"-"+index+".png"))==OK)

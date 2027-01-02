extends "res://tools/m1/qualify.gd"
## Fixed expedition fixtures, never a player's profile. Select lenses by name.
## --pixels draws the live viewport twice at one tick for a coverage proxy.
const SHOTS = {
	"bread":[0,Vector3(3.8,1.68,-4.3),Vector3(8.5,1.58,-4.)],
	"porch":[0,Vector3(-.65,1.68,-.6),Vector3(8.5,1.58,-4.)],
	"spruce":[0,Vector3(7,1.68,2.75),Vector3(13,1.52,-3.3)],
	"pier":[8,Vector3(6955,1.65,304.5),Vector3(6912,.36,301)],
	"bank":[9,Vector3(12044,1.71,13.5),Vector3(12073,1.1,2.4)],
	"canal":[9,Vector3(12049,2.1,56),Vector3(12049,3,-26)],
	"market":[10,Vector3(16001,2,4),Vector3(16000,8,37)]
}
const SKIES=["clear","drizzle","rain","storm","snow","blizzard","frozen"]
var r
var hz:=60
var checks:=0

func go():
	hz=30 if "--30" in args else 60
	Engine.physics_ticks_per_second=hz
	seed(420753)
	if not await start(): return
	r=d.get_node("RenderV4")
	d.world.progress.merge({"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	print("WX_DEVICE ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size," ",hz)
	for node in [p.viewmodel,d.get_node("MissionHUD"),d.get_node("TouchControls")]: node.hide()
	for location in SHOTS:
		if not ("--all" in args or location in args): continue
		if location in ["spruce","porch","canal"] and not location in args: continue
		var v:Array=SHOTS[location]
		if d.districts.district!=v[0]:
			assert(d.districts.travel(v[0]))
			if v[0]==10: d.districts.night_city.visit(1)
		p.set_physics_process(false)
		p.velocity=Vector3.ZERO
		p.rotation=Vector3.ZERO
		p.position=v[1]-Vector3.UP*.84
		var cam:Camera3D=p.camera
		cam.global_position=v[1]
		cam.look_at(v[2])
		cam.fov=68.
		d.districts.stream(p.position)
		await settle()
		for j in 180:
			if d.districts.horizon.pending.is_empty(): break
			await process_frame
		await wait(12)
		assert(r.view()==cam and cam.global_position.distance_to(v[1])<.025)
		await profile(location)
	if "pacific" in args:
		await mount(100,1)
		p.toggle_view()
		await wait(12)
		assert(w.tour.car.cockpit)
		await profile("pacific")
	if "flight" in args:
		assert(not w.driving())
		p.set_physics_process(true)
		await wait(18)
		key(KEY_V,true)
		await wait(2)
		key(KEY_V,false)
		assert(p.flight.enabled)
		await profile("flight")
	assert(checks>0)
	current_scene.queue_free()
	await wait(8)
	print("WX_PASS ",checks)
	quit()

func key(code:int,held:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=held
	Input.parse_input_event(e)

func profile(location:String):
	for preset in SKIES:
		if not ("--matrix" in args or preset in args): continue
		var fx=r.fx
		var field=r.precipitation
		var cam:Camera3D=r.view()
		var chosen:String="rain" if preset=="frozen" else preset
		r.present(15.,chosen,true)
		await wait(hz)
		assert(r.light.chosen==chosen)
		if preset=="frozen": r.hold_rain(2.)
		var begin:Vector3=cam.global_position
		var spawned:=0
		var alive:=0
		var inside:=0
		var total:=0
		var peak:=0
		var speed:=0.
		var msec:=Time.get_ticks_usec()
		var probes:int=field.query_count
		var spray=r.climate.spray
		var hits:int=spray.totals.x
		var births=int(fx.emitted) if "emitted" in fx else 0
		var contacts=int(spray.impacts) if "impacts" in spray else 0
		for frame in hz:
			var before:int=fx.counter
			await physics_frame
			spawned+=maxi(0,fx.counter-before)
			alive=0
			inside=0
			speed=0.
			for j in fx.limit:
				var q:Vector4=fx.particles[j]
				if q.w>0. and q.y in [5.,6.,7.,8.]:
					alive+=1
					if cam.is_position_in_frustum(fx.positions[j]): inside+=1
					speed+=fx.momentum[j].length()
			total+=alive
			peak=maxi(peak,alive)
		var elapsed:=Time.get_ticks_usec()-msec
		var c=r.climate
		var nodes:Array=[field,fx.dust,spray,c.showers.current,c.weather.snowfall.particles]
		var shown:=[]
		var gpu:=[]
		for n in nodes:
			if is_instance_valid(n) and n.is_visible_in_tree():
				shown.append(n)
				if n is GPUParticles3D: gpu.append([n.name,n.amount,n.amount_ratio,n.lifetime,n.emitting,n.speed_scale])
		var count:int=field.multimesh.visible_instance_count
		assert(count<=field.capacity and peak<=fx.limit)
		if preset=="clear":assert(count==0)
		var row:={"site":location,"preset":preset,"eye":str(cam.global_position),"look":str(-cam.global_basis.z),
			"fov":cam.fov,"exposure":d.weather_environment.environment.tonemap_exposure,"hz":hz,
			"move":begin.distance_to(cam.global_position),"pool":fx.limit,"alive":alive,"average":float(total)/hz,
			"peak":peak,"frustum":inside,"attempts":spawned,"velocity":speed/maxi(1,alive),"field":count,
			"gpu":gpu,"cover":c.canopy.blocked,"held":fx.hold,"air":str(r.light.mix_state.air),"bearing":str(field.bearing),
			"probes":field.query_count-probes,"splash":spray.totals.x-hits,"step_us":float(elapsed)/hz}
		if "emitted" in fx:row.emitted=fx.emitted-births
		if "impacts" in spray:row.impacts=spray.impacts-contacts
		var pair:bool=location=="bread" or (location=="bank" and preset in ["storm","frozen"]) or (location=="pier" and preset=="storm") or (location=="market" and preset=="snow")
		if "--pixels" in args and (pair or not "--review" in args): pixels(row,shown)
		print("WX ",JSON.stringify(row))
		checks+=1
		if preset=="frozen":
			r.hold_rain(0.)
			await wait(hz+3)

func pixels(row:Dictionary,shown:Array):
	assert(DisplayServer.get_name()!="headless")
	var tick:=Engine.get_physics_frames()
	var start_us:=Time.get_ticks_usec()
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	row.draw_us=Time.get_ticks_usec()-start_us
	row.calls=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	row.prims=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	row.texture=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	var on:=root.get_texture().get_image()
	assert(on and row.calls>0)
	var path:=OS.get_environment("OUT")
	if path!="": assert(on.save_png(path.path_join(row.site+"-"+row.preset+".png"))==OK)
	for n in shown: n.hide()
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var off:=root.get_texture().get_image()
	row.fx_calls=row.calls-root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	for n in shown: n.show()
	assert(Engine.get_physics_frames()==tick)
	var touched:=0
	var strong:=0
	for y in on.get_height():
		for x in on.get_width():
			var delta:=absf(on.get_pixel(x,y).get_luminance()-off.get_pixel(x,y).get_luminance())
			if delta>.015: touched+=1
			if delta>.18: strong+=1
	row.changed=touched
	row.strong=strong

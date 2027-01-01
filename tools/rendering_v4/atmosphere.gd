extends "res://tools/rendering_v4/paired.gd"
## Same production cameras, no image files. --point=puddle includes the
## two civil times at identical weather, lens, UI and player position.
func record(label:String,h:float,preset:String):
	if label=="puddle" and preset=="clear":
		var at:=cam.global_transform
		var results:=[]
		for civil in [17.+7./60.,19.+7./60.]:
			await sample_view(label,civil,"clear")
			assert(cam.global_transform.is_equal_approx(at))
			results.append(director.light.mix_state.duplicate())
		var a:Dictionary=results[0]
		var b:Dictionary=results[1]
		assert(a.disc.y>.1 and b.disc.y<-.1)
		assert(b.phase-a.phase>.72 and a.energy>b.energy+.44)
		print("TWILIGHT_PASS ",a.disc," -> ",b.disc," key=",a.energy,"/",b.energy," phase=",a.phase,"/",b.phase)
		return
	if preset=="clear":return
	if label=="canal":
		for front in ["drizzle","rain","storm"]:
			await sample_view(label,h,front)
		return
	if label=="north":await sample_view(label,h,"snow")
	await sample_view(label,h,preset)

func sample_view(label:String,h:float,preset:String):
	director.present(h,preset,true)
	await wait(14)
	var fx=director.precipitation
	var shown:=[]
	for node in [fx,director.sea.towers,director.sea.bank]:
		if node.visible:shown.append(node)
	var m:Dictionary=director.light.mix_state
	var env:Environment=director.host.weather_environment.environment if director.climate else director.host.env
	var n:int=fx.multimesh.visible_instance_count
	assert(n<=fx.capacity)
	if label in ["north","canal"]:assert(n>0)
	if preset=="clear":assert(n==0)
	print("VIEW ",label," ",h," ",preset," active=",n," deck=",m.deck," cloud=",m.cloud," visibility=",env.fog_depth_end," probes=",fx.query_count," eye=",cam.global_position," look=",-cam.global_basis.z)
	if not live:return
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var tick:=Engine.get_physics_frames()
	emit_row(label,0,preset,h)
	var on:=root.get_texture().get_image()
	for node in shown:node.hide()
	emit_row(label,1,preset+"_bare",h)
	var off:=root.get_texture().get_image()
	for node in shown:node.show()
	assert(Engine.get_physics_frames()==tick)
	assert(on.get_size()==off.get_size())
	var sampled:=0
	var touched:=0
	var strong:=0
	for y in range(2,on.get_height(),3):
		for x in range(2,on.get_width(),3):
			var err:=absf(on.get_pixel(x,y).get_luminance()-off.get_pixel(x,y).get_luminance())
			sampled+=1
			if err>.012:touched+=1
			if err>.16:strong+=1
	var fraction:=float(touched)/sampled
	print("DELTA ",label," ",preset," ",h," sample=",sampled," fraction=",fraction," strong=",float(strong)/sampled)
	if label in ["north","canal"] and preset in ["storm","blizzard"]:
		assert(fraction>.001 and float(strong)/sampled<.36,"No visible precipitation or opaque screen veil")

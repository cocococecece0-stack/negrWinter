extends "res://tools/rendering_v4/paired.gd"
## Three draws at one physics tick. Middle draw excludes local precipitation
## and the optical cloud shell. Leave world, sky, HUD, lights and fog intact.
func record(label:String,h:float,preset:String):
	director.present(h,preset,true)
	await wait(12)
	assert(director.light.chosen==preset)
	var c=director.climate
	var env:Environment=game.weather_environment.environment if c else game.env
	if director.quality==director.HIGH:
		assert(not (env.ssr_enabled or env.ssao_enabled or env.sdfgi_enabled or env.volumetric_fog_enabled))
	var nodes:Array=[director.precipitation,director.fx.dust,director.fx.pillars,director.sea.bank,director.sea.towers]
	if c:
		nodes.append_array([c.showers.current,c.spray])
		if c.state.region==0:nodes.append(c.weather.snowfall.particles)
	else:nodes.append(game.rain)
	var shown:=[]
	var capacity:=0
	for n in nodes:
		if is_instance_valid(n) and n.visible and not shown.has(n):
			shown.append(n)
			if n is GPUParticles3D:capacity+=n.amount
	print("STACK ",label," ",preset," layers=",shown.size()," gpu_capacity=",capacity," near=",director.fx.visible_drops," field=",director.precipitation.multimesh.visible_instance_count)
	if not live:return
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var tick:=Engine.get_physics_frames()
	emit_row(label,0,preset,h)
	for n in shown:n.hide()
	emit_row(label,1,preset+"_bare",h)
	for n in shown:n.show()
	emit_row(label,2,preset+"_restored",h)
	assert(Engine.get_physics_frames()==tick)

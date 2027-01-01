extends "res://tools/rendering_v4/civil_boot.gd"
## Drive on the actual automatic front. Only the disposable profile's seed
## and approach are selected. No presentation override or weather button.
func journey():
	unlock()
	var coast:=arg("case")=="storm"
	assert(coast or arg("case")=="blizzard")
	var key:=3 if coast else 10
	var c=director.climate
	game.world.progress.front_seed=key
	c.state.sequence=float(key)*TAU/65536.
	c.clock.worker.sequence=c.state.sequence
	assert(city.travel(8 if coast else 0))
	var p=game.player
	var world=city.country
	var db=game.causal.db
	while db.tick<60*313:
		db.advance(.43)
		await wait(1)
	p.position=Vector3(8001,1,-42) if coast else Vector3(-1998,1,5933)
	p.rotation.y=PI
	city.stream(p.position)
	await wait(20)
	var info:Dictionary=director.air_sample()
	print("APPROACH ",info.region_id," ",info.preset," ",p.position," ",db.tick)
	assert(info.preset==arg("case") and not info.manual and not info.visual_only)
	assert(world.call_car())
	assert(p.interact_aimed() and world.driving())
	var car=world.tour.car
	if not car.cockpit:p.toggle_view()
	assert(car.cockpit and world.tour.camera==root.get_camera_3d())
	var start:float=world.tour.metres
	var tick:int=db.tick
	var touch=game.get_node("TouchControls")
	var stick:=InputEventScreenTouch.new()
	stick.index=4
	stick.pressed=true
	# The integrated driving HUD has a separate pedal. Wait for its
	# layout and require a consumed throttle press, not just a HUD touch.
	await wait(4)
	assert(touch.overlay.drive_active)
	stick.position=touch.overlay.drive_layout.boxes.GAS.get_center()
	assert(touch.handle_touch(stick) and p.touch_move.y<-.9)
	var wet:=0.
	var sweeps:=0
	var phase:float=car.sweep
	var seen:=0
	for i in 140:
		await wait(1)
		if car.sweep!=phase:sweeps+=1
		phase=car.sweep
		info=director.air_sample()
		assert(info.preset==arg("case") and not info.manual and not info.visual_only)
		assert(world.driving() and car.cockpit)
		var air:Vector4=director.light.mix_state.air
		wet=maxf(wet,air.y if coast else air.z)
		if director.precipitation.visible:seen+=1
	touch.reset_touches()
	print("TRAVEL ",arg("case")," m=",world.tour.metres-start," ticks=",db.tick-tick," intensity=",wet," visible=",seen," blade=",sweeps," at=",world.tour.position)
	assert(world.tour.metres-start>22. and db.tick>tick and seen>90 and wet>.5)
	assert(sweeps>15)
	finished=true

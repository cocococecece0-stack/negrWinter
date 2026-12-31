extends SceneTree
## Place only the initial scene. Acceleration, turns and braking run on the
## expedition player's real physics loop. A short temporary barrier probes
## the failure path separately and never participates in the measured drive.
const G=preload("res://native/country/geo.gd")
func _initialize(): call_deferred("go")
func go():
	if "--30" in OS.get_cmdline_user_args(): Engine.physics_ticks_per_second=30
	assert("--disposable" in OS.get_cmdline_user_args())
	var d=load("res://native/morozov_destructible_demo.tscn").instantiate()
	d.sandbox_run=true
	root.add_child(d)
	d.mission._set_stage(3)
	d.mission._process(.016)
	d.transit.toggle()
	d.transit.choose(0)
	var p=d.player
	var c=d.districts
	var w=c.country
	var touch=d.get_node("TouchControls")
	c.signals=255
	d.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_grid":7,"xinhai_canal":3},true)
	p.position=Vector3(-1998,1,6033)
	p.rotation.y=PI
	for i in 18: await physics_frame
	assert(w.call_car())
	var t=w.tour
	var car=t.car
	var slot:=str(car.registry.active)
	assert(slot=="garage.pacific")
	var keys:={}
	for model in t.Catalog.Fleet:
		if car.spec.key!=model.key: assert(t.select_model(model.key),model.key)
		assert(car.spec.key==model.key)
		assert(t.hull.size.is_equal_approx(Vector3(2.*model.extent.x,model.extent.y-.205,2.*model.extent.z)))
		assert(t.clearance.door_clear(t,-1) and t.clearance.door_clear(t,1))
		keys[car.registry.active]=true
	assert(keys.size()==8 and t.select_model("pacific"))
	var obstacle:=StaticBody3D.new()
	var box:=CollisionShape3D.new()
	box.shape=BoxShape3D.new()
	box.shape.size=Vector3(.16,1.5,.21)
	obstacle.add_child(box)
	d.add_child(obstacle)
	obstacle.global_position=t.to_global(Vector3(-1.47,.93,-.18))
	await physics_frame
	await physics_frame
	assert(not t.clearance.door_clear(t,-1) and t.clearance.door_clear(t,1))
	var original:Vector3=t.position
	assert(not t.park(original+t.basis*Vector3(-.8,0,0),car.heading))
	assert(original==t.position)
	obstacle.queue_free()
	await physics_frame
	await physics_frame
	assert(car.workshop("hang"))
	assert(p.interact_aimed() and w.driving())
	assert(not car.workshop("wash") and not t.select_model("porter"))
	p.toggle_view()
	assert(car.cockpit)
	var stick:=InputEventScreenTouch.new()
	stick.index=4
	stick.pressed=true
	stick.position=touch.overlay.stick_pos-Vector2(0,touch.stick_radius(touch.overlay.size)*.99)
	assert(touch.handle_touch(stick))
	var drag:=InputEventScreenDrag.new()
	drag.index=stick.index
	var sample:=0
	for i in Engine.physics_ticks_per_second*12:
		await physics_frame
		while sample<40 and G.tracks[0][sample].z<t.position.z+14.: sample+=1
		var diff:Vector3=G.tracks[0][sample]-t.position
		var aim:=wrapf(atan2(-diff.x,-diff.z)-car.heading,-PI,PI)
		var steer:=clampf(aim*2.5-car.handling.yaw_rate*.22,-.76,.76)
		drag.position=touch.stick_center(touch.overlay.size)+Vector2(-steer,-.985)*touch.stick_radius(touch.overlay.size)
		assert(touch.handle_touch(drag))
		if t.metres>=105.: break
	assert(car.interior.dome.visible and car.interior.token.visible)
	print("ODO ",car.registry.current," stop=",t.clearance.last_rejection)
	print("DRIVE ",t.position," ",t.car.velocity," ",t.metres," ",p.touch_move)
	assert(t.metres>=97. and t.position.z>6129 and w.outside)
	assert(not t.leave())
	assert(car.registry.current.fuel<1. and car.registry.current.dirt>0.)
	var saved:Dictionary=d.world.progress[car.registry.FIELD].duplicate(true)
	assert(saved.active==slot and saved.rows.size()==8)
	assert(is_equal_approx(saved.rows[slot].z,t.position.z))
	assert(absf(saved.rows[slot].km*1000.-t.metres)<.1)
	touch.reset_touches()
	p.touch_move=Vector2.DOWN
	for i in Engine.physics_ticks_per_second*4:
		await physics_frame
		if t.car.velocity<.18: break
	touch.reset_touches()
	assert(p.interact_aimed() and not w.driving())
	assert(p.camera.current and p.collision_mask==1)
	assert(not car.interior.dome.visible)
	for i in Engine.physics_ticks_per_second: await physics_frame
	assert(car.workshop("wash") and car.workshop("refill"))
	assert(car.registry.current.fuel==1. and car.registry.current.dirt==0.)
	assert(t.select_model("vector"))
	assert(not car.registry.current.charm and car.registry.current.km==0.)
	assert(t.select_model("pacific"))
	assert(car.registry.current.charm and car.registry.current.km>.097)
	print("MOTOR_PASS ",Engine.physics_ticks_per_second," Hz ",w.current())
	d.queue_free()
	for i in 5: await process_frame
	quit()

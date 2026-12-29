extends SceneTree
const G=preload("res://native/country/geo.gd")
func _initialize(): call_deferred("go")
func go():
	if "--30" in OS.get_cmdline_user_args(): Engine.physics_ticks_per_second=30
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
	assert(p.interact_aimed())
	assert(w.driving())
	var t=w.tour
	var stick:=InputEventScreenTouch.new()
	stick.index=4
	stick.pressed=true
	stick.position=touch.overlay.stick_pos-Vector2(0,touch.stick_radius(touch.overlay.size)*.99)
	assert(touch.handle_touch(stick))
	for i in Engine.physics_ticks_per_second*4: await physics_frame
	print("DRIVE ",t.position," ",t.car.velocity," ",t.metres," ",p.touch_move)
	assert(t.metres>22. and t.position.z>6050 and w.outside)
	assert(not t.leave())
	p.toggle_view()
	assert(t.car.cockpit)
	touch.reset_touches()
	p.touch_move=Vector2.DOWN
	for i in Engine.physics_ticks_per_second*4:
		await physics_frame
		if t.car.velocity<.18: break
	touch.reset_touches()
	assert(p.interact_aimed() and not w.driving())
	assert(p.camera.current and p.collision_mask==1)
	print("DRIVE PASS ",Engine.physics_ticks_per_second," Hz ",w.current())
	d.queue_free()
	for i in 5: await process_frame
	quit()

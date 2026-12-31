extends "res://tools/living_v4/scene.gd"
var wheel
var total:=0
func verify(ok:bool,label:String):
	total+=1
	check(ok,label)
func finger(id:int,at:Vector2,pressed:bool,canceled:=false):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=at
	e.pressed=pressed
	e.canceled=canceled
	root.push_input(e,true)
func hit(at:Vector2):
	finger(31,at,true)
	finger(31,at,false)
	await ticks(2)
func sector(i:int)->Vector2:
	return wheel.ring+Vector2.from_angle(-PI*.5+i*TAU/5.)*wheel.radius*.70
func key(code:int):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	root.push_input(e,true)
	e=e.duplicate()
	e.pressed=false
	root.push_input(e,true)
func approach():
	var cast=p.life.citizens
	if not cast.live.has("north/0/0"):
		await spawn(Vector3(-9.45,0.,-13.))
		await ticks(30)
	if not cast.live.has("north/0/0"):return
	for i in 2:
		var a=cast.live["north/0/0"]
		p.global_position=a.global_position+Vector3(1.55,.99,0)
		p.velocity=Vector3.ZERO
		await ticks(12)
		aim_at(a.global_position+Vector3.UP*1.34)
		await ticks(14)
func capture(id:String):
	var out:=OS.get_environment("DIALOGUE_SHOTS")
	if out=="" or DisplayServer.get_name()=="headless":return
	var render=demo.get_node("RenderV4")
	render.present(23.5,"snow",true)
	root.disable_3d=false
	for i in 3:
		await process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
	var img:=root.get_texture().get_image()
	verify(img and not img.is_empty() and img.save_jpg(out+"/"+id+".jpg",.94)==OK,"real screenshot "+id)
	root.disable_3d=true
func _run():
	var logical:=Vector2i(960,444)
	for item in OS.get_cmdline_user_args():
		if item.begins_with("--ui-size="):
			var v:=item.trim_prefix("--ui-size=").split("x")
			logical=Vector2i(int(v[0]),int(v[1]))
	root.content_scale_size=logical
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	root.size=logical
	var h:=OS.get_environment("XDG_DATA_HOME")
	assert("campaign-dialogue-" in h and "--disposable" in OS.get_cmdline_user_args())
	await launch()
	manager=demo.causal.get_node("Neighborhood")
	if not demo.transit.opened:demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(24)
	demo.world.transient=false
	wheel=p.life.dialogue
	await approach()
	verify(is_instance_valid(wheel),"mounted in genuine expedition")
	verify(Vector2(logical).distance_to(root.get_visible_rect().size)<1.,"requested actual logical viewport")
	verify(wheel.candidate=="north/0/0","physical Alina focus")
	if wheel.candidate!="north/0/0":
		print("FOCUS ",wheel.candidate," live ",p.life.citizens.live.keys()," p ",p.position," floor ",p.is_on_floor()," eye ",root.get_camera_3d()," actual ",p.camera)
		quit(1);return
	var before:int=demo.causal.db.seq
	var baseline_lens:Transform3D=p.camera.transform
	var baseline_fov:float=p.camera.fov
	await hit(wheel.prompt_rect.get_center())
	verify(wheel.opened and not paused and wheel.actor=="alina","touch opens live wheel without pausing world")
	verify(demo.causal.db.seq==before and manager.life.event("alina","meet").is_empty(),"opening is read-only")
	verify(p.camera.fov<=baseline_fov and wheel.borrowed_lens==p.camera and p.camera.position.is_equal_approx(baseline_lens.origin),"framing uses physical eye, no camera displacement")
	verify(wheel.offers.ride.is_empty() and wheel.offers.flirt.is_empty(),"unsupported and unavailable sectors disabled")
	await capture("01-first-conversation")
	verify(wheel.safe.encloses(wheel.panel_rect) and wheel.safe.has_point(wheel.ring+Vector2.RIGHT*wheel.radius),"safe area")
	verify(wheel.safe.encloses(wheel.button_rects.choice0),"real choice inside safe area")
	verify(wheel.ring.y+wheel.radius<wheel.panel_rect.position.y,"wheel and dialogue never overlap")
	for a in wheel.button_rects:
		verify(wheel.safe.encloses(wheel.button_rects[a]),"all response controls inside safe area "+a)
		for b in wheel.button_rects:
			if a!=b:verify(not wheel.button_rects[a].intersects(wheel.button_rects[b]),"no intersecting choices")
	await hit(sector(4))
	verify(demo.causal.db.seq==before and wheel.chosen==0,"disabled ride cannot dispatch")
	finger(31,sector(2),true)
	var drag:=InputEventScreenDrag.new()
	drag.index=31;drag.position=sector(0);drag.relative=sector(0)-sector(2)
	root.push_input(drag,true)
	finger(32,touch.stick_center(root.size),true)
	finger(31,sector(0),false,true)
	finger(32,Vector2.ZERO,false)
	await ticks(2)
	verify(wheel.pointer==-1 and touch.touches.is_empty() and p.touch_move==Vector2.ZERO and demo.causal.db.seq==before,"cancel drag and second finger")
	finger(31,sector(4),true)
	drag.position=sector(0);drag.relative=sector(0)-sector(4)
	root.push_input(drag,true)
	finger(31,sector(0),false)
	await ticks(2)
	verify(wheel.chosen==0 and demo.causal.db.seq==before,"drag selects only, no side effect")
	var pos:Vector3=p.position
	var time:int=demo.causal.db.tick
	p.touch_move=Vector2.UP
	await ticks(14)
	verify(p.position.distance_to(pos)<.03 and demo.causal.db.tick>time,"world still advances, player input held")
	p.touch_move=Vector2.ZERO
	await hit(wheel.button_rects.choice0.get_center())
	verify(not manager.life.event("alina","meet").is_empty() and demo.causal.db.seq==before+1,"actual acquaintance committed exactly once")
	verify(wheel.current_line==manager.life.Book.PEOPLE.alina[7],"reply from actual authored dialogue")
	verify(wheel.button_rects.has("rewind"),"short actual phrase rewind available")
	await capture("02-rewind-available")
	await hit(wheel.button_rects.rewind.get_center())
	verify(manager.life.event("alina","meet").is_empty() and wheel.last_event.is_empty(),"actual short rewind reprojects acquaintance")
	verify(p.camera.transform.is_equal_approx(baseline_lens) and is_equal_approx(p.camera.fov,baseline_fov),"rewind restores exact camera")
	key(KEY_ESCAPE)
	await ticks(3)
	verify(not wheel.opened and not paused and touch.overlay.visible and touch.touches.is_empty(),"Escape restores controls and world")
	await approach()
	baseline_lens=p.camera.transform
	baseline_fov=p.camera.fov
	key(KEY_G)
	await ticks(2)
	verify(wheel.opened and wheel.chosen==0,"desktop keyboard opens conversation")
	key(KEY_ENTER)
	await ticks(2)
	verify(not manager.life.event("alina","meet").is_empty(),"keyboard real response")
	wheel.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await ticks(2)
	verify(not wheel.opened and wheel.pointer==-1 and touch.touches.is_empty(),"focus loss releases modal")
	verify(p.camera.transform.is_equal_approx(baseline_lens) and is_equal_approx(p.camera.fov,baseline_fov),"focus loss restores exact camera")
	await approach()
	baseline_fov=p.camera.fov
	key(KEY_G)
	await ticks(2)
	verify(wheel.opened,"open before actual district transition")
	verify(city.travel(1),"travel district with open conversation")
	await ticks(4)
	verify(not wheel.opened and wheel.borrowed_lens==null and is_equal_approx(p.camera.fov,baseline_fov),"district transition restores lens and releases modal")
	verify(demo.world.save_world(),"existing save owner")
	print("DIALOGUE_WHEEL checks=",total," failures=",issues," logical=",root.get_visible_rect().size," physical=",root.size)
	demo.queue_free()
	await ticks(4)
	quit(int(not issues.is_empty()))

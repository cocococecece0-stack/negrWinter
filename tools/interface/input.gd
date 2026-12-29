extends "res://tools/playability/layout.gd"
const O=preload("res://native/interface/options.gd")
const WIDTHS=[1280,1300,1366,1440,1472,1512,1559,1572,1600,1624,1668,1728,1792,1920,2048,2160,2340,2400,2436,2532,2688,2732,2778,2868]
func run():
	assert(OS.get_cmdline_user_args().has("--touch"))
	assert(OS.get_environment("XDG_DATA_HOME")!="")
	root.disable_3d=true
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_IGNORE
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames(5)
	g=current_scene
	g.set_physics_process(false)
	pad=g.ui.touch
	g.hero.position=g.car.position+Vector3.RIGHT*2.2
	var sides:=0
	for width in WIDTHS:
		for side in 2:
			var notch:=Rect2i(120 if side==0 else 48,0,width-168,675)
			var safe:=Glass.safe(Vector2(width,720),Vector2i(width,720),notch)
			assert(Rect2(notch).encloses(safe))
			sides+=1
	for mode in ["walk","drive","analog"]:
		O.values.analog=int(mode=="analog")
		for i in WIDTHS.size():
			root.content_scale_size=Vector2i(WIDTHS[i],960 if i%4==1 else 720)
			await frames(2)
			for side in 2:
				pad.stick_on_right=bool(side)
				for scale in 3:
					O.values.layout=scale
					pad.scale_id=scale
					pad.layout()
					var hit:={}
					for j in pad.buttons.size(): hit[j]=pad.buttons[j][0]
					if mode=="walk": hit.stick=Rect2(pad.center-Vector2.ONE*120,Vector2(240,240))
					check(mode,pad.size,hit,false)
		pad.stick_on_right=false
		pad.layout()
		if mode=="walk":
			pad.press(KEY_E)
			for i in 78: g.move(1./60.)
			pad.update_state()
			assert(pad.driving)
	assert(wrong==0)
	print("INPUT_SIZE_PASS ",count," configurations ",sides," inset checks")
	var amount:=0.
	for physics in [30,60]:
		for events in [60,120]:
			pad.reset()
			finger(1,point(pad.STEER)+Vector2.RIGHT*72,true)
			finger(2,point(pad.GAS),true)
			finger(3,pad.size*.5,true)
			finger(4,point(KEY_SPACE),true)
			for tick in physics:
				for sample in events/physics:
					var drag:=InputEventScreenDrag.new()
					drag.index=3
					drag.relative=Vector2(96.,-12.)/events
					drag.position=pad.size*.5
					root.push_input(drag,true)
				g.move(1./physics)
			assert(pad.pad.x>.65 and pad.pad.y==-1 and pad.held(KEY_SPACE) and pad.hands.size()==4)
			if amount==0.: amount=pad.drive.orbit.x
			assert(absf(amount-pad.drive.orbit.x)<.002)
			finger(3,Vector2.ZERO,false)
			assert(pad.pad.x>.65 and pad.held(KEY_SPACE))
			pad.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			assert(pad.hands.is_empty() and pad.pad.is_zero_approx())
	finger(7,point(pad.REAR),true)
	g.move(1./60.)
	assert((-g.cam.global_basis.z).dot(g.car.global_basis.z)>.96)
	finger(7,Vector2.ZERO,false)
	g.move(1./60.)
	assert((-g.cam.global_basis.z).dot(g.car.global_basis.z)<0.)
	pad.press(KEY_ESCAPE)
	assert(pad.hands.is_empty() and pad.pad==Vector2.ZERO)
	pad.press(pad.HUB)
	assert(paused)
	finger(3,pad.center,true)
	assert(pad.hands.is_empty() and pad.pad==Vector2.ZERO)
	print("INPUT_PASS four pointers, 30/60 step x 60/120 event replay, rear, focus, pause")
	quit()

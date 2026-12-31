extends "res://tools/interface/journey.gd"
## Drives the actual title -> Atlas -> Morozov road GT path at both aspect
## sizes. Before/after capture the same route and use real touch axes.
const B=preload("res://native/country/geo.gd")
var after:=OS.get_cmdline_user_args().has("--driving-after")
var output:=OS.get_environment("NW_DRIVING_OUT")
var checks:=0
var failures:Array[String]=[]
var field
var p
var city
var tour

func need(ok:bool,label:String):
	if not ok: failures.append(label)
	assert(ok,label)
	checks+=1

func ticks(n:int):
	for i in n: await physics_frame

func point(key:String)->Vector2:
	return field.drive_layout.boxes[key].get_center()

func tap_drive(key:String,id:int=5):
	var at:=point(key)
	touch(id,at,true)
	touch(id,at,false)
	await frames(2)

func cancel_touch(id:int,pos:Vector2):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.canceled=true
	root.push_input(e,true)

func capture(label:String):
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	root.disable_3d=false
	# Capture real UI and world in the normal renderer, not a composited mockup.
	field.queue_redraw()
	for i in 3: await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	need(not img.is_empty() and img.save_jpg(output.path_join(label+".jpg"),.94)==OK,"captured "+label)
	print("DRIVE_FRAME ",JSON.stringify({"name":label,"window":str(root.size),"canvas":str(root.get_visible_rect().size),"velocity":tour.car.velocity,"cockpit":tour.car.cockpit,
		"draw_calls":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}))
	root.disable_3d=true

func atlas_button(key:int)->Vector2:
	for item in pad.buttons:
		if item[1]==key: return item[0].get_center()
	assert(false,"missing Atlas button "+str(key))
	return Vector2.ZERO

func atlas_drive():
	# Real pre-Morozov vehicle owner. Validate the same shared HUD without
	# modifying the car's physical scene/controller.
	game.hero.position=game.car.position+Vector3.RIGHT*2.2
	pad.refresh()
	pad.press(KEY_E)
	await ticks(80)
	need(game.car.occupied and not game.car.swinging,"Atlas boarded")
	if after:
		need(pad.drive_layout.boxes.has("RADIO"),"Atlas new HUD")
		need(pad.drive_layout.boxes.MAP.get_center().y>pad.size.y*.65,"Atlas bottom map")
		var radio=game.get_node_or_null("CutsceneDirector")
		need(radio!=null and radio.audio!=null,"Atlas radio owner")
		var old:int=radio.audio.station
		pad.press(pad.RADIO)
		need(radio.audio.station==(old+2)%4-1,"Atlas radio selection")
		var old_view:bool=game.car.cockpit
		pad.press(KEY_C)
		need(game.car.cockpit!=old_view,"Atlas camera toggle")
		# Ensure simultaneous controls stay independent and cancel correctly.
		var gas:=atlas_button(pad.GAS)
		var left:=atlas_button(KEY_LEFT)
		var brake:=atlas_button(KEY_SPACE)
		pad.simulate(1,gas,true)
		pad.simulate(2,left,true)
		pad.simulate(3,brake,true)
		need(pad.pad.x<-.99 and pad.pad.y<-.99 and pad.held(KEY_SPACE),"Atlas three controls")
		pad.simulate(2,left,false)
		need(is_zero_approx(pad.pad.x) and pad.held(pad.GAS) and pad.held(KEY_SPACE),"Atlas independent release")
		pad.reset()
		need(pad.hands.is_empty() and pad.pad.is_zero_approx(),"Atlas reset")
	pad.press(KEY_C)
	await ticks(2)
	pad.press(KEY_E)
	await ticks(80)
	need(not game.car.occupied and game.hero.visible,"Atlas exited")

func layouts():
	var HUD=load("res://native/mobile/driving_hud.gd")
	var Glass=load("res://native/mobile/skin.gd")
	for raw in [Vector2(960,444),Vector2(2436,1125),Vector2(1556,720),Vector2(1280,720)]:
		var safe:Rect2=Glass.safe(raw,Vector2i(2436,1125),Rect2i(132,0,2172,1062))
		for mirrored in [false,true]:
			for analog in [false,true]:
				for atlas in [false,true]:
					for scale in [.9,1.,1.1]:
						for lift in [0,2]:
							var layout:Dictionary=HUD.layout(safe,mirrored,analog,atlas,scale,lift)
							var boxes:Dictionary=layout.boxes
							need(safe.grow(.02).encloses(layout.gauge),"gauge safe area")
							for a in boxes:
								need(safe.grow(.02).encloses(boxes[a]),"safe "+str([raw,a,mirrored,analog,atlas,scale,lift]))
								need(HUD.hit(boxes,boxes[a].get_center())==a,"hits own centre "+a)
								need(not layout.gauge.intersects(boxes[a]),"gauge overlap "+a)
								for b in boxes:
									if a!=b: need(not boxes[a].intersects(boxes[b]),"overlap "+str([raw,a,b,mirrored,analog,atlas,scale,lift]))
							need(boxes.MAP.position.y>safe.get_center().y,"bottom map")
							need(boxes.VIEW.position.y<=safe.position.y+.01,"top toolbar")
							if not analog: need(boxes.LEFT.get_center().x<boxes.RIGHT.get_center().x,"arrows remain intuitive")
	print("DRIVE_LAYOUT checks=",checks)

func run():
	need(OS.get_cmdline_user_args().has("--disposable") and OS.get_cmdline_user_args().has("--interactive") and not OS.get_environment("XDG_DATA_HOME").is_empty(),"disposable")
	root.disable_3d=true
	if after: layouts()
	if OS.get_cmdline_user_args().has("--layout-only"):
		print("DRIVE_LAYOUT_RESULT checks=",checks," failures=",failures)
		quit(int(not failures.is_empty()))
		return
	await boot()
	await press("new")
	await press("confirm")
	await frames(6)
	game=current_scene
	pad=game.ui.touch
	if after:
		# Atlas itself is exercised in a separate run to avoid unrepeatable
		# profile and pose changes in the paired field-world captures.
		if OS.get_cmdline_user_args().has("--atlas-drive"):
			await atlas_drive()
			print("DRIVE_ATLAS_RESULT checks=",checks," failures=",failures)
			game.queue_free()
			await frames(8)
			quit(int(not failures.is_empty()))
			return
	pad.press(KEY_M)
	pad.press(KEY_8)
	await frames(10)
	game=current_scene
	pad=game.get_node("TouchControls")
	field=pad.overlay
	city=game.districts
	p=game.player
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.transit.toggle()
	game.transit.choose(0)
	city.signals=255
	game.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	p.position=Vector3(-1998,1,6033)
	p.rotation.y=PI
	await ticks(20)
	game.get_node("Weather").set_weather(1)
	var reach=city.country
	need(reach.call_car(),"call road car")
	need(p.interact_aimed() and reach.driving(),"real driver boarded")
	tour=reach.tour
	await ticks(8)
	field.sync()
	# Choose a genuine in-world road route from the stock atlas query.
	var target:=B.xz(B.tracks[2][12])
	field.open("ATLAS")
	await frames()
	field.choose("FIND")
	field.atlas.search.text="%.3f %.3f"%[target.x,target.y]
	await frames()
	need(field.atlas.visible_rows.size()==1,"GPS target resolved")
	await tap(field.regions.POI0.get_center())
	need(field.chart.route.size()>1 and field.chart.gps.why.is_empty(),"real GPS route")
	await frames()
	need(field.regions.has("START"),"start navigation")
	await tap(field.regions.START.get_center())
	need(not paused and reach.driving(),"drive resumes")
	await ticks(3)
	field.sync()
	need(tour.camera.current,"actual vehicle camera")
	if tour.car.cockpit: p.toggle_view()
	await ticks(2)
	# Both versions accelerate using their normal shipped touch entry.
	var gas:Vector2=point("GAS") if after else field.stick_pos-Vector2(0,pad.stick_radius(field.size)*.97)
	touch(1,gas,true)
	await ticks(38)
	need(tour.car.velocity>.5 and p.touch_move.y<-.85,"gas drove real car")
	touch(1,gas,false)
	need(p.touch_move.is_zero_approx(),"gas released")
	await capture("chase")
	# Same camera toggle and three fixed ticks in both versions. All additional
	# candidate-only tests run after the paired chase and cockpit captures.
	if after: await tap_drive("VIEW")
	else: await tap(field.size*pad.ACTIONS.VIEW)
	need(tour.car.cockpit,"cockpit switched")
	await ticks(3)
	await capture("cockpit")
	if after and DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--high-capture"):
		root.size=Vector2i(2436,1125)
		await frames(6)
		field.sync()
		await capture("cockpit_2436")
	if after:
		need(not game.get_node("MissionHUD").crosshair.visible,"no persistent crosshair")
		need(is_equal_approx(field.self_modulate.a,O.alpha()),"opacity from settings")
		need(field.drive_layout.boxes.MAP.get_center().y>field.safe.get_center().y,"map bottom")
		# actual steering and brake independent from throttle
		touch(2,point("LEFT"),true)
		touch(3,point("GAS"),true)
		touch(4,point("BRAKE"),true)
		need(p.touch_move.x<-.99 and p.touch_move.y<-.99 and pad.touches.values().has("JUMP"),"three independent field fingers")
		var v:float=tour.car.velocity
		await ticks(5)
		need(tour.car.velocity<v,"real brake slows")
		cancel_touch(2,point("LEFT"))
		need(p.touch_move.x==0. and p.touch_move.y<-.99 and pad.touches.values().has("JUMP"),"steering cancel preserves pedals")
		touch(4,point("BRAKE"),false)
		need(p.touch_move.y<-.99 and not pad.touches.values().has("JUMP"),"brake release preserves gas")
		cancel_touch(3,point("GAS"))
		need(p.touch_move.is_zero_approx(),"cancel all axes")
		var old_view:bool=tour.car.cockpit
		touch(8,point("VIEW"),true)
		drag(8,point("VIEW")+Vector2(40.,0),Vector2(40.,0))
		touch(8,point("VIEW")+Vector2(40.,0),false)
		need(tour.car.cockpit==old_view,"drag over toolbar does not switch")
		var radio=game.get_node_or_null("CutsceneDirector")
		need(radio!=null and radio.audio!=null,"actual radio owner")
		var old:int=radio.audio.station
		await tap_drive("RADIO")
		need(radio.audio.station==(old+2)%4-1,"real radio selection")
		await tap_drive("VIEW")
		need(tour.car.cockpit!=old_view,"actual camera changed")
		# Keep exit blocked while rolling; actual stop, then use door path.
		touch(5,point("GAS"),true)
		await ticks(12)
		touch(5,point("GAS"),false)
		need(tour.car.velocity>.35,"moving before exit")
		await tap_drive("EXIT")
		need(reach.driving(),"moving exit blocked")
		touch(5,point("BRAKE"),true)
		for i in 150:
			if absf(tour.car.velocity)<=.35: break
			await physics_frame
		touch(5,point("BRAKE"),false)
		need(absf(tour.car.velocity)<=.35,"full brake stop")
		await tap_drive("DIR")
		need(field.drive_reverse,"reverse selected, no fake gear")
		touch(5,point("GAS"),true)
		need(p.touch_move.y>.99,"reverse pedal maps existing axes")
		touch(5,point("GAS"),false)
		O.values.analog=1
		field.layout()
		var rect:Rect2=field.drive_layout.boxes.STEER
		touch(9,rect.get_center(),true)
		drag(9,rect.get_center()+Vector2(rect.size.x*.39,0),Vector2(rect.size.x*.39,0))
		need(p.touch_move.x>.99,"analog selector works")
		cancel_touch(9,rect.get_center())
		need(p.touch_move.is_zero_approx(),"slider cancellation")
		O.values.left=1
		field.mirror=true
		field.layout()
		need(field.drive_layout.boxes.MAP.get_center().x>field.safe.get_center().x,"mirror")
		touch(9,point("GAS"),true)
		pad.reset_touches()
		need(p.touch_move.is_zero_approx() and pad.touches.is_empty(),"interruption reset")
		await tap_drive("EXIT")
		need(not reach.driving() and p.driver==null and pad.touches.is_empty(),"actual safe car exit")
	print("DRIVE_REFERENCE_RESULT ",JSON.stringify({"after":after,"checks":checks,"failures":failures,"route":field.chart.route.size(),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name()}))
	game.queue_free()
	await frames(8)
	quit(int(not failures.is_empty()))

extends "res://tools/interface/journey.gd"
## Imported project, isolated profile. Uses real entry scenes and InputEvents.
func check_buttons():
	var ui=hub.surface
	assert(ui and ui.get_viewport().gui_get_focus_owner())
	var taken:=[]
	for b in ui.items.values():
		var box:Rect2=b.get_global_rect()
		assert(ui.area.grow(1).encloses(box),str([ui.active,b.text,box,ui.area]))
		for prev in taken: assert(not prev.intersects(box),str([ui.active,b.text,box,prev]))
		taken.append(box)

func phone():
	assert(hub.visible and paused and hub.page=="phone")
	check_buttons()
	var cam:=root.get_camera_3d()
	var slot:=S.active
	for key in ["messages","spark","nav","radio","notes","echo","gallery"]:
		await press("app/"+key)
		check_buttons()
		var desk=hub.surface
		if key=="echo":
			# This fixture has no harvested memories. Movement before opening
			# PhoneOS can legitimately make the current trail playable.
			var owner=hub.game.causal
			assert(desk.ports.ledger==owner and desk.ports.records("echo").is_empty())
			var count:=1 if owner.can_replay() else 0
			assert(desk.stream.size()==count)
			if count:
				assert(desk.entry.id=="trace" and desk.entry.temporary and desk.items.has("chrono"))
		if not hub.field and key=="messages": assert(desk.entry.id=="atlas.letter.0")
		if key=="gallery":
			await press("lens")
			assert(root.get_camera_3d()!=cam)
			var eye:=root.get_camera_3d()
			var at:=eye.global_position
			await press("step1")
			assert(eye.global_position.distance_to(at)>.5)
			desk.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			hub.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			await frames()
			assert(root.get_camera_3d()==cam and desk.active=="gallery")
	await press("back")
	await press("back")
	assert(not hub.visible and not paused and S.active==slot)
	print("PHONE_PASS ", "field" if hub.field else "atlas"," view ",root.size," camera returned, slot ",slot)

func run():
	assert(OS.get_cmdline_user_args().has("--disposable") and OS.get_cmdline_user_args().has("--interactive"))
	root.disable_3d=true
	await boot()
	await press("new")
	await press("confirm")
	await frames(10)
	game=current_scene
	pad=game.ui.touch
	hub=game.ui.hub
	var btn=null
	for b in pad.buttons:
		if b[1]==KEY_N: btn=b[0]
	assert(btn!=null)
	touch(3,pad.center,true)
	touch(4,btn.get_center(),true)
	drag(4,btn.get_center()+Vector2(65,0),Vector2(65,0))
	touch(4,btn.get_center(),false)
	assert(not hub.visible and pad.held(-2))
	await tap(btn.get_center())
	assert(pad.hands.is_empty())
	await phone()
	for key in [KEY_I,KEY_J]:
		pad.press(key)
		await frames()
		check_buttons()
		if key==KEY_I:
			await press("app/clues")
			assert(not hub.surface.entry.is_empty())
		await press("back")
		assert(not paused)
	pad.press(KEY_M)
	pad.press(KEY_8)
	await frames(11)
	game=current_scene
	var field=game.get_node("TouchControls").overlay
	hub=field.hub
	await tap(field.phone_rect.get_center())
	await phone()
	print("WAVE4_ROUTE_PASS")
	quit()

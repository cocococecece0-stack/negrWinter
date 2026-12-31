extends SceneTree
## Production BootShell / field / PhoneOS. All synthetic events below are
## explicit causal commands in a disposable QA session, not mock UI records.
const C=preload("res://native/core/causal_v4/contract.gd")
const S=preload("res://native/interface/session.gd")
const Glass=preload("res://native/mobile/skin.gd")
var game
var hub
var causal
var director
var phone
var output:=OS.get_environment("NW_PHOTO_JOURNAL_MEDIA")
var live:=DisplayServer.get_name()!="headless"
var baseline:=OS.get_cmdline_user_args().has("--baseline")
var checks:=0
var failures:=0

func _initialize():
	call_deferred("run")

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func frames(n:=3):
	for i in n: await process_frame

func eventually(test:Callable,ms:=35000)->bool:
	var end:=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<end:
		if test.call():return true
		OS.delay_msec(1)
		await process_frame
	return false

func boot_actual()->bool:
	root.disable_3d=true
	if change_scene_to_file("res://native/core/boot/BootShell.tscn")!=OK:return false
	if not await eventually(func():return current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.MENU):return false
	var shell=current_scene
	if not shell.front or shell.front.active_record.state!="empty":return false
	shell.front.choose("new")
	shell.front.choose("confirm")
	if not await eventually(func():return current_scene and current_scene.scene_file_path=="res://native/main.tscn" and current_scene.ready_to_play and current_scene.ui.menu==""):return false
	var start=current_scene
	start.music.stop()
	start.command(KEY_M)
	start.command(KEY_8)
	if not await eventually(func():return current_scene and current_scene.has_node("Mission") and is_instance_valid(current_scene.player)):return false
	game=current_scene
	game.world.transient=true
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.get_node("MissionHUD").explore()
	hub=game.get_node("TouchControls").overlay.hub
	causal=game.get_node("CausalWorld")
	director=game.get_node("RenderV4")
	await frames(15)
	print("PHOTO_JOURNAL_FIELD_ENTRY ",game.name)
	return true

func touch(id:int,at:Vector2,down:bool,canceled:=false):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=at
	e.pressed=down
	e.canceled=canceled
	root.push_input(e,true)

func drag(id:int,at:Vector2,delta:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=at
	e.relative=delta
	root.push_input(e,true)

func click(id:String):
	if not hub.buttons.has(id):
		check(false,"missing "+id)
		return
	var b:Button=hub.buttons[id]
	check(not b.disabled,"enabled "+id)
	var center:=b.get_global_rect().get_center()
	touch(3,center,true)
	touch(3,center,false)
	await frames(4)

func layout(label:String):
	var boxes:Array=[]
	var area:Rect2=phone.area
	for id:String in phone.items:
		var b:Button=phone.items[id]
		var r:=b.get_global_rect()
		check(area.grow(2.).encloses(r),label+" safe "+id)
		check(b.size.x>=40. and b.size.y>=40.,label+" usable touch "+id)
		boxes.append([id,r])
	for id in phone.rails:
		var bar:HSlider=phone.rails[id]
		check(area.grow(2.).encloses(bar.get_global_rect()),label+" slider safe "+id)
	for i in boxes.size():
		for j in range(i+1,boxes.size()):
			check(not boxes[i][1].intersects(boxes[j][1]),label+" nonoverlap "+str(boxes[i][0])+"/"+str(boxes[j][0]))

func shot(name:String):
	if not live or output.is_empty():return
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var image:=root.get_texture().get_image()
	if not image or image.is_empty():
		check(false,"frame "+name)
		return
	check(image.save_png(output+"/"+name+".png")==OK,"frame "+name)
	print("PHOTO_JOURNAL_FRAME ",name," ",image.get_size()," logical ",root.get_visible_rect().size)

func causal_snapshot()->Array:
	return [causal.db.tick,causal.db.seq,causal.db.generation,causal.db.events.duplicate(true),causal.db.archive.duplicate(true),causal.db.anchors.duplicate(true)]

func seed_events()->Dictionary:
	var region:String=causal.current_region()
	var m:=C.command("choice","life.alina.meet",region,"qa.journal.meet")
	m.visibility="public"
	var met:Dictionary=causal.submit_command(m)
	var report:=C.command("report","qa.journal.notice",region,"qa.journal.report")
	report.visibility="public"
	report.echo=true
	var parent:Dictionary=causal.submit_command(report)
	if not met.ok or not parent.ok:return {}
	var child:=C.command("choice","qa.journal.choice",region,"qa.journal.choice",1,[parent.event_id],"all")
	child.visibility="public"
	child.echo=true
	var affected:Dictionary=causal.submit_command(child)
	var reversible:=C.command("choice","qa.journal.undo",region,"qa.journal.undo")
	reversible.visibility="public"
	reversible.echo=true
	var undo:Dictionary=causal.submit_command(reversible)
	if not affected.ok or not undo.ok:return {}
	if not causal.restore_id(undo.event_id).ok:return {}
	return {"parent":parent.event_id,"child":affected.event_id,"undo":undo.event_id}

func run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_cmdline_user_args().has("--disposable"):
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--window="):
			var p:=arg.substr(9).split("x")
			root.size=Vector2i(int(p[0]),int(p[1]))
	if not await boot_actual():
		quit(1)
		return
	if live:
		root.disable_3d=false
		RenderingServer.render_loop_enabled=false
	await frames(5)
	# Open actual PhoneOS and camera on the production scene. Physical phone
	# uses its own surface; choose existing buttons before the lens transfers it.
	hub.open("phone")
	await frames(4)
	phone=hub.surface
	phone.activate("app/gallery")
	await frames(3)
	var original:Camera3D=root.get_camera_3d()
	var original_transform:=original.global_transform
	var original_fov:=original.fov
	var old_hour:float=director.light.hour
	var old_weather:String=director.light.forecast
	phone.activate("lens")
	await frames(5)
	check(phone.active=="lens" and paused and phone.lens.view!=original and root.get_camera_3d()==phone.lens.view,"actual paused borrowed camera")
	if phone.active!="lens":quit(1);return
	var stable:=causal_snapshot()
	var clock_before:float=game.get_node("Climate").clock.seconds
	await click("framing")
	await shot("photo_initial")
	layout("photo")
	if not baseline:
		check(phone.lens.photo_token>0 and director.photo.token==phone.lens.photo_token,"real visual override lease")
		check(phone.rails.has("photo/hour"),"actual civil-time visual rail")
		check(not phone.rails.has("photo/dof") and not phone.rails.has("photo/ev") if RenderingServer.get_current_rendering_method()=="gl_compatibility" else true,"unsupported optical controls gated on renderer")
		var initial:Vector3=phone.lens.view.global_position
		await click("step1")
		check(phone.lens.view.global_position.distance_to(initial)>.3,"real borrowed camera movement")
		check(original.global_transform==original_transform,"original camera unchanged")
		await click("photo/focal/50")
		check(is_equal_approx(phone.lens.view.fov,rad_to_deg(2.*atan(12./50.))),"real focal FOV")
		await click("photo/weather/clear")
		check(director.light.forecast=="clear","actual visual clear")
		await click("photo/weather/blizzard")
		check(director.light.forecast=="blizzard","actual visual blizzard")
		await click("photo/weather/rain")
		check(director.light.forecast=="rain","actual visual rain")
		var rail:HSlider=phone.rails.get("photo/hour")
		if rail:
			var pos:=rail.get_global_rect().get_center()
			touch(9,pos,true)
			drag(9,pos+Vector2(rail.size.x*.24,0),Vector2(rail.size.x*.24,0))
			touch(9,pos+Vector2(rail.size.x*.24,0),false)
			await frames(3)
			check(is_equal_approx(director.light.hour,rail.value),"actual visual-hour touch drag")
			var kept:=rail.value
			touch(8,pos,true)
			drag(8,pos-Vector2(rail.size.x*.2,0),Vector2(-rail.size.x*.2,0))
			touch(8,pos-Vector2(rail.size.x*.2,0),false,true)
			await frames(2)
			check(is_equal_approx(rail.value,kept) and is_equal_approx(director.light.hour,kept),"canceled slider restores actual visual value")
		check(causal_snapshot()==stable and game.get_node("Climate").clock.seconds==clock_before,"photo edits no ledger/world clock writes")
		check(not director.photo.data.get("freeze",false) and not director.fx.hold,"ordinary photo has no forced chrono halo")
		await click("photo/hide")
		check(phone.lens.controls_hidden and not phone.rails.has("photo/hour"),"HUD hide leaves exit")
		await click("photo/hide")
		check(not phone.lens.controls_hidden and phone.rails.has("photo/hour"),"HUD restore")
		await shot("photo_controls")
	if live and not output.is_empty() and not baseline:
		var count:int=phone.album.files.size()
		phone.activate("shoot")
		await frames()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		await frames(6)
		check(phone.active=="gallery" and phone.album.files.size()==count+1,"actual gallery capture")
		if phone.album.files.size():
			var file:String=phone.album.files[0]
			var metadata:Dictionary=phone.album.metadata(file)
			var image:=Image.load_from_file(phone.album.folder+file)
			check(image!=null and image.get_size()==Vector2i(512,288),"actual gallery image 512×288")
			check(metadata.get("free_camera")==true and metadata.get("evidence")==false and metadata.get("weather")=="Дождь","actual visual photo tags")
			if image: image.save_png(output+"/gallery_capture.png")
	else:
		await click("back")
	check(root.get_camera_3d()==original and original.fov==original_fov and original.global_transform==original_transform,"original camera restored")
	check(director.photo.token==0 and director.light.hour==old_hour and director.light.forecast==old_weather,"visual weather/time restored")
	hub.close()
	await frames(5)
	check(not paused,"phone closed releases pause")
	if OS.get_cmdline_user_args().has("--photo-only"):
		print("PHOTO_JOURNAL_QA window=",root.size," baseline=",baseline," checks=",checks," failures=",failures," photo_only=true")
		quit(1 if failures else 0)
		return
	# Real journal route. Create explicit QA-only fixture just before the
	# journal so its echoed restore does not contaminate the actual photo.
	var fixture:=seed_events()
	check(not fixture.is_empty(),"real QA causal commands")
	if fixture.is_empty():quit(1);return
	await frames(4)
	var hud=game.get_node("MissionHUD")
	var before_hud:bool=hud.visible
	hub.open("people")
	await frames(3)
	phone=hub.surface
	var before:=causal_snapshot()
	check(paused,"journal pause")
	if not baseline:check(not hud.visible,"journal exclusively owns visible modal")
	await click("app/events")
	if not baseline:
		for i in phone.journal.displayed.size():
			if phone.journal.displayed[i].get("event_id")==fixture.child and phone.items.has("journal/event/"+str(i)):
				await click("journal/event/"+str(i))
				break
	await shot("journal_events")
	layout("journal")
	if not baseline:
		var journal=phone.journal
		check(not journal.contacts.is_empty() and journal.contacts.any(func(v):return v.title=="Алина"),"real encountered contact")
		check(journal.chronology.any(func(v):return v.event_id==fixture.parent),"actual ledger event")
		check(journal.chronology.any(func(v):return v.event_id==fixture.child and v.causes.has(fixture.parent)),"actual cause link")
		check(journal.chronology.any(func(v):return v.event_id==fixture.undo and v.status in ["undone","archived"]),"actual undone or retained archive status")
		print("JOURNAL_ACTUAL ledger=",causal.db.events.size()," visible=",journal.chronology.size()," archive=",journal.archive.size()," cause=",fixture.parent," child=",fixture.child)
		await click("app/archive")
		check(journal.archive.any(func(v):return v.event_id==fixture.undo),"actual echo archive")
		await click("app/seams")
		check(phone.active=="seams","seams honest read-only page")
		await click("app/contacts")
		check(phone.active=="contacts","real contacts tab")
		check(causal_snapshot()==before,"all journal tabs read-only ledger")
	await click("back")
	check(not paused and not hub.visible,"journal exit")
	if not baseline:check(hud.visible==before_hud,"journal restores previous HUD presentation")
	print("PHOTO_JOURNAL_QA window=",root.size," baseline=",baseline," checks=",checks," failures=",failures)
	quit(1 if failures else 0)

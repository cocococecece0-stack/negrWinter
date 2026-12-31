extends "res://tools/living_v4/cascade.gd"
## Disposable real relationships and an archived memory. Only presentation
## setup/time jumps are scripted; state changes use the production owner.
var physical_adapter
func screen_click(key:String):
	var handset=hub.surface
	var button:Button=handset.items[key]
	var mesh:MeshInstance3D=physical_adapter.model.get_screen_mesh()
	var aabb:=mesh.get_aabb()
	var uv:=button.get_global_rect().get_center()/Vector2(physical_adapter.display.size)
	var p2:Vector2=root.get_camera_3d().unproject_position(mesh.to_global(Vector3(aabb.position.x+uv.x*aabb.size.x,aabb.end.y-uv.y*aabb.size.y,0.)))
	for state in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=17
		ev.position=p2
		ev.pressed=state
		root.push_input(ev,true)
	await ticks(24)

func open_phone():
	hub.open("phone")
	await ticks(24)
	physical_adapter=hub.physical_phone
	assert(physical_adapter and physical_adapter.shown and not paused)
func capture_real(tag:String):
	if images.is_empty() or DisplayServer.get_name()=="headless": return
	root.disable_3d=false
	await ticks(6)
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	await ticks(2)
	var img:=root.get_texture().get_image()
	assert(not img.is_empty() and img.save_jpg(images+"/"+tag+".jpg",.94)==OK)
	print("PHYSICAL_STORY_FRAME ",tag," ",img.get_size())
	root.disable_3d=true

func memory_action(prefix:String)->String:
	await open_phone()
	await screen_click("app/echo")
	var phone=hub.surface
	for i in phone.stream.size():
		if phone.entry.id.begins_with(prefix+"."): break
		await screen_click("next")
	assert(phone.entry.id.begins_with(prefix+"."))
	await screen_click("chrono")
	assert(phone.pending and not paused)
	var token:String=phone.pending
	var generation:String=str(core.db.generation)
	var region:String=core.current_region()
	var tick_before:int=core.db.tick
	await ticks(48)
	assert(core.db.tick>tick_before and phone.pending==token,"Live token reading delay")
	assert(core.echo_options().any(func(r): return r.id==token),"Live token expired during reading")
	await screen_click("confirm")
	assert(not paused and not hub.visible)
	assert(not core.echo_apply(token,generation,region,true),"Confirmed token reused")
	await ticks(6)
	return token

func _run():
	assert(OS.is_debug_build() and "--disposable" in OS.get_cmdline_user_args() and not OS.get_environment("XDG_DATA_HOME").is_empty())
	await launch()
	core=demo.causal
	manager=core.get_node("Neighborhood")
	hub=touch.overlay.hub
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(18)
	demo.world.transient=false
	await meet("alina",Vector3.FORWARD*1.55)
	assert(not issues and perform("alina","invite"))
	core.db.advance(25.)
	assert(perform("alina","visit") or perform("alina","remote"))
	assert(perform("alina","reply"))
	core.db.advance(181.)
	images=OS.get_environment("NW_PHONE_MEDIA")
	await open_phone()
	assert(not hub.surface.ports.records("spark").is_empty())
	await capture_real("05_morozov_phone")
	await screen_click("app/spark")
	assert(hub.surface.entry.id.begins_with("life.alina.") and hub.surface.entry.known)
	await capture_real("06_spark_alina_real")
	hub.close()
	assert(perform("alina","pair"))
	await to_flat()
	await memory_action("mark")
	var stale_macro:String=""
	for candidate in core.echo_options():
		if candidate.id.begins_with("macro."): stale_macro=candidate.id
	assert(not stale_macro.is_empty())
	await memory_action("mark")
	assert(not core.echo_apply(stale_macro,str(core.db.generation),core.current_region(),true),"Replaced checkpoint accepted stale token")
	assert(perform("alina","dinner"))
	await ticks(5)
	var old_gen:int=core.db.generation
	await memory_action("macro")
	assert(core.db.generation>old_gen and manager.life.event("alina","dinner").is_empty())
	await open_phone()
	await screen_click("app/echo")
	var archive:Dictionary=hub.surface.entry
	assert(archive.id.begins_with("life.echo.") and archive.chrono_persistent)
	await capture_real("07_echo_archived_real")
	hub.close()
	print("PHYSICAL_PHONE_STORY_PASS actual Alina courtship offer / archived dinner / generation ",core.db.generation)
	quit()

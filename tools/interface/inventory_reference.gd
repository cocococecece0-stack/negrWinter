extends SceneTree
## Visual/functional lease of the real shipping inventory. The only fixture
## is awarding the six existing gift IDs in a disposable save, not UI rows.
const C=preload("res://native/core/causal_v4/contract.gd")
var out:=OS.get_environment("INVENTORY_SHOTS")
var failed:=0
func _initialize():call_deferred("run")
func verify(ok:bool,what:String):
	if not ok:
		failed+=1
		printerr("FAIL "+what)
func frames(n:=3):
	for i in n: await process_frame
func tap(menu,id:String):
	verify(menu.items.has(id),"control "+id)
	if not menu.items.has(id):return
	var b:Control=menu.items[id]
	var pos:=b.get_global_rect().get_center()
	for down in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.index=4
		event.pressed=down
		event.position=pos
		root.push_input(event,true)
		await frames(1)
	await frames()
func shot(name:String):
	if out.is_empty():return
	for i in 2:
		await frames(2)
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
	var pic:=root.get_texture().get_image()
	verify(pic and pic.save_jpg(out+"/"+name+".jpg",.95)==OK,"shot "+name)
func layout(menu):
	var taken:=[]
	for id in menu.items:
		var box:Rect2=menu.items[id].get_global_rect()
		verify(menu.area.grow(2).encloses(box),"safe "+id)
		for prev in taken:verify(not box.intersects(prev),"overlap "+id)
		taken.append(box)
	verify(menu.get_children().filter(func(n):return is_instance_valid(menu.preview) and n==menu.preview).size()<=1,"one preview")
	print("LAYOUT ",menu.active," view=",root.size," safe=",menu.area.size," controls=",taken.size())
func run():
	if not OS.get_cmdline_user_args().has("--disposable") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2);return
	root.disable_3d=out.is_empty()
	change_scene_to_file("res://native/main.tscn")
	await frames(10)
	var game=current_scene
	var core=game.causal
	var hub=game.ui.hub
	if hub.visible:hub.close()
	var before_camera:=root.get_camera_3d()
	var before:int=core.db.seq
	game.ui.touch.press(KEY_I)
	await frames()
	verify(hub.page=="items" and paused,"real I opens")
	var menu=hub.surface
	await tap(menu,"app/pocket")
	verify(menu.entry.is_empty(),"fresh pocket empty")
	layout(menu)
	await tap(menu,"app/clues")
	verify(not menu.entry.is_empty(),"actual starting letter")
	layout(menu)
	await shot("letter")
	hub.close()
	var gifts:=["bread","sail","cup","chain","print","signal"]
	for gift in gifts:
		verify(core.submit_command(C.command("item","gift."+gift,"ATLAS","inventory.qa."+gift)).ok,"causal fixture "+gift)
	verify(core.db.pin("gift.chain"),"actual anchored item fixture")
	verify(core.world.save_world(),"persist fixture")
	game.ui.touch.press(KEY_I)
	await frames()
	menu=hub.surface
	verify(menu.stream.size()==6,"all six actual gift rows")
	layout(menu)
	var seq:int=core.db.seq
	await tap(menu,"item/3")
	verify(menu.entry.id=="life.pocket.vera" and menu.entry.pinned,"pinned actual gift")
	verify(menu.preview!=null,"real staged model")
	await shot("chain")
	var turn:Vector2=menu.turn
	var position:Vector2=menu.inspect_rect.get_center()
	var e:=InputEventScreenTouch.new()
	e.position=position;e.index=9;e.pressed=true
	root.push_input(e,true)
	var d:=InputEventScreenDrag.new()
	d.index=9;d.position=position+Vector2(65,12);d.relative=Vector2(65,12)
	root.push_input(d,true)
	e.position=d.position;e.pressed=false
	root.push_input(e,true)
	await frames(3)
	verify(menu.turn!=turn,"drag changed model rotation")
	verify(seq==core.db.seq,"rotate not an item event")
	await shot("chain_rotated")
	await tap(menu,"item/2")
	verify(not menu.entry.get("pinned",false),"no false anchor badge")
	await shot("cup")
	await tap(menu,"inspect")
	verify(menu.enlarged and seq==core.db.seq,"read-only details")
	await tap(menu,"app/clothing")
	verify(menu.entry.is_empty(),"unavailable wardrobe")
	layout(menu)
	await shot("wardrobe")
	await tap(menu,"app/trunk")
	verify(menu.entry.is_empty() and menu.preview==null,"unavailable trunk")
	layout(menu)
	await tap(menu,"back")
	verify(not hub.visible and not paused and root.get_camera_3d()==before_camera,"returns same camera")
	verify(core.db.seq==seq and before<seq,"no new inventory mutations from UI")
	print("INVENTORY_REFERENCE_RESULT errors=",failed," version=",Engine.get_version_info().string," view=",root.size," gifts=",gifts.size())
	game.queue_free()
	await frames(4)
	quit(1 if failed else 0)

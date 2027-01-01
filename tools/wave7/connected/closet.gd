extends SceneTree
const Ap=preload("res://native/interface/equipment/appearance.gd")
const Session=preload("res://native/interface/session.gd")
var flags:=OS.get_cmdline_user_args()
var scene
var hub
var motion
var w

func _initialize():
	if not OS.is_debug_build() or "--disposable" not in flags or not OS.get_environment("XDG_DATA_HOME").contains("campaign-"):
		quit(2)
		return
	call_deferred("run")

func frames(n:int):
	for i in n: await process_frame

func wait_for(check:Callable):
	var limit:=Time.get_ticks_msec()+110000
	while not check.call():
		assert(Time.get_ticks_msec()<limit)
		OS.delay_msec(2)
		await process_frame

func boot(resume:bool):
	root.disable_3d=true
	root.size=Vector2i(2436,1125) if resume else Vector2i(960,444)
	assert(change_scene_to_file("res://native/core/boot/BootShell.tscn")==OK)
	await scene_changed
	var shell=current_scene
	await wait_for(func():return shell.front and shell.phase==shell.Phase.MENU)
	var record:Dictionary=shell.front.active_record
	print("BOOT record=",record.state," root=",root.size," canvas=",root.get_visible_rect().size)
	if resume:
		assert(record.state=="ok")
		shell.front.choose("continue")
	else:
		assert(record.state=="empty")
		shell.front.choose("new")
		shell.front.choose("confirm")
	await wait_for(func():return current_scene and current_scene.scene_file_path=="res://native/main.tscn" and current_scene.ready_to_play and current_scene.ui.menu=="")
	await frames(9)
	scene=current_scene
	hub=scene.ui.hub
	motion=scene.get_node("MotionV2")
	w=scene.causal.world

func tap(key:String):
	var b:Button=hub.surface.items[key]
	assert(not b.disabled and b.is_visible_in_tree())
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.pressed=down
		e.index=4
		e.position=b.get_global_rect().get_center()
		root.push_input(e,true)
	await frames(2)

func layout():
	var ui=hub.surface
	for a in ui.items:
		var box:Rect2=ui.items[a].get_global_rect()
		assert(ui.area.grow(1).encloses(box),a+" bounds "+str(box))
		for b in ui.items:
			if a!=b:assert(not box.grow(-1.).intersects(ui.items[b].get_global_rect()),a+" overlaps "+b)

func wear():
	var previous=root.get_camera_3d()
	var actor=motion.body.actor
	var id:String=motion.body.outfit
	for j in 2:
		hub.open("wardrobe")
		await frames(3)
		assert(hub.surface.leased and root.get_camera_3d()==hub.surface.camera)
		layout()
		for i in 5:
			await tap("card/"+str(i))
			assert(motion.body.outfit==hub.surface.records[i].id and actor==motion.body.actor)
		assert(motion.body.wings and motion.body.wings.visible)
		await tap("card/1")
		assert(not motion.body.wings.visible)
		if j==0:
			assert(motion.body.outfit=="harbor" and Ap.read(w).equipped_outfit_id=="")
			hub.close()
			await frames(3)
			assert(motion.body.outfit==id and root.get_camera_3d()==previous)
	await tap("wear")
	assert(Ap.read(w).equipped_outfit_id=="harbor")
	await tap("category/extras")
	var ui=hub.surface
	layout()
	await tap("card/0")
	await tap("wear")
	assert(motion.body.slots.visor=="visor0")
	await tap("next")
	assert(ui.first>0)
	await tap("category/shoes")
	assert(ui.records.size()==1 and ui.items.wear.disabled)
	await tap("back")
	await frames(3)
	assert(not hub.visible and not paused and root.get_camera_3d()==previous and not motion.borrowed)
	print("WARDROBE confirmed=",Ap.read(w)," actor=",actor.get_instance_id())

func run():
	var resume:bool="--resume" in flags
	await boot(resume)
	if not resume:
		await wear()
		assert(scene.save_game())
	else:
		assert(motion.body.outfit=="harbor" and motion.body.slots.visor=="visor0")
		var before:Dictionary=Ap.read(w)
		var old:Dictionary=w.extra_fields.duplicate(true)
		w.extra_fields[Ap.KEY]={"version":77}
		assert(not Ap.commit(scene,before) and w.extra_fields[Ap.KEY].version==77)
		w.extra_fields=old
		scene.command(KEY_M)
		scene.command(KEY_8)
		await scene_changed
		await frames(9)
		scene=current_scene
		motion=scene.get_node("MotionV2")
		w=scene.world
		assert(motion.body.outfit=="harbor" and motion.body.slots.visor=="visor0")
		if not scene.transit.opened:scene.transit.toggle()
		scene.transit.choose(0)
		await frames(32)
		assert(motion.body.outfit=="harbor" and motion.body.chosen=="harbor")
		w.create_checkpoint()
		var items:=JSON.stringify(w.causal.projections.get("item",{}))
		w.restore_checkpoint()
		await frames(8)
		assert(Ap.read(w)==before and motion.body.outfit=="harbor" and items==JSON.stringify(w.causal.projections.get("item",{})))
		print("TRANSFER region=",motion.region_id()," retained=",motion.body.outfit," rollback=true")
	if not resume:
		hub.open("wardrobe")
		await frames(3)
		await tap("card/3")
		assert(hub.surface.fitting)
	unload_current_scene()
	await frames(14)
	print("CLOSET_PASS resume=",resume)
	quit()

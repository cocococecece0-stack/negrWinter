extends "res://tools/wave7/connected/closet.gd"
## Historical writer output is copied here by run.py. Damage only the
## disposable primary after a complete backup and copy it via Session.recover.
func run():
	root.disable_3d=true
	var home:=OS.get_environment("XDG_DATA_HOME")
	assert(home.get_file()=="fresh" and home.get_base_dir().get_file().begins_with("w4-fixture-campaign-w7-"))
	assert(ProjectSettings.globalize_path("user://").begins_with(home+"/"))
	root.size=Vector2i(960,444)
	assert(Session.inspect(0).state=="ok")
	var raw:String=Session.inspect(0).sector
	var original:=FileAccess.get_sha256(raw)
	assert(original!="" and not JSON.parse_string(FileAccess.get_file_as_string(raw)).has(Ap.KEY))
	assert(Session.select(0))
	assert(Session.expedition(self)==OK)
	await scene_changed
	await frames(15)
	scene=current_scene
	w=scene.world
	assert(w.progress.release_fixture in ["PR92","PR99"])
	var marker:String=w.progress.release_fixture
	scene.get_node("MissionHUD").explore()
	motion=scene.get_node("MotionV2")
	hub=scene.get_node("TouchControls").overlay.hub
	assert(Ap.read(w).equipped_outfit_id=="")
	# Enter the playable district via the production destination selector.
	if not scene.transit.opened:scene.transit.toggle()
	scene.transit.choose(0)
	await frames(32)
	assert(scene.player.is_physics_processing() and scene.districts.district==0)
	hub.open("wardrobe")
	await frames(4)
	assert(hub.surface.leased)
	await tap("card/3")
	await tap("wear")
	await tap("back")
	assert(motion.body.chosen=="vesper" and w.progress.release_fixture==marker)
	assert(FileAccess.get_sha256(raw+".original")==original)
	for dest in [0,8,9,10,0]:
		if not scene.transit.opened:scene.transit.toggle()
		scene.transit.choose(dest)
		await frames(20)
		assert(scene.districts.district==dest and motion.body.outfit=="vesper")
		assert(w.save_world() and w.load_world() and Ap.read(w).equipped_outfit_id=="vesper")
		print("CITY ",marker," district=",dest," cut=",motion.body.outfit)
	assert(w.save_world())
	unload_current_scene()
	await frames(15)
	var tmp:=FileAccess.open(raw,FileAccess.WRITE)
	assert(tmp and tmp.store_string("{"))
	tmp.close()
	var record:Dictionary=Session.inspect(0)
	assert(record.state=="backup" and record.sector.ends_with(".bak"))
	var backup:=FileAccess.get_sha256(record.sector)
	var recovered:=Session.recover(record)
	assert(recovered==1 and Session.select(recovered) and Session.inspect(recovered).state=="ok")
	assert(Session.expedition(self)==OK)
	await scene_changed
	await frames(15)
	scene=current_scene
	motion=scene.get_node("MotionV2")
	w=scene.world
	assert(w.progress.release_fixture==marker and w.save_slot=="slot_02" and motion.body.outfit=="vesper" and motion.body.chosen=="vesper")
	assert(w.save_world() and FileAccess.get_sha256(record.sector)==backup and FileAccess.get_file_as_string(raw)=="{")
	assert(Session.inspect(2).state=="empty")
	unload_current_scene()
	await frames(14)
	print("MIGRATION_PASS ",marker," original=true regions=4 recovered=slot_02")
	quit()

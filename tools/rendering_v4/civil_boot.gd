extends "res://tools/rendering_v4/route.gd"
## Production scenic title. Run without --resume first, then keep that exact
## disposable XDG_DATA_HOME for the second process. No user slot is selected.
const Plan=preload("res://native/environment/synoptic.gd")
var resume:=false
var finished:=false
var campaign_file:="user://weather_qa_expected.json"

func until(test:Callable)->bool:
	var end:=Time.get_ticks_msec()+45000
	while Time.get_ticks_msec()<end:
		if test.call():return true
		# BootShell waits for a presented frame on graphical drivers. Sparse
		# raster instrumentation still needs to honour both handoff fences.
		if live and not RenderingServer.render_loop_enabled and Engine.get_process_frames()%12==0:
			RenderingServer.force_draw(false)
		OS.delay_msec(1)
		await process_frame
	return false

func boot():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-rv6-") and "--disposable" in args and "--title-menu" in args)
	resume="--resume" in args
	root.disable_3d=true
	var scene:String=ProjectSettings.get_setting("application/run/main_scene")
	assert(scene=="res://native/core/boot/BootShell.tscn")
	assert(change_scene_to_file(scene)==OK)
	assert(await until(func():return current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.MENU))
	var front=current_scene.front
	print("TITLE ",front.active_record)
	assert(front.active_record.state==("ok" if resume else "empty"))
	if resume:front.choose("continue")
	else:
		front.choose("new")
		front.choose("confirm")
	assert(await until(func():return current_scene and (current_scene.has_node("Mission") or (current_scene.scene_file_path=="res://native/main.tscn" and current_scene.ready_to_play and current_scene.ui.menu==""))))
	if not current_scene.has_node("Mission"):
		game=current_scene
		await wait(10)
		director=game.get_node("RenderV4")
		print("ATLAS_TIME ",game.causal.db.tick," ",director.light.star_hour," ",director.light.chosen)
		assert(absf(Plan.hour(float(game.causal.db.tick)/60.)-director.light.star_hour)<.01)
		game.command(KEY_M)
		assert(game.ui.menu=="map")
		game.command(KEY_8)
	assert(await until(func():return current_scene and current_scene.has_node("Mission") and is_instance_valid(current_scene.player)))
	await wait(14)
	game=current_scene
	city=game.districts
	director=game.get_node("RenderV4")
	print("EXPEDITION ",game.scene_file_path," ",game.world.save_slot," ",game.world.transient," ",game.causal.db.tick)
	assert(not game.world.transient and not paused)

func unlock():
	# Only this disposable test profile opens the existing progression gates.
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.get_node("MissionHUD").explore()
	city.signals=255
	game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)

func journey():
	var c=director.climate
	var w=game.world
	var db=game.causal.db
	assert(c.clock.timeline==db)
	if resume:
		var expected=JSON.parse_string(FileAccess.get_file_as_string(campaign_file))
		print("RECOVER ",expected," -> ",db.tick," ",c.forecast.outlook(0))
		assert(w.progress.front_seed==expected.seed and db.tick>=expected.tick and db.tick-expected.tick<300)
		assert(c.forecast.serial==expected.slot and c.forecast.cells[0].id==expected.id)
		assert(absf(c.forecast.outlook(0).remaining_s-expected.left)<5.)
		assert(absf(c.state.film_mm[0]-expected.film)<.02)
		finished=true
		return
	unlock()
	assert(city.travel(0))
	await wait(8)
	var t:int=db.tick
	await wait(35)
	assert(db.tick>t and absf(c.clock.seconds-float(db.tick)/60.)<.04)
	paused=true
	var token:int=director.begin_photo({"preset":"aurora","hour":23.9,"blend":0.})
	var snapshot:=JSON.stringify(w.progress)
	var cursor:int=db.tick
	await wait(11)
	assert(token and director.light.chosen=="aurora" and director.end_photo(token))
	await wait(58)
	assert(snapshot==JSON.stringify(w.progress) and db.tick==cursor and director.light.forecast=="")
	paused=false
	await wait(5)
	var changes:=0
	for i in [8,9,10,0,9,8,10,9,0,10,8,0]:
		assert(city.travel(i))
		await wait(14)
		var band:int=[0,8,9,10].find(i)
		assert(director.zone==Plan.PLACES[band] and c.state.region==band)
		assert(not c.automatic_id.is_empty() and director.light.chosen==c.forecast.cells[band].id)
		if i==10:assert(director.light.star_hour>20. or director.light.star_hour<3.)
		else:assert(absf(Plan.hour(float(db.tick)/60.)-director.light.star_hour)<.01)
		print("CROSS ",changes," ",director.zone," ",db.tick," ",director.light.chosen," ",c.state.wetness)
		changes+=1
	# Advance the *test slot's* own ledger, never an independent render timer.
	while c.forecast.phase_s<55.:
		db.advance(.45)
		await wait(1)
	var checkpoint:int=db.tick
	var slot:int=c.forecast.serial
	var ice:float=c.state.ice_mm
	w.create_checkpoint()
	var forced:int=(c.weather.mode+1)%3
	c.weather.set_weather(forced)
	await wait(4)
	assert(c.automatic_id=="" and c.state.mode==forced)
	while c.forecast.serial==slot:
		db.advance(.45)
		await wait(1)
	await wait(4)
	assert(c.automatic_id!="" and c.state.mode==c.forecast.switch_for(0))
	w.restore_checkpoint()
	await wait(5)
	print("BRANCH ",checkpoint," ",db.tick," ",slot," ",c.forecast.serial," ",c.automatic_id)
	assert(absi(db.tick-checkpoint)<20 and c.forecast.serial==slot and c.automatic_id!="" and absf(c.state.ice_mm-ice)<.002)
	var record={"seed":w.progress.front_seed,"tick":db.tick,"slot":slot,"left":c.forecast.outlook(0).remaining_s,"id":c.forecast.cells[0].id,"film":c.state.film_mm[0]}
	var file=FileAccess.open(campaign_file,FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()
	assert(w.save_world())
	print("STORE ",record," travels ",changes)
	finished=true

func _run():
	await boot()
	assert(game and game.has_node("Mission"))
	await journey()
	assert(finished)
	unload_current_scene()
	await wait(12)
	print("CIVIL_BOOT_PASS ","resume" if resume else "new")
	quit()

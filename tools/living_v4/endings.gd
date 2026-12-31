extends "res://tools/campaign/journey.gd"
## Only QA positions the player. Keep the campaign's timings, interactions,
## branch/line checks and native ride. No writes to story flags or progression.
const Resolve=preload("res://native/campaign/resolution.gd")
var target:String
func meet(id:int):
	if target=="city_shadow" and id==2: await _stop(12026,34)
	await super.meet(id)

func _roof(a):
	var previous:=other
	if target=="city_shadow": other=true
	await super._roof(a)
	other=previous

func enter(resume:=false):
	if resume: game.return_to_city()
	else: assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames(5)
	var touch=current_scene.ui.touch
	touch.press(KEY_M)
	touch.press(KEY_8)
	await frames(6)
	bind()

func say(event:String,choice:=0,cancel_first:=false):
	if event=="mirror" and target=="echo_loop":
		await super.say(event,choice,cancel_first)
		var tower=c.night_city.tower
		await arrive(tower.to_global(tower.ARCHIVE+Vector3.UP))
		await super.say("letter")
		return
	if event=="credits":
		assert(Resolve.committed(save.data)==target)
		await sync()
		var saved:=JSON.stringify(save.data)
		await extra()
		await button("CH1")
		await frames(5)
		var film=game.get_node("CutsceneDirector")
		assert(film.key==target and film.mode=="scene")
		if target=="warm_morning":
			for i in 45*rate:
				if film.mode=="": break
				await process_frame
		else: film.stop("skip")
		await frames(6)
		assert(film.mode=="" and not paused and saved==JSON.stringify(save.data))
		print("RESOLVED ",target," ",save.data.paths," letter=",save.flag("letter"))
	await super.say(event,choice,cancel_first)
	if event=="visit":
		assert(save.id()=="free" and save.flag("visit_3"))
		var provider=game.causal.get_node("Neighborhood")
		var ctx:Dictionary=provider.context()
		var model:Dictionary=provider.ui_snapshot(ctx)
		var ids:=[]
		for entry in model.messages:
			if entry.id.begins_with("life.ticket.after"): ids.append(entry.id)
		assert(ids.size()==2 and model.postgame)
		var req:={"request_id":"end."+target,"slot":ctx.slot,"region_id":ctx.region_id,"timeline_id":model.timeline_id,"target_ref":ids[0],"kind":"reply"}
		assert(provider.ui_request(req).status=="accepted")
		assert(provider.ui_request(req).get("duplicate")==true)
		req.request_id+=".other"
		req.target_ref=ids[1]
		assert(provider.ui_request(req).status=="rejected")
		assert(provider.life.event("ticket",target).amount==0 and save.id()=="free")
		assert(game.world.save_world())
		var disk:Dictionary=game.world._read_valid_save(game.world._save_path())
		assert(disk.progress.return_ticket_v1.paths.finale_id==target)
		print("POSTGAME ",target," responses=2 committed=1 persisted=true")

func _run():
	assert(OS.is_debug_build())
	for value in flags:
		if value in Resolve.TITLES: target=value
	assert(target in Resolve.TITLES)
	together=target=="warm_morning"
	other=target in ["memory_price","echo_loop"]
	await super._run()

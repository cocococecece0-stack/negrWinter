extends "res://tools/animation_v2/entry.gd"
const Looks=preload("res://native/actors/looks.gd")
func run():
	assert(args.has("--disposable") and args.has("--touch") and not FileAccess.file_exists("user://tide.cfg"))
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await ticks(7)
	var g=current_scene
	g.ui.toggle("")
	var v=g.get_node_or_null("MotionV2")
	if not baseline:
		assert(v.body.actor.rig.get_bone_count()==69)
		var id=v.body.actor.get_instance_id()
		for cut in Looks.Catalog.outfits:
			assert(v.wardrobe(cut,{"pack":"pack1","scarf":"scarf0","visor":"visor1"}))
			await ticks(3)
			assert(id==v.body.actor.get_instance_id() and v.body.outfit==cut)
			assert(v.body.actor.rig.find_bone("hand_r")>=0)
			assert(v.body.lower and v.body.scarf.size()==4)
			print("LOOK ",cut," pieces=",v.body.parts.size()," bones=",v.body.actor.rig.get_bone_count())
		assert(not v.wardrobe("missing"))
		assert(v.wardrobe("") and not Looks.warm("frost","absent",{}))
		assert(v.borrow_camera("photo") and v.borrow_camera("photo") and not v.borrow_camera("climb"))
		v.release_camera("bad")
		assert(v.borrowed=="photo")
		v.release_camera("photo")
		assert(not v.borrowed)
	g.ui.touch.press(KEY_M)
	g.ui.touch.press(KEY_8)
	await ticks(12)
	g=current_scene
	g.world.transient=true
	g.mission._set_stage(3)
	g.mission._process(.016)
	g.get_node("MissionHUD").explore()
	var d=g.districts
	var p=g.player
	d.signals=255
	g.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	var seen:={}
	v=g.get_node_or_null("MotionV2")
	var actor_id:int=v.body.actor.get_instance_id() if v else -1
	for zone in [0,1,2,3,4,5,6,7,8,9,10,0]:
		assert(d.travel(zone))
		await ticks(16)
		var actual:={}
		var visible:=0
		for actor in g.find_children("*","Node3D",true,false):
			if not actor.has_meta(&"look_id"):continue
			var k=actor.get_meta(&"look_id")
			actual[k]=actual.get(k,0)+1
			seen[k]=true
			if actor.is_visible_in_tree():visible+=1
		print("CITY ",zone," at=",p.position," cast=",actual," shown=",visible," nodes=",get_node_count()," static=",OS.get_static_memory_usage())
		if not v:continue
		var cut:String={8:"harbor",9:"monsoon",10:"vesper"}.get(zone,"frost")
		assert(v.body.outfit==cut and actor_id==v.body.actor.get_instance_id())
		assert(v.body.actor.rig.get_bone_count()==69 and v.body.lower!=null)
		assert(p.viewmodel.arms[0].has_node("Chrono") and p.viewmodel.arms[1].has_node("SleeveRight"))
		assert(v.body.actor.global_position.distance_to(p.global_position-Vector3.UP*.9)<.1)
		if zone in [0,8,9,10]:
			p.toggle_view()
			await ticks(12)
			assert(p.shoulder.enabled)
			p.toggle_view()
			await ticks(4)
			assert(v.body.last_mode==1)
	print("TOTAL ",seen.size()," ",seen.keys())
	if not baseline:
		for key in Looks.PARTNERS:
			var row=Looks.portrait(key)
			assert(row.visible and load(row.icon) is Texture2D)
		assert(not Looks.portrait("missing").visible)
		assert(seen.size()==12)
	g.queue_free()
	await ticks(10)
	print("WORLD_PASS ",get_node_count())
	quit()

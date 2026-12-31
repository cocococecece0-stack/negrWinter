extends "res://tools/animation_v2/entry.gd"
const Kit=preload("res://native/arsenal/kit.gd")
## Test double for 01e1b7e command validation. Never installed by a game scene.
class Ledger:
	extends Node
	var ABI:String:
		get:return "nw.causal/4.1"
	signal rewind_started(tx)
	signal rewind_finished(tx)
	var rows:={}
	var owned:=false
	func get_projection(domain,id):
		return {"value":int(owned)} if domain=="item" and id==Kit.CATCHER else {}
	func submit_command(cmd):
		if cmd.kind=="item":
			assert(cmd.owner_system=="inventory" and cmd.target_ref==Kit.CATCHER)
			owned=cmd.amount>0
			return {"ok":true,"event_id":"e."+cmd.idempotency_key}
		assert(cmd.owner_system=="damage" and cmd.kind=="impact" and cmd.region_id=="ATLAS")
		assert(cmd.target_ref=="atlas.guardian" and cmd.size()==8)
		if rows.has(cmd.idempotency_key) and rows[cmd.idempotency_key]!=cmd:return {"ok":false}
		rows[cmd.idempotency_key]=cmd.duplicate(true)
		return {"ok":true,"event_id":"e."+cmd.idempotency_key}

func run():
	assert(args.has("--disposable") and args.has("--touch") and not FileAccess.file_exists("user://tide.cfg"))
	for old in [1,2,3,4,5,0,29,null]:
		var row:=Kit.migrate({"weapon":old,"xp":72,"stage":6,"ending":1,"seals":[0,1]})
		assert(not row.has("weapon") and row.xp==72 and row.stage==6 and row.seals==[0,1] and row.equipped=="")
		assert(row==Kit.migrate(row))
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await ticks(8)
	var g=current_scene
	g.ui.toggle("")
	var kit=g.kit
	assert(not kit.port.live() and g.weapon==1 and kit.snapshot(g).can_use)
	g.command(KEY_5)
	assert(g.weapon==1 and not kit.port.request("impact","../x","ATLAS","k").ok)
	g.command(KEY_3)
	g.ui.touch.press(KEY_F)
	await ticks(4)
	assert(kit.lit and kit.lamp.is_visible_in_tree())
	g.command(KEY_2)
	g.cool=0.
	g.command(KEY_F)
	await ticks(3)
	assert(kit.guarded>0. and not kit.lit and kit.shown=="guard")
	g.command(KEY_1)
	g.cool=0.
	g.command(KEY_J)
	g.command(KEY_F)
	assert(g.stage==0 and g.city.clock.visible and not kit.snapshot(g).can_use)
	g.command(KEY_J)
	g.command(KEY_F)
	assert(g.stage==1 and not g.city.clock.visible)
	var saved:int=g.xp
	g.profile.set_value("run","weapon",5)
	g.save_game()
	g.music.stop()
	OS.delay_msec(125)
	assert(reload_current_scene()==OK)
	await ticks(8)
	g=current_scene
	g.ui.toggle("")
	kit=g.kit
	assert(g.stage==1 and g.xp==saved and g.weapon==1 and not g.city.clock.visible)
	g.command(KEY_4)
	g.ui.touch.press(KEY_F)
	await ticks(hz*4)
	assert(g.stage==2 and g.city.clock.visible)
	g.stage=3
	g.travel(2)
	var core:=Ledger.new()
	g.add_child(core)
	core.add_to_group("causal_v4")
	kit.port.connect_scene(g)
	assert(kit.port.live()==core)
	g.command(KEY_5)
	assert(g.weapon==1)
	g.hero.position=g.car.to_global(Vector3(0,0,4))
	g.command(KEY_5)
	await ticks(2)
	assert(kit.locker=="take" and kit.gear.visible)
	g.cool=0.
	g.ui.touch.press(KEY_F)
	assert(core.owned and kit.available() and kit.slot==1)
	g.travel(2)
	g.command(KEY_5)
	await ticks(5)
	assert(g.weapon==5 and kit.gear.visible and kit.shown=="catcher")
	var before:int=g.boss_hp
	assert(not kit.contact(g,g.hero,"actor"))
	g.pitch=0.
	g.yaw=0.
	g.hero.position=g.boss.position+Vector3(0,-1.25,12)
	g.cam.position=g.hero.position+Vector3.UP*1.25
	g.cam.look_at(g.boss.position)
	var wall:=[AABB(g.boss.position+Vector3(-2,-2,4),Vector3(4,4,1)),g.city]
	g.city.solids.append(wall)
	assert(not kit.contact(g,g.boss,"occluded"))
	g.city.solids.pop_back()
	assert(kit.contact(g,g.boss,"once"))
	assert(not kit.contact(g,g.boss,"once"))
	assert(g.boss_hp==before-1 and kit.confirmed==1 and core.rows.size()==1)
	core.rewind_started.emit("example")
	assert(kit.slot==1 and not kit.port.request("impact","atlas.guardian","ATLAS","blocked").ok)
	core.rewind_finished.emit("example")
	assert(not kit.port.impact("atlas.guardian","ATLAS","once",g.boss.position,"catch").fresh)
	assert(core.rows.size()==1 and kit.confirmed==1)
	core.queue_free()
	await ticks(4)
	assert(not kit.port.live())
	g.stage=6
	g.travel(0)
	g.cool=0.
	g.command(KEY_5)
	g.command(KEY_F)
	assert(g.stage==6 and g.ui.menu=="log")
	g.command(KEY_J)
	g.command(KEY_4)
	g.command(KEY_F)
	assert(g.stage==7 and g.ending==1 and kit.slot==1)
	print("ACTIONS_PASS legacy=8 reload=1 slot=1 quiet=1 occlusion=1 duplicate=1 rewind=1")
	g.music.stop()
	OS.delay_msec(125)
	g.queue_free()
	await ticks(10)
	quit()

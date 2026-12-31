extends "res://tools/playability/layout.gd"
## Select the resident drones and exercise the same buttons as a device.
## No synthetic opponents, stage edits or special visibility masks.
const O=preload("res://native/interface/options.gd")
func run():
	root.disable_3d=true
	Engine.physics_ticks_per_second=30 if "--hz30" in OS.get_cmdline_user_args() else 60
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames(6)
	g=current_scene
	g.music.stop()
	OS.delay_msec(90)
	pad=g.ui.touch
	assert(not g.ui.aim.visible and g.drones.size()>=2)
	g.ui.toggle("")
	assert(g.kit.port.request("item",g.kit.CATCHER,"ATLAS","qa.focus.take").ok)
	g.command(KEY_5)
	assert(g.kit.can_lock(g))
	var at:=Vector2(620,350)
	finger(1,at,true)
	var drag:=InputEventScreenDrag.new()
	drag.index=1
	drag.position=at
	drag.relative=Vector2(-PI/.0043,-.30/.0043)
	root.push_input(drag,true)
	finger(1,at,false)
	await frames(12)
	assert(is_instance_valid(g.focus.candidate))
	pad.update_state()
	pad.press(pad.LOCK)
	var first=g.focus.locked
	assert(first in g.drones)
	await frames(18)
	assert(g.focus.locked==first)
	pad.press(pad.LOCK)
	assert(is_instance_valid(g.focus.locked) and g.focus.locked!=first)
	var xy:=point(pad.LOCK)
	finger(3,xy,true)
	await create_timer(.49,true,false,true).timeout
	# The device clock, not accelerated simulation ticks, drives long press.
	OS.delay_msec(445)
	finger(3,xy,false)
	assert(g.focus.locked==null)
	O.values.assist=0
	assert(g.focus.target(g)==null)
	O.values.assist=2
	var candidate=g.focus.target(g)
	assert(is_instance_valid(candidate))
	assert(not g.focus.clear_path(g,Vector3(0,8,-80),candidate.position))
	var old:float=g.yaw
	var attack:=point(KEY_F)
	finger(6,pad.center+Vector2(0,-90),true)
	finger(8,attack,true)
	drag.index=8
	drag.relative=Vector2(-25.,1.)
	drag.position=attack+drag.relative
	root.push_input(drag,true)
	assert(g.yaw>old and pad.held(KEY_F) and pad.pad.y<-.8)
	finger(8,attack,false)
	finger(6,pad.center,false)
	assert(not pad.held(KEY_F) and pad.pad==Vector2.ZERO)
	g.command(KEY_2)
	var slot:=point(KEY_Y)
	finger(4,slot,true)
	finger(4,slot-Vector2(70,0),false)
	assert(g.weapon==1)
	pad.press(KEY_I)
	assert(not g.ui.aim.visible and g.ui.menu=="hub" and g.ui.hub.page=="items")
	pad.press(KEY_ESCAPE)
	print("FOCUS_PASS ",Engine.physics_ticks_per_second," Hz acquire, stay, cycle, release, assist off, occlusion, attack drag, swipe")
	g.queue_free()
	await frames(8)
	quit()

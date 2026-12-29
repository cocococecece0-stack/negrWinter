extends SceneTree
## Run with --touch, in a disposable user directory. The hit boxes logged here
## are the ones used by native input, in logical 720-high landscape units.
const Glass = preload("res://native/mobile/skin.gd")
const SIZES := [Vector2i(1280,720),Vector2i(1559,720),Vector2i(1728,720),Vector2i(1280,960)]
var count := 0
var wrong := 0
var g
var pad
func _initialize(): call_deferred("run")
func frames(n:=3):
	for i in n: await process_frame
func check(label: String, size: Vector2, boxes: Dictionary, show: bool):
	var safe := Glass.bounds(size).grow(.02)
	for key in boxes:
		var r: Rect2 = boxes[key]
		if not safe.encloses(r) or minf(r.size.x,r.size.y)<84.48:
			print("INVALID ",label," ",size," ",key," ",r," safe=",safe)
			wrong+=1
		for other in boxes:
			if str(other)<str(key) and r.intersects(boxes[other]):
				print("CROSS ",label," ",size," ",key," ",r," ",other," ",boxes[other])
				wrong+=1
	if show: print("LAYOUT ",label," ",size," ",boxes)
	count+=1
func finger(i:int, p:Vector2, pressed:bool):
	var e:=InputEventScreenTouch.new()
	e.index=i
	e.position=p
	e.pressed=pressed
	root.push_input(e,true)
func point(key:int) -> Vector2:
	for b in pad.buttons:
		if b[1]==key: return b[0].get_center()
	assert(false,"Missing key "+str(key))
	return Vector2.ZERO
func run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_cmdline_user_args().has("--touch"):
		quit(2)
		return
	root.disable_3d=true
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_IGNORE
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames()
	g=current_scene
	pad=g.ui.touch
	g.hero.position=g.car.position+Vector3.RIGHT*2.2
	g.set_physics_process(false)
	for mode in ["walk","drive"]:
		for size in SIZES:
			root.content_scale_size=size
			await frames()
			for mirrored in [true,false]:
				for scale_id in [0,2,1]:
					pad.scale_id=scale_id
					pad.stick_on_right=mirrored
					pad.layout()
					var boxes := {}
					for b in pad.buttons:
						var label := OS.get_keycode_string(b[1]) if b[1]>=0 else str(b[1])
						if b[0].size.x==200 and b[1]==KEY_M: label="Radar"
						boxes[label]=b[0]
					if mode=="walk": boxes["Stick"]=Rect2(pad.center-Vector2.ONE*120,Vector2(240,240))
					check(mode,pad.size,boxes,not mirrored and scale_id==1)
		if mode=="walk":
			var entrance := point(KEY_E)
			finger(0,entrance,true)
			finger(0,entrance,false)
			for i in 72: g.move(1./60.)
			pad.update_state()
			assert(g.car.occupied and pad.driving)
	finger(0,point(pad.GAS),true)
	finger(1,point(KEY_RIGHT),true)
	finger(2,pad.size*.5,true)
	finger(3,point(KEY_SPACE),true)
	assert(pad.pad==Vector2(1,-1) and pad.held(-3) and pad.held(KEY_SPACE))
	var drag:=InputEventScreenDrag.new()
	drag.index=2
	drag.position=pad.size*.5+Vector2(103,0)
	drag.relative=Vector2(103,0)
	root.push_input(drag,true)
	assert(pad.drive.orbit.length()>.1)
	pad.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(pad.hands.is_empty() and pad.pad.is_zero_approx() and pad.drive.orbit.is_zero_approx())
	finger(5,point(pad.GEAR),true)
	finger(5,point(pad.GEAR),false)
	assert(pad.drive.reverse)
	finger(0,point(pad.GAS),true)
	for i in 35: g.move(1./60.)
	assert(g.car.velocity<-.12)
	pad.update_state()
	for b in pad.buttons: assert(b[1] not in [KEY_E,pad.GEAR])
	finger(0,point(pad.GAS),false)
	finger(2,point(KEY_SPACE),true)
	for i in 120: g.move(1./60.)
	finger(2,point(KEY_SPACE),false)
	pad.update_state()
	assert(absf(g.car.velocity)<=.12)
	var exit_door := point(KEY_E)
	finger(1,exit_door,true)
	finger(1,exit_door,false)
	for i in 70: g.move(1./60.)
	pad.update_state()
	assert(not g.car.occupied and not pad.driving)
	finger(1,Vector2(pad.inset+103,pad.inset_top+103),true)
	finger(1,Vector2(pad.inset+103,pad.inset_top+103),false)
	assert(g.ui.menu=="map")
	finger(1,point(KEY_8),true)
	finger(1,point(KEY_8),false)
	await frames(5)
	pad=current_scene.get_node("TouchControls")
	var view=pad.overlay
	for size in SIZES:
		root.content_scale_size=size
		await frames()
		for mirrored in [true,false]:
			for scale_id in [0,2,1]:
				view.mirror=mirrored
				view.scale_id=scale_id
				view.layout()
				var boxes := {}
				for k in pad.ACTIONS:
					if k=="CITY": continue
					var d:float=view.diameter(k)
					boxes[k]=Rect2(pad.ACTIONS[k]*view.size-Vector2.ONE*d*.5,Vector2(d,d))
				boxes.Stick=Rect2(view.stick_pos-Vector2.ONE*119,Vector2(238,238))
				boxes.Case=Rect2(Vector2(view.safe.position.x+4 if mirrored else view.safe.end.x-328,view.safe.end.y-365),Vector2(324,87))
				check("field",view.size,boxes,not mirrored and scale_id==1)
	print("LAYOUT_DONE ",count," variants, errors ",wrong)
	current_scene.queue_free()
	await frames()
	quit(1 if wrong else 0)

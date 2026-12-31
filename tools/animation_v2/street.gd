extends "res://tools/animation_v2/entry.gd"
## Production route. Position fixtures delimit samples, travel between markers uses the player.
var game
var p
var pad
var v
var ids:={}
var surfaces:={}
var impacts:=[]
var states:={}
var HUD:Vector2
var tap_center:Vector2
var track:=[]
var errors:=[]
var distances:=[]
func cue(surface,foot,at,power,id):
	assert(not ids.has(id) and at.is_finite() and power>0. and foot in [&"left",&"right"])
	ids[id]=true
	surfaces[surface]=surfaces.get(surface,0)+1

func impact(kind,at,power,id):
	assert(not ids.has(id) and at.is_finite() and power>0.)
	ids[id]=true
	impacts.append(kind)

func check(ok:bool,label:String):
	if not ok:
		errors.append(label)
		print("FAIL ",label)

func key(k:int,down:bool):
	var event:=InputEventKey.new()
	event.pressed=down
	event.keycode=k
	event.physical_keycode=k
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func touch(index:int,pt:Vector2,down:=true,cancel:=false):
	var e:=InputEventScreenTouch.new()
	e.pressed=down
	e.position=pt
	e.index=index
	e.canceled=cancel
	pad.handle_touch(e)

func stick(amount:Vector2):
	touch(1,tap_center)
	var drag:=InputEventScreenDrag.new()
	drag.position=tap_center+amount*pad.stick_radius(HUD)
	drag.relative=drag.position-tap_center
	drag.index=1
	pad.handle_touch(drag)

func place(pos:Vector3,yaw:=0.):
	pad.reset_touches()
	p.position=pos
	p.velocity=Vector3.ZERO
	p.rotation=Vector3(0,yaw,0)
	p.camera.rotation=Vector3.ZERO
	await ticks(int(hz*.45))

func sample(n:int):
	for i in n:
		await physics_frame
		track.append(v.usec)
		states[v.motion.state]=true

func line(duration:float,stair:bool):
	var anchor:=[Vector3.INF,Vector3.INF]
	var previous:=[Vector3.INF,Vector3.INF]
	var max_drift:=0.
	var max_height:=0.
	var count:=0
	var slope:=0.
	var start:Vector3=p.position
	var rig:Skeleton3D=v.body.actor.rig
	for n in int(hz*duration):
		await sample(1)
		for i in 2:
			var feet=v.motion.feet
			var pin:Vector3=feet.pins[i]
			if not pin.is_finite():
				anchor[i]=Vector3.INF
				continue
			var up:Vector3=feet.normals[i]
			var point:Vector3=rig.global_transform*rig.get_bone_global_pose(v.body.mapped[5+3*i]).origin
			slope=maxf(slope,rad_to_deg(up.angle_to(Vector3.UP)))
			if pin!=anchor[i]:
				previous[i]=point
				anchor[i]=pin
			else:
				count+=1
				var shift:Vector3=point-previous[i]
				max_drift=maxf(max_drift,Vector2(shift.x,shift.z).length())
				max_height=maxf(max_height,absf((point-pin).dot(up)-.108))
	print("LINE stair=",stair," from=",start," to=",p.position," pairs=",count," deg=",slope," drift_m=",max_drift," vertical_m=",max_height)
	check(count>hz/3 and start.distance_to(p.position)>2.,"real traversal")
	if not stair: check(max_drift<=.04,"straight foot drift")
	else: check(slope>10. and p.position.y-start.y>1.1,"ramp")

func fixtures():
	var refs:Array=v.hands.targets(p)
	print("SOCKETS ",refs.map(func(r): return [r.id,r.point,r.normal]))
	for ref in refs:
		var side:=Vector3.FORWARD*.37 if ref.id==&"Severny14" else Vector3.ZERO
		await place(ref.point+ref.normal*.57+Vector3.UP*(1.05-ref.point.y)+side)
		p.look_at(Vector3(ref.point.x,p.position.y,ref.point.z),Vector3.UP)
		p.camera.look_at(ref.point)
		await ticks(3)
		var aimed:String=p.aimed_id()
		var before:=impacts.size()
		p.interact_aimed()
		v.attempt()
		await ticks(int(hz*.34))
		print("REACH ",ref.id," eye=",p.camera.global_position," target=",aimed," gap=",v.hands.clearance," impacts=",impacts)
		check(impacts.size()==before+1 and impacts.back()==ref.id and v.hands.clearance>=.008,"reach "+str(ref.id))
		await ticks(int(hz*.44))
		if ref.id==&"panel_lid":
			var second:Dictionary=v.hands.targets(p)[0]
			check(second.id==&"panel_switch","switch available")
			p.camera.look_at(second.point)
			await ticks(2)
			var before_switch:=impacts.size()
			v.attempt()
			await ticks(int(hz*.34))
			print("SWITCH ",second.point," gap=",v.hands.clearance," impacts=",impacts)
			check(impacts.size()==before_switch+1 and v.hands.clearance>=.008,"switch reach")
			check(game.world.rewind_object(v.hands.POWER),"object rewind")
			check(v.hands.active.is_empty() and v.motion.overlays.is_empty(),"release on rewind")
		p.rotate_y(PI)
		v.attempt()
		check(v.hands.active.is_empty(),"reject behind")
	print("IMPACTS ",impacts)



func run():
	assert(args.has("--disposable") and args.has("--touch") and not FileAccess.file_exists("user://tide.cfg"))
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await ticks(6)
	game=current_scene
	game.ui.toggle("")
	game.ui.touch.press(KEY_M)
	game.ui.touch.press(KEY_8)
	await ticks(hz)
	game=current_scene
	v=game.get_node("MotionV2")
	p=game.player
	pad=game.get_node("TouchControls")
	HUD=root.get_visible_rect().size
	tap_center=pad.stick_center(HUD)
	assert(pad.enabled and p.is_on_floor())
	v.footstep.connect(cue)
	v.action_impact.connect(impact)
	check(v.body.lower.mesh.get_surface_count()>0 and v.body.lower.visible,"lower body")
	for arm in p.viewmodel.arms: check(not arm.visible,"idle glove")
	await place(Vector3(0,1.1,19),PI)
	stick(Vector2(0,-.41))
	await line(2.75,false)
	touch(2,HUD*pad.ACTIONS.RUN)
	stick(Vector2(.48,-.87))
	await sample(int(hz*.4))
	check(v.motion.gait=="sprint" and p.touch_sprint,"sprint")
	touch(2,HUD*pad.ACTIONS.RUN,false,true)
	touch(1,tap_center,false,true)
	await sample(int(hz*.27))
	check(p.touch_move.is_zero_approx() and not p.touch_sprint,"cancel")
	p.rotate_y(PI)
	await sample(int(hz*.35))
	touch(3,HUD*pad.ACTIONS.JUMP)
	touch(3,HUD*pad.ACTIONS.JUMP,false)
	await sample(hz)
	check(p.posture(true),"crouch capsule")
	await sample(int(hz*.25))
	check(p.posture(false),"stand capsule")
	print("STATES ",states," foot=",surfaces)
	for id in ["travel","start","brake","spring","float","land","low"]: check(states.has(id),id)
	check(states.has("pivot180_l") or states.has("pivot180_r"),"pivot")
	stick(Vector2.UP)
	p.toggle_view()
	await ticks(int(hz*.45))
	check(p.shoulder.enabled and v.body.last_mode==0 and v.body.lower.visible and pad.touches.is_empty(),"shoulder")
	p.toggle_view()
	p.camera.rotation.x=-1.38
	await ticks(4)
	check(v.body.last_mode==1 and v.body.lower.visible and p.camera.rotation.x< -1.3,"return first")
	await place(Vector3(-1.1,1.09,2.54))
	stick(Vector2(0,.49))
	await line(2.18,true)
	pad.reset_touches()
	await ticks(hz)
	print("LANDING ",p.position," feet=",v.motion.feet.pins)
	var error:=0.
	for i in 2:
		var probe:Vector3=v.body.actor.rig.global_transform*v.body.actor.rig.get_bone_global_pose(v.body.mapped[5+3*i]).origin
		error=maxf(error,absf((probe-v.motion.feet.pins[i]).dot(v.motion.feet.normals[i])-.108))
	print("STABLE height_m=",error)
	check(error<.03,"landing height")
	var seen:={}
	for x in [5.08,9.2]:
		await place(Vector3(x-.112,1.05,13.0))
		for index in 17:
			await ticks(2)
			for hit in v.motion.feet.contacts:
				if hit.has("visual"): seen[hit.visual]=hit.position
			if index==0: stick(Vector2.UP*.35)
		pad.reset_touches()
	print("BANKS ",seen)
	check(seen.has("CurbSnow"),"bank")
	await fixtures()
	track.sort()
	print("STREET hz=",hz," motion_us=",track[track.size()/2],"/",track[int(track.size()*.95)]," errors=",errors)
	assert(errors.is_empty())
	game.queue_free()
	await ticks(9)
	print("STREET_PASS")
	quit()

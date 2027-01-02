extends "res://tools/animation_v2/wave9_slot4_motion.gd"
## Same BootShell -> Atlas -> Field path and street/stair fixtures as Wave 9.
## Sample through speed and support changes, including the very first tick.
## Optional silent frame strips use the current gameplay camera, six samples/s.
const SAMPLE_RATE:=6
var shoot:=false
var index:=0
var old_pos:=[Vector3.INF,Vector3.INF]
var old_pin:=[false,false]
var old_angles:=[]
var cpu:=[]
var previous_foot:=[Vector3.INF,Vector3.INF]
var trace:FileAccess
var actor_id:=0
var elapsed:=0

func run():
	seed(401170)
	shoot=graphical and args.has("--strip")
	var out:=OS.get_environment("CAPTURE_DIR")
	if shoot:assert(out.is_absolute_path() and not out.begins_with(ProjectSettings.globalize_path("res://")))
	if out.is_absolute_path() and not out.begins_with(ProjectSettings.globalize_path("res://")):
		trace=FileAccess.open(out.path_join("motion.csv"),FileAccess.WRITE)
		trace.store_line("segment,tick,state,phase,left_pin,right_pin,delta_m,angle_deg,solver_us")
	await super.run()

func frame(label:String):
	if not shoot:return
	var camera:=root.get_camera_3d()
	camera.force_update_transform()
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var picture:=root.get_texture().get_image()
	assert(picture and not picture.is_empty())
	var path:=OS.get_environment("CAPTURE_DIR").path_join("field%03d.png"%index)
	assert(picture.save_png(path)==OK)
	var climate=game.get_node("Climate")
	print("FRAME ",index," ",label," tick=",elapsed," state=",v.motion.state," suit=",v.body.outfit," p=",p.global_position," eye=",camera.global_position," dir=",-camera.global_basis.z," fov=",camera.fov," clock=",climate.clock.seconds," snow=",climate.snowfall," rain=",climate.rainfall,
		" draws=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		" prim=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		" tex=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	index+=1

func inspect_cuff():
	# One QA readback of the actual sleeve at maximum reach. Shader finger
	# flex isn't in the CPU arrays. No mesh readback in the game.
	var eye:=root.get_camera_3d()
	var arm:Node3D=p.viewmodel.arms[1]
	var sleeve:MeshInstance3D=arm.get_node("SleeveRight")
	var wrist:=eye.global_transform.affine_inverse()*sleeve.global_transform
	var closest:=INF
	var centre_clearance:=INF
	var vertices:=0
	var half_y:=tan(deg_to_rad(eye.fov)*.5)
	var aspect:=float(root.size.x)/root.size.y
	for i in sleeve.mesh.get_surface_count():
		for at in sleeve.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var q:Vector3=wrist*at
			closest=minf(closest,q.length())
			if absf(q.x)<eye.near*half_y*aspect and absf(q.y)<eye.near*half_y:
				centre_clearance=minf(centre_clearance,-q.z)
			vertices+=1
	print("CUFF11 vertices=",vertices," eye_m=",closest," near_rect_m=",centre_clearance," wrist_xy=",Vector2(wrist.origin.x,wrist.origin.y)," plane_gap_m=",v.hands.clearance)
	assert(arm.is_visible_in_tree() and vertices>0 and v.hands.clearance>.008)
	if args.has("--qualify11"):
		assert(closest>.15 and wrist.origin.x>.05 and wrist.origin.y<-.04)

func clear_probe():
	old_pos.fill(Vector3.INF)
	previous_foot.fill(Vector3.INF)
	old_angles.clear()
	old_pin.fill(false)

func raster(label:String):
	if label=="third":
		actor_id=v.body.actor.get_instance_id()
		if shoot:
			RenderingServer.force_draw(false)
			RenderingServer.force_sync()
		return
	clear_probe()
	if p.shoulder.enabled:p.toggle_view()
	var mark:Dictionary
	for socket in v.hands.targets(p):
		if socket.id==&"M10":mark=socket
	assert(not mark.is_empty())
	await place(mark.point+mark.normal*.57+Vector3.UP*(1.05-mark.point.y))
	p.look_at(Vector3(mark.point.x,p.position.y,mark.point.z),Vector3.UP)
	p.camera.look_at(mark.point)
	await ticks(3)
	v.action_impact.connect(impact)
	p.interact_aimed()
	v.attempt()
	await measured("reach",hz)
	assert(impacts.count(&"M10")==1)
	await place(Vector3(0,1.1,19),PI)
	if not p.shoulder.enabled:p.toggle_view()
	await ticks(hz/2)
	for outfit in ["frost","harbor","monsoon","vesper","aviator"]:
		assert(v.wardrobe(outfit))
		await ticks(hz/4)
		assert(actor_id==v.body.actor.get_instance_id() and v.body.actor.rig.get_bone_count()==69)
		assert(v.body.outfit==outfit and v.body.lower and p.viewmodel.arms[1].has_node("SleeveRight"))
		frame("wear")
		if args.has("--qualify11"):
			var lower:WeakRef=weakref(v.body.lower)
			var geometry:int=v.body.actor.rig.get_child_count()
			for r in 5:
				assert(v.wardrobe(outfit))
				assert(lower.get_ref()==v.body.lower and v.body.actor.rig.get_child_count()==geometry)
			assert(not v.wardrobe("unknown11") and lower.get_ref()==v.body.lower)
			# UI may stage slot changes before handing them to the wearer.
			v.body.slots={"gloves":"gloves1","scarf":"scarf1"}
			assert(v.wardrobe(outfit,v.body.slots))
			assert(lower.get_ref()==null and v.body.actor.get_instance_id()==actor_id)
			assert(v.wardrobe(outfit))
	assert(v.wardrobe(""))
	# Short runs and abrupt releases at different points in the swing.
	for k in 5:
		clear_probe()
		await place(Vector3(0,1.1,19),PI)
		stick(Vector2(0,-.41 if k<3 else -.84))
		await measured("launch"+str(k),roundi(hz*(.23+.177*k)))
		touch(1,tap_center,false)
		await measured("brake"+str(k),hz/2)
	clear_probe()
	await place(Vector3(0,1.1,19),PI)
	stick(Vector2(.22,-.38))
	await measured("curve",hz*2,1.4)
	touch(1,tap_center,false)
	await measured("settle",hz)
	cpu.sort()
	print("FIELD11 hz=",hz," seed=401170 n=",cpu.size()," motion_us_p50_p95_p99_max=",cpu[cpu.size()/2],"/",cpu[int(cpu.size()*.95)],"/",cpu[int(cpu.size()*.99)],"/",cpu.back()," frames=",index," impacts=",impacts)
	if trace:trace.close()

func measured(label:String,n:int,rate:=0.):
	if label=="stair":
		clear_probe()
		if not p.shoulder.enabled:p.toggle_view()
	var rig:Skeleton3D=v.body.actor.rig
	var start:Vector3=p.global_position
	var max_lock:=0.
	var max_step:=0.
	var max_touch:=0.
	var peak:=0.
	var peak_joint:=&""
	var max_toe:=0.
	var contacts:=0
	var airborne:=0
	var start_cycle:float=v.motion.cycles
	var first:=0.
	var cost:=[]
	for j in n:
		if rate:p.rotate_y(rate/hz)
		await sample(1)
		if label=="reach" and j==hz/3:inspect_cuff()
		cpu.append(v.usec)
		cost.append(v.usec)
		var dx:=0.
		var rot:=0.
		var locked:=0
		var pose:=[]
		for joint in v.body.mapped:
			assert(joint>=0)
			var q:=rig.get_bone_pose_rotation(joint)
			assert(q.is_finite() and q.is_normalized())
			if old_angles:
				var degrees:=rad_to_deg(q.angle_to(old_angles[pose.size()]))
				if degrees>maxf(rot,peak):peak_joint=rig.get_bone_name(joint)
				rot=maxf(rot,degrees)
			pose.append(q)
		old_angles=pose
		for i in 2:
			var leg:Transform3D=rig.global_transform*rig.get_bone_global_pose(v.body.mapped[5+3*i])
			var point:=leg.origin
			var toe:Vector3=leg*(v.body.actor.basis_to_clip.inverse()*Vector3(0,-.108,-.14))
			var pin:Vector3=v.motion.feet.pins[i]
			assert(point.is_finite() and toe.is_finite())
			if pin.is_finite():locked+=1
			if old_pos[i].is_finite():
				var travel:Vector3=point-old_pos[i]
				dx=maxf(dx,travel.length())
				if pin.is_finite():
					if old_pin[i]:
						contacts+=1
						max_lock=maxf(max_lock,travel.slide(Vector3.UP).length())
						max_toe=maxf(max_toe,(toe-previous_foot[i]).slide(Vector3.UP).length())
					else:max_touch=maxf(max_touch,travel.length())
			old_pos[i]=point
			old_pin[i]=pin.is_finite()
			previous_foot[i]=toe
			if args.has("--detail11") and label in ["turn","run","walk","curve"]:
				var rel:Vector3=p.to_local(point)
				print("ANKLE ",label," ",j," ",i," ",rel," ",int(pin.is_finite())," ",snappedf((toe-point).x,.001)," ",snappedf(v.motion.cycles,.001)," ",snappedf(rot,.1)," ",peak_joint)
		if not locked:airborne+=1
		if j==0:first=dx
		max_step=maxf(max_step,dx)
		peak=maxf(peak,rot)
		if trace:trace.store_line("%s,%d,%s,%.6f,%s,%s,%.6f,%.3f,%d"%[label,j,v.motion.state,v.motion.cycles,old_pin[0],old_pin[1],dx,rot,v.usec])
		if shoot and (label in ["walk","run","turn","stair","reach"] or label in ["idle","stop"] and j<hz) and j%(hz/SAMPLE_RATE)==0:frame(label)
		elapsed+=1
	var travel:=start.distance_to(p.global_position)
	cost.sort()
	print("LEG11 %s hz=%d metres=%.3f speed=%.3f cycles=%.3f pairs=%d free=%d first=%.4f max=%.4f plant=%.4f drift=%.4f toe=%.4f joint=%.1f/%s cpu=%d/%d"%
		[label,hz,travel,travel*hz/n,v.motion.cycles-start_cycle,contacts,airborne,first,max_step,max_touch,max_lock,max_toe,peak,peak_joint,cost[int(n*.95)],cost[int(n*.99)]])
	if label=="walk":assert(travel>3. and contacts>hz/3 and max_lock<=.04)
	if label=="run":assert(travel>5.)
	if label=="stair":assert(p.position.y-start.y>1.1 and contacts>hz/3)
	assert(v.body.actor.get_instance_id()==actor_id)
	if args.has("--qualify11"):
		if label in ["stop","settle"] or label.begins_with("brake"):
			assert(first<.055 and max_touch<.04 and peak<38.)
			assert(airborne<=ceili(.09*hz) and old_pin[0] and old_pin[1])
		if label=="turn":assert(max_toe<.009 and peak<32.)
		if label=="walk":
			assert(absf(travel*hz/n-1.648)<.02 and airborne<n*.16)
			assert(absf(travel-1.57*(v.motion.cycles-start_cycle))<.01)
		if label=="run":
			assert(absf(travel-8.)<.05 and peak<49.)
			assert(absf(travel-4.23*(v.motion.cycles-start_cycle))<.01)
		if label in ["walk","run","stair"]:assert(max_lock<.012)

extends "res://tools/animation_v2/entry.gd"
const Fleet=preload("res://native/transport/garage/catalog.gd")
var phases:=[]
var ids:={}
func wing(label,power,event):
	assert(not ids.has(event) and power>0.)
	ids[event]=true
	phases.append(label)

func run():
	assert(args.has("--disposable") and not FileAccess.file_exists("user://tide.cfg"))
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await ticks(5)
	var game=current_scene
	var v2=game.get_node("MotionV2")
	game.ui.toggle("")
	v2.wing_motion.connect(wing)
	var car=game.car
	game.command(KEY_V)
	await ticks(hz)
	assert(game.flying and v2.motion.opening>.99 and v2.body.wings.visible)
	var rig:Skeleton3D=v2.body.actor.rig
	var cloth:int=rig.find_bone("scarf_3")
	assert(rig.get_bone_count()==69 and cloth>=0)
	var tip=v2.body.wings.find_child("ElbowR",true,false)
	var point=rig.get_bone_pose(cloth)
	var angle_open:float=tip.rotation.z
	assert(absf(angle_open-deg_to_rad(-14.))<.01)
	game.command(KEY_J)
	await ticks(7)
	assert(point==rig.get_bone_pose(cloth) and angle_open==tip.rotation.z)
	game.command(KEY_J)
	assert(not paused and game.ui.menu=="")
	game.command(KEY_V)
	await ticks(hz*3)
	print("FLIGHT ",phases," flying=",game.flying," opened=",v2.motion.opening," menu=",game.ui.menu," grounded=",game.grounded)
	assert(not game.flying and game.grounded and v2.motion.opening<.02)
	assert(v2.motion.feet.pins[0].is_finite() and v2.motion.feet.contacts[0].surface==&"stone")
	var start:Vector3=car.position
	var heading:float=car.heading
	var measured:=0
	for index in Fleet.Fleet.size():
		Fleet.mount(car,index)
		car.position=start
		car.heading=heading
		car.rotation.y=heading
		var ext:float=car.spec.extent.x
		var sign_x:=-1 if index%2==0 else 1
		game.hero.position=car.to_global(Vector3(sign_x*(ext+1.17),0,0))
		game.vel=Vector3.ZERO
		game.command(KEY_E)
		assert(car.occupied and car.swinging==sign_x,car.spec.key)
		game.command(KEY_E)
		assert(car.occupied)
		await ticks(hz*2)
		assert(not car.swinging and car.occupied and not car.coach.driver and v2.body.last_mode in [2,3])
		if not car.cockpit: game.command(KEY_C)
		await ticks(4)
		assert(car.cockpit)
		var probes:={}
		if car.spec.key in ["porter","vector"]:
			for key in ["Trim","Panes","Reveal_"+car.spec.key]:
				if car.coach.parts.has(key):
					probes[key]=car.coach.parts[key].generate_triangle_mesh()
		var contacts:={}
		var maximum:=0.
		var gap:=0.
		for angle in [-2.1,-1.1,-.41,0.,.42,1.08,2.1]:
			# Use the live steering-column input for the boundary sweep.
			car.column.rotation.z=angle
			car.coach.pilot(true)
			var angles:Array=v2.motion.result.duplicate()
			v2.driver.seated(car,angles)
			v2.body.dress(car.global_transform,2,angles)
			maximum=maxf(maximum,v2.driver.error)
			for i in 2:
				var tag:="L" if i==0 else "R"
				var limb:int=rig.find_bone("fore_"+tag.to_lower())
				var wrist:=rig.get_bone_global_pose(limb)*Transform3D(Basis(v2.body.actor.basis_to_clip.inverse()),Vector3.ZERO)*(Vector3.DOWN*.29)
				gap=maxf(gap,wrist.distance_to(v2.driver.grips[i]))
				var pose:=rig.get_bone_global_pose(limb)*Transform3D(Basis(v2.body.actor.basis_to_clip.inverse()),Vector3.ZERO)
				for key in probes:
					for offset in [Vector3.ZERO,Vector3.LEFT*.024,Vector3.RIGHT*.024,Vector3.FORWARD*.024,Vector3.BACK*.024]:
						var first:Vector3=pose*offset
						var last:Vector3=pose*(offset+Vector3.DOWN*.354)
						var hit:Dictionary=probes[key].intersect_segment(first,last)
						if hit: contacts[key]=[angle,tag,hit.position]
		if probes: print("CABIN ",car.spec.key," parts=",probes.keys()," contacts=",contacts)
		assert(contacts.is_empty())
		print("SEAT ",car.spec.key," side=",sign_x," style=",v2.driver.style," hand_error_m=",maximum," skin_gap_m=",gap)
		assert(maximum<.025 and gap<.025)
		game.command(KEY_E)
		await ticks(hz*2)
		assert(not car.occupied and not car.swinging and game.hero.visible and v2.driver.stage=="outside")
		measured+=1
	game.stage=3
	game.hero.position=game.boss.position+Vector3.BACK*24.
	game.enemy_time=1.32
	var guard=v2.guardian.sentinel.find_child("GuardR",true,false)
	var before=guard.rotation.z
	await ticks(hz)
	assert(game.boss.visible and guard.rotation.z>before+.3)
	assert(not game.boss.get_child(0) is MeshInstance3D)
	print("FLEET measurements ",measured," hz=",hz)
	game.music.stop()
	for node in game.find_children("*","AudioStreamPlayer3D",true,false): node.stop()
	for node in game.find_children("*","AudioStreamPlayer",true,false): node.stop()
	game.queue_free()
	for i in 18:
		OS.delay_msec(18)
		await process_frame
	print("FLEET_PASS")
	quit()

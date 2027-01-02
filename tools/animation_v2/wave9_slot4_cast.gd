extends SceneTree
## Burst cost is inclusive of resource reads and skin binding. The separate
## hot loop samples actual NPC posing on all 24 bodies, not GPU skinning.
const Walker=preload("res://native/aurelia_walker.gd")
const Looks=preload("res://native/actors/looks.gd")
var actors:=[]
var hz:=30

func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rate="):hz=int(arg.get_slice("=",1))
	Engine.physics_ticks_per_second=hz
	call_deferred("run")

func inventory(label:String,since:int):
	var elapsed:=Time.get_ticks_usec()-since
	var bones:=0
	var surfaces:=0
	var tris:=0
	var materials:={}
	var looks:={}
	var meshes:={}
	for a in actors:
		assert(a.rig.get_bone_count()==a.rig_size and a.rig_size>0)
		looks[a.get_meta("look_id")]=true
		bones+=a.rig_size
		for part in a.rig.get_children():
			if not part is MeshInstance3D:continue
			assert(part.skin and part.mesh and part.get_node(part.skeleton)==a.rig)
			meshes[part.mesh]=true
			for i in part.mesh.get_surface_count():
				var mat=part.get_active_material(i)
				assert(mat)
				materials[mat]=true
				surfaces+=1
				tris+=part.mesh.surface_get_array_index_len(i)/3
	print("S4_COST ",label," usec=",elapsed," static=",OS.get_static_memory_usage(),
		" bones=",bones," tris=",tris," surfaces=",surfaces," meshes=",meshes.size(),
		" mats=",materials.size()," looks=",looks.size())
	assert(looks.size()==12)

func run():
	var start:=Time.get_ticks_usec()
	for j in 2:
		for role in Looks.GROUPS:
			for index in 3:
				var a:=Walker.new()
				a.setup(Color("817362"),index+j*3,role)
				root.add_child(a)
				a.set_process(false)
				actors.append(a)
	inventory("created",start)
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0.,1.,5.)
	camera.make_current()
	for a in actors:a.mobile=true
	var previous:=0
	var maximum:=0
	var waits:=0
	for frame in 30:
		var then:=Time.get_ticks_usec()
		var near:=0
		for a in actors:
			a._process(1./hz)
			if a.current_lod=="mobile" and not a.dormant:near+=1
		maximum=maxi(maximum,Time.get_ticks_usec()-then)
		if "--qualify" in OS.get_cmdline_user_args():assert(near-previous<=1)
		previous=near
		waits+=1
		if near==actors.size():break
		await process_frame
	assert(previous==actors.size())
	print("S4_CROWD frames=",waits," max_us=",maximum)
	camera.queue_free()
	for tier in ["mobile_far","mobile","mobile_far","mobile","pc"]:
		start=Time.get_ticks_usec()
		for a in actors:a._lod(tier,tier=="mobile_far")
		inventory(tier,start)
		var samples:=[]
		for n in hz*2:
			start=Time.get_ticks_usec()
			for a in actors:
				a.pose(a.stride+1.6/hz,1.6)
				a._apply(1./hz)
			samples.append(Time.get_ticks_usec()-start)
		samples.sort()
		print("S4_CPU ",hz," ",tier," all24_us=",samples[hz],"/",samples[int(hz*1.9)])
	var poses:={}
	var identities:={}
	for a in actors:
		a._lod("mobile")
		var tag=a.get_meta("look_id")
		assert(tag==Looks.GROUPS[a.outfit][a.acting.index%3])
		identities[tag]=true
		for label in ["breathe","look","speak","walk","jog","work","sit","rise"]:
			var speed:=1.6 if label=="walk" else 4.1 if label=="jog" else 0.
			for j in hz/2:
				a.looking=.44 if label=="look" else 0.
				a.engaged=label=="speak"
				a.speaking=a.engaged
				a.busy=label=="work"
				a.sit_fraction=2.*(j+1)/hz if label=="sit" else 1.-2.*(j+1)/hz if label=="rise" else 0.
				a.pose(a.stride+speed/hz,speed)
				a._apply(1./hz)
				a.face.sample(a,1.6,Vector3(.38,.04,-1.6))
			var rig:Skeleton3D=a.rig
			for id in a.joints:
				if id>=0:assert(rig.get_bone_global_pose(id).is_finite())
			if label=="sit":assert(rig.get_bone_pose_position(a.joints[0]).y<.7)
			poses[label]=true
		a.queue_free()
	actors.clear()
	await process_frame
	await process_frame
	print("WAVE9_SLOT4_CAST_PASS ",hz," looks=",identities.size()," states=",poses.size())
	quit()

extends SceneTree
## The same production meshes/materials and authored idle clips, lit from the
## same exact positions. Runs as an isolated cast fitting/colour audit.
const Catalog=preload("res://assets/skins/v4/catalog.tres")
const Motion=preload("res://native/courier_motion.gd")
const Rig=preload("res://native/animation_v2/contract.gd")
var camera:=Camera3D.new()
var stage:=Node3D.new()
var out:=""
var checks:=0
var issues:=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:issues.append(label);print("FAIL ",label)

func pose(model:Node3D,tier:String):
	var rig:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	var map=Rig.mapping(rig)
	check(Rig.validate(rig,map,false,tier=="far").is_empty(),"rig "+tier)
	var joints=Rig.indices(rig,map)
	var rest:Quaternion=rig.get_bone_rest(joints[0]).basis.get_rotation_quaternion()
	var sample=Motion.new().sample(&"idle",.43)
	for i in joints.size():
		if joints[i]<0:continue
		var q:Quaternion=sample[i]*rest
		rig.set_bone_pose_rotation(joints[i],q if i==0 else rest.inverse()*q)
	rig.set_bone_pose_position(joints[0],sample[13])
	for part in model.find_children("*","MeshInstance3D",true,false):
		check(part.skin!=null and part.get_node(part.skeleton)==rig,"mesh bind")
	return rig

func clear_stage():
	for child in stage.get_children():child.free()

func camera_at(eye:Vector3,target:Vector3,fov:float):
	camera.fov=fov
	camera.look_at_from_position(eye,target,Vector3.UP)

func run():
	if not "--reference-cast-test" in OS.get_cmdline_user_args():quit(2);return
	if not Catalog.has_method("courier") or not Catalog.has_method("citizen"):
		push_error("Cast fixture failed to import the actual catalog")
		quit(2);return
	out=OS.get_environment("NW_REFERENCE_CAST_MEDIA")
	var world:=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color("303940")
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color("b8c9dc")
	world.environment.ambient_light_energy=.38
	world.environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	root.add_child(world)
	var light:=DirectionalLight3D.new()
	light.light_color=Color("fff1dc")
	light.light_energy=1.05
	light.rotation_degrees=Vector3(-28,145,0)
	light.shadow_enabled=true
	root.add_child(light)
	var rim:=DirectionalLight3D.new()
	rim.light_color=Color("c8d8ef")
	rim.light_energy=.48
	rim.rotation_degrees=Vector3(-23,-40,0)
	root.add_child(rim)
	var plane:=MeshInstance3D.new()
	plane.mesh=PlaneMesh.new()
	plane.mesh.size=Vector2(15,15)
	plane.material_override=StandardMaterial3D.new()
	plane.material_override.albedo_color=Color("434b50")
	plane.material_override.roughness=.94
	root.add_child(plane)
	root.add_child(stage)
	root.add_child(camera)
	camera.near=.03
	camera.current=true
	# Both actual courier skins share the original face/mesh accessor.
	var p:Node3D=Catalog.courier("frost","mobile")
	var q:Node3D=Catalog.courier("aviator","mobile")
	stage.add_child(p);stage.add_child(q)
	p.position.x=-.62;q.position.x=.62
	pose(p,"mobile");pose(q,"mobile")
	var one:MeshInstance3D=p.find_child("Portrait",true,false)
	var two:MeshInstance3D=q.find_child("Portrait",true,false)
	check(one.mesh==two.mesh,"courier retains one identity")
	# Actual folded wings, unchanged by this package, in the reference
	# view. Same rest joints and folded stop angles as the production rig.
	var wings:Node3D=load("res://assets/characters/creatures_v4/mobile/wings.glb").instantiate()
	q.add_child(wings)
	for side in ["L","R"]:
		wings.find_child("Shoulder"+side,true,false).rotation.z=deg_to_rad(-62.)*(-1. if side=="L" else 1.)
		wings.find_child("Elbow"+side,true,false).rotation.z=deg_to_rad(166.)*(-1. if side=="L" else 1.)
	camera_at(Vector3(.0,1.42,-3.42),Vector3(0,.99,0),39.)
	if out!="":await capture("01-courier")
	clear_stage()
	for item in [["alina","north12"],["kira","gallery"],["mei","dispatch"],["vera","archive"]]:
		var actor:Node3D=Catalog.citizen(item[1],"mobile")
		stage.add_child(actor)
		pose(actor,"mobile")
		camera_at(Vector3(.075,1.61,-1.48),Vector3(0,1.56,-.005),29.)
		if out!="":await capture(str(item[0]))
		clear_stage()
	# Re-open all four in both other actual LODs with the same mapped rig.
	for tier in ["far","pc"]:
		for key in ["north12","gallery","dispatch","archive"]:
			var actor=Catalog.citizen(key,tier)
			stage.add_child(actor)
			pose(actor,tier)
			clear_stage()
	print("REFERENCE_CAST checks=",checks," failures=",issues)
	quit(int(not issues.is_empty()))

func capture(id:String):
	var limit:=OS.get_environment("NW_REFERENCE_CAST_FILTER")
	if not limit.is_empty() and not id in limit.split(",",false):return
	await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var img:=root.get_texture().get_image()
	check(img and not img.is_empty(),"real frame "+id)
	if img and not img.is_empty():img.save_png(out+"/"+id+".png")

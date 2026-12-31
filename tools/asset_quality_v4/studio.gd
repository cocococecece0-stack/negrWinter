extends Node3D
## Standalone dressing/garage fixture. No camera or scripts installed in gameplay.
const Looks=preload("res://assets/skins/v4/catalog.tres")
const Art=preload("res://assets/characters/creatures_v4/articulation.gd")
const Pose=preload("pose_adapter.gd")
const Source=preload("res://native/courier.gd")
var driver
var walking:=false
var grip_id:=-1
const Coupe=preload("res://native/coupe.gd")
const Furnish=preload("res://native/morozov_props/kit.gd")
class Forecourt extends Node3D:
	var solids:=[]
var camera:=Camera3D.new()
var lamp:=DirectionalLight3D.new()
var stand: Node3D
var tier:="mobile"
var item:="frost"
var sample:="frost"
var mannequin: Node3D
var prop: Node3D
var step:=0
var wear:={}
var index:=0
var street: Node3D
var car
var pose:=0.
var goal:=0.
var night:=false

func _ready():
	var world:=WorldEnvironment.new()
	var sky:=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color("334456")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color("c2d4e7")
	sky.ambient_light_energy=.68
	sky.tonemap_mode=Environment.TONE_MAPPER_AGX
	world.environment=sky
	add_child(world)
	lamp.rotation_degrees=Vector3(-34,134,0)
	lamp.light_energy=2.15
	lamp.light_color=Color("ffe5be")
	lamp.shadow_enabled=true
	lamp.directional_shadow_max_distance=26.
	add_child(lamp)
	var rim:=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-17,-62,0)
	rim.light_energy=1.52
	rim.light_color=Color("adceff")
	add_child(rim)
	var floor_panel:=MeshInstance3D.new()
	var ground:=PlaneMesh.new()
	ground.size=Vector2(55,55)
	floor_panel.mesh=ground
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=Color("414a51")
	paint.roughness=.73
	floor_panel.material_override=paint
	add_child(floor_panel)
	add_child(camera)
	camera.near=.022
	var series:=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tier="):tier=arg.get_slice("=",1)
		if arg.begins_with("--show="):sample=arg.get_slice("=",1)
		if arg.begins_with("--measure="):series=Array(arg.get_slice("=",1).split(","))
	assert(tier in Looks.TIERS)
	if series:
		measure(series)
	else: exhibit(sample)

func _camera(eye: Vector3, at: Vector3, lens:=42.):
	camera.fov=lens
	camera.look_at_from_position(eye,at,Vector3.UP)

func exhibit(key: String):
	if stand:stand.free()
	mannequin=null
	driver=null
	walking=false
	grip_id=-1
	car=null
	prop=null
	pose=0.
	goal=0.
	stand=Node3D.new()
	add_child(stand)
	sample=key
	var view:=key.get_slice("/",0)
	var id:=key.get_slice("/",1) if "/" in key else ""
	if view in Looks.outfits: id=view
	if id in Looks.outfits:item=id
	_camera(Vector3(.75,1.45,-2.73),Vector3(0,.97,0))
	lamp.light_energy=2.15
	lamp.light_color=Color("ffe5be")
	if view=="empty":return
	if view=="fleet" or view=="cabin" or view=="rain":
		index=int(id)
		street=Forecourt.new()
		stand.add_child(street)
		car=Coupe.new()
		stand.add_child(car)
		car.configure(street)
		car.Catalog.mount(car,index)
		car.position=Vector3.ZERO
		if view=="cabin":
			camera.position=car.to_global(car.spec.eye)
			camera.rotation=Vector3(-.081,0,0)
			camera.fov=59
		else:_camera(Vector3(-4.45,1.85,-5.44),Vector3(0,.83,0))
		night=view=="rain"
		_vehicle()
		print("GARAGE ",car.spec.key," v4=",car.coach.parts.has("HubL"))
	elif view=="crowd" or view=="stop":
		var count:=int(id) if id.is_valid_int() else 12
		for i in count:
			var model=Looks.citizen(Looks.citizens.keys()[i%12],tier if i<12 else "far")
			stand.add_child(model)
			model.position=Vector3((i%6-2.5)*.88,0,floorf(i/6.)*1.45)
			if view=="stop":
				model.position+=Vector3(2.2 if not i else -.5,0,0. if not i else 3.25)
		lamp.light_color=Color("d7e7fc")
		if view=="stop":Furnish.fixture(stand,"Shelter","shelter",0,Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,1.31)),23.,0.)
		if view=="stop":_camera(Vector3(.27,1.63,-1.2),Vector3(0,1.56,0),29)
		else:_camera(Vector3(-1.9,2.42,-5.53),Vector3(0,1.15,1.43),48)
	elif view in Art.GATES:
		prop=Art.gate_at(Transform3D.IDENTITY,view,tier)
		stand.add_child(prop)
		_camera(Vector3(5,2.46,-16),Vector3(0,3.68,0))
	elif view=="sentinel":
		prop=Art.spawn(view,tier)
		prop.position.y=5.37
		stand.add_child(prop)
		_camera(Vector3(3.6,3.14,-15.9),Vector3(0,5.37,0))
		goal=1. if id=="awake" else 0.
		pose=goal
		Art.pose(prop,view,"rest","awake",pose)
	elif view=="hands":
		mannequin=Looks.first_person(item,tier)
		stand.add_child(mannequin)
		_camera(Vector3(0,.166,.206),Vector3(0,-.277,-.44),58)
	else:
		if view=="wings":item="aviator"
		mannequin=Looks.courier(item,tier,wear)
		stand.add_child(mannequin)
		if view=="back":_camera(Vector3(-.66,1.33,2.7),Vector3(0,1.03,0))
		if view=="face":_camera(Vector3(.2,1.632,-1.2),Vector3(0,1.585,0),24)
		if view=="wings":
			prop=Art.spawn(view,tier)
			stand.add_child(prop)
			goal=1. if id=="open" else (.5 if id=="neutral" else 0.)
			pose=goal
			_flight()
			_camera(Vector3(.17,1.37,4.38),Vector3(0,1.02,0))
	print("STUDIO ",sample," ",tier)

func _flight():
	if pose<=.5:Art.pose(prop,"wings","folded","neutral",pose*2.)
	else:Art.pose(prop,"wings","neutral","open",pose*2.-1.)

func _vehicle():
	lamp.light_energy=.15 if night else 2.15
	for head in car.head:head.visible=night
	car.focus_lamps(night)
	car.damp=night
	car.sweep=pose
	car.column.rotation.z=pose*1.4
	car.leaves[-1].rotation.y=-pose*1.04
	for blade in car.blades:blade.rotation.z=-pose*1.114
	car.coach.sync(1.)

func _process(dt):
	if walking and driver:
		driver.animate(dt,Vector3(0.,0.,-5.6),false,false,0.)
		Pose.retarget(driver.rig,mannequin.find_children("*","Skeleton3D")[0])
	if is_equal_approx(goal,pose):return
	pose=move_toward(pose,goal,dt*.89)
	if car:_vehicle()
	elif sample.begins_with("wings"):_flight()
	elif sample.begins_with("sentinel"):Art.pose(prop,"sentinel","rest","awake",pose)
	elif mannequin:
		for part in mannequin.find_children("*","MeshInstance3D",true,false):
			for id in ["Smile","Blink"]:
				var shape=part.find_blend_shape_by_name(id)
				if shape>=0:part.set_blend_shape_value(shape,sin(PI*pose) if id=="Blink" else pose)
			if part.name in ["Left","Right"]:
				part.material_override.set_shader_parameter("grip",pose)
				part.material_override.set_shader_parameter("index_grip",pose)

func _unhandled_key_input(e: InputEvent):
	if not e.pressed or e.echo:return
	if e.keycode>=KEY_1 and e.keycode<=KEY_5:
		wear.clear()
		exhibit(Looks.outfits.keys()[e.keycode-KEY_1])
		return
	match e.keycode:
		KEY_R:
			if sample.begins_with("hands"):
				grip_id=(grip_id+1)%Pose.LABELS.size()
				for side in 2:
					Pose.grasp(mannequin,side,grip_id)
					if grip_id==0:mannequin.get_node("LeftWrist" if side==0 else "RightWrist").position+=Vector3(0,-.19,-.5)
				print("Grip ",Pose.LABELS[grip_id])
			elif mannequin and not prop:
				if not driver:
					driver=Source.new()
					driver.hide()
					stand.add_child(driver)
				walking=not walking
				if not walking:mannequin.find_children("*","Skeleton3D")[0].reset_bone_poses()
		KEY_B:exhibit("back/"+item)
		KEY_C:exhibit("face/"+item)
		KEY_H:exhibit("hands/"+item)
		KEY_6:exhibit("stop")
		KEY_7:exhibit("crowd/24")
		KEY_8:exhibit("wings")
		KEY_9:exhibit("sentinel")
		KEY_0:
			step=(Art.GATES.find(sample)+1)%4
			exhibit(Art.GATES[step])
		KEY_G:exhibit("fleet/"+str((index+1)%8 if car else 0))
		KEY_V:exhibit(("fleet/" if sample.begins_with("cabin") else "cabin/")+str(index))
		KEY_N:
			if car:
				night=not night
				_vehicle()
		KEY_SPACE:goal=1. if goal<1. else 0.
		KEY_LEFT:stand.rotate_y(-.28)
		KEY_RIGHT:stand.rotate_y(.28)
		KEY_T:
			tier=Looks.TIERS[(Looks.TIERS.find(tier)+1)%3]
			exhibit(sample)
		KEY_F1,KEY_F2,KEY_F3,KEY_F4:
			var slot=Looks.SLOTS[e.keycode-KEY_F1]
			var current=Looks.resolve(item,wear).get(slot,"")
			wear[slot]=slot+"0" if current!=slot+"0" else slot+"1"
			exhibit(item)

func measure(series: Array):
	var vp:=get_viewport()
	for key in series:
		exhibit(key)
		for i in 6:await RenderingServer.frame_post_draw
		print("METER ",key," ",tier," ",vp.get_visible_rect().size," draws=",vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" prim=",vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" video=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
			" textures=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)," static=",OS.get_static_memory_usage())
		stand.free()
		for i in 4:await RenderingServer.frame_post_draw
	get_tree().quit()

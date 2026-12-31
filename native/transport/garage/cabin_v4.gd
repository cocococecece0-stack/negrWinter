extends RefCounted
## Secondary views read actual hinge, mask and speed. No audio players or save state.
signal cabin_event(kind:StringName,state:Dictionary)
var cup:Node3D
var cradle:MeshInstance3D
var steam:CPUParticles3D
var last:=[]
var serial:=0
var last_tick:=-1
var elapsed:=0.
static var ceramic:ArrayMesh
var borrowed_lens:Camera3D
var prior_fov:=59.
var set_fov:=59.
static func fov_for(key:String)->float:
	return 62. if key=="saloon" else 60. if key=="pacific" else 59.

func release_lens():
	if is_instance_valid(borrowed_lens) and is_equal_approx(borrowed_lens.fov,set_fov):
		borrowed_lens.fov=prior_fov
	borrowed_lens=null

func lens(coach,allow:bool):
	# Touring owns its camera explicitly; only Atlas's own camera is borrowed.
	# Do not replace the active phone/photo/rear camera or reposition the eye.
	var car=coach.car
	var host=car.get_parent()
	var desired:=fov_for(car.spec.key)
	if not allow or desired==59. or not is_instance_valid(host) or not "cam" in host:
		release_lens()
		return
	var cam=host.get("cam")
	if not is_instance_valid(cam) or coach.get_viewport().get_camera_3d()!=cam:
		release_lens()
		return
	if borrowed_lens!=cam:
		release_lens()
		borrowed_lens=cam
		prior_fov=cam.fov
	set_fov=desired
	cam.fov=set_fov

static func vessel()->ArrayMesh:
	if ceramic:return ceramic
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Holder clamped to the dash rail, rolled lip, gasket and lid.
	var sections:=[
		[-.069,.019],[-.05,.037],[-.044,.041],[-.013,.041],[-.011,.037],[-.011,.032],
		[.051,.041],[.054,.043],[.059,.043],[.063,.041],[.079,.042],[.08,.045],
		[.085,.046],[.089,.041],[.089,.036],[.086,.035],[.086,.002]]
	for i in sections.size()-1:
		var col:=Color("323235")
		if i==3 or i==7:col=Color("bb9460")
		elif i==5:col=Color("9c4e31")
		elif i in [6,8,9]:col=Color("d3c8ae")
		for j in 24:
			for v in [0,1,2,2,1,3]:
				var point=sections[i+(v>>1)]
				var angle:float=TAU*(j+(v&1))/24.
				st.set_color(col)
				st.set_uv(Vector2((j+(v&1))/24.,float(point[0])/.16))
				st.add_vertex(Vector3(cos(angle)*point[1],point[0],sin(angle)*point[1]))
	st.generate_normals()
	var slip:=StandardMaterial3D.new()
	slip.vertex_color_use_as_albedo=true
	slip.cull_mode=BaseMaterial3D.CULL_DISABLED
	slip.roughness=.71
	st.set_material(slip)
	ceramic=st.commit()
	return ceramic

func install(coach):
	var g=coach.instrument
	if coach.cockpit_finish:cradle=preload("cradle.gd").attach(coach)
	cup=MeshInstance3D.new()
	cup.name="TravelCup"
	cup.mesh=vessel()
	cup.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cup.position=g.position+Vector3(.172,-.024,.052)
	coach.live.add_child(cup)
	steam=CPUParticles3D.new()
	steam.name="Steam"
	steam.emitting=false
	steam.position=Vector3(.009,.09,0.)
	steam.amount=6
	steam.lifetime=.86
	steam.local_coords=true
	steam.direction=Vector3.UP
	steam.spread=10.
	steam.gravity=Vector3(.021,.08,0.)
	steam.initial_velocity_min=.084
	steam.initial_velocity_max=.12
	steam.color_ramp=Gradient.new()
	steam.color_ramp.offsets=PackedFloat32Array([0.,.25,1.])
	steam.color_ramp.colors=PackedColorArray([Color(1,1,1,0),Color(.87,.80,.76,.16),Color(.72,.76,.81,0)])
	var surface:=StandardMaterial3D.new()
	surface.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.vertex_color_use_as_albedo=true
	var puff:=SphereMesh.new()
	puff.radius=.009
	puff.height=.029
	puff.radial_segments=8
	puff.rings=3
	puff.material=surface
	steam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam.mesh=puff
	cup.add_child(steam)

func snapshot(coach)->Dictionary:
	var c=coach.car
	return {"version":1,"vehicle_id":"garage."+str(c.spec.key),"physics_tick":Engine.get_physics_frames(),
		"occupied":c.occupied,"cockpit":c.cockpit,"speed_mps":c.velocity,"steering":c.steering,
		"door_side":int(c.swinging),"rear_travel_m":coach.travel,"case_strapped":c.strapped,
		"shelter":coach.covered,"wet":c.damp,"film":coach.film,"frost":coach.frost,"wiper_rad":c.sweep,
		"motor_on":c.handling.motor_on,"rpm":c.handling.rpm,"gear":c.handling.gear,
		"slip_rad":c.handling.slip,"yielding":c.handling.yielding,"beam":c.high_beam,"brake":c.handling.braking,"surface":c.road_contact,
		"seat_m":c.spec.seat,"eye_m":c.spec.eye,"wheel_m":c.spec.column,"hinge_m":c.spec.hinge}

func sample(coach,dt:float):
	var c=coach.car
	var allow:bool=c.occupied and not c.swinging and c.cockpit
	lens(coach,allow)
	if allow and not cup:install(coach)
	if cradle:cradle.visible=allow and not coach.distant
	if cup:
		cup.visible=c.occupied and not coach.distant
		steam.emitting=allow and c.damp
	if not cabin_event.has_connections():return
	var tick:=Engine.get_physics_frames()
	if tick==last_tick:return
	last_tick=tick
	elapsed+=dt
	var current:=[c.occupied,c.swinging,coach.covered,c.damp and not coach.covered,c.high_beam,c.handling.motor_on]
	var labels:=[&"seat",&"door",&"cabin_shelter",&"wiper",&"beam",&"ignition"]
	for i in labels.size():
		if last and last[i]!=current[i]:publish(coach,labels[i])
	last=current
	if c.occupied and elapsed>=.1:
		elapsed=0.
		publish(coach,&"engine_state")

func publish(coach,label:StringName):
	var data:=snapshot(coach)
	serial+=1
	data["event_id"]="%s.%d.%d.%d"%[data.vehicle_id,coach.get_instance_id(),last_tick,serial]
	cabin_event.emit(label,data)

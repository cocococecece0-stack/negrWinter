extends Node3D
## One bounded local particle batch. A visual cue rents a prebuilt strip and
## releases it on expiry. All animation follows pausable game deltas.
const STRAND=preload("ribbon.gdshader")
const PUFF=preload("puffs.gdshader")
const KIND:=[&"fork",&"drizzle",&"pulse",&"inspect",&"release",&"echo",&"macro"]
const LIFE:=[.335,.77,.43,1.36,.83,.78,1.12]
var strips: Array[MeshInstance3D]=[]
var age:=PackedFloat32Array()
var duration:=PackedFloat32Array()
var free_at:=0
var active:=0
var gain:=.55
var dust:=MultiMeshInstance3D.new()
var bank:=MultiMesh.new()
var positions:=PackedVector3Array()
var momentum:=PackedVector3Array()
var particles:=PackedVector4Array()
var cursor:=0
var visible_drops:=0
var limit:=0
var breath:=0.
var tail:=0.
var front:=0.
var counter:=0
var old_eye:=Vector3.INF
var stream:=0
var hold:=false
var release_time:=0.
var origin:=Vector3.ZERO
var drift_time:=0.
var dash:=SpotLight3D.new()
var pillars=preload("../wave4/vfx/fixtures.gd").new()

func _instrument_light(d,dt:float):
	var car=d.library.car
	var active:bool=is_instance_valid(car) and car.is_inside_tree() and car.occupied and car.cockpit and d.omit!="dash"
	dash.visible=active
	if not active:
		dash.light_energy=0.
		return
	# Follow the actual column, independent of the touring camera's hard point.
	dash.global_position=car.to_global(car.spec.column+Vector3(.18,.202,.256))
	dash.global_basis=car.global_basis*Basis.looking_at(Vector3(-.27,-.9,-.76),Vector3.UP)
	dash.light_energy=move_toward(dash.light_energy,.08+.31*d.light.mix_state.phase,dt*1.85)



func build(quality):
	dash.shadow_enabled=false
	dash.spot_range=1.26
	dash.spot_attenuation=1.08
	dash.spot_angle=73.
	dash.spot_angle_attenuation=.67
	add_child(pillars)
	dash.light_color=Color("ffc384")
	dash.light_energy=0.
	dash.light_specular=.14
	dash.hide()
	add_child(dash)
	gain=quality.flash_scale
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 49:
		for j in 2:
			surface.set_uv(Vector2(i/48.,j))
			surface.add_vertex(Vector3(i/48.,j,0.))
	var strip:=surface.commit()
	for i in quality.ribbon_slots:
		var n:=MeshInstance3D.new()
		n.mesh=strip
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material:=ShaderMaterial.new()
		material.shader=STRAND
		n.material_override=material
		n.hide()
		add_child(n)
		strips.append(n)
		age.append(0.)
		duration.append(0.)
	limit=quality.drops
	bank.transform_format=MultiMesh.TRANSFORM_3D
	bank.use_custom_data=true
	bank.mesh=QuadMesh.new()
	bank.instance_count=limit
	bank.visible_instance_count=0
	bank.custom_aabb=AABB(Vector3.ONE*-28.,Vector3.ONE*56.)
	dust.multimesh=bank
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sheet:=ShaderMaterial.new()
	sheet.shader=PUFF
	dust.material_override=sheet
	add_child(dust)
	positions.resize(limit)
	momentum.resize(limit)
	particles.resize(limit)

func stop_all():
	dash.hide()
	for n in strips: n.hide()
	duration.fill(0.)
	particles.fill(Vector4.ZERO)
	bank.visible_instance_count=0
	active=0
	cursor=0
	counter=0
	free_at=0
	breath=0.
	tail=0.
	front=0.
	stream=0
	hold=false
	release_time=0.
	visible_drops=0

func spawn(p:Vector3,v:Vector3,kind:int,size:float,opacity:float):
	positions[cursor]=p
	momentum[cursor]=v
	particles[cursor]=Vector4(.001,kind,size,opacity)
	cursor=(cursor+1)%limit

func start(kind:StringName,a:Vector3,b:Vector3)->bool:
	if kind==&"dust" or kind==&"splash":
		if hold: return false
		for i in 4:
			var v:=Vector3(.49,.63+i*.09,.13).rotated(Vector3.UP,i*1.58)
			spawn(a,v,2 if kind==&"dust" else 3,.21 if kind==&"dust" else .126,.44)
		return true
	var id:=KIND.find(kind)
	if id<0: return false
	var idx:=free_at
	free_at=(free_at+1)%strips.size()
	var n:=strips[idx]
	var origin:=a if id<2 else b
	if id>=5: origin.y-=.81 if get_parent().climate else 0.
	n.global_position=origin
	n.custom_aabb=AABB(Vector3.ZERO,Vector3.ZERO).expand(b-origin).grow(13. if id==6 else 5.)
	age[idx]=0.
	duration[idx]=LIFE[id]
	n.material_override.set_shader_parameter("motif",id)
	n.material_override.set_shader_parameter("age",0.)
	n.material_override.set_shader_parameter("gain",gain)
	n.material_override.set_shader_parameter("end_point",b-origin)
	n.show()
	return true

func _weather(dt:float,d,cam:Camera3D,air:Vector4):
	var eye:=cam.global_position
	if old_eye.is_finite() and old_eye.distance_squared_to(eye)>32.*32.:
		particles.fill(Vector4.ZERO)
	old_eye=eye
	var car=d.library.car
	var driving:bool=is_instance_valid(car) and car.is_inside_tree() and car.occupied
	var cold:bool=d.light.mix_state.temp<1.
	var outdoor:bool=not d.climate or not d.climate.indoors
	breath-=dt
	tail-=dt
	if outdoor and cold and not driving and breath<=0. and not hold:
		spawn(eye-cam.global_basis.z*.67-Vector3.UP*.22,Vector3(.06,.107,.0)-cam.global_basis.z*.18,0,.164,.105)
		breath=2.58
	if driving and tail<=0. and not hold:
		if car.cockpit and is_instance_valid(d.coffee) and d.coffee.is_visible_in_tree() and cold:
			spawn(d.coffee.global_position,Vector3(.012,.14,.006),0,.049,.14)
		var v:float=absf(car.velocity)
		var at:Vector3=car.to_global(Vector3(-.48,.27,2.235))
		if cold: spawn(at,car.global_basis.z*.62+Vector3.UP*.32,1,.37,.25)
		if v>4. and outdoor and maxf(air.y,air.z)>.17:
			for s in [-1.,1.]:
				spawn(car.to_global(Vector3(s*.86,.14,1.42)),car.global_basis*Vector3(.36*s,.54,1.9),2,.35,.225)
		if d.light.mix_state.phase>.38 and not car.cockpit:
			for side in [-1.,1.]:
				spawn(car.to_global(Vector3(side*.68,.654,-2.22)),Vector3.ZERO,4,.25,.22)
		tail=.121
	# Supplement a visual front only where the host isn't already emitting.
	var m:Dictionary=d.light.mix_state
	var freeze:bool=d.frozen>0. or d.photo.data.get("freeze",false)
	if freeze and not hold and outdoor and air.y>.07 and d.omit!="chrono":
		origin=eye-cam.global_basis.z*3.6
		hold=true
		release_time=0.
		for j in range(mini(limit-8,42)):
			var dx:=fposmod(.754877*j+.35,1.)-.5
			var dy:=fposmod(.537378*j+.14,1.)-.5
			var z:=1.02+fposmod(.618034*j,1.)*5.9
			var at:=eye+cam.global_basis*Vector3(dx*z*1.93,dy*z*.98,-z)
			spawn(at,Vector3.ZERO,7,.027+fposmod(j*.013,.052),.85)
		if d.omit!="effects": start("inspect",origin,origin)
	if hold and (not freeze or not outdoor or eye.distance_squared_to(origin)>144.):
		hold=false
		release_time=.94
		if d.omit!="effects": start("release",origin,origin)
	if hold or release_time>0.: return
	if not outdoor: return
	var rain:float=air.y
	var snow:float=air.z
	if d.climate:
		rain=maxf(0.,rain-d.climate.rainfall)
		snow=maxf(0.,snow-d.climate.snowfall)
		if driving and car.cockpit and not car.coach.covered: snow=maxf(snow,m.air.z*.91)
	else: rain*=1.-m.above
	drift_time-=dt
	if drift_time<0.:
		if m.fireflies>.09:
			for j in 5:
				var q:=Vector3(sin(counter*.5+j*7.),.12*cos(counter*.25+j*4.),cos(counter*.5+j*7.))
				spawn(eye-cam.global_basis.z*3.+q*2.,Vector3(.075,.18,.14),9,.071,.69)
		if is_instance_valid(d.vent) and m.steam>.03:
			spawn(d.vent.global_position,Vector3(d.light.wind.x*.08,.51,d.light.wind.y*.08),0,.65,.26)
		if d.light.chosen=="blizzard" and m.air.z>.07:
			spawn(eye-cam.global_basis.z*4.-Vector3.UP*1.16,Vector3(d.light.wind.x*.21,.04,d.light.wind.y*.21),1,1.34,.139)
		drift_time=.18
	front+=maxf(maxf(rain,snow),m.hail)*dt*float(limit)*.81
	while front>1.:
		front-=1.
		counter+=1
		var side:=fposmod(.618034*counter,1.)-.5
		var z:=1.4+fposmod(.754877*counter,1.)*6.
		var seated:bool=driving and car.cockpit
		if seated: z+=clampf(absf(car.velocity)*.45,1.,11.)
		var p:=eye+cam.global_basis*Vector3(side*z*1.83,1.42+sin(counter*2.4)*.58,-z)
		var v:=Vector3(d.light.wind.x*.115,-6.42 if rain>snow else -1.87,d.light.wind.y*.115)
		if seated:
			p.y=eye.y+(.4+sin(counter*2.4)*1.38)
			if snow>rain: v+=cam.global_basis.x*1.7
			if d.light.chosen=="blizzard": snow=1.
		if m.hail>.19 and counter%3:
			spawn(p,v*1.57,8,.047,.73)
		else: spawn(p,v,5 if rain>snow else 6,.171 if rain>snow else (.096 if seated else .048),.68 if seated else .51)

func advance(dt:float,d):
	_instrument_light(d,dt)
	active=0
	for i in strips.size():
		if duration[i]<=0.: continue
		age[i]+=dt
		if age[i]>=duration[i]:
			duration[i]=0.
			strips[i].hide()
		else:
			strips[i].material_override.set_shader_parameter("age",age[i]/duration[i])
			active+=1
	var cam:=get_viewport().get_camera_3d()
	if not cam: return
	pillars.sync_lights(d,cam.global_position)
	if d.omit!="particles" and bool(preload("res://native/interface/options.gd").values.atmosphere): _weather(dt,d,cam,d.light.mix_state.air)
	release_time=maxf(0.,release_time-dt)
	var eye:=cam.global_position
	dust.global_position=eye
	visible_drops=0
	for i in limit:
		var q:=particles[i]
		if q.w==0.: continue
		if q.y==7.:
			var delta:=positions[i]-eye
			if delta.length_squared()<1.3: positions[i]+=delta.normalized()*dt*1.14
			if hold:
				q.x=minf(.26,q.x+dt*1.5)
			else:
				q.x+=dt*.84
				momentum[i]=Vector3(0.,release_time*2.9,0.)
		else:
			q.x+=dt*(2.2 if q.y==5. else (.59 if q.y==6. else 1.43))
		if q.x>=1.:
			particles[i]=Vector4.ZERO
			continue
		if q.y==3.: momentum[i].y-=dt*3.42
		positions[i]+=momentum[i]*dt
		if q.y in [5.,6.,8.] and eye.distance_squared_to(positions[i])<1.96:
			particles[i]=Vector4.ZERO
			continue
		particles[i]=q
		bank.set_instance_transform(visible_drops,Transform3D(Basis.IDENTITY,positions[i]-eye))
		bank.set_instance_custom_data(visible_drops,Color(q.x,q.y,q.z,q.w))
		visible_drops+=1
	bank.visible_instance_count=visible_drops
	dust.visible=visible_drops>0 and bool(preload("res://native/interface/options.gd").values.atmosphere)

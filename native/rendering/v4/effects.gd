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
var stream_data:=PackedFloat32Array()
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
# Successful foreground births only (unlike counter, which includes rejected candidates).
var emitted:=0
var hover:=0.
var cabin_radius:=0.
var eye_speed:=Vector3.ZERO
var drop_life:=PackedFloat32Array()
var old_eye:=Vector3.INF
var stream:=0
var hold:=false
var caught:=0
var release_time:=0.
var origin:=Vector3.ZERO
var drift_time:=0.
var dash:=SpotLight3D.new()
var diverted:=0
var pillars=preload("../wave4/vfx/fixtures.gd").new()

var vapor:=ShaderMaterial.new()
var cup_steam:CPUParticles3D
var prior_surface:Material

func _steam(source:CPUParticles3D):
	if is_instance_valid(cup_steam) and source==cup_steam:return
	if is_instance_valid(cup_steam) and cup_steam.material_override==vapor:
		cup_steam.material_override=prior_surface
	prior_surface=null
	cup_steam=source
	if is_instance_valid(source):
		prior_surface=source.material_override
		source.material_override=vapor

func _exit_tree():
	_steam(null)

func _instrument_light(d,dt:float):
	var car=d.library.car
	var active:bool=is_instance_valid(car) and car.is_inside_tree() and car.occupied and car.cockpit and d.omit!="dash"
	if dash.visible!=active:dash.visible=active
	if active and is_instance_valid(car.coach.cabin.steam):
		_steam(car.coach.cabin.steam)
		vapor.set_shader_parameter("drift",d.library.surface_clock)
	elif is_instance_valid(cup_steam):
		_steam(null)
	if not active:
		if dash.light_energy!=0.:dash.light_energy=0.
		return
	# Follow the actual column, independent of the touring camera's hard point.
	dash.global_position=car.to_global(car.spec.column+Vector3(.18,.202,.256))
	dash.global_basis=car.global_basis*Basis.looking_at(Vector3(-.27,-.9,-.76),Vector3.UP)
	dash.light_energy=move_toward(dash.light_energy,.165+.61*d.light.mix_state.phase,dt*1.85)



func build(quality):
	vapor.shader=preload("condensation.gdshader")
	dash.shadow_enabled=false
	dash.spot_range=1.26
	dash.spot_attenuation=1.08
	dash.spot_angle=73.
	dash.spot_angle_attenuation=.67
	add_child(pillars)
	dash.light_color=Color("ffb573")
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
	drop_life.resize(limit)
	# Transform rows followed by four custom channels. The basis never changes.
	stream_data.resize(limit*16)
	for i in limit:
		stream_data[16*i]=1.
		stream_data[16*i+5]=1.
		stream_data[16*i+10]=1.

func stop_all():
	_steam(null)
	dash.hide()
	for n in strips: n.hide()
	duration.fill(0.)
	particles.fill(Vector4.ZERO)
	bank.visible_instance_count=0
	active=0
	cursor=0
	counter=0
	emitted=0
	hover=0.
	eye_speed=Vector3.ZERO
	old_eye=Vector3.INF
	free_at=0
	breath=0.
	tail=0.
	front=0.
	stream=0
	hold=false
	release_time=0.
	diverted=0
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
	n.material_override.set_shader_parameter("ion",float(get_parent().light.mix_state.get("gold",0.)))
	n.material_override.set_shader_parameter("age",0.)
	n.material_override.set_shader_parameter("gain",gain)
	n.material_override.set_shader_parameter("end_point",b-origin)
	n.show()
	return true

func _outside(d,point:Vector3,eye:Vector3)->bool:
	if point.distance_squared_to(eye)<20.:return false
	var cover=d.climate.canopy
	if cover.dry(point) or cover.roof.has_point(point):return false
	if cover.closed:
		if point.distance_squared_to(eye)<100.:return false
		var lease:Dictionary=preload("res://native/interior_world/layout.gd").locate(d.host,point)
		if lease.get("inside",false) and not lease.has("sample"):return false
	return true

func _seed_drop(d,cam:Camera3D,eye:Vector3,wind:Vector2,snow:float,rain:float,window:bool):
	# Aim a ballistic trajectory through a frustum sample, not at a fixed
	# screen row. Only the initial position anticipates camera translation.
	counter+=1
	var mass:=fposmod(.5698403*counter+.37,1.)
	var flake:=fposmod(.43857*counter,1.)<snow/maxf(.001,rain+snow)
	var hail:bool=d.light.mix_state.hail>.19 and counter%3!=0
	if hail: flake=false
	var kind:=8 if hail else (6 if flake else 5)
	var span:=lerpf(2.1,8.6,fposmod(.75487767*counter,1.))
	if window:span+=9.
	elif cabin_radius>0.:span+=2.7
	var reach:=tan(deg_to_rad(cam.fov)*.5)*span
	var x:=2.*fposmod(.61803399*counter,1.)-1.
	var y:=2.*fposmod(.328173*counter,1.)-1.
	var target:=eye+cam.global_basis*Vector3(x*reach*1.61,y*reach*.74,-span)
	var fall:=lerpf(1.05,2.55,mass) if flake else lerpf(8.6,14.9,mass)*(.73+.27*rain)
	if hail:fall=16.2
	var v:=Vector3(wind.x,0.,wind.y)*lerpf(.57,.35,mass)
	v.y=-fall
	var life:=lerpf(1.23,.81,mass) if flake else lerpf(.58,.36,mass)
	var at:=target+(eye_speed-v)*life*lerpf(.32,.60,fposmod(counter*.21737,1.))
	if window and not _outside(d,at,eye):return
	if d.climate and d.climate.canopy.dry(target):return
	if d.precipitation.sheltered(target):return
	# Leave the shared pool's breath, steam and wheel spray intact.
	for attempt in limit:
		if particles[cursor].w==0.:break
		cursor=(cursor+1)%limit
	if particles[cursor].w>0.:return
	var diameter:=lerpf(.013,.034,mass) if flake else lerpf(.008,.014,mass)
	if hail:diameter=.021
	drop_life[cursor]=life
	spawn(at,v,kind,diameter,.81 if flake else .63)
	emitted+=1

func _weather(dt:float,d,cam:Camera3D,air:Vector4):
	var eye:=cam.global_position
	if not old_eye.is_finite() or old_eye.distance_squared_to(eye)>32.*32.:
		particles.fill(Vector4.ZERO)
		eye_speed=Vector3.ZERO
		front=0.
	elif dt>0.:
		eye_speed=eye_speed.lerp(((eye-old_eye)/dt).limit_length(46.),1.-exp(-dt*14.))
	old_eye=eye
	if not hold:hover+=dt
	var car=d.library.car
	var driving:bool=is_instance_valid(car) and car.is_inside_tree() and car.occupied
	var cold:bool=d.light.mix_state.temp<1.
	var outdoor:bool=not d.climate or not (d.climate.canopy.blocked or d.climate.indoors)
	var window:bool=not outdoor and d.climate and not d.climate.canopy.cabin
	cabin_radius=3.05 if driving and car.cockpit else 0.
	if driving:
		outdoor=outdoor and not car.coach.covered
		window=false
	# Drops are rendered behind the external wall by ordinary depth testing.
	# Reject positions in a room. No second viewport, camera or screen overlay.
	if not outdoor or cabin_radius>0.:
		for i in limit:
			if particles[i].y not in [5.,6.,7.,8.,10.]:continue
			if (not outdoor and (not window or not _outside(d,positions[i],eye))) or positions[i].distance_squared_to(eye)<cabin_radius*cabin_radius:
				particles[i]=Vector4.ZERO
	breath-=dt
	tail-=dt
	if outdoor and cold and not driving and breath<=0. and not hold:
		spawn(eye-cam.global_basis.z*.67-Vector3.UP*.22,Vector3(.06,.107,.0)-cam.global_basis.z*.18,0,.164,.105)
		breath=2.58
	if driving and tail<=0. and not hold:
		# The V4 coach owns its six local puffs while damp. Reuse the
		# existing cup socket in cold dry weather without doubling steam.
		var cabin=car.coach.cabin
		if car.cockpit and not car.swinging and cold:
			var cup:Node3D=cabin.steam if is_instance_valid(cabin.steam) else d.coffee
			if is_instance_valid(cup) and cup.is_visible_in_tree() and (not cabin.steam or not cabin.steam.emitting):
				spawn(cup.global_position,Vector3(.012,.14,.006)-car.global_basis.z*car.velocity,0,.054,.155)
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
		# Retain individual positions AND slot IDs. Native GPU rain is paused
		# on the same tick. Top up *free* slots once if a new front has
		# only just started. Keep eight slots free for other effects.
		caught=0
		diverted=0
		for j in limit:
			if particles[j].y==5. and particles[j].w>0.:
				particles[j]=Vector4(.18,7,.006+fposmod(.00719*j,.008),.86)
				momentum[j]=Vector3.ZERO
				caught+=1
		var goal:=mini(limit-8,roundi(lerpf(16.,32.,air.y)))
		var extra:=maxi(0,goal-caught)
		if extra>0:
			for j in limit-8:
				if extra==0:break
				if particles[j].w>0.:continue
				extra-=1
				var z:=maxf(1.15,cabin_radius+.38)+fposmod(.618034*j,1.)*5.9
				positions[j]=eye+cam.global_basis*Vector3((fposmod(.754877*j+.35,1.)-.5)*z*1.93,(fposmod(.537378*j+.14,1.)-.5)*z*.98,-z)
				particles[j]=Vector4(.18,7,.006+fposmod(.00719*j,.008),.86)
				momentum[j]=Vector3.ZERO
		if d.omit!="effects": start("inspect",origin,origin)
	if hold and (not freeze or not outdoor or air.y<.01):
		hold=false
		release_time=.94
		if d.omit!="effects": start("release",origin,origin)
	if hold or release_time>0.: return
	if not outdoor and not window: return
	var rain:float=air.y
	var snow:float=air.z
	# Front values are already blended. Do not subtract the separate city
	# reservoir (often another weather entirely in a forecast or on rewind).
	var exposure:float=(.67 if window else 1.)*(1.-smoothstep(.02,.91,m.above))
	if m.under>.2:exposure=0.
	rain*=exposure
	snow*=exposure
	drift_time-=dt
	if drift_time<0.:
		if outdoor and m.fireflies>.09:
			for j in 5:
				var q:=Vector3(sin(counter*.5+j*7.),.12*cos(counter*.25+j*4.),cos(counter*.5+j*7.))
				spawn(eye-cam.global_basis.z*3.+q*2.,Vector3(.075,.18,.14),9,.071,.69)
		if m.steam>.03 and outdoor and d.zone=="XINHAI" and absf(eye.z)<15. and eye.y<12.:
			var wake:=Vector3(eye.x+sin(counter*.73)*5.,.16,clampf(eye.z,-5.,5.)+.76*cos(counter*1.82))
			spawn(wake,Vector3(d.light.wind.x*.085,.48,d.light.wind.y*.085),0,1.33,.24*m.steam)
		if is_instance_valid(d.vent) and m.steam>.03:
			spawn(d.vent.global_position,Vector3(d.light.wind.x*.08,.51,d.light.wind.y*.08),0,.65,.26)
		if outdoor and d.light.chosen=="blizzard" and m.air.z>.07:
			spawn(eye-cam.global_basis.z*4.-Vector3.UP*1.16,Vector3(d.light.wind.x*.21,.04,d.light.wind.y*.21),1,1.34,.139)
		drift_time=.18
	# The field owns the distant curtain. Spend the same foreground slots
	# on individual drops. Integrate births per second, including fractions.
	var amount:=maxf(rain,snow)
	if amount<.014:
		front=0.
		return
	var fraction:=snow/maxf(.001,snow+rain)
	var frequency:=lerpf(1.62,.727,fraction)
	var skim:float=d.light.mix_state.gust
	var wind:Vector2=d.light.wind*(.86+.24*skim)
	front+=amount*dt*float(limit)*frequency
	while front>=1.:
		front-=1.
		_seed_drop(d,cam,eye,wind,snow,rain,window)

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
	if d.omit!="particles" and bool(preload("res://native/interface/options.gd").values.atmosphere):
		_weather(dt,d,cam,d.light.mix_state.air)
	else:
		hold=false
		release_time=0.
		particles.fill(Vector4.ZERO)
	release_time=maxf(0.,release_time-dt)
	var eye:=cam.global_position
	dust.global_position=eye
	if dust.visible or front>0. or hold:
		var mat:ShaderMaterial=dust.material_override
		mat.set_shader_parameter("rain_wind",d.light.wind)
		mat.set_shader_parameter("eye_speed",eye_speed)
		mat.set_shader_parameter("sky_tint",d.light.mix_state.ambient)
		mat.set_shader_parameter("lamps",d.library.sockets)
		mat.set_shader_parameter("colours",d.library.spectra)
	visible_drops=0
	for i in limit:
		var q:=particles[i]
		if q.w==0.: continue
		if q.y==7.:
			if hold:
				q.x=minf(.26,q.x+dt*1.5)
				momentum[i]=Vector3.ZERO
				# Preserve world positions until the player actually approaches.
				# Pull a narrow dry arc around the camera, without a camera tether.
				var near:Vector3=positions[i]-eye
				if near.length_squared()<.94 and dt>0. and not d.photo.token:
					var outward:=near.normalized() if near.length_squared()>.0001 else cam.global_basis.x
					positions[i]=positions[i].move_toward(eye+outward*1.08,4.5*dt)
					diverted+=1
			else:
				# Lift, hang briefly, then arc back down in world space.
				var rise:=smoothstep(.38,.9,release_time)
				q.x+=dt*.58
				momentum[i]=Vector3(d.light.wind.x*.063,lerpf(-5.2,3.05,rise),d.light.wind.y*.063)*smoothstep(0.,.127,.94-release_time)
		else:
			if q.y in [5.,6.,8.]:
				q.x+=dt/maxf(.1,drop_life[i])
				if q.y==6.:
					# Fine powder couples to wind faster than heavy wet flakes.
					var a:=hover*(1.65+q.z*29.)+float(i)*2.4
					var wind:Vector2=d.light.wind*(.46+.31*d.light.mix_state.gust)
					var drift:=wind+Vector2(sin(a),cos(.73*a))*(.39+q.z*13.)
					momentum[i]=momentum[i].lerp(Vector3(drift.x,-(.31+q.z*65.)+.28*cos(a),drift.y),1.-exp(-dt*3.9))
			else:q.x+=dt*1.43
		if q.x>=1.:
			particles[i]=Vector4.ZERO
			continue
		if q.y==3.: momentum[i].y-=dt*3.42
		positions[i]+=momentum[i]*dt
		if q.y in [5.,6.,7.,8.] and (eye.distance_squared_to(positions[i])<maxf(.46,cabin_radius*cabin_radius) or d.precipitation.sheltered(positions[i]) or (not hold and d.climate and d.climate.canopy.blocked and not _outside(d,positions[i],eye))):
			particles[i]=Vector4.ZERO
			continue
		particles[i]=q
		var offset:=positions[i]-eye
		var base:=16*visible_drops
		stream_data[base+3]=offset.x
		stream_data[base+7]=offset.y
		stream_data[base+11]=offset.z
		stream_data[base+12]=q.x
		stream_data[base+13]=q.y
		stream_data[base+14]=q.z
		stream_data[base+15]=q.w
		visible_drops+=1
	if visible_drops>0:bank.buffer=stream_data
	if bank.visible_instance_count!=visible_drops:bank.visible_instance_count=visible_drops
	dust.visible=visible_drops>0 and bool(preload("res://native/interface/options.gd").values.atmosphere)

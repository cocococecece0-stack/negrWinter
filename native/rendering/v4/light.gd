extends RefCounted
## Daylight channels are pure functions of the saved air cursor. No second
## clock or persistent fields. A campaign clock can supply hours directly.
const SKY := [Color("567799"),Color("4a83a5"),Color("416477"),Color("474f73")]
const RIM := [Color("c6d3df"),Color("bddbe0"),Color("bed0ce"),Color("9babbf")]
const LOW := [Color("15233a"),Color("162640"),Color("101f2d"),Color("14152c")]
const DUSK := [Color("e3b498"),Color("f0a875"),Color("e68c65"),Color("ac8680")]
const NIGHT := [Color("304767"),Color("304967"),Color("193845"),Color("282949")]
const FILL := [Color("b1c8e4"),Color("b4cdd7"),Color("92b7c6"),Color("99a2cb")]
const AMBER := [Color("f3bd86"),Color("ffba72"),Color("ee8e57"),Color("d49c65")]
# Cloud cover, rain, snow, extinction. Visual cues do not alter traction.
const Source=preload("../wave4/weather/source.gd")
var catalog=preload("../wave4/weather/WeatherPreset.tres").duplicate()
var source=Source.new()
var transition:=-1.
var returning:=0.
var chosen:=""
var seconds:=0.
var ice:=0.
var camera_height:=0.
var roof:=0.
var star_hour:=0.
var original_adjustment:Dictionary={}
var clock_source: Callable
var instant := false
var hour := -1.
var forecast := ""
var mix_state := {}
var wind := Vector2.ZERO
var region := 0
var local_time := 0.
var quality
var next_sky := 0.


func solar(hours: float, area: int, air: Vector4, wet: float, snow: float) -> Dictionary:
	var theta := TAU*(hours-6.)/24.
	var elevation := sin(theta)
	var day := smoothstep(-.115,.36,elevation)
	var dusk := (1.-smoothstep(.03,.42,absf(elevation)))*(1.-air.x*.63)
	var night := 1.-smoothstep(-.19,.22,elevation)
	var y := lerpf(.62,.21+float([.19,.83,.74,.47][area])*maxf(elevation,0.),day)
	var az := theta+float([.23,.77,1.04,-.43][area])
	var toward := Vector3(cos(az),y,sin(az)).normalized()
	var blue:Color=LOW[area].lerp(SKY[area],day)
	var edge:Color=NIGHT[area].lerp(RIM[area],day)
	edge=edge.lerp(DUSK[area],dusk*.73)
	blue=blue.lerp(edge,air.x*.27)
	var key:Color=Color("aac5ed").lerp(Color("ffedce"),day).lerp(AMBER[area],dusk)
	var fill:Color=FILL[area].lerp(edge,.27)
	return {"sun":toward,"energy":(.205+1.39*day+.21*dusk)*(1.-air.x*.55),
		"key":key.lerp(FILL[area],air.x*.49),"top":blue,"edge":edge,"ambient":fill,
		"fill":.305+day*.225+air.x*.088,"exposure":1.027-.087*day-.037*snow,
		"air":air,"phase":night,"wet":wet,"snow":snow,"lamp":AMBER[area]}

func target(host,climate,eye:Vector3,photo:Dictionary)->Dictionary:
	var h:=source.read(host,climate,eye,quality.day_seconds)
	region=source.zone
	if clock_source.is_valid():
		var offered=clock_source.call()
		if (offered is float or offered is int) and is_finite(offered): h=offered
	if hour>=0.: h=hour
	star_hour=fposmod(h,24.)
	var a=climate.state if climate else null
	var id:String=forecast if forecast!="" else source.front
	var custom:bool=catalog.table.has(id)
	if not custom:
		if not a: id=["rain","clear","storm"][host.weather]
		elif a.snowfall>.68: id="blizzard"
		elif a.snowfall>.05: id="snow"
		elif a.rainfall>.78: id="storm"
		elif a.rainfall>.11: id="rain"
		elif a.mist>.68: id="fog"
		elif a.cloud>.53: id="cloud"
		else: id="clear"
	var record:Dictionary=catalog.table[id]
	var native:bool=not custom and a!=null
	var air:Vector4=Vector4(a.cloud,a.rainfall,a.snowfall,a.mist) if native else record.air
	var wet:float=a.wetness if native else air.y
	var snow:float=a.snow_cover if native else air.z
	var temp:float=a.temperature if native else record.degrees
	var frozen:float=a.ice if native else record.ice
	var breeze:Vector2=a.wind_velocity if native else record.wind
	var gust:float=a.gust if native else record.gust
	if photo.has("wind"): breeze=Vector2(photo.wind.x,photo.wind.z)
	local_time=climate.clock.seconds if a else 0.
	chosen=id
	var cloud_height:=91. if not climate else (151. if region==3 else 467.)
	var mountain:bool=source.region=="ATLAS" or source.region=="NOCTIS"
	var deck:=smoothstep(cloud_height-49.,cloud_height-12.,eye.y) if mountain else 0.
	var above:=smoothstep(cloud_height-9.,cloud_height+16.,eye.y) if mountain else 0.
	camera_height=cloud_height
	var near_cloud:float=deck*(1.-smoothstep(0.,15.,absf(eye.y-cloud_height)))
	air=air.lerp(Vector4(.18,0.,0.,.086),above)
	var result:=solar(star_hour,region,air,wet,snow)
	var weights=source.projection.get("region_weights")
	if weights is Dictionary:
		var total:=0.
		for i in 4:
			var value=weights.get(Source.Regions.IDS[i],0.)
			if not (value is float or value is int) or not is_finite(value) or value<=0.: continue
			var w:=minf(value,1.)
			total+=w
			var local:=solar(star_hour,i,air,wet,snow)
			for k in ["top","edge","ambient","lamp","key","sun"]:
				result[k]=lerp(result[k],local[k],w/total)
		result.sun=result.sun.normalized()
	var dark:float=result.phase
	var event:String=record.event
	var fields:bool=photo.get("fields",true)
	var event_weight:float=catalog.weight(id,source.region,clampf((12.-temp)/24.,0.,1.),dark) if fields else 0.
	var clear:float=1.-smoothstep(.23,.74,air.x)
	var warm:float=record.warm
	var twilight:=1.-smoothstep(.04,.46,absf(sin(TAU*(star_hour-6.)/24.)))
	var aurora:float=event_weight*clear if event=="aurora" else 0.
	var rainbow:float=event_weight*twilight*smoothstep(.05,.31,air.y) if event=="rainbow" else 0.
	var gold:=Color("ffcd82")
	result.key=result.key.lerp(gold,above*.44)
	if mountain:
		result.sun=result.sun.lerp(Vector3(-.36,.184,-.92).normalized(),above).normalized()
	result.edge=result.edge.lerp(Color("edab81"),above*.59)
	result.top=result.top.lerp(Color("749fc9"),above*.67)
	result.energy=lerpf(result.energy*(record.energy if custom else 1.),1.07,above)
	result.phase=dark*(1.-above)
	result.exposure+=.042*roof-.082*above
	result.fill+=.08*roof+.19*above
	result.lamp=result.lamp.lerp(Color("ffcf85"),warm*.32)*lerpf(.86,1.09,record.lamp)
	result.merge({"wind":breeze,"gust":gust,"ice":frozen,"temp":temp,"deck":deck,"above":above,
		"cloud":near_cloud,"hail":record.hail,"pollution":source.pollution,"density":record.density,
		"aurora":aurora,"rainbow":rainbow,"halo":event_weight if event=="halo" else 0.,
		"eclipse":event_weight if event=="eclipse" else 0.,"moon":event_weight if event=="moon" else 0.,
		"comet":event_weight if event=="shooting" else 0.,"fireflies":event_weight if event=="fireflies" else 0.,
		"steam":event_weight if event=="steam" else 0.,"hold":event_weight if event=="hold" else 0.,
		"gold":event_weight if event=="chrono" else 0.,"saturation":float(photo.get("saturation",1.)),
		"under":float(source.projection.get("underwater",false)==true)})
	return result

func apply(host,climate,dt:float,lights:bool,quiet:bool,eye:Vector3,photo:Dictionary):
	seconds+=dt
	roof=move_toward(roof,1. if climate and climate.indoors else 0.,dt*.88)
	var data:=target(host,climate,eye,photo)
	if source.reset:
		instant=true
		source.reset=false
	var duration:float=transition if transition>=0. else catalog.table[chosen].seconds
	returning=maxf(0.,returning-dt)
	var u:=1.-exp(-minf(.25,dt)*4.605/maxf(.04,duration))
	var fast:=1.-exp(-minf(.12,dt)*quality.response)
	if returning>0.: u=fast
	if mix_state.is_empty() or instant:
		mix_state=data
		next_sky=0.
		instant=false
	else:
		for k in data:
			var rapid:bool=k in ["above","deck","cloud","under"] or (k in ["key","energy","top","edge","fill","phase","exposure","air"] and (data.deck>.01 or mix_state.deck>.01))
			mix_state[k]=lerp(mix_state[k],data[k],fast if rapid else u)
	mix_state.sun=mix_state.sun.normalized()
	ice=mix_state.ice
	wind=mix_state.wind
	if not lights: return
	var sun:DirectionalLight3D=host.weather_sun if climate else host.sun
	var env:Environment=host.weather_environment.environment if climate else host.env
	var m:=mix_state
	var flash:float=0. if not climate or climate.indoors else climate.state.lightning*quality.flash_scale*(.044 if quiet else .21)
	if m.sun.length_squared()>.001: sun.global_basis=Basis.looking_at(-m.sun.normalized(),Vector3.UP)
	sun.light_color=m.key
	sun.light_energy=m.energy+flash
	sun.light_specular=.77
	sun.shadow_bias=.032
	sun.shadow_normal_bias=.58
	sun.shadow_blur=1.22
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality.cascades==2 or preload("res://native/interface/options.gd").values.shadow_grade<2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1=.25 if quality.cascades==2 else .104
	sun.directional_shadow_split_2=.32
	sun.directional_shadow_split_3=.65
	sun.directional_shadow_blend_splits=quality.cascades==4
	sun.directional_shadow_max_distance=minf(sun.directional_shadow_max_distance,quality.shadow_metres)
	env.tonemap_mode=Environment.TONE_MAPPER_ACES if RenderingServer.get_current_rendering_method()=="gl_compatibility" else Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white=12.
	env.tonemap_exposure=m.exposure
	if not climate: env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=m.ambient
	env.ambient_light_energy=m.fill+flash*.23
	env.fog_enabled=bool(preload("res://native/interface/options.gd").values.haze)
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_depth_begin=lerpf(52.,28.,m.air.w)
	env.fog_depth_end=quality.horizon_metres*lerpf(1.,.6,m.air.w)
	env.fog_depth_curve=1.62
	env.fog_sky_affect=.28
	env.fog_density=.39+.33*m.air.w
	env.fog_light_color=m.edge
	env.fog_light_energy=.76
	env.fog_sun_scatter=.035
	env.fog_depth_begin=lerpf(env.fog_depth_begin,1.,maxf(m.cloud,m.under))
	env.fog_depth_end=lerpf(env.fog_depth_end,34.,maxf(m.cloud,m.under))
	env.fog_density=lerpf(env.fog_density,.94,maxf(m.cloud,m.under))
	env.fog_light_color=m.edge.lerp(Color("387687"),m.under)
	if original_adjustment.is_empty(): original_adjustment={"on":env.adjustment_enabled,"sat":env.adjustment_saturation}
	var sat:=clampf(m.saturation,.25,1.4)
	env.adjustment_enabled=original_adjustment.on or absf(sat-1.)>.005
	env.adjustment_saturation=original_adjustment.sat*sat if absf(sat-1.)>.005 else original_adjustment.sat
	env.glow_intensity=.16
	env.glow_bloom=.003
	if quality.occlusion and env.ssao_enabled:
		env.ssao_radius=.86
		env.ssao_intensity=.69
	if not env.sky: return
	var sky=env.sky.sky_material
	if sky is ProceduralSkyMaterial:
		# The city still owns the panorama and reflections. Avoid spending
		# a radiance update per frame during a steady local sky.
		next_sky-=dt
		var mixing:bool=climate and climate.daylight.time<3.
		var delta:float=absf(sky.sky_top_color.r-m.top.r)+absf(sky.sky_top_color.b-m.top.b)+absf(sky.sky_horizon_color.g-m.edge.g)
		if (next_sky<=0. and delta>.004) or mixing or delta>.055 or next_sky==0.:
			next_sky=.17
			sky.sky_top_color=m.top
			sky.sky_horizon_color=m.edge
			sky.ground_horizon_color=m.edge
			sky.ground_bottom_color=m.top.darkened(.52)
			sky.sun_angle_max=1.75
			sky.sun_curve=.14
			var weight:float=.065+.33*m.air.x
			if mixing:
				var blend=climate.daylight.perspective
				if blend.previous!=blend.destination:
					weight*=smoothstep(.0,.49,absf(smoothstep(0.,3.,climate.daylight.time)-.5))
			sky.sky_cover_modulate=Color(m.ambient,weight)
			if host.districts.xinhai: host.districts.line.sky.publish(sky)

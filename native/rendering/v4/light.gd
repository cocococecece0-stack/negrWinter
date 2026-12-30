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
const FRONTS := {
	"clear":Vector4(.07,0,0,.06),"cloud":Vector4(.74,0,0,.24),
	"rain":Vector4(.81,.53,0,.32),"storm":Vector4(.97,1,0,.54),
	"snow":Vector4(.93,0,1,.62),"fog":Vector4(.78,0,0,1)
}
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
var original: ShaderMaterial

func solar(hours: float, area: int, air: Vector4, wet: float, snow: float) -> Dictionary:
	var theta := TAU*(hours-6.)/24.
	var elevation := sin(theta)
	var day := smoothstep(-.115,.36,elevation)
	var dusk := (1.-smoothstep(.03,.42,absf(elevation)))*(1.-air.x*.63)
	var night := 1.-smoothstep(-.19,.22,elevation)
	var y := lerpf(.62,.21+.83*maxf(elevation,0.),day)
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

func target(host, climate):
	var a=climate.state if climate else null
	var zone:=0
	var h:=12.
	var wet:=0.
	var snow:=0.
	var air:=Vector4.ZERO
	if a:
		zone=clampi(a.region,0,3)
		var c=host.districts
		match zone:
			0: h=[7.85,22.1,13.][clampi(a.mode,0,2)]
			1: h=22.7 if c.chapter.night else (12. if c.chapter.daytime else 18.)
			2: h=[17.95,23.6,12.,18.62][clampi(a.mode,0,3)]
			3: h=21.6
		local_time=a.elapsed
		h+=24.*local_time/maxf(quality.day_seconds,1.)
		air=Vector4(a.cloud,a.rainfall,a.snowfall,a.mist)
		wind=a.wind_velocity
		wet=a.wetness
		snow=a.snow_cover
	else:
		h=12. if host.day else 18.46
		air=FRONTS[["rain","clear","storm"][host.weather]]
		wet=air.y
	if clock_source.is_valid(): h=clock_source.call()
	if hour>=0.: h=hour
	if FRONTS.has(forecast):
		air=FRONTS[forecast]
		wet=air.y
		snow=air.z
	region=zone
	return solar(fposmod(h,24.),zone,air,wet,snow)

func apply(host,climate,dt: float,lights: bool):
	var data:Dictionary=target(host,climate)
	var u:=1.-exp(-minf(.12,dt)*quality.response)
	if mix_state.is_empty() or instant:
		mix_state=data
		next_sky=0.
		instant=false
	else:
		for k in data: mix_state[k]=lerp(mix_state[k],data[k],u)
	if not lights: return
	var sun:DirectionalLight3D=host.weather_sun if climate else host.sun
	var env:Environment=host.weather_environment.environment if climate else host.env
	var m:=mix_state
	var flash:float=0. if not climate or climate.indoors else climate.state.lightning*quality.flash_scale*.21
	sun.global_basis=Basis.looking_at(-m.sun.normalized(),Vector3.UP)
	sun.light_color=m.key
	sun.light_energy=m.energy+flash
	sun.light_specular=.77
	sun.shadow_bias=.032
	sun.shadow_normal_bias=.58
	sun.shadow_blur=1.22
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality.cascades==2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1=.25 if quality.cascades==2 else .104
	sun.directional_shadow_split_2=.32
	sun.directional_shadow_split_3=.65
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_max_distance=quality.shadow_metres
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white=12.
	env.tonemap_exposure=m.exposure
	env.ambient_light_color=m.ambient
	env.ambient_light_energy=m.fill+flash*.23
	env.fog_enabled=true
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_depth_begin=lerpf(52.,28.,m.air.w)
	env.fog_depth_end=quality.horizon_metres*lerpf(1.,.6,m.air.w)
	env.fog_depth_curve=1.62
	env.fog_sky_affect=.28
	env.fog_density=.39+.33*m.air.w
	env.fog_light_color=m.edge
	env.fog_light_energy=.76
	env.fog_sun_scatter=.035
	env.glow_intensity=.16
	env.glow_bloom=.003
	env.ssao_enabled=quality.occlusion
	if quality.occlusion:
		env.ssao_radius=.86
		env.ssao_intensity=.69
	if not env.sky: return
	var sky=env.sky.sky_material
	if sky is ProceduralSkyMaterial:
		# The city still owns the panorama and reflections. Avoid spending
		# a radiance update per frame during a steady local sky.
		next_sky-=dt
		if next_sky<=0. or absf(sky.sky_top_color.r-m.top.r)>.027:
			next_sky=.17
			sky.sky_top_color=m.top
			sky.sky_horizon_color=m.edge
			sky.ground_horizon_color=m.edge
			sky.ground_bottom_color=m.top.darkened(.52)
			sky.sun_angle_max=1.75
			sky.sun_curve=.14
			sky.sky_cover_modulate=Color(m.ambient,.065+.33*m.air.x)
			if host.districts.xinhai: host.districts.line.sky.publish(sky)
	elif not climate and sky is ShaderMaterial and not original:
		# In main the black disc is explicitly drawn by the authored story
		# eclipse, not an invalid shadow or negative exposure.
		original=sky
		var adjusted:=Shader.new()
		adjusted.code=sky.shader.code.replace("1.7*exp(-edge*380.)",".32*exp(-edge*205.)").replace("vec3(.008,.011,.019),disk*mask","base*.46,disk*mask")
		var local:ShaderMaterial=sky.duplicate()
		local.shader=adjusted
		for key in ["dawn","storm","pano"]: local.set_shader_parameter(key,sky.get_shader_parameter(key))
		env.sky.sky_material=local
	elif original and sky is ShaderMaterial:
		for key in ["dawn","storm"]:
			if sky.get_shader_parameter(key)!=original.get_shader_parameter(key):
				sky.set_shader_parameter(key,original.get_shader_parameter(key))

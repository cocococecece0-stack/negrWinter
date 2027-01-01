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
var atlas_air=preload("res://native/environment/synoptic.gd").new()
var atlas_override:=-1
var atlas_command:=-1
var atlas_day:=false
var atlas_owned:=false


func solar(hours: float, area: int, air: Vector4, wet: float, snow: float) -> Dictionary:
	var theta := TAU*(hours-6.)/24.
	var elevation := sin(theta)
	# Equinox arc in local east/north axes. The disc crosses the horizon,
	# while the single shadow caster hands over to the moon at twilight.
	var latitude:float=[1.02,.63,.48,.83][area]
	var meridian:float=[.23,.77,1.04,-.43][area]
	var disc:=Vector3(cos(theta),elevation*cos(latitude),elevation*sin(latitude)).rotated(Vector3.UP,-meridian)
	var lunar:Vector3=(-disc).rotated(Vector3.UP,.19)
	var night:=1.-smoothstep(-.215,.114,elevation)
	var day:=smoothstep(-.066,.38,elevation)
	var rim:=smoothstep(-.157,.035,elevation)*(1.-smoothstep(.045,.44,elevation))
	var blue_hour:=(1.-day)*smoothstep(-.33,-.125,elevation)
	var dense:=smoothstep(.42,.98,air.x)
	var dusk:=rim*(1.-air.x*.57)
	var key_y:=asin(sqrt(disc.y*disc.y+.0016))
	# Spread the azimuth handoff over the low-angle arc. Both transitions
	# rotate in the same direction, crossing midnight modulo one turn.
	# Bias the interpolated arc towards dark hours, so lit façades
	# still cast in the direction of the visible afternoon disc.
	var dawn:=smoothstep(-1.13,.17,theta)
	var sunset:=smoothstep(PI-.17,PI+1.18,theta)
	var heading:=atan2(disc.z,disc.x)+(PI-.19)*(1.-dawn)-(PI+.19)*sunset
	var toward:=Vector3(cos(heading)*cos(key_y),sin(key_y),sin(heading)*cos(key_y))
	var blue:Color=LOW[area].lerp(SKY[area],day)
	var edge:Color=NIGHT[area].lerp(RIM[area],day)
	var evening:=hours>12.
	var honey:=Color("ffb369") if evening else Color("ffcf9b")
	edge=edge.lerp(Color("707fb3"),blue_hour*.50)
	edge=edge.lerp(DUSK[area].lerp(honey,.43),dusk*.9)
	blue=blue.lerp(edge,air.x*.27)
	var key:Color=Color("a0bce8").lerp(Color("fff0d6"),day).lerp(honey,dusk)
	var fill:Color=FILL[area].lerp(edge,.29).lerp(Color("6884b5"),blue_hour*.26)
	# Bias clear skies towards the directional key. Keep skylight in overcast
	# weather and leave the permanent Noctis night palette alone.
	var clear_key:=day*(1.-smoothstep(.16,.78,air.x)) if area!=3 else 0.
	fill=fill.lerp(Color("9ebde2"),.13*clear_key)
	var direct:=.218*night+1.51*day+.53*dusk+.145*clear_key
	return {"sun":toward,"disc":disc,"lunar":lunar,
		"energy":(.048+direct)*(1.-air.x*.49-.13*dense),
		"key":key.lerp(FILL[area],air.x*.42),"top":blue,"edge":edge,"ambient":fill,
		"fill":.322+day*.231+air.x*.09-.07*clear_key,"exposure":1.031-.086*day-.036*snow,
		"air":air,"phase":night,"wet":wet,"snow":snow,"lamp":AMBER[area]}

# A visual interpretation of the existing reservoirs. Resolve rare windows from
# the saved civil cursor, including time spent on other charts. No RNG or timers.
func local_front(a,zone:String,h:float,cursor:float)->String:
	var chapter:=floori(cursor/210.)+floori(a.sequence*19.)
	var night:=h<5.6 or h>19.4
	var rim:=absf(h-6.)<.92 or absf(h-18.)<.92
	if zone=="NOCTIS":
		if a.rainfall>.67: return "chrono_storm" if chapter%4==1 else "storm"
		if a.rainfall>.08: return "overcast_deck" if chapter%3==0 else "rain"
		return "moon" if chapter%3==1 else "blue"
	if a.snowfall>.78:return "blizzard"
	if a.temperature<4. and a.rainfall>.05:
		if a.ice>.09 or a.temperature<-.2:return "glaze"
		return "sleet" if a.snowfall>.12 else "thaw"
	if zone in ["MOROZOV","CORRIDORS"] and a.temperature< -8. and night and a.cloud<.42:
		if chapter%5==0:return "aurora"
		if chapter%3==1:return "pillars"
	if a.snowfall>.3:return "snow"
	if a.rainfall>.08:
		if zone=="XINHAI":
			if chapter%6==0:return "held_rain"
			if a.rainfall>.81:return "storm"
			if chapter%3==1:return "steam"
		if zone=="AURELIA":
			if rim and not night and a.rainfall<.65:return "sunshower"
			if a.rainfall>.86 and chapter%4==3:return "hail"
			if a.rainfall>.77:return "surge" if chapter%4==2 else "storm"
		if a.rainfall>.79:return "storm"
		return "rain" if a.rainfall>.34 else "drizzle"
	if a.mist>.67:return "fog"
	if night:
		if zone=="XINHAI" and a.temperature>17. and chapter%3==1:return "fireflies"
		if a.cloud<.36:return "shower" if chapter%8==3 else "stars"
		return "blue"
	if rim:return "gold" if a.cloud<.41 else "crimson"
	if zone=="AURELIA" and a.cloud>.51:return "salt"
	if a.cloud<.29 and h>10. and h<14. and chapter%53==0:return "eclipse"
	if a.cloud>.53:return "cloud"
	return "clear"

# Surface in canonical metres. Do not change terrain, world origin or flight.
# Flight over Noctis and the Forge keeps the original crossings at 151/91 m.
func deck_level()->float:
	if source.region=="ATLAS":return 91.
	if source.region=="NOCTIS":return 151.
	if source.region=="CORRIDORS":return 467.-source.offset.y
	return [196.,148.,126.,151.][region]

func _atlas(host,h:float,eye:Vector3,preview:bool)->String:
	if source.visual_tick<0. or host.stage==7:return ""
	atlas_air.sample(source.seed_id,source.visual_tick)
	var row:Dictionary=atlas_air.cells[5]
	if not preview and not host.get_tree().paused:
		if atlas_owned and (host.weather!=atlas_command or host.day!=atlas_day):
			atlas_override=atlas_air.serial
		atlas_owned=true
		if atlas_override!=atlas_air.serial:
			var weather:=atlas_air.switch_for(5)
			var day:=h>=5.8 and h<18.45
			if host.weather!=weather or host.day!=day:
				host.weather=weather
				host.day=day
				host.atmosphere()
		atlas_command=host.weather
		atlas_day=host.day
	if atlas_override==atlas_air.serial:return ""
	if eye.y>deck_level()+12. and row.id in ["overcast_deck","rain","storm"]:return "breakthrough"
	return row.id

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
		if not a:
			id=_atlas(host,star_hour,eye,not photo.is_empty())
			if id=="":id=["rain","clear","storm"][host.weather]
		else:
			id=climate.automatic_id
			if id=="":id=local_front(a,source.region,star_hour,climate.clock.seconds)
	# The clock keeps ticking in the chasm. Only sunlight at street level
	# is remapped, leaving the night city and the mountain sunrise distinct.
	if source.region=="NOCTIS" and hour<0. and not source.projection.has("hour"):
		star_hour=fposmod(23.5+1.85*sin(star_hour*TAU/24.),24.)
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
	var cloud_height:=deck_level()
	var mountain:bool=source.region!=""
	var deck:=smoothstep(cloud_height-92.,cloud_height-18.,eye.y) if mountain else 0.
	var low_lid:=(.21+.66*smoothstep(.37,.93,air.x))*smoothstep(.17,.39,air.x)*(1.-.48*air.z)
	var shelf:=0.
	var pulse:=0.
	if not custom and photo.is_empty():
		if climate and climate.automatic_id!="" and climate.forecast.serial>=0:
			var row:Dictionary=climate.forecast.cells[climate.state.local_band]
			if row.roll%5==0 and id in ["storm","surge","chrono_storm"]:shelf=1.
			pulse=a.lightning
		elif not climate and atlas_owned and atlas_override!=atlas_air.serial and host.stage!=7:
			pulse=atlas_air.cells[5].flash
			if atlas_air.cells[5].roll%5==0 and id=="storm":shelf=1.
	elif id in ["chrono_storm","surge"]:shelf=1.
	deck=maxf(deck,low_lid)
	var above:=smoothstep(cloud_height-9.,cloud_height+16.,eye.y) if mountain else 0.
	camera_height=cloud_height
	var near_cloud:float=deck*(1.-smoothstep(1.,23.,absf(eye.y-cloud_height)))
	air=air.lerp(Vector4(.18,0.,0.,.086),above)
	var result:=solar(star_hour,region,air,wet,snow)
	# Complementary local colour at the two solar shoulders. It evolves
	# even through a front whose nominal state is unchanged.
	var dusk_amount:=1.-smoothstep(.015,.36,absf(sin((star_hour-6.)*TAU/24.)))
	var cobalt:=smoothstep(.08,.77,result.phase)*(1.-smoothstep(.79,1.,result.phase))
	result.top=result.top.lerp(Color("30466e"),.48*cobalt)
	result.edge=result.edge.lerp(Color("e99667") if star_hour>12. else Color("e6b2a3"),dusk_amount*.33*(1.-.67*air.x))
	result.ambient=result.ambient.lerp(Color("7593b6"),cobalt*.28)
	var breaks:float=smoothstep(.16,.94,above)
	var uplight:=0.
	match id:
		"gold","crimson":
			var accent:=Color("ffb259") if id=="gold" else Color("df776c")
			result.edge=result.edge.lerp(accent,.55)
			result.key=result.key.lerp(accent,.32)
			result.top=result.top.lerp(Color("615873"),.34)
		"blue":
			result.edge=result.edge.lerp(Color("506e99"),.34)
			result.key=result.key.lerp(Color("8fb5e7"),.43)
		"sunshower":
			# Low sun behind a clearing. Keep native surface rain and traction.
			result.energy*=1.32
			result.key=result.key.lerp(Color("ffdd96"),.36)
		"chrono_storm","breakthrough":
			uplight=.52 if id=="chrono_storm" else .83
		"fog","steam","salt":
			result.edge=result.edge.lerp(Color("e3dac2") if id=="fog" else Color("92b6bc"),.32*(1.-result.phase))
		"eclipse":
			result.energy*=.42 if native else .86
			result.top=result.top.lerp(Color("314054"),.57)
			result.fill*=.77
	result.ambient=result.ambient.lerp(result.edge,.095)
	result.fill*=lerpf(.92,1.02,air.x)
	# Keep a coloured diffuse bounce at night. A near-black skyline alone
	# loses wool, tyres and door reveals in sheltered areas on GLES.
	var bounce:float=[.038+.103*snow,.057*wet,.095*wet,.036][region]
	result.fill+=(.134+bounce)*result.phase
	result.ambient=result.ambient.lerp(Color("b4bed0"),.22*result.phase)
	result.exposure+=.044*result.phase
	# Snow sends diffuse street light back into a low cloud base. Warm the
	# bounced component, leaving the moon and unlit upper air distinct.
	var veil:=smoothstep(.28,.92,air.x)
	var powder:float=air.z*veil
	var city_spill:float=source.pollution*veil*result.phase*(1.-above)
	var overcast:float=result.phase*veil
	var pavement:=Color("827675") if region==0 else Color("73656a")
	result.edge=result.edge.lerp(Color("666073"),.39*overcast)
	result.edge=result.edge.lerp(pavement,city_spill*(.32+.17*powder))
	result.top=result.top.lerp(Color("393849"),.45*overcast)
	result.ambient=result.ambient.lerp(Color("c8c3bd"),overcast*(.35+.21*powder))
	result.key=result.key.lerp(Color("e2dfda"),.42*overcast)
	result.fill+=.044*city_spill+.052*powder
	# Side-lit walls and receding cloud ridges keep their mid-tone contrast.
	var last_ray:=smoothstep(.015,.15,absf(result.disc.y))*(1.-smoothstep(.22,.49,absf(result.disc.y)))
	result.key=result.key.lerp(Color("ffbc7e"),last_ray*(1.-result.phase)*.55*(1.-veil))
	result.top=result.top.lerp(Color("424c75"),last_ray*result.phase*.29*(1.-veil))
	result.energy*=lerpf(.935,.89,air.x)
	result.key=result.key.lerp(Color("ffcc84"),uplight*(.24+.61*breaks))
	var weights=source.projection.get("region_weights")
	if weights is Dictionary:
		var total:=0.
		for i in 4:
			var value=weights.get(Source.Regions.IDS[i],0.)
			if not (value is float or value is int) or not is_finite(value) or value<=0.: continue
			var w:=minf(value,1.)
			total+=w
			var local:=solar(star_hour,i,air,wet,snow)
			for k in ["top","edge","ambient","lamp","key","sun","disc","lunar"]:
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
	# Clear the direct beam above the deck without replacing the sun's
	# azimuth. The high Noctis shelf alone has perpetual warm uplight.
	var golden:float=above if source.region=="NOCTIS" or id=="breakthrough" else above*(1.-dark)
	var cleared:float=above*(1.-.73*dark)+golden*dark*.73
	# The elevated Noctis horizon is lit at a grazing angle. Rotate the
	# visible source and the one shadow caster together about that bearing.
	var crown:float=golden*dark if source.region=="NOCTIS" else 0.
	if crown>.0:
		var low:Vector3=Vector3(result.sun.x,.135,result.sun.z).normalized()
		result.sun=Vector3(result.sun).slerp(low,crown)
	if golden>.0 and dark>.0:
		var lifted:Vector3=Vector3(result.sun.x,maxf(.127,result.sun.y),result.sun.z).normalized()
		result.disc=Vector3(result.disc).normalized().slerp(lifted,golden*dark)
	result.key=result.key.lerp(gold,golden*.41+.38*crown)
	result.edge=result.edge.lerp(Color("ffc079"),golden*(.37+.32*uplight+.2*twilight))
	result.edge=result.edge.lerp(Color("ffba70"),crown*.83)
	result.top=result.top.lerp(Color("7298cb"),golden*.55)
	result.energy=lerpf(result.energy*(record.energy if custom else 1.),1.18,cleared)
	result.phase=dark*(1.-golden)
	result.stars=1.86 if id in ["stars","shower"] else .83
	result.milk=event_weight if id=="fog" else 0.
	result.coastal=event_weight if id in ["salt","surge"] else 0.
	result.season=event_weight if id=="thaw" else 0.
	result.exposure+=.042*roof-.082*above
	result.fill+=.08*roof+.19*above
	result.lamp=result.lamp.lerp(Color("ffcf85"),warm*.32)*lerpf(.86,1.09,record.lamp)
	result.merge({"shelf":shelf,"pulse":pulse,"wind":breeze,"gust":gust,"ice":frozen,"temp":temp,"deck":deck,"above":above,
		"cloud":near_cloud,"hail":record.hail,"pollution":source.pollution,"density":record.density,
		"aurora":aurora,"rainbow":rainbow,"halo":event_weight if event=="halo" else 0.,
		"eclipse":event_weight if event=="eclipse" else 0.,"moon":event_weight if event=="moon" else 0.,
		"comet":event_weight if event=="shooting" else 0.,"fireflies":event_weight if event=="fireflies" else 0.,
		"steam":event_weight if event=="steam" else 0.,"hold":event_weight if event=="hold" else 0.,
		"gold":event_weight if event=="chrono" else 0.,"saturation":float(photo.get("saturation",1.)),
		"under":float(source.projection.get("underwater",false)==true)})
	return result

const CROSSING_FIELDS=["deck","above","cloud","pulse"]
const CLOCK_FIELDS=["sun","disc","lunar","phase","wet","snow","ice","air","temp","wind","gust"]
const CLOUD_FIELDS=["sun","disc","key","energy","top","edge","fill","phase","exposure","air"]

func apply(host,climate,dt:float,lights:bool,quiet:bool,eye:Vector3,photo:Dictionary):
	seconds+=dt
	roof=move_toward(roof,1. if climate and climate.indoors else 0.,dt*.88)
	var data:=target(host,climate,eye,photo)
	if source.reset:
		instant=true
		source.reset=false
	var duration:float=transition if transition>=0. else catalog.table[chosen].seconds
	var civil:bool=transition<0. and source.front=="" and source.visual_tick>=0. and photo.is_empty()
	if civil:duration=clampf(duration*.46,30.,58.)
	returning=maxf(0.,returning-dt)
	var u:=1.-exp(-minf(.25,dt)*4.605/maxf(.04,duration))
	var fast:=1.-exp(-minf(.12,dt)*quality.response)
	if returning>0.: u=fast
	if mix_state.is_empty() or instant:
		mix_state=data
		next_sky=0.
		instant=false
	else:
		var across_layer:bool=data.above>.01 or data.cloud>.01 or mix_state.cloud>.01 or mix_state.above>.01
		var free_wind:bool=not forecast and not source.front
		for k in data:
			# The envelope is already a smooth function of distance in metres.
			# A second weather tween makes a fast crossing trail the camera.
			if k in CROSSING_FIELDS:
				mix_state[k]=data[k]
				continue
			var rapid:bool=k=="under" or (civil and k in CLOCK_FIELDS) or (across_layer and k in CLOUD_FIELDS) or (free_wind and (k=="wind" or k=="gust"))
			mix_state[k]=lerp(mix_state[k],data[k],fast if rapid else u)
	mix_state.sun=mix_state.sun.normalized()
	ice=mix_state.ice
	wind=mix_state.wind
	if not lights: return
	var sun:DirectionalLight3D=host.weather_sun if climate else host.sun
	var env:Environment=host.weather_environment.environment if climate else host.env
	var m:=mix_state
	var flash:float=0.
	if photo.is_empty() and not (climate and climate.indoors):
		flash=(climate.state.lightning if climate else m.pulse)*quality.flash_scale*(.052 if quiet else .48)*(1.-.85*m.above)
	if m.sun.length_squared()>.001: sun.global_basis=Basis.looking_at(-m.sun.normalized(),Vector3.UP)
	sun.light_color=m.key.lerp(Color("dde9ff"),minf(1.,flash*2.))
	sun.light_energy=m.energy+flash
	sun.light_specular=.69+.15*m.wet
	# Reapply on profile changes or when a city reconfigures its light.
	# Rewriting an identical light parameter can invalidate shadow caches.
	if not is_equal_approx(sun.shadow_bias,.032):sun.shadow_bias=.032
	if not is_equal_approx(sun.shadow_normal_bias,.58):sun.shadow_normal_bias=.58
	if not is_equal_approx(sun.shadow_blur,1.22):sun.shadow_blur=1.22
	var two:bool=quality.cascades==2 or preload("res://native/interface/options.gd").values.shadow_grade<2
	var split:=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if two else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	if sun.directional_shadow_mode!=split:sun.directional_shadow_mode=split
	var near_split:=.25 if quality.cascades==2 else .104
	if not is_equal_approx(sun.directional_shadow_split_1,near_split):sun.directional_shadow_split_1=near_split
	if not is_equal_approx(sun.directional_shadow_split_2,.32):sun.directional_shadow_split_2=.32
	if not is_equal_approx(sun.directional_shadow_split_3,.65):sun.directional_shadow_split_3=.65
	if sun.directional_shadow_blend_splits!=(quality.cascades==4):sun.directional_shadow_blend_splits=quality.cascades==4
	if sun.directional_shadow_max_distance>quality.shadow_metres:sun.directional_shadow_max_distance=quality.shadow_metres
	var tone:=Environment.TONE_MAPPER_ACES if RenderingServer.get_current_rendering_method()=="gl_compatibility" else Environment.TONE_MAPPER_AGX
	if env.tonemap_mode!=tone:env.tonemap_mode=tone
	if env.tonemap_agx_white!=12.:env.tonemap_agx_white=12.
	env.tonemap_exposure=m.exposure
	if env.ambient_light_source!=Environment.AMBIENT_SOURCE_COLOR:env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=m.ambient
	env.ambient_light_energy=m.fill+flash*.23
	env.fog_enabled=bool(preload("res://native/interface/options.gd").values.haze)
	if env.fog_mode!=Environment.FOG_MODE_DEPTH:env.fog_mode=Environment.FOG_MODE_DEPTH
	var start_depth:=lerpf(52.,28.,m.air.w)
	var far_depth:float=quality.horizon_metres*lerpf(1.,.6,m.air.w)*(1.-.43*m.milk-.105*m.coastal)
	# Extinction grows faster than drizzle rate. Preserve nearby road edges.
	var squall:float=smoothstep(.48,.99,maxf(m.air.y,m.air.z))*(1.-m.above)*(1.-.72*roof)
	var whiteout:float=squall*m.air.z
	start_depth=lerpf(start_depth,9.8-4.2*whiteout,squall)
	far_depth=lerpf(far_depth,168.-63.*whiteout,squall)
	env.fog_depth_curve=lerpf(1.62,1.11,squall)
	if not is_equal_approx(env.fog_sky_affect,.19):env.fog_sky_affect=.19
	var base_density:float=(.36+.31*m.air.w+.21*m.milk+.085*m.coastal)*(1.-.38*m.above)
	env.fog_light_energy=.69+.1*m.coastal
	if not is_equal_approx(env.fog_sun_scatter,.035):env.fog_sun_scatter=.035
	env.fog_depth_begin=lerpf(start_depth,1.,maxf(m.cloud,m.under))
	env.fog_depth_end=lerpf(far_depth,34.,maxf(m.cloud,m.under))
	env.fog_density=lerpf(lerpf(base_density,.815+.08*whiteout,squall),.96,maxf(m.cloud,m.under))
	var mist:Color=m.edge.lerp(m.top,.2*m.above).lerp(m.ambient,.20*squall+.12*whiteout)
	# Keep wind-blown crystals luminous in the middle distance without
	# changing the geometric depth ramp, the haze switch or the far clip.
	mist=mist.lerp(Color("b1aa9f"),.19*whiteout*m.phase)
	mist=mist.lerp(Color("b3b5b6"),.29*m.milk*(1.-.59*m.phase))
	env.fog_light_color=mist.lerp(Color("387687"),m.under)
	if original_adjustment.is_empty(): original_adjustment={"on":env.adjustment_enabled,"sat":env.adjustment_saturation}
	var sat:=clampf(m.saturation,.25,1.4)
	env.adjustment_enabled=original_adjustment.on or absf(sat-1.)>.005
	env.adjustment_saturation=original_adjustment.sat*sat if absf(sat-1.)>.005 else original_adjustment.sat
	if not is_equal_approx(env.glow_intensity,.16):env.glow_intensity=.16
	if not is_equal_approx(env.glow_bloom,.003):env.glow_bloom=.003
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

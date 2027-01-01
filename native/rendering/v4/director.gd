extends Node
## Scene-scoped. Only listens for cancellation. No gameplay input or saves.
signal audio_cue(kind:StringName, at:Vector3)
const HIGH = preload("mobile_high.tres")
const ULTRA = preload("pc_ultra.tres")
var light=preload("light.gd").new()
var library=preload("library.gd").new()
var host
var climate
var quality
var omit:=""
var rewind:=0.
signal weather_changed(preset_id:String,blend_sec:float)
signal wind_updated(vector:Vector3,strength:float)
signal thunder_strike(delay_sec:float,world_pos:Vector3)
signal cloud_layer_crossed(going_up:bool)
signal cabin_shelter_changed(factor:float)
var sea=preload("../wave4/clouds/sea.gd").new()
var photo=preload("../wave4/photo/session.gd").new()
var zone:=""
var last_weather:=""
var last_wind:=Vector3.INF
var edge:=false
var shelter:=-1.
var coffee:Node3D
var vent:Node3D
var frozen:=0.
var reset:=true
var prior_id:=""
var saved:Dictionary={}
var last_cam:=0
var sky_speed:=1.
var stopping:=false
var held_front:=false

# Read-only output for Flight and the audio mix. Never steers the controller.
func air_sample()->Dictionary:
	var m:Dictionary=light.mix_state
	if m.is_empty():return {}
	var chart=climate.forecast if climate else light.atlas_air
	var band:int=climate.state.local_band if climate else 5
	var forecast:Dictionary=chart.outlook(band)
	return {"preset":light.chosen,"outlook":forecast,"hour":chart.hour(light.source.visual_tick),
		"wetness":m.wet,"snow_cover":m.snow,"rain":m.air.y,"snow":m.air.z,
		"glaze_mm":climate.state.ice_mm if climate else 0.,"flash":m.pulse,"aurora":m.aurora,
		"chrono_stop":fx.hold,"manual":climate.automatic_id=="" if climate else light.atlas_override==chart.serial,
		"region_id":zone,"wind_mps":Vector3(light.wind.x,0.,light.wind.y),
		"gust":m.gust,"cloud":m.cloud,"above":m.above,"deck_local_y":light.camera_height,
		"shelter":shelter,"ice":m.ice,"visual_only":photo.token!=0 or light.forecast!="" or light.returning>0.}

func _precipitation():
	var active:bool=bool(preload("res://native/interface/options.gd").values.atmosphere) and omit!="particles"
	var m:Dictionary=light.mix_state
	if climate:
		climate.showers.render(active and m.air.y>.006,fx.hold,m.above)
		climate.spray.visible=active and not fx.hold and m.above<.93 and (m.air.y>.006 or m.wet>.13 or m.snow>.06)
		if climate.state.region==0:
			var flakes:GPUParticles3D=climate.weather.snowfall.particles
			flakes.visible=active and m.air.z>.006 and m.above<=.97 and climate.showers.exposed_snow
	else:
		if fx.hold!=stopping:
			if fx.hold:sky_speed=host.rain.speed_scale
			host.rain.speed_scale=0. if fx.hold else sky_speed
			stopping=fx.hold
		host.rain.visible=active and m.above<.97 and m.air.y>.012


func _capture(obj,fields:String):
	var values:Dictionary={}
	for k in fields.split(" "): values[k]=obj.get(k)
	saved[obj]=values

func view()->Camera3D:
	return get_viewport().get_camera_3d()

func begin_photo(settings:Dictionary)->int: return photo.begin(self,settings)
func edit_photo(token:int,settings:Dictionary)->bool: return photo.edit(self,token,settings)
func end_photo(token:int)->bool: return photo.end(self,token)
func cancel():
	if photo.token: end_photo(photo.token)
	reset=true

func _unhandled_key_input(event:InputEvent):
	if photo.token and event.is_action_pressed("ui_cancel"): cancel()

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST or what==NOTIFICATION_APPLICATION_PAUSED: cancel()

func echo_inspect(pos:Vector3):
	if not photo.token and fx and omit!="effects": fx.start("inspect",pos,pos)

func hold_rain(duration:float):
	if is_finite(duration): frozen=clampf(duration,0.,14.)

func _signals():
	var m:Dictionary=light.mix_state
	if light.chosen!=last_weather:
		last_weather=light.chosen
		weather_changed.emit(last_weather,light.catalog.table[last_weather].seconds)
	var v:=Vector3(light.wind.x,0.,light.wind.y)
	if v.distance_squared_to(last_wind)>.0225:
		last_wind=v
		wind_updated.emit(v,m.gust)
	var car=library.car
	var cabin:float=1. if is_instance_valid(car) and car.occupied and car.cockpit else light.roof
	if absf(shelter-cabin)>.04:
		shelter=cabin
		cabin_shelter_changed.emit(shelter)
	if climate:
		var day=climate.daylight
		if day.flash_edge and not edge:
			thunder_strike.emit(maxf(0.,day.thunder_left),day.source+light.source.offset)
			if not muted:
				cue("fork",day.source+Vector3.UP*63.,day.source)
				if m.gold>.08:
					cue("inspect",day.source,day.source)
		edge=day.flash_edge
	elif light.atlas_owned:
		# Atlas has no expedition Daylight node. Expose the same delayed
		# cue to subscribers, without adding another audio player.
		if m.pulse>.07 and not edge:
			var origin:Vector3=view().global_position
			var away:=Vector3(light.wind.x,0.,light.wind.y).normalized()
			if away.is_zero_approx():away=Vector3.FORWARD
			var radius:float=465.+float(light.atlas_air.cells[5].roll%251)
			var bolt:=origin-away*radius
			thunder_strike.emit(radius/343.,bolt+light.source.offset)
			if not muted:cue("fork",bolt+Vector3.UP*88.,bolt)
		edge=m.pulse>.07

var fx
var precipitation:=preload("precipitation.gd").new()
var muted:=false

func _ready():
	host=get_parent()
	process_mode=Node.PROCESS_MODE_ALWAYS
	process_priority=85
	climate=host.get_node_or_null("Climate")
	quality=ULTRA if RenderingServer.get_current_rendering_method()=="forward_plus" else HIGH
	light.quality=quality
	if not light.catalog.validate():
		push_error("Invalid visual presets")
		set_process(false)
		return
	light.source.bind(host)
	var env:Environment=host.weather_environment.environment if climate else host.env
	var sun:DirectionalLight3D=host.weather_sun if climate else host.sun
	_capture(sun,"sky_mode global_basis light_color light_energy light_specular shadow_bias shadow_normal_bias shadow_blur directional_shadow_mode directional_shadow_split_1 directional_shadow_split_2 directional_shadow_split_3 directional_shadow_blend_splits directional_shadow_max_distance")
	_capture(env,"tonemap_mode tonemap_agx_white tonemap_exposure ambient_light_source ambient_light_color ambient_light_energy fog_enabled fog_mode fog_depth_begin fog_depth_end fog_depth_curve fog_sky_affect fog_density fog_light_color fog_light_energy fog_sun_scatter glow_intensity glow_bloom ssao_radius ssao_intensity adjustment_enabled adjustment_saturation")
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		_capture(env.sky.sky_material,"sky_top_color sky_horizon_color ground_horizon_color ground_bottom_color sun_angle_max sun_curve sky_cover_modulate")
	add_child(sea)
	sea.build(quality==ULTRA)
	library.quality=quality
	fx=preload("effects.gd").new()
	add_child(fx)
	fx.build(quality)
	add_child(precipitation)
	precipitation.build(quality==ULTRA)
	if climate:
		host.world.history_step.connect(_history)
		climate.contact.footfall.connect(_step)
	for n in host.find_children("*","Node3D",true,false): library.observe(n)
	get_tree().node_added.connect(_added)
	get_tree().node_removed.connect(library.forget)

func configure(skip:String,diagnostic:String):
	omit=skip
	library.skip=omit
	library.debug=maxi(0,library.VIEWS.find(diagnostic))

func _added(n:Node):
	if n is Node3D and host.is_ancestor_of(n): library.observe(n)

func bind_projection(read_only:Callable):
	light.source.provider=read_only
	reset=true

func present(hours:float,sky:String="",snap:=false):
	if not is_finite(hours): return
	light.transition=1.5 if hours>=0. or sky!="" else -1.
	light.hour=hours
	light.forecast=sky
	light.instant=snap

func road_masks(texture:Texture2D, rectangle:Rect2):
	library.road_bounds=Vector4(rectangle.position.x,rectangle.position.y,rectangle.size.x,rectangle.size.y)
	library.road_map=texture
	for rec in library.entries.values():
		if rec.domain in ["road","snow"]:
			rec.mat.set_shader_parameter("rv_road_map",texture)
			rec.mat.set_shader_parameter("rv_block",library.road_bounds)

func _history(action:StringName,_record:Dictionary):
	if action not in [&"object",&"restore",&"sector"]: return
	cancel()
	light.instant=true
	var p:Vector3=host.player.global_position
	cue("echo" if action==&"object" else "macro",p,p)

func _step(surface:StringName,at:Vector3,strength:float):
	if strength>.065 and surface in [&"water",&"wet",&"snow",&"slush"]:
		cue("dust" if surface==&"snow" else "splash",at,at+Vector3.UP*.32)

func cue(kind:StringName,from:Vector3,to:Vector3) -> bool:
	var particle:=kind in [&"splash",&"dust"]
	if not fx or (omit=="effects" and not particle) or (omit=="particles" and particle): return false
	if kind in [&"echo",&"macro"]: rewind=1.
	fx.gain=.17 if muted else quality.flash_scale
	if not fx.start(kind,from,to): return false
	if not photo.token: audio_cue.emit(kind,to+light.source.offset)
	return true

func _process(dt:float):
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var cam:=view()
	if not cam: return
	var changed:bool=last_cam!=cam.get_instance_id()
	last_cam=cam.get_instance_id()
	if photo.token and (changed or light.source.reset or (not climate and host.hp<=0.)): cancel()
	if get_tree().paused and not photo.token and light.returning<=0.:
		# Settings can be changed with the simulation paused.
		if not light.mix_state.is_empty():
			var on:bool=bool(preload("res://native/interface/options.gd").values.atmosphere)
			fx.dust.visible=on and fx.visible_drops>0
			precipitation.sync(self,cam,0.,on and omit!="particles")
			var env:Environment=host.weather_environment.environment if climate else host.env
			if omit!="light":env.fog_enabled=bool(preload("res://native/interface/options.gd").values.haze)
			_precipitation()
		return
	if light.source.reset:
		sea.flow=Vector2.ZERO
		fx.stop_all()
		frozen=0.
		rewind=0.
		edge=climate.daylight.flash_edge if climate else false
	var jump:bool=reset or changed or light.source.reset or light.instant
	light.apply(host,climate,dt,omit!="light",muted,cam.global_position,photo.data)
	if zone!=light.source.region:
		if photo.token: cancel()
		fx.stop_all()
		frozen=0.
		zone=light.source.region
		jump=true
	if not photo.token and light.chosen!=prior_id:
		held_front=false
		prior_id=light.chosen
	if light.chosen=="held_rain" and not held_front and light.mix_state.air.y>.23 and not photo.token and not get_tree().paused and light.returning<=0.:
		if zone in ["XINHAI","CORRIDORS"] and not (climate and climate.canopy.blocked):
			hold_rain(3.6)
			held_front=true
	if omit!="light":
		var key:DirectionalLight3D=host.weather_sun if climate else host.sun
		if omit!="sky": key.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sea.draw(self,cam,dt,jump)
	reset=false
	if not photo.token and not get_tree().paused and light.returning<=0.: _signals()
	frozen=move_toward(frozen,0.,dt)
	rewind=move_toward(rewind,0.,dt*.95)
	var foot:=Vector4.ZERO
	if climate:
		var p=host.player
		var at:Vector3=p.global_position
		if p.is_on_floor(): foot=Vector4(at.x,at.y-.81,at.z,1.)
	if omit!="materials":
		if not fx.hold and not get_tree().paused and not photo.token:library.surface_clock+=dt
		var origin:Vector3=light.source.address-cam.global_position
		var uv:Vector2=Vector2(origin.x,origin.z)*.00076-sea.flow*.60
		library.sheet=Vector4(uv.x,uv.y,light.camera_height,light.mix_state.deck)
		library.update(light,foot,rewind,light.ice)
	else: library.queued.clear()
	fx.advance(dt,self)
	if jump:precipitation.clear_field()
	precipitation.sync(self,cam,dt,omit!="particles" and bool(preload("res://native/interface/options.gd").values.atmosphere))
	_precipitation()

func report()->Dictionary:
	return {"bound":library.links.size(),"materials":library.entries.size(),"domains":str(library.counts),
		"phase":light.mix_state.phase,"exposure":light.mix_state.exposure,"wet":light.mix_state.wet,
		"rewind":rewind,"profile":quality.resource_path.get_file(),"drops":fx.visible_drops if fx else 0,"effects":fx.active if fx else 0}

func _exit_tree():
	var tree=get_tree()
	if tree.node_added.is_connected(_added): tree.node_added.disconnect(_added)
	if tree.node_removed.is_connected(library.forget): tree.node_removed.disconnect(library.forget)
	if climate:
		if is_instance_valid(host.world) and host.world.history_step.is_connected(_history): host.world.history_step.disconnect(_history)
		if climate.contact.footfall.is_connected(_step): climate.contact.footfall.disconnect(_step)
	cancel()
	if climate and is_instance_valid(climate):
		climate.showers.restore_motion()
		climate.spray.show()
	elif not climate and stopping and is_instance_valid(host.rain):
		host.rain.speed_scale=sky_speed
	light.source.release()
	library.release()
	if host.is_inside_tree():
		for obj in saved:
			if is_instance_valid(obj) and (not obj is Node or obj.is_inside_tree()):
				for k in saved[obj]: obj.set(k,saved[obj][k])
	saved.clear()

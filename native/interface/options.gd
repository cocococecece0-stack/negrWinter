extends RefCounted
const Diagnostics=preload("acceptance.gd")
const Profile=preload("../morozov_visual_profile.gd")
const QUALITY=preload("../quality.gd")
const FILE="user://interface.cfg"
const INPUT="user://touch_controls.cfg"
const Disk=preload("../release/profile.gd")
const DEFAULT={"left":0,"sway":100,"range":100,"shadow":0,"shadow_grade":1,"atmosphere":1,"haze":1,"dnd":0,"music":100,"effects":100,"voices":100,"radio":100,"flashes":0,"hold":0,"text_scale":0,"language":0,"fps":0,"render":0,"quality":-1,"audio":4,"haptic":1,"subtitle":1,"contrast":0,"calm":0,"assist":2,"autosprint":1,"aim_sense":45,"camera_sense":65,"opacity":75,"button_scale":100,"accent":0,"x":2,"y":2,"invert":0,"heading":0,"layout":0,"analog":0}
const AXES=[.55,.78,1.,1.22,1.48]
const RATE=[0,30,60,120]
const RES=[1.,.9,.8,.7,.85]
const ACCENTS=[Color("d8b46c"),Color("ffc665"),Color("a7c7ff")]
static var values:=DEFAULT.duplicate()
static var loaded:=false
static var serial:=0

static func preset(target:Dictionary,id:int):
	target.quality=id
	target.shadow=0
	target.shadow_grade=[0,1,0][id] if Profile.mobile() else 1
	target.render=4 if id==0 and Profile.mobile() else 0
	if Profile.mobile(): target.fps=1

static func defaults() -> Dictionary:
	var result:=DEFAULT.duplicate()
	if Profile.mobile():
		preset(result,0)
		result.quality=-1
	return result

static func load_once():
	Diagnostics.start()
	if loaded: return
	loaded=true
	var cfg:=ConfigFile.new()
	var old:=ConfigFile.new()
	var have:=cfg.load(FILE)==OK
	var legacy:=Disk.read(old,INPUT)==OK
	values=decode(cfg,old)
	# Preserve manual and legacy profile choices, including an explicit 60 Hz.
	if Profile.mobile() and values.quality==-1 and Profile.selected()==QUALITY.SHARP:
		var basic:=defaults()
		for k in ["fps","render","shadow_grade"]:
			if not cfg.has_section_key("ui",k): values[k]=basic[k]
		if values.fps==0 and values.render==0 and values.shadow==0 and values.shadow_grade==1:
			preset(values,0)
			values.quality=-1
	# The scenic title calls load_once before building its 3D set. Apply the
	# mobile draw buffer now, not after entering the first playable scene.
	var tree:=Engine.get_main_loop() as SceneTree
	if tree and tree.root and Profile.mobile():
		prepare_mobile(tree.root)
		if values.fps!=0: Engine.max_fps=RATE[values.fps]
	if (have or legacy) and cfg.get_value("ui","schema",0)!=2:
		if not persist(): push_warning("Настройки доступны до закрытия игры")

static func decode(cfg:ConfigFile,old:ConfigFile) -> Dictionary:
	var v:=DEFAULT.duplicate()
	for k in DEFAULT:
		var n=cfg.get_value("ui",k,DEFAULT[k])
		if n is int and n>=0 and n<maximum(k): v[k]=n
	if cfg.get_value("ui","schema",0)!=2:
		var sz:=clampi(int(old.get_value("touch","size",1)),0,2)
		var a:=clampi(int(old.get_value("touch","alpha",2)),0,2)
		var gain:=clampi(int(old.get_value("touch","sensitivity",1)),0,2)
		v.left=int(bool(old.get_value("touch","stick_on_right",false)))
		v.camera_sense=roundi(v.camera_sense*[.67,1.,1.42][gain])
		v.opacity=roundi(v.opacity*[.64,.82,1.][a])
		v.button_scale=roundi(v.button_scale*[.94,1.,1.1][sz])
	v.opacity=clampi(v.opacity,20,100)
	v.button_scale=clampi(v.button_scale,90,110)
	v.camera_sense=clampi(v.camera_sense,0,100)
	v.range=clampi(v.range,45,100)
	return v

static func scale() -> float: return clampf(values.button_scale*.01,.90,1.10)
static func alpha() -> float: return clampf(values.opacity*.01,.20,1.)
static func run_latch(raw:float,was_running:bool) -> bool:
	return values.autosprint!=0 and raw>(.73 if was_running else .85)

static func maximum(k:String) -> int:
	match k:
		"assist","shadow","shadow_grade","text_scale": return 3
		"aim_sense","camera_sense","opacity","sway","range","music","effects","voices","radio": return 101
		"button_scale": return 111
		"audio","x","y": return 5
		"subtitle","quality","accent","layout": return 3
		"fps": return 4
		"render": return RES.size()
	return 2

static func persist() -> bool:
	var cfg:=ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("ui","schema",2)
	for k in values: cfg.set_value("ui",k,values[k])
	if cfg.save(FILE+".new")!=OK: return false
	if DirAccess.rename_absolute(FILE+".new",FILE)!=OK: return false
	serial+=1
	return true

static func axis() -> Vector2:
	return Vector2(AXES[values.x],AXES[values.y]*(-1 if values.invert else 1))*maxf(.1,float(values.camera_sense)/65.)

static func feedback():
	if values.haptic and OS.has_feature("mobile"): Input.vibrate_handheld(14)

static func tr2(a:String,b:String) -> String: return b if values.language else a
static func accent() -> Color: return ACCENTS[values.accent]

static func apply_buffer(viewport:Viewport,quality:int,spec:Dictionary):
	viewport.msaa_3d=Viewport.MSAA_DISABLED if Profile.mobile() and quality==QUALITY.SHARP else spec.msaa
	viewport.scaling_3d_scale=float(spec.scale)*RES[values.render]

static func prepare_mobile(viewport:Viewport):
	if not Profile.mobile(): return
	var quality:int=Profile.selected() if values.quality<0 else values.quality
	apply_buffer(viewport,quality,QUALITY.new().preset(quality,true,RenderingServer.get_current_rendering_method()))

static func apply(scene,field:bool):
	load_once()
	Engine.max_fps=int(ProjectSettings.get_setting_with_override("application/run/max_fps")) if values.fps==0 else RATE[values.fps]
	AudioServer.set_bus_mute(0,values.audio==0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.001,values.audio*.25)))
	var viewport:Viewport=scene.get_viewport()
	var quality:int=values.quality
	if quality<0: quality=preload("../morozov_visual_profile.gd").selected() if field else scene.quality
	var spec:=QUALITY.new().preset(quality,OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch"),RenderingServer.get_current_rendering_method())
	if not field:
		if scene.quality!=quality:
			scene.quality=quality
			scene.apply_quality()
		if scene.ui.touch: scene.ui.touch.radar.heading_up=bool(values.heading)
	else:
		if is_instance_valid(scene.get("weather_sun")):
			scene.weather_sun.shadow_enabled=spec.shadow
			scene.weather_sun.directional_shadow_max_distance=spec.shadow_distance
	apply_buffer(viewport,quality,spec)

	var flakes:Node3D=scene.get_node_or_null("Snowfall") if field else scene.rain
	if is_instance_valid(flakes): flakes.visible=bool(values.atmosphere)
	var sun:DirectionalLight3D=scene.get("weather_sun" if field else "sun")
	if is_instance_valid(sun):
		sun.shadow_enabled=spec.shadow if values.shadow==0 else values.shadow==2
		sun.directional_shadow_max_distance=spec.shadow_distance*[.62,1.,1.25][values.shadow_grade]*float(values.range)*.01
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch") or values.shadow_grade<2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	var environment:Environment
	if field:
		var world_env=scene.get("weather_environment")
		if world_env is WorldEnvironment: environment=world_env.environment
	else: environment=scene.env
	if environment: environment.fog_enabled=bool(values.haze)
	# Visibility range affects actual camera clipping as well as the distant
	# sector streamer; default 100% retains the authored horizon.
	var far_factor:float=float(values.range)*.01
	var districts=scene.get("districts") if field else null
	if field and districts is Node:
		var horizon=districts.horizon
		if scene.districts.country.outside:
			scene.player.camera.far=(1460. if horizon.pc else 1080.)*far_factor
		elif horizon.initialized:
			# The streamer already used this range when it built the initial ring.
			var radius:float=horizon.clip(horizon.family,horizon.pc)*far_factor
			if not is_equal_approx(radius,horizon.radius):
				horizon.move(horizon.center,true)
			else: scene.player.camera.far=horizon.radius
		else:
			var camera=scene.player.camera
			if not camera.has_meta("gui_far"): camera.set_meta("gui_far",camera.far)
			camera.far=float(camera.get_meta("gui_far"))*far_factor
	elif not field:
		scene.cam.far=4200.*far_factor
	apply_mix(scene)
	Diagnostics.applied(field,quality,sun,flakes)

# UI saves its percentages once. Reapply them when a fresh scene installs its
# buses. Keep cinematic ducking relative to these levels, including after skip.
static func apply_mix(scene):
	var film=scene.get_node_or_null("CutsceneDirector")
	if not film or not film.audio:return
	var paused:bool=scene.get("music_paused")==true
	var levels={"Music":"music","Radio":"radio","Voice":"voices","PhoneCall":"voices","SFX":"effects","Ambient":"effects"}
	for bus in levels:
		var value:float=values[levels[bus]]*.01
		film.audio.set_level(bus,0. if bus=="Music" and paused else value,false)

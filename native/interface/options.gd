extends RefCounted
const QUALITY=preload("../quality.gd")
const FILE="user://interface.cfg"
const INPUT="user://touch_controls.cfg"
const DEFAULT={"language":0,"fps":0,"render":0,"quality":-1,"audio":4,"haptic":1,"subtitle":1,"contrast":0,"calm":0,"assist":2,"autosprint":1,"aim_sense":45,"camera_sense":65,"opacity":75,"button_scale":100,"accent":0,"x":2,"y":2,"invert":0,"heading":0,"layout":0,"analog":0}
const AXES=[.55,.78,1.,1.22,1.48]
const RATE=[0,30,60,120]
const RES=[1.,.9,.8,.7]
const ACCENTS=[Color("d8b46c"),Color("ffc665"),Color("a7c7ff")]
static var values:=DEFAULT.duplicate()
static var loaded:=false
static var serial:=0

static func load_once():
	if loaded: return
	var cfg:=ConfigFile.new()
	if cfg.load(FILE)==OK:
		for k in DEFAULT:
			var n=cfg.get_value("ui",k,DEFAULT[k])
			if n is int and n>=0 and n<maximum(k): values[k]=n
	loaded=true

static func maximum(k:String) -> int:
	match k:
		"assist": return 3
		"aim_sense","camera_sense","opacity": return 101
		"button_scale": return 111
		"audio","x","y": return 5
		"subtitle","quality","accent","layout": return 3
		"fps","render": return 4
	return 2

static func persist() -> bool:
	var cfg:=ConfigFile.new()
	for k in values: cfg.set_value("ui",k,values[k])
	if cfg.save(FILE+".new")!=OK: return false
	serial+=1
	return DirAccess.rename_absolute(FILE+".new",FILE)==OK

static func axis() -> Vector2:
	return Vector2(AXES[values.x],AXES[values.y]*(-1 if values.invert else 1))*maxf(.1,float(values.camera_sense)/65.)

static func feedback():
	if values.haptic and OS.has_feature("mobile"): Input.vibrate_handheld(14)

static func tr2(a:String,b:String) -> String: return b if values.language else a
static func accent() -> Color: return ACCENTS[values.accent]

static func apply(scene,field:bool):
	load_once()
	Engine.max_fps=RATE[values.fps]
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
		viewport.msaa_3d=spec.msaa
		if is_instance_valid(scene.get("weather_sun")):
			scene.weather_sun.shadow_enabled=spec.shadow
			scene.weather_sun.directional_shadow_max_distance=spec.shadow_distance
	viewport.scaling_3d_scale=float(spec.scale)*RES[values.render]

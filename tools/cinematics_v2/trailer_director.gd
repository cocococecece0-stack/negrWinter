extends Node
## Dev-only. Source must already be resident. There is no loader in the camera.
signal weather_requested(region:int, condition:String, token:int)
const SEED=223707
const RAIL_VERSION=1
const POI={"yard":"north.12.door14","bread":"morozov.bakery","noctis":"noctis.spire",
	"bay":"aurelia.pier","ferry":"xinhai.ferry","canal":"xinhai.lock","beacon":"morozov.stop",
	"wings":"atlas.gate.0","train":"aurelia.exchange","gate":"forge.guardian",
	"hero":"courier.contact","cab":"corridors.axis.00"}
signal finish_weather(token:int)
var saved_reduced:=false
var saved_portrait:=false
var saved_attributes:CameraAttributes
# id: sector (-1 Tide, -2 courtyard), weather request, speed, horizontal and vertical lenses.
# The portrait paths use different camera height, offset, focus, drift and focal length.
const SHOTS={
"yard":[-2,"snow",1.,
[0,34,[4,2,11],[0,1.2,7],[-1,.3,3],[0,0,0],[0,.19,0]],
[0,28,[.4,-.47,5],[.67,.8,3],[.12,1,2.6],[0,-.44,0],[0,.76,0]]],
"bread":[1,"snow",1.,
[0,44,[-4,0,8],[-1,.2,6],[3,.5,6],[0,.3,0],[1,.32,0]],
[0,24,[.5,-.94,5],[0,.4,4],[-.5,1.88,4.5],[0,-.72,0],[0,1.4,0]]],
"noctis":[10,"rain",.5,
[0,32,[-4,-.71,6],[-2,-.4,3],[-1,1,2],[0,-.6,0],[0,1.24,-1]],
[0,26,[1,-.72,4],[0,.6,3],[.6,2.2,3],[0,-.48,0],[0,1.6,-1]]],
"bay":[8,"sun",1.,
[0,27,[-8,1,13],[1,3,10],[7,5,9],[0,0,0],[3,-1,0]],
[0,25,[3,6,9],[1,4,6],[.2,1,5],[0,1.1,0],[0,-1,0]]],
"ferry":[9,"rain",.5,
[0,39,[-8,1.2,6],[-4,.3,5],[3,1.6,4],[0,.43,0],[0,.32,0]],
[0,27,[1,3,6],[-1,2,5],[-.5,.4,3.7],[0,0,0],[0,.93,0]]],
"canal":[9,"rain",1.,
[0,36,[7,-.62,11],[3,.21,8],[-3,2.1,6],[0,0,0],[0,.4,0]],
[0,25,[-1,-.72,7],[-.5,.2,6],[.5,3,5],[0,-.28,0],[0,1.3,0]]],
"beacon":[-2,"snow",.5,
[0,46,[2,.2,5],[.7,1.3,3],[-2,2.1,3],[0,-.4,0],[0,.45,0]],
[0,28,[.4,3.4,4],[.6,1.9,3],[.2,-.2,2.4],[0,-.4,0],[0,.85,0]]],
"wings":[-1,"dusk",.25,
[0,34,[-3,1,5],[0,1,4],[3,.7,5],[0,0,0],[0,0,-1]],
[0,25,[.2,3,4],[-.4,1,4.7],[0,-1,5],[0,-.2,0],[0,.46,-.2]]],
"train":[8,"night",.5,
[0,42,[-9,1,7],[-4,0,6],[4,1.4,5],[0,.4,0],[1,0,0]],
[0,24,[1,-1.6,6],[.5,0,4.5],[.2,1.3,5],[0,-.4,0],[0,1,0]]],
"gate":[-1,"dusk",.5,
[0,29,[-4,-1,9],[1,1,6],[.2,.53,3],[0,.4,0],[0,.3,-1]],
[0,26,[.1,-2,6],[-.6,.66,5],[.1,2,4],[0,-1,0],[0,2,0]]],
"hero":[-1,"dusk",.5,
[0,55,[.9,.17,-1.7],[.14,.02,-1.35],[-.35,-.12,-1.19],[0,0,0],[0,-.16,0]],
[0,41,[.04,-.39,-1.65],[.23,-.06,-1.1],[.18,.26,-1.24],[0,-.33,0],[0,.52,0]]],
"cab":[-1,"rain",1.,
[0,25,[.08,-.05,.16],[.16,-.01,.13],[.25,.018,.046],[.3,-.15,-1.36],[-.41,.21,-1]],
[0,19,[.13,.01,.12],[.09,-.053,.14],[.042,-.085,.21],[0,-.28,-.7],[0,.51,-1]]]
}
var host
var active:=""
var original_scale:=1.
var original_audio:=false
var token:=-1
var point:=Vector3.INF
var source:=""
var duration:=0.
var lens
var settings:=[]
var guard:Node
var must_track:=false
var elapsed:=0.
var last_pose:=Transform3D.IDENTITY
var paths:=[]
var portrait:=false
var exposure:CameraAttributesPractical

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS

func allowed() -> bool:
	return OS.is_debug_build() and OS.get_cmdline_user_args().has("--cine-test") and OS.get_environment("XDG_DATA_HOME").contains("campaign-")

func begin_anchor(owner,id:String,anchors:Dictionary,vertical:bool,seconds:float,sha:String) -> bool:
	if not is_instance_valid(owner) or id not in POI: return false
	var marker=anchors.get(POI[id])
	if not marker is Node3D or not is_instance_valid(marker) or not marker.is_inside_tree(): return false
	if not owner.game.is_ancestor_of(marker): return false
	return begin(owner,id,marker.global_position,vertical,seconds,sha,marker)

func begin(owner, id:String, location:Vector3, vertical:bool, seconds:float, sha:String, target=null) -> bool:
	if not allowed() or active!="" or not SHOTS.has(id) or not location.is_finite() or seconds<=0. or seconds>40.: return false
	if sha.length()!=40 or not sha.is_valid_hex_number() or not is_instance_valid(owner) or not owner.is_inside_tree(): return false
	var sector:int=SHOTS[id][0]
	if target!=null and id in ["wings","cab"] and owner.story:
		if owner.game.leaving: return false
	elif sector==-1:
		if owner.story or not owner.game.ready_to_play: return false
	elif not owner.story or owner.game.leaving: return false
	elif sector>=0 and (owner.game.districts.district!=sector or owner.game.districts.tiles.size()!=25): return false
	elif sector==-2 and owner.game.districts.active: return false
	if target!=null and (not is_instance_valid(target) or not target.is_inside_tree()): return false
	if not owner.borrow("capture"): return false
	host=owner
	token=host.generation
	source=sha
	active=id
	guard=target
	must_track=guard!=null
	duration=seconds
	portrait=vertical
	point=location
	original_scale=Engine.time_scale
	original_audio=AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0,true)
	Engine.time_scale=SHOTS[id][2]
	lens=host.lens
	saved_portrait=lens.portrait
	saved_reduced=lens.reduced
	saved_attributes=lens.camera.attributes
	lens.portrait=portrait
	lens.reduced=false
	exposure=CameraAttributesPractical.new()
	lens.camera.attributes=exposure
	paths=[SHOTS[id][4 if portrait else 3]]
	elapsed=0.
	host.released.connect(_released,CONNECT_ONE_SHOT)
	weather_requested.emit(sector,SHOTS[id][1],token)
	if not sample(0.):
		abort()
		return false
	return true

func sample(time:float) -> bool:
	if active=="" or not is_instance_valid(host) or not host.valid(token) or host.mode!="capture": return false
	if must_track and (not is_instance_valid(guard) or not guard.is_inside_tree()): return false
	if host.story and SHOTS[active][0]>=0 and host.game.districts.district!=SHOTS[active][0]: return false
	if must_track: point=guard.global_position
	elapsed=clampf(time,0.,duration)
	lens.seek(elapsed)
	exposure.exposure_multiplier=lerpf(.96,1.04,smoothstep(0.,duration,elapsed))
	if not lens.frame(paths,point,duration,false): return false
	last_pose=lens.camera.global_transform
	return last_pose.origin.is_finite()

func _process(delta):
	if active=="": return
	if not sample(elapsed+delta/maxf(Engine.time_scale,.01)) or elapsed>=duration: abort()

func _released(_id,_reason):
	if active=="": return
	Engine.time_scale=original_scale
	AudioServer.set_bus_mute(0,original_audio)
	if is_instance_valid(lens):
		lens.portrait=saved_portrait
		lens.reduced=saved_reduced
		if is_instance_valid(lens.camera): lens.camera.attributes=saved_attributes
	finish_weather.emit(token)
	exposure=null
	saved_attributes=null
	active=""
	guard=null

func abort():
	if active=="": return
	if is_instance_valid(host) and host.mode=="capture": host.stop("capture")
	if active!="": _released("","")

func _exit_tree():
	abort()

extends RefCounted
## Read the already surveyed scene. No second geography and no listener-relative
## "distant" sources. Coordinates for road dispatch points are in country space.
const CUES := {
	"MOROZOV":["heat","train","rail","gull","cafe","switch","heat","air"],
	"AURELIA":["cafe","cafe","gull","water"],
	"XINHAI":["rail","water","bell"],
	"NOCTIS":["stone_echo","bell","stone_echo"],
	"CORRIDORS":["water","air","water","air","water","stone_echo","gull",
		"rail","switch","water","stone_echo","train","train"],
	"ATLAS":["stone_echo"]
}
const SITES := {"wayhouse":"heat","array":"switch","vault":"stone_echo",
	"beacon":"gull","inundated":"water","shelter":"train"}
var owner:WeakRef
var closest:={}
var tunnel:=0.
var last_sweep:=-1
var car_id:=0
var last_model:=""
var strokes:=0
var nearest:=INF

func attach(scene:Node):
	for core in scene.get_tree().get_nodes_in_group("causal_v4"):
		if scene.is_ancestor_of(core) and core.get("ABI")=="nw.causal/4.1":
			owner=weakref(core)
			return

func _offer(point:Vector3, listener:Vector3, cue:String, id:String, radius:float):
	var d:=point.distance_squared_to(listener)
	if d>=nearest or d>radius*radius: return
	nearest=d
	closest={"cue":cue,"point":point,"id":id,"radius":radius}

func update(listener:Vector3):
	closest.clear()
	nearest=INF
	tunnel=0.
	var core=owner.get_ref() if owner else null
	if not is_instance_valid(core) or not core.is_inside_tree(): return
	var region:String=core.current_region()
	if not CUES.has(region): return
	var cues:Array=CUES[region]
	for id in core.network.regions.get(region,[]):
		var row:Dictionary=core.network.zones[id]
		var point:Vector3=row.point
		if row.chart==-1: point=core.host.districts.country.to_global(point)
		var i:=int(str(id).get_slice(".",2))
		_offer(point+Vector3.UP,listener,cues[i%cues.size()],id,76.)
	if region=="ATLAS":
		# Street terrace in native/city.gd. Offer the nearest table per side.
		for side in [-1,1]:
			var j:=1 if listener.z>=7.2 else -1
			_offer(Vector3(side*13.65,1.,31.*j+6.),listener,"cafe","atlas.terrace",23.)
	elif region=="CORRIDORS":
		var sites=core.host.districts.country.sites
		for index in sites.live:
			var body=sites.live[index]
			if not is_instance_valid(body) or not body.is_inside_tree(): continue
			var kind:String=sites.layout[index][0]
			if kind=="vault":
				var q:Vector3=body.to_local(listener)
				tunnel=maxf(tunnel,(1.-smoothstep(3.,8.,absf(q.x)))*(1.-smoothstep(6.,14.,absf(q.z)))*(1.-smoothstep(4.,8.,absf(q.y))))
			if SITES.has(kind):
				_offer(body.global_position+Vector3.UP,listener,SITES[kind],"site.%d"%index,48.)

func cabin(car, audio):
	if is_instance_valid(car):
		_route(car.coach.shutter)
		_route(car.coach.rain)
	if not is_instance_valid(car) or not car.occupied:
		last_sweep=-1
		car_id=0
		return
	if car_id!=car.get_instance_id() or last_model!=car.spec.key:
		last_sweep=-1
		car_id=car.get_instance_id()
		last_model=car.spec.key
	var phase:=int(car.sweep>=PI)
	if car.damp and not car.coach.covered and last_sweep!=-1 and phase!=last_sweep:
		strokes+=1
		audio.action_impact("wiper",car.to_global(car.spec.blade),.54 if phase else .39,"blade/%d"%strokes)
	last_sweep=phase if car.damp and not car.coach.covered else -1

func _route(player:AudioStreamPlayer3D):
	if not is_instance_valid(player) or player.has_meta("wave5_release"): return
	if AudioServer.get_bus_index(&"SFX")>=0: player.bus=&"SFX"
	player.set_meta("wave5_release",true)
	var release_hook := preload("voice_lifetime.gd").release.bind(player)
	if not player.tree_exiting.is_connected(release_hook):
		player.tree_exiting.connect(release_hook, CONNECT_ONE_SHOT)

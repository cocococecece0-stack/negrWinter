extends RefCounted
## Attach the coordinator's already-instantiated providers. No node lookup by rig version.
var connections:=[]
var owner:WeakRef
var epoch:=-1
var rig:WeakRef
var has_contacts:=false
var has_impacts:=false
var has_wings:=false
var provider:WeakRef
var atmosphere:WeakRef

func _connect(source, event:String, handler:Callable) -> bool:
	if not is_instance_valid(source) or not source.has_signal(event): return false
	if source.is_connected(event,handler): return false
	if source.connect(event,handler)!=OK: return false
	connections.append([weakref(source),event,handler])
	return true

func connect_live(film, motion=null, sockets=null, weather=null):
	detach()
	owner=weakref(film)
	epoch=film.generation
	if is_instance_valid(motion): provider=weakref(motion)
	has_contacts=_connect(motion,"footstep",footstep)
	has_impacts=_connect(motion,"action_impact",action_impact)
	has_wings=_connect(motion,"wing_motion",wing_motion)
	if is_instance_valid(sockets) and sockets.has_method("pose_cue"):
		rig=weakref(sockets)
		_connect(film,"pose",on_pose)
	film.audio.use_contacts(not has_contacts)
	if is_instance_valid(weather):
		atmosphere=weakref(weather)
		for id in ["weather_changed","wind_updated","thunder_strike","cloud_layer_crossed","cabin_shelter_changed"]:
			_connect(weather,id,Callable(film.audio,id))

func poll():
	if (provider and not provider.get_ref()) or (atmosphere and not atmosphere.get_ref()): detach()
	if rig and not rig.get_ref(): rig=null

func live():
	if not owner: return null
	var film=owner.get_ref()
	return film if film and film.valid(epoch) else null

func footstep(surface, foot, world_position, intensity, event_id):
	var d=live()
	if d: d.audio.footstep(str(surface),str(foot),world_position,intensity,"motion/"+str(event_id))

func action_impact(kind, world_position, intensity, event_id):
	var d=live()
	if d: d.audio.action_impact(str(kind),world_position,intensity,"motion/"+str(event_id))

func wing_motion(phase, intensity, event_id):
	var d=live()
	if d: d.audio.wing_motion(str(phase),intensity,"motion/"+str(event_id))

func on_pose(version, action, socket, strength, event_id):
	var target=rig.get_ref() if rig else null
	if target and (live() or action=="cancel"):
		target.pose_cue(version,action,socket,strength,event_id)

func detach():
	for item in connections:
		var source=item[0].get_ref()
		if source and source.is_connected(item[1],item[2]): source.disconnect(item[1],item[2])
	connections.clear()
	var d=owner.get_ref() if owner else null
	if d and is_instance_valid(d.audio):
		d.audio.use_contacts(true)
		d.audio.reset_external()
	atmosphere=null
	rig=null
	has_contacts=false
	has_impacts=false
	has_wings=false
	provider=null
	owner=null

extends Node
## Scene-scoped. No input, script globals, timekeeping, saves or physics.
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
var last_zone:=-1
var gate:=-1
var fx
var muted:=false

func _ready():
	host=get_parent()
	process_mode=Node.PROCESS_MODE_PAUSABLE
	process_priority=85
	climate=host.get_node_or_null("Climate")
	quality=ULTRA if RenderingServer.get_current_rendering_method()=="forward_plus" else HIGH
	light.quality=quality
	library.quality=quality
	fx=preload("effects.gd").new()
	add_child(fx)
	fx.build(quality)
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

func present(hours:float,sky:String="",snap:=false):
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
	light.instant=true
	var p:Vector3=host.player.global_position
	cue("echo" if action==&"object" else "macro",p,p)

func _step(surface:StringName,at:Vector3,strength:float):
	if strength>.065 and surface in [&"water",&"wet",&"snow",&"slush"]:
		cue("dust" if surface==&"snow" else "splash",at,at+Vector3.UP*.32)

func cue(kind:StringName,from:Vector3,to:Vector3) -> bool:
	if not fx or omit=="effects" or (omit=="particles" and kind in [&"splash",&"dust"]): return false
	if kind in [&"echo",&"macro"]: rewind=1.
	fx.gain=.17 if muted else quality.flash_scale
	if not fx.start(kind,from,to): return false
	audio_cue.emit(kind,to)
	return true

func _process(dt:float):
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	light.apply(host,climate,dt,omit!="light")
	var area:int=light.region
	if area!=last_zone:
		if fx: fx.stop_all()
		last_zone=area
	rewind=move_toward(rewind,0.,dt*.95)
	var foot:=Vector4.ZERO
	if climate:
		var p=host.player
		var at:Vector3=p.global_position
		if p.is_on_floor(): foot=Vector4(at.x,at.y-.81,at.z,1.)
	if omit!="materials":
		library.update(light,foot,rewind,climate.state.ice if climate else 0.)
	else: library.queued.clear()
	if not climate:
		var near:=-1
		for idx in host.city.gates.size():
			var at:Vector3=host.city.gates[idx]+Vector3.UP*3.5
			if idx not in host.seals and at.distance_squared_to(host.hero.position)<25.*25.:
				near=idx
				if near!=gate: cue("gate",at,at)
				break
		gate=near
	if fx and omit!="effects": fx.advance(dt,self)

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
	library.release()

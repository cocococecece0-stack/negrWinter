extends Node
## Nodes are owned by their surveyed sector. Release references synchronously
## before the sector exits. No autoload, timers, story slots or save objects.
const Visitor=preload("queue.gd")
const G=preload("res://native/country/geo.gd")
const Delivery=preload("delivery.gd")
const CAST={
	"north":["Sparrow",Vector3(-8.24,-.084,27.54),3,.67],
	"pier":["Gull",Vector3(6946,7.8,279),3,1.12],
	"archive":["Crow",Vector3(16152.382,33.638,-14.5),1,1.19],
	"ford":["Vixen",Vector3.ZERO,1,1.]
}
const CUES={
	"mill":["steam",Vector3(2014.56,2.22,77.)],
	"cafe":["sign",Vector3(8364.75,2.38,20.18)],
	"canal":["rain_chain",Vector3(12023.,2.7,12.52)],
	"market":["smoke",Vector3(15992.76,2.55,76.8)]
}
signal cue(site: String, kind: String, anchor: Vector3, enabled: bool)
var groups:={}
var visitors: Array=[]
var wildlife:={}
var van:Delivery
const Rail=preload("rail.gd")
var train:Rail
var clock:=0.
var last_us:=0
var fauna_tick:=0.
var wait:=0.
var last_rewind:=0

func _ready():
	get_parent().site_entered.connect(enter)
	get_parent().site_left.connect(leave)

func enter(id:String,sector:Node3D):
	assert(not groups.has(id))
	groups[id]=[]
	if Visitor.LANES.has(id):
		for i in Visitor.LANES[id].size()-1:
			if visitors.size()>=6: break
			var v:=Visitor.new()
			v.setup(sector,id,i,clock)
			visitors.append(v)
			groups[id].append(v)
	if id=="ford":
		train=Rail.new()
		sector.add_child(train)
	if id=="mill":
		van=Delivery.new()
		sector.add_child(van)
	if CUES.has(id): cue.emit(id,CUES[id][0],CUES[id][1],true)
	if not CAST.has(id): return
	var spec:Array=CAST[id]
	var lib:Node=load("res://assets/props/world_detail_v4/v4_wildlife.glb").instantiate()
	var prototype:Mesh=lib.find_child(spec[0],true,false).mesh
	var distant:Mesh=lib.find_child(spec[0]+"Far",true,false).mesh
	lib.free()
	var n:=MultiMeshInstance3D.new()
	n.name=spec[0]
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end=88.
	n.material_override=sector.skin
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.instance_count=spec[2]
	mm.mesh=prototype
	n.multimesh=mm
	sector.add_child(n)
	wildlife[id]=[n,prototype,distant]
	_flock(id,get_parent().get_parent().player.position)

func leave(id:String):
	if CUES.has(id): cue.emit(id,CUES[id][0],CUES[id][1],false)
	if id=="ford": train=null
	if id=="mill":
		van=null
		wait=0.
	for v in groups[id]: visitors.erase(v)
	groups.erase(id)
	wildlife.erase(id)

func on_history(action:StringName,_record:Dictionary):
	if action not in [&"restore",&"object",&"sector"]: return
	last_rewind+=1
	for v in visitors:
		v.blocked_time=0.
		v.actor.engaged=false
		v.wait=.4
	if van: van.speed=0.

func _flock(id:String,eye:Vector3):
	var data:Array=wildlife[id]
	var body:MultiMeshInstance3D=data[0]
	var mm:=body.multimesh
	var spec:Array=CAST[id]
	for i in mm.instance_count:
		var p:Vector3=spec[1]
		var t:=clock*1.6+float(i)*2.55
		var a:=t*.15
		if id=="pier":
			p+=Vector3(cos(a)*13.,1.5*sin(t*.67),sin(a)*21.)
			a=atan2(-13.*sin(a),21.*cos(a))
		elif id=="north":
			p+=Vector3(.283*i,.092*maxf(0.,sin(t*3.)) if sin(t)>.7 else 0.,.397*i)
			a=i+sin(t)*.75
		elif id=="ford":
			var step:=fposmod(clock+8.,103.)
			body.visible=step<11.
			if not body.visible: return
			p=G.tracks[9][-18]+Vector3(3.*(step-5.5),0,0)
			p.y=G.surface(G.xz(p))+.012
			if p.y<G.SEA: body.visible=false
			a=PI*.5
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,a).scaled(Vector3.ONE*float(spec[3])),p))
		if i==0: mm.mesh=data[1 if eye.distance_squared_to(body.to_global(p))<484. else 2]

func _physics_process(dt:float):
	var now:=Time.get_ticks_usec()
	clock+=dt
	if groups.is_empty():
		last_us=0
		return
	var owner_node=get_parent()
	var eye:Vector3=owner_node.get_parent().player.global_position
	if train: train.advance(clock,owner_node.get_parent().districts.country.rail)
	var nearby:=false
	for v in visitors:
		v.tick(dt,eye,owner_node.wet,owner_node.dark,visitors)
		nearby=nearby or eye.distance_squared_to(v.actor.global_position)<2304.
	if van:
		wait+=dt
		if wait>=.25 or eye.distance_squared_to(van.global_position)<4096.:
			van.advance(wait,eye,owner_node.wet)
			wait=0.
	fauna_tick-=dt
	if fauna_tick<=0.:
		for id in wildlife: _flock(id,eye)
		fauna_tick=.067 if nearby or wildlife.has("ford") and wildlife.ford[0].visible else .34
	last_us=Time.get_ticks_usec()-now

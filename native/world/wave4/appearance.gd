extends Node3D
## Read-only endpoint for nw.causal/4.1. The projection is the authority.
## Signals are invalidations, never additive damage, even after a restore.
const A=preload("anchors.gd")
const K=A.K
const DOMAINS=["impact","repair","order","closure"]
var owner_ref:WeakRef
var zones:={}
var library:K
var previous_chart:=-1
var frozen:=false
var dirty:={}
var mutations:=0
var deposits:={}
var occupied:Callable
var rewinds:=0

func bind(service,volume_busy:=Callable())->bool:
	unbind()
	if service==null: return true
	if not service.has_method("get_projection") or not service.has_signal("projection_changed"): return false
	owner_ref=weakref(service)
	occupied=volume_busy
	for pair in [["projection_changed",_changed],["rewind_started",_begin],["rewind_finished",_end]]:
		if service.has_signal(pair[0]): service.connect(pair[0],pair[1])
	for id in zones: dirty[id]=true
	return true

func unbind():
	var service=owner_ref.get_ref() if owner_ref else null
	if service:
		for pair in [["projection_changed",_changed],["rewind_started",_begin],["rewind_finished",_end]]:
			if service.has_signal(pair[0]) and service.is_connected(pair[0],pair[1]): service.disconnect(pair[0],pair[1])
	owner_ref=null
	occupied=Callable()
	frozen=false
	for id in zones: dirty[id]=true

func _exit_tree():
	unbind()
	zones.clear()
	deposits.clear()
	dirty.clear()
	if library: library.free()
	library=null

func _begin(_token:String): frozen=true
func _end(_token:String):
	frozen=false
	rewinds+=1
	for id in zones: dirty[id]=true

func _changed(domain:String,id:String,diff:Dictionary):
	if domain not in DOMAINS or diff.get("before",{})==diff.get("after",{}): return
	if zones.has(id): dirty[id]=true
	if domain=="closure":
		for key in zones:
			if zones[key].spec.road_edge==id: dirty[key]=true

static func decode(table:Dictionary)->Dictionary:
	var state:={}
	var version:=[]
	for domain in DOMAINS:
		var row=table.get(domain,{})
		if not row is Dictionary or not row.get("value",0) is int or not row.get("last","") is String: return {}
		state[domain]=row.get("value",0)
		version.append([row.get("last",""),row.get("count",0),state[domain],row.get("revision",0)])
	var lost:=maxi(0,state.impact-maxi(0,state.repair))
	var stage:=mini(3,lost)
	if state.impact>0 and lost==0: stage=5
	elif lost>0 and (state.order>0 or state.repair>0): stage=4
	return {"stage":stage,"tag":A.Tags[stage],"closed":state.closure>0,"revision":version}

func inspect(id:String,snapshot:Dictionary)->Dictionary:
	# No mesh writes, connections or dirty flags from historical views.
	var rows:={}
	for d in DOMAINS:
		var key:String=zones[id].spec.road_edge if d=="closure" and zones.has(id) and zones[id].spec.road_edge!="" else id
		rows[d]=snapshot.get(d,{}).get(key,{})
	return decode(rows)

func _latest(spec:Dictionary)->Dictionary:
	var service=owner_ref.get_ref() if owner_ref else null
	var table:={}
	if service:
		for domain in DOMAINS:
			var key:String=spec.road_edge if domain=="closure" and spec.road_edge!="" else spec.zone_id
			table[domain]=service.get_projection(domain,key)
			if domain=="order" and table[domain] and service.has_method("has_zone"):
				var phase=service.get_projection("dispatch",key).get("phase")
				if phase not in ["response","repair"]: table[domain]={}
	return decode(table)

func _load(chart:int):
	if library and previous_chart==chart: return
	if library: library.free()
	library=K.new()
	library.configure("Stock",chart,["restoration","supply","wayside"])
	previous_chart=chart

func _release(id:String):
	var entry:Dictionary=zones[id]
	entry.node.free()
	zones.erase(id)
	dirty.erase(id)

func _admit(spec:Dictionary):
	var node:=MeshInstance3D.new()
	node.name="Facing"
	node.set_meta(&"zone_id",spec.zone_id)
	node.material_override=library.skin
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=188. if library.pc else 159.
	node.visibility_range_end_margin=7.
	add_child(node)
	node.transform=spec.anchor
	var e:={"node":node,"spec":spec,"state":{},"low":false,"proxy":null}
	if spec.has("cargo") and library.model.has("Plywood"):
		var crate:=MeshInstance3D.new()
		crate.mesh=library.model.Plywood
		crate.material_override=library.skin
		crate.visibility_range_end=63.
		crate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(crate)
		crate.transform=node.transform.affine_inverse()*spec.cargo
		e.crate=crate
	zones[spec.zone_id]=e
	dirty[spec.zone_id]=true

static func profile(spec:Dictionary,state:Dictionary)->Dictionary:
	if state.is_empty(): return {}
	var height:float=[3.61,3.61,2.66,.64,3.61,3.61][state.stage] if spec.proxy else 0.
	return {"mesh":spec.family+state.tag,"box":Vector3(.292,height,.292) if height>0 else Vector3.ZERO,
		"mask":spec.road_edge if state.closed else "","work":spec.work if state.stage==4 else null}

func _fit(e:Dictionary,next:Dictionary,eye:Vector3)->bool:
	var change:=profile(e.spec,next)
	if change.is_empty() or not library.model.has(change.mesh): return false
	var size:Vector3=change.box
	var pose:Transform3D=e.node.global_transform
	if size.y>0.:
		var centre:=pose.translated_local(Vector3.UP*size.y*.5)
		var space:=AABB(centre.origin-size*.5,size).grow(.65)
		if space.has_point(eye) or (occupied.is_valid() and occupied.call(space)): return false
		if not e.proxy:
			var post:=StaticBody3D.new()
			post.name="Post"
			var collision:=CollisionShape3D.new()
			collision.shape=BoxShape3D.new()
			post.add_child(collision)
			e.node.add_child(post)
			e.proxy=collision
		e.proxy.position.y=size.y*.5
		e.proxy.shape.size=size
	e.state=next
	mutations+=1
	return true

func reconcile(wanted:Dictionary,eye:Vector3,chart:int):
	if frozen: return
	for id in zones.keys():
		if not wanted.has(id) or chart!=previous_chart: _release(id)
	if wanted.is_empty():
		if library: library.free()
		library=null
		return
	_load(chart)
	for id in wanted:
		var spec:Dictionary=wanted[id]
		if not library.model.has(spec.family+"Whole"): continue
		if not zones.has(id): _admit(spec)
		var e:Dictionary=zones[id]
		if dirty.has(id):
			var next:=_latest(spec)
			if e.state==next or _fit(e,next,eye): dirty.erase(id)
		if e.state.is_empty(): continue
		var distance:float=eye.distance_to(e.node.global_position)
		var cut:=43. if library.pc else 27.
		e.low=distance>cut+(0. if e.low else 5.)
		var part:String=spec.family+e.state.tag+("Far" if e.low else "")
		if library.model.has(part) and e.node.mesh!=library.model[part]: e.node.mesh=library.model[part]
		if e.has("crate"): e.crate.mesh=library.model["PlywoodFar" if e.low else "Plywood"]

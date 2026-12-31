extends RefCounted
## Owner of the input lock, camera transform, HUD and actual pause stays 05.
var token:=0
var previous:=0
var data:Dictionary={}
var origin:=""
var camera:=0
var snapshot:Dictionary={}

func begin(d,settings:Dictionary)->int:
	if token or not d.view(): return 0
	previous+=1
	token=previous
	var cam:Camera3D=d.view()
	camera=cam.get_instance_id()
	origin=d.light.source.region
	snapshot={"hour":d.light.hour,"front":d.light.forecast,"fade":d.light.transition,
		"layers":cam.cull_mask,"fov":cam.fov,"muted":d.muted}
	if not edit(d,token,settings):
		end(d,token)
		return 0
	return token

func edit(d,t:int,settings:Dictionary)->bool:
	if not t or token!=t: return false
	var change:=data.merged(settings,true)
	var id:=str(change.get("preset",""))
	if id!="" and not d.light.catalog.table.has(id): return false
	for key in change:
		var v=change[key]
		match key:
			"wind":
				if not v is Vector3 or not v.is_finite() or v.length()>35.: return false
			"freeze","reduced","fields":
				if not v is bool: return false
			"preset": continue
			"hour","blend","saturation":
				if not (v is int or v is float) or not is_finite(v): return false
			_: return false
	data=change
	d.light.hour=clampf(change.get("hour",snapshot.hour),-1.,24.)
	d.light.forecast=id if change.has("preset") else snapshot.front
	d.light.transition=clampf(change.get("blend",1.2),0.,180.)
	d.light.instant=d.light.transition==0.
	d.muted=change.get("reduced",snapshot.muted)
	return true

func end(d,t:int)->bool:
	if token==0 or t!=token: return false
	d.light.hour=snapshot.hour
	d.light.forecast=snapshot.front
	d.light.transition=snapshot.fade
	d.light.returning=1.6
	d.light.instant=false
	d.muted=snapshot.muted
	d.fx.stop_all()
	token=0
	data={}
	snapshot={}
	return true

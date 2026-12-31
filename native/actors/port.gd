extends RefCounted
## Coordinator 01e1b7e, command revision 1. No local ledger, no shadow save.
const ABI:="nw.causal/4.1"
const REGIONS:=["MOROZOV","AURELIA","XINHAI","NOCTIS","CORRIDORS","ATLAS"]
const OWNERS:={"impact":"damage","item":"inventory","repair":"services"}
signal contact(info:Dictionary)
signal reset
var _source:WeakRef
var _issued:={}
var _frozen:=false

func live():
	var src=_source.get_ref() if _source else null
	return src if src and src.is_inside_tree() and not src.is_queued_for_deletion() else null

func connect_scene(scene:Node):
	for node in scene.get_tree().get_nodes_in_group(&"causal_v4"):
		if node!=scene and not scene.is_ancestor_of(node):continue
		var script=node.get_script()
		if not script or script.get_script_constant_map().get("ABI",node.get("ABI"))!=ABI:continue
		if not node.has_method("submit_command") or not node.has_method("get_projection"):continue
		if not node.has_signal("rewind_started") or not node.has_signal("rewind_finished"):continue
		if live()==node:return
		disconnect_scene()
		_source=weakref(node)
		node.rewind_started.connect(_rewind)
		node.rewind_finished.connect(_resume)
		return

func disconnect_scene():
	var src=live()
	if src:
		src.rewind_started.disconnect(_rewind)
		src.rewind_finished.disconnect(_resume)
	_source=null
	_issued.clear()
	_frozen=false

func _rewind(_tx):
	_frozen=true
	reset.emit()
func _resume(_tx):
	_frozen=false

static func valid(id:String)->bool:
	if not id or id.length()>100:return false
	for c in id.to_utf8_buffer():
		if not (c in [45,46,58,95] or c>=48 and c<=57 or c>=65 and c<=90 or c>=97 and c<=122):return false
	return true

func projection(domain:String,id:String)->Dictionary:
	var src=live()
	if not src or not valid(id):return {}
	return src.get_projection(domain,id).duplicate(true)

func request(kind:String,target:String,region:String,key:String,amount:=1)->Dictionary:
	if not OWNERS.has(kind) or region not in REGIONS or not valid(target) or not valid(key):
		return {"ok":false,"error":"invalid"}
	var src=live()
	if not src or _frozen:return {"ok":false,"error":"unavailable"}
	var command:={"owner_system":OWNERS[kind],"kind":kind,"target_ref":target,"region_id":region,
		"idempotency_key":key,"amount":amount,"causes":[],"mode":"any"}
	var ack:Dictionary=src.submit_command(command)
	if not ack.get("ok",false):return ack
	var id=ack.get("event_id","")
	if not id:return {"ok":false,"error":"no_receipt"}
	var first:bool=not _issued.has(id) and not ack.get("duplicate",false)
	_issued[id]=true
	if _issued.size()>1500:_issued.erase(_issued.keys()[0])
	return {"ok":true,"event_id":id,"fresh":first}

func impact(target:String,region:String,key:String,point:Vector3,category:String)->Dictionary:
	if not point.is_finite() or not category in ["catch","deflect","bump"]:return {"ok":false,"error":"contact"}
	var ack:=request("impact",target,region,key)
	if ack.get("fresh",false):
		contact.emit({"version":1,"event_id":ack.event_id,"physics_tick":Engine.get_physics_frames(),
			"region_id":region,"target_ref":target,"position":point,"class":category})
	return ack

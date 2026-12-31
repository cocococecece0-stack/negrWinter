extends RefCounted
## The UI never claims a domain's owner_system. Only an owner can turn
## a capability into a command. Optional bridge ABI is proposed, not installed.
const S=preload("../session.gd")
const ABI:="nw.causal/4.1"
const BRIDGE:="nw.ui/1"
const CASES=preload("../../mobile/cases.gd")
const REGIONS:=["MOROZOV","AURELIA","XINHAI","NOCTIS"]
const LABELS:={"MOROZOV":"Морозов","AURELIA":"Аурелия","XINHAI":"Синьхай","NOCTIS":"Ноктис","ATLAS":"Атлас · Ноктис","CORRIDORS":"Коридоры"}
const ALLOWED:=["read","reply","answer","decline","end_call","share","invite","stop_contact","equip","use","play","stop","favourite","restore","checkpoint","sector","macro","replay","travel","override","release","avatar","remove_avatar","talk","help","ride","inspect","select"]
static var serial:=0
var seen:={}
var model:={}
var scope:={}
var provider:Node
var ledger:Node
var scene:Node
var fallback_region:=""
var session_slot:=-1

static func find_owner(scene:Node,group:String,method:String,version:String)->Node:
	if not scene or not scene.is_inside_tree(): return null
	for obj in scene.get_tree().get_nodes_in_group(group):
		if obj!=scene and not scene.is_ancestor_of(obj): continue
		if group=="causal_v4" and "ABI" in obj:
			if obj.get("ABI")==version: return obj
		elif obj.has_method(method) and obj.call(method)==version: return obj
	return null

static func region(h)->String:
	if not h.field: return "ATLAS"
	var current:int=h.host.scene.districts.district
	if not h.host.scene.districts.active or current<0 or current>10: return "CORRIDORS"
	return REGIONS[maxi(0,current-7)]

func actual_slot()->String:
	if is_instance_valid(ledger) and ledger.is_inside_tree() and "world" in ledger:
		var w=ledger.get("world")
		if is_instance_valid(w) and "save_slot" in w:
			var key=str(w.get("save_slot"))
			if key.is_valid_identifier() and key.length()<=48: return key
	return S.slot(S.active)

func actual_region()->String:
	if is_instance_valid(ledger) and ledger.is_inside_tree() and ledger.has_method("current_region"):
		var reported:String=str(ledger.call("current_region"))
		if LABELS.has(reported): return reported
	return fallback_region

func current_scope()->bool:
	return is_instance_valid(scene) and scene.is_inside_tree() and session_slot==S.active and actual_slot()==scope.get("slot") and actual_region()==scope.get("region_id") and (not is_instance_valid(ledger) or not "db" in ledger or (ledger.db and str(ledger.db.generation)==scope.get("timeline_id")))

func refresh(h):
	scene=h.game
	provider=find_owner(scene,"wave4_ui","ui_abi",BRIDGE)
	ledger=find_owner(scene,"causal_v4","abi",ABI)
	session_slot=S.active
	fallback_region=region(h)
	scope={"slot":actual_slot(),"region_id":actual_region()}
	model={}
	if provider and provider.has_method("ui_snapshot"):
		var data=provider.ui_snapshot(scope.duplicate())
		if data is Dictionary and data.get("slot")==scope.slot and data.get("region_id")==scope.region_id:
			model=data.duplicate(true)
	scope.timeline_id=str(model.get("timeline_id",""))
	if not model.is_empty():
		var film=scene.get_node_or_null("CutsceneDirector")
		if film and film.audio:
			model.radio=[]
			for n in film.audio.WAVES.size():
				var ref:="wave."+str(n)
				var selected:bool=n==film.audio.station
				model.radio.append(line(film.audio.WAVES[n],"В эфире" if selected else "Местная волна",ref))
				model.actions[ref]=["stop" if selected else "play"]
		if h.field and model.get("postgame",false):
			var free:=S.vacant()
			if free>=0 and free!=S.active:
				var page:=line("Ещё один билет","Слот %d пуст. Здесь останутся друзья, вещи, Эхо и прежний финал. В новом мире начнёшь с пролога без переноса наград."%(free+1),"return.next")
				page.new_slot=free
				model.notes.append(page)
	if ledger and ledger.has_method("get_projection") and scope.timeline_id!="":
		var state=ledger.get_projection("ui",scope.timeline_id)
		if state is Dictionary and state.get("timeline_id")==scope.timeline_id:
			model.presentation=state

func offers(action:String,target:String)->bool:
	return action in ALLOWED and not target.is_empty() and is_instance_valid(provider) and provider.has_method("ui_request") and action in model.get("actions",{}).get(target,[])

func request(action:String,target:String,values:Dictionary={},confirmed:=false)->Dictionary:
	if not offers(action,target) or not provider.is_inside_tree() or not current_scope():
		return {"status":"unavailable"}
	if action in ["restore","sector","macro","checkpoint","travel"] and not confirmed:
		return {"status":"rejected"}
	var key:=str([scope,action,target,values,model.get("revision")])
	if seen.has(key): return seen[key].duplicate()
	serial+=1
	var data:=scope.duplicate()
	data.merge({"kind":action,"target_ref":target,"request_id":"ui.%s.%d.%d"%[scope.slot,Time.get_ticks_usec(),serial],"values":values.duplicate(true),"confirmed":confirmed})
	if seen.size()>=96: seen.erase(seen.keys()[0])
	seen[key]={"status":"loading","id":data.request_id}
	var result=provider.ui_request(data)
	if not result is Dictionary or result.get("status") not in ["accepted","rejected","unavailable","loading"] or result.get("request_id")!=data.request_id:
		result={"status":"rejected"}
	seen[key]=result.duplicate()
	return result

func records(tab:String)->Array:
	var result:=[]
	if tab=="echo" and (not model.get("echo_open",false) or scope.timeline_id.is_empty()): return result
	for entry in model.get(tab,[]):
		if not entry is Dictionary or not entry.get("id") is String or entry.id.is_empty(): continue
		if tab=="spark" and not (entry.get("known")==true and entry.get("adult")==true and entry.get("consent")==true and entry.get("romance_allowed")==true): continue
		if tab=="echo" and (entry.get("chrono_persistent")!=true or entry.get("timeline_id")!=scope.timeline_id): continue
		if tab=="trunk" and not model.get("near_trunk",false): continue
		result.append(entry)
	return result

static func line(title:String,body:String,id:String)->Dictionary:
	return {"title":title,"body":body,"id":id}

static func letter(value:String)->String:
	return value.replace("Обрушь башню метеором.","Обрушь башню на площади.").replace("бей его Молнией.","жди окна для удара.").replace("Метеор разобьёт часы","Удар разобьёт часы")

func tune(ref:String)->bool:
	if not current_scope() or not ref.begins_with("wave."): return false
	var film=scene.get_node_or_null("CutsceneDirector")
	if not film or not film.audio: return false
	var index:=int(ref.get_slice(".",1))
	if index<0 or index>=film.audio.WAVES.size(): return false
	var stop:bool=index==film.audio.station
	if not offers("stop" if stop else "play",ref): return false
	film.audio.select_radio(-1 if stop else index)
	return true

func timeline_action(id:String,confirmed:bool)->bool:
	return current_scope() and is_instance_valid(ledger) and ledger.has_method("echo_apply") and ledger.echo_apply(id,scope.timeline_id,scope.region_id,confirmed)

func library(h,tab:String)->Array:
	var list:=records(tab)
	if tab=="echo" and is_instance_valid(ledger) and ledger.has_method("echo_options") and current_scope() and not scope.timeline_id.is_empty():
		for option in ledger.echo_options():
			option.temporary=true
			list.append(option)
	var game=h.game
	if h.field:
		var b=h.host.book
		for i in 4:
			var rec:Dictionary=b.record(i)
			if rec.is_empty(): continue
			var id:String=b.KEY+str(i)
			var note:String=b.NOTES[i][int(rec.pick)] if rec.stage<4 else b.OUTCOMES[i][int(rec.pick)]
			match tab:
				"people","contacts": list.append(line(b.contact_name(i),b.WHERE[i]+"\n"+b.INTRO[i],id))
				"notes","clues": list.append(line(b.ITEMS[i],b.WHERE[i]+"\n"+note,id))
				"events": list.append(line(b.TITLES[i],note,id))
		for event in h.feed.journal:
			if tab=="events": list.append(line(event.title,str(event.get("body","")),event.id))
	else:
		for i in range(mini(7,game.stage),-1,-1):
			var id:="atlas.letter.%d"%i
			var source:String="Отец" if i==5 else ("Лика" if i<7 else "Эпилог")
			var body:String=letter(game.letters[i] if i<7 else game.letter())
			match tab:
				"contacts","people":
					if i<7 and not list.any(func(n):return n.title==source): list.append(line(source,body,id))
				"messages": list.append(line(source+"  ·  "+sentence(game.chapters[i]),body,id))
				"notes","clues","events": list.append(line(sentence(game.chapters[i]),source+"\n"+body,id))
	return list

static func sentence(title:String)->String:
	return title.left(1).to_upper()+title.substr(1).to_lower()

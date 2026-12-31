extends Node3D
## Scene-scoped bridge. The two entry scenes never share a live object.
const C=preload("contract.gd")
const R=C.Regions
const G=R.Geo
const Zone=preload("zone.gd")
const Pulse=preload("pulse.gd")
const Slots=preload("../../campaign/slots.gd")
const Session=preload("../../interface/session.gd")
const Disk=preload("../save_v4/codec.gd")
const Ledger=Disk.Ledger
const MAX_LIVE:=6
const MAX_TEAMS:=2
var ABI:String:
	get: return C.ABI
signal committed(event:Dictionary)
signal projection_changed(domain:String,stable_id:String,diff:Dictionary)
signal rewind_started(transaction_id:String)
signal rewind_finished(transaction_id:String)
signal region_changed(region_id:String)
signal inspection(result:Dictionary)
var atlas:=false
var host
var world
var db:Ledger
var network:=preload("../regions_v4/network.gd").new()
var pulse:=Pulse.new()
var ghost:=preload("ghost.gd").new()
var fleet:=preload("responders.gd").new()
var live:={}
var responders:={}
var meshes:={}
var region:=""
var changed:=true
var next_stream:=0
var last_chart:=-9
var last_closures:=[]
var _has_sector:=false
var _ghost_at:=-1
var _ghost_end:=0
var _trace:MeshInstance3D
var _trace_zone:=""
var _view:MeshInstance3D
var _view_until:=0
var _view_zone:=""
var _last_position:=Vector3.INF

func install(scene,arena:bool):
	name="CausalWorld"
	process_mode=Node.PROCESS_MODE_PAUSABLE
	atlas=arena
	host=scene
	scene.add_child(self)
	add_to_group("causal_v4")
	if atlas:
		world=preload("../../world_state.gd").new()
		world.name="SectorRecord"
		add_child(world)
		world.transient=host.smoke or host.args.has("--photo") or host.args.has("--mesh-inventory")
		world.save_slot=Slots.current() if Session.active==0 else Session.slot(Session.active)
		Slots.protect(world)
		_has_sector=world.load_world()
		network.atlas(host.city)
	else:
		world=host.world
		network.survey(host.districts)
		_has_sector=world.causal_enabled
		var civil=host.get_node("Climate").clock
		if not _has_sector: world.causal.tick=roundi(civil.seconds*60.)
		else:
			civil.seconds=float(world.causal.tick)/60.
			civil.data.seconds=civil.seconds
		world.history_step.connect(_legacy)
	world.causal_enabled=true
	world.timeline_loaded.connect(_bind)
	_bind()

func _bind():
	if db:
		db.committed.disconnect(_commit)
		db.projection_changed.disconnect(_diff)
		db.rewind_started.disconnect(_start)
		db.rewind_finished.disconnect(_finish)
	db=world.causal
	db.committed.connect(_commit)
	db.projection_changed.connect(_diff)
	db.rewind_started.connect(_start)
	db.rewind_finished.connect(_finish)
	changed=true
	ghost.clear()
	pulse.next_pulse=0
	next_stream=0

func _commit(e:Dictionary): committed.emit(e)
func _diff(kind:String,id:String,diff:Dictionary):
	changed=true
	pulse.next_pulse=0
	projection_changed.emit(kind,id,diff)
func _start(id:String): rewind_started.emit(id)
func _finish(id:String):
	if id.begins_with("branch."):
		ghost.clear()
		clear_preview()
		next_stream=0
		if not atlas:
			var clock=host.get_node("Climate").clock
			clock.seconds=float(db.tick)/60.
			clock.data.seconds=clock.seconds
	rewind_finished.emit(id)

func _legacy(action:StringName,record:Dictionary):
	if action!=&"record": return
	if record.before.get("health",100.)<=record.after.get("health",100.): return
	var target:String="legacy."+str(record.object_id).replace("/",".")
	if not C.identifier(target): target="legacy."+str(record.object_id).sha256_text()
	var key:="field.%d"%int(record.id)
	var result:=db.submit_command(C.command("impact",target,current_region(),key))
	if result.ok: record.causal_event=result.event_id

func current_region()->String:
	if atlas: return "ATLAS"
	var city=host.districts
	return R.region(city.district,city.country.outside)

func eye()->Vector3: return host.hero.position if atlas else host.player.position

func submit_command(command:Dictionary)->Dictionary:
	if db.busy: return Ledger.fail("busy")
	var previous:=Disk.encode(db)
	return _save_result(db.submit_command(command),previous)

func _save_result(result:Dictionary,previous:Dictionary)->Dictionary:
	if result.ok and not result.get("duplicate",false):
		if not world.save_world():
			world.causal=Disk.decode(previous)
			_bind()
			return Ledger.fail("save")
		_has_sector=true
		changed=true
	return result

func query_events(filter:Dictionary={},limit:int=40)->Array: return db.query_events(filter,limit)
func get_projection(domain:String,id:String)->Dictionary:
	if domain=="regional":
		pulse.advance(db)
		return pulse.regional.get(id,{}).duplicate(true)
	if domain=="dispatch": return pulse.status(db,id)
	return db.get_projection(domain,id)

func checkpoint():
	world.create_checkpoint()

func flush():
	# A title screen must not create or claim a vacant slot.
	if atlas and _has_sector and is_instance_valid(world): world.save_world()

func active_route()->Array:
	var out:=[]
	for id in db.projections.get("closure",{}):
		if not network.zones.has(id): continue
		var row:Dictionary=network.zones[id]
		var center:Vector2=G.xz(row.path[-1])
		out.append(Rect2(center-Vector2.ONE*4.5,Vector2.ONE*9.))
	return out

func _publish():
	if atlas: return
	var overlay=host.get_node("TouchControls").overlay
	if not overlay or not overlay.hub: return
	var gps=overlay.chart.gps
	var combined:Array=overlay.hub.feed.closures.duplicate()
	last_closures=active_route()
	for r in last_closures:
		if r not in combined: combined.append(r)
	if gps.closures!=combined:
		gps.closures=combined
		gps.version+=1
		overlay.chart.source=Vector2.INF
		overlay.chart.dirty=true

func strike(id:String,team:="repair")->Dictionary:
	if db.busy or not live.has(id): return Ledger.fail("unloaded")
	var row:Dictionary=network.zones[id]
	if eye().distance_to(live[id].position)>5.6 or row.region!=current_region(): return Ledger.fail("range")
	if get_projection("impact",id).get("value",0)>=3: return Ledger.fail("spent")
	var previous:=Disk.encode(db)
	var key:="action.%d.%d"%[db.generation,db.seq+1]
	var result:=pulse.incident(db,row,key,"player", "masons" if row.region=="NOCTIS" else team)
	if result.ok and not atlas and row.region=="CORRIDORS":
		var climate=host.get_node("Climate")
		if climate.gust>.84 and db.get_projection("front",id).is_empty():
			pulse.weather_hold(db,row,key+".storm",55)
	return _save_result(result,previous)

func last_hit(id:String)->String:
	var rows:=query_events({"kind":"impact","target_ref":id,"active":true},1)
	return rows[0].event_id if rows else ""

func restore_id(id:String,short:=false)->Dictionary:
	if db.busy: return Ledger.fail("busy")
	if not db.by_id.has(id): return Ledger.fail("unknown")
	var e:Dictionary=db.by_id[id]
	if e.target_ref.begins_with("legacy."): return Ledger.fail("use_world_rewind")
	if e.kind=="impact" and not live.has(e.target_ref): return Ledger.fail("unloaded")
	var previous:=Disk.encode(db)
	return _save_result(db.restore(id,short),previous)

func inspect(id:String)->bool:
	if not live.has(id): return false
	var event:=last_hit(id)
	var at:int=maxi(0,db.tick-720) if event.is_empty() else maxi(0,db.by_id[event].tick-1)
	var images:=db.inspect(at)
	var n:=clampi(images.get("impact",{}).get(id,{}).get("value",0),0,3)
	clear_preview()
	_view=MeshInstance3D.new()
	_view.mesh=Zone.build(region,n,false)
	_view_zone=id
	add_child(_view)
	_view.transform=live[id].transform
	live[id].visual.hide()
	_view_until=db.tick+180
	inspection.emit({"id":id,"tick":at,"stage":n,"live":live[id].stage})
	return true

func clear_preview():
	if is_instance_valid(_view): _view.queue_free()
	_view=null
	if live.has(_view_zone): live[_view_zone].visual.show()
	_view_zone=""
	if is_instance_valid(_trace): _trace.queue_free()
	_trace=null
	_ghost_at=-1

func replay_path()->bool:
	if ghost.count<2: return false
	clear_preview()
	var kit:=Zone.Kit.new()
	var prior:Vector3=ghost.points[(ghost.next+ghost.CAP-ghost.count)%ghost.CAP]
	for j in range(1,ghost.count):
		var p:Vector3=ghost.points[(ghost.next+ghost.CAP-ghost.count+j)%ghost.CAP]
		if p.distance_squared_to(prior)<.0025: continue
		kit.beam(prior,p,.025,.025,Color("c79b55"),Zone.Kit.LIGHT)
		prior=p
	if kit.indices.is_empty(): return false
	_trace=Zone.Kit.place(self,kit.bake(),"GhostRun",90.)
	_trace_zone=ghost.chart
	_ghost_at=ghost.ticks[(ghost.next+ghost.CAP-ghost.count)%ghost.CAP]
	_ghost_end=ghost.ticks[(ghost.next+ghost.CAP-1)%ghost.CAP]
	return true

func _clock(dt:float):
	if db.events.size()>1100 and db.tick/60!=int((db.tick+dt*60.)/60.): db.compact()
	var was:=db.tick
	db.advance(dt)
	pulse.advance(db)
	var label:=current_region()
	if region!=label:
		region=label
		clear_preview()
		region_changed.emit(region)
		next_stream=0
	if _view and db.tick>=_view_until: clear_preview()
	if _trace:
		_ghost_at+=db.tick-was
		if _ghost_at>_ghost_end or _trace_zone!=region: clear_preview()
		else:
			var pose:=ghost.sample(_ghost_at,true)
			if not pose.is_empty(): inspection.emit({"ghost":pose})
	else: ghost.record(region,db.tick,eye(),host.hero.rotation.y if atlas else host.player.rotation.y)
	if db.tick>=next_stream or changed or eye().distance_squared_to(_last_position)>144.:
		refresh()
	for id in responders:
		var row:Dictionary=network.zones[id]
		var state:=pulse.status(db,id)
		if state.is_empty(): continue
		var d:float=row.length*state.travel
		var pos:Vector3=network.at(row,d)
		var along:Vector3=network.at(row,d+.3)-network.at(row,d-.3)
		var vehicle:MeshInstance3D=responders[id]
		vehicle.position=pos+live[id].position-row.point
		if along.length_squared()>.0001: vehicle.rotation.y=atan2(-along.x,-along.z)

func _physics_process(dt:float):
	if not db: return
	if atlas:
		if host.ready_to_play and not host.smoke and host.ui.menu=="" and not host.entering_morozov: _clock(dt)
	elif not host.transit.opened and not host.leaving: _clock(dt)

func refresh():
	var player:=eye()
	_last_position=player
	next_stream=db.tick+12
	if changed:
		_publish()
		changed=false
	var locals:Dictionary={}
	var offset:Vector3=Vector3.ZERO if atlas or region!="CORRIDORS" else G.SHIFT[host.districts.country.frame]
	for id in network.regions.get(region,[]):
		var row:Dictionary=network.zones[id]
		var local:Vector3=row.point-offset
		var r:=98. if live.has(id) else 82.
		if local.distance_squared_to(player)<r*r and locals.size()<MAX_LIVE: locals[id]=local
	for id in live.keys():
		if locals.has(id) and live[id].position.distance_squared_to(locals[id])<9.: continue
		if _view_zone==id: clear_preview()
		if responders.has(id):
			responders[id].queue_free()
			responders.erase(id)
		var removed=live[id]
		remove_child(removed)
		removed.queue_free()
		live.erase(id)
	for id in locals:
		var row:Dictionary=network.zones[id]
		if not live.has(id):
			var zone:=Zone.new()
			zone.position=locals[id]
			if not atlas:
				var ray:=PhysicsRayQueryParameters3D.create(zone.position+Vector3.UP*1.45,zone.position-Vector3.UP*2.,1,[host.player.get_rid()])
				var surface:=get_world_3d().direct_space_state.intersect_ray(ray)
				if not surface or surface.normal.y<.68 or absf(surface.position.y-zone.position.y)>.72:
					zone.free()
					continue
				zone.position.y=surface.position.y
			zone.setup(row,host.city if atlas else null)
			add_child(zone)
			live[id]=zone
		var state:=pulse.status(db,id)
		var level:=clampi(db.get_projection("impact",id).get("value",0),0,3)
		live[id].sync(region,level,state.get("phase") in ["response","repair"],meshes,player)
		if state.is_empty() and responders.has(id):
			responders[id].queue_free()
			responders.erase(id)
		elif not state.is_empty() and not responders.has(id) and responders.size()<MAX_TEAMS:
			responders[id]=fleet.create(row,state.team)
			add_child(responders[id])

func bind_visuals(layer,render):
	if not layer.bind(self): push_error("Wave 4 projection contract mismatch")
	inspection.connect(func(info:Dictionary):
		if info.has("id") and live.has(info.id): render.echo_inspect(live[info.id].position))

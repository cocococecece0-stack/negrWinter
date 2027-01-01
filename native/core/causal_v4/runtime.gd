extends Node3D
## Scene-scoped bridge. The two entry scenes never share a live object.
const C=preload("contract.gd")
const R=C.Regions
const G=R.Geo
const Zone=preload("zone.gd")
const Pulse=preload("pulse.gd")
const Slots=preload("../../campaign/slots.gd")
const Footing=preload("../save_v4/footing.gd")
var _resume=null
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
var time_director:=preload("time_director.gd").new()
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
var _pending:=[]
var _writing:=false
var _ghost_at:=-1
var _last_tick:=0
var _ghost_end:=0
var _trace:MeshInstance3D
var _trace_zone:=""
var _traveller:MeshInstance3D
var _door_sample:=""
var facings
var _working:={}
var _prior:MeshInstance3D
var _view:MeshInstance3D
var _view_until:=0
var _view_zone:=""
var _last_position:=Vector3.INF

func abi()->String: return C.ABI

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
		world.save_slot=Session.slot(Session.active)
		Slots.protect(world)
		_has_sector=world.load_world()
		if not world.causal_enabled:
			var civil=world.progress.get("living_time_v1",{})
			if civil is Dictionary and typeof(civil.get("seconds")) in [TYPE_INT,TYPE_FLOAT] and is_finite(civil.seconds):
				world.causal.tick=roundi(clampf(civil.seconds,0.,1.e9)*Ledger.HZ)
		world.extra_fields["resume_scene_v5"]="ATLAS"
		Footing.resume_arena(host)
		network.atlas(host.city)
	else:
		world=host.world
		world.extra_fields["resume_scene_v5"]="FIELD"
		network.survey(host.districts)
		_has_sector=world.causal_enabled
		var civil=host.get_node("Climate").clock
		if not _has_sector: world.causal.tick=roundi(civil.seconds*Ledger.HZ)
		world.history_step.connect(_legacy)
		if host.has_meta("explicit_journey_slot") and not world.transient:
			_resume=world.extra_fields.get(Footing.KEY)
			world.sampling.connect(_sample_pose)
	world.causal_enabled=true
	world.timeline_loaded.connect(_bind)
	_bind()
	preload("res://native/living_v4/director.gd").new().install(self)

func _bind():
	if db:
		db.committed.disconnect(_commit)
		db.projection_changed.disconnect(_diff)
		db.rewind_started.disconnect(_start)
		db.rewind_finished.disconnect(_finish)
	db=world.causal
	time_director.bind(db)
	_last_tick=db.tick
	if not atlas:
		time_director.rebind(world,host.get_node("Climate"))
	db.committed.connect(_commit)
	db.projection_changed.connect(_diff)
	db.rewind_started.connect(_start)
	db.rewind_finished.connect(_finish)
	changed=true
	ghost.clear()
	_door_sample=""
	clear_preview()
	pulse.next_pulse=0
	next_stream=0

# Hold public events until Atomic.store has accepted the *whole* command.
func _commit(e:Dictionary):
	if _writing: _pending.append([committed,[e]])
	else: committed.emit(e)
func _diff(kind:String,id:String,diff:Dictionary):
	changed=true
	pulse.next_pulse=0
	if _writing: _pending.append([projection_changed,[kind,id,diff]])
	else: projection_changed.emit(kind,id,diff)
func _start(id:String):
	if _writing: _pending.append([rewind_started,[id]])
	else: rewind_started.emit(id)
func _finish(id:String):
	if id.begins_with("branch."):
		_last_tick=db.tick
		pulse.next_pulse=0
		ghost.clear()
		_door_sample=""
		clear_preview()
		next_stream=0
		if not atlas:
			time_director.rebind(world,host.get_node("Climate"),true)
	if _writing: _pending.append([rewind_finished,[id]])
	else: rewind_finished.emit(id)

func _legacy(action:StringName,record:Dictionary):
	if action==&"checkpoint": time_director.mark_surface(world)
	if action!=&"record": return
	if not _trace and current_region()=="MOROZOV" and record.after.get("active",false):
		var id:String=record.object_id
		if host.interiors.devices.get(id,{}).get("kind")=="door":
			_door_sample="door."+id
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

func _writable()->bool:
	return not (db.busy or _writing or world.batch_depth or world.incompatible_slot or world.has_meta("ticket_read_only"))

func submit_command(command:Dictionary)->Dictionary:
	if not _writable(): return Ledger.fail("busy")
	if str(command.get("idempotency_key","")).begins_with("local.incident."): return Ledger.fail("reserved")
	var previous:=_begin_write()
	return _save_result(db.submit_command(command),previous)

# Sleep advances the existing 60 Hz clock. Never run while a timed
# campaign encounter, an actual ride or another write owns control.
func can_rest()->bool:
	if atlas or _writing or db.busy or host.leaving or host.districts.country.driving(): return false
	var story=host.get_node_or_null("Campaign")
	if story and (not story.opened.is_empty() or story.cached.get("timer",0)>0): return false
	return host.player.interior_world.inside and world.batch_depth==0 and not world.incompatible_slot and not world.has_meta("ticket_read_only")

func to_morning(cmd:Dictionary)->Dictionary:
	if not can_rest(): return Ledger.fail("busy")
	var previous:=_begin_write()
	var result:=db.submit_command(cmd)
	if result.ok and not result.duplicate:
		db.advance(time_director.until_morning())
		ghost.clear()
		pulse.next_pulse=0
		next_stream=0
	# Persist the ledger first. Climate advances from the prior saved cursor
	# on the next frame (or the next launch), never on a rejected command.
	return _save_result(result,previous)

# Atomic receipt + local business credit + one unique memento. No separate
# inventory writer, no reward on a replay, no second grant of a pinned object.
func complete_trade(cmd:Dictionary,gift:String)->Dictionary:
	if _writing or db.busy or world.incompatible_slot or world.has_meta("ticket_read_only") or world.batch_depth>0: return Ledger.fail("locked")
	if not cmd.target_ref.ends_with(".trade") or cmd.kind!="choice" or cmd.region_id!=current_region(): return Ledger.fail("context")
	var key:String=cmd.idempotency_key
	var credit:=C.command("balance","shop."+cmd.region_id,cmd.region_id,key+".shop",1,["@0"],"all")
	credit.visibility="private"
	var bundle:=[cmd,credit]
	if not db.anchors.has(gift):
		var award:=C.command("item",gift,cmd.region_id,key+".gift")
		award.visibility="private"
		bundle.append(award)
	var previous:=_begin_write()
	var result:=db.transaction(bundle)
	if result.ok: result.event_id=result.ids[0]
	return _save_result(result,previous)

func _begin_write()->Dictionary:
	_writing=true
	_pending.clear()
	return Disk.encode(db)

func _save_result(result:Dictionary,previous:Dictionary)->Dictionary:
	if result.ok and not result.get("duplicate",false):
		if not world.save_world():
			_writing=false
			_pending.clear()
			world.causal=Disk.decode(previous)
			_bind()
			return Ledger.fail("save")
		_has_sector=true
		changed=true
		db.busy=true
		for args in _pending: args[0].emit.callv(args[1])
		db.busy=false
	_pending.clear()
	_writing=false
	return result

func query_events(filter:Dictionary={},limit:int=40)->Array: return db.query_events(filter,limit)
func get_projection(domain:String,id:String)->Dictionary:
	if domain=="time": return time_director.sample(id,world)
	if domain=="regional":
		pulse.advance(db)
		return pulse.regional.get(id,{}).duplicate(true)
	if domain=="dispatch": return pulse.status(db,id)
	return db.get_projection(domain,id)

func checkpoint():
	world.create_checkpoint()

func save_journey(cfg:ConfigFile)->bool:
	if not atlas or not _writable() or world.save_slot!=Session.slot(Session.active): return false
	if Session.cache.get("state","") in ["broken","backup","incompatible"]: return false
	Footing.capture_arena(host,cfg)
	if not Session.Journey.commit(world,cfg,Session.path(Session.active)): return false
	_has_sector=true
	return true

func flush()->bool:
	# Never claim a vacant slot from an idle title. The first actual transfer
	# must carry time even if the player has issued no causal commands yet.
	if not atlas or not is_instance_valid(world): return true
	if not _has_sector and db.tick==0 and not host.entering_morozov: return true
	if not _writable() or not world.save_world(): return false
	_has_sector=true
	return true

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

func has_zone(id:String)->bool:
	return live.has(id) or (facings and facings.zones.has(id) and not facings.zones[id].state.is_empty())

func visual_for(id:String)->MeshInstance3D:
	if live.has(id): return live[id].visual
	if has_zone(id): return facings.zones[id].node
	return null

# Test the actual, transformed near mesh against a ray clipped by the caller's
# first solid. Unlike an Area or a duplicate StaticBody this cannot block doors.
func facing_at(from:Vector3,tip:Vector3)->String:
	if not facings: return ""
	var result:=""
	for id in facings.zones:
		var node:MeshInstance3D=facings.zones[id].node
		if not node.mesh or from.distance_squared_to(node.global_position)>52.: continue
		var hit=node.get_aabb().intersects_segment(node.to_local(from),node.to_local(tip))
		if hit!=null:
			result=id
			tip=node.to_global(hit)
	return result

func atlas_target()->String:
	if not atlas: return ""
	var from:Vector3=host.cam.position
	var tip:Vector3=from-host.cam.global_basis.z*(from.distance_to(eye())+5.)
	var found:=""
	for entry in host.city.solids:
		if not entry[1].visible: continue
		var box:AABB=entry[0]
		var hit=box.intersects_segment(from,tip)
		if hit!=null:
			tip=hit
			found=entry[1].get_meta("causal_zone","")
	var detail:=facing_at(from,tip)
	if detail: found=detail
	if not found or not has_zone(found) or visual_for(found).global_position.distance_to(eye())>5.6: return ""
	return found

func strike(id:String,team:="repair")->Dictionary:
	if not _writable() or not has_zone(id): return Ledger.fail("unloaded")
	var row:Dictionary=network.zones.get(id,{})
	if row.is_empty():
		var spec:Dictionary=facings.zones[id].spec
		row={"id":id,"region":spec.region_id,"length":35.,"vehicle":false,"edge":spec.road_edge}
	if eye().distance_to(visual_for(id).global_position)>5.6 or row.region!=current_region(): return Ledger.fail("range")
	if get_projection("impact",id).get("value",0)>=3: return Ledger.fail("spent")
	var previous:=_begin_write()
	var key:="local.incident.%d.%d"%[db.generation,db.seq+1]
	var result:=pulse.incident(db,row,key,"player", "masons" if row.region=="NOCTIS" else team)
	if result.ok and not atlas and live.has(id) and row.region=="CORRIDORS":
		var climate=host.get_node("Climate")
		if climate.gust>.84 and db.get_projection("front",id).is_empty():
			pulse.weather_hold(db,row,key+".storm",55)
	return _save_result(result,previous)

func last_hit(id:String)->String:
	var rows:=query_events({"kind":"impact","target_ref":id,"active":true},1)
	return rows[0].event_id if rows else ""

func restore_id(id:String,short:=false)->Dictionary:
	if not _writable(): return Ledger.fail("busy")
	if not db.by_id.has(id): return Ledger.fail("unknown")
	var e:Dictionary=db.by_id[id]
	if e.target_ref.begins_with("legacy."): return Ledger.fail("use_world_rewind")
	if e.kind=="impact" and (not has_zone(e.target_ref) or eye().distance_to(visual_for(e.target_ref).global_position)>5.6): return Ledger.fail("unloaded")
	var previous:=_begin_write()
	return _save_result(db.restore(id,short),previous)

func inspect(id:String)->bool:
	if not has_zone(id): return false
	var event:=last_hit(id)
	var at:int=maxi(0,db.tick-720) if event.is_empty() else maxi(0,db.by_id[event].tick-1)
	var images:=db.inspect(at)
	var n:=clampi(images.get("impact",{}).get(id,{}).get("value",0),0,3)
	clear_preview()
	_prior=visual_for(id)
	_view=MeshInstance3D.new()
	if live.has(id):
		_view.mesh=Zone.build(region,n,false)
	else:
		var spec:Dictionary=facings.zones[id].spec
		var family:String=spec.family
		_view.mesh=facings.library.model[family+facings.A.Tags[n]]
		_view.material_override=_prior.material_override
	_view_zone=id
	add_child(_view)
	_view.global_transform=_prior.global_transform
	_prior.hide()
	_view_until=db.tick+180
	inspection.emit({"id":id,"tick":at,"stage":n,"live":get_projection("impact",id).get("value",0)})
	return true

func clear_preview():
	if is_instance_valid(_view): _view.queue_free()
	_view=null
	if is_instance_valid(_prior): _prior.show()
	_prior=null
	_view_zone=""
	if is_instance_valid(_trace): _trace.queue_free()
	_trace=null
	_traveller=null
	_ghost_at=-1

# Ephemeral capabilities, distinct from retained memories. Read on opening
# PhoneOS and re-evaluate with the same timeline and location on confirmation.
func echo_options()->Array:
	var result:=[]
	if can_replay():
		result.append({"id":"trace","title":"По своим следам","body":"Посмотреть пройденный путь. След может открыть знакомую дверь один раз. Предметы останутся на месте."})
	for event in query_events({"region_id":current_region(),"active":true},40):
		if db.tick-event.tick>720:break
		if not event.reversible:continue
		var text:=""
		if event.kind=="choice" and event.target_ref.begins_with("life.") and event.target_ref.get_extension() in ["reply","inv","post","outing"]:
			text="Вернуться к последнему ответу"
		elif event.kind=="impact" and has_zone(event.target_ref) and eye().distance_to(visual_for(event.target_ref).global_position)<=5.6:
			text="Отменить последнее повреждение"
		if text:
			result.append({"id":event.event_id,"title":text,"body":"Прошло %d с из 12. Остальные события продолжатся. Свидетели могут сохранить воспоминание."%int((db.tick-event.tick)/60)})
			break
	var provider=get_node_or_null("Neighborhood")
	if provider: result.append_array(provider.memories())
	return result

func _chapter_restore(id:String)->bool:
	# Keep the native WorldState history observers, object clearance and
	# campaign protections. Never restore db separately from the sector.
	var before:=db.generation
	if id.begins_with("mark."):
		# A successful mark changes the checkpoint-bound offer token. If the
		# same unchanged checkpoint was already written this tick, do not
		# write it again or accept the same confirmation twice.
		if not db.checkpoint.is_empty() and db.checkpoint.tick==db.tick and db.checkpoint.events==db.events and db.checkpoint.get("retired",{})==db.retired: return false
		world.create_checkpoint()
	elif id.begins_with("macro."):
		world.restore_checkpoint()
		if db.generation==before: return false
	else: return false
	if world.save_failed:
		world.load_world()
		return false
	return true

func echo_apply(id:String,timeline:String,location:String,confirmed:bool)->bool:
	if timeline!=str(db.generation) or location!=current_region() or _writing or db.busy:return false
	if world.incompatible_slot or world.has_meta("ticket_read_only") or world.batch_depth>0:return false
	for row in echo_options():
		if row.id==id:
			if id=="trace":return replay_path()
			if not confirmed: return false
			if id.begins_with("pin."):
				var previous:=_begin_write()
				return _save_result({"ok":db.pin(row.gift)},previous).ok
			if id.begins_with("macro.") or id.begins_with("mark."): return _chapter_restore(id)
			return restore_id(id,true).ok
	return false

func _ghost_action(pose:Dictionary):
	if atlas or region!="MOROZOV" or not pose.action.begins_with("door."):return
	var id:String=pose.action.trim_prefix("door.")
	var device:Dictionary=host.interiors.devices.get(id,{})
	# Open only. A replay must never close on a person, touch a quest switch,
	# pick up an item, or affect a door that has streamed out.
	if device.get("kind")!="door" or not is_instance_valid(device.node):return
	if not device.node.is_visible_in_tree() or not world.states.has(id) or world.states[id].get("active",false):return
	if pose.point.distance_to(device.node.global_position)>4.5 or eye().distance_to(device.node.global_position)>25.:return
	host.interiors.interact(id)

func can_replay()->bool:
	if _trace or ghost.chart!=current_region() or ghost.count<2:return false
	var start:Vector3=ghost.points[(ghost.next+ghost.CAP-ghost.count)%ghost.CAP]
	for i in ghost.count:
		if ghost.points[(ghost.next-1-i+ghost.CAP)%ghost.CAP].distance_squared_to(start)>.003:return true
	return false

func replay_path()->bool:
	if not can_replay():return false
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
	var beacon:=Zone.Kit.new()
	# A hand of the clock traces the recorded heading. Purely visual, no AI.
	beacon.taper(Vector3.ZERO,.51,.062,.018,Color("e1bb78"),Zone.Kit.LIGHT,8)
	beacon.beam(Vector3.UP*.43,Vector3(0,.43,-.25),.042,.028,Color("f4d696"),Zone.Kit.LIGHT)
	_traveller=Zone.Kit.place(_trace,beacon.bake(),"Pointer",90.)
	_traveller.position=ghost.points[(ghost.next+ghost.CAP-ghost.count)%ghost.CAP]
	_trace_zone=ghost.chart
	_ghost_at=ghost.ticks[(ghost.next+ghost.CAP-ghost.count)%ghost.CAP]
	_ghost_end=ghost.ticks[(ghost.next+ghost.CAP-1)%ghost.CAP]
	return true

func _clock(dt:float):
	var was:=_last_tick
	if not time_director.step(Engine.get_physics_frames(),dt): return
	if db.events.size()>1100 and db.tick/Ledger.HZ!=was/Ledger.HZ:
		var references:=[]
		for record in world.events:
			if record.has("causal_event"): references.append(record.causal_event)
		db.compact(references)
	_last_tick=db.tick
	pulse.advance(db)
	var label:=current_region()
	# During a road crossing local positions can change charts while the
	# displayed region stays CORRIDORS. Never replay local poses in a new chart.
	var chart:int=-1 if atlas else host.districts.country.frame
	if last_chart!=chart:
		last_chart=chart
		ghost.clear()
		clear_preview()
		_door_sample=""
		next_stream=0
	if region!=label:
		region=label
		_door_sample=""
		clear_preview()
		region_changed.emit(region)
		next_stream=0
	if _view and (db.tick>=_view_until or not is_instance_valid(_prior)): clear_preview()
	if _trace:
		_ghost_at+=db.tick-was
		if _ghost_at>_ghost_end or _trace_zone!=region: clear_preview()
		else:
			var pose:=ghost.sample(_ghost_at,true)
			if not pose.is_empty():
				_traveller.position=pose.point
				_traveller.rotation.y=pose.yaw
				_ghost_action(pose)
				inspection.emit({"ghost":pose})
	else:
		var previous:=ghost.next
		ghost.record(region,db.tick,eye(),host.hero.rotation.y if atlas else host.player.rotation.y,_door_sample)
		if previous!=ghost.next:_door_sample=""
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

func _sample_pose():
	if _resume==null and is_instance_valid(host) and host.is_inside_tree(): Footing.capture_street(host)

func _physics_process(dt:float):
	if not db: return
	if atlas:
		# A hand-held phone suppresses player controls but is not a time pause.
		var hub=host.ui.hub if is_instance_valid(host.ui) else null
		var live_phone:bool=is_instance_valid(hub) and hub.visible and hub.phone_live and hub.page=="phone" and not get_tree().paused
		if host.ready_to_play and not host.smoke and (host.ui.menu=="" or live_phone) and not host.entering_morozov: _clock(dt)
	elif not host.transit.opened and not host.leaving:
		if _resume!=null and Session.arrival<0:
			var row=_resume
			_resume=null
			Footing.resume_street(host,row)
		_clock(dt)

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

	# Works appear only on arrival. During transit the actual damaged
	# geometry remains visible and selectable, including after a reload.
	if facings:
		var active:={}
		for id in db.projections.get("order",{}):
			if facings.zones.has(id) and pulse.status(db,id).phase in ["response","repair"]:
				active[id]=true
				if not _working.has(id): facings.dirty[id]=true
		for id in _working:
			if not active.has(id) and facings.zones.has(id): facings.dirty[id]=true
		_working=active

func bind_visuals(layer,render):
	facings=layer
	# The existing rendering port still owns photo overrides and local night.
	render.light.clock_source=time_director.hour
	if atlas: time_director.bind_atlas_sky(world,host,render.light)
	if not layer.bind(self): push_error("Wave 4 projection contract mismatch")
	inspection.connect(func(info:Dictionary):
		if info.has("id") and has_zone(info.id): render.echo_inspect(visual_for(info.id).global_position))

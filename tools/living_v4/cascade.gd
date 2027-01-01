extends "res://tools/living_v4/scene.gd"
## Fast travel/time jumps are disclosed. Damage, responding unit, hub, rewind,
## guest, trade, sector and album all belong to this disposable expedition.
const Geo=preload("res://native/country/geo.gd")
const PhoneAlbum=preload("res://native/interface/phone/album.gd")
var core
var hub
var cues:=[]
var photo_ref:String

func to_flat():
	await spawn(Vector3(-15.,0.,-1.3))
	await ticks(37)
	assert(manager.context().home and stream.inside)

func echo(action:String):
	hub.open("phone")
	hub.surface.choose("app/echo")
	var phone=hub.surface
	for i in phone.stream.size():
		if phone.entry.id.begins_with(action+"."): break
		phone.choose("next")
	assert(phone.entry.id.begins_with(action+"."))
	var last:=str(core.db.generation)
	var before:int=core.db.seq
	phone.choose("chrono")
	assert(phone.pending and paused)
	phone.choose("cancel")
	assert(not phone.pending and core.db.seq==before and str(core.db.generation)==last)
	phone.choose("chrono")
	phone.choose("confirm")
	assert(not paused and not hub.visible)
	print("ECHO gesture=",action," gen=",core.db.generation," seq=",core.db.seq," anchors=",core.db.anchors.size())
	await ticks(5)

func photos():
	# The image stands in only for the renderer in this headless album test.
	# It is never exported, shown as a screenshot or treated as quest evidence.
	var before:Dictionary=demo.world.progress.get("return_ticket_v1",{}).duplicate(true)
	var album:=PhoneAlbum.new(core.world.save_slot)
	var frame:=Image.create_empty(64,36,false,Image.FORMAT_RGB8)
	var ctx:Dictionary=manager.context()
	var scope:={"region_id":ctx.region_id,"timeline_id":str(core.db.generation)}
	for i in 42:
		frame.fill(Color(float(i)/42.,.5,.2))
		assert(album.add(frame,scope,{"visible_actor_ids":["alina"],"clock":"18:40","poi_id":ctx.poi_id},true))
	album=PhoneAlbum.new(core.world.save_slot)
	assert(album.files.size()==40)
	var meta:=album.metadata(album.files[0])
	assert(meta.free_camera and meta.actors.is_empty() and not meta.evidence and meta.region_id=="MOROZOV")
	photo_ref=manager.context().photo.ref
	assert(perform("alina","post") and ("photo."+photo_ref) in manager.life.event("alina","post").participants)
	assert(before==demo.world.progress.get("return_ticket_v1",{}))
	print("ALBUM synthetic pixels cap=",album.files.size()," actors=",meta.actors," evidence=",meta.evidence)

func trade():
	var clock:int=core.db.tick
	core.db.advance(float(posmod(12*1800-clock,43200))/60.)
	var citizen=p.life.citizens
	var pos:Vector3=citizen.sites["north/0/0"].home
	await spawn(pos+Vector3.FORWARD)
	await ticks(12)
	var a=citizen.live.get("north/0/0")
	assert(is_instance_valid(a))
	p.global_position=a.global_position+Vector3.UP+Vector3.FORWARD*1.5
	await ticks(2)
	var ctx:Dictionary=manager.context()
	var model:Dictionary=manager.ui_snapshot(ctx)
	print("SHOP near=",ctx.near," ",model.business," clock=",model.clock)
	assert(model.business.open and "alina" in ctx.near)
	assert(perform("alina","trade"))
	assert(not perform("alina","trade"))
	assert(core.get_projection("balance","shop.MOROZOV").value==1 and core.get_projection("item","gift.bread").value==1)
	await to_flat()
	await echo("pin")
	assert(core.db.anchors.has("gift.bread"))

func road():
	var row:Dictionary=core.network.zones["corridors.axis.00"]
	var point:Vector3=row.point
	var reach=city.country
	reach.resume({"version":1,"x":point.x,"z":point.z,"frame":0,"gt":false,"yaw":0.})
	await ticks(10)
	p.position=point-Geo.SHIFT[reach.frame]+Vector3.UP*1.04+row.along.cross(Vector3.UP)*2.35
	p.velocity=Vector3.ZERO
	await ticks(18)
	core.refresh()
	assert(core.current_region()=="CORRIDORS" and core.live.has(row.id))
	assert(perform("nikita","meet"))
	assert(perform("way","axis00"))
	var obstacle=core.live[row.id]
	aim_at(obstacle.position+Vector3.UP*.98)
	await ticks(4)
	assert(p.aimed_id()==row.id)
	p.damage_aimed()
	await ticks(4)
	var root_id:String=core.last_hit(row.id)
	assert(root_id and core.responders.has(row.id))
	# Inject the second cause through the production pulse, independently
	# of the visual weather, to make the overlap deterministic.
	if not core.db.get_projection("front",row.id):
		assert(core.pulse.weather_hold(core.db,row,"test.front",55).ok)
		assert(demo.world.save_world())
	assert(core.get_projection("regional","MOROZOV").supply_count==2)
	var first:Vector3=core.responders[row.id].position
	await ticks(195)
	assert(first.distance_to(core.responders[row.id].position)>1.)
	core.db.advance(14.)
	var local:Dictionary=manager.life.Neighborhood.report(core,"alina")
	var remote:Dictionary=manager.life.Neighborhood.report(core,"kira")
	assert(local.root_event_id==root_id and remote.root_event_id==root_id and local.hops==1 and remote.hops==2 and local.confidence>remote.confidence)
	var seq:int=core.db.seq
	var state:String=core.Disk.encode(core.db).sha256
	assert(core.inspect(row.id) and state==core.Disk.encode(core.db).sha256)
	core.clear_preview()
	assert(core.restore_id(root_id).ok and core.db.seq==seq)
	assert(core.get_projection("regional","MOROZOV").supply_count==1 and core.get_projection("regional","XINHAI").delay==55)
	assert(not manager.life.rumor("alina") and not core.get_projection("order",row.id))
	assert(core.get_projection("balance","shop.MOROZOV").value==1)
	core.db.advance(56.)
	assert(not core.get_projection("regional","MOROZOV").supply_count)
	print("CHAIN ",root_id," ",local.via," ",remote.via," holds=2->1->0 sale=1 inspect_unchanged")
	assert(city.travel(0))
	await ticks(20)

func drive():
	var reach=city.country
	p.position=Vector3(-1998,1,6033)
	p.rotation.y=PI
	await ticks(35)
	assert(reach.call_car() and p.interact_aimed() and reach.driving())
	var tour=reach.tour
	core.db.advance(float(posmod(2*1800-core.db.tick,43200))/60.)
	await ticks(8)
	hub.open("phone")
	var phone=hub.surface
	assert(phone.items.has("app/messages"))
	phone.choose("app/messages")
	for i in phone.stream.size():
		if phone.entry.id.begins_with("life.alina.call."): break
		phone.choose("next")
	assert(phone.entry.id.begins_with("life.alina.call."))
	assert(phone.items.has("do/answer"))
	phone.choose("do/answer")
	assert(not paused and reach.driving())
	var start:float=tour.metres
	for i in 330:
		p.touch_move=Vector2.UP if i<120 else Vector2.ZERO
		if i%60==0: print("CALL at ",i," distance=",tour.metres-start," region=",core.current_region()," cues=",cues," age=",core.db.tick-manager.session_call.get("tick",core.db.tick))
		await ticks(1)
	p.touch_move=Vector2.ZERO
	assert(not paused and reach.driving())
	assert(tour.metres>start+2)
	assert(cues==["phone.start","phone.reply"])
	print("PHONE_GT distance_m=",tour.metres-start," speaker=",cues," paused=",paused)
	touch.touches[2]="JUMP"
	await ticks(180)
	touch.touches.erase(2)
	assert(tour.leave())
	await ticks(6)
	assert(city.travel(0))
	await ticks(12)

func _run():
	assert(OS.is_debug_build() and "--disposable" in OS.get_cmdline_user_args() and "campaign-" in OS.get_environment("XDG_DATA_HOME"))
	await launch()
	core=demo.causal
	manager=core.get_node("Neighborhood")
	manager.phone_cue.connect(func(_w,_id,stage,_region):cues.append(stage))
	hub=touch.overlay.hub
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(18)
	demo.world.transient=false
	await meet("alina",Vector3.FORWARD*1.55)
	assert(not issues)
	assert(perform("alina","invite"))
	core.db.advance(25.)
	assert(perform("alina","visit"))
	assert(perform("alina","reply"))
	core.db.advance(181.)
	assert(perform("alina","pair"))
	photos()
	await to_flat()
	await echo("mark")
	assert(perform("alina","dinner"))
	core.db.advance(721.)
	assert(perform("alina","home"))
	core.db.advance(721.)
	assert(perform("alina","child"))
	await trade()
	await drive()
	await road()
	await to_flat()
	await echo("macro")
	assert(core.db.generation==2 and not manager.life.event("alina","child"))
	assert(manager.life.event("alina","pair") and not core.get_projection("balance","shop.MOROZOV"))
	assert(core.get_projection("item","gift.bread").value==1)
	assert(demo.world.load_world() and core.db.generation==2)
	var model:Dictionary=manager.ui_snapshot(manager.context())
	assert(model.echo.size()==1 and "рисунок" in model.echo[0].body and not model.house.child_id)
	assert(not manager.context().photo.timeline_id==str(core.db.generation))
	print("W5_CASCADE_PASS anchored=",core.db.anchors.size()," memories=",core.db.archive.size()," after_reload=true")
	quit()

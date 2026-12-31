extends RefCounted
## JSON-safe optional record. Save ownership stays with WorldState and Profiles.
const KEY:="wing_route_v1"
const G=preload("../country/geo.gd")

static func write(row:Dictionary,p:Vector3,v:Vector3,yaw:float,chart:int):
	row.version=1
	row.frame=chart
	row.x=p.x
	row.y=p.y
	row.z=p.z
	row.vx=v.x
	row.vy=v.y
	row.vz=v.z
	row.yaw=yaw

static func valid(row,chart:int)->bool:
	if not row is Dictionary or row.get("version")!=1 or row.get("frame")!=chart:return false
	for k in ["x","y","z","vx","vy","vz","yaw"]:
		if typeof(row.get(k)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(row[k]): return false
	return absf(row.yaw)<=PI+.01 and speed(row).length()<=78.01

static func speed(row:Dictionary)->Vector3:
	return Vector3(row.vx,row.vy,row.vz)

static func atlas(game,row):
	if not valid(row,-1):return
	var p:=Vector3(row.x,row.y,row.z)
	if maxf(absf(p.x),absf(p.z))>game.city.rim.EDGE or p.y>225. or p.y<game.city.rim.ground(p)+.12: return
	var box:=AABB(p-Vector3(.33,0,.33),Vector3(.66,1.7,.66))
	for item in game.city.solids:
		if item[1].visible and not item[1].has_meta("relief") and box.intersects(item[0]): return
	game.hero.position=p
	game.vel=speed(row)
	game.yaw=row.yaw
	game.flying=true
	game.grounded=false
	game.flight.deploy(row.yaw,game.vel,false)
	game.camera_ready=false

static func expedition(player,row):
	var scene=player.get_parent()
	var d=scene.districts
	var reach=d.country
	var book:Dictionary=player.world.progress
	var frame:int=reach.frame
	if not valid(row,frame) or player.world.transient or player.world.incompatible_slot:return
	if player.driver or player.passenger or reach.driving() or reach.rail.riding or d.bus.riding:return
	if book.has("passenger_v4") or book.has(reach.rail.KEY): return
	var road=book.get("open_road_v1")
	if road is Dictionary and road.get("gt")==true:return
	var p:=Vector3(row.x,row.y,row.z)
	var q:=G.xz(p)
	if not G.WORLD.grow(-9.).has_point(q) or q.x>6890. or p.y<=G.SEA+.91 or p.y>547.:return
	if frame>0 and (G.margin(q,frame)>356. or not reach.allowed(frame)):return
	if G.inside(q)>=0 and G.inside(q)!=frame:return
	if not d.active and (G.inside(q)!=0 or scene.mission.completed):return
	var local:Vector3=p-G.SHIFT[frame]
	if G.inside(q)<0:
		G.prepare()
		if p.y<G.surface(q)+.91:return
		for i in range(1,4):
			if G.margin(q,i)<6. and not reach.allowed(i):return
		reach.load_around(p,speed(row))
	else:
		if local.y<.91:return
		d.stream(local)
	var probe:=PhysicsShapeQueryParameters3D.new()
	probe.shape=player.body_shape.shape
	probe.transform=Transform3D(Basis.IDENTITY,local)
	probe.collision_mask=player.collision_mask
	if not player.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty():return
	if scene.transit.opened or not player.is_physics_processing():return
	player.flight.begin(player,row.yaw,speed(row),false)
	player.position=local
	player.rotation=Vector3(0,row.yaw,0)
	player.velocity=speed(row)
	player.flight.last_address=p
	player.flight.agl=player.flight.height(player)

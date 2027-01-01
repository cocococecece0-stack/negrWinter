extends RefCounted
## Optional resume hints, not checkpoints. Never restore a transform until the
## existing arena or street collision owner can support the player there.
const Geo=preload("../../country/geo.gd")
const KEY="footing_v7"
const OTHER_SEATS=["interior_visit_v1","passenger_v4","regional_train_v1","open_road_v1","wing_route_v1"]

static func encode(point:Vector3,yaw:float,pitch:float,chart:int,region:int)->Dictionary:
	return {"version":1,"frame":chart,"region":region,"x":point.x,"y":point.y,"z":point.z,
		"yaw":wrapf(yaw,-PI,PI),"pitch":clampf(pitch,-1.4,1.4)}

static func point(row,chart:int)->Vector3:
	if not row is Dictionary or row.get("version")!=1 or row.get("frame")!=chart: return Vector3.INF
	for key in ["x","y","z","yaw","pitch","region"]:
		if typeof(row.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(row[key]): return Vector3.INF
	if absf(row.yaw)>PI+.001 or absf(row.pitch)>1.401 or row.region!=floor(row.region): return Vector3.INF
	var pos:=Vector3(row.x,row.y,row.z)
	if not pos.is_finite(): return Vector3.INF
	if chart==-1: return pos if row.region==-1 else Vector3.INF
	if chart<0 or chart>=Geo.SHIFT.size() or row.region<0 or row.region>10 or Geo.chart(int(row.region))!=chart: return Vector3.INF
	if Geo.inside(Geo.xz(pos))!=chart or not Geo.WORLD.has_point(Geo.xz(pos)): return Vector3.INF
	if pos.y<Geo.SEA or pos.y>547.: return Vector3.INF
	return pos-Geo.SHIFT[chart]

static func capture_arena(game,cfg:ConfigFile):
	if cfg.has_section_key("run",KEY): cfg.erase_section_key("run",KEY)
	if not game.grounded or game.flying or game.car.occupied or game.car.swinging or game.wallwalk.active or game.anchor!=null: return
	var at:Vector3=game.hero.position
	if at.is_finite(): cfg.set_value("run",KEY,encode(at,game.yaw,game.pitch,-1,-1))

static func resume_arena(game):
	if game.car.occupied or game.flying or game.smoke or game.args.has("--mesh-inventory"): return
	var row=game.profile.get_value("run",KEY,{})
	var pos:=point(row,-1)
	var rim=game.city.rim
	if not pos.is_finite() or maxf(absf(pos.x),absf(pos.z))>rim.EDGE-1. or pos.y<-.1 or pos.y>225.: return
	var feet:float=rim.ground(pos)
	var volume:=AABB(pos+Vector3(-.34,.04,-.34),Vector3(.68,1.66,.68))
	for part in game.city.solids:
		if not part[1].visible or part[1].has_meta("relief"): continue
		var bounds:AABB=part[0]
		if volume.intersects(bounds): return
		if bounds.has_point(pos-Vector3.UP*.03): feet=maxf(feet,bounds.end.y)
	if absf(pos.y-feet)>.08: return
	pos.y=feet
	game.hero.position=pos
	game.yaw=row.yaw
	game.pitch=row.pitch
	game.vel=Vector3.ZERO
	game.grounded=true
	game.camera_ready=false
	rim.last_safe=pos

static func dedicated(book:Dictionary)->bool:
	for key in OTHER_SEATS:
		if book.has(key): return true
	return false

static func capture_street(scene):
	var city=scene.districts
	var world=scene.world
	var reach=city.country
	var p=scene.player
	if reach.crossing or scene.transit.opened: return
	world.extra_fields.erase(KEY)
	if dedicated(world.progress) or reach.outside or p.driver or p.passenger or p.flight.enabled or p.seat_owner or city.bus.riding: return
	if not p.is_on_floor() or p.crouched or not p.is_physics_processing(): return
	var region:int=city.district if city.active else 0
	var saved:=encode(reach.current(),p.rotation.y,p.camera.rotation.x,reach.frame,region)
	if point(saved,reach.frame).is_finite(): world.extra_fields[KEY]=saved

static func resume_street(scene,row)->bool:
	var city=scene.districts
	var p=scene.player
	var reach=city.country
	if dedicated(scene.world.progress) or reach.crossing or reach.outside or scene.transit.opened: return false
	if not p.is_physics_processing() or p.flight.enabled or p.passenger or p.driver or p.seat_owner: return false
	var pos:=point(row,reach.frame)
	if not pos.is_finite() or (city.active and city.region(pos)!=int(row.region)): return false
	if not city.active and (scene.mission.completed or pos.distance_to(p.position)>110.): return false
	# Resolve in the already authorised chart. Refuse gaps, low ceilings and
	# moved doors. Only solid floors, never a transient rigid prop or vehicle.
	city.stream(pos)
	var space:PhysicsDirectSpaceState3D=p.get_world_3d().direct_space_state
	var ray:=PhysicsRayQueryParameters3D.create(pos,pos-Vector3.UP*1.12,p.collision_mask,[p.get_rid()])
	var hit:=space.intersect_ray(ray)
	var valid:bool=not hit.is_empty() and hit.collider is StaticBody3D and hit.normal.y>=cos(p.floor_max_angle)
	if valid:
		var floor_point:Vector3=hit.position
		valid=absf(floor_point.y+.9-pos.y)<.18
		pos.y=floor_point.y+.92
		var probe:=PhysicsShapeQueryParameters3D.new()
		probe.shape=p.body_shape.shape
		probe.collision_mask=p.collision_mask
		probe.exclude=[p.get_rid()]
		probe.transform=Transform3D(Basis.IDENTITY,pos)
		valid=valid and space.intersect_shape(probe,1).is_empty()
	if not valid:
		city.stream(p.position)
		return false
	p.position=pos
	p.velocity=Vector3.ZERO
	p.rotation=Vector3(0,row.yaw,0)
	p.camera.rotation.x=row.pitch
	reach.last_ground=reach.current()
	return true

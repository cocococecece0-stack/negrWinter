extends RefCounted
## Only query at camera scale. The storm can still be heard outside a portico.
var ray := PhysicsRayQueryParameters3D.new()
var blocked := false
var inside := false
var roof := AABB()
var last := Vector3.INF
var timeout := 0.
var edge := Vector3.INF
var grid := Vector2i(-999,-999)
var walks := PackedVector4Array()
var stop := Vector4.ZERO
var boat := Vector3.INF
var train := Vector3.INF
var coach := Vector3.INF
var cabin := false
var closed := false

static func inside_box(p: Vector3, at: Vector3, extents: Vector3) -> bool:
	var delta := (p-at).abs()
	return delta.x<extents.x and delta.z<extents.z and delta.y<extents.y

static func hall(p: Vector3) -> bool:
	var x := absf(p.x)
	if x<1.55 and p.z>-6.45 and p.z<-1.95 and p.y<2.78: return true
	if x<2.35 and p.z>1.45 and p.z<7.9 and p.y<13.25: return true
	if absf(x-15.)<4. and (absf(p.z+4.)<3.5 or absf(p.z-5.)<3.5) and p.y<6.: return true
	if x>15987. and x<16213. and p.y<8.:
		return absf(wrapf(x,-50.,50.))<11.7 and absf(p.z-89.)<9.3
	return false

# Awnings, booths and garden roofs without a physics owner.
static func awning(p: Vector3) -> bool:
	if p.x>15970. and p.x<16230.:
		var across := absf(wrapf(p.x,-50.,50.))
		return p.y<4.1 and absf(across-19.)<2.53 and absf(p.z-86.)<11.18 and absf(wrapf(p.z-78.,-4.,4.))<3.2
	if absf(p.x-12000.)<800.:
		var q := p-Vector3.RIGHT*12000.
		if inside_box(q,Vector3(-20,0,-300),Vector3(7.06,5.12,7.305)): return true
		if absf(q.x+20.)<13.55 and absf(absf(q.z-300.)-7.)<3.295 and q.y<6.86: return true
		if absf(q.x-8.)<5.5 and minf(absf(q.z-32.),absf(absf(q.z)-300.))<6.6 and q.y<12.: return true
		var local := wrapf(q.x,-50.,50.)
		# The same dimensions as the streak shader. Sheltered platforms
		# are open-air. Only the passenger saloon attenuates like a room.
		if q.y<5.95 and absf(absf(local)-26.)<13. and absf(q.z)>23. and absf(q.z)<45.: return true
		if q.y<5.1 and absf(local)<5.6 and absf(absf(q.z)-18.)<2.5: return true
		if q.y<3.34 and absf(local-26.)<2.92 and absf(absf(q.z)-11.93)<1.46 and q.x>-150. and q.x<250.: return true
		if q.y<3.94 and absf(absf(q.x+20.)-12.)<3.01 and absf(absf(q.z+300.)-7.)<2.45: return true
		if absf(q.z)<28.:
			var bank := 1. if roundi(q.x/100.)%2==0 else -1.
			if absf(q.z-20.*bank)<2.16 and absf(wrapf(q.x,-50.,50.)+19.9)<4.3 and q.y<6.7: return true
	return false

static func under(p: Vector3, rect: Vector4) -> bool:
	return absf(p.x-rect.x)<rect.z and absf(p.z-rect.y)<rect.w

func dry(p: Vector3) -> bool:
	if hall(p) or awning(p): return true
	if p.x>6500. and p.x<10000.:
		if p.y<11.62 and p.y>8.35 and absf(p.x-coach.x)<1.92 and absf(p.z-coach.z)<5.: return true
		if p.y<11.85 and absf(p.x-7986.75)<1.28 and absf(p.z-26.)<9.9: return true
		if p.y<3.51 and absf(p.x-7989.)<3.25 and absf(p.z-26.)<3.25: return true
		if p.y<3.11 and under(p,stop): return true
		if p.y<8.14 and absf(p.x-7990.)<2.01 and absf(p.z)<230.: return true
		if p.y<5.:
			for rect in walks:
				if under(p,rect): return true
	if p.y<2.84 and absf(p.x-boat.x)<2.19 and absf(p.z-boat.z)<2.07: return true
	return p.y<11.05 and absf(p.x-train.x)<1.62 and absf(p.z-train.z)<5.

func sample(scene, p: Vector3, dt: float):
	# Moving roofs must update even when the observer is standing still.
	var city = scene.districts
	var riding := false
	if city.aurelia:
		var at: Vector3 = city.chapter.exchange.interior.global_position
		if coach!=at:
			coach = at
			city.chapter.rain_material.set_shader_parameter("coach",Vector4(at.x,at.z,1.92,5.))
		riding = inside_box(p,coach,Vector3(1.92,1.52,5.))
	else: coach = Vector3.INF
	var was_boat := inside_box(p,boat,Vector3(2.19,3.,2.07))
	boat = Vector3.INF
	train = Vector3.INF
	if city.xinhai:
		var port = city.canal.port(city)
		if port: boat = port.boat.global_position
		train = city.line.car.global_position
		riding = inside_box(p,train+Vector3.UP*1.51,Vector3(1.62,1.54,5.))
	var rooms = scene.player.interior_world
	var room: bool = rooms and rooms.inside and rooms.zone!="xinhai/tea" and rooms.active and not rooms.active.counter and rooms.last_eye.distance_squared_to(p)<2.25
	timeout -= dt
	if last.distance_squared_to(p)<.013 and timeout>0. and cabin==riding and closed==room and was_boat==inside_box(p,boat,Vector3(2.19,3.,2.07)): return
	timeout = .135
	last = p
	cabin = riding
	closed = room
	inside = cabin or closed or hall(p)
	if city.aurelia:
		var chapter = city.chapter
		# Reuse the 10 m cache even after a shower while paving drains.
		chapter._update_roofs(p)
		if grid!=chapter.rain_grid:
			grid = chapter.rain_grid
			walks = chapter.roofs
			stop = chapter.rain_material.get_shader_parameter("shelter")
			city.basic.set_shader_parameter("covered_walks",walks)
			city.basic.set_shader_parameter("stop_roof",stop)
		var tile = scene.districts.tiles.get(scene.districts.center)
		if tile and tile.has_meta("openings"):
			for opening: AABB in tile.get_meta("openings"):
				if opening.has_point(p): inside = true
	else:
		grid = Vector2i(-999,-999)
	blocked = inside or dry(p)
	roof = AABB()
	edge = Vector3.INF
	if cabin: return
	# Lip of the existing pavilion and the low hem of each market sail.
	# Snap outlets to fixed stations on the authored edge.
	if city.aurelia and absf(p.x-stop.x)<4. and absf(p.z-stop.y)<3.25 and p.y<3.1:
		edge = Vector3(stop.x-1.18,3.09,stop.y+2.86)
	elif city.aurelia and p.y<5.:
		var nearest := 5.
		for r in walks:
			if r.z<=0.: continue
			var q := Vector2(p.x-r.x,p.z-r.y)
			var d := q.abs()-Vector2(r.z,r.w)
			if maxf(d.x,d.y)>2.5 or absf(maxf(d.x,d.y))>=nearest: continue
			nearest = absf(maxf(d.x,d.y))
			var lip := Vector2(clampf(snappedf(q.x,2.),-r.z,r.z),clampf(snappedf(q.y,2.),-r.w,r.w))
			if d.x>d.y: lip.x = (r.z+.13)*(-1. if q.x<0. else 1.)
			else: lip.y = (r.w+.13)*(-1. if q.y<0. else 1.)
			edge = Vector3(r.x+lip.x,5.,r.y+lip.y)
	elif absf(p.x-11980.)<10. and absf(p.z+300.)<8. and p.y<5.3:
		var side := 1. if p.x>=11980. else -1.
		edge = Vector3(11980.+side*7.34,5.29,clampf(snappedf(p.z,2.),-304.,-296.))
	elif p.x>15970. and p.x<16230. and absf(p.z-86.)<11.2:
		var delta := wrapf(p.x,-50.,50.)
		if absf(absf(delta)-16.3)<5.75:
			var z := 78.+snappedf(p.z-78.,8.)
			edge = Vector3(p.x-delta+signf(delta)*16.29,3.32,z+1.6)
	ray.from = p
	ray.to = p+Vector3.UP*19.
	var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty(): return
	var body := hit.collider as CollisionObject3D
	if not body: return
	var index := body.shape_find_owner(hit.shape)
	var part := body.shape_owner_get_owner(index) as CollisionShape3D
	if not part or not part.shape is BoxShape3D:
		blocked = true
		return
	var size: Vector3 = part.shape.size
	roof = part.global_transform*AABB(-size*.5,size)
	if minf(roof.size.x,roof.size.z)<.29: return
	blocked = true
	if roof.size.y>1. or roof.size.x>30. or roof.size.z>30.: return
	var a := roof.position
	var b := roof.end
	var side := -.12 if p.x<roof.get_center().x else .12
	edge = Vector3((a.x if side<0. else b.x)+side,a.y,clampf(snappedf(p.z,1.6),a.z,b.z))

# A shoulder camera may be outside the lip of a shelter while the player's
# boots are under it. Only check the extra ray on a real, separated footfall.
func covers_step(scene, foot: Vector3) -> bool:
	var chest := foot+Vector3.UP*1.15
	if dry(chest) or cabin: return true
	var room = scene.player.interior_world
	if room and room.inside and room.active and not room.active.counter: return true
	if Vector2(chest.x-last.x,chest.z-last.z).length_squared()<.16: return blocked
	ray.from = chest
	ray.to = chest+Vector3.UP*19.
	return not scene.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

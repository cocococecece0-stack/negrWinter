extends RefCounted
## Only query at camera scale. The storm can still be heard outside a portico.
var ray := PhysicsRayQueryParameters3D.new()
var blocked := false
var inside := false
var roof := AABB()
var last := Vector3.INF
var timeout := 0.
var edge := Vector3.INF

static func inside_box(p: Vector3, at: Vector3, extents: Vector3) -> bool:
	var delta := (p-at).abs()
	return delta.x<extents.x and delta.z<extents.z and delta.y<extents.y

static func hall(p: Vector3) -> bool:
	var x := absf(p.x)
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
		if absf(q.z)<28.:
			var bank := 1. if roundi(q.x/100.)%2==0 else -1.
			if absf(q.z-20.*bank)<2.16 and absf(wrapf(q.x,-50.,50.)+19.9)<4.3 and q.y<6.7: return true
	return false

func sample(scene, p: Vector3, dt: float):
	timeout -= dt
	if last.distance_squared_to(p)<.013 and timeout>0.: return
	timeout = .135
	last = p
	inside = hall(p)
	if scene.districts.aurelia:
		var tile = scene.districts.tiles.get(scene.districts.center)
		if tile and tile.has_meta("openings"):
			for room: AABB in tile.get_meta("openings"):
				if room.has_point(p): inside = true
	blocked = inside or awning(p)
	roof = AABB()
	edge = Vector3.INF
	# Lip of the existing pavilion and the low hem of each market sail.
	# Snap outlets to fixed stations on the authored edge.
	if absf(p.x-11980.)<10. and absf(p.z+300.)<8. and p.y<5.3:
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
	edge = Vector3((a.x if side<0. else b.x)+side,a.y,clampf(p.z,a.z,b.z))

extends "res://native/environment/prints.gd"
## Keep the stock pressure shader, snow history and 32-slot ring. Its R8
## lookup can only point to ONE contact per texel. Assign the nearest tread
## in its own basis, not the most recent axis-aligned bounding rectangle.
const Edges=preload("edges.gd")
var player:CharacterBody3D
var weights:=PackedFloat32Array()
var joined:=0

# Pure marker adapter. The caller supplies the ground hit, preferred bearing
# and clearance of the base, not the height of the centre of an icon.
static func mount(point:Vector3,normal:Vector3,heading:Vector3,clearance:=.008) -> Transform3D:
	var up:=normal.normalized()
	var tangent:=heading.slide(up)
	if tangent.length_squared()<.0001: tangent=Vector3.RIGHT.slide(up)
	return Transform3D(Basis.looking_at(tangent.normalized(),up),point+up*clearance)

static func support(space:PhysicsDirectSpaceState3D,p:Vector3,skip:Array[RID]=[]) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.33,p-Vector3.UP*.49,1,skip)
	var hit:=space.intersect_ray(query)
	if hit.is_empty() or hit.normal.y<.84: return {}
	return hit

func safe_sole(p:Vector2,d:Vector2)->bool:
	var skip:Array[RID]=[player.get_rid()]
	# A contact restored from a snapshot or laid by another actor has
	# its own ground. Never project it from the courier's current floor.
	var point:=player.global_position
	var direct:=player.is_on_floor() and p.distance_squared_to(Vector2(point.x,point.z))<1.
	var floor_y:=point.y-.9 if direct else 0.
	var centre:=Vector3(p.x,floor_y,p.y)
	var space:=player.get_world_3d().direct_space_state
	var hit:=support(space,centre,skip)
	if hit.is_empty() or absf(hit.position.y-floor_y)>(.06 if direct else .24): return false
	for tip in [d*.157,-d*.157,d.orthogonal()*.078,-d.orthogonal()*.078]:
		var side:=support(space,centre+Vector3(tip.x,0,tip.y),skip)
		if side.is_empty() or absf((side.position-hit.position).dot(hit.normal))>.033: return false
	for key in ["north","mill"]:
		for r in Edges.RUNS[key]:
			if absf(p.x-r[0])>.261: continue
			var j:=roundi((p.y-r[1])*cos(r[3])/3.)
			if j>=0 and j<r[2] and j not in r[4]: return false
	return true

func contact(p:Vector2,heading:Vector2,strength:float,tyre:=false,side:=1.,boot:=0):
	if not p.is_finite() or not heading.is_finite() or heading.length_squared()<.001: return
	var axis:=heading.normalized()
	if not tyre and player and not safe_sole(p,axis): return
	if tyre:
		# Match each side independently. Never bridge a lane change,
		# pivot, teleport or a wheel on the other side of the axle.
		for j in mini(last,8):
			var old:=stamp[posmod(next-j-1,MAX)]
			if old.w>=0. or absf(angle_difference(old.z,axis.angle()))>.24: continue
			var start:=Vector2(old.x,old.y)
			var diff:=p-start
			if absf(diff.cross(axis))>.088 or diff.length()>1.32: continue
			if diff.length()<.215: return
			var steps:=ceili(diff.length()/.332)
			for s in range(1,steps):
				super.contact(start.lerp(p,float(s)/steps),axis,strength,true,side,boot)
				joined+=1
			break
	super.contact(p,axis,strength,tyre,side,boot)

func raster(eye:Vector2):
	if not origin.is_finite() or (eye-origin-Vector2.ONE*SPAN).length_squared()>2.25:
		origin=eye.snapped(Vector2.ONE*GRID)-Vector2.ONE*SPAN
		dirty=true
	if not dirty: return
	weights.resize(SIDE*SIDE)
	weights.fill(INF)
	field.fill(Color.BLACK)
	for j in last:
		var i:=posmod(next-last+j,MAX)
		if depths[i]<=0.: continue
		var s:=stamp[i]
		var p:=(Vector2(s.x,s.y)-origin)/GRID
		var along:=Vector2.from_angle(s.z)
		var tyre:=s.w<0.
		var a:=.255 if tyre else .198
		var b:=.191 if tyre else .101
		var r:=3 if tyre else 2
		for y in range(maxi(0,floori(p.y)-r),mini(SIDE,floori(p.y)+r+1)):
			for x in range(maxi(0,floori(p.x)-r),mini(SIDE,floori(p.x)+r+1)):
				var diff:=(Vector2(x+.5,y+.5)-p)*GRID
				var score:=maxf(absf(diff.dot(along))/(a+.082),absf(diff.cross(along))/(b+.082))
				if score>1. or score>weights[y*SIDE+x]: continue
				weights[y*SIDE+x]=score
				field.set_pixel(x,y,Color((i+1.)/255.,0,0))
	texture.update(field)
	uploads+=1
	dirty=false

func settle(air,dt:float):
	super.settle(air,dt)
	if last==MAX:
		for i in 5:
			var slot:=(next+i)%MAX
			if stamp[slot].w<0.: stamp[slot].w*=smoothstep(0.,5.,i+.5)

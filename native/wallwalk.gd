extends RefCounted
## Arcade traversal on a visible vertical building face. No combat behavior.
var active := false
var normal := Vector3.ZERO
var bounds := AABB()
var owner: Node3D


func reset():
	active = false
	owner = null
	normal = Vector3.ZERO


func candidate(world, p: Vector3) -> Dictionary:
	var best := 1.48
	var found: Dictionary = {}
	for entry in world.solids:
		if not is_instance_valid(entry[1]) or not entry[1].visible or entry[1].has_meta("relief"):
			continue
		var b: AABB = entry[0]
		if b.size.y < 5.0 or p.y < b.position.y-.25 or p.y > b.end.y+.2:
			continue
		var dx := maxf(b.position.x-p.x,p.x-b.end.x)
		var dz := maxf(b.position.z-p.z,p.z-b.end.z)
		if dx > 1.48 or dz > 1.48:
			continue
		var n := Vector3.ZERO
		var distance := 100.0
		if p.z > b.position.z+.10 and p.z < b.end.z-.10:
			if p.x <= b.position.x:
				distance=b.position.x-p.x
				n=Vector3.LEFT
			elif p.x >= b.end.x:
				distance=p.x-b.end.x
				n=Vector3.RIGHT
		if p.x > b.position.x+.10 and p.x < b.end.x-.10:
			if p.z <= b.position.z and b.position.z-p.z < distance:
				distance=b.position.z-p.z
				n=Vector3.FORWARD
			elif p.z >= b.end.z and p.z-b.end.z<distance:
				distance=p.z-b.end.z
				n=Vector3.BACK
		if n != Vector3.ZERO and distance<best:
			best=distance
			found={"bounds":b,"normal":n,"owner":entry[1]}
	return found


func align(p: Vector3) -> Vector3:
	if normal.x<0:
		p.x=bounds.position.x-.39
	elif normal.x>0:
		p.x=bounds.end.x+.39
	elif normal.z<0:
		p.z=bounds.position.z-.39
	else:
		p.z=bounds.end.z+.39
	return p


func attach(world,p: Vector3) -> bool:
	var hit=candidate(world,p)
	if hit.is_empty():
		return false
	bounds=hit.bounds
	normal=hit.normal
	owner=hit.owner
	active=true
	return true


func step(p: Vector3, input: Vector3, dt: float) -> Dictionary:
	if not active or not is_instance_valid(owner) or not owner.visible:
		reset()
		return {"position":p,"done":true}
	var tangent:=normal.cross(Vector3.UP)
	var move:=tangent*input.x*4.3+Vector3.UP*(-input.z)*5.7
	var next:=align(p+move*dt)
	if absf(normal.x)>.5:
		next.z=clampf(next.z,bounds.position.z+.28,bounds.end.z-.28)
	else:
		next.x=clampf(next.x,bounds.position.x+.28,bounds.end.x-.28)
	if next.y>=bounds.end.y-.04 and input.z<0.0:
		next.y=bounds.end.y+.07
		next-=normal*.96
		reset()
		return {"position":next,"done":true}
	if next.y<=bounds.position.y+.03 and input.z>0.0:
		next.y=bounds.position.y
		reset()
		return {"position":next,"done":true}
	next.y=clampf(next.y,bounds.position.y,bounds.end.y-.04)
	return {"position":next,"done":false}

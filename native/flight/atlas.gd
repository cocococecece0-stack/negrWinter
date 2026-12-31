extends RefCounted
## Atlas is a compact AABB scene. Sweep the whole displacement, including
## the courier's radius and head, before the existing rim and slide solver.
static func sweep(game,from:Vector3,to:Vector3)->Vector3:
	var limit:=from.distance_to(to)
	if limit<.001: return to
	var direction:=(to-from)/limit
	var stop:=Vector3.ZERO
	for entry in game.city.solids:
		var b:AABB=entry[0]
		if b.end.y<minf(from.y,to.y) or b.position.y>maxf(from.y,to.y)+1.7: continue
		if b.end.x<minf(from.x,to.x)-.33 or b.position.x>maxf(from.x,to.x)+.33: continue
		if not entry[1].visible or entry[1].has_meta("relief"): continue
		b=AABB(b.position-Vector3(.33,1.7,.33),b.size+Vector3(.66,1.7,.66))
		if b.has_point(from): continue
		var hit=b.intersects_segment(from,to)
		if hit==null: continue
		var d:=from.distance_to(hit)
		if d>=limit: continue
		var axis:=0
		var gap:=INF
		for i in 3:
			var next:=minf(absf(hit[i]-b.position[i]),absf(hit[i]-b.end[i]))
			if next<gap and absf(direction[i])>.00001:
				axis=i
				gap=next
		stop=Vector3.ZERO
		stop[axis]=-signf(direction[axis])
		limit=d
	if stop==Vector3.ZERO: return to
	game.vel=game.vel.slide(stop)
	game.grounded=stop.y>.5
	return from+direction*maxf(0.,limit-(0. if game.grounded else .006))

static func height(game) -> float:
	var p:Vector3=game.hero.position
	var floor_y:float=game.city.rim.ground(p)
	for entry in game.city.solids:
		var b:AABB=entry[0]
		if b.end.y>p.y+.015 or b.end.y<=floor_y: continue
		if absf(p.x-b.get_center().x)>b.size.x*.5 or absf(p.z-b.get_center().z)>b.size.z*.5: continue
		if entry[1].visible and not entry[1].has_meta("relief"): floor_y=b.end.y
	return maxf(0.,p.y-floor_y)

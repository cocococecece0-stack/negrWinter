extends RefCounted
## One existing walker follows the public entrance nearest the player.
## Local XZ relative to the venue. Separate approach and return lanes
## keep the centre of the doors and the kiosk accessible to the player.
const SLOT := 11
const LOOK := 5
const PATH := [
	Vector2(17,-18.5), Vector2(1,-18.5), Vector2(-.78,-16.8),
	Vector2(-.78,-4.8), Vector2(-1.85,-3.15), Vector2(-1.85,.5),
	Vector2(-1.85,-3.15), Vector2(.78,-4.8), Vector2(.78,-16.8),
	Vector2(2,-19.1), Vector2(17,-19.1)]
var origin := Vector2.ZERO
var threshold := -8.
var aperture := 0.
var district := 0

# At Copper the sideboard sits just beyond the moving panels. Keep the
# existing door tracks; clear the cabinet before turning to the counter.
# Maintain segment numbers for saved route progress and reverse playback.
func _waypoint(i:int)->Vector2:
	if district==1:
		if i==4: return Vector2(-.22,-2.16)
		if i==6: return Vector2(.62,-2.16)
	return PATH[i]

func point(progress: float) -> Vector2:
	var k := floori(progress)
	var a: Vector2 = _waypoint(k)
	return a.lerp(_waypoint((k+1)%PATH.size()),progress-k)

func needs_door(progress: float) -> bool:
	var p := point(progress)
	return absf(p.x)<2. and absf(p.y-threshold)<3.6

# x = segment + fraction, y = speed, z = stride distance, w = dwell time.
# Reuse the traffic history ring, including yaw, for exact reverse playback.
func step(flow, dt: float, player: Vector3, wet: bool):
	var s: Vector4 = flow.state[SLOT]
	var p := point(s.x)
	var k := floori(s.x)
	var next := (k+1)%PATH.size()
	var dest: Vector2 = _waypoint(next)
	var dir := p.direction_to(dest)
	var look := dir
	if s.w>0.:
		if k==LOOK: look = p.direction_to(Vector2(0,2.5))
		s.w = maxf(0.,s.w-dt)
		s.y = 0.
	else:
		var speed := 1.85 if wet and p.y<threshold-2. else 1.42
		var gap := p.distance_to(dest)
		if next==LOOK or next==0: speed = minf(speed,sqrt(4.*gap))
		var clearance := 5.
		if player.y<2.6:
			var rel := Vector2(player.x,player.z)-origin-p
			if absf(rel.cross(dir))<.74 and rel.dot(dir)>0.:
				clearance = minf(clearance,maxf(0.,rel.dot(dir)-.88))
		# Wait on either side until both glass panels have cleared the lane.
		if aperture<.89 and (threshold-p.y)*dir.y>0. and absf(p.x)<1.:
			clearance = minf(clearance,maxf(0.,absf(threshold-p.y)-1.1))
		speed = minf(speed,sqrt(5.*clearance))
		s.y = move_toward(s.y,speed,dt*2.5)
		var d := minf(clearance,s.y*dt)
		if d>=clearance: s.y = 0.
		if d>=gap-.0001:
			s.x = next
			s.z += gap
			if next==LOOK or next==0:
				s.w = (4.+district) if next==LOOK else 1.4
				s.y = 0.
		else:
			var start: Vector2 = _waypoint(k)
			s.x = minf(k+.99999,s.x+d/start.distance_to(dest))
			s.z += d
	flow.turns[SLOT] = rotate_toward(flow.turns[SLOT],atan2(-look.x,-look.y),dt*4.5)
	flow.state[SLOT] = s

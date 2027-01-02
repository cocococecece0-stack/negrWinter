extends "controller.gd"
## Expedition owns one upright collision capsule. Never rotate it into the ground.
const Geo=preload("../country/geo.gd")
const Chase=preload("../chase.gd")
var chase:=Chase.new()
var altitude_ray:=PhysicsRayQueryParameters3D.new()
var last_address:=Vector3.INF
var dash_wait:=0.
var air_time:=0.
var support:=false
var approach:=Vector3.INF
var scan_wait:=0.
const LEDGES:=[3.,7.,13.,22.,35.,54.]
var ledge_band:=0
var ledge_chart:=-1
var ledge_ray:=PhysicsRayQueryParameters3D.new()
var ledge_body:=PhysicsShapeQueryParameters3D.new()
var diversions:=0
var obstacle:=0.
var last_pitch:=0.
const AirSlot=preload("continuation.gd")
var first_tick:=true
var slot:={}

func _init():
	ledge_ray.collision_mask=1
	altitude_ray.collision_mask=1
	altitude_ray.hit_from_inside=false

func height(p:CharacterBody3D) -> float:
	altitude_ray.from=p.global_position
	altitude_ray.to=p.global_position-Vector3.UP*1300.
	var floor_hit:=p.get_world_3d().direct_space_state.intersect_ray(altitude_ray)
	support=not floor_hit.is_empty()
	surface_known=support
	if support:
		normal=floor_hit.normal
		support=normal.y>=cos(p.floor_max_angle) and _above_void(p,floor_hit.position)
		return maxf(0.,p.global_position.y-floor_hit.position.y-.9)
	normal=Vector3.UP
	var c=p.get_parent().districts.country
	if c.outside:
		# Conservative terrain/water estimate between collision cells. Never
		# treat a sampled terrain height as a body contact.
		var at:Vector3=c.current()
		var floor_y:=maxf(Geo.SEA,Geo.floor_at(Geo.xz(at))) if Geo.data else Geo.SEA
		return maxf(0.,at.y-.9-floor_y)
	return maxf(0.,p.position.y-.81)

func toggle(p):
	if enabled:
		stop(p,false)
		chase.cancel_auto()
		return
	var scene=p.get_parent()
	var d=scene.districts
	if not p.world or not p.is_physics_processing() or p.driver or p.passenger or d.bus.riding or d.country.rail.riding or scene.transit.opened: return
	if p.crouched and not p.posture(false): return
	if p.is_on_floor() and p.test_move(p.global_transform,Vector3.UP*1.15): return
	agl=height(p)
	begin(p,p.rotation.y,p.velocity,p.is_on_floor() or agl<.3)

func begin(p,yaw:float,v:Vector3,on_ground:bool):
	deploy(yaw,v,on_ground)
	air_time=0.
	approach=Vector3.INF
	scan_wait=0.
	ledge_band=0
	ledge_chart=p.get_parent().districts.country.frame
	obstacle=0.
	last_address=p.get_parent().districts.country.current()
	last_pitch=p.camera.rotation.x
	p.touch_jump=false
	p.viewmodel.visible=false
	if p.presentation(): p.presentation().cancel_touch()

func stop(p,landed:bool):
	# A held air role has no meaning on foot or after a new deployment.
	# Leave stick/look, menu presses and other independent fingers alone.
	var pad=p.get_parent().get_node_or_null("TouchControls")
	if pad:
		for finger in pad.touches.keys():
			if pad.touches[finger] in ["RISE","DIVE","POWER","LAND","RUSH"]:
				pad.touches.erase(finger)
	ledge_band=0
	approach=Vector3.INF
	fold(landed)
	p.world.progress.erase(AirSlot.KEY)
	chase.reset()
	last_address=Vector3.INF
	p.camera.rotation.x=last_pitch
	if p.presentation() and not p.presentation().borrowed:
		p.presentation().safety.reset()
		if not p.shoulder.enabled: p.camera.make_current()
	p.viewmodel.visible=not p.shoulder or not p.shoulder.enabled

func pulse():
	if enabled and dash_wait<=0.:
		dash()
		dash_wait=1.4

func physics(p,dt:float)->bool:
	dash_wait=maxf(0.,dash_wait-dt)
	var scene=p.get_parent()
	if not p.world or not scene.districts: return false
	var country=scene.districts.country
	if first_tick:
		first_tick=false
		if not enabled and p.world.progress.has(AirSlot.KEY):
			AirSlot.expedition(p,p.world.progress[AirSlot.KEY])
			if not enabled:p.world.progress.erase(AirSlot.KEY)
	if not enabled:
		if phase=="freefall" and p.is_on_floor(): phase="folded"
		var falling:bool=not p.is_on_floor() and p.velocity.y< -6.
		var clearance:=height(p) if falling else 0.
		# A deliberate fold is honoured above solid ground. Over a streaming
		# gap or open water keep enough travel for the wings to take the load.
		var rescue:=falling and phase=="freefall" and not support and clearance<maxf(7.,-p.velocity.y*.32)
		if not rescue and not chase.should_unfold(dt,p.is_on_floor(),false,false,p.velocity.y,clearance): return false
		toggle(p)
		if not enabled: return false
	# A chart crossing is a translation, a deliberate map trip ends the flight.
	var address:Vector3=country.current()
	if last_address.is_finite() and last_address.distance_squared_to(address)>100.:
		stop(p,p.is_on_floor())
		return false
	var stick:Vector2=p.touch_move+Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var climb:=Input.is_key_pressed(KEY_SPACE)
	var dive:=Input.is_key_pressed(KEY_CTRL)
	var down:=Input.is_key_pressed(KEY_Z)
	var power:=Input.is_key_pressed(KEY_SHIFT)
	var pad=scene.get_node_or_null("TouchControls")
	if pad:
		for finger in pad.touches:
			match pad.touches[finger]:
				"RISE": climb=true
				"DIVE": dive=true
				"LAND": down=true
				"POWER": power=true
	agl=height(p)
	sample_air(scene)
	var v:=step(dt,p.velocity,stick.limit_length(),float(climb),power,dive,down,540.-address.y)
	v=_approach(p,v,dt,down)
	if obstacle>0.:
		obstacle-=dt
		v.y=maxf(4.,v.y)
	p.rotation.y=heading
	p.camera.rotation.x=clampf(grade,-1.1,1.1)
	p.velocity=v
	p.touch_jump=false
	var previous:Vector3=p.position
	p.move_and_slide()
	measured=(p.position-previous)/dt
	last_address=country.current()
	air_time+=dt
	if p.is_on_wall() and not down: obstacle=.3
	if p.is_on_ceiling(): obstacle=0.
	# A capsule can brush a walkable triangle on its rim while its centre
	# is still over a cliff. Resolve the central support before folding.
	agl=height(p)
	if p.is_on_floor() and support and agl<.38 and (v.y<=0. or air_time>.3):
		normal=p.get_floor_normal()
		# A glancing slope contact can redirect slide velocity upward.
		# Consume that impulse when handing a supported capsule back to walking.
		p.velocity.y=minf(0.,p.velocity.y)
		stop(p,true)
	else:
		if not p.world.transient and not country.crossing:
			AirSlot.write(slot,last_address,p.velocity,heading,country.frame)
			p.world.progress[AirSlot.KEY]=slot
	return true


# A missing ray in a court/canal is not a runway at y=0. Respect the
# host's recovery floor, and use a small bounded search only during flare.
func _above_void(p,point:Vector3)->bool:
	var c=p.get_parent().districts.country
	if c.outside:return point.y+Geo.SHIFT[c.frame].y>Geo.SEA+.03
	return point.y> -1.5

func _ledge(p,space:PhysicsDirectSpaceState3D)->Vector3:
	# Search one ring per step, rather than doing up to 60 ray casts in
	# one flare frame. Re-evaluate from the moving capsule, never a cached hit.
	var radius:float=LEDGES[ledge_band]
	ledge_band=(ledge_band+1)%LEDGES.size()
	ledge_body.shape=p.body_shape.shape
	ledge_body.collision_mask=p.collision_mask
	for i in 10:
		var offset:=Vector3.FORWARD.rotated(Vector3.UP,heading+TAU*i/10.)*radius
		ledge_ray.from=p.global_position+offset
		ledge_ray.to=ledge_ray.from-Vector3.UP*42.
		var hit:=space.intersect_ray(ledge_ray)
		if not hit or hit.normal.y<.87 or not _above_void(p,hit.position): continue
		ledge_body.transform=Transform3D(Basis.IDENTITY,hit.position+Vector3.UP*1.06)
		if not space.intersect_shape(ledge_body,1).is_empty(): continue
		ledge_band=0
		return hit.position
	return Vector3.INF

func _approach(p,v:Vector3,dt:float,landing:bool)->Vector3:
	scan_wait=maxf(0.,scan_wait-dt)
	var c=p.get_parent().districts.country
	var level:float=agl+.9 if c.outside else p.position.y
	if ledge_chart!=c.frame or not landing or level>26.:
		ledge_chart=c.frame
		approach=Vector3.INF
		ledge_band=0
		scan_wait=0.
	elif support:
		ledge_band=0
	if not support and level<26. and landing and scan_wait<=0. and not approach.is_finite():
		approach=_ledge(p,p.get_world_3d().direct_space_state)
		if ledge_band==0: scan_wait=.45
		if approach.is_finite():diversions+=1
	if approach.is_finite():
		var gap:Vector3=approach-p.global_position
		gap.y=0.
		if gap.length()>.65:
			phase="approach"
			var target:=gap.limit_length(6.)*1.4
			var course:Vector3=p.velocity.slide(Vector3.UP).move_toward(target,dt*26.)
			v.x=course.x
			v.z=course.z
			# Clear the lip before braking into the footprint we probed.
			var room:float=approach.y+1.65-p.global_position.y
			v.y=maxf(v.y,clampf(room*3.,-8.,9.))
		else:approach=Vector3.INF
	# At speed look ahead over the same terrain triangles as reach.tick.
	# Only protect a missing surface. Never treat a sampled height as touchdown.
	if c.outside and not support and v.y<0. and level<30. and Geo.data:
		var here:Vector3=c.current()
		var ahead:=Geo.xz(here+v*.22)
		if Geo.WORLD.has_point(ahead):
			var gap:=here.y-maxf(Geo.SEA,Geo.floor_at(ahead))
			if gap+v.y*.22<3.:
				v.y=maxf(v.y,clampf((4.-gap)*2.,-5.,10.))
				phase="approach"
	if not support and level<11.:
		phase="approach"
		v.y=maxf(v.y,clampf((6.-level)*2.,-6.,8.))
	return v

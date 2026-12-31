extends "controller.gd"
## Expedition owns one upright collision capsule. Never rotate it into the ground.
const Geo=preload("../country/geo.gd")
const Chase=preload("../chase.gd")
var chase:=Chase.new()
var altitude_ray:=PhysicsRayQueryParameters3D.new()
var last_address:=Vector3.INF
var dash_wait:=0.
var air_time:=0.
var suspended_view:=false
var obstacle:=0.
var last_pitch:=0.
const AirSlot=preload("continuation.gd")
var first_tick:=true
var slot:={}

func _init():
	altitude_ray.collision_mask=1
	altitude_ray.hit_from_inside=false

func height(p:CharacterBody3D) -> float:
	altitude_ray.from=p.global_position
	altitude_ray.to=p.global_position-Vector3.UP*1300.
	var floor_hit:=p.get_world_3d().direct_space_state.intersect_ray(altitude_ray)
	if floor_hit:
		normal=floor_hit.normal
		return maxf(0.,p.global_position.y-floor_hit.position.y-.9)
	normal=Vector3.UP
	var c=p.get_parent().districts.country
	return maxf(0.,c.current().y-.9-Geo.SEA) if c.outside else maxf(0.,p.position.y-.81)

func toggle(p):
	if enabled:
		stop(p,false)
		chase.cancel_auto()
		return
	var scene=p.get_parent()
	var d=scene.districts
	if not p.is_physics_processing() or p.driver or p.passenger or d.bus.riding or d.country.rail.riding or scene.transit.opened: return
	if p.crouched and not p.posture(false): return
	if p.is_on_floor() and p.test_move(p.global_transform,Vector3.UP*1.15): return
	agl=height(p)
	begin(p,p.rotation.y,p.velocity,p.is_on_floor() or agl<.3)

func begin(p,yaw:float,v:Vector3,on_ground:bool):
	deploy(yaw,v,on_ground)
	air_time=0.
	obstacle=0.
	last_address=p.get_parent().districts.country.current()
	last_pitch=p.camera.rotation.x
	p.touch_jump=false
	p.viewmodel.visible=false
	if p.presentation(): p.presentation().cancel_touch()

func stop(p,landed:bool):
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

func held(p,role:String)->bool:
	var pad=p.get_parent().get_node_or_null("TouchControls")
	return pad!=null and pad.touches.values().has(role)

func physics(p,dt:float)->bool:
	dash_wait=maxf(0.,dash_wait-dt)
	var scene=p.get_parent()
	if not scene.districts: return false
	var country=scene.districts.country
	if first_tick:
		first_tick=false
		if not enabled and p.world.progress.has(AirSlot.KEY):
			AirSlot.expedition(p,p.world.progress[AirSlot.KEY])
			if not enabled:p.world.progress.erase(AirSlot.KEY)
	if not enabled:
		if phase=="freefall" and p.is_on_floor(): phase="folded"
		var falling:bool=not p.is_on_floor() and p.velocity.y< -6.
		if not chase.should_unfold(dt,p.is_on_floor(),false,false,p.velocity.y,height(p) if falling else 0.): return false
		toggle(p)
		if not enabled: return false
	# A chart crossing is a translation, a deliberate map trip ends the flight.
	var address:Vector3=country.current()
	if last_address.is_finite() and last_address.distance_squared_to(address)>100.:
		stop(p,p.is_on_floor())
		return false
	var stick:Vector2=p.touch_move+Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var climb:=Input.is_key_pressed(KEY_SPACE) or held(p,"RISE")
	var dive:=Input.is_key_pressed(KEY_CTRL) or held(p,"DIVE")
	var down:=Input.is_key_pressed(KEY_Z) or held(p,"LAND")
	var power:bool=Input.is_key_pressed(KEY_SHIFT) or held(p,"POWER")
	agl=height(p)
	sample_air(scene)
	var v:=step(dt,p.velocity,stick.limit_length(),float(climb),power,dive,down,540.-address.y)
	# The current districts own the road, bridges, unlocked approaches and colliders.
	# Keep lift over deep water until actual support comes into range.
	var water:bool=country.outside and address.y<Geo.SEA+4. and absf(agl-(address.y-.9-Geo.SEA))<.2
	if water or (scene.districts.xinhai and p.position.y<1.6 and agl<.025 and not p.is_on_floor()):
		v.y=maxf(2.8,v.y)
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
	if p.is_on_floor() and (v.y<=0. or air_time>.3):
		normal=p.get_floor_normal()
		stop(p,true)
	else:
		agl=height(p)
		if not p.world.transient and not country.crossing:
			AirSlot.write(slot,last_address,p.velocity,heading,country.frame)
			p.world.progress[AirSlot.KEY]=slot
	return true

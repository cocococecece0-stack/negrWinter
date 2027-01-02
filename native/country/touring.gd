extends StaticBody3D
## The touring variant reuses the original Pacific GT rig, grip, dashboard,
## braking curve and audio. Only tyre contact and obstacle queries differ.
const G=preload("geo.gd")
const GT=preload("../coupe.gd")
var car:GT
var reach
var clearance:=preload("../transport/vehicle_registry/clearance.gd").new()
var panel:=CollisionShape3D.new()
var entry_side:=-1
const Catalog=preload("../transport/garage/catalog.gd")
const Registry=preload("../transport/vehicle_registry/garage.gd")
const BACKUP:="vehicle_checkpoint_v5"
const CHASE_FOV:=62.0
var requested:="pacific"
var hull:=BoxShape3D.new()
var boom:=0.
var boom_hold:=0.
var chase_heading:=0.
var cabin_attitude:=Quaternion.IDENTITY
var lens:=PhysicsShapeQueryParameters3D.new()
var orbit:=0.
var pitch:=-.21
var metres:=0.
var riding:=false
var camera:=Camera3D.new()
var contact_ray:=PhysicsRayQueryParameters3D.new()
var stationary_tick:=-1
var return_shoulder:=false

func setup(owner_world):
	reach=owner_world
	name="Touring"
	clearance.configure(self)
	contact_ray.collision_mask=1
	contact_ray.exclude=[get_rid()]
	# Cover the near-plane corners, including a landscape phone at FOV 62.
	var guard:=SphereShape3D.new()
	guard.radius=.134
	lens.shape=guard
	lens.collision_mask=1
	lens.exclude=contact_ray.exclude
	panel.shape=hull
	add_child(panel)
	set_physics_process(false)
	car=GT.new()
	add_child(car)
	car.configure({"solids":[]})
	var world=reach.city.scene.world
	requested=car.registry.load_book(world.progress.get(Registry.FIELD),"pacific")
	world.history_step.connect(_history)
	world.slot_loaded.connect(_reload_book)
	car.climate=reach.city.scene.get_node_or_null("Climate")
	# Door volumes travel inside the touring hull. Keep them off the road layer.
	for leaf in car.find_children("*","CollisionObject3D",true,false): leaf.collision_layer=4
	car.position=Vector3.ZERO
	car.handling.road_query=_advance
	car.handling.suspension.patch=MeshInstance3D.new()
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(2.83,5.48)
	var shadow:=ShaderMaterial.new()
	shadow.shader=preload("../aurelia_art/contact.gdshader")
	mesh.material=shadow
	var patch:=car.handling.suspension.patch
	patch.mesh=mesh
	patch.position.y=.035
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(patch)
	camera.near=.06
	camera.fov=CHASE_FOV
	add_child(camera)
	camera.current=false
	process_mode=PROCESS_MODE_INHERIT
	collision_layer=0
	hide()

func _reload_book():
	var book:Dictionary=reach.city.scene.world.progress
	requested=car.registry.load_book(book.get(Registry.FIELD),"pacific")
	if visible:
		car.pick_up()
		if riding: requested=car.spec.key
		_store()

func _store():
	car.registry.mark(car,position)
	var book:Dictionary=reach.city.scene.world.progress
	var previous=book.get(Registry.FIELD)
	if not previous is Dictionary or previous.get("active")!=car.registry.active or not is_same(previous.get("rows"),car.registry.rows):
		book[Registry.FIELD]=car.registry.record()

func _history(action:StringName,book:Dictionary):
	if action==&"restore" and car.hold.key: car.hold.reset(car)
	if action==&"checkpoint":
		if visible: _store()
		book[BACKUP]=car.registry.record().duplicate(true)
	elif action==&"restore":
		# Never take the wheel away during a moving rewind. Restore service and
		# cosmetic records but leave player, chart and active body authoritative.
		requested=car.registry.load_book(book.get(BACKUP),car.spec.key)
		if visible:
			car.pick_up()
			requested=car.spec.key
			_store()
		else: book[Registry.FIELD]=car.registry.record()

func _mount(index:int):
	Catalog.mount(car,index)
	car.pick_up()
	for leaf in car.find_children("*","CollisionObject3D",true,false): leaf.collision_layer=4

func select_model(key:String)->bool:
	if riding or not visible or car.hold.key or car.swinging or car.coach.extended(): return false
	var index:=Catalog.lookup(key)
	var model:Dictionary=Catalog.Fleet[index]
	if model.key!=key or key==car.spec.key: return false
	var local:=to_local(reach.city.scene.player.global_position)
	if local.length()>4.85 or (absf(local.x)<model.extent.x+.39 and absf(local.z)<model.extent.z+.39): return false
	if not clearance.test(self,global_position,car.heading,model,global_position,false): return false
	_store()
	requested=key
	_mount(index)
	var ok:=park(position,car.heading)
	if ok: reach.city.scene.world.save_world()
	return ok

func ray(a:Vector3,b:Vector3) -> Dictionary:
	contact_ray.from=a
	contact_ray.to=b
	return get_world_3d().direct_space_state.intersect_ray(contact_ray)

func contact(p:Vector3) -> float:
	var result:=ray(p+Vector3.UP*.81,p-Vector3.UP*1.4)
	if result.is_empty() or result.normal.y<.75: return INF
	return result.position.y

func _advance(motion:Vector3,yaw:float) -> bool:
	# 30 Hz executes two 60 Hz substeps. Once at rest they ask the same
	# four tyres and hull about the same physics space, including on ice.
	var still:bool=riding and motion==Vector3.ZERO and yaw==car.heading
	if still and stationary_tick==Engine.get_physics_frames(): return true
	stationary_tick=-1
	var p:=global_position+motion
	var q:=G.xz(p+G.SHIFT[reach.frame])
	if not G.WORLD.grow(-16.).has_point(q) or q.x>6885. or G.margin(q,3)<12.: return false
	for f in [1,2]:
		if G.margin(q,f)<10. and not reach.allowed(f): return false
	if riding and not still and reach.coast_traffic and reach.coast_traffic.blocks_merge(position,position+motion):
		car.handling.yielding=true
		return false
	if not clearance.test(self,p,yaw,car.spec,global_position,not motion.is_zero_approx()): return false
	if still: stationary_tick=Engine.get_physics_frames()
	metres+=motion.length()
	global_position=Vector3(p.x,clearance.up,p.z)
	var spring:=car.handling.suspension
	spring.slope=clearance.grade
	spring.bank=clearance.bank
	spring.heave=clearance.up
	for i in 4: spring.floor_y[i]=clearance.floor_y[i]
	return true

func _align():
	rotation.y=car.heading
	car.basis=Basis(Vector3.UP,-car.heading)*car.basis
	hull.size=clearance.shape.size
	panel.transform=Transform3D(car.basis,car.basis.y*clearance.lift)

func _door(side:int):
	if car.swinging: car.leaves[car.swinging].rotation.y=0.
	car.swinging=side
	car.elapsed=0.
	car.swing=.98
	car.coach.click()
	set_physics_process(true)

func _physics_process(dt:float):
	if not visible or absf(car.velocity)>.75:
		car.elapsed=.94
	car.hinges(dt)
	if car.hold.key:
		if not visible: car.hold.reset(car)
		else: car.hold.advance(car,dt,reach.city.scene.player.global_position)
	if not car.swinging and not car.hold.key: set_physics_process(false)

func park(at:Vector3,heading:float) -> bool:
	if riding: return false
	var before:=position
	position=at
	if requested!=car.spec.key:
		var index:=Catalog.lookup(requested)
		if not clearance.test(self,global_position,heading,Catalog.Fleet[index],global_position,false):
			position=before
			return false
		_mount(index)
	if not _advance(Vector3.ZERO,heading):
		position=before
		return false
	car.heading=heading
	car.park()
	show()
	collision_layer=1
	_align()
	_store()
	return true

func board() -> bool:
	if riding or not visible: return false
	var player=reach.city.scene.player
	var delta_p:Vector3=player.global_position-global_position
	if delta_p.length()>3.25: return false
	var local:=global_basis.inverse()*delta_p
	var resume:=Vector2(local.x,local.z).length()<.45
	entry_side=-1 if local.x<0. else 1
	if car.hold.key:
		car.hold.requested=false
		return true
	if not resume and local.z>1.37 and local.x>car.spec.extent.x:
		for i in range(1,Catalog.Fleet.size()):
			if select_model(Catalog.Fleet[(Catalog.lookup(car.spec.key)+i)%Catalog.Fleet.size()].key): return true
		return false
	if not resume and local.z>car.spec.extent.z and absf(local.x)<1.04:
		# Select the next chassis at the right rear wheel. Inspect the boot at centre.
		# Right and left rear corners are service and the optional cabin charm.
		if absf(local.x)>.55:
			if local.x>0.:
				car.workshop("wash")
				car.workshop("refill")
			else: car.workshop("remove" if car.registry.current.charm else "hang")
			_store()
			reach.city.scene.world.save_world()
			return true
		if not car.hold.open(car,player.global_position): return false
		set_physics_process(true)
		return true
	if not resume:
		if absf(local.x)<car.spec.extent.x or not clearance.door_clear(self,entry_side): return false
		if not ray(global_position+Vector3.UP,player.global_position).is_empty(): return false
		_door(entry_side)
	return_shoulder=player.shoulder and player.shoulder.enabled
	if return_shoulder: player.toggle_view()
	player.driver=self
	player.viewmodel.visible=false
	player.collision_layer=0
	player.collision_mask=0
	player.velocity=Vector3.ZERO
	rotation=Vector3.ZERO
	car.occupied=true
	car.cockpit=car.preferred_view
	car.handling.pose(car)
	stationary_tick=-1
	riding=true
	collision_layer=4
	orbit=0.
	pitch=-.21
	camera.make_current()
	reach.city.scene.get_node("TouchControls").reset_touches()
	_pose()
	return true

func leave() -> bool:
	if not riding or car.swinging or absf(car.velocity)>.12: return false
	var player=reach.city.scene.player
	var exit_probe:=PhysicsShapeQueryParameters3D.new()
	exit_probe.shape=player.get_child(0).shape
	exit_probe.collision_mask=1
	for i in 4:
		var side:=entry_side if i%2==0 else -entry_side
		if not clearance.door_clear(self,side): continue
		var side_offset:float=side*(car.spec.extent.x+(.81 if i<2 else 1.34))
		var spot:=global_position+Basis(Vector3.UP,car.heading).x*float(side_offset)
		spot.y=contact(spot)
		if not spot.is_finite() or absf(spot.y-global_position.y)>.52: continue
		spot.y+=.98
		if car.walkers.blocks(spot,.35): continue
		exit_probe.transform=Transform3D(Basis.IDENTITY,spot)
		if not get_world_3d().direct_space_state.intersect_shape(exit_probe,1).is_empty(): continue
		if not ray(global_position+Vector3.UP,spot).is_empty(): continue
		riding=false
		car.park()
		_align()
		_door(side)
		collision_layer=1
		player.driver=null
		player.position=spot
		player.collision_layer=2
		player.collision_mask=1
		player.viewmodel.visible=true
		player.camera.make_current()
		player.camera.rotation=Vector3.ZERO
		if return_shoulder: player.toggle_view()
		reach.city.scene.get_node("TouchControls").reset_touches()
		_store()
		reach.city.scene.world.save_world()
		return true
	return false

func look(delta:Vector2):
	orbit=wrapf(orbit-delta.x*.0025,-PI,PI)
	pitch=clampf(pitch-delta.y*.0025,-1.1,.42)

func _pose(dt:=0.):
	var player=reach.city.scene.player
	player.position=global_position+Vector3.UP*.92
	player.rotation.y=car.heading
	# Same measured eye and neutral sight line as the Atlas vehicle. The
	# country controller used to put the viewer high in the headliner.
	camera.fov=car.coach.cabin.fov_for(car.spec.key) if car.cockpit else CHASE_FOV
	if car.cockpit:
		# Dampen the chassis only. Keep the driver's authored eye and immediate look input.
		var attitude:Quaternion=car.global_basis.orthonormalized().get_rotation_quaternion()
		if dt<=0. or boom>0. or cabin_attitude.angle_to(attitude)>.24:
			cabin_attitude=attitude
		else:
			cabin_attitude=cabin_attitude.slerp(attitude,1.-exp(-dt*23.)).normalized()
			var lag:=attitude.angle_to(cabin_attitude)
			if lag>.022: cabin_attitude=attitude.slerp(cabin_attitude,.022/lag).normalized()
		boom=0.
		camera.global_transform=Transform3D(Basis(cabin_attitude)*Basis(Vector3.UP,clampf(orbit,-1.4,1.4))*Basis(Vector3.RIGHT,pitch+.129),car.to_global(car.spec.eye))
	else:
		# KEEP_HEIGHT: 62 degrees vertically. Frame the visible rear body
		# below centre, not the roof. Allow the long and tall fleet bodies
		# extra boom clearance without changing their handling or hulls.
		var extent:Vector3=car.spec.extent
		var arm:=extent.z+maxf(2.90,extent.y*1.55)
		# On a crest or side slope the rear can dip into the lower safe
		# margin. Track just the smoothly solved chassis tilt, not yaw.
		var drop:=minf(0.,car.global_basis.z.y)*extent.z*.8-absf(car.global_basis.x.y)*extent.x*.45
		var focus:=global_position+Vector3.UP*(extent.y*.34+arm*.20+.04+drop)
		# Shift only the neutral exterior framing. Smoothly fade the offset
		# towards both existing orbit pitch limits; the stored pitch remains
		# untouched for look input and the cabin sight line.
		var framing:=.105*smoothstep(-1.1,-.21,pitch)*(1.-smoothstep(-.21,.42,pitch))
		var lag:=angle_difference(car.heading,chase_heading)
		if dt<=0. or boom<=0. or absf(lag)>.65:
			lag=0.
			boom_hold=0.
		# Less lag during low-speed parking. Never filter the player's orbit.
		chase_heading=car.heading+clampf(lag*exp(-dt*lerpf(24.,10.,smoothstep(1.,13.,absf(car.velocity)))),-.095,.095)
		var view:=Basis(Vector3.UP,chase_heading+orbit)*Basis(Vector3.RIGHT,pitch+framing)
		lens.transform=Transform3D(Basis.IDENTITY,focus)
		lens.motion=view.z*arm
		var safe:=get_world_3d().direct_space_state.cast_motion(lens)[0]
		var allowed:=arm if safe>=1. else maxf(.06,safe*arm-.045)
		# cast_motion ignores initial overlap. Keep the centre check at confined starts.
		if safe>=1.:
			var hit:=ray(focus,focus+lens.motion)
			if not hit.is_empty(): allowed=maxf(.06,focus.distance_to(hit.position)-.22)
		boom_hold=maxf(0.,boom_hold-dt)
		if dt<=0. or boom<=0.:
			boom=allowed
		elif allowed<boom:
			if boom-allowed>.025: boom_hold=.075
			boom=allowed
		elif boom_hold<=0.:
			boom=lerpf(boom,allowed,1.-exp(-dt*8.))
		camera.global_transform=Transform3D(view,focus+view.z*boom)
	camera.far=player.camera.far

func drive(dt:float):
	if not riding: return
	var p=reach.city.scene.player
	var axes:Vector2=p.touch_move
	axes.x+=float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
	axes.y+=float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
	var pad=reach.city.scene.get_node("TouchControls")
	var stop:bool=Input.is_key_pressed(KEY_SPACE) or pad.touches.find_key("JUMP")!=null
	car.surface=car.Handling.Road.SNOW if position.z<6400 and reach.frame==0 else car.Handling.Road.ASPHALT
	car.step(dt,Vector3(axes.x,0,axes.y),stop,p.touch_sprint or Input.is_key_pressed(KEY_SHIFT),reach.wet>.15)
	car.registry.mark(car,position)
	p.touch_jump=false
	_pose(dt)

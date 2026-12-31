extends StaticBody3D
## The touring variant reuses the original Pacific GT rig, grip, dashboard,
## braking curve and audio. Only tyre contact and obstacle queries differ.
const G=preload("geo.gd")
const GT=preload("../coupe.gd")
var car:GT
var reach
var probe:=PhysicsShapeQueryParameters3D.new()
var hull:=BoxShape3D.new()
var orbit:=0.
var pitch:=-.21
var metres:=0.
var riding:=false
var camera:=Camera3D.new()
var return_shoulder:=false

func setup(owner_world):
	reach=owner_world
	name="Touring"
	hull.size=Vector3(1.97,1.01,4.26)
	var panel:=CollisionShape3D.new()
	panel.shape=hull
	panel.position.y=.84
	add_child(panel)
	probe.shape=hull
	probe.collision_mask=1
	probe.exclude=[get_rid()]
	car=GT.new()
	add_child(car)
	car.configure({"solids":[]})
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
	camera.fov=74
	add_child(camera)
	camera.current=false
	process_mode=PROCESS_MODE_INHERIT
	collision_layer=0
	hide()

func ray(a:Vector3,b:Vector3) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(a,b,1,[get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)

func contact(p:Vector3) -> float:
	var result:=ray(p+Vector3.UP*.81,p-Vector3.UP*1.4)
	if result.is_empty() or result.normal.y<.75: return INF
	return result.position.y

func _clear(t:Transform3D) -> bool:
	probe.transform=t.translated_local(Vector3.UP*.84)
	return get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()

func _advance(motion:Vector3,yaw:float) -> bool:
	var p:=global_position+motion
	var q:=G.xz(p+G.SHIFT[reach.frame])
	if not G.WORLD.grow(-16.).has_point(q) or q.x>6885. or G.margin(q,3)<12.: return false
	for f in [1,2]:
		if G.margin(q,f)<10. and not reach.allowed(f): return false
	var axes:=Basis(Vector3.UP,yaw)
	var nose:=contact(p-axes.z*1.35)
	var tail:=contact(p+axes.z*1.28)
	var lhs:=contact(p-axes.x*.88)
	var rhs:=contact(p+axes.x*.88)
	if not is_finite(nose+tail+lhs+rhs): return false
	var y:=(nose+tail+lhs+rhs)*.25
	if y+G.SHIFT[reach.frame].y<G.SEA+.04 or absf(nose-tail)>1.06 or absf(lhs-rhs)>.68: return false
	p.y=y
	var tilt:=atan2(nose-tail,2.63)
	var roll:=atan2(rhs-lhs,1.76)
	var hull_pose:=axes*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,roll)
	if not _clear(Transform3D(hull_pose,p)): return false
	metres+=motion.length()
	global_position=p
	var spring:=car.handling.suspension
	spring.slope=tilt
	spring.bank=roll
	spring.heave=y
	spring.floor_y=PackedFloat32Array([nose+.5*(lhs-rhs),tail+.5*(lhs-rhs),nose+.5*(rhs-lhs),tail+.5*(rhs-lhs)])
	return true

func park(at:Vector3,heading:float) -> bool:
	var before:=position
	position=at
	if not _advance(Vector3.ZERO,heading):
		position=before
		return false
	car.heading=heading
	car.park()
	show()
	collision_layer=1
	rotation.y=heading
	car.rotation.y=0.
	return true

func board():
	var player=reach.city.scene.player
	return_shoulder=player.shoulder and player.shoulder.enabled
	if return_shoulder: player.toggle_view()
	player.driver=self
	player.viewmodel.visible=false
	player.collision_layer=0
	player.collision_mask=0
	player.velocity=Vector3.ZERO
	rotation=Vector3.ZERO
	car.occupied=true
	car.handling.pose(car)
	riding=true
	collision_layer=4
	orbit=0.
	pitch=-.21
	camera.make_current()
	reach.city.scene.get_node("TouchControls").reset_touches()
	_pose()

func leave() -> bool:
	if not riding or absf(car.velocity)>.35: return false
	var player=reach.city.scene.player
	var exit_probe:=PhysicsShapeQueryParameters3D.new()
	exit_probe.shape=player.get_child(0).shape
	exit_probe.collision_mask=1
	for side_offset in [-1.85,1.85,-2.38,2.38]:
		var spot:=global_position+Basis(Vector3.UP,car.heading).x*float(side_offset)
		spot.y=contact(spot)
		if not spot.is_finite(): continue
		spot.y+=.98
		exit_probe.transform=Transform3D(Basis.IDENTITY,spot)
		if not get_world_3d().direct_space_state.intersect_shape(exit_probe,1).is_empty(): continue
		if not ray(global_position+Vector3.UP,spot).is_empty(): continue
		riding=false
		car.park()
		rotation.y=car.heading
		car.rotation.y=0.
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
		reach.city.scene.world.save_world()
		return true
	return false

func look(delta:Vector2):
	orbit=wrapf(orbit-delta.x*.0025,-PI,PI)
	pitch=clampf(pitch-delta.y*.0025,-1.1,.42)

func _pose():
	var player=reach.city.scene.player
	player.position=global_position+Vector3.UP*.92
	player.rotation.y=car.heading
	var view:=Basis(Vector3.UP,car.heading+orbit)*Basis(Vector3.RIGHT,pitch)
	var focus:=global_position+Vector3.UP*1.22
	# Same measured eye and neutral sight line as the Atlas vehicle. The
	# country controller used to put the viewer high in the headliner.
	camera.fov=59. if car.cockpit else 74.
	if car.cockpit:
		camera.global_transform=Transform3D(car.global_basis*Basis(Vector3.UP,clampf(orbit,-1.4,1.4))*Basis(Vector3.RIGHT,pitch+.129),car.to_global(car.spec.eye))
	else:
		var end:=focus+view.z*6.75
		var hit:=ray(focus,end)
		if hit: end=hit.position-view.z*.22
		camera.global_transform=Transform3D(view,end)
	camera.far=player.camera.far

func drive(dt:float):
	if not riding: return
	var p=reach.city.scene.player
	var axes:Vector2=p.touch_move
	axes.x+=float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
	axes.y+=float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
	var pad=reach.city.scene.get_node("TouchControls")
	var stop:bool=Input.is_key_pressed(KEY_SPACE) or "JUMP" in pad.touches.values()
	car.surface=car.Handling.Road.SNOW if position.z<6400 and reach.frame==0 else car.Handling.Road.ASPHALT
	car.step(dt,Vector3(axes.x,0,axes.y),stop,p.touch_sprint or Input.is_key_pressed(KEY_SHIFT),reach.wet>.15)
	p.touch_jump=false
	_pose()

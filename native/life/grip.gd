extends RefCounted
## A short press keeps the ordinary tabletop inspection. Holding USE takes
## the SAME display mesh into reach. Only the study flag belongs to the save.
var owner
var fixture
var armed := 0.
var held := false
var home := Transform3D.IDENTITY
var pose := Transform3D.IDENTITY
var offset := Vector3.ZERO
var sweep := PhysicsShapeQueryParameters3D.new()
var sphere := SphereShape3D.new()

func setup(life):
	owner = life
	sweep.shape = sphere
	sweep.collision_mask = 1
	sweep.margin = .008
	sweep.exclude = [life.player.get_rid()]
	life.scene.world.before_rewind.connect(_interrupt)
	life.scene.world.slot_loaded.connect(clear)

func _interrupt(kind: StringName, ids: Array):
	if kind!=&"object" or (is_instance_valid(fixture) and ids.has(fixture.key+"study")): clear()

func clear():
	if held and is_instance_valid(fixture):
		fixture.prop.global_transform = home
		fixture.dirty = true
	held = false
	armed = 0.
	fixture = null

func arm(f):
	clear()
	if f.target[2]: fixture = f

func put(rewind: bool) -> bool:
	if not held or not is_instance_valid(fixture): return false
	var f = fixture
	clear()
	if f.target[2]: f.activate(2,rewind)
	owner.player.viewmodel.play_action("rewind" if rewind else "interact")
	return true

func update(dt: float):
	if fixture==null: return
	var p = owner.player
	if not is_instance_valid(fixture) or fixture!=p.interior_world.active or not fixture.target[2] or not p.interior_world.inside or not p.is_physics_processing() or owner.scene.transit.opened:
		clear()
		return
	if not held:
		if not Input.is_key_pressed(KEY_E) and not owner.scene.get_node("TouchControls").touches.values().has("USE"):
			clear()
			return
		armed += dt
		if armed<.5 or fixture.progress[2]<1.: return
		if fixture.aim(p)!=2 and p.ray.global_position.distance_to(fixture.prop.global_position)>1.9:
			clear()
			return
		home = fixture.prop.global_transform
		pose = home
		var mesh: MeshInstance3D = fixture.prop.get_child(0)
		var box: AABB = mesh.transform*mesh.mesh.get_aabb()
		offset = box.get_center()
		sphere.radius = box.size.length()*.5
		held = true
		p.viewmodel.play_action("interact")
	if p.global_position.distance_to(home.origin)>2.4:
		put(false)
		return
	var start := home*offset
	var goal: Vector3 = p.ray.global_transform*Vector3(.14,-.18,-.73)
	goal.y = maxf(goal.y,start.y)
	var current := pose*offset
	var target := current.move_toward(goal,dt*2.6)
	# Both the small step and the return path must be clear of partitions.
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for origin: Vector3 in [start,current]:
		sweep.transform = Transform3D(Basis.IDENTITY,origin)
		sweep.motion = target-origin
		if not space.intersect_shape(sweep,1).is_empty() or space.cast_motion(sweep)[0]<.999:
			fixture.prop.global_transform = pose
			if current.is_equal_approx(start):
				clear()
				owner.notify("Нет места для подъёма")
			return
	pose.basis = pose.basis.slerp(p.ray.global_basis*Basis(Vector3.RIGHT,.28),minf(1.,dt*6.))
	pose.origin = target-pose.basis*offset
	fixture.prop.global_transform = pose

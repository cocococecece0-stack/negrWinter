extends Node3D
## Five landings, two draws. Hinges point toward the rail and stay outside the run.
const Fixture = preload("res://native/interior_world/fixture.gd")
var prefix := "interior_v1/morozov/stairs/"
const UP := Vector3(0,2.9,0)
const HINGE := Vector3(0,1.028,.089)
var count := 5
var area := 0
var counter := false
var far := false
var contact: Callable
var world
var flaps: MultiMesh
var progress := PackedFloat32Array()
var dirty := false
var landing := 0

func _id(index: int) -> String:
	return prefix+str(index)

func _open(index: int) -> bool:
	return world.states.get(_id(index),{}).get("active",false)

func _group(source: Node, title: String, skin: Material) -> MultiMesh:
	var group := MultiMeshInstance3D.new()
	group.name = title
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.material_override = skin
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = source.find_child(title,true,false).mesh
	batch.instance_count = count
	group.multimesh = batch
	add_child(group)
	return batch

func build(data: Dictionary, persistence, _distant: bool):
	name = "LandingMail"
	if data.key=="morozov/entrance":
		prefix = "interior_v1/morozov/entrance/"
		count = 1
	global_transform = data.pose
	world = persistence
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://native/interior_world/surfaces.gdshader")
	for c in ["diff","nor_gl","arm"]:
		skin.set_shader_parameter(c,Fixture.Maps.vram_plate(Fixture.ROOT+c+".jpg",c=="nor_gl"))
	var source: Node = load(Fixture.ROOT+("mobile" if Fixture.Visual.mobile() else "pc")+".glb").instantiate()
	var body := _group(source,"Post",skin)
	flaps = _group(source,"PostFlap",skin)
	_directory()
	source.free()
	var back := StaticBody3D.new()
	add_child(back)
	var box := BoxShape3D.new()
	box.size = Vector3(1.15,1.365,.203)
	for i in count:
		body.set_instance_transform(i,Transform3D(Basis.IDENTITY,i*UP))
		var solid := CollisionShape3D.new()
		solid.position = i*UP+Vector3.UP*.6825
		solid.shape = box
		back.add_child(solid)
		if world.states.has(_id(i)): world.register_object(_id(i),self,1.)
		progress.append(float(_open(i)))
		_pose(i)
	world.state_changed.connect(_changed)

func _pose(i: int):
	var axis := Basis(Vector3.RIGHT,1.17*smoothstep(0.,1.,progress[i]))
	flaps.set_instance_transform(i,Transform3D(axis,HINGE+i*UP))

func _changed(id: String, _state: Dictionary):
	if id.begins_with(prefix): dirty = true

func _exit_tree():
	if not is_instance_valid(world): return
	world.state_changed.disconnect(_changed)
	for i in count: world.objects.erase(_id(i))

func animate(dt: float, _power: bool, _nearby: bool):
	if not dirty: return
	dirty = false
	for i in count:
		var goal := float(_open(i))
		if goal==progress[i]: continue
		progress[i] = move_toward(progress[i],goal,dt/.31)
		_pose(i)
		if progress[i]!=goal: dirty = true
		elif contact.is_valid() and i==landing: contact.call(3)

func point(_i: int) -> Vector3:
	return HINGE+UP*landing+Basis(Vector3.RIGHT,1.17*smoothstep(0.,1.,progress[landing]))*Vector3.UP*.156

func aim(player) -> int:
	var ray: RayCast3D = player.ray
	var start := to_local(ray.global_position)
	landing = clampi(roundi((start.y-1.35)/2.9),0,count-1)
	if start.z<.18 or point(3).distance_squared_to(start)>5.29: return -1
	ray.force_raycast_update()
	var end := start-global_basis.inverse()*ray.global_basis.z*2.4
	if ray.is_colliding(): end = to_local(ray.get_collision_point())
	var target := AABB(point(3)-Vector3(.175,.17,.13),Vector3(.35,.34,.26))
	return 3 if target.intersects_segment(start,end)!=null else -1

func prompt(_i: int) -> String:
	return "Закрыть почтовый ящик" if _open(landing) else "Открыть почтовый ящик"

func activate(_i: int, rewind: bool) -> bool:
	var id := _id(landing)
	if rewind: return world.rewind_object(id)
	if not world.objects.has(id): world.register_object(id,self,1.)
	var state: Dictionary = world.states[id].duplicate()
	state.active = not _open(landing)
	return world.set_object_state(id,state)

# A single additional surface for the six banks and the grip strips.
# The original moving flap, ramps and post colliders retain their extents.
func _directory():
	var kit=preload("res://native/architecture_mesh.gd")
	var m=kit.new()
	var ink:=Color("353b39")
	var enamel:=Color("dac7aa")
	var brass:=Color("ab8861")
	for i in count:
		var at:=UP*i
		m.box(at+Vector3(0,1.442,.008),Vector3(1.134,.146,.091),ink,kit.PAINT)
		m.lettering("ПОЧТА" if count==1 else "ЭТАЖ  "+str(i+1),at+Vector3(0,1.445,.057),.81,.099,enamel,kit.PAINT)
		for edge in [-1.,1.]:
			m.jamb(at+Vector3(edge*.504,1.442,.057),Vector3(.022,.091,.012),brass,kit.METAL)
		# Folded paper on the inner ledge, revealed by the existing hinge.
		for j in 3:
			var a:=at+Vector3(-.101,.0074*j+1.074,.039)
			m.face(a,a+Vector3(.207,0,0),a+Vector3(.207,0,-.084),a+Vector3(0,0,-.084),enamel,kit.PAINT)
	if count==5:
		m.pose=global_transform.affine_inverse()
		for i in 4:
			for side in [-1.,1.]:
				var a:=Vector3(2.1*side,i*2.9+1.149,3.3 if side<0. else 6.8)
				if side>0.: a.y+=1.45
				var b:=a+Vector3(0,1.45,-3.5*side)
				m.beam(a,b,.112,.042,Color("88513b"),kit.ASH)
				for joint in [.018,.50,.982]:
					var foot:=a.lerp(b,joint)
					m.beam(foot,foot+(b-a)*.013,.12,.049,brass,kit.METAL)
	kit.place(self,m.bake(),"LandingDirectory",15.)

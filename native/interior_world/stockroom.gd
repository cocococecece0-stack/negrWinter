extends Node3D
## One lease, its static batch and at most one moving furniture part.
const ROOT := "res://assets/authentic/"
const Plans = preload("arrangement.gd")
var finish := ShaderMaterial.new()
var extra
var service: Mesh
var volumes: Array[Transform3D]=[]
var light_key: String
var pieces := MeshInstance3D.new()
var solids := StaticBody3D.new()
var front: AnimatableBody3D
var leaf: MeshInstance3D
var shape: CollisionShape3D
var hinge: Transform3D
var handle: Vector3
var travel := 0.
var amount := 0.
var opened := false
var id := ""
var world
var city: int
var address: Dictionary
var version := 0
var far := false
var batch: SurfaceTool
var source: Node
var first := true
var count := 0
var fixtures := {}
var lamp: OmniLight3D
var frame := Transform3D.IDENTITY

func install(data: Dictionary, persistence, distant: bool):
	name = "Stockroom"
	address = data
	world = persistence
	city = data.city
	version = posmod((data.key+"/layout").hash()+data.get("district",0),3)
	finish.shader = preload("stockroom.gdshader")
	for pair in [["colour","diff"],["relief","gl"],["response","orm"]]:
		finish.set_shader_parameter(pair[0],load(ROOT+str(city)+"_"+pair[1]+".jpg"))
	finish.set_shader_parameter("warmth",[.45,.09,.25,.85][city])
	add_child(pieces)
	pieces.material_override = finish
	pieces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(solids)
	rebuild(distant)
	_bind_books()
	if city==0 and lamp:
		light_key="morozov/north/demo/"+str(address.key.get_file())+"/light"
	if front:
		id = "interior_v1/"+data.key+"/storage"
		if world.states.has(id):
			world.register_object(id,front,1.)
			opened = world.states[id].get("active",false)
			amount = float(opened)
			front.transform = _frame(amount)
		world.state_changed.connect(_state)

func rebuild(distant: bool):
	far = distant
	count = 0
	finish.set_shader_parameter("far_tier",far)
	source = load(ROOT+str(city)+("_mobile_far.glb" if far else "_mobile.glb")).instantiate()
	batch = SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	frame = Transform3D.IDENTITY
	Plans.furnish(self,address)
	if city==2 and not address.has("sample") and address.variant==1:
		service=_part(37)
	pieces.mesh = batch.commit() if count else null
	batch = null
	source.free()
	source = null
	first = false

func _part(index: int, moving := false) -> Mesh:
	return source.find_child(("Leaf" if moving else "Craft")+str(index),true,false).mesh

func _box(body: Node3D, pose: Transform3D, size: Vector3) -> CollisionShape3D:
	var part := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	part.shape = box
	part.transform = pose
	body.add_child(part)
	return part

# Placements are in metres and refer to the bearing plane, including stacked goods.
func put(index: int, at: Vector3, yaw := 0., factor := 1., solid := false, close_only := false) -> float:
	if close_only and far: return 0.
	var mesh := _part(index)
	var bounds := mesh.get_aabb()
	var basis := Basis(Vector3.UP,yaw)
	var pose := frame*Transform3D(basis,at)
	var local := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*factor),Vector3.DOWN*bounds.position.y*factor)
	batch.append_from(mesh,0,pose*local)
	if index==50: batch.append_from(_part(index,true),0,pose*local)
	count+=1
	if first:
		fixtures[index]=fixtures.get(index,0)+1
		if solid:
			var dims := bounds.size*factor
			# Recess the solid to the doors, away from the projecting gothic cornice.
			if index==48: dims.z=.81*factor
			_box(solids,pose.translated_local(Vector3.UP*dims.y*.5),dims-Vector3(.014,.004,.014))
	return bounds.size.y*factor

func cabinet(index: int, at: Vector3, yaw: float, factor: float):
	var h := put(index,at,yaw,factor,true)
	var mesh := _part(index,true)
	if first:
		var base := frame*Transform3D(Basis(Vector3.UP,yaw),at)
		var b := mesh.get_aabb()
		var pivot := Vector3(b.position.x,0,b.end.z-.023)
		# Pull out the farmhouse drawer, extend the file cassette. The two
		# narrow carved cabinet doors swing around their outer jambs.
		travel = .25 if index==2 else (.187 if index==19 else 0.)
		hinge = base.translated_local((pivot-Vector3.UP*_part(index).get_aabb().position.y)*factor)
		front = AnimatableBody3D.new()
		front.name = "MovingFront"
		front.sync_to_physics=false
		front.collision_mask=0
		front.transform = hinge
		add_child(front)
		leaf = MeshInstance3D.new()
		front.add_child(leaf)
		leaf.material_override=finish
		leaf.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.scale=Vector3.ONE*factor
		leaf.position=-pivot*factor
		handle = (Vector3(b.get_center().x,b.get_center().y,b.end.z)-pivot)*factor
		var dims := b.size*factor
		if travel==0.: dims.z=.056
		shape = _box(front,Transform3D(Basis.IDENTITY,handle-Vector3.BACK*dims.z*.5),dims)
	leaf.mesh = mesh
	return h

func _frame(t: float) -> Transform3D:
	var ease := smoothstep(0.,1.,t)
	if travel>0.: return hinge.translated_local(Vector3.BACK*travel*ease)
	return hinge.rotated_local(Vector3.UP,-1.23*ease)

func _state(key: String, state: Dictionary):
	if key==id: opened = state.get("active",false)

func _exit_tree():
	if not id.is_empty() and is_instance_valid(world):
		world.state_changed.disconnect(_state)
		world.objects.erase(id)

func aim(player) -> bool:
	if not front: return false
	var ray: RayCast3D = player.ray
	var hit := front.to_global(handle)
	var delta := hit-ray.global_position
	if delta.length_squared()>5.5 or delta.dot(-ray.global_basis.z)<0.: return false
	if delta.cross(ray.global_basis.z).length()>.205: return false
	ray.force_raycast_update()
	if ray.is_colliding() and ray.get_collider()!=front:
		if ray.global_position.distance_to(ray.get_collision_point())+.075<delta.length(): return false
	return true

func prompt() -> String:
	if city==1: return "Задвинуть картотеку" if opened else "Выдвинуть картотеку"
	if travel>0.: return "Закрыть ящик буфета" if opened else "Выдвинуть ящик буфета"
	return "Прикрыть створку" if opened else "Открыть створку"

func use(rewind: bool) -> bool:
	if rewind: return world.rewind_object(id)
	if not world.objects.has(id): world.register_object(id,front,1.)
	var state: Dictionary = world.states[id].duplicate()
	state.active = not opened
	return world.set_object_state(id,state)

func tick(player, dt: float, supplied: bool):
	if lamp:
		var on:=supplied and not far
		if on and light_key!="" and world.states.has(light_key): on=world.states[light_key].get("active",true)
		if lamp.visible!=on: lamp.visible=on
	if not front or amount==float(opened): return
	var next := move_toward(amount,float(opened),dt/.54)
	var pose := _frame(next)
	var p: Vector3 = (global_transform*pose*shape.transform).affine_inverse()*player.global_position
	var b: Vector3 = shape.shape.size*.5
	# Stop before the player's capsule. The requested state remains reversible
	# even while blocked. A saved open door is restored before simulation.
	if absf(p.y)<b.y+.91 and Vector2(maxf(0.,absf(p.x)-b.x),maxf(0.,absf(p.z)-b.z)).length()<.397: return
	amount = next
	front.transform = pose

func light(at: Vector3, tone: Color, energy: float):
	if not first or lamp: return
	lamp=OmniLight3D.new()
	lamp.position=frame*at
	lamp.light_color=tone
	lamp.light_energy=energy
	lamp.omni_range=3.45
	lamp.shadow_enabled=false
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=7.
	lamp.distance_fade_length=3.
	add_child(lamp)

# The seat itself stays in the opaque batch. A lightweight collider runs the
# same capsule-tested sit/stand path as the original desk stool.
func chair(index: int, at: Vector3, yaw: float, factor: float, cushion: float):
	put(index,at,yaw,factor)
	if not first: return
	var dims := _part(index).get_aabb().size*factor
	extra=preload("seat.gd").new()
	add_child(extra)
	extra.install(city,0)
	extra.name="GuestSeat"
	extra.transform=frame*Transform3D(Basis(Vector3.UP,yaw+PI),at)
	extra.drop=.37+.455-cushion*factor
	var collider := extra.get_child(1) as CollisionShape3D
	var box := BoxShape3D.new()
	box.size=Vector3(dims.x-.024,cushion*factor,dims.z-.024)
	extra.clearance=.38+maxf(box.size.x,box.size.z)*.5
	collider.shape=box
	collider.position.y=box.size.y*.5

func seating(player) -> bool:
	if not extra: return false
	if extra.sitting: return true
	if player.global_position.distance_squared_to(extra.global_position)>4.: return false
	player.ray.force_raycast_update()
	return player.ray.get_collider()==extra

func plaque(text: String, at: Vector3):
	if not first: return
	var sign:=Label3D.new()
	sign.text=text
	sign.name="Trade"
	sign.font_size=46
	sign.pixel_size=.003
	sign.outline_size=4
	sign.modulate=Color("ffdea2")
	sign.position=at
	sign.alpha_cut=Label3D.ALPHA_CUT_DISCARD
	sign.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sign)

# Keep the moving Archive racks independent. Fill only our fixed bookcases.
# One instanced run at 152 triangles per group of bindings.
func bindery(at: Vector3, scale_m: float):
	if not first: return
	for row in 5:
		var ledge: float=[.112,.393,.672,.965,1.284][row]
		for col in 6:
			if posmod(col+2*row+version,5)==0: continue
			var size:=.88+.042*posmod(row+col,4)
			var pos:=Vector3((col-2.5)*.183,ledge,.112+.014*cos(row+col))
			volumes.append(Transform3D(Basis.from_scale(Vector3.ONE*size*scale_m),at+pos*scale_m))

func _bind_books():
	if volumes.is_empty(): return
	var kit=preload("res://assets/noctis/kit.gd")
	var rack:=MultiMeshInstance3D.new()
	rack.name="Bindings"
	rack.multimesh=MultiMesh.new()
	rack.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	rack.multimesh.mesh=kit.mesh("PR_Codices",true,"atelier")
	rack.multimesh.instance_count=volumes.size()
	for i in volumes.size(): rack.multimesh.set_instance_transform(i,volumes[i])
	rack.material_override=kit.Finish.stock("atelier")
	rack.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rack.visibility_range_end=14.
	rack.visibility_range_end_margin=1.
	add_child(rack)
	volumes.clear()

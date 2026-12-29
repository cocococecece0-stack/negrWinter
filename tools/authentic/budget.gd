extends SceneTree
## Mount the production fittings, including the batch and hinge. No image readback.
const Fixture=preload("res://native/interior_world/fixture.gd")
const Layout=preload("res://native/interior_world/layout.gd")
var world=preload("res://native/world_state.gd").new()
var seen:={}
var faults:=0

func _initialize(): call_deferred("_run")

func budget(s) -> int:
	var mesh: Mesh=s.pieces.mesh
	assert(mesh.get_surface_count()==1)
	var a:=mesh.surface_get_arrays(0)
	for n in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT]:
		assert(a[n]!=null)
	var total:=int(mesh.surface_get_array_index_len(0)/3)
	if s.leaf: total+=int(s.leaf.mesh.surface_get_array_index_len(0)/3)
	if s.service: total+=int(s.service.surface_get_array_index_len(0)/3)
	if s.has_node("Bindings"):
		var group: MultiMesh=s.get_node("Bindings").multimesh
		total+=int(group.mesh.surface_get_array_index_len(0)/3)*group.instance_count
	return total

# Separating axes for upright furniture boxes in arbitrary room rotations.
func reach(box: CollisionShape3D,axis: Vector3) -> float:
	var projected: Vector3=(box.global_basis.inverse()*axis).abs()
	return .5*projected.dot(box.shape.size)

func overlap(a: CollisionShape3D,b: CollisionShape3D) -> bool:
	var span:=a.global_position-b.global_position
	for axis in [Vector3.UP,a.global_basis.x,a.global_basis.z,b.global_basis.x,b.global_basis.z]:
		if absf(span.dot(axis))+.0175>=reach(a,axis)+reach(b,axis): return false
	return true

func casework(data: Dictionary):
	var f=Fixture.new()
	root.add_child(f)
	f.build(data,world,false)
	f.animate(.02,true,true)
	var s=f.stock
	var high:=budget(s)
	var title: String=data.key if f.counter else str(f.desk.name)
	for id in s.fixtures: seen[id]=true
	if s.service: seen[37]=true
	if not f.counter:
		var boxes=s.solids.get_children()
		if s.extra: boxes.append(s.extra.get_child(1))
		for j in boxes.size():
			var a: CollisionShape3D=boxes[j]
			for k in j:
				var b: CollisionShape3D=boxes[k]
				if overlap(a,b):
					print("CONTACT ",title," ",a.global_position," ",b.global_position)
					faults+=1
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
	var count: int=s.count
	var old_leaf=s.front
	f.set_distance(true)
	assert(old_leaf==s.front and s.far)
	var low:=budget(s)
	assert(low<high)
	print("ROOM_COST ",title," ",count," ",high," ",low," ",s.fixtures.keys())
	f.free()
	assert(world.events.is_empty() and world.objects.is_empty() and world.states.is_empty())

func _run():
	root.add_child(world)
	world.transient=true
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,1.55,3.)
	camera.look_at(Vector3(0,1,0))
	for i in 4:
		for j in Fixture.Profiles.ROOMS[i].size():
			await casework(Layout.room(str(i)+"/"+str(j),i,j,Vector3.ZERO,0.,true))
	await casework(Layout.room("xinhai/tea",2,1,Vector3.ZERO,0.,true))
	for side in [-1,1]:
		await casework(Layout.sample("xinhai/yard_%d"%side,2,7,Vector3.ZERO,0.))
		for j in 3:
			for n in 3: await casework(Layout.sample("noctis/%d/market_%d_%d"%[j,side,n],3,4,Vector3.ZERO,0.))
	var variants:={}
	for n in 200:
		var key:="aurelia/aurelia_exhibit_"+str(n)
		var d:=Layout.room(key,1,4,Vector3.ZERO,0.,true)
		d.district=n%4
		d.side=1. if key.hash()%2 else -1.
		var style:=Fixture.Profiles.choose(d)+str(posmod((key+"/layout").hash()+d.district,3))
		if variants.has(style): continue
		variants[style]=true
		await casework(d)
		if variants.size()==12: break
	print("COVERAGE models=",seen.size()," gallery styles=",variants.size()," contacts=",faults," renderer=",RenderingServer.get_current_rendering_method())
	world.free()
	camera.free()
	quit(0 if faults==0 and seen.size()==64 and variants.size()==12 else 1)

extends SceneTree
## Check the actual streamed collision world for static obstacles at van
## height, both sides of each service street and along the crane aisle.
const Fleet = preload("res://native/transport/service.gd")
var samples := 0
var failures := 0
var query := PhysicsShapeQueryParameters3D.new()

func _initialize(): call_deferred("_run")

func sweep(fleet, a: float, b: float, z: float):
	var space: PhysicsDirectSpaceState3D = fleet.get_world_3d().direct_space_state
	var p: Vector3 = fleet.global_position+Vector3(a,query.shape.size.y*.5+.12,z)
	while p.x<=fleet.global_position.x+b:
		query.transform = Transform3D(Basis.IDENTITY,p)
		for hit in space.intersect_shape(query,8):
			if hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D:
				if failures<6: print("Blocker ",p,hit.collider.get_path())
				failures += 1
		p.x += .5
		samples += 1

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	var box := BoxShape3D.new()
	box.size = Vector3(4.9,2.32,2.80)
	query.shape = box
	query.collision_mask = 1
	var winter: Fleet
	for child in city.get_children():
		if child is Fleet: winter = child
	for district in 8:
		assert(city.travel(district))
		for tick in 4: await physics_frame
		assert(winter.visible and winter.district==district and winter.vans.size()==2)
		for side in [-1.,1.]: sweep(winter,-108.,108.,side*Fleet.ALIGN)
		var start: Vector3 = winter.vans[0].position
		for tick in 15: await physics_frame
		assert(winter.vans[0].position.x>start.x)
	assert(city.travel(9))
	demo.player.position = Vector3(12024,1,300)
	city.stream(demo.player.position)
	for tick in 5: await physics_frame
	var yard = city.line.yards[1]
	sweep(yard.van,28.,38.,0.)
	yard.refresh(7,2)
	for tick in 50: await physics_frame
	assert(yard.van.station[0]<38. and yard.crane.get_instance_shader_parameter("hoist").y>0.)
	assert(city.travel(10))
	for tick in 4: await physics_frame
	assert(not winter.visible)
	for i in 2:
		assert(winter.hulls[i].collision_layer==0)
		assert(not winter.voices[i].motor or not winter.voices[i].motor.playing)
	print("Van envelope samples ",samples," static overlaps ",failures)
	assert(failures==0)
	print("PASS eight winter districts, powered yard, Noctis exclusion")
	demo.queue_free()
	for tick in 6: await process_frame
	quit()

extends SceneTree
## Hold a 2 cm static partition 32 mm from an existing streamed object.
## Compare against the world AABB of the actual rotating mesh, including on rebound.
const Props = preload("res://native/environment/props.gd")
const GAP := .032
var game
var pool: Props

func _initialize():
	call_deferred("_run")

func _visible(kind: String) -> Props.Item:
	for batch in pool.batches.values():
		for item in batch.values():
			if item.kind==kind and item.node.is_visible_in_tree(): return item
	return null

func _measure(item: Props.Item, hz: int, sign_z: float, turn := false) -> float:
	Engine.physics_ticks_per_second = hz
	var wall := StaticBody3D.new()
	var strip := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.,.56,.02)
	strip.shape = shape
	wall.add_child(strip)
	game.add_child(wall)
	wall.global_position = item.centre+Vector3.BACK*(item.half.z+GAP+.01)*sign_z
	var ref_frame: Transform3D = item.node.global_transform if item.near_batch else item.node.get_parent().global_transform
	var start := (ref_frame*item.rest*item.box)
	var peak := 0.
	for j in 3: await physics_frame
	pool.reset()
	assert(pool._strike(item,item.axes*Vector3.BACK*(3.55 if turn else 24.)))
	for j in hz*4:
		await physics_frame
		pool.simulate(1./hz,item.centre+Vector3.UP*4.)
		if turn and j==0:
			# A second, glancing push after separation while the first
			# spring still has momentum towards the partition.
			assert(pool._strike(item,item.axes*Vector3.RIGHT*6.))
		var bounds := (ref_frame*item.last_pose*item.box)
		assert(bounds.position.y>=start.position.y-.001)
		var edge := bounds.end.z-start.end.z if sign_z>0. else start.position.z-bounds.position.z
		peak = maxf(peak,edge)
		if pool.active_count()==0: break
	assert(item.last_pose==item.rest and pool.active_count()==0)
	print("CLEARANCE ",item.kind," ",hz," Hz side ",sign_z," turn ",turn," stroke ",peak," m")
	wall.free()
	return peak

func _run():
	root.disable_3d = true
	game = load("res://native/morozov_destructible_demo.tscn").instantiate()
	game.sandbox_run = true
	root.add_child(game)
	game.world.transient = true
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.districts.signals = 255
	game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	pool = game.get_node("Climate/PropResponse")
	pool.set_physics_process(false)
	game.player.set_physics_process(false)
	var worst := 0.
	for id in [0,9]:
		assert(game.districts.travel(id))
		if id==9:
			game.player.position = Vector3(11980,1,300)
			game.districts.stream(game.player.position)
		for j in 4: await physics_frame
		var item := _visible("Sack" if id==0 else "Spanner")
		assert(item)
		for rate in [30,60]:
			for side: float in [1.,-1.]:
				var movement := await _measure(item,rate,side)
				if side>0.: assert(movement>.001)
				worst = maxf(worst,movement)
			if item.kind=="Sack":
				worst = maxf(worst,await _measure(item,rate,1.,true))
	Engine.physics_ticks_per_second = 60
	if worst>GAP+.001:
		printerr("FAIL lateral penetration ",worst-GAP," m")
		quit(1)
		return
	print("PASS lateral clearance, shelf support, return and release")
	quit()

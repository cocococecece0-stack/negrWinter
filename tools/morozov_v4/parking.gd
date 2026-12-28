extends SceneTree
## Enumerate real tile bodies, including the extra row and column on map edges.
## Check existing collision boxes against the vehicle envelopes in tile space.
const Coach = preload("res://native/morozov_props/coach.gd")
const Port = preload("res://native/morozov_props/port.gd")
const BOUNDS := Rect2(-3000.,-2000.,8000.,8000.)

func _initialize():
	call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	var city = demo.districts
	var counts := {}
	var collisions := 0
	var containers := Port.footprint()
	for district in 8: counts[district] = Vector3i.ZERO
	for x in range(-30,51):
		for z in range(-20,61):
			var cell := Vector2i(x,z)
			if not city.tiles.has(cell): city._build(cell)
			var tile: StaticBody3D = city.tiles[cell]
			var district: int = city.region(tile.position)
			var original := tile.get_child_count()
			Coach.berth(city,tile,district)
			var once := tile.get_child_count()
			Coach.berth(city,tile,district)
			assert(tile.get_child_count()==once)
			for slot in ["CrewCoach","UtilityEstate"]:
				var model: MeshInstance3D = tile.get_node_or_null(slot)
				if not model: continue
				var pos := model.global_position
				if BOUNDS.has_point(Vector2(pos.x,pos.z)):
					counts[district] += Vector3i(1,0,0) if slot=="CrewCoach" else Vector3i(0,1,0)
				var envelope := model.transform*model.mesh.get_aabb()
				var paired := 0
				for node in tile.get_children():
					if not node is CollisionShape3D or not node.shape is BoxShape3D: continue
					var size: Vector3 = node.shape.size
					var bounds: AABB = node.transform*AABB(-.5*size,size)
					if not envelope.intersects(bounds): continue
					if absf(node.position.x-model.position.x)<.001 and absf(node.position.z-model.position.z)<.001:
						assert(not node.disabled)
						paired += 1
					else:
						print("CLASH ",cell," ",slot," ",node.position," ",size)
						collisions += 1
				assert(paired==1 and once>=original)
			if district==3:
				for centre: Vector3i in containers:
					var p := tile.position+Vector3(centre)*.001
					if BOUNDS.has_point(Vector2(p.x,p.z)): counts[district].z += 1
			city.tiles.erase(cell)
			tile.free()
	demo.free()
	print("PARKING_COUNTS ",counts)
	assert(collisions==0)
	print("PARKING_PASS")
	quit()

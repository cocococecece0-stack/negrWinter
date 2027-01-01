extends SceneTree
## Test every face against the collision backend, including the actual
## winding. Also exercise cold approach/arrival/departure in both charts.
const G=preload("res://native/country/geo.gd")
const Section=preload("res://native/country/section.gd")
const Rift=preload("res://native/noctis_rift/rift.gd")
const Bed=preload("strata.gd")

func _initialize(): call_deferred("run")

func patches():
	for step in [5,10,25]:
		var skipped:=0
		var outside:=0
		for z in range(14,16):
			for x in range(30,32):
				var s:=Section.new()
				s.build(Vector2i(x,z),step)
				for i in range(0,s.ground_end,3):
					var mid:Vector3=(s.vertices[s.indices[i]]+s.vertices[s.indices[i+1]]+s.vertices[s.indices[i+2]])/3.+s.base
					assert(not G.CITY[3].has_point(G.xz(mid)))
					outside+=1
				for dz in 4:
					for dx in 4:
						if G.CITY[3].has_point(G.xz(s.base)+Vector2(dx*50+25,dz*50+25)): skipped+=1
		assert(skipped==35 and outside>0)
		print("N7_RING step=",step," inset=",skipped," exterior=",outside)

func verify(r:Rift):
	var mesh:=r.ground.mesh
	var data:=mesh.surface_get_arrays(0)
	var v:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var ids:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	assert(ids.size()==Bed.NX*Bed.NZ*6)
	var space:=r.get_world_3d().direct_space_state
	var ray:=PhysicsRayQueryParameters3D.new()
	ray.exclude=[r.wall_body.get_rid()]
	ray.hit_back_faces=false
	ray.collision_mask=1
	var peak:=0.
	var area:=0.
	for index in range(0,ids.size(),3):
		var a:=v[ids[index]]
		var b:=v[ids[index+1]]
		var c:=v[ids[index+2]]
		var normal:=(c-a).cross(b-a)
		assert(normal.y>0.)
		area+=normal.y*.5
		var at:=r.to_global((a+b+c)/3.)
		ray.from=at+Vector3.UP*2.
		ray.to=at-Vector3.UP*2.
		var hit:=space.intersect_ray(ray)
		assert(hit and hit.collider==r.rock_body and hit.normal.y>0.,str([index,at,hit]))
		peak=maxf(peak,absf(hit.position.y-at.y))
	assert(area==G.CITY[3].get_area() and peak<.05,str(peak))
	var perimeter:=0
	for p in v:
		var q:=G.xz(p+Rift.BASE)
		if is_zero_approx(G.margin(q,3)):
			assert(absf(G.height(q)-Rift.BASE.y-p.y)<.001)
			perimeter+=1
	assert(perimeter==2*(Bed.NX+Bed.NZ))
	# No synthetic cover under the three seal bridges or over the entrance.
	ray.exclude=[]
	for x in [0,100,200]:
		for z in range(-20,-1):
			ray.from=r.to_global(Vector3(x,2,z))
			ray.to=ray.from-Vector3.UP*4.99
			assert(not space.intersect_ray(ray))
	# The first few falling frames must see the rock toe. A >7 m
		# clearance here deploys automatic wings before Noctis._arrive.
		for z in [-3.5,-4.75,-19.,-20.]:
			ray.from=r.to_global(Vector3(x,0,z))
			ray.to=ray.from-Vector3.UP*7.
			var lip:=space.intersect_ray(ray)
			assert(lip and lip.position.y< -3.5,str([x,z,lip]))
	for x in range(-49,-18):
		ray.from=r.to_global(Vector3(x,3,20))
		ray.to=ray.from-Vector3.UP*3.
		assert(not space.intersect_ray(ray))
	# Both sides of each long retaining wall must face outwards.
	ray.hit_back_faces=false
	ray.exclude=[r.rock_body.get_rid()]
	for x in [0,100,200]:
		for side in [-1.,1.]:
			ray.from=r.to_global(Vector3(x+side*32.,-4,80))
			ray.to=ray.from-Vector3.RIGHT*side*7.
			var hit:=space.intersect_ray(ray)
			assert(hit and hit.normal.x*side>.9,str(hit))
	print("N7_SEAMS triangles=",ids.size()/3," area=",area," rim=",perimeter," max_m=",peak," masonry=",r.walls.mesh.surface_get_array_index_len(0)/3)

func run():
	G.prepare()
	assert(G.SHIFT[3]==Vector3(-10000,68,3000) and G.tracks.size()==13)
	assert(Rift.BASE==Vector3(6000,68,3000))
	patches()
	var chart:=Node3D.new()
	root.add_child(chart)
	var r:=Rift.new()
	chart.add_child(r)
	for j in 3:
		chart.position=Vector3.ZERO
		r.sync(false,null)
		await physics_frame
		assert(r.global_position==Rift.BASE and r.approach.visible)
		assert(not r.find_children("*","StaticBody3D",true,false))
		chart.position=-G.SHIFT[3]
		r.sync(true,{"tower":null})
		await physics_frame
		await physics_frame
		assert(r.global_position==Rift.Hub and not r.approach.visible)
		assert(r.find_children("*","StaticBody3D",true,false).size()==2)
		if j==0: verify(r)
		r.sync(false,null)
		await process_frame
		await process_frame
	chart.queue_free()
	await process_frame
	print("N7_SEAMS_PASS")
	quit()

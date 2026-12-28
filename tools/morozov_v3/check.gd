extends SceneTree
## Verify actual imported topology, profiles, colours, LOD and collision.
func _initialize():
	call_deferred("_run")

func _run():
	var fleet = load("res://native/morozov_parked_cars.gd").new()
	root.add_child(fleet)
	var near: ArrayMesh = fleet.shared_mesh
	var far: ArrayMesh = fleet.distant_mesh
	assert(fleet.cars.size()==5 and near.get_surface_count()==far.get_surface_count())
	assert(near.get_aabb().size.distance_to(Vector3(2.292,1.57,4.629))<.18)
	assert(near.get_surface_count()==5)
	var tris := 0
	for i in near.get_surface_count():
		assert(near.surface_get_material(i)==far.surface_get_material(i))
		assert(near.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV].size()==near.surface_get_array_len(i))
		tris += far.surface_get_array_index_len(i)/3
	assert(tris<fleet.triangles_per_car*.72)
	for car in fleet.cars:
		var close = car.get_node("SculptedCar")
		var distant = car.get_node("FarBody")
		assert(close.get_active_material(fleet.paint_surface)==distant.get_active_material(fleet.paint_surface))
		assert(close.visibility_range_end==distant.visibility_range_begin)
		assert(car.get_child(1).shape.size.is_equal_approx(Vector3(1.92,1.32,3.91)))
	var cast = load("res://assets/morozov_v3/cast.png")
	assert(cast.get_width()==1024 and cast.get_image().has_mipmaps())
	for name in ["registration","road"]:
		var map = load("res://assets/morozov_v3/"+name+".png")
		assert(map.get_image().has_mipmaps())
	print("PASS: fastback ",near.get_aabb()," triangles ",fleet.triangles_per_car," -> ",tris)
	quit()

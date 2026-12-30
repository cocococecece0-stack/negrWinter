extends SceneTree
## Exercise the same keyboard paths exposed by studio.tscn in a QA copy.
const Studio=preload("res://tools/asset_quality_v4/studio.tscn")
func _initialize():call_deferred("_run")

func key(unit,k):
	var event:=InputEventKey.new()
	event.pressed=true
	event.keycode=k
	unit._unhandled_key_input(event)

func _run():
	var unit=Studio.instantiate()
	root.add_child(unit)
	for cut in 5:
		key(unit,KEY_1+cut)
		for action in [KEY_B,KEY_C,KEY_H]:
			key(unit,action)
			key(unit,KEY_SPACE)
			unit._process(.64)
		for i in 4:key(unit,KEY_F1+i)
	key(unit,KEY_6)
	assert(unit.stand.get_child_count()==13 and unit.stand.has_node("Shelter"))
	key(unit,KEY_7)
	assert(unit.stand.get_child_count()==24)
	for action in [KEY_8,KEY_9,KEY_0,KEY_0,KEY_0,KEY_0]:
		key(unit,action)
		key(unit,KEY_SPACE)
		unit._process(1.15)
	for i in 8:
		key(unit,KEY_G)
		assert(unit.index==i)
		assert(unit.car.coach.parts.has("HubL"),"apply coach.patch in QA copy")
		key(unit,KEY_V)
		assert(unit.camera.position.distance_to(unit.car.to_global(unit.car.spec.eye))<.0001)
		key(unit,KEY_N)
		key(unit,KEY_SPACE)
		unit._process(1.15)
		var car=unit.car
		assert(car.leaves[-1].rotation.y<-.99 and car.head[0].visible)
		assert(car.coach.film>.99 and is_equal_approx(car.blades[1].rotation.z,-1.114))
		assert(car.column.rotation.z>1.39)
		var gap:=0.
		for state in [true,false]:
			car.coach.set_far(state)
			for support in car.wheels:
				var rim=support.get_child(0)
				assert(rim.mesh!=null and rim.material_override==car.rubber)
				assert(rim.get_child(0).mesh!=null)
				gap=maxf(gap,absf(rim.position.y+rim.mesh.get_aabb().position.y+car.Handling.RADIUS))
		print("CONTACT ",car.spec.key," max datum gap ",gap)
		assert(gap<.001)
	unit.free()
	for i in 3:await process_frame
	print("PASS dressing, stop, density, mechanisms, 8 coach mounts and tyre datums")
	quit()

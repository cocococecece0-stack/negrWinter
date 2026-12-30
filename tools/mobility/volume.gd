extends SceneTree
const Car = preload("res://native/coupe.gd")
const Traffic = preload("res://native/transport/boulevard.gd")
var solids := []

func _initialize(): call_deferred("_run")

func _run():
	var car := Car.new()
	root.add_child(car)
	car.configure(self)
	for model in car.Catalog.Fleet.size():
		car.Catalog.mount(car,model)
		car.position = Vector3.ZERO
		var size: Vector3 = car.spec.extent
		for sign_z in [-1.,1.]:
			# 25 m/s with lateral slip, both endpoint footprints MISS the pin.
			var travel := Vector3(.06,0,.41*sign_z)
			var pin := Vector3(size.x+.023,.7,-sign_z*(size.z-.26))
			solids.assign([[AABB(pin-Vector3.ONE*.003,Vector3.ONE*.006),car]])
			for at in [Vector3.ZERO,travel]:
				assert(not Car.Handling.blocked(car,at,Vector3.RIGHT,Vector3.BACK))
			var hit := Car.Handling.sweep_body(car,travel,0.)
			assert(hit>.27 and hit<.36)
			assert(Car.Handling.blocked(car,travel*.5,Vector3.RIGHT,Vector3.BACK))
			solids.clear()
		# Continuous turn in a tight slot, plus headroom and a low kerb.
		for side in [-1.,1.]:
			var p := Vector3(side*(size.x+.03),.5,0.)
			solids.append([AABB(p-Vector3(.01,.5,9),Vector3(.02,1.,18)),car])
		for y in [.1,size.y+.1]:
			solids.append([AABB(Vector3(-2.,y,-4.),Vector3(4.,.05,8.)),car])
		assert(Car.Handling.sweep_body(car,Vector3.FORWARD*.42,0.)==1.)
		var corner := Car.Handling.sweep_body(car,Vector3.FORWARD*.42,maxf(.02,.045/size.z))
		assert(corner>0. and corner<.5)
		solids.clear()
		var traffic := Traffic.new()
		traffic.frames.append(Transform3D(Basis.IDENTITY,Vector3(0,0,-size.z-2.71)))
		car.convoy = traffic
		assert(Car.Handling.sweep_body(car,Vector3.FORWARD*.4,0.)<.51)
		car.convoy = null
		traffic.free()
		var result := []
		for hz in [30,60]:
			for road in 4:
				car.surface = road
				car.park()
				car.position = Vector3.ZERO
				car.velocity = 15.
				for i in 5*hz:
					car.step(1./hz,Vector3.ZERO,true,false,road==1)
					if car.velocity==0.: break
				assert(car.velocity==0.)
				if hz==30: result.append(-car.position.z)
				else: assert(absf(car.position.z+result[road])<.01)
		print(car.spec.key," stops 15m/s ",result)
	car.free()
	print("PASS swept pins, slot, turn, traffic, kerb, overhead and 64 stops")
	quit()

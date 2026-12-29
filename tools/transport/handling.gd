extends SceneTree
const GT = preload("res://native/coupe.gd")
const Road = GT.Handling.Road
var solids := []

func _initialize(): call_deferred("_test")

func _test():
	var car := GT.new()
	root.add_child(car)
	car.configure(self)
	car.occupied = true
	var first := []
	for hz in [30,60]:
		var dt: float = 1./hz
		var last := 0.
		for road in [Road.ASPHALT,Road.RAIN,Road.SNOW,Road.ICE]:
			car.park()
			car.position = Vector3.ZERO
			car.surface = road
			car.velocity = 15.
			for i in 5*hz:
				car.step(dt,Vector3.ZERO,true,false,road==Road.RAIN)
				if car.velocity==0.: break
			var metres := -car.position.z
			assert(car.velocity==0. and metres>last)
			last = metres
			if hz==30: first.append(metres)
			else: assert(absf(metres-first[road])<.01)
	car.surface = Road.ASPHALT
	car.park()
	car.position = Vector3.ZERO
	car.velocity = 23.
	solids.append([AABB(Vector3(.82,0,-3),Vector3(.1,1,.1)),car])
	car.step(.16,Vector3.FORWARD,false,false)
	assert(car.velocity==0. and car.position.z>=-.651)
	solids.clear()
	for i in 90:
		car.step(1./60.,Vector3(.8,0,-1),false,true,true)
		for wheel in car.wheels:
			assert(absf(wheel.global_position.y-.445)<.002)
	assert(absf(car.handling.roll)>.002 and absf(car.handling.slip)>.02)
	print("PASS GT swept corner, contact, slip and 30/60 Hz stops ",first)
	car.free()
	quit()
